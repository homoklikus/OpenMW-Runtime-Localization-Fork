class_name MWTerrain
extends RefCounted
## Budowa siatki, materiału i kolizji terenu komórki z pliku world/terrain/<x>_<y>.json.

const SHADER := preload("res://shaders/mw_terrain.gdshader")
const LAYER_SIZE := 256
static var _array_cache := {}  # paleta → Texture2DArray

## Teren komórek z wyprzedzeniem (CellPreloader – Terrain::World::preload): część bez węzłów i serwera renderowania
## liczona w wątku, build() odbiera gotowy wynik. Klucz: katalog danych i komórka.
static var _jobs := {}               # klucz → [id zadania, [wynik], tekst wysokości]
const MAX_JOBS := 32

static func _job_key(t: Dictionary, data_root: String) -> String:
	return "%s|%d|%d" % [data_root, int(t["grid"][0]), int(t["grid"][1])]

static func _palette_key(t: Dictionary) -> String:
	var palette: Array = t.get("texture_palette", [])
	return "|".join(palette if not palette.is_empty() else [""])

static func preload_async(t: Dictionary, data_root: String) -> void:
	if t.is_empty() or t.get("heights_f32_b64") == null or not t.get("grid") is Array:
		return
	var key := _job_key(t, data_root)
	if _jobs.has(key):
		return
	while _jobs.size() >= MAX_JOBS:                       # najstarszy, nieodebrany
		_take(_jobs.keys()[0])
	var copy := t.duplicate()                             # wątek główny dopisuje do słownika pamięć wysokości
	var images := not _array_cache.has(_palette_key(t))
	var holder := [null]
	_jobs[key] = [WorkerThreadPool.add_task(func(): holder[0] = prepare(copy, data_root, true, images), false,
		"terrain preload"), holder, String(t["heights_f32_b64"])]

static func _take(key: String) -> Array:
	var j: Array = _jobs[key]
	_jobs.erase(key)
	WorkerThreadPool.wait_for_task_completion(int(j[0]))
	return [j[1][0], j[2]]

## Zamykanie gry: oczekiwanie na zadania w toku.
static func finish_jobs() -> void:
	for k in _jobs.keys():
		_take(k)

static func build(t: Dictionary, data_root: String, with_collision := true) -> Node3D:
	if t.is_empty() or t.get("heights_f32_b64") == null:
		return null
	var pre = null
	if t.get("grid") is Array and _jobs.has(_job_key(t, data_root)):
		var r := _take(_job_key(t, data_root))
		if r[1] == String(t["heights_f32_b64"]):
			pre = r[0]
	if pre == null:
		pre = prepare(t, data_root, with_collision, not _array_cache.has(_palette_key(t)))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pre.arrays)
	mesh.surface_set_material(0, _material(t, data_root, pre.images))

	var o: Array = t["origin_godot"]
	var root := Node3D.new()
	root.name = "Terrain_%d_%d" % [t["grid"][0], t["grid"][1]]
	root.position = Vector3(o[0], o[1], o[2])
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	root.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "Collision"
		var cs := CollisionShape3D.new()
		cs.shape = pre.shape
		body.add_child(cs)
		root.add_child(body)
	return root

