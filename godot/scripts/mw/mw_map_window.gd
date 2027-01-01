extends CanvasLayer
## Okno mapy (etap 10) jak OpenMW MapWindow: mapa lokalna (segmenty widoku z góry wokół gracza, mgła wojny,
## drzwi do innych miejsc ze wskazaniem celu, strzałka gracza) i mapa świata (world/map/global.png z konwertera,
## znaczniki odwiedzonych nazwanych miejsc i odkrytych przez ShowMap, pozycja gracza); przeciąganie lewym przyciskiem,
## kółko myszy – przybliżenie tylko przy [Map] allow zooming (domyślnie wyłączone, jak w OpenMW).
## Przełącznik jak w OpenMW: przycisk „Świat”/„Lokalna”. Klawisz N (akcja „map_menu”).

signal closed

var main
var lmap                                 # MWLocalMap
var data_root := ""
var world_mode := false
var scale_ui := 1.0
var _root: Control
var _win: Control
var _view: Control
var _title: Label
var _toggle: Button
var _world_tex: Texture2D = null
var _world_info := {}
var _zoom := 1.0
var _pane: Control = null            # MW_MapView mapy świata (ScrollView)
var _world_rect: TextureRect = null
var door_markers: Array = []
var detect_markers: Array = []           # testy: [[rodzaj wykrycia, pozycja na mapie]]             # testy: [[nazwa celu, pozycja na mapie]]
var place_markers: Array = []            # testy: [[nazwa, x, y]]
var player_marker_pos := Vector2.ZERO    # testy
var custom_marker_nodes: Array = []      # testy: węzły znaczników notatek (meta „marker”)
var _center := Vector2.ZERO              # mapa lokalna: środek widoku, położenie gracza w segmentach, wielkość segmentu
var _pf := Vector2.ZERO
var _seg_px := 512.0
const LOCAL_MAP_WIDGET_SIZE := 512.0   # [Map] local map widget size (settings-default.cfg); HUD – zoom 0,5 (256)
var _markers_version := -1
var local_offset := Vector2.ZERO         # przesunięcie widoku mapy okolicy (setViewOffset) względem gracza
var local_zoom := 1.0                    # mLocalMapZoom
var _offset_anchor := Vector3.INF        # pozycja gracza, dla której przesunięcie obowiązuje (setPlayerPos → centerView)
const ZOOM_SPEED := 1.08                 # MapWindow: speed
var _refresh_t := 0.0
var _waiting := false

const WR := preload("res://scripts/mw/mw_window_rect.gd")
const WIN := Vector2(600, 560)
const UI := preload("res://scripts/mw/mw_ui.gd")
var embedded := false                    # część trybu menu (okna jak w OpenMW: mapa obok ekwipunku, statystyk, magii)

func _ready() -> void:
	layer = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _t(gm: String, def: String) -> String:
	return main.dialogue.gmst_text(gm, def) if main != null and main.dialogue != null else def

func _load_world() -> void:
	if not _world_info.is_empty():
		return
	var f := FileAccess.open(MWWorldDB.world_path(data_root, "map/map.json"), FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			_world_info = j
	var p := MWWorldDB.world_path(data_root, "map/map.json").get_base_dir().path_join("global.png")   # para z map.json
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img != null:
			_world_tex = ImageTexture.create_from_image(img)

## rect – położenie okna w trybie menu (osadzone: bez pauzy i własnego zamykania – robi to tryb menu).
## Układ openmw_map_window.layout: pasek tytułu MW_Window_Pinnable (nazwa komórki, pinezka), widok mapy na całe
## wnętrze okna, przycisk World/Local 61 × 22 nad mapą 10 px od prawej i 9 px od dołu.
func open(rect := Rect2(), menu = null) -> void:
	_load_world()
	embedded = rect.size != Vector2.ZERO
	_menu = menu
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	scale_ui = UI.ui_scale()
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE if embedded else Control.MOUSE_FILTER_STOP
	_root.theme = UI.theme(UI.ui_scale())
	add_child(_root)
	_win = PanelContainer.new()
	var wsize: Vector2 = rect.size.floor() if embedded else WIN * scale_ui     # MyGUI: współrzędne całkowite
	_win.position = rect.position.floor() if embedded else ((vp - wsize) / 2.0).floor()
	_win.custom_minimum_size = Vector2(40, 40) * scale_ui if embedded else wsize      # MinSize
	_win.size = wsize
	_root.add_child(_win)
	var box := VBoxContainer.new()
	_win.add_child(box)
	_title = Label.new()
	_title.name = "Text"
	var head := UI.add_head(box, _title, scale_ui)
	head.name = "Title"
	head.gui_input.connect(_title_input)
	if embedded and _menu != null:
		var pin := UI.pin_button(scale_ui, _menu.is_pinned("map"))
		pin.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_menu.toggle_pin("map")
				UI.set_pin_skin(pin, _menu.is_pinned("map"))
				pin.accept_event())
		head.add_child(pin)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(area)
	_view = Control.new()
	_view.clip_contents = true
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.gui_input.connect(_view_input)
	_resize_view((wsize - Vector2(16, 36) * scale_ui).max(Vector2(64, 64)) if embedded else Vector2(WIN.x - 20, WIN.y - 60) * scale_ui)
	if not embedded:
		_view.custom_minimum_size = _vsize
	area.add_child(_view)
	_toggle = Button.new()
	_toggle.name = "WorldButton"
	_toggle.pressed.connect(toggle_world)
	_toggle.anchor_left = 1.0
	_toggle.anchor_right = 1.0
	_toggle.anchor_top = 1.0
	_toggle.anchor_bottom = 1.0
	_toggle.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toggle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toggle.offset_right = -10.0 * scale_ui
	_toggle.offset_bottom = -9.0 * scale_ui
	_toggle.custom_minimum_size = Vector2(61, 22) * scale_ui
	area.add_child(_toggle)
	if not embedded:
		var close_b := Button.new()
		close_b.text = _t("sClose", "Close")
		close_b.pressed.connect(close)
		close_b.anchor_left = 0.0
		close_b.anchor_top = 1.0
		close_b.anchor_bottom = 1.0
		close_b.grow_vertical = Control.GROW_DIRECTION_BEGIN
		close_b.offset_left = 10.0 * scale_ui
		close_b.offset_bottom = -9.0 * scale_ui
		area.add_child(close_b)
	if embedded:
		WR.mark(_win)
		WR.attach(main, "map", _win, head, scale_ui, func(_end): relayout(), false)
	visible = true
	pinned_mode = false
	if main.has_method("window_store"):
		world_mode = bool(main.window_store("ui_map").get("global", world_mode))
	if not embedded:
		main.gui.push("map", [self])
	set_world(world_mode)

