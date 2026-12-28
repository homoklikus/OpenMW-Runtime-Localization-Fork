extends SceneTree
## Etap 7c: walka – zakładanie broni, szansa trafienia (getHitChance), obrażenia broni (siła, stan broni),
## pancerz (bez pancerza), zużycie broni, chybienie, walka wręcz w kondycję, trafienie gracza, śmierć
## (licznik zabitych, OnDeath, ciało do przeszukania), łuk i strzały (lot pocisku), zapis stanu aktorów.
## godot --headless --path godot -s res://tests/test_combat.gd -- --data=WYNIKI(aktorzy) --scripts=0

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

static func near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var _pc0: Dictionary = main.player_stats(); var _pc: Dictionary = main.character.build(main.default_choice()); _pc["equipment"] = _pc0.get("equipment", {}); main.state.player["character"] = _pc   # postać po kreatorze (buildPlayer z rasą i klasą) – testy formuł zależnych od umiejętności klasy
	var cb = main.combat
	var inv = main.interaction.inventory
	inv.add("player", {}, "synth_sword", 1)
	check(main.equip_item("synth_sword") == "" and main.equipped_slot_of("synth_sword") == 16, "miecz w prawej ręce")
	var me: Dictionary = cb.player_fighter()
	var w: Dictionary = cb.weapon(me)
	check(not w.is_empty() and cb.weapon_skill(w) == 5, "broń: długie ostrze")
	var v := _ref(main, "synth_villager")
	var vic: Dictionary = cb.fighter_of(v)
	check(near(cb.max_health(vic), 46.0), "zdrowie NPC z autoobliczania 40 + 3 × 2 = 46 (%s)" % cb.max_health(vic))
	# szansa: (45 + 40/5 + 40/10) × 1,25 − (40/5 + 40/10) × 1,25 = 71,25 − 15 → 56
	check(cb.hit_chance(me, vic, cb.skill(me, 5)) == 56.0, "szansa trafienia 56 (%s)" % cb.hit_chance(me, vic, cb.skill(me, 5)))
	# obrażenia: cięcie 2..8 przy sile 1 → 8 × (0,5 + 50 × 0,1 × 0,1) = 8
	check(near(cb.weapon_damage(me, w, 0, 1.0), 8.0), "obrażenia broni (%s)" % cb.weapon_damage(me, w, 0, 1.0))
	check(near(cb.weapon_damage(me, w, 2, 0.5), 2.5), "pchnięcie 1..4 przy sile 0,5 → 2,5")
	# pancerz NPC: bez pancerza 5 → (0,1 × 5) × (0,065 × 5) = 0,1625
	check(near(cb.armor_rating(vic), 0.1625, 0.0001), "ocena pancerza bez zbroi (%s)" % cb.armor_rating(vic))
	var f0: float = cb.fatigue(me)
	cb.test_roll = 50                                        # stały rzut (miejsce pancerza, powalenie)
	var r: Dictionary = cb.melee(me, vic, 0, 1.0, 0)
	var expect := 8.0 * 8.0 / (8.0 + 0.1625)
	check(bool(r.success) and near(cb.health(vic), 46.0 - expect), "trafienie: zdrowie 46 − %.2f (%s)" % [expect, cb.health(vic)])
	check(near(cb.fatigue(me), f0 - (2.0 + 10.0 * 1.0 * 0.25)), "kondycja za atak: 2 + waga 10 × 0,25 (%s)" % (f0 - cb.fatigue(me)))
	check(near(cb.item_health(cb.weapon(me)), 299.0), "stan miecza 300 → 299")
	check(float(main.player_stats().skill_progress[5]) > 0.0, "postęp długich ostrzy za trafienie")
	var hv: float = cb.health(vic)
	check(not bool(cb.melee(me, vic, 0, 1.0, 99).success) and near(cb.health(vic), hv), "rzut 99 – chybienie")
	# wręcz: w kondycję (5 × (0,1 + 0,4 × 1) = 2,5)
	main.unequip_slot(16)
	var fv: float = cb.fatigue(vic)
	var r2: Dictionary = cb.melee(me, vic, 0, 1.0, 0)
	check(bool(r2.success) and not bool(r2.health) and near(fv - cb.fatigue(vic), 2.5) and near(cb.health(vic), hv), "walka wręcz – kondycja (%s)" % [r2])
	# trafienie gracza (bez pancerza, przez NPC)
	var hp0: float = cb.health(me)
	cb.on_hit(me, vic, {"health": 10.0}, true)
	check(cb.health(me) < hp0 and cb.health(me) > hp0 - 10.0, "gracz traci zdrowie (pancerz zmniejsza: %s)" % (hp0 - cb.health(me)))
	# śmierć
	main.equip_item("synth_sword")
	cb.set_health(vic, 1.0)
	var r3: Dictionary = cb.melee(me, vic, 0, 1.0, 0)
	check(bool(r3.victim_dead) and cb.is_dead(vic) and int(main.dialogue._ds().deaths.get("synth_villager", 0)) == 1, "śmierć NPC, licznik zabitych")
	var odc = main.scripts.Ctx.new()
	check(main.scripts._call("synth_villager", "ondeath", [], odc) == 1.0 and main.scripts._call("synth_villager", "ondeath", [], odc) == 0.0,
			"OnDeath: 1 do pierwszego odczytu, potem 0 (hasDied kasowane odczytem)")
	v = _ref(main, "synth_villager")
	check(v.get_meta("mw_dead", false), "ciało leży")
	check(main.activate(v) and main.menu_mode.visible and main.menu_mode.cont_sid == vic.sid, "przeszukanie ciała")
	var dcb: Control = main.menu_mode.windows["container"].find_child("DisposeCorpseButton", true, false)
	check(dcb != null and dcb.visible, "przy łupieniu ciała przycisk sDisposeofCorpse")
	main.menu_mode.close()
	check(not bool(cb.melee(me, vic, 0, 1.0, 0).get("success", false)), "martwego nie można trafić")
	# łuk i strzały – lot pocisku do NPC
	inv.add("player", {}, "synth_bow", 1)
	inv.add("player", {}, "synth_arrow", 5)
	main.equip_item("synth_bow")
	main.equip_item("synth_arrow")
	var g := _ref(main, "synth_villager_f")
	var gf: Dictionary = cb.fighter_of(g)
	var dmg: Dictionary = cb.projectile_hit(me, gf, cb.weapon(me), cb.equipment(me).get(18, {}), 1.0, 0)
	# łuk 1..10 + strzała 2..6 przy sile 1 = 16 × siła (1,0) × stan łuku → pancerz
	check(bool(dmg.success) and near(cb.max_health(gf) - cb.health(gf), 16.0 * 16.0 / (16.0 + 0.1625)), "łuk + strzała: 16 przed pancerzem (%s)" % [dmg])
	var hg: float = cb.health(gf)
	main.player.global_position = g.global_position + Vector3(2.0, 0.0, 0.0)
	main.player.rotation.y = PI / 2.0
	(main.player.get_node("Camera3D") as Camera3D).rotation.x = -0.25
	await physics_frame
	g.set_physics_process(false)          # NPC bez AI potrafi się zsunąć po zboczu (fizyka aktorów – etap 8)
	main.player.global_position = g.global_position + Vector3(2.0, 0.0, 0.0)
	main._attack_hold = main.ATTACK_WINDUP_SECONDS
	var shot: Dictionary = main.player_attack()
	check(bool(shot.get("shot", false)) and inv.count_of("player", {}, "synth_arrow") == 4, "strzał zużywa strzałę")
	cb.test_roll = 0
	for i in 30:
		await process_frame
		if main.projectiles.is_empty():
			break
	check(main.projectiles.is_empty() and cb.health(gf) < hg, "pocisk trafił NPC (%s → %s)" % [hg, cb.health(gf)])
	# ProjectileConvexCallback: trafienie w obiekt kolizji aktora (prostopadłościan) ponad zarysem modelu też jest
	# trafieniem – wcześniej strzała zatrzymywała się na kształcie i znikała bez obrażeń
	var cr := _ref(main, "synth_creature")
	var crf: Dictionary = cb.fighter_of(cr)
	cr.set_physics_process(false)
	var top: float = main._half_extents(cr).z * 2.0 / MWCoords.UNITS_PER_METER
	cr.set_collision_box(Vector3(0.4, top + 0.6, 0.4), Vector3(0, top + 0.6, 0))
	await physics_frame
	await physics_frame
	var hc: float = cb.health(crf)
	# Creature::evaluateHit: szansa z atrybutu „walka” (nie z umiejętności walki wręcz stworzenia = „skradanie”)
	var crr: Dictionary = crf.duplicate()
	crr.rec = (crf.rec as Dictionary).duplicate()
	crr.rec["combat"] = 60
	crr.rec["stealth"] = 5
	# Creature::hit: bez mnożnika za powalenie; dwunożne bez broni – getHandToHandDamage (kondycja, nie zdrowie)
	var kst: Dictionary = main.player_stats()
	crr.rec["attack"] = [[10, 10], [10, 10], [10, 10]]
	crr.rec["bipedal"] = false
	var r_up: Dictionary = cb.melee(crr, cb.player_fighter(), 0, 1.0, 0)
	kst["knocked_down"] = true
	var r_ko: Dictionary = cb.melee(crr, cb.player_fighter(), 0, 1.0, 0)
	kst.erase("knocked_down")
	check(bool(r_ko.get("success", false)) and float(r_ko.get("damage", 0.0)) <= float(r_up.get("damage", 0.0)) + 0.01 or bool(r_up.get("blocked", false)),
			"cios stworzenia w powalonego bez mnożnika (%s / %s)" % [r_up.get("damage"), r_ko.get("damage")])
	crr.rec["bipedal"] = true
	var ph0: float = cb.health(cb.player_fighter())
	var pf0: float = cb.fatigue(cb.player_fighter())
	var r_bi: Dictionary = cb.melee(crr, cb.player_fighter(), 0, 1.0, 0)
	check(bool(r_bi.get("blocked", false)) or cb.health(cb.player_fighter()) == ph0 and cb.fatigue(cb.player_fighter()) < pf0,
			"dwunożne stworzenie bez broni: cios w kondycję (%s)" % r_bi)
	var miss: Dictionary = cb.melee(crr, cb.player_fighter(), 0, 0.5, 100000)
	check(absf(float(miss.get("chance", -1)) - cb.hit_chance(crr, cb.player_fighter(), 60.0)) <= 2.0,
			"stworzenie bez broni trafia z „walki” (%s)" % miss.get("chance"))
	var aim: Vector3 = cr.global_position + Vector3(0, top + 0.4, 0)
	main.player.global_position = cr.global_position + Vector3(4.0, top + 0.4 - 1.6, 0.0)
	main.player.set_physics_process(false)
	await physics_frame
	var pcam := main.player.get_node("Camera3D") as Camera3D
	main.player.rotation.y = PI / 2.0
	pcam.look_at(aim, Vector3.UP)
	main._attack_hold = main.ATTACK_WINDUP_SECONDS
	var shot2: Dictionary = main.player_attack()
	for i in 30:
		await process_frame
		if main.projectiles.is_empty():
			break
	check(bool(shot2.get("shot", false)) and main.projectiles.is_empty() and cb.health(crf) < hc,
		"pocisk trafił kształt kolizji stworzenia nad modelem (%s → %s, model %.2f m)" % [hc, cb.health(crf), top])
	main.player.set_physics_process(true)
	# projectileHit bez celu (pocisk w ścianę/ziemię): łuk traci 1 punkt stanu (reduceWeaponCondition(0, false))
	var bh0: float = cb.item_health(cb.weapon(me))
	cb.projectile_miss(me, cb.weapon(me))
	check(near(bh0 - cb.item_health(cb.weapon(me)), 1.0), "pocisk w świat: łuk −1 stanu (%s → %s)" % [bh0, cb.item_health(cb.weapon(me))])
	# broń rzucana (weapon == projectile): obrażenia rzutu liczone dwa razy, bez stanu (brak HasHealth), stos zostaje
	# w ręce po rzutach
	inv.add("player", {}, "synth_dart", 5)
	main.equip_item("synth_dart")
	var dart: Dictionary = cb.weapon(me)
	cb.set_health(gf, cb.max_health(gf))
	var hd0: float = cb.health(gf)
	var rd: Dictionary = cb.projectile_hit(me, gf, dart, dart, 1.0, 0)
	var sf: float = float(cb._gmst("fDamageStrengthBase", 0.5)) + float(cb.attributes(me)[0]) * float(cb._gmst("fDamageStrengthMult", 0.1)) * 0.1
	var exp_d := 2.0 * 3.0 * sf
	check(bool(rd.get("success", false)) and near(hd0 - cb.health(gf), exp_d * exp_d / (exp_d + cb.armor_rating(gf)), 0.05),
		"broń rzucana: 2 × (1..3 przy sile 1) × siła = %.2f przed pancerzem (%s)" % [exp_d, hd0 - cb.health(gf)])
	check(near(cb.item_health(cb.weapon(me)), 50.0) and String(cb.weapon(me).get("id", "")) == "synth_dart", "broń rzucana bez zużycia stanu (%s)" % [cb.weapon(me).get("id")])
	main.weapon_drawn = true
	for k in 3:
		main._attack_hold = main.ATTACK_WINDUP_SECONDS
		main.player_attack()
		for i in 5:
			await process_frame
	check(inv.count_of("player", {}, "synth_dart") == 2 and String(cb.weapon(me).get("id", "")) == "synth_dart",
		"po 3 rzutach zostały 2 rzutki, nadal w ręce (%d, %s)" % [inv.count_of("player", {}, "synth_dart"), cb.weapon(me).get("id")])
	for i in 60:
		await process_frame
		if main.projectiles.is_empty():
			break
	# pocisk czaru: trafiony aktor dostaje także efekty obszarowe (CastSpell::inflict RT_Target), rzucający
	# w promieniu wybuchu nie (explodeSpell pomija rzucającego)
	cb.set_health(gf, cb.max_health(gf))
	var hp_me: float = cb.health(me)
	var hg0: float = cb.health(gf)
	main.player.global_position = g.global_position + Vector3(1.0, 0, 0)
	main.explode_bolt({"att": me, "bolt": [{"effect": 14, "min": 10, "max": 10, "area": 10, "duration": 1, "range": 2}],
		"source": {"id": "test_ball", "name": "Ball", "kind": "spell"}, "spell": {}}, g.global_position + Vector3(0, 1, 0), gf)
	for i in 70:                                 # strażnik stoi przy graczu – jego własne ciosy nie należą do sprawdzenia
		main.ai.clear_combat(g)
		await process_frame
	check(cb.health(gf) < hg0 and near(cb.health(me), hp_me, 0.01), "kula ognia: trafiony cel traci zdrowie (%s → %s), rzucający w promieniu nie (%s → %s)" % [hg0, cb.health(gf), hp_me, cb.health(me)])
	cb.test_roll = -1
	# zapis stanu aktorów
	var path := ProjectSettings.globalize_path("user://test_saves/walka.mwsave")
	check(main.save_game(path) == "", "zapis")
	main.state.actors = {}
	main.load_game(path)
	await _frames(3)
	var vd: Dictionary = cb.fighter_of(_ref(main, "synth_villager"))
	check(cb.is_dead(vd) and _ref(main, "synth_villager").get_meta("mw_dead", false), "odczyt: NPC martwy, ciało leży")
	# powalenie gracza (Npc::onHit): zręczność × fKnockDownMult ≤ obrażenia i rzut ≥ szansa; powalony – bez ruchu,
	# bezbronny (cios × fCombatKODamageMult), koniec po czasie powalenia
	var pst: Dictionary = main.player_stats()
	var pme: Dictionary = cb.player_fighter()
	pst.erase("knocked_down")
	cb.test_roll = 99
	cb._stagger(pme, 200.0, true)
	check(cb.knocked_down(pme), "powalenie gracza silnym ciosem")
	check(main.player_attack() .get("success", true) == false, "powalony gracz nie atakuje")
	for i in 3:
		main._update_knockdown(pst, 1.0)
	check(not cb.knocked_down(pme), "powalenie gracza mija po czasie")
	cb._stagger(pme, 1.0, true)
	check(not cb.knocked_down(pme), "słaby cios (≤ zręczność × fKnockDownMult) nie powala gracza")
	cb.test_roll = -1
	# CharacterController::update: upadek z obrażeniami większymi niż akrobatyka × kondycja powala (gracz i NPC)
	var hpf: float = cb.health(pme)
	pst["health"] = 5000.0
	main._on_player_landed(450.0 + 1.5 * cb.skill(pme, 20))
	check(not cb.knocked_down(pme) and cb.health(pme) < 5000.0, "mały upadek: obrażenia bez powalenia")
	main._on_player_landed(5000.0)
	check(cb.knocked_down(pme), "duży upadek powala gracza")
	pst.erase("knocked_down")
	pst["health"] = hpf
	var faller: Dictionary = {}
	for n in main.ai.actor_nodes():
		var ff: Dictionary = cb.fighter_of(n)
		if not cb.is_dead(ff) and String(ff.get("kind", "")) == "npc":
			faller = ff
			break
	if faller.is_empty():
		check(false, "brak żywego NPC do próby upadku")
	else:
		var hn: float = cb.health(faller)
		main._on_actor_fell(faller.node, 300.0)
		check(cb.health(faller) == hn, "upadek poniżej fFallDamageDistanceMin bez obrażeń")
		main._on_actor_fell(faller.node, 900.0)
		check(cb.health(faller) < hn, "upadek NPC zabiera zdrowie")
		cb.set_health(faller, hn)
	# ContainerWindow::onDisposeCorpseButtonClicked: weź wszystko, ciało nietrwałego aktora znika ze świata
	var vbody := _ref(main, "synth_villager")
	var vsid := String(vbody.get_meta("mw_sid", ""))
	if main.activate(vbody) and main.menu_mode.visible:
		var persistent := bool(main.menu_mode.cont_rec.get("persistent", false))
		main.menu_mode.dispose_corpse()
		await _frames(2)
		check(not main.menu_mode.visible and main.state.is_enabled(vsid) == persistent, "Dispose of Corpse: ciało usunięte (trwałe zostaje)")
	else:
		check(false, "ponowne przeszukanie ciała")
	# TGM (tryb boga): efekt ognia nie zabiera graczowi zdrowia (applyMagicEffect: !godmode)
	var pg: Dictionary = cb.player_fighter()
	pst.erase("knocked_down")
	cb.set_health(pg, cb.max_health(pg))
	main.god_mode = true
	var hgod: float = cb.health(pg)
	main.magic.inflict(pg, {}, {"id": "test_fire", "name": "Fire", "kind": "potion"}, [{"effect": 14, "min": 10, "max": 10, "duration": 1, "range": 0}])
	for i in 70:
		await process_frame
	check(near(cb.health(pg), hgod, 0.01), "TGM: ogień nie rani gracza (%s → %s)" % [hgod, cb.health(pg)])
	main.god_mode = false
	# śmierć gracza od ciosu NPC kończy grę (Actors::killDeadActors → StateManager::endGame); wcześniej is_dead(gracz)
	# wynikało ze zdrowia i ścieżka „zdrowie ≤ 0 i nie martwy” nigdy nie wywoływała śmierci gracza
	var pkill: Dictionary = cb.player_fighter()
	pst.erase("knocked_down")
	var gw := _ref(main, "synth_villager_f")
	cb.on_hit(pkill, cb.fighter_of(gw), {"health": 100000.0}, true)
	await _frames(3)
	check(main.game_state == "ended", "śmierć gracza od ciosu kończy grę (%s)" % main.game_state)
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
