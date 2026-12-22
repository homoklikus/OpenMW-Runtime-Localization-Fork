extends SceneTree
## Etap 11B, blok D: debug.reloadLua (LuaManager::reloadAllScripts) – po klatce nowe środowisko Lua z tymi samymi
## skryptami, dane skryptów zachowane (onSave → onLoad), sekcje pamięci trwałej zachowane, tymczasowe wyczyszczone,
## interfejs Lua wyczyszczony.
## godot --path godot -s res://tests/test_lua_reload.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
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
		logbuf.append_array(lh.take_log())

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func P(code: String):
	return lh.runtime.run_local_snippet("player", code)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	var n0: int = lh.runtime.script_count()
	G("local s=require('openmw.storage'); s.globalSection('MwgReload'):set('kept', 7); local t=s.globalSection('MwgReloadTmp'); t:setLifeTime(s.LIFE_TIME.Temporary); t:set('gone', 1)")
	P("require('openmw.ui').create({layer='HUD', type=require('openmw.ui').TYPE.Text, props={text='reload test'}})")
	await _frames(3)
	var ui_before: int = lh.ui_renderer.elements.size()
	check(ui_before > 0, "element interfejsu Lua przed przeładowaniem")
	P("require('openmw.debug').reloadLua()")
	check(lh.reload_requested and lh.ui_renderer.elements.size() == ui_before, "przeładowanie dopiero po klatce (mReloadAllScriptsRequested)")
	await _frames(5)
	check(not lh.reload_requested and lh.enabled, "przeładowanie wykonane")
	check(int(lh.runtime.script_count()) == n0, "te same skrypty po przeładowaniu (%d / %d)" % [lh.runtime.script_count(), n0])
	var st = G("local s=require('openmw.storage'); return tostring(s.globalSection('MwgReload'):get('kept')) .. '|' .. tostring(s.globalSection('MwgReloadTmp'):get('gone'))")
	check(st == "7|nil", "pamięć: sekcja trwała zachowana, tymczasowa wyczyszczona (%s)" % [st])
	check(lh.ui_renderer.elements.size() < ui_before, "interfejs Lua wyczyszczony (%d → %d)" % [ui_before, lh.ui_renderer.elements.size()])
	var pl = G("local w=require('openmw.world'); return tostring(w.players[1] ~= nil) .. '|' .. tostring(#w.activeActors > 0)")
	check(pl == "true|true", "gracz i aktywni aktorzy w nowym środowisku (%s)" % [pl])
	check(Array(logbuf).any(func(l): return String(l).contains("Reload Lua")), "komunikat „Reload Lua”")
	var errors := Array(logbuf).filter(func(l): return String(l).contains("Lua error"))
	check(errors.is_empty(), "bez błędów Lua (%s)" % [errors.slice(0, 3)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_reload", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
