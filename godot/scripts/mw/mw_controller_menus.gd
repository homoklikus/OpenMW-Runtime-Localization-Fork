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
## Obsłużone okna: InteractiveMessageBox, ConfirmationDialog, CountDialog, MainMenu, WaitDialog,
## BookWindow/ScrollWindow, LevelupDialog, SaveGameDialog, SettingsWindow (część 1); tryb menu – mapa, ekwipunek,
## magia, statystyki z zakładkami (InventoryTabsOverlay), pojemnik, towarzysz, handel z ItemView (część 2a).
## Rozmowa, perswazja, dziennik, szybkie klawisze, usługi (część 2b). Pozostałe (kreator postaci, alchemia,
## zaklinanie, tworzenie czarów, naprawa i ładowanie narzędziem) – dotychczasowe sterowanie (część 2c).

const UI := preload("res://scripts/mw/mw_ui.gd")
const L10n := preload("res://scripts/mw/mw_l10n.gd")

## Kolejność pól paska jak w openmw_controllerbuttons.layout.
const BAR_ORDER := ["lstick", "rstick", "dpad", "a", "menu", "view", "l1", "r1", "y", "l3", "r3", "l2", "r2", "x", "b"]

var main = null
var enabled := false               # [GUI] controller menus
var trigger_press := 30720         # [GUI] controller trigger press (1–32767)
var trigger_release := 26624       # [GUI] controller trigger release
var active := {"inventory": 1}     # mActiveControllerWindows (tryb ekwipunku – strona ekwipunku)
var cursor_visible := false        # WindowManager::mCursorVisible (kursor ruszony gałką)
var cursor_active := true          # WindowManager::mCursorActive (input._setGamepadCursorActive z Lua)

## WindowManager::getCursorVisible: mCursorVisible && mCursorActive.
func get_cursor_visible() -> bool:
	return cursor_visible and cursor_active
var controller_type := ""          # "psx" | "xbox" | "switch" | "" (SDL_GameControllerGetType)
var bar: Panel = null              # ControllerButtonsOverlay
var _bar_box: HBoxContainer = null
var _bar_items := {}               # pole → [HBox, TextureRect, Label]
var _bar_sig := ""
var _rt := false                   # mRightTriggerGuiPressed / mLeftTriggerGuiPressed
var _lt := false
var history: Array = []            # testy: [zdarzenie, …]
var tooltips_setting := false      # [GUI] controller tooltips
var tooltip_enabled := false       # mControllerTooltipEnabled (R3)
var tooltip_visible := false       # mControllerTooltipVisible
var tooltip_target: Control = null # kontrolka, nad którą „przeniesiono” kursor (warpMouseToWidget)

func _ready() -> void:
	layer = 45                      # warstwa ControllerButtons (nad oknami, pick = false)
	process_mode = Node.PROCESS_MODE_ALWAYS

func configure(settings: Dictionary) -> void:
	enabled = bool(settings.get("controller_menus", false))
	trigger_press = clampi(int(settings.get("controller_trigger_press", 30720)), 1, 32767)
	trigger_release = int(settings.get("controller_trigger_release", 26624))
	tooltips_setting = bool(settings.get("controller_tooltips", false))
	tooltip_enabled = tooltips_setting
	tooltip_visible = false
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
	var md := _modal()
	if not md.is_empty():
		return md
	var dw = main.get("dialogue_window")
	if dw != null and dw.get("persuasion") != null and dw.persuasion.is_open():
		return dw.persuasion
	var sw = main.get("settings_window")
	if sw != null and sw.visible:
		return sw
	var cgw = main.get("chargen")
	if cgw != null and cgw.visible and not String(cgw.mode).is_empty():
		return cgw
	var gui = main.get("gui")
	if gui != null and not gui.stack.is_empty():
		var e: Dictionary = gui.stack.back()
		var wins: Array = mode_windows(e)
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

## Okna trybu (GuiModeState::mWindows). Tryb menu portu to jeden węzeł z kilkoma oknami – rozbity na okna jak
## w OpenMW: GM_Inventory {mapa, ekwipunek, magia, statystyki}, GM_Container {pojemnik, ekwipunek},
## GM_Companion {ekwipunek, towarzysz}, GM_Barter {ekwipunek, kupiec}.
var _subs := {}

func _sub(kind: String) -> Dictionary:
	if not _subs.has(kind):
		_subs[kind] = {"sub": kind}
	return _subs[kind]

func mode_windows(e: Dictionary) -> Array:
	var wins: Array = e.windows
	var mm = main.get("menu_mode")
	if mm == null or wins.is_empty() or wins[0] != mm:
		return wins
	match String(e.mode):
		"inventory":
			return [_sub("map"), _sub("inventory"), _sub("spells"), _sub("stats")]
		"container":
			return [_sub("container"), _sub("inventory")]
		"companion":
			return [_sub("inventory"), _sub("companion")]
		"barter":
			return [_sub("inventory"), _sub("barter")]
	return wins

## Panel okna podrzędnego trybu menu (albo okno mapy).
func sub_panel(d: Dictionary) -> Control:
	var mm = main.get("menu_mode")
	var k := String(d.sub)
	if k == "map":
		var mw = main.get("map_window")
		return mw._win if mw != null and mw.get("_win") != null and is_instance_valid(mw._win) else null
	if k == "companion":
		k = "container"
	if mm == null or not (mm.windows as Dictionary).has(k):
		return null
	var w = mm.windows[k]
	return w if is_instance_valid(w) else null

func _win_visible(w) -> bool:
	if w is Dictionary:
		var p := sub_panel(w)
		if String(w.sub) == "map":
			return p != null and bool(main.map_window.visible) and p.is_visible_in_tree()
		return p != null and p.visible and not bool(main.menu_mode.is_hidden(String(w.sub))) if String(w.sub) in ["inventory", "spells", "stats"] else p != null and p.visible
	return w != null and is_instance_valid(w) and bool(w.get("visible")) and not (w is Node and (w as Node).has_meta("gui_suspended"))

## cycleActiveControllerWindow.
func cycle(next: bool) -> void:
	var gui = main.get("gui") if main != null else null
	if not enabled or gui == null or gui.stack.is_empty():
		return
	var e: Dictionary = gui.stack.back()
	var mode := String(e.mode)
	var wins: Array = mode_windows(e)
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
			wins = mode_windows(e)
	if wins.is_empty():
		return
	idx = clampi(idx, 0, wins.size() - 1)
	active[mode] = idx
	_reapply(mode, wins)
	cursor_visible = false
	history.append(["active", mode, idx])
	if wins.size() > 1 and main.get("audio") != null and main.audio != null:
		main.audio.play("Menu Size")

## reapplyActiveControllerWindow: najpierw nieaktywne, na końcu aktywne okno.
func _reapply(mode: String, wins: Array) -> void:
	var idx := clampi(int(active.get(mode, 0)), 0, wins.size() - 1)
	for i in wins.size():
		if i != idx:
			_set_window_active(mode, wins[i], false)
	_set_window_active(mode, wins[idx], true)

func _set_window_active(mode: String, w, on: bool) -> void:
	if w is Dictionary:
		_sub_active(mode, w, on)
	elif w != null and is_instance_valid(w) and w.has_method("set_active_controller_window"):
		w.set_active_controller_window(on)

## pushGuiMode (controller menus): pojemnik – okno pojemnika; inne tryby – pierwsze widoczne okno od zapamiętanego.
func mode_pushed(mode: String) -> void:
	if not enabled:
		return
	var gui = main.get("gui")
	if gui == null or gui.stack.is_empty() or String(gui.stack.back().mode) != mode:
		return
	if mode == "container":
		set_active(mode, 0)
		return
	if int(active.get(mode, 0)) != 0:
		active[mode] = int(active[mode]) - 1
	var before := int(active.get(mode, 0))
	cycle(true)
	if int(active.get(mode, 0)) == before:
		var wins: Array = mode_windows(gui.stack.back())
		if not wins.is_empty():
			_reapply(mode, wins)

## popGuiMode: okna trybu, który znów jest na wierzchu, odzyskują stan aktywności.
func mode_resumed() -> void:
	var gui = main.get("gui")
	if not enabled or gui == null:
		return
	if gui.stack.is_empty():
		# wszystkie okna zamknięte: podpowiedzi ukryte, włączenie wraca do ustawienia gracza
		set_tooltip_visible(false)
		tooltip_enabled = tooltips_setting
		return
	var e: Dictionary = gui.stack.back()
	var wins: Array = mode_windows(e)
	if not wins.is_empty():
		_reapply(String(e.mode), wins)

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
	var treat_as_mouse := get_cursor_visible()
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
	set_tooltip_visible(false)
	cursor_visible = true

## MouseManager::mouseMoved (controller menus): ruch myszy przy ukrytym kursorze odkrywa kursor i chowa
## podpowiedź pada.
func _input(e: InputEvent) -> void:
	if not enabled or not (e is InputEventMouseMotion) or cursor_visible:
		return
	var gp = main.get("gamepad") if main != null else null
	if gp == null or not gp._gui_mode():
		return
	var r := (e as InputEventMouseMotion).relative
	if absf(r.x) > 1.0 or absf(r.y) > 1.0:
		set_tooltip_visible(false)
		cursor_visible = true

# --- podpowiedzi pada (controller tooltips) -------------------------------------------------------------------

func set_tooltip_visible(v: bool) -> void:
	if enabled:
		tooltip_visible = v

## setControllerTooltipEnabled: przełączenie (R3) zmienia też widoczność.
func set_tooltip_enabled(v: bool) -> void:
	if enabled:
		tooltip_enabled = v
		tooltip_visible = v

## restoreControllerTooltips: podpowiedzi włączone, ale schowane ruchem myszy – znów widoczne.
func restore_tooltips() -> void:
	if tooltip_enabled and not tooltip_visible:
		set_tooltip_visible(true)

func toggle_tooltips() -> void:
	set_tooltip_enabled(not tooltip_enabled)

## warpMouseToWidget: podpowiedź pada dotyczy tej kontrolki (port nie przesuwa kursora systemowego).
func warp_to(c: Control) -> void:
	tooltip_target = c

## Punkt podpowiedzi: środek szerokości, ćwierć wysokości kontrolki (MouseManager::warpMouseToWidget).
func tooltip_point() -> Vector2:
	if tooltip_target == null or not is_instance_valid(tooltip_target):
		return Vector2(-1, -1)
	var r := tooltip_target.get_global_rect()
	return r.position + Vector2(r.size.x / 2.0, r.size.y / 4.0)

