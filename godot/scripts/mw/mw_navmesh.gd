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
# Siatka ścieżek komórki (NavigatorImpl::addPathgrid): każda krawędź PGRD to jednokierunkowe połączenie poza
# siatką AreaType_pathgrid (Flag_usePathgrid).
const LAYER_PATHGRID := 8
# DetourNavigator::AreaCosts – domyślne koszty obszarów (areatype.hpp): podłoże 1, woda 1, drzwi 2, ścieżki 1
const DEFAULT_COSTS := {"ground": 1.0, "water": 1.0, "door": 2.0, "pathgrid": 1.0}
# Settings::game().mActorCollisionShapeType (domyślnie Aabb) – DetourNavigator::CollisionShapeType
const SHAPE_AABB := 0
const SHAPE_ROTATING_BOX := 1
const SHAPE_CYLINDER := 2

var main
var regions := {}             # klucz komórki → RID regionu (podłoże)
var water_regions := {}       # klucz komórki → RID regionu obszaru wody (LAYER_WATER)
var rim_regions := {}         # klucz komórki → [RID] regionów brzegowych (wielokąty przy krawędzi komórki świata)
var door_links := {}          # klucz komórki → [RID połączeń drzwi]
var pathgrid_links := {}      # klucz komórki → [RID połączeń siatki ścieżek]
var _region_info := {}        # RID regionu → [NavigationMesh, warstwy, łączenie krawędzi, klucz komórki]
var _link_info := {}          # RID połączenia → [początek, koniec, dwukierunkowe, warstwy, klucz komórki]
var generation := 0           # zmiana regionów/połączeń – unieważnia mapy zapytań z kosztami i warianty agenta
var _cost_maps := {}          # "przestrzeń|koszty" → {"map": RID, "gen": int, "rids": [RID]}
var _variants := {}           # "klucz komórki|granice" → {"map", "regions", "links", "state", "nm", "src"}
var pending := {}             # klucz → true (wypiekanie w toku)
var ready_iter := {}          # klucz → numer iteracji mapy, od którego region może być w niej widoczny
var probe := {}               # klucz → punkt (Godot) wielokąta regionu – sprawdzenie, czy mapa już go zna
var ready_ok := {}            # klucz → true: region potwierdzony w mapie
var probe_region := {}        # klucz → RID regionu punktu kontrolnego, gdy inny niż region podłoża (woda)
var enabled := true
var bakes := 0                # liczba ukończonych (testy, diagnostyka)
var bake_count := {}          # klucz komórki → liczba wypieków (debug: NavMeshRenderMode UpdateFrequency)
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

## spread – odczyt geometrii (ok. 9 ms na komórkę, przy przejściu do sąsiedniej 9 komórek naraz) rozłożony po jednej
## komórce na klatkę (tick), od komórki gracza; do tego czasu działają dotychczasowe siatki sąsiadów.
func end_batch(spread := false) -> void:
	var keys: Dictionary = _batch if _batch != null else {}
	_batch = null
	if spread:
		for k in keys:
			_todo[k] = true
		return
	for k in keys:
		if main.loaded.has(k):
			bake_cell(k, main.loaded[k], false)

var _todo := {}               # klucz → true: komórki czekające na odczyt geometrii (end_batch(true))

func tick() -> void:
	if not _saves.is_empty() and WorkerThreadPool.is_task_completed(int(_saves[0])):
		WorkerThreadPool.wait_for_task_completion(int(_saves.pop_front()))
	if not _merges.is_empty():
		_merges_tick()
	if not _finishing.is_empty():
		_finish_tick()
	if _todo.is_empty():
		return
	var key: String = _todo.keys()[0]
	if main.get("player") != null:
		var best := INF
		var g := MWCoords.cell_of(main.player.global_position)
		for k in _todo:
			var c := String(k).substr(4).split(",")
			var d := Vector2(int(c[0]) - g.x, int(c[1]) - g.y).length_squared() if c.size() == 2 else 0.0
			if d < best:
				best = d
				key = k
	if main.loaded.has(key) and is_instance_valid(main.loaded[key]) and not key.begins_with("int:"):
		var t0 := Time.get_ticks_usec()                # odczyt kształtów komórki i sąsiadów po trochu
		for k in [key] + _neighbors(key):
			if not _geo_step(k, main.loaded[k], maxi((GEO_US if not _under_reveal() else 30000) - (Time.get_ticks_usec() - t0), 0)):
				return
	_todo.erase(key)
	if main.loaded.has(key) and is_instance_valid(main.loaded[key]):
		bake_cell(key, main.loaded[key], false)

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
	if not key.begins_with("int:"):
		_bake_exterior(key, root)
		if rebake_neighbors:
			for k in _neighbors(key):
				if regions.has(k) or pending.has(k):
					_bake_exterior(k, main.loaded[k])
		return
	var roots: Array = [root]
	if _tag(key, roots) == 0:
		return
	var nm := _navmesh()
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = _group(key)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, root)
	var swim_y := _add_water(key, nm, src, root)
	var links := _door_link_points(root)
	pending[key] = [nm, src]                  # zasoby muszą żyć do końca wypieku w tle
	_queue_or_cache(key, nm, src, swim_y, links)

## Wypiek z gotowym źródłem: skrót i ewentualny odczyt z dysku w wątku, potem kolejka.
func _queue_or_cache(key: String, nm: NavigationMesh, src: NavigationMeshSourceGeometryData3D, swim_y: float, links: Array) -> void:
	var cached := {}
	var id := WorkerThreadPool.add_task(_merge_geometry.bind([], AABB(), src, NavigationMeshSourceGeometryData3D.new(), nm, cached, disk_cache),
		false, "mw navmesh: hash " + key)
	_merges.append([id, key, nm, src, swim_y, links, cached])

# --- komórki zewnętrzne: geometria kolizji komórki spisana raz, składanie źródła wypieku w wątku ----------------
# Odczyt przez parse_source_geometry_data obejmował przy każdym wypieku komórkę i ośmiu sąsiadów (9–20 ms na wątku
# głównym, po przekroczeniu granicy 6 razy z rzędu). Kształty stoją w miejscu, więc lista (ściany, położenie) komórki
# powstaje raz i służy też sąsiadom; unieważnia ją zmiana referencji (invalidate) i ruch drzwi.

var _geo := {}                # klucz komórki → {"root": id, "list": [[ściany, Transform3D, punkt odniesienia, teren]]}
var _merges: Array = []       # [id zadania, klucz, nm, src, swim_y, łącza]

func invalidate(key: String) -> void:
	_geo.erase(key)

const GEO_US := 2000            # odczyt kształtów na klatkę

## Kształty kolizji świata komórki (bez aktorów); null – kształt inny niż siatka trójkątów (zwykły odczyt Godota).
func _geometry(key: String, root: Node) -> Variant:
	_geo_step(key, root, -1)
	return _geo[key].list

## Dalszy odczyt kształtów i punktów drzwi komórki przez co najwyżej budget µs (−1 – do końca); true – gotowe.
func _geo_step(key: String, root: Node, budget: int) -> bool:
	var e = _geo.get(key)
	if not e is Dictionary or int(e.root) != root.get_instance_id():
		var parts := []
		for c in root.get_children():
			if String(c.name) == "Refs":
				parts.append_array(c.get_children())
			else:
				parts.append(c)
		e = {"root": root.get_instance_id(), "list": [], "links": [], "parts": parts, "i": 0}
		_geo[key] = e
	var parts: Array = e.parts
	var t0 := Time.get_ticks_usec()
	while int(e.i) < parts.size():
		if budget >= 0 and Time.get_ticks_usec() - t0 >= budget:
			return false
		var part = parts[e.i]
		e.i += 1
		if not is_instance_valid(part) or not part.is_inside_tree():
			continue
		if e.list != null:
			if not _part_geometry(part, e.list):
				e.list = null
		_part_door(part, e.links)
	e.parts = []
	e.i = 0
	return true

