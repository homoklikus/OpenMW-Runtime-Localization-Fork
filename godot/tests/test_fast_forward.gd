extends SceneTree
## Actors::fastForwardAi (odpoczynek, czekanie, podróż, world.advanceTime): wędrowiec przeniesiony do losowego
## dozwolonego punktu siatki ścieżek (+60 nad punktem, potem adjustPosition), podróżny – od razu do celu, czas
## trwania wędrówki −1 godzina; Actors::rest – kondycja NPC przy czekaniu.
## godot --path godot -s res://tests/test_fast_forward.gd -- --data=… --project=… --pos=2300,2400,900 --scripts=0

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

func _node(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(40)
	var ai = main.ai
	var walker := _node(main, "synth_walker")
	check(walker != null, "wędrowiec synth_walker")
	if walker != null:
		await _frames(30)
		var p0: Vector3 = ai.mw_pos(walker)
		var pk: Dictionary = ai.ai_state(walker).packages[0]
		var rem0 := float(pk.get("remaining", float(pk.get("duration", 0))))
		var moved := false
		var allowed_hit := false
		for i in 6:                                  # losowy punkt może wypaść tam, gdzie stoi
			ai.fast_forward_ai()
			var p1: Vector3 = ai.mw_pos(walker)
			if p1.distance_to(p0) > 1.0:
				moved = true
				var g = ai.graph(ai.cell_key_at(p1))
				for q in g.points:
					if Vector2((q as Vector3).x - p1.x, (q as Vector3).y - p1.y).length() < 20.0 and absf(p1.z - (q as Vector3).z - 60.0) < 1.0:
						allowed_hit = true
				# punkt zajęty przez innego aktora (60 j.): 5, 15 albo 30% drogi do sąsiedniego węzła
				for qi in g.points.size():
					var q0: Vector3 = g.points[qi]
					if not ai._any_actor_in_range(q0, 60.0, walker):
						continue
					for e in g.edges[qi]:
						for k in [0.05, 0.15, 0.3]:
							if (q0.lerp(g.points[int(e[0])], k) + Vector3(0, 0, 60)).distance_to(p1) < 1.0:
								allowed_hit = true
				break
		check(moved, "wędrowiec przeniesiony (%s)" % [ai.mw_pos(walker)])
		check(allowed_hit, "do punktu siatki ścieżek, 60 jednostek nad nim (przed adjustPosition)")
		check(float(ai.ai_state(walker).packages[0].remaining) < rem0, "czas trwania wędrówki −1 godzina")
		check(not bool(walker.position_adjusted), "adjustPosition po przeniesieniu")
		await _frames(30)
		check(bool(walker.position_adjusted), "postawiony na podłożu")
		# podróż: od razu do celu
		var dest: Vector3 = ai.mw_pos(walker) + Vector3(300, 200, 0)
		ai.stack(walker, {"type": "travel", "pos": [dest.x, dest.y, dest.z]}, true)
		ai.fast_forward_ai()
		var pt: Vector3 = ai.mw_pos(walker)
		check(Vector2(pt.x - dest.x, pt.y - dest.y).length() < 1.0, "podróżny w celu (%s → %s)" % [pt, dest])
	# Actors::rest: kondycja NPC przy czekaniu (bez snu), nie przy śnie
	var guard := _node(main, "synth_guard")
	if guard != null:
		var f: Dictionary = main.combat.fighter_of(guard)
		var sid := String(guard.get_meta("mw_sid"))
		main.state.actors[sid] = main.state.actors.get(sid, {})
		main.state.actors[sid]["fatigue"] = 1.0
		main.rest_actors(1.0, true)
		check(is_equal_approx(float(main.state.actors[sid].fatigue), 1.0), "sen – kondycja NPC bez zmian")
		main.rest_actors(1.0, false)
		check(float(main.state.actors[sid].fatigue) > 1.0, "czekanie – kondycja NPC odnawia się (%s)" % main.state.actors[sid].fatigue)
	print("RESULT ", JSON.stringify({"test": "fast_forward", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