## Kontrolka podpowiedzi pada albo null (ToolTips::onFrame: kursor ukryty – podpowiedź tylko, gdy widoczna).
func tooltip_control() -> Control:
	if not tooltip_visible or tooltip_target == null or not is_instance_valid(tooltip_target) \
			or not tooltip_target.is_visible_in_tree():
		return null
	return tooltip_target

func _focus_warp(c: Control) -> void:
	restore_tooltips()
	if tooltip_visible and c != null:
		warp_to(c)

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
		if tabs != null:
			tabs.visible = false
		return
	_cg_watch()
	_modal_watch()
	if tabs != null and tabs.visible and String(main.gui.get_mode()) != "inventory":
		tabs.visible = false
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
		# własne nadpisania przycisku (np. kolor MW_ListLine) zapamiętane i przywracane po odznaczeniu
		if on:
			if not b.has_meta("cm_saved"):
				b.set_meta("cm_saved", [b.get_theme_stylebox("normal") if b.has_theme_stylebox_override("normal") else null,
					b.get_theme_color("font_color") if b.has_theme_color_override("font_color") else null])
			b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
			b.add_theme_color_override("font_color", b.get_theme_color("font_pressed_color"))
		else:
			var sv: Array = b.get_meta("cm_saved", [null, null])
			b.remove_meta("cm_saved")
			if sv[0] != null:
				b.add_theme_stylebox_override("normal", sv[0])
			else:
				b.remove_theme_stylebox_override("normal")
			if sv[1] != null:
				b.add_theme_color_override("font_color", sv[1])
			else:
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
	if w is Dictionary:
		if w.has("modal"):
			return _modal_handler(w)
		match String(w.sub):
			"inventory":
				return {"button": _inv_button, "buttons": _inv_buttons}
			"container":
				return {"button": _cont_button, "buttons": _cont_buttons}
			"companion":
				return {"button": _comp_button, "buttons": func(_w): return {"a": "#{Interface:Take}", "b": "#{Interface:Close}", "r3": "#{Interface:Info}", "l2": "#{Interface:Inventory}"}}
			"barter":
				return {"button": _trade_button, "buttons": func(_w): return {"a": "#{Interface:Buy}", "b": "#{Interface:Cancel}", "x": "#{Interface:Offer}", "r3": "#{Interface:Info}", "l2": "#{Interface:Inventory}"}}
			"stats":
				return {"button": _stats_button, "buttons": func(_w): return {"lstick": "#{Interface:Mouse}", "rstick": "#{Interface:ScrollDown}", "b": "#{Interface:Back}"},
					"scroll": func(_w): return _first_scroll(sub_panel(_sub("stats")))}
			"spells":
				return {"button": _spells_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Back}", "r3": "#{Interface:Info}"}}
			"map":
				return {"button": _map_button, "buttons": _map_buttons}
		return {}
	if w == main.get("message_boxes"):
		return {"button": _msgbox_button, "buttons": func(_w): return {"a": "#{Interface:OK}"}, "cursor": false}
	var dlw = main.get("dialogue_window")
	if dlw != null and w == dlw:
		return {"button": _dialogue_button, "buttons": func(_w): return {"a": "#{Interface:Ask}", "b": "#{Interface:Goodbye}", "rstick": "#{Interface:ScrollUp}"},
			"scroll": func(dw2): return dw2.history_label}
	if dlw != null and w == dlw.get("persuasion"):
		return {"button": _persuasion_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}"}, "cursor": false}
	if w == main.get("journal_window"):
		return {"button": _journal_button, "buttons": _journal_buttons}
	var ch := _craft_handler(w)
	if not ch.is_empty():
		return ch
	if w == main.get("chargen"):
		return {"button": _cg_button, "buttons": _cg_buttons, "cursor": _cg_cursor(w)}
	if w == main.get("quick_keys"):
		return {"button": _qk_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}" if _qk_modal(_w) != "" else "#{Interface:OK}"}, "cursor": _qk_modal(w) == ""}
	if w == main.get("service_window"):
		var labels := {"travel": "#{Interface:Travel}", "training": "#{Interface:Buy}", "spells": "#{Interface:Buy}", "repair": "#{Interface:Repair}"}
		return {"button": _service_button, "buttons": func(sw): return {"a": labels.get(String(sw.mode), "#{Interface:Select}"), "b": "#{Interface:Cancel}",
			"r3": "#{Interface:Info}" if String(sw.mode) == "spells" else ""}, "cursor": false}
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
	window_opened_craft(w)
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
	elif main.get("dialogue_window") != null and w == main.dialogue_window.get("persuasion"):
		var pb := _persuasion_list(w)
		w.set_meta("controller_focus", 0)
		for i in pb.size():
			set_selected(pb[i], i == 0)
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

# --- tryb menu: okna podrzędne (część 2) -------------------------------------------------------------------

const TAB_KINDS := ["map", "inventory", "spells", "stats"]
var tabs: Panel = null              # InventoryTabsOverlay
var _tab_buttons: Array = []

## setActiveControllerWindow okien trybu menu: w GM_Inventory aktywne okno wypełnia ekran (z limitami jak
## OpenMW), nieaktywne – pod dolną krawędzią; siatki przedmiotów pokazują ramkę fokusu tylko w aktywnym oknie.
func _sub_active(mode: String, d: Dictionary, on: bool) -> void:
	var k := String(d.sub)
	var p := sub_panel(d)
	if mode == "inventory" and p != null:
		var s := UI.ui_scale()
		var vp := get_viewport().get_visible_rect().size
		var mh := menu_height()
		var size := Vector2.ZERO
		match k:
			"inventory":
				size = Vector2(minf(vp.x, 1600.0 * s), minf(mh, 750.0 * s))
			"stats", "spells":
				size = Vector2(minf(vp.x, 600.0 * s), minf(mh, 750.0 * s))
			"map":
				size = Vector2(minf(vp.x, p.size.x), minf(mh, p.size.y))
		if k != "map":
			p.size = size
		p.position = Vector2(floorf((vp.x - p.size.x) / 2.0), floorf((vp.y - p.size.y) / 2.0) if on else vp.y + 1.0)
		if k == "inventory" and main.menu_mode.has_method("_adjust_inv_panes"):
			main.menu_mode._adjust_inv_panes()
	var g := _grid_of(k)
	if g != null:
		# ItemView::setActiveControllerWindow
		set_tooltip_visible(on and tooltips_setting)
		g.set_meta("controller_active", on)
		_update_focus(g, -1, int(g.get_meta("cfocus", 0)))
	if k == "spells":
		# SpellWindow::setActiveControllerWindow
		set_tooltip_visible(on and tooltips_setting)
		main.menu_mode.set_meta("spells_controller_active", on)
		_spell_focus(int(main.menu_mode.get_meta("spell_focus", 0)))
	if mode == "inventory":
		_update_tabs(TAB_KINDS.find(k) if on else -1)

## getControllerMenuHeight: wysokość ekranu bez paska podpowiedzi i zakładek.
func menu_height() -> float:
	var h := get_viewport().get_visible_rect().size.y - bar_height()
	if tabs != null and tabs.visible:
		h -= tabs.size.y
	return h

## InventoryTabsOverlay (openmw_inventory_tabs.layout): MW_Dialog 48 j. u góry, L2, Map/Inventory/Magic/Stats, R2.
func _update_tabs(sel: int) -> void:
	var gui = main.get("gui")
	var show: bool = enabled and gui != null and String(gui.get_mode()) == "inventory"
	if not show:
		if tabs != null:
			tabs.visible = false
		return
	var s := UI.ui_scale()
	if tabs == null:
		tabs = Panel.new()
		tabs.name = "InventoryTabs"
		tabs.add_theme_stylebox_override("panel", UI.window_box())
		tabs.anchor_right = 1.0
		tabs.offset_bottom = 48.0 * s
		add_child(tabs)
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 0)
		tabs.add_child(hb)
		hb.add_child(_tab_icon("l2", s))
		var names := [["sMap", "Map"], ["sInventory", "Inventory"], ["sMagicMenu", "Magic"], ["sStats", "Stats"]]
		_tab_buttons = []
		for i in names.size():
			var b := Button.new()
			b.name = ["TabMap", "TabInventory", "TabSpells", "TabStats"][i]
			b.flat = true
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(100, 48) * s
			b.text = main.dialogue.gmst_text(names[i][0], names[i][1]) if main.get("dialogue") != null and main.dialogue != null else names[i][1]
			b.add_theme_color_override("font_color", UI.color("normal"))
			b.add_theme_color_override("font_pressed_color", UI.color("active"))
			var idx := i
			b.pressed.connect(func(): set_active("inventory", idx))      # onTabClicked
			hb.add_child(b)
			_tab_buttons.append(b)
		hb.add_child(_tab_icon("r2", s))
	tabs.visible = true
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).set_pressed_no_signal(i == sel)