func _part_geometry(part: Node, out: Array) -> bool:
	var bodies := part.find_children("*", "StaticBody3D", true, false)
	if part is StaticBody3D:
		bodies.push_front(part)
	for b in bodies:
		var body := b as StaticBody3D
		if (body.collision_layer & MWCoords.MASK_WORLD) == 0:
			continue
		var ref := MWTravel.ref_of(body)
		if ref != null and ref.has_meta("mw_actor"):
			continue
		var terrain := String(body.get_parent().name).begins_with("Terrain_")
		for c in body.get_children():
			var cs := c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			if not cs.shape is ConcavePolygonShape3D:
				return false
			out.append([(cs.shape as ConcavePolygonShape3D).get_faces(), cs.global_transform, body.global_position, terrain])
	return true

func _bake_exterior(key: String, root: Node3D) -> void:
	var nm := _navmesh()
	var g := key.substr(4).split(",")
	# komórka zewnętrzna: tylko jej kwadrat (z marginesem na łączenie krawędzi sąsiednich siatek)
	var x0 := float(g[0]) * 8192.0
	var y0 := float(g[1]) * 8192.0
	var a := MWCoords.mw_to_godot(Vector3(x0, y0 + 8192.0, -20000.0))
	var b := MWCoords.mw_to_godot(Vector3(x0 + 8192.0, y0, 20000.0))
	nm.border_size = 16.0 * nm.cell_size
	# obszar wypieku = kwadrat komórki + ramka border_size z geometrią sąsiadów; recast odcina ramkę, więc
	# siatka kończy się na krawędzi komórki bez erozji o promień agenta i styka się z siatką sąsiada
	var bb := AABB(Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), (b - a).abs())
	nm.filter_baking_aabb = bb.grow(nm.border_size)
	var lists := []
	var plain := false
	for k in [key] + _neighbors(key):
		var l = _geometry(k, main.loaded[k] if k != key else root)
		if l == null:
			plain = true
			break
		lists.append(l)
	var src := NavigationMeshSourceGeometryData3D.new()
	var links: Array = _geo[key].links
	if plain:                                  # kształty spoza siatek trójkątów (mody natywne) – odczyt Godota
		nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
		nm.geometry_source_group_name = _group(key)
		var roots: Array = [root]
		for k in _neighbors(key):
			roots.append(main.loaded[k])
		if _tag(key, roots) == 0:
			return
		NavigationServer3D.parse_source_geometry_data(nm, src, main)
		var sw := _add_water(key, nm, src, root)
		pending[key] = [nm, src]
		_queue_or_cache(key, nm, src, sw, links)
		return
	if (lists[0] as Array).is_empty() and lists.size() == 1:
		return
	var water := NavigationMeshSourceGeometryData3D.new()
	var swim_y := _add_water(key, nm, water, root)
	pending[key] = [nm, src]
	var area := _ext_area(key)
	var cached := {}
	var id := WorkerThreadPool.add_task(_merge_geometry.bind(lists, area, src, water, nm, cached, disk_cache), false, "mw navmesh: geometry " + key)
	_merges.append([id, key, nm, src, swim_y, links, cached])

# --- pamięć podręczna na dysku ([Navigator] enable nav mesh disk cache, navmeshdb OpenMW) --------------------------
# Wypiek komórki trwa 0,5–3 s wątku, a wynik zależy tylko od trójkątów i parametrów: plik o nazwie ze skrótu wejścia
# zawiera wierzchołki i wielokąty. Zmieniony świat (drzwi, przedmioty, mody) daje inny skrót.
const CACHE_DIR := "user://navmesh_cache"
const CACHE_VERSION := "1"
const CACHE_LIMIT := 512 * 1024 * 1024        # łączny rozmiar plików
var disk_cache := CACHE_DIR
var cache_hits := 0

static func _cache_key(nm: NavigationMesh, src: NavigationMeshSourceGeometryData3D) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(("%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [CACHE_VERSION, Engine.get_version_info().hash, nm.cell_size, nm.cell_height, nm.agent_radius,
		nm.agent_height, nm.agent_max_climb, nm.agent_max_slope, nm.border_size, nm.filter_baking_aabb]).to_utf8_buffer())
	var v := src.get_vertices().to_byte_array()
	if not v.is_empty():
		h.update(v)
	return h.finish().hex_encode()

static func _cache_load(path: String, nm: NavigationMesh) -> bool:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var d = f.get_var()
	if not d is Array or (d as Array).size() != 3 or not d[0] is PackedVector3Array or not d[1] is PackedInt32Array or not d[2] is PackedInt32Array:
		return false
	var ends: PackedInt32Array = d[1]
	var idx: PackedInt32Array = d[2]
	if ends.size() > 0 and ends[ends.size() - 1] != idx.size():
		return false
	nm.set_vertices(d[0])
	nm.clear_polygons()
	var a := 0
	for e in ends:
		nm.add_polygon(idx.slice(a, e))
		a = e
	return true

static func _cache_save(path: String, nm: NavigationMesh) -> void:
	var ends := PackedInt32Array()
	var idx := PackedInt32Array()
	for i in nm.get_polygon_count():
		idx.append_array(nm.get_polygon(i))
		ends.append(idx.size())
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := "%s.%d.tmp" % [path, OS.get_process_id()]      # zapis atomowy
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var([nm.get_vertices(), ends, idx])
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)

## Zapis tylko do osiągnięcia limitu (rozmiar katalogu liczony raz, w wątku) – niczego nie usuwamy samoczynnie.
var _cache_full := {}
static func _cache_measure(dir: String, out: Dictionary) -> void:
	var sum := 0
	if not DirAccess.dir_exists_absolute(dir):      # pierwsza gra – katalogu jeszcze nie ma
		return
	for n in DirAccess.get_files_at(dir):
		var f := FileAccess.open(dir.path_join(n), FileAccess.READ)
		sum += f.get_length() if f != null else 0
	out["full"] = sum > CACHE_LIMIT

static func _merge_geometry(lists: Array, area: AABB, src: NavigationMeshSourceGeometryData3D, water: NavigationMeshSourceGeometryData3D,
		nm: NavigationMesh = null, out := {}, dir := "") -> void:
	for i in lists.size():
		for e in lists[i]:
			# teren sąsiada zawsze (jego początek leży w rogu komórki – od zachodu i południa poza zasięgiem),
			# inne obiekty – gdy punkt odniesienia blisko kwadratu komórki
			if i > 0 and not e[3] and not area.has_point(e[2]):
				continue
			src.add_faces(e[0], e[1])
	src.merge(water)
	if nm != null and not dir.is_empty():
		out["path"] = dir.path_join(_cache_key(nm, src) + ".nav")
		out["hit"] = FileAccess.file_exists(out.path) and _cache_load(out.path, nm)

func _merges_tick() -> void:
	while not _merges.is_empty() and WorkerThreadPool.is_task_completed(int(_merges[0][0])):
		var m: Array = _merges.pop_front()
		WorkerThreadPool.wait_for_task_completion(int(m[0]))
		if bool(m[6].get("hit", false)):
			cache_hits += 1
			_finish_begin(m[1], m[2], m[4], m[5])        # wynik z dysku – bez wypieku
			continue
		_queue.append([m[1], m[2], m[3], m[4], m[5], String(m[6].get("path", ""))])
	_start_queued()

