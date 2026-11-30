extends CanvasLayer
## Menu sterowane padem jak OpenMW 0.51 „controller menus” ([GUI] controller menus = false domyślnie;
## controllermanager.cpp gamepadToGuiControl, windowmanagerimp.cpp getActiveControllerWindow /
## cycleActiveControllerWindow / updateControllerButtonsOverlay, controllerbuttonsoverlay.cpp,
## inventorytabsoverlay.cpp, WindowBase: getControllerButtons, onControllerButtonEvent, mDisableGamepadCursor):
##  - aktywne okno: okno modalne (pytanie, ilość, zapis/wczytanie), okno opcji, menu główne, inaczej okno
##    wierzchniego trybu GUI o zapamiętanym indeksie (spusty L2/R2 przełączają okna trybu – próg
##    [GUI] controller trigger press / release, dźwięk „Menu Size”);
##  - przyciski pada najpierw do aktywnego okna (onControllerButtonEvent); okno bez obsługi pada w porcie –
##    dotychczasowe mapowanie (krzyżak = strzałki, A = Spacja/klik, B = wyjście…);
##  - pasek podpowiedzi na dole (BlackBG 48 j., ikony 24 × 24 w kolorze #ccb589, α 0,7, napisy HeaderText,
##    odstęp 16) z przyciskami zdefiniowanymi przez okno; ikony wg typu pada (PlayStation, Xbox, Switch Pro,
##    inne – Steam);
##  - kursor pada: okno może go wyłączyć (mDisableGamepadCursor), A działa jak klik tylko gdy kursor był
##    widoczny (ruszony lewą gałką).
## Obsłużone okna (część 1): InteractiveMessageBox, ConfirmationDialog, CountDialog, MainMenu, WaitDialog,
## BookWindow/ScrollWindow, LevelupDialog, SaveGameDialog, SettingsWindow. Pozostałe okna (ekwipunek,
## handel, rozmowa, dziennik, mapa, statystyki, magia, szybkie klawisze, kreator postaci, usługi, alchemia,
## zaklinanie, tworzenie czarów) – dotychczasowe sterowanie (roadmapa 3.5, część 2).

const UI := preload("res://scripts/mw/mw_ui.gd")
const L10n := preload("res://scripts/mw/mw_l10n.gd")

## Kolejność pól paska jak w openmw_controllerbuttons.layout.
const BAR_ORDER := ["lstick", "rstick", "dpad", "a", "menu", "view", "l1", "r1", "y", "l3", "r3", "l2", "r2", "x", "b"]

var main = null
var enabled := false               # [GUI] controller menus
var trigger_press := 30720         # [GUI] controller trigger press (1–32767)
var trigger_release := 26624       # [GUI] controller trigger release
var active := {"inventory": 1}     # mActiveControllerWindows (tryb ekwipunku – strona ekwipunku)
var cursor_visible := false        # WindowManager::getCursorVisible (kursor ruszony gałką)
var controller_type := ""          # "psx" | "xbox" | "switch" | "" (SDL_GameControllerGetType)
var bar: Panel = null              # ControllerButtonsOverlay
var _bar_box: HBoxContainer = null
var _bar_items := {}               # pole → [HBox, TextureRect, Label]
var _bar_sig := ""
var _rt := false                   # mRightTriggerGuiPressed / mLeftTriggerGuiPressed
var _lt := false
var history: Array = []            # testy: [zdarzenie, …]

func _ready() -> void:
	layer = 45                      # warstwa ControllerButtons (nad oknami, pick = false)
	process_mode = Node.PROCESS_MODE_ALWAYS

func configure(settings: Dictionary) -> void:
	enabled = bool(settings.get("controller_menus", false))
	trigger_press = clampi(int(settings.get("controller_trigger_press", 30720)), 1, 32767)
	trigger_release = int(settings.get("controller_trigger_release", 26624))
	if not enabled and bar != null:
		bar.visible = false

