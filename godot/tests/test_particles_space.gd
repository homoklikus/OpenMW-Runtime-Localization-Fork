extends SceneTree
## Układ cząsteczek jak OpenMW 0.51 (nifloader handleParticleSystem): flaga ParticleFlag_LocalSpace (0x80) najbliższego
## węzła NiBSAnimationNode/NiBSParticleNode – cząsteczki w układzie węzła systemu (podążają za efektem, np. ogień
## rzucania magic_cast_dst przy idącym graczu), emisja w bieżącym punkcie animowanego emitera (emitterToPs bez skali);
## bez flagi – w układzie świata (InverseWorldMatrix), pod emiterem. Bez danych gry.
## godot --headless --path godot -s res://tests/test_particles_space.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _model(flags: int) -> Node3D:
	var root := Node3D.new()
	root.name = "fx"
	var ps := Node3D.new()
	ps.name = "glow"
	ps.set_meta("extras", {"mw_name": "glow", "mw_bs_flags": flags})
	ps.position = Vector3(0.5, 1.0, 0.0)
	root.add_child(ps)
	var spray := Node3D.new()
	spray.name = "SuperSpray"
	spray.set_meta("extras", {"mw_name": "SuperSpray", "mw_particles": {"emitter": "glow Emitter", "amount": 8,
		"lifetime": 1.0, "speed": 1.0, "direction": [0, 1, 0], "size": 0.2,
		"emission_box_extents": [0.4, 0.4, 0.4]}})
	ps.add_child(spray)
	var em := Node3D.new()
	em.name = "glow Emitter"
	em.set_meta("extras", {"mw_name": "glow Emitter"})
	em.position = Vector3(0.5, 1.0, 0.0)
	root.add_child(em)
	return root

