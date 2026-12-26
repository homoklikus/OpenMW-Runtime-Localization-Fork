extends SceneTree
## Etap 10 (sekcja 4, porównanie AI z OpenMW): [Game] actors processing range jak Actors::update – AI tylko w zasięgu
## (poza nim wyłącznie AiTravel – alwaysActive), aktor poza zasięgiem niewidoczny i nieaktywny (bez fizyki
## i animacji), zanikanie od 90 % zasięgu (updateVisibility) oraz przezroczystość Niewidzialności i Kameleona
## (CharacterController::setVisibility).
## godot --headless --path godot -s res://tests/test_processing_range.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,300 --scripts=0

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

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var ai = main.ai
	var npc := _ref(main, "synth_villager")
	check(npc != null and npc is CharacterBody3D, "NPC w komórce")
	if npc == null:
		_finish()
		return
	var dist: float = ai.mw_pos(npc).distance_to(ai.mw_pos(main.player))
	check(dist > 50.0, "NPC w pewnej odległości od gracza (%d j.)" % dist)
	await _frames(5)
	check(npc.process_mode != Node.PROCESS_MODE_DISABLED and npc.get_node("Model").visible, "w zasięgu (7168 j.): aktywny i widoczny")
	# --- poza zasięgiem
	main.settings["actors_processing_range"] = dist * 0.5
	var st: Dictionary = ai.ai_state(npc)
	st.packages = [{"type": "wander", "distance": 500.0, "duration": 0.0, "remaining": 0.0, "idle": [], "repeat": true}]
	await _frames(3)
	check(npc.process_mode == Node.PROCESS_MODE_DISABLED and not npc.get_node("Model").visible, "poza zasięgiem: nieaktywny (poza fizyką) i niewidoczny")
	var p0: Vector3 = npc.global_position
	await _frames(30)
	check(npc.global_position.distance_to(p0) < 0.001 and (npc.move_input as Vector2) == Vector2.ZERO, "poza zasięgiem: wędrówka stoi")
	# AiTravel – alwaysActive: idzie, ale nadal niewidoczny
	var dest: Vector3 = ai.mw_pos(npc) + Vector3(300, 0, 0)
	st.packages = [{"type": "travel", "pos": [dest.x, dest.y, dest.z], "repeat": false}]
	await _frames(3)
	check(npc.process_mode != Node.PROCESS_MODE_DISABLED and not npc.get_node("Model").visible, "AiTravel poza zasięgiem: aktywny, niewidoczny")
	var p1: Vector3 = npc.global_position
	await _frames(40)
	check(npc.global_position.distance_to(p1) > 0.05, "AiTravel poza zasięgiem: aktor idzie (%s m)" % npc.global_position.distance_to(p1))
	# --- zanikanie przy 95 % zasięgu
	st.packages = []
	main.player.fly = true                     # gracz bez grawitacji – stała odległość
	main.player.velocity = Vector3.ZERO
	await _frames(10)                          # aktor po AiTravel zdąży stanąć
	dist = ai.mw_pos(npc).distance_to(ai.mw_pos(main.player))
	main.settings["actors_processing_range"] = dist / 0.95
	await _frames(3)
	var model: Node = npc.get_node("Model")
	var alpha := float(model.get_meta("mw_alpha", 1.0))
	var pr: float = main.settings["actors_processing_range"]
	var d_now: float = ai.mw_pos(npc).distance_to(ai.mw_pos(main.player))
	var expect := clampf(1.0 - (d_now - 0.9 * pr) / (0.1 * pr), 0.0, 1.0)
	check(model.visible and alpha > 0.05 and alpha < 0.95 and absf(alpha - expect) < 0.05,
		"updateVisibility: ok. 95 %% zasięgu – częściowa widoczność (%s, oczekiwane %s)" % [alpha, expect])
	var gi: Array = model.find_children("*", "GeometryInstance3D", true, false)
	check(not gi.is_empty() and absf((gi[0] as GeometryInstance3D).transparency - (1.0 - alpha)) < 0.001, "przezroczystość siatek modelu")
	main.settings["actors_processing_range"] = 7168.0
	await _frames(3)
	check(is_equal_approx(float(model.get_meta("mw_alpha", 1.0)), 1.0) and is_equal_approx((gi[0] as GeometryInstance3D).transparency, 0.0), "blisko – pełna widoczność")
	# --- Niewidzialność (stałe zaklęcie)
	var av = main.builder.actors
	av.record("spell", "")
	av._records["spell"]["t_invis_ability"] = {"id": "t_invis_ability", "spell_type": 1, "effects": [{"effect": 39, "min": 1, "max": 1}]}
	main.magic.add_spell(main.combat.fighter_of(npc), "t_invis_ability")
	if main.magic.has_method("sync_dynamic"):
		main.magic.sync_dynamic(main.combat.fighter_of(npc))
	await _frames(3)
	check(absf(ai.actor_alpha(main.combat.fighter_of(npc), false) - 0.05) < 0.001 and absf(float(model.get_meta("mw_alpha", 1.0)) - 0.05) < 0.001,
		"Niewidzialność: NPC 0,05 (%s)" % model.get_meta("mw_alpha", 1.0))
	# 0.52: Niewidzialność/Kameleon nie przygaszają efektów zaklęć na aktorze (tylko zanik z odległości)
	var fxn := Node3D.new()
	fxn.add_to_group("mw_vfx")
	var fxm := MeshInstance3D.new()
	fxn.add_child(fxm)
	model.add_child(fxn)
	ai.apply_alpha(model, 0.25, 0.8)
	check(absf(fxm.transparency - 0.2) < 0.001 and absf((gi[0] as GeometryInstance3D).transparency - 0.8) < 0.001, "efekt zaklęcia: tylko zanik (%s)" % fxm.transparency)
	fxn.free()
	# ori (0.52): części NPC z modelami
	var ori: String = main.console.beta_comment(npc, [])
	check(ori.contains(" part: meshes/") and ori.contains(".nif"), "ori: części NPC (%s)" % ori.replace("\n", " | ").substr(0, 300))
	check(absf(ai.actor_alpha({"kind": "npc", "sid": "x_none", "rec": {}}, true) - 1.0) < 0.001, "bez efektów – 1")
	_finish()

func _finish() -> void:
	print("test_processing_range: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "processing_range"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
