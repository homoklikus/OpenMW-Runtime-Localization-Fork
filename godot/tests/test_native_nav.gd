extends SceneTree
## Etap 12: MWNavMap (mw_native) wobec NavigationServer3D Godota – losowe mapy z regionów, połączeń i warstw: ta sama droga;
## cel nieosiągalny przy limicie 4096 wielokątów (błąd „Invalid navigation index” Godota) – droga do osiągalnego miejsca.

const N := 12
var fails := []
var checks := 0
var rng := RandomNumberGenerator.new()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails.append(what)
		print("FAIL: ", what)

func _init() -> void:
	_run.call_deferred()

func _grid(ox: float, oz: float, dens: float, lv: float, n := N) -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	var v := PackedVector3Array()
	for z in n + 1:
		for x in n + 1:
			v.append(Vector3(ox + x, lv + sin((ox + x) * 0.7) * 0.3, oz + z))
	nm.vertices = v
	for z in n:
		for x in n:
			if rng.randf() < dens:
				var a := z * (n + 1) + x
				nm.add_polygon(PackedInt32Array([a, a + 1, a + n + 2, a + n + 1]))
	return nm

func _server_map() -> RID:
	var m := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(m, false)
	NavigationServer3D.map_set_up(m, Vector3.UP)
	NavigationServer3D.map_set_cell_size(m, 0.1)
	NavigationServer3D.map_set_cell_height(m, 0.1)
	NavigationServer3D.map_set_active(m, true)
	return m

func _data(nm: NavigationMesh) -> MWNavMeshData:
	var d := MWNavMeshData.new()
	d.build(nm)
	return d

static func _length(p: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, p.size()):
		s += p[i].distance_to(p[i - 1])
	return s

func _random_map(sd: int) -> void:
	rng.seed = sd
	var m := _server_map()
	var nat := MWNavMap.new()
	nat.set_edge_margin(NavigationServer3D.map_get_edge_connection_margin(m))
	nat.set_link_radius(NavigationServer3D.map_get_link_connection_radius(m))
	nat.set_costs(PackedFloat32Array([1.0, 1.0, 2.0, 1.0]))
	var regs := []
	var rids := []
	for i in 14:
		var gx := (i % 4) * N
		var gz := (i / 4) * N
		var lv := 0.0 if rng.randf() < 0.8 else 3.0
		var nm := _grid(gx + (0.05 if rng.randf() < 0.3 else 0.0), gz, rng.randf_range(0.55, 0.97), lv)
		var lay := 1 << (1 if rng.randf() < 0.2 else 0)
		var edges := rng.randf() < 0.5
		var r := NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(r, false)
		NavigationServer3D.region_set_map(r, m)
		NavigationServer3D.region_set_navigation_layers(r, lay)
		NavigationServer3D.region_set_use_edge_connections(r, edges)
		NavigationServer3D.region_set_navigation_mesh(r, nm)
		regs.append(nat.add_region(_data(nm), lay, edges))
		rids.append(r)
	for i in 25:
		var a := Vector3(rng.randf() * 4 * N, rng.randi_range(0, 1) * 3.0, rng.randf() * 4 * N)
		var b := Vector3(rng.randf() * 4 * N, rng.randi_range(0, 1) * 3.0, rng.randf() * 4 * N)
		var bi := rng.randf() < 0.4
		var lay2: int = [4, 8][rng.randi() % 2]
		var l := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(l, m)
		NavigationServer3D.link_set_start_position(l, a)
		NavigationServer3D.link_set_end_position(l, b)
		NavigationServer3D.link_set_bidirectional(l, bi)
		NavigationServer3D.link_set_navigation_layers(l, lay2)
		NavigationServer3D.link_set_travel_cost(l, 2.0 if lay2 == 4 else 1.0)
		nat.add_link(a, b, bi, lay2)
		rids.append(l)
	# usunięty i dodany region – aktualizacja w miejscu
	NavigationServer3D.free_rid(rids[2])
	nat.remove(regs[2])
	rids.remove_at(2)
	NavigationServer3D.map_force_update(m)
	var same := 0
	var close := 0
	var worse := []
	var total := 400
	for k in total:
		var a := Vector3(rng.randf() * 4 * N, rng.randf() * 5.0, rng.randf() * 4 * N)
		var b := Vector3(rng.randf() * 4 * N, rng.randf() * 5.0, rng.randf() * 4 * N)
		var lay3: int = [15, 11, 3, 1, 13][rng.randi() % 5]
		var p := NavigationServer3D.map_get_path(m, a, b, true, lay3)
		var q := nat.find_path(a, b, lay3)
		if p == q:
			same += 1
		elif p.size() > 0 and q.size() > 0 and p[-1].distance_to(q[-1]) < 0.01 and p[0].distance_to(q[0]) < 0.01 \
				and absf(_length(p) - _length(q)) < 0.02 * maxf(1.0, _length(p)):
			close += 1
		else:
			worse.append([a, b, lay3, p.size(), q.size(), _length(p), _length(q)])
	check(worse.size() <= total / 100, "mapa %d: te same drogi (%d identycznych, %d równoważnych, inne: %s)" % [sd, same, close, worse.slice(0, 3)])
	check(same >= total * 9 / 10, "mapa %d: co najmniej 90 %% dróg identycznych (%d/%d)" % [sd, same, total])
	var cp := 0
	for k in 200:
		var c := Vector3(rng.randf_range(-5, 5 * N), rng.randf_range(-3, 8), rng.randf_range(-5, 5 * N))
		if nat.closest_point(c).distance_to(c) <= NavigationServer3D.map_get_closest_point(m, c).distance_to(c) + 0.001:
			cp += 1
	check(cp == 200, "najbliższy punkt mapy nie dalej niż w Godocie (%d/200)" % cp)
	for r in rids:
		NavigationServer3D.free_rid(r)
	NavigationServer3D.free_rid(m)

