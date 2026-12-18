extends RefCounted
## Siatka nawigacji (navmesh) jak DetourNavigator w OpenMW (components/detournavigator): dla każdej wczytanej
## komórki wypiekana w tle z kolizji świata (bez aktorów i drzwi – NPC otwierają drzwi), parametry agenta
## i rastra z [Navigator] OpenMW (rozmiar komórki 0,2 × 34 j., wysokość stopnia 34 j., nachylenie 46°,
## maks. krawędź 12, błąd uproszczenia 1,3, próbkowanie 6/1, regiony 64/400, 6 wierzchołków na wielokąt).
## Zapytanie o drogę jak findPath: Success / PartialPath (koniec nie osiąga celu) / NavMeshNotFound (komórka
## jeszcze bez siatki) – wtedy AI używa siatki ścieżek (PathFinder::buildPath).

const UNITS := MWCoords.UNITS_PER_METER
const RECAST_SCALE := 1.0 / 34.0                 # recast scale factor
const CELL_SIZE := 0.2 / RECAST_SCALE           # 6,8 j.
const STEP_UP := 34.0                            # Constants::sStepSizeUp
const MAX_SLOPE := 46.0                          # sMaxSlope
# World::getPathfindingAgentBounds: w świecie zewnętrznym zawsze [Game] default actor pathfind half extents
# (29,28 × 28,48 × 66,5 j.), we wnętrzu półwymiary aktora – dla zwykłego NPC te same. getAgentRadius dla
# CollisionShapeType::Aabb: max(x, y) × √2 = 41,4 j.; wysokość 2 × 66,5 j. (recast: zaokrąglenie w górę do komórek)
const PATHFIND_HALF := Vector3(29.27999496459961, 28.479997634887695, 66.5)
const AGENT_RADIUS := 29.27999496459961 * 1.41421356 / UNITS
const AGENT_HEIGHT := 2.0 * 66.5 / UNITS
# Obszar wody (makenavmesh.cpp: rasterizeTriangles(water) – prostokąt komórki na poziomie pływania
# getSwimLevel = poziom wody − mSwimHeightScale (0) × połowa wysokości − połowa wysokości, AreaType_water).
# Wielokąty na tej płaszczyźnie (bez podłoża w zasięgu stopnia pod nimi) trafiają do osobnego regionu
# z warstwą LAYER_WATER; podłoże – LAYER_GROUND. Zapytanie o drogę z warstwami jak Flag_walk / Flag_swim.
const LAYER_GROUND := 1
const LAYER_WATER := 2
# Drzwi bez teleportu (scene.cpp, NavigatorImpl::addObject(DoorShapes)): bryła zamkniętych drzwi jest przeszkodą
# siatki, a przejście daje dwukierunkowe połączenie poza siatką (AreaType_door, Flag_openDoor) między punktami
# iMaxActivateDist / 2 przed i za drzwiami (oś najcieńszego wymiaru bryły, rzut w dół na podłoże).
const LAYER_DOOR := 4
const AGENT_HALF_Z := 66.5                       # połowa wysokości aktora (j.) – prostopadłościan NPC

var main
var regions := {}             # klucz komórki → RID regionu (podłoże)
var water_regions := {}       # klucz komórki → RID regionu obszaru wody (LAYER_WATER)
var rim_regions := {}         # klucz komórki → [RID] regionów brzegowych (wielokąty przy krawędzi komórki świata)
var door_links := {}          # klucz komórki → [RID połączeń drzwi]
var pending := {}             # klucz → true (wypiekanie w toku)
var ready_iter := {}          # klucz → numer iteracji mapy, od którego region może być w niej widoczny
var probe := {}               # klucz → punkt (Godot) wielokąta regionu – sprawdzenie, czy mapa już go zna
var ready_ok := {}            # klucz → true: region potwierdzony w mapie
var enabled := true
var bakes := 0                # liczba ukończonych (testy, diagnostyka)
## Wypieki w toku w puli wątków i kolejka czekających. Wypiek zajmuje wątek wysokiego priorytetu na cały czas
## (NavMeshGenerator3D); gdy zajęte były wszystkie, zadania Jolt (JoltJobSystem – ta sama pula) czekały, pula 2048
## zadań fizyki się wyczerpywała i krok fizyki stał do końca wypieków („Jolt Physics job system exceeded the maximum
## number of jobs”, 2026-12-15). Co najmniej jeden wątek zostaje wolny dla fizyki.
## Etap 10 § 20: jak [Navigator] async nav mesh updater threads = 1 w OpenMW – jeden wypiek naraz. Przy
## (liczba rdzeni − 1) wypiekach po wczytaniu 9 komórek fizyka (Jolt) i reszta klatki czekały na wątki puli
## przez kilka–kilkanaście sekund (15–40 FPS po wejściu do wnętrza, krok fizyki 9 ms; profil wczytywania).
var max_running := 1
var running := 0
var _queue: Array = []           # [klucz, NavigationMesh, źródło, swim_y, łącza] – w kolejności zleceń
var _maps := {}               # przestrzeń świata → RID mapy nawigacji

