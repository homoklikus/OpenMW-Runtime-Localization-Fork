extends CanvasLayer
## Panel shaderów „Post Processor HUD” (F2) jak OpenMW 0.52 (mwgui/postprocessorhud.cpp, openmw_postprocessor_hud.layout): lista
## technik .omwfx z VFS (filtr), łańcuch włączonych, włączanie, wyłączanie i kolejność (przyciski albo Shift + strzałki), opis techniki
## i edycja jej uniformów na żywo. Otwarcie przełącza techniki w tryb Debug (ShaderManager::Mode::Debug) – uniformy statyczne trafiają
## do bloku i zmieniają się bez kompilacji; zamknięcie zapisuje wartości i kompiluje techniki ze stałymi.
## Wymaga włączonego post-processingu ([Post Processing] enabled) – inaczej komunikat, jak w OpenMW. Panel liczy się jako tryb GUI (pauza).

const UI := preload("res://scripts/mw/mw_ui.gd")
const WR := preload("res://scripts/mw/mw_window_rect.gd")
const L10n := preload("res://scripts/mw/mw_l10n.gd")
const FILL := Color8(0x25, 0x43, 0x6b)
const PostFX := preload("res://scripts/mw/mw_postfx.gd")

var main
var win: Control = null
var filter: LineEdit = null
var inactive_list: ItemList = null
var active_list: ItemList = null
var info: RichTextLabel = null
var area: VBoxContainer = null
var shown = null                   # Technique w widoku konfiguracji
var _hint := ""                    # mOverrideHint – technika do ponownego zaznaczenia
var _s := 1.0

func _ready() -> void:
	layer = 97                     # warstwa Debug
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func is_open() -> bool:
	return visible

func _t(key: String, fallback := "") -> String:
	return L10n.ctx_text("OMWShaders", key, fallback if not fallback.is_empty() else key)

## „#{OMWShaders:Klucz}” w tekstach technik (setCaptionWithReplacing).
static func localized(s: String) -> String:
	var re := RegEx.create_from_string("#\\{([A-Za-z]+):([A-Za-z0-9]+)\\}")
	for m in re.search_all(s):
		s = s.replace(m.get_string(), L10n.ctx_text(m.get_string(1), m.get_string(2), m.get_string(2)))
	return s

## WindowManager::togglePostProcessorHud.
func toggle() -> void:
	if visible:
		close()
		return
	var pp = main.postprocessor()
	if not pp.enabled():
		main._toast(L10n.ctx_text("OMWEngine", "PostProcessingIsNotEnabled", "Post processing is not enabled"))
		return
	if win == null or not is_instance_valid(win):
		_build()
	visible = true
	pp.set_debug_mode(true)
	update_techniques()
	if inactive_list.get_selected_items().is_empty() and active_list.get_selected_items().is_empty():
		_select(active_list if active_list.item_count > 0 else inactive_list, 0)
	main.gui.update_visible()

func close() -> void:
	if not visible:
		return
	visible = false
	var pp = main.postprocessor()
	pp.save_settings()
	pp.set_debug_mode(false)
	main.gui.update_visible()

func _process(_dt: float) -> void:
	if visible and get_tree().paused:                  # główny węzeł gry stoi w pauzie: zmiany uniformów do renderera
		main.postprocessor().update_frame(0.0)

# --- budowa -------------------------------------------------------------------------------------------------------

