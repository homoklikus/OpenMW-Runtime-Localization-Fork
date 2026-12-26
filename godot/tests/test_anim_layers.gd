extends SceneTree
## Etap 10 (roadmapa 1.3): warstwy animacji jak MWRender::Animation – grupy kości z detectBlendMask (Spine1,
## L/R Clavicle), priorytet na grupę kości (resetActiveGroups), maska, odcinek start → stop z kluczy tekstowych,
## pętle loop start → loop stop, klucze tekstowe w kolejności, autowyłączanie, zastępowanie stanu o tym samym
## priorytecie. Szkielet i animacje syntetyczne (bez danych gry).
## godot --headless --path godot -s res://tests/test_anim_layers.gd

const L := preload("res://scripts/mw/mw_anim_layers.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

const BONES := [["Bip01", -1], ["Bip01 Pelvis", 0], ["Bip01 L Thigh", 1], ["Bip01 Spine", 1], ["Bip01 Spine1", 3],
	["Bip01 Neck", 4], ["Bip01 L Clavicle", 5], ["Bip01 L UpperArm", 6], ["Bip01 R Clavicle", 5], ["Bip01 R UpperArm", 8]]

func _anim(angle: float, length: float, keys: Array) -> Animation:
	var a := Animation.new()
	a.length = length
	for b in BONES:
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, NodePath("Skeleton:" + String(b[0])))
		a.rotation_track_insert_key(ti, 0.0, Quaternion(Vector3.RIGHT, angle))
		a.rotation_track_insert_key(ti, length, Quaternion(Vector3.RIGHT, angle))
	a.set_meta("mw_text_keys", keys)
	return a