func _init(game_main) -> void:
	main = game_main

## Przestrzeń świata komórki (jak osobny Navigator na worldspace w OpenMW): wszystkie komórki zewnętrzne dzielą
## jedną mapę, każde wnętrze ma własną – zapytanie o drogę w świecie nie trafia na wielokąty wnętrza (wnętrza
## leżą w Godocie przy początku układu, zewnętrze tysiące jednostek dalej), także zanim zwolniony region zniknie.
static func worldspace(key: String) -> String:
	return key if key.begins_with("int:") else "ext"

func _map_for(key: String) -> RID:
	var ws := worldspace(key)
	if ws == "ext":
		return main.get_world_3d().navigation_map
	if not _maps.has(ws):
		var m := NavigationServer3D.map_create()
		NavigationServer3D.map_set_up(m, Vector3.UP)
		NavigationServer3D.map_set_active(m, true)
		_maps[ws] = m
	return _maps[ws]

func _map() -> RID:
	return main.get_world_3d().navigation_map

func _navmesh() -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.cell_size = CELL_SIZE / UNITS
	nm.cell_height = CELL_SIZE / UNITS
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = STEP_UP / UNITS
	nm.agent_max_slope = MAX_SLOPE
	nm.edge_max_length = 12.0 * nm.cell_size
	nm.edge_max_error = 1.3
	nm.region_min_size = 8.0                     # 64 komórki (Godot podnosi do kwadratu)
	nm.region_merge_size = 20.0                  # 400
	nm.detail_sample_distance = 6.0
	nm.detail_sample_max_error = 1.0
	nm.vertices_per_polygon = 6
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = MWCoords.MASK_WORLD      # bez obiektów NC (VisualOnly/CameraOnly)
	return nm

func _group(key: String) -> String:
	return "mw_nav_" + key.md5_text().substr(0, 12)

## Kolizje do wypieku: ciała statyczne bez drzwi i aktorów. Komórka zewnętrzna dostaje też kolizje wczytanych
## sąsiadów zachodzące na jej kwadrat (np. kadłub statku z komórki obok) – jak kafelki DetourNavigator, które
## zbierają wszystkie obiekty świata nachodzące na kafelek, niezależnie od komórki referencji.
func _tag(key: String, roots: Array) -> int:
	var g := _group(key)
	var count := 0
	var area := _ext_area(key)
	for root in roots:
		for b in (root as Node).find_children("*", "StaticBody3D", true, false):
			var ref := MWTravel.ref_of(b)
			if ref != null:
				if ref.has_meta("mw_actor"):
					continue
			# teren sąsiada zawsze (jego początek leży w rogu komórki – od zachodu i południa poza zasięgiem),
			# inne obiekty – gdy punkt odniesienia blisko kwadratu komórki
			if root != roots[0] and area.size != Vector3.ZERO and not area.has_point(b.global_position) \
					and not String(b.get_parent().name).begins_with("Terrain_"):
				continue
			b.add_to_group(g)
			count += 1
	return count

