extends CanvasLayer
## Etap 11B: renderer elementów openmw.ui w Godocie.
##
## Przeniesienie components/lua_ui OpenMW 0.52 (widget.cpp, flex.cpp, container.cpp, text.cpp, textedit.cpp,
## image.cpp, window.cpp, layers.cpp): drzewo WidgetExtension z dziećmi i dziećmi szablonu, gniazdo („slot”),
## właściwości (props → właściwości szablonu → wartość domyślna), współrzędne (position/size + relativePosition/
## relativeSize × rozmiar rodzica − anchor × rozmiar; wymuszone przez Flex), LuaFlex (grow, stretch, align,
## arrange, autoSize), LuaContainer (rozmiar do zawartości), LuaText (autoSize – rozmiar tekstu), LuaTextEdit,
## LuaImage (atlas, kafelkowanie, kolor), LuaWindow (przeciąganie „caption”/„action”, zdarzenie windowDrag),
## zdarzenia myszy, klawiatury i fokusu z propagacją do rodzica (propagateEvents, wynik callbacku). Warstwy jak
## files/data/mygui/openmw_layers.xml (pick → interaktywna). Elementy z MENU przetrwają wczytanie gry.

const UIScript := preload("res://scripts/mw/mw_ui.gd")

# openmw_layers.xml: nazwa, pick (interaktywna)
const DEFAULT_LAYERS := [["Scene", false], ["FadeToBlack", false], ["HitOverlay", false], ["HUD", true],
	["JournalBooks", true], ["Windows", true], ["DragAndDrop", false], ["DrowningBar", false],
	["MainMenuBackground", true], ["MainMenu", true], ["Settings", true], ["ControllerButtons", false],
	["LoadingScreenBackground", true], ["LoadingScreen", true], ["Debug", true], ["Console", true],
	["Modal", true], ["Popup", true], ["Notification", false], ["Video", true], ["InputBlocker", true],
	["Pointer", false]]

var host                       # MWLuaHost (runtime.ui_event)
var layers: Array = []         # [{"name", "interactive", "node": Control}]
var layout_gen := 0            # Ext.update_coord: numer stanu drzew (zmiana po budowie unieważnia zapamiętany układ)
var layout_memo := true        # wyłączany tylko w teście równości układu
var elements := {}             # id → Ext (korzeń elementu)
var element_layer := {}        # id → nazwa warstwy
var data_dirs: PackedStringArray = []
var _tex_cache := {}
var _pending_roots := {}       # element → Ext jeszcze bez rodzica (dziecko innego elementu)
var attached := {}             # element → Control: LuaAdapter (strona ustawień skryptów w oknie opcji)

