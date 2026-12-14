extends SceneTree
## Sonda: oświetlenie materiału modelu portu (StandardMaterial3D jak mw_model_cache) wobec wzoru OpenMW
## (objects.frag: kolor = tekstura × clamp(otoczenie + słońce × max(N·L, 0)) w przestrzeni gamma).
const ENV := preload("res://scripts/mw/mw_environment.gd")

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _px(x: int, y: int) -> Color:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(x, y)

func _run() -> void:
	root.size = Vector2i(128, 128)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	ENV.apply_gamma_space(env)
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.current = true
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(10, 10)
	mi.mesh = q
	mi.position = Vector3(0, 0, -3)
	var m := StandardMaterial3D.new()
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mode := OS.get_environment("DIFF")
	if mode == "lambert":
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mi.material_override = m
	root.add_child(mi)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	var rows := []
	for t: float in [0.5]:
		for a: Color in [Color8(137, 140, 160), Color8(40, 40, 40)]:
			for d: Color in [Color8(255, 252, 238)]:
				for ang: float in [0.0, 45.0, 60.0, 75.0, 85.0, 90.0, 100.0]:
					m.albedo_color = Color(t, t, t)
					env.ambient_light_color = a
					env.ambient_light_energy = 1.0
					sun.light_color = d
					sun.light_energy = 1.0
					# kierunek światła: kąt od normalnej quada (+Z w stronę kamery)
					var r := deg_to_rad(ang)
					sun.look_at_from_position(Vector3.ZERO, -Vector3(sin(r), 0, cos(r)), Vector3.UP)
					await _frames(3)
					var c := await _px(64, 64)
					var omw: float = t * clampf(a.r + d.r * maxf(cos(r), 0.0), 0.0, 1.0)
					rows.append([ang, snappedf(a.r, 0.01), snappedf(c.r, 0.003), snappedf(omw, 0.003)])
	for row in rows:
		print("LIGHT ", row)
	quit(0)
