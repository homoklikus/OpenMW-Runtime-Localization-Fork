extends SceneTree
## Audyt 2026-12: odradzanie przy wejściu do komórki (CellStore::respawn, clearCorpse, Npc/Creature/Container/
## CreatureLevList::respawn) i postawienie gracza na podłożu po teleporcie wysoko nad terenem.
## godot --headless --path godot -s res://tests/test_respawn.gd -- --data=WYNIKI(aktorzy) --scripts=0

var failures: Array[String] = []
var checks := 0
var main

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

func _ref(sid: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_sid", "")) == sid and not n.get_meta("mw_disabled", false) and not n.is_queued_for_deletion():
				return n
	return null

## Ponowne wejście do komórki po h godzinach.
func _enter(key: String, h: float) -> void:
	if h > 0.0:
		main.envr.advance(h)
	main.loaded[key].free()
	main.loaded.erase(key)
	main._load(key)
	await _frames(3)

func _kill(sid: String) -> void:
	var f: Dictionary = main.combat.fighter_of(_ref(sid))
	main.on_actor_died(f, {})
	main._death_anim_finished(f)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	main.ai.enabled = false
	var st = main.state
	var recs: Dictionary = main.builder.actors._records
	var K := "ext:0,0"
	const NPC := "mwg_actors.esp#9001"
	const NPC2 := "mwg_actors.esp#9002"
	const CREA := "mwg_actors.esp#9003"
	const LEV := "mwg_actors.esp#9018"
	const BOX := "mwg_actors.esp#9005"
	main.builder.actors.record("npc", "synth_villager")["respawn"] = true
	main.builder.actors.record("npc", "synth_villager_f")["respawn"] = false
	main.builder.actors.record("npc", "synth_villager_f")["persistent"] = false
	main.builder.actors.record("creature", "synth_creature")["respawn"] = false
	main.builder.actors.record("creature", "synth_creature")["persistent"] = false
	# --- NPC z flagą „Respawns” i zwłoki bez niej
	var home: Vector3 = _ref(NPC).global_position
	_ref(NPC).global_position += Vector3(3, 0, 0)
	st.store_ref_mw(NPC, MWCoords.godot_to_mw(home + Vector3(3, 0, 0)), Vector3.ZERO)
	main.dialogue._ds().npcs[NPC] = {"talked": true}
	st.set_inventory(NPC, [{"id": "synth_sword", "count": 7}])
	for s in [NPC, NPC2, CREA]:
		_kill(s)
	check(st.actors[NPC].has("death_time"), "czas śmierci zapisany (mTimeOfDeath)")
	await _enter(K, 71.0)
	check(_ref(NPC) != null and main.combat.is_dead(main.combat.fighter_of(_ref(NPC))), "71 h: zwłoki NPC leżą")
	check(_ref(NPC2) != null and _ref(CREA) != null, "71 h: zwłoki bez odradzania leżą")
	await _enter(K, 1.5)
	var n1 := _ref(NPC)
	check(n1 != null and not main.combat.is_dead(main.combat.fighter_of(n1)), "72,5 h: NPC z flagą Respawns żyje")
	check(n1 != null and Vector2(n1.global_position.x - home.x, n1.global_position.z - home.z).length() < 0.2, "na miejscu z danych")
	check(not main.dialogue._ds().npcs.has(NPC) and not (st.has_inventory(NPC) and int(st.inventory(NPC)[0].count) == 7), "stan rozmowy i ekwipunek od nowa")
	check(_ref(NPC2) == null and _ref(CREA) == null, "zwłoki bez odradzania usunięte po fCorpseClearDelay")
	await _enter(K, 500.0)
	check(_ref(NPC2) == null, "NPC bez flagi nie wraca")
	# --- trwały aktor zostaje; usunięte ciało (sDisposeofCorpse) wraca dopiero po 72 h
	main.builder.actors.record("npc", "synth_guard")["persistent"] = true
	main.builder.actors.record("npc", "synth_guard")["respawn"] = false
	_kill("mwg_actors.esp#9004")
	_kill(NPC)
	st.delete_ref(NPC)
	await _enter(K, 10.0)
	check(_ref(NPC) == null, "usunięte ciało: po 10 h nie wraca")
	await _enter(K, 63.0)
	check(_ref(NPC) != null and not main.combat.is_dead(main.combat.fighter_of(_ref(NPC))), "usunięte ciało: po 73 h NPC wraca")
	check(_ref("mwg_actors.esp#9004") != null, "zwłoki trwałego aktora zostają")
	# --- wczytanie zapisu nie odradza (Scene::loadCell z respawn = false)
	_kill(NPC)
	main.envr.advance(100.0)
	main._no_respawn = true
	await _enter(K, 0.0)
	main._no_respawn = false
	check(main.combat.is_dead(main.combat.fighter_of(_ref(NPC))), "wczytanie zapisu: bez odradzania")
	await _enter(K, 0.0)
	check(not main.combat.is_dead(main.combat.fighter_of(_ref(NPC))), "ponowne wejście: odrodzony")
	# --- lista stworzeń: wylosowane zostaje mimo awansu; po śmierci – nowe losowanie
	var ll: Dictionary = main.builder.actors.record("leveledcreature", "synth_lev_creature")
	var old_items: Array = ll.items.duplicate(true)
	recs["creature"]["t_high"] = main.builder.actors.record("creature", "synth_creature").duplicate(true)
	recs["creature"]["t_high"]["id"] = "t_high"
	var obj: Dictionary = main.db.get_object("synth_creature").duplicate(true)
	main.db.created["t_high"] = obj
	check(String(st.respawn.lists[LEV].base) == "synth_creature" and _ref(LEV) != null, "lista: pierwsze losowanie w stanie gry")
	ll["items"] = [{"id": "synth_creature", "level": 1}, {"id": "t_high", "level": 10}]
	ll["flags"] = 0
	ll["chance_none"] = 0
	st.player["level"] = 10
	await _enter(K, 200.0)
	check(_ref(LEV) != null and String(_ref(LEV).get_meta("mw_base", "")).to_lower() == "synth_creature", "awans gracza nie zmienia żywego stworzenia")
	_kill(LEV)
	await _enter(K, 30.0)
	check(main.combat.is_dead(main.combat.fighter_of(_ref(LEV))), "30 h: zwłoki stworzenia z listy")
	await _enter(K, 45.0)
	check(String(st.respawn.lists[LEV].base) == "t_high" and int(st.respawn.lists[LEV].n) == 2 and not st.actors.get(LEV, {}).get("dead", false),
		"75 h: nowe losowanie dla poziomu 10 (%s)" % [st.respawn.lists[LEV]])
	st.delete_ref(LEV)
	await _enter(K, 0.0)
	check(int(st.respawn.lists[LEV].n) == 3 and not bool(st.refs.get(LEV, {}).get("deleted", false)), "usunięte stworzenie (liczba 0): nowe od razu")
	ll["chance_none"] = 100
	st.delete_ref(LEV)
	await _enter(K, 0.0)
	check(String(st.respawn.lists[LEV].base) == "" and _ref(LEV) != null and not _ref(LEV).has_meta("mw_actor") or _ref(LEV) == null, "szansa „brak” 100 – bez stworzenia")
	ll["chance_none"] = 0
	await _enter(K, 0.0)
	check(String(st.respawn.lists[LEV].base) == "t_high", "puste losowanie – ponowne przy każdym wejściu")
	# lista stworzeń może dać NPC (Tribunal: db_assassins)
	ll["items"] = [{"id": "synth_trader", "level": 1}]
	st.delete_ref(LEV)
	await _enter(K, 0.0)
	var ln := _ref(LEV)
	check(ln != null and ln.has_meta("mw_actor") and String(ln.get_meta("mw_base", "")).to_lower() == "synth_trader" and ln.kind == "npc",
		"lista stworzeń z NPC: postać stoi w miejscu listy")
	check(main.builder.leveled_candidates("synth_lev_creature", 10) == ["synth_trader"], "wczytywanie z wyprzedzeniem zna NPC z listy")
	ll["items"] = [{"id": "t_high", "level": 1}]
	st.delete_ref(LEV)
	await _enter(K, 0.0)
	ll["items"] = old_items
	# --- pojemniki: iMonthsToRespawn
	var chest: Dictionary = main.builder.actors.record("container", "synth_chest")
	chest["respawn"] = true
	var months := float(main.combat._gmst("iMonthsToRespawn", 3.0))
	await _enter(K, 720.0 * months + 100.0)
	st.set_inventory(BOX, [])
	await _enter(K, 100.0)
	check(st.has_inventory(BOX) and st.inventory(BOX).is_empty(), "opróżniony pojemnik: po 100 h dalej pusty")
	await _enter(K, 720.0 * months)
	check(not st.has_inventory(BOX) and int(st.respawn.gen.get(BOX, 0)) == 1, "po iMonthsToRespawn miesiącach zawartość od nowa")
	chest["respawn"] = false
	st.set_inventory(BOX, [])
	await _enter(K, 720.0 * months + 10.0)
	check(st.has_inventory(BOX), "pojemnik bez flagi: zawartość gracza zostaje")
	# --- zwłoki z danych (zdrowie 0 w rekordzie)
	const TR := "mwg_actors.esp#9009"
	const WA := "mwg_actors.esp#9016"
	for x in ["synth_trader", "synth_watchman"]:
		var rr: Dictionary = main.builder.actors.record("npc", x)
		rr["autocalc"] = false
		rr["health"] = 0.0
		rr["persistent"] = x == "synth_trader"
	st.actors.erase(TR)
	st.actors.erase(WA)
	var deaths: Dictionary = main.dialogue._ds().deaths
	await _enter(K, 0.0)
	await _frames(5)
	check(main.combat.is_dead(main.combat.fighter_of(_ref(TR))) and _ref(TR).get_meta("mw_dead", false) and int(deaths.get("synth_trader", 0)) == 0,
		"trwałe zwłoki z danych: martwy, bez licznika śmierci")
	check(main.combat.is_dead(main.combat.fighter_of(_ref(WA))) and _ref(WA).get_meta("mw_dead", false), "nietrwałe zwłoki z danych: umiera przy wczytaniu")
	await _enter(K, 80.0)
	check(_ref(TR) != null, "trwałe zwłoki z danych zostają po 80 h")
	# --- zapis gry
	var d: Dictionary = JSON.parse_string(JSON.stringify(st.to_dict({})))
	var gs = preload("res://scripts/mw/mw_game_state.gd").new()
	gs.from_dict(d)
	check(String(gs.respawn.lists[LEV].base) == String(st.respawn.lists[LEV].base) and gs.respawn.cells.has(K), "stan odradzania w zapisie")
	gs = null
	# --- teleport 1500 j. nad teren: World::adjustPosition – na podłoże, bez obrażeń
	var hp := float(main.player_stats().health)
	var p := Vector3(2300, 2400, 2600)
	main.travel({"cell_key": "", "cell_name": "", "transform": Transform3D(Basis(), MWCoords.mw_to_godot(p))})
	for i in 40:
		await physics_frame
	await _frames(20)
	var z: float = MWCoords.godot_to_mw(main.player.global_position).z
	check(z < 1500.0 and float(main.player_stats().health) == hp, "teleport wysoko: gracz na podłożu (z = %.0f), zdrowie bez zmian" % z)
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