class Ext:
	var r                        # renderer
	var type := "Widget"
	var name := ""
	var id := ""                 # identyfikator węzła dla zdarzeń (Lua: nodeCallbacks)
	var element_id := -1         # korzeń elementu
	var props: Dictionary = {}
	var tprops: Dictionary = {}
	var external: Dictionary = {}
	var events: Dictionary = {}
	var children: Array = []
	var template_children: Array = []
	var parent: Ext = null
	var template_child := false
	var slot: Ext = null
	var control: Control
	var force_pos := false
	var force_size := false
	var forced := Rect2i()
	var visible_prop := true
	var propagate := true
	var abs_pos := Vector2i.ZERO
	var abs_size := Vector2i.ZERO
	var rel_pos := Vector2.ZERO
	var rel_size := Vector2.ZERO
	var anchor := Vector2.ZERO
	var coord := Rect2i()
	# typy szczególne
	var children_size := Vector2i.ZERO     # Flex
	var inner_size := Vector2i.ZERO        # Container
	var outer_size := Vector2i.ZERO
	var label: Label                       # Text / caption
	var edit: Control                      # TextEdit
	var move_resize := Rect2i()            # Window
	var change_scale := Rect2i()
	var prev_mouse := Vector2i.ZERO
	# 0.52: marginesy treści (padding: lewy, górny, prawy, dolny) i kursor widżetu
	var pad := [0, 0, 0, 0]
	var content: Control = null            # mContentWidget – tylko przy marginesach (przesuwa i przycina dzieci)
	var cursor := ""

	func content_offset() -> Vector2i:
		return Vector2i(pad[0], pad[1])

	func content_size() -> Vector2i:
		return pad_size(calculate_size())

	func pad_size(s: Vector2i) -> Vector2i:
		return Vector2i(maxi(0, s.x - pad[0] - pad[2]), maxi(0, s.y - pad[1] - pad[3]))

	func has_pad() -> bool:
		return pad[0] != 0 or pad[1] != 0 or pad[2] != 0 or pad[3] != 0

	## Rodzic dzieci układu (nie szablonu).
	func child_host() -> Control:
		if not has_pad():
			return control
		if content == null:
			content = Control.new()
			content.name = "Content"
			content.clip_contents = true
			content.mouse_filter = Control.MOUSE_FILTER_IGNORE
			control.add_child(content)
		return content

	func prop(n: String, def):
		if props.has(n) and props[n] != null:
			return props[n]
		if tprops.has(n) and tprops[n] != null:
			return tprops[n]
		return def

	func ext_value(n: String, def):
		return external[n] if external.has(n) and external[n] != null else def

	func is_root() -> bool:
		return element_id >= 0

	# --- WidgetExtension::updateProperties i pochodne ---------------------------------------------------
	func update_properties() -> void:
		propagate = bool(prop("propagateEvents", true))
		abs_pos = Vector2i(r.vec(prop("position", null), Vector2.ZERO))
		abs_size = Vector2i(r.vec(prop("size", null), Vector2.ZERO))
		rel_pos = r.vec(prop("relativePosition", null), Vector2.ZERO)
		rel_size = r.vec(prop("relativeSize", null), Vector2.ZERO)
		anchor = r.vec(prop("anchor", null), Vector2.ZERO)
		visible_prop = bool(prop("visible", true))
		control.modulate.a = float(prop("alpha", 1.0))
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE if bool(prop("ignorePointerEvents", false)) else Control.MOUSE_FILTER_STOP
		if edit != null:
			edit.mouse_filter = control.mouse_filter
		cursor = String(prop("_cursor", ""))
		var pv = prop("padding", null)
		pad = [0, 0, 0, 0]
		if pv is Dictionary and pv.get("__vec4") is Array:
			pad = (pv.__vec4 as Array).map(func(x): return int(x))
		match type:
			"Text":
				r.style_label(label, self)
				_ts = NO_SIZE
			"TextEdit":
				r.style_edit(edit, self)
			"Image":
				r.style_image(self)
			"Window":
				var cap := find_deep_in_templates("caption")
				if cap != null and cap.label != null:
					cap.label.text = String(prop("caption", ""))
				move_resize = Rect2i()
				clear_forced()

	func find_deep(flag: String) -> Ext:
		for w in children:
			var res: Ext = w.find_deep(flag)
			if res != null:
				return res
		if bool(ext_value(flag, false)):
			return self
		return null

	func find_all(flag: String, out: Array) -> void:
		if bool(ext_value(flag, false)):
			out.append(self)
		for w in children:
			w.find_all(flag, out)

	func find_deep_in_templates(flag: String) -> Ext:
		for w in template_children:
			var res: Ext = w.find_deep(flag)
			if res != null:
				return res
		return null

	func update_template() -> void:
		var s := find_deep_in_templates("slot")
		slot = self if s == null else s.slot

	func clear_forced() -> void:
		force_pos = false
		force_size = false

	# --- współrzędne --------------------------------------------------------------------------------------
	func parent_size() -> Vector2i:
		if parent == null:
			# LuaAdapter: korzeń strony ustawień w LuaContainer (rozmiar dzieci liczony od zera)
			return Vector2i.ZERO if r.attached.has(element_id) else r.layer_size()
		if template_child:
			return parent.template_scaling_size()
		return parent.child_scaling_size()

	func base_size() -> Vector2i:
		if force_size:
			return forced.size
		var p := parent_size()
		return Vector2i(abs_size.x + int(rel_size.x * p.x), abs_size.y + int(rel_size.y * p.y))

	const NO_SIZE := Vector2i(-1, -1)
	var _ts := NO_SIZE                     # rozmiar tekstu (autoSize) – liczony raz na zmianę właściwości

	func calculate_size() -> Vector2i:
		match type:
			"Flex":
				var sz := base_size()
				if bool(prop("autoSize", true)):
					sz = sz.max(children_size)
				return sz
			"Container":
				return outer_size
			"Text":
				if bool(prop("autoSize", true)):
					if _ts == NO_SIZE:
						_ts = r.text_size(label)
					return _ts
			"TextEdit":
				var sz2 := base_size()
				var ro := bool(prop("readOnly", false))
				var ml := bool(prop("multiline", false))
				if (ro or not ml) and bool(prop("autoSize", false)):
					var font_h := int(prop("textSize", 10))
					var th: int = r.text_size_edit(edit, pad_size(sz2).x).y if ml else font_h
					sz2.y = maxi(sz2.y, th + pad[1] + pad[3])
				return sz2
		return base_size()

	func calculate_position(size: Vector2i) -> Vector2i:
		if force_pos:
			return forced.position
		var p := parent_size()
		return Vector2i(abs_pos.x + int(rel_pos.x * p.x - anchor.x * size.x),
			abs_pos.y + int(rel_pos.y * p.y - anchor.y * size.y))

	func calculate_coord() -> Rect2i:
		var s := calculate_size()
		return Rect2i(calculate_position(s), s)

	func child_scaling_size() -> Vector2i:
		match type:
			"Container":
				return Vector2i.ZERO
			"Flex":
				var sz := base_size()
				if bool(prop("autoSize", true)):
					if bool(prop("horizontal", false)):
						sz.x = 0
					else:
						sz.y = 0
				return sz
		return slot.pad_size(slot.coord.size)

	func template_scaling_size() -> Vector2i:
		if type == "Container":
			return inner_size
		return coord.size

	# Flex układa każde dziecko dwa razy na przebieg (updateChildren i pętla niżej), więc koszt rósł jak 2^głębokość:
	# strona ustawień moda z 7,8 tys. węzłów budowała się 7–9 s. Poddrzewo pomijamy tylko wtedy, gdy poprzedni pełny
	# przebieg z tymi samymi danymi wejściowymi (rozmiar rodzica, wymuszenia) niczego już nie zmienił (punkt stały);
	# zmiana drzewa lub właściwości po budowie podnosi r.layout_gen i unieważnia wszystko. Zwraca: czy coś się zmieniło.
	var _key: Array = []
	var _state: Array = []
	var _stable := false

	func update_coord() -> bool:
		var key := [r.layout_gen, parent_size(), force_pos, force_size, forced]
		if _stable and r.layout_memo and key == _key:
			return false
		var changed := _update_coord()
		var st := [coord, children_size, inner_size, outer_size]
		changed = changed or st != _state
		_stable = not changed and key == _key
		_key = key
		_state = st
		return changed

	func _update_coord() -> bool:
		var changed := false
		if type == "Flex":
			changed = update_flex_children()
		elif type == "Container":
			update_size_to_fit()
		control.visible = visible_prop
		coord = calculate_coord()
		control.position = Vector2(coord.position)
		control.size = Vector2(coord.size)
		if edit != null:
			edit.position = Vector2(content_offset())
			edit.size = Vector2(pad_size(coord.size))
		if label != null and type == "Text":
			label.position = Vector2(content_offset())
			label.size = Vector2(pad_size(coord.size))
		if content != null:
			content.position = Vector2(content_offset())
			content.size = Vector2(pad_size(coord.size))
		for w in template_children:
			changed = w.update_coord() or changed
		for w in children:
			changed = w.update_coord() or changed
		if type == "Image":
			r.layout_image(self)
		return changed

	# LuaFlex::updateChildren (0.52: odstęp „gap”, zawijanie „wrap” przy stałym rozmiarze)
	func update_flex_children() -> bool:
		var changed := false
		var h := bool(prop("horizontal", false))
		var auto := bool(prop("autoSize", true))
		var gap := int(prop("gap", 0))
		var wrap := bool(prop("wrap", false))
		var a := 0 if h else 1                      # oś główna / poprzeczna
		var b := 1 - a
		var cs := Vector2i.ZERO
		if auto:
			var first := true
			for w in children:
				w.clear_forced()
				var s: Vector2i = w.calculate_size()
				cs[a] += s[a] + (0 if first else gap)
				cs[b] = maxi(cs[b], s[b])
				first = false
			children_size = cs
		var fs := calculate_size()
		var align := MWLuaUiAlign.name_of(prop("align", 0))
		var arrange := MWLuaUiAlign.name_of(prop("arrange", 0))
		var cross := 0
		var i := 0
		while i < children.size():
			var start := i
			var used := 0
			var left: int = fs[a]
			var track := 0
			var total_grow := 0.0
			while i < children.size():
				var w: Ext = children[i]
				w.clear_forced()
				var s: Vector2i = w.calculate_size()
				var add: int = s[a] + (gap if i > start else 0)
				if not auto and wrap and i > start and left < add:
					break
				used += add
				left -= add
				track = maxi(s[b], track)
				total_grow += maxf(0.0, float(w.ext_value("grow", 0.0)))
				i += 1
			left = maxi(0, left)
			var total_left := left
			var at := RendererUtil.align_size(fs[a], used + (total_left if total_grow > 0.0 else 0), align)
			var target: int = track if wrap else fs[b]
			for k in range(start, i):
				var w: Ext = children[k]
				var s: Vector2i = w.calculate_size()
				var g := maxf(0.0, float(w.ext_value("grow", 0.0)))
				if g > 0.0:
					var px := clampi(roundi(g / total_grow * total_left), 0, left)
					s[a] += px
					left -= px
				var stretch := clampf(float(w.ext_value("stretch", 0.0)), 0.0, 1.0)
				s[b] = maxi(s[b], clampi(roundi(stretch * target), 0, target))
				var pos := Vector2i.ZERO
				pos[a] = at
				at += s[a] + gap
				pos[b] = cross + RendererUtil.align_size(target, s[b], arrange)
				w.force_pos = true
				w.force_size = true
				w.forced = Rect2i(pos, s)
				changed = w.update_coord() or changed
			cross += track + gap
		children_size = cs
		return changed

	# LuaContainer::updateSizeToFit
	# WidgetExtension::setChildren → updateChildren (przy budowie drzewa, od liści): LuaFlex – rozmiar dzieci i ich
	# rozmieszczenie, LuaContainer – updateSizeToFit; bez tego zakotwiczenie (anchor) liczyło się z rozmiarem 0
	func update_children() -> void:
		if type == "Flex":
			update_flex_children()
		elif type == "Container":
			update_size_to_fit()

	func update_size_to_fit() -> void:
		var inner := Vector2i.ZERO
		for w in children:
			var c: Rect2i = w.calculate_coord()
			inner = inner.max(c.position + c.size)
		var outer := inner
		for w in template_children:
			var c: Rect2i = w.calculate_coord()
			outer = outer.max(c.position + c.size)
		inner_size = inner
		outer_size = outer

