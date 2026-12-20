extends RefCounted
## Etap 11B: reguły płynnych przejść animacji (animation-config.yaml z modów) – przeniesione z OpenMW 0.51:
## components/sceneutil/animblendrules.cpp (wczytanie, dopasowanie z „*” na początku/końcu i „$” – ta sama grupa,
## ostatnia pasująca reguła wygrywa), components/resource/animblendrulesmanager.cpp (reguły globalne
## animations/animation-config.yaml + reguły pliku animacji modelu dopisane na końcu), apps/openmw/mwrender/
## animblendcontroller.cpp (funkcje wygładzania). Działa tylko przy [Game] smooth animation transitions = true
## (domyślnie false, jak w OpenMW).
##
## Pliki: world/anim_blend.json z konwertera (pliki .yaml/.json z modów w kolejności VFS) nad domyślnym plikiem
## OpenMW (godot/lua/omw/animations/animation-config.yaml z tools/build_mw_lua.sh). YAML: podzbiór używany przez te
## pliki (mapa „blending_rules” z listą map wartości skalarnych, komentarze „#”); JSON – parser Godota.

const GLOBAL_PATH := "animations/animation-config.yaml"

var files := {}            # ścieżka VFS (małe litery) → tekst
var _cache := {}           # ścieżka → reguły (Array) albo null
var warnings: PackedStringArray = []

static func split_rule_name(full: String) -> Array:
	var f := full.to_lower()
	var i := f.find(":")
	if i < 0:
		return [f.strip_edges(), ""]
	return [f.substr(0, i).strip_edges(), f.substr(i + 1).strip_edges()]

## Minimalny YAML: {"blending_rules": [{from, to, easing, duration}, …]} albo null, gdy plik nie jest mapą.
static func parse_yaml(text: String):
	var root := {}
	var cur_key := ""
	var cur_item = null
	for raw in text.split("\n"):
		var line := String(raw)
		var hash := _comment_pos(line)
		if hash >= 0:
			line = line.substr(0, hash)
		if line.strip_edges().is_empty():
			continue
		var indent := line.length() - line.lstrip(" ").length()
		var s := line.strip_edges()
		if indent == 0 and s.ends_with(":"):
			cur_key = s.trim_suffix(":").strip_edges()
			root[cur_key] = []
			cur_item = null
			continue
		if indent == 0 and s.contains(":"):
			var kv := _kv(s)
			root[kv[0]] = kv[1]
			continue
		if cur_key.is_empty() or not root.get(cur_key) is Array:
			return null
		if s.begins_with("- "):
			cur_item = {}
			(root[cur_key] as Array).append(cur_item)
			s = s.substr(2).strip_edges()
			if s.is_empty():
				continue
		if cur_item == null or not s.contains(":"):
			return null
		var kv2 := _kv(s)
		cur_item[kv2[0]] = kv2[1]
	return root if not root.is_empty() else null

static func _comment_pos(line: String) -> int:
	var q := ""
	for i in line.length():
		var c := line[i]
		if q != "":
			if c == q:
				q = ""
		elif c == "\"" or c == "'":
			q = c
		elif c == "#":
			return i
	return -1

static func _kv(s: String) -> Array:
	var i := s.find(":")
	var k := s.substr(0, i).strip_edges()
	var v := s.substr(i + 1).strip_edges()
	if v.length() >= 2 and ((v.begins_with("\"") and v.ends_with("\"")) or (v.begins_with("'") and v.ends_with("'"))):
		return [k, v.substr(1, v.length() - 2)]
	if v.is_valid_float():
		return [k, float(v)]
	return [k, v]

## AnimBlendRules::fromFile: reguły (from, to, duration, easing – wszystkie wymagane) albo null.
func load_rules(path: String):
	var p := path.to_lower()
	if _cache.has(p):
		return _cache[p]
	var res = null
	var text = files.get(p)
	if text == null and p.ends_with(".yaml"):
		text = files.get(p.trim_suffix(".yaml") + ".json")     # OpenMW: .json, gdy brak .yaml
	if text != null:
		var root = JSON.parse_string(text) if String(text).strip_edges().begins_with("{") else parse_yaml(text)
		if not root is Dictionary:
			warnings.append("Can't parse file '%s'. Check that it's a valid YAML/JSON file." % p)
		elif not (root as Dictionary).has("blending_rules"):
			warnings.append("'blending_rules' object not found in '%s' file!" % p)
		else:
			var rules := []
			for it in root.blending_rules:
				if it is Dictionary and it.has("from") and it.has("to") and it.has("duration") and it.has("easing"):
					var f := split_rule_name(str(it.from))
					var t := split_rule_name(str(it.to))
					rules.append({"from_group": f[0], "from_key": f[1], "to_group": t[0], "to_key": t[1],
						"duration": float(it.duration), "easing": str(it.easing)})
				else:
					warnings.append("Warning: Blending rule '%s->%s' is missing some properties. File: '%s'." % [
						str(it.get("from", "undefined")) if it is Dictionary else "undefined",
						str(it.get("to", "undefined")) if it is Dictionary else "undefined", p])
			res = rules if not rules.is_empty() else null
	_cache[p] = res
	return res

