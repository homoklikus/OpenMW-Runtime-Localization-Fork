extends SceneTree
## Roadmapa 2.1: błysk i odblask słońca jak Sun::SunFlashCallback / SunGlareCallback (OpenMW 0.51) – maska
## zapytania (alfa > 0,8), zasłonięcie promieniami z ograniczeniem zmiany 10/s, skala i przezroczystość błysku,
## alfa odblasku z kąta, pory dnia i Glare_View; tarcza słońca × Glare_View, rozmiar jak CelestialBody.
## godot --headless --path godot -s res://tests/test_sunglare.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const SG := preload("res://scripts/mw/mw_sunglare.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	# maska: koło alfa w środku tekstury
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x + 0.5 - 32, y + 0.5 - 32).length() / 32.0
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if r < 0.3 else 0.2))
	var m: PackedVector2Array = SG.mask_points(img)
	check(m.size() > 20 and m.size() < 60, "maska alfa > 0,8 (%d punktów)" % m.size())
	var maxr := 0.0
	for p in m:
		maxr = maxf(maxr, p.length())
	check(maxr < 0.16, "punkty maski w rdzeniu (%f)" % maxr)
	check(is_equal_approx(SG.smooth(0.0, 1.0, 0.016), 0.16), "zmiana widoczności ≤ dt × 10")
	check(is_equal_approx(SG.smooth(1.0, 0.0, 0.05), 0.5), "spadek widoczności ≤ dt × 10")
	check(SG.flash_params(0.0) == Vector2.ZERO, "zasłonięte – bez błysku")
	check(SG.flash_params(0.05).is_equal_approx(Vector2(0.05, 0.5)), "v < 0,1 – zanikanie")
	check(SG.flash_params(0.5).is_equal_approx(Vector2(0.8, 1.0)), "v 0,5 – skala 0,8")
	check(SG.flash_params(1.0) == Vector2.ONE, "pełna widoczność")
	var g = SG.new()
	check(is_equal_approx(g.glare_fade(0.0, 1.0, 1.0, 1.0), 0.5), "odblask prosto w słońce = Fader_Max")
	check(is_equal_approx(g.glare_fade(deg_to_rad(15.0), 1.0, 1.0, 1.0), 0.25), "15° – połowa")
	check(g.glare_fade(deg_to_rad(40.0), 1.0, 1.0, 1.0) == 0.0, "poza 30° – brak")
	check(is_equal_approx(g.glare_fade(0.0, 0.5, 0.5, 0.5), 0.0625), "pora dnia × Glare_View × widoczność")
	g.free()

	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var env = main.envr
	check(env != null, "środowisko")
	if env == null:
		_end()
		return
	check(env.sky_mat.shader.code.contains("sun_radius = 0.22131"), "rozmiar tarczy: atan(225/1000)")
	env.time_running = false
	env.game_hour = 13.0
	env.weather = "clear"
	await _frames(5)
	var sg = env.sunglare
	check(sg != null and sg.fader_color.r <= 1.0, "węzeł odblasku, kolor obcięty do 1")
	var cam := main.get_viewport().get_camera_3d()
	var d_mw: Vector3 = env.wm.sun_disc_direction_mw(13.0)     # odblask liczony dla tarczy (setSunDirection)
	var to_sun := Vector3(d_mw.x, d_mw.z, -d_mw.y).normalized()
	# kamera prosto w słońce, bez przeszkód
	main.player.global_position += Vector3(0, 300, 0)
	main.player.fly = true
	cam.global_transform = Transform3D(Basis.looking_at(to_sun), cam.global_position)
	var full: float = sg.occlusion(cam, to_sun)
	check(full > 0.9, "niebo otwarte – widoczne (%f)" % full)
	# przeszkoda między kamerą a słońcem
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 30, 30)
	cs.shape = bs
	body.add_child(cs)
	main.add_child(body)
	body.global_position = cam.global_position + to_sun * 40.0
	await _frames(3)
	var occ: float = sg.occlusion(cam, to_sun)
	check(occ < 0.05, "zasłonięte bryłą (%f)" % occ)
	check(sg.occlusion(cam, to_sun, cam.global_position.y + 1.0) == 0.0, "pod wodą – zasłonięte")
	body.queue_free()
	await _frames(3)
	sg.update(cam, to_sun, 1.0, 1.0, true, 1.0)
	# kwadrat błysku: skala w jego własnych osiach – bez rozciągnięcia przy dowolnym kierunku słońca
	var low_sun := Vector3(0.95, 0.16, -0.27).normalized()
	var cam_keep := cam.global_transform
	cam.global_transform = Transform3D(Basis.looking_at(low_sun), cam.global_position)
	for i in 3:
		sg.update(cam, low_sun, 1.0, 1.0, true, 1.0)
	var fb: Basis = sg._flash.global_transform.basis
	check(sg._flash.visible and absf(fb.x.length() - fb.y.length()) < 1e-3 and absf(fb.x.dot(fb.y)) < 1e-3,
		"błysk przy słońcu nisko – kwadrat, nie smuga (%s, %.3f / %.3f)" % [sg._flash.visible, fb.x.length(), fb.y.length()])
	cam.global_transform = cam_keep
	sg.update(cam, to_sun, 1.0, 1.0, true, 1.0)
	# odblask w przestrzeni wyświetlanej (SRC_ALPHA, ONE bez sRGB): 0 + 0,07 → wyświetlane 0,07
	var GE := preload("res://scripts/mw/mw_glare_effect.gd")
	var b0: Color = GE.blend(Color(0, 0, 0), Color(0.07, 0.026, 0.01))
	# wartość wyświetlana = MWGamma.from_scene (tryb gamma: wartość bufora, bufor liniowy: x^(1/2,2))
	var MWG := preload("res://scripts/mw/mw_gamma.gd")
	check(absf(MWG.from_scene(b0.r) - 0.07) < 1e-4 and absf(MWG.from_scene(b0.g) - 0.026) < 1e-4, "odblask dodawany w gamma (%s)" % b0)
	var b1: Color = GE.blend(Color(0.9, 0.9, 0.9), Color(0.5, 0.0, 0.0))
	check(absf(b1.r - 1.0) < 1e-4 and absf(b1.g - 0.9) < 1e-4, "obcięcie do 1 jak bufor 8-bitowy (%s)" % b1)
	check(sg.ratio > 0.9 and sg._flash.visible and sg._glare.visible and sg.glare_alpha > 0.4, "błysk i odblask widoczne (%f, %f)" % [sg.ratio, sg.glare_alpha])
	sg.update(cam, to_sun, 0.0, 1.0, true, 1.0)
	check(not sg._flash.visible and not sg._glare.visible, "Glare_View 0 (pochmurno) – brak")
	# tarcza × Glare_View: pochmurno – 0
	env.weather = "overcast"
	env.wm.current = env.wm.idx("overcast")
	env.wm.next_w = -1
	env.apply()
	var disc: Vector4 = env.sky_mat.get_shader_parameter("sun_disc")
	check(is_zero_approx(disc.w), "pochmurno – tarcza niewidoczna (%s)" % str(disc))
	_end()

func _end() -> void:
	print("RESULT ", JSON.stringify({"test": "sunglare", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