class MWLuaUiAlign:
	## LuaUi::Alignment: Start = 0, Center = 1, End = 2 (ui.ALIGNMENT); nazwa dopuszczona dla zgodności wstecznej
	static func name_of(v) -> String:
		if v is int or v is float:
			return ["Start", "Center", "End"][clampi(int(v), 0, 2)]
		return String(v) if v != null else "Start"

class RendererUtil:
	static func align_size(container: int, content: int, a: String) -> int:
		match a:
			"Center": return (container - content) / 2
			"End": return container - content
		return 0

func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	for l in DEFAULT_LAYERS:
		_add_layer(layers.size(), String(l[0]), bool(l[1]))

## LuaManager::inputEvent – zdarzenia wejścia do skryptów MENU i gracza (bez przechwytywania)
func _input(e: InputEvent) -> void:
	if host != null:
		host.on_input(e)

## Warstwy openmw_layers.xml przeplecione z warstwami okien portu (CanvasLayer): HUD 5, okna gry 20–25, MainMenu
## 40, Settings 41, Notification portu (komunikaty) 45, ekran ładowania 59 … – okna Lua („Windows”) nad oknami
## portu, ale pod menu głównym i komunikatami (warstwa Notification OpenMW jest nad Windows).
const LAYER_CANVAS := {"Scene": 1, "FadeToBlack": 4, "HitOverlay": 4, "HUD": 5, "JournalBooks": 22, "Windows": 26,
	"DragAndDrop": 27, "DrowningBar": 28, "MainMenuBackground": 39, "MainMenu": 40, "Settings": 41,
	"ControllerButtons": 44, "LoadingScreenBackground": 58, "LoadingScreen": 59, "Debug": 62, "Console": 63,
	"Modal": 64, "Popup": 65, "Notification": 66, "Video": 120, "InputBlocker": 121, "Pointer": 122}

