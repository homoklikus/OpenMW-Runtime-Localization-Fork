extends SceneTree
## Etap 10 (roadmapa 1.4): broń NPC w walce jak AiCombat + updateWeaponState – dobycie na początku walki,
## atak dopiero z bronią w gotowości (readyToStartAttack), trzymanie zamachu do siły docelowej (updateAttack),
## trafienie na kluczu „hit”, ruch z krótką nazwą broni, schowanie po walce; bez grup broni – dawna ścieżka.
## godot --headless --path godot -s res://tests/test_npc_weapon_anim.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _wait(cond: Callable, ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms and not cond.call():
		await process_frame

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var npc: Node3D = null
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_actor", "")) == "npc" and n.get_node_or_null("Model/MWAnimations") != null:
				npc = n
				break
		if npc != null:
			break
	check(npc != null, "NPC z animacjami")
	if npc == null:
		print("RESULT ", JSON.stringify({"test": "npc_weapon_anim", "checks": checks, "failures": failures}))
		quit(1)
		return
	var ap := npc.get_node("Model/MWAnimations") as AnimationPlayer
	check(main.npc_weapon_anim(npc, -3) == null, "bez grup broni – dawna ścieżka ataku")
	_add(ap, "handtohand", 2.0, [[0.0, "equip start"], [0.3, "equip stop"], [0.4, "chop start"], [0.5, "chop min attack"],
		[0.9, "chop max attack"], [1.0, "chop min hit"], [1.2, "chop hit"], [1.3, "chop small follow start"],
		[1.4, "chop small follow stop"], [1.4, "chop medium follow start"], [1.5, "chop medium follow stop"],
		[1.5, "chop large follow start"], [1.6, "chop large follow stop"], [1.7, "unequip start"], [2.0, "unequip stop"]])
	_add(ap, "idlehh", 1.0, [[0.0, "start"], [1.0, "stop"]])
	var st: Dictionary = main.player_stats()
	st.health_base = 5000.0
	st.health = 5000.0
	var dir := -Vector3(sin(npc.rotation.y), 0, cos(npc.rotation.y))
	main.player.global_position = npc.global_position + dir * (60.0 / MWCoords.UNITS_PER_METER)
	await _frames(2)
	var hits := []
	main.ai.start_combat(npc, main.player)
	await _wait(func(): return npc.has_meta("mw_weapon_anim"), 10000)
	var wa = npc.get_meta("mw_weapon_anim") if npc.has_meta("mw_weapon_anim") else null
	check(wa != null, "walka: kontroler broni NPC")
	if wa == null:
		print("RESULT ", JSON.stringify({"test": "npc_weapon_anim", "checks": checks, "failures": failures}))
		quit(1)
		return
	var orig: Callable = wa.on_hit
	wa.on_hit = func(s, t):
		hits.append([s, t, int(wa.state)])
		orig.call(s, t)
	await _wait(func(): return wa.weapon_type == -3, 10000)
	check(wa.weapon_type == -3, "dobycie: wręcz (handtohand)")
	var saw_windup := [false]
	var t0 := Time.get_ticks_msec()
	while hits.size() < 2 and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
		if wa.state == wa.WINDUP:
			saw_windup[0] = true
	check(saw_windup[0], "atak NPC – zamach (readyToStartAttack)")
	check(hits.size() >= 2, "trafienia NPC na kluczu „chop hit” (%d)" % hits.size())
	if not hits.is_empty():
		check(float(hits[0][0]) >= 0.0 and float(hits[0][0]) <= 1.0 and int(hits[0][1]) == 0, "siła i typ trafienia (%s)" % str(hits[0]))
	main.ai.stop_combat(npc)
	await _wait(func(): return wa.state == wa.NONE, 30000)
	check(wa.state == wa.NONE and wa.weapon_type == -1, "po walce – broń schowana (stan %d)" % wa.state)
	# czar NPC: spellcast – przygotowanie, rzut na kluczu „self release”
	_add(ap, "spellcast", 2.0, [[0.0, "equip start"], [0.3, "equip stop"], [0.4, "self start"], [0.7, "self release"],
		[0.9, "self stop"], [1.0, "touch start"], [1.2, "touch release"], [1.3, "touch stop"], [1.4, "target start"],
		[1.6, "target release"], [1.7, "target stop"], [1.8, "unequip start"], [2.0, "unequip stop"]])
	var casts := [0]
	wa.on_cast = func(): casts[0] += 1
	t0 = Time.get_ticks_msec()
	while not (wa.state == wa.EQUIPPED and wa.weapon_type == -2) and Time.get_ticks_msec() - t0 < 20000:
		main.npc_weapon_anim(npc, -2)
		await process_frame
	check(wa.weapon_type == -2 and wa.state == wa.EQUIPPED, "NPC: przygotowany czar (spellcast equip)")
	check(wa.cast(0, true) and wa.state == wa.CASTING and casts[0] == 0, "NPC: animacja czaru „self start”, bez rzutu od razu")
	t0 = Time.get_ticks_msec()
	while casts[0] == 0 and Time.get_ticks_msec() - t0 < 20000:
		main.npc_weapon_anim(npc, -2)
		await process_frame
	check(casts[0] == 1, "NPC: czar na kluczu „self release”")
	print("RESULT ", JSON.stringify({"test": "npc_weapon_anim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
