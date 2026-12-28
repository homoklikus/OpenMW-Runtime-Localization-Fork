extends SceneTree
## Aktor na głowie innego aktora (MovementSolver): nie jedzie na nim, nie jest „na podłożu” (bez skoku), a gdy tamten
## odejdzie – spada na świat. Skok zachowuje rozpęd, skradający się nie skacze, próg do 34 j. bez zatrzymania, ściana
## zatrzymuje, dotyk w bok nie. Bez danych gry.
const Actor := preload("res://scripts/mw/mw_actor.gd")

var fails := []
var n := 0

func check(c: bool, m: String) -> void:
	n += 1
	if not c:
		fails.append(m)
		print("FAIL: ", m)

func _actor(at: Vector3) -> CharacterBody3D:
	var a = Actor.new()
	a.capsule_extents = Vector3(0.3, 0.9, 0.3)
	a.position = at                  # przed dodaniem: inaczej oba ciała stoją przez krok fizyki w tym samym miejscu
	root.add_child(a)
	a.set_physics_process(false)
	return a

func _box(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	c.shape = sh
	b.add_child(c)
	b.position = at
	root.add_child(b)

func _steps(a: CharacterBody3D, count: int) -> void:
	for i in count:
		await physics_frame
		a.step(1.0 / 60.0)

func _movement() -> void:
	var a := _actor(Vector3(10, 0.05, 0))
	a.walk_speed = 3.0
	a.jump_velocity = 5.0
	a.step_height = 34.0 / 70.0
	await _steps(a, 30)
	check(a.on_ground(), "aktor stoi")
	# skradający się nie skacze (character.cpp)
	a.want_sneak = true
	a.want_jump = true
	await _steps(a, 1)
	check(a.on_ground() and a.velocity.y <= 0.0, "skradający się nie skacze")
	a.want_sneak = false
	# skok w ruchu: wektor (kierunek, 1) × wysokość × 0,707, rozpęd zostaje po puszczeniu klawisza (mInertia)
	a.move_input = Vector2(0, -1)
	a.want_jump = true
	await _steps(a, 1)
	check(not a.on_ground() and absf(Vector2(a.velocity.x, a.velocity.z).length() - 5.0 * 0.707) < 0.2,
			"rozpęd poziomy skoku 0,707 × wysokość (%s)" % a.velocity)
	a.move_input = Vector2()
	var z: float = a.global_position.z
	await _steps(a, 12)
	check(absf(z - a.global_position.z - 5.0 * 0.707 * 0.2) < 0.06, "w locie bez klawisza leci dalej (%.2f)" % (z - a.global_position.z))
	await _steps(a, 120)
	check(a.on_ground(), "wylądował")
	z = a.global_position.z
	await _steps(a, 10)
	check(absf(z - a.global_position.z) < 0.001, "po lądowaniu stoi")
	# próg 30 j. – wchodzi, 40 j. – zatrzymuje (Stepper, sStepSizeUp 34)
	var x := 20.0
	for h in [30.0, 40.0]:
		_box(Vector3(4, 2, 4), Vector3(x, h / 70.0 - 1.0, -4.0))
		var b := _actor(Vector3(x, 0.05, 0))
		b.walk_speed = 3.0
		b.step_height = 34.0 / 70.0
		await _steps(b, 20)
		b.move_input = Vector2(0, -1)
		await _steps(b, 60)
		if h < 34.0:
			check(b.global_position.z < -2.5 and absf(b.global_position.y - h / 70.0) < 0.05, "wszedł na próg %d j. (%s)" % [h, b.global_position])
		else:
			check(b.global_position.z > -1.75 and b.global_position.y < 0.05, "próg %d j. zatrzymał (%s)" % [h, b.global_position])
		x += 10.0
	# ściana, której aktor dotyka bokiem, nie zatrzymuje; ukośnie – poślizg wzdłuż
	_box(Vector3(1, 4, 30), Vector3(x + 0.8, 1.0, 0))
	var w := _actor(Vector3(x, 0.05, 5))
	w.walk_speed = 3.0
	await _steps(w, 20)
	w.move_input = Vector2(0, -1)
	await _steps(w, 60)
	check(absf(w.global_position.z - 2.0) < 0.15, "wzdłuż ściany bez hamowania (%s)" % w.global_position)
	w.move_input = Vector2(1, -1)
	await _steps(w, 60)
	check(absf(w.global_position.z - (2.0 - 3.0 * 0.707)) < 0.2 and w.global_position.x < x + 0.02, "ukośnie – poślizg (%s)" % w.global_position)
	# start 20 j. wewnątrz podłoża: wypchnięty (unstuck)
	var s := _actor(Vector3(x - 5.0, -0.2, 8))
	s.position_adjusted = true
	s.walk_speed = 3.0
	s.move_input = Vector2(0, -1)
	await _steps(s, 30)
	check(s.global_position.y > -0.05, "wypchnięty z podłoża (%s)" % s.global_position)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 60)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)
	var below := _actor(Vector3(0, 0.05, 0))
	var rider := _actor(Vector3(0, 2.4, 0))
	rider.jump_velocity = 5.0
	for i in 60:
		await physics_frame
		below.step(1.0 / 60.0)
		rider.step(1.0 / 60.0)
	check(below.on_ground(), "dolny aktor stoi na świecie")
	check(rider.on_floor() and not rider.on_ground() and absf(rider.global_position.y - 1.8) < 0.1,
			"górny stoi na głowie, ale nie na podłożu (y %.2f)" % rider.global_position.y)
	rider.want_jump = true
	rider.step(1.0 / 60.0)
	check(rider.velocity.y <= 0.0, "skok z głowy aktora niemożliwy")
	below.move_input = Vector2(0, -1)
	below.walk_speed = 1.0
	for i in 60:
		await physics_frame
		below.step(1.0 / 60.0)
		rider.step(1.0 / 60.0)
	check(below.global_position.z < -0.8, "dolny aktor odszedł (z %.2f)" % below.global_position.z)
	# zsuwając się z krawędzi głowy, aktor jest odsuwany o margines zderzenia na krok (MovementSolver) – kilka cm
	check(Vector2(rider.global_position.x, rider.global_position.z).length() < 0.1, "górny nie pojechał z nim (%s)" % rider.global_position)
	for i in 60:
		await physics_frame
		rider.step(1.0 / 60.0)
	check(absf(rider.global_position.y) < 0.05 and rider.on_ground(), "… i spadł na podłoże (y %.2f)" % rider.global_position.y)
	await _movement()
	print("RESULT ", JSON.stringify({"test": "actor_stack", "checks": n, "failures": fails}))
	quit(0 if fails.is_empty() else 1)
