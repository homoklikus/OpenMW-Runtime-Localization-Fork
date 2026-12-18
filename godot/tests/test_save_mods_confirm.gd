extends SceneTree
## Etap 11: wczytanie zapisu po wyłączeniu moda – pytanie jak OpenMW 0.51 (StateManager::loadGame, confirmLoading):
## #{OMWEngine:MissingContentFilesConfirmation} z listą brakujących plików, Yes / Copy / No (Copy – nazwy do
## schowka i pytanie ponownie, No – menu główne bez gry). Po „Yes” obiekty brakującego pliku zostają w stanie
## i w ponownym zapisie (zasada 2.4 planu: bez cichego usuwania; OpenMW je pomija). Nowe pliki – bez pytania.
## Zapis spreparowany: nagłówek z dodatkowym „SynthMod.esp”, jego referencje i przedmiot bez rekordu.
## godot --path godot -s res://tests/test_save_mods_confirm.gd -- --data=WYNIKI(aktorzy) --project=… --pos=…

const GameState := preload("res://scripts/mw/mw_game_state.gd")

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

func _press(main, idx: int) -> void:
	main.message_boxes.interactive_buttons[idx].pressed.emit()

func _box_text(main) -> String:
	var txt := ""
	for l in main.message_boxes.interactive.find_children("*", "Label", true, false):
		txt += (l as Label).text
	return txt

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var inv = main.interaction.inventory
	check(inv.count_of("player", {}, "misc_synth_spoon") == 2, "stan startowy: łyżki gracza")
	var base := ProjectSettings.globalize_path("user://test_saves/mods_base.mwsave")
	check(main.save_game(base) == "", "zapis bazowy")
	var raw: Dictionary = GameState.read_file(base)
	(raw.header.content as Array).append({"name": "SynthMod.esp", "sha256": "x"})
	(raw.inventories["player"] as Array).append({"id": "synth_mod_item", "count": 3})
	raw.refs["synthmod.esp#5"] = {"enabled": false}
	var modded := ProjectSettings.globalize_path("user://test_saves/mods_withmod.mwsave")
	check(GameState.write_file(modded, raw) == OK, "spreparowany zapis z modem")
	var before := FileAccess.get_file_as_bytes(modded)
	check(main.missing_content_files(modded) == ["SynthMod.esp"], "brakujące pliki: %s" % [main.missing_content_files(modded)])
	check(main.missing_content_files(base).is_empty(), "zapis bez modów – bez braków")
	# „No”: gra wyczyszczona przed pytaniem (jak OpenMW), menu główne
	var r: Array = main.load_slot_confirmed(null, modded)
	await _frames(2)
	check(r.is_empty() and main.message_boxes.is_interactive() and main.message_boxes.interactive_buttons.size() == 3,
			"pytanie o brakujące pliki (3 przyciski)")
	var txt := _box_text(main) if main.message_boxes.is_interactive() else ""
	check(txt.contains("SynthMod.esp") and txt.contains("\n") and not txt.contains("\\n") and not txt.contains("{files"),
			"treść: lista plików, nowe wiersze, liczba mnoga rozwinięta (%s)" % txt.c_escape())
	check(main.game_state == "nogame", "przed odpowiedzią gra wyczyszczona (StateManager::loadGame: cleanup)")
	if main.message_boxes.is_interactive():
		_press(main, 2)
	await _frames(3)
	check(main.game_state == "nogame" and main.main_menu != null and main.main_menu.is_open(), "„No”: menu główne bez gry")
	# „Copy” → schowek i ponowne pytanie; „Yes” → wczytanie
	main.load_slot_confirmed(null, modded)
	await _frames(2)
	_press(main, 1)
	await _frames(3)
	if DisplayServer.get_name() != "headless":
		check(DisplayServer.clipboard_get() == "SynthMod.esp", "„Copy”: nazwy w schowku (%s)" % DisplayServer.clipboard_get())
	check(main.message_boxes.is_interactive() and main.message_boxes.interactive_buttons.size() == 3, "po „Copy” pytanie ponownie")
	if main.message_boxes.is_interactive():
		_press(main, 0)
	await _frames(10)
	check(main.game_state == "running", "„Yes”: gra wczytana")
	var st = main.state
	check(inv.count_of("player", {}, "misc_synth_spoon") == 2, "przedmioty z istniejących rekordów")
	check(st.refs.has("synthmod.esp#5") and inv.count_of("player", {}, "synth_mod_item") == 3,
			"obiekty brakującego pliku zachowane w stanie (bez cichego usuwania)")
	check(FileAccess.get_file_as_bytes(modded) == before, "oryginalny zapis nietknięty")
	var resaved := ProjectSettings.globalize_path("user://test_saves/mods_resaved.mwsave")
	check(main.save_game(resaved) == "", "ponowny zapis (przedmiot bez rekordu w ekwipunku nie blokuje zapisu)")
	var raw2: Dictionary = GameState.read_file(resaved)
	check(raw2.refs.has("synthmod.esp#5"), "ponowny zapis zachowuje obiekty moda (włączenie moda przywraca stan)")
	# zapis bez braków – bez pytania
	main.load_slot_confirmed(null, base)
	await _frames(3)
	check(not main.message_boxes.is_interactive() and main.game_state == "running", "zapis bez braków – bez pytania")
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
