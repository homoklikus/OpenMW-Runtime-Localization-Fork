extends RefCounted
## Etap 11B: gospodarz Lua (odpowiednik części MWLua::LuaManager zależnej od świata) – łączy MWLuaRuntime
## (GDExtension mw_lua: components/lua OpenMW, kontenery skryptów, kolejki) i warstwę API portu (godot/mwlua/mwport)
## ze stanem gry portu (MWGameState, MWInventory, MWCombat, MWDialogue, wczytane komórki).
##
## Obiekty widziane z Lua (sid):
##   <plik>#<refnum>, dyn#N – referencje w komórkach (jak w GameState),
##   player                 – gracz,
##   inv|<właściciel>|<id>  – stos przedmiotu w inwentarzu (OpenMW: osobny obiekt w ContainerStore; w porcie stos
##                            jest wpisem inwentarza, tożsamość = właściciel + id stosu),
##   lua#N                  – obiekt utworzony world.createObject (jeszcze nie umieszczony – OpenMW „draft cell”).
## Kolejność w klatce jak OMW::Engine::frame: synchronized_update() na początku klatki (opóźnione akcje Lua),
## potem świat i MWScript, na końcu update() (zdarzenia, timery, handlery silnika, onUpdate).

const TYPE_OF := {"NPC_": "NPC", "CREA": "Creature", "ARMO": "Armor", "BOOK": "Book", "CLOT": "Clothing",
	"INGR": "Ingredient", "LIGH": "Light", "MISC": "Miscellaneous", "ALCH": "Potion", "WEAP": "Weapon",
	"APPA": "Apparatus", "LOCK": "Lockpick", "PROB": "Probe", "REPA": "Repair", "CONT": "Container", "DOOR": "Door",
	"ACTI": "Activator", "STAT": "Static", "LEVC": "LevelledCreature",
	"BODY": "BodyPart"}      # część ciała jako referencja: obiekt bez typu Lua (o.type == nil)
const KIND_TYPE := {"weapon": "Weapon", "armor": "Armor", "clothing": "Clothing", "book": "Book",
	"misc": "Miscellaneous", "apparatus": "Apparatus", "lockpick": "Lockpick", "probe": "Probe", "repair": "Repair",
	"light": "Light", "potion": "Potion", "ingredient": "Ingredient"}
const TYPE_RECORD_FILE := {"NPC": "npc", "Creature": "creature", "Armor": "armor", "Book": "book",
	"Clothing": "clothing", "Ingredient": "ingredient", "Light": "light", "Miscellaneous": "misc", "Potion": "potion",
	"Weapon": "weapon", "Apparatus": "apparatus", "Lockpick": "lockpick", "Probe": "probe", "Repair": "repair",
	"Container": "container", "Door": "door", "Activator": "activator", "Static": "static"}
const MWInventory := preload("res://scripts/mw/mw_inventory.gd")
const SLOTS := 19                  # MWWorld::InventoryStore::Slots

var main
var runtime = null                 # MWLuaRuntime
var enabled := false
var sim_time := 0.0                # DateTimeManager::mSimulationTime (zapis gry)
var sim_time_scale := 1.0
var paused_tags := {}
var _nodes := {}                   # sid → węzeł referencji (wczytane komórki)
var _node_cell := {}               # sid → klucz komórki
var _active := {}                  # sid → typ Lua: obiekty zgłoszone jako dodane do sceny
var _active_version := 0           # zmiana składu sceny → odświeżenie żywych list Lua (api.lua refreshLists)
var _dirty := true
var _next_lua := 1
var loose := {}                    # lua#N → {"base", "count", "deleted"}
var pending_counts := {}           # sid → liczba ustawiona przez Lua przed opóźnioną akcją (CellRef::setCount)
var log_lines: PackedStringArray = []
var _player_set := false
# etap 11B
var ext = null                     # MWLuaHostExt – ui, input, ambient, stats, menu
var ui_renderer = null             # MWLuaUI (CanvasLayer z widżetami openmw.ui)
var actions_sent := 0              # zdarzenia akcji (LuaManager::inputEvent Action) – testy
var builtin_enabled := false     # builtin.omwscripts w liście treści (core.contentFiles, getFormId)
var omwscript_files := PackedStringArray()
var builtin_scripts := {}          # włączone wbudowane skrypty OpenMW (godot/mwlua/builtin_scripts.json)
var last_input_msec := 0

func _init(game_main) -> void:
	main = game_main

static func available() -> bool:
	return ClassDB.class_exists("MWLuaRuntime")

## data_dirs: katalogi VFS w kolejności OpenMW (data=), omwscripts: ścieżki plików .omwscripts (content=).
## Wbudowane skrypty OpenMW (godot/lua/omw) dochodzą jako pierwszy katalog danych, gdy builtin = true.
var reload_requested := false       # LuaManager::mReloadAllScriptsRequested (debug.reloadLua, konsola „reloadlua”)
var _setup_args := []

func setup(data_dirs: PackedStringArray, omwscripts: PackedStringArray, settings := {}, builtin := false) -> bool:
	if not available():
		return false
	_setup_args = [data_dirs, omwscripts, settings, builtin]
	if runtime == null:
		runtime = ClassDB.instantiate("MWLuaRuntime")     # przeładowanie: ten sam obiekt, setup_game od nowa
	var root := ProjectSettings.globalize_path("res://")
	var dirs := PackedStringArray()
	var texts := PackedStringArray()
	# katalog „data” OpenMW (files/data + files/data-mw) zawsze najniżej w VFS – openmw_aux, l10n, tekstury;
	# wbudowane skrypty – tylko te z działającymi zależnościami (builtin_scripts.json)
	dirs.append(root.path_join("lua/omw"))
	builtin_scripts = {}
	builtin_enabled = builtin
	omwscript_files = omwscripts.duplicate()
	if builtin:
		texts.append(filter_builtin(FileAccess.get_file_as_string(root.path_join("lua/omw/builtin.omwscripts"))))
	dirs.append_array(data_dirs)
	for p in omwscripts:
		texts.append(FileAccess.get_file_as_string(p))
	var st := {"instruction limit per call": 100000000, "memory limit": 2147483648, "small alloc max size": 1024,
		"gc steps per frame": 100, "lua profiler": true,
		# LuaManager::loadPermanentStorage(userConfigPath): global_storage.bin, player_storage.bin
		"storage dir": main.saves_dir().get_base_dir() if main.has_method("saves_dir") else "",
		"preferred locales": String(main.settings.get("preferred_locales", "en")) if main.get("settings") is Dictionary else "en"}
	st.merge(settings, true)
	if ext == null:
		ext = preload("res://scripts/mw/mw_lua_host_ext.gd").new(self)
		ext.lua_ui_modes = builtin_scripts.has("scripts/omw/ui.lua")
		ui_renderer = preload("res://scripts/mw/mw_lua_ui.gd").new()
		ui_renderer.name = "LuaUI"
		ui_renderer.host = self
		ui_renderer.data_dirs = dirs
		ext.ui = ui_renderer
		if main is Node:
			(main as Node).add_child(ui_renderer)
			(main as Node).get_viewport().size_changed.connect(func():
				# LuaManager::viewportResized: gracz, potem MENU
				if enabled and is_instance_valid(ui_renderer):
					var vs: Vector2i = ui_renderer.layer_size()
					runtime.viewport_resized(vs.x, vs.y))
	if main.has_method("arg"):
		_sample_at = float(main.arg("lua-sample", "0"))
	var target: Object = self
	if main.has_method("arg") and main.arg("lua-prof", "0") != "0":
		op_prof = OpProf.new()
		op_prof.host = weakref(self)
		target = op_prof
	enabled = runtime.setup_game(root.path_join("lua/lua_libs"), root.path_join("mwlua"), dirs, texts, target, st)
	_flush_log()
	return enabled

## LuaManager::reloadAllScriptsImpl: dane skryptów (globalnych, lokalnych, gracza) zapisane, konfiguracja
## (.omwscripts) i skrypty wczytane od nowa (nowe środowisko Lua – pamięć podręczna skryptów porzucona), interfejs
## Lua i akcje wejścia wyczyszczone, dane wczytane z powrotem (onLoad). Pamięć trwała zapisana wcześniej na dysk.
func reload_all_scripts() -> void:
	if not enabled or _setup_args.is_empty():
		return
	reload_requested = false
	log_lines.append("[I] Reload Lua")
	var data = runtime.save() if _player_set else null
	runtime.save_permanent_storage()
	if ui_renderer != null and ui_renderer.has_method("clear_all"):
		ui_renderer.clear_all()                       # LuaUi::clearGameInterface / clearMenuInterface / clearSettings
	var had_player := _player_set
	var rs: Dictionary = (_setup_args[2] as Dictionary).duplicate()
	rs["reload"] = had_player
	var keep := _setup_args.duplicate()
	setup(_setup_args[0], _setup_args[1], rs, _setup_args[3])
	_setup_args = keep
	_active.clear()
	_active_version += 1
	_scene_version = -1
	_dirty = true
	_scene_version = -1
	_player_set = false
	if had_player and data != null:
		runtime.load(data)
		_ensure_player()
		runtime.game_loaded()
	_flush_log()

## GameObject.id w Lua (ESM::RefNum::toString) dla identyfikatora obiektu portu – jak api.luaObjectId.
func lua_object_id(sid: String) -> String:
	var h := sid.rfind("#")
	if h <= 0 or not sid.substr(h + 1).is_valid_int():
		return sid
	var lst: Array = lua_call("content.list", [])
	var file := sid.substr(0, h).to_lower()
	for i in lst.size():
		if String(lst[i]).to_lower() == file:
			return "0x%x" % (i * 16777216 + int(sid.substr(h + 1)))
	return sid

## builtin.omwscripts → tylko wiersze włączonych skryptów (godot/mwlua/builtin_scripts.json „enabled”).
func filter_builtin(text: String) -> String:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://mwlua/builtin_scripts.json"))
	var allowed: Dictionary = cfg.get("enabled", {}) if cfg is Dictionary else {}
	var out := PackedStringArray()
	for line in text.split("\n"):
		var l := line.strip_edges()
		if l.is_empty() or l.begins_with("#") or not l.contains(":"):
			continue
		var path := l.substr(l.find(":") + 1).strip_edges()
		if allowed.has(path):
			out.append(l)
			builtin_scripts[path] = true
	return "\n".join(out) + "\n"

## Podział odpowiedzialności GDScript ↔ wbudowane skrypty Lua (godot/mwlua/mechanics.json): mechanika
## „replace”/„hook” należy do Lua, gdy środowisko działa i wszystkie jej skrypty są włączone; inaczej – GDScript.
static var _mechanics: Dictionary = {}

static func mechanics() -> Dictionary:
	if _mechanics.is_empty():
		var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://mwlua/mechanics.json"))
		_mechanics = cfg.get("mechanics", {}) if cfg is Dictionary else {}
	return _mechanics

func lua_owns(mechanic: String) -> bool:
	var m: Dictionary = mechanics().get(mechanic, {})
	assert(not m.is_empty(), "nieznana mechanika: " + mechanic)
	if not enabled or m.is_empty() or String(m.get("mode", "")) == "gdscript":
		return false
	var scripts: Array = m.get("lua_scripts", [])
	if scripts.is_empty():
		return false
	for sc in scripts:
		if not builtin_scripts.has(String(sc)):
			return false
	return true

## właściciel każdej mechaniki w bieżącej konfiguracji: id → "lua" | "gdscript"
func mechanic_owners() -> Dictionary:
	var out := {}
	for id in mechanics():
		out[id] = "lua" if lua_owns(String(id)) else "gdscript"
	return out

func uses_lua_skills() -> bool:
	return lua_owns("skill_progression")

func uses_lua_ui_modes() -> bool:
	return lua_owns("ui_modes") and ext != null and ext.lua_ui_modes

# --- zdarzenia silnika etapu 11B (LuaManager) --------------------------------------------------------------

## LuaManager::inputEvent: klawisze, przyciski myszy i kontrolera, kółko – do MENU zawsze, do gracza poza oknami
## modalnymi i konsolą.
func on_input(e: InputEvent) -> void:
	if not enabled:
		return
	var to_player: bool = not (main.get("msgbox") != null and main.msgbox != null and is_instance_valid(main.msgbox) \
		and main.msgbox.visible) and not (main.get("console") != null and main.console != null and main.console.is_open())
	# ActionManager::executeAction → LuaManager::inputEvent(Action) – po zdarzeniu urządzenia (InputManager)
	for a in ext.actions_pressed(e):
		actions_sent += 1
		runtime.input_event(4, a, to_player)
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.echo:
			return
		last_input_msec = Time.get_ticks_msec()
		runtime.input_event(0 if k.pressed else 1, MWSdlKeys.key_event(k), to_player)
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		last_input_msec = Time.get_ticks_msec()
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			if mb.pressed:
				var w := {"x": 0, "y": 0}
				match mb.button_index:
					MOUSE_BUTTON_WHEEL_UP: w.y = 1
					MOUSE_BUTTON_WHEEL_DOWN: w.y = -1
					MOUSE_BUTTON_WHEEL_LEFT: w.x = -1
					MOUSE_BUTTON_WHEEL_RIGHT: w.x = 1
				runtime.input_event(10, w, to_player)
			return
		var b := MWSdlKeys.sdl_mouse_button(mb.button_index)
		if b != 0:
			runtime.input_event(8 if mb.pressed else 9, b, to_player)
	elif e is InputEventJoypadButton:
		var jb := e as InputEventJoypadButton
		last_input_msec = Time.get_ticks_msec()
		runtime.input_event(2 if jb.pressed else 3, int(jb.button_index), to_player)
	elif e is InputEventMouseMotion:
		ext.mouse_move += (e as InputEventMouseMotion).relative

## SDL_CONTROLLERTOUCHPAD{DOWN,MOTION,UP} → LuaManager::inputEvent(TouchPressed/Moved/Released): Godot daje stan
## palców touchpadów kontrolerów (Input.get_joy_touchpad_*) – zdarzenia z różnicy względem poprzedniej klatki.
## TouchEvent jak SDLUtil::TouchEvent: device = indeks touchpada, finger, x/y (0–1), pressure.
var _touch_prev := {}

func _to_player() -> bool:
	return not (main.get("msgbox") != null and main.msgbox != null and is_instance_valid(main.msgbox) \
		and main.msgbox.visible) and not (main.get("console") != null and main.console != null and main.console.is_open())

