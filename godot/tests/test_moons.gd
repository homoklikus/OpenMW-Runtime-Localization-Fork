extends SceneTree
## Etap 10: księżyce Masser i Secunda jak OpenMW (MoonModel, weather.cpp; Moon, skyutil.cpp; sky.frag paintMoon).
## Tabela odniesienia tests/data/moon_ref.json = wynik MoonModel::calculateState z kodu OpenMW 0.51 (wyciągniętego
## dosłownie do tools/moon_ref.cpp, wartości Moons_* z domyślnych OpenMW) dla dni 0–50 co pół godziny.
## godot --headless --path godot -s res://tests/test_moons.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const W := preload("res://scripts/mw/mw_weather.gd")

var failures: Array[String] = []
var checks := 0
var report := {}

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

var vm

func call_(fname: String, args := []):
	return vm._call(null, fname, args.map(func(a): return ["num", a]), vm.Ctx.new())

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var w = W.new()
	w.load("")
	var ms: Array = w.moons()
	check(is_equal_approx(ms[0].size, 55.0) and is_equal_approx(ms[1].size, 20.0), "rozmiary Moons_*_Size")
	var f := FileAccess.open("res://tests/data/moon_ref.json", FileAccess.READ)
	var rows: Array = JSON.parse_string(f.get_as_text())
	var bad := [0, 0, 0, 0]
	var phases := {}
	var visible := 0
	for r in rows:
		var day := int(r[0])
		var hour := float(r[1])
		for i in 2:
			var st: Dictionary = ms[i].state(day, hour)
			var o := 2 + i * 4
			if absf(float(st.angle) - float(r[o])) > 0.01:
				bad[0] += 1
				if bad[0] <= 8:
					print("ANGLE ", [day, hour, i, st.angle, r[o]])
			if int(st.phase) != int(r[o + 1]):
				bad[1] += 1
			if absf(float(st.shadow_blend) - float(r[o + 2])) > 0.001:
				bad[2] += 1
			if absf(float(st.alpha) - float(r[o + 3])) > 0.001:
				bad[3] += 1
			phases[int(r[o + 1])] = true
			if float(r[o + 3]) > 0.0:
				visible += 1
	report["rows"] = rows.size()
	report["mismatch"] = bad
	check(rows.size() == 51 * 48, "tabela odniesienia (%d)" % rows.size())
	check(phases.size() == 8 and visible > 500, "tabela obejmuje 8 faz i widoczne księżyce (%d)" % visible)
	check(bad[0] == 0, "kąt od horyzontu = MoonModel::angle (%d różnic)" % bad[0])
	check(bad[1] == 0, "faza = MoonModel::phase (%d różnic)" % bad[1])
	check(bad[2] == 0, "mieszanie cienia = shadowBlend (%d różnic)" % bad[2])
	check(bad[3] == 0, "alfa = earlyMoonShadowAlpha × hourlyAlpha (%d różnic)" % bad[3])
	# kierunek (Moon::setState): rotX(kąt) · rotZ(oś) · (0, 1, 0)
	var ax: Array = W.MoonModel.direction_mw({"angle": 90.0, "axis": 35.0})
	check((ax[0] as Vector3).distance_to(Vector3(0, 0, 1)) < 1e-5, "kąt 90° – księżyc w zenicie")
	ax = W.MoonModel.direction_mw({"angle": 0.0, "axis": 0.0})
	check((ax[0] as Vector3).distance_to(Vector3(0, 1, 0)) < 1e-5, "kąt 0°, oś 0° – horyzont północny")
	ax = W.MoonModel.direction_mw({"angle": 30.0, "axis": 50.0})
	var dv: Vector3 = ax[0]
	check(absf(dv.length() - 1.0) < 1e-5 and absf(dv.dot(ax[1])) < 1e-5 and absf(dv.dot(ax[2])) < 1e-5,
		"kwadrat księżyca zwrócony do kamery (osie u, v ⟂ kierunku)")

	# w grze: parametry nieba, GetMasserPhase/GetSecundaPhase, TurnMoonRed/White
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var env = main.envr
	env.time_running = false
	env.forced_weather = "clear"
	env.pick_weather()
	env.game_hour = 23.0
	env.apply()
	var dd: int = env.time_day()
	var st0: Dictionary = ms[0].state(dd, 23.0)
	var dirs: PackedVector3Array = env.sky_mat.get_shader_parameter("moon_dir")
	var exp0: Vector3 = MWEnvironment._mw_to_godot(W.MoonModel.direction_mw(st0)[0])
	check(dirs.size() == 2 and dirs[0].distance_to(exp0) < 1e-4, "kierunek Massera w niebie (dzień %d, kąt %.1f)" % [dd, st0.angle])
	var halfs: PackedFloat32Array = env.sky_mat.get_shader_parameter("moon_half")
	check(halfs.size() == 2 and absf(halfs[0] - 0.5 * 450.0 * 55.0 / 115.0 / 1000.0) < 1e-5, "rozmiar Massera: 450 × 55/115 w odległości 1000")
	# 0.52: kopuła gwiazd z czasu gry, −360° na 4 dni (noc: obrót w shaderze = current_night_roll)
	var roll0 := float(env.sky_mat.get_shader_parameter("night_roll"))
	check(absf(roll0 - fmod((dd * 24.0 + 23.0) * -TAU / 96.0, TAU)) < 1e-4, "obrót gwiazd z czasu gry: %s" % roll0)
	var atmo: PackedVector4Array = env.sky_mat.get_shader_parameter("moon_atmo")
	var glare := w.num("Weather_Clear_Glare_View", 1.0)
	check(atmo.size() == 2 and absf(atmo[0].w - float(st0.alpha) * glare) < 1e-4, "przezroczystość = alfa × Glare_View (%.2f)" % atmo[0].w)
	vm = main.scripts
	var sc = self
	var mp := float(sc.call_("getmasserphase", []))
	check(mp == float(W.MOON_PHASE_INT[int(st0.phase)]), "GetMasserPhase = Moon::getPhaseInt (%d)" % int(mp))
	var st1: Dictionary = ms[1].state(dd, 23.0)
	check(float(sc.call_("getsecundaphase", [])) == float(W.MOON_PHASE_INT[int(st1.phase)]), "GetSecundaPhase")
	check(not vm.missing.has("getmasserphase") and not vm.missing.has("getsecundaphase"), "fazy bez wpisu „missing”")
	sc.call_("turnmoonred", [])
	var bl: PackedVector3Array = env.sky_mat.get_shader_parameter("moon_blend")
	var red := w.colour("Moons_Script_Color")              # wartość gamma (shader nieba bez dekodowania sRGB)
	check(env.moon_red and bl[1].distance_to(Vector3(red.r, red.g, red.b) * float(st1.shadow_blend)) < 1e-4 and
		bl[0].distance_to(Vector3.ONE * float(st0.shadow_blend)) < 1e-4, "TurnMoonRed: Secunda w Moons_Script_Color, Masser biały")
	sc.call_("turnmoonwhite", [])
	bl = env.sky_mat.get_shader_parameter("moon_blend")
	check(not env.moon_red and bl[1].distance_to(Vector3.ONE * float(st1.shadow_blend)) < 1e-4, "TurnMoonWhite")
	check(not vm.missing.has("turnmoonred"), "TurnMoonRed bez wpisu „missing”")
	main.queue_free()
	await _frames(2)
	report["checks"] = checks
	print("RESULT ", JSON.stringify({"ok": failures.is_empty(), "failures": failures, "report": report}))
	quit(0 if failures.is_empty() else 1)