func _build() -> void:
	_s = UI.ui_scale()
	win = PanelContainer.new()
	win.name = "PostProcessorHud"
	win.add_theme_stylebox_override("panel", UI.window_box_mw(_s))
	win.theme = UI.theme(_s)
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	win.custom_minimum_size = Vector2(600, 600) * _s
	add_child(win)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(8 * _s))
	win.add_child(box)
	var title := Label.new()
	title.text = _t("PostProcessHUD", "Post Processor HUD")
	var head := UI.add_head(box, title, _s)
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 300 * _s
	top.add_theme_constant_override("separation", roundi(6 * _s))
	box.add_child(top)
	var left := _column(top, _t("InactiveShaders", "Inactive Shaders"))
	filter = LineEdit.new()
	filter.name = "Filter"
	filter.text_changed.connect(func(_x): update_techniques())
	left.add_child(filter)
	inactive_list = _list(left, "InactiveList")
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", roundi(6 * _s))
	top.add_child(mid)
	for b in [["ButtonActivate", "right", func(): toggle_technique(true)], ["ButtonDeactivate", "left", func(): toggle_technique(false)],
			[], ["ButtonUp", "up", func(): move_shader(-1)], ["ButtonDown", "down", func(): move_shader(1)]]:
		if b.is_empty():
			var gap := Control.new()
			gap.custom_minimum_size.y = 25 * _s
			mid.add_child(gap)
			continue
		var bt := Button.new()
		bt.name = b[0]
		bt.icon = UI._arrow_icon(b[1], _s)
		bt.focus_mode = Control.FOCUS_NONE
		bt.pressed.connect(b[2])
		mid.add_child(bt)
	var right := _column(top, _t("ActiveShaders", "Active Shaders"))
	active_list = _list(right, "ActiveList")
	var help := Label.new()
	help.text = "[?]"
	help.tooltip_text = _t("KeyboardControls")
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	help.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(help)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.inner_box())
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(frame)
	var sc := ScrollContainer.new()
	sc.name = "ConfigLayout"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(sc)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + m, roundi(12 * _s))
	sc.add_child(pad)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", roundi(12 * _s))
	pad.add_child(body)
	info = RichTextLabel.new()
	info.name = "HeaderText"
	info.bbcode_enabled = true
	info.fit_content = true
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(info)
	area = VBoxContainer.new()
	area.name = "ConfigArea"
	area.add_theme_constant_override("separation", roundi(12 * _s))
	body.add_child(area)
	WR.place(main, "postprocessor", win)
	WR.attach(main, "postprocessor", win, head, _s)

