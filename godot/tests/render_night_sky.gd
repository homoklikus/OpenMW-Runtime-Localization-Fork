extends SceneTree
## Etap 10: nocne niebo z geometrii kopuły (SkyManager: sky_night_0x.nif) – wypiekanie do mapy sześciennej
## (konwencja ścian samplerCube, odbicie obrazu kamery), alfa wierzchołka jak ModVertexAlphaVisitor::Stars
## (tylko czerwony = 1), wartości gamma bez konwersji sRGB i mieszanie w niebie jak paintAtmosphereNight
## (src·a·opacity + dst·(1 − a·opacity)), obrót mAtmosphereNightRoll. Wymaga okna (Xvfb), nie --headless.
## DISPLAY=:78 godot --path godot --resolution 256x256 -s res://tests/render_night_sky.gd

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

## Czworokąt zwrócony do środka w kierunku `dir` (odległość 20 m, bok 2·half), kolor wierzchołków `vc`.
func _quad(dir: Vector3, half: float, vc: Color, tex: Texture2D, name: String) -> MeshInstance3D:
	var c := dir.normalized() * 20.0
	var u := dir.cross(Vector3.UP if absf(dir.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	var v := u.cross(dir).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [c - u * half - v * half, c + u * half - v * half, c + u * half + v * half, c - u * half + v * half]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(vc)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	mi.set_surface_override_material(0, m)
	return mi

func _tex(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)

func _face_hit(img: Image) -> Vector2:
	# środek ciężkości pikseli z alfą > 0,3 (współrzędne 0..1)
	var acc := Vector2.ZERO
	var n := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			if img.get_pixel(x, y).a > 0.3:
				acc += Vector2(x, y)
				n += 1
	return acc / maxf(n, 1) / float(img.get_width()) if n > 0 else Vector2(-1, -1)

func _run() -> void:
	root.size = Vector2i(256, 256)
	var envr := MWEnvironment.new()
	root.add_child(envr)
	await process_frame
	var model := Node3D.new()
	var orange := Color(0.8, 0.4, 0.2, 0.5)
	# widoczny (czerwony wierzchołków = 1): w kierunku (+X, lekko w górę, lekko −Z)
	model.add_child(_quad(Vector3(1.0, 0.2, -0.5), 1.0, Color(1, 0, 0, 1), _tex(orange), "A"))
	# niewidoczny (czerwony 0,5 → alfa 0) – w kierunku +Z
	model.add_child(_quad(Vector3(0.0, 0.0, 1.0), 3.0, Color(0.5, 1, 1, 1), _tex(Color(1, 1, 1, 1)), "B"))
	var imgs: Array = await envr._bake_dome(model, func(_m, _s): return true)
	check(imgs.size() == 6, "6 ścian mapy (%d)" % imgs.size())
	if imgs.size() == 6:
		var hx := _face_hit(imgs[0])
		report["px_hit"] = [snappedf(hx.x, 0.01), snappedf(hx.y, 0.01)]
		# konwencja OpenGL dla +X: s = (−z / |x| + 1) / 2 = 0,75, t = (−y / |x| + 1) / 2 = 0,4
		check(absf(hx.x - 0.75) < 0.05 and absf(hx.y - 0.40) < 0.05, "ściana +X: punkt (s, t) ≈ (0,75; 0,40) – %s" % hx)
		var c: Color = imgs[0].get_pixel(int(0.75 * imgs[0].get_width()), int(0.4 * imgs[0].get_height()))
		report["px_color"] = [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01), snappedf(c.a, 0.01)]
		# kolor przemnożony przez alfę, bez konwersji sRGB: (0,8; 0,4; 0,2) × 0,5
		check(absf(c.r - 0.4) < 0.02 and absf(c.g - 0.2) < 0.02 and absf(c.b - 0.1) < 0.02 and absf(c.a - 0.5) < 0.02,
			"wartości gamma × alfa (0,4; 0,2; 0,1; 0,5) – %s" % c)
		var hz := _face_hit(imgs[4])
		check(hz.x < 0.0, "kształt z czerwonym wierzchołków < 1 niewidoczny (ściana +Z: %s)" % hz)
		# niebo: próbkowanie mapy w kierunku punktu A po obrocie o roll = 0 i o 90°
		var cb := Cubemap.new()
		cb.create_from_images(imgs)
		var empty := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		var e6 := []
		for i in 6:
			e6.append(empty)
		var ce := Cubemap.new()
		ce.create_from_images(e6)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		var sky := Sky.new()
		var mat := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = MWEnvironment.SKY_SHADER
		mat.shader = sh
		mat.set_shader_parameter("sky_color", Vector3.ZERO)
		mat.set_shader_parameter("fog_color", Vector3.ZERO)
		mat.set_shader_parameter("night_pre", ce)
		mat.set_shader_parameter("night_base", ce)
		mat.set_shader_parameter("night_top", cb)
		mat.set_shader_parameter("has_night", 1.0)
		mat.set_shader_parameter("night_opacity", 1.0)
		mat.set_shader_parameter("night_roll", 0.0)
		sky.sky_material = mat
		env.sky = sky
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		# korekcja wyjścia jak w grze (MWEnvironment.apply_gamma_space): wyświetlana wartość gamma w obu przestrzeniach
		# bufora (MWGamma)
		preload("res://scripts/mw/mw_environment.gd").apply_gamma_space(env)
		we.environment = env
		envr.queue_free()
		root.add_child(we)
		var cam := Camera3D.new()
		cam.fov = 20.0
		root.add_child(cam)
		cam.look_at_from_position(Vector3.ZERO, Vector3(1.0, 0.2, -0.5), Vector3.UP)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_viewport().get_texture().get_image()
		var p0 := shot.get_pixel(128, 128)
		report["sky_center"] = [snappedf(p0.r, 0.01), snappedf(p0.g, 0.01), snappedf(p0.b, 0.01)]
		# czarne tło: g = 0,4 (gamma) → wyświetlone 0,4 (korekcja wyjścia)
		check(absf(p0.r - 0.4) < 0.05 and absf(p0.g - 0.2) < 0.05, "niebo: kolor gwiazd w kierunku A (%s)" % p0)
		# obrót kopuły o 90° (mAtmosphereNightRoll) – punkt A przesuwa się; w tym samym kierunku pusto
		mat.set_shader_parameter("night_roll", PI / 2.0)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var p1 := root.get_viewport().get_texture().get_image().get_pixel(128, 128)
		check(p1.r < 0.05, "po obrocie o 90° w tym kierunku pusto (%s)" % p1)
		# MW: obrót wokół +Z o θ przenosi kierunek (1, 0) na (cos θ, sin θ) → Godot (x, z) = (cos θ, −sin θ)
		var a := Vector3(1.0, 0.2, -0.5)
		var rotd := Vector3(a.x * cos(PI / 2) + a.z * sin(PI / 2), a.y, -a.x * sin(PI / 2) + a.z * cos(PI / 2))
		cam.look_at_from_position(Vector3.ZERO, rotd, Vector3.UP)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var p2 := root.get_viewport().get_texture().get_image().get_pixel(128, 128)
		report["sky_rotated"] = [snappedf(p2.r, 0.01), snappedf(p2.g, 0.01)]
		check(absf(p2.r - 0.4) < 0.05, "po obrocie punkt w kierunku obróconym jak kopuła OpenMW (%s)" % p2)
	# kopuła gwiazd próbkowana wprost z tekstury (mapy współrzędnych UV): ten sam kolor co wypiekanie kolorów
	# i właściwa połowa tekstury po obu stronach kształtu
	if imgs.size() == 6:
		var envr2 := MWEnvironment.new()
		root.add_child(envr2)
		await process_frame
		var model2 := Node3D.new()
		var half := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		half.fill(Color(0.8, 0.4, 0.2, 0.5))
		half.fill_rect(Rect2i(32, 0, 32, 64), Color(0.2, 0.6, 0.4, 0.5))
		half.generate_mipmaps()
		var htex := ImageTexture.create_from_image(half)
		model2.add_child(_quad(Vector3(1.0, 0.2, -0.5), 1.0, Color(1, 0, 0, 1), htex, "A"))
		var u0: Array = await envr2._bake_dome(model2, func(_m, _s): return true, 256, 0)
		var u1: Array = await envr2._bake_dome(model2, func(_m, _s): return true, 256, 1)
		envr2.queue_free()
		check(u0.size() == 6 and u1.size() == 6, "mapy współrzędnych kopuły gwiazd (%d, %d)" % [u0.size(), u1.size()])
		if u0.size() == 6 and u1.size() == 6:
			var we2: WorldEnvironment = null
			for c in root.get_children():
				if c is WorldEnvironment:
					we2 = c
			var m2 := (we2.environment.sky.sky_material as ShaderMaterial)
			var c0 := Cubemap.new()
			c0.create_from_images(u0)
			var c1 := Cubemap.new()
			c1.create_from_images(u1)
			var emp := Image.create(8, 8, false, Image.FORMAT_RGBA8)
			var ce2 := Cubemap.new()
			ce2.create_from_images([emp, emp, emp, emp, emp, emp])
			m2.set_shader_parameter("night_top", ce2)
			m2.set_shader_parameter("night_roll", 0.0)
			m2.set_shader_parameter("night_uv0", c0)
			m2.set_shader_parameter("night_uv1", c1)
			m2.set_shader_parameter("night_stars", htex)
			m2.set_shader_parameter("has_star_uv", 1.0)
			var cam2 := root.get_viewport().get_camera_3d()
			# lewa i prawa połowa kształtu A (u < ½ / u > ½): oś u wzdłuż wektora u czworokąta
			var dA := Vector3(1.0, 0.2, -0.5).normalized()
			var uA := dA.cross(Vector3.UP).normalized()
			var res := []
			for sgn in [-1.0, 1.0]:
				cam2.look_at_from_position(Vector3.ZERO, dA * 20.0 + uA * 0.5 * sgn, Vector3.UP)
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				var pq := root.get_viewport().get_texture().get_image().get_pixel(128, 128)
				res.append([snappedf(pq.r, 0.01), snappedf(pq.g, 0.01), snappedf(pq.b, 0.01)])
			report["star_uv"] = res
			check(absf(res[0][0] - 0.4) < 0.05 and absf(res[0][1] - 0.2) < 0.05,
				"UV: lewa połowa tekstury jak wypiekanie (0,4; 0,2) – %s" % [res[0]])
			check(absf(res[1][0] - 0.1) < 0.05 and absf(res[1][1] - 0.3) < 0.05,
				"UV: prawa połowa tekstury (0,1; 0,3) – %s" % [res[1]])
	# rozdzielczość mapy gwiazd wg ekranu (gęstość tekseli ≥ gęstość pikseli w środku ściany)
	var E := preload("res://scripts/mw/mw_environment.gd")
	check(E.cube_size_for(1300.0, 60.0) == 2304 and E.cube_size_for(1080.0, 60.0) == 2048 and E.cube_size_for(500.0, 60.0) == 1024,
		"bok mapy gwiazd: 1300 px / 60° → 2304, 1080 px → 2048, 500 px → 1024")
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "report": report}))
	quit(1 if failures.size() > 0 else 0)