func _add_layer(index: int, lname: String, interactive: bool) -> void:
	var cl := CanvasLayer.new()
	cl.name = "Layer_" + lname
	var ci := 26
	if LAYER_CANVAS.has(lname):
		ci = int(LAYER_CANVAS[lname])
	elif index > 0 and index - 1 < layers.size():
		ci = int((layers[index - 1].canvas as CanvasLayer).layer)    # własna warstwa: obok sąsiedniej
	cl.layer = ci
	var c := Control.new()
	c.name = "Root"
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(c)
	add_child(cl)
	move_child(cl, mini(index, get_child_count() - 1))
	layers.insert(index, {"name": lname, "interactive": interactive, "node": c, "canvas": cl})

func layer_size() -> Vector2i:
	var vp := get_viewport()
	return Vector2i(vp.get_visible_rect().size) if vp != null else Vector2i(1920, 1080)

func layer_list() -> Array:
	var s := layer_size()
	return layers.map(func(l): return {"name": l.name, "size": [s.x, s.y]})

func _layer_index(lname: String) -> int:
	for i in layers.size():
		if layers[i].name == lname:
			return i
	return -1

## Layer::insert (insertAfter: where = 1, insertBefore: where = 0)
func insert_layer(ref: String, lname: String, interactive: bool, where: int):
	var i := _layer_index(ref)
	if i < 0:
		return "Couldn't insert %s non-existent layer %s" % ["after" if where == 1 else "before", ref]
	if _layer_index(lname) >= 0:
		return null
	_add_layer(i + where, lname, interactive)
	return null

# --- wartości właściwości z Lua -------------------------------------------------------------------------

func vec(v, def: Vector2) -> Vector2:
	if v is Dictionary and (v as Dictionary).has("__vec2"):
		return Vector2(float(v.__vec2[0]), float(v.__vec2[1]))
	return def

func color(v, def: Color) -> Color:
	if v is Dictionary and (v as Dictionary).has("__color"):
		var c: Array = v.__color
		return Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if c.size() > 3 else 1.0)
	return def

# --- budowa drzewa ------------------------------------------------------------------------------------

## Element::create / update: drzewo z Lua → widżety. Zwraca null albo komunikat błędu (rzucany w Lua).
func render(element_id: int, tree: Dictionary, layer_name: String, _menu: bool):
	if layer_name != "" and _layer_index(layer_name) < 0:
		return "Layer %s doesn't exist" % layer_name
	var old: Ext = elements.get(element_id)
	var parent_ext: Ext = old.parent if old != null else null
	var root := _build(tree, true)
	root.element_id = element_id
	elements[element_id] = root
	element_layer[element_id] = layer_name
	if old != null:
		_free_ext(old, true)
	if parent_ext != null:
		# korzeń używany jako dziecko innego elementu – podmiana w miejscu (Element::update)
		var idx := parent_ext.children.find(old)
		if idx >= 0:
			parent_ext.children[idx] = root
			root.parent = parent_ext
			root.template_child = false
			parent_ext.slot.control.add_child(root.control)
			layout_gen += 1
			_root_of(parent_ext).update_coord()
			return null
	if layer_name != "":
		(layers[_layer_index(layer_name)].node as Control).add_child(root.control)
		_set_interactive(root, bool(layers[_layer_index(layer_name)].interactive))
		root.update_coord()
	elif attached.has(element_id):
		_attach_root(element_id)              # Element::update strony podpiętej do LuaAdapter
	return null

## LuaAdapter::attach (scriptsettings.cpp attachPageAt): korzeń elementu bez warstwy w kontrolce okna opcji;
## rozmiar kontrolki = rozmiar elementu (setCanvasSize widoku przewijania).
func attach(element_id: int, parent: Control) -> bool:
	detach_all()
	if not elements.has(element_id) or parent == null:
		return false
	attached[element_id] = parent
	_attach_root(element_id)
	return true

func _attach_root(element_id: int) -> void:
	var e: Ext = elements.get(element_id)
	var parent: Control = attached.get(element_id)
	if e == null or parent == null or not is_instance_valid(parent):
		return
	if e.control.get_parent() != parent:
		if e.control.get_parent() != null:
			e.control.get_parent().remove_child(e.control)
		parent.add_child(e.control)
	_set_interactive(e, true)
	e.update_coord()
	parent.custom_minimum_size = Vector2(e.coord.size)