func _tab_icon(f: String, s: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _icon(icon_path(f))
	t.custom_minimum_size = Vector2(24, 24) * s
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = Color("#ccb589", 0.7)
	return t

# --- ItemView ------------------------------------------------------------------------------------------------

func _grid_of(k: String) -> Control:
	var mm = main.get("menu_mode")
	var g = null
	match k:
		"inventory":
			g = mm._grid
		"container", "companion":
			g = mm._cont_grid
		"barter":
			g = mm.barter.merchant_grid if mm.barter != null else null
	return g if g != null and is_instance_valid(g) else null

func _cells(g: Control) -> Array:
	return g.get_children().filter(func(c): return not c.is_queued_for_deletion() and "item_id" in c)

func _rows(g: Control, cells: Array) -> int:
	var r := 0
	for c in cells:
		if is_zero_approx((c as Control).position.x):
			r += 1
	return maxi(r, 1)

## ItemView::updateControllerFocus: ramka omw_menu_icon_active na komórce, przewinięcie, by kolumna była widoczna.
func _update_focus(g: Control, prev: int, f: int) -> void:
	var cells := _cells(g)
	for c in cells:
		var b := (c as Node).get_node_or_null("ControllerBorder")
		if b != null:
			b.queue_free()
			(c as Node).remove_child(b)
	if cells.is_empty():
		g.set_meta("cfocus", -1)
		return
	f = clampi(f, 0, cells.size() - 1)
	g.set_meta("cfocus", f)
	if not bool(g.get_meta("controller_active", false)):
		return
	var cell: Control = cells[f]
	var br := TextureRect.new()
	br.name = "ControllerBorder"
	br.texture = _icon("omw_menu_icon_active")
	br.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	br.set_anchors_preset(Control.PRESET_FULL_RECT)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(br)
	var sc := g.get_parent() as ScrollContainer
	if sc != null:
		var col := int(f / _rows(g, cells))
		var cs := cell.size.x
		sc.scroll_horizontal = 0 if col <= 3 else int(cs * (col - 3))
	_focus_warp(cell)

## ItemView::onControllerButton (krzyżak) – true, gdy przycisk dotyczył siatki.
func _grid_nav(g: Control, b: int) -> bool:
	var cells := _cells(g)
	if b == JOY_BUTTON_RIGHT_STICK:
		toggle_tooltips()                                        # R3: podpowiedź włącz/wyłącz
		_update_focus(g, -1, int(g.get_meta("cfocus", 0)))
		return true
	if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		restore_tooltips()
	if cells.is_empty():
		return b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	var n := cells.size()
	var rows := _rows(g, cells)
	var f := clampi(int(g.get_meta("cfocus", 0)), 0, n - 1)
	var prev := f
	match b:
		JOY_BUTTON_DPAD_UP:
			f = mini(f + rows - 1, n - 1) if f % rows == 0 else f - 1
		JOY_BUTTON_DPAD_DOWN:
			f = f - f % rows if (f % rows == rows - 1 or f == n - 1) else f + 1
		JOY_BUTTON_DPAD_LEFT:
			if f >= rows:
				f -= rows
		JOY_BUTTON_DPAD_RIGHT:
			if f + rows < n:
				f += rows
			elif int(f / rows) != int((n - 1) / rows):
				f = n - 1
		_:
			return false
	_update_focus(g, prev, f)
	return true

## Komórka z fokusem albo null.
func focused_cell(g: Control) -> Control:
	if g == null:
		return null
	var cells := _cells(g)
	var f := int(g.get_meta("cfocus", -1))
	return cells[f] if f >= 0 and f < cells.size() else null

## Siatka po odświeżeniu (ItemView::update): fokus w zakresie, ramka od nowa.
func grid_refreshed(g: Control) -> void:
	if enabled and g != null and is_instance_valid(g) and g.has_meta("cfocus"):
		_update_focus.call_deferred(g, -1, int(g.get_meta("cfocus", 0)))

func _cycle_category(cur: String, keys: Array, d: int) -> String:
	var i := keys.find(cur)
	return String(keys[posmod((i if i >= 0 else 0) + d, keys.size())])

# --- okna --------------------------------------------------------------------------------------------------

func _inv_buttons(_w) -> Dictionary:
	match String(main.gui.get_mode()):
		"companion":
			return {"a": "#{OMWEngine:InventorySelect}", "b": "#{Interface:Close}", "r2": "#{Interface:Share}", "r3": "#{Interface:Info}"}
		"container":
			return {"a": "#{OMWEngine:InventorySelect}", "b": "#{Interface:Close}", "x": "#{Interface:TakeAll}", "r2": "#{Interface:Container}", "r3": "#{Interface:Info}"}
		"barter":
			return {"a": "#{Interface:Sell}", "b": "#{Interface:Cancel}", "x": "#{Interface:Offer}", "r2": "#{Interface:Barter}", "r3": "#{Interface:Info}"}
	return {"a": "#{Interface:Equip}", "b": "#{Interface:Back}", "x": "#{Interface:Drop}", "r3": "#{Interface:Info}"}

## InventoryWindow::onControllerButtonEvent.
func _inv_button(_w, b: int) -> bool:
	var mm = main.menu_mode
	var mode := String(main.gui.get_mode())
	var g := _grid_of("inventory")
	match b:
		JOY_BUTTON_B:
			main.gui.exit_current()
		JOY_BUTTON_A:
			var c := focused_cell(g)
			if c != null:
				# Use (bez okna ilości – jedna sztuka), Transfer (pojemnik/towarzysz), Sell (handel)
				if mode == "barter":
					c.menu.click_item(String(c.item_id), String(c.source), {})
				else:
					c.menu.activate_item(String(c.item_id), String(c.source), {})
		JOY_BUTTON_X:
			if mode == "inventory":
				var c2 := focused_cell(g)
				if c2 != null:
					var id := String(c2.item_id)
					mm.ask_count(id, mm._stack_avail(main.interaction.inventory.count_of("player", {}, id)), "sDrop", {},
						func(n: int): mm._drop_count(id, n))
			elif mode == "container":
				_cont_button(null, JOY_BUTTON_X)
			elif mode == "barter":
				_trade_button(null, JOY_BUTTON_X)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			mm.set_category(_cycle_category(String(mm.category), (mm._cat_buttons as Dictionary).keys(), -1 if b == JOY_BUTTON_LEFT_SHOULDER else 1))
			_click_sound()
		_:
			if g != null:
				_grid_nav(g, b)
	return true

func _cont_buttons(_w) -> Dictionary:
	var d := {"a": "#{Interface:Take}", "b": "#{Interface:Close}", "x": "#{Interface:TakeAll}", "r3": "#{Interface:Info}", "l2": "#{Interface:Inventory}"}
	var dc = main.menu_mode.windows.get("container").find_child("DisposeCorpseButton", true, false) if main.menu_mode.windows.has("container") else null
	if dc != null and (dc as Control).visible:
		d["r1"] = "#{Interface:DisposeOfCorpse}"
	return d

## ContainerWindow::onControllerButtonEvent.
func _cont_button(_w, b: int) -> bool:
	var mm = main.menu_mode
	var g := _grid_of("container")
	match b:
		JOY_BUTTON_A:
			var c := focused_cell(g)
			if c != null:
				mm.activate_item(String(c.item_id), "container", {})
		JOY_BUTTON_B:
			main.gui.exit_current()
		JOY_BUTTON_X:
			mm.take_all()
		JOY_BUTTON_RIGHT_SHOULDER:
			var dc = mm.windows.get("container").find_child("DisposeCorpseButton", true, false) if mm.windows.has("container") else null
			if dc != null and (dc as Control).visible:
				mm.dispose_corpse()
		_:
			if g != null:
				_grid_nav(g, b)
	return true

## CompanionWindow::onControllerButtonEvent.
func _comp_button(_w, b: int) -> bool:
	var mm = main.menu_mode
	var g := _grid_of("companion")
	match b:
		JOY_BUTTON_A:
			var c := focused_cell(g)
			if c != null:
				mm.activate_item(String(c.item_id), "container", {})
		JOY_BUTTON_B:
			mm.companion_close_clicked()
		_:
			if g != null:
				_grid_nav(g, b)
	return true

## TradeWindow::onControllerButtonEvent.
func _trade_button(_w, b: int) -> bool:
	var tw = main.menu_mode.barter
	if tw == null:
		return true
	var g := _grid_of("barter")
	match b:
		JOY_BUTTON_A:
			var c := focused_cell(g)
			if c != null:
				tw.click_item(String(c.item_id), String(c.source), {})
		JOY_BUTTON_B:
			tw.close()
		JOY_BUTTON_X:
			var bal := int(tw.offer_spin.value)
			if bal == 0:
				return true
			var cd = main.get_count_dialog()
			var gm := func(k: String, fb: String) -> String: return main.dialogue.gmst_text(k, fb) if main.get("dialogue") != null and main.dialogue != null else fb
			# kupno: maksimum = oferta kupca; sprzedaż: maksimum = złoto kupca
			var mx: int = absi(int(tw.trade.merchant_offer(tw.actor, tw.buy, tw.sell))) if bal < 0 else int(tw.trade.merchant_gold(tw.actor))
			cd.open_count(gm.call("sTotalcost", "Total Cost") + ":" if bal < 0 else gm.call("sTotalsold", "Total Sold") + ":",
				gm.call("sOffer", "Offer"), maxi(mx, 1), func(n: int):
					tw.offer_spin.set_value_no_signal(n * (-1 if bal < 0 else 1))      # onOfferSubmitted
					tw._barter_labels()
					tw.make_offer())
			cd.set_count(absi(bal))
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var cats: Array = []
			var bw = main.menu_mode.windows.get("barter")
			if bw != null:
				for x in (bw as Node).find_children("*", "Button", true, false):
					if (x as Button).toggle_mode and (x as Node).get_parent() != null and String((x as Node).get_parent().name) == "Categories":
						cats.append(x)
			if not cats.is_empty():
				var cur := 0
				for i in cats.size():
					if (cats[i] as Button).button_pressed:
						cur = i
				(cats[posmod(cur + (-1 if b == JOY_BUTTON_LEFT_SHOULDER else 1), cats.size())] as Button).pressed.emit()
			_click_sound()
		_:
			if g != null:
				_grid_nav(g, b)
	return true

func _stats_button(_w, b: int) -> bool:
	if b == JOY_BUTTON_B:
		main.gui.exit_current()
	return true

func _first_scroll(p: Node) -> ScrollContainer:
	if p == null:
		return null
	var l := p.find_children("*", "ScrollContainer", true, false)
	return l[l.size() - 1] if not l.is_empty() else null

## SpellView: przyciski czarów w kolejności i indeksy pierwszych przycisków grup.
func _spell_buttons() -> Array:
	var out := []
	var groups := []
	var lst = main.menu_mode.get("_spell_list")
	if lst == null or not is_instance_valid(lst):
		return [out, groups]
	var new_group := true
	for row in (lst as Node).get_children():
		if row.is_queued_for_deletion():
			continue
		if row is HBoxContainer and row.get_child_count() > 0 and row.get_child(0) is Button:
			if new_group:
				groups.append(out.size())
				new_group = false
			out.append(row.get_child(0))
		else:
			new_group = true
	return [out, groups]

func _spell_focus(f: int) -> void:
	var r := _spell_buttons()
	var bs: Array = r[0]
	for x in bs:
		(x as Button).remove_theme_color_override("font_outline_color")
		(x as Button).remove_theme_constant_override("outline_size")
		(x as Control).set_meta("controller_selected", false)
	if bs.is_empty():
		return
	f = clampi(f, 0, bs.size() - 1)
	main.menu_mode.set_meta("spell_focus", f)
	if not bool(main.menu_mode.get_meta("spells_controller_active", false)):
		return
	var fb: Button = bs[f]
	fb.set_meta("controller_selected", true)           # onMouseSetFocus: stan „hover” przycisku
	fb.add_theme_color_override("font_outline_color", UI.color("normal_over") if UI.color("normal_over") != Color() else Color(1, 1, 1, 0.3))
	fb.add_theme_constant_override("outline_size", 1)
	var sc := _first_scroll(fb.get_parent().get_parent())
	if sc != null:
		var line := 0
		for c in fb.get_parent().get_parent().get_children():
			if c == fb.get_parent():
				break
			line += 1
		sc.scroll_vertical = 0 if line <= 5 else int(fb.size.y * (line - 5))
	_focus_warp(fb)

## SpellWindow / SpellView::onControllerButton.
func _spells_button(_w, b: int) -> bool:
	if b == JOY_BUTTON_B:
		main.gui.exit_current()
		return true
	var r := _spell_buttons()
	var bs: Array = r[0]
	var groups: Array = r[1]
	if bs.is_empty():
		return true
	var f := clampi(int(main.menu_mode.get_meta("spell_focus", 0)), 0, bs.size() - 1)
	var delta := 0
	match b:
		JOY_BUTTON_A:
			(bs[f] as Button).pressed.emit()
			_click_sound()
			_spell_focus.call_deferred(f)
			return true
		JOY_BUTTON_DPAD_UP:
			delta = -1
		JOY_BUTTON_DPAD_DOWN:
			delta = 1
		JOY_BUTTON_DPAD_LEFT:
			delta = -10
		JOY_BUTTON_DPAD_RIGHT:
			delta = 10
		JOY_BUTTON_LEFT_SHOULDER:
			var pg := 0
			for gi in groups:
				if int(gi) >= f:
					break
				pg = int(gi)
			f = pg
		JOY_BUTTON_RIGHT_SHOULDER:
			var nf := f
			for gi in groups:
				if int(gi) > f:
					nf = int(gi)
					break
			f = bs.size() - 1 if nf == f else nf
		JOY_BUTTON_RIGHT_STICK:
			toggle_tooltips()
			return true
		_:
			return true
	_spell_focus(_wrap_size(f, bs.size(), delta))
	return true

## MWGui::wrap (size_t): przesunięcie z zawinięciem do 0 / ostatniego przy przekroczeniu.
static func _wrap_size(index: int, mx: int, delta: int) -> int:
	if mx <= 0:
		return 0
	if delta >= 0:
		if delta >= mx or index >= mx - delta:
			return 0
		return index + delta
	var ad := -delta
	index = mini(index, mx)
	if ad > index:
		return mx - 1
	return index - ad

func _map_buttons(_w) -> Dictionary:
	var mw = main.map_window
	var d := {"b": "#{Interface:Back}", "x": "#{Interface:Local}" if bool(mw.world_mode) else "#{Interface:World}", "y": "#{Interface:Center}"}
	if not bool(main.settings.get("allow_zooming", false)):
		d["dpad"] = "#{Interface:Move}"
	return d

## MapWindow::onControllerButtonEvent: X – świat/okolica, Y – wyśrodkowanie, krzyżak – przesunięcie o 100 j.
func _map_button(_w, b: int) -> bool:
	var mw = main.map_window
	match b:
		JOY_BUTTON_B:
			main.gui.exit_current()
		JOY_BUTTON_X:
			mw.set_world(not bool(mw.world_mode))
			_click_sound()
		JOY_BUTTON_Y:
			if mw.has_method("center_view"):
				mw.center_view()
			_click_sound()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			# shiftMap(dx, dy): przesunięcie widoku o 100 (mapa okolicy i świata)
			var st := 100.0 * UI.ui_scale()
			var dv: Vector2 = {JOY_BUTTON_DPAD_UP: Vector2(0, st), JOY_BUTTON_DPAD_DOWN: Vector2(0, -st),
				JOY_BUTTON_DPAD_LEFT: Vector2(st, 0), JOY_BUTTON_DPAD_RIGHT: Vector2(-st, 0)}[b]
			mw.shift_map(dv)
	return true

# --- rozmowa, perswazja, dziennik (część 2b) ----------------------------------------------------------------

const JOURNAL_HEADER := Color(0.6, 0.0, 0.0)       # MWGui::journalHeaderColour

## DialogueWindow::setControllerFocus: przycisk tematu (albo „Żegnaj” – indeks = liczba tematów).
func _dlg_set_focus(dw, i: int, on: bool) -> void:
	var n: int = dw.topics.item_count
	if i < 0 or i > n:
		return
	if i == n:
		set_selected(dw.bye_btn, on)
	elif String(dw.topics.get_item_text(i)) != "":
		var it: Dictionary = dw.topics._items[i]
		if it.get("button") != null:
			set_selected(it.button, on)
			if on:
				(it.button as Control).get_parent().get_parent()            # lista przewijana przez MWList
				var sc = dw.topics.get("_scroll")
				if sc != null:
					sc.ensure_control_visible(it.button)

## onOpen (inny rozmówca) / updateTopicsPane: fokus na tym samym temacie po odświeżeniu, inaczej na górze.
func dialogue_refreshed(dw, new_actor: bool, focused_name: String) -> void:
	if not enabled:
		return
	var n: int = dw.topics.item_count
	var f := 0
	if not new_actor:
		f = clampi(int(dw.get_meta("controller_focus", 0)), 0, n)
		if not focused_name.is_empty():
			for i in n:
				if String(dw.topics.get_item_text(i)) == focused_name:
					f = i
	dw.set_meta("controller_focus", f)
	for i in n + 1:
		_dlg_set_focus(dw, i, i == f)

func dialogue_focused_name(dw) -> String:
	var f := int(dw.get_meta("controller_focus", -1))
	return String(dw.topics.get_item_text(f)) if f >= 0 and f < int(dw.topics.item_count) else ""

func _dialogue_button(dw, b: int) -> bool:
	var choices: Array = dw.dialogue.choices
	var n: int = dw.topics.item_count
	var f := int(dw.get_meta("controller_focus", 0))
	var ch := int(dw.get("controller_choice"))
	match b:
		JOY_BUTTON_A:
			if not choices.is_empty() or bool(dw.dialogue.goodbye_flag):
				var opts: int = dw.choice_count()
				if opts == 1:
					dw.activate_choice(0)
				elif ch >= 0 and ch < opts:
					dw.activate_choice(ch)
			elif f == n:
				dw.close(true)
			elif f >= 0 and f < n:
				dw._on_topic(f)
			_click_sound()
		JOY_BUTTON_B:
			if choices.is_empty():
				dw.close(true)
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var opts2: int = dw.choice_count()
			if opts2 > 0:
				dw.controller_choice = clampi(ch + (-1 if b == JOY_BUTTON_DPAD_UP else 1), 0, opts2 - 1)
				dw._render_history()
				return true
			_dlg_set_focus(dw, f, false)
			if b == JOY_BUTTON_DPAD_UP:
				if f <= 0:
					f = n
				elif String(dw.topics.get_item_text(f - 1)).is_empty():
					f -= 2
				else:
					f -= 1
			else:
				if f >= n:
					f = 0
				elif f == n - 1:
					f = n
				elif String(dw.topics.get_item_text(f + 1)).is_empty():
					f += 2
				else:
					f += 1
			dw.set_meta("controller_focus", f)
			_dlg_set_focus(dw, f, true)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if choices.is_empty():
				_dlg_set_focus(dw, f, false)
				f = (f - 5 if f > 5 else 0) if b == JOY_BUTTON_LEFT_SHOULDER else mini(f + 5, n)
				dw.set_meta("controller_focus", f)
				_dlg_set_focus(dw, f, true)
	return true

func _persuasion_list(w) -> Array:
	var out := []
	for k in ["admire", "intimidate", "taunt", "bribe10", "bribe100", "bribe1000"]:
		if (w.buttons as Dictionary).has(k) and not (w.buttons[k] as Button).disabled:
			out.append(w.buttons[k])
	return out

## PersuasionDialog::onControllerButtonEvent: przyciski dostępnych akcji (łapówki tylko przy złocie).
func _persuasion_button(w, b: int) -> bool:
	var bs := _persuasion_list(w)
	var f := int(w.get_meta("controller_focus", 0))
	match b:
		JOY_BUTTON_A:
			if f < bs.size():
				(bs[f] as Button).pressed.emit()
				_click_sound()
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			if bs.is_empty():
				return true
			set_selected(bs[f], false)
			f = wrap_index(f, bs.size(), -1 if b == JOY_BUTTON_DPAD_UP else 1)
			set_selected(bs[f], true)
			w.set_meta("controller_focus", f)
	return true

func _journal_buttons(j) -> Dictionary:
	var opts: bool = j._overlay != null and (j._overlay as Control).visible
	var d := {"a": "#{Interface:Select}", "x": "#{OMWEngine:JournalQuests}", "y": "#{Interface:Topics}",
		"b": "#{Interface:Back}" if opts or (j._states as Array).size() > 1 else "#{Interface:Close}"}
	if not opts:
		d["l1"] = "#{Interface:Prev}"
		d["r1"] = "#{Interface:Next}"
	elif bool(j._quest_mode):
		d["r3"] = "#{OMWEngine:JournalShowAll}"
	return d

## JournalWindowImpl::onControllerButtonEvent / optionsModeButtonHandler.
func _journal_button(j, b: int) -> bool:
	var opts: bool = j._overlay != null and (j._overlay as Control).visible
	if not opts:
		match b:
			JOY_BUTTON_A:
				return false
			JOY_BUTTON_B:
				if (j._states as Array).size() > 1:
					j._on_journal()
					if bool(j._quest_mode):
						j._on_options()
				else:
					j.close()
			JOY_BUTTON_X:
				j._on_options()
				if not bool(j._quest_mode):
					j._on_quests()
				_journal_list_focus(j, 0)
			JOY_BUTTON_Y:
				j._on_options()
				if bool(j._quest_mode):
					j._on_topics()
				_journal_index_focus(j, int(j.get_meta("index_focus", 0)))
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				j.prev_page()
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				j.next_page()
		return true
	var lists: bool = bool(j._quest_mode) or bool(j._topics_mode)
	var items: Array = (j._list as Node).get_children().filter(func(c): return not c.is_queued_for_deletion())
	var qf := int(j.get_meta("list_focus", 0))
	match b:
		JOY_BUTTON_A:
			if lists:
				if qf < items.size():
					(items[qf] as BaseButton).pressed.emit()
			else:
				var idx := int(j.get_meta("index_focus", 0))
				j._on_index(char(65 + idx))
				_journal_list_focus(j, 0)
		JOY_BUTTON_B:
			j._on_cancel()
			j._quest_mode = false
			if not bool(j._overlay.visible):
				pass
			elif not bool(j._topics_mode):
				_journal_index_focus(j, int(j.get_meta("index_focus", 0)))
		JOY_BUTTON_X:
			if bool(j._quest_mode):
				j._on_cancel()
				j._quest_mode = false
			else:
				j._on_quests()
				_journal_list_focus(j, 0)
		JOY_BUTTON_Y:
			if not bool(j._quest_mode):
				j._on_cancel()
			else:
				j._on_topics()
				_journal_index_focus(j, int(j.get_meta("index_focus", 0)))
		JOY_BUTTON_RIGHT_STICK:
			if bool(j._quest_mode):
				if bool(j._all_quests):
					j._on_show_active()
				else:
					j._on_show_all()
				_journal_list_focus(j, 0)
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var d := -1 if b == JOY_BUTTON_DPAD_UP else 1
			if lists:
				if items.size() > 1:
					_journal_list_focus(j, _wrap_size(qf, items.size(), d))
			else:
				_journal_move_index(j, d)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if not lists:
				_journal_move_index(j, -13 if b == JOY_BUTTON_DPAD_LEFT else 13)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if lists and not items.is_empty():
				_journal_list_focus(j, (qf - 5 if qf >= 5 else 0) if b == JOY_BUTTON_LEFT_SHOULDER else mini(qf + 5, items.size() - 1))
	return true

## setControllerFocusedQuest: kolor nagłówka dziennika na zaznaczonej pozycji, przewinięcie od piątej.
func _journal_list_focus(j, i: int) -> void:
	var items: Array = (j._list as Node).get_children().filter(func(c): return not c.is_queued_for_deletion())
	for c in items:
		(c as Control).add_theme_color_override("font_color", Color.BLACK)
		(c as Control).set_meta("controller_selected", false)
	j.set_meta("list_focus", i)
	if i < 0 or i >= items.size():
		return
	var it: Control = items[i]
	it.set_meta("controller_selected", true)
	it.add_theme_color_override("font_color", JOURNAL_HEADER)
	var off := 0.0
	for k in range(4, i):
		off += (items[k] as Control).size.y
	(j._list_box as ScrollContainer).scroll_vertical = int(off)

## setIndexControllerFocus: litera indeksu w kolorze nagłówka.
func _journal_index_focus(j, idx: int) -> void:
	j.set_meta("index_focus", idx)
	var letters: Array = []
	for v in j._index:
		letters.append_array((v as Node).get_children())
	for i in letters.size():
		var lb: Control = letters[i]
		lb.set_meta("controller_selected", i == idx)
		lb.add_theme_color_override("font_color", JOURNAL_HEADER if i == idx else Color.BLACK)

## moveSelectedIndex: góra/dół w kolumnie z zawinięciem, lewo/prawo o kolumnę (26 liter, 13 w kolumnie).
func _journal_move_index(j, off: int) -> void:
	var idx := int(j.get_meta("index_focus", 0))
	var rows := 13
	var col := int(idx / rows)
	if off == -1:
		idx = col * rows + rows - 1 if idx % rows == 0 else idx - 1
	elif off == 1:
		idx = col * rows if idx % rows == rows - 1 else idx + 1
	else:
		idx = posmod(idx + off, 26)
	_journal_index_focus(j, idx)

# --- usługi: podróż, trening, zaklęcia, naprawa u kupca ----------------------------------------------------

func _service_rows(sw) -> Array:
	if sw._list == null or not is_instance_valid(sw._list):
		return []
	return (sw._list as Node).get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())

