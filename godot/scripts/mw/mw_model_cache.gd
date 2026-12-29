class_name MWModelCache
extends RefCounted
const MWLit := preload("res://scripts/mw/mw_lit.gd")
## Wczytywanie modeli GLB w czasie działania (GLTFDocument) z katalogu danych gracza.
## Wyeksportowana gra nie może importować zasobów edytorem, dlatego przekonwertowane dane
## (poza res://) ładujemy dynamicznie i przetwarzamy wg znaczników `extras` z konwertera:
##   mw_collision → kolizja (StaticBody3D), bez siatki widocznej
##   mw_hidden    → węzeł ukryty
##   mw_blend_mode / mw_cull / mw_billboard → ustawienia materiałów

var data_root: String
## Dodatkowe katalogi danych przeszukiwane po data_root (np. wspólna konwersja bazowa, gdy data_root
## to nakładka profilu z modami). Ustawiane przez grę i Construction Set z argumentu --base.
static var base_roots: PackedStringArray = []
var use_baked := true      # wypieczone sceny (.scn, tekstury VRAM) z <data>/baked, jeśli nowsze niż GLB
var _cache := {}           # glb_rel → PackedScene (lub null przy błędzie)
var stats := {"loaded": 0, "failed": 0, "load_ms": 0.0, "instances": 0}
var errors: Array[String] = []

func _init(root: String) -> void:
	data_root = root

## Pierwszy katalog (data_root, potem base_roots), w którym istnieje plik rel.
static func resolve_root(primary: String, rel: String) -> String:
	if FileAccess.file_exists(primary.path_join(rel)):
		return primary
	for r in base_roots:
		if FileAccess.file_exists(r.path_join(rel)):
			return r
	return primary

## Wypieczone sceny są ważne tylko w katalogu, w którym powstały (pełne ścieżki do tekstur .res):
## baked/.bake_version = "wersja|katalog". Inny katalog (przeniesione dane) ⇒ modele z GLB, bez błędów.
var _baked_ok := {}

func _baked_valid(root_dir: String) -> bool:
	if not _baked_ok.has(root_dir):
		var stamp := FileAccess.get_file_as_string(root_dir.path_join("baked/.bake_version")).strip_edges()
		var dir := stamp.get_slice("|", 1)
		_baked_ok[root_dir] = not dir.is_empty() and dir.simplify_path() == root_dir.simplify_path()
	return _baked_ok[root_dir]

const Prof := preload("res://scripts/mw/mw_load_prof.gd")

## Wczytywanie wypieczonych scen w tle przed wejściem do komórek (odpowiednik CellPreloader/[Cells] preload
## w OpenMW): odczyt z dysku i dekodowanie zasobów w wątkach ResourceLoader; get_scene odbiera wynik.
var _pending := {}         # glb_rel → ścieżka .scn wczytywanej w tle (żądanie wysłane)
var _waiting := {}         # glb_rel → ścieżka .scn czekającej na wolny wątek (kolejność wstawiania)
## Najwyżej tyle wczytań w tle naraz (OpenMW: [Cells] preload num threads = 1). Bez limitu setki żądań po
## wejściu w pobliże wielu drzwi zajmowały wszystkie wątki puli – cała gra zwalniała do 7–40 FPS na dziesiątki
## sekund (RTX, profil § 20).
var prefetch_concurrency := 2

func prefetch(glb_rel: String) -> bool:
	if not use_baked or _cache.has(glb_rel) or _pending.has(glb_rel) or _waiting.has(glb_rel):
		return false
	var root_dir := resolve_root(data_root, glb_rel)
	var path := root_dir.path_join(glb_rel)
	var baked := root_dir.path_join("baked").path_join(glb_rel.get_basename() + ".scn")
	if not (_baked_valid(root_dir) and FileAccess.file_exists(baked) and FileAccess.file_exists(path)
			and FileAccess.get_modified_time(baked) >= FileAccess.get_modified_time(path)):
		return false
	if ResourceLoader.has_cached(baked):
		return false
	_waiting[glb_rel] = baked
	pump_prefetch()
	return true