var _saves: Array = []

func finish_merges() -> void:
	for id in _saves:
		WorkerThreadPool.wait_for_task_completion(id)
	_saves.clear()
	for m in _merges:
		WorkerThreadPool.wait_for_task_completion(int(m[0]))
	_merges.clear()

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
## w zasięgu stopnia z obszarem podłoża) – obszar wody. Zwraca [indeksy podłoża, [[indeks, środek] do sprawdzenia]].
static func _water_candidates(nm: NavigationMesh, swim_y: float) -> Array:
	if is_nan(swim_y):
		return [range(nm.get_polygon_count()), []]
	var ground := []
	var water := []
	var verts := nm.get_vertices()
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
		if on_plane or absf(cen.y - swim_y) <= climb:
			water.append([i, cen])
		else:
			ground.append(i)
	return [ground, water]

func _split_water(nm: NavigationMesh, swim_y: float) -> Array:
	var cand := _water_candidates(nm, swim_y)
	var water := []
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state if main != null and main.is_inside_tree() else null
	for c in cand[1]:
		(water if _is_open_water(space, c[1]) else cand[0]).append(c[0])
	return [cand[0], water]

## false – podłoże tuż pod płaszczyzną wody (Recast: obszar podłoża).
static func _is_open_water(space: PhysicsDirectSpaceState3D, cen: Vector3) -> bool:
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(cen + Vector3(0, 0.05, 0), cen - Vector3(0, STEP_UP / UNITS, 0))
	q.collision_mask = MWCoords.MASK_WORLD
	return space.intersect_ray(q).is_empty()

# --- wynik wypieku: przygotowanie regionów w wątku, promienie wody i podmiana w wątku głównym ---------------------
# Podział na obszar wody i brzegi oraz kopie siatek trwały 10–20 ms na komórkę w jednej klatce (9 komórek po
# przekroczeniu granicy). Etapy: 0 – kandydaci wody (wątek), 1 – promienie (wątek główny, WATER_US na klatkę),
# 2 – podział i siatki regionów (wątek), 3 – podmiana regionów.

const WATER_US := 1500
var _finishing: Array = []

func _finish_begin(key: String, nm: NavigationMesh, swim_y: float, links: Array) -> void:
	if not pending.has(key) or pending[key][0] != nm:
		return
	var f := {"key": key, "nm": nm, "swim_y": swim_y, "links": links, "stage": 0, "i": 0, "water": [], "out": {}}
	f["task"] = WorkerThreadPool.add_task(func(): f.out["cand"] = _water_candidates(nm, swim_y), false, "mw navmesh: water " + key)
	_finishing.append(f)

static func _build_parts(nm: NavigationMesh, ground: Array, water: Array, out: Dictionary) -> void:
	# Łączenie wolnych krawędzi w promieniu (edge connections) porównuje w Godocie każdą wolną krawędź mapy z każdą
	# (O(n²)); w mapie świata wolne są też wszystkie krawędzie wokół przeszkód – synchronizacja trwała 25–100 s.
	# Potrzebne jest tylko na styku komórek: wielokąty przy krawędzi komórki świata trafiają do regionów brzegowych
	# (z łączeniem), reszta do regionów wewnętrznych (bez); oba z jednego wypieku łączą się wspólnymi krawędziami.
	var square := _cell_square(nm)
	var g := _rim_split(nm, ground, square)
	var w := _rim_split(nm, water, square)
	var only_rim: bool = (g[0] as Array).is_empty()
	out["ground"] = _sub_mesh(nm, g[1] if only_rim else g[0])
	out["ground_edges"] = only_rim and square.size != Vector3.ZERO
	out["ground_rim"] = _sub_mesh(nm, g[1]) if not only_rim and not (g[1] as Array).is_empty() else null
	out["water"] = _sub_mesh(nm, w[0]) if not water.is_empty() else null
	out["water_rim"] = _sub_mesh(nm, w[1]) if not water.is_empty() and not (w[1] as Array).is_empty() else null

func _finish_tick() -> void:
	var t0 := Time.get_ticks_usec()
	var applied := false
	for f in _finishing.duplicate():
		var alive: bool = pending.has(f.key) and pending[f.key][0] == f.nm
		if f.stage == 0 or f.stage == 2:
			if not WorkerThreadPool.is_task_completed(int(f.task)):
				continue
			WorkerThreadPool.wait_for_task_completion(int(f.task))
			f.stage += 1
		if not alive:
			_finishing.erase(f)                      # komórka zwolniona albo wypiekana od nowa
			continue
		if f.stage == 1:
			var cand: Array = f.out.cand
			var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state if main != null and main.is_inside_tree() else null
			while int(f.i) < (cand[1] as Array).size() and Time.get_ticks_usec() - t0 < WATER_US:
				var c: Array = cand[1][f.i]
				f.i += 1
				(f.water if _is_open_water(space, c[1]) else cand[0]).append(c[0])
			if int(f.i) < (cand[1] as Array).size():
				continue
			var nm: NavigationMesh = f.nm
			var ground: Array = cand[0]
			var water: Array = f.water
			var out: Dictionary = f.out
			f.stage = 2
			f.task = WorkerThreadPool.add_task(_build_parts.bind(nm, ground, water, out), false, "mw navmesh: regions " + String(f.key))
		elif f.stage == 3 and not applied:
			applied = true                               # jedna komórka na klatkę
			_finishing.erase(f)
			_baked(f.key, f.nm, f.out, f.links)

func finish_all() -> void:
	for f in _finishing:
		if f.stage == 0 or f.stage == 2:
			WorkerThreadPool.wait_for_task_completion(int(f.task))
	_finishing.clear()

func _region(m: RID, layers: int, mesh: NavigationMesh, edge_connections: bool, key := "") -> RID:
	var r := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(r, m)
	NavigationServer3D.region_set_navigation_layers(r, layers)
	NavigationServer3D.region_set_use_edge_connections(r, edge_connections)
	NavigationServer3D.region_set_navigation_mesh(r, mesh)
	_region_info[r] = [mesh, layers, edge_connections, key]
	return r

func _free_region(r: RID) -> void:
	_region_info.erase(r)
	NavigationServer3D.free_rid(r)
	generation += 1

func _link(m: RID, a: Vector3, b: Vector3, bidirectional: bool, layers: int, cost: float, key: String) -> RID:
	var l := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(l, m)
	NavigationServer3D.link_set_start_position(l, a)
	NavigationServer3D.link_set_end_position(l, b)
	NavigationServer3D.link_set_bidirectional(l, bidirectional)
	NavigationServer3D.link_set_navigation_layers(l, layers)
	NavigationServer3D.link_set_travel_cost(l, cost)
	_link_info[l] = [a, b, bidirectional, layers, key]
	return l

## Krawędzie PGRD komórki jako pary punktów Godota (świat; NavigatorImpl::addPathgrid).
func _pathgrid_points(key: String) -> Array:
	var out := []
	if main == null or main.get("db") == null:
		return out
	var pg: Dictionary = main.db.get_cell(key).get("pathgrid", {})
	var pts: Array = pg.get("points", [])
	for e in pg.get("edges", []):
		var a := int(e[0])
		var b := int(e[1])
		if a < 0 or b < 0 or a >= pts.size() or b >= pts.size() or a == b:
			continue
		var pa: Array = pts[a]
		var pb: Array = pts[b]
		out.append([MWCoords.mw_to_godot(Vector3(float(pa[0]), float(pa[1]), float(pa[2]))),
			MWCoords.mw_to_godot(Vector3(float(pb[0]), float(pb[1]), float(pb[2])))])
	return out