var _menu = null
var pinned_mode := false             # przypięta mapa poza trybem GUI (bez obsługi myszy)

func _title_input(e: InputEvent) -> void:
	if _menu != null:
		_menu._title_input(e, "map")

var _vsize := Vector2.ZERO           # rozmiar widoku mapy (Client okna)

## Zmieniony rozmiar okna: widok mapy na całe wnętrze.
func relayout() -> void:
	if not embedded or _win == null:
		return
	var v := (_win.size - Vector2(16, 36) * scale_ui).max(Vector2(64, 64))
	if v != _vsize:
		_resize_view(v)
		set_world(world_mode)

## MapWindow::onChangeScrollWindowCoord i ScrollView::setSize: środek widoku przesuwa się o połowę zmiany rozmiaru,
## ograniczony zakresem sprzed zmiany, potem widok dosuwany do brzegów; w kierunku, w którym mapa mieściła się
## w oknie (była na środku), po zmniejszeniu okna zostaje jej początek. Dotyczy obu map naraz, także ukrytej.
func _resize_view(v: Vector2) -> void:
	var old := _vsize
	_vsize = v
	if old == Vector2.ZERO or old == v:
		return
	var diff := (v / 2.0).floor() - (old / 2.0).floor()
	if _canvas != Vector2.ZERO:
		var at := _sv_update(_sv_set(_canvas_at, _canvas_at + diff, _canvas, old), _canvas, v)
		var mark := _center - _canvas_at                   # gracz na mapie
		_canvas_at = at
		local_offset = at + mark - v / 2.0
	if _world_size != Vector2.ZERO:
		_world_at = _sv_update(_sv_set(_world_at, _world_at + diff, _world_size, old), _world_size, v)

## MyGUI ScrollView::setViewOffset: tylko w kierunku, w którym mapa nie mieści się w widoku.
static func _sv_set(cur: Vector2, want: Vector2, canvas: Vector2, view: Vector2) -> Vector2:
	var out := cur
	for i in 2:
		if canvas[i] > view[i]:
			out[i] = clampf(want[i], view[i] - canvas[i], 0.0)
	return out

## MyGUI ScrollViewBase::updateScrollPosition (CanvasAlign = Center).
static func _sv_update(cur: Vector2, canvas: Vector2, view: Vector2) -> Vector2:
	var out := cur
	for i in 2:
		out[i] = clampf(cur[i], view[i] - canvas[i], 0.0) if canvas[i] > view[i] else floorf((view[i] - canvas[i]) / 2.0)
	return out

func set_window_visible(on: bool) -> void:
	if _win != null:
		_win.visible = on

## Mapa przypięta: zostaje po zamknięciu trybu menu, bez reakcji na mysz (jak okna OpenMW poza trybem GUI).
func set_pinned_mode(on: bool) -> void:
	pinned_mode = on
	if _win != null:
		_win.visible = true
		_win.propagate_call("set", ["mouse_filter", Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP])

## MapWindow::onWorldButtonClicked: wybór zostaje w ustawieniach ([Map] global).
func toggle_world() -> void:
	set_world(not world_mode)
	if main.has_method("window_store"):
		main.window_store("ui_map")["global"] = world_mode
		main.save_window_settings()

func set_world(on: bool) -> void:
	world_mode = on
	_toggle.text = _t("sLocal", "Local") if on else _t("sWorld", "World")
	for c in _view.get_children():
		c.queue_free()
	_pane = null
	_world_rect = null
	if on:
		_build_world()
	else:
		_build_local()

