extends SceneTree
## Etap 10: powalenie i nokaut jak CharacterController::refreshHitRecoilAnims – grupa knockdown (swimknockdown
## w wodzie) do końca animacji zamiast stałych 2 s, knockout zapętla odcinek „loop start” → „loop stop”, dopóki
## kondycja < 0, potem gra do końca; AI nie nadpisuje animacji; OnKnockout przez jedną klatkę; bez grupy – 2 s.
## godot --headless --path godot -s res://tests/test_knockdown.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _add_group(ap: AnimationPlayer, name: String, length: float, loop := Vector2.ZERO) -> void:
	var lib: AnimationLibrary = ap.get_animation_library(ap.get_animation_library_list()[0])
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_NONE
	var keys := [[0.0, "start"]]
	if loop != Vector2.ZERO:
		keys += [[loop.x, "loop start"], [loop.y, "loop stop"]]
	keys.append([length, "stop"])
	a.set_meta("mw_text_keys", keys)
	if lib.has_animation(name):
		lib.remove_animation(name)
	lib.add_animation(name, a)

func _wait(cond: Callable, ms: int) -> int:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms and not cond.call():
		await process_frame
	return Time.get_ticks_msec() - t0

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var actors := []
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if n.has_meta("mw_actor") and n.get_node_or_null("Model/MWAnimations") != null:
				actors.append(n)
	check(actors.size() >= 2, "aktorzy z animacjami (%d)" % actors.size())
	var n: CharacterBody3D = actors[0]
	var ap := n.get_node("Model/MWAnimations") as AnimationPlayer
	_add_group(ap, "knockdown", 0.6)
	_add_group(ap, "knockout", 1.0, Vector2(0.3, 0.6))
	var f: Dictionary = main.combat.fighter_of(n)
	var a: Dictionary = main.combat._actor_state(f)
	# powalenie od ciosu
	a["knocked_down"] = true
	await _frames(2)
	var la = main.AnimLayers.of(ap)
	check(la.get_active_group(0) == "knockdown" and la.get_active_group(3) == "knockdown", "powalenie: grupa knockdown we wszystkich grupach kości (%s)" % la.get_active_group(0))
	check(n.has_meta("mw_hit_anim"), "AI nie nadpisuje animacji powalenia")
	check(bool(a.get("knocked_one", false)) or bool(a.get("knocked_over", false)), "OnKnockout – stan pierwszej klatki")
	await _frames(5)
	check(la.is_playing("knockdown"), "po kilku klatkach nadal knockdown")
	var ms := await _wait(func(): return not bool(a.get("knocked_down", false)), 30000)
	check(not bool(a.get("knocked_down", false)) and not n.has_meta("mw_hit_anim"), "wstanie po końcu animacji (%d ms)" % ms)
	check(not a.has("knocked_one") and not a.has("knocked_over") and not a.has("knock_anim"), "wstanie kasuje stan powalenia")
	# nokaut: kondycja < 0 – pętla, potem wstawanie
	a["fatigue"] = -100000.0
	await _frames(3)
	check(bool(a.get("knocked_down", false)) and la.get_active_group(0) == "knockout", "nokaut: grupa knockout (%s)" % la.get_active_group(0))
	var t0 := Time.get_ticks_msec()
	var max_pos := 0.0
	while Time.get_ticks_msec() - t0 < 4000:
		await process_frame
		max_pos = maxf(max_pos, float(la.get_info("knockout").get("time", 0.0)))
	check(bool(a.get("knocked_down", false)) and la.is_playing("knockout") and max_pos <= 0.61,
		"nokaut trwa: odcinek loop start → loop stop (pozycja ≤ %.2f)" % max_pos)
	a["fatigue"] = 50.0
	ms = await _wait(func(): return not bool(a.get("knocked_down", false)), 30000)
	check(not bool(a.get("knocked_down", false)), "po odzyskaniu kondycji wstaje po końcu animacji (%d ms)" % ms)
	# bez grupy knockdown – stałe KNOCKDOWN_TIME
	var o: CharacterBody3D = actors[1]
	var apo := o.get_node("Model/MWAnimations") as AnimationPlayer
	var lib: AnimationLibrary = apo.get_animation_library(apo.get_animation_library_list()[0])
	for g in ["knockdown", "knockout", "swimknockdown"]:
		if lib.has_animation(g):
			lib.remove_animation(g)
	var ao: Dictionary = main.combat._actor_state(main.combat.fighter_of(o))
	ao["knocked_down"] = true
	await _frames(3)
	check(not o.has_meta("mw_hit_anim") and bool(ao.get("knocked_down", false)), "bez grupy: powalenie bez animacji")
	await _wait(func(): return not bool(ao.get("knocked_down", false)), 60000)
	check(not bool(ao.get("knocked_down", false)) and float(ao.get("knocked_down_t", 0.0)) == 0.0, "bez grupy: wstanie po KNOCKDOWN_TIME")
	print("RESULT ", JSON.stringify({"test": "knockdown", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
