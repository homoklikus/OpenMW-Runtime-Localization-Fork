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
	"ACTI": "Activator", "STAT": "Static"}
const KIND_TYPE := {"weapon": "Weapon", "armor": "Armor", "clothing": "Clothing", "book": "Book",
	"misc": "Miscellaneous", "apparatus": "Apparatus", "lockpick": "Lockpick", "probe": "Probe", "repair": "Repair",
	"light": "Light", "potion": "Potion", "ingredient": "Ingredient"}
const TYPE_RECORD_FILE := {"NPC": "npc", "Creature": "creature", "Armor": "armor", "Book": "book",
	"Clothing": "clothing", "Ingredient": "ingredient", "Light": "light", "Miscellaneous": "misc", "Potion": "potion",
	"Weapon": "weapon", "Apparatus": "apparatus", "Lockpick": "lockpick", "Probe": "probe", "Repair": "repair",
	"Container": "container", "Door": "door", "Activator": "activator", "Static": "static"}
const SLOTS := 19                  # MWWorld::InventoryStore::Slots

var main
var runtime = null                 # MWLuaRuntime
var enabled := false
var sim_time := 0.0                # DateTimeManager::mSimulationTime (zapis gry)
var sim_time_scale := 1.0
var paused_tags := {}
var _nodes := {}                   # sid → węzeł referencji (wczytane komórki)
var _node_cell := {}               # sid → klucz komórki
var _active := {}                  # sid → true: obiekty zgłoszone jako dodane do sceny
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
func setup(data_dirs: PackedStringArray, omwscripts: PackedStringArray, settings := {}, builtin := false) -> bool:
	if not available():
		return false
	runtime = ClassDB.instantiate("MWLuaRuntime")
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
	ext = preload("res://scripts/mw/mw_lua_host_ext.gd").new(self)
	ext.lua_ui_modes = builtin_scripts.has("scripts/omw/ui.lua")
	ui_renderer = preload("res://scripts/mw/mw_lua_ui.gd").new()
	ui_renderer.name = "LuaUI"
	ui_renderer.host = self
	ui_renderer.data_dirs = dirs
	ext.ui = ui_renderer
	if main is Node:
		(main as Node).add_child(ui_renderer)
	enabled = runtime.setup_game(root.path_join("lua/lua_libs"), root.path_join("mwlua"), dirs, texts, self, st)
	_flush_log()
	return enabled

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

## MWGui → LuaManager::uiModeChanged (po każdej zmianie stosu trybów GUI)
func on_ui_mode_changed(arg_sid := "") -> void:
	if enabled:
		runtime.set_main_menu(ext.mode_stack().has("MainMenu"))
		runtime.ui_mode_changed(arg_sid)
		_flush_log()

## Class::skillUsageSucceeded → LuaManager::skillUse (I.SkillProgression.skillUsed w skrypcie gracza)
func skill_used(actor: String, skill_id: String, use_type: int, scale: float) -> void:
	runtime.skill_used(actor, skill_id, use_type, scale)

## książka, trener, więzienie → LuaManager::skillLevelUp
func skill_level_up(actor: String, skill_id: String, source: String) -> void:
	runtime.skill_level_up(actor, skill_id, source)

func jail_time_served(actor: String, days: int) -> void:
	runtime.jail_time_served(actor, days)

## LuaManager::actorDied: zdarzenie lokalne „Died”
func actor_died(sid: String) -> void:
	if enabled:
		runtime.actor_died(sid)

## LuaManager::savePermanentStorage (OMW::Engine przy wyjściu)
func save_permanent_storage() -> void:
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
	_dirty = true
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
	var now := {}
	for sid in _nodes:
		var n: Node = _nodes[sid]
		if n.get_meta("mw_disabled", false) or n.get_meta("mw_marker", false):
			continue
		if _type_of_base(String(n.get_meta("mw_base", ""))) == "":
			continue
		now[sid] = true
	for sid in _active.keys():
		if not now.has(sid):
			_active.erase(sid)
			runtime.object_removed(sid)
	for sid in now:
		if not _active.has(sid):
			_active[sid] = true
			var base := String(_nodes[sid].get_meta("mw_base", "")).to_lower()
			runtime.object_added(sid, _type_of_base(base), base)

func mark_dirty() -> void:
	_dirty = true

func _rebuild_nodes() -> void:
	if not _dirty:
		return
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

