extends SceneTree
## Etap 8c: wykrywanie (awarenessCheck: niewidzialność, skradanie, przód/tył), agresja (getFightTerm ≥ 100 →
## walka), NPC atakuje gracza wręcz, stworzenie atakiem z rekordu, odpowiedź na atak gracza, ucieczka (Flee),
## NPC rzuca czar „cel” (pocisk trafia gracza).
## godot --headless --path godot -s res://tests/test_combat_ai.gd -- --data=WYNIKI(aktorzy) --scripts=0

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
	var _pc0: Dictionary = main.player_stats(); var _pc: Dictionary = main.character.build(main.default_choice()); _pc["equipment"] = _pc0.get("equipment", {}); main.state.player["character"] = _pc   # postać po kreatorze (buildPlayer z rasą i klasą) – testy formuł zależnych od umiejętności klasy
	var ai = main.ai
	var cb = main.combat
	var dl = main.dialogue
	var st: Dictionary = main.player_stats()
	st.health_base = 500.0
	st.health = 500.0
	var v := _ref(main, "synth_villager")
	# wykrywanie
	_near(main, v, 150.0)
	await _frames(2)
	check(ai.awareness(main.player, v, 99), "widoczny gracz – zauważony (rzut 99)")
	main.magic.inflict(cb.player_fighter(), {}, {"id": "inv", "name": "inv", "kind": "potion"}, [{"effect": 39, "min": 1, "max": 1, "duration": 60}])
	# OpenMW applyMagicEffect: Niewidzialność działa od pierwszej klatki po nałożeniu (nie przy dt = 0)
	check(main.magic.magnitude_of(cb.player_fighter(), 39) == 0.0 or main.builder.actors.record("magiceffect", "39").is_empty(), "niewidzialność nie działa w chwili nałożenia (dt = 0)")
	await _frames(1)
	check(main.magic.magnitude_of(cb.player_fighter(), 39) > 0.0 or main.builder.actors.record("magiceffect", "39").is_empty(), "niewidzialność (albo brak MGEF 39 w danych)")
	if main.magic.magnitude_of(cb.player_fighter(), 39) > 0.0:
		check(not ai.awareness(main.player, v, 0), "niewidzialny – niezauważony przy rzucie 0")
	main.magic.active(cb.player_fighter()).clear()
	main.player.want_sneak = true
	var seen_front := 0
	var seen_back := 0
	for r in 100:
		if ai.awareness(main.player, v, r):
			seen_front += 1
	v.rotation.y += PI
	for r in 100:
		if ai.awareness(main.player, v, r):
			seen_back += 1
	v.rotation.y -= PI
	main.player.want_sneak = false
	check(seen_back <= seen_front, "skradanie: od tyłu trudniej zauważyć (%d ≤ %d)" % [seen_back, seen_front])
	# getAwarenessRoll: bez podanego rzutu obserwator trzyma jeden rzut przez 5 s (wiele sprawdzeń – ten sam wynik)
	main.player.want_sneak = true
	var first: bool = ai.awareness(main.player, v)
	var roll0: int = ai.awareness_roll(v)
	var same := true
	for i in 30:
		same = same and ai.awareness(main.player, v) == first
	check(same and ai.awareness_roll(v) == roll0, "rzut spostrzegawczości trzymany (rzut %d)" % roll0)
	ai._update_awareness(v, 5.0)
	check(int(ai._aw[String(v.get_meta("mw_sid"))].roll) == -1, "po 5 s rzut losowany od nowa")
	main.player.want_sneak = false
	# getHitChance: unik ofiary (tu Schronienie 50) pomijany przy paraliżu ofiary
	var vf0: Dictionary = cb.fighter_of(v)
	main.magic.inflict(vf0, {}, {"id": "sanct", "name": "sanct", "kind": "potion"}, [{"effect": 42, "min": 50, "max": 50, "duration": 60}])
	await _frames(1)
	var hc_s: float = cb.hit_chance(cb.player_fighter(), vf0, 50.0, false)
	main.magic.inflict(vf0, {}, {"id": "para", "name": "para", "kind": "potion"}, [{"effect": 45, "min": 1, "max": 1, "duration": 60}])
	await _frames(1)
	var hc_p: float = cb.hit_chance(cb.player_fighter(), vf0, 50.0, false)
	check(main.builder.actors.record("magiceffect", "45").is_empty() or hc_p >= hc_s + 50.0,
			"paraliż ofiary: bez uniku i Schronienia (%s → %s)" % [hc_s, hc_p])
	main.magic.active(vf0).clear()
	main.magic.tick(vf0, 0.0)
	# agresja: Fight 100 → walka i atak wręcz (kondycja/zdrowie gracza spada)
	var a: Dictionary = dl.make_actor(v)
	check(ai.fight_term(v, main.player) < 100.0, "spokojny NPC (Fight %.0f)" % ai.fight_term(v, main.player))
	dl.set_ai_setting(a, "fight", 100)
	ai.test_roll = 99
	cb.test_roll = 0                     # trafienia pewne (szansa trafienia NPC/stworzeń bywa niska)
	Engine.time_scale = 3.0
	var eng := await _until(func(): return ai.in_combat(v), 200)
	check(eng >= 0, "NPC z Fight 100 rozpoczyna walkę")
	var hits0: int = cb.hits
	var hit := await _until(func(): return cb.hits > hits0, 900)
	check(hit >= 0, "NPC atakuje gracza wręcz (trafienia %d → %d)" % [hits0, cb.hits])
	ai.stop_combat(v)
	dl.set_ai_setting(a, "fight", 0)
	# odpowiedź na atak gracza
	var vf := _ref(main, "synth_villager_f")
	var vff: Dictionary = cb.fighter_of(vf)
	_near(main, vf, 80.0)
	await _frames(2)
	cb.on_hit(vff, cb.player_fighter(), {}, false)
	check(ai.in_combat(vf), "zaatakowany NPC odpowiada walką")
	ai.stop_combat(vf)
	# ucieczka: Flee 100
	var g := _ref(main, "synth_guard")
	dl.set_ai_setting(dl.make_actor(g), "flee", 100)
	_near(main, g, 200.0)
	await _frames(2)
	ai.start_combat(g, main.player)
	await _frames(60)
	# FleeState_Idle: aktor rusza dopiero, gdy wróg może go dosięgnąć (getMaxAttackDistance gracza bez broni – 128 j.)
	check(bool(ai._rt(g).get("flee", false)) and ai.mw_pos(g).distance_to(ai.mw_pos(main.player)) < 230.0, "Flee 100 – ucieczka, poza zasięgiem wroga czeka")
	_near(main, g, 100.0)
	await _frames(2)
	var d0: float = ai.mw_pos(g).distance_to(ai.mw_pos(main.player))
	await _frames(240)
	check(ai.mw_pos(g).distance_to(ai.mw_pos(main.player)) > d0 + 100.0, "uciekający oddala się (%.0f → %.0f)" % [d0, ai.mw_pos(g).distance_to(ai.mw_pos(main.player))])
	ai.stop_combat(g)
	# stworzenie: atak z rekordu (zdrowie)
	var c := _ref(main, "synth_creature")
	_near(main, c, 120.0)
	await _frames(2)
	ai.start_combat(c, main.player)
	var hc: float = cb.health(cb.player_fighter())
	var bit := await _until(func(): return cb.health(cb.player_fighter()) < hc - 0.1, 900)
	check(bit >= 0, "stworzenie rani gracza (%.1f → %.1f)" % [hc, cb.health(cb.player_fighter())])
	ai.stop_combat(c)
	# czar NPC: kupiec zna „synth_bolt” (ogień, cel)
	var t := _ref(main, "synth_trader")
	var tf: Dictionary = cb.fighter_of(t)
	main.magic.set_magicka(tf, 200.0)
	var act: Dictionary = ai._choose_action(t, main.player)
	check(String(act.get("kind", "")) == "spell" and String(act.get("spell", "")) == "synth_bolt", "wybór akcji: czar na odległość (%s)" % [act])
	_near(main, t, 400.0)
	await _frames(2)
	main.magic.test_roll = 0
	ai.start_combat(t, main.player)
	var hb: float = cb.health(cb.player_fighter())
	var burned := await _until(func(): return cb.health(cb.player_fighter()) < hb - 1.0, 900)
	check(burned >= 0, "pocisk ognia NPC trafia gracza (%.1f → %.1f)" % [hb, cb.health(cb.player_fighter())])
	main.magic.test_roll = -1
	ai.stop_combat(t)
	# Npc::hit: cios gracza w nieświadomy cel (poza walką, bez zauważenia) × fCombatCriticalStrikeMult;
	# projectileHit: nieświadomy cel × fCombatKODamageMult; niezaczarowana strzała zostaje w ekwipunku celu
	# z szansą fProjectileThrownStoreChance
	var inv = main.interaction.inventory
	var me: Dictionary = cb.player_fighter()
	inv.add("player", {}, "synth_sword", 1)
	main.equip_item("synth_sword")
	var vv: Dictionary = cb.fighter_of(v)
	ai.stop_combat(v)
	# nieświadomość bez losowania: skradanie z umiejętnością 1000 (awarenessCheck: x ≫ 100)
	var sk19: float = float((st.skills as Array)[19])
	(st.skills as Array)[19] = 1000
	_near(main, v, 120.0)
	main.player.want_sneak = true
	for i in 120:
		await physics_frame
		if main.player_sneaking():
			break
	if true:
		cb.set_health(vv, cb.max_health(vv))
		main.player.want_sneak = true             # sterowanie gracza odświeża zamiar skradania co klatkę fizyki
		var unaware: bool = cb._unaware_of_player(me, vv)
		var h0: float = cb.health(vv)
		var r1: Dictionary = cb.melee(me, vv, 0, 1.0, 0)
		var d_crit: float = h0 - cb.health(vv)
		main.player.want_sneak = false
		cb.set_health(vv, cb.max_health(vv))
		var aware_now: bool = not cb._unaware_of_player(me, vv)
		var r2: Dictionary = cb.melee(me, vv, 0, 1.0, 0)
		var d_norm: float = cb.max_health(vv) - cb.health(vv)
		var cm: float = float(cb._gmst("fCombatCriticalStrikeMult", 4.0))
		check(unaware and aware_now and bool(r1.get("success", false)) and bool(r2.get("success", false))
			and absf(d_crit / maxf(0.001, d_norm) - cm) < 0.25,
			"trafienie krytyczne nieświadomego celu × %s (%.2f / %.2f)" % [cm, d_crit, d_norm])
	ai.stop_combat(v)
	main.unequip_slot(16)
	inv.add("player", {}, "synth_bow", 1)
	inv.add("player", {}, "synth_arrow", 5)
	main.equip_item("synth_bow")
	main.equip_item("synth_arrow")
	var gw := _ref(main, "synth_villager_f")
	var gwf: Dictionary = cb.fighter_of(gw)
	ai.stop_combat(gw)
	_near(main, gw, 120.0)
	main.player.want_sneak = true
	for i in 120:
		await physics_frame
		if main.player_sneaking():
			break
	var bow: Dictionary = cb.weapon(me)
	var arrow: Dictionary = cb.equipment(me).get(18, {})
	if true:
		cb.set_health(gwf, cb.max_health(gwf))
		main.player.want_sneak = true             # sterowanie gracza odświeża zamiar skradania co klatkę fizyki
		var unaware_g: bool = cb._unaware_of_player(me, gwf)
		cb.projectile_hit(me, gwf, bow, arrow, 1.0, 0)
		var dp_u: float = cb.max_health(gwf) - cb.health(gwf)
		main.player.want_sneak = false
		cb.set_health(gwf, cb.max_health(gwf))
		cb.projectile_hit(me, gwf, bow, arrow, 1.0, 0)
		var dp_a: float = cb.max_health(gwf) - cb.health(gwf)
		var km: float = float(cb._gmst("fCombatKODamageMult", 1.5))
		check(unaware_g and ai.in_combat(gw) and absf(dp_u / maxf(0.001, dp_a) - km) < 0.1, "strzała w nieświadomy cel × %s (%.2f / %.2f)" % [km, dp_u, dp_a])
	(st.skills as Array)[19] = sk19
	var a0: int = inv.count_of(gwf.sid, gwf.rec, "synth_arrow")
	var stored := 0
	cb.rng.seed = 12345
	for i in 200:
		cb.set_health(gwf, cb.max_health(gwf))
		if bool(cb.projectile_hit(me, gwf, bow, arrow, 0.1, 0).get("stored", false)):
			stored += 1
	var sc: float = float(cb._gmst("fProjectileThrownStoreChance", 25.0))
	check(inv.count_of(gwf.sid, gwf.rec, "synth_arrow") - a0 == stored and absf(stored / 200.0 - sc / 100.0) < 0.08,
		"strzały w ekwipunku celu: %d / 200 (szansa %s%%)" % [stored, sc])
	# applyWerewolfDamageMult: srebro × fWereWolfSilverWeaponDamageMult tylko przeciw wilkołakowi (NPC i gracz)
	var silver := {"id": "x", "rec": {"silver": true}}
	var wm: float = float(cb._gmst("fWereWolfSilverWeaponDamageMult", 2.0))
	var vvs: Dictionary = cb._actor_state(vv)
	vvs["werewolf"] = true
	check(near(cb.werewolf_damage_mult(vv, silver, 10.0), 10.0 * wm) and near(cb.werewolf_damage_mult(vv, {"id": "y", "rec": {}}, 10.0), 10.0)
		and near(cb.werewolf_damage_mult(cb.fighter_of(c), silver, 10.0), 10.0), "srebro przeciw wilkołakowi × %s, zwykła broń i stworzenie bez zmian" % wm)
	vvs.erase("werewolf")
	st["werewolf"] = true
	check(near(cb.werewolf_damage_mult(me, silver, 10.0), 10.0 * wm), "srebro przeciw graczowi-wilkołakowi")
	st.erase("werewolf")
	Engine.time_scale = 1.0
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
