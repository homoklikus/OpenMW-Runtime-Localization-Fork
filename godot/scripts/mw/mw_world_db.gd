class_name MWWorldDB
extends RefCounted
## Warstwa danych świata wspólna dla gry i Construction Set 2.0.
##
## Warstwy (od najniższej):
##   1. import  – <data_root>/world/…  (generowany przez konwerter z ESM/ESP; tylko do odczytu)
##   2. projekt – <project_root>/overrides/cells/<plik>.json (zmiany z CS 2.0: modified/added/deleted)
## Referencje identyfikowane są stabilnym `sid` ("plik-źródłowy#refnum"), więc ponowny import modów
## nie gubi zmian projektu.

const OVERRIDE_FORMAT := "mwgodot-overrides"

var data_root: String
var project_root: String
var _index: Array = []
var _objects: Dictionary = {}
var _cells: Dictionary = {}       # key → Dictionary (po nałożeniu nadpisań)
var _raw_cells: Dictionary = {}   # key → Dictionary (sam import)
var _terrain: Dictionary = {}
var load_errors: Array[String] = []
## Siatka wszystkich komórek zewnętrznych danych (index.json „exteriors”); null – konwersja sprzed eksportu 28.
var esm_exteriors = null

## WorldModel::getOrCreateExterior: komórka zewnętrzna spoza danych (tworzona w grze – onNewExterior).
func exterior_in_data(g: Vector2i) -> bool:
	if esm_exteriors == null:
		return true      # konwersja sprzed wersji 28 (brak listy „exteriors”): nie wiadomo, które komórki są w ESM
	return (esm_exteriors as Dictionary).has(g)

func _init(data: String, project := "") -> void:
	data_root = data
	project_root = project
	var idx = _read_json(world_path(data_root, "index.json"))
	if idx is Dictionary:
		_index = idx.get("cells", [])
		if idx.has("exteriors"):
			esm_exteriors = {}
			for g in idx.exteriors:
				esm_exteriors[Vector2i(int(g[0]), int(g[1]))] = true
	var objs = _read_json(world_path(data_root, "objects.json"))
	if objs is Dictionary:
		_objects = objs

## Etap 11: plik świata (rel względem world/) – najpierw z katalogu danych profilu, potem z katalogów bazowych
## (świat profilu z modami zawiera tylko pliki różne od świata konwersji bazowej – converter WorldOverlay).
static func world_path(root: String, rel: String) -> String:
	var p := root.path_join("world").path_join(rel)
	if FileAccess.file_exists(p):
		return p
	for r in MWModelCache.base_roots:
		var q := String(r).path_join("world").path_join(rel)
		if FileAccess.file_exists(q):
			return q
	return p

## Plik zasobu (rel względem katalogu danych) – z profilu albo z konwersji bazowej.
func resolve_path(rel: String) -> String:
	return MWModelCache.resolve_root(data_root, rel).path_join(rel)

func wpath(rel: String) -> String:
	return world_path(data_root, rel)

static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

static func _write_json(path: String, obj) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(obj, " ", false))
	f.close()
	return DirAccess.rename_absolute(tmp, path)

func cell_index() -> Array:
	return _index

func find_cell(key: String) -> Dictionary:
	# indeks klucz → wpis (pierwszy o danym kluczu, jak przegląd liniowy), odbudowywany przy zmianie listy
	if not (is_same(_index_by_key_src, _index) and _index_by_key_size == _index.size()):
		_index_by_key.clear()
		for c in _index:
			var k = c["key"]
			if not _index_by_key.has(k):
				_index_by_key[k] = c
		_index_by_key_src = _index
		_index_by_key_size = _index.size()
	return _index_by_key.get(key, {})

var _index_by_key := {}
var _index_by_key_src = null
var _index_by_key_size := -1

var _ext_names = null

## WorldModel::findCell dla świata zewnętrznego: klucz pierwszej komórki o nazwie (albo wyświetlanej nazwie regionu, jak
## „Solstheim, Hirstaang Forest” dla „Hirstaang Forest Region”) name; „” – brak. regions: id małymi literami → {name}.
func find_exterior_by_name(name: String, regions := {}) -> String:
	if _ext_names == null:
		_ext_names = {}
		for c in _index:
			var k := String(c["key"])
			if not k.begins_with("ext:"):
				continue
			var nm = c.get("name")
			var rg = c.get("region")
			if rg is String and not String((regions.get((rg as String).to_lower(), {}) as Dictionary).get("name", "")).is_empty():
				rg = String(regions[(rg as String).to_lower()].name)
			for x in ([nm] if nm is String and not (nm as String).is_empty() else ([rg] if rg is String else [])):
				if not _ext_names.has(String(x).to_lower()):
					_ext_names[String(x).to_lower()] = k
	return String(_ext_names.get(name.to_lower(), ""))