func frame_begin() -> void:
	if enabled:
		runtime.synchronized_update()
		_flush_log()

func frame_end(dt: float, paused: bool) -> void:
	if ext != null and ext.postprocessing != null:
		ext.postprocessing.update_frame(dt)
	if not enabled:
		return
	if ext != null:
		ext.mouse_move = Vector2.ZERO
	sync_scene()
	# dt z _process jest już przeskalowane przez Engine.time_scale (skala czasu symulacji)
	if not paused:
		sim_time += dt
	runtime.update_frame(dt, paused, sim_time, game_time())
	_flush_log()

func game_time() -> float:
	if main.scripts == null:
		return 0.0
	return (float(main.scripts.get_global("dayspassed")) * 24.0 + float(main.scripts.get_global("gamehour"))) * 3600.0

func on_activated(sid: String, actor: String) -> void:
	if enabled and not sid.is_empty():
		runtime.object_activated(sid, actor)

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
	# LuaManager::readRecord przed World::setupPlayer: kontener gracza z zapisu, potem setupPlayer (bez autostartu)
	runtime.load(_b64_to_bytes(d.get("scripts", {})))
	_ensure_player()
	runtime.game_loaded()
	_flush_log()

static func _bytes_to_b64(v):
	if v is PackedByteArray:
		return {"__b64": Marshalls.raw_to_base64(v)}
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
			return Marshalls.base64_to_raw(String(v["__b64"]))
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
	return _record(TYPE_RECORD_FILE[t], base)

func _base_of(sid: String) -> String:
	if sid == "player":
		return "player"
	if sid.begins_with("lua#"):
		return String(loose.get(sid, {}).get("base", ""))
	if sid.begins_with("inv|"):
		return main.interaction.inventory.base_id(sid.get_slice("|", 2))
	_rebuild_nodes()
	var n = _nodes.get(sid)
	if n != null and is_instance_valid(n):
		return String(n.get_meta("mw_base", "")).to_lower()
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
	if not r.is_empty():
		return String(r.get("base", "")).to_lower()
	var dy: Dictionary = main.state.dynamic.get(sid, {})
	return String(dy.get("base", "")).to_lower()

func _type_of(sid: String) -> String:
	if sid == "player":
		return "Player"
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
	return main.fighter_by_sid(sid)

func _inv_items(owner: String) -> Array:
	var inv = _inv()
	if inv == null:
		return []
	if owner == "player":
		return main.state.inventory("player")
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

