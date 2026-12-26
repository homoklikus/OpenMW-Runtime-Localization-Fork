extends SceneTree
## [Windows]: każde okno zapamiętuje położenie i rozmiar pod własną nazwą (WindowManager::trackWindow 0.52), osobno
## ekwipunek przy pojemniku/handlu/towarzyszu; maksymalizacja nie nadpisuje prostokąta zwykłego.
## godot --headless --path godot -s res://tests/test_window_rects.gd -- --data=WYNIKI(aktorzy) --scripts=0

const WR := preload("res://scripts/mw/mw_window_rect.gd")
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

func _mouse(c: Control, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	c.gui_input.emit(e)

func _up(c: Control, dbl := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = dbl
	e.double_click = dbl
	e.shift_pressed = dbl
	c.gui_input.emit(e)

func _near(w: Control, main, key: String) -> bool:
	var r := WR.pixels(main, key, w.get_viewport_rect().size)
	return w.position.distance_to(r.position) < 2.0 and w.size.distance_to(r.size.max(w.get_combined_minimum_size())) < 3.0

## Przesunięcie, zmiana rozmiaru i maksymalizacja okna otwieranego przez open(); get → [okno, pasek tytułu]
func _exercise(main, key: String, open: Callable, close: Callable, get: Callable, movable := true) -> void:
	open.call()
	await _frames(3)
	var a: Array = get.call()
	var w: Control = a[0]
	check(_near(w, main, key) or not movable, "%s: prostokąt domyślny %s" % [key, Rect2(w.position, w.size)])
	var p0 := w.position
	_mouse(a[1], Vector2(-9, -7))
	_up(a[1])
	check(w.position.distance_to((p0 + Vector2(-9, -7)).max(Vector2.ZERO)) < 1.0, "%s: przeciąganie" % key)
	var s0 := w.size
	var z: Control = w.find_child("Resize_TL", true, false)
	check(z != null, "%s: krawędzie zmiany rozmiaru" % key)
	if z == null:
		return
	var room := w.position
	_mouse(z, Vector2(-minf(20, room.x), -minf(16, room.y)))
	_up(z)
	await _frames(3)
	w = get.call()[0]
	check(w.size.distance_to(s0 + Vector2(minf(20, room.x), minf(16, room.y))) < 2.0, "%s: rozmiar po ciągnięciu %s → %s" % [key, s0, w.size])
	check(main.window_store("ui_windows").has(key), "%s: zapamiętany" % key)
	var kept := Rect2(w.position, w.size)
	close.call()
	await _frames(2)
	open.call()
	await _frames(3)
	a = get.call()
	w = a[0]
	check(w.size.distance_to(kept.size) < 2.0 and w.position.distance_to(kept.position) < 2.0, "%s: po ponownym otwarciu %s (było %s)" % [key, Rect2(w.position, w.size), kept])
	_up(a[1], true)
	await _frames(3)
	w = get.call()[0]
	check(WR.is_max(main, key) and absf(w.size.y - maxf(WR.max_rect(key).size.y * w.get_viewport_rect().size.y, w.get_combined_minimum_size().y)) < 3.0, "%s: Shift + dwuklik maksymalizuje (%s)" % [key, w.size])
	var vp := w.get_viewport_rect().size
	close.call()
	await _frames(2)
	check(WR.is_max(main, key) and WR.regular(main, key).size.distance_to(kept.size / vp) < 0.01, "%s: prostokąt zwykły nietknięty" % key)
	main.window_store("ui_max")[key] = false

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	await _frames(5)
	for k in ["ui_windows", "ui_max", "ui_pins", "ui_hidden"]:
		main.window_store(k).clear()
	var mm = main.menu_mode
	var head := func(w: Control): return w.find_child("Title", true, false)
	for n in ["inventory", "stats", "spells"]:
		await _exercise(main, n, mm.open, mm.close, func(): return [mm.windows[n], head.call(mm.windows[n])])
	await _exercise(main, "map", mm.open, mm.close, func(): return [main.map_window._win, head.call(main.map_window._win)])
	check(main.map_window._vsize.x > 60.0, "widok mapy")
	var con = main.console
	var h2 := func(w: Control): return w.find_child("CaptionArea", true, false).get_child(0)
	await _exercise(main, "console", con.open, con.close, func(): return [con.win, h2.call(con.win)])
	await _exercise(main, "settings", main.open_settings, func(): main.settings_window.close(), func(): return [main.settings_window.win, h2.call(main.settings_window.win)], false)
	var al = main.alchemy_window
	await _exercise(main, "alchemy", al.open, al.close, func(): return [al.win, al.win.get_child(0)])
	# klucze trybów: ekwipunek przy pojemniku/handlu/towarzyszu
	mm.windows = {"inventory": null, "container": null}
	mm.cont_sid = "x"
	check(mm._wkey("inventory") == "inventory container" and mm._wkey("container") == "container", "klucze: pojemnik")
	mm.companion = {"sid": "x"}
	check(mm._wkey("inventory") == "inventory companion" and mm._wkey("container") == "companion", "klucze: towarzysz")
	mm.companion = {}
	mm.windows = {"inventory": null, "barter": null}
	check(mm._wkey("inventory") == "inventory barter" and mm._wkey("barter") == "barter", "klucze: handel")
	mm.windows = {}
	mm.cont_sid = ""
	print("RESULT ", JSON.stringify({"test": "window_rects", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
