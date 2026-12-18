extends RefCounted
## Obiekty na horyzoncie (roadmapa 2.5, część 2) – jak MWRender::ObjectPaging OpenMW 0.51 dla kawałków dalekiego
## terenu poza aktywną siatką ([Terrain] object paging): referencje z komórek kawałka typu Static, Activator, Door
## (Container – tylko w kawałkach mniejszych niż 2 komórki: typeFilter(type, far)), bez ukrytych znaczników
## i wyłączonych obiektów (RefTracker::mDisabled), pominięte, gdy promień kuli granicznej modelu × skala jest mniejszy
## niż odległość od punktu widzenia × object paging min size × min size merge factor (mSizeCache). Instancje tego
## samego modelu w kawałku – razem (MultiMesh zamiast scalania geometrii), bez kolizji, świateł i cząsteczek.

const TYPES_NEAR := ["STAT", "ACTI", "DOOR", "CONT"]
const TYPES_FAR := ["STAT", "ACTI", "DOOR"]

var db                                       # MWWorldDB
var state = null                             # MWGameState (wyłączone/usunięte obiekty, zmienione położenie)
var models                                   # MWModelCache
var min_size := 0.01                         # [Terrain] object paging min size
var min_size_merge_factor := 0.3             # [Terrain] object paging min size merge factor
var layer_mask := 1                          # warstwy renderowania obiektów
var _cells := {}                             # "x_y" → [[glb, typ, Transform3D, sid], ...]
var _models := {}                            # glb → {"radius": m, "parts": [[Mesh, Transform3D, material_override]]}
var stats := {"instances": 0, "culled": 0, "models": 0}
var last_groups := {}                        # ostatni kawałek: glb → [Transform3D] (diagnostyka i testy)

## Referencje komórki (x, y) do stronicowania – z pliku komórki (bez pamięci podręcznej MWWorldDB).
func cell_refs(x: int, y: int) -> Array:
	var key := "%d_%d" % [x, y]
	if _cells.has(key):
		return _cells[key]
	var out := []
	var info: Dictionary = db.find_cell(db.exterior_key(Vector2i(x, y)))
	if not info.is_empty():
		var c = JSON.parse_string(FileAccess.get_file_as_string(String(db.data_root).path_join("world").path_join(String(info["file"]))))
		if c is Dictionary:
			for r0 in c.get("refs", []):
				var base := String(r0.get("base", ""))
				if MWCellBuilder.is_hidden_marker(base):
					continue
				var o: Dictionary = db.get_object(base)
				var t := String(o.get("type", ""))
				if not t in TYPES_NEAR or String(o.get("glb", "")).is_empty() or o.get("glb_ok") == false:
					continue
				out.append([String(o["glb"]), t, MWCoords.ref_transform(r0), String(r0.get("sid", "")), r0])
	_cells[key] = out
	return out

## Model: części siatek (widoczne; ze skinningiem – w pozie wiązania, jak CopyOp: getSourceGeometry) z przekształceniem względem korzenia i promień kuli granicznej [m].
func model_info(glb: String) -> Dictionary:
	if _models.has(glb):
		return _models[glb]
	var info := {"radius": 0.0, "parts": []}
	var inst: Node3D = models.instantiate(glb)
	if inst != null:
		var aabb := AABB()
		var first := true
		var stack: Array = [[inst, Transform3D.IDENTITY]]
		while not stack.is_empty():
			var e: Array = stack.pop_back()
			var n: Node = e[0]
			var xf: Transform3D = e[1]
			if n is Node3D and not (n as Node3D).visible:
				continue
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:                    # RigGeometry – geometria źródłowa (poza wiązania)
					var mesh := mi.mesh
					if mi.get_surface_override_material_count() > 0:
						var has_ov := false
						for s in mi.get_surface_override_material_count():
							if mi.get_surface_override_material(s) != null:
								has_ov = true
						if has_ov and mesh is ArrayMesh:
							mesh = (mesh as ArrayMesh).duplicate()
							for s in mi.get_surface_override_material_count():
								if mi.get_surface_override_material(s) != null:
									(mesh as ArrayMesh).surface_set_material(s, mi.get_surface_override_material(s))
					info.parts.append([mesh, xf, mi.material_override])
					var b := xf * mi.get_aabb()
					aabb = b if first else aabb.merge(b)
					first = false
			if n is CollisionObject3D or n is Light3D or n is GPUParticles3D or n is CPUParticles3D:
				continue
			for c in n.get_children():
				var cx: Transform3D = xf * (c as Node3D).transform if c is Node3D else xf
				stack.append([c, cx])
		if not first:
			info.radius = maxf(aabb.position.length(), aabb.end.length())    # kula wokół korzenia modelu
		inst.free()
	_models[glb] = info
	stats.models = _models.size()
	return info

