extends SceneTree
## Audyt 2026-12 (2): komórki budowane przed przekroczeniem granicy (mw_cell_ahead.gd) – wynik budowy po kawałku jak
## naraz, wybór komórek za najbliższą krawędzią, zmiana stanu referencji unieważnia przygotowaną komórkę, przejście
## granicy bez ekranu wczytywania i po jednej komórce na klatkę, zwalnianie po trochu.
## godot --headless --path godot -s res://tests/test_cell_ahead.gd -- --data=WYNIKI(komórki) --scripts=0

var failures: Array[String] = []
var checks := 0
var main

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _sig(n: Node, root: Node) -> Array:
	var out := []
	for c in n.get_children():
		var e := [root.get_path_to(c).get_name_count(), "" if String(c.name).begins_with("@") else String(c.name), c.get_class()]
		if c is Node3D:
			var t: Transform3D = (c as Node3D).transform
			e.append(str(t.origin.snappedf(0.001)) + str(t.basis.get_euler().snappedf(0.001)))
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			e.append((c as MeshInstance3D).mesh.get_faces().size())
		e.append(String(c.get_meta("mw_sid", "")))
		out.append(e)
		out.append_array(_sig(c, root))
	return out

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var ca = main.cell_ahead
	check(ca != null and ca.enabled, "włączone domyślnie")
	var here := MWCoords.cell_of(main.player.global_position)
	var key: String = main.db.exterior_key(here)
	check(main.loaded.has(key), "komórka startowa %s" % key)
	main.radius = 0                       # dane testowe mają 2 × 2 komórki – przejście 0,0 → 1,0 przy siatce 1 × 1
	main._update_streaming(true)
	for i in 5:
		await process_frame
	check(main.loaded.keys() == [key], "siatka 1 × 1 (%s)" % [main.loaded.keys()])
	# po kawałku = naraz
	var a: Node3D = main.builder.build_cell(key)
	var job: Dictionary = main.builder.begin_cell(key)
	var steps := 0
	while not main.builder.step_cell(job, 1) and steps < 100000:
		steps += 1
	check(steps > 3, "budowa podzielona (%d kroków)" % steps)
	var sa := _sig(a, a)
	var sb := _sig(job.root, job.root)
	check(sa.size() > 5 and sa == sb, "drzewo jak przy budowie naraz (%d / %d węzłów)" % [sa.size(), sb.size()])
	for i in mini(sa.size(), sb.size()):
		if sa[i] != sb[i]:
			print("RÓŻNICA ", sa[i], " / ", sb[i])
			break
	a.free()
	job.root.free()
	# wybór: 1000 j. od wschodniej krawędzi, środek w osi y
	var w: Array = ca.wanted(Vector2(here.x * 8192.0 + 7192.0, here.y * 8192.0 + 4000.0), 1)
	var near := {}
	for x in w:
		near[x[0]] = x[1]
	check([-1, 0, 1].all(func(d): return is_equal_approx(float(near.get(main.db.exterior_key(here + Vector2i(2, d)), -1.0)), 1000.0)),
		"kolumna za krawędzią 1000 j. od gracza %s" % [near])
	check(is_equal_approx(float(w[0][1]), 1000.0), "najpierw najbliższe")
	check(w.all(func(x): return float(x[1]) <= ca.KEEP and not main.loaded.has(x[0])), "bez komórek wczytanych i dalekich")
	# przygotowana komórka: gotowa, potem unieważniona zmianą referencji
	var ref: Dictionary = {}
	for r in main.db.get_cell(key).get("refs", []):
		ref = r
		break
	var j2: Dictionary = main.builder.begin_cell(key)
	j2["torches"] = main.use_torches(key)
	j2["sids"] = {String(ref.get("sid", "")): true}
	main.builder.step_cell(j2, -1)
	ca.jobs[key] = j2
	check(ca.is_ready(key), "komórka gotowa")
	main.state.ref_changed.emit(String(ref.get("sid", "")))
	check(not ca.jobs.has(key), "zmiana referencji odrzuca przygotowaną komórkę")
	# niegotowa komórka pierścienia (daleko) nie wymusza ekranu wczytywania, niegotowa blisko gracza – tak
	var far_k: String = main.db.exterior_key(here + Vector2i(2, 0))
	check(main._can_stream_ahead(here, [far_k]), "daleka komórka kończona w tle")
	check(not main._can_stream_ahead(here + Vector2i(5, 5), [far_k]), "komórka gracza niewczytana – zwykłe wczytanie")
	check(not main._can_stream_ahead(here, [main.db.exterior_key(here)]), "komórka przy graczu – zwykłe wczytanie")
	# przejście granicy: gracz idzie na wschód
	main._reveal = {}
	var start := MWCoords.godot_to_mw(main.player.global_position)
	main.player.set_physics_process(false)
	var go := func(x: float):
		main.player.global_position = MWCoords.mw_to_godot(Vector3(x, start.y, start.z + 500.0))
	go.call(here.x * 8192.0 + 7600.0)
	for i in 200:
		await process_frame
		if not (ca.jobs as Dictionary).is_empty() and ca.jobs.values().all(func(q): return q.done):
			break
	var ready: Array = ca.jobs.keys()
	print("AHEAD gotowe ", ready, " loaded ", main.loaded.keys())
	var used0: int = ca.stats.ready_used
	var orphans0: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	go.call((here.x + 1) * 8192.0 + 200.0)
	var per_frame := []
	var before: int = main.loaded.size()
	for i in 12:
		await process_frame
		per_frame.append(ca.stats.ready_used)
		check(main._reveal.is_empty(), "bez ekranu wczytywania")
	if ready.is_empty():
		check(false, "żadna komórka nie została przygotowana")
	else:
		check(ca.stats.ready_used > used0 and ca.stats.sync == 0, "użyte gotowe komórki %s (naraz: %d)" % [per_frame, ca.stats.sync])
		var last := used0
		for v in per_frame:
			check(v - last <= 1, "najwyżej jedna komórka na klatkę %s" % [per_frame])
			last = v
	for i in 300:
		await process_frame
		if ca._trash.is_empty() and ca._marks.is_empty():
			break
	check(ca._trash.is_empty(), "stare komórki zwolnione")
	for k in main.loaded:
		check(maxi(absi(int(String(k).substr(4).get_slice(",", 0)) - here.x - 1), absi(int(String(k).substr(4).get_slice(",", 1)) - here.y)) <= 0, "poza siatką: %s" % k)
	main.navmesh.finish_merges()
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() else 0)