var _world_at := Vector2.ZERO            # położenie mapy świata w widoku (ScrollView::getViewOffset) i jej rozmiar
var _world_size := Vector2.ZERO
var _world_anchor := Vector3.INF         # pozycja gracza, dla której ustawiono widok (setPlayerPos → centerView)

# --- mapa lokalna ---------------------------------------------------------------------------------------

func _build_local() -> void:
	door_markers = []
	_waiting = false
	if main == null or main.player == null or lmap == null:
		return
	_title.text = main.display_location()
	var pp: Vector3 = main.player.global_position
	var T := LOCAL_MAP_WIDGET_SIZE * scale_ui * local_zoom    # LocalMapBase::getWidgetSize: zoom × [Map] local map widget size
	# LocalMapBase::setPlayerPos: zmiana pozycji gracza – centerView (przesunięcie z przeciągania znika)
	if not _offset_anchor.is_finite() or pp.distance_to(_offset_anchor) > 0.001:
		local_offset = Vector2.ZERO
		_offset_anchor = pp
	var L: Dictionary = lmap.locate(pp)
	var pf: Vector2 = L.f
	var segs: Array = lmap.visible_segments(pp)
	var grid: Array = lmap.grid(pp)
	var g0 := Vector2(grid[0])
	var g1 := Vector2(grid[1])
	_grid_cells = g1 - g0 + Vector2.ONE
	_canvas = _grid_cells * T                       # setCanvasSize
	_canvas_at = _view_offset(_vsize / 2.0 + local_offset - (pf - g0) * T, _canvas)
	for i in 2:                                      # MyGUI: położenia całkowite
		_canvas_at[i] = floorf(_canvas_at[i]) if _canvas[i] <= _vsize[i] else roundf(_canvas_at[i])
	var center: Vector2 = _canvas_at + (pf - g0) * T
	local_offset = center - _vsize / 2.0 if (center - _vsize / 2.0 - local_offset).length() > 1.0 else local_offset
	var top_y: float = pp.y + 60.0
	var layer_tiles := Control.new()
	layer_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(layer_tiles)
	if bool(main.get("fog_of_war") if main.get("fog_of_war") != null else true):
		var black := ColorRect.new()                # segmenty bez obrazu: mgła „black”
		black.color = Color.BLACK
		black.position = _canvas_at
		black.size = _canvas
		black.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_tiles.add_child(black)
	# kolejność jak LocalMapWidgetDepth: mapa, drzwi, mgła, kompas, znaczniki magiczne i notatki
	var layer_doors := Control.new()
	layer_doors.name = "Doors"
	layer_doors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(layer_doors)
	var layer_fog := Control.new()
	layer_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(layer_fog)
	var fw := _facing()
	_view.add_child(_compass(center.round(), lmap.to_q(Vector3(fw.x, 0, fw.z))))
	for s in segs:
		var pos: Vector2 = center + (Vector2(s) - pf) * T
		var tex: Texture2D = lmap.texture(s)
		if not lmap.has_render(s):
			_waiting = true
			lmap.request(s, top_y)
		if tex == null:
			var bg := ColorRect.new()
			bg.color = Color(0.12, 0.1, 0.08)
			bg.position = pos
			bg.size = Vector2(T, T)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			layer_tiles.add_child(bg)
		else:
			var r := TextureRect.new()
			r.texture = tex
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_SCALE
			r.position = pos
			r.size = Vector2(T, T)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			layer_tiles.add_child(r)
		var fog := TextureRect.new()
		fog.texture = lmap.fog_texture(s) if bool(main.get("fog_of_war") if main.get("fog_of_war") != null else true) else null   # ToggleFogOfWar
		fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fog.stretch_mode = TextureRect.STRETCH_SCALE
		fog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		fog.position = pos
		fog.size = Vector2(T, T)
		fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_fog.add_child(fog)
	# drzwi prowadzące gdzie indziej (LocalMapBase::updateDoorMarkers): znaczniki pod mgłą, podpowiedź
	# tylko w odkrytej części mapy (ToolTips: MarkerUserData::isPositionExplored)
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			var d: Dictionary = MWTravel.door_destination(n)
			if d.is_empty():
				continue
			var dl: Dictionary = lmap.locate((n as Node3D).global_position)
			var seen: bool = lmap.explored(dl.seg, dl.uv)
			var mp: Vector2 = center + (Vector2(dl.f) - pf) * T
			var name := _dest_name(d)
			door_markers.append([name, mp])
			# createDoorMarker: MarkerButton (textures\door_icon.dds 8 × 8), kolor normal / normal_over;
			# MapMarker: nazwa celu i notatki komórki docelowej (data->notes)
			var m := _marker_widget("textures/door_icon", Vector2(8, 8) * scale_ui, UI.color("normal"), UI.color("normal_over"), Color(0.85, 0.15, 0.1))
			m.name = "DoorMarker%d" % door_markers.size()
			m.position = mp.round() - (m.size / 2.0).floor()
			if seen:
				m.set_meta("mw_tip", {"type": "info", "text": name, "notes": notes_for_dest(d)})
			layer_doors.add_child(m)
	# MapWindow::updateMagicMarkers: Wykrywanie zwierząt / zaklęć / kluczy (World::listDetectedReferences)
	detect_markers = []
	if main.magic != null:
		for kind in ["creature", "enchantment", "key"]:
			for n in main.magic.detected_references(kind):
				var ml: Dictionary = lmap.locate((n as Node3D).global_position)
				var mp2: Vector2 = center + (Vector2(ml.f) - pf) * T
				detect_markers.append([kind, mp2])
				var dm := _detect_icon({"creature": "detect_animal_icon", "enchantment": "detect_enchantment_icon", "key": "detect_key_icon"}[kind], mp2)
				_view.add_child(dm)
	# miejsce zaklęcia Znak w tym samym świecie (textures\\menu_map_smark.dds)
	var mark = main.state.player.get("mark")
	if mark is Dictionary and String(mark.get("interior", "")).to_lower() == String(main.interior).to_lower():
		var mc := String(mark.get("pos", "")).split(",", false)
		if mc.size() >= 3:
			var mg: Dictionary = lmap.locate(MWCoords.mw_to_godot(Vector3(float(mc[0]), float(mc[1]), float(mc[2]))))
			var mi := _detect_icon("menu_map_smark", center + (Vector2(mg.f) - pf) * T)
			mi.name = "MarkSpot"
			_view.add_child(mi)
	_center = center
	_pf = pf
	_seg_px = T
	_build_custom_markers()
	player_marker_pos = center