## Kwadrat komórki zewnętrznej (Godot) poszerzony o NEIGHBOR_REACH: obiekty sąsiadów z punktem odniesienia w tym
## obszarze mogą zachodzić na komórkę (duże modele – statki, mury). Pusty dla wnętrz.
const NEIGHBOR_REACH := 2048.0

func _ext_area(key: String) -> AABB:
	if key.begins_with("int:"):
		return AABB()
	var g := key.substr(4).split(",")
	if g.size() != 2:
		return AABB()
	var x0 := float(g[0]) * 8192.0 - NEIGHBOR_REACH
	var y0 := float(g[1]) * 8192.0 - NEIGHBOR_REACH
	var w := 8192.0 + 2.0 * NEIGHBOR_REACH
	var a := MWCoords.mw_to_godot(Vector3(x0, y0 + w, -20000.0))
	var b := MWCoords.mw_to_godot(Vector3(x0 + w, y0, 20000.0))
	return AABB(Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), (b - a).abs())

## Wczytane komórki zewnętrzne sąsiadujące z kluczem (siatka 3 × 3).
func _neighbors(key: String) -> Array:
	var out := []
	if key.begins_with("int:") or main.get("loaded") == null:
		return out
	var g := key.substr(4).split(",")
	if g.size() != 2:
		return out
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var k := "ext:%d,%d" % [int(g[0]) + dx, int(g[1]) + dy]
			if main.loaded.has(k) and is_instance_valid(main.loaded[k]):
				out.append(k)
	return out

## Wypiek w tle dla wczytanej komórki (wywołuje main._load). Nowa komórka zewnętrzna zmienia też geometrię
## kwadratów sąsiadów (jej obiekty mogą na nie zachodzić) – ich siatki są wypiekane ponownie.
## Seria wczytań (Scene::changeCellGrid – kilka komórek naraz): wypiek każdej komórki (nowej i sąsiedniej do nowej)
## raz, po wczytaniu całej serii – zamiast wypieku nowej komórki z niepełnymi sąsiadami i ponownego wypieku
## sąsiadów po każdej kolejnej (do kilkunastu odczytów geometrii na serię; profil wczytywania § 20).
var _batch = null             # null albo klucz → true (komórki do wypieku po serii)

func begin_batch() -> void:
	_batch = {}

func end_batch() -> void:
	var keys: Dictionary = _batch if _batch != null else {}
	_batch = null
	for k in keys:
		if main.loaded.has(k):
			bake_cell(k, main.loaded[k], false)

func bake_cell(key: String, root: Node3D, rebake_neighbors := true) -> void:
	if not enabled or root == null:
		return
	if rebake_neighbors:
		clear_cell(key)                      # nowa komórka; ponowny wypiek sąsiada zostawia starą siatkę do końca
	if _batch != null and rebake_neighbors:
		_batch[key] = true
		for k in _neighbors(key):
			if regions.has(k) or pending.has(k):
				_batch[k] = true
		return
	var roots: Array = [root]
	for k in _neighbors(key):
		roots.append(main.loaded[k])
	if _tag(key, roots) == 0:
		return
	var nm := _navmesh()
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = _group(key)
	if not key.begins_with("int:"):
		# komórka zewnętrzna: tylko jej kwadrat (z marginesem na łączenie krawędzi sąsiednich siatek)
		var g := key.substr(4).split(",")
		if g.size() == 2:
			var x0 := float(g[0]) * 8192.0
			var y0 := float(g[1]) * 8192.0
			var a := MWCoords.mw_to_godot(Vector3(x0, y0 + 8192.0, -20000.0))
			var b := MWCoords.mw_to_godot(Vector3(x0 + 8192.0, y0, 20000.0))
			nm.border_size = 16.0 * nm.cell_size
			# obszar wypieku = kwadrat komórki + ramka border_size z geometrią sąsiadów; recast odcina ramkę, więc
			# siatka kończy się na krawędzi komórki bez erozji o promień agenta i styka się z siatką sąsiada
			var bb := AABB(Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), (b - a).abs())
			nm.filter_baking_aabb = bb.grow(nm.border_size)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, main if roots.size() > 1 else root)
	var swim_y := _add_water(key, nm, src, root)
	var links := _door_link_points(root)
	pending[key] = [nm, src]                  # zasoby muszą żyć do końca wypieku w tle
	_queue.append([key, nm, src, swim_y, links])
	_start_queued()
	if rebake_neighbors:
		for k in _neighbors(key):
			if regions.has(k) or pending.has(k):
				bake_cell(k, main.loaded[k], false)

