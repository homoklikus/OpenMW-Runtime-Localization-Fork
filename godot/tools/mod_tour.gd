extends SceneTree
## Objazd komórek profilu z modami (etap 11C): dla każdej – czas wczytania, brakujące rekordy i modele, liczba aktorów,
## pamięć, długość klatek. Błędy skryptów gry i GDScript trafiają na wyjście programu (MWGODOT_SCRIPT_ERROR, SCRIPT ERROR).
## godot [--headless] --path godot -s res://tools/mod_tour.gd -- --data=PROFIL --base=BAZA --project=… --saves=…
##   --tour-file=lista.txt [--tour-secs=2] [--no-focus=1] [--tour-prof=1]    lista: „int:nazwa” albo „ext:x,y” w wierszu
## Wynik: wiersz MWGODOT_TOUR {json} na komórkę i MWGODOT_TOUR_SUM na końcu.

var main: Node

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.get("game_state") != "running" and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	print("MWGODOT_TOUR_START ", JSON.stringify({"ms": Time.get_ticks_msec() - t0, "state": main.get("game_state")}))
	# skrypty Lua modów: konfiguracja z konwersji (world/lua.json) wobec faktycznie uruchomionego środowiska
	var lh = main.get("lua_host")
	var lua_on: bool = lh != null and lh.enabled
	print("MWGODOT_TOUR_LUA ", JSON.stringify({"expected": FileAccess.file_exists(main.db.wpath("lua.json")), "enabled": lua_on,
		"scripts": lh.runtime.script_count() if lua_on else 0}))
	var secs := float(main.arg("tour-secs", "2"))
	var rows := []
	for line in FileAccess.get_file_as_string(String(main.arg("tour-file", ""))).split("\n", false):
		var r: Dictionary = await _visit(line.strip_edges(), secs)
		rows.append(r)
		print("MWGODOT_TOUR ", JSON.stringify(r))
	var bad := rows.filter(func(r): return r.has("error") or not (r.get("missing", []) as Array).is_empty() or not (r.get("model_errors", []) as Array).is_empty())
	print("MWGODOT_TOUR_SUM ", JSON.stringify({"cells": rows.size(), "bad": bad.size()}))
	quit(0)

func _visit(key: String, secs: float) -> Dictionary:
	var out := {"cell": key}
	var dest := {}
	if key.begins_with("int:"):
		var c: Dictionary = main.db.find_cell(key.to_lower())
		var tr = main.find_interior_position(key.substr(4))
		if c.is_empty() or tr == null:
			out["error"] = "brak komórki"
			return out
		dest = {"cell_key": key.to_lower(), "cell_name": String(c.get("name", "")), "transform": tr}
	else:
		var xy := key.substr(4).split(",")
		var p := MWCoords.mw_to_godot(Vector3((float(xy[0]) + 0.5) * 8192.0, (float(xy[1]) + 0.5) * 8192.0, 0.0))
		dest = {"cell_key": "", "cell_name": "", "transform": Transform3D(Basis(), p)}
	var prof: bool = String(main.arg("tour-prof", "0")) == "1"
	if prof:
		main.perf_enabled()
		main._perf_acc.clear()
	var errs0: int = main.models.errors.size()
	var t0 := Time.get_ticks_usec()
	main.travel(dest)
	out["travel_ms"] = (Time.get_ticks_usec() - t0) / 1000
	if dest.cell_key == "":
		main.player.global_position.y = maxf(main.terrain_height_at(dest.transform.origin), 0.0) + 0.5
	var frames := []
	var last := Time.get_ticks_usec()
	var t1 := last
	while last - t1 < secs * 1e6 or paused:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		if paused and main.has_method("press_message_button"):        # okna komunikatów skryptów modów
			main.press_message_button(0)
			if last - t1 > (secs + 5.0) * 1e6:
				main.gui.clear()
				out["gui"] = true
				if last - t1 > (secs + 10.0) * 1e6:
					break
	var missing := {}
	var refs := 0
	var actors := 0
	for k in main.loaded:
		for n in main.loaded[k].get_node("Refs").get_children():
			refs += 1
			if n.has_meta("mw_actor"):
				actors += 1
			if n.has_meta("mw_missing_base"):
				missing[String(n.get_meta("mw_base", ""))] = true
	if prof:                                      # najdłuższe części klatek (main._perf_*, ms łącznie)
		var top := []
		for k in main._perf_acc:
			top.append([snappedf(float(main._perf_acc[k][0]), 0.1), k])
		top.sort_custom(func(a, b): return a[0] > b[0])
		out["prof"] = top.slice(0, 14)
	frames.sort()
	out["cells"] = main.loaded.size()
	out["refs"] = refs
	out["actors"] = actors
	out["missing"] = missing.keys()
	out["model_errors"] = main.models.errors.slice(errs0)
	out["frame_med"] = snappedf(frames[frames.size() / 2], 0.1)
	out["frame_max"] = snappedf(frames[-1], 0.1)
	out["mem_mb"] = int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	out["vram_mb"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	out["draws"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return out