func _column(parent: Control, caption: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	var l := Label.new()
	l.text = caption
	v.add_child(l)
	return v

func _list(parent: Control, nm: String) -> ItemList:
	var l := ItemList.new()
	l.name = nm
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.add_theme_stylebox_override("panel", UI.inner_box())
	l.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	l.add_theme_stylebox_override("selected", StyleBoxEmpty.new())
	l.add_theme_stylebox_override("selected_focus", StyleBoxEmpty.new())
	l.add_theme_stylebox_override("hovered", StyleBoxEmpty.new())
	l.add_theme_color_override("font_color", UI.color("normal"))
	l.add_theme_color_override("font_hovered_color", UI.color("normal_over"))
	l.add_theme_color_override("font_selected_color", UI.color("active"))
	l.item_selected.connect(func(i: int): _on_selected(l, i))
	l.gui_input.connect(func(e): _list_key(l, e))
	parent.add_child(l)
	return l

# --- listy --------------------------------------------------------------------------------------------------------

func _on_selected(l: ItemList, i: int) -> void:
	(inactive_list if l == active_list else active_list).deselect_all()
	update_config_view(l.get_item_metadata(i))

func _select(l: ItemList, i: int) -> void:
	if i < 0 or i >= l.item_count:
		return
	l.select(i)
	if visible:
		l.grab_focus()
	_on_selected(l, i)

func selected() -> String:
	for l in [inactive_list, active_list]:
		if not l.get_selected_items().is_empty():
			return String(l.get_item_metadata(l.get_selected_items()[0]))
	return ""

## PostProcessorHud::updateTechniques.
func update_techniques() -> void:
	var pp = main.postprocessor()
	var keep := _hint if not _hint.is_empty() else selected()
	_hint = ""
	inactive_list.clear()
	active_list.clear()
	var active := {}
	for t in pp.chain:
		if t.hidden:
			continue
		active[String(t.name).to_lower()] = true
		active_list.add_item(t.name)
		active_list.set_item_metadata(active_list.item_count - 1, t.name)
	var f := filter.text.to_lower()
	for n in pp.technique_names():
		if active.has(n) or not (f.is_empty() or n.contains(f)):
			continue
		var t = pp.technique_for_view(n)
		if t == null or t.hidden or (t.flags & PostFX.FLAG_HIDDEN) != 0:
			continue
		inactive_list.add_item(n)
		inactive_list.set_item_metadata(inactive_list.item_count - 1, n)
	for l in [active_list, inactive_list]:
		for i in l.item_count:
			if String(l.get_item_metadata(i)).to_lower() == keep.to_lower() and not keep.is_empty():
				l.select(i)
				_on_selected(l, i)
				if not filter.has_focus():
					l.grab_focus()
				return

## toggleTechnique: technika sterowana przez Lua (dynamic) jest zablokowana.
func toggle_technique(on: bool) -> void:
	var l := inactive_list if on else active_list
	if l.get_selected_items().is_empty():
		return
	var n := String(l.get_item_metadata(l.get_selected_items()[0]))
	var pp = main.postprocessor()
	_hint = n
	var t = pp.technique_for_view(n)
	if t == null or t.dynamic:
		return
	pp.toggle(n, on)
	update_techniques()

## moveShader: −1 w górę, 1 w dół.
func move_shader(dir: int) -> void:
	if active_list.get_selected_items().is_empty():
		return
	var i: int = active_list.get_selected_items()[0]
	var j := clampi(i + dir, 0, active_list.item_count - 1)
	var n := String(active_list.get_item_metadata(i))
	var pp = main.postprocessor()
	if j == i or pp.technique_for_view(n).dynamic:
		return
	_hint = n
	pp.toggle(n, true, j)
	update_techniques()

## notifyKeyButtonPressed: strzałki w bok – druga lista, z Shiftem – włączenie/wyłączenie, Shift + góra/dół – kolejność.
func _list_key(l: ItemList, e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed) or l.get_selected_items().is_empty():
		return
	var k := (e as InputEventKey).keycode
	var shift := (e as InputEventKey).shift_pressed
	if (k == KEY_LEFT and l == active_list) or (k == KEY_RIGHT and l == inactive_list):
		if shift:
			toggle_technique(l == inactive_list)
		else:
			l.deselect_all()
			_select(inactive_list if l == active_list else active_list, 0)
	elif shift and l == active_list and k in [KEY_UP, KEY_DOWN]:
		move_shader(-1 if k == KEY_UP else 1)
	elif not k in [KEY_LEFT, KEY_RIGHT]:
		return
	l.accept_event()

# --- opis i uniformy ----------------------------------------------------------------------------------------------

func _pair(key: String, value: String) -> String:
	return "[color=#%s]%s:[/color] %s" % [UI.color("header").to_html(false), key, value.replace("[", "[lb]")]

## updateConfigView.
func update_config_view(name: String) -> void:
	var pp = main.postprocessor()
	var t = pp.technique_for_view(name)
	shown = t
	for c in area.get_children():
		area.remove_child(c)
		c.queue_free()
	if t == null:
		info.text = ""
		return
	if not t.error.is_empty() and not t.valid:
		info.text = "[color=#%s]Shader Compile Error:[/color] <%s> failed to compile.\n\n%s" % [UI.color("negative").to_html(false), t.name,
				String(t.error).replace("[", "[lb]")]
		return
	var na := L10n.ctx_text("Interface", "NotAvailableShort", "N/A")
	var yes := L10n.ctx_text("Interface", "Yes", "Yes")
	var no := L10n.ctx_text("Interface", "No", "No")
	var flag := func(f: int) -> String: return no if (t.flags & f) != 0 else yes
	var lines := []
	if t.dynamic:
		lines.append(_pair(_t("ShaderLocked", "Locked"), _t("ShaderLockedDescription")))
	for e in [["Author", t.author], ["Version", t.version], ["Description", localized(t.description)]]:
		lines.append(_pair(_t(e[0]), String(e[1]) if not String(e[1]).is_empty() else na))
	lines.append("   ".join([_pair(_t("InInteriors", "Interiors"), flag.call(PostFX.FLAG_DISABLE_INTERIORS)),
		_pair(_t("InExteriors", "Exteriors"), flag.call(PostFX.FLAG_DISABLE_EXTERIORS)),
		_pair(_t("Underwater"), flag.call(PostFX.FLAG_DISABLE_UNDERWATER)), _pair(_t("Abovewater"), flag.call(PostFX.FLAG_DISABLE_ABOVEWATER))]))
	info.text = "\n\n".join(lines)
	if t.uniform_order.is_empty():
		return
	var reset := Button.new()
	reset.name = "Reset"
	reset.text = _t("ResetShader", "Reset shader to default state")
	reset.pressed.connect(func():
		for n in t.uniform_order:
			if bool(t.uniforms[n].static):
				pp.edit_uniform(t, n, _copy(t.uniforms[n].default))
		update_config_view(name))
	area.add_child(reset)
	for n in t.uniform_order:
		var u: Dictionary = t.uniforms[n]
		if not bool(u.static):                        # sterowane przez Lua (setUniform)
			continue
		if not String(u.header).is_empty():
			var h := Label.new()
			h.text = localized(u.header)
			h.add_theme_color_override("font_color", UI.color("header"))
			area.add_child(h)
		area.add_child(_uniform_row(t, n, u))

static func _copy(v):
	return (v as Array).duplicate() if v is Array else v

func _uniform_row(t, n: String, u: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = n
	row.add_theme_constant_override("separation", roundi(8 * _s))
	var editors := []
	var reset := Button.new()
	reset.text = _t("ShaderResetUniform", "r")
	row.add_child(reset)
	var client := HBoxContainer.new()
	client.custom_minimum_size = Vector2(225, 22) * _s
	client.add_theme_constant_override("separation", roundi(2 * _s))
	row.add_child(client)
	if not (u.choices as Array).is_empty():
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for c in u.choices:
			ob.add_item(localized(String(c[0])))
		ob.item_selected.connect(func(i: int): main.postprocessor().edit_uniform(t, n, _copy(u.choices[i][1])))
		editors.append(func():
			for i in u.choices.size():
				if u.choices[i][1] == u.value:
					ob.select(i))
		client.add_child(ob)
	elif String(u.type) == "bool":
		var b := Button.new()
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool):
			b.text = L10n.ctx_text("Interface", "On" if on else "Off", "On" if on else "Off")
			main.postprocessor().edit_uniform(t, n, on))
		editors.append(func():
			b.set_pressed_no_signal(bool(u.value))
			b.text = L10n.ctx_text("Interface", "On" if bool(u.value) else "Off", "On" if bool(u.value) else "Off"))
		client.add_child(b)
	else:
		for i in ((u.default as Array).size() if u.default is Array else 1):
			var ed := NumberEdit.new(self, t, n, u, i if u.default is Array else -1)
			client.add_child(ed)
			editors.append(ed.queue_redraw)
	reset.pressed.connect(func():
		main.postprocessor().edit_uniform(t, n, _copy(u.default))
		for f in editors:
			f.call())
	for f in editors:
		f.call()
	var l := Label.new()
	l.text = localized(u.display_name) if not String(u.display_name).is_empty() else n
	l.tooltip_text = localized(u.description)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	return row