func poll_touchpads() -> void:
	if not enabled:
		return
	var now := {}
	for dev in Input.get_connected_joypads():
		for tp in Input.get_joy_num_touchpads(dev):
			for f in Input.get_joy_touchpad_fingers(dev, tp):
				var pos := Input.get_joy_touchpad_finger_position(dev, f, tp)
				now["%d|%d|%d" % [dev, tp, f]] = {"device": tp, "finger": f, "x": pos.x, "y": pos.y,
					"pressure": Input.get_joy_touchpad_finger_pressure(dev, f, tp)}
	if now.is_empty() and _touch_prev.is_empty():
		return
	var tpl := _to_player()
	for k in now:
		if not _touch_prev.has(k):
			runtime.input_event(5, now[k], tpl)
		elif now[k] != _touch_prev[k]:
			runtime.input_event(7, now[k], tpl)
	for k in _touch_prev:
		if not now.has(k):
			var up: Dictionary = (_touch_prev[k] as Dictionary).duplicate()
			up["pressure"] = 0.0
			runtime.input_event(6, up, tpl)
	_touch_prev = now

## MWGui → LuaManager::uiModeChanged (po każdej zmianie stosu trybów GUI)
func on_ui_mode_changed(arg_sid := "") -> void:
	if enabled:
		runtime.set_main_menu(ext.mode_stack().has("MainMenu"))
		runtime.ui_mode_changed(arg_sid)
		_flush_log()

## LoadingScreen::loadingOn/loadingOff: pushGuiMode(GM_Loading), potem removeGuiMode(GM_Loading) i
## removeGuiMode(GM_LoadingWallpaper). Port odsłania świat jeszcze przez kilka klatek po wczytaniu, a w OpenMW skrypty
## nigdy nie działają w trakcie ładowania – dlatego cały ciąg idzie od razu.
func loading_screen_modes() -> void:
	if not enabled or ext == null:
		return
	if _in_sync:
		# przejście z akcji Lua (teleport, activateBy): zmiany trybu składają się na jedno wywołanie po akcjach, a ekran
		# ładowania widać dopiero przy czekaniu na siatkę nawigacji (Scene::update → Navigator::wait → ScopedLoad)
		_loading_modes_due = true
		on_ui_mode_changed()
		return
	ext.loading_mode = true
	on_ui_mode_changed()
	ext.loading_mode = false
	on_ui_mode_changed()
	on_ui_mode_changed()

## Class::skillUsageSucceeded → LuaManager::skillUse (I.SkillProgression.skillUsed w skrypcie gracza)
func skill_used(actor: String, skill_id: String, use_type: int, scale: float) -> void:
	runtime.skill_used(actor, skill_id, use_type, scale)

## książka, trener, więzienie → LuaManager::skillLevelUp
func skill_level_up(actor: String, skill_id: String, source: String) -> void:
	runtime.skill_level_up(actor, skill_id, source)

func jail_time_served(actor: String, days: int) -> void:
	runtime.jail_time_served(actor, days)

## LuaManager::onDialogueResponse: zdarzenie „DialogueResponse” gracza (powitanie, temat, perswazja, odmowa usługi, głos)
func dialogue_response(sid: String, dial: Dictionary, info: Dictionary) -> void:
	if enabled:
		runtime.dialogue_response(_alias(sid), String(dial.get("type", "")), String(dial.get("id", "")), String(info.get("id", "")))

## LuaManager::actorDied: zdarzenie lokalne „Died”
func actor_died(sid: String) -> void:
	if enabled:
		runtime.actor_died(_alias(sid))

## LuaManager::savePermanentStorage (OMW::Engine przy wyjściu)
func save_permanent_storage() -> void:
	if _sampling:                       # --lua-sample=N: próbkowanie kodu Lua od N-tej sekundy – najczęstsze miejsca
		_sampling = false
		var smp: Dictionary = runtime.profile_stop()
		var ks := smp.keys()
		ks.sort_custom(func(a, b): return int(smp[a]) > int(smp[b]))
		var total := 0
		for k in ks:
			total += int(smp[k])
		for k in ks.slice(0, 70):
			print("LUA_SAMPLE %5.1f %%  %s" % [100.0 * int(smp[k]) / maxi(1, total), k])
	if op_prof != null:
		op_prof.report()
	if enabled:
		runtime.save_permanent_storage()
		_flush_log()

func _flush_log() -> void:
	if runtime == null:
		return
	for l in runtime.take_log():
		log_lines.append(l)

func take_log() -> PackedStringArray:
	_flush_log()
	var out := log_lines
	log_lines = PackedStringArray()
	return out

# --- cykl gry ---------------------------------------------------------------------------------------------

## LuaManager::objectDropped / objectPlaced: referencja powstaje w scenie dopiero po odświeżeniu komórki.
func object_dropped(sid: String, actor: String, pos: Vector3, yaw: float, placed: bool) -> void:
	if enabled:
		_dirty = true
		runtime.object_dropped(_alias(sid), _alias(actor), pos, yaw, placed)

func start_new_game() -> void:
	if not enabled:
		return
	_cleanup()
	_reset_world_tracking()
	runtime.new_game()
	_ensure_player()

## StateManager::cleanup przed nową grą / wczytaniem: gra trwała → LuaManager::noGame (clear + onStateChanged
## w MENU ze stanem NoGame – np. settings/menu.lua usuwa grupy ustawień gracza), inaczej samo clear.
func _cleanup() -> void:
	if _player_set and ext != null:
		ext.state_nogame = true
		runtime.no_game()
		ext.state_nogame = false
	else:
		runtime.clear()

func _reset_world_tracking() -> void:
	# DateTimeManager::clear (nowa gra, wczytanie): bez znaczników pauzy, skala symulacji 1
	paused_tags.clear()
	sim_time_scale = 1.0
	Engine.time_scale = 1.0
	_active.clear()
	_active_version += 1
	_dirty = true
	_scene_version = -1
	_player_set = false
	pending_counts.clear()

func _ensure_player() -> void:
	if _player_set or main.player == null:
		return
	runtime.set_player("player", "player")
	_player_set = true

## Wczytane komórki → obiekty aktywne (objectAddedToScene / objectRemovedFromScene).
func sync_scene() -> void:
	if not enabled:
		return
	_ensure_player()
	_rebuild_nodes()
	# bez zmiany sceny (komórki, obiekty dynamiczne, Enable/Disable – przebudowa węzłów ustawia _dirty) nic się nie
	# zmienia; przeglądanie wszystkich referencji co klatkę kosztowało ok. 3 ms przy trzech komórkach Seyda Neen
	if _nodes_version == _scene_version:
		return
	_scene_version = _nodes_version
	var now := {}
	for sid in _nodes:
		var n: Node = _nodes[sid]
		if n.get_meta("mw_disabled", false) or n.get_meta("mw_marker", false):
			continue
		if _type_of_base(String(n.get_meta("mw_base", ""))) != "":
			now[sid] = true
	for sid in _active.keys():
		if not now.has(sid):
			_active.erase(sid)
			_active_version += 1
			runtime.object_removed(_alias(sid))
	for sid in now:
		if not _active.has(sid):
			_active[sid] = _type_of(sid)
			_active_version += 1
			var base := String(_nodes[sid].get_meta("mw_base", "")).to_lower()
			runtime.object_added(_alias(sid), _type_of_base(base), base)

var _nodes_version := 0
var _scene_version := -1

## --lua-prof=1: czas i liczba wywołań warstwy API (native.host) wg operacji – pośrednik podstawiany zamiast
## gospodarza, więc bez argumentu nic nie kosztuje. Raport przy zamykaniu gry.
class OpProf:
	extends RefCounted
	var host: WeakRef
	var us := {}
	var calls := {}
	var peak := {}                # najwięcej wywołań w jednej klatce
	var _fr := {}
	func lua_call(op: String, args: Array) -> Variant:
		var t := Time.get_ticks_usec()
		var r = host.get_ref().lua_call(op, args)
		us[op] = int(us.get(op, 0)) + Time.get_ticks_usec() - t
		calls[op] = int(calls.get(op, 0)) + 1
		var f := Engine.get_process_frames()
		var c: Array = _fr.get(op, [f, 0])
		_fr[op] = [f, int(c[1]) + 1 if int(c[0]) == f else 1]
		peak[op] = maxi(int(peak.get(op, 0)), int(_fr[op][1]))
		return r
	func report() -> void:
		var ops := us.keys()
		ops.sort_custom(func(a, b): return us[a] > us[b])
		for op in ops.slice(0, 30):
			print("LUA_PROF %9.1f ms %8d wywołań %7.2f µs  maks/klatkę %6d  %s" % [us[op] / 1000.0, calls[op], float(us[op]) / calls[op], peak[op], op])

var op_prof: OpProf = null
var _sampling := false
var _sample_at := 0.0

func mark_dirty() -> void:
	_dirty = true

## Zmiana jednej referencji: gdy main podał nowy węzeł (albo że żaden się nie zmienił), lista jest poprawiana w miejscu.
func ref_changed(sid: String, replaced: Array) -> void:
	if main.has_method("perf_add"):
		main.perf_add("lua.ref_changed(%d)" % replaced.size(), 0.001)
	if _dirty or replaced.size() != 3 or String(replaced[0]) != sid:
		_dirty = true
		return
	if replaced[1] == null:
		if _nodes.has(sid):
			_dirty = true
		return
	_nodes[sid] = replaced[1]
	_node_cell[sid] = replaced[2]
	_nodes_version += 1

func _rebuild_nodes() -> void:
	if not _dirty:
		return
	var _t0 := Time.get_ticks_usec()
	_nodes.clear()
	_node_cell.clear()
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			var sid := String(n.get_meta("mw_sid", ""))
			if sid.is_empty():
				continue
			_nodes[sid] = n
			_node_cell[sid] = key
	_dirty = false
	_nodes_version += 1
	if main.has_method("perf_add"):
		main.perf_add("lua.rebuild_nodes", (Time.get_ticks_usec() - _t0) / 1000.0)

var _in_sync := false                # trwają akcje opóźnione Lua (applyDelayedActions)
var _loading_modes_due := false

func frame_begin() -> void:
	if enabled:
		if _loading_modes_due:
			_loading_modes_due = false
			loading_screen_modes()
		_in_sync = true
		runtime.synchronized_update()
		_in_sync = false
		_flush_log()

func frame_end(dt: float, paused: bool) -> void:
	if not enabled:
		return
	if ext != null:
		ext.mouse_move = Vector2.ZERO
	poll_touchpads()
	var _t0 := Time.get_ticks_usec()
	var _pf: bool = main.has_method("perf_enabled") and main.perf_enabled()
	sync_scene()
	if _pf:
		main.perf_add("lua.sync_scene", (Time.get_ticks_usec() - _t0) / 1000.0)
	if main.get("navmesh") != null and main.navmesh != null and main.interior != "":
		main.navmesh.agents_tick(_player_cell_key())
	# dt z _process jest już przeskalowane przez Engine.time_scale (skala czasu symulacji)
	if not paused:
		sim_time += dt
	_t0 = Time.get_ticks_usec()
	if _sample_at > 0.0 and sim_time >= _sample_at:
		_sample_at = 0.0
		_sampling = true
		runtime.profile_start(1)
	runtime.update_frame(dt, paused, sim_time, game_time())
	if _pf:
		main.perf_add("lua.update", (Time.get_ticks_usec() - _t0) / 1000.0)
		var tp: Dictionary = runtime.take_perf() if runtime.has_method("take_perf") else {}
		for k in tp:
			main.perf_add("lua.update." + String(k), float(tp[k]))
	_flush_log()
	if reload_requested:
		reload_all_scripts()                          # po akcjach opóźnionych bieżącej klatki

func game_time() -> float:
	if main.scripts == null:
		return 0.0
	return (float(main.scripts.get_global("dayspassed")) * 24.0 + float(main.scripts.get_global("gamehour"))) * 3600.0

func on_activated(sid: String, actor: String) -> void:
	if enabled and not sid.is_empty():
		runtime.object_activated(_alias(sid), _alias(actor))

func save_state() -> Dictionary:
	if not enabled:
		return {}
	var d: Dictionary = runtime.save()
	_flush_log()
	return {"scripts": _bytes_to_b64(d), "sim_time": sim_time, "loose": loose.duplicate(true), "next_lua": _next_lua}

func load_state(d: Dictionary) -> void:
	if not enabled:
		return
	_cleanup()
	_reset_world_tracking()
	sim_time = float(d.get("sim_time", 0.0))
	loose = (d.get("loose", {}) as Dictionary).duplicate(true)
	_next_lua = int(d.get("next_lua", 1))
	_rebuild_inv_alias()
	placed_alias.clear()
	for lid in loose:                                      # obiekty z createObject stojące w świecie zachowują tożsamość
		var pl = (loose[lid] as Dictionary).get("placed")
		if pl is String and main.state.dynamic.has(pl):
			placed_alias[pl] = lid
	# LuaManager::readRecord przed World::setupPlayer: kontener gracza z zapisu, potem setupPlayer (bez autostartu)
	runtime.load(_b64_to_bytes(d.get("scripts", {})))
	_ensure_player()
	runtime.game_loaded()
	_flush_log()

static func _bytes_to_b64(v):
	if v is PackedByteArray:
		# puste dane (skrypt bez onSave): Marshalls zgłasza na nich błąd silnika – po jednym na skrypt przy każdym zapisie
		return {"__b64": Marshalls.raw_to_base64(v) if not v.is_empty() else ""}
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _bytes_to_b64(v[k])
		return o
	if v is Array:
		return (v as Array).map(func(x): return _bytes_to_b64(x))
	return v

static func _b64_to_bytes(v):
	if v is Dictionary:
		if (v as Dictionary).has("__b64"):
			var b := String(v["__b64"])
			return Marshalls.base64_to_raw(b) if not b.is_empty() else PackedByteArray()
		var o := {}
		for k in v:
			o[k] = _b64_to_bytes(v[k])
		return o
	if v is Array:
		return (v as Array).map(func(x): return _b64_to_bytes(x))
	return v

# --- pomocnicze -------------------------------------------------------------------------------------------

func _type_of_base(base: String) -> String:
	return TYPE_OF.get(String(main.db.get_object(base).get("type", "")), "")

