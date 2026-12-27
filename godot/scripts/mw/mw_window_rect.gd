class_name MWWindowRect
extends RefCounted
## Położenie i rozmiar okien – sekcja [Windows] ustawień OpenMW 0.52 (WindowManager::trackWindow,
## onWindowChangeCoord, toggleMaximized; InventoryWindow::getModeSettings). Zapamiętuje się prostokąt zwykły każdego
## okna (ułamki ekranu, main.window_store) i to, czy jest zmaksymalizowane; prostokąt maksymalizacji jest stały
## (wartości domyślne settings-default.cfg – w OpenMW także nie da się go zmienić w grze).

const RECTS := {
	"stats": Rect2(0.015, 0.015, 0.4275, 0.45), "spells": Rect2(0.63, 0.39, 0.36, 0.51), "map": Rect2(0.63, 0.015, 0.36, 0.37),
	"inventory": Rect2(0.015, 0.54, 0.45, 0.38), "inventory container": Rect2(0.015, 0.54, 0.45, 0.38),
	"inventory barter": Rect2(0.015, 0.54, 0.45, 0.38), "inventory companion": Rect2(0.015, 0.54, 0.45, 0.38),
	"container": Rect2(0.49, 0.54, 0.39, 0.38), "barter": Rect2(0.6, 0.27, 0.38, 0.63), "companion": Rect2(0.6, 0.27, 0.38, 0.63),
	"dialogue": Rect2(0.15, 0.5, 0.7, 0.45), "alchemy": Rect2(0.25, 0.25, 0.5, 0.5), "console": Rect2(0.255, 0.215, 0.49, 0.3125),
	"settings": Rect2(0.1, 0.1, 0.8, 0.8), "debug": Rect2(0.7, 0.0, 0.3, 1.0), "postprocessor": Rect2(0.01, 0.02, 0.44, 0.95),
}
const MAX := Rect2(0.015, 0.02, 0.97, 0.875)
const MAX_OTHER := {"stats": Rect2(0.255, 0.275, 0.4275, 0.45), "spells": Rect2(0.32, 0.02, 0.36, 0.88)}

static func _store(main, k: String) -> Dictionary:
	return main.window_store(k) if main != null and main.has_method("window_store") else {}

static func max_rect(key: String) -> Rect2:
	return MAX_OTHER.get(key, MAX)

static func is_max(main, key: String) -> bool:
	return bool(_store(main, "ui_max").get(key, false))

static func regular(main, key: String) -> Rect2:
	var s = _store(main, "ui_windows").get(key)
	return Rect2(float(s[0]), float(s[1]), float(s[2]), float(s[3])) if s is Array and s.size() == 4 else RECTS[key]

## Prostokąt, w którym okno się otwiera (ułamki ekranu).
static func current(main, key: String) -> Rect2:
	return max_rect(key) if is_max(main, key) else regular(main, key)

static func pixels(main, key: String, vp: Vector2) -> Rect2:
	var r := current(main, key)
	return Rect2(r.position * vp, r.size * vp)

## WindowBase::clampWindowCoordinates: całe okno na ekranie (chyba że minimum okna jest od niego większe).
static func clamp_window(w: Control) -> void:
	var vp := w.get_viewport_rect().size
	var mn := w.get_combined_minimum_size()
	if mn.x > vp.x or mn.y > vp.y:
		return
	w.size = w.size.min(vp)
	w.position = w.position.min(vp - w.size).max(Vector2.ZERO)

static func place(main, key: String, w: Control) -> void:
	var r := pixels(main, key, w.get_viewport_rect().size)
	w.size = r.size.floor()
	w.position = r.position.floor()
	clamp_window(w)
	mark(w)

## Położenie nadane przez program – commit zapisuje dopiero zmianę zrobioną przez gracza.
static func mark(w: Control) -> void:
	w.set_meta("placed", Rect2(w.position, w.size))

