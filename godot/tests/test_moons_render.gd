extends SceneTree
const MWG := preload("res://scripts/mw/mw_gamma.gd")
## Etap 10: renderowanie księżyca w niebie (sky.frag paintMoon): maska w kolorze nieba zakrywa tło i gwiazdy,
## faza dodawana (kolor × mieszanie cienia), przezroczystość = alfa × Glare_View; kwadrat o boku 450 × Size/125
## w odległości 1000 zwrócony do kamery; TurnMoonRed barwi fazę. Wymaga okna (Xvfb), nie --headless.
## DISPLAY=:78 godot --path godot -s res://tests/test_moons_render.gd

const W := preload("res://scripts/mw/mw_weather.gd")

var failures: Array[String] = []
var checks := 0
var report := {}
var mat: ShaderMaterial
var cam: Camera3D

func _cube(c: Color) -> Cubemap:
	var imgs: Array[Image] = []
	for i in 6:
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(c)
		imgs.append(im)
	var cm := Cubemap.new()
	cm.create_from_images(imgs)
	return cm

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	# --gamma: bufor sceny w wartościach gamma (MWGamma – tryb gry); bez – bufor liniowy (tryb „godot”)
	preload("res://scripts/mw/mw_gamma.gd").set_active("--gamma" in OS.get_cmdline_user_args())
	_run.call_deferred()

## Tekstura 64×64: koło o promieniu 0,45 (alfa 1) w kolorze c, poza nim alfa 0.
func _disc(c: Color, half := false) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x + 0.5, y + 0.5) / 64.0 - Vector2(0.5, 0.5)
			var inside := p.length() < 0.45 and (not half or p.x > 0.0)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0 if inside else 0.0))
	return ImageTexture.create_from_image(img)

func _shot() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()

func _px(img: Image, x: int, y: int) -> Color:
	return img.get_pixel(x, y)

