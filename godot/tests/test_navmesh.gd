extends SceneTree
## MWNavMesh: osobne mapy na przestrzeń świata, gotowość regionu po synchronizacji mapy, geometria sąsiadów.
## Regresja sondy nowej gry (wyjście ze statku więziennego): pierwsza droga po przejściu do świata zewnętrznego
## wiodła po starych wielokątach wnętrza ze wspólnej mapy, a kadłub z sąsiedniej komórki nie trafiał do siatki.
## godot --headless --path godot -s res://tests/test_navmesh.gd

const MAIN_SRC := """extends Node3D
var db = null
var doors = null
var ai = null
var loaded := {}
func base_ref(s):
	return {}
"""

var fails := []
var main: Node3D
var nav
const NavMesh := preload("res://scripts/mw/mw_navmesh.gd")
const LAYER_ALL := 0xFFFFFFFF

func _initialize() -> void:
	_run()

## Płyta kolizji (punkty MW): środek, rozmiar w jednostkach MW.
func _slab(parent: Node, center_mw: Vector3, size_mw: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size_mw.x, size_mw.z, size_mw.y) / MWCoords.UNITS_PER_METER
	c.shape = box
	b.add_child(c)
	parent.add_child(b)
	b.global_position = MWCoords.mw_to_godot(center_mw)
	return b

func _cell(key: String) -> Node3D:
	var n := Node3D.new()
	n.name = key.replace(":", "_").replace(",", "_")
	main.add_child(n)
	main.loaded[key] = n
	return n

func _wait_baked(keys: Array, frames := 600) -> bool:
	for i in frames:
		await physics_frame
		if nav != null:
			nav.tick()                     # w grze: main._update co klatkę
		var all := true
		for k in keys:
			if not nav.has_cell(k):
				all = false
		if all:
			return true
	return false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)