## WindowManager::onWindowChangeCoord. → czy coś zapisano
static func commit(main, key: String, w: Control) -> bool:
	var now := Rect2(w.position, w.size)
	if not w.has_meta("placed"):
		return false
	var was: Rect2 = w.get_meta("placed")
	was.size = was.size.max(w.get_combined_minimum_size())     # powiększenie przez dłuższą treść to nie zmiana gracza
	if was.is_equal_approx(now):
		return false
	w.set_meta("placed", now)
	var vp := w.get_viewport_rect().size
	_store(main, "ui_windows")[key] = [now.position.x / vp.x, now.position.y / vp.y, now.size.x / vp.x, now.size.y / vp.y]
	_store(main, "ui_max")[key] = false
	if main != null and main.has_method("save_window_settings"):
		main.save_window_settings()
	return true

## WindowManager::toggleMaximized. w może być null (okno niewidoczne – zmienia się tylko ustawienie).
static func toggle_max(main, key: String, w: Control) -> void:
	_store(main, "ui_max")[key] = not is_max(main, key)
	if w != null:
		place(main, key, w)
	if main != null and main.has_method("save_window_settings"):
		main.save_window_settings()

## Przeciąganie za pasek tytułu, zmiana rozmiaru krawędziami i (max_click) maksymalizacja: Shift + dwuklik w pasek.
## resized – po zmianie rozmiaru (także w trakcie ciągnięcia, z argumentem false; true – koniec).
static func attach(main, key: String, w: Control, head: Control, s: float, resized := Callable(), max_click := true) -> void:
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.gui_input.connect(func(e):
		if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			drag(w, e.relative)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and e.double_click and e.shift_pressed and max_click:
				toggle_max(main, key, w)
				if resized.is_valid():
					resized.call(true)
			elif not e.pressed:
				commit(main, key, w))
	add_edges(w, s, func(e, sc):
		if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			resize(w, e.relative, sc)
			if resized.is_valid():
				resized.call(false)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			if commit(main, key, w) and resized.is_valid():
				resized.call(true))

static func drag(w: Control, rel: Vector2) -> void:
	w.position += rel
	clamp_window(w)

## Window::notifyMouseDrag (MyGUI) dla widżetu „Action”: przesunięcie myszy × Scale – lewa/górna krawędź i rozmiar,
## z minimalnym rozmiarem okna (krawędź przeciwna stoi w miejscu).
static func resize(w: Control, d: Vector2, sc: Array) -> void:
	var clamped := (w.size + Vector2(d.x * float(sc[2]), d.y * float(sc[3]))).max(w.get_combined_minimum_size())
	var pos := w.position
	if float(sc[0]) != 0.0:
		pos.x += w.size.x - clamped.x             # lewa krawędź: prawa zostaje
	if float(sc[1]) != 0.0:
		pos.y += w.size.y - clamped.y
	w.position = pos
	w.size = clamped