var _canvas := Vector2.ZERO              # obszar mapy okolicy (setCanvasSize), jego położenie w widoku i liczba segmentów
var _canvas_at := Vector2.ZERO
var _grid_cells := Vector2(3, 3)

## MyGUI ScrollView (setViewOffset, updateScrollPosition): mapa większa od widoku nie wyjeżdża poza jego brzegi,
## mniejsza stoi na środku (CanvasAlign = Center).
func _view_offset(at: Vector2, canvas: Vector2) -> Vector2:
	var out := at
	for i in 2:
		out[i] = clampf(at[i], _vsize[i] - canvas[i], 0.0) if canvas[i] > _vsize[i] else (_vsize[i] - canvas[i]) / 2.0
	return out

## Znacznik magiczny 8 × 8 (addDetectionMarkers): bez podpowiedzi i bez myszy.
func _detect_icon(tex_name: String, at: Vector2) -> Control:
	var m := _marker_widget("textures/" + tex_name, Vector2(8, 8) * scale_ui, Color.WHITE, Color.WHITE, Color(0.9, 0.6, 0.2))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.position = at.round() - (m.size / 2.0).floor()
	return m

## Znacznik mapy (MarkerWidget): obraz z danych albo kwadrat zastępczy; kolor zwykły i pod kursorem.
func _marker_widget(tex_path: String, sz: Vector2, normal: Color, hover: Color, fallback: Color) -> Control:
	var tex: Texture2D = UI.marker_texture(tex_path) if tex_path.begins_with("textures/") else UI.texture(tex_path)
	var m: Control
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		m = tr
	else:
		var cr := ColorRect.new()
		cr.color = fallback
		m = cr
	m.size = sz
	m.custom_minimum_size = sz
	m.mouse_filter = Control.MOUSE_FILTER_PASS   # przeciąganie mapy także znad znacznika (eventMouseDrag)
	m.modulate = normal                   # setNormalColour / setHoverColour
	m.mouse_entered.connect(func(): m.modulate = hover)
	m.mouse_exited.connect(func(): m.modulate = normal)
	return m

## Komórka celu drzwi jako klucz znaczników (marker.dest).
func dest_cell_key(d: Dictionary) -> String:
	var ck := String(d.get("cell_key", ""))
	if not ck.is_empty():
		return ck.to_lower()
	var cn := String(d.get("cell_name", ""))
	if not cn.is_empty():
		return "int:" + cn.to_lower()
	var t: Transform3D = d.get("transform", Transform3D())
	var g := MWCoords.cell_of(t.origin)
	return "ext:%d,%d" % [g.x, g.y]

func notes_for_dest(d: Dictionary) -> Array:
	var cm = main.get("custom_markers")
	return cm.notes(dest_cell_key(d)) if cm != null else []

# --- notatki (CustomMarker) -------------------------------------------------------------------------------

## Klucz komórki dla znaczników: wnętrze – „int:nazwa”, zewnętrze – komórka punktu.
func _cell_key_at(world: Vector3) -> String:
	if not String(main.interior).is_empty():
		return "int:" + String(main.interior).to_lower()
	var g := MWCoords.cell_of(world)
	return "ext:%d,%d" % [g.x, g.y]

## Punkt świata (Godot) pod pozycją w widoku mapy lokalnej.
func view_to_world(p: Vector2) -> Vector3:
	var f := _pf + (p - _center) / _seg_px
	return lmap.q_to_world(f * lmap.seg_m + lmap.origin, 0.0)

func world_to_view(mw_x: float, mw_y: float) -> Vector2:
	var g := MWCoords.mw_to_godot(Vector3(mw_x, mw_y, 0))
	return _center + (Vector2(lmap.locate(g).f) - _pf) * _seg_px