func exterior_key(g: Vector2i) -> String:
	return "ext:%d,%d" % [g.x, g.y]

var _object_overrides = null

## Rekord bazowy z nałożonymi zmianami projektu (overrides/objects.json: id → pola).
var created: Dictionary = {}   # etap 7d: GameState.created – obiekty utworzone w grze (mikstury, przedmioty zaklęte)
var _potion_models := {}
const CREATED_TYPES := {"potion": "ALCH", "weapon": "WEAP", "armor": "ARMO", "clothing": "CLOT", "book": "BOOK",
	"activator": "ACTI", "door": "DOOR", "light": "LIGH", "misc": "MISC", "probe": "PROB", "static": "STAT",
	"ingredient": "INGR", "container": "CONT", "npc": "NPC_", "creature": "CREA"}

## Obiekt rekordu utworzonego w grze: przedmiot zaklęty – obiekt przedmiotu źródłowego, mikstura – obiekt
## z tym samym modelem; kamień dusz z duszą („id@stworzenie”) – obiekt kamienia.
func _created_object(id: String) -> Dictionary:
	if id.contains("@"):
		return get_object(id.get_slice("@", 0))
	for file in created:
		var rec = created[file].get(id)
		if not rec is Dictionary:
			continue
		var o := {}
		if rec.has("source_object"):
			o = (_objects.get(String(rec.source_object), {}) as Dictionary).duplicate(true)
		elif file == "potion":
			if _potion_models.is_empty():
				for k in _objects:
					if String(_objects[k].get("type", "")) == "ALCH":
						_potion_models[String(_objects[k].get("model", "")).to_lower()] = k
			var src = _potion_models.get(String(rec.get("model", "")).to_lower())
			if src != null:
				o = (_objects[src] as Dictionary).duplicate(true)
		if o.is_empty():
			o = {"model": rec.get("model", "")}
			if String(rec.get("model", "")) != "":     # world.createRecord: model z rekordu (GLB konwersji, jeśli jest)
				# ścieżka GLB konwersji (jak MWLuaHostExt.model_glb): meshes/…/x.glb małymi literami
				var glb := String(rec.model).replace("\\", "/").to_lower().strip_edges()
				if not glb.begins_with("meshes/"):
					glb = "meshes/" + glb
				if glb.ends_with(".nif"):
					glb = glb.substr(0, glb.length() - 4) + ".glb"
				o["glb"] = glb
				o["glb_ok"] = FileAccess.file_exists(resolve_path(glb))
		if file == "npc":
			# obiekt NPC – wygląd z rekordu (rasa, głowa, włosy; części ciała buduje MWActorVisual)
			o.erase("glb")
			o.erase("glb_ok")
			for k in ["race", "head", "hair"]:
				if String(rec.get(k, "")) != "":
					o[k] = rec[k]
		elif file == "creature" and o.has("glb"):
			# animacje stworzenia: x<model>.anim.json obok modelu (jak eksport obiektów konwertera)
			var an := String(o.glb).get_base_dir().path_join("x" + String(o.glb).get_file().get_basename() + ".anim.json")
			if FileAccess.file_exists(resolve_path(an)):
				o["anim"] = an
		o["type"] = CREATED_TYPES.get(file, String(o.get("type", "MISC")))
		o["id"] = id
		o["name"] = rec.get("name", id)
		o.erase("script")
		if String(rec.get("script", "")) != "" and rec.has("lua_created"):
			o["script"] = rec.script
		return o
	return {}

var record_lookup := Callable()        # (plik rekordów, id) → rekord – ustawia main (MWActorVisual.record)
var _record_objects := {}

## Obiekt z rekordu, którego nie ma w objects.json (eksport < 32 zawiera tylko obiekty umieszczone w komórkach):
## przedmioty z ekwipunków i list poziomowanych, stworzenia i NPC stawiani skryptem – model z konwersji.
func _record_object(id: String) -> Dictionary:
	if _record_objects.has(id):
		return _record_objects[id]
	var o := {}
	if record_lookup.is_valid() and not id.is_empty():
		for file in RECORD_TYPES:
			var rec: Dictionary = record_lookup.call(file, id)
			if rec.is_empty():
				continue
			o = {"type": RECORD_TYPES[file], "id": String(rec.get("id", id)), "name": String(rec.get("name", id)), "source": String(rec.get("source", ""))}
			for k in ["model", "script", "race", "head", "hair", "open_sound", "close_sound"]:
				if rec.get(k) != null and String(rec[k]) != "":
					o[k] = rec[k]
			if o.has("model") and file != "npc":
				var glb := String(o.model).replace("\\", "/").to_lower().strip_edges()
				if not glb.begins_with("meshes/"):
					glb = "meshes/" + glb
				glb = glb.get_basename() + ".glb"
				o["glb"] = glb
				o["glb_ok"] = FileAccess.file_exists(resolve_path(glb))
				var an := glb.get_base_dir().path_join("x" + glb.get_file().get_basename() + ".anim.json")
				if FileAccess.file_exists(resolve_path(an)):
					o["anim"] = an
			if file == "light":
				var fl := int(rec.get("flags", 0))
				o["light"] = {"radius": rec.get("radius", 0), "color": (rec.get("color", [255, 255, 255]) as Array).slice(0, 3), "flags": fl,
					"time": rec.get("time", -1), "negative": fl & 4 != 0, "flicker": fl & 8 != 0, "pulse": fl & 0x80 != 0,
					"off_default": fl & 0x20 != 0, "carry": fl & 2 != 0}
			break
	_record_objects[id] = o
	return o

