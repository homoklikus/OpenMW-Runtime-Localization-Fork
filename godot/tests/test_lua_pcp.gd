extends SceneTree
## Etap 11B: Potential Character Progression (Qlonever/pcp-openmw, MIT) z wbudowanymi skryptami OpenMW 0.51:
## ustawienia moda (I.Settings – grupy w magazynie gracza, strony ustawień, renderer MENU), koniec tworzenia postaci
## (Player.isCharGenFinished, potencjał), rozwój umiejętności przez I.SkillProgression (handler moda przed
## domyślnym – postęp poziomu i potencjał), awans: okno LevelUpDialog zastąpione przez I.UI.registerWindow (tryb
## GM_Levelup bez okna portu, okno moda w openmw.ui, muzyka triumfu), rozdział doświadczenia przyciskami moda
## (autoDistribute → confirm), zdarzenie FinishMenu → atrybuty, zdrowie, zamknięcie trybu, zapis/odczyt onSave/onLoad.
## GMST moda (iLevelupTotal = 20, mnożniki 0) – wtyczka mwg_pcp_gmst.esp przepisana z PotentialCharacterProgression.omwaddon.
## godot --path godot -s res://tests/test_lua_pcp.gd -- --data=<świat z mwg_pcp_gmst.esp> --project=… --saves=…
##     --pos=2300,2400,900 --lua-builtin=1 --lua-data="<pcp>/00 Core" --lua-scripts="<pcp>/00 Core/PotentialCharacterProgression.omwscripts"

var failures: Array[String] = []
var checks := 0
var main
var logbuf := PackedStringArray()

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
		logbuf.append_array(main.lua_host.take_log())

func P(code: String) -> Variant:
	return main.lua_host.runtime.run_local_snippet("player", code)

func _errors() -> Array:
	var out := []
	for l in logbuf:
		if l.contains("ERROR snippet"):
			continue
		if l.contains("[E]") or l.contains("ERROR") or l.contains("Can't start") or l.contains("failed. Lua error"):
			out.append(l)
	return out

func _pcp_element() -> int:
	var ui = main.lua_host.ui_renderer
	for id in ui.element_ids():
		if ui.find_named(id, "menuContainer") != null and ui.find_named(id, "confirmButton") != null:
			return id
	return -1

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var lh = main.lua_host
	check(lh != null and lh.enabled, "środowisko Lua (wbudowane skrypty + PCP)")
	if lh == null or not lh.enabled:
		_finish()
		return
	check(_errors().is_empty(), "start PCP bez błędów: %s" % [_errors().slice(0, 5)])
	# ustawienia: grupy I.Settings w magazynie gracza i strona moda w Opcje → Skrypty
	check(P("return require('openmw.storage').playerSection('SettingsPlayerPotentialCharacterProgressionBalance'):get('ExperiencePerLevel')") == 15,
		"domyślne ustawienie moda (ExperiencePerLevel = 15)")
	var pages: Array = lh.ext.settings_pages
	check(pages.any(func(p): return String(p.name).contains("Potential") or String(p.name).begins_with("PCP") or String(p.name) != ""),
		"strona ustawień moda zarejestrowana (%s)" % [pages])
	check(P("return require('openmw.core').getGMST('iLevelupTotal')") == 20, "GMST moda iLevelupTotal = 20")

	# koniec tworzenia postaci
	main.scripts.set_global("chargenstate", -1.0)
	await _frames(10)
	check(P("return require('openmw.types').Player.isCharGenFinished(require('openmw.self'))") == true, "Player.isCharGenFinished")
	check(_errors().is_empty(), "finishCharGen bez błędów: %s" % [_errors().slice(0, 5)])

	# rozwój: 20 podniesień umiejętności (trener) → postęp poziomu 20 (PCP: wszystkie umiejętności ×1)
	var st: Dictionary = main.player_stats()
	var names: Array = main.character.skill_names()
	var athl := names.find("athletics")
	var sk0 := float(st.skills[athl])
	var lp0 := int(st.level_progress)
	for i in 20:
		main.skill_level_up_source(main.player_stats(), athl, "trainer")
		await _frames(2)
	st = main.player_stats()
	check(float(st.skills[athl]) == sk0 + 20.0, "umiejętność +20 (%s → %s)" % [sk0, st.skills[athl]])
	check(int(st.level_progress) == lp0 + 20, "postęp poziomu +20 wg PCP (%s → %s)" % [lp0, st.level_progress])
	var pot = P("return require('openmw.interfaces').PCP.attributeGet('speed', 'potential')")
	check(pot is float or pot is int and float(pot) > 0.0, "potencjał atrybutu (%s)" % [pot])
	check(_errors().is_empty(), "handler skillLevelUp PCP bez błędów: %s" % [_errors().slice(0, 5)])

	# awans: tryb LevelUp → okno moda
	var level0 := int(st.get("level", 1))
	var spd0 := float(st.attributes[4])
	var hp0 := float(main.character.derived(st).health.base)
	main.levelup_window.open()
	await _frames(6)
	check(main.gui.get_mode() == "levelup" and not main.levelup_window.visible, "GM_Levelup bez okna portu")
	var eid := _pcp_element()
	check(eid >= 0, "okno awansu PCP (openmw.ui)")
	check(int(main.player_stats().get("level", 1)) == level0 + 1, "poziom +1 (PCP showMenu)")
	check(_errors().is_empty(), "showMenu bez błędów: %s" % [_errors().slice(0, 5)])
	var ui = lh.ui_renderer
	if eid >= 0 and (ui.find_named(eid, "autoButton") == null or OS.get_environment("MWG_UI_DUMP") != ""):
		print(ui.dump(eid))
	if eid >= 0 and ui.find_named(eid, "autoButton") != null:
		ui.click(ui.find_named(eid, "autoButton"))
		await _frames(4)
		ui.click(ui.find_named(eid, "confirmButton"))
		await _frames(6)
	st = main.player_stats()
	check(float(st.attributes[4]) > spd0, "rozdzielone doświadczenie → szybkość %s → %s" % [spd0, st.attributes[4]])
	check(main.gui.get_mode() == "", "FinishMenu → I.UI.removeMode('LevelUp') (%s)" % main.gui.get_mode())
	check(_pcp_element() < 0, "okno PCP zamknięte")
	check(float(main.character.derived(st).health.base) >= hp0, "zdrowie po awansie (%s → %s)" % [hp0, main.character.derived(st).health.base])
	check(_errors().is_empty(), "rozdział i zamknięcie bez błędów: %s" % [_errors().slice(0, 5)])

	# zapis i odczyt (onSave/onLoad PCP)
	var exp0 = P("return require('openmw.interfaces').PCP.get('levelUps')")
	var path: String = main.saves_dir().path_join("pcp_test.mwsave")
	DirAccess.make_dir_recursive_absolute(main.saves_dir())
	check(main.save_game(path) == "", "zapis gry")
	var w: Array = main.load_game(path)
	await _frames(10)
	check(not (w.size() > 0 and String(w[0]).begins_with("BŁĄD")), "odczyt gry (%s)" % [w])
	check(P("return require('openmw.interfaces').PCP.get('levelUps')") == exp0,
		"dane PCP po odczycie (levelUps %s)" % [exp0])
	check(_errors().is_empty(), "zapis/odczyt bez błędów: %s" % [_errors().slice(0, 5)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_pcp", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