## Wysyła czekające żądania do wolnych miejsc (wołane co klatkę i po każdym zleceniu).
func pump_prefetch() -> void:
	var busy := 0
	for g in _pending:
		if ResourceLoader.load_threaded_get_status(String(_pending[g])) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			busy += 1
	while busy < prefetch_concurrency and not _waiting.is_empty():
		var g: String = _waiting.keys()[0]
		var path: String = _waiting[g]
		_waiting.erase(g)
		if _cache.has(g) or ResourceLoader.has_cached(path):
			continue
		if ResourceLoader.load_threaded_request(path, "PackedScene", false, ResourceLoader.CACHE_MODE_REUSE) == OK:
			_pending[g] = path
			busy += 1

## Zamykanie gry: odbiór żądań wczytania w tle, których nikt nie wykorzystał (Godot trzyma znacznik żądania do
## load_threaded_get – bez odbioru wyciek przy wyjściu, po jednym na model).
func drain_prefetch() -> void:
	_waiting.clear()
	for g in _pending:
		ResourceLoader.load_threaded_get(String(_pending[g]))
	_pending.clear()

## Jeden model wczytany w tle, doprowadzony do postaci gotowej do użycia (get_scene: materiały i ich shadery) – przed
## wejściem do komórki, po jednym na klatkę. Bez tego pierwsze użycie nowej odmiany materiału (pusta pamięć
## shaderów Godota: pierwsza gra, aktualizacja) tworzyło shadery w klatce wczytania komórek, do 0,5 s naraz.
func finish_one_prefetch() -> bool:
	for g in _pending:
		if ResourceLoader.load_threaded_get_status(String(_pending[g])) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var tp := Time.get_ticks_usec()
			get_scene(g)
			Prof.add("prefetch.finish", Time.get_ticks_usec() - tp)
			return true
	return false

func is_pending(glb_rel: String) -> bool:
	return _pending.has(glb_rel) or _waiting.has(glb_rel)

func pending_count() -> int:
	return _pending.size() + _waiting.size()

## Pamięć wczytanych modeli: powyżej CACHE_MAX (duże zestawy modów – Tamriel Data ma ponad 28 tys. modeli) zwalniane są
## najdawniej używane, nieużyte od CACHE_KEEP_MS (OpenMW: Resource::GenericObjectCache, cache expiry delay). Same dane
## gry mieszczą się w limicie. Wołane po zwolnieniu komórek; modele na scenie trzymają własne zasoby.
const CACHE_MAX := 4000
const CACHE_KEEP_MS := 60000
var _used := {}                # glb_rel → chwila ostatniego użycia (ms)

func trim(limit := CACHE_MAX, keep_ms := CACHE_KEEP_MS) -> int:
	if _cache.size() <= limit:
		return 0
	var now := Time.get_ticks_msec()
	var old: Array = _cache.keys().filter(func(g): return now - int(_used.get(g, 0)) >= keep_ms)
	old.sort_custom(func(a, b): return int(_used.get(a, 0)) < int(_used.get(b, 0)))
	var n := mini(old.size(), _cache.size() - limit * 3 / 4)
	for i in n:
		_cache.erase(old[i])
		_used.erase(old[i])
	stats["evicted"] = int(stats.get("evicted", 0)) + n
	return n

