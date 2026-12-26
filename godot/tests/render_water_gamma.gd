extends SceneTree
## Woda w przestrzeni gamma jak water.frag OpenMW 0.51: kolor wody (0,0902; 0,1157; 0,1275) × długość otoczenia
## wyświetlany wprost (port: L^(1/2,2) przez apply_gamma_space). Krzywa sRGB w shaderze wody podnosiła ciemne
## wartości – nocą tafla wychodziła szara (zrzut m-noc 2026-12-17: 16/255 wobec 7/255 w OpenMW). Głęboka woda
## (dno 20 m niżej) – załamanie w pełni w kolorze wody; odbicie = ten sam kolor; bez słońca i rozpraszania.
## DISPLAY=:78 godot --path godot --resolution 128x128 -s res://tests/render_water_gamma.gd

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

func _px(x: int, y: int) -> Color:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(x, y)

func _run() -> void:
	root.size = Vector2i(128, 128)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	ENV.apply_gamma_space(env)
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.far = 200.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 5, 0), Vector3(0, 0, -0.001), Vector3.FORWARD)
	cam.current = true
	# dno: czarna płaszczyzna 80 m pod wodą (5600 j. – ponad 2 × VISIBILITY: 0.52 daje tam czysty kolor głębokiej wody)
	var floor_mi := MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(200, 200)
	floor_mi.mesh = fp
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0, 0, 0)
	floor_mi.material_override = fm
	floor_mi.position = Vector3(0, -80, 0)
	root.add_child(floor_mi)
	var water := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(200, 200)
	water.mesh = wp
	var sh := Shader.new()
	sh.code = ENV.WATER_SHADER
	var wm := ShaderMaterial.new()
	wm.shader = sh
	water.material_override = wm
	root.add_child(water)
	const WC := Vector3(0.090195, 0.115685, 0.12745)
	for amb in [0.15, 0.6]:
		var a3 := Vector3(amb, amb, amb)
		var wc: Vector3 = WC * a3.length()
		wm.set_shader_parameter("ambient", a3)
		wm.set_shader_parameter("sky_color", wc)
		wm.set_shader_parameter("fog_color", wc)
		wm.set_shader_parameter("sun_spec", Vector4(0, 0, 0, 0))
		wm.set_shader_parameter("sun_dir", Vector3(0, 1, 0))
		wm.set_shader_parameter("scattering_on", false)
		wm.set_shader_parameter("wobbly_on", false)
		wm.set_shader_parameter("refraction_on", true)
		var c := await _px(64, 64)
		report["amb_%.2f" % amb] = [roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0), roundi(wc.x * 255.0), roundi(wc.y * 255.0), roundi(wc.z * 255.0)]
		check(absf(c.r - wc.x) * 255.0 <= 1.5 and absf(c.b - wc.z) * 255.0 <= 1.5,
			"kolor wody (otoczenie %.2f): %s / OpenMW %s" % [amb, str(report["amb_%.2f" % amb].slice(0, 3)), str(report["amb_%.2f" % amb].slice(3))])
	# zwykła woda (bez shadera): kolor klatki × (otoczenie + słońce) i krycie – nad czarnym dnem (znikała: EMISSION
	# przy zapisie FOG w materiale oświetlanym przez Godota)
	if preload("res://scripts/mw/mw_gamma.gd").active():
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = ENV.simple_water_code()
		water.material_override = sm
		RenderingServer.global_shader_parameter_set("mw_ambient", Vector4(0.5, 0.5, 0.5, 1.0))
		var cs := await _px(64, 64)
		report["simple"] = [snappedf(cs.r, 0.001), snappedf(cs.g, 0.001), snappedf(cs.b, 0.001)]
		check(absf(cs.g - 0.25 * 0.5 * 0.75) < 0.006 and absf(cs.b - 0.3 * 0.5 * 0.75) < 0.006, "zwykła woda: %s" % cs)
	print("RESULT ", JSON.stringify({"test": "render_water_gamma", "checks": checks, "failures": failures, "report": report}))
	quit(0 if failures.is_empty() else 1)