func _free_rims(key: String) -> void:
	for rr in rim_regions.get(key, []):
		_free_region(rr)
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
	if refs != null:
		for n in refs.get_children():
			_part_door(n, out)
	return out

func _part_door(n: Node, out: Array) -> void:
	if not (n is Node3D) or not n.has_meta("mw_base") or main == null or main.get("db") == null or main.get("doors") == null or main.doors == null:
		return
	if String(main.db.get_object(String(n.get_meta("mw_base", ""))).get("type", "")) != "DOOR":
		return
	var space: PhysicsDirectSpaceState3D = (n as Node3D).get_world_3d().direct_space_state if n.is_inside_tree() else null
	var half := float(main.ai._gmst("iMaxActivateDist", 192)) * 0.5 if main.get("ai") != null and main.ai != null else 96.0
	for _once in 1:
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

func _free_links(key: String) -> void:
	for l in door_links.get(key, []) + pathgrid_links.get(key, []):
		_link_info.erase(l)
		NavigationServer3D.free_rid(l)
	door_links.erase(key)
	pathgrid_links.erase(key)
	generation += 1

## Drzwi skończyły ruch (World::rotateDoor → aktualizacja obiektu nawigatora): ponowny wypiek komórki drzwi.
func door_moved(n: Node) -> void:
	if main == null or not enabled:
		return
	for key in main.loaded:
		var root: Node = main.loaded[key]
		if root != null and root.is_ancestor_of(n):
			invalidate(key)
		if root != null and root.is_ancestor_of(n) and (regions.has(key) or pending.has(key)):
			bake_cell(key, root, false)
			return

func _under_reveal() -> bool:
	return main != null and main.get("_reveal") is Dictionary and not (main._reveal as Dictionary).is_empty()

func _start_queued() -> void:
	# pod ekranem wczytywania kilka wypieków naraz (fizyka i tak stoi), w grze jeden
	var limit := maxi(max_running, clampi(OS.get_processor_count() / 4, 1, 4)) if _under_reveal() else max_running
	while running < limit and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		if not pending.has(q[0]) or pending[q[0]][0] != q[1]:
			continue                                 # zwolniona albo zlecona od nowa przed startem
		running += 1
		NavigationServer3D.bake_from_source_geometry_data_async(q[1], q[2], _bake_done.bind(q[0], q[1], q[3], q[4], q[5] if q.size() > 5 else ""))

func _bake_done(key: String, nm: NavigationMesh, swim_y := NAN, links := [], cache_path := "") -> void:
	running = maxi(0, running - 1)
	if not cache_path.is_empty() and nm.get_polygon_count() > 0 and not bool(_cache_full.get("full", false)):
		_saves.append(WorkerThreadPool.add_task(_cache_save.bind(cache_path, nm), false, "mw navmesh: save"))
	_finish_begin(key, nm, swim_y, links)
	_start_queued()

func _baked(key: String, nm: NavigationMesh, parts: Dictionary, links: Array) -> void:
	if not pending.has(key) or pending[key][0] != nm:
		return                                   # komórka zwolniona albo wypiekana od nowa
	pending.erase(key)
	bake_count[key] = int(bake_count.get(key, 0)) + 1     # tryb NavMesh „UpdateFrequency” (sól kafla Detour)
	_prebaked.erase(key)                                  # siatki granic aktorów od nowa (agents_tick)
	var m := _map_for(key)
	if regions.has(key):
		_free_region(regions[key])
	if water_regions.has(key):
		_free_region(water_regions[key])
		water_regions.erase(key)
	NavigationServer3D.map_set_cell_size(m, nm.cell_size)
	NavigationServer3D.map_set_cell_height(m, nm.cell_height)
	_free_rims(key)
	var rims := []
	if parts.water != null:
		var wr := _region(m, LAYER_WATER, parts.water, false, key)
		water_regions[key] = wr
		if parts.water_rim != null:
			rims.append(_region(m, LAYER_WATER, parts.water_rim, true, key))
	var ground_nm: NavigationMesh = parts.ground
	var r := _region(m, LAYER_GROUND, ground_nm, parts.ground_edges, key)
	if parts.ground_rim != null:
		rims.append(_region(m, LAYER_GROUND, parts.ground_rim, true, key))
	rim_regions[key] = rims
	regions[key] = r
	_free_links(key)
	var lst := []
	for pr in links:
		lst.append(_link(m, pr[0], pr[1], true, LAYER_DOOR, DEFAULT_COSTS.door, key))
	door_links[key] = lst
	var pgl := []
	for pr in _pathgrid_points(key):
		pgl.append(_link(m, pr[0], pr[1], false, LAYER_PATHGRID, DEFAULT_COSTS.pathgrid, key))
	pathgrid_links[key] = pgl
	generation += 1
	_drop_variants(key)
	# region staje się widoczny w zapytaniach dopiero po synchronizacji mapy; przy asynchronicznych iteracjach
	# (navigation/3d/use_async_iterations, domyślnie włączone) budowa trwająca w chwili zmiany kończy się
	# iteracją bez regionu – pewna jest dopiero druga kolejna (test_navmesh)
	# – wielokąt regionu w mapie (najbliższy punkt należy do regionu) albo dwie iteracje (wcześniejsza reguła);
	# synchronizacja dużej mapy świata trwa sekundy, więc kolejna iteracja może nie nadejść bez dalszych zmian
	ready_iter[key] = NavigationServer3D.map_get_iteration_id(m) + 1
	ready_ok.erase(key)
	probe.erase(key)
	# punkt kontrolny z regionu podłoża, a bez podłoża (np. tylko obszar wody) – z regionu wody
	var probe_nm: NavigationMesh = ground_nm
	probe_region.erase(key)
	if ground_nm.get_polygon_count() == 0 and water_regions.has(key):
		probe_nm = _region_info[water_regions[key]][0]
		probe_region[key] = water_regions[key]
	var pv := probe_nm.get_vertices()
	if probe_nm.get_polygon_count() > 0 and pv.size() > 0:
		var poly := probe_nm.get_polygon(0)
		var c := Vector3.ZERO
		for i in poly:
			c += pv[i]
		probe[key] = c / float(poly.size())
	bakes += 1

func clear_cell(key: String) -> void:
	_todo.erase(key)
	_geo.erase(key)
	_free_rims(key)
	pending.erase(key)
	ready_iter.erase(key)
	ready_ok.erase(key)
	probe.erase(key)
	probe_region.erase(key)
	if regions.has(key):
		_free_region(regions[key])
		regions.erase(key)
	if water_regions.has(key):
		_free_region(water_regions[key])
		water_regions.erase(key)
	_free_links(key)
	_drop_variants(key)

func clear_all() -> void:
	finish_merges()
	finish_all()
	var keys := {}
	for d in [regions, water_regions, rim_regions, door_links]:
		for k in d:
			keys[k] = true
	for k in keys:
		clear_cell(k)
	pending.clear()
	_todo.clear()
	_queue.clear()
	for ws in _maps:
		NavigationServer3D.free_rid(_maps[ws])
	_maps.clear()
	_drop_cost_maps()

