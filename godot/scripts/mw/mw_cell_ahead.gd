extends RefCounted
## Komórki zewnętrzne budowane z wyprzedzeniem (OpenMW: [Cells] preload – CellPreloader przygotowuje szablony i kształty
## w tle, więc przekroczenie granicy nie zatrzymuje gry). Port budował trzy nowe komórki w jednej klatce pod ekranem
## wczytywania (RTX 5090: 160–260 ms przy każdej granicy). Teraz, gdy gracz zbliża się do krawędzi, komórki za nią powstają
## poza drzewem sceny po kawałku (BUDGET_US na klatkę), a po przekroczeniu granicy gotowe wchodzą do sceny po jednej na
## klatkę – bez ekranu wczytywania. Stan świata zmienia się w tych samych chwilach co dotąd: komórka jest „wczytana”
## (skrypty, AI, odradzanie) dopiero po przekroczeniu granicy.
## Zmiana stanu referencji komórki w przygotowaniu (podniesienie, skrypt, odrodzenie) odrzuca ją – powstaje od nowa.

const NEAR := 4096.0             # j.: odległość od krawędzi, od której przygotowywane są komórki za nią
const KEEP := 6144.0             # j.: dalej – przygotowana komórka jest zwalniana
const BUDGET_US := 2500
const FREE_US := 1200            # zwalnianie wyjętych komórek na klatkę
const MARK_US := 1200            # znaczniki wyświetlania (małe obiekty, pod wodą) na klatkę

var main
var enabled := true
var urgent: Array = []           # komórki bieżącej siatki jeszcze nie wczytane (main._update_streaming) – przed innymi
var jobs := {}                   # klucz → praca buildera
var _trash: Array = []           # węzły (Refs i ich dzieci) do zwolnienia
var _marks: Array = []           # [klucz, lista referencji, indeks]
var stats := {"ready_used": 0, "sync": 0, "dropped": 0}

func _init(game_main) -> void:
	main = game_main

## Komórki potrzebne po przekroczeniu najbliższych krawędzi: [[klucz, odległość]] rosnąco.
func wanted(mw: Vector2, radius: int) -> Array:
	var size := 8192.0
	var g := Vector2i(floori(mw.x / size), floori(mw.y / size))
	var l := Vector2(mw.x - g.x * size, mw.y - g.y * size)
	var sides := {Vector2i(-1, 0): l.x, Vector2i(1, 0): size - l.x, Vector2i(0, -1): l.y, Vector2i(0, 1): size - l.y}
	var out := {}
	for d in sides:
		for e in [Vector2i.ZERO] + sides.keys():        # sama krawędź i narożniki (dwie krawędzie blisko)
			if e != Vector2i.ZERO and (e == d or e == -d or float(sides[e]) > KEEP):
				continue
			var dist: float = maxf(sides[d], 0.0 if e == Vector2i.ZERO else sides[e])
			if dist > KEEP:
				continue
			var c: Vector2i = g + d + e
			for dx in range(-radius, radius + 1):
				for dy in range(-radius, radius + 1):
					var key: String = main.db.exterior_key(c + Vector2i(dx, dy))
					if not main.loaded.has(key) and dist < float(out.get(key, INF)):
						out[key] = dist
	var l2 := []
	for k in out:
		l2.append([k, out[k]])
	l2.sort_custom(func(a, b): return a[1] < b[1])
	return l2

func is_ready(key: String) -> bool:
	return jobs.has(key) and bool(jobs[key].done) and jobs[key].torches == main.use_torches(key)

## Gotowy korzeń komórki (do dodania do sceny) albo null.
func take(key: String) -> Node3D:
	if not is_ready(key):
		drop(key)
		stats.sync += 1
		return null
	var root: Node3D = jobs[key].root
	jobs.erase(key)
	stats.ready_used += 1
	return root

func drop(key: String) -> void:
	if jobs.has(key):
		var r: Node = jobs[key].root
		jobs.erase(key)
		stats.dropped += 1
		trash(r)

func clear() -> void:
	for k in jobs.keys():
		(jobs[k].root as Node).free()
	jobs.clear()
	urgent = []
	for n in _trash:
		if is_instance_valid(n):
			n.free()
	_trash.clear()
	_marks.clear()