func _records():
	return main.interaction.inventory.records if main.interaction != null and main.interaction.inventory != null else null

func _record(file: String, id: String) -> Dictionary:
	var r = _records()
	if r == null:
		return {}
	return r.record(file, id)

func _inv():
	return main.interaction.inventory if main.interaction != null else null

func _owner_rec(owner: String) -> Dictionary:
	if owner == "player":
		return {}
	var base := _base_of(owner)
	var t := _type_of_base(base)
	if t == "":
		return {}
	return _record(TYPE_RECORD_FILE[t], base) if TYPE_RECORD_FILE.has(t) else {}

func _base_of(sid: String) -> String:
	if sid == "player":
		return "player"
	if sid.begins_with("lua#"):
		return MWInventory.base_id(String(loose.get(sid, {}).get("base", "")))
	if sid.begins_with("inv|"):
		return main.interaction.inventory.base_id(sid.get_slice("|", 2))
	if sid.begins_with("lev|"):
		return String(main.base_ref(sid.substr(4)).get("base", "")).to_lower()
	if sid.begins_with("dyn#"):
		return MWInventory.base_id(_stack_base(sid))     # bez stanu egzemplarza („id#c:N”, „id@dusza”)
	return _stack_base(sid)

## Rekord referencji w świecie razem ze stanem egzemplarza zapisanym w stosie, z którego powstała (dyn#N).
func _stack_base(sid: String) -> String:
	_rebuild_nodes()
	var n = _nodes.get(sid)
	if n != null and is_instance_valid(n):
		return String(n.get_meta("mw_base", "")).to_lower()
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
	if not r.is_empty():
		return String(r.get("base", "")).to_lower()
	var dy: Dictionary = main.state.dynamic.get(sid, {})
	return String(dy.get("base", "")).to_lower()

## Identyfikator stosu przedmiotu (rekord + stan i dusza – CellRef::charge/soul) niezależnie od miejsca obiektu:
## ekwipunek, obiekt utworzony przez Lua, referencja w świecie (z nadpisaniami GameState).
func _stack_id(sid: String) -> String:
	if sid.begins_with("inv|"):
		return sid.get_slice("|", 2)
	var id := String(loose.get(sid, {}).get("base", "")).to_lower() if sid.begins_with("lua#") else _stack_base(sid)
	var ex: Dictionary = {} if sid.begins_with("lua#") else _ref_extra(sid).duplicate()
	var ov: Dictionary = main.state.refs.get(sid, {})
	if ov.has("soul"):
		ex["soul"] = ov.soul
		id = id.get_slice("#", 0).get_slice("@", 0)
	if ov.has("health"):
		ex["health"] = ov.health
	return _inv().ref_stack_id(id, ex) if ex.has("soul") or ex.has("health") else id

## Pola dodatkowe referencji (zamek, pułapka, klucz, liczba, cel drzwi) – z węzła albo z danych komórki, której port
## nie ma we wczytanych (world.getCellByName(...):getAll – CellStore wczytany bez sceny).
func _ref_extra(sid: String) -> Dictionary:
	if sid.begins_with("inv|") or sid.begins_with("lua#"):
		return main.state.owned_extra(sid, {})
	_rebuild_nodes()
	var n = _nodes.get(sid)
	if n != null and is_instance_valid(n):
		return main.interaction.extra_of(n)
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
	if r.is_empty():
		r = main.state.refs.get(sid, {}).get("ref", {})
	return main.state.owned_extra(sid, r.get("extra", {}))

func _type_of(sid: String) -> String:
	if sid == "player":
		return "Player"
	if sid.begins_with("lev|"):                          # lista, z której powstało stworzenie w tej samej referencji
		return "LevelledCreature" if not main.base_ref(sid.substr(4)).is_empty() else ""
	if sid.begins_with("inv|") or sid.begins_with("lua#"):
		var it: Dictionary = _inv().item(sid.get_slice("|", 2) if sid.begins_with("inv|") else _base_of(sid))
		if not it.is_empty():
			return KIND_TYPE.get(String(it.kind), "")
		return _type_of_base(_base_of(sid))
	var base := _base_of(sid)
	var t := _type_of_base(base)
	if t == "" and base != "" and _inv() != null:
		# przedmiot bez obiektu w objects.json (np. utworzony przez Lua i umieszczony w świecie) – rodzaj z rekordu
		var it: Dictionary = _inv().item(base)
		if not it.is_empty():
			t = KIND_TYPE.get(String(it.kind), "")
	return t

func _fighter(sid: String) -> Dictionary:
	if main.combat == null:
		return {}
	if sid == "player":
		return main.combat.player_fighter()
	var f: Dictionary = main.fighter_by_sid(sid)
	if not f.is_empty() or main.interaction == null:
		return f
	# aktor spoza wczytanych komórek (cell:getAll): statystyki, czary i ekwipunek z rekordu i stanu gry, bez węzła –
	# w OpenMW obiekty każdego CellStore mają te same właściwości, co w scenie
	var t := _type_of(sid)
	if t != "NPC" and t != "Creature":
		return {}
	var base := _base_of(sid)
	return {"kind": "npc" if t == "NPC" else "creature", "sid": sid, "base": base, "node": null,
		"rec": _record(TYPE_RECORD_FILE[t], base)}

func _inv_items(owner: String) -> Array:
	var inv = _inv()
	if inv == null:
		return []
	if owner == "player":
		return main.state.inventory("player")
	# pojemnik jeszcze nieotwierany (isResolved = false): Lua widzi tylko przedmioty stałe (fillNonRandom)
	if not main.state.has_inventory(owner) and _type_of(owner) == "Container":
		return inv.unresolved_contents(_owner_rec(owner))
	return inv.contents(owner, _owner_rec(owner))

func _cell_id(key: String) -> String:
	if key.begins_with("ext:"):
		var g := key.substr(4).split(",")
		return "Esm3ExteriorCell:%s:%s" % [g[0], g[1]]
	if key.begins_with("int:"):
		return key.substr(4)
	return key

func _cell_key(id: String) -> String:
	if id.begins_with("Esm3ExteriorCell:"):
		var p := id.substr(17).split(":")
		return "ext:%s,%s" % [p[0], p[1]]
	return "int:" + id.to_lower()

func _player_cell_key() -> String:
	if main.interior != "":
		return "int:" + String(main.interior).to_lower()
	var p: Vector3 = MWCoords.godot_to_mw(main.player.global_position)
	return main.db.exterior_key(Vector2i(int(floor(p.x / 8192.0)), int(floor(p.y / 8192.0))))

func _err(msg: String) -> Dictionary:
	return {"__error": msg}

## Zmiana inwentarza NPC przez Lua: OpenMW nie wywołuje wtedy autoEquip (ContainerStore::add(…, false),
## remove(…, equipReplacement = false)) – ekwipunek NPC zostaje taki, jaki był (zamrożenie automatycznego doboru).
func _freeze_equipment(owner: String) -> void:
	if owner == "player" or main.combat == null:
		return
	var f := _fighter(owner)
	if f.is_empty() or f.kind != "npc":
		return
	var st: Dictionary = main.combat._actor_state(f)
	if st.get("equip_set") is Dictionary:
		return
	var cur: Dictionary = main.combat.equipment(f)
	var set := {}
	for s in cur:
		set[str(s)] = String(cur[s].id)
	st["equip_set"] = set
	st.erase("equip_override")

# --- protokół z warstwą API (native.host) ----------------------------------------------------------------

## Obiekt z world.createObject umieszczony w świecie (teleport → obiekt dynamiczny dyn#N) zachowuje tożsamość
## (ObjectId w OpenMW): stary identyfikator lua#N wskazuje obiekt w świecie, a listy zwracają lua#N.
var placed_alias := {}              # dyn#N → lua#N

func _alias(sid: String) -> String:
	return String(placed_alias.get(sid, sid))

## Obiekt w ekwipunku: identyfikator Lua = trwała tożsamość stosu (MWInventory.token_of), wewnątrz portu –
## bieżący identyfikator stosu („inv|właściciel|stos”). Obiekt przeniesiony z Lua do pojemnika (moveInto) zachowuje
## swój identyfikator (lua#N, referencja świata), dopóki jego stos istnieje – jak RefNum w OpenMW.
var inv_alias := {}                 # identyfikator obiektu → właściciel ekwipunku, w którym jest jego stos

func inv_sid(owner: String, id: String) -> String:
	for e in _inv_items(owner):
		if String(e.id) == id:
			var t := MWInventory.token_of(e)
			return t if inv_alias.has(t) else "inv|%s|%s" % [owner, t]
	return "inv|%s|%s" % [owner, id]

## Założona sztuka to w OpenMW osobny obiekt (InventoryStore::equip/autoEquip → unstack); port trzyma jeden stos, więc
## dla Lua jest dzielony: identyfikator stosu – sztuka założona (liczba 1), „…|e2” – druga założona (dwa takie same
## pierścienie), „…|r” – reszta stosu. Przedmioty ze skryptem nigdy nie łączą się w stos: „…|s2”, „…|s3” – kolejne
## porcje jednego wpisu portu. Amunicja i broń miotana zostają całym stosem (getEquipmentSlots: stack).
func _worn_single(owner: String, id: String) -> int:
	var f := _fighter(owner)
	if f.is_empty() or main.combat == null:
		return 0
	var k := 0
	var eq: Dictionary = main.combat.equipment(f)
	var same: Array = _inv().same_slots(owner)
	for s in eq:
		if String(eq[s].id) == id and not _stays_stacked(eq[s]) and not same.has(str(s)):
			k += 1
	return k

static func _stays_stacked(it: Dictionary) -> bool:
	return String(it.get("kind", "")) == "weapon" and int((it.get("rec", {}) as Dictionary).get("weapon_type", -1)) >= 11

static func inv_part(sid: String) -> String:
	return sid.get_slice("|", 3) if sid.get_slice_count("|") > 3 else ""

## Liczba sztuk obiektu Lua w ekwipunku (z podziałem stosu na sztukę założoną i resztę).
func _inv_obj_count(sid: String) -> int:
	var owner := sid.get_slice("|", 1)
	var id := sid.get_slice("|", 2)
	var part := inv_part(sid)
	var n := _stack_count(owner, id)
	if n <= 1:
		return n if part == "" else 0
	var k := mini(_worn_single(owner, id), n)
	if k == 0:
		var parts := _script_stacks(owner, id)
		if parts.size() > 1:
			var i := 0 if part == "" else (int(part.substr(1)) - 1 if part.begins_with("s") else -1)
			return int(parts[i]) if i >= 0 and i < parts.size() else 0
		return n if part == "" else 0
	if part == "r":
		return n - k
	return 1 if part == "" or int(part.substr(1)) <= k else 0

## Osobne stosy przedmiotu ze skryptem w jednym wpisie ekwipunku ([] – zwykły stos).
func _script_stacks(owner: String, id: String) -> Array:
	for e in _inv_items(owner):
		if String(e.id) == id:
			return MWInventory.stacks_of(e) if e.has("parts") else []
	return []

## Zabranie n sztuk obiektu Lua z ekwipunku (przy przedmiocie ze skryptem – z jego własnej porcji).
func _inv_take(sid: String, n: int) -> void:
	var owner := sid.get_slice("|", 1)
	var id := sid.get_slice("|", 2)
	var part := inv_part(sid)
	var rec: Dictionary = _owner_rec(owner) if owner != "player" else {}
	if _script_stacks(owner, id).size() > 1 and (part == "" or part.begins_with("s")) and _worn_single(owner, id) == 0:
		main.interaction.inventory.remove_part(owner, rec, id, n, 0 if part == "" else int(part.substr(1)) - 1)
	else:
		main.interaction.inventory.remove(owner, rec, id, n)

## Usunięcie albo przeniesienie założonej sztuki ze stosu: slot pusty, reszta stosu zostaje niezałożona.
func _release_worn(sid: String) -> void:
	var owner := sid.get_slice("|", 1)
	var id := sid.get_slice("|", 2)
	if inv_part(sid) == "r" or _stack_count(owner, id) <= 1 or _worn_single(owner, id) == 0:
		return
	var eq = main.player_stats().get("equipment") if owner == "player" else \
			main.combat._actor_state(_fighter(owner)).get("equip_set")
	if eq is Dictionary:
		for s in (eq as Dictionary).keys():
			var v = eq[s]
			if String(v.get("id", "") if v is Dictionary else v) == id:
				eq.erase(s)
				for s2 in _inv().same_slots(owner):              # drugi slot wskazywał tę samą sztukę
					var v2 = eq.get(s2)
					if v2 != null and String(v2.get("id", "") if v2 is Dictionary else v2) == id:
						eq.erase(s2)
				return

## Kopia w ekwipunku ma numer referencji i RefData (położenie, obrót) obiektu, który stał w świecie.
func _picked_info(i: Dictionary, tok: String) -> void:
	var r: Dictionary = main.base_ref(tok) if tok.contains("#") and not tok.begins_with("lua#") else {}
	if r.is_empty():
		return
	i["contentFile"] = tok.get_slice("#", 0).to_lower() if not tok.begins_with("dyn#") else null
	var mw: Dictionary = main.state.refs.get(tok, {}).get("mw", r.get("mw", {}))
	i.position = mw.get("pos", i.position)
	i.rotation = mw.get("rot", i.rotation)
	i.scale = float(mw.get("scale", i.scale))

## Przedmiot podniesiony ze świata (ActionTake: ContainerStore::add kopiuje CellRef z numerem referencji): obiekt Lua
## zostaje ten sam, teraz w ekwipunku – chyba że dołożono go do istniejącego stosu.
func item_picked_up(tok: String, owner: String) -> void:
	inv_alias[tok] = owner

func _alias_owner(sid: String) -> String:
	var o := String(inv_alias[sid])
	for e in _inv_items(o):
		if String(e.get("tok", "")) == sid:
			return o
	for o2 in main.state.inventories:                       # przełożony przez okno (handel, pojemnik)
		for e in main.state.inventories[o2]:
			if String(e.get("tok", "")) == sid:
				inv_alias[sid] = String(o2)
				return String(o2)
	inv_alias.erase(sid)
	return ""

## Tożsamości obiektów po wczytaniu zapisu (wpisy ekwipunków z „tok” spoza układu stosów).
func _rebuild_inv_alias() -> void:
	inv_alias.clear()
	for o in main.state.inventories:
		for e in main.state.inventories[o]:
			var t := String(e.get("tok", ""))
			if t != "" and (t.begins_with("lua#") or t.begins_with("dyn#") or t.contains(".es") or t.contains(".omw")):
				inv_alias[t] = String(o)

