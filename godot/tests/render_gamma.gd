extends SceneTree
## Bufor sceny w wartościach gamma (MWGamma) wobec OpenMW 0.51 (bufor bez sRGB: mieszanie na wartościach
## wyświetlanych). Wymaga okna (Xvfb):
## DISPLAY=:78 godot --path godot --resolution 128x128 -s res://tests/render_gamma.gd
## Sprawdza: kolor nieprzezroczysty, mieszanie addytywne i alfa (wzory OpenMW: dst + src, mix(dst, src, a)),
## materiały Godota zastępowane przez MWLit bez cieniowania (kolor × tekstura × kolor wierzchołka bez dekodowania
## sRGB), billboard z zachowaniem skali, cząsteczki CPUParticles3D, kontroler materiału (ścieżki animacji),
## a w buforze liniowym – dotychczasowe wartości (bez zmian zachowania trybu „godot”).

const MWGamma := preload("res://scripts/mw/mw_gamma.gd")
const MWLit := preload("res://scripts/mw/mw_lit.gd")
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
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _px(x: int, y: int) -> Color:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(x, y)

func _quad(z: float, mat: Material, size := 4.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.material_override = mat
	mi.position = Vector3(0, 0, z)
	root.add_child(mi)
	return mi

func _std(c: Color, blend := BaseMaterial3D.BLEND_MODE_MIX, transparent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.blend_mode = blend
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

## Scena z dwiema warstwami: tło (z = −3) i nakładka (z = −2); wartość wyświetlana na środku.
func _layers(bottom: Material, top: Material) -> float:
	var a := _quad(-3.0, bottom)
	var b := _quad(-2.0, top) if top != null else null
	await _frames(3)
	var c := await _px(64, 64)
	a.queue_free()
	if b != null:
		b.queue_free()
	await _frames(1)
	return c.r

func _setup_env() -> void:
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
	we.name = "WE"
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.current = true

func _run() -> void:
	# --- tryb gamma ---------------------------------------------------------------------------------
	MWGamma.set_active(true)
	_setup_env()
	var g := func(c: Color, blend := BaseMaterial3D.BLEND_MODE_MIX, tr := false) -> Material:
		return MWLit.gamma_material(_std(c, blend, tr))
	var m0: Material = g.call(Color(0.5, 0.5, 0.5))
	check(m0 is ShaderMaterial and m0.has_meta("mw_lit"), "gamma: StandardMaterial3D bez cieniowania → MWLit")
	check(bool((m0.get_meta("mw_lit_opts", {}) as Dictionary).get("unshaded", false)), "gamma: wariant bez cieniowania")
	var v_opaque: float = await _layers(m0, null)
	report["opaque_0.5"] = snappedf(v_opaque, 0.002)
	check(absf(v_opaque - 0.5) < 0.006, "gamma: kolor 0,5 wyświetlany jako 0,5 (%.3f)" % v_opaque)
	# addytywne: OpenMW 0,3 + 0,3 = 0,6 (bufor liniowy: (2 × 0,3^2,2)^(1/2,2) = 0,41)
	var v_add: float = await _layers(g.call(Color(0.3, 0.3, 0.3)), g.call(Color(0.3, 0.3, 0.3), BaseMaterial3D.BLEND_MODE_ADD, true))
	report["add_0.3+0.3"] = snappedf(v_add, 0.002)
	check(absf(v_add - 0.6) < 0.008, "gamma: mieszanie addytywne 0,3 + 0,3 = 0,6 jak OpenMW (%.3f)" % v_add)
	# alfa: mix(0, 1, 0,5) = 0,5 (bufor liniowy: 0,5^(1/2,2) = 0,73)
	var v_mix: float = await _layers(g.call(Color(0, 0, 0)), g.call(Color(1, 1, 1, 0.5), BaseMaterial3D.BLEND_MODE_MIX, true))
	report["mix_0.5"] = snappedf(v_mix, 0.002)
	check(absf(v_mix - 0.5) < 0.008, "gamma: mieszanie alfa 50 %% bieli nad czernią = 0,5 jak OpenMW (%.3f)" % v_mix)
	# tekstura i kolor wierzchołka bez dekodowania sRGB: 0,6 × 0,5 = 0,3
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.6, 0.6, 1.0))
	var st := _std(Color(1, 1, 1))
	st.albedo_texture = ImageTexture.create_from_image(img)
	st.vertex_color_use_as_albedo = true
	var vm := MWLit.gamma_material(st)
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-2, -2, 0), Vector3(2, -2, 0), Vector3(2, 2, 0), Vector3(-2, 2, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	mi.material_override = vm
	mi.position = Vector3(0, 0, -2)
	root.add_child(mi)
	await _frames(3)
	var vt := (await _px(64, 64)).r
	report["tex_vc"] = snappedf(vt, 0.002)
	check(absf(vt - 0.3) < 0.008, "gamma: tekstura 0,6 × kolor wierzchołka 0,5 = 0,3 (%.3f)" % vt)
	mi.queue_free()
	await _frames(1)
	# billboard z zachowaniem skali: kwadrat obrócony tyłem do kamery i skala 0,5 – nadal widoczny, połowa boku
	var bb := _std(Color(1, 1, 1))
	bb.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bb.billboard_keep_scale = true
	var bm := MWLit.gamma_material(bb)
	check(int((bm.get_meta("mw_lit_opts", {}) as Dictionary).get("billboard", 0)) == 1, "gamma: billboard w wariancie")
	var bq := _quad(-4.0, bm, 2.0)
	bq.rotation = Vector3(0, PI, 0)
	bq.scale = Vector3(0.5, 0.5, 0.5)
	await _frames(3)
	var cimg := root.get_texture().get_image()
	var wide := 0
	for x in 128:
		if cimg.get_pixel(x, 64).r > 0.5:
			wide += 1
	# bok 2 × 0,5 = 1 m w odległości 4 m przy FOV 60°: 1 / (2 × 4 × tan 30°) × 128 ≈ 27,7 px
	report["billboard_px"] = wide
	check(absf(wide - 27.7) <= 2.5, "gamma: billboard z zachowaniem skali – szerokość %d px (≈ 28)" % wide)
	bq.queue_free()
	await _frames(1)
	# NiBillboardNode: kwadrat modelu leży w płaszczyźnie XY osi NIF (Godot XZ) – przodem do kamery obraca się ta
	# płaszczyzna, a oś y węzła NIF (−Z) wyznacza górę obrazu (0.52, AutoTransform::AlwaysFaceCamera / RotateAboutUp)
	for mode in [4, 5]:
		var nb := _std(Color(1, 1, 1))
		nb.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		nb.billboard_keep_scale = true
		nb.set_meta("mw_node_billboard", mode)
		var np := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(1.0, 0.5)
		np.mesh = pm2
		np.material_override = MWLit.gamma_material(nb)
		np.position = Vector3(0, 0, -4)
		root.add_child(np)
		var got := []
		for rot in [Vector3(PI / 2, 0, 0), Vector3(PI / 2, 1.1, 0)]:      # oś y węzła w górę, obrót wokół pionu bez znaczenia
			np.rotation_order = EULER_ORDER_YXZ
			np.rotation = rot
			await _frames(3)
			var bi := root.get_texture().get_image()
			var w := 0
			var h := 0
			for x in 128:
				w += 1 if bi.get_pixel(x, 64).r > 0.5 else 0
				h += 1 if bi.get_pixel(64, x).r > 0.5 else 0
			got.append([w, h])
			check(absi(w - 28) <= 2 and absi(h - 14) <= 2, "NiBillboardNode (tryb %d): %d × %d px (≈ 28 × 14)" % [mode, w, h])
		report["node_billboard_%d" % mode] = got
		np.queue_free()
		await _frames(1)
	# cząsteczki CPUParticles3D (materiał quadu jak MWControllers._particles): kolor cząsteczki w gamma
	var cp := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3, 3)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = pm
	cp.mesh = quad
	cp.amount = 2
	cp.lifetime = 100.0
	cp.explosiveness = 1.0
	cp.direction = Vector3.ZERO
	cp.spread = 0.0
	cp.gravity = Vector3.ZERO
	cp.initial_velocity_min = 0.0
	cp.initial_velocity_max = 0.0
	cp.color = Color(0.25, 0.25, 0.25, 1.0)
	cp.position = Vector3(0, 0, -4)
	var holder := Node3D.new()
	holder.add_child(cp)
	MWLit.apply_node(holder)
	check(quad.material is ShaderMaterial, "gamma: materiał quadu cząsteczek → MWLit")
	root.add_child(holder)
	await _frames(4)
	var vp := (await _px(64, 64)).r
	report["particles_2x0.25"] = snappedf(vp, 0.002)
	# dwie cząsteczki w tym samym miejscu, addytywnie: 0,25 + 0,25 = 0,5
	check(absf(vp - 0.5) < 0.01, "gamma: dwie cząsteczki addytywne 0,25 + 0,25 = 0,5 (%.3f)" % vp)
	holder.queue_free()
	await _frames(1)
	# kontroler materiału (NiAlphaController – ścieżka surface_material_override/0:albedo_color) → mat_diffuse
	var croot := Node3D.new()
	var cmi := MeshInstance3D.new()
	cmi.name = "M"
	var cam_mesh := ArrayMesh.new()
	cam_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var cbase := StandardMaterial3D.new()
	cbase.set_meta("extras", {"mw_material": {"diffuse": [0.2, 0.4, 0.6], "alpha": 1.0}})
	cam_mesh.surface_set_material(0, cbase)
	cmi.mesh = cam_mesh
	croot.add_child(cmi)
	var ov := cbase.duplicate() as StandardMaterial3D
	ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmi.set_surface_override_material(0, ov)
	var anim := Animation.new()
	var tr := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(tr, NodePath("M:surface_material_override/0:albedo_color"))
	anim.track_insert_key(tr, 0.0, Color(1, 1, 1, 0.25))
	var ap := AnimationPlayer.new()
	ap.name = "MWCtl_alpha_1"
	var lib := AnimationLibrary.new()
	lib.add_animation("ctl", anim)
	ap.add_animation_library("", lib)
	croot.add_child(ap)
	ap.root_node = NodePath("..")
	var changed := MWLit.apply_node(croot)
	check(changed, "gamma: kontroler materiału – scena zmieniona (ponowne pakowanie)")
	check(String(anim.track_get_path(tr)) == "M:surface_material_override/0:shader_parameter/mat_diffuse",
		"gamma: ścieżka kontrolera alfa → mat_diffuse (%s)" % String(anim.track_get_path(tr)))
	var kv = anim.track_get_key_value(tr, 0)
	check(kv is Vector4 and (kv as Vector4).is_equal_approx(Vector4(0.2, 0.4, 0.6, 0.25)),
		"gamma: klucz alfa zachowuje diffuse materiału (%s)" % str(kv))
	croot.free()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Compatibility: bez tablicy korekcji wyjścia – bufor liniowy nie jest tam używany (MWGamma.configure)
		print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "report": report}))
		quit(1 if not failures.is_empty() else 0)
		return
	# --- bufor liniowy (tryb „godot”) – bez zmian -----------------------------------------------------
	MWGamma.set_active(false)
	(root.get_node("WE") as WorldEnvironment).environment.adjustment_color_correction = MWGamma.lut()
	check(MWLit.gamma_material(pm) == pm, "liniowy: materiały Godota bez zmian")
	var l_add: float = await _layers(_std(Color(0.3, 0.3, 0.3)), _std(Color(0.3, 0.3, 0.3), BaseMaterial3D.BLEND_MODE_ADD, true))
	report["linear_add"] = snappedf(l_add, 0.002)
	# StandardMaterial3D: kolor dekodowany sRGB; port wyświetla (Σ sRGB⁻¹(0,3))^(1/2,2)
	var lin03 := pow((0.3 + 0.055) / 1.055, 2.4)
	var expect := pow(2.0 * lin03, 1.0 / 2.2)
	check(absf(l_add - expect) < 0.01, "liniowy: addytywne jak dotąd (%.3f / %.3f)" % [l_add, expect])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "report": report}))
	quit(1 if not failures.is_empty() else 0)
