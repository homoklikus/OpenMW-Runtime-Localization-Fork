extends SceneTree
## Etap 11C: zestaw modów Lua uruchomionych razem – brak błędów skryptów, stosy ekwipunku (zużyta sztuka osobno),
## zapis i odczyt w tej samej grze, a potem w osobnym procesie bez modów: nic nie znika z zapisu.
## --phase=mods (domyślnie): gra z modami, zapis do <saves>/modset.mwsave; --phase=nomods: odczyt tego zapisu.
## godot --path godot -s res://tests/test_lua_modset.gd -- --data=… --project=… --saves=… --lua-data=a;b --lua-scripts=…
## Lista przedmiotów do próby: --items=id1,id2 (pierwszy musi mieć stan, tj. broń lub pancerz).

var failures := 0
var checks := 0
var main
var errs := []

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures += 1
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		if main.lua_host != null and main.lua_host.enabled:
			for l in main.lua_host.take_log():
				var t := String(l)
				# --known-error=tekst: błąd samego moda, taki sam w OpenMW 0.51 (przypadek w tools/lua_compare/cases)
				if t.contains("Lua error") and (main.arg("known-error").is_empty() or not t.contains(main.arg("known-error"))):
					errs.append(l)

func _content() -> Dictionary:
	var out := {}
	for e in main.state.inventories.get("player", []):
		var k := "%s|%s" % [e.id, ""]
		out[k] = int(out.get(k, 0)) + int(e.count)
	return out

func _frame_times() -> void:
	# czas klatki po rozgrzaniu
	var ts := []
	for i in 300:
		var t := Time.get_ticks_usec()
		await _frames(1)
		ts.append((Time.get_ticks_usec() - t) / 1000.0)
	ts.sort()
	print("KLATKI mediana %.2f ms, p99 %.2f ms, maks %.2f ms" % [ts[150], ts[297], ts[299]])

func _quit() -> void:
	print("RESULT modset: %d testów, %d błędów" % [checks, failures])
	main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var path: String = main.saves_dir().path_join("modset.mwsave")
	var ref := path + ".json"
	var inv = main.interaction.inventory
	if main.arg("phase", "mods") == "nomods":
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ref))
		var msg = main.load_game(path)
		await _frames(20)
		print("wczytanie bez modów: ", msg)
		var c := _content()
		check(c.size() == saved.size(), "bez modów: liczba stosów %d, było %d" % [c.size(), saved.size()])
		for k in saved:
			check(int(c.get(k, 0)) == int(saved[k]), "bez modów: %s %s → %s" % [k, saved[k], c.get(k, 0)])
		await _frame_times()
		await _quit()
		return
	check(main.lua_host != null and main.lua_host.enabled, "środowisko Lua")
	var items: PackedStringArray = main.arg("items").split(",", false)
	for id in items:
		inv.add("player", {}, id, 3, false)
	await _frames(5)
	inv.change_state("player", {}, items[0], "%s#c:5" % items[0])
	await _frames(5)
	var total := 0
	var stacks := 0
	for e in main.state.inventories.get("player", []):
		if inv.base_id(String(e.id)) == items[0]:
			total += int(e.count)
			stacks += 1
	check(total == 3 and stacks == 2, "zużyta sztuka w osobnym stosie (%d szt., %d stosy)" % [total, stacks])
	await _frames(60)
	var before := _content()
	check(not before.is_empty(), "ekwipunek gracza")
	var e = main.save_game(path)
	check(String(e) == "", "zapis: %s" % e)
	inv.add("player", {}, items[0], 4, false)
	await _frames(5)
	print("odczyt: ", main.load_game(path))
	await _frames(60)
	var after := _content()
	check(after == before, "ekwipunek po odczycie: %s zamiast %s" % [after, before])
	var f := FileAccess.open(ref, FileAccess.WRITE)
	f.store_string(JSON.stringify(before))
	f.close()
	# zapamiętywanie układu UI (Ext.update_coord): pełne przeliczenie każdego elementu daje te same współrzędne
	var ui = main.lua_host.ext.ui
	var bad := 0
	var n := 0
	for id in ui.element_ids():
		var d: String = ui.dump(id)
		if d.count("\n") > 1500:
			continue
		ui.layout_memo = false
		ui.elements[id].update_coord()
		ui.layout_memo = true
		n += 1
		bad += 0 if ui.dump(id) == d else 1
	check(n > 0 and bad == 0, "układ UI: %d z %d elementów różni się po pełnym przeliczeniu" % [bad, n])
	await _frame_times()
	for l in errs.slice(0, 10):
		print(l)
	check(errs.is_empty(), "błędy Lua: %d" % errs.size())
	await _quit()