func _resolve_arg(a: Variant) -> Variant:
	if a is String:
		var x := String(a)
		if x.begins_with("inv|"):
			var o := x.get_slice("|", 1)
			var t := x.get_slice("|", 2)
			for e in _inv_items(o):
				if MWInventory.token_of(e) == t:
					return "inv|%s|%s" % [o, e.id] + ("|" + inv_part(x) if inv_part(x) != "" else "")
			return x
		if not inv_alias.is_empty() and inv_alias.has(x):
			var ow := _alias_owner(x)
			if ow != "":
				for e in _inv_items(ow):
					if String(e.get("tok", "")) == x:
						return "inv|%s|%s" % [ow, e.id]
		if x.begins_with("lua#"):
			var pl = loose.get(x, {}).get("placed")
			if pl != null:
				return String(pl)
		return a
	if a is Array and not a.is_empty() and (a[0] is Dictionary or a[0] is String):
		return (a as Array).map(_resolve_arg)
	if a is Dictionary and a.has("obj"):
		var d: Dictionary = (a as Dictionary).duplicate()
		d["obj"] = _resolve_arg(d.obj)
		return d
	return a

const _ROUTES := {"input": 1, "weather": 2, "camera": 3, "actorx": 4, "magic": 5, "debug": 6, "stats": 9, "anim": 10,
	"sound": 11, "music": 11}
var _route := {"quests.list": 7, "quests.get": 7, "quests.setStage": 7, "quests.setFinished": 7, "quests.addEntry": 7,
	"mws.global": 8, "mws.local": 8, "mws.vars": 8, "mws.get": 8, "mws.set": 8, "mws.running": 8, "mws.object": 8, "mws.target": 8,
	"mws.exists": 8}

func lua_call(op: String, args: Array) -> Variant:
	var orig := String(args[0]) if not args.is_empty() and args[0] is String else ""
	for i in args.size():
		var v = args[i]
		if (v is String and (v.begins_with("inv|") or v.begins_with("lua#") or (not inv_alias.is_empty() and inv_alias.has(v)))) \
				or (v is Array and op == "actor.setEquipment"):
			args[i] = _resolve_arg(v)
	# operacje z obszarów obsługiwanych tylko przez mw_lua_host_ext: od razu do właściwej funkcji – match niżej porównuje
	# nazwę po kolei z ponad stu innymi (wbudowane skrypty gracza robią ok. 120 takich pytań na klatkę)
	var way = _route.get(op)
	if way == null:
		way = int(_ROUTES.get(op.get_slice(".", 0), 0)) if ext != null else 0
		_route[op] = way
	if way != 0:
		var q
		match way:
			1: q = ext._input_op(op, args)
			2: q = ext._weather_op(op, args)
			3: q = ext._camera_op(op, args)
			4: q = ext._actorx_op(op, args)
			5: q = ext._magic_op(op, args)
			6: q = ext._debug_op(op, args)
			7: q = ext._journal_op(op, args)
			8: q = ext._mws_op(op, args)
			9: q = ext._stats_op(op, args)
			10: q = ext._anim_op(op, args)
			11: q = ext._sound_op(op, args)
		if q is Dictionary and (q as Dictionary).has("__nope"):
			return _err("MWGodot: operation not implemented in the port: " + op)
		return q
	match op:
		"active.list": return ext._spells_op(op, args)        # najczęstsze – przed resztą listy
		"active.tokens": return ext.active_tokens(args[0])
		"actors.flags": return _actor_flags()
		"obj.info":
			var oi = _obj_info(String(args[0]))
			if oi != null and orig != args[0] and inv_alias.has(orig):
				_picked_info(oi, orig)
			return oi
		"obj.exists": return not _obj_info(String(args[0])) == null
		"obj.saveState": return ext.save_state(String(args[0]))
		"obj.setSaveState":
			ext.set_save_state(String(args[0]), bool(args[1]))
			return null
		"obj.isDeleted": return _is_deleted(String(args[0]))
		"obj.hasContainerStore": return _has_container_store(String(args[0]))
		"obj.hasInventoryStore": return _type_of(String(args[0])) in ["NPC", "Player"] \
				or (_type_of(String(args[0])) == "Creature" and bool(_owner_rec(String(args[0])).get("weapon_and_shield", false)))
		"obj.setCount":
			_set_count(String(args[0]), int(args[1]))
			return null
		"obj.removeApply":
			_remove_apply(String(args[0]), int(args[1]))
			return null
		"obj.setEnabled":
			_set_enabled(String(args[0]), bool(args[1]))
			return null
		"obj.moveIntoApply":
			_move_into(String(args[0]), String(args[1]), int(args[2]), orig)
			return null
		"obj.setScale":
			main.script_host.script_set_scale({"sid": String(args[0]), "node": _nodes.get(String(args[0]))}, float(args[1]))
			_dirty = true
			return null
		"obj.split": return _split(String(args[0]), int(args[1]))
		"obj.teleport":
			return _teleport(String(args[0]), String(args[1]), args[2], args[3], bool(args[4]))
		"obj.teleportFromContainer":
			return _teleport_from_container(String(args[0]), String(args[1]), args[2], args[3], int(args[5]))
		"cell.find":
			# World::getCellByName / exterior przy pustej nazwie (pozycja → siatka komórek)
			var nm := String(args[0])
			if nm == "" and args.size() > 1 and args[1] is Array:
				var pp: Array = args[1]
				return "Esm3ExteriorCell:%d:%d" % [int(floor(float(pp[0]) / 8192.0)), int(floor(float(pp[1]) / 8192.0))]
			return _cell_by_name(nm)
		"cell.all":
			return main.db.cell_index().map(func(c): return _cell_id(String(c["key"])))
		"actor.stance":
			# CreatureStats::getDrawState: 0 Nothing, 1 Weapon, 2 Spell
			if String(args[0]) == "player":
				return 2 if main.magic_ready else (1 if main.weapon_drawn else 0)
			var fs := _fighter(String(args[0]))
			if fs.is_empty():
				return _err("Actor expected")
			var nd = _nodes.get(String(args[0]))
			return _npc_stance(nd) if nd != null else 0
		"actor.setStance":
			var st := int(args[1])
			if st < 0 or st > 2:
				return _err("Incorrect stance")
			if String(args[0]) == "player":
				main.set_player_stance(st)
				return null
			var nd = _nodes.get(String(args[0]))
			if nd == null or _fighter(String(args[0])).is_empty():
				return _err("Actor expected")
			if nd.has_meta("mw_weapon_anim"):
				var wa = nd.get_meta("mw_weapon_anim")
				if int(wa.state) in [4, 5, 7]:          # RELEASE, ATTACK_END, CASTING – nie do przerwania
					return null
			if st == 2 and main.ai != null and String(main.ai.selected_spell(nd)).is_empty():
				return null                             # bez wybranego czaru (CreatureStats::getSpells().getSelectedSpell())
			if main.ai != null:
				main.ai.set_draw_state_lua(nd, st)
			return null
		"actor.isDeathFinished":
			# CreatureStats::isDeathAnimationFinished (port: koniec animacji śmierci – notifyDied)
			if String(args[0]) == "player":
				return bool(main.player_stats().get("has_died", false)) and String(main.game_state) == "ended"
			var fd2 := _fighter(String(args[0]))
			return not fd2.is_empty() and main.combat.is_dead(fd2) and not bool((main.state.actors.get(String(args[0]), {}) as Dictionary).get("death_pending", false))
		"actor.canMove":
			# Class::getMaxSpeed > 0: martwy, sparaliżowany albo powalony – 0
			var fc := _fighter(String(args[0]))
			if fc.is_empty():
				return false
			if bool(main.combat.is_dead(fc)):
				return false
			return main.magic == null or float(main.magic.magnitude_of(fc, 45)) <= 0.0      # Paralyze
		"door.isTeleport":
			return _ref_extra(String(args[0])).get("door_dest") is Dictionary
		"obj.owner":
			# CellRef::getOwner/getFaction (brak – nil), getFactionRank < 0 – nil, inaczej od 1
			var oex := _ref_extra(String(args[0]))
			var ov = oex.get(String(args[1]))
			if String(args[1]) == "faction_rank":
				return int(ov) + 1 if ov != null and int(ov) >= 0 else null
			return String(ov).to_lower() if ov != null and not String(ov).is_empty() else null
		"obj.setOwner":
			var ok_: String = String(args[1])
			var val = args[2] if args.size() > 2 else null
			if ok_ != "faction_rank" and val != null:
				val = String(val).to_lower()
				if _record("npc" if ok_ == "owner" else "faction", val).is_empty():
					return _err("Invalid owner record id" if ok_ == "owner" else "Invalid owner faction id")
			main.state.set_ref_owner(String(args[0]), ok_, val if val != null else "")
			_rebuild_nodes()
			var on = _nodes.get(String(args[0]))
			if on != null and is_instance_valid(on):
				on.set_meta("mw_extra", main.state.owned_extra(String(args[0]), main.interaction.extra_of(on)))
			return null
		"lockable.isLocked":
			return main.state.is_locked(String(args[0]), _ref_extra(String(args[0])))
		"lockable.key", "lockable.trap":
			var ex := _ref_extra(String(args[0]))
			if op == "lockable.trap":
				return main.state.trap_of(String(args[0]), String(ex.get("trap", ""))).to_lower()
			return main.state.key_of(String(args[0]), String(ex.get("key", ""))).to_lower()
		"lockable.setKey":
			main.state.set_key(String(args[0]), String(args[1]).to_lower())
			return null
		"lockable.setTrap":
			main.state.set_trap(String(args[0]), String(args[1]).to_lower())
			return null
		"door.dest":
			var dex := _ref_extra(String(args[0]))
			var dst = dex.get("door_dest")
			if not (dst is Dictionary):
				return {"teleport": false, "pos": [0, 0, 0], "rot": [0, 0, 0]}
			var dcell := String(dex.get("door_dest_cell", ""))
			var dpos: Array = dst.get("pos", [0, 0, 0])
			var cid := ""
			if dcell != "":
				cid = dcell.to_lower()
			else:
				cid = "Esm3ExteriorCell:%d:%d" % [int(floor(float(dpos[0]) / 8192.0)), int(floor(float(dpos[1]) / 8192.0))]
			return {"teleport": true, "pos": dpos, "rot": dst.get("rot", [0, 0, 0]), "cell": cid}
		"container.capacity":
			var cr := _record("container", _base_of(String(args[0])))
			return float(cr.get("capacity", 0.0))
		"container.encumbrance":
			var inv2 = _inv()
			return float(inv2.total_weight(_inv_items(String(args[0])))) if inv2 != null else 0.0
		"lockable.lockLevel":
			# std::abs(getLockLevel())
			return absi(main.state.lock_of(String(args[0]), int(_ref_extra(String(args[0])).get("lock_level", 0))))
		"item.isRestocking":
			# CellRef::getCount(false) < 0 – stos uzupełniany w inwentarzu kupca (obiekty w świecie: liczba dodatnia)
			var rsid := String(args[0])
			if not rsid.begins_with("inv|"):
				return false
			var rid := rsid.get_slice("|", 2)
			for e in _inv_items(rsid.get_slice("|", 1)):
				if String(e.id) == rid:
					return _inv().is_restocking(e)
			return false
		"item.isCarriable":
			# Class::isItem: przedmioty; światło – tylko z flagą Carry
			var t := _type_of(String(args[0]))
			if t == "Light":
				return bool(_record("light", _base_of(String(args[0]))).get("carry", true))
			return KIND_TYPE.values().has(t)
		"item.enchantmentCharge":
			var ic: Dictionary = main.state.refs.get(String(args[0]), {})
			var ch = ic.get("charge", null)
			return float(ch) if ch != null and float(ch) >= 0.0 else null
		"item.setEnchantmentCharge":
			# CellRef::setEnchantmentCharge (nil → -1: brak wartości, getEnchantmentCharge zwraca nil)
			main.state._entry(String(args[0]))["charge"] = float(args[1]) if args[1] != null else -1.0
			return null
		"obj.activateBy":
			_activate_by(String(args[0]), String(args[1]))
			return null
		"world.createObject": return _create_object(String(args[0]), int(args[1]))
		"lists.version": return _active_version
		"world.activeActors": return _active_actors()
		"inv.items": return _inv_list(String(args[0]), args[1] if args.size() > 1 else null)
		"inv.countOf": return _inv_count(String(args[0]), String(args[1]))
		"inv.find": return _inv_find(String(args[0]), String(args[1]))
		"inv.findAll":
			var fo := String(args[0])
			var fr := String(args[1])
			return _inv_list(fo, null).filter(func(x):
				var fid := String(_resolve_arg(x)).get_slice("|", 2)
				return fid == fr or MWInventory.base_id(fid) == fr)
		"inv.isResolved":
			# ContainerStore::isResolved: aktorzy – fill() przy tworzeniu (rozwiązane); pojemniki – fillNonRandom do
			# pierwszego otwarcia/resolve (port: zawartość w stanie gry = rozwiązana)
			var rs := String(args[0])
			if rs == "player" or _type_of(rs) in ["NPC", "Creature"]:
				return true
			return main.state.has_inventory(rs)
		"inv.resolve":
			# ContainerStore::resolve: listy poziomowane rozwiązane, zawartość zapisana w stanie gry
			var rv := String(args[0])
			if rv != "player" and not main.state.has_inventory(rv) and _inv() != null:
				main.state.set_inventory(rv, _inv().contents(rv, _owner_rec(rv)))
			return null
		"actor.equipment": return _equipment(String(args[0]))
		"actor.hasEquipped": return (_equipment(String(args[0])) as Dictionary).values().any(func(x): return _resolve_arg(x) == String(args[1]))
		"actor.setEquipment":
			_set_equipment(String(args[0]), args[1] if args[1] is Array else [])      # pusta tabela Lua – zdjęcie wszystkiego
			return null
		"actor.isDead":
			var fd := _fighter(String(args[0]))
			return not fd.is_empty() and bool(main.combat.is_dead(fd))
		"npc.factions": return _npc_factions(String(args[0]))
		"npc.isWerewolf":
			# NpcStats::isWerewolf
			if String(args[0]) == "player":
				return bool(main.player_stats().get("werewolf", false))
			var wf := _fighter(String(args[0]))
			return not wf.is_empty() and bool(main.combat._actor_state(wf).get("werewolf", false))
		"npc.factionRank": return _npc_faction_rank(String(args[0]), String(args[1]))
		"record.get":
			match String(args[0]):
				"Class": return ext.class_record(String(args[1]))
				"Race": return ext.race_record(String(args[1]))
				"NPC":
					if String(args[1]) == "player":
						return ext.player_record()
				"LevelledCreature": return _levc_record(String(args[1]))
			return _record_lua(String(args[0]), String(args[1]))
		"actor.draft":
			return _actor_draft(String(args[0]), args[1], args[2], args[3] if args[3] is Dictionary else {})
		"actor.createRecord":
			# World::createRecord (ESMStore::insert): rekord z identyfikatorem generowanym, zapisywany z grą
			if ext.content == null:
				ext.content = preload("res://scripts/mw/mw_lua_content.gd").new(self)
			var araw: Dictionary = (args[1] as Dictionary).duplicate(true)
			return ext.content.create(TYPE_RECORD_FILE[String(args[0])], araw)
		"record.ids":
			match String(args[0]):
				"Class", "Race":
					var r = _records()
					return (r._all("class" if String(args[0]) == "Class" else "race").keys() as Array).map(func(k): return String(k).to_lower()) \
						if r != null else []
				"LevelledCreature":
					return (main.builder.actors._all("leveledcreature").keys() as Array).map(func(k): return String(k).to_lower()) \
						if main.get("builder") != null and main.builder != null else []
			return _record_ids(String(args[0]))
		"levlist.random": return levelled_item(args[0] if args[0] is Dictionary else {}, bool(args[1]), int(args[2]))
		"cell.info": return _cell_info(String(args[0]))
		"cell.byName": return _cell_by_name(String(args[0]))
		"cell.byId":
			var k := _cell_key(String(args[0]))
			return String(args[0]).to_lower() if not main.db.find_cell(k).is_empty() and not k.begins_with("ext:") \
				else (String(args[0]) if not main.db.find_cell(k).is_empty() else null)
		"cell.exterior":
			# createExteriorCell: brakująca komórka zewnętrzna powstaje w magazynie (bez nazwy – findCell po
			# sDefaultCellname)
			var xk := "ext:%d,%d" % [int(args[0]), int(args[1])]
			if main.db.find_cell(xk).is_empty():
				created_ext[xk] = true
			return "Esm3ExteriorCell:%d:%d" % [int(args[0]), int(args[1])]
		"cell.hasBeenLoaded":
			# CellStore::State_Loaded: komórka sceny albo wczytana wcześniej (wizyta, odczyt obiektów)
			var hk := _cell_key(String(args[0]))
			return main.loaded.has(hk) or main.far_cells.has(hk) or main.loaded_ever.has(hk)
		"world.inRange": return ext.objects_in_range(args[0], float(args[1]))
		"world.byRecord": return ext.objects_by_record(String(args[0]), args[1] if args.size() > 1 else null, args.size() > 2 and bool(args[2]))
		"cell.objects": return _cell_objects(String(args[0]), args[1] if args.size() > 1 else null)
		"nearby.list": return _nearby(String(args[0]))
		"content.list":
			# World::getContentFiles: wpisy content= w kolejności konfiguracji – builtin.omwscripts (globalny
			# openmw.cfg), pliki ESM/ESP, potem pliki .omwscripts modów
			var esm: Array = (main.db.manifest().get("content", []) as Array).map(func(c): return String(c.get("name", ""))) \
				if main.db.has_method("manifest") else _content_from_index()
			var out: Array = ["builtin.omwscripts"] if builtin_enabled else []
			out.append_array(esm)
			for p in omwscript_files:
				out.append(String(p).get_file())
			return out
		"gmst": return _gmst(String(args[0]))
		"settings.difficulty": return int(main.settings.get("difficulty", 0))
		"time.simulationTimeScale": return sim_time_scale
		"time.gameTimeScale": return float(main.scripts.get_global("timescale")) if main.scripts != null else 30.0
		"time.setGameTimeScale":
			if main.scripts != null:
				main.scripts.set_global("timescale", float(args[0]))
			return null
		"time.setSimulationTimeScale":
			# DateTimeManager::setSimulationTimeScale: skala czasu całej symulacji (fizyka, animacje, AI, dźwięk)
			sim_time_scale = maxf(0.0, float(args[0]))
			Engine.time_scale = sim_time_scale
			return null
		"time.pause":
			paused_tags[String(args[0])] = true
			_apply_pause()
			return null
		"time.unpause":
			paused_tags.erase(String(args[0]))
			_apply_pause()
			return null
		"time.pausedTags": return paused_tags.keys()
		"mwscript.getGlobal": return main.scripts.get_global(String(args[0])) if main.scripts != null else 0.0
		"mwscript.setGlobal":
			if main.scripts != null:
				main.scripts.set_global(String(args[0]), float(args[1]))
			return null
		"mwscript.globals":
			# Store<ESM::Global>: identyfikatory w kolejności wczytania
			var gr = _records()
			return (gr._all("global").keys() as Array).map(func(k): return String(k).to_lower()) if gr != null else []
		"mwscript.hasGlobal": return main.scripts != null and (main.state.globals.has(String(args[0]).to_lower()) \
				or not _record("global", String(args[0]).to_lower()).is_empty())
		"refid.known": return known_ref_id(String(args[0]))
		"res.correct": return correct_resource_path(args[0], String(args[1]))
		"res.exists": 
			# VFS::Manager::exists: dane gry albo katalogi danych Lua
			var vp := normalize_vfs(String(args[0]))
			if _image_index().has(vp):
				return true
			for dd in (ui_renderer.data_dirs if ui_renderer != null else PackedStringArray()):
				if FileAccess.file_exists(String(dd).path_join(vp)):
					return true
			return false
		"game.initialized": return _player_set      # StateManager::getState() != State_NoGame
		"game.quit":
			push_warning("Quit requested by a Lua script.")
			main.request_quit()
			return null
	if ext != null:
		var r = ext.call_op(op, args)
		if not (r is Dictionary and (r as Dictionary).has("__nope")):
			return r
	return _err("MWGodot: operation not implemented in the port: " + op)