## LuaAdapter::detach: korzenie wracają bez rodzica (element dalej istnieje w Lua).
func detach_all() -> void:
	for id in attached.keys():
		var e: Ext = elements.get(id)
		var parent: Control = attached[id]
		if e != null and is_instance_valid(e.control) and e.control.get_parent() != null:
			e.control.get_parent().remove_child(e.control)
		if parent != null and is_instance_valid(parent):
			parent.custom_minimum_size = Vector2.ZERO
	attached.clear()

func _root_of(e: Ext) -> Ext:
	var r := e
	while r.parent != null:
		r = r.parent
	return r

func _set_interactive(e: Ext, on: bool) -> void:
	e.control.mouse_filter = Control.MOUSE_FILTER_STOP if on and not bool(e.prop("ignorePointerEvents", false)) \
			else Control.MOUSE_FILTER_IGNORE
	if e.label != null:
		e.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in e.children + e.template_children:
		_set_interactive(c, on)

## LuaUi::clearGameInterface / clearMenuInterface / clearSettings (przeładowanie skryptów Lua): wszystkie elementy
## usunięte, strony ustawień odłączone. Element ids w nowym środowisku Lua zaczynają się od nowa.
func clear_all() -> void:
	detach_all()
	for id in elements.keys():
		destroy(int(id))
	_pending_roots.clear()

func destroy(element_id: int) -> void:
	var e: Ext = elements.get(element_id)
	if e == null:
		return
	elements.erase(element_id)
	element_layer.erase(element_id)
	attached.erase(element_id)
	if e.parent != null:
		e.parent.children.erase(e)
		layout_gen += 1
	_free_ext(e, true)

func _free_ext(e: Ext, detach_nested_roots: bool, now := false) -> void:
	# detachElements: korzenie innych elementów użyte jako dzieci przeżywają usunięcie rodzica
	for c in e.children + e.template_children:
		if c.is_root() and c != e and detach_nested_roots:
			if c.control.get_parent() != null:
				c.control.get_parent().remove_child(c.control)
			c.parent = null
		else:
			_free_ext(c, detach_nested_roots, now)
	if e.control != null and is_instance_valid(e.control):
		if e.control.get_parent() != null:
			e.control.get_parent().remove_child(e.control)
		# kontrolki poza drzewem sceny (elementy bez warstwy, np. strony ustawień modów) nie są zwalniane przez
		# silnik przy zamykaniu – zwalniane jawnie
		if now:
			e.control.free()
		else:
			e.control.queue_free()
	# Ext to RefCounted: odwołania rodzic ↔ dzieci i do renderera tworzą cykle – zerwane, żeby obiekty zwolnić
	e.control = null
	e.label = null
	e.edit = null
	e.children = []
	e.template_children = []
	e.parent = null
	e.slot = null
	e.r = null

## Zamykanie gry / usunięcie renderera: wszystkie elementy (także te bez warstwy i jeszcze bez rodzica) zwalniane
## od razu – bez tego kontrolki poza drzewem i cykle Ext zostają w pamięci do końca procesu.
func _exit_tree() -> void:
	for id in elements.keys():
		var e: Ext = elements[id]
		if e != null and e.r != null:
			_free_ext(e, false, true)
	elements.clear()
	element_layer.clear()
	for k in _pending_roots.keys():
		var e = _pending_roots[k]
		if e is Ext and (e as Ext).r != null:
			_free_ext(e, false, true)
	_pending_roots.clear()
	_tex_cache.clear()

func _build(node: Dictionary, _is_root: bool) -> Ext:
	var e := Ext.new()
	e.r = self
	e.type = String(node.get("t", "Widget"))
	e.name = String(node.get("n", "")) if node.get("n") != null else ""
	e.id = String(node.get("id", ""))
	e.props = node.get("p", {}) if node.get("p") is Dictionary else {}
	e.tprops = node.get("tp", {}) if node.get("tp") is Dictionary else {}
	e.external = node.get("ext", {}) if node.get("ext") is Dictionary else {}
	for ev in node.get("ev", []):
		e.events[String(ev)] = true
	e.control = Control.new()
	e.control.name = e.name if e.name != "" else e.type
	# MyGUI przycina widżety do prostokąta rodzica (Widget::_updateView, mCroppedParent) – dzieci wystające poza
	# rodzica są ucinane (np. przyciski 32×32 w kolumnie 10 px okna PCP); tekst z autoSize – bez cięcia (metryka
	# czcionki Godota bywa o 1–2 px większa)
	e.control.clip_contents = true
	e.control.mouse_filter = Control.MOUSE_FILTER_STOP
	match e.type:
		"Text":
			e.label = Label.new()
			e.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			e.control.add_child(e.label)
		"TextEdit":
			e.edit = _make_edit(e)
			e.control.add_child(e.edit)
		"Image":
			var tr := TextureRect.new()
			tr.name = "Image"
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			e.control.add_child(tr)
			e.control.set_meta("image", tr)
	e.slot = e
	# szablon: właściwości, dzieci (setTemplate), potem właściwości i dzieci układu
	for c in node.get("tc", []):
		var ce := _child(c)
		if ce == null:
			continue
		ce.parent = e
		ce.template_child = true
		e.template_children.append(ce)
		e.control.add_child(ce.control)
	e.update_template()
	if e.type == "Window":
		var actions := []
		var cap := e.find_deep_in_templates("caption")
		if cap != null:
			actions.append(cap)
		for w in e.template_children:
			w.find_all("action", actions)
		for a in actions:
			_connect_window_action(e, a)
	e.update_properties()
	for c in node.get("c", []):
		var ce := _child(c)
		if ce == null:
			continue
		ce.parent = e
		ce.template_child = false
		e.children.append(ce)
		e.slot.child_host().add_child(ce.control)
	e.update_children()
	e.update_coord()                       # updateWidget: ext->updateCoord() każdego węzła (od liści)
	_connect_events(e)
	return e

