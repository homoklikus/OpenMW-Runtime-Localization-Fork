extends SceneTree
## Światła jak OpenMW 0.51: LightController (components/sceneutil/lightcontroller.cpp) – migotanie i pulsowanie
## (flagi LIGH Flicker 0x08, FlickerSlow 0x40, Pulse 0x80, PulseSlow 0x100; wygrywa ostatnia ustawiana),
## zanikanie aktora tylko dla świateł z kontrolerem, OffDefault (Light::insertObjectRendering: insertModel bez
## światła, RemoveParticlesVisitor – bez cząsteczek modelu). Bez danych gry.
## godot --headless --path godot -s res://tests/test_light_controller.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

class StubDB:
	extends MWWorldDB
	var objs := {}
	func _init() -> void:
		super("")
	func get_object(base_id: String) -> Dictionary:
		return objs.get(base_id, {})

class StubModels:
	extends MWModelCache
	func _init() -> void:
		super("")
	func instantiate(_glb_rel: String) -> Node3D:
		var m := Node3D.new()
		var cp := CPUParticles3D.new()
		cp.name = "MWParticles"
		m.add_child(cp)
		return m

func _init() -> void:
	_run.call_deferred()

## Przebieg kontrolera przy 60 klatkach/s przez `sec` s: [min, max, liczba zmian kierunku].
func _simulate(ol: OmniLight3D, sec: float) -> Array:
	var lo := 9.0
	var hi := -9.0
	var turns := 0
	var prev := float(ol.get_meta("mw_flicker"))
	var dir := 0
	var t := 0.0
	for i in int(sec * 60.0):
		t += 1.0 / 60.0
		MWCellBuilder.update_light_controller(ol, t)
		var b := float(ol.get_meta("mw_flicker"))
		lo = minf(lo, b)
		hi = maxf(hi, b)
		var d := signi(int(signf(b - prev)))
		if d != 0 and dir != 0 and d != dir:
			turns += 1
		if d != 0:
			dir = d
		prev = b
	return [lo, hi, turns]

