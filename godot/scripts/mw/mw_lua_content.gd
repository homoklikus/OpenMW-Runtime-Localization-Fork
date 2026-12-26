extends RefCounted
## Etap 11B, blok C: magazyn danych dla openmw.content (skrypty LOAD, contentbindings.cpp OpenMW 0.51) i odczytu
## rekordów w układzie Lua (godot/mwlua/mwport/records.lua).
##
## Rekordy konwersji: MWActorVisual (world/records/<plik>.json, wczytane do pamięci) – zmiana słownika w pamięci jest
## widoczna dla wszystkich odczytów rekordów portu w tej sesji (jak ESMStore::insertStatic). Statyki nie mają pliku
## rekordów – są tylko obiektami świata (world/objects.json). Obiekty świata (model, nazwa, skrypt referencji) są
## uzupełniane dla typów z referencjami w komórkach, o ile identyfikator nie należy już do obiektu innego typu
## (osobne magazyny typów w ESMStore).

var main
var host
var loads := 0                  # skrypty LOAD wykonane (MWLuaRuntime: po onContentFilesLoaded)

func _init(h) -> void:
	host = h
	main = h.main

func _store():
	return main.builder.actors if main.get("builder") != null and main.builder != null else null

func _file_dict(file: String) -> Dictionary:
	var st = _store()
	if st == null:
		return {}
	return st._all(file)

func ids(file: String) -> Array:
	if file == "static":
		var out := []
		for k in main.db._objects:
			var o = main.db._objects[k]
			if o is Dictionary and String(o.get("type", "")) == "STAT":
				out.append(String(k))
		for k in _created(file):
			out.append(String(k))
		return out
	var d := _file_dict(file)
	var out := []
	for k in d:
		if String(k) != "format":
			out.append(String(k))
	for k in _created(file):
		if not d.has(k):
			out.append(String(k))
	if file == "magiceffect":
		# efekty z plików wg numeru, potem dodane przez skrypty LOAD w kolejności dodania
		var base := out.filter(func(k): return int(k) < 100000)
		base.sort_custom(func(a, b): return int(a) < int(b))
		out = base + out.filter(func(k): return int(k) >= 100000)
	return out

func raw(file: String, key: String) -> Variant:
	if file == "static":
		var o = main.db._objects.get(key.to_lower())
		if not (o is Dictionary) or String(o.get("type", "")) != "STAT":
			var c = _created(file).get(key.to_lower())
			return {"id": String(c.id), "model": String(c.get("model", ""))} if c is Dictionary else null
		return {"id": String(o.get("id", key)), "model": String(o.get("model", ""))}
	var d := _file_dict(file)
	var r = d.get(key)
	if not (r is Dictionary):
		r = _created(file).get(key)
	return (r as Dictionary).duplicate(true) if r is Dictionary else null

## Rekordy utworzone w grze (GameState.created – zapisywane z grą, ESMStore dynamic).
func _created(file: String) -> Dictionary:
	var c = main.state.created.get(file) if main.get("state") != null and main.state != null else null
	return c if c is Dictionary else {}

## World::createRecord: nowy rekord dynamiczny (identyfikator generowany, zapisywany z grą).
func create(file: String, rec: Dictionary) -> String:
	var created: Dictionary = main.state.created
	if not created.has(file):
		created[file] = {}
	# ESMStore::generateId: RefId::generated(mDynamicCount++) – licznik OpenMW od 0, licznik portu (wspólny
	# z alchemią i zaklinaniem) od 1
	var nid := "generated:0x%x" % (int(main.state.created_next) - 1)
	main.state.created_next = int(main.state.created_next) + 1
	var r := rec.duplicate(true)
	r["id"] = nid
	r["lua_created"] = true
	created[file][nid] = r
	return nid

const OBJECT_KEYS := ["name", "model", "script"]

func put(file: String, key: String, rec: Dictionary, object_type) -> void:
	var k := key.to_lower()
	if file != "static":
		var d := _file_dict(file)
		var cur = d.get(k)
		var r := rec.duplicate(true)
		if cur is Dictionary and cur.has("source") and not r.has("source"):
			r["source"] = cur.source
		r["lua_content"] = true
		d[k] = r
	if object_type == null or String(object_type) == "":
		return
	var o = main.db._objects.get(k)
	if o is Dictionary and String(o.get("type", "")) != String(object_type):
		return                                     # identyfikator należy do obiektu innego typu
	var obj: Dictionary = (o as Dictionary).duplicate(true) if o is Dictionary else {"type": String(object_type), "id": String(rec.get("id", key))}
	for ok in OBJECT_KEYS:
		if rec.has(ok):
			obj[ok] = rec[ok]
	var model := String(obj.get("model", ""))
	if model != "":
		var glb := preload("res://scripts/mw/mw_lua_host_ext.gd").model_glb(model)
		obj["glb"] = glb
		obj["glb_ok"] = FileAccess.file_exists(main.db.data_root.path_join(glb)) if main.db.get("data_root") != null else false
	main.db._objects[k] = obj