## Navigator::wait(requiredTilesPresent): czy komórka ma siatkę albo nie będzie jej miała (brak geometrii).
func settled(key: String) -> bool:
	return has_cell(key) or not (_todo.has(key) or pending.has(key) or regions.has(key))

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
			or NavigationServer3D.map_get_closest_point_owner(m, probe[key]) == probe_region.get(key, regions[key]):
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

# =============================================================================================================
# Zapytania jak DetourNavigator z parametrami Lua (nearbybindings.cpp): AgentBounds (osobna siatka dla każdych
# granic agenta) i AreaCosts (koszty obszarów filtra zapytania).
# =============================================================================================================

## World::getPathfindingAgentBounds: w świecie zewnętrznym (i bez aktora fizyki) domyślne granice – [Game] actor
## collision shape type + default actor pathfind half extents; we wnętrzu typ kształtu i półwymiary aktora fizyki
## (MWPhysics::Actor: Aabb/Cylinder tylko dla symetrycznych bez przesunięcia siatki, inaczej RotatingBox).
func agent_bounds_of(n: Node) -> Dictionary:
	var default := {"shape": default_shape(), "half": PATHFIND_HALF}
	if n == null or main == null or String(main.get("interior")) == "":
		return default
	var ce = n.get("capsule_extents")
	if not (ce is Vector3) or (ce as Vector3) == Vector3.ZERO:
		return default
	var g: Vector3 = ce
	var sc: Vector3 = (n as Node3D).scale.abs() if n is Node3D else Vector3.ONE
	# półwymiary fizyki (Godot: y w górę) → MW (x, y, z w górę), skala referencji
	var h := Vector3(g.x * sc.x, g.z * sc.z, g.y * sc.y) * UNITS
	var shape := default_shape()
	var ratio := h.x / h.y if h.y != 0.0 else 0.0
	var cc = n.get("capsule_center")
	var off: Vector3 = cc if cc is Vector3 else Vector3.ZERO
	if not (absf(off.x) < 1e-4 and absf(off.z) < 1e-4 and ratio >= 1.0 / 1.1 and ratio <= 1.1):
		shape = SHAPE_ROTATING_BOX
	return {"shape": shape, "half": h}

func default_shape() -> int:
	return int(main.settings.get("actor_collision_shape_type", SHAPE_AABB)) if main != null and main.get("settings") is Dictionary else SHAPE_AABB

static func agent_radius(shape: int, half: Vector3) -> float:
	match shape:
		SHAPE_ROTATING_BOX:
			return half.x
		SHAPE_CYLINDER:
			return maxf(half.x, half.y)
	return maxf(half.x, half.y) * sqrt(2.0)

static func bounds_key(shape: int, half: Vector3) -> String:
	return "%d:%.3f:%.3f:%.3f" % [shape, half.x, half.y, half.z]

func is_default_bounds(shape: int, half: Vector3) -> bool:
	return bounds_key(shape, half) == bounds_key(default_shape(), PATHFIND_HALF)

## Granice agentów, dla których nawigator ma siatkę (NavigatorImpl::addAgent przy dodaniu aktora do sceny):
## granice aktorów wczytanych komórek (getPathfindingAgentBounds) – w świecie zewnętrznym tylko domyślne.
func supported_bounds() -> Dictionary:
	var out := {bounds_key(default_shape(), PATHFIND_HALF): true}
	if main == null or String(main.get("interior")) == "":
		return out
	var actors: Array = [main.player] if main.player != null else []
	if main.get("ai") != null and main.ai != null:
		actors.append_array(main.ai.actor_nodes())
	for n in actors:
		var b := agent_bounds_of(n)
		out[bounds_key(int(b.shape), b.half)] = true
	return out

## Mapa do zapytania: {"state": "ok" | "no_navmesh" | "pending", "map": RID}. Granice domyślne – siatka komórek
## (wypiekana dla domyślnego agenta); inne obsługiwane granice – osobna siatka komórki wnętrza (wypiek na żądanie).
## Koszty różne od domyślnych – kopia regionów i połączeń z kosztami przejścia (mapa synchroniczna).
func query_map(cell_key: String, shape: int, half: Vector3, costs: Dictionary) -> Dictionary:
	if not enabled:
		return {"state": "no_navmesh"}
	if not supported_bounds().has(bounds_key(shape, half)):
		return {"state": "no_navmesh"}                   # Status::NavMeshNotFound
	var base := RID()
	var src_regions: Array = []
	var src_links: Array = []
	if is_default_bounds(shape, half):
		if not has_cell(cell_key):
			return {"state": "no_navmesh"} if not pending.has(cell_key) else {"state": "pending"}
		base = _map_for(cell_key)
		var ws := worldspace(cell_key)
		for r in _region_info:
			if worldspace(String(_region_info[r][3])) == ws:
				src_regions.append(_region_info[r])
		if _costs_default(costs):
			return {"state": "ok", "map": base, "regions": src_regions}
		for l in _link_info:
			if worldspace(String(_link_info[l][4])) == ws:
				src_links.append(_link_info[l])
		return {"state": "ok", "map": _cost_map(ws, costs, src_regions, src_links, base), "regions": src_regions}
	var v := _variant(cell_key, shape, half)
	if String(v.state) != "ok":
		return {"state": String(v.state)}
	if _costs_default(costs):
		return {"state": "ok", "map": v.map, "regions": v.region_info}
	return {"state": "ok", "map": _cost_map("var|" + cell_key + "|" + bounds_key(shape, half), costs, v.region_info, v.link_info, v.map),
		"regions": v.region_info}

static func _costs_default(costs: Dictionary) -> bool:
	for k in DEFAULT_COSTS:
		if not is_equal_approx(float(costs.get(k, DEFAULT_COSTS[k])), float(DEFAULT_COSTS[k])):
			return false
	return true

func _cost_of(layers: int, costs: Dictionary) -> float:
	if layers & LAYER_WATER:
		return float(costs.get("water", DEFAULT_COSTS.water))
	if layers & LAYER_DOOR:
		return float(costs.get("door", DEFAULT_COSTS.door))
	if layers & LAYER_PATHGRID:
		return float(costs.get("pathgrid", DEFAULT_COSTS.pathgrid))
	return float(costs.get("ground", DEFAULT_COSTS.ground))

## Kopia siatki z kosztami przejścia regionów/połączeń wg obszaru (dtQueryFilter::setAreaCost); mapa bez
## iteracji asynchronicznych zbudowana od razu (map_force_update), odtwarzana po zmianie regionów (generation).
func _cost_map(ws: String, costs: Dictionary, src_regions: Array, src_links: Array, base: RID) -> RID:
	var ck := "%s|%.4f|%.4f|%.4f|%.4f" % [ws, float(costs.get("ground", 1.0)), float(costs.get("water", 1.0)),
		float(costs.get("door", 2.0)), float(costs.get("pathgrid", 1.0))]
	var e = _cost_maps.get(ck)
	if e is Dictionary and int(e.gen) == generation:
		return e.map
	if e is Dictionary:
		_free_cost_map(e)
	var m := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(m, false)
	NavigationServer3D.map_set_up(m, Vector3.UP)
	NavigationServer3D.map_set_cell_size(m, NavigationServer3D.map_get_cell_size(base))
	NavigationServer3D.map_set_cell_height(m, NavigationServer3D.map_get_cell_height(base))
	NavigationServer3D.map_set_edge_connection_margin(m, NavigationServer3D.map_get_edge_connection_margin(base))
	NavigationServer3D.map_set_link_connection_radius(m, NavigationServer3D.map_get_link_connection_radius(base))
	NavigationServer3D.map_set_active(m, true)
	var rids := []
	for ri in src_regions:
		var r := NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(r, false)
		NavigationServer3D.region_set_map(r, m)
		NavigationServer3D.region_set_navigation_layers(r, int(ri[1]))
		NavigationServer3D.region_set_use_edge_connections(r, bool(ri[2]))
		NavigationServer3D.region_set_travel_cost(r, _cost_of(int(ri[1]), costs))
		NavigationServer3D.region_set_navigation_mesh(r, ri[0])
		rids.append(r)
	for li in src_links:
		var l := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(l, m)
		NavigationServer3D.link_set_start_position(l, li[0])
		NavigationServer3D.link_set_end_position(l, li[1])
		NavigationServer3D.link_set_bidirectional(l, bool(li[2]))
		NavigationServer3D.link_set_navigation_layers(l, int(li[3]))
		NavigationServer3D.link_set_travel_cost(l, _cost_of(int(li[3]), costs))
		rids.append(l)
	NavigationServer3D.map_force_update(m)
	_cost_maps[ck] = {"map": m, "gen": generation, "rids": rids}
	return m

