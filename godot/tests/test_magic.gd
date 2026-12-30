extends SceneTree
## Etap 7d: magia – szansa i koszt zaklęć, rzucanie (magia, postęp umiejętności), efekty ciągłe i jednorazowe,
## dotyk i pocisk, odporność, moce raz na dobę, mikstury, składniki, alchemia (aparaty, wartość, rekord
## dynamiczny), przedmioty zaklęte (użycie, ładunek, ładowanie, zwój, stały efekt, przy uderzeniu), pułapka dusz,
## zaklinanie (koszty narastające, szansa, nowy przedmiot), zapis v5 (rekordy utworzone w grze).
## godot --headless --path godot -s res://tests/test_magic.gd -- --data=WYNIKI(aktorzy) --scripts=0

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
	var mg = main.magic
	var cb = main.combat
	var inv = main.interaction.inventory
	var st: Dictionary = main.player_stats()
	var me: Dictionary = cb.player_fighter()
	st.attributes = [40.0, 40.0, 40.0, 40.0, 40.0, 40.0, 40.0, 40.0]
	for i in 27:
		st.skills[i] = 50.0
	st.skills[15] = 10.0                                   # przywracanie
	st.health_base = 100.0
	st.health = 10.0
	var d: Dictionary = main.character.derived(st)
	st.fatigue = d.fatigue.modified
	st.magicka = 50.0
	for s in ["synth_heal", "synth_touch", "synth_soultrap", "synth_open", "synth_strength", "synth_bolt"]:
		st.spells.append(s)
	mg.test_roll = 99                                     # odporność: rzut 99 – bez częściowego oporu
	check(near(float(main.character.derived(st).attributes[7]), 40.0), "szczęście 40")
	# koszt i szansa: przywracanie 10 → 2×10 − 1 + 0,2×40 + 0,1×40 = 31 × 1,25 = 38,75
	var heal: Dictionary = mg.records.record("spell", "synth_heal")
	check(mg.spell_cost(heal) == 1, "koszt leczenia 5 pkt × 4 s = 1 (%d)" % mg.spell_cost(heal))
	check(near(mg.spell_chance(heal, me), 38.75), "szansa 38,75 (%s)" % mg.spell_chance(heal, me))
	var r: Dictionary = mg.cast_spell(me, "synth_heal", {}, 39)
	check(not bool(r.success) and near(float(st.magicka), 49.0), "rzut 39 ≥ 38,75 – porażka, magia pobrana")
	r = mg.cast_spell(me, "synth_heal", {}, 38)
	check(bool(r.success) and near(float(st.magicka), 48.0), "rzut 38 – sukces")
	check(float(st.get("skill_progress", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])[15]) > 0.0, "postęp przywracania za rzucenie")
	check(mg.active(me).size() == 1 and near(float(st.health), 10.0), "efekt ciągły – nic w chwili rzucenia")
	mg.tick(me, 1.0)
	check(near(float(st.health), 15.0), "1 s: +5 zdrowia (%s)" % st.health)
	mg.tick(me, 10.0)
	check(near(float(st.health), 30.0) and mg.active(me).is_empty(), "razem 5 × 4 s = +20, czar wygasł (%s)" % st.health)
	# dotyk: obrażenia 10 (natychmiast), odporność na magię 0
	var vic: Dictionary = cb.fighter_of(_ref(main, "synth_villager"))
	var h0: float = cb.health(vic)
	r = mg.cast_spell(me, "synth_touch", vic, 0)
	check(bool(r.success) and near(cb.health(vic), h0 - 10.0) and bool(main.state.actors[vic.sid].get("attacked", false)), "dotyk: −10 zdrowia NPC, NPC zaatakowany")
	# pocisk ognia 10..20 (losowanie: min), czas 1 s
	var bolt: Dictionary = mg.records.record("spell", "synth_bolt")
	check(mg.spell_cost(bolt) == 6, "koszt pocisku: 15 × 0,1 × 5 × 0,5 × 1,5 = 5,625 → 6")
	r = mg.cast_spell(me, "synth_bolt", {}, 0)
	check(bool(r.success) and (r.bolt as Array).size() == 1, "pocisk: efekty „cel” do wystrzelenia")
	mg.test_magnitude = 0
	mg.bolt_hit(me, vic, r.source, r.bolt, r.spell)
	mg.tick(vic, 1.0)
	check(near(cb.health(vic), h0 - 20.0), "ogień 10 × 1 s (%s)" % (h0 - cb.health(vic)))
	# odporność na ogień 50 → mnożnik 0,5
	mg.inflict(vic, {}, {"id": "t", "name": "t", "kind": "potion"}, [{"effect": 90, "min": 50, "max": 50, "duration": 30}])
	check(near(mg.effect_resistance(14, vic, me, bolt, 99), 50.0), "odporność na ogień 50 (%s)" % mg.effect_resistance(14, vic, me, bolt, 99))
	# wzmocnienie siły NPC (atrybuty NPC z efektami)
	var s0: float = float(cb.attributes(vic)[0])
	mg.inflict(vic, {}, {"id": "t2", "name": "t2", "kind": "potion"}, [{"effect": 79, "attribute": 0, "min": 10, "max": 10, "duration": 5}])
	check(near(float(cb.attributes(vic)[0]), s0 + 10.0), "NPC: siła +10")
	mg.tick(vic, 6.0)
	check(near(float(cb.attributes(vic)[0]), s0), "po wygaśnięciu siła wraca")
	# zmiana maksimum kondycji zachowuje stosunek (setAttribute): pełna kondycja zostaje pełna
	var fm0: float = main.character.derived(st).fatigue.modified
	st.fatigue = fm0
	mg.inflict(me, {}, {"id": "agi", "name": "agi", "kind": "potion"}, [{"effect": 79, "attribute": 3, "min": 20, "max": 20, "duration": 1}])
	check(near(float(st.fatigue), fm0 + 20.0), "kondycja rośnie z maksimum (%s)" % st.fatigue)
	mg.tick(me, 2.0)
	check(near(float(st.fatigue), fm0), "po wygaśnięciu – z powrotem do maksimum (%s)" % st.fatigue)
	# kilka efektów w jednym czarze: kondycja przeliczana po każdym, w kolejności (szał orka: +200 kondycji, potem wyssana zręczność)
	var all: Dictionary = mg.records._records["magiceffect"]
	all["82"] = mg.effect(79).duplicate()
	for drain_first in [false, true]:
		var mx0: float = cb.max_fatigue(vic)
		var ag0: float = float(cb.attributes(vic)[3])
		main.state.actors[vic.sid].erase("_max_fatigue")
		main.state.actors[vic.sid]["fatigue"] = mx0
		var fx2 := [{"effect": 82, "min": 200, "max": 200, "duration": 5}, {"effect": 17, "attribute": 3, "min": 10, "max": 10, "duration": 5}]
		if drain_first:
			fx2.reverse()
		mg.inflict(vic, {}, {"id": "orc", "name": "orc", "kind": "potion"}, fx2)
		var mx1 := mx0 - minf(ag0, 10.0)
		var want: float = mx1 + 200.0 if drain_first else (mx0 + 200.0) * mx1 / mx0
		check(near(float(cb.fatigue(vic)), want), "kondycja po szale, wysysanie %s: %s (oczekiwane %s)" % ["najpierw" if drain_first else "potem", cb.fatigue(vic), want])
		mg.tick(vic, 6.0)
	all.erase("82")
	# moc raz na dobę
	r = mg.cast_spell(me, "synth_power", {}, 0)
	check(bool(r.success), "moc – użycie")
	r = mg.cast_spell(me, "synth_power", {}, 0)
	check(not bool(r.success) and not mg.can_use_power(me, "synth_power"), "moc – drugi raz tego dnia nie")
	main.envr.advance(25.0)
	check(mg.can_use_power(me, "synth_power"), "moc po 24 h znów dostępna")
	# mikstura: +10 zdrowia/s × 2 s, siła +10 × 5 s
	inv.add("player", {}, "synth_potion", 1)
	st.health = 10.0
	var str0: float = float(main.character.derived(st).attributes[0])
	check(bool(mg.drink(me, "synth_potion").success) and inv.count_of("player", {}, "synth_potion") == 0, "wypicie mikstury")
	check(near(float(main.character.derived(st).attributes[0]), str0 + 10.0), "mikstura: siła +10 od razu")
	mg.tick(me, 1.0)
	mg.tick(me, 5.0)
	check(near(float(st.health), 30.0) and near(float(main.character.derived(st).attributes[0]), str0), "mikstura: +20 zdrowia, siła wróciła (%s)" % st.health)
	# składnik: x = (50 + 8 + 4) × 1,25 = 77,5; rzut 40 → czas 10 s, wielkość ⌊0,05 × 10 / 0,1⌋ = 5
	inv.add("player", {}, "synth_ing_a", 3)
	var ie: Dictionary = mg.ingredient_effect(me, mg.records.record("ingredient", "synth_ing_a"), 40)
	check(int(ie.get("effect", -1)) == 75 and int(ie.duration) == 10 and int(ie.min) == 5, "efekt składnika (%s)" % [ie])
	check(mg.ingredient_effect(me, mg.records.record("ingredient", "synth_ing_a"), 90).is_empty(), "rzut 90 > x – bez efektu")
	var er: Dictionary = mg.eat(me, "synth_ing_a", 40)
	check(bool(er.success) and inv.count_of("player", {}, "synth_ing_a") == 2 and float(st.skill_progress[16]) > 0.0, "zjedzenie: składnik zużyty, postęp alchemii")
	# alchemia: czynnik 50 + 4 + 4 = 58; × moździerz 1,0 × 0,5 = 29; wartość 58;
	# wielkość 29/1,5 + retorta 0,5 = 19,83 → 20; czas 29/0,5 + 0,5 = 58,5 → 59
	for a in ["synth_mortar", "synth_retort", "synth_alembic"]:
		inv.add("player", {}, a, 1)
	inv.add("player", {}, "synth_ing_b", 3)
	inv.add("player", {}, "synth_ing_c", 1)
	var ar: Dictionary = mg.alchemy_result(me, ["synth_ing_a", "synth_ing_b"])
	check(int(ar.value) == 58 and (ar.effects as Array).size() == 1, "alchemia: wartość 58, 1 wspólny efekt (%s)" % [ar])
	var pe: Dictionary = (ar.effects as Array)[0] if not (ar.effects as Array).is_empty() else {}
	check(int(pe.get("effect", -1)) == 75 and int(pe.get("min", 0)) == 20 and int(pe.get("duration", 0)) == 59, "alchemia: leczenie 20 pkt × 59 s (%s)" % [pe])
	var ar2: Dictionary = mg.alchemy_result(me, ["synth_ing_a", "synth_ing_c"])
	check(not (ar2.effects as Array).is_empty() and int(ar2.effects[0].effect) == 79 and int(ar2.effects[0].attribute) == 0, "wspólne wzmocnienie siły (atrybut 0)")
	var br: Dictionary = mg.brew(me, ["synth_ing_a", "synth_ing_b"], "Moja mikstura", 0)
	var pid := String(br.get("potion", ""))
	check(br.result == "success" and inv.count_of("player", {}, pid) == 1 and inv.count_of("player", {}, "synth_ing_a") == 1, "mikstura stworzona, składniki zużyte (%s)" % [br])
	var prec: Dictionary = inv.item(pid).get("rec", {})
	check(String(prec.get("name", "")) == "Moja mikstura" and int(prec.get("value", 0)) == 58 and near(float(prec.get("weight", 0)), 0.75), "rekord mikstury: nazwa, wartość, waga średnia")
	check(float(st.skill_progress[16]) > 0.0 and not main.db.get_object(pid).is_empty(), "postęp alchemii; obiekt do położenia w świecie")
	var br2: Dictionary = mg.brew(me, ["synth_ing_a", "synth_ing_b"], "Moja mikstura", 0)
	check(String(br2.get("potion", "")) == pid and inv.count_of("player", {}, pid) == 2, "ta sama mikstura – ten sam rekord")
	# b + c bez wspólnych efektów: Alchemy::getReadyStatus → Result_NoEffects (składniki przepadają, sNotifyMessage8)
	check(mg.brew(me, ["synth_ing_b", "synth_ing_c"], "X", 99).result == "no_effects" and inv.count_of("player", {}, "synth_ing_c") == 0, "bez wspólnych efektów – składniki przepadają")
	inv.add("player", {}, "synth_ing_a", 1)
	inv.add("player", {}, "synth_ing_b", 1)
	var nb: int = inv.count_of("player", {}, "synth_ing_b")
	check(mg.brew(me, ["synth_ing_a", "synth_ing_b"], "X", 99).result == "failure" and inv.count_of("player", {}, "synth_ing_b") == nb - 1, "porażka (rzut 99 > czynnik) – składniki przepadają")
	# przedmiot zaklęty po użyciu: koszt 5 − 5/100 × (50 − 10) = 3; ładunek 50 → 47; ładowanie 0,05/s
	inv.add("player", {}, "synth_ring", 1)
	r = mg.use_item(me, "synth_ring")
	var ring_en: Dictionary = mg.item_enchantment(inv.item("synth_ring"))
	check(bool(r.success) and near(mg.item_charge(me, "synth_ring", ring_en), 47.0), "pierścień: ładunek 50 − 3 (%s)" % mg.item_charge(me, "synth_ring", ring_en))
	check(float(st.skill_progress[9]) > 0.0, "postęp zaklinania za użycie")
	mg.recharge(st, 20.0)
	check(near(mg.item_charge(me, "synth_ring", ring_en), 48.0), "ładowanie 20 s × 0,05")
	# Actors::rest / World::advanceTime: 0,1 h gry = 360 s / skala czasu 30 = 12 s → +0,6 (nie 360 s × 0,05)
	main.rest_actors(0.1, false)
	check(near(mg.item_charge(me, "synth_ring", ring_en), 48.6), "odpoczynek: ładowanie w czasie rzeczywistym (godziny × 3600 / skala czasu) (%s)" % mg.item_charge(me, "synth_ring", ring_en))
	inv.add("player", {}, "synth_scroll", 1)
	st.health = 10.0
	r = mg.use_item(me, "synth_scroll")
	check(bool(r.success) and inv.count_of("player", {}, "synth_scroll") == 0 and near(float(st.health), 40.0), "zwój: zużyty, +30 zdrowia")
	# stały efekt: amulet zręczność +10
	inv.add("player", {}, "synth_amulet", 1)
	var ag0: float = float(main.character.derived(st).attributes[3])
	main.equip_item("synth_amulet")
	check(near(float(main.character.derived(st).attributes[3]), ag0 + 10.0), "amulet: zręczność +10")
	main.unequip_slot(main.equipped_slot_of("synth_amulet"))
	check(near(float(main.character.derived(st).attributes[3]), ag0), "zdjęty amulet – bez efektu")
	# przy uderzeniu: −5 zdrowia (dotyk), ładunek 100 − (10 − 4) = 94
	inv.add("player", {}, "synth_dagger_fire", 1)
	main.equip_item("synth_dagger_fire")
	cb.test_roll = 50
	var mr: Dictionary = cb.melee(me, vic, 0, 1.0, 0)
	var den: Dictionary = mg.item_enchantment(inv.item("synth_dagger_fire"))
	check(bool(mr.success) and bool(mr.get("enchanted", false)) and near(mg.item_charge(me, "synth_dagger_fire", den), 94.0), "zaklęcie przy uderzeniu (%s)" % [mr])
	cb.test_roll = -1
	main.unequip_slot(16)
	# pułapka dusz: stworzenie (dusza 5) → kamień o pojemności 20 × 3
	inv.add("player", {}, "misc_soulgem_synth", 1)
	var cr: Dictionary = cb.fighter_of(_ref(main, "synth_creature"))
	r = mg.cast_spell(me, "synth_soultrap", cr, 0)
	check(bool(r.success) and mg.magnitude_of(cr, 58) > 0.0, "pułapka dusz na stworzeniu")
	cb.set_health(cr, 0.0)
	main.on_actor_died(cr, me)
	var gem := "misc_soulgem_synth@synth_creature"
	check(inv.count_of("player", {}, gem) == 1 and inv.count_of("player", {}, "misc_soulgem_synth") == 0 and mg.gem_charge(gem) == 5, "dusza w kamieniu (ładunek 5)")
	check(main.interaction.item_name("misc", gem, inv.item(gem).rec).contains("("), "nazwa kamienia z duszą")
	# GetItemCount po RefId (ContainerStore::count): kamień z duszą liczony jako ten sam przedmiot co pusty
	var vctx = main.scripts.Ctx.new()
	vctx.scr = "console"
	var gic = main.scripts._call("player", "getitemcount", [["str", "misc_soulgem_synth"]], vctx)
	check(float(gic) == 1.0, "GetItemCount liczy kamień z duszą (%s)" % [gic])
	# warunek Item w rozmowie (filter.cpp Function_Item → ContainerStore::count): tak samo
	check(main.dialogue._select_int({"func": "item", "name": "misc_soulgem_synth"}, {}) == 1, "warunek rozmowy liczy kamień z duszą")
	# stos założonego egzemplarza („#s:N”) bez zwykłego obok – jedna sztuka, nie dwie
	inv.add("player", {}, "synth_dagger_fire#s:7", 1)
	var plain: int = inv.count_of("player", {}, "synth_dagger_fire")
	var others := 0
	for e in inv.contents("player", {}):
		if inv.base_id(String(e.id)) == "synth_dagger_fire":
			others += int(e.count)
	gic = main.scripts._call("player", "getitemcount", [["str", "synth_dagger_fire"]], vctx)
	check(int(gic) == others and plain >= 1, "GetItemCount liczy każdy stos raz (%s z %d)" % [gic, others])
	inv.remove("player", {}, "synth_dagger_fire#s:7", 1)
	# zaklinanie: ((5+5) × 10 + 1) × 1 × 0,5 × 0,05 = 2,525; szansa (50 − 7,575 + 8 + 4) × 1,25 = 68
	st.fatigue = main.character.derived(st).fatigue.modified
	var fx := [{"effect": 75, "skill": -1, "attribute": -1, "range": 0, "area": 0, "duration": 10, "min": 5, "max": 5}]
	check(near(mg.enchant_points(fx, 2), 2.525, 0.001) and mg.enchant_cast_cost(fx, 2) == 2, "punkty zaklęcia 2,525, koszt 2")
	check(near(mg.enchant_points(fx + fx, 2), 7.575, 0.001), "koszty narastające: 2,525 + 5,05")
	check(mg.enchant_chance(me, fx, 2) == 68, "szansa zaklinania 68 (%d)" % mg.enchant_chance(me, fx, 2))
	inv.add("player", {}, "synth_plain_ring", 1)
	var rst := {"item": "synth_plain_ring", "gem": gem, "cast": 0, "effects": fx, "self": true}
	rst.cast = mg.ench_next_cast_style(rst)
	var c1 := int(rst.cast)
	rst.cast = mg.ench_next_cast_style(rst)
	check(c1 == 2 and int(rst.cast) == 2, "pierścień: nextCastStyle → „po użyciu”, słaba dusza – bez stałego (%d, %d)" % [c1, rst.cast])
	check(mg.max_enchant_value(inv.item("synth_plain_ring")) == 50, "pojemność 500 × 0,1")
	var en: Dictionary = mg.enchant(me, "synth_plain_ring", gem, fx, 2, "Mój pierścień", {}, 0)
	var nid := String(en.get("item", ""))
	var nit: Dictionary = inv.item(nid)
	check(bool(en.success) and inv.count_of("player", {}, nid) == 1 and inv.count_of("player", {}, "synth_plain_ring") == 0
		and inv.count_of("player", {}, gem) == 0, "zaklęty pierścień: nowy przedmiot, stary i kamień zużyte (%s)" % [en])
	var nen: Dictionary = mg.item_enchantment(nit)
	check(String(nit.rec.get("name", "")) == "Mój pierścień" and int(nen.get("charge", 0)) == 5 and int(nen.get("cost", 0)) == 2, "rekord: nazwa, ładunek 5, koszt 2")
	r = mg.use_item(me, nid)
	check(bool(r.success) and near(mg.item_charge(me, nid, nen), 4.0), "użycie: koszt 2 − 2/100 × 40 = 1,2 → 1")
	check(not bool(mg.enchant(me, nid, gem, fx, 2, "X", {}, 0).success), "bez kamienia/z zaklętym – odmowa")
	# okna (dym): magia, alchemia, zaklinanie
	inv.add("player", {}, "synth_ing_b", 1)
	main.alchemy_window.open()
	check(main.alchemy_window.visible and main.alchemy_window.tools.has(0), "okno alchemii (AlchemyWindow, moździerz)")
	main.alchemy_window.close()
	inv.add("player", {}, "misc_soulgem_synth@synth_creature", 1)
	main.enchanting_window.open_for({}, "misc_soulgem_synth@synth_creature")
	check(main.enchanting_window.visible and main.enchanting_window.editor.known.size() >= 2, "okno zaklinania (EnchantingDialog): znane efekty")
	main.enchanting_window.close()
	inv.remove("player", {}, "misc_soulgem_synth@synth_creature", 1)
	# rzucenie przez gracza (wybrana magia)
	main.select_magic("spell", "synth_heal")
	st.magicka = 20.0
	r = main.player_cast(0)
	check(bool(r.get("success", false)) and near(float(st.magicka), 19.0), "player_cast: zaklęcie wybrane")
	# zapis v5: rekordy utworzone w grze, działające czary
	mg.inflict(me, me, {"id": "zz", "name": "zz", "kind": "spell"}, [{"effect": 79, "attribute": 0, "min": 5, "max": 5, "duration": 100}])
	var path := ProjectSettings.globalize_path("user://test_saves/magia.mwsave")
	check(main.save_game(path) == "", "zapis")
	main.state.created = {}
	main.load_game(path)
	await _frames(3)
	check(not inv.item(pid).is_empty() and not inv.item(nid).is_empty() and String(inv.item(nid).rec.get("enchant", "")) != "", "odczyt: mikstura i pierścień z zapisu")
	check(mg.active(cb.player_fighter()).size() >= 1, "odczyt: działające czary gracza")
	# Pochłonięcie umiejętności (AbsorbSkill): cel −wielkość (uszkodzenie), rzucający +modyfikator; po wygaśnięciu
	# removeMagicEffect przywraca cel i cofa modyfikator rzucającego
	var vic2: Dictionary = cb.fighter_of(_ref(main, "synth_villager"))
	var me2: Dictionary = cb.player_fighter()
	var sk_c0 := float(cb.skill(me2, 25))
	var sk_v0 := float(cb.skill(vic2, 25))
	mg.inflict(vic2, me2, {"id": "abs_sk", "name": "abs", "kind": "spell"},
		[{"effect": 89, "skill": 25, "attribute": -1, "range": 1, "min": 10, "max": 10, "duration": 3}])
	check(near(float(cb.skill(vic2, 25)), maxf(0.0, sk_v0 - 10.0)), "pochłonięcie umiejętności: cel −10 (nie poniżej 0) (%s → %s)" % [sk_v0, cb.skill(vic2, 25)])
	check(near(float(cb.skill(me2, 25)), sk_c0 + 10.0), "pochłonięcie umiejętności: rzucający +10 (%s → %s)" % [sk_c0, cb.skill(me2, 25)])
	for i in 5:
		mg.tick(vic2, 1.0)
	check(near(float(cb.skill(vic2, 25)), sk_v0), "pochłonięcie umiejętności: cel przywrócony po wygaśnięciu (%s)" % cb.skill(vic2, 25))
	check(near(float(cb.skill(me2, 25)), sk_c0), "pochłonięcie umiejętności: rzucający bez premii po wygaśnięciu (%s)" % cb.skill(me2, 25))
	# purgeSpellEffects: śmierć rzucającego usuwa jego czary z innych aktorów (Pochłanianie wraca od razu)
	mg.inflict(me2, vic2, {"id": "abs_sk2", "name": "abs2", "kind": "spell"},
		[{"effect": 89, "skill": 25, "attribute": -1, "range": 1, "min": 10, "max": 10, "duration": 30}])
	check(near(float(cb.skill(me2, 25)), maxf(0.0, sk_c0 - 10.0)), "pochłonięcie przez NPC: gracz −10 (%s)" % cb.skill(me2, 25))
	mg.purge_caster(String(vic2.sid))
	check(near(float(cb.skill(me2, 25)), sk_c0), "purge_caster: umiejętność gracza wraca od razu (%s)" % cb.skill(me2, 25))
	check(mg.active(me2).filter(func(x): return String(x.get("id", "")) == "abs_sk2").is_empty(), "purge_caster: czar usunięty z gracza")
	# Oślepienie gracza: czarna nakładka pod HUD-em (WindowManager::setBlindness), krycie = wielkość / 100
	if main.get("mw_hud") != null:
		mg.inflict(me2, me2, {"id": "blind_t", "name": "b", "kind": "spell"},
			[{"effect": 47, "skill": -1, "attribute": -1, "range": 0, "min": 60, "max": 60, "duration": 2}])
		main.mw_hud.update_blindness()
		check(main.mw_hud.blind_fader.visible and near(main.mw_hud.blind_fader.color.a, 0.6), "Oślepienie 60: nakładka 0,6 (%s)" % main.mw_hud.blind_fader.color.a)
		for i in 3:
			mg.tick(me2, 1.0)
		main.mw_hud.update_blindness()
		check(not main.mw_hud.blind_fader.visible, "Oślepienie wygasło: bez nakładki")
	# Wampiryzm: głowa wampira (NpcAnimation getVampireHead) – stałe zaklęcie z efektem 133, część ciała z flagą wampira
	var av = main.builder.actors
	av.record("bodypart", "")
	av._records["bodypart"]["t_v_head_m"] = {"id": "t_v_head_m", "race": "T_Race", "part": 0, "vampire": true, "female": false, "mesh_type": 0}
	av._records["bodypart"]["t_v_head_f"] = {"id": "t_v_head_f", "race": "T_Race", "part": 0, "vampire": true, "female": true, "mesh_type": 0}
	av.record("spell", "")
	av._records["spell"]["t_vamp_ability"] = {"id": "t_vamp_ability", "spell_type": 1, "effects": [{"effect": 133, "min": 1, "max": 1}]}
	av._records["spell"]["t_vamp_cast"] = {"id": "t_vamp_cast", "spell_type": 0, "effects": [{"effect": 133, "min": 1, "max": 1}]}
	check(String(av.vampire_head("t_race", false).get("id", "")) == "t_v_head_m", "głowa wampira: rasa i płeć (mężczyzna)")
	check(String(av.vampire_head("T_RACE", true).get("id", "")) == "t_v_head_f", "głowa wampira: kobieta")
	check(av.vampire_head("inna", false).is_empty(), "głowa wampira: brak dla innej rasy")
	check(av.is_vampire({"spells": ["t_vamp_ability"]}), "wampir: zdolność z Wampiryzmem")
	check(not av.is_vampire({"spells": ["t_vamp_cast"]}), "wampir: zwykły czar z Wampiryzmem się nie liczy")
	# diseaseContact: fDiseaseXferChance (2,5) × 100 × (1 − 0,01 × (odporność − słabość)) na 10 000
	var pl: Dictionary = cb.player_fighter()
	st = main.player_stats()                              # po odczycie zapisu – nowy słownik postaci
	var carrier := {"kind": "creature", "sid": "synth_carrier_test", "base": "x", "rec": {"spells": ["synth_disease", "synth_blight", "synth_corprus"]}}
	var _drop := func():
		for x in ["synth_disease", "synth_blight", "synth_corprus"]:
			st.spells.erase(x)
	_drop.call()
	mg.test_disease_roll = 250
	check(mg.disease_contact(pl, carrier).is_empty(), "choroba: rzut 250 ≥ 250 – bez zarażenia")
	mg.test_disease_roll = 249
	var got: Array = mg.disease_contact(pl, carrier)
	check(got.size() == 3 and "synth_disease" in st.spells, "choroba: rzut 249 < 250 – trzy choroby (%s)" % str(got))
	check(mg.disease_contact(pl, carrier).is_empty(), "choroba: już posiadanej się nie dostaje")
	_drop.call()
	check(mg.disease_contact(carrier, pl).is_empty(), "choroba: gracz nie zaraża")
	mg.test_disease_roll = 0
	mg.inflict(pl, pl, {"id": "synth_resist_disease", "name": "r", "kind": "spell"}, mg.records.record("spell", "synth_resist_disease").effects)
	check(mg.disease_contact(pl, carrier).is_empty(), "choroba: odporność 100 – szansa 0")
	mg.inflict(pl, pl, {"id": "synth_weak_disease", "name": "w", "kind": "spell"}, mg.records.record("spell", "synth_weak_disease").effects)
	mg.test_disease_roll = 9749
	check(mg.disease_contact(pl, carrier).size() == 3, "choroba: odporność 100 i słabość 3900 – szansa 9750")
	_drop.call()
	mg.test_disease_roll = 9750
	check(mg.disease_contact(pl, carrier).is_empty(), "choroba: odporność 100 i słabość 3900 – rzut 9750 bez zarażenia")
	mg.test_disease_roll = -1
	_drop.call()
	# stałe zaklęcie przedmiotu przechodzi przez odporność w chwili założenia (ActiveSpellParams bez
	# Flag_Ignore_Resistances – trik z Boots of Blinding Speed); ponowne założenie – losowanie od nowa
	st["active_spells"] = []
	mg.records._records["enchantment"]["t_blind_en"] = {"id": "t_blind_en", "type": 3, "cost": 0, "charge": 0, "effects": [
		{"effect": 47, "skill": -1, "attribute": -1, "range": 0, "area": 0, "duration": 1, "min": 100, "max": 100},
		{"effect": 79, "skill": -1, "attribute": 4, "range": 0, "area": 0, "duration": 1, "min": 200, "max": 200}]}
	var amu: Dictionary = main.interaction.inventory.item("synth_amulet")
	var old_en = amu.rec.get("enchant", "")
	amu.rec["enchant"] = "t_blind_en"
	var slots: Dictionary = st.equipment.duplicate(true)
	st.equipment = {}
	mg.effects(pl)
	st["effect_base"] = {"93": 100.0}
	main.interaction.inventory.add("player", {}, "synth_amulet", 1)
	main.equip_item("synth_amulet")
	var bm: Dictionary = mg.effects(pl)
	check(float(bm.get("47", 0.0)) == 0.0 and float(bm.get("79:4", 0.0)) == 200.0, "stałe zaklęcie przy odporności 100 – ślepota odparta, szybkość zostaje (%s)" % [st.get("item_fx")])
	st["effect_base"] = {}
	check(float(mg.effects(pl).get("47", 0.0)) == 0.0, "odporność zniknęła – ślepota dalej odparta (rozstrzygnięte przy założeniu)")
	st.equipment = {}
	mg.effects(pl)
	check(not st.has("item_fx"), "zdjęty przedmiot – wpis usunięty")
	mg.test_roll = 99
	main.equip_item("synth_amulet")
	check(float(mg.effects(pl).get("47", 0.0)) == 100.0, "ponowne założenie bez odporności – ślepota 100")
	mg.test_roll = -1
	st.equipment = slots
	amu.rec["enchant"] = old_en
	# losowe porównania z OpenMW 0.52: przywołana broń, Rozproszenie, Zamek/Otwarcie na aktorze, Urok na graczu
	mg.active(pl).clear()
	mg.test_roll = 99
	st.equipment = {}
	inv.add("player", {}, "synth_sword", 1)
	main.equip_item("synth_sword")
	mg.records.record("magiceffect", "79")
	for x in [57, 44, 120]:
		var mrec: Dictionary = mg.effect(58).duplicate()
		mrec.merge({"index": x, "harmful": false, "no_magnitude": x == 120, "non_recastable": x == 120}, true)
		mg.records._records["magiceffect"][str(x)] = mrec
	mg.records.record("gmst", "smagicbounddaggerid")
	mg.records._records["gmst"]["smagicbounddaggerid"] = {"value": "synth_cg_dagger"}
	mg.inflict(pl, {}, {"id": "bound", "name": "b", "kind": "potion"}, [{"effect": 120, "min": 1, "max": 1, "duration": 3}])
	mg.tick(pl, 0.1)
	check(main.equipped_slot_of("synth_cg_dagger") == 16 and main.weapon_drawn, "przywołana broń założona i dobyta")
	mg.tick(pl, 4.0)
	check(main.equipped_slot_of("synth_sword") == 16 and main.equipped_slot_of("synth_cg_dagger") < 0, "po wygaśnięciu wraca poprzednia broń")
	main.weapon_drawn = false
	# stworzenie bez ekwipunku (hasInventoryStore = nie): efekt nieważny, czar znika od razu; z ekwipunkiem – działa
	for fl in [0, 4]:
		var fish := {"kind": "creature", "sid": "synth_bound_%d" % fl, "base": "x", "rec": {"spells": [], "flags": fl, "health": 10}}
		mg.inflict(fish, {}, {"id": "bound", "name": "b", "kind": "enchantment"}, [{"effect": 120, "min": 1, "max": 1, "duration": 30}])
		mg.tick(fish, 0.1)
		mg.tick(fish, 0.1)
		check(mg.active(fish).is_empty() == (fl == 0), "przywołana broń, stworzenie z flagą ekwipunku %d (%s)" % [fl, mg.active(fish)])
	# podstawa kondycji i magii raz przeliczona z atrybutów nie wraca do rekordu po wygaśnięciu czaru (setAttribute)
	var queen := {"kind": "creature", "sid": "synth_recalc", "base": "x", "rec": {"spells": [], "flags": 0, "health": 10, "fatigue": 1000,
			"magicka": 300, "attributes": [50, 50, 50, 50, 50, 50, 50, 50]}}
	check(main.combat.max_fatigue(queen) == 1000.0 and mg.max_magicka(queen) == 300.0, "bez zmian – wartości z rekordu")
	mg.inflict(queen, {}, {"id": "q", "name": "q", "kind": "potion"}, [{"effect": 79, "attribute": 0, "min": 5, "max": 5, "duration": 1},
			{"effect": 79, "attribute": 1, "min": 10, "max": 10, "duration": 1}])
	mg.tick(queen, 0.1)
	var qf: Array = [main.combat.max_fatigue(queen), mg.max_magicka(queen)]
	mg.tick(queen, 2.0)
	mg.tick(queen, 0.1)
	var qm: float = float(mg._gmst("fNPCbaseMagickaMult", 2.0))
	check(qf == [205.0, 60.0 * qm] and main.combat.max_fatigue(queen) == 200.0 and mg.max_magicka(queen) == 50.0 * qm,
			"po wygaśnięciu suma atrybutów, nie rekord (%s → %s, %s)" % [qf, main.combat.max_fatigue(queen), mg.max_magicka(queen)])
	mg.active(pl).clear()
	mg.inflict(pl, {}, {"id": "synth_heal", "name": "l", "kind": "spell"}, [{"effect": 79, "attribute": 0, "min": 5, "max": 5, "duration": 30}], {"spell_type": 0})
	mg.inflict(pl, {}, {"id": "synth_spark", "name": "d", "kind": "spell"}, [{"effect": 57, "min": 100, "max": 100, "duration": 1}, {"effect": 79, "attribute": 1, "min": 5, "max": 5, "duration": 30}], {"spell_type": 0})
	mg.tick(pl, 0.1)
	mg.tick(pl, 0.1)
	check(mg.active(pl).is_empty(), "Rozproszenie usuwa całe czary, także własny (%s)" % [mg.active(pl)])
	mg.inflict(pl, {}, {"id": "ch", "name": "c", "kind": "potion"}, [{"effect": 44, "min": 10, "max": 10, "duration": 30}])
	mg.inflict(pl, {}, {"id": "op", "name": "o", "kind": "potion"}, [{"effect": 13, "min": 10, "max": 10, "duration": 30}])
	mg.tick(pl, 0.1)
	var ef: Dictionary = mg.effects(pl)
	check(float(ef.get("44", 0.0)) == 10.0 and float(ef.get("13", 0.0)) == 0.0, "Urok działa na gracza, Otwarcie na aktorze bez wielkości (%s)" % [ef])
	# stałe zaklęcie Wzmocnienie zdrowia: wartość bieżąca rośnie ponad maksimum, maksimum bez zmian (adjustDynamicStat)
	mg.active(pl).clear()
	st.equipment = {}
	mg.effects(pl)
	mg.records._records["magiceffect"]["80"] = mg.records._records["magiceffect"]["44"].duplicate()
	var aen: Dictionary = {"type": mg.ENCH_CONSTANT, "effects": [{"effect": 80, "min": 5, "max": 5, "range": 0}]}
	mg.records._records["enchantment"]["mwg_fh"] = aen
	var old2: String = String(amu.rec.get("enchant", ""))
	amu.rec["enchant"] = "mwg_fh"
	var mx0: float = float(main.character.derived(st).health.modified)
	st.health = mx0
	main.equip_item("synth_amulet")
	mg.effects(pl)
	check(near(float(st.health), mx0 + 5.0) and near(float(main.character.derived(st).health.modified), mx0), "wzmocnienie zdrowia z amuletu: %s / %s" % [st.health, main.character.derived(st).health.modified])
	st.equipment = {}
	mg.effects(pl)
	check(near(float(st.health), mx0), "po zdjęciu amuletu zdrowie wraca (%s)" % st.health)
	amu.rec["enchant"] = old2
	mg.test_roll = -1
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "unsupported": mg.unsupported}))
	quit(1 if failures.size() > 0 else 0)
