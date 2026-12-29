extends SceneTree
## Aktor na głowie innego aktora (MovementSolver): nie jedzie na nim, nie jest „na podłożu” (bez skoku), a gdy tamten
## odejdzie – spada na świat. Skok zachowuje rozpęd, skradający się nie skacze, próg do 34 j. bez zatrzymania, ściana
## zatrzymuje, dotyk w bok nie. Bez danych gry.
const Actor := preload("res://scripts/mw/mw_actor.gd")

class RayMain extends RefCounted:
	var player: Node3D

class RayHost extends RefCounted:
	var main := RayMain.new()
	func _init(p: Node3D) -> void:
		main.player = p
	func _rebuild_nodes() -> void:
		pass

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

func _box(size: Vector3, at: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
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

## Stawianie aktora (MovementSolver::traceDown): gdy promień ze środka trafia świat ponad 35 j. niżej niż pudełko, aktor
## staje tam, gdzie promień; skrzydło drzwi promienia nie zatrzymuje, zwykły obiekt – tak.
func _placement() -> void:
	_box(Vector3(2, 0.1, 2), Vector3(-20, 1.0, 0))
	_box(Vector3(2, 0.1, 2), Vector3(-25, 1.0, 0), 1 | MWCoords.LAYER_DOOR)
	_box(Vector3(0.2, 0.1, 2), Vector3(-29.75, 1.0, 0))
	await physics_frame
	for c in [[-20.0, 1.05, "na obiekcie"], [-25.0, 0.0, "pod drzwiami"], [-30.0, 0.0, "obok krawędzi – punkt promienia"]]:
		var a := _actor(Vector3(c[0], 1.1, 0))
		await physics_frame
		a.adjust_position()
		check(absf(a.global_position.y - float(c[1])) < 0.03, "ustawiony %s (y %.2f)" % [c[2], a.global_position.y])
	# głowa pół metra w szerokiej belce pod sufitem (cel drzwi na przechylonym wraku): belka nie trzyma, aktor staje na podłodze
	_box(Vector3(30, 0.8, 0.3), Vector3(-20, 3.6, 15))
	var h := _actor(Vector3(-20, 1.5, 15))
	await physics_frame
	h.adjust_position()
	check(absf(h.global_position.y) < 0.03, "ustawiony spod belki (y %.2f)" % h.global_position.y)

	# 14 j. w płaskiej podłodze bez ruchu: podnosi się po jednostce na krok; w pochyłości 40° stoi, wypycha dopiero ruch
	var e := _actor(Vector3(-20, -0.2, -20))
	e.position_adjusted = true
	await _steps(e, 30)
	check(absf(e.global_position.y) < 0.03 and e.on_ground(), "wydobywa się z płaskiej podłogi (y %.2f)" % e.global_position.y)
	var ramp := StaticBody3D.new()
	var rc := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = Vector3(6, 1, 6)
	rc.shape = rs
	ramp.add_child(rc)
	ramp.position = Vector3(-40, 2.0, -20)
	ramp.rotation.x = deg_to_rad(40)
	root.add_child(ramp)
	var f := _actor(Vector3(-40, 2.0 + 0.5 / cos(deg_to_rad(40)) + 0.02, -20))
	f.position_adjusted = true
	var fy: float = f.global_position.y
	await _steps(f, 20)
	check(absf(f.global_position.y - fy) < 0.01, "stojący w pochyłości zostaje (%.3f)" % (f.global_position.y - fy))
	f.walk_speed = 2.0
	f.move_input = Vector2(0, -1)
	await _steps(f, 5)
	check(f.global_position.y - fy > 0.1, "ruch wypycha z pochyłości (%.3f)" % (f.global_position.y - fy))
	# ściana z pojedynczych trójkątów (kolizja modelu) zatrzymuje z obu stron, jak w Bullet
	for side in [1.0, -1.0]:
		var pm := PlaneMesh.new()
		pm.size = Vector2(4, 4)
		pm.orientation = PlaneMesh.FACE_Z
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = Vector3(-20, 1.0, -20)
		root.add_child(mi)
		preload("res://scripts/mw/mw_model_cache.gd")._add_static_collision(mi)
		var w := _actor(Vector3(-20, 0.05, -20 + side * 1.5))
		w.walk_speed = 3.0
		w.move_input = Vector2(0, -side)
		await _steps(w, 60)
		check((w.global_position.z + 20.0) * side > 0.25, "ściana zatrzymuje od strony %s (%.2f)" % [side, w.global_position.z + 20.0])
		# nearby.castRay (Lua) także widzi ścianę z obu stron
		var ext = load("res://scripts/mw/mw_lua_host_ext.gd").new(RayHost.new(w))
		var ends := [MWCoords.godot_to_mw(Vector3(-20, 1, -20 + side)), MWCoords.godot_to_mw(Vector3(-20, 1, -20 - side))].map(
				func(v: Vector3): return [v.x, v.y, v.z])
		check(ext.cast_ray(ends[0], ends[1], [], 1, 0.0) != null, "castRay trafia ścianę od strony %s" % side)
		mi.free()
		w.free()
	# dwa przenikające się ciała (gracz postawiony na stworzeniu): nie wciskają się w podłogę, a ruch ku sobie zatrzymuje
	var o1 := _actor(Vector3(-10, 0.05, -20))
	var o2 := _actor(Vector3(-9.6, 0.05, -20))
	await _steps(o1, 1)
	for i in 60:
		await physics_frame
		o1.walk_speed = 1.0
		o1.move_input = Vector2(1, 0)
		o1.step(1.0 / 60.0)
		o2.step(1.0 / 60.0)
	check(absf(o1.global_position.y) < 0.03 and absf(o2.global_position.y) < 0.03 and o1.on_ground() and o2.on_ground(),
			"przenikający się stoją na podłodze (%.3f, %.3f)" % [o1.global_position.y, o2.global_position.y])
	# (solver odsuwa jeszcze o margines wzdłuż normalnej, jak movementsolver.cpp – więc może się cofać, nigdy zbliżać)
	check(o1.global_position.x < -9.99, "ruch ku przenikającemu zatrzymany (%.3f)" % o1.global_position.x)
	o1.move_input = Vector2(-1, 0)
	for i in 40:
		await physics_frame
		o1.step(1.0 / 60.0)
	check(o1.global_position.x < -10.4, "odejść może (%.3f)" % o1.global_position.x)
	# stworzenie nieruchome (Class::isMobile) – postawione na podłożu i poza symulacją
	var q := _actor(Vector3(-20, 0.1, -15))
	q.set_meta("mw_actor", "creature")
	q.immobile = true
	q.walk_speed = 2.0
	q.move_input = Vector2(0, -1)
	await _steps(q, 60)
	check(absf(q.global_position.y) < 0.03 and absf(q.global_position.z + 15.0) < 0.001, "nieruchome stworzenie stoi (%s)" % q.global_position)

## Ostry róg prostopadłościanu (Jolt domyślnie zaokrągla o margines): ściana pod 45° zatrzymuje róg, nie jego zaokrąglenie.
func _corner() -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(8, 4, 1)
	c.shape = sh
	b.add_child(c)
	b.position = Vector3(-45, 1, 0)
	b.rotation.y = PI / 4
	root.add_child(b)
	var a := _actor(Vector3(-45, 0.05, 6))
	await physics_frame
	a.walk_speed = 3.0
	await _steps(a, 10)
	a.move_input = Vector2(0, -1)
	var least := INF
	for i in 120:
		await _steps(a, 1)
		var q: Vector3 = a.global_position - b.position
		least = minf(least, (q.x + q.z - 0.6) * sqrt(0.5) - 0.5)
	check(least < 0.03 and least > -0.004, "róg przy ścianie pod 45° (%.4f)" % least)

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
	await _placement()
	await _corner()
	print("RESULT ", JSON.stringify({"test": "actor_stack", "checks": n, "failures": fails}))
	quit(0 if fails.is_empty() else 1)