func _free_cost_map(e: Dictionary) -> void:
	for r in e.rids:
		NavigationServer3D.free_rid(r)
	NavigationServer3D.free_rid(e.map)

func _drop_cost_maps() -> void:
	for ck in _cost_maps:
		_free_cost_map(_cost_maps[ck])
	_cost_maps.clear()

## Siatka komórki wnętrza dla innych granic agenta (RecastSettings z getAgentRadius/getAgentHeight): wypiek
## w tle z tego samego źródła geometrii co siatka domyślna; do końca wypieku zapytania – StartPolygonNotFound.
## Navigator::addAgent przy dodawaniu aktorów do sceny: we wnętrzu siatki granic wszystkich obecnych aktorów są budowane
## od razu (zapytania Lua z agentBounds nie czekają na pierwszy wypiek). Wywoływane co klatkę przez gospodarza Lua –
## praca tylko przy nowej siatce komórki albo innej liczbie aktorów.
var _prebaked := {}                    # komórka → liczba aktorów, dla których zlecono siatki

func agents_tick(cell_key: String) -> void:
	if not enabled or not cell_key.begins_with("int:") or not has_cell(cell_key) or main.get("player") == null or main.player == null:
		return
	var actors: Array = [main.player]
	if main.get("ai") != null and main.ai != null:
		actors.append_array(main.ai.actor_nodes())
	if int(_prebaked.get(cell_key, -1)) == actors.size():
		return
	_prebaked[cell_key] = actors.size()
	for n in actors:
		var b := agent_bounds_of(n)
		if not is_default_bounds(int(b.shape), b.half):
			_variant(cell_key, int(b.shape), b.half)

func _variant(cell_key: String, shape: int, half: Vector3) -> Dictionary:
	if not cell_key.begins_with("int:"):
		return {"state": "no_navmesh"}                   # w świecie zewnętrznym tylko domyślne granice
	var vk := cell_key + "|" + bounds_key(shape, half)
	var v = _variants.get(vk)
	if v is Dictionary:
		return v
	var root: Node = main.loaded.get(cell_key) if main != null else null
	if root == null:
		return {"state": "no_navmesh"}
	var nm := _navmesh()
	nm.agent_radius = agent_radius(shape, half) / UNITS
	nm.agent_height = 2.0 * half.z / UNITS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = _group(cell_key)
	if _tag(cell_key, [root]) == 0:
		return {"state": "no_navmesh"}
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, root)
	var swim_y := _add_water(cell_key, nm, src, root)
	v = {"state": "pending", "nm": nm, "src": src, "map": RID(), "rids": [], "region_info": [], "link_info": [],
		"links": _door_link_points(root), "swim_y": swim_y}
	_variants[vk] = v
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _variant_baked.bind(vk, nm))
	return v

func _variant_baked(vk: String, nm: NavigationMesh) -> void:
	var v = _variants.get(vk)
	if not (v is Dictionary) or v.nm != nm:
		return
	var m := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(m, false)
	NavigationServer3D.map_set_up(m, Vector3.UP)
	NavigationServer3D.map_set_cell_size(m, nm.cell_size)
	NavigationServer3D.map_set_cell_height(m, nm.cell_height)
	NavigationServer3D.map_set_active(m, true)
	var ground_idx: Array = range(nm.get_polygon_count())
	var water_idx: Array = []
	if not is_nan(float(v.swim_y)):
		var parts := _split_water(nm, float(v.swim_y))
		ground_idx = parts[0]
		water_idx = parts[1]
	var key: String = vk.get_slice("|", 0)
	for part in [[ground_idx, LAYER_GROUND], [water_idx, LAYER_WATER]]:
		if (part[0] as Array).is_empty():
			continue
		var sub := _sub_mesh(nm, part[0])
		var r := NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(r, false)
		NavigationServer3D.region_set_map(r, m)
		NavigationServer3D.region_set_navigation_layers(r, int(part[1]))
		NavigationServer3D.region_set_navigation_mesh(r, sub)
		v.rids.append(r)
		v.region_info.append([sub, int(part[1]), false, key])
	var lks := []
	for pr in v.links:
		lks.append([pr[0], pr[1], true, LAYER_DOOR, key])
	for pr in _pathgrid_points(key):
		lks.append([pr[0], pr[1], false, LAYER_PATHGRID, key])
	for li in lks:
		var l := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(l, m)
		NavigationServer3D.link_set_start_position(l, li[0])
		NavigationServer3D.link_set_end_position(l, li[1])
		NavigationServer3D.link_set_bidirectional(l, bool(li[2]))
		NavigationServer3D.link_set_navigation_layers(l, int(li[3]))
		NavigationServer3D.link_set_travel_cost(l, _cost_of(int(li[3]), DEFAULT_COSTS))
		v.rids.append(l)
		v.link_info.append(li)
	NavigationServer3D.map_force_update(m)
	v.map = m
	v.state = "ok"
	v.erase("src")
	generation += 1

func _drop_variants(cell_key: String) -> void:
	for vk in _variants.keys():
		if String(vk).get_slice("|", 0) != cell_key:
			continue
		var v: Dictionary = _variants[vk]
		for r in v.get("rids", []):
			NavigationServer3D.free_rid(r)
		if (v.get("map", RID()) as RID).is_valid():
			NavigationServer3D.free_rid(v.map)
		_variants.erase(vk)

## findPath na wskazanej mapie (punkty MW) – jak find_path, z warstwami Flag_*.
func find_path_on(m: RID, from_mw: Vector3, to_mw: Vector3, layers: int) -> Dictionary:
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


# --- DetourNavigator::raycast (dtNavMeshQuery::raycast po wielokątach siatki) ---------------------------------

const RAY_MAX_PATH := 16                 # std::array<dtPolyRef, 16> path (raycast.cpp)
const RAY_BUCKET := 4.0                  # m – kubełki indeksu wielokątów (płaszczyzna XZ)
var _ray_index := {}                     # podpis zestawu regionów → indeks

