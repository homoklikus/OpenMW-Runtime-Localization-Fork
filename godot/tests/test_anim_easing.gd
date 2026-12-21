extends SceneTree
## Etap 11B: przejścia animacji podstawy (ruch/bezczynność – AnimationPlayer) wg reguły animation-config.yaml
## z krzywą reguły jak AnimBlendController OpenMW 0.51 (a nie liniowe przenikanie Godota): obrót kości w połowie
## przejścia = slerp(poza startowa, poza docelowa, easing(t/czas)); nieznana krzywa – bez przejścia (OpenMW:
## ostrzeżenie, czas 0).
## godot --headless --path godot -s res://tests/test_anim_easing.gd

var failures: Array[String] = []
var checks := 0
const AL := preload("res://scripts/mw/mw_anim_layers.gd")
const AV := preload("res://scripts/mw/mw_actor_visual.gd")
const R := preload("res://scripts/mw/mw_anim_blend_rules.gd")

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	# --no-focus=1 (przebiegi z oknem na komputerze użytkownika): okno nie przejmuje klawiatury, myszy ani fokusu
	if "--no-focus=1" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run.call_deferred()

func _anim(angle: float) -> Animation:
	var a := Animation.new()
	a.length = 2.0
	a.loop_mode = Animation.LOOP_LINEAR
	var t := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(t, NodePath("Skeleton:Bip01 Spine1"))
	a.rotation_track_insert_key(t, 0.0, Quaternion(Vector3.UP, angle))
	a.rotation_track_insert_key(t, 2.0, Quaternion(Vector3.UP, angle))
	return a

func _rig(rules_yaml: String) -> Array:
	var root := Node3D.new()
	root.name = "Actor"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	sk.add_bone("Bip01")
	sk.add_bone("Bip01 Spine1")
	sk.set_bone_parent(1, 0)
	root.add_child(sk)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	get_root().add_child(root)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _anim(0.0))
	lib.add_animation("walkforward", _anim(PI / 2.0))
	ap.add_animation_library("", lib)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var r = R.new()
	r.files[R.GLOBAL_PATH] = rules_yaml
	AV.blend_rules = r
	return [root, sk, ap]

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _spine_angle(sk: Skeleton3D) -> float:
	var q := sk.get_bone_pose_rotation(1)
	return q.get_euler().y

func _run() -> void:
	AV.smooth_transitions = true
	AL.smooth_transitions = true
	var rig := _rig("blending_rules:\n  - from: \"*\"\n    to: \"*\"\n    easing: \"cubicIn\"\n    duration: 1.0\n")
	var sk: Skeleton3D = rig[1]
	var ap: AnimationPlayer = rig[2]
	AL.of(ap)
	AV.play_movement(ap, "idle", 0.0)
	await _frames(10)
	check(absf(_spine_angle(sk)) < 0.01, "poza startowa (idle, %.3f)" % _spine_angle(sk))
	# poza po modyfikatorach (Skeleton3D.skeleton_updated) i czas przejścia z modyfikatora (delta szkieletu)
	var samples := []
	var la = AL.of(ap)
	var cb := func():
		var b = la._blend.blends.get(1)
		samples.append([float(b.t) if b != null else -1.0, _spine_angle(sk)])
	sk.skeleton_updated.connect(cb)
	AV.play_movement(ap, "walkforward", 0.2)
	await _frames(40)
	# w połowie przejścia (cubicIn: 0,125 przy t = 0,5) obrót wyraźnie poniżej liniowego (0,5 · π/2)
	var mid = null
	for smp in samples:
		if float(smp[0]) > 0.0:
			mid = smp
			if float(smp[0]) >= 0.3:
				break
	check(mid != null, "przejście aktywne po zmianie grupy (%d próbek)" % samples.size())
	if mid == null:
		mid = [1.0, PI / 2.0]
	var f := clampf(float(mid[0]), 0.0, 1.0)
	var expect := AL.ease("cubicIn", f) * PI / 2.0
	var linear := f * PI / 2.0
	check(absf(float(mid[1]) - expect) < absf(float(mid[1]) - linear), "krzywa reguły zamiast liniowej: t=%.2f kąt %.3f (cubicIn %.3f, liniowo %.3f)" % [f, mid[1], expect, linear])
	sk.skeleton_updated.disconnect(cb)
	await create_timer(1.2).timeout
	await _frames(3)
	check(absf(_spine_angle(sk) - PI / 2.0) < 0.02, "koniec przejścia – poza docelowa (%.3f)" % _spine_angle(sk))
	rig[0].queue_free()
	# nieznana krzywa: OpenMW – ostrzeżenie i brak przejścia (natychmiast poza docelowa)
	var rig2 := _rig("blending_rules:\n  - from: \"*\"\n    to: \"*\"\n    easing: \"wobble\"\n    duration: 1.0\n")
	var sk2: Skeleton3D = rig2[1]
	var ap2: AnimationPlayer = rig2[2]
	AL.of(ap2)
	AV.play_movement(ap2, "idle", 0.0)
	await _frames(10)
	var la2 = AL.of(ap2)
	check(not la2.blend_base("wobble", 1.0), "nieznana krzywa – brak przejścia")
	print("RESULT ", JSON.stringify({"test": "anim_easing", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
