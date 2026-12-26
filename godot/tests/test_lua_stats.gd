extends SceneTree
## Atrybuty, umiejętności i pogody dodane przez openmw.content (OpenMW 0.52, API 167): postać, aktorzy, okna gry, rozwój,
## efekty, zapis i odczyt – także z innym zestawem modów. Zgodność z OpenMW: tools/lua_compare/cases/customstats.json.
## godot --path godot -s res://tests/test_lua_stats.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-builtin=1 --lua-data=<godot>/tests/data/lua_stats --lua-scripts=<…>/mwgstats.omwscripts

const StatIds := preload("res://scripts/mw/mw_stat_ids.gd")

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

func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return String(l.text))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var ch = main.character
	var ix: Dictionary = main.builder.actors.records_index()
	check(ch.n_attrs() == 9 and ch.n_skills() == 31, "9 atrybutów, 31 umiejętności (%d, %d)" % [ch.n_attrs(), ch.n_skills()])
	check(ix.attributes[8] == "mwgfortune" and ix.skills[27] == "mwglore1", "indeksy po podstawowych")
	# postać: rasa, klasa, rozwój, awans
	var race: String = main.builder.actors._all("race").keys().filter(func(k): return k != "format")[0]
	var st: Dictionary = ch.build({"name": "Test", "race": race, "class": "", "birthsign": ""})
	check(st.attributes.size() == 9 and float(st.attributes[8]) == 35.0, "atrybut z rasy")
	check(st.skills.size() == 31 and float(st.skills[27]) == 20.0 and float(st.skills[28]) == 5.0, "umiejętności: 5 + premia rasy")
	main.state.player["character"] = st
	ch._ensure_progress(st)
	var req: float = ch.skill_requirement(st, 27)
	var msgs: Array = ch.use_skill(st, 27, 3, req / 4.0 + 0.01)
	check(float(st.skills[27]) == 21.0 and msgs.size() > 0, "użycie nowej umiejętności podnosi ją")
	check(int(st.skill_increases[8]) > 0, "punkty nowego atrybutu")
	# magia: Wzmocnienie nowej umiejętności, ubytek
	main.magic.pools({"kind": "player", "sid": "player"}).skills[28] = 3.0
	check(is_equal_approx(float(ch.derived(st).skills[28]), 2.0), "ubytek nowej umiejętności")
	main.magic.holder({"kind": "player", "sid": "player"}).magic_damage.skills[28] = 0.0
	# okna
	main.menu_mode.open()
	main.menu_mode._refresh_stats()
	await _frames(2)
	var tx := []
	for b in main.menu_mode._stat_boxes:
		tx.append_array(_labels(b))
	tx.append_array(_labels(main.menu_mode._stat_right))
	check("Fortune" in tx and "Lore 1" in tx and "Lore 4" in tx, "okno statystyk: nowe pozycje")
	var tip: Dictionary = main.tooltips.skill_tip(27, 40)
	check(tip.name == "Lore 1" and String(tip.attribute).ends_with("Fortune") and tip.image == "k/magic_enchant.dds" and tip.description == "Lore text",
		"podpowiedź umiejętności (%s)" % tip)
	check(main.tooltips.attribute_tip(8).name == "Fortune" and main.tooltips.attribute_tip(8).description == "Fortune helps.", "podpowiedź atrybutu")
	check(main.tooltips.skill_tip(5).name != "" and String(main.tooltips.skill_tip(5).image).begins_with("k/"), "podstawowa umiejętność bez zmian")
	var lw = main.levelup_window
	lw.open()
	await _frames(2)
	check(lw.widgets.size() == 9 and String(lw.widgets[8].button.text) == "Fortune" and String(lw.widgets[8].value.text) == "35", "okno awansu")
	var want := minf(100.0, 35.0 + ch.levelup_multiplier(st, 8))
	st.level_progress = 10
	check(ch.level_up(st, [8, 0, 1]) and float(st.attributes[8]) == want, "awans podnosi nowy atrybut")
	lw.close()
	# NPC z danych mają nowe statystyki
	var f := {}
	for n in main.get_tree().get_nodes_in_group("mw_actors"):
		f = main.combat.fighter_of(n)
		if not f.is_empty() and f.kind == "npc":
			break
	if not f.is_empty():
		check(main.combat.attributes(f).size() == 9, "NPC: 9 atrybutów")
		check(main.combat.skill(f, 30) >= 0.0, "NPC: umiejętność spoza rekordu")
	# zapis z tym samym zestawem
	var S = main.combat_stats() if main.has_method("combat_stats") else main.scripts.stats()
	S.set_base(main.combat.player_fighter(), "skills", 29, 44.0)
	main.magic.add_spell(main.combat.player_fighter(), "mwg_lore_spell")
	main.envr.wm.current = main.envr.wm.index_of_record("MwgHaze")
	main.envr.weather = main.envr.wm.NAMES[main.envr.wm.current]
	check(main.envr.wm.current == 10, "nowa pogoda (%d)" % main.envr.wm.current)
	var path: String = main.saves_dir().path_join("stats.mwsave")
	check(main.save_game(path) == "", "zapis")
	var raw: Dictionary = load("res://scripts/mw/mw_game_state.gd").read_file(path)
	check(raw.get("stat_ids", {}) == {"attributes": ["mwgfortune"], "skills": ["mwglore1", "mwglore2", "mwglore3", "mwglore4"]}, "lista w zapisie")
	S.set_base(main.combat.player_fighter(), "skills", 29, 1.0)
	main.envr.wm.current = 0
	var warn: Array = main.load_game(path)
	await _frames(5)
	st = main.player_stats()
	check(float(st.skills[29]) == 44.0 and float(st.attributes[8]) == want, "odczyt wartości (%s)" % str(warn))
	check(main.envr.wm.current == 10, "odczyt pogody dodanej skryptem")
	# inny zestaw: kolejność odwrócona, bez mwglore3 i bez atrybutu – wartości zachowane, wracają po włączeniu
	var state = main.state
	state.player["character"]["active_spells"] = [{"effects": [{"effect": 83, "skill": 28, "attribute": -1}, {"effect": 83, "skill": 29, "attribute": -1}]}]
	state.actors["x#1"] = {"skills": range(31).map(func(i): return float(i)), "magic_damage": {"skills": range(31).map(func(i): return float(i))}}
	var full: Dictionary = StatIds.current(ix)
	var part := {"skills": range(27).map(func(i): return "s%d" % i) + ["other", "mwglore2", "mwglore1"], "attributes": range(8)}
	var lost: Array = StatIds.remap(state, full, part)
	var c: Dictionary = state.player.character
	check(lost.size() == 3 and "mwglore3" in lost and "mwgfortune" in lost, "brakujące statystyki zgłoszone (%s)" % str(lost))
	check(c.skills.size() == 30 and float(c.skills[27]) == 0.0 and float(c.skills[29]) == 21.0, "przełożone indeksy")
	check(c.attributes.size() == 8 and float(c.lost_stats.mwgfortune.attributes) == want, "atrybut zachowany w zapisie")
	check(int(c.active_spells[0].effects[0].skill) == 28 and int(c.active_spells[0].effects[1].skill) == -1
		and c.active_spells[0].effects[1].lost_skill == "mwglore3", "efekty czarów")
	check(float(state.actors["x#1"].magic_damage.skills[29]) == 27.0, "ubytki aktora")
	StatIds.remap(state, StatIds.current(part), ix)
	c = state.player.character
	check(float(c.skills[29]) == 44.0 and float(c.skills[27]) == 21.0 and float(c.attributes[8]) == want and (c.lost_stats as Dictionary).keys() == ["other"],
		"po ponownym włączeniu moda wartości wracają (%s)" % str([c.skills.slice(27), c.attributes.slice(8), c.get("lost_stats")]))
	check(int(c.active_spells[0].effects[1].skill) == 29 and float(state.actors["x#1"].skills[30]) == 30.0, "efekty i aktorzy wracają")
	c.active_spells = []
	# zapis sprzed 0.52 (bez stat_ids): nowe statystyki od zera
	raw.erase("stat_ids")
	raw.player.character.attributes = raw.player.character.attributes.slice(0, 8)
	raw.player.character.skills = raw.player.character.skills.slice(0, 27)
	for k in ["skill_progress", "skill_increases", "magic_damage", "mod_adjust"]:
		raw.player.character.erase(k)
	raw.time.weather.erase("ids")
	raw.time.weather.current = 3
	raw.time.weather.name = "overcast"
	load("res://scripts/mw/mw_game_state.gd").write_file(path, raw)
	main.load_game(path)
	await _frames(5)
	st = main.player_stats()
	ch._ensure_progress(st)
	check(ch.derived(st).skills.size() == 31 and float(ch.derived(st).skills[30]) == 0.0 and st.skill_progress.size() == 31, "stary zapis bez dodanych statystyk")
	main.menu_mode._refresh_stats()
	print("RESULT ", JSON.stringify({"test": "lua_stats", "checks": checks, "failures": failures}))
	main.quit_game() if main.has_method("quit_game") else quit(0 if failures.is_empty() else 1)
	await _frames(3)
	quit(0 if failures.is_empty() else 1)
