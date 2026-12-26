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
	# rekordy skryptów i dialogów wczytane w tle od startu (bez odczytu przy pierwszym użyciu)
	await _wait(func(): return main.builder.actors._rec_tasks.is_empty(), 20000)
	check(main.builder.actors._rec_tasks.is_empty() and main.builder.actors._records.has("script")
			and main.builder.actors._records.has("dialogue") and main.dialogue.available(),
		"rekordy skryptów i dialogów wczytane w tle")
	# kolejna postać tego samego NPC: biblioteka animacji z pamięci podręcznej, bez ponownego odczytu .anim.json
	if npc != null:
		var av = main.builder.actors
		var reads0: int = av.anim_doc_reads
		var again: Node3D = av.build_npc(String(npc.get_meta("mw_base", npc.get_meta("mw_id", ""))))
		check(again != null and av.anim_doc_reads == reads0,
			"wspólna biblioteka animacji bez ponownego odczytu dokumentów (%d → %d)" % [reads0, av.anim_doc_reads])
		if again != null:
			again.free()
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
	# łuk NPC: naciąganie do siły docelowej (updateAttack), strzał na kluczu „shoot release” z siłą naciągu
	_add(ap, "bowandarrow", 3.0, [[0.0, "equip start"], [0.3, "equip stop"], [0.4, "shoot start"], [0.5, "shoot min attack"],
		[1.5, "shoot max attack"], [1.55, "shoot min hit"], [1.6, "shoot release"], [1.8, "shoot follow start"], [2.0, "shoot follow stop"],
		[2.5, "unequip start"], [3.0, "unequip stop"]])
	var rel := []
	wa.on_release = func(st2): rel.append(st2)
	t0 = Time.get_ticks_msec()
	while not (wa.state == wa.EQUIPPED and wa.weapon_type == 9) and Time.get_ticks_msec() - t0 < 20000:
		main.npc_weapon_anim(npc, 9)
		await process_frame
	check(wa.weapon_type == 9 and wa.state == wa.EQUIPPED, "NPC: łuk dobyty (bowandarrow)")
	npc.set_meta("mw_attack", true)
	npc.set_meta("mw_attack_strength", 0.5)
	t0 = Time.get_ticks_msec()
	while rel.is_empty() and Time.get_ticks_msec() - t0 < 20000:
		main.npc_weapon_anim(npc, 9)
		await process_frame
	check(rel.size() == 1, "NPC: strzał na kluczu „shoot release”")
	if not rel.is_empty():
		check(float(rel[0]) >= 0.45 and float(rel[0]) <= 0.75, "siła naciągu ≈ siła docelowa 0,5 (%.2f)" % float(rel[0]))
	# stworzenie: losowy atak attackN, trafienie na kluczu „hit” (albo „start”, gdy go brak)
	var cr: Node3D = null
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_actor", "")) == "creature" and main._death_player(n) != null:
				cr = n
	check(cr != null, "stworzenie z animacjami")
	if cr != null:
		var cap: AnimationPlayer = main._death_player(cr)
		var clib: AnimationLibrary = cap.get_animation_library(cap.get_animation_library_list()[0])
		for nm in ["attack1", "attack2", "attack3"]:
			if clib.has_animation(nm):
				clib.remove_animation(nm)
		var ca := Animation.new()
		ca.length = 0.6
		ca.set_meta("mw_text_keys", [[0.0, "start"], [0.3, "hit"], [0.6, "stop"]])
		clib.add_animation("attack1", ca)
		check(main._random_group(cap, "attack") == "attack1", "chooseRandomGroup: attack1")
		main.player.global_position = cr.global_position + Vector3(0.5, 0, 0)
		var hp0: float = main.combat.health(main.combat.player_fighter())
		main.combat.test_roll = 0
		check(main.creature_attack(cr, main.player) == 1, "atak stworzenia rozpoczęty")
		check(main.creature_attack(cr, main.player) == 2, "poprzedni atak w toku")
		await _wait(func(): return not bool(cr.get_meta("mw_creature_attack", {}).get("ready", true)), 5000)
		check(not bool(cr.get_meta("mw_creature_attack", {}).get("ready", true)), "trafienie na kluczu „hit”")
		var cla = preload("res://scripts/mw/mw_anim_layers.gd").of(cap)
		await _wait(func(): return not cla.has_state("attack1"), 5000)
		main.combat.test_roll = -1
		check(main.combat.health(main.combat.player_fighter()) <= hp0, "atak stworzenia: cios w gracza (%.1f → %.1f)" % [hp0, main.combat.health(main.combat.player_fighter())])
		var cb2 := Animation.new()
		cb2.length = 0.5
		cb2.set_meta("mw_text_keys", [[0.0, "start"], [0.5, "stop"]])
		clib.remove_animation("attack1")
		clib.add_animation("attack1", cb2)
		cr.remove_meta("mw_creature_attack")
		main.creature_attack(cr, main.player)
		await _frames(3)
		check(not bool(cr.get_meta("mw_creature_attack", {}).get("ready", true)), "bez klucza „hit” – trafienie na „start”")
		# czar stworzenia bez grupy „spellcast”: attack1 bez ciosu (0.52); z grupą – postawa czaru i rzut na „self release”
		await _wait(func(): return not cla.has_state("attack1"), 5000)
		check(main.npc_weapon_anim(cr, -2) == null, "bez „spellcast” – bez animacji czaru")
		var hp1: float = main.combat.health(main.combat.player_fighter())
		check(main.creature_attack(cr, main.player, true) == 1 and cla.has_state("attack1"), "czar stworzenia: grupa attack1")
		await _wait(func(): return not cla.has_state("attack1"), 5000)
		check(main.combat.health(main.combat.player_fighter()) >= hp1, "czar stworzenia nie zadaje ciosu")
		var sc := Animation.new()
		sc.length = 1.0
		sc.set_meta("mw_text_keys", [[0.0, "self start"], [0.3, "self release"], [0.6, "self stop"]])
		clib.add_animation("spellcast", sc)
		var swa = null
		var n0 := Time.get_ticks_msec()
		while (swa == null or swa.state != swa.EQUIPPED) and Time.get_ticks_msec() - n0 < 5000:
			swa = main.npc_weapon_anim(cr, -2)
			await process_frame
		check(swa != null and swa.weapon_type == -2 and swa.state == swa.EQUIPPED, "stworzenie w postawie czaru (spellcast bez „equip start”)")
		if swa != null:
			var sc_n := [0]
			swa.on_cast = func(): sc_n[0] += 1
			check(not swa.cast(2, true), "zasięg bez kluczy – brak animacji spellcast (zastępczo attack1)")
			check(swa.cast(0, true) and sc_n[0] == 0, "stworzenie: „self start”")
			n0 = Time.get_ticks_msec()
			while sc_n[0] == 0 and Time.get_ticks_msec() - n0 < 5000:
				main.npc_weapon_anim(cr, -2)
				await process_frame
			check(sc_n[0] == 1, "stworzenie: czar na kluczu „self release”")
			check(swa.cast(0, true) or swa.state == swa.CASTING, "drugi czar")
			main.cancel_upper_body(cr)
			check(swa.state == swa.EQUIPPED and not cla.has_state("spellcast"), "powalenie przerywa czar")
	# stworzenie dwunożne: animacje xbase_anim + własne (addAnimSource(xbaseanim))
	var av = main.builder.actors
	var cobj: Dictionary = main.db.get_object("synth_creature")
	var cm: Node3D = main.models.instantiate(String(cobj.get("glb", ""))) if not cobj.is_empty() else null
	if cm != null and not cm.find_children("*", "Skeleton3D", true, false).is_empty():
		var bap: AnimationPlayer = av._bipedal_anims(cm, cm.get_node_or_null("MWAnimations"), String(cobj.get("anim", "")), String(cobj.glb))
		check(bap != null and bap.has_animation("idle"), "dwunożne stworzenie: grupy xbase_anim (idle)")
		check(cm.has_meta("mw_bipedal"), "znacznik dwunożnego modelu")
		cm.free()
	elif cm != null:
		cm.free()
	print("RESULT ", JSON.stringify({"test": "npc_weapon_anim", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
