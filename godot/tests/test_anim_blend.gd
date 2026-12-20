extends SceneTree
## Etap 11B: reguły płynnych przejść animacji (animation-config.yaml) – zachowanie jak AnimBlendRules OpenMW 0.51:
## domyślny plik OpenMW (godot/lua/omw/animations), reguły pliku animacji modelu dopisane na końcu (wygrywają), „*”
## na początku/końcu, „$” (ta sama grupa), JSON zamiast YAML, reguły bez wymaganych pól pomijane z ostrzeżeniem,
## funkcje wygładzania, eksport plików z modów przez konwerter (world/anim_blend.json) i wczytanie w grze.
## godot --headless --path godot -s res://tests/test_anim_blend.gd [-- --world=<katalog world z konwersji>]

var failures: Array[String] = []
var checks := 0
const R := preload("res://scripts/mw/mw_anim_blend_rules.gd")

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _rule(rules: Array, f: String, t: String):
	var ff := R.split_rule_name(f)
	var tt := R.split_rule_name(t)
	return R.find_rule(rules, ff[0], ff[1], tt[0], tt[1])

func _init() -> void:
	var r = R.from_game(arg("world", "/nonexistent"))
	check(r.files.has(R.GLOBAL_PATH), "domyślny plik OpenMW animation-config.yaml")
	var g: Array = r.rules_for("meshes/xbase_anim.kf", true)
	check(g.size() >= 10, "reguły globalne (%d)" % g.size())
	var a = _rule(g, "idle", "walkforward")
	check(a != null and a.easing == "sineOut" and is_equal_approx(a.duration, 0.25), "ogólna reguła * → * (%s)" % [a])
	var b = _rule(g, "idle", "idlesneak")
	check(b != null and b.easing == "springOutWeak" and is_equal_approx(b.duration, 0.4), "→ idlesneak* (%s)" % [b])
	var c = _rule(g, "weapononehanded:chop start", "weapononehanded:chop max attack")
	check(c != null and is_equal_approx(c.duration, 0.05), "*:*start → *:*attack (%s)" % [c])
	var d = _rule(g, "jump:start", "walkforward")
	check(d != null and is_equal_approx(d.duration, 0.1), "jump:start → * (%s)" % [d])
	check(_rule(g, "idle", "inventoryhandtohand") .duration == 0.0, "→ inventory* bez przejścia")
	# plik modelu z moda: dopisany na końcu – wygrywa; „$” – ta sama grupa; reguła bez pól – pominięta
	r.files["meshes/mod/xmod_anim.yaml"] = "# mod\nblending_rules:\n  - from: \"walkforward\"\n    to: \"runforward\"\n" + \
		"    easing: cubicInOut\n    duration: 0.7\n  - from: \"*\"\n    to: \"$\"\n    easing: \"linear\"\n    duration: 0.33\n" + \
		"  - from: \"idle\"\n    to: \"walkback\"\n"
	var m: Array = r.rules_for("meshes/mod/xmod_anim.kf", true)
	check(m.size() == g.size() + 2, "reguły moda dopisane (%d)" % m.size())
	var e = _rule(m, "walkforward", "runforward")
	check(e != null and e.easing == "cubicInOut" and is_equal_approx(e.duration, 0.7), "reguła moda nadpisuje globalną (%s)" % [e])
	var f = _rule(m, "idle1", "idle1")
	check(f != null and is_equal_approx(f.duration, 0.33), "„$” – ta sama grupa (%s)" % [f])
	check(_rule(m, "idle1", "walkforward").duration == 0.25, "„$” nie pasuje do innej grupy")
	check(r.warnings.size() == 1 and r.warnings[0].contains("missing some properties"), "ostrzeżenie o niepełnej regule (%s)" % [r.warnings])
	# obiekt (nie aktor): tylko własny plik; JSON zamiast YAML
	r.files["meshes/obj/door.json"] = '{"blending_rules": [{"from": "*", "to": "open*", "easing": "quartOut", "duration": 1.5}]}'
	var o: Array = r.rules_for("meshes/obj/door.kf", false)
	check(o.size() == 1 and _rule(o, "idle", "open").easing == "quartOut", "obiekt: plik JSON obok animacji (%s)" % [o])
	check(r.rules_for("meshes/obj/other.kf", false).is_empty(), "obiekt bez pliku – bez reguł (OpenMW: brak domyślnych)")
	# funkcje wygładzania (animblendcontroller.cpp)
	check(is_equal_approx(R.ease("linear", 0.3), 0.3) and is_equal_approx(R.ease("sineOut", 1.0), 1.0)
		and is_equal_approx(R.ease("cubicInOut", 0.5), 0.5) and is_equal_approx(R.ease("quartIn", 0.5), 0.0625)
		and R.ease("springOutTooMuch", 0.66) > 1.0, "funkcje wygładzania")
	# eksport z konwertera
	var w := arg("world")
	if not w.is_empty():
		var rw = R.from_game(w)
		var rr: Array = rw.rules_for("meshes/mwgtest/xanim.kf", true)
		var x = _rule(rr, "walkforward", "runforward")
		check(x != null and is_equal_approx(x.duration, 0.9), "plik moda z konwersji (world/anim_blend.json) (%s)" % [x])
	print("RESULT ", JSON.stringify({"test": "anim_blend", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
