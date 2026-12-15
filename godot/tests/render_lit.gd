extends SceneTree
const MWLit := preload("res://scripts/mw/mw_lit.gd")
## MWLit (oświetlenie jak OpenMW 0.51 w przestrzeni gamma) wobec wzoru objects.vert: kolor = tekstura ×
## clamp(diffuse × (słońce·N·L + Σ światła punktowe) + ambient × otoczenie + emisja). Wymaga okna (Xvfb).
## DISPLAY=:78 godot --path godot --resolution 128x128 -s res://tests/render_lit.gd

const ENV := preload("res://scripts/mw/mw_environment.gd")
const Lights := preload("res://scripts/mw/mw_lit_lights.gd")

var failures: Array[String] = []
var checks := 0
var report := {}

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _px(x: int, y: int) -> Color:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(x, y)

class FakeEnv:
	extends Node
	var sun: DirectionalLight3D
	var env: Environment

func _run() -> void:
	# nieprzezroczysty wariant bez zapisu ALPHA (inaczej przebieg przezroczysty Godota – rysowany po wodzie)
	var MW = load("res://scripts/mw/mw_lit.gd")
	check(not MW.shader_code("opaque", "back", false).contains("ALPHA"), "opaque: brak zapisu ALPHA")
	check(MW.shader_code("test", "back", false).contains("ALPHA_SCISSOR_THRESHOLD"), "test: ALPHA_SCISSOR_THRESHOLD")
	check(MW.shader_code("blend", "back", false).contains("ALPHA = t.a"), "blend: ALPHA z tekstury")
	check(MW.shader_code("opaque", "back", false).contains("uniform float fp_clip"), "pierwsza osoba: fp_clip / fp_fov")
	# siatka z NiUVController (extras mw_controllers „uv”) zostaje przy StandardMaterial3D (animacja uv1_offset)
	var um := ArrayMesh.new()
	var ua := []
	ua.resize(Mesh.ARRAY_MAX)
	ua[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	um.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ua)
	um.surface_set_material(0, StandardMaterial3D.new())
	var uroot := Node3D.new()
	var umi := MeshInstance3D.new()
	umi.mesh = um
	umi.set_meta("extras", {"mw_controllers": [{"type": "uv"}]})
	uroot.add_child(umi)
	var um2 := um.duplicate(true) as ArrayMesh
	var umi2 := MeshInstance3D.new()
	umi2.mesh = um2
	uroot.add_child(umi2)
	MW.apply_node(uroot)
	check(um.surface_get_material(0) is StandardMaterial3D, "NiUVController: materiał bez zmian")
	check(um2.surface_get_material(0) is ShaderMaterial, "bez kontrolera: MWLit")
	uroot.free()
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
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	var fe := FakeEnv.new()
	fe.sun = sun
	fe.env = env
	root.add_child(fe)
	var lights = Lights.new()
	lights.envr = fe
	root.add_child(lights)
	# ściana 3 m przed kamerą (normalna +Z w stronę kamery), materiał glTF → MWLit
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(10, 10)
	q.subdivide_width = 19             # oświetlenie na wierzchołek (jak OpenMW) – wierzchołek w środku kadru
	q.subdivide_depth = 19
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	mi.mesh = am
	mi.position = Vector3(0, 0, -3)
	root.add_child(mi)
	var tex_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	tex_img.fill(Color(0.5, 0.5, 0.5, 1.0))
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = ImageTexture.create_from_image(tex_img)
	bm.set_meta("extras", {"mw_material": {"diffuse": [1.0, 1.0, 1.0], "ambient": [1.0, 1.0, 1.0],
		"emissive": [0.0, 0.0, 0.0], "alpha": 1.0}})
	var sm := MWLit.from_material(bm, bm.get_meta("extras"), false, false)
	am.surface_set_material(0, sm)
	var t := 0.5
	# 1. słońce i otoczenie pod kątami (słabe otoczenie – największe różnice potoku liniowego)
	for a8 in [40, 137]:
		for ang: float in [0.0, 60.0, 75.0, 85.0, 95.0]:
			env.ambient_light_color = Color8(a8, a8, a8)
			sun.light_color = Color8(255, 252, 238)
			var r := deg_to_rad(ang)
			sun.look_at_from_position(Vector3.ZERO, -Vector3(sin(r), 0, cos(r)), Vector3.UP)
			await _frames(3)
			var c := await _px(64, 64)
			var exp: float = t * clampf(a8 / 255.0 + 1.0 * maxf(cos(r), 0.0), 0.0, 1.0)
			report["sun_%d_%d" % [a8, int(ang)]] = [snappedf(c.r, 0.003), snappedf(exp, 0.003)]
			check(absf(c.r - exp) < 0.012, "słońce %d° otoczenie %d: %.3f / OpenMW %.3f" % [ang, a8, c.r, exp])
	# 2. światło punktowe (r = 256, kolor 255,200,100) 100 j. przed ścianą, bez słońca
	sun.light_color = Color(0, 0, 0)
	env.ambient_light_color = Color8(20, 20, 20)
	var ol := OmniLight3D.new()
	root.add_child(ol)
	MWCellBuilder.configure_light(ol, 256.0, Color8(255, 200, 100))
	ol.position = Vector3(0, 0, -3 + 100.0 / MWCoords.UNITS_PER_METER)
	await _frames(4)
	var c2 := await _px(64, 64)
	var att: Vector3 = MWCellBuilder.attenuation(256.0)
	var dd := 100.0
	var k := 1.0 / (att.x + att.y * dd + att.z * dd * dd)
	var expr: float = t * clampf(20.0 / 255.0 + 1.0 * k, 0.0, 1.0)
	var expb: float = t * clampf(20.0 / 255.0 + 100.0 / 255.0 * k, 0.0, 1.0)
	report["point"] = [c2.r, expr, c2.b, expb]
	check(absf(c2.r - expr) < 0.015 and absf(c2.b - expb) < 0.015, "światło punktowe: %s / OpenMW r %.3f b %.3f" % [c2, expr, expb])
	# poza promieniem (1,75 × 256 = 448 j.) – brak
	ol.position = Vector3(0, 0, -3 + 460.0 / MWCoords.UNITS_PER_METER)
	await _frames(4)
	var c3 := await _px(64, 64)
	check(absf(c3.r - t * 20.0 / 255.0) < 0.01, "poza promieniem światła: %.3f" % c3.r)
	ol.queue_free()
	print("RESULT ", JSON.stringify({"test": "render_lit", "checks": checks, "failures": failures, "report": report}))
	quit(1 if failures.size() > 0 else 0)