## Po (od)świeżeniu listy: fokus w zakresie (pierwsza pozycja przy otwarciu).
func service_refreshed(sw) -> void:
	if not enabled:
		return
	var rows := _service_rows(sw)
	var f := clampi(int(sw.get_meta("controller_focus", 0)), 0, maxi(rows.size() - 1, 0))
	if String(sw.mode) == "spells":
		# SpellBuyingWindow::updateLabels: fokus na pierwszym czarze, podpowiedź według ustawienia
		f = 0
		if not rows.is_empty():
			set_tooltip_visible(tooltips_setting)
	_service_focus(sw, rows, f)

func _service_focus(sw, rows: Array, f: int) -> void:
	for i in rows.size():
		set_selected(rows[i], i == f)
	sw.set_meta("controller_focus", f)
	# przewinięcie: widoczna pozycja od szóstej (fontSize + 2 na wiersz)
	var sc = (sw._list as Node).get_parent() if sw._list != null else null
	if sc is ScrollContainer and not rows.is_empty():
		var lh: float = (rows[0] as Control).custom_minimum_size.y
		(sc as ScrollContainer).scroll_vertical = 0 if f <= 5 else int(lh * (f - 5))
	if String(sw.mode) == "spells" and f < rows.size() and tooltip_visible:
		warp_to(rows[f])

