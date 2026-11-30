extends SceneTree
## Etap 10 (3.5, część 2c): [GUI] controller menus w oknach rzemiosła i ich oknach modalnych – AlchemyWindow
## (ItemView, B zdejmuje składnik z prawej, lista filtrów, L1/R1 ilość), Repair i Recharge (ItemChargeView,
## ItemSelectionDialog na siatce ItemView), EnchantingDialog i SpellCreationDialog (EffectEditorBase: dwie
## kolumny), EditEffectDialog (fokus, suwaki, zawijanie MyGUI::ScrollBar), SelectAttributeDialog,
## oraz podpowiedzi pada (controller tooltips, R3) w ekwipunku.
## godot --headless --path godot -s res://tests/test_controller_craft.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var _pc0: Dictionary = main.player_stats(); var _pc: Dictionary = main.character.build(main.default_choice()); _pc["equipment"] = _pc0.get("equipment", {}); main.state.player["character"] = _pc
	var gp = main.gamepad
	gp.set_meta("test_device", 0)
	gp.refresh_device()
	var cm = main.controller_menus
	main.settings["controller_menus"] = true
	cm.configure(main.settings)
	check(cm.enabled and not cm.tooltips_setting and not cm.tooltip_enabled, "controller tooltips domyślnie wyłączone")
	var inv = main.interaction.inventory
	var mm = main.menu_mode

	# --- podpowiedzi pada w ekwipunku (R3)
	inv.add("player", {}, "misc_synth_spoon", 2)
	mm.open()
	await _frames(3)
	check(cm.bar_texts().get("r3") == "Info", "pasek ekwipunku: R3 – Info (%s)" % [cm.bar_texts()])
	var g: Control = mm._grid
	check(not cm.tooltip_visible and cm.tooltip_control() == null, "bez R3 podpowiedź ukryta")
	await _frames(2)
	check(not main.tooltips.box.visible, "kursor ukryty, podpowiedź pada wyłączona – brak podpowiedzi")
	_btn(JOY_BUTTON_RIGHT_STICK)
	await _frames(3)
	check(cm.tooltip_enabled and cm.tooltip_visible and cm.tooltip_target == cm.focused_cell(g), "R3 – podpowiedź przy komórce z fokusem")
	check(main.tooltips.box.visible, "podpowiedź pokazana bez myszy")
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(5, 0)
	cm._input(mv)
	check(cm.cursor_visible and not cm.tooltip_visible, "ruch myszy: kursor widoczny, podpowiedź pada schowana")
	if cm._cells(g).size() > 1:
		_btn(JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
		check(cm.tooltip_visible, "krzyżak – restoreControllerTooltips")
	_btn(JOY_BUTTON_RIGHT_STICK)
	await _frames(2)
	check(not cm.tooltip_enabled and not cm.tooltip_visible, "R3 drugi raz – wyłączone")
	_btn(JOY_BUTTON_RIGHT_STICK)
	await _frames(1)
	mm.close()
	await _frames(2)
	check(not cm.tooltip_visible and cm.tooltip_enabled == cm.tooltips_setting, "wszystkie okna zamknięte – stan z ustawienia")

	# --- alchemia
	for id in ["synth_ing_a", "synth_ing_b", "synth_ing_c"]:
		inv.add("player", {}, id, 2)
	inv.add("player", {}, "synth_mortar", 1)
	var aw = main.alchemy_window
	aw.open()
	await _frames(3)
	check(cm.active_window() == aw, "alchemia: aktywne okno")
	var bt: Dictionary = cm.bar_texts()
	check(bt.get("a") == "Select" and bt.get("x") == "Create" and bt.get("r3") == "Info" and bt.has("y"), "alchemia: pasek (%s)" % [bt])
	var ag: Control = aw._grid
	check(cm.focused_cell(ag) != null and cm.focused_cell(ag).get_node_or_null("ControllerBorder") != null, "alchemia: ramka na pierwszym składniku")
	_btn(JOY_BUTTON_A)
	await _frames(2)
	check(not String(aw.slots[0]).is_empty(), "A – składnik w pierwszym miejscu (%s)" % [aw.slots])
	_btn(JOY_BUTTON_A)
	await _frames(2)
	check(not String(aw.slots[1]).is_empty(), "A – drugi składnik (%s)" % [aw.slots])
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(not String(aw.slots[0]).is_empty() and String(aw.slots[1]).is_empty() and aw.visible, "B – zdjęty składnik z prawej (%s)" % [aw.slots])
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(aw.brew_count() == 3, "R1 ×2 – ilość 3 (%d)" % aw.brew_count())
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(1)
	check(aw.brew_count() == 1, "L1 – ilość nie mniejsza niż 1")
	var opt: OptionButton = aw._filter_opt
	check(opt.item_count > 1, "alchemia: lista filtrów ma pozycje (%d)" % opt.item_count)
	if opt.item_count > 1:
		_btn(JOY_BUTTON_Y)
		await _frames(1)
		check(cm.alchemy_filter_list(aw) == -1, "Y – lista filtrów otwarta, bez zaznaczenia")
		_btn(JOY_BUTTON_DPAD_DOWN)
		_btn(JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
		check(opt.selected == 1 and aw.filter_value == opt.get_item_text(1), "w dół ×2 – druga pozycja, filtr od razu (%s)" % aw.filter_value)
		_btn(JOY_BUTTON_A)
		await _frames(1)
		check(cm.alchemy_filter_list(aw) == -2 and aw.filter_value == opt.get_item_text(1), "A – wybór, lista zamknięta")
		_btn(JOY_BUTTON_Y)
		await _frames(1)
		check(opt.selected == -1 and aw.filter_value == "", "Y z aktywnym filtrem – wyczyszczenie")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(String(aw.slots[0]).is_empty() and aw.visible, "B – ostatni składnik zdjęty")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not aw.visible, "B bez składników – zamknięcie")

	# --- naprawa narzędziem (ItemChargeView, ItemSelectionDialog)
	inv.add("player", {}, "synth_sword", 1)
	var me: Dictionary = main.combat.player_fighter()
	check(main.equip_item("synth_sword") == "", "miecz założony")
	var slot: int = main.equipped_slot_of("synth_sword")
	main.combat._set_item_health(me, slot, 100.0)
	main.unequip_slot(slot)
	inv.add("player", {}, "synth_repair_hammer", 2)
	var rw = main.repair_window
	check(rw.open(""), "okno naprawy bez narzędzia")
	await _frames(2)
	check(cm.active_window() == rw and cm.bar_texts().get("y") == "Tool", "naprawa: aktywne okno, pasek (%s)" % [cm.bar_texts()])
	var ls: Array = cm._charge_lines(rw)
	check(ls.size() == rw.lines.size(), "naprawa: linie ItemChargeView (%d)" % ls.size())
	check(ls.size() >= 1 and (ls[0][1] as Node).get_node_or_null("ControllerBorder") != null, "naprawa: fokus na pierwszym przedmiocie")
	_btn(JOY_BUTTON_A)
	await _frames(2)
	var md: Dictionary = cm.active_window() if cm.active_window() is Dictionary else {}
	check(String(md.get("modal", "")) == "selection" and cm.bar_texts().get("r3") == "Info", "A bez narzędzia – ItemSelectionDialog (%s)" % [cm.bar_texts()])
	var sg: Control = rw._select_grid
	check(sg != null and cm.focused_cell(sg) != null and cm.focused_cell(sg).get_node_or_null("ControllerBorder") != null, "wybór narzędzia: siatka ItemView z fokusem")
	_btn(JOY_BUTTON_A)
	await _frames(2)
	check(rw._select == null and rw.tool_id.begins_with("synth_repair_hammer") and rw._tool_box.visible, "A – narzędzie wybrane (%s)" % rw.tool_id)
	var ch0 := int(rw.lines[0].charge) if not rw.lines.is_empty() else -1
	main.repair.test_roll = 0
	_btn(JOY_BUTTON_A)
	await _frames(3)
	main.repair.test_roll = -1
	check(not rw.lines.is_empty() and int(rw.lines[0].charge) == ch0 + 1, "A – naprawa przedmiotu z fokusem (%d → %s)" % [ch0, rw.lines[0].charge if not rw.lines.is_empty() else "-"])
	ls = cm._charge_lines(rw)
	if not ls.is_empty():
		check((ls[0][0] as Label).get_theme_color("font_color") == load("res://scripts/mw/mw_ui.gd").color("link"), "po odświeżeniu fokus zostaje (kolor odnośnika)")
	_btn(JOY_BUTTON_Y)
	await _frames(2)
	check(rw._select != null, "Y – wybór narzędzia")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(rw._select == null and rw.visible, "B – anulowanie wyboru")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not rw.visible, "B – zamknięcie naprawy")

	# --- zaklinanie samodzielne (EffectEditorBase, EditEffectDialog, SelectAttributeDialog)
	var st: Dictionary = main.player_stats()
	st["spells"] = ["synth_heal", "synth_touch", "synth_strength", "synth_open"]
	if not main.state.created.has("creature"):
		main.state.created["creature"] = {}
	main.state.created["creature"]["mwg_test_big_soul"] = {"id": "mwg_test_big_soul", "name": "Duza dusza", "soul": 500}
	var big := "misc_soulgem_synth@mwg_test_big_soul"
	inv.add("player", {}, big, 1)
	var ew = main.enchanting_window
	ew.open_for({}, big)
	await _frames(3)
	check(cm.active_window() == ew, "zaklinanie: aktywne okno")
	bt = cm.bar_texts()
	check(bt.get("x") == "Create" and bt.get("l1") == "Item" and bt.get("r1") == "Soul" and bt.has("y"), "zaklinanie samodzielne: pasek (%s)" % [bt])
	var ed = ew.editor
	var av: Array = cm._ed_avail(ed)
	check(av.size() == 4 and CM.is_selected(av[0]), "pierwszy dostępny efekt zaznaczony")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(CM.is_selected(av[3]) and not CM.is_selected(av[0]) and int(ed.get_meta("avail_focus")) == 3, "w górę z pierwszego – ostatni")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(not bool(ed.get_meta("right_col")), "w prawo bez efektów – bez zmiany kolumny")
	# efekt bez atrybutu/umiejętności: leczenie (75)
	var heal_i: int = ed.known.find(75)
	ed.set_meta("avail_focus", heal_i)
	_btn(JOY_BUTTON_A)
	await _frames(2)
	md = cm.active_window() if cm.active_window() is Dictionary else {}
	check(String(md.get("modal", "")) == "effect_edit" and ed.effects.size() == 1, "A – EditEffectDialog, efekt na liście")
	bt = cm.bar_texts()
	check(bt.get("a") == "Select" and bt.get("b") == "Cancel" and bt.get("x") == "OK", "edycja efektu: pasek (%s)" % [bt])
	var el: Array = cm._eedit_list(ed)
	check(CM.is_selected(el[0]) and el[0] == ed._w.range, "fokus na przycisku zasięgu")
	var r0 := int(ed._cur.range)
	_btn(JOY_BUTTON_DPAD_LEFT)
	await _frames(1)
	check(int(ed._cur.range) != r0, "w lewo na zasięgu – następny zasięg")
	_btn(JOY_BUTTON_DPAD_DOWN)
	await _frames(1)
	el = cm._eedit_list(ed)
	var f := int(ed.dialog.get_meta("controller_focus"))
	check(el[f] == ed._w.mag_min_val and not CM.is_selected(el[0]), "w dół – minimum siły")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(int(ed._cur.min) == 1, "w prawo: minimum nie większe niż maksimum")
	_btn(JOY_BUTTON_DPAD_DOWN)
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(int(ed._cur.max) == int(ed._w.mag_max.max_value), "R1 na maksimum – największa wartość (%s)" % [ed._cur])
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	check(int(ed._cur.max) == int(ed._cur.min), "w prawo z końca – MyGUI zawija do 0, maksimum ≥ minimum (%s)" % [ed._cur])
	_btn(JOY_BUTTON_DPAD_UP)
	_btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(1)
	check(int(ed._cur.min) == int(ed._cur.max), "R1 na minimum – do maksimum")
	_btn(JOY_BUTTON_DPAD_UP)
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	el = cm._eedit_list(ed)
	f = int(ed.dialog.get_meta("controller_focus"))
	check(f == el.size() - 2 and CM.is_selected(el[f]), "w górę z zasięgu – OK")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	f = int(ed.dialog.get_meta("controller_focus"))
	check(f == el.size() - 1, "w prawo z OK – Cancel")
	_btn(JOY_BUTTON_X)
	await _frames(2)
	check(not ed.is_dialog_open() and ed.effects.size() == 1 and cm.active_window() == ew, "X – OK, efekt zostaje")
	_btn(JOY_BUTTON_DPAD_RIGHT)
	await _frames(1)
	var ef: Array = cm._ed_effects(ed)
	check(bool(ed.get_meta("right_col")) and not CM.is_selected(av[heal_i]) and not cm.tooltip_visible, "w prawo – kolumna efektów")
	var lab: Array = (ef[0] as Node).find_children("*", "Label", true, false)
	check(not lab.is_empty() and (lab[0] as Label).get_theme_color("font_color") == load("res://scripts/mw/mw_ui.gd").color("link"), "efekt z fokusem w kolorze odnośnika")
	_btn(JOY_BUTTON_A)
	await _frames(2)
	check(ed.is_dialog_open() and ed.editing, "A na efekcie – edycja")
	el = cm._eedit_list(ed)
	check(el.has(ed._w.delete), "przy edycji – Delete na liście")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	f = int(ed.dialog.get_meta("controller_focus"))
	check(el[f] == el[el.size() - 2], "w górę z zasięgu – OK (przy edycji)")
	_btn(JOY_BUTTON_DPAD_LEFT)
	await _frames(1)
	f = int(ed.dialog.get_meta("controller_focus"))
	check(el[f] == ed._w.delete, "w lewo z OK – Delete")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not ed.is_dialog_open() and ed.effects.size() == 1, "B – anulowanie edycji")
	_btn(JOY_BUTTON_DPAD_LEFT)
	await _frames(1)
	check(not bool(ed.get_meta("right_col")) and CM.is_selected(av[heal_i]), "w lewo – z powrotem dostępne efekty")
	# efekt z atrybutem (79) – SelectAttributeDialog
	ed.set_meta("avail_focus", ed.known.find(79))
	_btn(JOY_BUTTON_A)
	await _frames(2)
	md = cm.active_window() if cm.active_window() is Dictionary else {}
	check(String(md.get("modal", "")) == "effect_sub", "A – SelectAttributeDialog")
	var sb: Array = cm._esub_buttons(ed)
	check(sb.size() == 8 and CM.is_selected(sb[0]), "atrybuty: fokus na pierwszym")
	_btn(JOY_BUTTON_DPAD_UP)
	await _frames(1)
	check(CM.is_selected(sb[7]), "w górę z pierwszego – ostatni")
	_btn(JOY_BUTTON_A)
	await _frames(2)
	check(ed.sub == null and ed.is_dialog_open() and int(ed.effects[ed.effects.size() - 1].attribute) == 7, "A – atrybut wybrany, EditEffectDialog")
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(ed.effects.size() == 1, "B – nowy efekt usunięty")
	# L1 – wybór przedmiotu (ItemSelectionDialog)
	inv.add("player", {}, "synth_plain_ring", 1)
	_btn(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	check(ew.selection.is_open() and cm.active_window() is Dictionary, "L1 – wybór przedmiotu")
	_btn(JOY_BUTTON_B)
	await _frames(1)
	check(not ew.selection.is_open(), "B – anulowanie wyboru przedmiotu")
	var cs0: int = int(ew.cast_style)
	var cs_exp: int = main.magic.ench_next_cast_style(ew._state())
	_btn(JOY_BUTTON_Y)
	await _frames(1)
	check(int(ew.cast_style) == cs_exp, "Y – następny sposób rzucania (%d → %d)" % [cs0, ew.cast_style])
	_btn(JOY_BUTTON_B)
	await _frames(2)
	check(not ew.visible, "B – zamknięcie zaklinania")

	# --- tworzenie czarów u kupca (pasek, B)
	var trader := _ref(main, "synth_trader")
	check(trader != null, "kupiec synth_trader w komórce")
	if trader != null and main.open_dialogue(trader):
		var sw = main.spellcreation_window
		if main.trade_window.open("spellmaking") and sw.visible:
			await _frames(2)
			bt = cm.bar_texts()
			check(cm.active_window() == sw and bt.get("x") == "Buy" and bt.get("r3") == "Info", "tworzenie czarów: pasek (%s)" % [bt])
			check(CM.is_selected(cm._ed_avail(sw.editor)[0]), "tworzenie czarów: fokus na pierwszym efekcie")
			_btn(JOY_BUTTON_B)
			await _frames(2)
			check(not sw.visible, "B – zamknięcie")
		main.dialogue_window.close(true)
		await _frames(1)

	check(CM.next_column(0, [9, 9, 9], 27, -1) == 18 and CM.next_column(20, [9, 9, 9], 27, 1) == 2 and CM.next_column(4, [9, 9, 9], 27, 1) == 13,
		"selectNextColumn: zawijanie kolumn umiejętności")
	main.settings["controller_menus"] = false
	cm.configure(main.settings)
	_finish()

func _finish() -> void:
	print("test_controller_craft: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "controller_craft"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
