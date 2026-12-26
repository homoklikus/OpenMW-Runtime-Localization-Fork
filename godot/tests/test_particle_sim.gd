extends SceneTree
## Kolidery i bomba cząsteczek (mw_particle_sim.gd) wobec wzorów nifosg/particle.cpp z OpenMW 0.52.
## godot --headless --path godot -s res://tests/test_particle_sim.gd -- --data=KATALOG (dane syntetyczne, hard_particles)

const Sim := preload("res://scripts/mw/mw_particle_sim.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _near(a: Vector3, b: Vector3, e := 1e-4) -> bool:
	return a.distance_to(b) < e

func _run() -> void:
	var s = Sim.new()
	var id := Transform3D.IDENTITY
	# płaszczyzna y = −1, bok 4 (wzdłuż X) × 2 (wzdłuż Z): extents zapisane odwrotnie
	var pl := {"normal": [0, 1, 0], "distance": -1.0, "position": [0, -1, 0], "x": [1, 0, 0], "y": [0, 0, 1], "extents": [2.0, 4.0], "bounce": 0.5}
	check(_near(s._plane(pl, id, Vector3(1.9, -0.9, 0), Vector3(1, -4, 0), 0.1), Vector3(0.5, 2, 0)), "odbicie od płaszczyzny ze współczynnikiem")
	check(_near(s._plane(pl, id, Vector3(2.1, -0.9, 0), Vector3(1, -4, 0), 0.1), Vector3(1, -4, 0)), "poza prostokątem (X) – bez odbicia")
	check(_near(s._plane(pl, id, Vector3(0, -0.9, 1.1), Vector3(1, -4, 0), 0.1), Vector3(1, -4, 0)), "poza prostokątem (Z) – bez odbicia")
	check(_near(s._plane(pl, id, Vector3(0, -0.5, 0), Vector3(0, -4, 0), 0.1), Vector3(0, -4, 0)), "nie dolatuje w tym kroku")
	check(_near(s._plane(pl, id, Vector3(0, -0.9, 0), Vector3(0, 4, 0), 0.1), Vector3(0, 4, 0)), "oddala się")
	check(_near(s._plane(pl, id, Vector3(0, -1.1, 0), Vector3(0, 4, 0), 0.1), Vector3(0, -2, 0)), "odbicie także od spodu")
	# układ systemu obrócony o 90° wokół Z i przesunięty: normalna = −X
	var rx := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(10, 0, 0))
	check(_near(s._plane(pl, rx, Vector3(10.9, 0, 0), Vector3(4, 1, 0), 0.1), Vector3(-2, 0.5, 0)), "płaszczyzna w układzie systemu cząsteczek")
	var sp := {"center": [0, 0, 0], "radius": 1.0, "bounce": 0.5}
	check(_near(s._sphere(sp, id, Vector3(2, 0, 0), Vector3(-4, 0, 0), 0.3), Vector3(2, 0, 0)), "kula z zewnątrz")
	check(_near(s._sphere(sp, id, Vector3(2, 0, 0), Vector3(-4, 0, 0), 0.2), Vector3(-4, 0, 0)), "kula: za daleko")
	check(_near(s._sphere(sp, id, Vector3(2, 0, 0), Vector3(4, 0, 0), 0.3), Vector3(4, 0, 0)), "kula: oddala się")
	check(_near(s._sphere(sp, id, Vector3(0.5, 0, 0), Vector3(4, 0, 0), 0.2), Vector3(-2, 0, 0)), "kula od środka")
	check(_near(s._sphere(sp, id, Vector3(2, 1.5, 0), Vector3(-4, 0, 0), 1.0), Vector3(-4, 0, 0)), "kula: mija")
	s.time = 0.3
	var bo := {"position": [0, 0, 0], "direction": [0, 1, 0], "range": 10.0, "strength": 8.0, "start": 0.2, "duration": 0.5, "decay": 1, "symmetry": 0}
	check(_near(s._bomb(bo, id, Vector3(5, 0, 0), Vector3.ZERO, 0.5), Vector3(2, 0, 0)), "bomba: kula, zanik liniowy")
	bo.decay = 2
	check(_near(s._bomb(bo, id, Vector3(5, 0, 0), Vector3.ZERO, 0.5), Vector3(4 * exp(-0.5), 0, 0)), "bomba: zanik wykładniczy")
	bo.decay = 0
	bo.symmetry = 1
	check(_near(s._bomb(bo, id, Vector3(3, 4, 0), Vector3.ZERO, 0.5), Vector3(4, 0, 0)), "bomba: walec")
	bo.symmetry = 2
	check(_near(s._bomb(bo, id, Vector3(3, -4, 0), Vector3.ZERO, 0.5), Vector3(0, -4, 0)), "bomba: płaszczyzna")
	s.time = 0.1
	check(_near(s._bomb(bo, id, Vector3(5, 0, 0), Vector3.ONE, 0.5), Vector3.ONE), "bomba: przed startem")
	s.time = 0.71
	check(_near(s._bomb(bo, id, Vector3(5, 0, 0), Vector3.ONE, 0.5), Vector3.ONE), "bomba: po czasie")
	s.free()
	# cały system z modelu: konwerter → scena → symulacja
	var data := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--data="):
			data = a.substr(7)
	var cache := MWModelCache.new(data)
	var m := cache.instantiate("meshes/synth/hard_particles.glb")
	check(m != null, "hard_particles.glb wczytany")
	if m != null:
		root.add_child(m)
		await process_frame
		var sims := m.find_children("*", "MultiMeshInstance3D", true, false).filter(func(x): return x.get_script() == Sim)
		if sims.is_empty():                         # węzły wewnętrzne – find_children ich nie zwraca
			for c in m.find_children("*", "CPUParticles3D", true, false):
				for k in c.get_child_count(true):
					if c.get_child(k, true).get_script() == Sim:
						sims.append(c.get_child(k, true))
		check(sims.size() == 2, "systemy z koliderami i bombą (%d)" % sims.size())
		if not sims.is_empty():
			var q = sims[0]
			check(q.ops.size() == 2 and String(q.ops[0].type) == "collider_plane" and String(q.ops[1].type) == "collider_sphere", "kolejność koliderów")
			check(q.cp.layers == 0 and q.multimesh.mesh == q.cp.mesh, "rysuje symulacja, nie CPUParticles3D")
			for i in 200:
				q.step(1.0 / 60.0, true)
			check(q.pos.size() > 0 and q.pos.size() <= q.quota, "liczba cząsteczek w granicach (%d z %d)" % [q.pos.size(), q.quota])
			for i in 200:
				q.step(1.0 / 60.0, false)
			check(q.pos.is_empty(), "po wyłączeniu emisji cząsteczki wygasają")
		m.free()
	print("RESULT ", JSON.stringify({"test": "particle_sim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