## TravelWindow / TrainingWindow / SpellBuyingWindow / MerchantRepair::onControllerButtonEvent.
func _service_button(sw, b: int) -> bool:
	var rows := _service_rows(sw)
	var f := clampi(int(sw.get_meta("controller_focus", 0)), 0, maxi(rows.size() - 1, 0))
	match b:
		JOY_BUTTON_A:
			if f < rows.size():
				var r: Array = sw.rows[f]
				if bool(r[2]):
					sw.choose(r[0])
				if String(sw.mode) == "travel":
					_click_sound()
		JOY_BUTTON_B:
			sw.close()
		JOY_BUTTON_RIGHT_STICK:
			if String(sw.mode) == "spells":
				toggle_tooltips()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			if String(sw.mode) == "spells":
				restore_tooltips()
			if rows.size() <= 1:
				return true
			_service_focus(sw, rows, _wrap_size(f, rows.size(), -1 if b == JOY_BUTTON_DPAD_UP else 1))
	return true

# --- szybkie klawisze (QuickKeysMenu, QuickKeysMenuAssign, MagicSelectionDialog) ---------------------------

func _qk_modal(q) -> String:
	if q.selection != null and q.selection.is_open():
		return "selection"
	if q.magic_win != null and is_instance_valid(q.magic_win):
		return "magic"
	if q.assign_win != null and is_instance_valid(q.assign_win):
		return "assign"
	return ""

## ItemWidget::setControllerFocus na przycisku klawisza (ramka omw_menu_icon_active).
func _qk_focus(q, f: int) -> void:
	q.set_meta("controller_focus", f)
	for i in (q.buttons as Array).size():
		var b: Control = q.buttons[i]
		var br := b.get_node_or_null("ControllerBorder")
		if i == f and br == null:
			br = TextureRect.new()
			br.name = "ControllerBorder"
			(br as TextureRect).texture = _icon("omw_menu_icon_active")
			(br as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			br.set_anchors_preset(Control.PRESET_FULL_RECT)
			br.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(br)
		elif i != f and br != null:
			br.queue_free()
			b.remove_child(br)

func quick_keys_opened(q) -> void:
	if enabled:
		_qk_focus(q, 0)

func _qk_button(q, b: int) -> bool:
	match _qk_modal(q):                  # „selection” – okno modalne (_modal), nie trafia tutaj
		"magic":
			return _qk_magic_button(q, b)
		"assign":
			var names := ["ItemButton", "MagicButton", "UnassignButton", "CancelButton"]
			var bs: Array = names.map(func(n): return q.assign_win.find_child(n, true, false))
			var f := int(q.assign_win.get_meta("controller_focus", 0))
			match b:
				JOY_BUTTON_A:
					(bs[f] as Button).pressed.emit()
					if _qk_modal(q) == "magic":
						q.magic_win.set_meta("controller_focus", 0)
						_qk_magic_button(q, -1)                # zaznaczenie pierwszej pozycji
					return true
				JOY_BUTTON_B:
					q._close_assign()
					return true
				JOY_BUTTON_DPAD_UP:
					f = wrap_index(f, 4, -1)
				JOY_BUTTON_DPAD_DOWN:
					f = wrap_index(f, 4, 1)
			if is_instance_valid(q.assign_win):
				q.assign_win.set_meta("controller_focus", f)
				for i in 4:
					set_selected(bs[i], i == f)
			return true
	var f2 := int(q.get_meta("controller_focus", 0))
	if b == JOY_BUTTON_A:
		q._on_key_clicked(f2)
	if b == JOY_BUTTON_B:
		q.close()
		return true
	match b:
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			f2 = (f2 + 5) % 10
		JOY_BUTTON_DPAD_LEFT:
			f2 = 4 if f2 == 0 else (9 if f2 == 5 else f2 - 1)
		JOY_BUTTON_DPAD_RIGHT:
			f2 = 0 if f2 == 4 else (5 if f2 == 9 else f2 + 1)
	_qk_focus(q, f2)
	if _qk_modal(q) == "assign":
		q.assign_win.set_meta("controller_focus", 0)
		set_selected(q.assign_win.find_child("ItemButton", true, false), true)
	return true

## MagicSelectionDialog: lista jak SpellView (±1, ±10, grupy L1/R1, A – wybór).
func _qk_magic_button(q, b: int) -> bool:
	if b == JOY_BUTTON_B:
		q._close_magic()
		return true
	var bs: Array = []
	var groups: Array = []
	var newg := true
	for c in q.magic_win.find_children("*", "VBoxContainer", true, false)[0].get_children():
		if c is Button:
			if newg:
				groups.append(bs.size())
				newg = false
			bs.append(c)
		else:
			newg = true
	if bs.is_empty():
		return true
	var f := clampi(int(q.magic_win.get_meta("controller_focus", 0)), 0, bs.size() - 1)
	var delta := 0
	match b:
		JOY_BUTTON_A:
			(bs[f] as Button).pressed.emit()
			return true
		JOY_BUTTON_DPAD_UP: delta = -1
		JOY_BUTTON_DPAD_DOWN: delta = 1
		JOY_BUTTON_DPAD_LEFT: delta = -10
		JOY_BUTTON_DPAD_RIGHT: delta = 10
		JOY_BUTTON_LEFT_SHOULDER:
			var pg := 0
			for gi in groups:
				if int(gi) >= f:
					break
				pg = int(gi)
			f = pg
		JOY_BUTTON_RIGHT_SHOULDER:
			var nf := f
			for gi in groups:
				if int(gi) > f:
					nf = int(gi)
					break
			f = bs.size() - 1 if nf == f else nf
		-1:
			pass
		_:
			return true
	f = _wrap_size(f, bs.size(), delta)
	q.magic_win.set_meta("controller_focus", f)
	for i in bs.size():
		set_selected(bs[i], i == f)
	return true

# --- kreator postaci (RaceDialog, BirthDialog, ReviewDialog, okna klas, TextInputDialog) ------------------

## Bieżące okno kreatora: [rodzaj, przyciski z fokusem]. Rodzaje: name, race, birth, pick, create, review,
## infobox (wybór sposobu, pytania), result (wynik pytań), spec/attr/skill (okna wyboru), description.
func _cg_state(cg) -> Array:
	var cd = cg.class_dialog
	if cd != null and cd.sub != null and is_instance_valid(cd.sub):
		var k := String(cd.sub_kind)
		var bs: Array = (cd.sub as Node).find_children("*", "Button", true, false).filter(func(x): return String(x.name) != "CancelButton" and (x as Control).is_visible_in_tree())
		if k.contains("desc"):
			return ["description", []]
		if k.contains("spec"):
			return ["spec", bs]
		if k.contains("attr"):
			return ["attr", bs]
		return ["skill", bs]
	match String(cg.mode):
		"name":
			return ["name", []]
		"race":
			return ["race", []]
		"birth":
			return ["birth", []]
		"class_pick":
			return ["pick", []]
		"review":
			var rb: Array = []
			for n in ["NameButton", "RaceButton", "ClassButton", "SignButton"]:
				rb.append(cg.find_child(n, true, false))
			rb.append(cg.back_button)
			rb.append(cg.ok_button)
			return ["review", rb.filter(func(x): return x != null and is_instance_valid(x))]
		"class_create":
			var cb: Array = []
			for n in ["DescriptionButton", "BackButton", "OKButton"]:
				cb.append(cg.find_child(n, true, false))
			return ["create", cb.filter(func(x): return x != null)]
		"class", "class_generate":
			var res := _cg_result_buttons(cg)
			if not res.is_empty():
				return ["result", res]
			var arr: Array = cd.choice_buttons if String(cg.mode) == "class" else cd.answer_buttons
			return ["infobox", arr.filter(func(x): return x != null and is_instance_valid(x))]
	return ["", []]

func _cg_result_buttons(cg) -> Array:
	if String(cg.mode) != "class_generate" or int(cg.class_dialog.step) < 10:
		return []
	var ok = cg.find_child("OKButton", true, false)
	var bk = cg.find_child("BackButton", true, false)
	return [ok, bk] if ok != null and bk != null else []

func _cg_cursor(cg) -> bool:
	return not (String(_cg_state(cg)[0]) in ["infobox", "result"])        # InfoBoxDialog, GenerateClassResultDialog

var _cg_sig := ""

## Nowe okno kreatora – początkowy fokus (konstruktory/onOpen w trybie controller menus).
func _cg_watch() -> void:
	var cg = main.get("chargen")
	if not enabled or cg == null or not cg.visible or String(cg.mode).is_empty():
		_cg_sig = ""
		return
	var st := _cg_state(cg)
	var bs: Array = st[1]
	var sig := "%s|%s|%d|%s" % [cg.mode, st[0], bs.size(), str(bs[0].get_instance_id()) if not bs.is_empty() else ""]
	if sig == _cg_sig:
		return
	_cg_sig = sig
	cg.set_meta("controller_focus", 0)
	cg.set_meta("ok_focus", true)
	if String(st[0]) == "result":
		set_selected(bs[0], true)
		set_selected(bs[1], false)
	else:
		for i in bs.size():
			set_selected(bs[i], i == 0)

func _cg_buttons(cg) -> Dictionary:
	var k := String(_cg_state(cg)[0])
	var nx := "#{Interface:Next}" if cg.ok_button != null and is_instance_valid(cg.ok_button) and String(cg.ok_button.text) == String(cg.ui.t("sNext", "Next")) else "#{Interface:Done}"
	match k:
		"name":
			return {"a": "#{Interface:OK}"}
		"race":
			return {"lstick": "#{Interface:Mouse}", "a": "#{Interface:Select}", "b": "#{Interface:Back}", "y": "#{Interface:Sex}",
				"l1": "#{Interface:Hair}", "r1": "#{Interface:Face}", "x": nx}
		"birth", "pick":
			return {"lstick": "#{Interface:Mouse}", "a": "#{Interface:Select}", "b": "#{Interface:Back}", "x": nx}
		"review":
			return {"a": "#{Interface:Select}", "b": "#{Interface:Back}", "x": "#{Interface:Done}"}
		"create":
			return {"a": "#{Interface:Select}", "b": "#{Interface:Back}", "x": nx}
		"infobox", "result", "attr", "skill":
			return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}" if k in ["attr", "skill"] else ""}
		"spec":
			return {"b": "#{Interface:Cancel}"}
		"description":
			return {"a": "#{Interface:OK}"}
	return {}