## LocalMapBase::updateCustomMarkers: wnętrze – znaczniki komórki, zewnętrze – komórki siatki 3 × 3 wokół gracza;
## CustomMarkerButton (icons\map_marker_red.dds 16 × 16) nad mgłą, kolor 0,6 / 1,0, podpowiedź TextToolTipOneLine.
func _build_custom_markers() -> void:
	for n in custom_marker_nodes:
		if is_instance_valid(n):
			n.queue_free()
	custom_marker_nodes = []
	var cm = main.get("custom_markers")
	if cm == null or lmap == null:
		return
	_markers_version = cm.version
	var cells := []
	if not String(main.interior).is_empty():
		cells.append("int:" + String(main.interior).to_lower())
	else:
		var g := MWCoords.cell_of(main.player.global_position)
		for x in range(g.x - 1, g.x + 2):
			for y in range(g.y - 1, g.y + 2):
				cells.append("ext:%d,%d" % [x, y])
	for ck in cells:
		for mk in cm.in_cell(ck):
			var w := _marker_widget("icons/map_marker_red", Vector2(16, 16) * scale_ui, Color(0.6, 0.6, 0.6), Color(1, 1, 1), Color(0.9, 0.1, 0.1))
			w.name = "CustomMarker"
			w.position = world_to_view(float(mk.x), float(mk.y)).round() - (w.size / 2.0).floor()
			w.set_meta("marker", mk.duplicate())
			w.set_meta("mw_tip", {"type": "layout", "layout": "text_one_line", "description": String(mk.note)})
			w.gui_input.connect(_custom_marker_input.bind(w))
			_view.add_child(w)
			custom_marker_nodes.append(w)

var editing_marker := {}                 # mEditingMarker

func _custom_marker_input(e: InputEvent, w: Control) -> void:
	if pinned_mode:
		return
	if e is InputEventMouseButton and e.pressed and e.double_click and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		edit_marker(w.get_meta("marker"))
		w.accept_event()

func _view_input(e: InputEvent) -> void:
	if pinned_mode or world_mode:
		return                               # mapa świata – przeciąganie przez ScrollContainer (_drag_input)
	_drag_input(e)
	if e is InputEventMouseButton and e.pressed and e.double_click and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and Rect2(_canvas_at, _canvas).has_point((e as InputEventMouseButton).position):      # EventBoxLocal – tylko mapa
		new_marker_at((e as InputEventMouseButton).position)
		_view.accept_event()

## MapWindow::onDragStart / onMouseDrag: lewym przyciskiem – przesunięcie widoku mapy o ruch kursora; kółko –
## onMapZoomed (tylko [Map] allow zooming).
func _drag_input(e: InputEvent) -> void:
	if pinned_mode:
		return
	if e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		shift_map((e as InputEventMouseMotion).relative)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and not world_mode and bool(main.settings.get("allow_zooming", false)):
		var mb := e as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var cur: Vector2 = _view.get_local_mouse_position()
			zoom_map(mb.button_index == MOUSE_BUTTON_WHEEL_UP, cur)
			get_viewport().set_input_as_handled()

