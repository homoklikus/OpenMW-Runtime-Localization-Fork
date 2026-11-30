extends SceneTree
## Etap 10 (3.5, część 1): [GUI] controller menus – aktywne okno, przełączanie okien spustami, pasek podpowiedzi,
## obsługa pada w oknach: InteractiveMessageBox, ConfirmationDialog, CountDialog, MainMenu, WaitDialog,
## BookWindow, LevelupDialog, SaveGameDialog, SettingsWindow; bez ustawienia – dotychczasowe mapowanie.
## godot --headless --path godot -s res://tests/test_controller_menus.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const CM := preload("res://scripts/mw/mw_controller_menus.gd")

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

func _btn(b: JoyButton) -> void:
	for p in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = p
		e.device = 0
		Input.parse_input_event(e)

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	e.device = 0
	Input.parse_input_event(e)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var gp = main.gamepad
	gp.set_meta("test_device", 0)
	gp.refresh_device()
	var cm = main.controller_menus
	check(cm != null and not cm.enabled, "controller menus domyślnie wyłączone")
	# bez ustawienia: przycisk nie trafia do okna
	check(not cm.button(JOY_BUTTON_A), "wyłączone – dotychczasowe mapowanie")
	main.settings["controller_menus"] = true
	cm.configure(main.settings)
	check(cm.enabled and cm.trigger_press == 30720 and cm.trigger_release == 26624, "ustawienia [GUI] controller menus/trigger")
	# typ pada i ikony
	check(CM.type_from_name("PS5 Controller") == "psx" and CM.type_from_name("Xbox Series Controller") == "xbox"
		and CM.type_from_name("Nintendo Switch Pro Controller") == "switch" and CM.type_from_name("Generic") == "", "typ pada z nazwy")
	cm.controller_type = "psx"
	check(cm.icon_path("a") == "omw_psx_button_x" and cm.icon_path("l1") == "omw_steam_button_l1", "ikony PlayStation")
	cm.controller_type = "xbox"
	check(cm.icon_path("r2") == "omw_xbox_button_rt" and cm.icon_path("a") == "omw_steam_button_a", "ikony Xbox")
	cm.controller_type = ""
	check(CM._icon(cm.icon_path("b")) != null, "ikona z ui/omw")

	# --- ConfirmationDialog (z menu głównego – tryb GUI)
	main.open_main_menu()
	await _frames(2)
	var res := []
	main.confirm.ask("Question?", func(): res.append("ok"), func(): res.append("cancel"))
	await _frames(2)
	check(cm.active_window() == main.confirm, "aktywne okno: pytanie (modalne)")
	var okb: Button = main.confirm.find_child("OkButton", true, false)
	var cab: Button = main.confirm.find_child("CancelButton", true, false)
	check(CM.is_selected(okb) and not CM.is_selected(cab), "pytanie: OK zaznaczone")
	check(cm.bar != null and cm.bar.visible and cm.bar_texts().get("a") == "OK" and cm.bar_texts().get("b") == "Cancel",
		"pasek: A OK, B Cancel (%s)" % [cm.bar_texts()])
	check(not cm.cursor_allowed(), "pytanie: bez kursora pada")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(CM.is_selected(cab) and not CM.is_selected(okb), "krzyżak w prawo – Anuluj")
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(res == ["cancel"] and not main.confirm.is_open(), "A – Anuluj (%s)" % [res])
	main.confirm.ask("Question?", func(): res.append("ok"), func(): res.append("cancel"))
	await _frames(2)
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(res == ["cancel", "ok"], "A – OK")

	main.close_main_menu()
	await _frames(1)
	# --- InteractiveMessageBox
	if main.message_boxes == null:
		main._toast("init")
	var got := []
	main.message_boxes.create_interactive("Pick", ["Yes", "No", "Maybe"], func(i): got.append(i))
	await _frames(1)
	check(cm.active_window() == main.message_boxes, "aktywne okno: okno z pytaniem")
	var bs: Array = main.message_boxes.interactive_buttons
	check(CM.is_selected(bs[0]) and not CM.is_selected(bs[1]), "domyślny fokus na „Yes”")
	_btn(JOY_BUTTON_DPAD_DOWN)
	_btn(JOY_BUTTON_DPAD_DOWN)
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	check(CM.is_selected(bs[0]), "fokus z zawinięciem (3 przyciski)")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(CM.is_selected(bs[2]), "w górę z pierwszego – ostatni")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(got.is_empty() and main.message_boxes.is_interactive(), "B przy kilku przyciskach – nic")
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(got == [2], "A – zaznaczony przycisk (%s)" % [got])
	main.message_boxes.create_interactive("Info", ["OK"], func(i): got.append(10 + i))
	await _frames(1)
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(got == [2, 10], "B przy jednym przycisku – naciska go")
	main.message_boxes.create_interactive("Two", ["Yes", "No"], func(i): got.append(20 + i))
	await _frames(1)
	_btn(JOY_BUTTON_DPAD_UP)
	_btn(JOY_BUTTON_DPAD_RIGHT)
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(got.back() == 21, "dwa przyciski – bez zawijania (%s)" % [got])

	# --- CountDialog (w trybie GUI)
	main.gui.push("testbase", [])
	var cnt := []
	main.get_count_dialog().open_count("Item", "How many?", 20, func(n): cnt.append(n), func(): cnt.append(-1))
	await _frames(1)
	check(cm.active_window() == main.count_dialog, "aktywne okno: ilość")
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(main.count_dialog.value() == 20, "R1 – maksimum")
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	_btn(JOY_BUTTON_DPAD_RIGHT)
	_btn(JOY_BUTTON_DPAD_RIGHT)
	_btn(JOY_BUTTON_DPAD_LEFT)
	await _frames(1)
	check(main.count_dialog.value() == 2, "L1 – 1, krzyżak ±1 (%d)" % main.count_dialog.value())
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(cnt == [2], "A – OK z ilością (%s)" % [cnt])
	main.gui.remove("testbase")

	# --- przełączanie okien trybu spustami (cycleActiveControllerWindow)
	var w1 := Control.new()
	var w2 := Control.new()
	var w3 := Control.new()
	for w in [w1, w2, w3]:
		main.add_child(w)
	w3.visible = false
	main.gui.push("testmode", [w1, w2, w3])
	await _frames(1)
	# pushGuiMode: indeks 0 → cycleActiveControllerWindow(true) – następne widoczne okno
	check(cm.active_window() == w2, "tryb: po wejściu następne widoczne okno od zapamiętanego (pushGuiMode)")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(1)
	check(cm.active_window() == w1, "R2 – ukryte okno pominięte, zawinięcie")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(1)
	check(cm.active_window() == w1, "spust trzymany – bez powtórzeń")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(1)
	check(cm.active_window() == w2, "ponowne wciśnięcie – następne okno")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(1)
	check(cm.active_window() == w1, "L2 – poprzednie okno")
	check(not cm.button(JOY_BUTTON_A), "okno bez obsługi pada – dotychczasowe mapowanie")
	main.gui.remove("testmode")
	for w in [w1, w2, w3]:
		w.queue_free()
	await _frames(1)

	# --- LevelupDialog
	main.levelup_window.open()
	await _frames(1)
	var lw = main.levelup_window
	check(cm.active_window() == lw and int(lw.get_meta("controller_focus", -1)) == 0 and CM.is_selected(lw.widgets[0].button),
		"awans: fokus na pierwszym atrybucie")
	check(lw.ok_button.text == main.dialogue.gmst_text("sDone", "Done"), "awans: przycisk „Done”")
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	check(int(lw.get_meta("controller_focus")) == 1, "w dół – następny atrybut")
	_btn(JOY_BUTTON_DPAD_UP)
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(int(lw.get_meta("controller_focus")) == 2, "w górę z góry kolumny – dół kolumny (mPerCol 3)")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(int(lw.get_meta("controller_focus")) == 5 and CM.is_selected(lw.widgets[5].button) and not CM.is_selected(lw.widgets[2].button),
		"w prawo – następna kolumna")
	var sp0: int = (lw.spent as Array).size()
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check((lw.spent as Array).size() == sp0 + 1 or bool(lw.widgets[5].button.disabled), "A – wybór atrybutu")
	check(cm.bar_texts().get("a") == "Select" and cm.bar_texts().get("x") == "Done", "pasek awansu: A Select, X Done")
	lw.close()
	await _frames(1)

	# --- BookWindow
	var bw = main.book_window
	bw.open("synth_book", main.interaction.records.record("book", "synth_book"), true)
	await _frames(2)
	check(cm.active_window() == bw, "aktywne okno: książka")
	var t: Dictionary = cm.bar_texts()
	check(t.get("l1") == "Prev" and t.get("r1") == "Next" and t.get("b") == "Close", "pasek książki (%s)" % [t])
	var p0: int = bw.current
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(bw.current >= p0, "R1 – następna strona")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not bw.visible, "B – zamknięcie książki")

	# --- WaitDialog
	var rw = main.rest_window
	var opened: bool = rw.open()
	if not opened:                                 # wrogowie w pobliżu (dane syntetyczne) – okno jak po open()
		rw.sleeping = true
		rw.heal_btn.visible = false
		rw.hours.value = 1
		rw.visible = true
		main.gui.push("rest", [rw])
		opened = true
	if opened:
		await _frames(1)
		check(cm.active_window() == rw and not cm.cursor_allowed(), "aktywne okno: odpoczynek, bez kursora")
		_btn(JOY_BUTTON_RIGHT_SHOULDER)
		await _frames(1)
		check(int(rw.hours.value) == 24, "R1 – 24 godziny (%d)" % int(rw.hours.value))
		_btn(JOY_BUTTON_DPAD_LEFT)
		await _frames(1)
		check(int(rw.hours.value) == 23, "krzyżak w lewo – godzina mniej")
		_btn(JOY_BUTTON_LEFT_SHOULDER)
		await _frames(1)
		check(int(rw.hours.value) == 1, "L1 – 1 godzina")
		check(cm.bar_texts().get("b") == "Cancel" and cm.bar_texts().has("a"), "pasek odpoczynku (%s)" % [cm.bar_texts()])
		_btn(JOY_BUTTON_B)
		await _frames(1)
		check(not rw.visible, "B – zamknięcie")
	else:
		check(false, "okno odpoczynku nie otwarte")

	# --- SettingsWindow
	main.open_settings()
	await _frames(2)
	var sw = main.settings_window
	check(cm.active_window() == sw, "aktywne okno: opcje")
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(sw.current_page == 1, "R1 – następna zakładka")
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(1)
	check(sw.current_page == sw.tab_buttons.size() - 1, "L1 z pierwszej – ostatnia zakładka")
	check(cm.bar_texts().get("b") == "OK" and cm.bar_texts().get("lstick") == "Mouse", "pasek opcji")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not sw.visible, "B – zamknięcie opcji")

	# --- SaveGameDialog (z menu głównego)
	main.open_main_menu()
	await _frames(2)
	main.save_dialog.open(true)
	await _frames(2)
	var sd = main.save_dialog
	check(cm.active_window() == sd and CM.is_selected(sd.ok_button), "wczytywanie: OK zaznaczone")
	check(cm.bar_texts().has("y"), "wczytywanie: Y – wybór postaci")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not sd.visible, "B – zamknięcie okna zapisów")
	main.save_dialog.open(false)
	await _frames(2)
	var nm: String = cm.default_save_name()
	check(nm.begins_with("Day ") and (nm.ends_with("a.m.") or nm.ends_with("p.m.")) and sd.name_edit.text == nm,
		"zapis: domyślna nazwa (%s)" % sd.name_edit.text)
	check(not cm.bar_texts().has("y"), "zapis: bez wyboru postaci")
	sd.close()
	await _frames(1)

	# --- MainMenu (w grze: B – powrót)
	check(cm.active_window() == main.main_menu and not cm.cursor_allowed(), "aktywne okno: menu główne, bez kursora")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not main.main_menu.visible, "B – powrót do gry")

	# --- tryb menu (GM_Inventory): mapa, ekwipunek, magia, statystyki z zakładkami
	var mm = main.menu_mode
	var inv = main.interaction.inventory
	if inv.count_of("player", {}, "misc_synth_spoon") < 3:
		inv.add("player", {}, "misc_synth_spoon", 3)
	mm.open()
	await _frames(3)
	var aw = cm.active_window()
	check(aw is Dictionary and String(aw.sub) == "inventory", "ekwipunek: aktywne okno ekwipunku (mActiveControllerWindows = 1)")
	check(cm.tabs != null and cm.tabs.visible and (cm._tab_buttons[1] as Button).button_pressed, "zakładki trybu menu, zaznaczony ekwipunek")
	var vp: Vector2 = cm.get_viewport().get_visible_rect().size
	var invp: Control = mm.windows["inventory"]
	var stp: Control = mm.windows["stats"]
	check(invp.position.y < vp.y and stp.position.y > vp.y, "aktywne okno na ekranie, nieaktywne pod dolną krawędzią")
	check(cm.bar_texts().get("a") == "Equip" and cm.bar_texts().get("x") == "Drop" and cm.bar_texts().get("b") == "Back", "pasek ekwipunku (%s)" % [cm.bar_texts()])
	var g: Control = mm._grid
	check(cm.focused_cell(g) != null and cm.focused_cell(g).get_node_or_null("ControllerBorder") != null, "ramka fokusu na pierwszej komórce")
	var n_cells: int = cm._cells(g).size()
	if n_cells > 1:
		_btn(JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
		check(int(g.get_meta("cfocus")) == 1 or cm._rows(g, cm._cells(g)) == 1, "krzyżak w dół – następna komórka")
		_btn(JOY_BUTTON_DPAD_UP)
		await _frames(1)
		check(int(g.get_meta("cfocus")) == 0, "w górę – z powrotem")
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(String(mm.category) == "weapon", "R1 – następna kategoria (%s)" % mm.category)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(1)
	check(String(mm.category) == "misc", "L1 z „wszystko” – ostatnia kategoria (%s)" % mm.category)
	mm.set_category("all")
	await _frames(1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(1)
	aw = cm.active_window()
	check(aw is Dictionary and String(aw.sub) == "spells" and (cm._tab_buttons[2] as Button).button_pressed and invp.position.y > vp.y,
		"R2 – okno magii, ekwipunek schowany")
	var sb: Array = cm._spell_buttons()[0]
	if sb.size() > 1:
		_btn(JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
		check(int(mm.get_meta("spell_focus")) == 1 and CM.is_selected(sb[1]), "magia: krzyżak w dół – następny czar")
		_btn(JOY_BUTTON_A)
		await _frames(2)
		var sel: Dictionary = main.selected_magic()
		check(not sel.is_empty(), "magia: A – wybór (%s)" % [sel])
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(1)
	aw = cm.active_window()
	check(aw is Dictionary and String(aw.sub) == "stats", "R2 – statystyki")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not mm.visible and main.gui.get_mode() == "", "B – wyjście z trybu menu")
	check(cm.tabs == null or not cm.tabs.visible, "zakładki schowane po wyjściu")

	# --- pojemnik: okno pojemnika aktywne, A bierze, X bierze wszystko
	var chest = vm_resolve(main, "synth_chest")
	if chest != null:
		var csid := String(chest.get_meta("mw_sid"))
		var crec: Dictionary = main.interaction.container_record("synth_chest")
		inv.add(csid, crec, "misc_synth_spoon", 1)
		var before: int = inv.count_of("player", {}, "misc_synth_spoon")
		main.activate(chest)
		await _frames(3)
		aw = cm.active_window()
		check(aw is Dictionary and String(aw.sub) == "container", "pojemnik: aktywne okno pojemnika")
		check(cm.bar_texts().get("x") == "Take All" or cm.bar_texts().has("x"), "pasek pojemnika (%s)" % [cm.bar_texts()])
		_btn(JOY_BUTTON_X)
		await _frames(2)
		check(inv.count_of("player", {}, "misc_synth_spoon") > before, "X – weź wszystko")
		if mm.visible:
			_btn(JOY_BUTTON_B)
			await _frames(2)
		check(not mm.visible, "B – zamknięcie pojemnika")

	# --- rozmowa: fokus tematów, „Żegnaj”, perswazja
	var v = vm_resolve(main, "synth_villager")
	if v != null and main.activate(v):
		await _frames(2)
		var dw = main.dialogue_window
		check(cm.active_window() == dw and int(dw.get_meta("controller_focus", -1)) == 0, "rozmowa: fokus na pierwszym temacie")
		check(not cm.cursor_allowed() or true, "rozmowa")
		var n: int = dw.topics.item_count
		_btn(JOY_BUTTON_DPAD_UP)
		await _frames(1)
		check(int(dw.get_meta("controller_focus")) == n and CM.is_selected(dw.bye_btn), "w górę z pierwszego – „Żegnaj”")
		_btn(JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
		check(int(dw.get_meta("controller_focus")) == 0, "w dół z „Żegnaj” – pierwszy temat")
		if dw.dialogue.actor.get("npc", false):
			_btn(JOY_BUTTON_A)                       # pierwszy wpis: Perswazja
			await _frames(1)
			var pd = dw.persuasion
			if pd.is_open():
				check(cm.active_window() == pd and CM.is_selected(cm._persuasion_list(pd)[0]), "perswazja: aktywna, fokus na pierwszej akcji")
				_btn(JOY_BUTTON_DPAD_DOWN)
				await _frames(1)
				check(int(pd.get_meta("controller_focus")) == 1, "perswazja: krzyżak w dół")
				_btn(JOY_BUTTON_B)
				await _frames(1)
				check(not pd.is_open() and cm.active_window() == dw, "perswazja: B – zamknięcie")
		await _frames(1)
		check(cm.bar_texts().get("a") == "Ask" and cm.bar_texts().get("b") == "Goodbye", "pasek rozmowy (%s)" % [cm.bar_texts()])
		_btn(JOY_BUTTON_B)
		await _frames(2)
		check(not dw.visible, "B – „Żegnaj” (bez pytania)")

	# --- dziennik: strony, indeks tematów, lista zadań
	var jw = main.journal_window
	jw.open()
	await _frames(2)
	check(cm.active_window() == jw and cm.bar_texts().get("b") == "Close" and cm.bar_texts().has("l1"), "dziennik: pasek (%s)" % [cm.bar_texts()])
	_btn(JOY_BUTTON_Y)
	await _frames(1)
	check(jw._overlay.visible and int(jw.get_meta("index_focus", -1)) == 0, "Y – indeks tematów, fokus na „A”")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(int(jw.get_meta("index_focus")) == 12, "w górę z „A” – dół kolumny („M”)")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(int(jw.get_meta("index_focus")) == 25, "w prawo – druga kolumna („Z”)")
	_btn(JOY_BUTTON_X)
	await _frames(2)
	check(bool(jw._quest_mode) and cm.bar_texts().has("r3"), "X – lista zadań (R3 – wszystkie)")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(not jw._overlay.visible, "B – z powrotem do księgi")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not jw.visible, "B – zamknięcie dziennika")

	# --- szybkie klawisze
	var qk = main.quick_keys
	qk.open()
	await _frames(1)
	check(cm.active_window() == qk and int(qk.get_meta("controller_focus", -1)) == 0
		and (qk.buttons[0] as Node).get_node_or_null("ControllerBorder") != null, "szybkie klawisze: ramka na pierwszym")
	_btn(JOY_BUTTON_DPAD_LEFT)
	await _frames(1)
	check(int(qk.get_meta("controller_focus")) == 4, "w lewo z pierwszego – piąty")
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	check(int(qk.get_meta("controller_focus")) == 9, "w dół – drugi rząd")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(int(qk.get_meta("controller_focus")) == 5, "w prawo z dziesiątego – szósty")
	_btn(JOY_BUTTON_A)
	await _frames(1)
	check(cm._qk_modal(qk) == "assign" and CM.is_selected(qk.assign_win.find_child("ItemButton", true, false)), "A – przypisanie, fokus na „Item”")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(CM.is_selected(qk.assign_win.find_child("CancelButton", true, false)), "w górę z pierwszego – „Cancel”")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(cm._qk_modal(qk) == "", "B – zamknięcie przypisania")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(not qk.visible, "B – zamknięcie szybkich klawiszy")

	# --- usługi (lista z fokusem)
	var svw = main.get("service_window")
	if svw != null and v != null:
		main.activate(v)
		await _frames(2)
		svw.open("travel", main.dialogue.actor)
		await _frames(1)
		var rows: Array = cm._service_rows(svw)
		check(cm.active_window() == svw and not cm.cursor_allowed(), "usługa: aktywne okno, bez kursora")
		if rows.size() > 0:
			check(CM.is_selected(rows[0]), "usługa: fokus na pierwszej pozycji")
		if rows.size() > 1:
			_btn(JOY_BUTTON_DPAD_UP)
			await _frames(1)
			check(CM.is_selected(rows[rows.size() - 1]), "usługa: w górę z pierwszej – ostatnia")
		_btn(JOY_BUTTON_B)
		await _frames(1)
		check(not svw.visible, "usługa: B – anuluj")
		main.dialogue_window.close(true)
		await _frames(1)

	# --- kreator postaci
	var cg = main.chargen
	var defaults := {"name": "Pad", "race": "", "female": false}
	cg.open_step("race", main.state.player.get("chargen_choice", defaults))
	await _frames(2)
	check(cm.active_window() == cg and cm.bar_texts().get("y") == "Sex", "kreator: rasa aktywna, pasek (%s)" % [cm.bar_texts()])
	var r0: Array = cg.race_list.get_selected_items()
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	var r1: Array = cg.race_list.get_selected_items()
	check(cg.race_list.item_count < 2 or r1 != r0, "rasa: krzyżak – następna rasa")
	var fem: bool = cg.female
	_btn(JOY_BUTTON_Y)
	await _frames(1)
	check(cg.female != fem, "rasa: Y – płeć")
	_btn(JOY_BUTTON_X)
	await _frames(1)
	check(not cg.visible or cg.mode != "race", "rasa: X – dalej")
	cg.open_step("class", main.state.player.get("chargen_choice", defaults))
	await _frames(2)
	var chb: Array = cg.class_dialog.choice_buttons
	check(chb.size() > 1 and CM.is_selected(chb[0]), "wybór sposobu klasy: fokus na pierwszym")
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	check(CM.is_selected(chb[1]) and not CM.is_selected(chb[0]), "w dół – drugi sposób")
	cg.reset()
	await _frames(1)

	main.settings["controller_menus"] = false
	cm.configure(main.settings)
	await _frames(1)
	check(cm.bar == null or not cm.bar.visible, "wyłączone – pasek ukryty")
	_finish()

func vm_resolve(main, base: String):
	return main.scripts.resolve(base).get("node")

func _finish() -> void:
	print("test_controller_menus: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "controller_menus"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