## SDL_GameControllerGetType z nazwy urządzenia Godota.
static func type_from_name(n: String) -> String:
	var s := n.to_lower()
	if s.contains("playstation") or s.contains("dualshock") or s.contains("dualsense") or s.contains("ps3") \
			or s.contains("ps4") or s.contains("ps5"):
		return "psx"
	if s.contains("xbox") or s.contains("x-box"):
		return "xbox"
	if s.contains("switch") and s.contains("pro"):
		return "switch"
	return ""

## getControllerButtonIcon / getControllerAxisIcon.
func icon_path(field: String) -> String:
	var psx := controller_type == "psx"
	var xbox := controller_type == "xbox"
	var sw := controller_type == "switch"
	match field:
		"a": return "omw_psx_button_x" if psx else "omw_steam_button_a"
		"b": return "omw_psx_button_circle" if psx else "omw_steam_button_b"
		"x": return "omw_psx_button_square" if psx else "omw_steam_button_x"
		"y": return "omw_psx_button_triangle" if psx else "omw_steam_button_y"
		"dpad": return "omw_psx_button_dpad" if psx else "omw_steam_button_dpad"
		"menu": return "omw_steam_button_view"          # SDL_CONTROLLER_BUTTON_BACK
		"view": return "omw_steam_button_menu"          # SDL_CONTROLLER_BUTTON_START
		"l1": return "omw_xbox_button_lb" if xbox else ("omw_switch_button_l" if sw else "omw_steam_button_l1")
		"r1": return "omw_xbox_button_rb" if xbox else ("omw_switch_button_r" if sw else "omw_steam_button_r1")
		"l2": return "omw_xbox_button_lt" if xbox else ("omw_switch_button_zl" if sw else "omw_steam_button_l2")
		"r2": return "omw_xbox_button_rt" if xbox else ("omw_switch_button_zr" if sw else "omw_steam_button_r2")
		"l3": return "omw_steam_button_l3"
		"r3": return "omw_steam_button_r3"
		"lstick": return "omw_steam_button_lstick"
		"rstick": return "omw_steam_button_rstick"
	return ""

static func _icon(name: String) -> Texture2D:
	var p := "res://ui/omw/%s.png" % name
	if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(p))
	return ImageTexture.create_from_image(img) if img != null else null

## Tekst z #{kontekst:klucz} (setCaptionWithReplacing).
static func resolve_text(t: String) -> String:
	var re := RegEx.new()
	re.compile("#\\{([A-Za-z]+):([A-Za-z0-9_]+)\\}")
	var out := t
	for m in re.search_all(t):
		out = out.replace(m.get_string(0), L10n.ctx_text(m.get_string(1), m.get_string(2), m.get_string(2)))
	return out

# --- aktywne okno -------------------------------------------------------------------------------------------

func _open(o) -> bool:
	if o == null or not is_instance_valid(o):
		return false
	if o.has_method("is_open"):
		return bool(o.is_open())
	return bool(o.get("visible"))

## getActiveControllerWindow.
func active_window():
	if main == null:
		return null
	var mb = main.get("message_boxes")
	if mb != null and mb.is_interactive():
		return mb
	for k in ["confirm", "count_dialog", "save_dialog"]:
		var w = main.get(k)
		if _open(w):
			return w
	var sw = main.get("settings_window")
	if sw != null and sw.visible:
		return sw
	var gui = main.get("gui")
	if gui != null and not gui.stack.is_empty():
		var e: Dictionary = gui.stack.back()
		var wins: Array = e.windows
		if wins.is_empty():
			return null
		var mode := String(e.mode)
		var i := clampi(int(active.get(mode, 0)), 0, wins.size() - 1)
		if not _win_visible(wins[i]):
			cycle(true)
			i = clampi(int(active.get(mode, 0)), 0, wins.size() - 1)
		return wins[i]
	var mm = main.get("main_menu")
	if mm != null and mm.visible:
		return mm
	return null

func _win_visible(w) -> bool:
	return w != null and is_instance_valid(w) and bool(w.get("visible")) and not (w is Node and (w as Node).has_meta("gui_suspended"))