## AnimBlendRulesManager::getRules(path, overridePath): aktorzy – globalne + plik animacji; obiekty – tylko plik.
func rules_for(kf_path: String, actor: bool) -> Array:
	var own := kf_path.to_lower().get_basename() + ".yaml"
	var base = load_rules(GLOBAL_PATH if actor else own)
	if base == null:
		return []
	var out: Array = (base as Array).duplicate()
	if actor:
		var ov = load_rules(own)
		if ov != null:
			out.append_array(ov)
	return out

static func _fits(s: String, rule: String) -> bool:
	return rule == "*" or s == rule or (rule.begins_with("*") and s.ends_with(rule.substr(1))) \
		or (rule.ends_with("*") and s.begins_with(rule.substr(0, rule.length() - 1)))

## AnimBlendRules::findBlendingRule – od ostatniej reguły (najwyższy priorytet).
static func find_rule(rules: Array, from_group: String, from_key: String, to_group: String, to_key: String):
	var fg := from_group.to_lower()
	var fk := from_key.to_lower()
	var tg := to_group.to_lower()
	var tk := to_key.to_lower()
	for i in range(rules.size() - 1, -1, -1):
		var r: Dictionary = rules[i]
		var from_ok: bool = _fits(fg, r.from_group) and (String(r.from_key).is_empty() or _fits(fk, r.from_key))
		var to_ok: bool = (_fits(tg, r.to_group) or (r.to_group == "$" and tg == fg)) \
			and (String(r.to_key).is_empty() or _fits(tk, r.to_key))
		if from_ok and to_ok:
			return r
	return null

## animblendcontroller.cpp: Easings (nieznana nazwa – sineOut, jak w OpenMW z ostrzeżeniem).
static func ease(name: String, x: float) -> float:
	match name:
		"linear": return x
		"sineOut": return sin(x * PI / 2.0)
		"sineIn": return 1.0 - cos(x * PI / 2.0)
		"sineInOut": return -(cos(PI * x) - 1.0) / 2.0
		"cubicOut": return 1.0 - pow(1.0 - x, 3)
		"cubicIn": return x * x * x
		"cubicInOut": return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3) / 2.0
		"quartOut": return 1.0 - pow(1.0 - x, 4)
		"quartIn": return x * x * x * x
		"quartInOut": return 8.0 * x * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 4) / 2.0
		"springOutWeak": return 1.0 - exp(-4.0 * x) * cos(1.5 * PI * x)
		"springOutMed": return 1.0 - exp(-3.0 * x) * cos(1.5 * PI * x)
		"springOutStrong": return 1.0 - exp(-2.0 * x) * cos(1.5 * PI * x)
		"springOutTooMuch": return 1.0 - exp(-1.0 * x) * cos(1.5 * PI * x)
	return sin(x * PI / 2.0)

## Konfiguracja gry: domyślny plik OpenMW + pliki z konwersji (mody wygrywają).
static func from_game(data_world_dir: String):
	var r = load("res://scripts/mw/mw_anim_blend_rules.gd").new()
	var builtin := ProjectSettings.globalize_path("res://lua/omw/" + GLOBAL_PATH)
	if FileAccess.file_exists(builtin):
		r.files[GLOBAL_PATH] = FileAccess.get_file_as_string(builtin)
	var j = JSON.parse_string(FileAccess.get_file_as_string(data_world_dir.path_join("anim_blend.json"))) \
		if FileAccess.file_exists(data_world_dir.path_join("anim_blend.json")) else null
	if j is Dictionary:
		for k in (j.get("files", {}) as Dictionary):
			r.files[String(k).to_lower()] = String(j.files[k])
	return r