## EventBoxGlobal: kółko przybliża (allow zooming) albo nic nie robi.
func _world_wheel(e: InputEvent) -> void:
	if not e is InputEventMouseButton or not (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP,
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return
	_world_rect.accept_event()
	var mb := e as InputEventMouseButton
	if mb.pressed and not pinned_mode and bool(main.settings.get("allow_zooming", false)) \
			and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_map(mb.button_index == MOUSE_BUTTON_WHEEL_UP, _view.get_local_mouse_position())

## MapWindow::shiftMap / onMouseDrag: przesunięcie widoku (dodatnie – treść w prawo/w dół).
func shift_map(d: Vector2) -> void:
	if d == Vector2.ZERO:
		return
	if world_mode:
		_world_offset(_world_at + d.round())
		return
	var at := _view_offset(_canvas_at + d, _canvas)
	for i in 2:
		if not is_equal_approx(at[i], _canvas_at[i] + d[i]):
			d[i] = at[i] - _canvas_at[i]
	if d.is_zero_approx():
		return
	_canvas_at += d
	local_offset += d
	_center += d
	player_marker_pos += d
	for c in _view.get_children():
		if c is Control:
			(c as Control).position += d
		elif c is Node2D:
			(c as Node2D).position += d
	for dm in door_markers:
		dm[1] += d
	for dm in detect_markers:
		dm[1] += d

## MapWindow::onMapZoomed (+ zoomOnCursor): przybliżenie × 1,08 wokół kursora; mapa okolicy – od
## max(18 × 4 / 512, widok / (512 × liczba segmentów)) do 4; mapa świata – od
## dopasowania do widoku do 4. Na granicy nic się nie dzieje (0.52; do 0.51 zmieniał się rodzaj mapy).
func zoom_map(zoom_in: bool, cursor: Vector2) -> void:
	var sd := ZOOM_SPEED if zoom_in else 1.0 / ZOOM_SPEED
	var vsz: Vector2 = _vsize / scale_ui
	var min_local := maxf(18.0 * 4.0 / LOCAL_MAP_WIDGET_SIZE, maxf(vsz.x / (LOCAL_MAP_WIDGET_SIZE * _grid_cells.x), vsz.y / (LOCAL_MAP_WIDGET_SIZE * _grid_cells.y)))
	if world_mode:
		var cur_g := _zoom
		var min_g := 0.0
		if _world_tex != null:
			min_g = minf(vsz.x / _world_tex.get_width(), vsz.y / _world_tex.get_height())
		_zoom *= sd
		if zoom_in and _zoom > 4.0:
			_zoom = cur_g
			return
		if not zoom_in and _zoom < min_g:
			_zoom = cur_g
			return
		_zoom_global_on(cursor, sd)
	else:
		var cur_l := local_zoom
		local_zoom *= sd
		if zoom_in and local_zoom > 4.0:
			local_zoom = cur_l
			return
		if not zoom_in and local_zoom < min_local:
			local_zoom = cur_l
			return
		# zoomOnCursor: punkt pod kursorem zostaje na miejscu
		var vc: Vector2 = _vsize / 2.0
		var c0 := vc + local_offset
		local_offset = (cursor + (c0 - cursor) * sd) - vc
		_offset_anchor = main.player.global_position
		set_world(false)

## zoomOnCursor: punkt pod kursorem zostaje na miejscu.
func _zoom_global_on(cursor: Vector2, sd: float) -> void:
	var want := ((_world_at - cursor) * sd).round() + cursor
	set_world(true)
	_world_offset(want)

func _world_offset(want: Vector2) -> void:
	_world_at = _sv_set(_world_at, want, _world_size, _vsize)
	if _world_rect != null and is_instance_valid(_world_rect):
		_world_rect.position = _world_at

## MapWindow::onMapDoubleClicked: nowa notatka w klikniętym miejscu (bez przycisku usuwania, pusty tekst).
func new_marker_at(view_pos: Vector2) -> void:
	var w := view_to_world(view_pos)
	var mw := MWCoords.godot_to_mw(w)
	editing_marker = main.custom_markers.make(_cell_key_at(w), mw.x, mw.y, "")
	_open_note("", false)

## MapWindow::onCustomMarkerDoubleClicked: edycja istniejącej notatki (z przyciskiem usuwania).
func edit_marker(mk: Dictionary) -> void:
	editing_marker = mk.duplicate()
	_open_note(String(mk.note), true)

func _open_note(text: String, show_delete: bool) -> void:
	var dlg = main.get_edit_note_dialog()
	for c in dlg.ok_clicked.get_connections():
		dlg.ok_clicked.disconnect(c.callable)
	for c in dlg.delete_clicked.get_connections():
		dlg.delete_clicked.disconnect(c.callable)
	dlg.ok_clicked.connect(_on_note_ok)
	dlg.delete_clicked.connect(_on_note_delete)
	dlg.open(text, show_delete)

## onNoteEditOk: edycja – updateMarker, nowa – addMarker; okno zamknięte.
func _on_note_ok() -> void:
	var dlg = main.get_edit_note_dialog()
	if dlg.delete_button_shown():
		main.custom_markers.update(editing_marker, dlg.get_text())
	else:
		editing_marker["note"] = dlg.get_text()
		main.custom_markers.add(editing_marker)
	dlg.close()
	_refresh_markers()

## onNoteEditDelete: ConfirmationDialog „#{sDeleteNote}” → deleteMarker, okno notatki zamknięte.
func _on_note_delete() -> void:
	var c = main.confirm
	c.layer = 62                          # nad oknem notatki (oba w warstwie Modal, potwierdzenie na wierzchu)
	c.ask(_t("sDeleteNote", "Delete Note?"), func():
		main.custom_markers.delete(editing_marker)
		main.get_edit_note_dialog().close()
		_refresh_markers())

func _refresh_markers() -> void:
	if visible and not world_mode and _view != null:
		_build_custom_markers()

func _dest_name(d: Dictionary) -> String:
	var cell := String(d.get("cell_name", ""))
	if not cell.is_empty():
		return main.loc.plain(MWLocalization.key("CELL", cell, "NAME"), cell) if main.loc != null else cell
	var t: Transform3D = d.get("transform", Transform3D())
	var c: Dictionary = main.db.get_cell(main.db.exterior_key(MWCoords.cell_of(t.origin)))
	var nm := String(c.get("name", ""))
	if nm.is_empty():
		var reg := (String(c.region) if c.get("region") is String else "").to_lower()
		return String(main.envr.regions.get(reg, {}).get("name", reg)) if main.envr != null else reg
	return main.loc.plain(MWLocalization.key("CELL", nm, "NAME"), nm) if main.loc != null else nm

## CompassLocal / CompassGlobal (RotatingSkin, textures\\compass.dds 32 × 32): obrót zgodny z kierunkiem patrzenia.
func _compass(at: Vector2, dir: Vector2) -> Control:
	var tex: Texture2D = UI.texture("textures/compass")
	var c := TextureRect.new()
	c.name = "Compass"
	c.texture = tex
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_SCALE
	c.size = Vector2(32, 32) * scale_ui
	c.pivot_offset = c.size / 2.0
	c.position = at - c.size / 2.0
	c.rotation = Vector2(0, -1).angle_to(dir.normalized()) if dir.length() > 0.001 else 0.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex == null:                                        # dane bez tekstury (testy)
		var poly := Polygon2D.new()
		var s := 9.0 * scale_ui
		poly.polygon = PackedVector2Array([Vector2(0, -s), Vector2(s * 0.6, s * 0.7), Vector2(-s * 0.6, s * 0.7)])
		poly.color = Color(1.0, 0.85, 0.3)
		poly.position = c.size / 2.0
		c.add_child(poly)
	return c

func _facing() -> Vector3:
	var cam := main.player.get_node_or_null("Camera3D") as Node3D
	return -(cam.global_transform.basis.z if cam != null else (main.player as Node3D).global_transform.basis.z)

# --- mapa świata ----------------------------------------------------------------------------------------

func _world_px(mw: Vector3) -> Vector2:
	var cp := float(_world_info.get("cell_px", 18))
	var mn: Array = _world_info.get("min", [0, 0])
	var mx: Array = _world_info.get("max", [0, 0])
	return Vector2((mw.x / MWCoords.CELL_SIZE - float(mn[0])) * cp, (float(mx[1]) + 1.0 - mw.y / MWCoords.CELL_SIZE) * cp)

## Znane miejsca: nazwane komórki odwiedzone (player.map_visited) i odkryte skryptem ShowMap (prefiks nazwy).
func known_places() -> Array:
	var out := []
	var visited: Dictionary = main.state.player.get("map_visited", {})
	var prefixes: Array = (main.dialogue._ds().get("map_markers", []) as Array) if main.dialogue != null else []
	for e in _world_info.get("named", []):
		var nm := String(e[2])
		var known := visited.has("%d,%d" % [int(e[0]), int(e[1])])
		if not known:
			for p in prefixes:
				if nm.to_lower().begins_with(String(p).to_lower()):
					known = true
					break
		if known:
			out.append(e)
	return out

## Znaczniki mapy świata (MapWindow::addVisitedLocation, getMarkerSize): od przybliżenia 1 – każda komórka osobno,
## 12 × przybliżenie; poniżej 1 – jeden na miejscowość (nazwa do przecinka) w środku ciężkości, 12 × przybl. × √liczby.
func world_markers(places: Array, zoom: float) -> Array:
	var out := []
	var groups := {}
	for e in places:
		var nm := String(e[2])
		var disp: String = main.loc.plain(MWLocalization.key("CELL", nm, "NAME"), nm) if main.loc != null else nm
		var pos := Vector2(float(e[0]), float(e[1]))
		if zoom >= 1.0:
			out.append({"name": disp, "pos": pos, "cell": pos, "size": 12.0 * zoom})
			continue
		var g: Dictionary = groups.get_or_add(nm.get_slice(",", 0), {"name": disp.get_slice(",", 0), "sum": Vector2.ZERO, "n": 0, "cell": pos})
		g.sum += pos
		g.n += 1
	for k in groups:
		var g: Dictionary = groups[k]
		out.append({"name": g.name, "pos": g.sum / float(g.n), "cell": g.cell, "size": 12.0 * zoom * sqrt(float(g.n))})
	return out

var _ov_tex: ImageTexture = null
var _ov_img: Image = null
var _ov_version := -1
var _ov_done := {}

## Nakładka wielkości mapy świata: obrazy komórek z zapisu; woda (indeks palety poniżej 128: niebieski ponad czerwonym)
## zostaje z mapy podstawowej (mAlphaTexture).
func _overlay_texture() -> ImageTexture:
	if lmap == null or _world_tex == null:
		return null
	if _ov_version == lmap.overlay_version and _ov_tex != null:
		return _ov_tex
	_ov_version = lmap.overlay_version
	var saved: Dictionary = main.state.player.get("map_overlay", {})
	if saved.is_empty():
		_ov_tex = null
		_ov_img = null
		_ov_done = {}
		return null
	var base: Image = _world_tex.get_image()
	base.convert(Image.FORMAT_RGB8)
	var w := base.get_width()
	var bd := base.get_data()
	if _ov_img == null or _ov_done.keys().any(func(k): return not saved.has(k)):
		_ov_img = Image.create(w, base.get_height(), false, Image.FORMAT_RGBA8)
		_ov_done = {}
	var n: int = lmap.OVERLAY_PX
	if int(_world_info.get("cell_px", n)) != n:
		return null
	var mn: Array = _world_info.get("min", [0, 0])
	var mx: Array = _world_info.get("max", [0, 0])
	for k in saved:
		if _ov_done.get(k, "") == saved[k]:
			continue
		_ov_done[k] = saved[k]
		var cx := int(String(k).get_slice(",", 0))
		var cy := int(String(k).get_slice(",", 1))
		var d: PackedByteArray = lmap.overlay_cell(k)
		if d.is_empty() or cx < int(mn[0]) or cx > int(mx[0]) or cy < int(mn[1]) or cy > int(mx[1]):
			continue
		var x0 := (cx - int(mn[0])) * n
		var y0 := (int(mx[1]) - cy) * n
		var px := PackedByteArray()
		px.resize(n * n * 4)
		for y in n:
			for x in n:
				var i := (y * n + x) * 3
				var b := ((y0 + y) * w + x0 + x) * 3
				var o := (y * n + x) * 4
				px[o] = d[i]
				px[o + 1] = d[i + 1]
				px[o + 2] = d[i + 2]
				px[o + 3] = 0 if bd[b + 2] > bd[b] else 255
		_ov_img.blit_rect(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, px), Rect2i(0, 0, n, n), Vector2i(x0, y0))
	_ov_tex = ImageTexture.create_from_image(_ov_img)
	return _ov_tex