func get_scene(glb_rel: String) -> PackedScene:
	_used[glb_rel] = Time.get_ticks_msec()
	if _cache.has(glb_rel):
		return _cache[glb_rel]
	var t0 := Time.get_ticks_usec()
	var tp := t0
	var root_dir := resolve_root(data_root, glb_rel)
	var path := root_dir.path_join(glb_rel)
	var ps: PackedScene = null
	var baked := root_dir.path_join("baked").path_join(glb_rel.get_basename() + ".scn")
	if use_baked and _baked_valid(root_dir) and FileAccess.file_exists(baked) and FileAccess.file_exists(path) \
			and FileAccess.get_modified_time(baked) >= FileAccess.get_modified_time(path):
		_waiting.erase(glb_rel)                       # jeszcze nie wysłana – wczytanie od razu, jak bez prefetch
		if _pending.has(glb_rel):                      # wczytywana w tle (prefetch) – odbiór (czeka tylko na resztę)
			ps = ResourceLoader.load_threaded_get(baked) as PackedScene
			_pending.erase(glb_rel)
			stats.prefetched = stats.get("prefetched", 0) + 1
		else:
			ps = ResourceLoader.load(baked, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
			if Prof.on:
				Prof.add("sync:" + glb_rel, Time.get_ticks_usec() - tp)
		Prof.add("model.scn_load", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
		if ps:
			stats.baked = stats.get("baked", 0) + 1
			ps = _refresh_baked_particles(ps)
			ps = _refresh_baked_collision(ps)
			_attach_maps_packed(ps, path.get_base_dir())
			_refresh_baked_materials(ps)
		Prof.add("model.scn_refresh", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
	if ps == null and FileAccess.file_exists(path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(path, state)
		Prof.add("model.glb_read", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
		if err == OK:
			var root := doc.generate_scene(state)
			if root:
				postprocess(root)
				_own(root, root)
				var cst := MWControllers.apply(root, path.get_base_dir())
				stats.controllers = stats.get("controllers", 0) + cst.controllers
				stats.particles = stats.get("particles", 0) + cst.particles
				# animacje z pliku .kf (konwencja gry: dir/xname.kf → dir/xname.anim.json)
				var anim_path := path.get_base_dir().path_join("x" + path.get_file().get_basename() + ".anim.json")
				var adoc := MWControllers.load_anim_json(anim_path)
				if not adoc.is_empty():
					MWControllers.attach_anim_library(root, adoc)
					stats.anim_libraries = stats.get("anim_libraries", 0) + 1
				_own(root, root)
				attach_maps(root, path.get_base_dir())
				ps = PackedScene.new()
				if ps.pack(root) != OK:
					ps = null
				root.free()
			Prof.add("model.glb_scene", Time.get_ticks_usec() - tp)
			tp = Time.get_ticks_usec()
		else:
			errors.append("%s: błąd GLTF %d" % [glb_rel, err])
	elif ps == null:                                   # (wcześniej także po wczytaniu sceny wypieczonej)
		errors.append("%s: brak pliku" % glb_rel)
	if ps:
		preload("res://scripts/mw/mw_fog_effect.gd").opaque_without_env_fog(ps)
		ps = MWLit.apply_packed(ps, glb_rel)
		Prof.add("model.materials", Time.get_ticks_usec() - tp)
	stats.load_ms += (Time.get_ticks_usec() - t0) / 1000.0
	if ps:
		stats.loaded += 1
	else:
		stats.failed += 1
	_cache[glb_rel] = ps
	return ps

## Wypieczona scena zawiera CPUParticles3D z parametrami kodu z chwili wypiekania (np. siła wiatru
## 62× za duża przed etapem 10). Parametry symulacji ustawiane są od nowa z `extras`, bez ponownego wypiekania.
## Materiały scen wypieczonych starszą wersją kodu: billboardy z zachowaniem skali (BillboardCallback – 2026-12-18),
## cząsteczki z zachowaniem skali (GrowFadeAffector).
static func _refresh_baked_materials(ps: PackedScene) -> void:
	var st := ps.get_state()
	for i in st.get_node_count():
		for j in st.get_node_property_count(i):
			var v = st.get_node_property_value(i, j)
			var mats := []
			if v is Mesh:
				for si in (v as Mesh).get_surface_count():
					mats.append((v as Mesh).surface_get_material(si))
			elif v is Material:
				mats.append(v)
			for m in mats:
				if m is BaseMaterial3D:
					preload("res://scripts/mw/mw_shader_pin.gd").pin(m)      # shader z wczytania w tle – przed zmianą niżej
				if m is BaseMaterial3D and (m as BaseMaterial3D).billboard_mode in [BaseMaterial3D.BILLBOARD_ENABLED,
						BaseMaterial3D.BILLBOARD_PARTICLES]:
					(m as BaseMaterial3D).billboard_keep_scale = true

func _refresh_baked_particles(ps: PackedScene) -> PackedScene:
	var st := ps.get_state()
	var has := false
	for i in st.get_node_count():
		if st.get_node_type(i) == &"CPUParticles3D":
			has = true
			break
	if not has:
		return ps
	var root := ps.instantiate()
	var n := MWControllers.refresh_particles(root)
	var out := ps
	if n > 0:
		_own(root, root)
		var fresh := PackedScene.new()
		if fresh.pack(root) == OK:
			out = fresh
			stats.particles_refreshed = stats.get("particles_refreshed", 0) + n
	root.free()
	return out

## Sceny wypieczone przed obsługą znacznika NC (BulletNifLoader) mają kolizję NC/NCC na zwykłej warstwie: trawa, liny
## i krzewy zatrzymywały aktorów. Warstwa ustawiana od nowa, bez ponownego wypiekania.
static func _refresh_baked_collision(ps: PackedScene) -> PackedScene:
	var st := ps.get_state()
	var nc := false
	var avoid := false                                   # AvoidNode – kształty bez kolizji (lawa)
	for i in mini(st.get_node_count(), 32):
		for j in st.get_node_property_count(i):
			if st.get_node_property_name(i, j) == &"metadata/extras":
				var e = st.get_node_property_value(i, j)
				if not e is Dictionary:
					continue
				avoid = avoid or String((e as Dictionary).get("mw_type", "")) == "AvoidNode"
				if i < 8:                                # znacznik jest w węźle głównym albo jego dziecku
					for sv in (e as Dictionary).get("mw_strings", []):
						nc = nc or String(sv).to_upper().begins_with("NC")
	# btBvhTriangleMeshShape zderza się z obu stron trójkąta, Jolt domyślnie tylko z przodu: przez ścianę dało się przejść od tyłu,
	# a promień (zasięg wzroku, pocisk) ją mijał
	for i in st.get_node_count():
		if st.get_node_type(i) == &"CollisionShape3D":
			for j in st.get_node_property_count(i):
				if st.get_node_property_name(i, j) == &"shape":
					var sh = st.get_node_property_value(i, j)
					if sh is ConcavePolygonShape3D and not (sh as ConcavePolygonShape3D).backface_collision:
						(sh as ConcavePolygonShape3D).backface_collision = true
	if not nc and not avoid:
		return ps
	var root := ps.instantiate()
	var flag := nc_flag(root)
	var layer: int = {"NC": MWCoords.LAYER_VISUAL_ONLY, "NCC": MWCoords.LAYER_CAMERA_ONLY}.get(flag, 1)
	var changed := false
	for b in root.find_children("*", "StaticBody3D", true, false):
		if avoid and b.get_parent() is MeshInstance3D and _under_avoid(b.get_parent()):
			_mark_avoid(b.get_parent())
			b.get_parent().remove_child(b)
			b.free()
			changed = true
			continue
		if layer != 1 and (b as StaticBody3D).collision_layer == 1:
			(b as StaticBody3D).collision_layer = layer
			changed = true
	var out := ps
	if changed:
		var fresh := PackedScene.new()
		_own(root, root)
		if fresh.pack(root) == OK:
			out = fresh
	root.free()
	return out

func instantiate(glb_rel: String) -> Node3D:
	var ps := get_scene(glb_rel)
	if ps == null:
		return null
	stats.instances += 1
	var ti := Time.get_ticks_usec()
	var inst := ps.instantiate() as Node3D
	Prof.add("model.instantiate", Time.get_ticks_usec() - ti)
	return inst

static func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)

static func extras_of(n: Object) -> Dictionary:
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary:
			return e
	return {}

## Przetwarzanie sceny wygenerowanej z GLB (wywoływane raz na model).
static func postprocess(root: Node) -> void:
	var st := {"has_collision": false}  # lambdy GDScript przechwytują zmienne przez wartość
	var meshes: Array[MeshInstance3D] = []
	var coll_nodes: Array[Node] = []
	_walk(root, func(n: Node):
		if n is MeshInstance3D:
			meshes.append(n)
		if extras_of(n).get("mw_collision", false):
			st.has_collision = true
			coll_nodes.append(n)
	)
	var has_collision: bool = st.has_collision
	# BulletNifLoader: znacznik „NC…” w węźle głównym – bez kolizji (VisualOnly), „NCC” – tylko kamera; pusty
	# RootCollisionNode – kolizja kamery z widocznej geometrii
	var layer := 1
	var nc := nc_flag(root)
	if nc == "NC":
		layer = MWCoords.LAYER_VISUAL_ONLY
	elif nc == "NCC":
		layer = MWCoords.LAYER_CAMERA_ONLY
	if has_collision:
		var empty_rcn := true                       # colNode->mChildren.empty(): RootCollisionNode bez dzieci
		for cn in coll_nodes:
			var top: bool = not extras_of(cn.get_parent()).get("mw_collision", false) if cn.get_parent() != null else true
			if not top or cn is MeshInstance3D or cn.get_child_count() > 0:
				empty_rcn = false
		if empty_rcn:
			has_collision = false
			layer = MWCoords.LAYER_CAMERA_ONLY
	for mi in meshes:
		var ex := extras_of(mi)
		var collision: bool = ex.get("mw_collision", false)
		if not collision and mi.mesh:
			var mex := extras_of(mi.mesh)
			collision = mex.get("mw_collision", false)
		if collision:
			if _under_avoid(mi):
				_mark_avoid(mi)
			else:
				_add_static_collision(mi, layer)
			mi.visible = false
			mi.set_meta("mw_collision_only", true)
			continue
		if ex.get("mw_hidden", false):
			mi.visible = false
		_fix_materials(mi, ex)
		if not has_collision and _under_avoid(mi):
			_mark_avoid(mi)
		elif not has_collision and mi.visible and mi.skin == null and not ex.get("mw_no_collision", false):
			# brak RootCollisionNode ⇒ kolizja z całej widocznej geometrii (jak w grze)
			_add_static_collision(mi, layer)
	_walk(root, func(n: Node):
		if n is Node3D and not (n is MeshInstance3D) and extras_of(n).get("mw_hidden", false):
			(n as Node3D).visible = false
	)

## BulletNifLoader: kształty pod węzłem AvoidNode (powierzchnia lawy, wrzący olej) nikogo nie zatrzymują – aktor stoi na dnie pod
## nimi. Służą tylko siatce nawigacji: NPC omijają to miejsce (MWNavmesh, grupa mw_avoid).
const AVOID_GROUP := &"mw_avoid"

static func _under_avoid(n: Node) -> bool:
	while n != null:
		if String(extras_of(n).get("mw_type", "")) == "AvoidNode":
			return true
		n = n.get_parent()
	return false

static func _mark_avoid(mi: MeshInstance3D) -> void:
	mi.add_to_group(AVOID_GROUP, true)

static func _walk(n: Node, f: Callable) -> void:
	f.call(n)
	for c in n.get_children():
		_walk(c, f)

## Znacznik NC węzła głównego modelu (NiStringExtraData w extras.mw_strings): "NC", "NCC" albo "".
## Przedrostek „NC” bez względu na wielkość liter, drugie C w „NCC” – wielką literą.
static func nc_flag(root: Node) -> String:
	var cands: Array = [root]                  # węzeł główny NIF (korzeń sceny glTF albo jego dziecko)
	for c in root.get_children():
		cands.append(c)
	for n in cands:
		for sv in extras_of(n).get("mw_strings", []):
			var t := String(sv)
			if t.to_upper().begins_with("NC"):
				return "NCC" if t.length() > 2 and t[2] == "C" else "NC"
	return ""

## Czy siatka kolizji ma choć jeden trójkąt o niezerowym polu (Jolt nie tworzy kształtu z samych zdegenerowanych).
static func _has_area(shape: ConcavePolygonShape3D) -> bool:
	var f := shape.get_faces()
	for i in range(0, f.size() - 2, 3):
		if (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length_squared() > 1e-14:
			return true
	return false

static func _add_static_collision(mi: MeshInstance3D, layer := 1) -> void:
	if mi.mesh == null:
		return
	var shape := mi.mesh.create_trimesh_shape()
	if shape == null or not _has_area(shape):
		return
	shape.backface_collision = true                  # Bullet: trójkąt zderza się z obu stron
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = layer
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)

## Dodatkowe tekstury materiału (extras konwertera: mw_extra_textures, mw_env_map) → meta mw_maps dla MWLit.
## Rekwizyty bez nich (prawie wszystkie) – bez kosztu poza sprawdzeniem słownika.
static func attach_maps(root: Node, base_dir: String) -> int:
	var n := 0
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.push_front(root)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			for m in [mi.mesh.surface_get_material(s), mi.get_surface_override_material(s)]:
				if m is BaseMaterial3D and _attach_material_maps(m, base_dir):
					n += 1
	return n

static func _attach_material_maps(bm: BaseMaterial3D, base_dir: String) -> bool:
	var ex := extras_of(bm)
	if bm.has_meta("mw_maps") or not (ex.has("mw_extra_textures") or ex.has("mw_env_map")):
		return false
	var src: Dictionary = (ex.get("mw_extra_textures", {}) as Dictionary).duplicate()
	if ex.has("mw_env_map"):
		src["env"] = ex["mw_env_map"]
	var maps := {}
	for slot in src:
		# OpenMW: shader ma jedną mapę „decalMap” – pierwsza naklejka
		var name := "decal" if String(slot) == "decal0" else String(slot)
		if name not in ["dark", "detail", "decal", "env", "bump", "gloss", "glow"]:
			continue
		var tex := _map_texture(base_dir.path_join(String(src[slot].get("uri", ""))).simplify_path())
		if tex == null:
			continue
		var e := {"tex": tex, "uv": int(src[slot].get("texCoord", 0)), "clamp": int(src[slot].get("clamp", 3)) == 0}
		if name == "bump":
			var bm4: Array = src[slot].get("matrix", [1, 0, 0, 1])
			var lum: Array = src[slot].get("luma", [0, 1])
			e["matrix"] = Vector4(bm4[0], bm4[1], bm4[2], bm4[3])
			e["luma"] = Vector2(lum[0], lum[1])
		maps[name] = e
	if maps.is_empty():
		return false
	bm.set_meta("mw_maps", maps)
	return true

static var _map_cache := {}
static func _map_texture(path: String) -> Texture2D:
	if not _map_cache.has(path):
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if img != null:
			img.generate_mipmaps()
		_map_cache[path] = ImageTexture.create_from_image(img) if img != null else null
	return _map_cache[path]

## Scena wypieczona przed dodaniem obsługi tych tekstur: dołączenie przy wczytaniu (materiały są zasobami wspólnymi
## stanu sceny – bez ponownego pakowania).
static func _attach_maps_packed(ps: PackedScene, base_dir: String) -> void:
	var st := ps.get_state()
	for i in st.get_node_count():
		for j in st.get_node_property_count(i):
			var v = st.get_node_property_value(i, j)
			if v is BaseMaterial3D:
				_attach_material_maps(v, base_dir)
			elif v is ArrayMesh:
				for s in (v as ArrayMesh).get_surface_count():
					if (v as ArrayMesh).surface_get_material(s) is BaseMaterial3D:
						_attach_material_maps((v as ArrayMesh).surface_get_material(s), base_dir)

static func _fix_materials(mi: MeshInstance3D, node_extras: Dictionary) -> void:
	if mi.mesh == null:
		return
	var billboard: bool = false
	var bb_mode := 0
	var p := mi.get_parent()
	while p:
		if extras_of(p).get("mw_billboard", false):
			billboard = true
			bb_mode = int(extras_of(p).get("mw_billboard_mode", 0))
			break
		p = p.get_parent()
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if not (m is BaseMaterial3D):
			continue
		var bm := m as BaseMaterial3D
		var ex := extras_of(bm)
		# Godot 4.7 nie włącza już sam kolorów wierzchołków z glTF – ustawiamy jawnie (4.5 robił to automatycznie)
		# (kolory w trybie emisji – mw_color_mode „emission” – tylko w MWLit, nie jako albedo)
		if (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) and ex.get("mw_vertex_colors", true) \
				and String(ex.get("mw_color_mode", "amb_diff")) == "amb_diff":
			bm.vertex_color_use_as_albedo = true
		var bmode: String = ex.get("mw_blend_mode", "")
		if bmode.ends_with("/ONE"):
			bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if ex.get("mw_cull", "") == "front":
			bm.cull_mode = BaseMaterial3D.CULL_FRONT
		if ex.has("mw_alpha") and ex["mw_alpha"].get("test", false):
			bm.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_OFF
		if billboard:
			bm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if bb_mode == 1 else BaseMaterial3D.BILLBOARD_ENABLED
			bm.set_meta("mw_node_billboard", {1: 5, 2: 6}.get(bb_mode, 4))
			# BillboardCallback (OpenMW nifosg): obrót do kamery z zachowaniem skali węzła – kontrolery skali
			# (np. Plane0x w magic_cast_dst: skala do ~10⁵ w 0,2–0,6 s) działają też na billboardach
			bm.billboard_keep_scale = true
		# Morrowind nie używa PBR: brak odbić, pełna szorstkość
		bm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED if not ex.get("mw_specular_enabled", false) else BaseMaterial3D.SPECULAR_SCHLICK_GGX