func _child(c: Dictionary) -> Ext:
	if c.has("element"):
		var r: Ext = elements.get(int(c.element))
		if r == null:
			return null
		if r.control.get_parent() != null:
			r.control.get_parent().remove_child(r.control)
		if r.parent != null:
			r.parent.children.erase(r)
			layout_gen += 1
		return r
	return _build(c, false)

# --- typy szczególne --------------------------------------------------------------------------------------

func _font_size(e: Ext) -> int:
	return int(e.prop("textSize", 10))

func style_label(l: Label, e: Ext) -> void:
	l.text = String(e.prop("text", ""))
	l.add_theme_font_override("font", UIScript.font())
	l.add_theme_font_size_override("font_size", _font_size(e))
	l.add_theme_color_override("font_color", color(e.prop("textColor", null), Color(0, 0, 0, 1)))
	if bool(e.prop("textShadow", false)):
		l.add_theme_color_override("font_shadow_color", color(e.prop("textShadowColor", null), Color(0, 0, 0, 1)))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
	var multiline := bool(e.prop("multiline", false))
	# MyGUI EditBox (LuaText: setEditWordWrap) zawija wg szerokości widżetu także bez multiline; tekst bez
	# autoSize jest przycinany do prostokąta widżetu
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if bool(e.prop("wordWrap", false)) else TextServer.AUTOWRAP_OFF
	if e.type == "Text" and e.control != null:
		e.control.clip_contents = not bool(e.prop("autoSize", true))
	if not multiline:
		l.text = l.text.replace("\n", " ")
	l.horizontal_alignment = _h_align(MWLuaUiAlign.name_of(e.prop("textAlignH", 0)))
	l.vertical_alignment = _v_align(MWLuaUiAlign.name_of(e.prop("textAlignV", 0)))

func text_size(l: Label) -> Vector2i:
	var f: Font = l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	if l.text.is_empty():
		return Vector2i(0, 0)
	var s := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	return Vector2i(ceili(s.x), ceili(s.y))

func _make_edit(e: Ext) -> Control:
	var multiline := bool(e.props.get("multiline", e.tprops.get("multiline", false)))
	var ed: Control
	if multiline:
		var te := TextEdit.new()
		te.text_changed.connect(func(): _fire(e, "textChanged", te.text))
		ed = te
	else:
		var le := LineEdit.new()
		le.text_changed.connect(func(t: String): _fire(e, "textChanged", t))
		ed = le
	ed.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	ed.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	ed.add_theme_stylebox_override("read_only", StyleBoxEmpty.new())
	return ed

func style_edit(ed: Control, e: Ext) -> void:
	var t := String(e.prop("text", ""))
	ed.add_theme_font_override("font", UIScript.font())
	ed.add_theme_font_size_override("font_size", _font_size(e))
	ed.add_theme_color_override("font_color", color(e.prop("textColor", null), Color(0, 0, 0, 1)))
	ed.set("editable", not bool(e.prop("readOnly", false)))
	if ed is TextEdit:
		(ed as TextEdit).wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY if bool(e.prop("wordWrap", false)) else TextEdit.LINE_WRAPPING_NONE
	if ed is LineEdit:
		(ed as LineEdit).alignment = _h_align(MWLuaUiAlign.name_of(e.prop("textAlignH", 0)))
	if String(ed.get("text")) != t:
		ed.set_block_signals(true)
		ed.set("text", t)
		ed.set_block_signals(false)

func text_size_edit(ed: Control, width: int) -> Vector2i:
	var f: Font = ed.get_theme_font("font")
	var fs := ed.get_theme_font_size("font_size")
	var s := f.get_multiline_string_size(String(ed.get("text")), HORIZONTAL_ALIGNMENT_LEFT, width if width > 0 else -1, fs)
	return Vector2i(ceili(s.x), ceili(s.y))

func style_image(e: Ext) -> void:
	var tr: TextureRect = e.control.get_meta("image")
	var res = e.prop("resource", null)
	tr.texture = null
	if res is Dictionary and (res as Dictionary).has("__texture"):
		var tex := load_texture(String(res.path))
		if tex != null:
			var off: Array = res.get("offset") if res.get("offset") is Array else [0, 0]
			var sz: Array = res.get("size") if res.get("size") is Array else [0, 0]
			var w := int(sz[0]) if int(sz[0]) != 0 else tex.get_width()
			var h := int(sz[1]) if int(sz[1]) != 0 else tex.get_height()
			if int(off[0]) != 0 or int(off[1]) != 0 or w != tex.get_width() or h != tex.get_height():
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(int(off[0]), int(off[1]), w, h)
				tr.texture = at
			else:
				tr.texture = tex
	tr.self_modulate = color(e.prop("color", null), Color(1, 1, 1, 1))
	tr.set_meta("tileH", bool(e.prop("tileH", false)))
	tr.set_meta("tileV", bool(e.prop("tileV", false)))