func erase(file: String, key: String, object_type) -> void:
	var k := key.to_lower()
	if file != "static":
		_file_dict(file).erase(k)
	var o = main.db._objects.get(k)
	if o is Dictionary and object_type != null and String(o.get("type", "")) == String(object_type):
		main.db._objects.erase(k)

# --- GMST (GameSettingsContentStore) i zmienne globalne (GlobalsContentStore) ---------------------------------

func gmst(key: String) -> Variant:
	var r = _file_dict("gmst").get(key.to_lower())
	if not (r is Dictionary):
		return null
	match String(r.get("type", "")):
		"float": return float(r.value)
		"int", "short", "long": return int(r.value)
		"string": return String(r.get("value", ""))
	return ""                                      # ESM::VT_None → pusty tekst

func gmst_id(key: String) -> String:
	var r = _file_dict("gmst").get(key.to_lower())
	return String(r.get("id", key)) if r is Dictionary else key

## ESM::GameSetting: tekst → VT_String; liczba – VT_Int, gdy całkowita i (bez preferencji float albo nie daje
## się zapisać jako float), inaczej VT_Float; preferencja float: istniejący rekord float albo id zaczynające się od „f”.
func set_gmst(id: String, v) -> void:
	var d := _file_dict("gmst")
	var k := id.to_lower()
	if v == null:
		d.erase(k)
		return
	var cur = d.get(k)
	var r: Dictionary = (cur as Dictionary).duplicate() if cur is Dictionary else {"id": id}
	var prefer_float: bool = String(r.get("type", "")) == "float" if cur is Dictionary else k.begins_with("f")
	if v is String:
		r["type"] = "string"
		r["value"] = v
	else:
		var f := float(v)
		var iv := int(f)
		var f32 := PackedFloat32Array([f])[0]
		if float(iv) == f and (not prefer_float or f32 != f):
			r["type"] = "int"
			r["value"] = iv
		else:
			r["type"] = "float"
			r["value"] = f32
	r["lua_content"] = true
	d[k] = r

func global(key: String) -> Variant:
	var r = _file_dict("global").get(key.to_lower())
	return float(r.get("value", 0.0)) if r is Dictionary else null

func set_global(id: String, v) -> void:
	var d := _file_dict("global")
	var k := id.to_lower()
	if v == null:
		d.erase(k)
		return
	var cur = d.get(k)
	var r: Dictionary = (cur as Dictionary).duplicate() if cur is Dictionary else {"id": id}
	var prefer_float: bool = cur is Dictionary and String(r.get("type", "")) == "float"
	var f := PackedFloat32Array([float(v)])[0]
	var iv := int(f)
	if float(iv) == f and not prefer_float:
		r["type"] = "long"
		r["value"] = iv
	else:
		r["type"] = "float"
		r["value"] = f
	r["lua_content"] = true
	d[k] = r

## Fallback::Map (openmw.cfg [Fallback] – konwersja: world/fallbacks.json): liczby całkowite, zmiennoprzecinkowe, tekst.
func fallbacks() -> Dictionary:
	var out := {}
	var fb: Dictionary = preload("res://scripts/mw/mw_ui.gd")._fallbacks().fb
	for k in fb:
		var t := String(fb[k])
		var v: Variant = t
		if t.is_valid_int():
			v = int(t)
		elif t.is_valid_float():
			v = float(t)
		out[String(k)] = v
	return out

func call_op(op: String, args: Array) -> Variant:
	match op:
		"records.ids": return ids(String(args[0]))
		"records.raw": return raw(String(args[0]), String(args[1]))
		"records.create": return create(String(args[0]), args[1] if args[1] is Dictionary else {})
		"content.put":
			put(String(args[0]), String(args[1]), args[2] if args[2] is Dictionary else {}, args[3] if args.size() > 3 else null)
			return null
		"content.addStat":
			_store().add_stat_id(String(args[0]), String(args[1]))
			if main.get("script_host") != null and main.script_host != null:
				main.script_host._autocalc_cache.clear()
			return null
		"content.removeStat":
			return _store().remove_stat_id(String(args[0]), String(args[1]))
		"content.erase":
			erase(String(args[0]), String(args[1]), args[2] if args.size() > 2 else null)
			return null
		"content.gmst": return gmst(String(args[0]))
		"content.gmstId": return gmst_id(String(args[0]))
		"content.setGmst":
			set_gmst(String(args[0]), args[1] if args.size() > 1 else null)
			return null
		"content.global": return global(String(args[0]))
		"content.setGlobal":
			set_global(String(args[0]), args[1] if args.size() > 1 else null)
			return null
		"content.fallbacks": return fallbacks()
		"content.loaded":
			loads += 1
			if host.ext != null:
				host.ext._weather_op("weather.contentEnd", [])
			if main.has_method("mechanic_ran") and main.has_method("lua_owns") and main.lua_owns("esm_fallbacks"):
				main.mechanic_ran("esm_fallbacks", "lua")
			return null
	return {"__nope": true}