## world.pause/unpause: DateTimeManager::updateIsPaused – świat stoi, gdy jest znacznik pauzy z Lua albo okno gry.
## Pauza drzewa Godota zatrzymuje fizykę, AI i animacje; MWScript i GUI działają dalej (Engine::frame).
func _apply_pause() -> void:
	if not paused_tags.is_empty():
		main.get_tree().paused = true
	elif main.get("gui") != null and main.gui != null:
		main.gui.update_visible()
	else:
		main.get_tree().paused = false

func _content_from_index() -> Array:
	var m = MWWorldDB._read_json(main.db.wpath("manifest.json"))
	if m is Dictionary:
		return (m.get("content", []) as Array).map(func(c): return String(c.get("name", "")))
	return []

## LiveCellRef::isDeleted: liczba 0 (także ustawiona przez Lua przed opóźnioną akcją – removeFn) albo usunięty.
func _is_deleted(sid: String) -> bool:
	if pending_counts.has(sid) and int(pending_counts[sid]) == 0:
		return true
	if sid.begins_with("lua#"):
		return bool(loose.get(sid, {}).get("deleted", true))
	if sid.begins_with("inv|"):
		return _inv_obj_count(sid) <= 0
	if sid == "player":
		return false
	return bool(main.state.refs.get(sid, {}).get("deleted", false))

func _has_container_store(sid: String) -> bool:
	var t := _type_of(sid)
	return t in ["NPC", "Player", "Creature", "Container"]