## Instancje obiektów kawałka (o – lewy dolny róg w komórkach, s – rozmiar) dla punktu widzenia p (jednostki MW):
## glb → [Transform3D].
func groups_for(o: Vector2i, s: int, p: Vector3) -> Dictionary:
	var types := TYPES_NEAR if s < 2 else TYPES_FAR
	var ms := min_size * min_size_merge_factor if min_size_merge_factor > 0.0 else min_size
	var groups := {}                                   # glb → [Transform3D]
	for cy in s:
		for cx in s:
			for r in cell_refs(o.x + cx, o.y + cy):
				if not r[1] in types:
					continue
				var xf: Transform3D = r[2]
				if state != null:
					var cur: Dictionary = state.apply_to_ref(r[4])
					if bool(cur.get("disabled", false)) or bool(cur.get("deleted", false)):
						continue
					if not is_same(cur, r[4]):
						xf = MWCoords.ref_transform(cur)
				var mi := model_info(String(r[0]))
				if mi.parts.is_empty():
					continue
				var sc := xf.basis.get_scale().x
				var radius_u: float = float(mi.radius) * MWCoords.UNITS_PER_METER * sc
				var d2 := MWCoords.godot_to_mw(xf.origin).distance_squared_to(p)
				if radius_u * radius_u < d2 * ms * ms:
					stats.culled += 1
					continue
				if not groups.has(r[0]):
					groups[r[0]] = []
				groups[r[0]].append(xf)
	last_groups = groups
	var n := 0
	for g in groups:
		n += (groups[g] as Array).size()
	stats.instances += n
	return groups

## Węzeł obiektów jednego kawałka (MultiMesh na część modelu) – diagnostyka i testy.
func build(o: Vector2i, s: int, p: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Objects_%d_%d_%d" % [o.x, o.y, s]
	var groups := groups_for(o, s, p)
	for glb in groups:
		var mi := model_info(glb)
		var xfs: Array = groups[glb]
		for part in mi.parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.layers = layer_mask
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part[2] != null:
				mmi.material_override = part[2]
			root.add_child(mmi)
	root.set_meta("mw_paged_instances", groups.values().reduce(func(a, v): return a + (v as Array).size(), 0))
	return root

# --- wspólne MultiMesh dla wszystkich kawałków --------------------------------------------------------------
## Instancje modelu ze wszystkich rysowanych kawałków w jednym MultiMesh na część modelu (zamiast osobnych na
## kawałek – liczba wywołań rysowania jak przy scalaniu w ObjectPaging, nie mnożona przez liczbę kawałków).
var batch_root: Node3D = null
var _chunk_groups := {}                      # klucz kawałka → glb → [Transform3D]
var _dirty := {}                             # glb → true
var _mmis := {}                              # glb → [MultiMeshInstance3D]

## Przygotowanie kawałka po kawałku (wczytanie danych komórek i modeli do pamięci podręcznych) z limitem czasu:
## true – wszystko gotowe (add_chunk już bez odczytu z dysku), false – przerwane po terminie (µs, Time.get_ticks_usec),
## kontynuacja w następnej klatce. Wcześniej cały kawałek naraz – do ~130 ms w klatce po wczytaniu komórek
## (profil wczytywania § 20).
func prepare_step(o: Vector2i, s: int, deadline_us: int) -> bool:
	var types := TYPES_NEAR if s < 2 else TYPES_FAR
	for cy in s:
		for cx in s:
			var key := "%d_%d" % [o.x + cx, o.y + cy]
			var fresh := not _cells.has(key)
			var refs := cell_refs(o.x + cx, o.y + cy)
			if fresh and Time.get_ticks_usec() > deadline_us:
				return false
			for r in refs:
				if r[1] in types and not _models.has(String(r[0])):
					model_info(String(r[0]))
					if Time.get_ticks_usec() > deadline_us:
						return false
	return true

func add_chunk(key: String, o: Vector2i, s: int, p: Vector3) -> void:
	var g := groups_for(o, s, p)
	_chunk_groups[key] = g
	for glb in g:
		_dirty[glb] = true

func remove_chunk(key: String) -> void:
	var g: Dictionary = _chunk_groups.get(key, {})
	for glb in g:
		_dirty[glb] = true
	_chunk_groups.erase(key)

func has_chunk(key: String) -> bool:
	return _chunk_groups.has(key)

func chunk_keys() -> Array:
	return _chunk_groups.keys()

## Przebudowa MultiMesh modeli zmienionych od ostatniego razu.
func flush() -> void:
	if batch_root == null or _dirty.is_empty():
		return
	for glb in _dirty:
		var xfs := []
		for k in _chunk_groups:
			xfs.append_array((_chunk_groups[k] as Dictionary).get(glb, []))
		var mi := model_info(glb)
		var list: Array = _mmis.get(glb, [])
		if xfs.is_empty():
			for m in list:
				(m as Node).queue_free()
			_mmis.erase(glb)
			continue
		if list.is_empty():
			for part in mi.parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part[0]
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.layers = layer_mask
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if part[2] != null:
					mmi.material_override = part[2]
				batch_root.add_child(mmi)
				list.append(mmi)
			_mmis[glb] = list
		for i in mi.parts.size():
			var mm := (list[i] as MultiMeshInstance3D).multimesh
			var pxf: Transform3D = mi.parts[i][1]
			mm.instance_count = xfs.size()
			for j in xfs.size():
				mm.set_instance_transform(j, (xfs[j] as Transform3D) * pxf)
	_dirty.clear()

func batch_instances() -> int:
	var n := 0
	for glb in _mmis:
		n += ((_mmis[glb] as Array)[0] as MultiMeshInstance3D).multimesh.instance_count
	return n

func clear_batches() -> void:
	for glb in _mmis:
		for m in _mmis[glb]:
			(m as Node).queue_free()
	_mmis.clear()
	_chunk_groups.clear()
	_dirty.clear()