func _build_world() -> void:
	place_markers = []
	_title.text = main.display_location()       # setCellName: w obu widokach nazwa miejsca
	if _world_tex == null:
		var l := Label.new()
		l.text = "No world map – click \"Update\" in the launcher."
		_view.add_child(l)
		return
	var avail: Vector2 = _vsize
	var z := _zoom * scale_ui                 # resizeGlobalMap: obraz mapy świata × mGlobalMapZoom (domyślnie 1)
	_pane = Control.new()
	_pane.clip_contents = true
	_pane.size = avail
	_pane.gui_input.connect(_drag_input)
	_view.add_child(_pane)
	_world_rect = TextureRect.new()
	_world_rect.texture = _world_tex
	_world_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	_world_rect.gui_input.connect(_world_wheel)
	_world_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_world_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_world_size = (Vector2(_world_tex.get_width(), _world_tex.get_height()) * z).floor()       # setCanvasSize
	_world_at = _sv_update(_world_at, _world_size, _vsize)
	_world_rect.size = _world_size
	_world_rect.position = _world_at
	_pane.add_child(_world_rect)
	# GlobalMapOverlay: kolorowe obrazy odwiedzonych komórek (GlobalMap::exploreCell)
	var ov := _overlay_texture()
	if ov != null:
		var o := TextureRect.new()
		o.name = "GlobalMapOverlay"
		o.texture = ov
		o.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		o.stretch_mode = TextureRect.STRETCH_SCALE
		o.size = _world_size
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_world_rect.add_child(o)
	for e in world_markers(known_places(), _zoom):
		place_markers.append([e.name, int(e.cell.x), int(e.cell.y)])
		if int(e.size) < 6:
			continue                                          # setVisible(getHeight() >= 6)
		var mwp := Vector3((e.pos.x + 0.5) * MWCoords.CELL_SIZE, (e.pos.y + 0.5) * MWCoords.CELL_SIZE, 0)
		var m := _marker_widget("textures/door_icon", Vector2.ONE * float(int(e.size)) * scale_ui, UI.color("normal"), UI.color("normal"), Color(0.79, 0.65, 0.38))
		m.name = "PlaceMarker%d" % place_markers.size()
		m.position = (_world_px(mwp) * z - m.size / 2.0).floor()
		# setGlobalMapMarkerTooltip: notatki komórki zewnętrznej w podpowiedzi znacznika miejsca
		var cmk = main.get("custom_markers")
		var nts: Array = cmk.notes("ext:%d,%d" % [int(e.pos.x), int(e.pos.y)]) if cmk != null else []
		m.set_meta("mw_tip", {"type": "info", "text": e.name, "notes": nts})
		_world_rect.add_child(m)
	# gracz: we wnętrzu – ostatnia pozycja na zewnątrz
	var pmw := MWCoords.godot_to_mw(main.player.global_position)
	if not main.interior.is_empty():
		var le: Array = main.state.player.get("last_exterior", [])
		pmw = Vector3(float(le[0]), float(le[1]), 0) if le.size() >= 2 else Vector3.ZERO
	var pp := _world_px(pmw) * z
	player_marker_pos = pp
	var fw := _facing()
	_world_rect.add_child(_compass(pp, Vector2(fw.x, fw.z)))
	# centerView przy ruchu gracza; inaczej widok zostaje
	var at: Vector3 = main.player.global_position
	if not _world_anchor.is_finite() or at.distance_to(_world_anchor) > 0.001:
		_world_anchor = at
		_center_on(pp)