func lua_call(op: String, args: Array) -> Variant:
	match op:
		"obj.info": return _obj_info(String(args[0]))
		"obj.exists": return not _obj_info(String(args[0])) == null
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
			_move_into(String(args[0]), String(args[1]), int(args[2]))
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
			var k := "int:" + nm.to_lower()
			return nm.to_lower() if not main.db.find_cell(k).is_empty() else null
		"cell.all":
			return main.db.cell_index().map(func(c): return _cell_id(String(c["key"])))
		"actor.stance":
			# CreatureStats::getDrawState: 0 Nothing, 1 Weapon, 2 Spell
			if String(args[0]) == "player":
				return 2 if main.magic_ready else (1 if main.weapon_drawn else 0)
			var fs := _fighter(String(args[0]))
			if fs.is_empty():
				return _err("Actor expected")
			# NPC/stworzenie z warstwą broni (MWWeaponAnim – CharacterController): stan dobycia jak getDrawState
			var nd = _nodes.get(String(args[0]))
			if nd != null and nd.has_meta("mw_weapon_anim"):
				var wa = nd.get_meta("mw_weapon_anim")
				if int(wa.weapon_type) != -1 and int(wa.state) != 0 and int(wa.state) != 6:   # dobyta (nie NONE/UNEQUIPPING)
					return 2 if int(wa.weapon_type) == -2 else 1
			return main.ai.draw_state(nd) if nd != null and main.ai != null else 0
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
			return not fd2.is_empty() and bool(main.combat._actor_state(fd2).get("has_died", false))
		"actor.canMove":
			# Class::getMaxSpeed > 0: martwy, sparaliżowany albo powalony – 0
			var fc := _fighter(String(args[0]))
			if fc.is_empty():
				return false
			if bool(main.combat.is_dead(fc)):
				return false
			return main.magic == null or float(main.magic.magnitude_of(fc, 45)) <= 0.0      # Paralyze
		"door.isTeleport":
			_rebuild_nodes()
			var dn = _nodes.get(String(args[0]))
			return dn != null and not (MWTravel.door_destination(dn) as Dictionary).is_empty()
		"lockable.isLocked":
			_rebuild_nodes()
			var ln = _nodes.get(String(args[0]))
			return ln != null and main.interaction.is_locked(ln)
		"lockable.lockLevel":
			_rebuild_nodes()
			var ln2 = _nodes.get(String(args[0]))
			return absi(main.interaction.lock_level(ln2)) if ln2 != null else 0   # std::abs(getLockLevel())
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
		"obj.activateBy":
			_activate_by(String(args[0]), String(args[1]))
			return null
		"world.createObject": return _create_object(String(args[0]), int(args[1]))
		"world.activeActors": return _active_actors()
		"inv.items": return _inv_list(String(args[0]), args[1] if args.size() > 1 else null)
		"inv.countOf": return _inv_count(String(args[0]), String(args[1]))
		"inv.find": return _inv_find(String(args[0]), String(args[1]))
		"inv.findAll":
			var f = _inv_find(String(args[0]), String(args[1]))
			return [f] if f != null else []
		"inv.isResolved": return true
		"inv.resolve": return null
		"actor.equipment": return _equipment(String(args[0]))
		"actor.hasEquipped": return String(args[1]) in (_equipment(String(args[0])) as Dictionary).values()
		"actor.setEquipment":
			_set_equipment(String(args[0]), args[1])
			return null
		"actor.isDead":
			var fd := _fighter(String(args[0]))
			return not fd.is_empty() and bool(main.combat.is_dead(fd))
		"npc.factions": return _npc_factions(String(args[0]))
		"npc.isWerewolf":
			# NpcStats::isWerewolf
			if String(args[0]) == "player":
				return bool(main.player_stats().get("werewolf", false))
			return bool(_owner_rec(String(args[0])).get("werewolf", false))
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
		"levc.randomId":
			var lst := _levc_list(String(args[0]))
			return levelled_item(lst, true, int(args[1])) if not lst.is_empty() else ""
		"cell.info": return _cell_info(String(args[0]))
		"cell.byName", "cell.byId":
			var k := _cell_key(String(args[0]))
			return String(args[0]).to_lower() if not main.db.find_cell(k).is_empty() and not k.begins_with("ext:") \
				else (String(args[0]) if not main.db.find_cell(k).is_empty() else null)
		"cell.exterior": return "Esm3ExteriorCell:%d:%d" % [int(args[0]), int(args[1])]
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
		"mwscript.hasGlobal": return main.scripts != null and (main.state.globals.has(String(args[0]).to_lower()) \
				or not _record("global", String(args[0]).to_lower()).is_empty())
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
		return _inv_count(sid.get_slice("|", 1), sid.get_slice("|", 2)) <= 0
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
		return i
	if sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		var c := _inv_count(owner, sid.get_slice("|", 2))
		i.count = int(pending_counts.get(sid, c))
		i["parent"] = owner
		i["deleted"] = c <= 0
		return i
	_rebuild_nodes()
	i["contentFile"] = sid.get_slice("#", 0).to_lower() if sid.contains("#") and not sid.begins_with("dyn#") else null
	var n = _nodes.get(sid)
	var base_count := 1
	var r: Dictionary = main.base_ref(sid) if main.has_method("base_ref") else {}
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
		i.scale = float(mw.get("scale", 1.0))
		i["cell"] = _cell_id(String(_node_cell.get(sid, "")))
	if r.has("mw"):
		i["startingPosition"] = r.mw.pos
		i["startingRotation"] = r.mw.rot
	i.enabled = main.state.is_enabled(sid)
	i.count = int(pending_counts.get(sid, main.state.ref_count_of(sid, base_count)))
	i["deleted"] = bool(main.state.refs.get(sid, {}).get("deleted", false))
	return i

func _set_count(sid: String, count: int) -> void:
	pending_counts[sid] = count

## Opóźniona część removeFn: przywrócenie liczby i usunięcie (ContainerStore::remove(…, false) albo
## World::disable + deleteObject). Usunięcie założonego przedmiotu zdejmuje go (InventoryStore::remove).
func _remove_apply(sid: String, n: int) -> void:
	pending_counts.erase(sid)
	if sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		var id := sid.get_slice("|", 2)
		_freeze_equipment(owner)
		if owner == "player":
			main.interaction.inventory.remove("player", {}, id, n)
		else:
			main.interaction.inventory.remove(owner, _owner_rec(owner), id, n)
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
	main.state.set_enabled(sid, on)
	_dirty = true