## Zmiana stanu gry dotycząca referencji: komórka w przygotowaniu, do której należy (z danych, przeniesiona albo
## utworzona w grze), jest nieaktualna.
func ref_changed(sid: String) -> void:
	if jobs.is_empty():
		return
	for key in jobs.keys():
		if jobs[key].sids.has(sid) or String(main.state.refs.get(sid, {}).get("cell", "")) == key \
				or String((main.state.dynamic.get(sid, {}) as Dictionary).get("cell", "")) == key:
			drop(key)

## Wyjęta komórka: węzły zwalniane po trochu (zwolnienie trzech komórek naraz trwało kilkadziesiąt ms).
func trash(root: Node) -> void:
	var refs := root.get_node_or_null("Refs")
	if refs != null and root.is_inside_tree():
		for n in refs.get_children():              # aktorzy od razu bez fizyki i animacji
			if n.has_meta("mw_actor"):
				n.process_mode = Node.PROCESS_MODE_DISABLED
	_trash.append(root)

func queue_marks(key: String, root: Node) -> void:
	var refs := root.get_node_or_null("Refs")
	if refs != null:
		_marks.append([key, refs.get_children(), 0])

func tick(player_mw: Vector2, radius: int, active: bool) -> void:
	_free_some()
	_mark_some()
	if not enabled or not active:
		if not jobs.is_empty():
			for k in jobs.keys():
				drop(k)
		return
	urgent = urgent.filter(func(k): return not main.loaded.has(k))
	var want := urgent.map(func(k): return [k, 0.0])
	want.append_array(wanted(player_mw, radius).filter(func(w): return not w[0] in urgent))
	var keep := {}
	for w in want:
		keep[w[0]] = true
	for k in jobs.keys():
		if not keep.has(k):
			drop(k)
	var t0 := Time.get_ticks_usec()
	for w in want:
		if float(w[1]) > NEAR and not jobs.has(w[0]):
			continue
		if not jobs.has(w[0]):
			if main.db.find_cell(w[0]).is_empty() or main.models.pending_count() > 0:
				continue                          # modele tej okolicy jeszcze w tle – bez odczytu na wątku głównym
			var j: Dictionary = main.builder.begin_cell(w[0])
			if j.is_empty():
				continue
			j["torches"] = main.use_torches(w[0])
			var sids := {}
			for r in j.c.get("refs", []):
				sids[String(r.get("sid", ""))] = true
			j["sids"] = sids
			jobs[w[0]] = j
		var job: Dictionary = jobs[w[0]]
		if not job.done:
			var tor = main.builder.actors.torches if main.builder.actors != null else false
			if main.builder.actors != null:
				main.builder.actors.torches = job.torches
			main.builder.step_cell(job, maxi(BUDGET_US - (Time.get_ticks_usec() - t0), 200))
			if main.builder.actors != null:
				main.builder.actors.torches = tor
		if Time.get_ticks_usec() - t0 >= BUDGET_US:
			return

func _free_some() -> void:
	var t0 := Time.get_ticks_usec()
	while not _trash.is_empty() and Time.get_ticks_usec() - t0 < FREE_US:
		var n: Node = _trash[-1]
		if not is_instance_valid(n):
			_trash.pop_back()
			continue
		var c := n.get_child_count()
		if c > 0 and (c > 8 or n.get_node_or_null("Refs") != null):
			_trash.append(n.get_child(c - 1))
			if _trash[-1].get_child_count() <= 8:          # referencja: razem z potomstwem
				_trash.pop_back().free()
			continue
		_trash.pop_back()
		n.free()

func _mark_some() -> void:
	var t0 := Time.get_ticks_usec()
	while not _marks.is_empty() and Time.get_ticks_usec() - t0 < MARK_US:
		var m: Array = _marks[0]
		var list: Array = m[1]
		if int(m[2]) >= list.size() or not main.loaded.has(m[0]):
			_marks.pop_front()
			continue
		var n = list[m[2]]
		m[2] += 1
		if is_instance_valid(n) and n.is_inside_tree():
			main.mark_ref(n, String(m[0]))