## MapWindow::centerView: widok na graczu (mapa okolicy – bez przesunięcia, mapa świata – strzałka gracza).
func center_view() -> void:
	if world_mode:
		_center_on(player_marker_pos)
	elif local_offset != Vector2.ZERO:
		shift_map(-local_offset)

func _center_on(p: Vector2) -> void:
	_world_offset((_vsize * 0.5 - (p + Vector2(0.01, 0.01)).floor()).floor())

func _process(delta: float) -> void:
	if not visible or world_mode:
		return
	_refresh_t += delta
	if _refresh_t > 0.5 and lmap != null and lmap._pending.is_empty() and _needs_refresh():
		_refresh_t = 0.0
		set_world(false)

func _needs_refresh() -> bool:
	var cm = main.get("custom_markers") if main != null else null
	return _waiting or (cm != null and cm.version != _markers_version)

func close() -> void:
	if not visible:
		return
	visible = false
	if _root != null:
		_root.queue_free()
		_root = null
	if not embedded and main != null and main.get("gui") != null:
		main.gui.remove("map")
	embedded = false
	pinned_mode = false
	closed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if not visible or pinned_mode:
		return
	if embedded and not (e is InputEventMouseButton):
		return                               # klawisze obsługuje tryb menu
	if not embedded and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("menu") or e.is_action_pressed("map_menu")):
		close()
		get_viewport().set_input_as_handled()

