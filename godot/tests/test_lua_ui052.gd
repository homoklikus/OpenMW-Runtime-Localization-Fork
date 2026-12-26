extends SceneTree
## OpenMW 0.52, etap A: nowości openmw.ui – Flex (gap, wrap), padding, ignorePointerEvents, mouseWheel, kursory,
## getElements. Oczekiwane położenia policzone z LuaFlex::updateChildren (components/lua_ui/flex.cpp).
## godot --path godot -s res://tests/test_lua_ui052.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua_builtin --lua-builtin=1 --lua-scripts=<…>/mwgbuiltin.omwscripts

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

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

const H := "local T=require('openmw.types'); local w=require('openmw.world'); local p=w.players[1]; "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	const U := "local ui=require('openmw.ui'); local util=require('openmw.util'); local v=util.vector2; "
	# --- odstęp i rozciąganie: 3 × 20 px, odstęp 5, środkowy rośnie; szerokość 100 → 20 | 50 | 20
	P(U + "ui.create({layer='HUD', name='mwg_f1', type=ui.TYPE.Flex, props={horizontal=true, autoSize=false, size=v(100, 30), gap=5}, content=ui.content({{name='a', props={size=v(20,10)}}, {name='b', props={size=v(20,10)}, external={grow=1, stretch=1}}, {name='c', props={size=v(20,10)}}})})")
	# --- zawijanie: 4 × 30 px w 70 px, odstęp 10 → po dwa w wierszu; wiersze co 10 + 10
	P(U + "local c={}; for i=1,4 do c[i]={name='w' .. i, props={size=v(30, 10)}} end; ui.create({layer='HUD', name='mwg_f2', type=ui.TYPE.Flex, props={horizontal=true, autoSize=false, size=v(70, 100), gap=10, wrap=true}, content=ui.content(c)})")
	# --- auto-rozmiar z odstępem i marginesem treści
	P(U + "ui.create({layer='HUD', name='mwg_p', props={size=v(100, 50), padding=util.vector4(5, 6, 7, 8), ignorePointerEvents=true}, content=ui.content({{name='in', props={relativeSize=v(1, 1)}}})})")
	await _frames(4)
	check(_rects("mwg_f1") == "0,0,20,10 25,0,50,30 80,0,20,10", "Flex: gap i grow (%s)" % _rects("mwg_f1"))
	check(_rects("mwg_f2") == "0,0,30,10 40,0,30,10 0,20,30,10 40,20,30,10", "Flex: wrap (%s)" % _rects("mwg_f2"))
	check(_rects("mwg_p") == "0,0,88,36", "padding: treść 100−5−7 × 50−6−8 (%s)" % _rects("mwg_p"))
	var pe = _root("mwg_p")
	check(pe != null and pe.content != null and Vector2i(pe.content.position) == Vector2i(5, 6), "padding: przesunięcie treści")
	check(pe != null and pe.control.mouse_filter == Control.MOUSE_FILTER_IGNORE, "ignorePointerEvents")
	# --- kółko myszy przechodzi do rodzica
	lh.runtime.send_local_event("player", "mwgb_wheel", {})
	await _frames(3)
	var we = _root("mwg_w")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.global_position = Vector2(7, 3)
	lh.ui_renderer._on_input(we.children[0], ev)
	await _frames(2)
	check(Array(logbuf).any(func(l): return String(l).contains("wheel") and String(l).contains("1/7")), "mouseWheel: przyrost, pozycja, przekazanie do rodzica")
	# --- kursory
	P(U + "MWGC = ui.cursor({name='mwg_cur', path='textures/tx_cursor.dds', size=v(32, 32), hotspot=v(7, 0)}); ui.setCursor(MWGC)")
	await _frames(2)
	check(P("return tostring(require('openmw.ui').getCursor())") == "CursorResource[mwg_cur]", "setCursor/getCursor")
	P("require('openmw.ui').setCursor(nil)")
	await _frames(2)
	var Cur := preload("res://scripts/mw/mw_cursor.gd")
	check(Cur.current() == "", "setCursor(nil) – kursor silnika")
	P(U + "local C = ui.cursor({name='mwg_cur2', path='textures/tx_cursor.dds', size=v(32, 32), hotspot=v(7, 0)}); ui.create({layer='HUD', name='mwg_c', props={size=v(9, 9), cursor=C}, content=ui.content({{name='k', props={size=v(5, 5)}}})})")
	await _frames(3)
	var ce = _root("mwg_c")
	lh.ui_renderer._hovered = ce.children[0]
	lh.ui_renderer._update_cursor()
	check(Cur.current().ends_with("mwg_cur2"), "kursor widżetu odziedziczony po rodzicu (%s)" % Cur.current())
	lh.ui_renderer._hovered = null
	lh.ui_renderer._update_cursor()
	check(Cur.current() == "", "poza widżetem – kursor silnika")
	# --- tryb i widoczność kursora, zrzut ekranu (wspólna funkcja z klawiszem F12)
	P("local ui=require('openmw.ui'); ui.setCursorMode(ui.CursorMode.FREE); ui.setCursorPosition(require('openmw.util').vector2(5, 5)); ui.setCursorVisible(true); require('openmw.debug').takeScreenshot()")
	await _frames(3)
	check(P("local ui=require('openmw.ui'); return ui.getCursorMode() == ui.CursorMode.FREE") == true, "setCursorMode/getCursorMode")
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _root(nm: String):
	for id in lh.ui_renderer.elements:
		if lh.ui_renderer.elements[id].name == nm:
			return lh.ui_renderer.elements[id]
	return null

func _rects(nm: String) -> String:
	var r = _root(nm)
	if r == null:
		return "brak"
	return " ".join(r.children.map(func(c): return "%d,%d,%d,%d" % [c.coord.position.x, c.coord.position.y, c.coord.size.x, c.coord.size.y]))

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_ui052", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