## Płaszczyzna wody do wypieku (Godot y poziomu pływania) albo NAN, gdy komórka bez wody: prostokąt
## obejmujący obszar wypieku (komórka zewnętrzna z marginesem; wnętrze – granice geometrii), obie strony.
func _add_water(key: String, nm: NavigationMesh, src: NavigationMeshSourceGeometryData3D, root: Node3D) -> float:
	if main == null or main.get("db") == null:
		return NAN
	var c: Dictionary = main.db.get_cell(key)
	var interior := key.begins_with("int:")
	if interior and not bool(c.get("has_water", false)):
		return NAN
	var wl_mw := MWCellBuilder.water_height_m(c) * UNITS if not c.is_empty() else -1.0
	var swim_y := (wl_mw - AGENT_HALF_Z) / UNITS
	var box: AABB = nm.filter_baking_aabb
	if box.size != Vector3.ZERO and nm.border_size > 0.0:
		box = box.grow(-nm.border_size)          # kwadrat komórki (bez ramki sąsiadów – tam woda z ich siatek)
	if box.size == Vector3.ZERO:
		box = src.get_bounds()
		if box.size == Vector3.ZERO:
			return NAN
		box = box.grow(1.0)
	var a := Vector3(box.position.x, swim_y, box.position.z)
	var b := Vector3(box.end.x, swim_y, box.position.z)
	var cc := Vector3(box.end.x, swim_y, box.end.z)
	var d := Vector3(box.position.x, swim_y, box.end.z)
	src.add_faces(PackedVector3Array([a, b, cc, a, cc, d, a, cc, b, a, d, cc]), Transform3D.IDENTITY)
	return swim_y

## Wielokąty siatki na płaszczyźnie wody bez podłoża w zasięgu stopnia pod nimi (Recast łączy przęsła
## w zasięgu stopnia z obszarem podłoża) – obszar wody. Zwraca [indeksy podłoża, indeksy wody].
func _split_water(nm: NavigationMesh, swim_y: float) -> Array:
	var ground := []
	var water := []
	var verts := nm.get_vertices()
	var space: PhysicsDirectSpaceState3D = null
	if main != null and main.is_inside_tree():
		space = main.get_world_3d().direct_space_state
	var climb := STEP_UP / UNITS
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		var cen := Vector3.ZERO
		var on_plane := true
		for vi in poly:
			cen += verts[vi]
			if absf(verts[vi].y - swim_y) > nm.cell_height * 2.0 + 0.02:
				on_plane = false
		cen /= maxf(1.0, poly.size())
		# wielokąt na płaszczyźnie albo przechodzący z płycizny na płaszczyznę (środek w zasięgu stopnia od niej)
		var is_water := on_plane or absf(cen.y - swim_y) <= climb
		if is_water and space != null:
			var q := PhysicsRayQueryParameters3D.create(cen + Vector3(0, 0.05, 0), cen - Vector3(0, climb, 0))
			q.collision_mask = MWCoords.MASK_WORLD
			if not space.intersect_ray(q).is_empty():
				is_water = false                         # podłoże tuż pod płaszczyzną – Recast: obszar podłoża
		(water if is_water else ground).append(i)
	return [ground, water]

func _region(m: RID, layers: int, mesh: NavigationMesh, edge_connections: bool) -> RID:
	var r := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(r, m)
	NavigationServer3D.region_set_navigation_layers(r, layers)
	NavigationServer3D.region_set_use_edge_connections(r, edge_connections)
	NavigationServer3D.region_set_navigation_mesh(r, mesh)
	return r

func _free_rims(key: String) -> void:
	for rr in rim_regions.get(key, []):
		NavigationServer3D.free_rid(rr)
	rim_regions.erase(key)

