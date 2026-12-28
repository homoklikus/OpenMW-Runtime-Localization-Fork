extends SceneTree
## Actors::engageCombat / SidingCache / AiSequence (mw_ai_combat.gd): towarzysz pomaga graczowi, okrzyk i kilka celów,
## wybór celu, powrót po walce (AiInternalTravel), StopCombat po obu stronach, moce rasy i czary autoobliczane NPC,
## rasowe pominięte w walce, wybór broni, ucieczka.
## godot --headless --path godot -s res://tests/test_ai_engage.gd -- --data=WYNIKI(aktorzy) --scripts=0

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

func _until(cond: Callable, max_frames: int) -> int:
	for i in max_frames:
		if cond.call():
			return i
		await process_frame
	return -1

static func near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func _near(main, n: Node3D, units: float) -> void:
	var dir := -Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))   # przed aktorem
	main.player.global_position = n.global_position + dir * (units / MWCoords.UNITS_PER_METER)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	main.state.player["character"] = main.character.build(main.default_choice())
	var ai = main.ai
	var cb = main.combat
	var ca = ai.combat_ai
	var st: Dictionary = main.player_stats()
	st.health_base = 5000.0
	st.health = 5000.0
	var v := _ref(main, "synth_villager")
	var vf := _ref(main, "synth_villager_f")
	var c := _ref(main, "synth_creature")
	var g := _ref(main, "synth_guard")
	var sid := func(n: Node) -> String: return String(n.get_meta("mw_sid"))
	# czary NPC: moce rasy na liście (Npc::ensureCustomData)
	var f: Dictionary = cb.fighter_of(v)
	var race: Array = (main.builder.actors.record("race", String(f.rec.race)).get("powers", []) as Array).map(func(x): return String(x).to_lower())
	var list: Array = main.magic.actor_spells(f)
	check(race.all(func(x): return x in list), "moce rasy na liście czarów NPC (%s / %s)" % [race, list])
	# autoCalcNpcSpells: limit na szkołę i próg szansy
	var attrs := [100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0]
	var skills := []
	skills.resize(27)
	skills.fill(100.0)
	var auto: Array = main.character.auto_npc_spells(attrs, skills, {})
	skills.fill(0.0)
	attrs.fill(0.0)
	check(main.character.auto_npc_spells(attrs, skills, {}).is_empty(), "bez magii i umiejętności – bez czarów")
	for id in auto:
		var sp: Dictionary = main.builder.actors.record("spell", id)
		check(bool(sp.get("autocalc", false)) and int(sp.get("spell_type", 0)) == 0, "czar autoobliczany: %s" % id)
	# AddSpell zmienia rekord bazowy – inni aktorzy z tym rekordem też go mają; Lua (modify_base = false) – nie. OpenMW 0.52:
	# czary NPC z flagą Autocalc nie trafiają do rekordu (własna lista aktorów z tym rekordem)
	var auto_npc: Dictionary = main.builder.actors.record("npc", String(f.base))
	check(bool(auto_npc.get("autocalc", false)), "wieśniak z flagą Autocalc")
	check(main.magic.add_spell(f, "synth_heal") and "synth_heal" in main.magic.actor_spells(cb.fighter_of(v)), "AddSpell")
	check(not "synth_heal" in main.builder.actors.record("npc", String(f.base)).get("spells", []), "AddSpell: rekord NPC Autocalc bez zmian")
	main.magic.remove_spell(cb.fighter_of(v), "synth_heal")
	var cf: Dictionary = cb.fighter_of(c)
	check(main.magic.add_spell(cf, "synth_heal"), "AddSpell: stworzenie")
	check("synth_heal" in main.builder.actors.record("creature", String(cf.base)).get("spells", []), "AddSpell: rekord bazowy zmieniony")
	main.magic.remove_spell(cb.fighter_of(c), "synth_heal")
	check(not "synth_heal" in main.builder.actors.record("creature", String(cf.base)).get("spells", []), "RemoveSpell: rekord bazowy bez czaru")
	check(main.magic.add_spell(cb.fighter_of(v), "synth_heal"), "AddSpell ponownie")
	main.magic.remove_spell(cb.fighter_of(v), "synth_heal")
	check(not "synth_heal" in main.builder.actors.record("npc", String(f.base)).get("spells", []) and not "synth_heal" in main.magic.actor_spells(cb.fighter_of(v)),
		"RemoveSpell: rekord i aktor bez czaru")
	# towarzysz: Follow na gracza; stworzenie atakuje gracza – towarzysz (przywołane stworzenia, najemnicy) dołącza
	_near(main, v, 150.0)
	c.global_position = v.global_position + Vector3(3.0, 0.2, 0.0)
	await _frames(3)
	ai.stack(v, {"type": "follow", "target": "player", "duration": 0})
	await _frames(3)
	check(ca.siding(main.player).has(sid.call(v)) and ca.siding(v).has("player"), "towarzysz i gracz po jednej stronie")
	ai.start_combat(c, main.player)
	cb.test_roll = 0
	ca.hit_attempt["player"] = sid.call(c)
	var j := await _until(func(): return ai.in_combat_with(v, sid.call(c)), 200)
	check(j >= 0, "towarzysz walczy z napastnikiem gracza (%d)" % j)
	check(not ai.in_combat_with(v, "player"), "towarzysz nie atakuje gracza")
	# stworzenie zaatakowane przez towarzysza: drugi pakiet walki, cel wg oceny i odległości
	ai.actor_attacked(c, v)
	check(ai.in_combat_with(c, sid.call(v)) and ai.in_combat_with(c, "player"), "dwa cele walki")
	var pk: Array = ai.ai_state(c).packages
	c.global_position = v.global_position + Vector3(1.0, 0.2, 0.0)
	main.player.global_position = v.global_position + Vector3(-12.0, 0.2, 0.0)
	await _frames(1)
	ca.pick_target(c, pk)
	check(String(pk[0].target) == sid.call(v), "przy równej ocenie wybrany bliższy cel (%s)" % [pk[0].target])
	# StopCombat: koniec walki po obu stronach
	ai.stop_combat(v)
	check(not ai.in_combat(v) and not ai.in_combat(c), "StopCombat kończy walkę obu stron")
	cb.test_roll = -1
	# powrót po walce: aktor wędrujący dostaje pakiet AiInternalTravel pod walką
	ca.hit_attempt.clear()
	ai.stack(vf, {"type": "wander", "distance": 0, "duration": 0, "time_of_day": 0, "idle": [0, 0, 0, 0, 0, 0, 0, 0]})
	await _frames(3)                         # getLastRunTypeId: wędrówka wykonana przed walką
	ai.start_combat(vf, main.player)
	var types: Array = ai.ai_state(vf).packages.map(func(x): return String(x.type))
	check(types == ["combat", "internaltravel", "wander"], "pakiety po StartCombat: %s" % [types])
	check(ai.current_type(vf) == 0, "GetCurrentAIPackage bez pakietów wewnętrznych (%d)" % ai.current_type(vf))
	ai.stop_combat(vf)
	# pakiet właściwy przerywa walkę
	ai.start_combat(vf, main.player)
	ai.stack(vf, {"type": "travel", "pos": [0, 0, 0]})
	check(not ai.in_combat(vf), "AiTravel przerywa walkę")
	# rateWeapon: miecz lepszy niż pięści, odporny cel (broń zwykła) – bez broni
	var gf: Dictionary = cb.fighter_of(g)
	main.interaction.inventory.add(String(gf.sid), gf.rec, "synth_sword", 1)
	_near(main, g, 100.0)
	await _frames(3)
	var act: Dictionary = ca.choose(g, main.player)
	check(act.kind == "melee" and String((act.weapon as Dictionary).get("id", "")) != "", "wybór broni: %s" % [act.get("weapon", {}).get("id", "")])
	check(float(act.range) >= 100.0, "zasięg broni %s" % [act.range])
	main.magic.inflict(cb.player_fighter(), {}, {"id": "rn", "name": "rn", "kind": "potion"}, [{"effect": 98, "min": 100, "max": 100, "duration": 60}])
	await _frames(2)
	if main.magic.magnitude_of(cb.player_fighter(), 98) >= 100.0:
		var r: float = ca.rate_weapon(cb.weapon(cb.fighter_of(g)), gf, cb.player_fighter())
		var normal: bool = cb.is_normal_weapon(cb.weapon(cb.fighter_of(g)))
		check(not normal or r <= 0.0, "odporność na zwykłą broń 100%% – ocena broni %s" % r)
	main.magic.active(cb.player_fighter()).clear()
	# czar leczący: przy pełnym zdrowiu bez wartości, przy ciężkich ranach – wysoko
	var heal := {"effect": 75, "range": 0, "min": 20, "max": 20, "duration": 1}
	cb.set_health(gf, cb.max_health(gf))
	var full: float = ca.rate_effect(heal, gf, cb.player_fighter())
	cb.set_health(gf, cb.max_health(gf) * 0.1)
	var hurt: float = ca.rate_effect(heal, gf, cb.player_fighter())
	check(main.magic.effect(75).is_empty() or (full <= 0.0 and hurt > full), "ocena leczenia: pełne zdrowie %.2f, ranny %.2f" % [full, hurt])
	# szkodliwy czar NPC na NPC (applyProtections → onHit): trafiony oddaje, jeśli napastnik z nim walczy; pożyteczny – nie
	for n in [v, vf, g, c]:
		ai.stop_combat(n)
	ai.enabled = false
	var fv: Dictionary = cb.fighter_of(v)
	var fw: Dictionary = cb.fighter_of(vf)
	cb.set_health(fw, cb.max_health(fw))
	ai.add_combat(v, sid.call(vf))
	main.magic.inflict(fw, fv, {"id": "t_good", "name": "t", "kind": "spell"}, [{"effect": 75, "min": 1, "max": 1, "duration": 1}], {}, true)
	check(not ai.in_combat_with(vf, sid.call(v)), "pożyteczny czar nie wywołuje walki")
	main.magic.inflict(fw, fv, {"id": "t_bad", "name": "t", "kind": "spell"}, [{"effect": 23, "min": 1, "max": 1, "duration": 1}], {}, true)
	check(main.magic.effect(23).is_empty() or ai.in_combat_with(vf, sid.call(v)), "szkodliwy czar NPC: trafiony NPC oddaje")
	ai.stop_combat(v)
	ai.enabled = true
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "auto": auto.size()}))
	quit(1 if failures.size() > 0 else 0)