func _list_step(l: ItemList, d: int) -> void:
	if l == null or l.item_count == 0:
		return
	var cur := l.get_selected_items()
	var i := clampi((cur[0] if not cur.is_empty() else -1) + d, 0, l.item_count - 1)
	l.select(i)
	l.ensure_current_is_visible()
	l.item_selected.emit(i)

func _cg_button(cg, b: int) -> bool:
	var st := _cg_state(cg)
	var k := String(st[0])
	var bs: Array = st[1]
	var f := clampi(int(cg.get_meta("controller_focus", 0)), 0, maxi(bs.size() - 1, 0))
	match k:
		"name":
			if b == JOY_BUTTON_A:
				cg.ok_button.pressed.emit()
				_click_sound()
				return true
			return false
		"race", "birth", "pick":
			match b:
				JOY_BUTTON_B:
					var bb = cg.back_button if k != "pick" else cg.find_child("BackButton", true, false)
					if bb != null:
						(bb as Button).pressed.emit()
				JOY_BUTTON_X:
					var ob = cg.ok_button if k != "pick" else cg.find_child("OKButton", true, false)
					if ob != null:
						(ob as Button).pressed.emit()
				JOY_BUTTON_Y:
					if k == "race":
						cg._gender_next()
				JOY_BUTTON_LEFT_SHOULDER:
					if k == "race":
						cg._hair_next()
				JOY_BUTTON_RIGHT_SHOULDER:
					if k == "race":
						cg._face_next()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
					var l: ItemList = cg.race_list if k == "race" else (cg.birth_list if k == "birth" else cg.class_dialog.class_list)
					_list_step(l, -1 if b == JOY_BUTTON_DPAD_UP else 1)
			return true
		"infobox":
			match b:
				JOY_BUTTON_A:
					if f < bs.size():
						(bs[f] as Button).pressed.emit()
				JOY_BUTTON_B:
					if bs.size() == 1:
						(bs[0] as Button).pressed.emit()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
					var up := b == JOY_BUTTON_DPAD_UP
					if bs.size() <= 1 or (bs.size() == 2 and f == (0 if up else 1)):
						return true
					set_selected(bs[f], false)
					f = wrap_index(f, bs.size(), -1 if up else 1)
					set_selected(bs[f], true)
					cg.set_meta("controller_focus", f)
			return true
		"result":
			var okf := bool(cg.get_meta("ok_focus", true))
			match b:
				JOY_BUTTON_A:
					(bs[0] if okf else bs[1] as Button).pressed.emit()
				JOY_BUTTON_B:
					(bs[1] as Button).pressed.emit()
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					if (b == JOY_BUTTON_DPAD_LEFT and okf) or (b == JOY_BUTTON_DPAD_RIGHT and not okf):
						okf = not okf
						cg.set_meta("ok_focus", okf)
						set_selected(bs[0], okf)
						set_selected(bs[1], not okf)
			return true
		"review", "create":
			match b:
				JOY_BUTTON_A:
					if f < bs.size():
						(bs[f] as Button).pressed.emit()
				JOY_BUTTON_B:
					var back = cg.back_button if k == "review" else bs[1]
					(back as Button).pressed.emit()
				JOY_BUTTON_X:
					(bs[bs.size() - 1] as Button).pressed.emit()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					if k == "create" and b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
						return true
					var d := -1 if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT] else 1
					set_selected(bs[f], false)
					f = wrap_index(f, bs.size(), d)
					set_selected(bs[f], true)
					cg.set_meta("controller_focus", f)
			return true
		"spec":
			if b == JOY_BUTTON_B:
				cg.class_dialog._close_sub()
				return true
			return false
		"attr", "skill":
			match b:
				JOY_BUTTON_A:
					if f < bs.size():
						(bs[f] as Button).pressed.emit()
				JOY_BUTTON_B:
					cg.class_dialog._close_sub()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
					set_selected(bs[f], false)
					f = wrap_index(f, bs.size(), -1 if b == JOY_BUTTON_DPAD_UP else 1)
					set_selected(bs[f], true)
					cg.set_meta("controller_focus", f)
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					if k == "skill":
						# selectNextColumn: trzy kolumny umiejętności (ten sam wiersz w sąsiedniej)
						var per := int(ceil(bs.size() / 3.0))
						var col := int(f / per)
						var row := f % per
						col = posmod(col + (-1 if b == JOY_BUTTON_DPAD_LEFT else 1), 3)
						set_selected(bs[f], false)
						f = mini(col * per + row, bs.size() - 1)
						set_selected(bs[f], true)
						cg.set_meta("controller_focus", f)
			return true
		"description":
			if b in [JOY_BUTTON_A, JOY_BUTTON_B]:
				var okd = cg.class_dialog.sub.find_child("OKButton", true, false) if cg.class_dialog.sub != null else null
				if okd != null:
					(okd as Button).pressed.emit()
				return true
			return false
	return false

# --- okna rzemiosła (AlchemyWindow, EnchantingDialog, SpellCreationDialog, Repair, Recharge) -----------------
# --- i ich okna modalne (ItemSelectionDialog, EditEffectDialog, SelectSkill/SelectAttributeDialog) ----------

func _press(b) -> void:
	if b != null and is_instance_valid(b):
		(b as Button).pressed.emit()

## Okno modalne części 2c na wierzchu (mCurrentModals.back()) albo {}.
func _modal() -> Dictionary:
	for k in ["quick_keys", "enchanting_window"]:
		var w = main.get(k)
		var sel = w.get("selection") if w != null else null
		if sel != null and sel.is_open():
			return {"modal": "selection", "grid": sel.grid, "cancel": sel.cancel_clicked}
	for k in ["alchemy_window", "repair_window", "recharge_window"]:
		var w = main.get(k)
		if w != null and w.get("_select") != null and is_instance_valid(w._select):
			return {"modal": "selection", "grid": w.get("_select_grid"),
				"cancel": _press.bind((w._select as Node).find_child("CancelButton", true, false))}
	for k in ["spellcreation_window", "enchanting_window"]:
		var w = main.get(k)
		var ed = w.get("editor") if w != null else null
		if ed == null:
			continue
		if ed.sub != null and is_instance_valid(ed.sub):
			return {"modal": "effect_sub", "ed": ed}
		if ed.is_dialog_open():
			return {"modal": "effect_edit", "ed": ed}
	return {}

func _modal_handler(md: Dictionary) -> Dictionary:
	match String(md.modal):
		"selection":
			return {"button": _sel_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}", "r3": "#{Interface:Info}"}}
		"effect_sub":
			return {"button": _esub_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}"}}
		"effect_edit":
			return {"button": _eedit_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}", "x": "#{Interface:OK}"}}
	return {}

