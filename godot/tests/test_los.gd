extends SceneTree
## Etap 10 (3.3): GetLOS z wysokości oczu aktora (PhysicsTaskScheduler::hasLineOfSight: środek kształtu kolizji
## + 0,9 × halfExtents.z; promień tylko przez świat, teren i drzwi) i GetDetected z [Game] actors processing range
## (getObjectsInRange: sąsiedzi z graczem).
## godot --headless --path godot -s res://tests/test_los.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _phys(n: int) -> void:
	for i in n:
		await physics_frame

func _wall(main, center: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	main.add_child(b)
	b.global_position = center
	return b

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var ai = main.ai
	ai.enabled = false
	var vm = main.scripts
	var a: Node3D = vm.resolve("synth_villager").get("node")
	var b: Node3D = vm.resolve("synth_villager_f").get("node")
	var cr: Node3D = null
	for n in ai.actor_nodes():
		if String(n.get_meta("mw_actor", "")) == "creature":
			cr = n
			break
	check(a != null and b != null and cr != null, "aktorzy wczytani")
	if a == null or b == null or cr == null:
		_finish()
		return
	# punkt oczu: środek kształtu + 0,9 × połowa wysokości
	var col := a.get_node("Capsule") as CollisionShape3D
	var half := (col.shape as BoxShape3D).size.y * 0.5
	var eye: Vector3 = MWActorAI.eye_point(a)
	check(eye.is_equal_approx(col.global_position + Vector3(0, half * 0.9, 0)), "oczy NPC: środek kształtu + 0,9 × połowa wysokości")
	check(absf(eye.y - a.global_position.y - 1.5) > 0.02, "oczy NPC nie na stałych 1,5 m (%.2f m)" % (eye.y - a.global_position.y))
	var ceye: Vector3 = MWActorAI.eye_point(cr)
	var ccol := cr.get_node("Capsule") as CollisionShape3D
	check(ceye.is_equal_approx(ccol.global_position + Vector3(0, (ccol.shape as BoxShape3D).size.y * 0.5 * ccol.global_basis.get_scale().y * 0.9, 0)),
		"oczy stworzenia z jego kształtu (%.2f m)" % (ceye.y - cr.global_position.y))
	# dwaj NPC obok siebie na otwartym terenie, ściana pomiędzy
	var base: Vector3 = main.player.global_position + Vector3(0, 0, -8)
	a.global_position = base
	b.global_position = base + Vector3(4, 0, 0)
	a.velocity = Vector3.ZERO
	b.velocity = Vector3.ZERO
	await _phys(3)
	var ya: float = MWActorAI.eye_point(a).y
	var yb: float = MWActorAI.eye_point(b).y
	var top_below := minf(ya, yb) - 0.05
	var floor_y := minf(a.global_position.y, b.global_position.y) - 1.0
	var w := _wall(main, Vector3(base.x + 2, (floor_y + top_below) * 0.5, base.z), Vector3(0.2, top_below - floor_y, 3))
	await _phys(2)
	check(ai._los(a, b) and ai._los(b, a), "ściana tuż poniżej oczu: widać (oczy %.2f / %.2f, ściana do %.2f)" % [ya, yb, top_below])
	w.free()
	var top_above := maxf(ya, yb) + 0.05
	w = _wall(main, Vector3(base.x + 2, (floor_y + top_above) * 0.5, base.z), Vector3(0.2, top_above - floor_y, 3))
	await _phys(2)
	check(not ai._los(a, b), "ściana tuż powyżej oczu: zasłania")
	w.free()
	# aktor nie zasłania (maska bez aktorów)
	cr.global_position = base + Vector3(2, 0, 0)
	await _phys(2)
	check(ai._los(a, b), "aktor pomiędzy nie zasłania")
	check(ai._los(a, a), "ten sam aktor: zawsze widać")
	# GetDetected: zasięg z ustawień
	var old_range = main.settings.get("actors_processing_range", 7168.0)
	main.settings["actors_processing_range"] = 1.0
	con_exec(main, "set synthstate to 5")
	con_exec(main, "set synthstate to GetDetected synth_villager")
	check(float(main.scripts.get_global("synthstate")) == 0.0, "GetDetected: zasięg 1 j. – nikt nie widzi")
	main.settings["actors_processing_range"] = old_range
	_finish()

func con_exec(main, cmd: String) -> void:
	main.console.execute(cmd)

func _finish() -> void:
	print("test_los: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "los"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