const RECORD_TYPES := {"weapon": "WEAP", "armor": "ARMO", "clothing": "CLOT", "book": "BOOK", "misc": "MISC", "ingredient": "INGR",
	"potion": "ALCH", "apparatus": "APPA", "lockpick": "LOCK", "probe": "PROB", "repair": "REPA", "light": "LIGH", "creature": "CREA",
	"npc": "NPC_", "container": "CONT", "activator": "ACTI", "door": "DOOR"}

## Identyfikatory wszystkich obiektów (Console::listNames – ESMStore::listIdentifier).
func object_ids() -> Array:
	return _objects.keys()

func get_object(base_id: String) -> Dictionary:
	var o: Dictionary = _objects.get(base_id.to_lower(), {})
	if o.is_empty():
		if not created.is_empty() or base_id.contains("@"):
			var c := _created_object(base_id.to_lower())
			if not c.is_empty():
				return c
		return _record_object(base_id.to_lower())
	var ov: Dictionary = object_overrides().get(base_id.to_lower(), {})
	if ov.is_empty():
		return o
	var r := o.duplicate(true)
	for k in ov:
		r[k] = ov[k]
	r["project_modified"] = true
	return r

func object_overrides() -> Dictionary:
	if _object_overrides == null:
		_object_overrides = {}
		if not project_root.is_empty():
			var d = _read_json(project_root.path_join("overrides/objects.json"))
			if d is Dictionary:
				_object_overrides = d.get("objects", {})
	return _object_overrides

func save_object_override(base_id: String, fields: Dictionary) -> Error:
	if project_root.is_empty():
		return ERR_UNCONFIGURED
	var all := object_overrides().duplicate(true)
	var cur: Dictionary = all.get(base_id.to_lower(), {})
	for k in fields:
		cur[k] = fields[k]
	all[base_id.to_lower()] = cur
	_object_overrides = all
	return _write_json(project_root.path_join("overrides/objects.json"),
		{"format": "mwgodot-object-overrides", "version": 1, "objects": all})

## Konflikty modów w komórce: referencje zmieniane przez więcej niż jeden plik + nadpisania projektu.
func cell_conflicts(key: String) -> Array:
	var out := []
	for r in get_cell(key).get("refs", []):
		var chain: Array = r.get("overridden", [])
		if not chain.is_empty() or r.get("project_modified", false):
			var full := chain.duplicate()
			full.append(r.get("source", "?"))
			if r.get("project_modified", false):
				full.append("projekt")
			out.append({"sid": r["sid"], "base": r.get("base", ""), "chain": full})
	return out

func objects() -> Dictionary:
	return _objects

## Komórki zewnętrzne utworzone w grze (WorldModel::createExteriorCell – poza danymi): pusta komórka z wodą
## na poziomie morza, bez terenu; obiekty trafiają do niej ze stanu gry (np. ryby z cellhandlers.lua).
var created_exteriors := {}

func create_exterior(g: Vector2i) -> void:
	created_exteriors[exterior_key(g)] = g

func raw_cell(key: String) -> Dictionary:
	if not _raw_cells.has(key):
		var info := find_cell(key)
		if info.is_empty() and created_exteriors.has(key):
			var g: Vector2i = created_exteriors[key]
			var o := MWCoords.mw_to_godot(Vector3(g.x * MWCoords.CELL_SIZE, g.y * MWCoords.CELL_SIZE, 0.0))
			_raw_cells[key] = {"key": key, "name": "", "interior": false, "grid": [g.x, g.y], "refs": [], "flags": 0,
				"has_water": true, "water_height_m": 0.0, "origin_godot": [o.x, 0.0, o.z], "created": true}
			return _raw_cells[key]
		if info.is_empty():
			return {}
		var c = _read_json(world_path(data_root, String(info["file"])))
		_raw_cells[key] = c if c is Dictionary else {}
	return _raw_cells[key]

func override_path(key: String) -> String:
	var info := find_cell(key)
	if project_root.is_empty() or info.is_empty():
		return ""
	return project_root.path_join("overrides").path_join(info["file"])