## Dane terenu niezależne od drzewa scen: tablice siatki, kształt kolizji i obrazy warstw (images – gdy palety nie
## ma jeszcze w _array_cache). Wołane także z wątku – bez dostępu do pól statycznych.
static func prepare(t: Dictionary, data_root: String, with_collision: bool, images: bool) -> Dictionary:
	var n: int = t["size"]
	var sp: float = t["spacing_m"]
	var h := Marshalls.base64_to_raw(t["heights_f32_b64"]).to_float32_array()
	var normals := PackedByteArray()
	if t.has("normals_i8_b64"):
		normals = Marshalls.base64_to_raw(t["normals_i8_b64"])
	var colors := PackedByteArray()
	if t.has("colors_u8_b64"):
		colors = Marshalls.base64_to_raw(t["colors_u8_b64"])

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	uvs.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			verts[k] = Vector3(i * sp, h[k], -j * sp)
			if normals.size() >= 3 * n * n:
				var nx := normals.decode_s8(3 * k) / 127.0
				var ny := normals.decode_s8(3 * k + 1) / 127.0
				var nz := normals.decode_s8(3 * k + 2) / 127.0
				norms[k] = Vector3(nx, ny, nz).normalized()
			else:
				norms[k] = Vector3.UP
			if colors.size() >= 3 * n * n:
				cols[k] = Color8(colors[3 * k], colors[3 * k + 1], colors[3 * k + 2])
			else:
				cols[k] = Color.WHITE
			uvs[k] = Vector2(float(i) / (n - 1), float(j) / (n - 1))
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			# wzór „diamond” jak w grze: (x+y) parzyste ⇒ przekątna a–d, nieparzyste ⇒ b–c.
			# Godot: przednie ściany zgodnie z ruchem wskazówek zegara (patrząc z góry)
			if (i + j) % 2 == 0:
				idx.append_array([a, c, d, a, d, b])
			else:
				idx.append_array([a, c, b, b, c, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var shape: ConcavePolygonShape3D = null
	if with_collision:                                    # te same trójkąty co Mesh.create_trimesh_shape()
		var faces := PackedVector3Array()
		faces.resize(idx.size())
		for k in idx.size():
			faces[k] = verts[idx[k]]
		shape = ConcavePolygonShape3D.new()
		shape.backface_collision = true                   # jak w Bullet – z obu stron
		shape.set_faces(faces)
	return {"arrays": arrays, "shape": shape, "images": _layer_images(t, data_root) if images else null}

static func _layer_images(t: Dictionary, data_root: String) -> Array[Image]:
	var palette: Array = t.get("texture_palette", [])
	if palette.is_empty():
		palette = [""]
	var imgs: Array[Image] = []
	for p in palette:
		var img: Image = null
		if not String(p).is_empty():
			img = Image.load_from_file(MWModelCache.resolve_root(data_root, p).path_join(p))
		if img == null:
			img = Image.create(LAYER_SIZE, LAYER_SIZE, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.5, 0.5, 0.45))
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() != LAYER_SIZE or img.get_height() != LAYER_SIZE:
			img.resize(LAYER_SIZE, LAYER_SIZE, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		imgs.append(img)
	return imgs

static func _material(t: Dictionary, data_root: String, images = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/mw/mw_fog_effect.gd").terrain_shader(preload("res://scripts/mw/mw_lit.gd").terrain_base(SHADER))
	var palette: Array = t.get("texture_palette", [])
	if palette.is_empty():
		palette = [""]
	var key := "|".join(palette)
	if not _array_cache.has(key):
		var imgs: Array[Image] = images if images != null else _layer_images(t, data_root)
		var arr := Texture2DArray.new()
		arr.create_from_images(imgs)
		_array_cache[key] = arr
	m.set_shader_parameter("layers", _array_cache[key])
	m.set_shader_parameter("layer_count", float(palette.size()))
	if t.has("texture_grid_u8_b64"):
		var raw := Marshalls.base64_to_raw(t["texture_grid_u8_b64"])
		var im := Image.create_from_data(16, 16, false, Image.FORMAT_R8, raw)
		m.set_shader_parameter("index_map", ImageTexture.create_from_image(im))
	return m

## Wysokości komórki zdekodowane raz (base64 → float32) i zapamiętane w jej słowniku; edycja terenu
## (MWTerrainEditing) usuwa zapamiętaną kopię przy zmianie heights_f32_b64.
const HEIGHTS_CACHE := "_heights_cache"

static func heights(t: Dictionary) -> PackedFloat32Array:
	var c = t.get(HEIGHTS_CACHE)
	if c is PackedFloat32Array:
		return c
	var h := Marshalls.base64_to_raw(t["heights_f32_b64"]).to_float32_array()
	t[HEIGHTS_CACHE] = h
	return h

## Wysokość terenu (m) w punkcie lokalnym komórki – triangulacja taka jak siatki.
static func height_at(t: Dictionary, local: Vector3) -> float:
	var n: int = t["size"]
	var sp: float = t["spacing_m"]
	var h: PackedFloat32Array = heights(t)
	var fx := clampf(local.x / sp, 0, n - 1.001)
	var fy := clampf(-local.z / sp, 0, n - 1.001)
	var i := int(fx)
	var j := int(fy)
	var u := fx - i
	var v := fy - j
	var ha := h[j * n + i]
	var hb := h[j * n + i + 1]
	var hc := h[(j + 1) * n + i]
	var hd := h[(j + 1) * n + i + 1]
	if (i + j) % 2 == 0:  # przekątna a–d
		if u >= v:
			return ha + (hb - ha) * u + (hd - hb) * v
		return ha + (hc - ha) * v + (hd - hc) * u
	if u + v <= 1.0:  # przekątna b–c
		return ha + (hb - ha) * u + (hc - ha) * v
	return hd + (hc - hd) * (1.0 - u) + (hb - hd) * (1.0 - v)
