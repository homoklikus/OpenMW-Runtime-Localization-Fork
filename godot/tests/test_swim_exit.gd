extends SceneTree
## Etap 10 (zgłoszenie: z głębokiej wody nie da się wyjść): pływak przy brzegu wchodzi stopniem (Stepper::step
## w MovementSolver także pod wodą) i przestaje pływać; stworzenie tylko wodne (mIsAquatic) nie wychodzi na brzeg;
## ruch w górę ponad poziom pływania nadal zablokowany („don't allow to swim up into the air”).
## godot --headless --path godot -s res://tests/test_swim_exit.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _shore() -> Node3D:
	var root3 := Node3D.new()
	# dno 3 m pod wodą i brzeg: stok 30° do +0,5 m, dalej płasko (jak brzeg terenu)
	var floor_b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	cs.shape = box
	floor_b.add_child(cs)
	floor_b.position = Vector3(0, -3.5, 0)
	root3.add_child(floor_b)
	var ramp := StaticBody3D.new()
	var rs := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(10, 1, 8)
	rs.shape = rb
	ramp.add_child(rs)
	ramp.rotation.x = deg_to_rad(30.0)
	ramp.position = Vector3(0, -1.6, -8.0)
	root3.add_child(ramp)
	var land := StaticBody3D.new()
	var ls := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(10, 1, 60)
	ls.shape = lb
	land.add_child(ls)
	land.position = Vector3(0, 0.0, -40.5)
	root3.add_child(land)
	return root3

func _swimmer(scene: Node3D, aquatic: bool) -> CharacterBody3D:
	var a: CharacterBody3D = load("res://scripts/mw/mw_actor.gd").new()
	a.kind = "creature" if aquatic else "npc"
	a.aquatic = aquatic
	a.water_level = 0.0
	scene.add_child(a)
	a.global_position = Vector3(0, -1.8, -2.0)
	return a

func _swim_forward(a: CharacterBody3D, seconds: float) -> void:
	var t := 0.0
	var k := 0
	while t < seconds:
		a.move_input = Vector2(0, -1)
		await physics_frame
		t += 1.0 / 60.0
		k += 1
		if OS.get_environment("SWIM_TRACE") != "" and k % 15 == 0:
			print("  t=%.2f y=%.3f z=%.2f swim=%s" % [t, a.global_position.y, a.global_position.z, a.swimming])

func _run() -> void:
	var scene := _shore()
	root.add_child(scene)
	var a := _swimmer(scene, false)
	await physics_frame
	await physics_frame
	await _swim_forward(a, 0.3)
	check(a.swimming, "start: pływa (y %.2f)" % a.global_position.y)
	await _swim_forward(a, 8.0)
	print("pływak po 8 s: y=%.2f z=%.2f pływa=%s" % [a.global_position.y, a.global_position.z, a.swimming])
	check(not a.swimming and a.global_position.y > -0.3, "pływak wyszedł na brzeg (y %.2f, pływa %s)" % [a.global_position.y, a.swimming])
	a.queue_free()
	var f := _swimmer(scene, true)
	await physics_frame
	await _swim_forward(f, 8.0)
	print("ryba po 8 s: y=%.2f z=%.2f pływa=%s" % [f.global_position.y, f.global_position.z, f.swimming])
	check(f.global_position.y + f.height * 0.5 <= 0.05, "stworzenie wodne zostaje w wodzie (y %.2f)" % f.global_position.y)
	print("RESULT ", JSON.stringify({"test": "swim_exit", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