## LuaTileRect: kafelkowanie w poziomie/pionie wg rozmiaru atlasu, bez kafelkowania – rozciągnięcie
func layout_image(e: Ext) -> void:
	var tr: TextureRect = e.control.get_meta("image")
	tr.position = Vector2(e.content_offset())
	tr.size = Vector2(e.pad_size(e.coord.size))
	var th := bool(tr.get_meta("tileH", false))
	var tv := bool(tr.get_meta("tileV", false))
	tr.stretch_mode = TextureRect.STRETCH_TILE if (th or tv) else TextureRect.STRETCH_SCALE
	if (th != tv) and tr.texture != null:
		# kafelki tylko w jednym kierunku: drugi wymiar rozciągnięty
		tr.stretch_mode = TextureRect.STRETCH_TILE
		tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

func load_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if path == "white":
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		t = ImageTexture.create_from_image(img)
	else:
		t = UIScript.texture(path)
		if t == null:
			# pliki z katalogów danych Lua (wbudowane tekstury OpenMW, mody) – DDS/PNG/TGA wprost
			for d in data_dirs:
				var p := d.path_join(path)
				for cand in [p, p.get_basename() + ".dds", p.get_basename() + ".png", p.get_basename() + ".tga"]:
					if FileAccess.file_exists(cand):
						var img := UIScript.load_image(cand)
						if img != null and not img.is_empty():
							if img.is_compressed():
								img.decompress()
							t = ImageTexture.create_from_image(img)
							break
				if t != null:
					break
	if t == null:
		push_warning("Lua UI: texture not found: " + path)
	_tex_cache[path] = t
	return t

static func _h_align(a: String) -> HorizontalAlignment:
	match a:
		"Center": return HORIZONTAL_ALIGNMENT_CENTER
		"End": return HORIZONTAL_ALIGNMENT_RIGHT
	return HORIZONTAL_ALIGNMENT_LEFT

static func _v_align(a: String) -> VerticalAlignment:
	match a:
		"Center": return VERTICAL_ALIGNMENT_CENTER
		"End": return VERTICAL_ALIGNMENT_BOTTOM
	return VERTICAL_ALIGNMENT_TOP

# --- zdarzenia --------------------------------------------------------------------------------------------

var _press_target: Ext = null

func _connect_events(e: Ext) -> void:
	var target: Control = e.edit if e.edit != null else e.control
	target.gui_input.connect(func(ev: InputEvent): _on_input(e, ev))
	target.mouse_entered.connect(func():
		_hovered = e
		_update_cursor()
		# MyGUI InputManager::injectMouseMove (0.52 – jedno wstrzyknięcie na ruch): nowy widżet dostaje najpierw ruch,
		# potem fokus; ruch z tej samej klatki nie powtarza się
		_propagate(e, "mouseMove", _mouse_arg(e, e.control.get_global_mouse_position(), _held_button()))
		_entered = [e, Engine.get_process_frames()]
		_propagate(e, "focusGain", null))
	target.mouse_exited.connect(func():
		if _hovered == e:
			_hovered = null
			_update_cursor()
		_propagate(e, "focusLoss", null))
	if e.edit != null:
		e.edit.focus_entered.connect(func(): _propagate(e, "focusGain", null))
		e.edit.focus_exited.connect(func(): _propagate(e, "focusLoss", null))

## Kursor widżetu pod wskaźnikiem (WidgetExtension::updateCursor: własny albo odziedziczony po rodzicu).
var _hovered: Ext = null
func _update_cursor() -> void:
	var w := _hovered
	while w != null and w.cursor.is_empty():
		w = w.parent
	MWCursorScript.set_widget(w.cursor if w != null else "")
const MWCursorScript := preload("res://scripts/mw/mw_cursor.gd")

## Elementy główne kontekstu od najniższej warstwy, w warstwie w kolejności rysowania (getElements).
func element_order(layer_name: String) -> Array:
	var out := []
	for l in layers:
		if not layer_name.is_empty() and String(l.name) != layer_name:
			continue
		for c in (l.node as Control).get_children():
			for id in elements:
				if elements[id].control == c:
					out.append(id)
	return out

func _mouse_arg(e: Ext, pos: Vector2, button: int) -> Dictionary:
	var abs := Vector2(e.control.get_global_rect().position)
	var d := {"position": [pos.x, pos.y], "offset": [pos.x - abs.x, pos.y - abs.y]}
	if button != 0:
		d["button"] = button
	return d

var _entered := []                     # [widżet, klatka] wejścia wskaźnika
static func _held_button() -> int:
	return 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else (3 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0)