## cycleActiveControllerWindow.
func cycle(next: bool) -> void:
	var gui = main.get("gui") if main != null else null
	if not enabled or gui == null or gui.stack.is_empty():
		return
	var e: Dictionary = gui.stack.back()
	var mode := String(e.mode)
	var wins: Array = e.windows
	var idx := 0
	if wins.size() > 1:
		idx = int(active.get(mode, 0))
		for i in wins.size():
			idx = posmod(idx + (1 if next else -1), wins.size())
			if _win_visible(wins[idx]):
				break
	if int(active.get(mode, 0)) != idx:
		set_active(mode, idx)

## setActiveControllerWindow.
func set_active(mode: String, idx: int) -> void:
	var gui = main.get("gui") if main != null else null
	if not enabled or gui == null:
		return
	var wins: Array = []
	for e in gui.stack:
		if String(e.mode) == mode:
			wins = e.windows
	if wins.is_empty():
		return
	idx = clampi(idx, 0, wins.size() - 1)
	active[mode] = idx
	for i in wins.size():
		if i != idx and wins[i] != null and is_instance_valid(wins[i]) and wins[i].has_method("set_active_controller_window"):
			wins[i].set_active_controller_window(false)
	if wins[idx] != null and wins[idx].has_method("set_active_controller_window"):
		wins[idx].set_active_controller_window(true)
	cursor_visible = false
	history.append(["active", mode, idx])
	if wins.size() > 1 and main.get("audio") != null and main.audio != null:
		main.audio.play("Menu Size")

## isGamepadCursorAllowed aktywnego okna (mDisableGamepadCursor).
func cursor_allowed() -> bool:
	var w = active_window()
	if w == null:
		return true
	var h := _handler(w)
	if not h.is_empty():
		return bool(h.get("cursor", true))
	return true

# --- wejście ------------------------------------------------------------------------------------------------

## gamepadToGuiControl (przycisk) w trybie controller menus: true – obsłużony przez okno.
func button(b: int) -> bool:
	if not enabled:
		return false
	var treat_as_mouse := cursor_visible
	cursor_visible = false
	var w = active_window()
	if w == null:
		return false
	var h := _handler(w)
	if h.is_empty():
		return false                 # okno bez obsługi pada (część 2) – dotychczasowe mapowanie
	if bool(h.get("cursor", true)) and treat_as_mouse and b == JOY_BUTTON_A:
		return false                 # A jak kliknięcie myszą w miejscu kursora
	history.append(["button", b])
	return bool(h.button.call(w, b))

## gamepadToGuiControl (oś): spusty przełączają okna trybu; true – zdarzenie zużyte.
func trigger(axis: int, value: float) -> bool:
	if not enabled:
		return false
	var v := int(value * 32767.0)
	var rel := clampi(trigger_release, 0, trigger_press - 1)
	if axis == JOY_AXIS_TRIGGER_RIGHT:
		if v >= trigger_press and not _rt:
			cycle(true)
			_rt = true
		elif v <= rel:
			_rt = false
		return true
	if axis == JOY_AXIS_TRIGGER_LEFT:
		if v >= trigger_press and not _lt:
			cycle(false)
			_lt = true
		elif v <= rel:
			_lt = false
		return true
	return false

## Lewa gałka przesuwa kursor (gdy okno na to pozwala) – kursor widoczny, A klika.
func note_cursor_moved() -> void:
	cursor_visible = true

## Prawa gałka w pionie: okno z polem przewijania (mControllerScrollWidget) – przewija je.
func scroll_widget():
	var w = active_window()
	if w == null:
		return null
	var h := _handler(w)
	return h.scroll.call(w) if h.has("scroll") else null

# --- pasek podpowiedzi --------------------------------------------------------------------------------------

func controller_buttons(w) -> Dictionary:
	var h := _handler(w)
	return h.buttons.call(w) if not h.is_empty() else {}