func _angle(sk: Skeleton3D, bone: String) -> float:
	var q := sk.get_bone_pose_rotation(sk.find_bone(bone))
	return snappedf(q.get_angle(), 0.001)

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.002

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	holder.add_child(sk)
	for b in BONES:
		var i := sk.add_bone(String(b[0]))
		if int(b[1]) >= 0:
			sk.set_bone_parent(i, int(b[1]))
	var ap := AnimationPlayer.new()
	holder.add_child(ap)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	var idle := _anim(0.1, 2.0, [[0.0, "start"], [2.0, "stop"]])
	idle.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("idle", idle)
	lib.add_animation("weapon", _anim(0.5, 1.0, [[0.0, "start"], [0.2, "chop start"], [0.35, "chop min attack"],
		[0.5, "chop max attack"], [0.6, "chop min hit"], [0.7, "chop hit"], [1.0, "stop"]]))
	lib.add_animation("knockout", _anim(0.9, 1.0, [[0.0, "start"], [0.3, "loop start"], [0.6, "loop stop"], [1.0, "stop"]]))
	lib.add_animation("spell", _anim(0.7, 1.0, [[0.0, "start"], [1.0, "stop"]]))
	ap.add_animation_library("", lib)
	ap.play("idle")
	for i in 3:
		await process_frame
	var la = L.new(ap, sk)
	check(la.bone_mask["Bip01 L Thigh"] == L.LOWER and la.bone_mask["Bip01 Spine"] == L.LOWER, "detectBlendMask: nogi i Spine – dolna część")
	check(la.bone_mask["Bip01 Spine1"] == L.TORSO and la.bone_mask["Bip01 Neck"] == L.TORSO, "Spine1 i potomkowie – tułów")
	check(la.bone_mask["Bip01 L UpperArm"] == L.LEFT_ARM and la.bone_mask["Bip01 R UpperArm"] == L.RIGHT_ARM, "ręce od obojczyków")
	la.update(0.016)
	check(la.tree == null and _near(_angle(sk, "Bip01 R UpperArm"), 0.1), "bez stanów – AnimationPlayer jak dotąd")
	# broń: Priority_Weapon w tułowiu i rękach, Priority_WeaponLowerBody w dolnej części (character.cpp priorityWeapon)
	var events := []
	la.text_key_listener = func(g, k, t): events.append(k)
	var pw := [L.PRIORITY_WEAPON_LOWER_BODY, L.PRIORITY_WEAPON, L.PRIORITY_WEAPON, L.PRIORITY_WEAPON]
	check(la.play("weapon", pw, L.MASK_ALL, true, 1.0, "chop start", "chop max attack"), "play: odcinek chop start → chop max attack")
	la.update(0.0)
	await process_frame
	la.update(0.016)
	check(la.get_active_group(L.LOWER) == "" and la.get_active_group(L.TORSO) == "weapon", "dolna część – ruch (priorytet), tułów – broń")
	check(_near(_angle(sk, "Bip01 L Thigh"), 0.1) and _near(_angle(sk, "Bip01 Spine"), 0.1), "nogi z animacji ruchu (%.3f)" % _angle(sk, "Bip01 L Thigh"))
	check(_near(_angle(sk, "Bip01 Neck"), 0.5) and _near(_angle(sk, "Bip01 R UpperArm"), 0.5) and _near(_angle(sk, "Bip01 L UpperArm"), 0.5),
		"tułów i ręce z animacji broni (%.3f)" % _angle(sk, "Bip01 R UpperArm"))
	for i in 40:
		la.update(0.016)
	check(events == ["chop start", "chop min attack", "chop max attack"], "klucze tekstowe w kolejności (%s)" % str(events))
	check(not la.has_state("weapon"), "autowyłączanie po końcu odcinka")
	la.update(0.016)
	await process_frame
	await process_frame
	check((la.tree == null or not la.tree.active) and (la._solo == null or not la._solo.active) and _near(_angle(sk, "Bip01 R UpperArm"), 0.1), "po końcu – znów sam AnimationPlayer")
	# jeden stan w całym ciele: skrócona ścieżka (jedna animacja) daje tę samą pozę co drzewo czterech grup
	check(la.play("knockout", L.PRIORITY_KNOCKDOWN, L.MASK_ALL, false, 1.0, "start", "stop"), "play: całe ciało")
	la.update(0.25)
	var pose := func(): return range(sk.get_bone_count()).map(func(i): return [sk.get_bone_pose_position(i), sk.get_bone_pose_rotation(i), sk.get_bone_pose_scale(i)])
	var ps: Array = pose.call()
	check(la._solo != null and la._solo.active and not la.tree.active and _near(_angle(sk, "Bip01 Neck"), 0.9), "całe ciało: skrócona ścieżka")
	for m in 4:
		(la.tree.tree_root as AnimationNodeBlendTree).get_node("anim%d" % m).animation = &"knockout"
		la.tree.set("parameters/seek%d/seek_request" % m, la.states["knockout"].time)
	la._solo.active = false
	la.tree.active = true
	la.tree.advance(0.0)
	var pt: Array = pose.call()
	check(range(ps.size()).all(func(i): return ps[i][0].is_equal_approx(pt[i][0]) and ps[i][1].is_equal_approx(pt[i][1]) and ps[i][2].is_equal_approx(pt[i][2])), "poza jak z drzewa grup")
	la.disable("knockout")
	la.update(0.016)
	# bez autowyłączania – stan zostaje, poza ostatniej klatki odcinka
	la.play("weapon", pw, L.MASK_ALL, false, 1.0, "chop start", "chop max attack")
	for i in 40:
		la.update(0.016)
	check(la.has_state("weapon") and not la.is_playing("weapon") and _near(_angle(sk, "Bip01 R UpperArm"), 0.5), "bez autowyłączania – poza zostaje")
	check(absf(float(la.get_info("weapon").time) - 0.5) < 1e-4, "zatrzymanie na kluczu stop (%.3f)" % float(la.get_info("weapon").time))
	# ten sam priorytet – poprzedni stan zastąpiony
	la.play("spell", pw, L.MASK_ALL, false)
	check(not la.has_state("weapon") and la.has_state("spell"), "ten sam priorytet – poprzedni stan usunięty")
	la.disable("spell")
	# maska tylko prawej ręki
	la.play("spell", L.PRIORITY_WEAPON, 1 << L.RIGHT_ARM, false)
	la.update(0.016)
	check(_near(_angle(sk, "Bip01 R UpperArm"), 0.7) and _near(_angle(sk, "Bip01 L UpperArm"), 0.1) and _near(_angle(sk, "Bip01 Neck"), 0.1),
		"maska prawej ręki: tylko prawa ręka (%.3f/%.3f/%.3f)" % [_angle(sk, "Bip01 R UpperArm"), _angle(sk, "Bip01 L UpperArm"), _angle(sk, "Bip01 Neck")])
	la.disable("spell")
	# pętle: loop start → loop stop, liczba powtórzeń
	la.play("knockout", L.PRIORITY_KNOCKDOWN, L.MASK_ALL, true, 1.0, "start", "stop", 0.0, 2)
	var seen_loop := 0
	var last := 0.0
	for i in 200:
		la.update(0.02)
		if not la.has_state("knockout"):
			break
		var t := float(la.get_info("knockout").time)
		if t < last:
			seen_loop += 1
		last = t
	check(seen_loop == 2 and not la.has_state("knockout"), "dwie pętle loop start → loop stop, potem do stop (%d)" % seen_loop)
	await process_frame
	await process_frame
	check(_near(_angle(sk, "Bip01 L Thigh"), 0.1), "nokaut skończony – nogi z ruchu")
	# wyższy priorytet w dolnej części (powalenie) wygrywa z ruchem
	la.play("knockout", L.PRIORITY_KNOCKDOWN, L.MASK_ALL, false)
	la.update(0.016)
	check(_near(_angle(sk, "Bip01 L Thigh"), 0.9) and la.get_active_group(L.LOWER) == "knockout", "powalenie – cała postać")
	la.set_looping_enabled("knockout", false)
	check(int(la.get_info("knockout").loops) == 0, "setLoopingEnabled(false) – bez dalszych pętli")
	# rejestr: of() – jedna instancja na AnimationPlayer, update_all() przesuwa stany
	la.disable("knockout")
	var lb = L.of(ap)
	check(lb == L.of(ap), "of(): ta sama instancja dla AnimationPlayera")
	lb.play("spell", L.PRIORITY_WEAPON, L.MASK_ALL, false)
	L.update_all(0.25)
	check(absf(float(lb.get_info("spell").time) - 0.25) < 1e-4, "update_all(): czas stanu (%.3f)" % float(lb.get_info("spell").time))
	# getIdlePriority: podstawa w bezczynności z Priority_Default – stan z dołem WeaponLowerBody (blok „shield”)
	# porusza nogami i korzeniem stojącej postaci; w ruchu (Priority_Movement) – nie
	lb.disable("spell")
	check(L.base_priority_for("idle1h") == L.priority_all(L.PRIORITY_DEFAULT) and L.base_priority_for("walkforward") == L.priority_all(L.PRIORITY_MOVEMENT)
		and int(L.base_priority_for("idlesneak")[L.LOWER]) == L.PRIORITY_SNEAK_IDLE_LOWER_BODY and L.base_priority_for("idleswim") == L.priority_all(L.PRIORITY_SWIM_IDLE),
		"priorytet podstawy wg grupy (getIdlePriority, ruch, skok)")
	L.set_base_group(ap, "idle")
	lb.play("knockout", [L.PRIORITY_WEAPON_LOWER_BODY, L.PRIORITY_HIT, L.PRIORITY_BLOCK, L.PRIORITY_HIT], L.MASK_ALL, false)
	check(lb.get_active_group(L.LOWER) == "knockout", "bezczynność: dół z WeaponLowerBody wygrywa z podstawą")
	L.set_base_group(ap, "walkforward")
	check(lb.get_active_group(L.LOWER) == "" and lb.get_active_group(L.TORSO) == "knockout", "ruch: dół z podstawy, tułów ze stanu Hit")
	# reguły przejść OpenMW (animation-config.yaml, szukane od końca) i wygładzenia AnimBlendController
	check(L.find_blend_rule("idlespell:start", "spellcast:target start")[3] == 0.25
		and L.find_blend_rule("weapononehand:chop start", "weapononehand:chop max attack")[3] == 0.05
		and L.find_blend_rule("idle1h:start", "weapononehand:chop start")[3] == 0.1
		and L.find_blend_rule("idle:start", "idlesneak:start")[2] == "springOutWeak"
		and L.find_blend_rule(":", "idle:start")[3] == 0.0
		and L.find_blend_rule("weapononehand:chop max attack", "weapononehand:chop follow start")[3] == 0.0,
		"reguły przejść animacji jak OpenMW (*, *:shoot*, *:*start → *:*attack, follow start, „” → *)")
	check(is_equal_approx(L.ease("sineOut", 0.5), sin(PI / 4.0)) and L.ease("linear", 0.3) == 0.3
		and is_equal_approx(L.ease("springOutWeak", 1.0), 1.0 - exp(-4.0) * cos(1.5 * PI)), "wygładzenia przejść")
	# płynne przejście (smooth animation transitions): poza po modyfikatorze przejścia w chwili zmiany stanu równa
	# poprzedniej, po czasie reguły (0,25 s, sineOut) – nowej animacji
	L.smooth_transitions = true
	lb.clear()
	L.set_base_group(ap, "idle")
	var probe := Probe.new()
	probe.bone = sk.find_bone("Bip01 R UpperArm")
	sk.add_child(probe)
	for i in 3:
		lb.update(0.016)
		await process_frame
	var a0 := probe.angle
	lb.play("spell", L.PRIORITY_WEAPON, L.MASK_ALL, false)
	lb.update(0.016)
	await process_frame
	var a1 := probe.angle
	var t_end := Time.get_ticks_msec() + 400          # przejście liczone w czasie przetwarzania szkieletu
	while Time.get_ticks_msec() < t_end:
		lb.update(0.016)
		await process_frame
	var a2 := probe.angle
	check(sk.get_node_or_null("MWAnimBlend") != null and _near(a0, 0.1) and a1 < 0.4 and _near(a2, 0.7),
		"płynne przejście: %.3f → %.3f → %.3f (idle 0,1 → spell 0,7)" % [a0, a1, a2])
	L.smooth_transitions = false
	# zwolniony model: warstwy i kolejka (trzymające się nawzajem) znikają z pamięci
	var ap2 := AnimationPlayer.new()
	root.add_child(ap2)
	var lr: WeakRef = weakref(L.of(ap2))
	var qr: WeakRef = weakref(load("res://scripts/mw/mw_anim_queue.gd").of(L.of(ap2)))
	check(lr.get_ref() != null and qr.get_ref() != null, "warstwy i kolejka utworzone")
	ap2.free()
	check(lr.get_ref() == null and qr.get_ref() == null, "warstwy i kolejka zwolnione z modelem")
	print("RESULT ", JSON.stringify({"test": "anim_layers", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

class Probe extends SkeletonModifier3D:
	var bone := -1
	var angle := 0.0
	func _process_modification_with_delta(_d: float) -> void:
		angle = snappedf(get_skeleton().get_bone_pose_rotation(bone).get_angle(), 0.001)