## Indeks wielokątów regionów (współrzędne Godota): [wierzchołki PackedVector3Array, warstwy regionu], kubełki XZ.
func _ray_polys(regions: Array) -> Dictionary:
	var sig := str(regions.size())
	for ri in regions:
		sig += ":" + str((ri[0] as Object).get_instance_id()) + "/" + str(int(ri[1]))
	var idx = _ray_index.get(sig)
	if idx is Dictionary:
		return idx
	if _ray_index.size() > 8:
		_ray_index.clear()
	var polys: Array = []
	var buckets := {}
	for ri in regions:
		var nmesh: NavigationMesh = ri[0]
		var verts := nmesh.get_vertices()
		for pi in nmesh.get_polygon_count():
			var ids := nmesh.get_polygon(pi)
			if ids.size() < 3:
				continue
			var pv := PackedVector3Array()
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for vi in ids:
				var v: Vector3 = verts[vi]
				pv.append(v)
				lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z))
				hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
			var n := polys.size()
			var bb := AABB(pv[0], Vector3.ZERO)
			for v in pv:
				bb = bb.expand(v)
			polys.append([pv, int(ri[1]), bb])
			for bx in range(int(floor(lo.x / RAY_BUCKET)), int(floor(hi.x / RAY_BUCKET)) + 1):
				for bz in range(int(floor(lo.y / RAY_BUCKET)), int(floor(hi.y / RAY_BUCKET)) + 1):
					var k := Vector2i(bx, bz)
					if not buckets.has(k):
						buckets[k] = []
					buckets[k].append(n)
	idx = {"polys": polys, "buckets": buckets}
	_ray_index[sig] = idx
	return idx

static func _inside2d(pv: PackedVector3Array, x: float, z: float) -> bool:
	var inside := false
	var j := pv.size() - 1
	for i in pv.size():
		var a := pv[i]
		var b := pv[j]
		if ((a.z > z) != (b.z > z)) and x < (b.x - a.x) * (z - a.z) / (b.z - a.z) + a.x:
			inside = not inside
		j = i
	return inside

## Wysokość wielokąta w punkcie (x, z): trójkąty wachlarza z pierwszego wierzchołka (siatka szczegółów Detour –
## tu płaszczyzna trójkąta zawierającego punkt).
static func _poly_height(pv: PackedVector3Array, x: float, z: float) -> float:
	var p := Vector2(x, z)
	for i in range(1, pv.size() - 1):
		var a := pv[0]
		var b := pv[i]
		var c := pv[i + 1]
		var v0 := Vector2(c.x - a.x, c.z - a.z)
		var v1 := Vector2(b.x - a.x, b.z - a.z)
		var v2 := p - Vector2(a.x, a.z)
		var d := v0.x * v1.y - v1.x * v0.y
		if absf(d) < 1e-9:
			continue
		var u := (v2.x * v1.y - v1.x * v2.y) / d
		var w := (v0.x * v2.y - v2.x * v0.y) / d
		if u >= -1e-4 and w >= -1e-4 and u + w <= 1.0001:
			return a.y + u * (c.y - a.y) + w * (b.y - a.y)
	var s := 0.0
	for v in pv:
		s += v.y
	return s / pv.size()

## Wielokąt (indeks) zawierający punkt w rzucie XZ, o wysokości najbliższej y (w granicach tol), albo −1.
func _poly_at(idx: Dictionary, p: Vector3, layers: int, tol: float, exclude := -1) -> int:
	var cand = idx.buckets.get(Vector2i(int(floor(p.x / RAY_BUCKET)), int(floor(p.z / RAY_BUCKET))))
	if cand == null:
		return -1
	var best := -1
	var best_d := tol
	for n in cand:
		if n == exclude or (int(idx.polys[n][1]) & layers) == 0:
			continue
		var pv: PackedVector3Array = idx.polys[n][0]
		if not _inside2d(pv, p.x, p.z):
			continue
		var d := absf(_poly_height(pv, p.x, p.z) - p.y)
		if d <= best_d:
			best_d = d
			best = n
	return best

## dtNavMeshQuery::findNearestPoly: wielokąty, których prostopadłościan przecina obszar p ± half; odległość – pod/nad
## wielokątem różnica wysokości pomniejszona o wspinanie (walkableClimb), obok – kwadrat odległości 3D.
func _nearest_poly(idx: Dictionary, p: Vector3, layers: int, half: Vector3) -> int:
	var cand := {}
	var x0 := int(floor((p.x - half.x) / RAY_BUCKET))
	var x1 := int(floor((p.x + half.x) / RAY_BUCKET))
	var z0 := int(floor((p.z - half.z) / RAY_BUCKET))
	var z1 := int(floor((p.z + half.z) / RAY_BUCKET))
	if (x1 - x0 + 1) * (z1 - z0 + 1) > (idx.buckets as Dictionary).size():
		for n in (idx.polys as Array).size():
			cand[n] = true
	else:
		for bx in range(x0, x1 + 1):
			for bz in range(z0, z1 + 1):
				for n in idx.buckets.get(Vector2i(bx, bz), []):
					cand[n] = true
	var climb := STEP_UP / UNITS
	var best := -1
	var best_d := INF
	for n in cand:
		var pd: Array = idx.polys[n]
		if (int(pd[1]) & layers) == 0:
			continue
		var bb: AABB = pd[2]
		var e := bb.end
		if bb.position.x > p.x + half.x or e.x < p.x - half.x or bb.position.y > p.y + half.y or e.y < p.y - half.y \
				or bb.position.z > p.z + half.z or e.z < p.z - half.z:
			continue
		var c := _closest_on_poly(pd[0], p)
		var d := c.distance_squared_to(p)
		if _inside2d(pd[0], p.x, p.z):
			var dy := absf(c.y - p.y) - climb
			d = dy * dy if dy > 0.0 else 0.0
		if d < best_d:
			best_d = d
			best = n
	return best

## Wielokąt i najbliższy punkt siatki: [indeks, Vector3] albo [] (findNearestPoly + closestPointOnPoly).
func nearest_pos(regions: Array, p: Vector3, layers: int, half: Vector3) -> Array:
	var idx := _ray_polys(regions)
	var n := _nearest_poly(idx, p, layers, half)
	return [n, _closest_on_poly(idx.polys[n][0], p)] if n >= 0 else []

## Przecięcia odcinka drogi a→b (po siatce) z krawędziami wielokątów – findStraightPath z DT_STRAIGHTPATH_AREA_CROSSINGS |
## DT_STRAIGHTPATH_ALL_CROSSINGS (findsmoothpath.hpp): punkt na każdej przekraczanej krawędzi.
func crossings(regions: Array, a: Vector3, b: Vector3, layers: int) -> Array:
	var idx := _ray_polys(regions)
	var out: Array = []
	var climb := STEP_UP / UNITS
	var dir := Vector2(b.x - a.x, b.z - a.z)
	var length := dir.length()
	if length < 0.02:
		return out
	dir /= length
	var probe := Vector3(a.x + dir.x * 0.01, a.y, a.z + dir.y * 0.01)
	var cur := _poly_at(idx, probe, layers, climb)
	if cur < 0:
		return out
	var at := a
	for _i in 256:
		var pv: PackedVector3Array = idx.polys[cur][0]
		var t := _exit_t(pv, at, b)
		if t < 0.0:
			break
		var x := at.lerp(b, t)
		x.y = _poly_height(pv, x.x, x.z)
		if Vector2(b.x - x.x, b.z - x.z).length() < 0.02:
			break
		probe = Vector3(x.x + dir.x * 0.01, x.y, x.z + dir.y * 0.01)
		var nxt := _poly_at(idx, probe, layers, climb, cur)
		if nxt < 0:
			break
		if Vector2(x.x - a.x, x.z - a.z).length() > 0.02:
			out.append(x)
		cur = nxt
		at = Vector3(x.x, _poly_height(idx.polys[cur][0], probe.x, probe.z), x.z)
	return out