func _craft_handler(w) -> Dictionary:
	if w == main.get("alchemy_window"):
		return {"button": _alch_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}", "x": "#{Interface:Create}",
			"y": "#{Interface:MagicEffects}", "r3": "#{Interface:Info}"}}
	if w == main.get("enchanting_window"):
		return {"button": _ench_button, "buttons": func(ew): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}", "y": "#{OMWEngine:EnchantType}",
			"l1": "#{Interface:Item}", "r1": "#{Interface:Soul}", "x": "#{Interface:Create}" if bool(ew.self_enchanting) else "#{Interface:Buy}"}}
	if w == main.get("spellcreation_window"):
		return {"button": _spc_button, "buttons": func(_w): return {"a": "#{Interface:Select}", "b": "#{Interface:Cancel}", "x": "#{Interface:Buy}", "r3": "#{Interface:Info}"}}
	if w == main.get("repair_window"):
		return {"button": _charge_win_button, "buttons": func(_w): return {"a": "#{Interface:Repair}", "b": "#{Interface:Cancel}", "y": "#{OMWEngine:RepairTool}"}}
	if w == main.get("recharge_window"):
		return {"button": _charge_win_button, "buttons": func(_w): return {"a": "#{OMWEngine:RechargeSelect}", "b": "#{Interface:Cancel}", "y": "#{Interface:Soul}"}}
	return {}

var _modal_sig := ""

## Nowe okno modalne – stan początkowy (ItemSelectionDialog::openContainer → setActiveControllerWindow(true),
## konstruktory SelectAttribute/SelectSkillDialog, EditEffectDialog::newEffect/editEffect – fokus na Range).
func _modal_watch() -> void:
	var md := _modal()
	var sig := ""
	var kind := String(md.get("modal", ""))
	match kind:
		"selection":
			var g = md.grid
			sig = "s%d" % (g.get_instance_id() if g != null and is_instance_valid(g) else 0)
		"effect_sub":
			sig = "u%d" % md.ed.sub.get_instance_id()
		"effect_edit":
			sig = "e%d" % md.ed.dialog.get_instance_id()
	if sig == _modal_sig:
		return
	_modal_sig = sig
	match kind:
		"selection":
			var g2 = md.grid
			if g2 != null and is_instance_valid(g2):
				set_tooltip_visible(tooltips_setting)
				g2.set_meta("controller_active", true)
				_update_focus(g2, -1, int(g2.get_meta("cfocus", 0)))
		"effect_sub":
			var bs := _esub_buttons(md.ed)
			md.ed.sub.set_meta("controller_focus", 0)
			for i in bs.size():
				set_selected(bs[i], i == 0)
		"effect_edit":
			md.ed.dialog.set_meta("controller_focus", 0)
			_eedit_highlight(_eedit_list(md.ed), -1, 0)

## ItemSelectionDialog::onControllerButtonEvent: B – anulowanie, reszta – ItemView (A wybiera przedmiot).
func _sel_button(md, b: int) -> bool:
	var g = md.grid
	if b == JOY_BUTTON_B:
		(md.cancel as Callable).call()
		return true
	if g == null or not is_instance_valid(g):
		return true
	_item_view_button(g, b)
	return true

## ItemView::onControllerButton: A – onSelectedItem, R3 i krzyżak – _grid_nav.
func _item_view_button(g: Control, b: int) -> void:
	if b == JOY_BUTTON_A:
		var c := focused_cell(g)
		if c != null:
			c.menu.click_item(String(c.item_id), String(c.source), {})
		return
	_grid_nav(g, b)

# --- AlchemyWindow ---

## Indeks podświetlony na liście filtrów (ListBox w ComboBox) albo -2, gdy lista zamknięta.
func alchemy_filter_list(aw) -> int:
	return int(aw.get_meta("cm_filter_list", -2))

func window_opened_craft(w) -> void:
	if w == main.get("alchemy_window"):
		# AlchemyWindow::onOpen → mItemView->setActiveControllerWindow(true)
		var g: Control = w._grid
		if g != null and is_instance_valid(g):
			set_tooltip_visible(tooltips_setting)
			g.set_meta("controller_active", true)
			_update_focus(g, -1, int(g.get_meta("cfocus", 0)))
		w.set_meta("cm_filter_list", -2)
	elif w == main.get("repair_window") or w == main.get("recharge_window"):
		# ItemChargeView::resetScrollbars: fokus na pierwszej pozycji
		var prev := int(w.get_meta("cfocus", 0))
		w.set_meta("cfocus", 0)
		_charge_focus(w, prev, 0)

func _alch_button(aw, b: int) -> bool:
	var opt: OptionButton = aw._filter_opt
	var li := alchemy_filter_list(aw)
	if li != -2:
		# filterListButtonHandler: lista filtrów otwarta – wszystkie przyciski trafiają do niej
		match b:
			JOY_BUTTON_A, JOY_BUTTON_Y:
				aw.set_meta("cm_filter_list", -2)
				if li >= 0 and li < opt.item_count:
					opt.select(li)
					aw.set_filter(opt.get_item_text(li))
				_click_sound()
			JOY_BUTTON_B:
				aw.set_meta("cm_filter_list", -2)
				opt.select(-1)
				aw.set_filter("")
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
				# ListBox::onKeyButtonPressed (strzałki); zmiana pozycji – eventComboChangePosition → onFilterChanged
				var sel := li
				if b == JOY_BUTTON_DPAD_UP:
					if sel != 0:
						sel = 0 if sel == -1 else sel - 1
				else:
					sel = 0 if sel == -1 else sel + 1
					if sel >= opt.item_count:
						sel = li
				if sel != li:
					aw.set_meta("cm_filter_list", sel)
					opt.select(sel)
					aw.set_filter(opt.get_item_text(sel))
		return true
	var g: Control = aw._grid
	match b:
		JOY_BUTTON_B:
			for i in range(3, -1, -1):                   # najpierw składnik z prawej
				if not String(aw.slots[i]).is_empty():
					aw.remove_ingredient(i)
					return true
			aw.close()
		JOY_BUTTON_X:
			aw.create()
		JOY_BUTTON_Y:
			if opt.item_count > 0:
				if opt.selected != -1:
					opt.select(-1)                         # wyczyszczenie aktywnego filtra
					aw.set_filter("")
				else:
					aw.set_meta("cm_filter_list", -1)     # rozwinięcie listy filtrów (bez zaznaczenia)
				_click_sound()
		JOY_BUTTON_LEFT_SHOULDER:
			aw.set_count(aw.brew_count() - 1)
		JOY_BUTTON_RIGHT_SHOULDER:
			aw.set_count(aw.brew_count() + 1)
		_:
			if g != null and is_instance_valid(g):
				_item_view_button(g, b)
	return true

# --- Repair / Recharge (ItemChargeView) ---

func _charge_lines(w) -> Array:
	var kids: Array = (w._canvas as Node).get_children().filter(func(c): return not c.is_queued_for_deletion()) if w._canvas != null else []
	var out := []
	var i := 0
	while i + 2 < kids.size():
		out.append([kids[i], kids[i + 1], kids[i + 2]])
		i += 3
	return out

## ItemChargeView::updateControllerFocus: tekst w kolorze odnośnika, ramka ikony, przewinięcie (55 px na wiersz).
func _charge_focus(w, prev: int, f: int) -> void:
	if not enabled:
		return
	var ls := _charge_lines(w)
	if ls.is_empty():
		return
	if prev >= 0 and prev < ls.size():
		(ls[prev][0] as Label).add_theme_color_override("font_color", UI.color("normal"))
		_icon_border(ls[prev][1], false)
	if f >= 0 and f < ls.size():
		(ls[f][0] as Label).add_theme_color_override("font_color", UI.color("link"))
		_icon_border(ls[f][1], true)
		if w._scroll != null:
			(w._scroll as ScrollContainer).scroll_vertical = 0 if f <= 3 else int(55 * float(w._s) * (f - 3))

func _icon_border(c: Control, on: bool) -> void:
	var br := c.get_node_or_null("ControllerBorder")
	if on and br == null:
		br = TextureRect.new()
		br.name = "ControllerBorder"
		(br as TextureRect).texture = _icon("omw_menu_icon_active")
		(br as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		br.set_anchors_preset(Control.PRESET_FULL_RECT)
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(br)
	elif not on and br != null:
		br.queue_free()
		c.remove_child(br)

## ItemChargeView::layoutWidgets: po odświeżeniu fokus bez zmiany indeksu (poza zakresem – bez podświetlenia).
func charge_refreshed(w) -> void:
	if enabled and w.has_meta("cfocus"):
		_charge_focus.call_deferred(w, -1, int(w.get_meta("cfocus", 0)))

## Repair / Recharge::onControllerButtonEvent: A bez narzędzia albo Y – wybór narzędzia (kamienia), B – zamknięcie,
## reszta – ItemChargeView (A naprawia/ładuje przedmiot z fokusem, góra/dół).
func _charge_win_button(w, b: int) -> bool:
	if (b == JOY_BUTTON_A and not (w._tool_box as Control).visible) or b == JOY_BUTTON_Y:
		w.open_tool_selection()
		_click_sound()
	elif b == JOY_BUTTON_B:
		w.close()
	else:
		var ls := _charge_lines(w)
		if ls.is_empty():
			return true
		var prev := int(w.get_meta("cfocus", 0))
		var f := prev
		match b:
			JOY_BUTTON_A:
				if f < ls.size() and f < (w.lines as Array).size():
					var id := String(w.lines[f].id)
					if w == main.get("repair_window"):
						w.repair_item(id)
					else:
						w.recharge_item(id)
			JOY_BUTTON_DPAD_UP:
				f = _wrap_size(f, ls.size(), -1)
			JOY_BUTTON_DPAD_DOWN:
				f = _wrap_size(f, ls.size(), 1)
		if prev != f:
			w.set_meta("cfocus", f)
			_charge_focus(w, prev, f)
	return true

# --- EffectEditorBase (SpellCreationDialog, EnchantingDialog) ---

func _ed_avail(ed) -> Array:
	var out := []
	if ed.available == null:
		return out
	for i in mini((ed.known as Array).size(), (ed.available._items as Array).size()):
		var b = ed.available._items[i].button
		if b != null and is_instance_valid(b):
			out.append(b)
	return out

func _ed_effects(ed) -> Array:
	if ed.used_canvas == null:
		return []
	return (ed.used_canvas as Node).get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())

## MWSpellEffect::setStateSelected: tekst efektu w kolorze odnośnika.
func _effect_selected(b: Control, on: bool) -> void:
	for l in b.find_children("*", "Label", true, false):
		(l as Label).add_theme_color_override("font_color", UI.color("link" if on else "normal"))

## EffectEditorBase::startEditing (controller menus): fokus na pierwszym dostępnym efekcie, lewa kolumna.
func effect_editor_started(ed) -> void:
	if not enabled:
		return
	ed.set_meta("avail_focus", 0)
	ed.set_meta("effect_focus", 0)
	ed.set_meta("right_col", false)
	var av := _ed_avail(ed)
	if not av.is_empty():
		set_selected(av[0], true)
		if tooltip_visible:
			warp_to(av[0])

