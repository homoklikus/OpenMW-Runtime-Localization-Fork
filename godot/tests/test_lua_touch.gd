extends SceneTree
## Etap 11B, blok D: touchpad kontrolera – onTouchPress / onTouchMove / onTouchRelease z TouchpadEvent (device,
## finger, position, pressure) jak inputbindings.cpp; zdarzenia z MWLuaHost (stan palców Godota → różnice klatek).
## godot --path godot -s res://tests/test_lua_touch.gd -- --data=… --project=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua_touch --lua-scripts=<…>/mwgtouch.omwscripts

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

func _touch_lines() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("MWGTOUCH"))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	lh.runtime.input_event(5, {"device": 0, "finger": 2, "x": 0.25, "y": 0.75, "pressure": 0.5}, true)
	lh.runtime.input_event(7, {"device": 0, "finger": 2, "x": 0.5, "y": 0.75, "pressure": 0.6}, true)
	lh.runtime.input_event(6, {"device": 1, "finger": 2, "x": 0.5, "y": 0.75, "pressure": 0.0}, true)
	await _frames(5)
	var t := _touch_lines()
	check(t.size() == 3, "trzy zdarzenia touchpada (%s)" % [t])
	if t.size() == 3:
		check(String(t[0]).contains("press device=0 finger=2 x=0.25 y=0.75 pressure=0.50"), "onTouchPress (%s)" % t[0])
		check(String(t[1]).contains("move device=0 finger=2 x=0.50 y=0.75 pressure=0.60"), "onTouchMove (%s)" % t[1])
		check(String(t[2]).contains("release device=1 finger=2 x=0.50"), "onTouchRelease (%s)" % t[2])
	# poll_touchpads: bez kontrolera – brak zdarzeń
	logbuf.clear()
	lh.poll_touchpads()
	await _frames(3)
	check(_touch_lines().is_empty() and lh._touch_prev.is_empty(), "bez touchpada – bez zdarzeń")
	var errors := Array(logbuf).filter(func(l): return String(l).contains("Lua error"))
	check(errors.is_empty(), "bez błędów Lua (%s)" % [errors.slice(0, 3)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_touch", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
