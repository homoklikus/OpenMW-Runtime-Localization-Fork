extends SceneTree
## Zmiany zachowania OpenMW 0.52 w walce, AI, pociskach i magii (etap B): podejście na 64 j., wybór najbliższego celu,
## uspokojenie i strażnicy, wyprzedzenie celu przez pocisk czaru, skradanie, topienie się, tarcze żywiołów, animacje.
## godot --headless --path godot -s res://tests/test_v052_combat.gd -- --data=WYNIKI(aktorzy) --scripts=0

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
	await _frames(5)
	main.state.player["character"] = main.character.build(main.default_choice())
	var ai = main.ai
	var cb = main.combat
	var ca = ai.combat_ai
	var u := MWCoords.UNITS_PER_METER
	var st: Dictionary = main.player_stats()
	st.health_base = 50000.0
	st.health = 50000.0
	var v := _ref(main, "synth_villager")
	var vf := _ref(main, "synth_villager_f")
	var c := _ref(main, "synth_creature")
	var g := _ref(main, "synth_guard")
	var pf: Dictionary = cb.player_fighter()
	var ms = load("res://scripts/mw/mw_actor_stats.gd").new(main)

	# --- podejście: w zasięgu broni, dalej niż 64 j. → do przodu; ≤ 64 j. → koniec; wyjście z zasięgu → od nowa
	var act := {"kind": "melee", "ranged": false, "range": 128.0}
	var r := {"ready": true, "approach": true, "mv": Vector2(1.0, 0.0), "cmove": true, "cmove_t": 0.2}
	var hw: float = ai.half_width(g) + ai.half_width(main.player)
	main.player.global_position = g.global_position + Vector3((hw + 100.0) / u, 0, 0)
	ca._approach(g, main.player, r, act)
	check(r.mv == Vector2(0.0, 1.0) and not r.cmove and r.approach, "100 j. od celu – ruch do przodu bez kroku w bok (%s)" % [r])
	main.player.global_position = g.global_position + Vector3((hw + 60.0) / u, 0, 0)
	ca._approach(g, main.player, r, act)
	check(not r.approach and (r.mv as Vector2).y == 0.0, "60 j. – podejście zakończone (%s)" % [r])
	main.player.global_position = g.global_position + Vector3((hw + 100.0) / u, 0, 0)
	ca._approach(g, main.player, r, act)
	check((r.mv as Vector2).y == 0.0, "po podejściu bez ponownego ruchu, póki cel w zasięgu")
	r = {"ready": true, "approach": true, "mv": Vector2.ZERO}
	ca._approach(g, main.player, r, {"kind": "ranged", "ranged": true, "range": 3000.0})
	check(r.mv == Vector2.ZERO, "walka na odległość – bez podejścia")

	# --- celowanie: bez wyprzedzenia ruchu celu
	var a1: Vector3 = ca._aim(g, main.player, {"ranged": true})
	main.player.step_velocity = Vector3(5, 0, 5)
	check(a1.is_equal_approx(ca._aim(g, main.player, {"ranged": true})), "strzał i czar: kierunek AI bez wyprzedzenia")

	# --- pocisk czaru: predictHitPosition (wartości policzone z definicji)
	var from := Vector3.ZERO
	var pos := Vector3(0, 0, -1000.0 / u)
	var sp := 1000.0 / u
	check(main._lead_target(from, from, pos, Vector3(29.0 / u, 0, 0), sp) == pos, "cel wolniejszy niż 30 j./s – prosto")
	check(main._lead_target(from, from, Vector3(0, 0, -500.0 / u), Vector3(200.0 / u, 0, 0), sp) == Vector3(0, 0, -500.0 / u), "cel bliżej niż 512 j. – prosto")
	var ld: Vector3 = main._lead_target(from, from, pos, Vector3(200.0 / u, 0, 0), sp) * u
	var want := 250.0 * Vector2(1000.0, 250.0).length() / 1000.0
	check(absf(ld.x - want) < 0.05 and absf(ld.z + 1000.0) < 0.01, "wyprzedzenie 1,25 × prędkość, dwa przybliżenia: %.2f (ma być %.2f)" % [ld.x, want])
	var lj: Vector3 = main._lead_target(from, from, pos, Vector3(200.0 / u, 200.0 / u, 0), sp) * u
	check(lj.x > ld.x and is_equal_approx(lj.y, 0.0), "skok wydłuża wyprzedzenie w poziomie, bez zmiany wysokości")

	# --- wybór celu: najbliższy, z którym da się walczyć
	ca.hit_attempt.clear()
	var mypos := v.global_position
	c.global_position = mypos + Vector3(1.5, 0.1, 0.0)
	main.player.global_position = mypos + Vector3(-9.0, 0.1, 0.0)
	await _frames(1)
	var pk := [{"type": "combat", "target": "player"}, {"type": "combat", "target": String(c.get_meta("mw_sid"))}]
	ca.pick_target(v, pk)
	check(String(pk[0].target) == String(c.get_meta("mw_sid")), "najbliższy cel na przodzie")

	# --- uspokojenie i nieruchomość
	var vfight: Dictionary = main.dialogue.make_actor(vf)
	main.dialogue.set_ai_setting(vfight, "fight", 100)
	main.player.global_position = vf.global_position + Vector3(2, 0, 0)
	await _frames(1)
	check(ca.is_aggressive(vf, main.player), "Fight 100 – wrogi")
	ms._modify_effect_base(cb.fighter_of(vf), 49, 50.0)
	await _frames(2)
	ai.clear_combat(vf)                          # w walce isAggressive jest zawsze prawdą
	check(main.magic.magnitude_of(cb.fighter_of(vf), 49) > 0.0 and not ca.is_aggressive(vf, main.player), "uspokojony – niewrogi")
	check(not ca.aggression_capable({"kind": "creature", "rec": {}, "sid": "x", "base": "x"}), "stworzenie nieruchome nigdy nie jest agresywne")
	check(not ca._mobile({"kind": "creature", "rec": {}}) and ca._mobile({"kind": "creature", "rec": {"swims": true}}), "Creature::isMobile")
	# uspokojony towarzysz nie pomaga
	ai.stop_combat(vf)
	ai.stack(vf, {"type": "follow", "target": "player", "duration": 0})
	await _frames(1)
	ca.hit_attempt["player"] = String(c.get_meta("mw_sid"))
	ca.engage(vf)
	check(not ai.in_combat(vf), "uspokojony towarzysz nie wchodzi do walki gracza")
	ms._modify_effect_base(cb.fighter_of(vf), 49, -50.0)
	main.magic.invalidate_effects()
	await _frames(1)
	c.global_position = vf.global_position + Vector3(2.0, 0.1, 1.0)
	ca.hit_attempt["player"] = String(c.get_meta("mw_sid"))
	ca.engage(vf)
	check(ai.in_combat_with(vf, String(c.get_meta("mw_sid"))), "po ustąpieniu uspokojenia – pomaga")
	ai.stop_combat(vf)
	ai.ai_state(vf).packages.clear()
	ca.hit_attempt.clear()

	# --- strażnik i walczące stworzenie: tylko wrogie graczowi (Fight ≥ 100 z odległością)
	c.global_position = g.global_position + Vector3(2.0, 0.1, 0.0)
	main.player.global_position = g.global_position + Vector3(0.0, 0.1, 30.0)
	await _frames(1)
	var cact: Dictionary = main.dialogue.make_actor(c)
	main.builder.actors.record("npc", "synth_guard")["class"] = "Guard"
	var guard_try := func(fight: int) -> bool:
		main.dialogue.set_ai_setting(cact, "fight", fight)
		ai.clear_combat(g)
		ai.clear_combat(c)
		ca.hit_attempt.clear()
		ai.add_combat(c, String(v.get_meta("mw_sid")))
		cb.test_roll = 0
		ca._roster_frame = -1
		g.look_at(Vector3(c.global_position.x, g.global_position.y, c.global_position.z))
		for i in 8:
			ca.engage(g)
		return ai.in_combat_with(g, String(c.get_meta("mw_sid")))
	check(ca._is_guard(g), "strażnik")
	check(not guard_try.call(10), "strażnik ignoruje walczące stworzenie niewrogie graczowi")
	check(guard_try.call(200), "strażnik atakuje stworzenie wrogie graczowi")
	cb.test_roll = -1
	ai.clear_combat(g)
	ai.clear_combat(c)

	# --- ocena czarów: Kameleon × fCombatInvisoMult, Niewidzialność bez wartości
	if not main.magic.effect(40).is_empty():
		var ch := {"effect": 40, "range": 0, "min": 20, "max": 20, "duration": 10}
		var vrat: float = ca.rate_effect(ch, cb.fighter_of(v), pf)
		check(is_equal_approx(vrat, ca._g("fCombatInvisoMult", 0.2) * float(main.magic.effect_cost(ch))), "ocena Kameleona %.3f" % vrat)
	check(ca.rate_effect({"effect": 39, "range": 0, "min": 1, "max": 1, "duration": 10}, cb.fighter_of(v), pf) == 0.0, "Niewidzialność bez wartości")

	# --- CastPenalty: tylko efekt ujemny (Dźwięk)
	ms.set_effect(pf, "castpenalty", 30)
	check(ms.effect_value(pf, "castpenalty") == 30 and float(main.magic.effects(pf).get("48", 0.0)) == -30.0,
		"SetCastPenalty 30 → Dźwięk −30 (%s)" % [main.magic.effects(pf).get("48")])
	ms.mod_effect(pf, "castpenalty", -30)
	check(ms.effect_value(pf, "castpenalty") == 0, "ModCastPenalty −30 → 0")

	# --- World::startSpellCast: magia znika na początku rzucania, wyzwolenie czaru już nie pobiera
	var spid := ""
	for k in main.builder.actors.record("npc", "synth_guard").get("spells", []) + ["synth_bolt", "synth_heal", "synth_spark"]:
		var spr: Dictionary = main.builder.actors.record("spell", String(k).to_lower())
		if int(spr.get("spell_type", -1)) == 0 and int(main.magic.spell_cost(spr)) > 0:
			spid = String(k).to_lower()
			break
	check(spid != "", "czar z kosztem w danych testowych")
	if spid != "":
		main.magic.set_magicka(pf, main.magic.max_magicka(pf))
		var m0: float = main.magic.magicka(pf)
		var cost := float(main.magic.spell_cost(main.builder.actors.record("spell", spid)))
		main.magic.pay_spell(pf, spid)
		check(is_equal_approx(main.magic.magicka(pf), m0 - cost), "początek rzucania: magia %.1f − %.1f" % [m0, cost])
		main.magic.cast_spell(pf, spid, {}, 99, true)
		check(is_equal_approx(main.magic.magicka(pf), m0 - cost), "wyzwolenie opłaconego czaru bez drugiego kosztu")
		main.magic.cast_spell(pf, spid, {}, 99)
		check(main.magic.magicka(pf) <= m0 - cost and main.magic.magicka(pf) >= m0 - 2.0 * cost - 0.001, "rzut bez animacji płaci sam")

	# --- skradanie: licznik umiejętności rośnie bez obserwatorów, zeruje się po przerwaniu
	main.player.global_position = v.global_position + Vector3(60, 0.1, 60)
	main.player.want_sneak = true
	main._sneak_t = 0.0
	main._sneak_skill_t = 0.0
	for i in 5:
		main._update_sneaking(0.1)
	check(is_equal_approx(main._sneak_skill_t, 0.5) and main.sneak_visible, "licznik bez obserwatorów %.2f" % main._sneak_skill_t)
	main.player.want_sneak = false
	main._update_sneaking(0.1)
	check(main._sneak_skill_t == 0.0 and not main.sneak_visible, "koniec skradania zeruje licznik")

	# --- tarcza żywiołu ofiary rani strzelca
	var gf: Dictionary = cb.fighter_of(g)
	ms._modify_effect_base(gf, 4, 100.0)
	await _frames(2)
	var h0: float = cb.health(pf)
	cb.test_roll = 99
	cb.projectile_hit(pf, gf, {}, {"id": "synth_arrow", "rec": {"chop": [0, 0], "weapon_type": 12}}, 1.0, 0)
	cb.test_roll = -1
	check(cb.health(pf) < h0, "Tarcza Ognia rani strzelca (%.2f → %.2f)" % [h0, cb.health(pf)])
	check(ms.effect_value(gf, "armorbonus") >= 0, "statystyki po trafieniu")

	# --- Actors::removeActor/dropActors: wyłączony aktor traci czary tymczasowe, jego przywołane stworzenie znika
	var vff: Dictionary = cb.fighter_of(vf)
	var dyn0: int = main.state.dynamic.size()
	var ssid: String = main.state.add_dynamic("synth_creature", String(main.loaded.keys()[0]), ai.mw_pos(vf) + Vector3(100, 0, 0), Vector3.ZERO, 1)
	await _frames(2)
	main.magic.active(vff).append({"id": "sm", "name": "sm", "kind": "spell", "caster": String(vff.sid), "effects": [
		{"effect": 104, "min": 1.0, "max": 1.0, "magnitude": 1.0, "duration": 60.0, "time_left": 60.0, "applied": true, "actor": ssid, "index": 0}]})
	main.magic.holder(vff)["summons"] = {ssid: 104}
	check(main.state.dynamic.has(ssid) and main.magic.active(vff).size() == 1, "przywołane stworzenie na scenie")
	main.magic.unload_actor(vf)
	await _frames(2)
	check(not main.state.dynamic.has(ssid) and main.state.dynamic.size() == dyn0 and main.magic.active(vff).is_empty(),
		"usunięty przywołujący: stworzenie znika, czary wyczyszczone (%s, %d/%d, %s)" % [main.state.dynamic.has(ssid), main.state.dynamic.size(), dyn0, main.magic.active(vff)])

	# --- strażnik podchodzi do gracza na co najwyżej 64 j. (+ krok)
	ms._modify_effect_base(gf, 4, -100.0)
	for o in [v, vf, c]:                                  # sam strażnik i gracz: nikt nie stoi na drodze
		ai.clear_combat(o)
		o.global_position = g.global_position + Vector3(-12.0, 0.2, 6.0 * [v, vf, c].find(o))
	main.player.global_position = g.global_position + Vector3(4.0, 0.1, 0.0)
	await _frames(2)
	ai.start_combat(g, main.player)
	var best := INF
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:            # czas, nie klatki: na obciążonym komputerze klatki są dłuższe
		await process_frame
		best = minf(best, ca._distance(g, main.player))
		if best <= 64.0:
			break
	check(best <= 64.0, "strażnik podszedł na %.1f j. (%s)" % [best, ai._rt(g)])
	ai.stop_combat(g)
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "v052_combat"}))
	quit(1 if failures.size() > 0 else 0)
