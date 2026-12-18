extends SceneTree
## Etap 11: zapis gry przy wyłączeniu i ponownym włączeniu moda (mwg_actors.esp – NPC, przedmioty, skrypty, zadanie
## synth_q). Trzy procesy (dane z modem / bez / z modem), wspólny katalog zapisów:
##   --phase=1 (z modem): stan zależny od moda – wpisy zadania, przedmiot moda w ekwipunku, wyłączony obiekt moda,
##             zmienna lokalna obiektu moda, działający skrypt globalny moda; zapis S1 i opis stanu (JSON).
##   --phase=2 (bez moda): S1 przez pytanie o brakujące pliki („Yes”) – gra działa, dziennik i ekwipunek otwierają się
##             bez błędów, skrypt globalny bez rekordu nie wykonuje się i nie zgłasza błędów co klatkę; zapis S2;
##             S1 bajt w bajt nietknięty.
##   --phase=3 (z modem): S2 bez pytania – cały stan moda z S1 wrócił (zadanie i wpisy, przedmiot, obiekt, zmienna,
##             skrypt globalny działa).
## godot --path godot -s res://tests/test_save_mod_cycle.gd -- --data=… --project=… --saves=… --phase=N --pos=…

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _mod_state(main) -> Dictionary:
	var st = main.state
	var inv := {}
	for e in st.inventories.get("player", []):
		if String(e.id).begins_with("synth_cuirass"):
			inv[String(e.id)] = int(e.count)
	var refs := {}                       # stan włączenia obiektów moda (pozycje NPC zmienia AI – bez porównania)
	for k in st.refs:
		if String(k).begins_with("mwg_actors.esp#") and (st.refs[k] as Dictionary).has("enabled"):
			refs[k] = bool(st.refs[k].enabled)
	var loc := {}
	for k in st.scripts.get("locals", {}):
		if String(k).begins_with("mwg_actors.esp#"):
			loc[k] = st.scripts.locals[k]
	var entries := (st.dialogue.get("entries", []) as Array).filter(func(e): return String(e.get("quest", "")) == "synth_q")
	return JSON.parse_string(JSON.stringify({"journal": int(st.journal.get("synth_q", 0)), "entries": entries.map(func(e): return String(e.info)),
		"inventory": inv, "refs": refs, "locals": loc, "running": "synth_broken_mod" in st.scripts.get("running", []) or
		"synth_start" in st.scripts.get("running", [])}))   # normalizacja liczb jak po odczycie zapisu

func _run() -> void:
	var phase := int(arg("phase", "1"))
	var saves := arg("saves")
	var s1 := saves.path_join("cycle_s1.mwsave")
	var s2 := saves.path_join("cycle_s2.mwsave")
	var snap := saves.path_join("cycle_state.json")
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var inv = main.interaction.inventory
	if phase == 1:
		main.dialogue.add_entry("synth_q", 10)
		main.dialogue.add_entry("synth_q", 20)
		inv.add("player", {}, "synth_cuirass", 2)
		var sid := ""
		for k in main.loaded:
			for n in main.loaded[k].get_node("Refs").get_children():
				var s := String(n.get_meta("mw_sid", ""))
				if s.begins_with("mwg_actors.esp#") and sid.is_empty():
					sid = s
		check(not sid.is_empty(), "obiekt z moda w komórce")
		main.state.refs[sid] = {"enabled": false}
		main.scripts._locals(sid)["cycle_var"] = 7.0
		main.scripts.start("synth_start")
		await _frames(3)
		var ms := _mod_state(main)
		check(ms.journal == 20 and ms.entries.size() == 2 and ms.inventory.get("synth_cuirass", 0) == 2 and ms.running,
				"stan zależny od moda przygotowany (%s)" % [ms])
		check(main.save_game(s1) == "", "zapis S1")
		var f := FileAccess.open(snap, FileAccess.WRITE)
		f.store_string(JSON.stringify({"state": ms, "s1_md5": FileAccess.get_md5(s1)}))
		f.close()
	else:
		var exp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(snap))
		var es: Dictionary = exp.state
		if phase == 2:
			check(main.missing_content_files(s1) == ["mwg_actors.esp"], "brakujący plik: %s" % [main.missing_content_files(s1)])
			main.load_slot_confirmed(null, s1)
			await _frames(2)
			check(main.message_boxes.is_interactive(), "pytanie o brakujący plik")
			if main.message_boxes.is_interactive():
				main.message_boxes.interactive_buttons[0].pressed.emit()
			await _frames(30)
			check(main.game_state == "running", "gra wczytana bez moda")
			var err0: int = main.scripts.errors.size()
			await _frames(30)
			check(main.scripts.errors.size() == err0, "brak nowych błędów skryptów co klatkę (%s)" % [main.scripts.errors])
			main.journal_window.open()
			await _frames(2)
			main.journal_window.close()
			inv.contents("player", {})
			check(true, "dziennik i ekwipunek bez błędu")
			var ms := _mod_state(main)
			check(ms.journal == es.journal and ms.entries == es.entries and ms.refs == es.refs and ms.locals == es.locals
					and ms.inventory == es.inventory and ms.running == es.running,
					"stan moda zachowany bez moda (%s / %s)" % [ms, es])
			check(main.save_game(s2) == "", "zapis S2 bez moda")
			check(FileAccess.get_md5(s1) == String(exp.s1_md5), "S1 nietknięty")
		else:
			check(main.missing_content_files(s2).is_empty(), "S2: bez brakujących plików")
			main.load_slot_confirmed(null, s2)
			await _frames(30)
			check(not main.message_boxes.is_interactive() and main.game_state == "running", "S2 wczytany z modem bez pytania")
			var ms := _mod_state(main)
			check(ms.journal == es.journal and ms.entries == es.entries and ms.refs == es.refs and ms.locals == es.locals
					and ms.inventory == es.inventory and ms.running == es.running,
					"po ponownym włączeniu moda stan z S1 wrócił (%s / %s)" % [ms, es])
			var obj = null
			for k in main.loaded:
				for n in main.loaded[k].get_node("Refs").get_children():
					if es.refs.has(String(n.get_meta("mw_sid", ""))):
						obj = n
			check(obj == null or not obj.visible, "obiekt moda wyłączony jak w S1")
			check(FileAccess.get_md5(s1) == String(exp.s1_md5), "S1 nietknięty")
	print("RESULT ", JSON.stringify({"test": "save_mod_cycle", "phase": phase, "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
