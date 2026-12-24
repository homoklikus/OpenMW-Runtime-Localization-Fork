extends RefCounted
## Przełączniki modeli NIF (NiSwitchNode) – OpenMW 0.51 apps/openmw/mwrender/animation.cpp:
##  - „NightDaySwitch” ([Game] day night switches): DayNightCallback – dziecko 0 domyślnie, 1 na zewnątrz nocą,
##    2 we wnętrzu w dzień przy pogodzie z Glare_View ≥ 0,5 (WeatherManager::update, mNightDayMode); gdy model nie
##    ma tylu dzieci – 0. Przełącznik zmienia się dopiero przy zmianie stanu, więc do tego czasu obowiązuje
##    początkowy indeks z pliku;
##  - „HerbalismSwitch” ([Game] graphic herbalism): roślina (pojemnik organiczny) po zebraniu pokazuje dziecko 1
##    (ObjectAnimation::harvest / canBeHarvested; Container::activate → ActionHarvest).
## Dotyczy obiektów (ObjectAnimation) – nie aktorów. Zwykła gra nie ma takich modeli; używają ich mody.

const NIGHT_DAY := "NightDaySwitch"
const HERBALISM := "HerbalismSwitch"
const GROUP := "mw_night_day_switch"

static var day_night_enabled := true       # [Game] day night switches
static var herbalism_enabled := true       # [Game] graphic herbalism
static var mode := 0                       # WeatherManager::mNightDayMode
static var _kinds := {}                    # PackedScene → [ma NightDaySwitch, ma HerbalismSwitch]

static func _extras(n: Object) -> Dictionary:
	var e = n.get_meta("extras") if n.has_meta("extras") else null
	return e if e is Dictionary else {}

static func _collect(n: Node, label: String, out: Array) -> void:
	var ex := _extras(n)
	if ex.get("mw_type", "") == "NiSwitchNode" and String(ex.get("mw_name", "")) == label:
		out.append(n)
	for c in n.get_children():
		_collect(c, label, out)

static func find(root: Node, label: String) -> Array:
	var out := []
	_collect(root, label, out)
	return out

## Dzieci węzła przełącznika (bez węzłów dodanych przez loader, np. ciał kolizji).
static func _children(sw: Node) -> Array:
	return sw.get_children().filter(func(c): return c is Node3D and _extras(c).has("mw_type"))

## osg::Switch::setSingleChildOn – dziecko ukryte flagą w pliku zostaje ukryte.
static func set_single(sw: Node, idx: int) -> void:
	var ch := _children(sw)
	for i in ch.size():
		(ch[i] as Node3D).visible = i == idx and not bool(_extras(ch[i]).get("mw_flag_hidden", false))

## Czy scena modelu ma przełączniki (sprawdzane raz na model, po nazwach węzłów).
static func kinds(ps: PackedScene) -> Array:
	if ps == null:
		return [false, false]
	var k = _kinds.get(ps)
	if k == null:
		k = [false, false]
		var st := ps.get_state()
		for i in st.get_node_count():
			var nm := String(st.get_node_name(i))
			k[0] = k[0] or nm.begins_with(NIGHT_DAY)
			k[1] = k[1] or nm.begins_with(HERBALISM)
		_kinds[ps] = k
	return k

static func clear() -> void:
	_kinds.clear()

## Po zbudowaniu obiektu: harvested – pojemnik z ustaloną zawartością bez widocznych przedmiotów.
static func setup(ref: Node3D, model: Node, k: Array, organic: bool, harvested: bool) -> void:
	if k[0] and day_night_enabled:
		for sw in find(model, NIGHT_DAY):
			sw.set_meta("mw_nd_state", 0)
			sw.add_to_group(GROUP)
			_apply(sw)
	if k[1] and herbalism_enabled and organic:
		ref.set_meta("mw_harvestable", true)
		if harvested:
			harvest(ref)

static func _apply(sw: Node) -> void:
	var want := mode if _children(sw).size() > mode else 0
	if want != int(sw.get_meta("mw_nd_state", 0)):
		sw.set_meta("mw_nd_state", want)
		set_single(sw, want)

static func harvest(ref: Node) -> void:
	var m := ref.get_node_or_null("Model")
	if m != null:
		for sw in find(m, HERBALISM):
			set_single(sw, 1)

static func can_harvest(ref: Node) -> bool:
	return herbalism_enabled and ref != null and bool(ref.get_meta("mw_harvestable", false))

## WeatherManager::update: tryb noc na zewnątrz / dzień we wnętrzu.
static func night_day_mode(weather, hour: float, exterior: bool) -> int:
	var t: Dictionary = weather.times()
	var is_day: bool = hour >= float(t.sunrise) and hour <= float(t.night_start)
	if exterior and not is_day:
		return 1
	if not exterior and is_day and float(weather.wset(weather.current).glare_view) >= 0.5:
		return 2
	return 0

static func update(tree: SceneTree, new_mode: int) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	for sw in tree.get_nodes_in_group(GROUP):
		_apply(sw)