## Widżety „Action” skórki MW_Window: [nazwa, kotwice/przesunięcia (px okna 256 × 256 → kotwice), Scale (x, y, w, h),
## kursor]. Kotwica 0 – od lewej/górnej, 1 – od prawej/dolnej krawędzi.
const WINDOW_ACTIONS := [
	["T", [0, 14, 0, 0, 1, -14, 0, 4], [0, 1, 0, -1], Control.CURSOR_VSIZE],
	["L", [0, 0, 0, 14, 0, 4, 1, -14], [1, 0, -1, 0], Control.CURSOR_HSIZE],
	["R", [1, -4, 0, 14, 1, 0, 1, -14], [0, 0, 1, 0], Control.CURSOR_HSIZE],
	["B", [0, 14, 1, -4, 1, -14, 1, 0], [0, 0, 0, 1], Control.CURSOR_VSIZE],
	["TL_T", [0, 4, 0, 0, 0, 14, 0, 4], [1, 1, -1, -1], Control.CURSOR_FDIAGSIZE],
	["TL", [0, 0, 0, 0, 0, 4, 0, 4], [1, 1, -1, -1], Control.CURSOR_FDIAGSIZE],
	["TL_B", [0, 0, 0, 4, 0, 4, 0, 14], [1, 1, -1, -1], Control.CURSOR_FDIAGSIZE],
	["TR_T", [1, -14, 0, 0, 1, -4, 0, 4], [0, 1, 1, -1], Control.CURSOR_BDIAGSIZE],
	["TR", [1, -4, 0, 0, 1, 0, 0, 4], [0, 1, 1, -1], Control.CURSOR_BDIAGSIZE],
	["TR_B", [1, -4, 0, 4, 1, 0, 0, 14], [0, 1, 1, -1], Control.CURSOR_BDIAGSIZE],
	["BL_T", [0, 0, 1, -14, 0, 4, 1, -4], [1, 0, -1, 1], Control.CURSOR_BDIAGSIZE],
	["BL", [0, 0, 1, -4, 0, 4, 1, 0], [1, 0, -1, 1], Control.CURSOR_BDIAGSIZE],
	["BL_B", [0, 4, 1, -4, 0, 14, 1, 0], [1, 0, -1, 1], Control.CURSOR_BDIAGSIZE],
	["BR_T", [1, -4, 1, -14, 1, 0, 1, -4], [0, 0, 1, 1], Control.CURSOR_FDIAGSIZE],
	["BR", [1, -4, 1, -4, 1, 0, 1, 0], [0, 0, 1, 1], Control.CURSOR_FDIAGSIZE],
	["BR_B", [1, -14, 1, -4, 1, -4, 1, 0], [0, 0, 1, 1], Control.CURSOR_FDIAGSIZE],
]

## Zmiana rozmiaru krawędziami jak skórka MW_Window (openmw_windows.skin.xml, widżety „Action”): krawędzie 4 px
## (TB_T/L/R/B, od 14 px od rogów), rogi z trzech części (4 × 4 i dwa odcinki 10 × 4 / 4 × 10); kursory
## hresize/vresize/dresize/dresize2. W nakładce nad treścią. input(zdarzenie, Scale)
static func add_edges(w: Control, s: float, input: Callable) -> void:
	var over := Control.new()
	over.name = "Overlay"
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(over)
	# w kontenerze nakładka leży w obszarze treści – strefy wysunięte o marginesy skórki do zewnętrznej krawędzi okna
	var sb: StyleBox = w.get_theme_stylebox("panel") if w is PanelContainer else null
	var m := [0.0, 0.0, 0.0, 0.0]
	if sb != null:
		m = [sb.get_margin(SIDE_LEFT), sb.get_margin(SIDE_TOP), sb.get_margin(SIDE_RIGHT), sb.get_margin(SIDE_BOTTOM)]
	var hx := func(anchor: float, off: float) -> float: return off * s + (float(m[2]) if anchor > 0.5 else -float(m[0]))
	var vy := func(anchor: float, off: float) -> float: return off * s + (float(m[3]) if anchor > 0.5 else -float(m[1]))
	for a in WINDOW_ACTIONS:
		var z := Control.new()
		z.name = "Resize_" + String(a[0])
		var r: Array = a[1]                        # [anchor_l, off_l, anchor_t, off_t, anchor_r, off_r, anchor_b, off_b]
		z.anchor_left = r[0]
		z.offset_left = hx.call(float(r[0]), float(r[1]))
		z.anchor_top = r[2]
		z.offset_top = vy.call(float(r[2]), float(r[3]))
		z.anchor_right = r[4]
		z.offset_right = hx.call(float(r[4]), float(r[5]))
		z.anchor_bottom = r[6]
		z.offset_bottom = vy.call(float(r[6]), float(r[7]))
		z.mouse_default_cursor_shape = int(a[3])
		var sc: Array = a[2]
		z.gui_input.connect(func(e): input.call(e, sc))
		over.add_child(z)