func _move_into(sid: String, dest: String, count: int) -> void:
	pending_counts.erase(sid)
	var id := _base_of(sid) if not sid.begins_with("inv|") else sid.get_slice("|", 2)
	_freeze_equipment(dest)
	if dest == "player":
		main.interaction.inventory.add("player", {}, id, count, false)
	else:
		main.interaction.inventory.add(dest, _owner_rec(dest), id, count, false)
	# stary obiekt: liczba 0 i usunięcie (delayedRemovalFn)
	if sid.begins_with("lua#"):
		loose[sid]["count"] = 0
		loose[sid]["deleted"] = true
	elif sid.begins_with("inv|"):
		var owner := sid.get_slice("|", 1)
		_freeze_equipment(owner)
		main.interaction.inventory.remove(owner, _owner_rec(owner) if owner != "player" else {}, id, count)
	else:
		main.state.delete_ref(sid)
		_dirty = true

func _activate_by(sid: String, actor: String) -> void:
	_rebuild_nodes()
	var n = _nodes.get(sid)
	if n != null and actor == "player":
		main.activate(n)
	elif sid != "":
		runtime.object_activated(sid, actor)

## GameObject:split – nowy obiekt (poza komórkami, jak „draft cell”) z liczbą count tego samego rekordu.
func _split(sid: String, count: int) -> Variant:
	var base: String = _base_of(sid) if not sid.begins_with("inv|") else _inv().base_id(sid.get_slice("|", 2))
	if base == "":
		return _err("Invalid object")
	return _create_object(base, count)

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
			if key.begins_with("int:"):
				main.travel_to_cell(key.substr(4), pos, 0.0 if is_nan(rz) else rz)
			else:
				var t := Transform3D(Basis(Vector3.UP, -deg_to_rad(0.0 if is_nan(rz) else rz)), MWCoords.mw_to_godot(pos))
				main.travel({"cell_key": "", "cell_name": "", "transform": t})
		else:
			main.script_host._move({"sid": "player", "node": main.player}, pos, rz)
		runtime.object_teleported(sid)
		return null
	if sid.begins_with("lua#"):
		var l: Dictionary = loose.get(sid, {})
		if l.is_empty():
			return _err("Invalid object")
		var key2 := _cell_key(cell_id)
		var r3: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array else Vector3.ZERO
		var dsid: String = main.state.add_dynamic(String(l.base), key2, pos, r3, int(l.get("count", 1)))
		l["deleted"] = true
		l["placed"] = dsid
		_dirty = true
		return null
	_rebuild_nodes()
	var cur := String(_node_cell.get(sid, ""))
	if cur != "" and _cell_key(cell_id) != cur and not (cur.begins_with("ext:") and _cell_key(cell_id).begins_with("ext:")):
		log_lines.append("[E] Teleporting objects between cells is not supported in the port: " + sid)
		return null
	var n = _nodes.get(sid)
	var r0: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array \
		else main.script_host._mw_rot({"sid": sid, "node": n})
	main.state.set_ref_mw(sid, pos, r0, main.script_host.ref_scale({"sid": sid, "node": n}))
	if n != null and is_instance_valid(n):
		(n as Node3D).global_position = MWCoords.mw_to_godot(pos)
	runtime.object_teleported(sid)
	return null

## teleport przedmiotu z inwentarza: nowy obiekt w komórce (World::placeObject), stos w kontenerze zmniejszony
## opóźnioną częścią removeFn
func _teleport_from_container(sid: String, cell_id: String, p: Array, rot, count: int) -> Variant:
	var base: String = _inv().base_id(sid.get_slice("|", 2)) if sid.begins_with("inv|") else _base_of(sid)
	var r3: Vector3 = Vector3(float(rot[0]), float(rot[1]), float(rot[2])) if rot is Array else Vector3.ZERO
	main.state.add_dynamic(base, _cell_key(cell_id), Vector3(float(p[0]), float(p[1]), float(p[2])), r3, count)
	_dirty = true
	return null

func _create_object(rec_id: String, count: int) -> Variant:
	var t := _type_of_base(rec_id)
	if t == "" and _inv().item(rec_id).is_empty():
		return _err("Record not found: " + rec_id)
	var sid := "lua#%d" % _next_lua
	_next_lua += 1
	loose[sid] = {"base": rec_id, "count": count, "deleted": false}
	return sid