## Kwadrat komórki świata (Godot; obszar wypieku bez ramki border_size); pusty dla wnętrz.
static func _cell_square(nm: NavigationMesh) -> AABB:
	var box: AABB = nm.filter_baking_aabb
	if box.size == Vector3.ZERO or nm.border_size <= 0.0:
		return AABB()
	return box.grow(-nm.border_size)

## [wewnętrzne, brzegowe]: brzegowy wielokąt ma wierzchołek w odległości ≤ 2 komórek wypieku od krawędzi kwadratu.
static func _rim_split(nm: NavigationMesh, polys: Array, square: AABB) -> Array:
	if square.size == Vector3.ZERO:
		return [polys, []]
	var inner := []
	var rim := []
	var verts := nm.get_vertices()
	var eps := 2.0 * nm.cell_size
	var x0 := square.position.x
	var x1 := square.end.x
	var z0 := square.position.z
	var z1 := square.end.z
	for i in polys:
		var on_rim := false
		for vi in nm.get_polygon(i):
			var v: Vector3 = verts[vi]
			if v.x - x0 <= eps or x1 - v.x <= eps or v.z - z0 <= eps or z1 - v.z <= eps:
				on_rim = true
				break
		if on_rim:
			rim.append(i)
		else:
			inner.append(i)
	return [inner, rim]

static func _sub_mesh(nm: NavigationMesh, polys: Array) -> NavigationMesh:
	var out := nm.duplicate() as NavigationMesh
	out.clear_polygons()
	for i in polys:
		out.add_polygon(nm.get_polygon(i))
	return out

## Punkty połączeń drzwi komórki (Godot): [[początek, koniec], …] – jak scene.cpp: środek AABB bryły drzwi
## (układ drzwi), ± iMaxActivateDist / 2 wzdłuż krótszej osi poziomej, położenie drzwi zamkniętych (obrót z danych),
## promień w dół (1000 j.) do świata i terenu bez samych drzwi.
func _door_link_points(root: Node3D) -> Array:
	var out := []
	if main == null or main.get("db") == null or main.get("doors") == null or main.doors == null:
		return out
	var refs := root.get_node_or_null("Refs")
	if refs == null:
		return out
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state if root.is_inside_tree() else null
	var half := float(main.ai._gmst("iMaxActivateDist", 192)) * 0.5 if main.get("ai") != null and main.ai != null else 96.0
	for n in refs.get_children():
		if not (n is Node3D) or String(main.db.get_object(String(n.get_meta("mw_base", ""))).get("type", "")) != "DOOR":
			continue
		var sid := String(n.get_meta("mw_sid", ""))
		var br: Dictionary = main.base_ref(sid)
		var ex = br.get("extra", {})
		if ex is Dictionary and (ex as Dictionary).get("door_dest") is Dictionary:
			continue                                  # drzwi z teleportem – zwykła przeszkoda
		var inv := (n as Node3D).global_transform.affine_inverse()
		var box := AABB()
		var first := true
		var bodies: Array[RID] = []
		for c in (n as Node).find_children("*", "CollisionShape3D", true, false):
			var cs := c as CollisionShape3D
			if cs.shape == null or cs.shape.get_debug_mesh() == null:
				continue
			var bb: AABB = (inv * cs.global_transform) * cs.shape.get_debug_mesh().get_aabb()
			box = bb if first else box.merge(bb)
			first = false
			var body := cs.get_parent()
			if body is CollisionObject3D:
				bodies.append((body as CollisionObject3D).get_rid())
		if first:
			continue
		var center := box.get_center()
		# MW x ↔ Godot x, MW y ↔ Godot −z
		var tp := Vector3(half / UNITS, 0, 0) if box.size.x < box.size.z else Vector3(0, 0, half / UNITS)
		var s := (n as Node3D).global_transform.basis.get_scale()
		var closed := Transform3D(MWCoords.mw_rot_to_basis(main.doors.base_rot(sid)).scaled(s), (n as Node3D).global_position)
		var pts := []
		for q in [closed * (center + tp), closed * (center - tp)]:
			var p: Vector3 = q
			if space != null:
				var rq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 1000.0 / UNITS, 0))
				rq.collision_mask = MWCoords.MASK_WORLD
				rq.exclude = bodies
				var hit := space.intersect_ray(rq)
				if not hit.is_empty():
					p = hit.position
			pts.append(p)
		out.append(pts)
	return out