## EffectEditorBase::onControllerButtonEvent.
func _ed_button(ed, b: int) -> bool:
	var av := _ed_avail(ed)
	var ef := _ed_effects(ed)
	var af := int(ed.get_meta("avail_focus", 0))
	var eff := int(ed.get_meta("effect_focus", 0))
	var right := bool(ed.get_meta("right_col", false))
	match b:
		JOY_BUTTON_A:
			if not right and af < av.size():
				ed.available_clicked(af)
				_click_sound()
			elif right and eff < ef.size():
				ed.edit_effect(eff)
				_click_sound()
		JOY_BUTTON_RIGHT_STICK:
			toggle_tooltips()
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var d := -1 if b == JOY_BUTTON_DPAD_UP else 1
			if right and not ef.is_empty():
				if eff < ef.size():
					_effect_selected(ef[eff], false)
				eff = _wrap_size(eff, ef.size(), d)
				_effect_selected(ef[eff], true)
			elif not right and not av.is_empty():
				if af < av.size():
					set_selected(av[af], false)
				af = _wrap_size(af, av.size(), d)
				set_selected(av[af], true)
		JOY_BUTTON_DPAD_LEFT:
			if not right:
				return true
			right = false
			if eff < ef.size():
				_effect_selected(ef[eff], false)
			if af < av.size():
				set_selected(av[af], true)
			set_tooltip_visible(tooltips_setting)
		JOY_BUTTON_DPAD_RIGHT:
			if right or ef.is_empty():
				return true
			right = true
			if af < av.size():
				set_selected(av[af], false)
			if eff < ef.size():
				_effect_selected(ef[eff], true)
			set_tooltip_visible(false)
		_:
			return true
	ed.set_meta("avail_focus", af)
	ed.set_meta("effect_focus", eff)
	ed.set_meta("right_col", right)
	# przewinięcie listy dostępnych efektów (od szóstej pozycji)
	if not av.is_empty() and ed.available.get("_scroll") != null:
		var lh: float = ((av[0] as Control).get_parent() as Control).size.y
		(ed.available._scroll as ScrollContainer).scroll_vertical = 0 if af <= 5 else int(lh * (af - 5))
	if not right and af < av.size() and tooltip_visible:
		warp_to(av[af])
	return true

## SpellCreationDialog::onControllerButtonEvent: B – anulowanie, X – kupno, reszta – EffectEditorBase.
func _spc_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_X:
			w.buy()
		_:
			return _ed_button(w.editor, b)
	return true

## EnchantingDialog::onControllerButtonEvent: B, X (kup/stwórz), Y (sposób rzucania), L1 (przedmiot), R1 (dusza).
func _ench_button(w, b: int) -> bool:
	match b:
		JOY_BUTTON_B:
			w.close()
		JOY_BUTTON_X:
			w.buy()
		JOY_BUTTON_Y:
			w.type_clicked()
		JOY_BUTTON_LEFT_SHOULDER:
			w.select_item()
		JOY_BUTTON_RIGHT_SHOULDER:
			w.select_soul()
		_:
			return _ed_button(w.editor, b)
	return true

# --- SelectAttributeDialog / SelectSkillDialog (z edytora efektów) ---

func _esub_buttons(ed) -> Array:
	return (ed.sub as Node).find_children("*", "Button", true, false).filter(func(x): return String(x.name) != "CancelButton" and (x as Control).is_visible_in_tree())

## SelectSkillDialog::selectNextColumn: liczby umiejętności w kolumnach (specjalizacjach), zawijanie na brzegach.
static func next_column(f: int, counts: Array, n: int, dir: int) -> int:
	if counts.is_empty():
		return f
	var spec := 0
	var nxt := 0
	while spec < counts.size():
		nxt += int(counts[spec])
		if f < nxt:
			break
		spec += 1
	spec = mini(spec, counts.size() - 1)
	if dir < 0:
		if f < int(counts[0]):
			for i in counts.size() - 1:
				f += int(counts[i])
		else:
			f -= int(counts[spec])
	else:
		if f + int(counts.back()) >= n:
			for i in counts.size() - 1:
				f -= int(counts[i])
		else:
			f += int(counts[spec])
	return f

func _esub_button(md, b: int) -> bool:
	var ed = md.ed
	var bs := _esub_buttons(ed)
	if bs.is_empty():
		if b == JOY_BUTTON_B:
			ed._close_sub()
		return true
	var f := clampi(int(ed.sub.get_meta("controller_focus", 0)), 0, bs.size() - 1)
	match b:
		JOY_BUTTON_A:
			(bs[f] as Button).pressed.emit()
			return true
		JOY_BUTTON_B:
			ed._close_sub()
			return true
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			set_selected(bs[f], false)
			f = wrap_index(f, bs.size(), -1 if b == JOY_BUTTON_DPAD_UP else 1)
			set_selected(bs[f], true)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if String(ed.sub.name) != "SelectSkillDialog":
				return true
			var counts := []
			var last = null
			for x in bs:
				if (x as Node).get_parent() != last:
					counts.append(0)
					last = (x as Node).get_parent()
				counts[counts.size() - 1] += 1
			set_selected(bs[f], false)
			f = clampi(next_column(f, counts, bs.size(), -1 if b == JOY_BUTTON_DPAD_LEFT else 1), 0, bs.size() - 1)
			set_selected(bs[f], true)
	ed.sub.set_meta("controller_focus", f)
	return true

# --- EditEffectDialog ---

## mButtons (updateBoxes): Range, wartości widocznych pól, Delete (przy edycji), OK, Cancel.
func _eedit_list(ed) -> Array:
	var W: Dictionary = ed._w
	if W.is_empty():
		return []
	var c: Node = ed.dialog
	var out: Array = [W.range]
	if (W.mag_box as Control).visible:
		out.append(W.mag_min_val)
		out.append(W.mag_max_val)
	if (W.dur_box as Control).visible:
		out.append(W.dur_val)
	if (W.area_box as Control).visible:
		out.append(W.area_val)
	if (W.delete as Control).visible:
		out.append(W.delete)
	out.append(c.find_child("OkButton", true, false))
	out.append(c.find_child("CancelButton", true, false))
	return out

## EditEffectDialog::updateControllerFocus: wartości – kolor tekstu (odnośnik/zwykły), przyciski – zaznaczenie.
func _eedit_highlight(list: Array, prev: int, f: int) -> void:
	for pair in [[prev, false], [f, true]]:
		var i := int(pair[0])
		if i < 0 or i >= list.size() or list[i] == null:
			continue
		var c: Control = list[i]
		if c is Label:
			c.add_theme_color_override("font_color", UI.color("link" if pair[1] else "normal"))
		else:
			set_selected(c, bool(pair[1]))

## MyGUI::ScrollBar::setScrollPosition: pozycja spoza zakresu (także „ujemna” size_t) → 0.
func _mg_slider(ed, key: String, pos: int) -> int:
	var sl: HScrollBar = ed._w[key]
	if pos < 0 or pos >= int(sl.max_value):
		pos = 0
	ed._set_pos(key, pos)
	return pos

func _slider_pos(ed, key: String) -> int:
	return int((ed._w[key] as HScrollBar).value)

func _slider_max(ed, key: String) -> int:
	return int((ed._w[key] as HScrollBar).max_value) - 1

## EditEffectDialog::onControllerButtonEvent.
func _eedit_button(md, b: int) -> bool:
	var ed = md.ed
	var dlg: Control = ed.dialog
	var list := _eedit_list(ed)
	if list.is_empty():
		return true
	var W: Dictionary = ed._w
	var prev := int(dlg.get_meta("controller_focus", 0))
	var f := clampi(prev, 0, list.size() - 1)
	var btn = list[f]
	var ok = list[list.size() - 2]
	var cn = list[list.size() - 1]
	var del_vis := (W.delete as Control).visible
	var vals := {W.mag_min_val: "mag_min", W.mag_max_val: "mag_max", W.dur_val: "dur", W.area_val: "area"}
	var key := String(vals.get(btn, ""))
	match b:
		JOY_BUTTON_A:
			if btn == W.range:
				ed.range_clicked()
			elif btn == cn:
				ed.cancel_clicked()
			elif btn == ok:
				ed.ok_clicked()
			elif btn == W.delete:
				ed.delete_clicked()
			_click_sound()
		JOY_BUTTON_B:
			ed.cancel_clicked()
		JOY_BUTTON_X:
			ed.ok_clicked()
			_click_sound()
		JOY_BUTTON_DPAD_UP:
			if f == 0:
				f = list.size() - 2
			elif btn == cn and del_vis:
				f -= 3
			elif btn == cn or (btn == ok and del_vis):
				f -= 2
			else:
				f = maxi(f - 1, 0)
		JOY_BUTTON_DPAD_DOWN:
			if btn == W.delete or btn == ok or btn == cn:
				f = 0
			else:
				f += 1
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var lo := b == JOY_BUTTON_LEFT_SHOULDER
			match key:
				"mag_min":
					ed.mag_min_changed(_mg_slider(ed, key, 0 if lo else _slider_pos(ed, "mag_max")))
				"mag_max":
					ed.mag_max_changed(_mg_slider(ed, key, _slider_pos(ed, "mag_min") if lo else _slider_max(ed, key)))
				"dur":
					ed.duration_changed(_mg_slider(ed, key, 0 if lo else _slider_max(ed, key)))
				"area":
					ed.area_changed(_mg_slider(ed, key, 0 if lo else _slider_max(ed, key)))
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			var lft := b == JOY_BUTTON_DPAD_LEFT
			if btn == W.range:
				ed.range_clicked()
			elif lft and (btn == cn or (btn == ok and del_vis)):
				f -= 1
			elif not lft and (btn == W.delete or btn == ok):
				f += 1
			else:
				match key:
					"mag_min":
						var p := _slider_pos(ed, key)
						ed.mag_min_changed(_mg_slider(ed, key, p - 1 if lft else mini(p + 1, _slider_pos(ed, "mag_max"))))
					"mag_max":
						var p2 := _slider_pos(ed, key)
						ed.mag_max_changed(_mg_slider(ed, key, maxi(p2 - 1, _slider_pos(ed, "mag_min")) if lft else p2 + 1))
					"dur":
						ed.duration_changed(_mg_slider(ed, key, _slider_pos(ed, key) + (-1 if lft else 1)))
					"area":
						ed.area_changed(_mg_slider(ed, key, _slider_pos(ed, key) + (-1 if lft else 1)))
	if ed.is_dialog_open() and ed.dialog == dlg:
		dlg.set_meta("controller_focus", f)
		if prev != f:
			_eedit_highlight(_eedit_list(ed), prev, f)
	return true
