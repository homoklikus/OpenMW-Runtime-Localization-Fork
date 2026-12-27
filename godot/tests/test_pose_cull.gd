extends SceneTree
## Etap 12: aktorzy poza kadrem bez liczenia póz (MWActorAI::offscreen_animation, OpenMW: Skeleton::SemiActive) – czas animacji
## płynie jak zwykle (pętla, koniec grupy, kolejka), poza szkieletu stoi; w kadrze i po wyłączeniu AI zwykłe odtwarzanie.
## godot --headless --path godot -s res://tests/test_pose_cull.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0
var fails := []
var checks := 0
var main

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		fails.append(name)
		print("FAIL: ", name)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## Aktor `m` metrów przed kamerą (ujemne – za nią).
func _place(n: Node3D, m: float) -> void:
	var cam := root.get_viewport().get_camera_3d()
	var f := -cam.global_basis.z
	f.y = 0.0
	n.global_position = Vector3(cam.global_position.x, main.player.global_position.y, cam.global_position.z) + f.normalized() * m

func _pose(sk: Skeleton3D) -> Array:
	return range(sk.get_bone_count()).map(func(i): return sk.get_bone_pose(i))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(12)
	main.settings["shadows"] = "off"
	main.envr.sun.shadow_enabled = false
	var n: CharacterBody3D = null
	for a in main.ai.actor_nodes():
		var p: AnimationPlayer = main.ai._player_of(a)
		if String(a.get_meta("mw_actor", "")) == "npc" and p != null and p.has_animation("idle") and p.get_animation("idle").length > 0.3:
			n = a
			break
	check(n != null, "NPC z animacją bezczynności")
	if n == null:
		_finish()
		return
	main.ai.ai_state(n).packages = []
	n.collide = false
	n.set_physics_process(false)
	var ap: AnimationPlayer = main.ai._player_of(n)
	var sk: Skeleton3D = n.get_node("Model").find_children("*", "Skeleton3D", true, false)[0]
	_place(n, 5.0)
	await _frames(4)
	check(not n.offscreen and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "w kadrze: zwykłe odtwarzanie")
	_place(n, -8.0)
	await _frames(4)
	check(n.offscreen and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "za kamerą: poza wstrzymana")
	check(n.process_mode != Node.PROCESS_MODE_DISABLED, "aktor dalej przetwarzany")
	# czas płynie jak zwykle, poza stoi
	var len := ap.current_animation_length
	var pos := ap.current_animation_position
	var before := _pose(sk)
	var want := pos
	var bad := 0
	var wraps := 0
	var dt := n.get_process_delta_time()      # sygnał process_frame jest przed węzłami: pozycja ma czas do poprzedniej klatki
	for i in 200:
		await process_frame
		want += dt * ap.get_playing_speed()
		dt = n.get_process_delta_time()
		if want >= len:
			want = fmod(want, len)
			wraps += 1
		if absf(ap.current_animation_position - want) > 0.002 and absf(absf(ap.current_animation_position - want) - len) > 0.002:
			bad += 1
			want = ap.current_animation_position
		if wraps >= 2 and i > 40:
			break
	check(bad == 0 and wraps >= 1, "czas animacji jak przy zwykłym odtwarzaniu, z pętlą (błędy %d, pętle %d, długość %.2f)" % [bad, wraps, len])
	check(_pose(sk) == before, "poza szkieletu bez zmian")
	# grupa bez pętli: koniec i kolejka działają
	var once := ap.get_animation("idle").duplicate() as Animation
	once.loop_mode = Animation.LOOP_NONE
	ap.get_animation_library(ap.get_animation_library_list()[0]).add_animation("t_once", once)
	var ended := []
	var h := func(a): ended.append(String(a))
	ap.animation_finished.connect(h)
	ap.set_meta("mw_test", true)
	n.set_meta("mw_hit_anim", "t_once")            # jak powalenie: animate() nie zmienia grupy
	ap.play("t_once")
	ap.seek(once.length - 0.05)
	for i in 60:
		await process_frame
		if not ended.is_empty() or not ap.is_playing():
			break
	check(ended.has("t_once"), "koniec grupy bez pętli zgłoszony poza kadrem (%s)" % [ended])
	n.remove_meta("mw_hit_anim")
	ap.animation_finished.disconnect(h)
	await _frames(3)
	# powrót w kadr: poza od razu z bieżącego czasu
	before = _pose(sk)
	_place(n, 5.0)
	await _frames(12)
	check(not n.offscreen and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "znowu w kadrze: zwykłe odtwarzanie")
	check(_pose(sk) != before or ap.get_animation(ap.current_animation).get_track_count() == 0, "poza znowu liczona")
	# AI wyłączone (tai): nic nie zostaje wstrzymane
	_place(n, -8.0)
	await _frames(3)
	main.ai.enabled = false
	await _frames(3)
	check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE and not n.offscreen, "AI wyłączone: zwykłe odtwarzanie")
	main.ai.enabled = true
	# cienie: aktor w zasięgu cieni liczony także poza kadrem
	main.envr.sun.shadow_enabled = true
	main.envr.sun.directional_shadow_max_distance = 50.0
	await _frames(3)
	check(not n.offscreen, "w zasięgu cieni – poza liczona")
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "pose_cull", "checks": checks, "failures": fails}))
	quit(0 if fails.is_empty() else 1)