func _on_input(e: Ext, ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		var gp := mb.global_position
		if mb.button_index >= MOUSE_BUTTON_WHEEL_UP and mb.button_index <= MOUSE_BUTTON_WHEEL_RIGHT:
			if mb.pressed:                        # dispatchMouseWheel (0.52)
				var f := mb.factor if mb.factor != 0.0 else 1.0
				var dl: Array = {MOUSE_BUTTON_WHEEL_UP: [0.0, f], MOUSE_BUTTON_WHEEL_DOWN: [0.0, -f], MOUSE_BUTTON_WHEEL_LEFT: [-f, 0.0],
					MOUSE_BUTTON_WHEEL_RIGHT: [f, 0.0]}[mb.button_index]
				_propagate(e, "mouseWheel", {"position": [gp.x, gp.y], "delta": dl})
			return
		var b := MWSdlKeys.sdl_mouse_button(mb.button_index)
		if b == 0:
			return
		if mb.pressed:
			_press_target = e
			_propagate(e, "mousePress", _mouse_arg(e, gp, b))
			if mb.double_click and b == 1:
				_propagate(e, "mouseDoubleClick", null)
		else:
			_propagate(e, "mouseRelease", _mouse_arg(e, gp, b))
			if b == 1 and _press_target == e and e.control.get_global_rect().has_point(gp):
				_propagate(e, "mouseClick", null)
			_press_target = null
		e.control.accept_event()
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _entered.size() == 2 and _entered[0] == e and int(_entered[1]) == Engine.get_process_frames():
			_entered = []
			return
		var b := 1 if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 else (3 if (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 else 0)
		_propagate(e, "mouseMove", _mouse_arg(e, mm.global_position, b))
	elif ev is InputEventKey:
		var k := ev as InputEventKey
		var key := MWSdlKeys.key_event(k)
		if k.pressed:
			_propagate(e, "keyPress", {"__key": key})
			if k.unicode >= 32:
				_propagate(e, "textInput", String.chr(k.unicode))
		else:
			_propagate(e, "keyRelease", {"__key": key})

## WidgetExtension::propagateEvent: callback widżetu; dalej do rodzica, gdy propagateEvents i callback zwrócił true
## (bez callbacku – zawsze dalej).
func _propagate(e: Ext, name: String, arg) -> void:
	var w := e
	while w != null:
		var should := true
		if w.events.has(name) and host != null and host.runtime != null:
			should = bool(host.runtime.ui_event(w.id, name, arg))
		if w.parent != null and w.propagate and should:
			w = w.parent
		else:
			break
	if host != null:
		host._flush_log()

func _fire(e: Ext, name: String, arg) -> void:
	if e.events.has(name) and host != null and host.runtime != null:
		host.runtime.ui_event(e.id, name, arg)
		host._flush_log()

## LuaWindow: przeciąganie i zmiana rozmiaru przez widżety szablonu „caption”/„action” (external move, resize)
func _connect_window_action(win: Ext, a: Ext) -> void:
	a.control.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
				and (ev as InputEventMouseButton).pressed:
			win.prev_mouse = Vector2i((ev as InputEventMouseButton).global_position)
			var mv = a.ext_value("move", null)
			var rs = a.ext_value("resize", null)
			var m := Vector2i(vec(mv, Vector2(1, 1))) if mv != null else Vector2i(1, 1)
			var r := Vector2i(vec(rs, Vector2.ZERO))
			win.change_scale = Rect2i(m, r)
		elif ev is InputEventMouseMotion and ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var p := Vector2i((ev as InputEventMouseMotion).global_position)
			var d := p - win.prev_mouse
			var ch := win.change_scale
			win.move_resize = Rect2i(win.move_resize.position + Vector2i(ch.position.x * d.x, ch.position.y * d.y),
				win.move_resize.size + Vector2i(ch.size.x * d.x, ch.size.y * d.y))
			win.force_pos = true
			win.force_size = true
			win.forced = win.move_resize
			layout_gen += 1
			win.update_coord()
			win.prev_mouse = p
			_fire(win, "windowDrag", {"position": [win.coord.position.x, win.coord.position.y],
				"size": [win.coord.size.x, win.coord.size.y]}))

## Testy / diagnostyka: widżet po nazwie (pierwszy w głąb) w elemencie.
func find_named(element_id: int, wname: String) -> Ext:
	var e: Ext = elements.get(element_id)
	return _find_named(e, wname) if e != null else null

func _find_named(e: Ext, wname: String) -> Ext:
	if e.name == wname:
		return e
	for c in e.template_children + e.children:
		var r := _find_named(c, wname)
		if r != null:
			return r
	return null

## Diagnostyka: drzewo nazw widżetów elementu („typ:nazwa” w głąb).
func dump(element_id: int) -> String:
	var e: Ext = elements.get(element_id)
	return _dump(e, 0) if e != null else ""

func _dump(e: Ext, depth: int) -> String:
	var out := "  ".repeat(depth) + "%s:%s%s %s\n" % [e.type, e.name, " [root %d]" % e.element_id if e.is_root() else "", e.coord]
	for c in e.template_children:
		out += "  ".repeat(depth + 1) + "(t)" + _dump(c, depth + 1).strip_edges(true, false) + "\n"
	for c in e.children:
		out += _dump(c, depth + 1)
	return out

func element_ids() -> Array:
	return elements.keys()

## Testy: kliknięcie widżetu (mousePress, mouseRelease, mouseClick z propagacją)
func click(e: Ext) -> void:
	var c := e.control.get_global_rect().get_center()
	_propagate(e, "mousePress", _mouse_arg(e, c, 1))
	_propagate(e, "mouseRelease", _mouse_arg(e, c, 1))
	_propagate(e, "mouseClick", null)
