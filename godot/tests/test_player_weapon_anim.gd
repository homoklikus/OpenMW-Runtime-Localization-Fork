extends SceneTree
## Etap 10 (roadmapa 1.4): broń gracza z animacjami – dobycie (equip), ruch z krótką nazwą broni (idlehh),
## trafienie dopiero na kluczu „hit” po puszczeniu przycisku (nie w chwili puszczenia), siła z zamachu,
## bez grup broni w szkielecie – dawne natychmiastowe trafienie.
## godot --headless --path godot -s res://tests/test_player_weapon_anim.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _add(ap: AnimationPlayer, name: String, length: float, keys: Array) -> void:
	var lib: AnimationLibrary = ap.get_animation_library(ap.get_animation_library_list()[0])
	var a := Animation.new()
	a.length = length
	a.set_meta("mw_text_keys", keys)
	if lib.has_animation(name):
		lib.remove_animation(name)
	lib.add_animation(name, a)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var ap: AnimationPlayer = main.player_body.player() if main.player_body != null else null
	check(ap != null, "postać gracza z animacjami")
	if ap == null:
		print("RESULT ", JSON.stringify({"test": "player_weapon_anim", "checks": checks, "failures": failures}))
		quit(1)
		return
	# bez grup broni – dawne zachowanie
	main.weapon_drawn = true
	await _frames(3)
	check(not main.weapon_anim_active(), "bez grup broni w szkielecie – bez animacji broni")
	main.weapon_drawn = false
	await _frames(3)
	_add(ap, "handtohand", 2.0, [[0.0, "equip start"], [0.15, "equip attach"], [0.3, "equip stop"], [0.4, "chop start"], [0.5, "chop min attack"],
		[0.9, "chop max attack"], [1.0, "chop min hit"], [1.4, "chop hit"], [1.5, "chop small follow start"],
		[1.6, "chop small follow stop"], [1.6, "chop medium follow start"], [1.7, "chop medium follow stop"],
		[1.7, "chop large follow start"], [1.8, "chop large follow stop"], [1.85, "unequip start"], [1.95, "unequip detach"], [2.0, "unequip stop"]])
	var wpn := Node3D.new()                            # model broni (MWActorVisual._attach_weapon) – zastępczy węzeł
	wpn.name = "MWWeapon"
	wpn.visible = false
	main.player_body.model.add_child(wpn)
	_add(ap, "idlehh", 1.0, [[0.0, "start"], [1.0, "stop"]])
	main.player.velocity = Vector3.ZERO
	main.player_body.set_shown(true)              # trzecia osoba – animacje ruchu postaci
	main.weapon_drawn = true
	await _frames(2)
	check(main.weapon_anim_active() and main.weapon_anim.state == main.WeaponAnim.EQUIPPING, "dobycie: equip (stan %d)" % main.weapon_anim.state)
	var t0 := Time.get_ticks_msec()
	while main.weapon_anim.state != main.WeaponAnim.EQUIPPED and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(main.weapon_anim.state == main.WeaponAnim.EQUIPPED, "broń w gotowości po dobyciu")
	check(wpn.visible, "model broni widoczny po „equip attach” (showWeapons)")
	await _frames(3)
	check(String(main.player_body.current) == "idlehh", "bezczynność z bronią: idlehh (%s)" % main.player_body.current)
	var hits := []
	var orig: Callable = main.weapon_anim.on_hit
	main.weapon_anim.on_hit = func(st, t):
		hits.append([st, t])
		orig.call(st, t)
	main._attack_hold = 0.0
	await _frames(2)
	check(main.weapon_anim.state == main.WeaponAnim.WINDUP, "przycisk ataku – zamach")
	t0 = Time.get_ticks_msec()
	while main.weapon_anim.wind_up_strength() < 0.99 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	main._attack_hold = -1.0                        # puszczenie (jak w _unhandled_input przy animacjach broni)
	await process_frame
	check(hits.is_empty() and main.weapon_anim.state == main.WeaponAnim.RELEASE, "po puszczeniu – jeszcze bez trafienia (odcinek do „chop hit”)")
	t0 = Time.get_ticks_msec()
	while hits.is_empty() and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(hits.size() == 1 and float(hits[0][0]) > 0.95 and int(hits[0][1]) == 0, "trafienie na kluczu z siłą pełnego zamachu (%s)" % str(hits))
	main.weapon_drawn = false
	t0 = Time.get_ticks_msec()
	while main.weapon_anim.state != main.WeaponAnim.NONE and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	check(main.weapon_anim.state == main.WeaponAnim.NONE, "schowanie broni")
	check(not wpn.visible, "model broni ukryty po „unequip detach”")
	await _frames(3)
	check(String(main.player_body.current) == "idle", "po schowaniu – idle (%s)" % main.player_body.current)
	# czar: spellcast – dobycie bez broni w dłoni, rzut na kluczu „<zasięg> release”, nie przy naciśnięciu
	_add(ap, "spellcast", 3.0, [[0.0, "equip start"], [0.1, "equip attach"], [0.3, "equip stop"], [0.5, "self start"],
		[0.8, "self release"], [1.0, "self stop"], [1.2, "touch start"], [1.5, "touch release"], [1.7, "touch stop"],
		[1.9, "target start"], [2.3, "target release"], [2.6, "target stop"], [2.7, "unequip start"], [3.0, "unequip stop"]])
	var casts := [0]
	main.weapon_anim.on_cast = func(): casts[0] += 1
	var spell_id := "synth_bolt"
	main.player_stats()["spells"] = (main.player_stats().get("spells", []) as Array) + [spell_id]
	main.select_magic("spell", spell_id)
	main.magic_ready = true
	t0 = Time.get_ticks_msec()
	while not (main.weapon_anim.state == main.WeaponAnim.EQUIPPED and main.weapon_anim.weapon_type == -2) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(main.weapon_anim.weapon_type == -2 and main.weapon_anim.group == "spellcast", "gotowa magia: spellcast (equip)")
	check(not main.weapon_anim.weapons_shown, "przy czarze broń w dłoni niewidoczna (showWeapons)")
	check(main._player_cast_animated(), "naciśnięcie: animacja czaru zamiast rzutu od razu")
	check(main.weapon_anim.state == main.WeaponAnim.CASTING and casts[0] == 0 and main.weapon_anim.attack_type == "target",
		"czar na cel – „target start”, jeszcze nie rzucony")
	t0 = Time.get_ticks_msec()
	while casts[0] == 0 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(casts[0] == 1, "czar rzucony na kluczu „target release”")
	t0 = Time.get_ticks_msec()
	while main.weapon_anim.state != main.WeaponAnim.EQUIPPED and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(main.weapon_anim.state == main.WeaponAnim.EQUIPPED and casts[0] == 1, "po czarze – gotowość, jeden rzut")
	main.magic_ready = false
	# przebudowa modelu i atak przed następną klatką: zwolniony AnimationPlayer nie może zostać użyty (dawniej SIGSEGV)
	var old_ap = main.weapon_anim.la.ap
	main.player_body.rebuild()
	if is_instance_valid(old_ap):
		old_ap.get_parent().free()
	check(not is_instance_valid(old_ap) or main.player_body.active_player() != old_ap, "przebudowa: nowy AnimationPlayer")
	main.weapon_drawn = true
	main.lua_player_use(true)
	main.lua_player_use(false)
	check(main.weapon_anim == null or main.weapon_anim.la.ap == main.player_body.active_player(), "atak tuż po przebudowie: warstwy nowego modelu")
	await _frames(3)
	print("RESULT ", JSON.stringify({"test": "player_weapon_anim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
