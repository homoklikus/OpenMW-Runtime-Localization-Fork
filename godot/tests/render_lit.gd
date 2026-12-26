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
	# --gamma: bufor sceny w wartościach gamma (MWGamma, tryb gry) – te same oczekiwane wartości wyświetlane
	var gamma := "--gamma" in OS.get_cmdline_user_args()
	preload("res://scripts/mw/mw_gamma.gd").set_active(gamma)
	report["gamma"] = gamma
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
	if gamma:     # tryb gamma: wszystkie materiały zastępowane (animacja uv1_offset przepisana na parametr MWLit)
		check(um.surface_get_material(0) is ShaderMaterial, "NiUVController (gamma): MWLit")
	else:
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
	cam.cull_mask = 0xFFFFF & ~(1 << 19)      # jak kamera gry (warstwa 20 – przebieg odbicia wody)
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
	# 0. dodatkowe tekstury (objects.frag): dark ×, detail × 2, decal alfą, mapa otoczenia + (bez oświetlenia)
	env.ambient_light_color = Color(1, 1, 1)
	sun.light_color = Color(0, 0, 0)
	var solid := func(c: Color) -> Dictionary:
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(c)
		return {"tex": ImageTexture.create_from_image(im)}
	var g8 := func(v: float) -> float: return roundf(v * 255.0) / 255.0
	var env_half: Dictionary = solid.call(Color(g8.call(0.2), g8.call(0.1), 0.0, 1.0))
	var bump: Dictionary = solid.call(Color(0, 0, 1.0, 1.0))
	bump["matrix"] = Vector4(1, 0, 0, 1)
	bump["luma"] = Vector2(0.25, 0.25)
	for mc in [[{}, [0.5, 0.5, 0.5]],
			[{"dark": solid.call(Color(0.6, 0.4, 1.0, 1.0))}, [0.3, 0.2, 0.5]],
			[{"detail": solid.call(Color(0.8, 0.5, 0.2, 1.0))}, [0.8, 0.5, 0.2]],
			[{"decal": solid.call(Color(1.0, 0.0, 0.0, 0.4))}, [0.7, 0.3, 0.3]],
			[{"env": env_half}, [0.7, 0.6, 0.5]],
			[{"env": env_half, "gloss": solid.call(Color(0.5, 0.0, 1.0, 1.0))}, [0.6, 0.5, 0.5]],
			[{"env": env_half, "bump": bump}, [0.6, 0.55, 0.5]],
			[{"dark": solid.call(Color(0.6, 0.4, 1.0, 1.0)), "detail": solid.call(Color(0.8, 0.5, 0.2, 1.0)), "env": env_half}, [0.68, 0.3, 0.2]]]:
		var mb := bm.duplicate() as StandardMaterial3D
		mb.set_meta("extras", bm.get_meta("extras"))
		if not (mc[0] as Dictionary).is_empty():
			mb.set_meta("mw_maps", mc[0])
		am.surface_set_material(0, MWLit.from_material(mb, mb.get_meta("extras"), false, false))
		await _frames(4)
		var mp := await _px(64, 64)
		var we3: Array = mc[1]
		check(absf(mp.r - we3[0]) < 0.02 and absf(mp.g - we3[1]) < 0.02 and absf(mp.b - we3[2]) < 0.02,
			"tekstury %s: %s, oczekiwane %s" % [(mc[0] as Dictionary).keys(), mp, we3])
	# zestaw UV: tekstura detail z UV2 i z trzeciego / czwartego zestawu (CUSTOM0) – połówki tekstury w różnych barwach
	var halves := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for iy in 8:
		for ix in 8:
			halves.set_pixel(ix, iy, Color([0.1, 0.2, 0.3, 0.4][(ix / 4) + 2 * (iy / 4)] * 1.0, 0.5, 0.5, 1))
	var uvarr := q.get_mesh_arrays()
	var k_nv: int = (uvarr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var k_uva := PackedVector2Array()
	var k_uvb := PackedVector2Array()
	var k_cus := PackedFloat32Array()
	for k_iv in k_nv:
		k_uva.append(Vector2(0.25, 0.25))
		k_uvb.append(Vector2(0.75, 0.25))
		k_cus.append_array([0.25, 0.75, 0.75, 0.75])
	uvarr[Mesh.ARRAY_TEX_UV] = k_uva
	uvarr[Mesh.ARRAY_TEX_UV2] = k_uvb
	uvarr[Mesh.ARRAY_CUSTOM0] = k_cus
	var k_am4 := ArrayMesh.new()
	k_am4.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, uvarr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mi.mesh = k_am4
	for k_us in 4:
		var k_ub := bm.duplicate() as StandardMaterial3D
		k_ub.set_meta("extras", bm.get_meta("extras"))
		k_ub.set_meta("mw_maps", {"detail": {"tex": ImageTexture.create_from_image(halves), "uv": k_us, "clamp": k_us == 1}})
		k_am4.surface_set_material(0, MWLit.from_material(k_ub, k_ub.get_meta("extras"), false, false))
		await _frames(4)
		var k_up := await _px(64, 64)
		check(absf(k_up.r - [0.1, 0.2, 0.3, 0.4][k_us]) < 0.02, "zestaw UV %d: %s" % [k_us, k_up])
	mi.mesh = am
	# mapa sferyczna: ściana prostopadła do kierunku patrzenia – środek mapy (0,5; 0,5), brzeg kadru – poza środkiem
	var ring := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for iy in 64:
		for ix in 64:
			ring.set_pixel(ix, iy, Color(ix / 63.0, iy / 63.0, 0, 1))
	var ebm := bm.duplicate() as StandardMaterial3D
	ebm.albedo_texture = solid.call(Color(0, 0, 0, 1)).tex
	ebm.set_meta("extras", bm.get_meta("extras"))
	ebm.set_meta("mw_maps", {"env": {"tex": ImageTexture.create_from_image(ring)}})
	am.surface_set_material(0, MWLit.from_material(ebm, ebm.get_meta("extras"), false, false))
	await _frames(4)
	for pt in [[64, 64], [118, 64], [64, 12]]:
		var pc := await _px(pt[0], pt[1])
		# r = reflect(wzrok, (0,0,1)); uv = r.xy / (2·sqrt(rx² + ry² + (rz+1)²)) + 0,5
		var d := Vector3((pt[0] + 0.5 - 64.0) / 64.0 * tan(deg_to_rad(30.0)), -(pt[1] + 0.5 - 64.0) / 64.0 * tan(deg_to_rad(30.0)), -1.0).normalized()
		var rr := Vector3(d.x, d.y, -d.z)
		var mm := 2.0 * sqrt(rr.x * rr.x + rr.y * rr.y + (rr.z + 1.0) * (rr.z + 1.0))
		check(absf(pc.r - (rr.x / mm + 0.5)) < 0.025 and absf(pc.g - (rr.y / mm + 0.5)) < 0.025,
			"mapa sferyczna w %s: %s, oczekiwane (%.3f, %.3f)" % [pt, pc, rr.x / mm + 0.5, rr.y / mm + 0.5])
	am.surface_set_material(0, sm)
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
	# 3. przezroczyste (blend / add) z mgłą fog.glsl w shaderze (efekt kompozytora działa przed nimi): wykładnicza,
	# start 0, koniec 10 m, ściana 3 m – f = 1 − exp(−0,6); mieszanie w gamma z kolorem mgły (add: × (1 − f))
	var fogd := Vector3(0.6, 0.7, 0.8)
	RenderingServer.global_shader_parameter_set("mw_fog_disp", Vector4(fogd.x, fogd.y, fogd.z, 1.0))
	RenderingServer.global_shader_parameter_set("mw_fog_range", Vector4(0.0, 10.0, 1000.0, 800.0))
	RenderingServer.global_shader_parameter_set("mw_fog_flags", Vector4(1.0, 0.0, 0.0, 1.0))
	var f := 1.0 - exp(-2.0 * 3.0 / 10.0)
	check(MW.shader_code("blend", "back", true).contains("mw_apply_fog(lit, VERTEX, false, mw_cam)"), "blend: mgła w shaderze")
	check(MW.shader_code("add", "back", true).contains("mw_apply_fog(lit, VERTEX, true, mw_cam)"), "add: mgła addytywna")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Compatibility: bez efektu kompozytora – mgła fog.glsl w shaderze także dla nieprzezroczystych
		check(MW.shader_code("opaque", "back", true).contains("mw_apply_fog"), "opaque (Compatibility): mgła w shaderze")
	else:
		check(not MW.shader_code("opaque", "back", true).contains("mw_apply_fog"), "opaque: mgła w efekcie kompozytora")
	var bb := bm.duplicate() as StandardMaterial3D
	bb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.surface_set_material(0, MWLit.from_material(bb, bm.get_meta("extras"), false, true))
	for sun_on in [false, true]:
		env.ambient_light_color = Color8(60, 60, 60)
		sun.light_color = Color8(255, 252, 238) if sun_on else Color(0, 0, 0)
		sun.look_at_from_position(Vector3.ZERO, -Vector3(sin(deg_to_rad(60.0)), 0, cos(deg_to_rad(60.0))), Vector3.UP)
		await _frames(4)
		var cf := await _px(64, 64)
		var lg: float = t * clampf(60.0 / 255.0 + (0.5 if sun_on else 0.0), 0.0, 1.0)
		var er: float = lerpf(lg, fogd.x, f)
		var eb: float = lerpf(lg, fogd.z, f)
		report["fog_blend_%s" % sun_on] = [snappedf(cf.r, 0.003), snappedf(er, 0.003), snappedf(cf.b, 0.003), snappedf(eb, 0.003)]
		check(absf(cf.r - er) < 0.012 and absf(cf.b - eb) < 0.012,
			"blend z mgłą (słońce %s): %s / OpenMW r %.3f b %.3f" % [sun_on, cf, er, eb])
	var ba := bm.duplicate() as StandardMaterial3D
	ba.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ba.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.surface_set_material(0, MWLit.from_material(ba, bm.get_meta("extras"), false, true))
	sun.light_color = Color(0, 0, 0)
	await _frames(4)
	var ca := await _px(64, 64)
	var ea: float = t * 60.0 / 255.0 * (1.0 - f)
	report["fog_add"] = [snappedf(ca.r, 0.003), snappedf(ea, 0.003)]
	check(absf(ca.r - ea) < 0.012, "add z mgłą: %.3f / OpenMW %.3f" % [ca.r, ea])
	# 3-. cząsteczki NIF (0.52, objects.vert z @particle): NiMaterialProperty, kolor cząsteczki jako kolor wierzchołka,
	# normalna (1, 1, 1)/√3 MW, światło punktowe (particle point lighting); efekt zaklęcia – otoczenie 1
	RenderingServer.global_shader_parameter_set("mw_fog_flags", Vector4(0.0, 0.0, 0.0, 0.0))
	mi.visible = false
	sun.light_color = Color8(128, 128, 128)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0, -1, 0), Vector3.FORWARD)     # słońce z góry: N·L = 1/√3
	for t3 in [["scene", {"material": {"ambient": [1, 1, 1], "diffuse": [1, 1, 1], "emissive": [0, 0, 0]}}, 0.5 * (60.0 / 255.0 + 128.0 / 255.0 * 0.57735)],
			["emisja", {"material": {"ambient": [1, 1, 1], "diffuse": [1, 1, 1], "emissive": [0.4, 0.4, 0.4]}}, 0.4 + 0.5 * (60.0 / 255.0 + 128.0 / 255.0 * 0.57735)],
			["bez kolorów", {"material": {"ambient": [0.5, 0.5, 0.5], "diffuse": [0, 0, 0], "emissive": [0.1, 0.1, 0.1]}, "vc_mode": "off"}, 0.1 + 0.5 * 60.0 / 255.0],
			["vfx", {"material": {"ambient": [1, 1, 1], "diffuse": [1, 1, 1], "emissive": [0, 0, 0]}}, 0.5 * (1.0 + 128.0 / 255.0 * 0.57735)]]:
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.vertex_color_use_as_albedo = true
		pm.set_meta("mw_particle", t3[1])
		var pq := QuadMesh.new()
		pq.size = Vector2(1, 1)
		var pmat: Material = MWLit.unlit(pm, false)
		if t3[0] == "vfx":
			pmat = MWLit.vfx_material(pmat)
		pq.material = pmat
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = MultiMesh.new()
		mmi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mmi.multimesh.use_colors = true
		mmi.multimesh.mesh = pq
		mmi.multimesh.instance_count = 1
		mmi.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -3)))
		mmi.multimesh.set_instance_color(0, Color(0.5, 0.5, 0.5, 1.0))
		root.add_child(mmi)
		await _frames(4)
		var cpx := await _px(64, 64)
		report["particle_" + String(t3[0])] = [snappedf(cpx.r, 0.003), snappedf(t3[2], 0.003)]
		check(absf(cpx.r - float(t3[2])) < 0.015, "cząsteczki (%s): %.3f / OpenMW %.3f" % [t3[0], cpx.r, t3[2]])
		mmi.queue_free()
	# miękkie cząstki (lib/particle/soft.glsl): zanik przy ścianie za cząsteczką i przy tafli wody
	var wall := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(20, 20)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color.BLACK
	wm.disable_fog = true
	wq.material = wm
	wall.mesh = wq
	root.add_child(wall)
	var sm0 := StandardMaterial3D.new()
	sm0.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm0.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm0.vertex_color_use_as_albedo = true
	sm0.set_meta("mw_particle", {"material": {"ambient": [0, 0, 0], "diffuse": [0, 0, 0], "emissive": [1, 1, 1]}, "vc_mode": "off"})
	MWLit.soft_particles = true
	var sq := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(1, 1)
	sqm.material = MWLit.soft_variant(MWLit.unlit(sm0, false), 0.5)
	sq.mesh = sqm
	sq.position = Vector3(0, 0, -3)
	root.add_child(sq)
	# [odległość ściany za cząsteczką, wysokość tafli pod środkiem kadru (NAN – bez wody), oczekiwane krycie]
	for t4 in [[0.05, NAN, 0.845 * pow(0.05 / 0.165, 1.3)], [0.1, NAN, 0.845 * pow(0.1 / 0.165, 1.3)], [1.0, NAN, 0.845], [1.0, -0.25, 0.845 * 0.5], [1.0, -5.0, 0.845]]:
		wall.position = Vector3(0, 0, -3.0 - float(t4[0]))
		RenderingServer.global_shader_parameter_set("mw_water", Vector4(0.0 if is_nan(t4[1]) else float(t4[1]), 0.0 if is_nan(t4[1]) else 1.0, 0.5, -1.0))
		await _frames(4)
		var spx := await _px(64, 64)
		var want_a := float(t4[2])
		if t4[1] == -0.25:                           # środek piksela (64, 64) leży nieco poniżej osi kamery
			var wy := root.get_camera_3d().project_position(Vector2(64.5, 64.5), 3.0).y
			want_a = 0.845 * smoothstep(0.0, 0.5, wy + 0.25)
		if not gamma:                                # bufor liniowy: mieszanie w przestrzeni liniowej
			want_a = pow(want_a, 1.0 / 2.2)
		report["soft_%s_%s" % [t4[0], t4[1]]] = [snappedf(spx.r, 0.003), snappedf(want_a, 0.003)]
		check(absf(spx.r - want_a) < 0.02, "miękkie cząstki (ściana %.2f m, woda %s): %.3f / OpenMW %.3f" % [t4[0], t4[1], spx.r, want_a])
	RenderingServer.global_shader_parameter_set("mw_water", Vector4.ZERO)
	MWLit.soft_particles = false
	sqm.material = MWLit.soft_variant(sqm.material, 0.5)
	wall.position.z = -3.05
	await _frames(4)
	check((await _px(64, 64)).r > 0.97, "ustawienie wyłączone: bez zaniku")
	sq.free()
	wall.free()
	mi.visible = true
	RenderingServer.global_shader_parameter_set("mw_fog_flags", Vector4(1.0, 0.0, 0.0, 1.0))
	sun.light_color = Color(0, 0, 0)
	await _frames(1)
	# 3a. obiekt przezroczysty pod wodą widziany znad wody (0.52, WaterAwareTransparentBin i computeFog): mgła podwodna
	# na odcinku pod wodą, zwykła na odcinku nad wodą, krycie × (1 − Fresnel powierzchni); tło czarne
	am.surface_set_material(0, MWLit.from_material(bb, bm.get_meta("extras"), false, true))
	var wcam: Camera3D = root.get_camera_3d()
	var wy := wcam.global_position.y - 0.2
	RenderingServer.global_shader_parameter_set("mw_water", Vector4(wy, 1.0, 1.2, -1.0))
	await _frames(4)
	var ray := wcam.project_ray_normal(Vector2(64.5, 100.5))
	var hit := ray * (3.0 / -ray.z)
	var cw := await _px(64, 100)
	var wd := 3.0 * (-0.2 - hit.y) / -hit.y
	var dc := sqrt(1.25)
	var uu := clampf(0.0625 / (-0.5 * dc + 0.5 - wd * MWCoords.UNITS_PER_METER / 2500.0) + 0.5 * dc + 0.5, 0.0, 1.0)
	var fw := 1.0 - exp(-2.0 * (3.0 - wd) / 10.0)
	var cc := absf(ray.normalized().y)
	var gg := sqrt(1.333 * 1.333 - 1.0 + cc * cc)
	var aa := (gg - cc) / (gg + cc)
	var bbb := (cc * (gg + cc) - 1.0) / (cc * (gg - cc) + 1.0)
	var fres := 0.5 * aa * aa * (1.0 + bbb * bbb)
	var ew: float = lerpf(lerpf(t * 60.0 / 255.0, 0.090195 * 1.2, uu), fogd.x, fw) * (1.0 - fres if preload("res://scripts/mw/mw_gamma.gd").active() else pow(1.0 - fres, 1.0 / 2.2))
	report["underwater_blend"] = [snappedf(cw.r, 0.003), snappedf(ew, 0.003), snappedf(fres, 0.003)]
	check(hit.y < -0.25 and fres > 0.1 and absf(cw.r - ew) < 0.015, "przezroczysty pod wodą: %.3f / OpenMW %.3f (Fresnel %.3f)" % [cw.r, ew, fres])
	RenderingServer.global_shader_parameter_set("mw_water", Vector4(0.0, 0.0, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set("mw_fog_flags", Vector4(0.0, 0.0, 0.0, 0.0))
	# 4. tryby kolorów wierzchołków (applyMaterialProperties): Emission – kolor wierzchołka jako emisja;
	# LightMode Emissive – diffuse i ambient 0 (tylko emisja materiału); brak kolorów w trybie AmbDif – diffuse 1
	var qa := q.get_mesh_arrays()
	var nv: int = (qa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray()
	cols.resize(nv)
	cols.fill(Color(0.2, 0.4, 0.6, 1.0))
	qa[Mesh.ARRAY_COLOR] = cols
	var vm := ArrayMesh.new()
	vm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, qa)
	mi.mesh = vm
	sun.light_color = Color(0, 0, 0)
	env.ambient_light_color = Color8(60, 60, 60)
	var cases := [
		["emission", {"mw_color_mode": "emission"}, true, t * clampf(60.0 / 255.0 * 0.5 + 0.2, 0.0, 1.0)],
		["amb_diff", {"mw_color_mode": "amb_diff"}, true, t * (0.2 * 60.0 / 255.0 + 0.1)],
		["light_emissive", {"mw_color_mode": "off", "mw_light_emissive": true}, true, t * 0.1],
		["vc_missing", {"mw_color_mode": "off", "mw_vc_missing": "amb_diff"}, false, t * (60.0 / 255.0 + 0.1)],
	]
	for cs in cases:
		var ex4: Dictionary = (cs[1] as Dictionary).duplicate()
		ex4["mw_material"] = {"diffuse": [0.8, 0.8, 0.8], "ambient": [0.5, 0.5, 0.5], "emissive": [0.1, 0.0, 0.0], "alpha": 1.0}
		ex4["mw_vertex_colors"] = bool(cs[2])
		vm.surface_set_material(0, MWLit.from_material(bm, ex4, bool(cs[2]), false))
		await _frames(4)
		var cv := await _px(64, 64)
		report["vc_" + String(cs[0])] = [snappedf(cv.r, 0.003), snappedf(float(cs[3]), 0.003)]
		check(absf(cv.r - float(cs[3])) < 0.012, "kolory wierzchołków %s: %.3f / OpenMW %.3f" % [cs[0], cv.r, cs[3]])
	# 5. podgląd postaci (CharacterPreview): światło i otoczenie podglądu zamiast zmiennych globalnych świata
	mi.mesh = am
	am.surface_set_material(0, sm)
	sun.light_color = Color(0, 0, 0)
	env.ambient_light_color = Color8(0, 0, 0)               # świat: ciemno
	var pr := deg_to_rad(60.0)
	var to_l := Vector3(sin(pr), 0, cos(pr))
	MWLit.set_preview_lighting(mi, to_l, Color(1.0, 0.9, 0.8), Color(0.2, 0.2, 0.2))
	await _frames(4)
	var cpv := await _px(64, 64)
	var epv: float = t * clampf(0.2 + 1.0 * cos(pr), 0.0, 1.0)
	report["preview"] = [snappedf(cpv.r, 0.003), snappedf(epv, 0.003)]
	check(absf(cpv.r - epv) < 0.015, "podgląd postaci: światło podglądu %.3f / OpenMW %.3f" % [cpv.r, epv])
	print("RESULT ", JSON.stringify({"test": "render_lit", "checks": checks, "failures": failures, "report": report}))
	quit(1 if failures.size() > 0 else 0)
