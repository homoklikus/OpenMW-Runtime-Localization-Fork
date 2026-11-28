extends SceneTree
## Etap 10 (zgłoszenie: martwa ryba stoi pionowo i wystaje z wody): ciało aktora jak CharacterController::
## playRandomDeath – animacja deathN ze szkieletu zamiast obrotu o 90° (dla ryby obrót stawiał ją pionowo),
## swimdeath w wodzie, grupa zapisana w stanie (mDeathAnimation), po wczytaniu od razu końcowa poza; bez grup
## śmierci – dawne położenie.
## godot --headless --path godot -s res://tests/test_death_anim.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

var failures: Array[String] = []
var checks := 0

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

func _add_group(ap: AnimationPlayer, name: String, length: float) -> void:
	var lib: AnimationLibrary = ap.get_animation_library(ap.get_animation_library_list()[0])
	var a := Animation.new()
	a.length = length
	lib.add_animation(name, a)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var actors := []
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if n.has_meta("mw_actor") and n.get_node_or_null("Model/MWAnimations") != null:
				actors.append(n)
	check(actors.size() >= 3, "aktorzy z animacjami (%d)" % actors.size())
	var n: CharacterBody3D = actors[0]
	var ap := n.get_node("Model/MWAnimations") as AnimationPlayer
	_add_group(ap, "death1", 1.5)
	_add_group(ap, "death2", 1.5)
	var basis0 := n.global_transform.basis
	var f: Dictionary = main.combat.fighter_of(n)
	main.combat._actor_state(f)["health"] = 0.0
	main.on_actor_died(f, {})
	await _frames(2)
	var g := String(ap.current_animation)
	check(g == "death1" or g == "death2", "śmierć: losowa grupa deathN (%s)" % g)
	check(n.global_transform.basis.is_equal_approx(basis0), "śmierć z animacją: bez obrotu ciała o 90°")
	var a: Dictionary = main.state.actors.get(String(n.get_meta("mw_sid")), {})
	check(String(a.get("death_anim", "")) == g, "grupa śmierci w stanie aktora (%s)" % a.get("death_anim", ""))
	check((n.get_node("Capsule") as CollisionShape3D).disabled, "ciało bez kolizji kapsuły")
	# po wczytaniu: ta sama grupa, od razu koniec
	n.remove_meta("mw_dead")
	ap.play("idle")
	main.apply_dead_pose(n)
	check(String(ap.current_animation) == g or ap.assigned_animation == g, "po wczytaniu ta sama grupa (%s)" % ap.assigned_animation)
	check(absf(ap.current_animation_position - 1.5) < 0.01 or not ap.is_playing(), "po wczytaniu końcowa poza (%.2f)" % ap.current_animation_position)
	# pływający: swimdeath
	var s: CharacterBody3D = actors[1]
	var ap2 := s.get_node("Model/MWAnimations") as AnimationPlayer
	_add_group(ap2, "death1", 1.0)
	_add_group(ap2, "swimdeath", 1.0)
	s.swimming = true
	s.set_physics_process(false)
	var f2: Dictionary = main.combat.fighter_of(s)
	main.on_actor_died(f2, {})
	await _frames(2)
	check(String(ap2.current_animation) == "swimdeath", "śmierć w wodzie: swimdeath (%s)" % ap2.current_animation)
	# bez grup śmierci: obrót jak dotąd
	var o: CharacterBody3D = actors[2]
	var b0 := o.global_transform.basis
	main.on_actor_died(main.combat.fighter_of(o), {})
	await _frames(2)
	check(not o.global_transform.basis.is_equal_approx(b0), "bez grup śmierci: ciało położone obrotem")
	print("RESULT ", JSON.stringify({"test": "death_anim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
