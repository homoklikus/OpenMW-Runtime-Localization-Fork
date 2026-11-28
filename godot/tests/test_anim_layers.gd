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
	check(la.tree != null and not la.tree.active and _near(_angle(sk, "Bip01 R UpperArm"), 0.1), "po końcu – znów sam AnimationPlayer")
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
	print("RESULT ", JSON.stringify({"test": "anim_layers", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