func _run() -> void:
	root.size = Vector2i(400, 400)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MWEnvironment.SKY_SHADER
	mat.shader = sh
	sky.sky_material = mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	root.add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.make_current()
	var sky_c := Color(0.2, 0.3, 0.5)
	var sky_l := sky_c                       # jak MWEnvironment._apply_moons: wartości gamma
	mat.set_shader_parameter("sky_color", Vector3(sky_c.r, sky_c.g, sky_c.b))
	mat.set_shader_parameter("fog_color", Vector3(sky_c.r, sky_c.g, sky_c.b))
	mat.set_shader_parameter("night_fade", 0.0)
	mat.set_shader_parameter("sun_disc", Color(1, 1, 1, 0))
	# Masser: kąt 45°, oś 35° – faza: prawa połowa biała; maska: całe koło (kolor biały → × kolor nieba)
	var st := {"angle": 45.0, "axis": 35.0}
	var ax: Array = W.MoonModel.direction_mw(st)
	var dir := MWEnvironment._mw_to_godot(ax[0])
	var u := MWEnvironment._mw_to_godot(ax[1])
	cam.look_at_from_position(Vector3.ZERO, dir, Vector3.UP)
	var half := 0.5 * 450.0 * 55.0 / 125.0 / 1000.0
	mat.set_shader_parameter("moon0_phase", _disc(Color.WHITE, true))
	mat.set_shader_parameter("moon0_mask", _disc(Color.WHITE))
	mat.set_shader_parameter("moon1_phase", _disc(Color.WHITE))
	mat.set_shader_parameter("moon1_mask", _disc(Color.WHITE))
	mat.set_shader_parameter("moon_dir", PackedVector3Array([dir, Vector3(0, -1, 0)]))
	mat.set_shader_parameter("moon_u", PackedVector3Array([u, Vector3(1, 0, 0)]))
	mat.set_shader_parameter("moon_v", PackedVector3Array([MWEnvironment._mw_to_godot(ax[2]), Vector3(0, 0, 1)]))
	mat.set_shader_parameter("moon_half", PackedFloat32Array([half, 0.01]))
	mat.set_shader_parameter("moon_atmo", PackedVector4Array([Vector4(sky_l.r, sky_l.g, sky_l.b, 1.0), Vector4(0, 0, 0, 1)]))
	mat.set_shader_parameter("moon_blend", PackedVector3Array([Vector3.ONE, Vector3.ONE]))
	mat.set_shader_parameter("moon_on", PackedFloat32Array([1.0, 0.0]))
	var img: Image = await _shot()
	var c := 200
	# rozmiar kątowy: połowa boku / odległość → promień koła 0,45 boku
	var r_px := 0.9 * half / tan(deg_to_rad(15.0)) * 200.0
	report["moon_radius_px"] = r_px
	# strona fazy: oś u kwadratu na ekranie
	var u_scr := Vector2(cam.global_transform.basis.x.dot(u), -cam.global_transform.basis.y.dot(u)).normalized()
	var lit := Vector2(c, c) + u_scr * r_px * 0.5
	var dark := Vector2(c, c) - u_scr * r_px * 0.5
	var outside := Vector2(c, c) + Vector2(r_px * 1.6, 0)
	var cl := _px(img, int(lit.x), int(lit.y))
	var cd := _px(img, int(dark.x), int(dark.y))
	var co := _px(img, int(outside.x), int(outside.y))
	report["lit"] = cl.to_html(false)
	report["dark"] = cd.to_html(false)
	report["sky"] = co.to_html(false)
	check(cl.r > 0.9 and cl.g > 0.9 and cl.b > 0.9, "oświetlona połowa fazy (biała) %s" % cl.to_html(false))
	check(absf(cd.r - co.r) < 0.03 and absf(cd.b - co.b) < 0.03, "cień tarczy w kolorze nieba (maska × kolor nieba) %s / %s" % [cd.to_html(false), co.to_html(false)])
	# gwiazdy zasłonięte przez maskę: noc – niebo czarne, maska w kolorze nieba (czarna) kryje gwiazdy
	mat.set_shader_parameter("sky_color", Vector3.ZERO)
	mat.set_shader_parameter("fog_color", Vector3.ZERO)
	mat.set_shader_parameter("moon_atmo", PackedVector4Array([Vector4(0, 0, 0, 1.0), Vector4(0, 0, 0, 1)]))
	# nocne niebo z kopuły NIF (etap 10, mapy sześcienne zamiast gwiazd proceduralnych): baza – jednolicie
	# białe „gwiazdy”, warstwy przed/za – przezroczyste; maska księżyca rysowana po nocnym niebie (SkyManager)
	mat.set_shader_parameter("night_base", _cube(Color(1, 1, 1, 1)))
	mat.set_shader_parameter("night_pre", _cube(Color(0, 0, 0, 0)))
	mat.set_shader_parameter("night_top", _cube(Color(0, 0, 0, 0)))
	mat.set_shader_parameter("has_night", 1.0)
	mat.set_shader_parameter("night_opacity", 1.0)
	img = await _shot()
	var stars_in := 0
	var stars_out := 0
	for y in range(c - int(r_px * 0.8), c + int(r_px * 0.8)):
		for x in range(c - int(r_px * 0.8), c + int(r_px * 0.8)):
			var pp := Vector2(x, y) - Vector2(c, c)
			if pp.length() < r_px * 0.8 and pp.dot(u_scr) < -r_px * 0.1 and img.get_pixel(x, y).r > 0.2:
				stars_in += 1
	for y in range(0, 60):
		for x in range(0, 400):
			if img.get_pixel(x, y).r > 0.2:
				stars_out += 1
	report["stars_in_shadow"] = stars_in
	report["stars_top"] = stars_out
	check(stars_out > 0 and stars_in == 0, "maska księżyca zasłania gwiazdy (w cieniu %d, poza %d)" % [stars_in, stars_out])
	mat.set_shader_parameter("night_opacity", 0.0)
	# przezroczystość 0 – księżyca nie widać
	mat.set_shader_parameter("sky_color", Vector3(sky_c.r, sky_c.g, sky_c.b))
	mat.set_shader_parameter("fog_color", Vector3(sky_c.r, sky_c.g, sky_c.b))
	mat.set_shader_parameter("moon_atmo", PackedVector4Array([Vector4(sky_l.r, sky_l.g, sky_l.b, 0.0), Vector4(0, 0, 0, 1)]))
	img = await _shot()
	cl = _px(img, int(lit.x), int(lit.y))
	check(absf(cl.r - co.r) < 0.03, "przezroczystość 0 – księżyc niewidoczny %s" % cl.to_html(false))
	# czerwony (TurnMoonRed na tym kwadracie): faza × Moons_Script_Color
	mat.set_shader_parameter("moon_atmo", PackedVector4Array([Vector4(sky_l.r, sky_l.g, sky_l.b, 1.0), Vector4(0, 0, 0, 1)]))
	var red := Color8(255, 20, 20)            # Moons_Script_Color (gamma)
	mat.set_shader_parameter("moon_blend", PackedVector3Array([Vector3(red.r, red.g, red.b), Vector3.ONE]))
	img = await _shot()
	cl = _px(img, int(lit.x), int(lit.y))
	# premultiplied jak paintMoon: maska (kolor nieba) + faza × kolor (dodawana)
	# w przestrzeni gamma jak OpenMW; test bez tablicy gamma – wartość bufora sceny (MWGamma.to_scene: tryb gamma –
	# bez zmian, bufor liniowy – g^2,2) kodowana sRGB na wyjściu Godota
	var eg := (Vector3(sky_c.r, sky_c.g, sky_c.b) + Vector3(red.r, red.g, red.b)).clamp(Vector3.ZERO, Vector3.ONE)
	var ex := Color(MWG.to_scene(eg.x), MWG.to_scene(eg.y), MWG.to_scene(eg.z)).linear_to_srgb()
	check(cl.r > 0.95 and absf(cl.g - ex.g) < 0.03 and absf(cl.b - ex.b) < 0.03, "faza w kolorze skryptu %s (oczekiwane %s)" % [cl.to_html(false), ex.to_html(false)])
	# tarcza słońca (sky.frag paintSun): kolor tekstury, Sun_Disc_*_Color tylko w alfie (SunUpdater – kolor w emisji,
	# której przebieg słońca nie używa) – tarcza na tle nocnym biała mimo pomarańczowego koloru tarczy o zachodzie
	mat.set_shader_parameter("night_opacity", 0.0)
	mat.set_shader_parameter("moon_on", PackedFloat32Array([0.0, 0.0]))
	mat.set_shader_parameter("sky_color", Vector3.ZERO)
	mat.set_shader_parameter("fog_color", Vector3.ZERO)
	mat.set_shader_parameter("sun_dir", dir)
	mat.set_shader_parameter("sun_tex", _disc(Color.WHITE))
	mat.set_shader_parameter("has_sun_tex", 1.0)
	mat.set_shader_parameter("sun_disc", Vector4(1.0, 0.4, 0.1, 1.0))
	img = await _shot()
	var cs := _px(img, c, c)
	report["sun_disc"] = cs.to_html(false)
	check(cs.r > 0.95 and cs.g > 0.95 and cs.b > 0.95, "tarcza słońca w kolorze tekstury, bez koloru tarczy (%s)" % cs.to_html(false))
	mat.set_shader_parameter("sun_disc", Vector4(1.0, 0.4, 0.1, 0.5))
	img = await _shot()
	cs = _px(img, c, c)
	check(absf(cs.r - Color(MWG.to_scene(0.5), 0, 0).linear_to_srgb().r) < 0.03 and absf(cs.r - cs.b) < 0.03, "tarcza: alfa tarczy (mieszanie w gamma) %s" % cs.to_html(false))
	report["checks"] = checks
	print("RESULT ", JSON.stringify({"ok": failures.is_empty(), "failures": failures, "report": report}))
	quit(0 if failures.is_empty() else 1)