## Sąsiedzi wielokąta przez krawędzie: [[indeks, a, b], …] (dtLink – także przez granicę kafla/komórki).
func _poly_links(idx: Dictionary, n: int, layers: int) -> Array:
	var pv: PackedVector3Array = idx.polys[n][0]
	var cen := Vector3.ZERO
	for v in pv:
		cen += v
	cen /= pv.size()
	var climb := STEP_UP / UNITS
	var out: Array = []
	for i in pv.size():
		var a := pv[i]
		var b := pv[(i + 1) % pv.size()]
		var e := Vector2(b.x - a.x, b.z - a.z)
		if e.length() < 1e-4:
			continue
		var nrm := Vector2(e.y, -e.x).normalized()
		if nrm.dot(Vector2(cen.x - a.x, cen.z - a.z)) > 0.0:
			nrm = -nrm
		var seen := {}
		for t in [0.25, 0.5, 0.75]:
			var q := a.lerp(b, t)
			var m := _poly_at(idx, Vector3(q.x + nrm.x * 0.01, q.y, q.z + nrm.y * 0.01), layers, climb, n)
			if m >= 0 and not seen.has(m):
				seen[m] = true
				out.append([m, a, b])
	return out

## dtNavMeshQuery::findRandomPointAroundCircle: wielokąty osiągalne z początkowego przez krawędzie bliższe niż promień,
## wybór z wagą pola powierzchni, punkt jednostajny w wielokącie (jak w Detour – może wypaść poza okręgiem).
func random_point_around(regions: Array, p: Vector3, radius: float, layers: int, half: Vector3) -> Variant:
	var idx := _ray_polys(regions)
	var start := _nearest_poly(idx, p, layers, half)
	if start < 0:
		return null
	var queue: Array = [start]
	var seen := {start: true}
	var area_sum := 0.0
	var pick := start
	while not queue.is_empty():
		var n: int = queue.pop_front()
		var area := _poly_area(idx.polys[n][0])
		area_sum += area
		if randf() * area_sum <= area:
			pick = n
		for l in _poly_links(idx, n, layers):
			if seen.has(l[0]):
				continue
			var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(l[1].x, l[1].z), Vector2(l[2].x, l[2].z))
			if c.distance_to(Vector2(p.x, p.z)) > radius:
				continue
			seen[l[0]] = true
			queue.append(l[0])
	# dtRandomPointInConvexPoly: trójkąt wachlarza z wagą pola, punkt jednostajny w trójkącie
	var pv: PackedVector3Array = idx.polys[pick][0]
	var thr := randf() * _poly_area(pv)
	var acc := 0.0
	var tri := pv.size() - 2
	for i in range(1, pv.size() - 1):
		acc += _tri_area(pv[0], pv[i], pv[i + 1])
		if thr <= acc:
			tri = i
			break
	var u := sqrt(randf())
	var w := randf()
	var q := pv[0] * (1.0 - u) + pv[tri] * (u * (1.0 - w)) + pv[tri + 1] * (u * w)
	return _closest_on_poly(pv, q)

static func _tri_area(a: Vector3, b: Vector3, c: Vector3) -> float:
	return absf((b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)) * 0.5

static func _poly_area(pv: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, pv.size() - 1):
		s += _tri_area(pv[0], pv[i], pv[i + 1])
	return s

## dtNavMeshQuery::closestPointOnPoly: punkt nad/pod wielokątem (wysokość wielokąta) albo najbliższy punkt brzegu.
static func _closest_on_poly(pv: PackedVector3Array, p: Vector3) -> Vector3:
	if _inside2d(pv, p.x, p.z):
		return Vector3(p.x, _poly_height(pv, p.x, p.z), p.z)
	var best := pv[0]
	var best_d := INF
	var q := Vector2(p.x, p.z)
	for i in pv.size():
		var a := pv[i]
		var b := pv[(i + 1) % pv.size()]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := 0.0
		if ab.length_squared() > 1e-12:
			t = clampf((q - Vector2(a.x, a.z)).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var c := a.lerp(b, t)
		var d := Vector2(c.x, c.z).distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = c
	return best

## Parametr wyjścia odcinka a→b z wielokąta wypukłego w rzucie XZ (dtIntersectSegmentPoly2D: tmax) albo −1,
## gdy b leży w wielokącie.
static func _exit_t(pv: PackedVector3Array, a: Vector3, b: Vector3) -> float:
	var n := pv.size()
	var area := 0.0
	for i in n:
		var p := pv[i]
		var q := pv[(i + 1) % n]
		area += p.x * q.z - q.x * p.z
	var sgn := 1.0 if area > 0.0 else -1.0
	var d := Vector2(b.x - a.x, b.z - a.z)
	var tmax := 1.0
	for i in n:
		var vi := pv[i]
		var vj := pv[(i + 1) % n]
		var e := Vector2(vj.x - vi.x, vj.z - vi.z)
		var nrm := Vector2(e.y, -e.x) * sgn          # normalna zewnętrzna
		var nd := nrm.dot(d)
		if nd <= 1e-12:
			continue
		var t := -nrm.dot(Vector2(a.x - vi.x, a.z - vi.z)) / nd
		tmax = minf(tmax, maxf(t, 0.0))
	return tmax if tmax < 1.0 - 1e-6 else -1.0

## DetourNavigator::raycast: wielokąt startowy (findNearestPoly w półwymiarach), przejście wzdłuż odcinka przez
## sąsiednie wielokąty do ściany, końca albo 16 wielokątów; wynik – najbliższy punkt ostatniego wielokąta do
## końca odcinka. Współrzędne Godota; null – brak wielokąta startowego.
func raycast(regions: Array, from: Vector3, to: Vector3, layers: int, half: Vector3) -> Variant:
	var idx := _ray_polys(regions)
	var cur := _nearest_poly(idx, from, layers, half)
	if cur < 0:
		return null
	var count := 1
	var a := from
	var h := _poly_height(idx.polys[cur][0], from.x, from.z)
	a.y = h
	var climb := STEP_UP / UNITS
	while count < RAY_MAX_PATH:
		var pv: PackedVector3Array = idx.polys[cur][0]
		var t := _exit_t(pv, a, to)
		if t < 0.0:
			break                                        # koniec odcinka w wielokącie
		var x := a.lerp(to, t)
		var dir := Vector2(to.x - a.x, to.z - a.z).normalized()
		var probe := Vector3(x.x + dir.x * 0.01, _poly_height(pv, x.x, x.z), x.z + dir.y * 0.01)
		var nxt := _poly_at(idx, probe, layers, climb, cur)
		if nxt < 0:
			break                                        # ściana – brak sąsiada za krawędzią
		cur = nxt
		count += 1
		a = Vector3(x.x, _poly_height(idx.polys[cur][0], probe.x, probe.z), x.z)
	return _closest_on_poly(idx.polys[cur][0], to)


## Geometria wejściowa siatki komórki (RecastMesh – debug.toggleRenderMode RecastMesh): trójkąty źródła wypieku
## w osiach Godota albo pusta tablica.
func source_triangles(key: String) -> PackedVector3Array:
	var root: Node = main.loaded.get(key) if main != null else null
	if root == null:
		return PackedVector3Array()
	var nm := _navmesh()
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = _group(key)
	if _tag(key, [root]) == 0:
		return PackedVector3Array()
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, root)
	var v := src.get_vertices()
	var out := PackedVector3Array()
	var ind := src.get_indices()
	for i in ind.size():
		var k := ind[i] * 3
		out.append(Vector3(v[k], v[k + 1], v[k + 2]))
	return out