## Fx::Widgets::EditNumber: wartość z wypełnieniem wg zakresu; strzałki, kółko i przeciąganie zmieniają ją o krok
## (z Shiftem przy przeciąganiu – 1/20 kroku).
class NumberEdit extends Control:
	var hud
	var t
	var n: String
	var u: Dictionary
	var i: int
	func _init(h, technique, uniform: String, data: Dictionary, index: int) -> void:
		hud = h
		t = technique
		n = uniform
		u = data
		i = index
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
		custom_minimum_size = Vector2(40, 22) * hud._s
	func _part(v, def: float) -> float:
		if v == null:
			return def
		return float(v[i]) if i >= 0 else float(v)
	func value() -> float:
		return _part(u.value, 0.0)
	func increment(d: float) -> void:
		var v := clampf(value() + d, _part(u.min, -3.4e38), _part(u.max, 3.4e38))
		var out = v
		if i >= 0:
			out = (u.value as Array).duplicate()
			out[i] = v
		elif String(u.type) == "int":
			out = int(v)
		hud.main.postprocessor().edit_uniform(t, n, out)
		queue_redraw()
	func step(shift := false) -> float:
		var s := float(u.step) / (20.0 if shift else 1.0)
		return maxf(1.0, floorf(s)) if String(u.type) == "int" else s
	func _gui_input(e: InputEvent) -> void:
		var arrow: float = 16.0 * hud._s
		if e is InputEventMouseButton and e.pressed:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP: increment(step())
				MOUSE_BUTTON_WHEEL_DOWN: increment(-step())
				MOUSE_BUTTON_LEFT:
					if e.position.x < arrow:
						increment(-step())
					elif e.position.x > size.x - arrow:
						increment(step())
				_: return
			accept_event()
		elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and e.relative.x != 0.0:
			increment(step(e.shift_pressed) * signf(e.relative.x))
			accept_event()
	func _draw() -> void:
		var lo := _part(u.min, 0.0)
		var span := _part(u.max, 0.0) - lo
		var fill := 1.0 if u.min == null or u.max == null or span <= 0.0 else clampf((value() - lo) / span, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * fill, size.y)), FILL)
		draw_style_box(UI.inner_box(), Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		var fs: int = roundi(14 * hud._s)
		var y := (size.y + f.get_ascent(fs) - f.get_descent(fs)) / 2.0
		var text := str(int(value())) if String(u.type) == "int" else "%.3f" % value()
		draw_string(f, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, UI.color("header"))
		for d in [["left", 3.0], ["right", size.x / hud._s - 15.0]]:
			var ic := UI._arrow_icon(d[0], hud._s)
			if ic != null:
				draw_texture(ic, Vector2(d[1] * hud._s, (size.y - ic.get_height()) / 2.0))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("toggle_postprocessor_hud"):
		toggle()
		get_viewport().set_input_as_handled()