func _free_links(key: String) -> void:
	for l in door_links.get(key, []):
		NavigationServer3D.free_rid(l)
	door_links.erase(key)

## Drzwi skończyły ruch (World::rotateDoor → aktualizacja obiektu nawigatora): ponowny wypiek komórki drzwi.
func door_moved(n: Node) -> void:
	if main == null or not enabled:
		return
	for key in main.loaded:
		var root: Node = main.loaded[key]
		if root != null and root.is_ancestor_of(n) and (regions.has(key) or pending.has(key)):
			bake_cell(key, root, false)
			return

func _start_queued() -> void:
	while running < max_running and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		if not pending.has(q[0]) or pending[q[0]][0] != q[1]:
			continue                                 # zwolniona albo zlecona od nowa przed startem
		running += 1
		NavigationServer3D.bake_from_source_geometry_data_async(q[1], q[2], _bake_done.bind(q[0], q[1], q[3], q[4]))

func _bake_done(key: String, nm: NavigationMesh, swim_y := NAN, links := []) -> void:
	running = maxi(0, running - 1)
	_baked(key, nm, swim_y, links)
	_start_queued()

func _baked(key: String, nm: NavigationMesh, swim_y := NAN, links := []) -> void:
	if not pending.has(key) or pending[key][0] != nm:
		return                                   # komórka zwolniona albo wypiekana od nowa
	pending.erase(key)
	var m := _map_for(key)
	if regions.has(key):
		NavigationServer3D.free_rid(regions[key])
	if water_regions.has(key):
		NavigationServer3D.free_rid(water_regions[key])
		water_regions.erase(key)
	NavigationServer3D.map_set_cell_size(m, nm.cell_size)
	NavigationServer3D.map_set_cell_height(m, nm.cell_height)
	_free_rims(key)
	var ground_idx: Array = range(nm.get_polygon_count())
	var water_idx: Array = []
	if not is_nan(swim_y):
		var parts := _split_water(nm, swim_y)
		ground_idx = parts[0]
		water_idx = parts[1]
	# Łączenie wolnych krawędzi w promieniu (edge connections) porównuje w Godocie każdą wolną krawędź mapy z każdą
	# (O(n²)); w mapie świata wolne są też wszystkie krawędzie wokół przeszkód – synchronizacja trwała 25–100 s.
	# Potrzebne jest tylko na styku komórek: wielokąty przy krawędzi komórki świata trafiają do regionów brzegowych
	# (z łączeniem), reszta do regionów wewnętrznych (bez); oba z jednego wypieku łączą się wspólnymi krawędziami.
	var square := _cell_square(nm)
	var ground_parts := _rim_split(nm, ground_idx, square)
	var water_parts := _rim_split(nm, water_idx, square)
	var rims := []
	if not (water_idx as Array).is_empty():
		var wr := _region(m, LAYER_WATER, _sub_mesh(nm, water_parts[0]), false)
		water_regions[key] = wr
		if not (water_parts[1] as Array).is_empty():
			rims.append(_region(m, LAYER_WATER, _sub_mesh(nm, water_parts[1]), true))
	var ground_nm := _sub_mesh(nm, ground_parts[0] if not (ground_parts[0] as Array).is_empty() else ground_parts[1])
	var r := _region(m, LAYER_GROUND, ground_nm, (ground_parts[0] as Array).is_empty() and square.size != Vector3.ZERO)
	if not (ground_parts[0] as Array).is_empty() and not (ground_parts[1] as Array).is_empty():
		rims.append(_region(m, LAYER_GROUND, _sub_mesh(nm, ground_parts[1]), true))
	rim_regions[key] = rims
	regions[key] = r
	_free_links(key)
	var lst := []
	for pr in links:
		var l := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(l, m)
		NavigationServer3D.link_set_start_position(l, pr[0])
		NavigationServer3D.link_set_end_position(l, pr[1])
		NavigationServer3D.link_set_bidirectional(l, true)
		NavigationServer3D.link_set_navigation_layers(l, LAYER_DOOR)
		lst.append(l)
	door_links[key] = lst
	# region staje się widoczny w zapytaniach dopiero po synchronizacji mapy; przy asynchronicznych iteracjach
	# (navigation/3d/use_async_iterations, domyślnie włączone) budowa trwająca w chwili zmiany kończy się
	# iteracją bez regionu – pewna jest dopiero druga kolejna (test_navmesh)
	# – wielokąt regionu w mapie (najbliższy punkt należy do regionu) albo dwie iteracje (wcześniejsza reguła);
	# synchronizacja dużej mapy świata trwa sekundy, więc kolejna iteracja może nie nadejść bez dalszych zmian
	ready_iter[key] = NavigationServer3D.map_get_iteration_id(m) + 1
	ready_ok.erase(key)
	probe.erase(key)
	var pv := ground_nm.get_vertices()
	if ground_nm.get_polygon_count() > 0 and pv.size() > 0:
		var poly := ground_nm.get_polygon(0)
		var c := Vector3.ZERO
		for i in poly:
			c += pv[i]
		probe[key] = c / float(poly.size())
	bakes += 1

