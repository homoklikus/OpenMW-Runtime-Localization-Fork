extends SceneTree
## Etap 12: okno diagnostyczne F10 (log, Lua, wydajność) i panel shaderów F2 (techniki .omwfx, łańcuch, uniformy na żywo).
## xvfb … godot --path godot -s res://tests/test_diag_windows.gd -- --data=WYNIKI [--lua-data=…] (kompilacja technik wymaga
## RenderingDevice; bez niego sprawdzane są tylko okna i listy)
var fails := []
var checks := 0

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		fails.append(name)
		print("FAIL: ", name)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = p
		Input.parse_input_event(e)
		await _frames(2)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(12)
	# --- F10
	var dw = main.debug_window
	await _key(KEY_F10)
	check(dw.is_open(), "F10 otwiera okno Debug")
	check(not paused and not main.gui.is_gui_mode(), "okno Debug nie jest trybem GUI – gra działa")
	check(dw.tabs.get_tab_count() == 3 and dw.tabs.get_tab_title(0) == "Log Viewer" and dw.tabs.get_tab_title(1) == "Lua Profiler",
		"karty Log Viewer, Lua Profiler, Performance (%s)" % [range(dw.tabs.get_tab_count()).map(func(i): return dw.tabs.get_tab_title(i))])
	print("DIAG-MARK zwykły wiersz #1")
	push_warning("DIAG-MARK ostrzeżenie")
	await create_timer(0.4).timeout
	var log_text: String = dw.views[0].get_parsed_text()
	check(log_text.contains("DIAG-MARK zwykły wiersz #1") and log_text.contains("DIAG-MARK ostrzeżenie"), "log pokazuje wiersze i ostrzeżenia")
	dw.tabs.current_tab = 1
	await create_timer(0.4).timeout
	var lt: String = dw.views[1].get_parsed_text()
	var lua_on: bool = main.lua_host != null and main.lua_host.enabled
	check(lt.contains("Resource usage per script") and lt.contains("scripts/omw/") if lua_on else lt.contains("Lua is disabled"),
		"profil Lua (%s)" % lt.left(80))
	check(not main.perf_enabled(), "pomiar podsystemów wyłączony poza kartą Performance")
	dw.tabs.current_tab = 2
	await create_timer(2.4).timeout
	var pt: String = dw.views[2].get_parsed_text()
	check(main.perf_enabled() and pt.contains("FPS") and pt.contains("Subsystems") and pt.contains("ai+crime") and pt.contains("Actors"),
		"karta Performance: klatka, podsystemy, aktorzy (%s)" % pt.left(400))
	await _key(KEY_F10)
	check(not dw.is_open() and not main.perf_enabled(), "F10 zamyka okno i kończy pomiar")
	# --- F2 przy wyłączonym post-processingu: komunikat, bez panelu
	var hud = main.postprocessor_hud
	main.settings["post_processing"] = false
	await _key(KEY_F2)
	check(not hud.is_open(), "F2 bez [Post Processing] enabled – tylko komunikat")
	main.settings["post_processing"] = true
	await _key(KEY_F2)
	check(hud.is_open() and paused and main.gui.is_gui_mode(), "F2 otwiera panel; gra w pauzie")
	var pp = main.postprocessor()
	var names := range(hud.inactive_list.item_count).map(func(i): return hud.inactive_list.get_item_text(i))
	check("adjustments" in names and "bloomlinear" in names and "debug" in names and not "internal_distortion" in names,
		"lista technik z VFS bez wewnętrznych (%s)" % [names])
	hud.filter.text = "adj"
	hud.update_techniques()
	check(hud.inactive_list.item_count == 1, "filtr")
	hud._select(hud.inactive_list, 0)
	check(hud.info.get_parsed_text().contains("Colour adjustments") and hud.area.get_child_count() >= 3,
		"opis i uniformy techniki (%s)" % hud.info.get_parsed_text().left(120))
	if RenderingServer.get_rendering_device() != null:
		hud.toggle_technique(true)
		check(pp.chain.size() == 1 and pp.chain[0].name == "adjustments" and hud.active_list.item_count == 1, "Activate: technika w łańcuchu")
		check(pp.chain[0].debug and pp.chain[0].valid and pp.chain[0].compiled, "panel otwarty: tryb Debug, uniformy w bloku (%s)" % pp.chain[0].error)
		var t = pp.chain[0]
		var uname := String(t.uniform_order.filter(func(n): return t.uniforms[n].type == "float")[0])
		var row = hud.area.get_node(uname)
		var ed = row.get_child(1).get_child(0)
		var v0: float = ed.value()
		ed.increment(ed.step())
		check(absf(ed.value() - v0 - float(t.uniforms[uname].step)) < 1e-4, "strzałka: wartość o krok (%.3f → %.3f)" % [v0, ed.value()])
		ed.increment(1e6)
		check(absf(ed.value() - float(t.uniforms[uname].max)) < 1e-4, "ograniczenie do maksimum")
		for i in 60:
			await process_frame
			if pp.fx.frames_rendered > 0:
				break
		check(not t.ubo_dirty and pp.fx.frames_rendered > 0, "łańcuch wykonany z nową wartością (klatek %d)" % pp.fx.frames_rendered)
		hud.filter.text = ""
		hud.update_techniques()
		for i in hud.inactive_list.item_count:
			if hud.inactive_list.get_item_text(i) == "bloomlinear":
				hud._select(hud.inactive_list, i)
		hud.toggle_technique(true)
		check(pp.chain.map(func(x): return x.name) == ["adjustments", "bloomlinear"], "druga technika na końcu łańcucha")
		hud.move_shader(-1)
		check(pp.chain.map(func(x): return x.name) == ["bloomlinear", "adjustments"], "Up: kolejność zmieniona")
		var keep: float = t.uniforms[uname].value
		await _key(KEY_ESCAPE)
		check(not hud.is_open() and not paused, "Esc zamyka panel, gra bez pauzy")
		check(not t.debug and t.valid and t.compiled and is_equal_approx(t.uniforms[uname].value, keep), "po zamknięciu: stałe w kodzie, wartość zachowana")
		var st: Dictionary = main.window_store("post_processing")
		check(st.chain == ["bloomlinear", "adjustments"] and is_equal_approx(float(st.uniforms.adjustments[uname]), keep), "łańcuch i wartości zapamiętane (%s)" % st)
		# nowe uruchomienie: łańcuch i wartości z ustawień
		pp.shutdown()
		main.post_processor = null
		main.postprocessor().load_chain()
		var p2 = main.postprocessor()
		check(p2.chain.map(func(x): return x.name) == ["bloomlinear", "adjustments"]
			and is_equal_approx(float(p2.chain[1].uniforms[uname].value), keep), "wczytanie łańcucha i uniformów")
	else:
		await _key(KEY_ESCAPE)
		check(not hud.is_open(), "Esc zamyka panel")
	print("RESULT ", JSON.stringify({"test": "diag_windows", "checks": checks, "failures": fails, "rd": RenderingServer.get_rendering_device() != null}))
	quit(0 if fails.is_empty() else 1)