func _run() -> void:
	var s := GDScript.new()
	s.source_code = MAIN_SRC
	s.reload()
	main = Node3D.new()
	main.set_script(s)
	root.add_child(main)
	nav = NavMesh.new(main)
	nav.disk_cache = ""                            # wypieki bez pamięci podręcznej; sama pamięć niżej
	await process_frame

	# 1. wnętrze (przy początku układu, jak w Godocie) i komórka zewnętrzna 0,0
	var interior := _cell("int:test")
	_slab(interior, Vector3(0, 0, -8), Vector3(2000, 2000, 16))
	nav.bake_cell("int:test", interior)
	_check(not nav.has_cell("int:test"), "has_cell przed końcem wypieku")
	var ok_i: bool = await _wait_baked(["int:test"])
	_check(ok_i, "wnętrze nie wypieczone")
	_check(nav._map_for("int:test") != nav._map_for("ext:0,0"), "wnętrze i świat dzielą mapę nawigacji")
	_check(nav._map_for("int:test") == nav._map_for("int:test"), "mapa wnętrza niestała")
	_check(nav._map_for("int:inne") != nav._map_for("int:test"), "dwa wnętrza dzielą mapę")

	var ext := _cell("ext:0,0")
	_slab(ext, Vector3(4096, 4096, -8), Vector3(8000, 8000, 16))
	nav.bake_cell("ext:0,0", ext)
	var ok_e: bool = await _wait_baked(["ext:0,0"])
	_check(ok_e, "komórka zewnętrzna nie wypieczona")
	# zapytanie w świecie w okolicy, gdzie leży wnętrze, nie może prowadzić po jego wielokątach
	var r_far: Dictionary = nav.find_path("ext:0,0", Vector3(-500, -500, 0), Vector3(500, 500, 0))
	for p in r_far.path:
		_check((p as Vector3).x >= -10.0 and (p as Vector3).y >= -10.0,
			"droga w świecie po wielokątach wnętrza: %s" % str(p))
		break
	var r_in: Dictionary = nav.find_path("int:test", Vector3(-500, -500, 0), Vector3(500, 500, 0))
	_check(String(r_in.status) == "ok", "droga we wnętrzu: %s" % String(r_in.status))
	var em: MWNavMap = nav._map_for("ext:0,0")
	# gotowa komórka ⇒ mapa zna jej wielokąty (zapytanie nie trafia w pustą mapę po zmianie regionu)
	var cp0 := MWCoords.godot_to_mw(em.closest_point(MWCoords.mw_to_godot(Vector3(1000, 1000, 0))))
	_check(cp0.distance_to(Vector3(1000, 1000, 0)) < 40.0, "has_cell przed synchronizacją mapy: %s" % str(cp0.round()))
	var r_ext: Dictionary = nav.find_path("ext:0,0", Vector3(1000, 1000, 0), Vector3(6000, 6000, 0))
	_check(String(r_ext.status) == "ok", "droga w świecie: %s %s" % [String(r_ext.status), str(r_ext.path.slice(-2))])

	# gotowość od razu po wypieku: MWNavMap widzi region w tym samym wywołaniu (mapa Godota synchronizowała się w tle,
	# w świecie zewnętrznym przez sekundy – AI szło wtedy prosto do celu)
	var solo := _cell("int:solo")
	_slab(solo, Vector3(0, 0, -8), Vector3(1500, 1500, 16))
	nav.bake_cell("int:solo", solo)
	var ok_s: bool = await _wait_baked(["int:solo"])
	var sm: MWNavMap = nav._map_for("int:solo")
	var solo_r: int = nav.regions.get("int:solo", 0)
	_check(ok_s and sm.has(solo_r) and sm.closest_owner(Vector3.ZERO) == solo_r, "region wypieczonej komórki od razu w mapie (%s)" % [sm.stats()])
	nav.clear_cell("int:solo")
	_check(not nav.has_cell("int:solo") and not sm.has(solo_r), "zwolniona komórka bez gotowości i bez regionu w mapie")

	# lawa: kształt pod AvoidNode bez kolizji, ale wycięty z siatki – droga omija go z zapasem na promień agenta
	var lava := _cell("int:lava")
	_slab(lava, Vector3(0, 0, -8), Vector3(1600, 1600, 16))
	var av := Node3D.new()
	av.set_meta("extras", {"mw_type": "AvoidNode", "mw_collision": true})
	var am := MeshInstance3D.new()
	var abox := BoxMesh.new()
	abox.size = Vector3(600, 32, 600) / MWCoords.UNITS_PER_METER
	am.mesh = abox
	am.set_meta("extras", {"mw_type": "NiTriShape", "mw_collision": true})
	av.add_child(am)
	var holder := Node3D.new()
	holder.add_child(av)
	preload("res://scripts/mw/mw_model_cache.gd").postprocess(holder)
	_check(holder.find_children("*", "StaticBody3D", true, false).is_empty() and am.is_in_group("mw_avoid"), "AvoidNode bez bryły kolizji")
	lava.add_child(holder)
	nav.bake_cell("int:lava", lava)
	var ok_l: bool = await _wait_baked(["int:lava"])
	var r_l: Dictionary = nav.find_path("int:lava", Vector3(-600, 0, 0), Vector3(600, 0, 0))
	var wet := false
	for i in range(1, (r_l.path as Array).size()):
		for k in 21:
			var q: Vector3 = (r_l.path[i - 1] as Vector3).lerp(r_l.path[i], k / 20.0)
			wet = wet or absf(q.x) < 300.0 and absf(q.y) < 300.0
	_check(ok_l and String(r_l.status) == "ok" and not wet, "droga omija lawę (%s, %s)" % [r_l.status, r_l.path])

	# promień agenta jak OpenMW (default actor pathfind half extents, Aabb: max(x, y) · √2 = 41,4 j.): szczelina
	# 90 j. w ścianie jest za wąska (port z promieniem 34,6 j. przeprowadzał NPC tam, gdzie OpenMW obchodzi)
	_check(absf(NavMesh.AGENT_RADIUS * MWCoords.UNITS_PER_METER - 41.41) < 0.05, "promień agenta %.2f j." % (NavMesh.AGENT_RADIUS * MWCoords.UNITS_PER_METER))
	var gap := _cell("int:gap")
	_slab(gap, Vector3(0, 0, -8), Vector3(1200, 1200, 16))
	_slab(gap, Vector3(-345, 0, 100), Vector3(600, 40, 200))     # ściana y = 0, szczelina x ∈ (−45, 45)
	_slab(gap, Vector3(345, 0, 100), Vector3(600, 40, 200))
	nav.bake_cell("int:gap", gap)
	var ok_g: bool = await _wait_baked(["int:gap"])
	var r_gap: Dictionary = nav.find_path("int:gap", Vector3(0, -300, 0), Vector3(0, 300, 0), LAYER_ALL)
	_check(ok_g and String(r_gap.status) != "ok", "szczelina 90 j. nieprzejezdna dla agenta 41,4 j. (%s)" % String(r_gap.status))
	nav.clear_cell("int:gap")

	# 2. zwolnione wnętrze nie odpowiada; świat nadal tak
	nav.clear_cell("int:test")
	_check(String(nav.find_path("int:test", Vector3(0, 0, 0), Vector3(100, 0, 0)).status) == "not_found",
		"zwolnione wnętrze nadal ma siatkę")

	# 3. obiekt sąsiedniej komórki (punkt odniesienia w 1,0) zachodzący na 0,0 trafia do siatki 0,0
	var nb := _cell("ext:1,0")
	_slab(nb, Vector3(8192 + 4096, 4096, -8), Vector3(8000, 8000, 16))
	_slab(nb, Vector3(8192 + 300, 2000, 240), Vector3(3000, 600, 16))     # pomost wchodzący do 0,0 aż do x≈6900
	nav.bake_cell("ext:1,0", nb)              # przebudowuje też wypieczonego sąsiada 0,0
	_check(nav.pending.has("ext:0,0"), "sąsiad 0,0 nie wypiekany ponownie po wczytaniu 1,0")
	_check(nav.has_cell("ext:0,0"), "stara siatka 0,0 usunięta przed końcem ponownego wypieku")
	await physics_frame
	if nav != null:
		nav.tick()                     # w grze: main._update co klatkę
	var ok_n: bool = false
	for i in 600:
		await physics_frame
		if nav != null:
			nav.tick()                     # w grze: main._update co klatkę
		if not nav.pending.has("ext:0,0") and not nav.pending.has("ext:1,0") and nav.has_cell("ext:0,0") and nav.has_cell("ext:1,0"):
			ok_n = true
			break
	_check(ok_n, "ponowny wypiek sąsiadów nie zakończony")
	var deck_pt := Vector3(7200, 2000, 248)
	var rid: int = nav.regions["ext:0,0"]
	var cp := MWCoords.godot_to_mw(nav._map_for("ext:0,0").region_closest_point(rid, MWCoords.mw_to_godot(deck_pt)))
	var on_deck := cp.distance_to(deck_pt) < 40.0
	_check(on_deck, "siatka 0,0 bez pomostu z komórki 1,0 (geometria sąsiada pominięta): %s" % str(cp.round()))

	# 3a. droga przez granicę komórek świata: ciągłe podłoże w dwóch komórkach – siatki kończą się na krawędzi
	# komórki (ramka border_size poza kwadratem komórki, bez erozji o promień agenta) i łączą się wspólną krawędzią
	nav.clear_all()
	var ca := _cell("ext:2,0")
	var cb := _cell("ext:3,0")
	# teren jak mw_terrain: ciało „Collision” w węźle „Terrain_x_y” (środek komórki – poza zasięgiem sąsiada)
	var ta := Node3D.new()
	ta.name = "Terrain_2_0"
	ca.add_child(ta)
	var tb := Node3D.new()
	tb.name = "Terrain_3_0"
	cb.add_child(tb)
	_slab(ta, Vector3(2 * 8192 + 4096, 4096, -8), Vector3(8192, 8192, 16))
	_slab(tb, Vector3(3 * 8192 + 4096, 4096, -8), Vector3(8192, 8192, 16))
	# seria wczytań (changeCellGrid): wypiek obu komórek raz, po serii – z pełną geometrią sąsiadów
	var b0: int = nav.bakes
	nav.begin_batch()
	nav.bake_cell("ext:2,0", ca)
	nav.bake_cell("ext:3,0", cb)
	_check(not nav.pending.has("ext:2,0") and not nav.pending.has("ext:3,0"), "seria: wypiek dopiero po wczytaniu serii")
	nav.end_batch()
	var ok_x: bool = await _wait_baked(["ext:2,0", "ext:3,0"])
	_check(nav.bakes - b0 == 2, "seria: każda komórka wypieczona raz (%d)" % (nav.bakes - b0))
	for i in 30:
		await physics_frame
		if nav != null:
			nav.tick()                     # w grze: main._update co klatkę
	var r_x: Dictionary = nav.find_path("ext:2,0", Vector3(2 * 8192 + 4000, 4000, 0), Vector3(3 * 8192 + 4000, 4000, 0))
	_check(ok_x and String(r_x.status) == "ok", "droga przez granicę komórek: %s %s" % [String(r_x.status), str((r_x.path as Array).slice(-1))])
	var edge_pt := Vector3(3 * 8192 - 5, 4000, 0)
	var cpe := Vector3.INF
	for rr in [nav.regions["ext:2,0"]] + nav.rim_regions.get("ext:2,0", []):
		var c := MWCoords.godot_to_mw(nav._map_for("ext:2,0").region_closest_point(rr, MWCoords.mw_to_godot(edge_pt)))
		if c.distance_to(edge_pt) < cpe.distance_to(edge_pt):
			cpe = c
	_check(Vector2(cpe.x - edge_pt.x, cpe.y - edge_pt.y).length() < 15.0, "siatka komórki sięga jej krawędzi: %s" % str(cpe.round()))
	# łączenie wolnych krawędzi tylko w regionach brzegowych
	var rims: Array = nav.rim_regions.get("ext:2,0", [])
	_check(not rims.is_empty() and rims.all(func(x): return bool(nav._map_for("ext:2,0").info(x).edge_connections))
			and not bool(nav._map_for("ext:2,0").info(nav.regions["ext:2,0"]).edge_connections),
		"regiony brzegowe z łączeniem krawędzi, wewnętrzny bez (%d brzegowych)" % rims.size())
	ca.queue_free()
	cb.queue_free()
	main.loaded.erase("ext:2,0")
	main.loaded.erase("ext:3,0")

	# 4. obszar wody (makenavmesh: płaszczyzna na poziomie pływania, AreaType_water): dwa brzegi i rów 150 j. pod
	# wodą – dno za płytko pod płaszczyzną (brak prześwitu), więc przejście tylko obszarem wody. AiWander
	# (Flag_walk – warstwa podłoża) nie przechodzi, AiTravel NPC (walk + swim) – tak.
	nav.clear_all()
	var dbs := GDScript.new()
	dbs.source_code = "extends RefCounted\nfunc get_cell(k):\n\treturn {\"interior\": false}\n"
	dbs.reload()
	main.db = dbs.new()
	var wc := _cell("ext:5,5")
	var x0 := 5 * 8192.0
	var y0 := 5 * 8192.0
	# brzegi płycizny 40 j. pod wodą – w zasięgu stopnia od płaszczyzny pływania (−67,5), więc z nią połączone
	_slab(wc, Vector3(x0 + 1800, y0 + 4096, -48), Vector3(3600, 8000, 16))                # brzeg zachodni
	_slab(wc, Vector3(x0 + 8192 - 1800, y0 + 4096, -48), Vector3(3600, 8000, 16))         # brzeg wschodni
	_slab(wc, Vector3(x0 + 4096, y0 + 4096, -158), Vector3(1000, 8000, 16))               # dno rowu (−150)
	nav.bake_cell("ext:5,5", wc)
	var ok_w: bool = await _wait_baked(["ext:5,5"])
	_check(ok_w, "komórka z wodą nie wypieczona")
	_check(nav.water_regions.has("ext:5,5"), "brak regionu obszaru wody")
	var wa := Vector3(x0 + 1000, y0 + 4096, -40)
	var wb := Vector3(x0 + 8192 - 1000, y0 + 4096, -40)
	var r_walk: Dictionary = nav.find_path("ext:5,5", wa, wb, NavMesh.LAYER_GROUND)
	var r_swim: Dictionary = nav.find_path("ext:5,5", wa, wb, NavMesh.LAYER_GROUND | NavMesh.LAYER_WATER)
	_check(String(r_walk.status) == "partial", "chodzący przeszedł przez wodę: %s %s" % [String(r_walk.status), str((r_walk.path as Array).map(func(p): return (p as Vector3).round()))])
	_check(String(r_swim.status) == "ok", "pływający nie przeszedł obszarem wody: %s" % String(r_swim.status))
	var low := 1e9
	for p in r_swim.path:
		low = minf(low, (p as Vector3).z)
	_check(low < -45.0 and low > -1.0 - NavMesh.AGENT_HALF_Z - 8.0, "droga schodzi z płycizny na poziom pływania (%.1f)" % low)
	main.db = null

	# 5. drzwi bez teleportu (scene.cpp + NavigatorImpl::addObject(DoorShapes)): zamknięte drzwi są przeszkodą
	# siatki, przejście tylko połączeniem (warstwa drzwi) między punktami ±96 j. od drzwi; chodzący bez
	# Flag_openDoor (AiWander) nie ma drogi, NPC w AiTravel – ma, przez oba końce połączenia.
	nav.clear_all()
	var stub := GDScript.new()
	stub.source_code = "extends RefCounted\nfunc get_cell(k):\n\treturn {\"interior\": true}\nfunc get_object(b):\n\treturn {\"type\": \"DOOR\"} if b == \"testdoor\" else {}\nfunc base_rot(s):\n\treturn Vector3.ZERO\n"
	stub.reload()
	main.db = stub.new()
	main.set("doors", stub.new())
	var dc := _cell("int:drzwi")
	_slab(dc, Vector3(0, 0, -8), Vector3(2000, 2000, 16))                     # podłoga
	_slab(dc, Vector3(0, 560, 100), Vector3(20, 880, 200))                    # ściana północna (x = 0)
	_slab(dc, Vector3(0, -560, 100), Vector3(20, 880, 200))                   # ściana południowa
	var refs := Node3D.new()
	refs.name = "Refs"
	dc.add_child(refs)
	var door := Node3D.new()
	door.set_meta("mw_base", "testdoor")
	door.set_meta("mw_sid", "t#1")
	refs.add_child(door)
	door.global_position = MWCoords.mw_to_godot(Vector3(0, 0, 0))
	_slab(door, Vector3(0, 0, 100), Vector3(8, 240, 200))                     # skrzydło w otworze (cienkie w x)
	nav.bake_cell("int:drzwi", dc)
	var ok_d: bool = await _wait_baked(["int:drzwi"])
	_check(ok_d, "wnętrze z drzwiami nie wypieczone")
	_check((nav.door_links.get("int:drzwi", []) as Array).size() == 1, "brak połączenia drzwi")
	for i in 3:
		await physics_frame
		if nav != null:
			nav.tick()                     # w grze: main._update co klatkę
	var da := Vector3(-400, 0, 0)
	var db := Vector3(400, 0, 0)
	var rw: Dictionary = nav.find_path("int:drzwi", da, db, NavMesh.LAYER_GROUND)
	var rt: Dictionary = nav.find_path("int:drzwi", da, db, NavMesh.LAYER_GROUND | NavMesh.LAYER_DOOR)
	_check(String(rw.status) == "partial", "zamknięte drzwi nie są przeszkodą dla chodzącego bez Flag_openDoor: %s" % String(rw.status))
	_check(String(rt.status) == "ok", "brak drogi przez połączenie drzwi: %s" % String(rt.status))
	var near_a := false
	var near_b := false
	for pt in rt.path:
		var v := pt as Vector3
		if absf(v.x + 96.0) < 12.0 and absf(v.y) < 12.0:
			near_a = true
		if absf(v.x - 96.0) < 12.0 and absf(v.y) < 12.0:
			near_b = true
	_check(near_a and near_b, "droga bez końców połączenia ±96 j.: %s" % str(rt.path))
	main.db = null

	# pamięć podręczna na dysku: drugi wypiek tej samej geometrii z pliku, inna geometria – nowy wypiek
	nav.disk_cache = "user://test_navmesh_cache_%d" % OS.get_process_id()
	var hits: Array = []
	for w in [800.0, 800.0, 900.0]:
		var cc := _cell("int:cache")
		_slab(cc, Vector3(0, 0, -8), Vector3(w, 800, 16))
		nav.bake_cell("int:cache", cc)
		await _wait_baked(["int:cache"])
		nav.finish_merges()
		hits.append([nav.cache_hits, int(nav.regions["int:cache"]) != 0, nav._region_info[nav.regions["int:cache"]][0].get_polygon_count() > 0])
		nav.clear_cell("int:cache")
		cc.free()
	_check(hits.map(func(h): return h[0]) == [0, 1, 1] and hits.all(func(h): return h[1] and h[2]), "pamięć podręczna siatek %s" % [hits])
	for f in DirAccess.get_files_at(nav.disk_cache):
		DirAccess.remove_absolute(nav.disk_cache.path_join(f))
	DirAccess.remove_absolute(nav.disk_cache)
	nav.disk_cache = ""

	# wypieki ograniczone do max_running naraz (wolny wątek puli dla zadań Jolt), reszta w kolejce w kolejności;
	# komórka zwolniona przed startem wypieku nie jest wypiekana
	_check(nav.max_running == 1, "domyślnie jeden wypiek naraz (OpenMW: async nav mesh updater threads = 1)")
	nav.max_running = 1
	var qk := ["int:q1", "int:q2", "int:q3"]
	for k in qk:
		var c := _cell(k)
		_slab(c, Vector3(0, 0, -8), Vector3(800, 800, 16))
		nav.bake_cell(k, c)
	for i in 200:                                  # skróty wejścia (pamięć podręczna) liczone w wątku, potem kolejka
		if nav._merges.is_empty():
			break
		if nav._merges.all(func(x): return WorkerThreadPool.is_task_completed(int(x[0]))):
			nav.tick()
		OS.delay_msec(5)
	_check(nav.running == 1 and nav._queue.size() == 2, "jeden wypiek w toku, dwa w kolejce (%d, %d)" % [nav.running, nav._queue.size()])
	nav.clear_cell("int:q3")
	var max_seen := 0
	var done := false
	for i in 900:
		await physics_frame
		if nav != null:
			nav.tick()                     # w grze: main._update co klatkę
		max_seen = maxi(max_seen, nav.running)
		if nav.has_cell("int:q1") and nav.has_cell("int:q2") and nav.running == 0:
			done = true
			break
	_check(done and max_seen <= 1, "kolejka wypieków: q1, q2 gotowe, najwyżej 1 naraz (%s, %d)" % [done, max_seen])
	_check(not nav.has_cell("int:q3") and nav._queue.is_empty(), "zwolniona przed startem – bez wypieku")

	nav.clear_all()
	print("RESULT ", JSON.stringify({"failures": fails, "bakes": nav.bakes}))
	quit(0 if fails.is_empty() else 1)
