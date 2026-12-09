extends SceneTree
## Etap 10 (roadmapa 1.4): animacje broni jak CharacterController::updateWeaponState – dobycie z „equip attach”,
## zamach do „max attack”, siła z zamachu (calculateWindUp), trafienie na kluczu „chop hit” z siłą, odcinek
## follow wg siły, schowanie z „unequip detach”, grupy zastępcze i krótkie nazwy (weapontype.cpp, fallbackShortWeaponGroup).
## Szkielet i animacje syntetyczne. godot --headless --path godot -s res://tests/test_weapon_anim.gd

const L := preload("res://scripts/mw/mw_anim_layers.gd")
const WA := preload("res://scripts/mw/mw_weapon_anim.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _anim(length: float, keys: Array) -> Animation:
	var a := Animation.new()
	a.length = length
	var ti := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(ti, NodePath("Skeleton:Bip01 Spine1"))
	a.rotation_track_insert_key(ti, 0.0, Quaternion.IDENTITY)
	a.set_meta("mw_text_keys", keys)
	return a

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	holder.add_child(sk)
	sk.add_bone("Bip01")
	sk.add_bone("Bip01 Spine1")
	sk.set_bone_parent(1, 0)
	var ap := AnimationPlayer.new()
	holder.add_child(ap)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	var keys := [[0.0, "equip start"], [0.2, "equip attach"], [0.4, "equip stop"], [0.5, "chop start"],
		[0.6, "chop min attack"], [1.0, "chop max attack"], [1.1, "chop min hit"], [1.2, "chop hit"],
		[1.3, "chop small follow start"], [1.4, "chop small follow stop"], [1.5, "chop medium follow start"],
		[1.6, "chop medium follow stop"], [1.7, "chop large follow start"], [1.8, "chop large follow stop"],
		[1.9, "unequip start"], [2.0, "unequip detach"], [2.1, "unequip stop"]]
	lib.add_animation("weapononehand", _anim(2.1, keys))
	lib.add_animation("idle", _anim(1.0, [[0.0, "start"], [1.0, "stop"]]))
	lib.add_animation("idle1h", _anim(1.0, [[0.0, "start"], [1.0, "stop"]]))
	lib.add_animation("walkforward1h", _anim(1.0, [[0.0, "start"], [1.0, "stop"]]))
	lib.add_animation("idle2c", _anim(1.0, [[0.0, "start"], [1.0, "stop"]]))
	ap.add_animation_library("", lib)
	ap.play("idle")
	var la = L.new(ap, sk)
	var wa = WA.new(la)
	# showCarriedLeft (updateCarriedLeftVisible): lewa ręka ukryta przy broni dwuręcznej i łuku/kuszy
	check(WA.carried_left_visible(-1) and WA.carried_left_visible(1) and WA.carried_left_visible(11), "lewa ręka: brak broni, jednoręczna, rzucana")
	check(not WA.carried_left_visible(2) and not WA.carried_left_visible(9) and not WA.carried_left_visible(-2), "lewa ręka ukryta: dwuręczna, łuk, czar")
	var carried := []
	wa.on_show_carried_left = func(on): carried.append(on)
	var mdl := Node3D.new()
	var skl := Skeleton3D.new()
	mdl.add_child(skl)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Shield Bone"
	skl.add_child(ba)
	var csh := Node3D.new()
	csh.name = "MWShield"
	mdl.add_child(csh)
	preload("res://scripts/mw/mw_actor_visual.gd").set_carried_left_visible(mdl, false)
	check(not ba.visible and not csh.visible, "showCarriedLeft(false): tarcza na Shield Bone i MWShield ukryte")
	preload("res://scripts/mw/mw_actor_visual.gd").set_carried_left_visible(mdl, true)
	check(ba.visible and csh.visible, "showCarriedLeft(true)")
	mdl.free()
	var shown := []
	var hits := []
	wa.on_show_weapons = func(on): shown.append(on)
	wa.on_hit = func(s, t): hits.append([s, t])
	# grupy
	check(wa.long_group(0) == "weapononehand" and wa.long_group(7) == "weapononehand", "krótkie ostrze / topór jednoręczny – zastępcza weapononehand")
	check(wa.long_group(1) == "weapononehand" and wa.long_group(-3) == "handtohand", "długie ostrze – weapononehand, wręcz – handtohand")
	check(WA.movement_group(ap, "idle", 1) == "idle1h" and WA.movement_group(ap, "walkforward", 7) == "walkforward1h", "ruch z bronią: idle1h, walkforward1h (zastępcza 1h)")
	check(WA.movement_group(ap, "idle", 2) == "idle2c" and WA.movement_group(ap, "idle", -1) == "idle", "dwuręczna – 2c; bez broni – grupa bazowa")
	check(wa.supported(1) and wa.long_group(9) == "weapononehand", "obsługa: grupa z kluczem equip start; łuk bez grupy – zastępcza 1h")
	# dobycie
	wa.update(1, false)
	check(wa.state == WA.EQUIPPING and la.get_active_group(L.TORSO) == "weapononehand", "dobycie: equip start → equip stop w tułowiu")
	check(la.get_active_group(L.LOWER) == "", "dolna część – ruch (WeaponLowerBody < Movement)")
	var frames := 0
	while wa.state == WA.EQUIPPING and frames < 200:
		la.update(0.02)
		wa.update(1, false)
		frames += 1
	check(wa.state == WA.EQUIPPED and shown == [false, true], "po dobyciu: broń pokazana na „equip attach” (%s)" % str(shown))
	check(frames >= 19 and frames <= 22, "dobycie trwa 0,4 s (%d klatek)" % frames)
	# zamach – trzymanie do „max attack”
	wa.choose_attack = func(): return "chop"
	wa.update(1, true)
	check(wa.state == WA.WINDUP, "atak: zamach")
	for i in 15:                                    # 0,3 s zamachu: od 0,5 do 0,8
		la.update(0.02)
		wa.update(1, true)
	var ws: float = wa.wind_up_strength()
	check(absf(ws - 0.5) < 0.06, "siła zamachu 0,5 przy połowie min → max attack (%.2f)" % ws)
	wa.update(1, false)
	check(wa.state == WA.RELEASE and absf(wa.strength - 0.5) < 0.06, "puszczenie: prepareHit, siła z zamachu (%.2f)" % wa.strength)
	frames = 0
	while hits.is_empty() and frames < 200:
		la.update(0.02)
		wa.update(1, false)
		frames += 1
	check(hits.size() == 1 and int(hits[0][1]) == 0 and absf(float(hits[0][0]) - 0.5) < 0.06, "trafienie na „chop hit” z siłą i typem (%s)" % str(hits))
	la.update(0.02)
	wa.update(1, false)
	check(wa.state == WA.ATTACK_END and la.key_time("weapononehand", "chop medium follow start") > 0.0 and absf(la.current_time("weapononehand") - 1.5) < 0.05,
		"siła 0,5 – medium follow (%.2f)" % la.current_time("weapononehand"))
	while wa.state == WA.ATTACK_END and frames < 400:
		la.update(0.02)
		wa.update(1, false)
		frames += 1
	check(wa.state == WA.EQUIPPED and hits.size() == 1, "po follow – broń w gotowości, jedno trafienie")
	# pełny zamach – large follow
	wa.update(1, true)
	for i in 40:
		la.update(0.02)
		wa.update(1, true)
	check(absf(wa.wind_up_strength() - 1.0) < 1e-3, "zamach trzymany – siła 1")
	wa.update(1, false)
	for i in 10:
		la.update(0.02)
		wa.update(1, false)
	check(hits.size() == 2 and float(hits[1][0]) >= 0.99, "pełny zamach – trafienie z siłą 1")
	la.update(0.02)
	wa.update(1, false)
	check(absf(la.current_time("weapononehand") - 1.7) < 0.05, "siła 1 – large follow (%.2f)" % la.current_time("weapononehand"))
	# przebudowa postaci w trakcie „follow” (np. rzut ostatnim nożem zmienia ekwipunek): NpcAnimation::updateParts
	# nie przerywa animacji – stan grupy przechodzi do nowych warstw, broń zdejmowana dopiero po „follow stop”
	var t_before: float = la.current_time("weapononehand")
	var la2 = L.new(ap, sk)
	wa.rebind(la2)
	la = la2
	check(wa.state == WA.ATTACK_END and absf(la.current_time("weapononehand") - t_before) < 1e-4,
		"przebudowa w trakcie follow – animacja trwa (%s, %.2f)" % [wa.state, la.current_time("weapononehand")])
	wa.update(-3, false)
	check(wa.state == WA.ATTACK_END, "zmiana broni na walkę wręcz po ataku – czeka na koniec follow")
	while wa.state == WA.ATTACK_END and frames < 800:
		la.update(0.02)
		wa.update(1, false)
		frames += 1
	check(la.current_time("weapononehand") < 0.0 or la.current_time("weapononehand") >= 1.79, "follow do końca na nowych warstwach")
	while wa.state != WA.EQUIPPED and frames < 800:
		la.update(0.02)
		wa.update(1, false)
		frames += 1
	# schowanie
	shown.clear()
	wa.update(-1, false)
	check(wa.state == WA.UNEQUIPPING, "schowanie: unequip start → unequip stop")
	while wa.state == WA.UNEQUIPPING and frames < 1200:
		la.update(0.02)
		wa.update(-1, false)
		frames += 1
	check(wa.state == WA.NONE and wa.weapon_type == -1 and shown == [false], "po schowaniu: broń ukryta na „unequip detach” (%s)" % str(shown))
	la.update(0.02)
	check(not la.has_state("weapononehand"), "po schowaniu – brak stanu broni")
	check(not carried.is_empty() and carried.all(func(x): return x == true), "jednoręczna i schowana: lewa ręka widoczna (%s)" % str(carried))
	# „Skip Thrown->H2H idle transition” (CharacterController::updateWeaponState): po rzucie ostatnim nożem
	# (docelowo walka wręcz) koniec „shoot follow” → od razu walka wręcz, bez chowania noża i dobywania pięści;
	# broń biała → walka wręcz normalnie przez „unequip”; łuk bez strzał zostaje łukiem
	var tk := [[0.0, "equip start"], [0.2, "equip attach"], [0.4, "equip stop"], [0.4, "shoot start"],
		[0.5, "shoot min attack"], [0.6, "shoot max attack"], [0.7, "shoot min hit"], [0.8, "shoot release"],
		[0.85, "shoot follow start"], [1.0, "shoot follow attach"], [1.2, "shoot follow stop"], [1.2, "unequip start"],
		[1.5, "unequip detach"], [1.7, "unequip stop"]]
	lib.add_animation("throwweapon", _anim(1.7, tk))
	lib.add_animation("handtohand", _anim(1.0, [[0.0, "equip start"], [0.4, "equip stop"], [0.5, "unequip start"], [0.9, "unequip stop"]]))
	var la3 = L.new(ap, sk)
	var wa3 = WA.new(la3)
	_plays.clear()
	var plays: Array = _plays
	_orig_listener = la3.text_key_listener
	la3.text_key_listener = _record_key        # metoda zamiast lambdy (bez cyklu domknięcia – awaria przy wyjściu)
	var fr := 0
	wa3.update(11, false)
	while wa3.state != WA.EQUIPPED and fr < 400:
		la3.update(0.02); wa3.update(11, false); fr += 1
	wa3.update(11, true)
	for i in 20:
		la3.update(0.02); wa3.update(11, true)
	wa3.update(11, false)                                    # zwolnienie – rzut ostatnim nożem
	while wa3.state == WA.RELEASE and fr < 800:
		la3.update(0.02); wa3.update(11, false); fr += 1
	check(wa3.state == WA.ATTACK_END, "rzut: follow (%s)" % wa3.state)
	while wa3.state == WA.ATTACK_END and fr < 800:
		la3.update(0.02); wa3.update(-3, false); fr += 1   # nóż zużyty – docelowo walka wręcz
	check(wa3.state == WA.EQUIPPED and wa3.weapon_type == -3 and wa3.group == "handtohand",
		"po ostatnim nożu od razu walka wręcz (%s, %s, %s)" % [wa3.state, wa3.weapon_type, wa3.group])
	for i in 30:
		la3.update(0.02); wa3.update(-3, false)
	check(not plays.has("throwweapon: unequip stop") and not plays.has("handtohand: equip start"),
		"bez chowania noża i dobywania pięści (%s)" % str(plays.slice(-6)))
	check(wa3.state == WA.EQUIPPED, "walka wręcz gotowa")
	# broń biała → walka wręcz: zwykłe chowanie (bez skrótu)
	var la4 = L.new(ap, sk)
	var wa4 = WA.new(la4)
	wa4.update(1, false)
	while wa4.state != WA.EQUIPPED and fr < 1600:
		la4.update(0.02); wa4.update(1, false); fr += 1
	wa4.update(-3, false)
	check(wa4.state == WA.UNEQUIPPING, "broń biała → walka wręcz przez chowanie (%s)" % wa4.state)

	# WeaponAnimationTime: kontrolery modelu broni prowadzone czasem grupy (łuk: od początku grupy, klamra)
	var AV := preload("res://scripts/mw/mw_actor_visual.gd")
	var wm := Node3D.new()
	var wpn := Node3D.new()
	wpn.name = "MWWeapon"
	wm.add_child(wpn)
	var arrow := Node3D.new()
	arrow.name = "ArrowBone"
	wpn.add_child(arrow)
	var wap := AnimationPlayer.new()
	wpn.add_child(wap)
	var wanim := Animation.new()
	wanim.length = 2.0
	var tr := wanim.add_track(Animation.TYPE_POSITION_3D)
	wanim.track_set_path(tr, NodePath("ArrowBone"))
	wanim.position_track_insert_key(tr, 0.0, Vector3.ZERO)
	wanim.position_track_insert_key(tr, 2.0, Vector3(2, 0, 0))
	var wlib := AnimationLibrary.new()
	wlib.add_animation("default", wanim)
	wap.add_animation_library("", wlib)
	root.add_child(wm)
	check(AV.drive_weapon_controllers(wm, 0.5) == 1 and absf(arrow.position.x - 0.5) < 1e-3,
		"kontroler broni w czasie grupy 0,5 s (%s)" % arrow.position)
	AV.drive_weapon_controllers(wm, 5.0)
	check(absf(arrow.position.x - 2.0) < 1e-3, "kontroler broni – klamra na końcu (%s)" % arrow.position)
	check(wa.controller_time() == 0.0 or wa.state != WA.NONE, "brak grupy – czas 0")
	wm.free()
	print("RESULT ", JSON.stringify({"test": "weapon_anim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

var _plays: Array = []
var _orig_listener := Callable()

func _record_key(g, k, t) -> void:
	_plays.append("%s: %s" % [g, k])
	if _orig_listener.is_valid():
		_orig_listener.call(g, k, t)