func _run() -> void:
	var T := MWCellBuilder.LightType
	check(MWCellBuilder.light_type(0) == T.NORMAL, "bez flag – zwykłe")
	check(MWCellBuilder.light_type(0x8) == T.FLICKER, "0x08 – Flicker")
	check(MWCellBuilder.light_type(0x40) == T.FLICKER_SLOW, "0x40 – FlickerSlow")
	check(MWCellBuilder.light_type(0x80) == T.PULSE, "0x80 – Pulse")
	check(MWCellBuilder.light_type(0x100) == T.PULSE_SLOW, "0x100 – PulseSlow")
	check(MWCellBuilder.light_type(0x8 | 0x100) == T.PULSE_SLOW, "Flicker + PulseSlow – ostatnie ustawiane (PulseSlow)")
	# zwykłe światło: pełny kolor, bez kontrolera; zanikanie aktora go nie dotyczy (LT_Normal: setDiffuse(mDiffuseColor))
	var n0 := OmniLight3D.new()
	MWCellBuilder.configure_light(n0, 256.0, Color.WHITE, 0)
	var e0 := n0.light_energy
	check(not n0.has_meta("mw_ctrl") and is_equal_approx(MWCellBuilder.light_mult(n0), 1.0), "zwykłe: mnożnik 1")
	n0.set_meta("mw_fade", 0.3)
	MWCellBuilder.apply_light_energy(n0)
	check(is_equal_approx(n0.light_energy, e0), "zwykłe: zanikanie aktora bez wpływu")
	# migotanie: jasność początkowa 0,675, zakres faz [0,25; 1], wiele zmian kierunku
	var f := OmniLight3D.new()
	MWCellBuilder.configure_light(f, 256.0, Color.WHITE, 0x8)
	check(is_equal_approx(float(f.get_meta("mw_flicker")), 0.675), "migotanie: jasność początkowa 0,675")
	var ph := float((f.get_meta("mw_ctrl") as Dictionary).phase)
	check(ph >= 0.25 and ph <= 1.0, "migotanie: faza w [0,25; 1] (%.3f)" % ph)
	check(f.is_in_group(MWCellBuilder.CONTROLLED_LIGHTS), "migotanie: w grupie świateł z kontrolerem")
	var rf := _simulate(f, 20.0)
	check(rf[0] >= 0.25 - 0.1 - 1e-3 and rf[1] <= 1.0 + 0.1 + 1e-3, "migotanie: jasność w [0,15; 1,1] (%.3f–%.3f)" % [rf[0], rf[1]])
	check(int(rf[2]) >= 10, "migotanie: zmienia kierunek (%d razy w 20 s)" % rf[2])
	var base := float(f.get_meta("mw_base_energy"))
	check(is_equal_approx(f.light_energy, base * pow(float(f.get_meta("mw_flicker")), 2.2)), "migotanie: energia Godota = bazowa × jasność^2,2")
	f.set_meta("mw_fade", 0.5)
	check(is_equal_approx(MWCellBuilder.light_mult(f), float(f.get_meta("mw_flicker")) * 0.5), "migotanie: × zanikanie aktora")
	# pulsowanie: faza przełącza się 1 ↔ 0,25 – pełne wahania, okres ≈ 2 × 0,75 / (prędkość × 15/s)
	for spec in [[0x80, 0.1, "Pulse"], [0x100, 0.05, "PulseSlow"]]:
		var p := OmniLight3D.new()
		MWCellBuilder.configure_light(p, 256.0, Color.WHITE, int(spec[0]))
		var st: Dictionary = p.get_meta("mw_ctrl")
		st.phase = 1.0
		var period := 2.0 * 0.75 / (float(spec[1]) * 15.0)
		var rp := _simulate(p, period * 5.0)
		check(rp[0] < 0.25 + float(spec[1]) + 0.02 and rp[1] > 1.0 - float(spec[1]) - 0.02, "%s: pełny zakres 0,25–1 (%.3f–%.3f)" % [spec[2], rp[0], rp[1]])
		var turns_exp := 2.0 * 5.0
		check(absf(float(rp[2]) - turns_exp) <= 3.0, "%s: okres ≈ %.1f s (%d zmian kierunku w 5 okresach)" % [spec[2], period, rp[2]])
		p.free()
	# OffDefault: bez światła i bez cząsteczek; zwykłe światło – światło i cząsteczki zostają
	var db := StubDB.new()
	db.objs["candle_off"] = {"type": "LIGH", "glb": "x.glb", "light": {"radius": 128, "color": [255, 200, 100], "flags": 0x20 | 0x40, "off_default": true}}
	db.objs["candle"] = {"type": "LIGH", "glb": "x.glb", "light": {"radius": 128, "color": [255, 200, 100], "flags": 0x40, "off_default": false}}
	var b := MWCellBuilder.new(db, StubModels.new())
	var n_off := b.build_ref({"base": "candle_off", "sid": "c#1", "pos": [0, 0, 0], "rot": [0, 0, 0], "scale": 1.0})
	var n_on := b.build_ref({"base": "candle", "sid": "c#2", "pos": [0, 0, 0], "rot": [0, 0, 0], "scale": 1.0})
	check(n_off.find_children("*", "OmniLight3D", true, false).is_empty(), "OffDefault: bez światła")
	check(n_off.find_children("*", "CPUParticles3D", true, false).is_empty(), "OffDefault: bez cząsteczek modelu")
	var lon := n_on.find_children("*", "OmniLight3D", true, false)
	check(lon.size() == 1 and n_on.find_children("*", "CPUParticles3D", true, false).size() == 1, "zwykła świeca: światło i cząsteczki")
	check(lon.size() == 1 and int(((lon[0] as Node).get_meta("mw_ctrl", {}) as Dictionary).get("type", -1)) == T.FLICKER_SLOW, "zwykła świeca: kontroler FlickerSlow z flag")
	for x in [n0, f, n_off, n_on]:
		x.free()
	await _pause_test()
	print("RESULT ", JSON.stringify({"test": "light_controller", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Dane świateł MWLit odświeżane także w pauzie (komunikat zaraz po zmianie komórki); czas kontrolerów wtedy stoi.
func _pause_test() -> void:
	var ll = load("res://scripts/mw/mw_lit_lights.gd").new()
	root.add_child(ll)
	await process_frame
	await process_frame
	paused = true
	await process_frame
	var t: float = ll.sim_time
	var o := OmniLight3D.new()
	o.add_to_group("mw_point_lights")
	root.add_child(o)
	for _i in 3:
		await process_frame
	check(ll.count == 1, "pauza: nowe światło trafia do danych MWLit (%d)" % ll.count)
	check(is_equal_approx(ll.sim_time, t), "pauza: czas kontrolerów świateł stoi")
	paused = false
	for _i in 2:
		await process_frame
	check(ll.sim_time > t, "po pauzie czas kontrolerów rusza")
	o.free()
	ll.free()