func clear_cell(key: String) -> void:
	_free_rims(key)
	pending.erase(key)
	ready_iter.erase(key)
	ready_ok.erase(key)
	probe.erase(key)
	if regions.has(key):
		NavigationServer3D.free_rid(regions[key])
		regions.erase(key)
	if water_regions.has(key):
		NavigationServer3D.free_rid(water_regions[key])
		water_regions.erase(key)
	_free_links(key)

func clear_all() -> void:
	var keys := {}
	for d in [regions, water_regions, rim_regions, door_links]:
		for k in d:
			keys[k] = true
	for k in keys:
		clear_cell(k)
	pending.clear()
	_queue.clear()
	for ws in _maps:
		NavigationServer3D.free_rid(_maps[ws])
	_maps.clear()

func has_cell(key: String) -> bool:
	if not regions.has(key):
		return false
	if ready_ok.has(key):
		return true
	var m := _map_for(key)
	var it := NavigationServer3D.map_get_iteration_id(m)
	var need := int(ready_iter.get(key, 0))
	if it < need:
		return false
	if it >= need + 1 or not probe.has(key) \
			or NavigationServer3D.map_get_closest_point_owner(m, probe[key]) == regions[key]:
		ready_ok[key] = true
		return true
	return false

## findPath (punkty MW): {"status": "ok" | "partial" | "not_found", "path": [Vector3]}.
func find_path(cell_key: String, from_mw: Vector3, to_mw: Vector3, layers := 0xFFFFFFFF) -> Dictionary:
	# NavMeshNotFound: komórka bez siatki albo region jeszcze niezsynchronizowany z mapą (świeży wypiek / wymiana)
	if not enabled or not has_cell(cell_key):
		return {"status": "not_found", "path": []}
	var m := _map_for(cell_key)
	if NavigationServer3D.map_get_iteration_id(m) == 0:
		return {"status": "not_found", "path": []}
	var pts := NavigationServer3D.map_get_path(m, MWCoords.mw_to_godot(from_mw), MWCoords.mw_to_godot(to_mw), true, layers)
	if pts.is_empty():
		return {"status": "partial", "path": []}
	var out: Array = []
	for p in pts:
		out.append(MWCoords.godot_to_mw(p))
	var last: Vector3 = out.back()
	var horiz := Vector2(last.x - to_mw.x, last.y - to_mw.y).length()
	var partial := horiz > 32.0 or absf(last.z - to_mw.z) > AGENT_HEIGHT * UNITS
	return {"status": "partial" if partial else "ok", "path": out}

## IsValidShortcut: odcinek bez załamań po siatce (droga z dwóch punktów kończąca się w celu).
func valid_shortcut(cell_key: String, a: Vector3, b: Vector3) -> bool:
	var r := find_path(cell_key, a, b)
	return String(r.status) == "ok" and (r.path as Array).size() <= 2
