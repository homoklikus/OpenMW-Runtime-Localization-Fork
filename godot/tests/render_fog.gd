extends SceneTree
## Mgła jak fog.glsl OpenMW 0.52 (efekt kompozytora MWFogEffect): mieszanie w przestrzeni wyświetlanej (gamma)
## zamiast liniowej przestrzeni i smoothstep Godota, odległość wzdłuż osi widoku albo radialna, wzór liniowy
## i wykładniczy, sky blending, niebo bez mgły. Wymaga okna (Xvfb), nie --headless.
## DISPLAY=:78 godot --path godot --resolution 256x256 -s res://tests/render_fog.gd

const FogEffect := preload("res://scripts/mw/mw_fog_effect.gd")
const ENV := preload("res://scripts/mw/mw_environment.gd")

var failures: Array[String] = []
var checks := 0
var report := {}

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	# --gamma: bufor sceny w wartościach gamma (MWGamma – tryb gry); bez – bufor liniowy (tryb „godot”)
	preload("res://scripts/mw/mw_gamma.gd").set_active("--gamma" in OS.get_cmdline_user_args())
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _px(x: int, y: int) -> Color:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(x, y)

func _run() -> void:
	root.size = Vector2i(256, 256)
	if not FogEffect.supported():
		print("RESULT ", JSON.stringify({"test": "render_fog", "checks": 0, "failures": [], "skipped": "bez RenderingDevice"}))
		quit(0)
		return
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	ENV.apply_gamma_space(env)
	we.environment = env
	var fx := FogEffect.new()
	var comp := Compositor.new()
	comp.compositor_effects = [fx]
	we.compositor = comp
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.far = 1000.0
	root.add_child(cam)
	cam.current = true
	# ściana prostopadła do osi widoku, 10 m przed kamerą, zasłania dolną połowę kadru (górna – tło jak niebo)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(40, 10)
	mi.mesh = q
	mi.position = Vector3(0, -5, -10)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var obj := Color(0.1, 0.2, 0.05)
	m.albedo_color = obj
	# jak w grze: w trybie gamma (MWGamma) materiał Godota zastąpiony MWLit bez cieniowania – kolor wyświetlany = kolor
	# gry (OpenMW); w buforze liniowym StandardMaterial3D dekoduje kolor z sRGB (wyświetlany sRGB⁻¹(c)^(1/2,2))
	mi.material_override = preload("res://scripts/mw/mw_lit.gd").gamma_material(m)
	root.add_child(mi)
	var lin := obj.srgb_to_linear()
	var d0 := Vector3(pow(lin.r, 1 / 2.2), pow(lin.g, 1 / 2.2), pow(lin.b, 1 / 2.2))
	if preload("res://scripts/mw/mw_gamma.gd").active():
		d0 = Vector3(obj.r, obj.g, obj.b)
	var fogc := Color(0.8, 0.7, 0.6)
	fx.fog_color = fogc
	# 1. bez mgły (koniec bardzo daleko)
	fx.fog_start = 0.0
	fx.fog_end = 1.0e6
	await _frames(3)
	var c := await _px(128, 192)
	report["no_fog"] = [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001)]
	check(absf(c.r - d0.x) < 0.02 and absf(c.g - d0.y) < 0.02, "bez mgły – kolor obiektu %s / %s" % [c, d0])
	# 2. liniowa 0–20 m, odległość wzdłuż osi 10 m ⇒ 0,5, mieszanie w przestrzeni wyświetlanej
	fx.fog_end = 20.0
	await _frames(3)
	c = await _px(128, 250)
	var want := d0.lerp(Vector3(fogc.r, fogc.g, fogc.b), 0.5)
	report["linear_center"] = [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001)]
	check(absf(c.r - want.x) < 0.02 and absf(c.g - want.y) < 0.02 and absf(c.b - want.z) < 0.02,
		"liniowa w gamma: mix(obiekt, mgła, 0,5) %s / %s" % [c, want])
	# 3. ta sama odległość wzdłuż osi na brzegu kadru – bez radialnej mgła taka sama jak w środku
	var e := await _px(5, 250)
	check(absf(e.r - c.r) < 0.02, "odległość wzdłuż osi widoku: brzeg = środek (%s / %s)" % [e.r, c.r])
	# 4. radialna – brzeg dalej (√(10² + ~10²)) ⇒ więcej mgły niż w środku
	fx.radial = true
	await _frames(3)
	var er := await _px(5, 250)
	var cr := await _px(128, 250)
	report["radial_edge"] = snappedf(er.r, 0.001)
	check(er.r > cr.r + 0.05, "radialna: brzeg bardziej zamglony (%s > %s)" % [er.r, cr.r])
	fx.radial = false
	# 5. wykładnicza: 1 − exp(−2 · max(0, d − s/2) / (e − s/2)), s = 0, e = 20, d = 10 ⇒ 1 − e^−1
	fx.exponential = true
	await _frames(3)
	c = await _px(128, 250)
	var fe := 1.0 - exp(-1.0)
	want = d0.lerp(Vector3(fogc.r, fogc.g, fogc.b), fe)
	check(absf(c.r - want.x) < 0.02 and absf(c.b - want.z) < 0.02, "wykładnicza %s / %s" % [c, want])
	fx.exponential = false
	# 6. niebo (tło) bez mgły
	var sky := await _px(128, 20)
	check(sky.r < 0.02, "niebo bez mgły (%s)" % sky)
	# 6a. kolor gry (gamma) jako tło – MWEnvironment.gamma_color: mgła nocy 9/10/11 wyświetlana 9/10/11 jak OpenMW
	# (bez zamiany krzywa sRGB przy czerni dawała 17/18/19)
	env.background_color = ENV.gamma_color(Color8(9, 10, 11))
	await _frames(3)
	var nsky := await _px(128, 20)
	report["night_fog_bg"] = [roundi(nsky.r * 255.0), roundi(nsky.g * 255.0), roundi(nsky.b * 255.0)]
	check(absi(roundi(nsky.r * 255.0) - 9) <= 1 and absi(roundi(nsky.b * 255.0) - 11) <= 1, "tło w kolorze gry 9/10/11 (%s)" % str(report["night_fog_bg"]))
	env.background_color = Color(0, 0, 0)
	await _frames(3)
	# 7. sky blending: far 10,5 m, start 0,8 ⇒ zanik (10,5 − 10) / (10,5 − 8,4) = 0,24², reszta w kolor nieba
	fx.fog_end = 1.0e6
	fx.sky_blending = true
	fx.far = 10.5
	fx.sky_blending_start = 0.8
	await _frames(3)
	c = await _px(128, 250)
	var fade := pow((10.5 - 10.0) / (10.5 - 8.4), 2.0)
	want = Vector3(fogc.r, fogc.g, fogc.b).lerp(d0, fade)
	check(absf(c.r - want.x) < 0.03 and absf(c.g - want.y) < 0.03, "sky blending %s / %s" % [c, want])
	# 8. mgła podwodna 0.52 (computeFog): kamera 1 m nad wodą, ściana 10 m przed kamerą. Punkt na wysokości y ma pod
	# wodą część drogi (−y − 1)/(−y); u = wzór z głębokością zaniku 0,25 i widzialnością 2500 j.; zwykła mgła tylko
	# na odcinku nad wodą
	fx.sky_blending = false
	fx.far = 468.0
	fx.fog_start = 0.0
	fx.fog_end = 20.0
	fx.water_on = true
	fx.water_y = -1.0
	fx.water_ambient = 1.2
	await _frames(3)
	for py in [128 + 10, 128 + 25, 250]:
		c = await _px(128, py)
		var y := -(float(py) + 0.5 - 128.0) / 128.0 * 10.0
		var wd := 10.0 * clampf((-1.0 - y) / -y, 0.0, 1.0)
		var dc := sqrt(1.25)
		var u := clampf(0.0625 / (-0.5 * dc + 0.5 - wd * MWCoords.UNITS_PER_METER / 2500.0) + 0.5 * dc + 0.5, 0.0, 1.0)
		var f8 := (10.0 - wd) / 20.0
		want = d0.lerp(Vector3(0.090195, 0.115685, 0.12745) * 1.2, u).lerp(Vector3(fogc.r, fogc.g, fogc.b), f8)
		report["underwater_%d" % py] = [snappedf(c.r, 0.001), snappedf(want.x, 0.001)]
		check(absf(c.r - want.x) < 0.02 and absf(c.g - want.y) < 0.02 and absf(c.b - want.z) < 0.02, "mgła podwodna, wiersz %d: %s / %s" % [py, c, want])
	# kamera pod wodą i komórka bez wody – zwykła mgła
	want = d0.lerp(Vector3(fogc.r, fogc.g, fogc.b), 0.5)
	fx.water_y = 1.0
	await _frames(3)
	c = await _px(128, 250)
	check(absf(c.r - want.x) < 0.02, "kamera pod wodą – bez mgły podwodnej %s / %s" % [c, want])
	fx.water_on = false
	fx.water_y = -1.0
	await _frames(3)
	c = await _px(128, 250)
	check(absf(c.r - want.x) < 0.02, "komórka bez wody – bez mgły podwodnej %s / %s" % [c, want])
	fx.fog_end = 1.0e6
	# odblask słońca (MWGlareEffect): czarne tło + 0,07 w przestrzeni wyświetlanej → wyświetlane 0,07, nie 0,29
	fx.sky_blending = false
	var gfx = preload("res://scripts/mw/mw_glare_effect.gd").new()
	comp.compositor_effects = [fx, gfx]
	gfx.add_color = Color(0.07, 0.026, 0.01)
	gfx.active = true
	await _frames(3)
	var gsky := await _px(128, 20)
	report["glare_sky"] = [snappedf(gsky.r, 0.001), snappedf(gsky.g, 0.001), snappedf(gsky.b, 0.001)]
	check(absf(gsky.r - 0.07) < 0.015 and absf(gsky.g - 0.026) < 0.015, "odblask dodany w gamma (%s)" % gsky)
	gfx.active = false
	await _frames(3)
	check((await _px(128, 20)).r < 0.02, "odblask wyłączony – tło bez zmian")
	# błysk: biała tekstura z alfą 0,5 mieszana w gamma – na czarnym tle wyświetlane 0,5 (liniowo byłoby ~0,73)
	var fimg := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	fimg.fill(Color(1, 1, 1, 0.5))
	gfx.flash_tex = ImageTexture.create_from_image(fimg)
	gfx.flash_center = Vector2(0.5, 0.5)
	gfx.flash_half = Vector2(0.25, 0.25)
	gfx.flash_opacity = 1.0
	await _frames(3)
	var fin := await _px(128, 100)
	var fout := await _px(5, 20)
	report["flash"] = [snappedf(fin.r, 0.001), snappedf(fout.r, 0.001)]
	check(absf(fin.r - 0.5) < 0.03 and fout.r < 0.02, "błysk mieszany w gamma, tylko w kwadracie (%s / %s)" % [fin, fout])
	gfx.flash_opacity = 0.0
	# materiały sceny modelu: nieprzezroczyste bez mgły środowiska (liczy ją efekt), przezroczyste – z mgłą Godota
	var root3 := Node3D.new()
	for tr in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA]:
		var mm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sm := StandardMaterial3D.new()
		sm.transparency = tr
		bm.material = sm
		mm.mesh = bm
		root3.add_child(mm)
		mm.owner = root3
	var ps := PackedScene.new()
	ps.pack(root3)
	root3.free()
	var was: bool = FogEffect.in_use
	FogEffect.in_use = true
	FogEffect.opaque_without_env_fog(ps)
	FogEffect.in_use = was
	var inst := ps.instantiate()
	var flags := []
	for ch in inst.get_children():
		flags.append(((ch as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D).disable_fog)
	inst.free()
	check(flags == [true, true, false], "mgła środowiska: wyłączona dla nieprzezroczystych i alfa-testu, zostaje dla przezroczystych %s" % [flags])
	print("RESULT ", JSON.stringify({"test": "render_fog", "checks": checks, "failures": failures, "report": report}))
	# koniec jak w grze (main._exit_tree): wątek rysowania nie może wołać efektu, gdy skrypty są już zwalniane
	comp.compositor_effects = []
	await process_frame
	RenderingServer.force_sync()
	quit(0 if failures.is_empty() else 1)
