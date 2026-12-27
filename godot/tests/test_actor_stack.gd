extends SceneTree
## Aktor na głowie innego aktora (MovementSolver): nie jedzie na nim, nie jest „na podłożu” (bez skoku), a gdy tamten
## odejdzie – spada na świat. Bez danych gry.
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

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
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
	check(rider.is_on_floor() and not rider.on_ground() and absf(rider.global_position.y - 1.8) < 0.1,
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
	check(Vector2(rider.global_position.x, rider.global_position.z).length() < 0.05, "górny nie pojechał z nim (%s)" % rider.global_position)
	for i in 60:
		await physics_frame
		rider.step(1.0 / 60.0)
	check(absf(rider.global_position.y) < 0.05 and rider.on_ground(), "… i spadł na podłoże (y %.2f)" % rider.global_position.y)
	print("RESULT ", JSON.stringify({"test": "actor_stack", "checks": n, "failures": fails}))
	quit(0 if fails.is_empty() else 1)