func _process(_dt: float) -> void:
	if main == null:
		return
	var gp = main.get("gamepad")
	var gui_mode: bool = gp != null and gp._gui_mode()
	if not enabled or not gui_mode:
		if bar != null:
			bar.visible = false
		return
	var dev: int = load("res://scripts/mw/mw_gamepad.gd").active_device
	controller_type = type_from_name(Input.get_joy_name(dev)) if dev >= 0 and dev < 1000 else ""
	var w = active_window()
	update_bar(controller_buttons(w) if w != null else {})

## ControllerButtonsOverlay::setButtons: widoczny, gdy okno zdefiniowało choć jeden przycisk.
func update_bar(defs: Dictionary) -> void:
	var sig := controller_type + JSON.stringify(defs) + str(UI.ui_scale())
	if sig == _bar_sig and bar != null:
		return
	_bar_sig = sig
	if bar != null:
		bar.queue_free()
	_bar_items = {}
	var s := UI.ui_scale()
	bar = Panel.new()
	bar.name = "ControllerButtons"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.BLACK                     # skórka BlackBG
	bar.add_theme_stylebox_override("panel", sb)
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -48.0 * s
	add_child(bar)
	_bar_box = HBoxContainer.new()
	_bar_box.name = "ButtonBox"
	_bar_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar_box.add_theme_constant_override("separation", roundi(16 * s))
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_bar_box)
	var count := 0
	for f in BAR_ORDER:
		var t := String(defs.get(f, ""))
		var hb := HBoxContainer.new()
		hb.name = "Btn" + f
		hb.add_theme_constant_override("separation", 0)
		hb.visible = not t.is_empty()
		var img := TextureRect.new()
		img.texture = _icon(icon_path(f))
		img.custom_minimum_size = Vector2(24, 24) * s
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		img.modulate = Color("#ccb589", 0.7)
		hb.add_child(img)
		var l := Label.new()
		l.text = resolve_text(t)
		l.add_theme_color_override("font_color", UI.color("header"))
		l.add_theme_color_override("font_shadow_color", Color.BLACK)
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		l.add_theme_font_size_override("font_size", roundi(16 * s))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(l)
		_bar_box.add_child(hb)
		_bar_items[f] = [hb, img, l]
		if not t.is_empty():
			count += 1
	bar.visible = count > 0

## Wysokość paska (getControllerMenuHeight odejmuje ją od wysokości menu).
func bar_height() -> float:
	return bar.size.y if bar != null and bar.visible else 0.0

func bar_texts() -> Dictionary:
	var out := {}
	for f in _bar_items:
		if (_bar_items[f][0] as Control).visible:
			out[f] = (_bar_items[f][2] as Label).text
	return out

# --- okna: zaznaczenie przycisku (setStateSelected) ------------------------------------------------------

