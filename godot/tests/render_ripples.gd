extends SceneTree
## Roadmapa 2.2, obraz: kręgi aktora (mapa RipplesSurface) i kręgi deszczu (rain_ripples.glsl) zmieniają wygląd
## wody z shaderem w miejscu emitera – bez kręgów obraz gładki. Xvfb + Vulkan/lavapipe.
## xvfb-run godot --path godot --resolution 320x320 -s res://tests/render_ripples.gd

const Env := preload("res://scripts/mw/mw_environment.gd")
const RP := preload("res://scripts/mw/mw_ripples.gd")

var failures: Array[String] = []

func _init() -> void:
	# --gamma: bufor sceny w wartościach gamma (MWGamma – tryb gry); bez – bufor liniowy (tryb „godot”)
	preload("res://scripts/mw/mw_gamma.gd").set_active("--gamma" in OS.get_cmdline_user_args())
	_run.call_deferred()

func _shot() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()

func _diff(a: Image, b: Image, r: int) -> float:
	var cx := a.get_width() / 2
	var cy := a.get_height() / 2
	var s := 0.0
	for y in range(cy - r, cy + r):
		for x in range(cx - r, cx + r):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			s += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
	return s / float(4 * r * r)

func _run() -> void:
	var w3 := Node3D.new()
	root.add_child(w3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.4, 0.5, 0.7)
	w3.add_child(env)
	var wp: MeshInstance3D = Env.water_plane(117.0, 0.0)
	w3.add_child(wp)
	var mat: ShaderMaterial = Env._water_material()
	mat.set_shader_parameter("refraction_on", false)
	# płaska mapa normalnych: bez fal – zmiana obrazu tylko od kręgów
	var flat := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.5, 0.5, 1.0))
	mat.set_shader_parameter("normal_map", ImageTexture.create_from_image(flat))
	# słońce nad kamerą: odblask na gładkiej wodzie pod kamerą, kręgi zmieniają normalną (i odblask)
	mat.set_shader_parameter("sun_dir", Vector3(0.05, 1.0, 0.0).normalized())
	mat.set_shader_parameter("sun_spec", Vector4(1, 1, 1, 1))
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 500.0
	w3.add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 8, 0)
	cam.rotation = Vector3(-PI / 2.0, 0, 0)
	var rp = RP.new()
	w3.add_child(rp)
	mat.set_shader_parameter("ripple_on", false)
	mat.set_shader_parameter("rain", 0.0)
	var base: Image = await _shot()
	for i in 50:
		await process_frame
	var base_b: Image = await _shot()
	var noise := _diff(base, base_b, 20)                  # zmiana od samych fal w tym samym czasie
	# kręgi aktora w punkcie pod kamerą (MW 0, 0)
	for i in 50:
		rp.emit(Vector2(0, 0))
		rp.step(1.0 / 60.0, Vector2(0, 0), i / 60.0)
		mat.set_shader_parameter("ripple_map", rp.texture())
		mat.set_shader_parameter("ripple_center", rp.center_mw)
		mat.set_shader_parameter("ripple_on", true)
		await process_frame
	var ring: Image = await _shot()
	var d1 := _diff(base, ring, 20)
	if d1 < maxf(0.01, noise * 3.0):
		failures.append("kręgi aktora widoczne pod kamerą (%f, fale %f)" % [d1, noise])
	mat.set_shader_parameter("ripple_on", false)
	var base2: Image = await _shot()
	mat.set_shader_parameter("rain", 1.0)
	mat.set_shader_parameter("rain_detail", 1)
	var rain: Image = await _shot()
	var d2 := _diff(base2, rain, 60)
	var noise2 := _diff(base2, base_b, 60)
	if d2 < maxf(0.005, noise2 * 2.0):
		failures.append("kręgi deszczu widoczne (%f, fale %f)" % [d2, noise2])
	mat.set_shader_parameter("rain", 0.0)
	print("RESULT ", JSON.stringify({"test": "render_ripples", "checks": 2, "actor_diff": d1, "wave_noise": noise, "rain_diff": d2, "wave_noise2": noise2, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
