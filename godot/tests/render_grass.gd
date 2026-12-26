extends SceneTree
## Roślinność gruntowa: przesunięcie wierzchołków przez wiatr i nogi gracza (groundcover.vert, OpenMW 0.52) – położenie
## słupka na obrazie z kamery ortogonalnej względem wzoru policzonego na CPU. Wymaga okna (Xvfb).
## xvfb-run godot --path godot --resolution 640x360 -s res://tests/render_grass.gd

const U := 69.99125
var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

## Środek białych pikseli [m] w wierszu na wysokości y [m] (kamera z przodu: x w prawo, y w górę, wysokość kadru 2 m).
func _column(y: float) -> float:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var row := int((1.0 - y / 2.0) * img.get_height())
	var n := 0
	var sum := 0.0
	for x in img.get_width():
		if img.get_pixel(x, row).r > 0.3:
			n += 1
			sum += x + 0.5
	return ((sum / n) / img.get_width() - 0.5) * 2.0 * img.get_width() / img.get_height() if n > 0 else NAN

func _expected(wp: Vector2, h: float, wind: float, t: float, foot: Vector2, stomp: Array) -> float:
	var w := Vector3(wind, wind, 1.0).length()
	var x := wp.x
	var a := (1.0 - 0.10 * w) * sin(t + x / 1100.0) + (1.0 - 0.04 * w) * cos(2.0 * t + x / 750.0) \
		+ (1.0 + 0.14 * w) * sin(3.0 * t + x / 500.0) + (1.0 + 0.28 * w) * sin(5.0 * t + x / 200.0)
	var st := 0.0
	var d := (wp - foot).length()
	if d < stomp[0] and d > 0.0:
		st = (stomp[1] / d - stomp[1] / stomp[0]) * (wp.x - foot.x)
	return clampf(0.02 * h, 0.0, 1.0) * (a * (2.0 * wind + 0.1) + st) / U

func _run() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(0, 1, 5)
	root.add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	root.add_child(env)
	RenderingServer.global_shader_parameter_set("mw_ambient", Vector4(1, 1, 1, 1))
	var bm := StandardMaterial3D.new()
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sm: ShaderMaterial = preload("res://scripts/mw/mw_lit.gd").from_material(bm, {}, false, false)
	sm.set_shader_parameter("groundcover", true)
	sm.set_shader_parameter("mat_emission", Vector3(1, 1, 1))
	# słupek 6 cm × 1,5 m z podziałem w pionie (przesunięcie rośnie do 50 jednostek wysokości), instancja przesunięta o 0,2 m
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(0.06, 1.5)
	pm.subdivide_depth = 60
	pm.center_offset = Vector3(0, 0.75, 0)
	pm.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pm
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 1.1), Vector3(0.2, 0, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	root.add_child(mi)
	var wp := Vector2(0.2 * U, 0.0)
	for c in [[0.0, 0.0, [0.0, 0.0]], [0.3, 1.7, [0.0, 0.0]], [0.9, 4.1, [0.0, 0.0]], [0.0, 0.0, [50.0, 20.0]], [0.0, 0.0, [150.0, 60.0]]]:
		RenderingServer.global_shader_parameter_set("mw_grass", Vector4(0, 0, 0, c[0]))
		RenderingServer.global_shader_parameter_set("mw_grass_opts", Vector4(c[1], c[2][0], c[2][1], 0.0))
		var y := 1.32                                      # powyżej 50 jednostek MW: pełne przesunięcie
		var got: float = await _column(y)
		var want := 0.2 + _expected(wp, y / 1.1 * U, c[0], c[1], Vector2.ZERO, c[2])
		check(absf(got - want) < 0.02, "wiatr %s, czas %s, rozchylanie %s: %.3f, oczekiwane %.3f m" % [c[0], c[1], c[2], got, want])
	print("RESULT ", JSON.stringify({"test": "grass", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
