extends SceneTree
## Etap 10 (zgłoszenie: kałuża „pojawia się i znika” przy ruchu kamery): teren dokładnie na wysokości wody (płaskie
## bagna, wysokość 0) – woda musi wygrywać test głębokości stale, jak w OpenMW (AutoDepth, GEQUAL), a nie zależnie od
## zaokrągleń przy każdym ruchu kamery o 1 cm. Woda jednolita (debug_solid) – mierzy tylko test głębokości.
## Wymaga renderowania (bez --headless): godot --path godot -s res://tests/test_water_coplanar.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _mask() -> PackedByteArray:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var m := PackedByteArray()
	m.resize(img.get_width() * img.get_height())
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			m[y * img.get_width() + x] = 1 if c.r > 0.8 and c.g < 0.25 and c.b > 0.8 else 0
	return m

func _measure(cam: Camera3D, p0: Vector3) -> Array:
	var masks := []
	for k in 4:
		cam.position = p0 + Vector3(0.01 * k, 0, 0.007 * k)
		masks.append(await _mask())
	var area := 0
	var tog := 0
	for i in masks[0].size():
		area += masks[0][i]
		for k in 3:
			if masks[k][i] != masks[k + 1][i]:
				tog += 1
				break
	return [area, tog]

func _run() -> void:
	var Env := load("res://scripts/mw/mw_environment.gd")
	var w3 := Node3D.new()
	root.add_child(w3)
	# teren jak MWTerrain: siatka 1,8 m (128 j.), wszystkie wierzchołki na wysokości wody
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 40:
		for i in 40:
			var a := Vector3(i * 1.8, 0, -j * 1.8)
			var b := Vector3((i + 1) * 1.8, 0, -j * 1.8)
			var c := Vector3(i * 1.8, 0, -(j + 1) * 1.8)
			var d := Vector3((i + 1) * 1.8, 0, -(j + 1) * 1.8)
			for v in ([a, c, d, a, d, b] if (i + j) % 2 == 0 else [a, c, b, b, c, d]):
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	var tm := MeshInstance3D.new()
	tm.mesh = st.commit()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.3, 0.25, 0.2)
	tm.material_override = sm
	tm.position = Vector3(-200, 0, 1100)
	w3.add_child(tm)
	var wp: MeshInstance3D = Env.water_plane(117.0, 0.0)
	wp.position = Vector3(-175.6, 0, 1111.9)
	w3.add_child(wp)
	var mat: ShaderMaterial = Env._water_material()
	mat.set_shader_parameter("debug_solid", true)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 1500.0
	w3.add_child(cam)
	cam.current = true
	cam.rotation = Vector3(-0.15, 0.3, 0)
	var p0 := Vector3(-170, 1.65, 1090)
	var bv = mat.get_shader_parameter("depth_bias")
	if bv == null:
		bv = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), "depth_bias")
	var bias_def := float(bv)
	check(bias_def > 0.0, "przesunięcie głębokości wody domyślnie włączone (%.6f)" % bias_def)
	mat.set_shader_parameter("depth_bias", 0.0)
	var r0: Array = await _measure(cam, p0)
	mat.set_shader_parameter("depth_bias", bias_def)
	var r1: Array = await _measure(cam, p0)
	print("coplanar bez przesunięcia: woda %d, zmienne %d; z przesunięciem: woda %d, zmienne %d" % [r0[0], r0[1], r1[0], r1[1]])
	check(int(r1[1]) * 200 < int(r1[0]), "teren w płaszczyźnie wody: woda stabilna przy ruchu kamery o 1 cm (%d z %d px)" % [r1[1], r1[0]])
	check(int(r1[0]) >= int(r0[0]), "teren w płaszczyźnie wody przykryty wodą (%d ≥ %d px)" % [r1[0], r0[0]])
	mat.set_shader_parameter("debug_solid", false)
	# załamanie: kałuża płytsza niż clipFudge (teren 2 cm pod wodą) – jak w OpenMW kolor wody, nie samo dno
	tm.position.y = -0.02
	Env.set_water_features(true, true, true)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var with_w: Image = root.get_viewport().get_texture().get_image()
	wp.visible = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var no_w: Image = root.get_viewport().get_texture().get_image()
	wp.visible = true
	var diff := 0.0
	var n := 0
	for y in range(with_w.get_height() / 2, with_w.get_height(), 4):
		for x in range(0, with_w.get_width(), 4):
			var a := with_w.get_pixel(x, y)
			var b := no_w.get_pixel(x, y)
			diff += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			n += 1
	diff /= maxf(n, 1)
	print("refraction: średnia różnica z wodą i bez: %.3f" % diff)
	check(diff > 0.25, "załamanie: płytka kałuża widoczna (kolor wody, różnica %.3f)" % diff)
	Env.set_water_features(false, true, true)
	print("RESULT ", JSON.stringify({"test": "water_coplanar", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