func _active_actors() -> Array:
	var out := ["player"]
	for sid in _active:
		if _type_of(sid) in ["NPC", "Creature"]:
			out.append(sid)
	return out

func _inv_list(owner: String, tname) -> Array:
	var out := []
	for e in _inv_items(owner):
		var id := String(e.id)
		if tname != null:
			var it: Dictionary = _inv().item(id)
			if it.is_empty() or KIND_TYPE.get(String(it.kind), "") != String(tname):
				continue
		out.append("inv|%s|%s" % [owner, id])
	return out

func _inv_count(owner: String, rec_id: String) -> int:
	var n := 0
	for e in _inv_items(owner):
		if String(e.id) == rec_id or _inv().base_id(String(e.id)) == rec_id:
			n += int(e.count)
	return n

func _inv_find(owner: String, rec_id: String):
	for e in _inv_items(owner):
		if String(e.id) == rec_id or _inv().base_id(String(e.id)) == rec_id:
			return "inv|%s|%s" % [owner, String(e.id)]
	return null

func _equipment(sid: String) -> Dictionary:
	var f := _fighter(sid)
	if f.is_empty() or main.combat == null:
		return {}
	var eq: Dictionary = main.combat.equipment(f)
	var out := {}
	for s in eq:
		out[int(s)] = "inv|%s|%s" % [sid, String(eq[s].id)]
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
	var keys := eqp.keys()
	keys.sort()
	var any_slot := []
	for k in keys:
		var slot := int(k)
		if slot >= SLOTS:
			any_slot.append(eqp[k])
	for slot in SLOTS:
		if not eqp.has(slot) and not eqp.has(str(slot)):
			continue
		var v: Dictionary = eqp.get(slot, eqp.get(str(slot)))
		var res := _try_equip(slot, v, have, used, result, sid)
		if res:
			used[slot] = true
	for v in any_slot:
		_try_equip(-1, v, have, used, result, sid)
	if sid == "player":
		var ps: Dictionary = main.player_stats()
		var eq := {}
		for s in result:
			eq[str(s)] = {"id": result[s]}
		ps["equipment"] = eq
		return
	var st: Dictionary = main.combat._actor_state(f)
	var set := {}
	for s in result:
		set[str(s)] = result[s]
	st["equip_set"] = set
	st.erase("equip_override")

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
		return main.dialogue.player_factions().keys() if main.dialogue != null else []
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
	return r._all(file).keys()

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

## Rekord w układzie pól OpenMW (types/<typ>.cpp – record()).
func _record_lua(tname: String, id: String):
	var file: String = TYPE_RECORD_FILE.get(tname, "")
	if file == "":
		return null
	var r := _record(file, id)
	if r.is_empty():
		return null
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
	return o

func _cell_info(id: String):
	var key := _cell_key(id)
	var c: Dictionary = main.db.find_cell(key)
	if c.is_empty() and not key.begins_with("ext:"):
		return null
	var ext := key.begins_with("ext:")
	var full: Dictionary = main.db.get_cell(key) if not c.is_empty() else {}
	var o := {"id": id if ext else id.to_lower(), "name": str(c.get("name", "")) if c.get("name") != null else "", "isExterior": ext,
		"isQuasiExterior": false, "hasSky": ext, "hasWater": bool(full.get("has_water", ext)),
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
		if _node_cell[sid] != key:
			continue
		if tname != null and _type_of(sid) != String(tname) and not (String(tname) == "NPC" and _type_of(sid) == "Player"):
			continue
		out.append(sid)
	return out

## nearbybindings.cpp: listy aktywnych obiektów (ObjectLists – obiekty w aktywnych komórkach).
func _nearby(kind: String) -> Array:
	var out := []
	if kind == "players":
		return ["player"]
	if kind == "actors":
		out.append("player")
	for sid in _active:
		var t := _type_of(sid)
		match kind:
			"actors":
				if t in ["NPC", "Creature"]:
					out.append(sid)
			"items":
				if KIND_TYPE.values().has(t):
					out.append(sid)
			"doors":
				if t == "Door":
					out.append(sid)
			"containers":
				if t == "Container":
					out.append(sid)
			"activators":
				if t == "Activator":
					out.append(sid)
	return out