func _obj_info(sid: String):
	var i := {"type": _type_of(sid), "recordId": _base_of(sid), "enabled": true, "count": 1, "scale": 1.0,
		"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]}
	if i.type == "":
		return null
	i["actor"] = i.type in ["NPC", "Creature", "Player"]
	if sid == "player":
		var p: Vector3 = MWCoords.godot_to_mw(main.player.global_position)
		i.position = [p.x, p.y, p.z]
		i.rotation = [0.0, 0.0, -main.player.rotation.y]
		i["cell"] = _cell_id(_player_cell_key())
		return i
	if sid.begins_with("lua#"):
		var l: Dictionary = loose.get(sid, {})
		if l.is_empty():
			return null
		i.count = int(pending_counts.get(sid, l.get("count", 1)))
		i.enabled = false
		i["deleted"] = bool(l.get("deleted", false))
		if l.has("cell"):                                 # split: kopia w bieżącej komórce (wyłączona)
			i["cell"] = l.cell
		return i
	if sid.begins_with("lev|"):
		var lr: Dictionary = main.base_ref(sid.substr(4))
		i.position = lr.mw.pos
		i.rotation = lr.mw.rot
		i.scale = float(lr.mw.get("scale", 1.0))
		i["startingPosition"] = lr.mw.pos
		i["startingRotation"] = lr.mw.rot
		i["cell"] = _cell_id(String(main.base_ref_cell(sid.substr(4))))
		i["contentFile"] = sid.substr(4).get_slice("#", 0).to_lower()
		i["deleted"] = false
		return i
	if sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		var c := _inv_obj_count(sid)
		i.count = int(pending_counts.get(sid, c))
		i["parent"] = owner
		i["deleted"] = c <= 0
		return i
	_rebuild_nodes()
	i["contentFile"] = sid.get_slice("#", 0).to_lower() if sid.contains("#") and not sid.begins_with("dyn#") else null
	var n = _nodes.get(sid)
	var base_count := 1
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
	if i.actor and String(main.db.get_object(String(r.get("base", ""))).get("type", "")) == "LEVC":
		i["contentFile"] = null                        # stworzenie wylosowane z listy – obiekt utworzony w grze
	var se: Dictionary = main.state.refs.get(sid, {})
	if r.is_empty() and se.has("ref"):
		r = se["ref"]                                  # przeniesiona referencja z niewczytanej komórki źródłowej
	if r.has("extra"):
		base_count = int(r.extra.get("count", 1))
	elif main.state.dynamic.has(sid):
		base_count = int(main.state.dynamic[sid].get("count", 1))      # obiekt dynamiczny (dyn#N): liczba z wpisu
	if n != null and is_instance_valid(n):
		var p: Vector3 = MWCoords.godot_to_mw(n.global_position)
		i.position = [p.x, p.y, p.z]
		var mw: Dictionary = main.state.refs.get(sid, {}).get("mw", r.get("mw", {}))
		if mw.has("rot"):
			i.rotation = mw.rot
		if i.actor and n is CharacterBody3D:              # AI obraca węzeł aktora (RefData::getPosition)
			i.rotation = [float(i.rotation[0]), 0.0, -(n as Node3D).rotation.y]
		i.scale = float(mw.get("scale", 1.0))
		i["cell"] = _cell_id(String(_node_cell.get(sid, "")))
	elif se.has("cell"):
		# przeniesiona do niewczytanej komórki: położenie i komórka ze stanu (World::moveObject)
		var mw2: Dictionary = se.get("mw", {})
		if mw2.has("pos"):
			i.position = mw2.pos
			i.rotation = mw2.rot
			i.scale = float(mw2.get("scale", 1.0))
		i["cell"] = _cell_id(String(se.cell))
	else:
		# obiekt komórki spoza sceny (wczytany CellStore)
		var fm: Dictionary = se.get("mw", r.get("mw", main.state.dynamic.get(sid, {}).get("mw", {})))
		var fc: String = main.base_ref_cell(sid) if not r.is_empty() else String(main.state.dynamic.get(sid, {}).get("cell", ""))
		if fm.has("pos") and fc != "":
			i.position = fm.pos
			i.rotation = fm.rot
			i.scale = float(fm.get("scale", 1.0))
			i["cell"] = _cell_id(fc)
	if se.has("from"):
		i["startingCell"] = _cell_id(String(se.from))
	if r.has("mw"):
		i["startingPosition"] = r.mw.pos
		i["startingRotation"] = r.mw.rot
	i.enabled = main.state.is_enabled(sid)
	i.count = int(pending_counts.get(sid, main.state.ref_count_of(sid, base_count)))
	i["deleted"] = bool(main.state.refs.get(sid, {}).get("deleted", false))
	if i.deleted:
		i.count = 0                                      # World::deleteObject: CellRef::setCount(0)
	return i

func _set_count(sid: String, count: int) -> void:
	pending_counts[sid] = count

## Opóźniona część removeFn: przywrócenie liczby i usunięcie (ContainerStore::remove(…, false) albo
## World::disable + deleteObject). Usunięcie założonego przedmiotu zdejmuje go (InventoryStore::remove).
## ContainerStore::remove(…, resolve = true) na pojemniku jeszcze nieotwieranym: resolve() zeruje dotychczasowe obiekty
## i wypełnia pojemnik od nowa, więc usunięcie dotyczy już nieistniejącego obiektu – zawartość jest pełna.
func _resolve_container(owner: String) -> bool:
	if owner == "player" or main.state.has_inventory(owner) or _type_of(owner) != "Container" or _inv() == null:
		return false
	main.state.set_inventory(owner, _inv().contents(owner, _owner_rec(owner)))
	return true

func _remove_apply(sid: String, n: int) -> void:
	pending_counts.erase(sid)
	if sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		var id := sid.get_slice("|", 2)
		# część stosu („…|r”, „…|e2”): po zdjęciu założonej sztuki w tej samej klatce podział stosu jest już inny
		if (_inv_obj_count(sid) <= 0 and (inv_part(sid) == "" or _stack_count(owner, id) <= 0)) or _resolve_container(owner):
			return
		_freeze_equipment(owner)
		_release_worn(sid)
		_inv_take(sid, n)
		return
	if sid.begins_with("lua#"):
		var l: Dictionary = loose.get(sid, {})
		l["count"] = int(l.get("count", 1)) - n
		if int(l.count) <= 0:
			l["deleted"] = true
		return
	var base_count := 1
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
	if r.has("extra"):
		base_count = int(r.extra.get("count", 1))
	elif main.state.dynamic.has(sid):
		base_count = int(main.state.dynamic[sid].get("count", 1))      # obiekt dynamiczny (dyn#N): liczba z wpisu
	var cur: int = main.state.ref_count_of(sid, base_count)
	if cur - n > 0:
		main.state.set_ref_count(sid, cur - n)
	else:
		main.state.delete_ref(sid)
		_dirty = true

func _set_enabled(sid: String, on: bool) -> void:
	if sid.begins_with("lua#") or sid.begins_with("inv|") or sid == "player":
		return
	main.state.set_enabled(sid, on)              # sygnał ref_changed poprawia listę węzłów (ref_changed wyżej)

func _move_into(sid: String, dest: String, count: int, orig := "") -> void:
	pending_counts.erase(sid)
	var id := _stack_id(sid)                             # ContainerStore::add(ptr) – z CellRef (stan, dusza)
	var moved_to := ""
	_freeze_equipment(dest)
	var tok := orig if orig != "" else sid
	if sid.begins_with("inv|") and not inv_alias.has(tok):
		tok = ""                                         # zwykły stos: w nowym miejscu tożsamość wg nowego właściciela
	if main.interaction.inventory.add(dest, _owner_rec(dest) if dest != "player" else {}, id, count, false, tok):
		moved_to = dest
	# stary obiekt: liczba 0 i usunięcie (delayedRemovalFn)
	if sid.begins_with("lua#"):
		loose[sid]["count"] = 0
		loose[sid]["deleted"] = true
	elif sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		if not _resolve_container(owner):
			_freeze_equipment(owner)
			_release_worn(sid)
			_inv_take(sid, count)
	else:
		main.state.delete_ref(sid)
		_dirty = true
	if moved_to != "":
		inv_alias[tok] = moved_to
	else:
		inv_alias.erase(tok)                             # dołożony do istniejącego stosu – obiekt przestał istnieć

func _activate_by(sid: String, actor: String) -> void:
	_rebuild_nodes()
	var n = _nodes.get(sid)
	if n != null and actor == "player":
		main.activate(n)
	elif sid != "":
		runtime.object_activated(_alias(sid), _alias(actor))

## GameObject:split – nowy obiekt (poza komórkami, jak „draft cell”) z liczbą count tego samego rekordu.
func _split(sid: String, count: int) -> Variant:
	if _base_of(sid) == "":
		return _err("Invalid object")
	# Class::copyToCell(ptr, bieżąca komórka, count): kopia CellRef (stan i dusza) w bieżącej komórce, wyłączona
	var nid = _create_object(_stack_id(sid), count)
	if nid is String:
		loose[nid]["cell"] = _cell_id(_player_cell_key())
	return nid

## GameObject:teleport (TeleportAction): gracz – World::changeToCell/moveObject; inny obiekt – nowa pozycja i obrót
## w tej samej komórce (CellRef), zdarzenie onTeleported. Przeniesienie obiektu świata do innej komórki – port nie
## przenosi referencji między komórkami: błąd w dzienniku.
func _teleport(sid: String, cell_id: String, p: Array, rot, on_ground: bool) -> Variant:
	var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var rz := NAN
	if rot is Array:
		rz = rad_to_deg(float(rot[2]))
	if sid == "player":
		var key := _cell_key(cell_id)
		if key != _player_cell_key():
			var t := Transform3D(Basis(Vector3.UP, -deg_to_rad(0.0 if is_nan(rz) else rz)), MWCoords.mw_to_godot(pos))
			if key.begins_with("int:"):
				var nm := String(main.db.find_cell(key).get("name", ""))
				main.travel({"cell_key": key, "cell_name": nm if not nm.is_empty() else key.substr(4), "transform": t, "no_snap": not on_ground})
			else:
				main.travel({"cell_key": "", "cell_name": "", "transform": t, "no_snap": not on_ground})
		else:
			main.script_host._move({"sid": "player", "node": main.player}, pos, rz, "", on_ground)
		runtime.object_teleported(sid)
		return null
	if sid.begins_with("lua#"):
		var l: Dictionary = loose.get(sid, {})
		if l.is_empty():
			return _err("Invalid object")
		var key2 := _cell_key(cell_id)
		var r3: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array else Vector3.ZERO
		var dsid: String = main.state.add_dynamic(String(l.base), key2, pos, r3, int(l.get("count", 1)))
		if main.state.refs.get(sid, {}).has("own"):      # własność ustawiona przed położeniem
			main.state._entry(dsid)["own"] = main.state.refs[sid].own
			main.state.refs.erase(sid)
			main.state.ref_changed.emit(dsid)
		l["deleted"] = true
		l["placed"] = dsid
		placed_alias[dsid] = sid
		_dirty = true
		return null
	_rebuild_nodes()
	var cur := String(_node_cell.get(sid, ""))
	var n = _nodes.get(sid)
	if cur == "":                                        # obiekt komórki spoza sceny
		var fi: Dictionary = _obj_info(sid)
		cur = _cell_key(String(fi.cell)) if fi.get("cell") is String else ""
		if not rot is Array:
			rot = fi.rotation
	var r0: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array \
		else main.script_host._mw_rot({"sid": sid, "node": n})
	var dest := _cell_key(cell_id)
	if dest.begins_with("ext:"):
		dest = "ext:%d,%d" % [int(floor(pos.x / 8192.0)), int(floor(pos.y / 8192.0))]
	if cur != "" and dest != cur:
		# World::moveObject do innej komórki – ten sam obiekt (sid), węzeł w komórce docelowej (gdy wczytana)
		main.move_ref_to_cell(sid, dest, pos, r0, main.script_host.ref_scale({"sid": sid, "node": n}))
		_dirty = true
		runtime.object_teleported(_alias(sid))
		return null
	if n != null and is_instance_valid(n) and n.has_meta("mw_actor") and not n.get_meta("mw_disabled", false):
		# ten sam obiekt zostaje w scenie (AI, animacja, walka trwają): zmiana pozycji węzła, bez budowania od nowa
		main.script_host._place_node({"sid": sid, "node": n}, pos, r0, on_ground)   # adjustPosition(newPtr, true)
	else:
		main.state.set_ref_mw(sid, pos, r0, main.script_host.ref_scale({"sid": sid, "node": n}))
	runtime.object_teleported(_alias(sid))
	return null

## teleport przedmiotu z inwentarza: nowy obiekt w komórce (World::placeObject), stos w kontenerze zmniejszony
## opóźnioną częścią removeFn
func _teleport_from_container(sid: String, cell_id: String, p: Array, rot, count: int) -> Variant:
	var base := _stack_id(sid)
	var r3: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array else Vector3.ZERO
	main.state.add_dynamic(base, _cell_key(cell_id), Vector3(float(p[0]), float(p[1]), float(p[2])), r3, count)
	_dirty = true
	return null

func _create_object(rec_id: String, count: int) -> Variant:
	var t := _type_of_base(rec_id)
	if t == "" and _inv().item(rec_id).is_empty() and _inv().item(MWInventory.base_id(rec_id)).is_empty():
		return _err("Record not found: " + rec_id)
	var sid := "lua#%d" % _next_lua
	_next_lua += 1
	loose[sid] = {"base": rec_id, "count": count, "deleted": false}
	return sid

## api.lua flagsOf: stan aktorów sceny (bez gracza) jednym pytaniem na klatkę.
func _actor_flags() -> Dictionary:
	if main.ai == null or main.player == null:
		return {}
	_rebuild_nodes()
	if _fl_ver != Vector2i(_nodes_version, _active_version) or _fl_alias != placed_alias.size():
		# lista aktorów sceny raz na jej zmianę, nie co klatkę (w Narsis 230 aktorów wśród tysięcy obiektów)
		_fl_ver = Vector2i(_nodes_version, _active_version)
		_fl_alias = placed_alias.size()
		_fl_list.clear()
		for sid in _active:
			var ty = _active[sid]
			if (ty == "NPC" or ty == "Creature") and is_instance_valid(_nodes.get(sid)) and _nodes[sid] is CharacterBody3D:
				_fl_list.append([sid, _nodes[sid], placed_alias.get(sid, sid)])
	return main.ai.native.lua_flags(_fl_list)

var _fl_ver := Vector2i(-1, -1)
var _fl_alias := -1
var _fl_list := []

## CreatureStats::getDrawState NPC i stworzeń: 0 Nothing, 1 Weapon, 2 Spell.
func _npc_stance(nd: Node) -> int:
	return main.ai.native.stance(nd) if main.ai != null else 0

func _active_actors() -> Array:
	var out := ["player"]
	for sid in _active:
		if _active[sid] in ["NPC", "Creature"]:
			out.append(_alias(sid))
	return out

func _inv_list(owner: String, tname) -> Array:
	# kolejność ContainerStore: typami (mLists), w typie – kolejność dodania; reszta rozdzielonego stosu na końcu typu
	var by_kind := {}
	var rest := {}
	for e in _inv_items(owner):
		var id := String(e.id)
		var it: Dictionary = _inv().item(id)
		var kind := String(it.get("kind", ""))
		if tname != null and (it.is_empty() or KIND_TYPE.get(kind, "") != String(tname)):
			continue
		var tok := MWInventory.token_of(e)
		if not by_kind.has(kind):
			by_kind[kind] = []
			rest[kind] = []
		by_kind[kind].append(tok if inv_alias.has(tok) else "inv|%s|%s" % [owner, tok])
		var n := int(e.count)
		var k := mini(_worn_single(owner, id), n) if n > 1 else 0
		for j in range(2, k + 1):
			rest[kind].append("inv|%s|%s|e%d" % [owner, tok, j])
		if k > 0 and n > k:
			rest[kind].append("inv|%s|%s|r" % [owner, tok])
		if k == 0 and e.has("parts"):
			for j in range(2, MWInventory.stacks_of(e).size() + 1):
				rest[kind].append("inv|%s|%s|s%d" % [owner, tok, j])
	var out := []
	for kind in MWInventory.TYPE_ORDER + [""]:
		out.append_array(by_kind.get(kind, []))
		out.append_array(rest.get(kind, []))
	# ContainerStoreIterator pomija obiekty z liczbą 0 (remove przed wykonaniem opóźnionej akcji)
	return out.filter(func(x): return int(pending_counts.get(_resolve_arg(x), 1)) != 0) if not pending_counts.is_empty() else out

func _inv_count(owner: String, rec_id: String) -> int:
	var n := 0
	for e in _inv_items(owner):
		if String(e.id) == rec_id or _inv().base_id(String(e.id)) == rec_id:
			n += int(e.count)
	return n

func _stack_count(owner: String, id: String) -> int:
	for e in _inv_items(owner):
		if String(e.id) == id:
			return int(e.count)
	return 0

func _inv_find(owner: String, rec_id: String):
	for e in _inv_items(owner):
		if String(e.id) == rec_id or _inv().base_id(String(e.id)) == rec_id:
			return inv_sid(owner, String(e.id))
	return null

func _equipment(sid: String) -> Dictionary:
	var f := _fighter(sid)
	if f.is_empty() or main.combat == null:
		return {}
	var eq: Dictionary = main.combat.equipment(f)
	var out := {}
	var seen := {}
	var same: Array = _inv().same_slots(sid)
	for s in eq:
		var id := String(eq[s].id)
		if same.has(str(s)):
			out[int(s)] = inv_sid(sid, id)
			continue
		seen[id] = int(seen.get(id, 0)) + 1
		out[int(s)] = inv_sid(sid, id)
		if int(seen[id]) > 1 and not _stays_stacked(eq[s]):
			for e in _inv_items(sid):
				if String(e.id) == id:
					out[int(s)] = "inv|%s|%s|e%d" % [sid, MWInventory.token_of(e), int(seen[id])]
	return out

## actor.cpp setEquipment: każdy slot – przedmiot z inwentarza (obiekt albo recordId), sloty bez wpisu zdjęte;
## przedmiot, który nie pasuje do slotu, idzie do pierwszego wolnego dozwolonego; brak w inwentarzu – ostrzeżenie.
func _set_equipment(sid: String, eqp_list: Array) -> void:
	var eqp := {}
	for e in eqp_list:
		eqp[int(e.slot)] = e
	var f := _fighter(sid)
	if f.is_empty():
		return
	var items := _inv_items(sid)
	var have := {}
	for e in items:
		have[String(e.id)] = int(e.count)
	var used := {}
	var result := {}
	var same := []
	var keys := eqp.keys()
	keys.sort()
	var any_slot := []
	for k in keys:
		var slot := int(k)
		if slot >= SLOTS:
			any_slot.append(eqp[k])
	for slot in SLOTS:
		if not eqp.has(slot) and not eqp.has(str(slot)):
			result.erase(slot)        # unequipSlot także przedmiotu przełożonego tu z wcześniejszego, niepasującego slotu
			continue
		var v: Dictionary = eqp.get(slot, eqp.get(str(slot)))
		var res := _try_equip(slot, v, have, used, result, sid)
		if res:
			used[slot] = true
	for v in any_slot:
		_try_equip(-1, v, have, used, result, sid)
	var refs := {}                             # obiekt Lua → pierwszy slot
	var rs := result.keys()
	rs.sort()
	for s in rs:
		var v: Dictionary = eqp.get(s, eqp.get(str(s), {}))
		var o := String(v.get("obj", ""))
		var key := String(result[s]) + ("|" + inv_part(o) if inv_part(o) != "" else "")
		if refs.has(key) and not _stays_stacked(_inv().item(String(result[s]))):
			same.append(str(s))
		refs[key] = s
	if sid == "player":
		var ps: Dictionary = main.player_stats()
		var eq := {}
		for s in result:
			eq[str(s)] = {"id": result[s]}
			if str(s) in same:
				eq[str(s)]["same"] = true
		ps["equipment"] = eq
		_inv().sync_stacks("player")
		return
	var st: Dictionary = main.combat._actor_state(f)
	var set := {}
	for s in result:
		set[str(s)] = result[s]
	st["equip_set"] = set
	if same.is_empty():
		st.erase("equip_same")
	else:
		st["equip_same"] = same
	st.erase("equip_override")
	_inv().sync_stacks(sid)

func _try_equip(slot: int, v: Dictionary, have: Dictionary, used: Dictionary, result: Dictionary, sid: String) -> bool:
	var item_id := ""
	if v.has("obj"):
		var o := String(v.obj)
		if not o.begins_with("inv|%s|" % sid) or int(have.get(o.get_slice("|", 2), 0)) <= 0:
			log_lines.append("[W] Object" + o + " is not in inventory")
			return false
		item_id = o.get_slice("|", 2)
	else:
		var rid := String(v.rec).to_lower()
		for id in have:
			if (id == rid or _inv().base_id(id) == rid) and int(have[id]) > 0:
				item_id = id
				break
		if item_id == "":
			log_lines.append("[W] There is no object with recordId='" + String(v.rec) + "' in inventory")
			return false
	var allowed: Array = main.item_slots(item_id)        # Class::getEquipmentSlots (armor/clothing/weapon/light.cpp)
	var target := slot
	var ok := slot in allowed
	if not ok:
		target = -1
		for s in allowed:
			if not used.has(s):
				target = s
				break
		if target < 0:
			log_lines.append("[W] No suitable slot for " + item_id)
			return false
	result[target] = item_id
	return ok

func _npc_factions(sid: String) -> Array:
	if sid == "player":
		return main.dialogue.member_factions().keys() if main.dialogue != null else []
	var rec := _owner_rec(sid)
	var fac := String(rec.get("faction", "")).to_lower()
	return [fac] if fac != "" else []

## npc.cpp getFactionRank: gracz – ranga w każdej swojej frakcji, NPC – tylko frakcja główna (ranga z rekordu
## albo zmieniona RaiseRank/LowerRank); -1 → brak (warstwa Lua zamienia na indeks Lua lub 0).
func _npc_faction_rank(sid: String, fac: String):
	if sid == "player":
		if main.dialogue == null:
			return null
		var r: int = main.dialogue.player_rank(fac)
		return r if r >= 0 else null
	var rec := _owner_rec(sid)
	if String(rec.get("faction", "")).to_lower() != fac:
		return null
	if main.dialogue != null:
		var a := {"sid": sid, "base": _base_of(sid), "npc": true, "rec": rec}
		return int(main.dialogue.faction_rank_of(a))
	return int(rec.get("rank", 0))

func _gmst(id: String):
	if ext != null:
		return ext.gmst_value(id)
	var r := _record("gmst", id.to_lower())
	if r.is_empty():
		return null
	match String(r.get("type", "")):
		"float": return float(r.value)
		"int", "short", "long": return int(r.value)
	return r.get("value")

func _record_ids(tname: String) -> Array:
	var file: String = TYPE_RECORD_FILE.get(tname, "")
	var r = _records()
	if file == "" or r == null:
		return []
	var ids: Array = r._all(file).keys()
	# ESMStore: rekord gracza jest też w części dynamicznej magazynu NPC (World::setupPlayer → insert), więc
	# Store<NPC> zwraca „player” dwa razy – raz z danych, raz kopię gracza
	if tname == "NPC" and _player_set and ids.has("player"):
		ids.append("player")
	# rekordy utworzone w grze (część dynamiczna magazynu, po kopii gracza – kolejność wstawiania)
	if (file == "npc" or file == "creature") and main.get("state") != null and main.state.created.get(file) is Dictionary:
		for cid in main.state.created[file]:
			ids.append(String(cid))
	return ids

func _levc_list(id: String) -> Dictionary:
	if main.get("builder") == null or main.builder == null:
		return {}
	return main.builder.actors.record("leveledcreature", id.to_lower())

## types/levelledlist.cpp: ESM3_CreatureLevelledList (chanceNone 0–1, calculateFromAllLevels = flaga AllLevels).
func _levc_record(id: String):
	var r := _levc_list(id)
	if r.is_empty():
		return null
	var items := []
	for it in r.get("items", []):
		items.append({"id": String(it.get("id", "")).to_lower(), "level": int(it.get("level", 0))})
	return {"id": id.to_lower(), "chanceNone": clampf(int(r.get("chance_none", 0)) / 100.0, 0.0, 1.0),
		"calculateFromAllLevels": (int(r.get("flags", 0)) & 1) != 0, "creatures": items}

var prng := RandomNumberGenerator.new()    # World::getPrng (getRandomId)

## mwmechanics/levelledlist.cpp getLevelledItem (dosłownie): szansa „brak” (roll0to99), najwyższy poziom ≤ poziomu,
## kandydaci (AllLevels: dla stworzeń bit 0x01, dla przedmiotów 0x02), rollDice, nieistniejący rekord → "",
## zagnieżdżona lista → rekurencja z tym samym poziomem.
func levelled_item(list: Dictionary, creature: bool, level: int, depth := 0) -> String:
	if depth > 32 or list.is_empty():
		return ""
	if prng.randi_range(0, 99) < int(list.get("chance_none", 0)):
		return ""
	var items: Array = list.get("items", [])
	var highest := 0
	for it in items:
		var lv := int(it.get("level", 0))
		if lv > highest and lv <= level:
			highest = lv
	var all_levels := (int(list.get("flags", 0)) & (1 if creature else 2)) != 0
	var cand := []
	for it in items:
		var lv := int(it.get("level", 0))
		if level >= lv and (all_levels or lv == highest):
			cand.append(String(it.get("id", "")).to_lower())
	if cand.is_empty():
		return ""
	var pick: String = cand[prng.randi_range(0, cand.size() - 1)]
	var file := "leveledcreature" if creature else "leveleditem"
	var nested: Dictionary = main.builder.actors.record(file, pick) if creature else (_records().record(file, pick) if _records() != null else {})
	if not nested.is_empty():
		return levelled_item(nested, creature, level, depth + 1)
	if not _record_exists(pick):
		push_warning("Warning: ignoring nonexistent item %s in levelled list %s" % [pick, String(list.get("id", ""))])
		return ""
	return pick

## ESMStore::find – rekord dowolnego typu o tym id (obiekty konwersji, rekordy świata, stworzenia/NPC).
func _record_exists(id: String) -> bool:
	if not main.db.get_object(id).is_empty():
		return true
	if main.get("builder") != null and main.builder != null:
		for f in ["creature", "npc", "leveledcreature"]:
			if not main.builder.actors.record(f, id).is_empty():
				return true
	for f in TYPE_RECORD_FILE.values():
		if not _record(f, id).is_empty():
			return true
	return false

## RefId::deserializeText dla zwykłego tekstu: StringRefId::deserializeExisting – identyfikator znany silnikowi
## (wczytany z danych), inaczej pusty. Przybliżenie zbioru identyfikatorów: rekordy i obiekty danych.
func known_ref_id(id: String) -> bool:
	var k := id.to_lower()
	if k == "" or _record_exists(k):
		return k != ""
	for f in ["script", "spell", "enchantment", "sound", "class", "race", "faction", "birthsign", "region", "global",
			"skill", "magiceffect", "bodypart", "leveleditem"]:
		if not _record(f, k).is_empty():
			return true
	if ext != null and ext._weather_wm() != null and ext._weather_wm().index_of_record(k) >= 0:
		return true                              # pogody są od 0.52 zwykłymi rekordami („Rain” = dźwięk „rain”)
	return main.get("dialogue") != null and main.dialogue != null and main.dialogue._load().has(k)

## Rekord w układzie pól OpenMW (types/<typ>.cpp – record()).
func _record_lua(tname: String, id: String):
	var file: String = TYPE_RECORD_FILE.get(tname, "")
	if file == "":
		return null
	var r := _record(file, id)
	if r.is_empty():
		return null
	return _record_lua_raw(tname, id, r)

## ESM::NPC::Services (loadnpc.hpp) – kolejność MWLua::ServiceNames (servicesoffered.hpp)
const SERVICE_NAMES := [[0x00800, "Spells"], [0x08000, "Spellmaking"], [0x10000, "Enchanting"], [0x04000, "Training"],
	[0x20000, "Repair"], [0x027ff, "Barter"], [0x00001, "Weapon"], [0x00002, "Armor"], [0x00004, "Clothing"],
	[0x00008, "Books"], [0x00010, "Ingredients"], [0x00020, "Picks"], [0x00040, "Probes"], [0x00080, "Lights"],
	[0x00100, "Apparatus"], [0x00200, "RepairItem"], [0x00400, "Misc"], [0x02000, "Potions"], [0x01000, "MagicItems"]]

## Rekord w układzie pól OpenMW z rekordu portu (także szkic createRecordDraft – id pusty albo szablonu).
func _record_lua_raw(tname: String, id: String, r: Dictionary):
	var o := {"id": id, "name": String(r.get("name", "")), "mwscript": String(r.get("script", "")).to_lower() \
		if r.get("script", "") != "" else null}
	if r.has("model"):
		o["model"] = "meshes/" + String(r.model).replace("\\", "/").to_lower()
	if r.has("icon"):
		o["icon"] = "icons/" + String(r.icon).replace("\\", "/").to_lower()
	if r.has("weight"):
		o["weight"] = float(r.weight)
	if r.has("value"):
		o["value"] = int(r.value)
	if r.has("enchant"):
		o["enchant"] = String(r.enchant).to_lower() if r.enchant != "" else null
	if r.has("enchant_capacity"):
		o["enchantCapacity"] = float(r.enchant_capacity) * 0.1
	match tname:
		"Armor":
			o["type"] = int(r.get("armor_type", 0))
			o["health"] = int(r.get("health", 0))
			o["baseArmor"] = int(r.get("armor", 0))
		"Clothing":
			o["type"] = int(r.get("clothing_type", 0))
		"Weapon":
			o["type"] = int(r.get("weapon_type", r.get("type", 0)))
			o["health"] = int(r.get("health", 0))
		"NPC":
			o["isAutocalc"] = bool(r.get("autocalc_flag", false))   # ESM::NPC::Autocalc (flaga, nie układ NPDT)
			o["race"] = String(r.get("race", "")).to_lower()
			o["class"] = String(r.get("class", "")).to_lower()
			o["hair"] = String(r.get("hair", "")).to_lower()
			o["head"] = String(r.get("head", "")).to_lower()
			o["isMale"] = not bool(r.get("female", false))
			o["baseDisposition"] = int(r.get("disposition", 0))
			o["baseGold"] = int(r.get("gold", 0))
			o["isEssential"] = bool(r.get("essential", false))
			o["isRespawning"] = bool(r.get("respawn", false))
			o["primaryFaction"] = String(r.get("faction", "")).to_lower() if r.get("faction", "") != "" else null
			o["primaryFactionRank"] = int(r.get("rank", 0)) + 1 if r.get("faction", "") != "" else 0
			o["bloodType"] = int(r.get("blood", 0))            # ESM::NPC::mBloodType
		"Creature":
			o["baseCreature"] = String(r.get("original", "")).to_lower()    # mOriginal.serializeText()
			o["baseGold"] = int(r.get("gold", 0))
			o["type"] = int(r.get("creature_type", 0))
			o["soulValue"] = int(r.get("soul", 0))
			o["isEssential"] = bool(r.get("essential", false))
			o["isRespawning"] = bool(r.get("respawn", false))
			# types/creature.cpp: umiejętności grup, krew, ataki (min, max), flagi ruchu
			o["combatSkill"] = int(r.get("combat", 0))
			o["magicSkill"] = int(r.get("magic", 0))
			o["stealthSkill"] = int(r.get("stealth", 0))
			o["bloodType"] = int(r.get("blood", 0))
			var atk: Array = r.get("attack", [[0, 0], [0, 0], [0, 0]])
			o["attack"] = [int(atk[0][0]), int(atk[0][1]), int(atk[1][0]), int(atk[1][1]), int(atk[2][0]), int(atk[2][1])]
			o["isBiped"] = bool(r.get("bipedal", false))
			o["canFly"] = bool(r.get("flies", false))
			o["canSwim"] = bool(r.get("swims", false))
			o["canWalk"] = bool(r.get("walks", false))
			o["canUseWeapons"] = bool(r.get("weapon_and_shield", false))
	if tname == "NPC" or tname == "Creature":
		# Types::addActorServicesBindings: model (correctMeshPath – także pusty) i cele podróży (DODT/DNAM; Lua
		# buduje travelDestinations z położenia i obrotu)
		if not o.has("model"):
			o["model"] = "meshes/"
		var tr := []
		for t in r.get("travel", []):
			tr.append({"pos": t.get("pos", [0, 0, 0]), "rot": t.get("rot", [0, 0, 0]), "cell": String(t.get("cell", ""))})
		o["_travel"] = tr
		o["_shownId"] = String(r.get("id", id))       # tostring: RefId::toDebugString (pisownia z pliku)
		# addActorServicesBindings: servicesOffered (NPC z flagą Autocalc – usługi klasy), Travel = cele podróży
		var services := int((r.get("ai", {}) as Dictionary).get("services", 0)) if r.get("ai") is Dictionary else 0
		if tname == "NPC" and bool(r.get("autocalc_flag", false)):
			services = int(_record("class", String(r.get("class", "")).to_lower()).get("services", 0))
		var so := {}
		for sn in SERVICE_NAMES:
			so[sn[1]] = (services & int(sn[0])) != 0
		so["Travel"] = not (r.get("travel", []) as Array).is_empty()
		o["servicesOffered"] = so
	return o

## types/npc.cpp tableToNPC / types/creature.cpp tableToCreature: rekord szkicu z szablonu (kopia rekordu) albo
## pustego rekordu (NPC::blank / Creature::blank) i pól tabeli. → {raw, view} albo {error}.
func _actor_draft(tname: String, tpl_id, tpl_raw, f: Dictionary) -> Dictionary:
	var file: String = TYPE_RECORD_FILE[tname]
	var r := {}
	if tpl_raw is Dictionary:
		r = (tpl_raw as Dictionary).duplicate(true)
	elif tpl_id != null and String(tpl_id) != "":
		r = _record(file, String(tpl_id).to_lower()).duplicate(true)
		if r.is_empty() and tname == "NPC" and String(tpl_id) == "player":
			r = _record(file, "player").duplicate(true)
	if r.is_empty():
		if tname == "NPC":
			r = {"id": "", "name": "", "level": 0, "disposition": 0, "reputation": 0, "rank": 0, "gold": 0, "autocalc": false,
				"flags": 0, "blood": 0, "female": false, "essential": false, "respawn": false, "autocalc_flag": false,
				"ai": {"hello": 30, "fight": 30, "flee": 30, "alarm": 0, "services": 0}}
		else:
			r = {"id": "", "name": "", "creature_type": 0, "level": 0, "attributes": [0, 0, 0, 0, 0, 0, 0, 0], "health": 0,
				"magicka": 0, "fatigue": 0, "soul": 0, "combat": 0, "magic": 0, "stealth": 0, "attack": [[0, 0], [0, 0], [0, 0]],
				"gold": 0, "flags": 0, "blood": 0, "bipedal": false, "respawn": false, "weapon_and_shield": false,
				"swims": false, "flies": false, "walks": false, "essential": false, "scale": 1.0,
				"ai": {"hello": 0, "fight": 90, "flee": 20, "alarm": 0, "services": 0}}
	r.erase("source")
	r.erase("persistent")
	if tname == "NPC":
		r["id"] = ""                                       # npc.mId = {}
	var refid := func(v) -> String:
		# RefId::deserializeText: istniejący identyfikator albo pusty
		var t := String(v)
		return t if known_ref_id(t) else ""
	if f.has("name"): r["name"] = String(f.name)
	if f.has("model"): r["model"] = String(f.model)
	if f.has("mwscript"):
		var sc: String = refid.call(f.mwscript)
		if sc == "": r.erase("script")
		else: r["script"] = sc
	if tname == "NPC":
		for k in [["race", "race"], ["class", "class"], ["head", "head"], ["hair", "hair"]]:
			if f.has(k[0]):
				r[k[1]] = refid.call(f[k[0]])
		if f.has("primaryFaction"):
			var fid := String(f.primaryFaction)
			if _record("faction", fid.to_lower()).is_empty():
				return {"error": "Invalid faction '%s' in primaryFaction" % fid}
			r["faction"] = String(_record("faction", fid.to_lower()).get("id", fid))
		for b in [["isMale", "female", 0x01, true], ["isEssential", "essential", 0x02, false],
				["isAutocalc", "autocalc_flag", 0x10, false], ["isRespawning", "respawn", 0x04, false]]:
			if f.has(b[0]):
				var on := bool(f[b[0]]) != bool(b[3])          # isMale: flaga Female odwrotnie
				r[b[1]] = on
				r["flags"] = (int(r.get("flags", 0)) | int(b[2])) if on else (int(r.get("flags", 0)) & ~int(b[2]))
		if f.has("baseDisposition"): r["disposition"] = posmod(int(f.baseDisposition), 256)   # unsigned char
		if f.has("baseGold"): r["gold"] = int(f.baseGold)
		if f.has("bloodType"): r["blood"] = int(f.bloodType)
		if f.has("primaryFactionRank") and String(r.get("faction", "")) != "":
			var fac := _record("faction", String(r.faction).to_lower())
			var rank := int(f.primaryFactionRank) - 1               # LuaUtil::fromLuaIndex
			# getValidRanksCount: rangi z nazwą (do pierwszej pustej)
			var valid := 0
			for rn in fac.get("ranks", []):
				var nm = rn.get("name", "") if rn is Dictionary else rn
				if String(nm) == "":
					break
				valid += 1
			if rank < 0 or rank >= valid:
				return {"error": "primaryFactionRank: Requested rank %d is out of bounds for faction \"%s\"" % [rank, String(fac.get("id", r.faction))]}
			r["rank"] = rank
	else:
		if f.has("baseCreature"): r["original"] = refid.call(f.baseCreature)
		if f.has("soulValue"): r["soul"] = int(f.soulValue)
		if f.has("type"): r["creature_type"] = int(f.type)
		if f.has("baseGold"): r["gold"] = int(f.baseGold)
		if f.has("combatSkill"): r["combat"] = int(f.combatSkill)
		if f.has("magicSkill"): r["magic"] = int(f.magicSkill)
		if f.has("stealthSkill"): r["stealth"] = int(f.stealthSkill)
		if f.get("attack") is Array:
			var atk: Array = (r.get("attack", [[0, 0], [0, 0], [0, 0]]) as Array).duplicate(true)
			var av: Array = f.attack
			for i in 6:
				if i < av.size() and av[i] != null and typeof(av[i]) != TYPE_BOOL:   # false – pole pominięte w tabeli
					atk[i / 2][i % 2] = int(av[i])
			r["attack"] = atk
		for b in [["canFly", "flies", 0x20], ["canSwim", "swims", 0x10], ["canUseWeapons", "weapon_and_shield", 0x04],
				["canWalk", "walks", 0x40], ["isBiped", "bipedal", 0x01], ["isEssential", "essential", 0x80],
				["isRespawning", "respawn", 0x02]]:
			if f.has(b[0]):
				var on2 := bool(f[b[0]])
				r[b[1]] = on2
				r["flags"] = (int(r.get("flags", 0)) | int(b[2])) if on2 else (int(r.get("flags", 0)) & ~int(b[2]))
		if f.has("bloodType"): r["blood"] = int(f.bloodType)
	if f.get("servicesOffered") is Dictionary:
		var flags := 0
		for sn in SERVICE_NAMES:
			var v = f.servicesOffered.get(sn[1])
			if v != null and bool(v):
				flags |= int(sn[0])
		var ai: Dictionary = (r.get("ai", {}) as Dictionary).duplicate()
		ai["services"] = flags
		r["ai"] = ai
	return {"raw": r, "view": _record_lua_raw(tname, String(r.get("id", "")).to_lower(), r)}

func _cell_info(id: String):
	var key := _cell_key(id)
	var c: Dictionary = main.db.find_cell(key)
	if c.is_empty() and not key.begins_with("ext:"):
		return null
	var ext := key.begins_with("ext:")
	var full: Dictionary = main.db.get_cell(key) if not c.is_empty() else {}
	# ESM::Cell::QuasiEx („behave like exterior”) – niebo i pogoda jak na zewnątrz
	var quasi := not ext and bool(full.get("behave_like_exterior", false))
	var o := {"id": id if ext else id.to_lower(), "name": str(c.get("name", "")) if c.get("name") != null else "", "isExterior": ext,
		"isQuasiExterior": quasi, "hasSky": ext or quasi, "hasWater": bool(full.get("has_water", ext)),
		"waterLevel": float(full.get("water_height_m", 0.0)) * MWCoords.UNITS_PER_METER if full.has("water_height_m") else 0.0,
		"region": String(full.region).to_lower() if full.get("region") is String and full.region != "" else null,
		"worldSpaceId": "sys::default" if ext else id.to_lower()}
	if ext:
		var g := key.substr(4).split(",")
		o["gridX"] = int(g[0])
		o["gridY"] = int(g[1])
	else:
		o["gridX"] = 0
		o["gridY"] = 0
	return o

func _cell_objects(id: String, tname) -> Array:
	_rebuild_nodes()
	var key := _cell_key(id)
	var out := []
	for sid in _node_cell:
		if _node_cell[sid] != key or int(pending_counts.get(sid, 1)) == 0:   # LiveCellRef::isDeleted – liczba 0
			continue
		if MWCellBuilder.is_hidden_marker(_base_of(sid)):    # getLiveCellRefType: znacznik – inny typ niż rekord
			continue
		if tname != null and _type_of(sid) != String(tname) and not (String(tname) == "NPC" and _type_of(sid) == "Player"):
			continue
		out.append(_alias(sid))
	for ls in loose:                      # split: kopia w bieżącej komórce, wyłączona – CellStore::forEach też ją obejmuje
		var lo: Dictionary = loose[ls]
		if String(lo.get("cell", "")) == id and not bool(lo.get("deleted", false)) and int(lo.get("count", 1)) != 0 \
				and (tname == null or _type_of(ls) == String(tname)):
			out.append(ls)
	if main.loaded.has(key) and (tname == null or String(tname) == "LevelledCreature"):
		# CreatureLevList zostaje w komórce obok stworzenia, które z niej powstało (w porcie – jedna referencja)
		for r in main.db.get_cell(key).get("refs", []):
			var ls := String(r.get("sid", ""))
			if _node_cell.has(ls) and String(main.db.get_object(String(r.get("base", ""))).get("type", "")) == "LEVC" \
					and _type_of(ls) != "LevelledCreature":
				out.append("lev|" + ls)
	if not main.loaded.has(key):
		for sid in _far_objects(key):
			if tname == null or _type_of(sid) == String(tname):
				out.append(_alias(sid))
	return out

## Obiekty komórki spoza sceny (CellStore::load + forEach): referencje z danych bez usuniętych i przeniesionych gdzie
## indziej, przeniesione do tej komórki i dynamiczne.
func _far_objects(key: String) -> Array:
	var out := []
	if main.db.find_cell(key).is_empty() and not key.begins_with("ext:"):
		return out
	main.far_cells[key] = true
	var refs: Dictionary = main.state.refs
	if not main.db.find_cell(key).is_empty():
		var list: Array = main.db.get_cell(key).get("refs", [])
		for r in list:
			var sid := String(r.get("sid", ""))
			main._base_ref_cache[sid] = [r, key, list]      # odczyty właściwości bez szukania po wszystkich komórkach
			var e: Dictionary = refs.get(sid, {})
			if sid != "" and not MWCellBuilder.is_hidden_marker(String(r.get("base", ""))) and not bool(e.get("deleted", false)) and (not e.has("cell") or String(e.cell) == key):
				out.append(sid)
	for sid in refs:
		var e: Dictionary = refs[sid]
		if String(e.get("cell", "")) == key and not bool(e.get("deleted", false)) and not sid in out:
			out.append(sid)
	for sid in main.state.dynamic:
		if String(main.state.dynamic[sid].get("cell", "")) == key and not bool(refs.get(sid, {}).get("deleted", false)):
			out.append(sid)
	return out.filter(func(x): return int(pending_counts.get(x, 1)) != 0)

## WorldModel::findCell(nazwa): wnętrze, potem pierwsza komórka zewnętrzna o tej nazwie – własnej, regionu albo
## sDefaultCellname; null – brak.
func _cell_by_name(nm: String) -> Variant:
	if not main.db.find_cell("int:" + nm.to_lower()).is_empty():
		return nm.to_lower()
	var want := nm.to_lower()
	var def := String(_record("gmst", "sdefaultcellname").get("value", "Wilderness"))
	for c in main.db.cell_index():
		if bool(c.get("interior", false)):
			continue
		var name := String(c.name) if c.get("name") != null else ""
		if name == "":
			var reg = c.get("region") if c.has("region") else main.db.get_cell(String(c.key)).get("region")
			if reg is String and reg != "":
				var regs: Dictionary = main.envr.regions if main.get("envr") != null and main.envr != null else {}
				var rr: Dictionary = regs.get(reg, regs.get(String(reg).to_lower(), {}))
				name = String(rr.get("name", "")) if String(rr.get("name", "")) != "" else reg
		if name == "":
			name = def
		if name.to_lower() == want:
			return _cell_id(String(c.key))
	if want == def.to_lower() and not created_ext.is_empty():
		return _cell_id(String(created_ext.keys()[0]))
	return null

var created_ext := {}              # klucze komórek zewnętrznych utworzonych przez world.getExteriorCell

## nearbybindings.cpp: listy aktywnych obiektów (ObjectLists – obiekty w aktywnych komórkach).
static var NEARBY_TYPES := {"actors": {"NPC": true, "Creature": true}, "doors": {"Door": true},
	"containers": {"Container": true}, "activators": {"Activator": true},
	"items": KIND_TYPE.values().reduce(func(d, t): d[t] = true; return d, {})}

func _nearby(kind: String) -> Array:
	var out := []
	if kind == "players":
		return ["player"]
	if kind == "actors":
		out.append("player")
	# typ zapamiętany przy dodaniu do sceny – wyznaczanie go z rekordów dla każdego obiektu kosztowało ok. 3 ms na listę
	var want: Dictionary = NEARBY_TYPES.get(kind, {})
	for sid in _active:
		if want.has(_active[sid]):
			out.append(_alias(sid))
	return out


# --- Misc::ResourceHelpers::correctResourcePath (correctTexturePath, correctIconPath, correctBookartPath) --------

var _vfs_images = null                   # spis obrazów VFS z konwersji (world/vfs_images.json) – zbiór nazw

func _image_index() -> Dictionary:
	if _vfs_images == null:
		_vfs_images = {}
		var db = main.get("db") if main != null else null
		var lst = MWWorldDB._read_json(db.wpath("vfs_images.json")) if db != null else null
		if lst is Array:
			for k in lst:
				_vfs_images[String(k)] = true
	return _vfs_images

## VFS::Path::normalizeFilename: małe litery, „/”, bez powtórzonych i początkowych separatorów.
static func normalize_vfs(p: String) -> String:
	p = p.replace("\\", "/").to_lower()
	while p.contains("//"):
		p = p.replace("//", "/")
	return p.lstrip("/")

static func _find_directory(path: String, dir: String) -> int:
	var offset := 0
	while offset < path.length():
		var pos := path.find(dir, offset)
		if pos < 0 or pos + dir.length() >= path.length():
			return -1
		if (pos == 0 or path[pos - 1] == "/") and path[pos + dir.length()] == "/":
			return pos
		offset = pos + dir.length()
	return -1

static func _join(dir: String, p: String) -> String:
	return dir + "/" + p

static func _filename(p: String) -> String:
	var i := p.rfind("/")
	return p if i < 0 else p.substr(i + 1)

## Normalized::changeExtension: rozszerzenie po ostatniej kropce w nazwie pliku (bez – brak zmiany).
static func _change_ext(p: String, ext: String) -> String:
	var i := p.rfind(".")
	if i < 0 or p.rfind("/") > i:
		return ""
	return p.substr(0, i + 1) + ext

## correctResourcePath(topLevelDirectories, resPath, vfs, "dds"): katalog najwyższego poziomu, .dds, gdy istnieje,
## inaczej oryginalne rozszerzenie, plik w katalogu najwyższego poziomu; bez spisu obrazów (stara konwersja) –
## ścieżka z .dds jak przy braku pliku.
func correct_resource_path(dirs, res: String) -> String:
	var tops: Array = dirs if dirs is Array else [String(dirs)]
	var path := normalize_vfs(res)
	var corrected := ""
	var prefixed := true
	for d in tops:
		var pos := _find_directory(path, String(d))
		if pos >= 0:
			corrected = path.substr(pos)
			prefixed = false
			break
	if prefixed:
		corrected = _join(String(tops[0]), path)
	var orig := corrected
	var changed := _change_ext(corrected, "dds")
	if changed != "":
		corrected = changed
	var idx := _image_index()
	if idx.has(corrected):
		return corrected
	if changed != "" and idx.has(orig):
		return orig
	var fb := _join(String(tops[0]), _filename(corrected))
	if idx.has(fb):
		return fb
	if changed != "":
		var fb2 := _join(String(tops[0]), _filename(orig))
		if idx.has(fb2):
			return fb2
	return corrected