func _run() -> void:
	# lokalny (flagi 138 = 0x8A, jak glow w magic_cast_dst)
	var a := _model(138)
	MWControllers.apply(a, "")
	root.add_child(a)
	var cps := a.find_children("*", "CPUParticles3D", true, false)
	check(cps.size() == 1, "jeden system cząsteczek")
	var cp := cps[0] as CPUParticles3D
	check(cp.local_coords, "0x80: local_coords (RELATIVE_RF)")
	check(cp.get_parent().name == "SuperSpray", "0x80: pod węzłem systemu, nie pod emiterem")
	check(cp.emission_shape == CPUParticles3D.EMISSION_SHAPE_POINTS and (cp.get_meta("mw_local_points") as PackedVector3Array).size() == 64,
		"0x80: punkty emisji z prostopadłościanu emitera")
	var em := a.get_node("glow Emitter") as Node3D
	em.position = Vector3(2.5, 1.0, 0.0)            # emiter przesunięty animacją (+2 m w osi x)
	em.rotation = Vector3(0, 0, PI / 2)             # i obrócony o 90° (kierunek y → −x)
	await process_frame
	await process_frame
	var pts := cp.emission_points
	var c := Vector3.ZERO
	for q in pts:
		c += q
	c /= maxf(1.0, float(pts.size()))
	check(c.distance_to(Vector3(2.0, 0.0, 0.0)) < 0.15, "0x80: emisja w bieżącym punkcie emitera w układzie systemu (%s)" % str(c))
	check(cp.direction.distance_to(Vector3(-1, 0, 0)) < 0.01, "0x80: kierunek obrócony jak emiter (%s)" % str(cp.direction))
	# świat (flagi 10, jak hand01 – VFX_Hands)
	var b := _model(10)
	MWControllers.apply(b, "")
	root.add_child(b)
	var cpw := b.find_children("*", "CPUParticles3D", true, false)[0] as CPUParticles3D
	check(not cpw.local_coords and cpw.get_parent().name == "glow Emitter", "bez 0x80: układ świata, pod emiterem")
	var qmat := (cpw.mesh as PrimitiveMesh).material as BaseMaterial3D
	check(qmat.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES and qmat.billboard_keep_scale,
		"cząsteczki: billboard z zachowaniem skali (GrowFadeAffector – scale_amount_curve)")
	# ParticleShooter::shoot: declination 90° ± 0, azymut ± 180° – pierścień w poziomie, nie jeden promień
	var ring := MWParticleGravity.new()
	root.add_child(ring)
	MWControllers.configure_particles(ring, {"amount": 300, "lifetime": 1.0, "speed": 2.0, "direction": [1.0, 0.0, 0.0], "spread_deg": 0.0,
		"horizontal_angle_deg": 180.0, "size": 0.01})
	var bb := AABB()
	for d in ring.emission_normals:
		bb = bb.expand(d)
	check(ring.emission_shape == CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS and ring.direction == Vector3(0, 0, 1) and ring.spread == 0.0
		and bb.position.x < -0.99 and bb.end.x > 0.99 and bb.position.z < -0.99 and bb.end.z > 0.99 and bb.size.y < 0.01, "pierścień: kierunki we wszystkie strony (%s)" % bb)
	# stożek 30° ± 10° wokół osi, i sam kierunek osi bez rozrzutu
	var cs := MWControllers.shoot_set(deg_to_rad(30), deg_to_rad(10), 0.0, PI, Vector3(1, 0, 0))
	var lo := 180.0
	var hi := 0.0
	var mean := Vector3.ZERO
	for d in cs[1]:
		var an := rad_to_deg((d as Vector3).angle_to(Vector3.UP))
		lo = minf(lo, an)
		hi = maxf(hi, an)
		mean += d / cs[1].size()
	check(lo > 19.9 and lo < 21.0 and hi < 40.1 and hi > 39.0 and Vector2(mean.x, mean.z).length() < 0.02, "stożek 20–40° (%.1f–%.1f, średnia %s)" % [lo, hi, mean])
	MWControllers.configure_particles(ring, {"amount": 10, "lifetime": 1.0, "speed": 2.0, "direction": [0.0, 1.0, 0.0], "spread_deg": 0.0, "horizontal_angle_deg": 180.0})
	check(ring.emission_shape == CPUParticles3D.EMISSION_SHAPE_POINT and ring.direction == Vector3.UP, "oś pionowa bez rozrzutu: jeden kierunek")
	ring.queue_free()
	# GrowFadeAffector: fade = czas życia (hand01) – rozmiar maleje liniowo od narodzin: połowa życia → 0,5
	var gf := MWControllers.growfade_curve(0.0, 0.7333, 0.7333)
	check(absf(gf.sample(0.5) - 0.5) < 0.01 and absf(gf.sample(0.0) - 1.0) < 0.01 and gf.sample(1.0) < 0.01,
		"GrowFade: fade = życie – liniowo od 1 do 0 (%.3f w połowie)" % gf.sample(0.5))
	# grow 0,1 s i fade 0,2 s przy życiu 1 s: rośnie do 0,1, pełny rozmiar, maleje od 0,8
	var gf2 := MWControllers.growfade_curve(0.1, 0.2, 1.0)
	check(absf(gf2.sample(0.05) - 0.5) < 0.02 and absf(gf2.sample(0.5) - 1.0) < 0.01 and absf(gf2.sample(0.9) - 0.5) < 0.02,
		"GrowFade: grow i fade w sekundach (%.2f / %.2f / %.2f)" % [gf2.sample(0.05), gf2.sample(0.5), gf2.sample(0.9)])
	check(cpw.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX, "bez 0x80: prostopadłościan emitera")
	# odświeżenie wypieczonej sceny (refresh_particles): system z dawnej wersji pod emiterem → pod węzeł systemu
	var c2 := _model(138)
	MWControllers.apply(c2, "")
	var old := c2.find_children("*", "CPUParticles3D", true, false)[0] as CPUParticles3D
	old.get_parent().remove_child(old)
	(c2.get_node("glow Emitter") as Node).add_child(old)
	old.local_coords = false
	check(MWControllers.refresh_particles(c2) == 1, "odświeżenie: jeden system")
	check(old.local_coords and old.get_parent().name == "SuperSpray", "odświeżenie: układ lokalny i węzeł systemu")
	c2.free()
	# NiBillboardNode: obrót do kamery z zachowaniem skali węzła (BillboardCallback) – kontrolery skali działają
	var bbn := Node3D.new()
	bbn.set_meta("extras", {"mw_billboard": true})
	var bmi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, qm.get_mesh_arrays())
	am.surface_set_material(0, StandardMaterial3D.new())
	bmi.mesh = am
	bbn.add_child(bmi)
	MWModelCache._fix_materials(bmi, {})
	var bmat := am.surface_get_material(0) as BaseMaterial3D
	check(bmat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED and bmat.billboard_keep_scale, "billboard z zachowaniem skali węzła")
	bbn.free()
	a.queue_free()
	b.queue_free()
	await process_frame
	print("RESULT ", JSON.stringify({"test": "particles_space", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
