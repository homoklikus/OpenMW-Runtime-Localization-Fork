extends SceneTree
## Etap 11B: wbudowane skrypty OpenMW 0.51 w porcie (godot/mwlua/builtin_scripts.json) i pakiety, od których
## zależą: skrypty MENU (onStateChanged, openmw.menu, zdarzenia menu), openmw.storage (sekcje gracza/globalne,
## trwały magazyn global_storage.bin / player_storage.bin), core.l10n (ICU, oryginalny L10n::Manager),
## openmw.markup, openmw.vfs, openmw.input (zdarzenia klawiszy SDL, wyzwalacze), openmw.ui (elementy, szablony
## I.MWUI, zdarzenia, update/destroy), statystyki self (pamięć podręczna + StatUpdateAction), I.SkillProgression
## (rozwój umiejętności gracza prowadzony przez skillhandlers.lua + playerskillhandlers.lua – porównanie z
## mechaniką portu bez Lua), I.UI (stos trybów GUI, pauza z ui.lua → worldeventhandlers.lua, zastąpienie okna).
## godot --path godot -s res://tests/test_lua_builtin.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-builtin=1 --lua-data=<godot>/tests/data/lua_builtin --lua-scripts=<…>/mwgbuiltin.omwscripts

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

func _logged(prefix: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find("MWGB " + prefix + " ")
		if i < 0 and l.ends_with("MWGB " + prefix):
			out.append("")
			continue
		if i >= 0:
			out.append(l.substr(i + 6 + prefix.length()).strip_edges())
	return out

func _last(prefix: String) -> String:
	var l := _logged(prefix)
	return String(l.back()) if not l.is_empty() else ""

func _ev(name: String, data = {}) -> void:
	main.lua_host.runtime.send_local_event("player", name, data)

func _key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.key_label = k
	e.pressed = pressed
	Input.parse_input_event(e)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var lh = main.lua_host
	check(lh != null and lh.enabled, "środowisko Lua z wbudowanymi skryptami")
	if lh == null or not lh.enabled:
		_finish()
		return
	for p in ["scripts/omw/mwui/init.lua", "scripts/omw/settings/menu.lua", "scripts/omw/ui.lua",
			"scripts/omw/skillhandlers.lua", "scripts/omw/playerskillhandlers.lua", "scripts/omw/worldeventhandlers.lua"]:
		check(lh.builtin_scripts.has(p), "włączony wbudowany skrypt " + p)
	var bcfg = JSON.parse_string(FileAccess.get_file_as_string("res://mwlua/builtin_scripts.json"))
	for p in (bcfg.get("blocked", {}) as Dictionary):
		check(not lh.builtin_scripts.has(p), "zablokowany skrypt nie jest ładowany: " + String(p))
	var errs := []
	for l in logbuf:
		if l.contains("[E]") or l.contains("ERROR") or l.contains("Can't start"):
			errs.append(l)
	check(errs.is_empty(), "start skryptów bez błędów: %s" % [errs.slice(0, 6)])

	# --- MENU: onStateChanged (newGame → gameLoaded), openmw.menu, markup, vfs, storage, I.Settings ---
	check(not _logged("menustate").is_empty(), "MENU onStateChanged (%s)" % [_logged("menustate")])
	check(lh.runtime.run_menu_snippet("return require('openmw.menu').getState()") == 2, "menu.getState() = Running (StateManager::State_Running = 2)")
	lh.runtime.send_menu_event("mwgb_menu", {"x": 5})
	await _frames(3)
	check(_last("menu") == "5 1 y true true true", "zdarzenie menu, markup, vfs, storage gracza, I.Settings (%s)" % _last("menu"))

	# --- l10n (ICU MessageFormat, files/data/l10n/Interface/en.yaml) ---
	_ev("mwgb_l10n")
	await _frames(3)
	check(_last("l10n") == "1 mo |2 mos", "core.l10n('Interface') – liczba mnoga ICU (%s)" % _last("l10n"))

	# --- storage gracza i globalny, trwały zapis ---
	_ev("mwgb_storage")
	lh.runtime.send_global_event("mwgb_gstorage", {})
	await _frames(3)
	check(_last("storage") == "42 true", "storage.playerSection + domyślna wartość I.Settings (%s)" % _last("storage"))
	check(_last("gstorage") == "abc false", "storage.globalSection (%s)" % _last("gstorage"))
	lh.save_permanent_storage()
	var sdir: String = main.saves_dir().get_base_dir()
	check(FileAccess.file_exists(sdir.path_join("player_storage.bin")), "player_storage.bin zapisany")
	check(FileAccess.file_exists(sdir.path_join("global_storage.bin")), "global_storage.bin zapisany")

	# --- input: KEY, getKeyName (SDL_scancode_names), zdarzenia klawiszy, wyzwalacze ---
	_ev("mwgb_input_keys")
	await _frames(3)
	check(_last("keys") == "4 A F1 11 0", "input.KEY / getKeyName / ACTION / CONTROLLER_BUTTON (%s)" % _last("keys"))
	logbuf.clear()
	_key(KEY_A, true)
	await _frames(2)
	_key(KEY_A, false)
	await _frames(3)
	check(_last("key") == "4 a false", "onKeyPress gracza: kod SDL 4, symbol 'a' (%s)" % _last("key"))
	check(_last("keyup") == "4", "onKeyRelease (%s)" % _last("keyup"))
	check(_last("menukey") == "4", "onKeyPress w MENU (%s)" % _last("menukey"))
	_ev("mwgb_activate_trigger")
	await _frames(3)
	check(_logged("trigger").size() > 0, "input.activateTrigger → handler wyzwalacza")

	# --- statystyki self: zapis widoczny od razu w Lua, w grze po StatUpdateAction ---
	var st: Dictionary = main.player_stats()
	var str0 := float(st.attributes[0])
	_ev("mwgb_stats")
	await _frames(1)
	var line := _last("stats")
	await _frames(2)
	var parts := line.split(" ")
	check(parts.size() >= 6 and float(parts[1]) == str0 + 7.0 and parts[2] == "3" and parts[3] == "42",
		"odczyt z pamięci podręcznej statystyk (%s)" % line)
	check(float(main.player_stats().attributes[0]) == str0 + 7.0, "StatUpdateAction: siła w grze (%s)" % main.player_stats().attributes[0])
	check(int(main.player_stats().level_progress) == 3, "postęp poziomu w grze")
	var lb: int = main.character.skill_names().find("longblade")
	check(float(main.player_stats().skills[lb]) == 42.0 and is_equal_approx(float(main.player_stats().skill_progress[lb]), 0.25),
		"umiejętność i postęp w grze")
	var gerr = lh.runtime.run_global_snippet("local t=require('openmw.types'); t.Actor.stats.attributes.strength(require('openmw.world').players[1]).base = 1")
	check(gerr is Dictionary and String(gerr.get("__error", "")).contains("Allowed only in local scripts for 'openmw.self'"),
		"zapis statystyk spoza self – błąd jak w OpenMW (%s)" % [gerr])
	check(lh.runtime.run_global_snippet("return require('openmw.core').stats.Skill.record('longblade').attribute") == "strength",
		"core.stats.Skill.record().attribute")
	check(lh.runtime.run_global_snippet("return #require('openmw.core').stats.Attribute.records") == 8, "core.stats.Attribute.records")

	# --- I.SkillProgression: rozwój umiejętności przez Lua = mechanika portu bez Lua ---
	st = main.player_stats()
	main.character._ensure_progress(st)
	var ref: Dictionary = st.duplicate(true)
	logbuf.clear()
	var ref_msgs := []
	for i in 40:
		main.skill_used(lb, "weapon_hit", 1.0)
		ref_msgs.append_array(main.character.use_skill(ref, lb, 0, 1.0))
		await _frames(2)
	st = main.player_stats()
	check(float(st.skills[lb]) == float(ref.skills[lb]), "umiejętność po 40 trafieniach: Lua %s = port %s" % [st.skills[lb], ref.skills[lb]])
	check(is_equal_approx(float(st.skill_progress[lb]), float(ref.skill_progress[lb])),
		"postęp umiejętności: Lua %s = port %s" % [st.skill_progress[lb], ref.skill_progress[lb]])
	check(int(st.level_progress) == int(ref.level_progress), "postęp poziomu: Lua %s = port %s" % [st.level_progress, ref.level_progress])
	check(str(st.skill_increases) == str(ref.skill_increases), "punkty atrybutów: %s = %s" % [st.skill_increases, ref.skill_increases])
	check(_logged("used").size() == 40, "skillUsed – handler moda 40× (%d)" % _logged("used").size())
	var ups := ref_msgs.filter(func(m): return m.kind == "skill").size()
	check(_logged("levelup").size() == ups and ups > 0, "skillLevelUp – %d podniesień (%s)" % [ups, _logged("levelup")])
	# książka (źródło „book”)
	logbuf.clear()
	main.skill_level_up_source(main.player_stats(), lb, "book")
	await _frames(3)
	check(_last("levelup").begins_with("longblade book 1"), "skillLevelUp ze źródłem book (%s)" % _last("levelup"))

	# --- openmw.camera i openmw.animation (skrypty gracza) ---
	var PS := func(code: String): return lh.runtime.run_local_snippet("player", code)
	check(PS.call("local c=require('openmw.camera'); return c.getMode() == c.MODE.FirstPerson or c.getMode() == c.MODE.ThirdPerson") == true,
		"camera.getMode()")
	PS.call("require('openmw.camera').setYaw(0.75)")
	check(is_equal_approx(float(PS.call("return require('openmw.camera').getYaw()")), 0.75), "camera.setYaw/getYaw")
	var cam = main.player_camera()
	check(cam != null and is_equal_approx(cam.yaw, -0.75), "camera.setYaw → kamera portu (Camera::setYaw(-v))")
	var vp = PS.call("local c=require('openmw.camera'); local v=c.viewportToWorldVector(require('openmw.util').vector2(0.5,0.5)); return {v.x, v.y, v.z}")
	check(vp is Array and vp.size() == 3 and absf(Vector3(vp[0], vp[1], vp[2]).length() - 1.0) < 0.01, "camera.viewportToWorldVector (środek ekranu – długość 1) %s" % [vp])
	var fov = PS.call("return require('openmw.camera').getFieldOfView()")
	check(fov is float and fov > 0.3 and fov < 3.0, "camera.getFieldOfView (rad) %s" % [fov])
	check(PS.call("return require('openmw.animation').hasAnimation(require('openmw.self'))") is bool, "animation.hasAnimation")
	var perr = PS.call("local a=require('openmw.animation'); local t=require('openmw.types'); return pcall(a.playBlended, require('openmw.nearby').players[1], 'idle', {})")
	check(perr == false, "animation.playBlended – tylko SelfObject (%s)" % [perr])
	check(PS.call("return require('openmw.animation').PRIORITY.Scripted") == 13, "animation.PRIORITY")

	# --- openmw.ui: element, szablon I.MWUI, zdarzenie, update, destroy ---
	_ev("mwgb_ui")
	await _frames(3)
	var ui = lh.ui_renderer
	check(ui.element_ids().size() >= 1, "ui.create → widżety w Godocie")
	var eid: int = ui.element_ids().back() if not ui.element_ids().is_empty() else -1
	var btn = ui.find_named(eid, "btn")
	check(btn != null and btn.label != null and btn.label.text == "Click me", "widżet tekstu z layoutu")
	check(btn != null and btn.coord.size.x > 0 and btn.coord.size.y > 0, "autoSize tekstu (%s)" % [btn.coord if btn != null else null])
	var title = ui.find_named(eid, "title")
	check(title != null and title.label != null and title.label.text == "MWGB title", "szablon textHeader (I.MWUI)")
	var root_ext = ui.elements.get(eid)
	check(root_ext != null and root_ext.template_children.size() > 0 and root_ext.slot != root_ext,
		"szablon boxSolid: dzieci szablonu i gniazdo")
	if btn != null:
		ui.click(btn)
	await _frames(2)
	check(_last("click") == "1", "mouseClick → callback (%s)" % _last("click"))
	_ev("mwgb_ui_update")
	await _frames(3)
	title = ui.find_named(eid, "title")
	check(title != null and title.label.text == "MWGB updated", "element:update()")
	_ev("mwgb_ui_destroy")
	await _frames(3)
	check(not ui.elements.has(eid), "element:destroy()")

	# --- I.UI: tryby, pauza z ui.lua, zastąpienie okna ---
	logbuf.clear()
	_ev("mwgb_modes", {"add": "Interface"})
	await _frames(5)
	check(main.gui.get_mode() == "inventory", "I.UI.addMode('Interface') → tryb menu portu (%s)" % main.gui.get_mode())
	check(paused, "ui.lua: tryb GUI → Pause('ui') → world.pause")
	check(G("return require('openmw.world').getPausedTags()['ui']") == "ui", "znacznik pauzy 'ui'")
	_ev("mwgb_modes", {"remove": "Interface"})
	await _frames(5)
	check(main.gui.get_mode() == "", "I.UI.removeMode (%s)" % main.gui.get_mode())
	check(not paused, "Unpause('ui') po zamknięciu trybu")
	if main.journal_window != null and main.journal_window.has_method("open"):
		main.journal_window.open()
	await _frames(3)
	check(_logged("uimode").any(func(l): return l.ends_with("Journal")), "tryb portu → _onUiModeChanged / UiModeChanged (%s)" % [_logged("uimode")])
	main.gui.clear()
	await _frames(5)
	_ev("mwgb_replace_levelup")
	await _frames(3)
	var dds: Texture2D = lh.ext.ui.load_texture("textures/omw_menu_scroll_up.dds")
	check(dds != null and dds.get_size() == Vector2(16, 16), "tekstura DDS z katalogu danych Lua w oknach (openmw.ui.texture)")
	check(lh.ext.is_window_disabled("LevelUpDialog"), "I.UI.registerWindow → okno silnika wyłączone")
	main.levelup_window.open()
	await _frames(4)
	check(main.gui.get_mode() == "levelup" and not main.levelup_window.visible, "GM_Levelup bez okna portu")
	check(_last("levelupwindow show") == "1", "okno Lua pokazane w trybie LevelUp (%s)" % _last("levelupwindow show"))
	_ev("mwgb_modes", {"remove": "LevelUp"})
	await _frames(4)
	check(main.gui.get_mode() == "", "zamknięcie trybu LevelUp przez Lua")
	_finish()

func G(code: String) -> Variant:
	return main.lua_host.runtime.run_global_snippet(code)

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_builtin", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