static func set_selected(b: Control, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	b.set_meta("controller_selected", on)
	if b is Button:
		if on:
			b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
			b.add_theme_color_override("font_color", b.get_theme_color("font_pressed_color"))
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_color_override("font_color")
	elif b is TextureButton:
		var tb := b as TextureButton
		if on:
			if not tb.has_meta("tex_normal"):
				tb.set_meta("tex_normal", tb.texture_normal)
			tb.texture_normal = tb.texture_hover if tb.texture_hover != null else tb.texture_normal
		elif tb.has_meta("tex_normal"):
			tb.texture_normal = tb.get_meta("tex_normal")
			tb.remove_meta("tex_normal")

static func is_selected(b: Control) -> bool:
	return b != null and bool(b.get_meta("controller_selected", false))

## MWGui::wrap.
static func wrap_index(index: int, count: int, delta: int) -> int:
	if count <= 0:
		return 0
	return posmod(index + delta, count)

func _click_sound() -> void:
	if main.get("audio") != null and main.audio != null:
		main.audio.play("Menu Click")

func _key(k: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	e.shift_pressed = shift
	if main.get("keyboard_nav") != null:
		main.keyboard_nav.inject_key(e)

# --- obsługa okien ------------------------------------------------------------------------------------------

## {button: Callable(w, b) -> bool, buttons: Callable(w) -> Dictionary, cursor: bool, scroll: Callable(w)} albo {}.
func _handler(w) -> Dictionary:
	if w == null:
		return {}
	if w == main.get("message_boxes"):
		return {"button": _msgbox_button, "buttons": func(_w): return {"a": "#{Interface:OK}"}, "cursor": false}
	if w == main.get("confirm"):
		return {"button": _confirm_button, "buttons": func(_w): return {"a": "#{Interface:OK}", "b": "#{Interface:Cancel}"}, "cursor": false}
	if w == main.get("count_dialog"):
		return {"button": _count_button, "buttons": func(_w): return {"a": "#{Interface:OK}", "b": "#{Interface:Cancel}"}}
	if w == main.get("save_dialog"):
		return {"button": _save_button, "buttons": _save_buttons}
	if w == main.get("settings_window"):
		return {"button": _settings_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:OK}", "lstick": "#{Interface:Mouse}"}}
	if w == main.get("main_menu"):
		return {"button": _main_menu_button, "buttons": func(_w): return {}, "cursor": false}
	if w == main.get("rest_window"):
		return {"button": _wait_button, "buttons": _wait_buttons, "cursor": false}
	if w == main.get("levelup_window"):
		return {"button": _levelup_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "x": "#{Interface:Done}"}, "cursor": false}
	if w == main.get("book_window"):
		if bool(w.is_scroll):
			return {"button": _scroll_button, "buttons": _scroll_buttons, "scroll": func(bw): return bw._scroll_view}
		return {"button": _book_button, "buttons": _book_buttons}
	return {}

## Okno otwarte – początkowe zaznaczenie (konstruktory/onOpen w trybie controller menus).
func window_opened(w) -> void:
	if not enabled or w == null:
		return
	if w == main.get("message_boxes"):
		var bs: Array = w.interactive_buttons
		if bs.size() > 1:
			var f := 0
			var kws := []
			if main.get("dialogue") != null and main.dialogue != null:
				kws = [main.dialogue.gmst_text("sOk", "OK").to_lower(), main.dialogue.gmst_text("sYes", "Yes").to_lower()]
			for i in bs.size():
				if String((bs[i] as Button).text).to_lower() in kws:
					f = i
					break
			w.set_meta("controller_focus", f)
			for i in bs.size():
				set_selected(bs[i], i == f)
	elif w == main.get("confirm"):
		w.set_meta("ok_focus", true)
		set_selected(_confirm_btn(w, true), true)
		set_selected(_confirm_btn(w, false), false)
	elif w == main.get("save_dialog"):
		if bool(w.saving) and w.name_edit != null:
			w.name_edit.text = default_save_name()
		w.set_meta("ok_focus", true)
		set_selected(w.ok_button, true)
		set_selected(_save_cancel(w), false)
	elif w == main.get("levelup_window"):
		if w.ok_button != null and main.get("dialogue") != null and main.dialogue != null:
			w.ok_button.text = main.dialogue.gmst_text("sDone", "Done")
		w.set_meta("controller_focus", 0)
		for i in (w.widgets as Array).size():
			set_selected(w.widgets[i].button, i == 0)

## SaveGameDialog::onOpen (controller menus, zapis): „#{Calendar:day} N - dzień miesiąc godzina a.m./p.m.”.
func default_save_name() -> String:
	var sc = main.get("scripts")
	var days := int(sc.get_global("dayspassed")) if sc != null else 1
	var dom := int(sc.get_global("day")) if sc != null else 1
	var mon := int(sc.get_global("month")) if sc != null else 0
	var hour := int(float(main.envr.game_hour)) if main.get("envr") != null and main.envr != null else 0
	var pm := hour >= 12
	if hour >= 13:
		hour -= 12
	if hour == 0:
		hour = 12
	return "%s %d - %d %s %d %s" % [L10n.ctx_text("Calendar", "day", "Day"), days, dom, main.month_name(mon), hour,
		L10n.ctx_text("Calendar", "pm" if pm else "am", "p.m." if pm else "a.m.")]

func _msgbox_button(w, b: int) -> bool:
	var bs: Array = w.interactive_buttons
	var f := int(w.get_meta("controller_focus", 0))
	match b:
		JOY_BUTTON_A:
			if not bs.is_empty():
				w.press(mini(f, bs.size() - 1))
		JOY_BUTTON_B:
			if bs.size() == 1:
				w.press(0)
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
			if bs.size() <= 1 or (bs.size() == 2 and f == 0):
				return true
			set_selected(bs[f], false)
			f = wrap_index(f, bs.size(), -1)
			set_selected(bs[f], true)
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
			if bs.size() <= 1 or (bs.size() == 2 and f == 1):
				return true
			set_selected(bs[f], false)
			f = wrap_index(f, bs.size(), 1)
			set_selected(bs[f], true)
	if w.is_interactive():
		w.set_meta("controller_focus", f)
	return true

func _confirm_btn(w, ok: bool) -> Button:
	return w.find_child("OkButton" if ok else "CancelButton", true, false) as Button

func _confirm_button(w, b: int) -> bool:
	var okf := bool(w.get_meta("ok_focus", true))
	match b:
		JOY_BUTTON_A:
			w.press(okf)
		JOY_BUTTON_B:
			w.press(false)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if (b == JOY_BUTTON_DPAD_LEFT and not okf) or (b == JOY_BUTTON_DPAD_RIGHT and okf):
				okf = not okf
				w.set_meta("ok_focus", okf)
				set_selected(_confirm_btn(w, true), okf)
				set_selected(_confirm_btn(w, false), not okf)
	return true

func _count_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_A:
			w.press_ok()
		JOY_BUTTON_B:
			w.press_cancel()
		JOY_BUTTON_LEFT_SHOULDER:
			w.set_count(1)
		JOY_BUTTON_RIGHT_SHOULDER:
			w.set_count(int(w.max_count))
		JOY_BUTTON_DPAD_LEFT:
			w.set_count(int(w.value()) - 1)          # ArrowDown w polu liczby
		JOY_BUTTON_DPAD_RIGHT:
			w.set_count(int(w.value()) + 1)
	return true

func _main_menu_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_A:
			_key(KEY_SPACE)
		JOY_BUTTON_B, JOY_BUTTON_START:
			var ret = (w.buttons as Dictionary).get("return")
			if ret != null and is_instance_valid(ret) and (ret as Control).visible:
				w.on_button("return")
			else:
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
		JOY_BUTTON_DPAD_UP:
			_key(KEY_TAB, true)
		JOY_BUTTON_DPAD_DOWN:
			_key(KEY_TAB)
	return true

func _wait_buttons(w) -> Dictionary:
	var d := {"b": "#{Interface:Cancel}"}
	if bool(w.sleeping):
		d["a"] = "#{Interface:Rest}"
		if (w.heal_btn as Control).visible:
			d["x"] = "#{Interface:UntilHealed}"
	else:
		d["a"] = "#{Interface:Wait}"
	return d

func _wait_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_A:
			(w.rest_btn as Button).pressed.emit()
			_click_sound()
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_X:
			if (w.heal_btn as Control).visible:
				(w.heal_btn as Button).pressed.emit()
				_click_sound()
		JOY_BUTTON_DPAD_LEFT:
			w.slider.value = maxf(w.slider.value - 1, 0)
		JOY_BUTTON_DPAD_RIGHT:
			w.slider.value = minf(w.slider.value + 1, w.slider.max_value - 1)
		JOY_BUTTON_LEFT_SHOULDER:
			w.slider.value = 0
		JOY_BUTTON_RIGHT_SHOULDER:
			w.slider.value = w.slider.max_value - 1
	return true

func _levelup_button(w, b: int) -> bool:
	var n: int = (w.widgets as Array).size()
	if n == 0:
		return true
	var per_col := int(ceil(n / 3.0))               # mPerCol: atrybuty w 3 kolumnach
	var f := int(w.get_meta("controller_focus", 0))
	match b:
		JOY_BUTTON_A:
			if f < n:
				w.attribute_clicked(f)
			if main.get("audio") != null and main.audio != null:
				main.audio.play("Item Gold Up")
			return true
		JOY_BUTTON_X:
			w.ok_clicked()
			return true
		JOY_BUTTON_DPAD_UP:
			set_selected(w.widgets[f].button, false)
			f = f + per_col - 1 if f % per_col == 0 else f - 1
		JOY_BUTTON_DPAD_DOWN:
			set_selected(w.widgets[f].button, false)
			f = f - (per_col - 1) if f % per_col == per_col - 1 else f + 1
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			set_selected(w.widgets[f].button, false)
			f = (f + per_col) % n
		_:
			return true
	f = clampi(f, 0, n - 1)
	set_selected(w.widgets[f].button, true)
	w.set_meta("controller_focus", f)
	return true

func _book_buttons(w) -> Dictionary:
	var d := {"l1": "#{Interface:Prev}", "r1": "#{Interface:Next}", "b": "#{Interface:Close}"}
	if w._take != null and (w._take as Control).visible:
		d["a"] = "#{Interface:Take}"
	return d

func _book_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_A:
			if w._take != null and (w._take as Control).visible:
				w.take()
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_LEFT_SHOULDER:
			w.prev_page()
		JOY_BUTTON_RIGHT_SHOULDER:
			w.next_page()
	return true

func _scroll_buttons(w) -> Dictionary:
	var d := {"b": "#{Interface:Close}", "dpad": "#{Interface:ScrollDown}"}
	if w._take != null and (w._take as Control).visible:
		d["a"] = "#{Interface:Take}"
	return d

func _scroll_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_A:
			if w._take != null and (w._take as Control).visible:
				w.take()
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			# ScrollWindow::onKeyButtonPressed: strzałka ±40 j.
			var sv: ScrollContainer = w._scroll_view
			if sv != null:
				sv.scroll_vertical += roundi((-40.0 if b == JOY_BUTTON_DPAD_UP else 40.0) * float(w.scale_ui))
	return true

func _save_cancel(w) -> Button:
	return w.find_child("CancelButton", true, false) as Button

func _save_buttons(w) -> Dictionary:
	var d := {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}"}
	if not bool(w.saving):
		d["y"] = "#{OMWEngine:LoadingSelectCharacter}"
	return d

func _save_button(w, b: int) -> bool:
	var okf := bool(w.get_meta("ok_focus", true))
	match b:
		JOY_BUTTON_A:
			if okf:
				w.accept()
			else:
				w.close()
			_click_sound()
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_Y:
			var cs: OptionButton = w.character_select
			if cs != null and cs.item_count > 0:
				var i := wrap_index(cs.selected, cs.item_count, 1)
				cs.select(i)
				w._on_character_selected(i)
				_click_sound()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var sl: ItemList = w.save_list
			if sl != null and sl.item_count > 0:
				var cur := sl.get_selected_items()
				var i := (cur[0] if not cur.is_empty() else -1) + (-1 if b == JOY_BUTTON_DPAD_UP else 1)
				i = clampi(i, 0, sl.item_count - 1)
				sl.select(i)
				sl.ensure_current_is_visible()
				sl.item_selected.emit(i)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if (b == JOY_BUTTON_DPAD_LEFT and not okf) or (b == JOY_BUTTON_DPAD_RIGHT and okf):
				okf = not okf
				w.set_meta("ok_focus", okf)
				set_selected(w.ok_button, okf)
				set_selected(_save_cancel(w), not okf)
	return true

func _settings_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_B:
			w.close()
			return true
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var n: int = (w.tab_buttons as Array).size()
			w.show_page(wrap_index(int(w.current_page), n, -1 if b == JOY_BUTTON_LEFT_SHOULDER else 1))
			_click_sound()
			return true
	return false