## Serpentyna i cel na odłączonej wyspie: pierwszy przebieg A* obejmuje 3727 wielokątów, drugi musi przejść ponad 1200.
func _limit() -> void:
	const K := 70
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	var v := PackedVector3Array()
	for z in K + 1:
		for x in K + 1:
			v.append(Vector3(x, 0, z))
	nm.vertices = v
	for z in K:
		for x in K:
			if x % 4 == 3 and z != (0 if (x / 4) % 2 else K - 1):
				continue
			var a := z * (K + 1) + x
			nm.add_polygon(PackedInt32Array([a, a + 1, a + K + 2, a + K + 1]))
	rng.seed = 5
	var isle := _grid(K + 10.0, 0.0, 1.0, 0.0, 1)
	var nat := MWNavMap.new()
	nat.add_region(_data(nm), 1, false)
	nat.add_region(_data(isle), 1, false)
	var q := nat.find_path(Vector3(0.5, 0, 0.5), Vector3(K + 10.5, 0, 0.5), 1)
	check(q.size() > 500 and q[-1].distance_to(Vector3(K, 0, 0.5)) < 1.5, "cel nieosiągalny: droga do najbliższego osiągalnego miejsca (%d punktów, koniec %s)" % [q.size(), q[-1] if q.size() else null])
	var st: Dictionary = nat.stats()
	check(int(st.unreachable) == 1 and int(st.polygons_visited) > 4096, "oba przebiegi razem ponad limit jednego (%s)" % [st])
	check(nat.find_path(Vector3.ZERO, Vector3.ONE, 2).is_empty(), "warstwa bez regionów – brak drogi")

func _speed() -> void:
	rng.seed = 9
	var nat := MWNavMap.new()
	var polys := 0
	var t := Time.get_ticks_usec()
	for i in 25:
		var nm := _grid((i % 5) * 60.0, (i / 5) * 60.0, 0.95, 0.0, 60)
		var d := _data(nm)
		polys += d.polygon_count()
		nat.add_region(d, 1, false)
	var built := (Time.get_ticks_usec() - t) / 1000.0
	nat.find_path(Vector3.ZERO, Vector3.ONE, 1)
	t = Time.get_ticks_usec()
	for i in 200:
		var a := Vector3(rng.randf() * 300, 0, rng.randf() * 300)
		nat.find_path(a, a + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20)), 1)
	print("NATIVE_NAV wielokątów %d, budowa %.1f ms, pytanie %.1f µs" % [polys, built, (Time.get_ticks_usec() - t) / 200.0])

func _run() -> void:
	for s in 6:
		_random_map(100 + s)
	_limit()
	_speed()
	print("RESULT ", JSON.stringify({"checks": checks, "failures": fails, "test": "native_nav"}))
	quit(0 if fails.is_empty() else 1)