func get_overrides(key: String) -> Dictionary:
	var p := override_path(key)
	if p.is_empty():
		return {}
	var o = _read_json(p)
	return o if o is Dictionary else {}

## Komórka po nałożeniu nadpisań projektu.
func get_cell(key: String) -> Dictionary:
	if _cells.has(key):
		return _cells[key]
	var raw := raw_cell(key)
	if raw.is_empty():
		return {}
	var c: Dictionary = raw.duplicate(true)
	var ov := get_overrides(key)
	if not ov.is_empty():
		var deleted: Dictionary = {}
		for sid in ov.get("deleted", []):
			deleted[sid] = true
		var modified: Dictionary = ov.get("modified", {})
		var refs: Array = []
		var orphans: Array = []
		for r in c["refs"]:
			if deleted.has(r["sid"]):
				continue
			if modified.has(r["sid"]):
				var m: Dictionary = modified[r["sid"]]
				for k in m:
					r[k] = m[k]
				r["project_modified"] = true
			refs.append(r)
		for sid in modified:
			var found := false
			for r in refs:
				if r["sid"] == sid:
					found = true
					break
			if not found:
				orphans.append(sid)  # referencja usunięta z modów – zmiana projektu bez celu
		for a in ov.get("added", []):
			var r: Dictionary = a.duplicate(true)
			r["project_added"] = true
			refs.append(r)
		c["refs"] = refs
		if not orphans.is_empty():
			c["override_orphans"] = orphans
	_cells[key] = c
	return c

func invalidate(key := "") -> void:
	if key.is_empty():
		_cells.clear()
	else:
		_cells.erase(key)

func save_overrides(key: String, ov: Dictionary) -> Error:
	var p := override_path(key)
	if p.is_empty():
		return ERR_UNCONFIGURED
	ov["format"] = OVERRIDE_FORMAT
	ov["version"] = 1
	ov["cell"] = key
	var err := _write_json(p, ov)
	invalidate(key)
	return err

func terrain_override_path(g: Vector2i) -> String:
	return "" if project_root.is_empty() else project_root.path_join("overrides/terrain/%d_%d.json" % [g.x, g.y])

## Teren komórki (import + ewentualne nadpisanie projektu z CS 2.0).
func get_terrain(rel: String) -> Dictionary:
	if rel.is_empty():
		return {}
	if not _terrain.has(rel):
		var t = _read_json(world_path(data_root, rel))
		var td: Dictionary = t if t is Dictionary else {}
		if not td.is_empty() and td.has("grid"):
			var g := Vector2i(int(td["grid"][0]), int(td["grid"][1]))
			var p := terrain_override_path(g)
			if not p.is_empty():
				var ov = _read_json(p)
				if ov is Dictionary:
					for k in ov:
						if k not in ["format", "version", "grid"]:
							td[k] = ov[k]
					td["project_modified"] = true
		_terrain[rel] = td
	return _terrain[rel]

## Komórka zewnętrzna bez rekordu LAND (także utworzona w grze): OpenMW buduje płaski teren na wysokości
## ESM::Land::DEFAULT_HEIGHT (−2048 j.) z teksturą _land_default (Scene::loadCell → addHeightField z domyślnymi
## wysokościami, Terrain::Storage dla braku danych) – dno pod wodą, na którym stoją aktorzy.
const LAND_DEFAULT_HEIGHT := -2048.0

func default_terrain(g: Vector2i) -> Dictionary:
	var rel := "default:%d_%d" % [g.x, g.y]
	if not _terrain.has(rel):
		var n := 9
		var h := PackedFloat32Array()
		h.resize(n * n)
		h.fill(LAND_DEFAULT_HEIGHT / MWCoords.UNITS_PER_METER)
		var size_m := MWCoords.CELL_SIZE / MWCoords.UNITS_PER_METER
		var o := MWCoords.mw_to_godot(Vector3(g.x * MWCoords.CELL_SIZE, g.y * MWCoords.CELL_SIZE, 0.0))
		var tex := "textures/_land_default.png"
		_terrain[rel] = {"grid": [g.x, g.y], "size": n, "spacing_m": size_m / (n - 1), "cell_size_m": size_m,
			"origin_godot": [o.x, 0.0, o.z], "heights_f32_b64": Marshalls.raw_to_base64(h.to_byte_array()),
			"height_min_m": h[0], "height_max_m": h[0], "texture_palette": [tex], "default_land": true}
	return _terrain[rel]

func save_terrain_override(g: Vector2i, ov: Dictionary) -> Error:
	var p := terrain_override_path(g)
	if p.is_empty():
		return ERR_UNCONFIGURED
	var err := _write_json(p, ov)
	_terrain.erase("terrain/%d_%d.json" % [g.x, g.y])
	return err
