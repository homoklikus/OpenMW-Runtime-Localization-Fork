extends Node3D
const MWGamma := preload("res://scripts/mw/mw_gamma.gd")
const MWLit := preload("res://scripts/mw/mw_lit.gd")
## Gra: strumieniowanie komórek wokół gracza z przekonwertowanych danych.
## Argumenty (po "--"): --data=KATALOG  --project=KATALOG  --cell="Nazwa wnętrza"  --pos=x,y,z (MW)
## Domyślne wartości: ustawienia projektu mwgodot/*.

const AnimLayers := preload("res://scripts/mw/mw_anim_layers.gd")
const ActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")
const SwitchNodes := preload("res://scripts/mw/mw_switch_nodes.gd")     # NightDaySwitch, HerbalismSwitch
var db: MWWorldDB
var models: MWModelCache
var builder: MWCellBuilder
var player: CharacterBody3D
var loaded := {}  # key → Node3D
var radius := 1
var interior := ""
var envr: MWEnvironment
var hud: RichTextLabel
## preload zamiast class_name: gra działa też bez ponownego importu projektu po aktualizacji skryptów
const Loc := preload("res://scripts/mw/mw_localization.gd")
const L10n := preload("res://scripts/mw/mw_l10n.gd")
const Flora := preload("res://scripts/mw/mw_flora.gd")
const StatIds := preload("res://scripts/mw/mw_stat_ids.gd")
const GameStateScript := preload("res://scripts/mw/mw_game_state.gd")
const Events := preload("res://scripts/mw/mw_events.gd")
const MWCursor := preload("res://scripts/mw/mw_cursor.gd")
const MWInput := preload("res://scripts/mw/mw_input.gd")
const InteractionScript := preload("res://scripts/mw/mw_interaction.gd")
const InventoryScript := preload("res://scripts/mw/mw_inventory.gd")
const ItemWindowScript := preload("res://scripts/mw/mw_item_window.gd")
const CharacterScript := preload("res://scripts/mw/mw_character.gd")
const ChargenScript := preload("res://scripts/mw/mw_chargen_window.gd")
const ScriptsVM := preload("res://scripts/mw/mw_scripts.gd")
const ScriptHost := preload("res://scripts/mw/mw_script_host.gd")
const DialogueScript := preload("res://scripts/mw/mw_dialogue.gd")
const DialogueWindowScript := preload("res://scripts/mw/mw_dialogue_window.gd")
const JournalWindowScript := preload("res://scripts/mw/mw_journal_window.gd")
const RestWindowScript := preload("res://scripts/mw/mw_rest_window.gd")
const MagicScript := preload("res://scripts/mw/mw_magic.gd")
const TradeScript := preload("res://scripts/mw/mw_trade.gd")
const TradeWindowScript := preload("res://scripts/mw/mw_trade_window.gd")
const CombatScript := preload("res://scripts/mw/mw_combat.gd")
const EQ := preload("res://scripts/mw/mw_equipment.gd")
const UI := preload("res://scripts/mw/mw_ui.gd")
var events = Events.new()           # szyna zdarzeń (etap 0)
var native_mods = null               # mw_native_mods.gd – natywne mody (eksperyment first-fish)
var interaction = null                # MWInteraction (etap 3)
var item_window = null                # okno pojemnika / ekwipunku
var custom_markers = preload("res://scripts/mw/mw_custom_markers.gd").new(self)   # notatki na mapie (CustomMarkerCollection)
var edit_note = null                  # mw_edit_note.gd – EditNoteDialog
var keyboard_nav = null               # mw_keyboard_nav.gd – KeyboardNavigation
var gamepad = null                    # mw_gamepad.gd – ControllerManager (pad)
var controller_menus = null           # mw_controller_menus.gd – [GUI] controller menus
var look_diag = null                  # mw_look_diag.gd – źródła obrotu kamery (diagnostyka)
var scripts_enabled := true            # ToggleScripts (World::toggleScripts) – skrypty lokalne i globalne
var debug_render = null               # mw_debug_render.gd – ToggleBorders / TogglePathGrid / ToggleCollision*
var fog_of_war := true                 # ToggleFogOfWar (LocalMapBase::mFogOfWarToggled)
var full_help := false                 # ToggleFullHelp (WindowManager::toggleFullHelp) – pełna pomoc w podpowiedziach
var load_diag = null                  # mw_load_diag.gd – klatki wczytania/przejścia (--load-diag)
var console = null                    # mw_console.gd – konsola (MWScript, polecenia tylko konsoli)
var god_mode := false                 # TGM: bez obrażeń i kosztów (zdrowie, kondycja, magia gracza)
var tooltips = null                   # mw_tooltips.gd – ToolTips (podpowiedzi w układzie OpenMW)
var jail_screen = null                # mw_jail_screen.gd – JailScreen (GM_Jail)
var quick_keys = null                 # mw_quick_keys.gd – QuickKeysMenu (F1, klawisze 1–0)
var audio = null                      # MWAudio (etap 3)
var music = null                      # MWMusic (etap 10)
var anim_sounds = null                # etap 10: dźwięki z kluczy animacji (kroki NPC, stworzenia)
var book_window = null                # etap 10: książki i zwoje
var local_map = null                  # etap 10: mapa lokalna (segmenty, mgła wojny)
var map_window = null                 # etap 10: okno mapy (N)
var character = null                  # MWCharacter (etap 4) – statystyki w state.player["character"]
var chargen = null                    # kreator postaci
var scripts = null                    # MWScripts (etap 5)
var script_host = null
var lua_host = null                   # etap 11B: skrypty Lua OpenMW (mw_lua_host.gd + GDExtension mw_lua)
var msgbox = null                     # okno MessageBox z przyciskami
var dialogue = null                   # MWDialogue (etap 6)
var dialogue_window = null
var journal_window = null
var rest_window = null                # etap 7: odpoczynek i awans
var magic = null                      # etap 7: wzory magii (koszty, efekty)
var spell_vfx = null                  # efekty wizualne i dźwięki czarów (mw_spell_vfx.gd)
var combat_diag := false              # --combat-diag: wiersze MWGODOT_COMBAT (ataki stworzeń, strzały NPC, blok, odrzut)
var trade = null                      # etap 7: handel i usługi
var trade_window = null
var service_window = null          # zakup zaklęć, podróże, trening, naprawa u NPC (układy OpenMW)
var repair = null                  # mw_repair.gd – Repair::repair, MerchantRepair
var repair_window = null           # okno naprawy narzędziem (MWGui::Repair)
var alchemy_window = null          # okno alchemii (MWGui::AlchemyWindow)
var combat = null                     # etap 7: walka
var enchanting_window = null          # EnchantingDialog (GM_Enchanting)
var spellcreation_window = null       # SpellCreationDialog (GM_SpellCreation)
var recharge_window = null            # Recharge (GM_Recharge)
var levelup_window = null             # LevelupDialog (GM_Levelup)
var message_boxes = null              # MessageBoxManager (komunikaty i okna z pytaniem)
var gui = preload("res://scripts/mw/mw_gui_modes.gd").new(self)    # stos trybów GUI (WindowManager)
var data_dir := ""                    # katalog przekonwertowanych danych
var navmesh = null                    # siatka nawigacji AI (mw_navmesh.gd)
var doors = null                      # drzwi obrotowe (World::activateDoor/processDoors)
var menu_mode = null                  # etap 10: tryb menu (statystyki, ekwipunek, magia, mapa)
var ai = null                         # etap 8: AI aktorów (mw_ai.gd)
var crime = null                      # etap 8: przestępstwa i strażnicy (mw_crime.gd)
var magic_ready := false              # przygotowana magia (klawisz R) – lewy przycisk rzuca
var state = GameStateScript.new()   # różnice stanu gry względem danych bazowych (zapis gry)
var pause_menu = null                  # menu główne w trybie gry (MainMenu)
var loc  # Loc
var current_region := ""
var settings := {}
var launched_by_launcher := false

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	# te same argumenty z override.cfg ([mwgodot] cli/<nazwa>=…) – start bez wiersza poleceń (np. przez MCP Godota)
	var ps := "mwgodot/cli/" + name
	if ProjectSettings.has_setting(ps):
		return str(ProjectSettings.get_setting(ps))
	return def

## Przełącznik diagnostyczny: `--nazwa` po `--` (argumenty użytkownika) albo przed nim – pole „argumenty
## uruchomienia” launchera trafia do argumentów silnika (launch.game_command).
func flag(name: String) -> bool:
	return not arg(name).is_empty() or OS.get_cmdline_user_args().has("--" + name) \
		or OS.get_cmdline_args().has("--" + name)

func _ready() -> void:
	preload("res://scripts/mw/mw_weather.gd").set_content({})
	LoadProf.on = arg("load-prof", "0") != "0"
	_audio_record_start(arg("audio-record"))
	_phys_steps_fixed = clampi(int(arg("physics-max-steps", "0")), 0, 10)    # 0 – jak OpenMW (calculateStepConfig)
	ActorVisual.anim_cache = arg("anim-cache", "1") != "0"     # biblioteki animacji z user://anim_cache
	MWInput.register_defaults()
	if not arg("bindings").is_empty():
		MWInput.bindings_path = arg("bindings")
	MWInput.load_bindings()                  # przypisania z okna opcji (input_bindings.json)
	preload("res://scripts/mw/mw_gamepad.gd").register_defaults()   # loadControllerDefaults
	var mk := preload("res://scripts/mw/mw_menu_key.gd").new()
	var pump := preload("res://scripts/mw/mw_script_pump.gd").new()
	pump.name = "ScriptPump"
	pump.main = self
	add_child(pump)
	mk.name = "MenuKey"
	mk.main = self
	add_child(mk)
	var data := arg("data", ProjectSettings.get_setting("mwgodot/data_root", "user://mwdata"))
	data_dir = data
	var base := arg("base")
	if not base.is_empty():
		MWModelCache.base_roots = PackedStringArray([ProjectSettings.globalize_path(base)])
	settings = _load_settings(arg("settings"))
	settings.merge(_load_ingame_settings(), true)      # etap 10: zmiany z „Ustawienia” w grze (nowsze)
	# Engine::createWindow: okno w trybie i rozdzielczości z ustawień, zanim cokolwiek się wczyta – bez tego start
	# z --load wczytywał świat w oknie domyślnym 1152 × 648, a przejście w pełny ekran następowało w trakcie
	if (not settings.is_empty() and arg("screenshot").is_empty()) or not arg("headless-size").is_empty():
		apply_display()
	UI.gui_scaling = clampf(float(settings.get("gui_scaling_factor", 1.0)), 0.5, 8.0)
	# tekstury interfejsu (ramki MW_Box/MW_Dialog, przyciski) dostępne przed budową okien w _ready – bez tego
	# texture() zapamiętuje brak pliku i okna dostają zapasowe płaskie ramki zamiast menu_thin_border_*
	UI.setup(data_dir)
	# paski przewijania jak MW_VScroll: krok 36 px i MoveToClick w każdym oknie (także listy i pola tekstu)
	get_tree().node_added.connect(_on_node_added_scroll)
	# [General] preferred locales (OpenMW, domyślnie „en”) i gmst overrides l10n (domyślnie true) – teksty silnika
	# z l10n OMWEngine/Interface/Calendar/Mechanics; język „gmst” (vfs-mw/l10n/*/gmst.yaml) z GMST danych gry
	var l10n := preload("res://scripts/mw/mw_l10n.gd")
	l10n.set_locales(String(settings.get("preferred_locales", "en")))
	l10n.gmst_first = bool(settings.get("gmst_overrides_l10n", true))
	launched_by_launcher = not arg("profile").is_empty()
	var project := arg("project", ProjectSettings.get_setting("mwgodot/project_root", "user://mw_project"))
	data = ProjectSettings.globalize_path(data)
	project = ProjectSettings.globalize_path(project)
	radius = int(settings.get("load_radius", ProjectSettings.get_setting("mwgodot/load_radius", 1)))
	interior = arg("cell", ProjectSettings.get_setting("mwgodot/start_cell", ""))
	db = MWWorldDB.new(data, project)
	if not interior.is_empty() and db.find_cell("int:" + interior.to_lower()).is_empty():
		interior = ""                               # --cell z nazwą komórki zewnętrznej (jak --start OpenMW) – _start_transform
	models = MWModelCache.new(data)
	builder = MWCellBuilder.new(db, models)
	builder.state = state
	db.record_lookup = builder.actors.record
	# natywne mody OpenMWGodot (eksperyment first-fish): mods/ obok projektu, --mods=KATALOG, --mods= wyłącza
	var mods_dir := arg("mods", String(settings.get("native_mods_dir",
			ProjectSettings.globalize_path("res://").path_join("../mods").simplify_path())))
	native_mods = preload("res://scripts/mw/mw_native_mods.gd").new(self, mods_dir)
	events.cell_loaded.connect(native_mods.on_cell_loaded)
	tree_exiting.connect(native_mods.free_cache)
	state.ref_changed.connect(_on_ref_changed)
	state.dynamic_changed.connect(_on_dynamic_changed)
	state.ref_moved.connect(_on_ref_moved)
	state.inventory_changed.connect(_on_inventory_changed)
	# etap 3: ziarno list poziomowanych tej rozgrywki (tryb zrzutu/testów: stałe), inwentarze, interakcje
	state.seed = int(arg("seed", "0" if not arg("screenshot").is_empty() else str(randi())))
	if not arg("seed").is_empty():
		_seed_ticks = 120
		seed(int(arg("seed")))                 # powtarzalność porównań (OpenMW --random-seed); generatory: _seed_rngs
	builder.actors.inventory = InventoryScript.new(builder.actors, state)
	interaction = InteractionScript.new(db, state, builder.actors, builder.actors.inventory)
	if bool(settings.get("grass", true)):
		var fl = Flora.new(models, data, MWModelCache.base_roots)
		if fl.is_active():
			fl.distance = float(settings.get("grass_distance", 90))
			fl.density = float(settings.get("grass_density", 1.0))
			builder.flora = fl
			print("MWGODOT_FLORA tryb=", fl.index.get("mode", ""), " komórki=", fl.index.get("cells", {}).size())
	loc = Loc.create(data, MWModelCache.base_roots, String(settings.get("game_language", "auto")),
			String(settings.get("language", "")), String(settings.get("qa_source", "")))
	if loc.is_active():
		print("MWGODOT_LOCALIZATION ", ",".join(loc.languages), " (dostępne: ", ",".join(loc.available), ")")
	builder.with_water = bool(settings.get("water", true))
	SwitchNodes.day_night_enabled = bool(settings.get("day_night_switches", true))     # [Game] day night switches
	SwitchNodes.herbalism_enabled = bool(settings.get("graphic_herbalism", true))      # [Game] graphic herbalism
	SwitchNodes.mode = 0
	SwitchNodes.clear()
	interaction.loc = loc
	character = CharacterScript.new(builder.actors)
	chargen = ChargenScript.new()
	chargen.character = character
	chargen.loc = loc
	chargen.main = self
	add_child(chargen)
	chargen.created.connect(_on_character_created)
	chargen.step_done.connect(_on_chargen_step)
	script_host = ScriptHost.new(self)
	scripts = ScriptsVM.new(builder.actors, state, script_host, db)
	_setup_lua()
	# etap 11B: płynne przejścia animacji z reguł animation-config.yaml (domyślnie wyłączone, jak w OpenMW)
	ActorVisual.smooth_transitions = bool(settings.get("smooth_animation_transitions", false)) \
		or arg("smooth-anim") == "1"
	if ActorVisual.smooth_transitions:
		ActorVisual.blend_rules = preload("res://scripts/mw/mw_anim_blend_rules.gd").from_game(db.wpath(""))
	dialogue = DialogueScript.new(builder.actors, state, self)
	if arg("preload", "1") != "0":
		builder.actors.preload_records(["script", "dialogue"])     # w tle (pierwsze użycie bez czytania 30 MB JSON)
	# ESMStore: dialogi wczytane razem z resztą danych przy starcie (Engine::go), nie przy pierwszej kwestii
	# w grze – wcześniej pierwszy głos bezczynności NPC zatrzymywał klatkę na ~0,25 s (wczytanie i słowa kluczowe)
	dialogue._load()
	# metoda obiektu (nie lambda): statyczna zmienna skryptu żyje dłużej niż scena – lambda trzymałaby main przy
	# zamykaniu (uszkodzenie sterty przy wyjściu)
	preload("res://scripts/mw/mw_l10n.gd").gmst_lookup = dialogue.gmst_text.bind("")
	dialogue_window = DialogueWindowScript.new()
	dialogue_window.dialogue = dialogue
	dialogue_window.main = self
	add_child(dialogue_window)
	magic = MagicScript.new(builder.actors, self)
	combat_diag = flag("combat-diag")
	spell_vfx = preload("res://scripts/mw/mw_spell_vfx.gd").new(self)
	character.magic = magic
	builder.actors.dynamic = state.created
	db.created = state.created
	trade = TradeScript.new(self)
	combat = CombatScript.new(self)
	ai = preload("res://scripts/mw/mw_ai.gd").new(self)
	navmesh = preload("res://scripts/mw/mw_navmesh.gd").new(self)
	cell_ahead = preload("res://scripts/mw/mw_cell_ahead.gd").new(self)
	cell_ahead.enabled = arg("cell-ahead", "1") != "0" and arg("preload", "1") != "0" and bool(settings.get("preload", true))
	if arg("nav-cache", "1") == "0" or not arg("screenshot").is_empty():
		navmesh.disk_cache = ""
	else:
		WorkerThreadPool.add_task(navmesh._cache_measure.bind(navmesh.disk_cache, navmesh._cache_full), false, "mw navmesh: cache size")
	navmesh.max_running = clampi(int(arg("nav-threads", str(settings.get("nav_threads", 1)))), 1, 8)
	doors = preload("res://scripts/mw/mw_doors.gd").new(self)
	ai.enabled = arg("ai", "1") != "0"
	crime = preload("res://scripts/mw/mw_crime.gd").new(self)
	interaction.crime = crime
	interaction.main_scripts = scripts
	trade_window = TradeWindowScript.new()
	trade_window.main = self
	trade_window.trade = trade
	service_window = preload("res://scripts/mw/mw_service_window.gd").new()
	service_window.name = "ServiceWindow"
	service_window.main = self
	service_window.trade = trade
	add_child(service_window)
	repair = preload("res://scripts/mw/mw_repair.gd").new(self)
	repair_window = preload("res://scripts/mw/mw_repair_window.gd").new()
	repair_window.name = "RepairWindow"
	repair_window.main = self
	add_child(repair_window)
	alchemy_window = preload("res://scripts/mw/mw_alchemy_window.gd").new()
	alchemy_window.name = "AlchemyWindow"
	alchemy_window.main = self
	add_child(alchemy_window)
	add_child(trade_window)
	rest_window = RestWindowScript.new()
	rest_window.main = self
	rest_window.character = character
	add_child(rest_window)
	enchanting_window = preload("res://scripts/mw/mw_enchanting_window.gd").new()
	enchanting_window.name = "EnchantingDialog"
	enchanting_window.main = self
	add_child(enchanting_window)
	spellcreation_window = preload("res://scripts/mw/mw_spellcreation_window.gd").new()
	spellcreation_window.name = "SpellCreationDialog"
	spellcreation_window.main = self
	add_child(spellcreation_window)
	levelup_window = preload("res://scripts/mw/mw_levelup_window.gd").new()
	levelup_window.name = "LevelupDialog"
	levelup_window.main = self
	levelup_window.character = character
	add_child(levelup_window)
	recharge_window = preload("res://scripts/mw/mw_recharge_window.gd").new()
	recharge_window.name = "RechargeWindow"
	recharge_window.main = self
	add_child(recharge_window)
	journal_window = JournalWindowScript.new()
	journal_window.dialogue = dialogue
	journal_window.main = self
	journal_window.data_root = data
	add_child(journal_window)
	book_window = preload("res://scripts/mw/mw_book_window.gd").new()
	book_window.name = "BookWindow"
	book_window.main = self
	book_window.data_root = data
	book_window.closed.connect(_on_book_closed)
	add_child(book_window)
	local_map = preload("res://scripts/mw/mw_local_map.gd").new()
	local_map.name = "LocalMap"
	local_map.main = self
	local_map.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(local_map)
	map_window = preload("res://scripts/mw/mw_map_window.gd").new()
	map_window.name = "MapWindow"
	map_window.main = self
	map_window.lmap = local_map
	map_window.data_root = data
	add_child(map_window)
	events.game_loaded.connect(func(_p, _w): local_map.reset_fog())
	audio = preload("res://scripts/mw/mw_audio.gd").new()
	audio.name = "Audio"
	audio.setup(data, builder.actors)
	audio.enabled = arg("screenshot").is_empty() and bool(settings.get("sound", true))
	add_child(audio)
	anim_sounds = preload("res://scripts/mw/mw_anim_sounds.gd").new()
	anim_sounds.name = "AnimSounds"
	anim_sounds.main = self
	add_child(anim_sounds)
	music = preload("res://scripts/mw/mw_music.gd").new()
	music.name = "Music"
	music.setup(data)
	music.enabled = audio.enabled and bool(settings.get("music", true))
	add_child(music)
	var kn = preload("res://scripts/mw/mw_keyboard_nav.gd").new()
	kn.name = "KeyboardNavigation"
	kn.main = self
	add_child(kn)
	keyboard_nav = kn
	look_diag = preload("res://scripts/mw/mw_look_diag.gd").new()
	look_diag.name = "LookDiag"
	look_diag.main = self
	look_diag.verbose = flag("look-diag")
	add_child(look_diag)
	if flag("load-diag"):
		load_diag = preload("res://scripts/mw/mw_load_diag.gd").new()
		load_diag.name = "LoadDiag"
		load_diag.main = self
		load_diag.menu_load = arg("diag-menu-load")
		load_diag.ingame_load = arg("diag-ingame-load")
		load_diag.travel_cell = arg("diag-travel")
		load_diag.quit_after = flag("diag-quit")
		load_diag.shots = flag("load-diag-shots")
		add_child(load_diag)
	if flag("voice-diag"):                    # głosy NPC i pasek wroga na sprzęcie użytkownika (MWGODOT_VOICEDIAG)
		var vd = preload("res://scripts/mw/mw_voice_diag.gd").new()
		vd.name = "VoiceDiag"
		vd.main = self
		vd.attack = flag("diag-attack")
		vd.move = flag("diag-move")
		vd.seconds = float(arg("diag-seconds", "0"))
		add_child(vd)
	if flag("camera-diag"):                   # kamera trzeciej osoby na sprzęcie użytkownika (MWGODOT_CAMDIAG)
		var cd = preload("res://scripts/mw/mw_camera_diag.gd").new()
		cd.name = "CameraDiag"
		cd.main = self
		cd.death = flag("diag-death")
		cd.water = flag("water-diag")
		cd.flicker = flag("water-flicker")
		cd.weapon = flag("weapon-diag")
		cd.weapon_equip = arg("diag-equip")
		cd.weapon_fp = flag("diag-fp")
		cd.spell = arg("spell-diag")
		cd.seconds = float(arg("diag-seconds", "0"))
		add_child(cd)
	if not arg("swim-compare").is_empty():    # porównanie pływania z OpenMW na sprzęcie użytkownika (swimcmp)
		_swim_compare.call_deferred(arg("swim-compare"), arg("swim-out"))
	debug_render = preload("res://scripts/mw/mw_debug_render.gd").new()
	debug_render.name = "DebugRender"
	debug_render.main = self
	add_child(debug_render)
	if flag("diag-display"):
		var dd = preload("res://scripts/mw/mw_display_diag.gd").new()
		dd.name = "DisplayDiag"
		dd.main = self
		dd.quit_after = flag("diag-quit")
		add_child(dd)
	gamepad = preload("res://scripts/mw/mw_gamepad.gd").new()
	gamepad.name = "ControllerManager"
	gamepad.main = self
	add_child(gamepad)
	controller_menus = preload("res://scripts/mw/mw_controller_menus.gd").new()
	controller_menus.name = "ControllerMenus"
	controller_menus.main = self
	controller_menus.configure(settings)
	add_child(controller_menus)
	console = preload("res://scripts/mw/mw_console.gd").new()
	console.name = "Console"
	console.main = self
	add_child(console)
	tooltips = preload("res://scripts/mw/mw_tooltips.gd").new()
	tooltips.name = "ToolTips"
	tooltips.main = self
	add_child(tooltips)
	jail_screen = preload("res://scripts/mw/mw_jail_screen.gd").new()
	jail_screen.name = "JailScreen"
	jail_screen.main = self
	add_child(jail_screen)
	quick_keys = preload("res://scripts/mw/mw_quick_keys.gd").new()
	quick_keys.name = "QuickKeysMenu"
	quick_keys.main = self
	add_child(quick_keys)
	item_window = ItemWindowScript.new()
	item_window.interaction = interaction
	item_window.main = self
	add_child(item_window)
	menu_mode = preload("res://scripts/mw/mw_menu_mode.gd").new()
	menu_mode.name = "MenuModeLayer"
	menu_mode.main = self
	add_child(menu_mode)
	if db.cell_index().is_empty():
		push_error("Brak danych świata w %s – uruchom konwerter (README)." % data)
		_add_message("No world data in:\n%s\nRun the mwconv converter (see docs/DEBIAN13.md)." % data)
		if launched_by_launcher:
			printerr("MWGODOT_ERROR brak danych świata: ", data)
			get_tree().quit(2)  # launcher pokaże błąd z kodem wyjścia
		return
	MWEnvironment.water_mode = "shader" if bool(settings.get("water_shader", true)) else "simple"
	envr = MWEnvironment.new()
	envr.rain_ripple_detail = int(settings.get("rain_ripple_detail", 1))
	envr.name = "Environment"
	envr.main = self
	envr.data_root = data
	envr.fog_distance = float(settings.get("view_distance", 1500))
	# [Fog] OpenMW 0.51 (domyślnie wyłączone, jak settings-default.cfg)
	envr.fog_exponential = bool(settings.get("fog_exponential", false))
	envr.fog_radial = bool(settings.get("fog_radial", false))
	envr.fog_sky_blending = bool(settings.get("fog_sky_blending", false))
	envr.fog_sky_blending_start = clampf(float(settings.get("fog_sky_blending_start", 0.8)), 0.0, 1.0)
	envr.match_sunlight_to_sun = bool(settings.get("match_sunlight_to_sun", false))   # [Shaders] match sunlight to sun
	var regs = MWWorldDB._read_json(MWWorldDB.world_path(data, "regions.json"))
	if regs is Dictionary:
		envr.regions = regs
	# oświetlenie modeli jak OpenMW (MWLit): „lighting_model” = "openmw" (domyślnie) | "godot" (StandardMaterial3D);
	# „lighting_models” – podciągi ścieżek modeli objętych materiałem MWLit (puste – wszystkie, domyślnie od etapu 2
	# wdrożenia 2026-12-17: także postacie, ubrania, pancerze, broń i stworzenia; bez efektów i modeli nieba –
	# MWLit.EXCLUDED; MWLit.PHASE1 – lista etapu 1). Przed środowiskiem: przestrzeń bufora sceny (MWGamma) zależy
	# od trybu oświetlenia.
	MWLit.mode = String(settings.get("lighting_model", "openmw"))
	MWLit.only_models = PackedStringArray(settings.get("lighting_models", []))
	MWGamma.configure()
	add_child(envr)
	lit_lights = preload("res://scripts/mw/mw_lit_lights.gd").new()
	lit_lights.name = "LitLights"
	lit_lights.envr = envr
	add_child(lit_lights)
	_setup_hud()
	script_settings = preload("res://scripts/mw/mw_script_settings.gd").new()
	script_settings.setup(self, player_storage_path())
	player = preload("res://scripts/player.gd").new() as CharacterBody3D
	player.name = "Player"
	player.mouse_sens = float(settings.get("mouse_sensitivity", player.mouse_sens))
	player.invert_y = bool(settings.get("invert_y", false))
	add_child(player)
	if player.controller != null:
		player.controller.allowed = control_allowed       # blokady sterowania ze skryptów (CharGen)
		player.controller.diag = look_diag
		player.controller.camera.main = self
	water_reflection = preload("res://scripts/mw/mw_water_reflection.gd").new()
	water_reflection.name = "WaterReflection"
	water_reflection.main = self
	water_reflection.configure(int(settings.get("water_reflection_detail", 2)), int(settings.get("water_rtt_size", 512)))
	add_child(water_reflection)
	player_body = preload("res://scripts/mw/mw_player_body.gd").new()
	player_body.name = "PlayerBody"
	player_body.actor = player
	player_body.main = self
	player.add_child(player_body)
	player.body = player_body
	mw_hud = preload("res://scripts/mw/mw_hud.gd").new()
	mw_hud.name = "MWHud"
	mw_hud.main = self
	add_child(mw_hud)
	mw_hud.build()
	MWCursor.apply(String(data_dir))         # WindowManager::createCursors: kursory z tekstur gry
	_apply_settings()
	_setup_start_ui()
	if menu_start_wanted():
		_enter_nogame()
		_startup_sequence.call_deferred()
		return
	game_state = "running"
	var start_t := _start_transform()
	player.global_position = start_t.origin
	player.rotation.y = start_t.basis.get_euler().y
	if look_diag != null:
		look_diag.mark("state")
	_apply_capture()
	var lp := arg("load")
	if not lp.is_empty():
		# Engine::go (--load / --skip-menu z zapisem): StateManager::loadGame jak z menu – ekran ładowania z tapetą
		# i odsłonięcie świata po gotowości pierwszej klatki. Wcześniej load_game bez odsłaniania, a potem drugie
		# _load tej samej komórki wnętrza – zdublowana geometria i aktorzy (migotanie z-fighting).
		var lw := load_slot(null, lp)
		print("MWGODOT_LOADED ", lp, " ", JSON.stringify(lw))
	elif not interior.is_empty():
		var key := "int:" + interior.to_lower()
		_load(key)
		envr.set_interior(db.get_cell(key))
	else:
		_update_streaming(true)
	player.landed.connect(_on_player_landed)
	preload("res://scripts/mw/mw_actor.gd").land_sound = _actor_land_sound
	player.jumped.connect(_on_player_jumped)
	var scripted_start := lp.is_empty() and scripts != null and _scripted_chargen_wanted()
	if scripted_start:
		_start_scripted_chargen()          # nowa gra jak w Morrowindzie: statek więzienny i CharGen ze skryptów
	elif lp.is_empty() and scripts != null:
		# World::startNewGame(bypass): nowa gra z pominięciem skryptowego kreatora – CharGenState = −1 (w ESM 0),
		# bez tego zapis i „Zapisz grę” w menu głównym (isSavingAllowed, sCharGenState == −1) były zablokowane
		scripts.set_global("chargenstate", -1.0)
		scripts.start_new_game()          # skrypty startowe nowej gry („main”, SSCR)
	if lp.is_empty() and lua_host != null:
		_created_exteriors.clear()
		lua_host.start_new_game()          # LuaManager::newGameStarted
		if interior == "":
			_update_streaming(true)         # komórki spoza danych w siatce startowej → onNewExterior
	# nowa gra: kreator postaci (gra z launchera, bez wczytywania zapisu); tryby zrzutu/testów – postać domyślna
	if not (state.player.get("character", {}) as Dictionary).is_empty():
		pass
	elif scripted_start:
		_new_player_character()
	elif launched_by_launcher and lp.is_empty() and arg("screenshot").is_empty() and arg("autotest-frames", "0") == "0" \
			and bool(settings.get("character_creation", true)) and builder.actors.available():
		chargen.open(default_choice())
	else:
		_new_player_character()
	if lp.is_empty():
		_init_player_items()

func _on_node_added_scroll(n: Node) -> void:
	if n is ScrollContainer:
		UI.setup_scroll(n)
	elif n is ScrollBar:
		UI.setup_scroll_bar(n)

## Npc::getNpcData dla gracza (World::setupPlayer): ekwipunek z rekordu NPC „player” (ContainerStore::fill)
## i InventoryStore::autoEquip – raz, przy nowej grze; stan zapisu ma już własny inwentarz.
func _init_player_items() -> void:
	if builder == null or not builder.actors.available():
		return
	var rec: Dictionary = builder.actors.record("npc", "player")
	if rec.is_empty():
		return
	if not state.has_inventory("player"):
		state.set_inventory("player", interaction.inventory.base_contents(rec, "player"))
		_weight_cache = -1.0
	if player_stats().is_empty() or bool(state.player.get("record_equipped", false)):
		return
	state.player["record_equipped"] = true
	var eq := _equipment()
	var av = builder.actors
	if av.equipment == null:
		av.equipment = av.Equipment.new(av)
	var slots: Dictionary = av.equipment.auto_equip(rec, state.inventory("player"))
	for sl in slots:
		eq[str(sl)] = {"id": String(slots[sl].id).to_lower(), "health": -1.0}
	_rebuild_player_visual()

# --- nowa gra ze skryptami CharGen (etap 9) -------------------------------------------------------------------

const CHARGEN_MENUS := ["inventory", "magic", "map", "stats", "rest"]   # WindowManager::disallowAll (też odpoczynek)

## Nowa gra jak w Morrowindzie (World::startNewGame bez pomijania): gdy są skrypty CharGen i tryb nie jest
## „szybki” (ustawienie chargen_mode, argument --newgame=morrowind|quick).
func _scripted_chargen_wanted() -> bool:
	var mode := arg("newgame", String(settings.get("chargen_mode", "morrowind")) if launched_by_launcher else "")
	if mode != "morrowind" or not arg("cell").is_empty() or not arg("pos").is_empty():
		return false
	return not scripts.script_rec("chargen").is_empty() and not scripts.script_rec("main").is_empty()

## CharGenState = 1, okna zablokowane (setNewGame), skrypty startowe uruchomione 5 razy przed pierwszą klatką
## („main” uruchamia CharGen, który przenosi gracza na statek PositionCell i ustawia CharGenState 10).
func _start_scripted_chargen() -> void:
	state.player["menus"] = {}
	for m in CHARGEN_MENUS:
		state.player["menus"][m] = false
	if book_window != null:
		book_window.set_inventory_allowed(false)
	state.player["chargen_choice"] = default_choice()
	if chargen != null:
		chargen.reset()
	scripts.set_global("chargenstate", 1.0)
	scripts.start_new_game()
	for i in 5:
		scripts.tick(0.0, [])

func menu_allowed(kind: String) -> bool:
	# setWerewolf: wilkołak nie ma dostępu do ekwipunku i magii (forceHide GW_Inventory, GW_Magic)
	if kind in ["inventory", "magic"] and bool(player_stats().get("werewolf", false)):
		return false
	var m: Dictionary = state.player.get("menus", {})
	if kind == "rest" and not bool(m.get("rest", true)) and scripts != null and scripts.get_global("chargenstate") == -1.0:
		m["rest"] = true                       # getRestEnabled: po zakończeniu tworzenia postaci
		state.player["menus"] = m
	return bool(m.get(kind, true))

func control_allowed(kind: String) -> bool:
	return script_host == null or script_host.control_enabled(kind)

## Menu tworzenia postaci wywołane skryptem: imię, rasa (z płcią, głową, włosami), klasa, znak, przegląd.
func open_chargen_step(step: String) -> void:
	if chargen == null:
		return
	var ch: Dictionary = state.player.get("chargen_choice", default_choice())
	chargen.open_step(step, ch)

## Nowa gra: gracz z rekordu „player” (surowe NPDT), rasa i klasa jeszcze niewybrane (mRaceSelected/mClassSelected).
func _new_player_character() -> void:
	state.player["character"] = character.build_record(default_choice())
	state.player["chargen_flags"] = {"race": false, "class": false}

## Krok kreatora jak MechanicsManager: setPlayerName – tylko imię; setPlayerRace/Class/Birthsign – buildPlayer
## z dotychczas wybranymi elementami (rasa tylko po jej wyborze, klasa tylko po jej wyborze), potem
## unequipAll + autoEquip (np. buty po zmianie na rasę zwierzęcą). Bez znaczników (wczytany zapis) –
## wszystko wybrane, jak MechanicsManager::playerLoaded.
func _on_chargen_step(step: String, ch: Dictionary) -> void:
	var merged: Dictionary = state.player.get("chargen_choice", default_choice())
	merged.merge(ch, true)
	state.player["chargen_choice"] = merged
	var old: Dictionary = state.player.get("character", {})
	if step == "name" and not old.is_empty():
		old["name"] = String(ch.get("name", old.get("name", "")))
		return
	var flags: Dictionary = state.player.get("chargen_flags", {"race": true, "class": true})
	if step == "race":
		flags["race"] = true
	elif step == "class":
		flags["class"] = true
	state.player["chargen_flags"] = flags
	var st: Dictionary = character.build(merged, flags)
	if String(st.get("name", "")).is_empty():
		st["name"] = String(old.get("name", "")) if not String(old.get("name", "")).is_empty() else "Outlander"
	state.player["character"] = st
	_reequip_player(String(st.get("race", "")))
	_rebuild_player_visual()

## buildPlayer: unequipAll, potem autoEquip z bieżącego ekwipunku (rasa decyduje np. o butach).
func _reequip_player(race: String) -> void:
	if builder == null or not builder.actors.available() or not state.has_inventory("player"):
		return
	var av = builder.actors
	if av.equipment == null:
		av.equipment = av.Equipment.new(av)
	var npc: Dictionary = av.record("npc", "player").duplicate()
	if not race.is_empty():
		npc["race"] = race
	var eq := _equipment()
	eq.clear()
	var slots: Dictionary = av.equipment.auto_equip(npc, state.inventory("player"))
	for sl in slots:
		eq[str(sl)] = {"id": String(slots[sl].id).to_lower(), "health": -1.0}
	_weight_cache = -1.0

## Czy otwarte jest jakieś okno (wtedy klawisze trybu menu nie działają).
func _no_window_open() -> bool:
	for w in [item_window, map_window, journal_window, rest_window, dialogue_window, menu_mode,
			get("repair_window"), get("service_window"), get("alchemy_window"), get("enchanting_window"),
			get("spellcreation_window"), get("recharge_window"), get("levelup_window")]:
		if w != null and w.visible and not (w.get("pinned_mode") == true):     # przypięta mapa nie jest oknem GUI
			return false
	return not get_tree().paused and not gui.is_gui_mode()

## Postać gracza do podglądu w ekwipunku: rekord NPC „player” z wyglądem z kreatora i założonymi rzeczami.
func player_doll(first_person := false) -> Node3D:
	var av = builder.actors if builder != null else null
	if av == null or not av.available():
		return null
	var npc: Dictionary = av.record("npc", "player").duplicate()
	if npc.is_empty():
		return null
	var st := player_stats()
	for k in ["race", "head", "hair"]:
		if not String(st.get(k, "")).is_empty():
			npc[k] = st[k]
	npc["female"] = bool(st.get("female", npc.get("female", false)))
	npc["spells"] = (st.get("spells", []) as Array).duplicate()    # wampiryzm gracza – głowa wampira
	npc["werewolf"] = bool(st.get("werewolf", false))              # NpcStats::isWerewolf – skóra wilkołaka
	var slots := {}
	var eq := _equipment()
	for sl in eq:
		var it: Dictionary = interaction.inventory.item(String(eq[sl].id))
		if not it.is_empty():
			slots[int(sl)] = {"kind": String(it.kind), "rec": it.rec}
	return av.build_npc_rec(npc, "player", 0, "", slots, false, first_person)

## --swim-compare=żądanie.json --swim-out=wynik.json: scenariusz mw_swim_diag.gd, potem koniec gry.
func _swim_compare(req_path: String, out: String) -> void:
	var req = JSON.parse_string(FileAccess.get_file_as_string(req_path))
	if not (req is Dictionary) or out.is_empty():
		push_error("swim-compare: brak żądania albo --swim-out")
		return
	var d := preload("res://scripts/mw/mw_swim_diag.gd").new()
	d.name = "SwimDiag"
	add_child(d)
	await d.run(self, req, out)
	get_tree().quit(0)

func _rebuild_player_visual() -> void:
	if player_body != null:
		player_body.rebuild()

var player_body = null                  # mw_player_body.gd – postać gracza w trzeciej osobie
var water_reflection = null             # mw_water_reflection.gd – kamera odbicia wody

## Kamera gracza (mw_camera.gd) albo null.
func player_camera():
	return player.controller.camera if player != null and player.controller != null and player.controller.get("camera") != null else null

## Kamera, przez którą widać świat (pierwsza osoba – oko gracza, inaczej kamera trzeciej osoby).
func view_camera() -> Camera3D:
	var c = player_camera()
	if c != null:
		return c.render_camera()
	return player.get_node_or_null("Camera3D") as Camera3D if player != null else null

## Napis kwestii (DialogueManager::say, Say ze skryptu): przy [GUI] subtitles (domyślnie wyłączone) – zwykły komunikat
## WindowManager::messageBox z samym tekstem kwestii (bez imienia), jak w OpenMW.
var _subtitle: Label = null             # zgodność: dawna etykieta napisów (nieużywana)
## Warstwa komunikatów i napisów nad oknami (książki, dialog, mapa) – jak okna komunikatów OpenMW zawsze na wierzchu.
var _overlay: CanvasLayer = null

func overlay() -> CanvasLayer:
	if _overlay == null:
		_overlay = CanvasLayer.new()
		_overlay.name = "Overlay"
		_overlay.layer = 45                       # Notification: nad oknami, menu głównym i opcjami
		_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_overlay)
	return _overlay

func subtitle(text: String, _seconds: float) -> void:
	print("MWGODOT_SAY ", text.length())
	if not bool(settings.get("subtitles", false)):
		return
	_toast(text)

# --- postać gracza (etap 4) ---------------------------------------------------------------------------------

## Domyślny wybór z rekordu NPC „player” (Morrowind.esm): rasa, klasa, płeć, głowa, włosy.
func default_choice() -> Dictionary:
	var p: Dictionary = builder.actors.record("npc", "player")
	return {"name": "", "race": p.get("race", ""), "class": p.get("class", ""), "female": p.get("female", false),
		"head": p.get("head", ""), "hair": p.get("hair", ""), "birthsign": ""}

func player_stats() -> Dictionary:
	return state.player.get("character", {})

func _on_character_created(st: Dictionary) -> void:
	var old: Dictionary = state.player.get("character", {})
	if old.get("equipment") is Dictionary and not st.has("equipment"):
		st["equipment"] = old.equipment
	state.player["character"] = st
	_init_player_items()

## Obrażenia od upadku (OpenMW getFallDamage; w wodzie bez obrażeń). Śmierć i jej skutki – etap 7.
## --audio-record=PLIK.wav: nagranie szyny Master (AudioEffectRecord) do porównań dźwięku z OpenMW (tools/lua_compare
## – OpenAL Soft OpenMW z wyjściem „wave”); np. z --audio-driver Dummy, bez wyjścia na głośniki użytkownika.
var _audio_rec: AudioEffectRecord = null
var _audio_rec_path := ""

func _audio_record_start(path: String) -> void:
	if path.is_empty():
		return
	_audio_rec = AudioEffectRecord.new()
	_audio_rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, _audio_rec, 0)
	_audio_rec.set_recording_active(true)
	_audio_rec_path = path
	print("MWGODOT_AUDIO_RECORD ", AudioServer.get_mix_rate(), " Hz → ", path)

func audio_record_save() -> void:
	if _audio_rec == null:
		return
	var w: AudioStreamWAV = _audio_rec.get_recording()
	_audio_rec.set_recording_active(false)
	if w != null:
		var err := w.save_to_wav(_audio_rec_path)
		print("MWGODOT_AUDIO_RECORD zapis ", _audio_rec_path, " ", error_string(err), " %.2f s" % w.get_length())
	_audio_rec = null

func _exit_tree() -> void:
	RenderingServer.force_sync()              # rysowanie w osobnym wątku: ostatnia klatka kończy się przed zwolnieniem efektów
	audio_record_save()
	if models != null:
		models.drain_prefetch()
	MWTerrain.finish_jobs()
	if cell_ahead != null:
		cell_ahead.clear()
	if builder != null and builder.actors != null:
		builder.actors.finish_warm()
	if lua_host != null:
		lua_host.save_permanent_storage()    # OMW::Engine: LuaManager::savePermanentStorage przy wyjściu
	if navmesh != null:
		navmesh.clear_all()                   # regiony i mapy NavigationServer (wcześniej „RID … leaked at exit”)
	# post-processing Lua: shadery, potoki, bufory i tekstury RenderingDevice (bez tego „RIDs … leaked” przy wyjściu)
	if lua_host != null and lua_host.ext != null and lua_host.ext.get("postprocessing") != null:
		lua_host.ext.postprocessing.shutdown()
	var A := preload("res://scripts/mw/mw_actor.gd")
	if A.land_sound.is_valid() and A.land_sound.get_object() == self:
		A.land_sound = Callable()

## Zatrzymanie wszystkich odtwarzanych dźwięków; true – coś grało. AudioServer usuwa odtwarzanie w wątku
## miksowania (wygaszenie → usunięcie z listy), a zwalnia je w wątku głównym dopiero w następnym przebiegu pętli
## (AudioServer::update → maybe_cleanup); AudioServer::finish tej listy nie czyści – dźwięk grający w chwili wyjścia
## zostawał jako wyciek AudioStreamPlaybackWAV/AudioStreamWAV.
	drain_worker_queue()

## Koniec zadań tła czekających w kolejce przed zamknięciem silnika. WorkerThreadPool::exit_languages_threads (Godot 4.8)
## liczy wątki bez pracy; wątek, który obudzi się, gdy w kolejce zadań o niskim priorytecie coś jeszcze czeka, zasypia
## nieliczony i nikt go już nie budzi – proces wisi bez końca. Zadania ruszają w kolejności dodania, więc po ostatnim
## (pustym) kolejka jest pusta. force_sync: zadanie może czekać na serwer renderowania obsługiwany przez wątek główny.
static func drain_worker_queue() -> void:
	var tid := WorkerThreadPool.add_task(func(): pass, false, "mw exit: queue drained")
	while not WorkerThreadPool.is_task_completed(tid):
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(tid)

func _stop_all_audio() -> bool:
	var playing := false
	# nowe dźwięki i kolejne utwory nie startują już do końca (MWMusic.update wybrałby następny utwór)
	if audio != null:
		audio.enabled = false
	if music != null:
		music.enabled = false
	for cls in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for n in get_tree().root.find_children("*", cls, true, false):
			if n.playing:
				playing = true
				if OS.is_stdout_verbose():
					print("MWAUDIO stop at exit: ", n.get_path(), " ", n.stream.resource_path if n.stream else "")
			n.stop()
	return playing

## CharacterController::update: po wylądowaniu NPC (także gracz) – „DefaultLandWater” w wodzie lub na niej,
## „DefaultLand” na podłożu (playSound3D, Foot); stworzenia bez dźwięku.
func _actor_land_sound(a: Node3D, in_water: bool) -> void:
	if audio == null or not is_instance_valid(a):
		return
	if a != player and String(a.get_meta("mw_actor", "")) != "npc":
		return
	audio.play("DefaultLandWater" if in_water else "DefaultLand", a.global_position)

func _on_player_landed(height: float) -> void:
	var st := player_stats()
	if st.is_empty() or player.swimming or player.fly:
		return
	var dd: Dictionary = character.derived(st)
	var lost0: float = character.fall_damage(st, dd, height)
	var lost: float = 0.0 if god_mode else character.apply_fall(st, height)     # TGM: bez obrażeń od upadku
	if lost0 > 0.0 and lost0 <= float(dd.skills[character.SK_ACROBATICS]) * character.fatigue_term(st, dd):
		skill_used(character.SK_ACROBATICS, "acrobatics_fall")      # bez powalenia – postęp akrobatyki
	if lost > 0.0:
		hit_overlay()
		if audio != null:
			audio.play("Health Damage")
		if float(st.health) < 1.0:
			st["health"] = 0.0
			_player_died()

# --- etap 7: rozwój umiejętności, ruch wg statystyk, kondycja ----------------------------------------------

var _weight_cache := -1.0

func _on_inventory_changed(sid: String) -> void:
	if magic != null:
		magic.invalidate_effects(sid)             # stałe efekty założonych przedmiotów
	if sid == "player":
		_weight_cache = -1.0
		_check_equipment()
var _run_secs := 0.0
var _swim_secs := 0.0

## Waga ekwipunku gracza (obciążenie); odświeżana po zmianie inwentarza.
func player_weight() -> float:
	if bool(player_stats().get("werewolf", false)):
		return 0.0                             # Npc::getEncumbrance: wilkołak nic nie dźwiga
	if _weight_cache < 0.0 and interaction != null:
		var inv = interaction.inventory
		_weight_cache = float(inv.total_weight(inv.contents("player", {})))
	var w := maxf(_weight_cache, 0.0)
	var st := player_stats()
	if magic != null and not st.is_empty() and (st.has("active_spells") or st.has("equipment")):
		var fx: Dictionary = character.constant_effects(st)      # getEncumbrance: + Ciężar − Lekkość
		w = maxf(0.0, w + float(fx.get("7", 0.0)) - float(fx.get("8", 0.0)))
	return w

## Użycie umiejętności gracza (skillUsageSucceeded): komunikaty o wzroście i gotowości do awansu.
func skill_used(skill: int, use: String, scale := 1.0) -> void:
	var st := player_stats()
	if st.is_empty() or character == null:
		return
	# etap 11B: z wbudowanymi skryptami OpenMW rozwój umiejętności prowadzi Lua (Npc::skillUsageSucceeded →
	# LuaManager::skillUse → I.SkillProgression, files/data-mw/scripts/omw/playerskillhandlers.lua)
	if lua_owns("skill_progression"):
		var names: Array = character.skill_names()
		if skill >= 0 and skill < names.size():
			mechanic_ran("skill_progression", "lua")
			lua_host.skill_used("player", String(names[skill]), int(character.SKILL_USE.get(use, 0)), scale)
		return
	mechanic_ran("skill_progression", "gdscript")
	for m in character.use_skill(st, skill, int(character.SKILL_USE.get(use, 0)), scale):
		_skill_message(m)

## Podniesienie umiejętności z książki/trenera (MWWorld::ActionRead, TrainingWindow): z Lua – LuaManager::skillLevelUp
## (I.SkillProgression.skillLevelUp), bez Lua – domyślna obsługa portu. → true, gdy obsłużyła Lua.
func skill_level_up_source(st: Dictionary, skill: int, source: String) -> bool:
	if lua_owns("skill_progression"):
		var names: Array = character.skill_names()
		if skill >= 0 and skill < names.size():
			mechanic_ran("skill_progression", "lua")
			lua_host.skill_level_up("player", String(names[skill]), source)
		return true
	mechanic_ran("skill_progression", "gdscript")
	for m in character.skill_level_up(st, skill, source):
		_skill_message(m)
	return false

func _skill_message(m: Dictionary) -> void:
	if m.kind == "skill":
		var names: Array = builder.actors.records_index().get("skills", [])
		var sid := String(names[int(m.skill)]) if int(m.skill) < names.size() else ""
		var sname := sid
		var gm := "sSkill" + sid.capitalize().replace(" ", "")
		if dialogue != null:
			sname = dialogue.gmst_text(gm, sid) if int(m.skill) < 27 else String(builder.actors.stat_record("skill", sid).get("name", sid))
		var tmpl: String = dialogue.gmst_text("sNotifyMessage39", "Your %s skill increased to %d.") if dialogue != null else "%s: %d"
		_toast(tmpl.replace("%s", sname).replace("%d", str(int(m.level))) if tmpl.contains("%s") else "%s: %d" % [sname, int(m.level)])
		if audio != null:
			audio.play("skillraise")
	elif m.kind == "levelup_ready":
		_toast(dialogue.gmst_text("sLevelUpMsg", "You should rest and reflect on what you have learned.") if dialogue != null else "Rest to level up.")

func _on_player_jumped() -> void:
	var st := player_stats()
	if st.is_empty():
		return
	if not god_mode:                     # TGM: skok bez kosztu kondycji
		st["fatigue"] = float(st.get("fatigue", 0.0)) - character.jump_fatigue(st, player_weight())
	skill_used(character.SK_ACROBATICS, "acrobatics_jump")

## Co klatkę: prędkości i skok wg statystyk (OpenMW getWalkSpeed/getRunSpeed/getJump), utrata kondycji za
## bieg/pływanie, odnowa kondycji, postęp atletyki za każdą sekundę biegu/pływania.
func _update_player_rpg(dt: float) -> void:
	var st := player_stats()
	if st.is_empty() or player == null or player.fly:
		return
	var w := player_weight()
	var mv: Dictionary = character.movement(st, w, player.want_run)
	var upm := MWCoords.UNITS_PER_METER
	player.walk_speed = float(mv.walk) / upm
	player.run_speed = float(mv.run) / upm
	player.swim_speed = float(mv.swim) / upm
	# [Game] swim upward correction: poza pierwszą osobą ruch w przód/tył unosi ku powierzchni
	player.swim_up_coef = float(settings.get("swim_upward_coef", 0.2)) if bool(settings.get("swim_upward_correction", false)) \
		and player_camera() != null and not player_camera().is_first_person() else 0.0
	player.jump_velocity = float(mv.jump) / upm
	player.air_factor = float(mv.air_factor)
	if player.want_sneak:                      # fSneakSpeedMultiplier (chód skradając się)
		player.walk_speed *= float(combat._gmst("fSneakSpeedMultiplier", 0.75))
	if magic != null:                          # wilkołak: bieg (także pływanie biegiem) × fWereWolfRunMult
		var wm: float = magic.werewolf_run_mult(combat.player_fighter(), player)
		player.run_speed *= wm
		player.swim_speed *= wm
	if (magic != null and magic.paralyzed(combat.player_fighter())) \
			or bool(st.get("knocked_down", false)):
		player.walk_speed = 0.0                    # paraliż / powalenie: bez ruchu i skoku (animacja – etap 10)
		player.run_speed = 0.0
		player.swim_speed = 0.0
		player.jump_velocity = 0.0
	var moving: bool = player.move_input.length() > 0.01
	if moving:
		var fat := float(st.get("fatigue", 0.0))
		# CharacterController::update: w locie bez biegu i skradania, w wodzie bez skradania
		var flies: bool = (player.levitate or player.fly) and not player.swimming
		var sneaks: bool = player.want_sneak and not flies and not player.swimming
		var runs: bool = player.want_run and not flies
		var loss: float = character.movement_fatigue(st, w, dt, runs, player.swimming, sneaks) * minf(player.move_input.length(), 1.0)
		if loss > 0.0 and not god_mode:
			st["fatigue"] = fat - loss if fat < 0.0 else maxf(0.0, fat - loss)
		if player.swimming:
			_swim_secs += dt
			while _swim_secs > 1.0:
				skill_used(character.SK_ATHLETICS, "athletics_swim")
				_swim_secs -= 1.0
		elif runs and not sneaks:
			_run_secs += dt
			while _run_secs > 1.0:
				skill_used(character.SK_ATHLETICS, "athletics_run")
				_run_secs -= 1.0
	character.restore_fatigue(st, dt)

# --- etap 7c: ekwipunek gracza i walka --------------------------------------------------------------------

var weapon_drawn := false
var _attack_hold := -1.0          # czas przytrzymania ataku (−1 – brak ataku)
var projectiles: Array = []       # [{"node", "vel", "att", "launcher", "ammo", "strength", "life"}]
const ATTACK_WINDUP_SECONDS := 0.6  # pełny zamach (OpenMW: klucze „min/max attack” animacji × szybkość broni)

const WeaponAnim := preload("res://scripts/mw/mw_weapon_anim.gd")
var weapon_anim = null            # CharacterController::updateWeaponState postaci gracza (mw_weapon_anim.gd)
var _weapon_model: Node = null

## Typ broni gracza do animacji (ESM::Weapon::Type, wręcz −3, schowana −1).
## attachArrow / detachArrow gracza: amunicja z miejsca Ammunition na obu modelach (1. i 3. osoba).
func _player_ammo(on: bool) -> void:
	if player_body == null or builder == null or builder.actors == null:
		return
	var eq := _equipment()
	var ammo := ""
	if on and eq.has(18):
		ammo = String((eq[18] as Dictionary).get("id", "")).get_slice("#", 0)
	elif on and eq.has("18"):
		ammo = String((eq["18"] as Dictionary).get("id", "")).get_slice("#", 0)
	for m in [player_body.model, player_body.fp_model]:
		builder.actors.set_ammo(m, ammo)

func player_weapon_type() -> int:
	if magic_ready:
		return WeaponAnim.W_SPELL
	if not weapon_drawn:
		return WeaponAnim.W_NONE
	var w: Dictionary = combat.weapon(combat.player_fighter()) if combat != null else {}
	return int(w.rec.get("weapon_type", WeaponAnim.W_HAND_TO_HAND)) if not w.is_empty() else WeaponAnim.W_HAND_TO_HAND

## Animacje broni postaci gracza działają (szkielet ma grupy broni z kluczami – dane po kf2anim-0.2.0).
func weapon_anim_active() -> bool:
	_rebind_weapon_anim()
	return weapon_anim != null and weapon_anim.supported(player_weapon_type() if weapon_drawn else WeaponAnim.W_HAND_TO_HAND)

## Przebudowa postaci (ekwipunek, widok) zwalnia AnimationPlayer, a atak albo czar może przyjść przed następną klatką
## _update_weapon_anim – warstwy przepinane od razu (odwołanie do zwolnionego odtwarzacza kończyło grę błędem segmentacji).
func _rebind_weapon_anim() -> AnimationPlayer:
	var ap: AnimationPlayer = player_body.active_player() if player_body != null else null
	if ap == null:
		weapon_anim = null
		return null
	if weapon_anim != null and (not is_instance_valid(weapon_anim.la.ap) or weapon_anim.la.ap != ap):
		weapon_anim.rebind(AnimLayers.of(ap))          # stan broni zostaje
	return ap

func _update_weapon_anim() -> void:
	var ap := _rebind_weapon_anim()
	if ap == null:
		return
	lua_layers("player", AnimLayers.of(ap))
	if weapon_anim == null:
		weapon_anim = WeaponAnim.new(AnimLayers.of(ap))
		weapon_anim.choose_attack = func(): return ["chop", "slash", "thrust"][_player_attack_type()]
		weapon_anim.play_hook = func(g, pr, m, ad, sp, st, so, sp0, lp): return char_play("player", weapon_anim.la, g, pr, m, ad, sp, st, so, sp0, lp, false)
		weapon_anim.on_hit = func(st, t): player_attack(-1, st, t)
		weapon_anim.on_release = func(st): player_attack(-1, st)
		weapon_anim.on_prepare_hit = func(_st):
			if audio != null:
				audio.play(swish_sound(combat.player_fighter()))
		weapon_anim.on_show_weapons = func(on): ActorVisual.set_weapon_visible(player_body.active_model(), on)
		weapon_anim.on_show_carried_left = func(on):
			ActorVisual.set_carried_left_visible(player_body.model, on)
			ActorVisual.set_carried_left_visible(player_body.fp_model, on)
		weapon_anim.on_cast = func(): player_cast(-1, true)
		weapon_anim.on_arrow = func(on): _player_ammo(on)
	if player_body.active_model() != _weapon_model:      # przebudowa postaci / zmiana widoku – widoczność broni od nowa
		_weapon_model = player_body.active_model()
		ActorVisual.set_weapon_visible(_weapon_model, weapon_anim.weapons_shown)
	var want := player_weapon_type()
	if want != WeaponAnim.W_NONE and not weapon_anim.supported(want):
		want = WeaponAnim.W_NONE
	if bool(player_stats().get("knocked_down", false)) or game_state == "ended":
		return                                       # powalenie / śmierć: bez zmian stanu broni
	weapon_anim.update(want, _attack_hold >= 0.0, _player_weapon_speed())
	var wct: float = weapon_anim.controller_time()            # WeaponAnimationTime: cięciwa i strzała łuku/kuszy
	ActorVisual.drive_weapon_controllers(player_body.model, wct)
	ActorVisual.drive_weapon_controllers(player_body.fp_model, wct)

## Animacje broni NPC (dwunożny, szkielet z grupami broni): kontroler w meta węzła; AI w walce co klatkę zgłasza
## typ broni (mw_want_weapon) – bez zgłoszenia przez 30 klatek broń jest chowana.
func npc_weapon_anim(n: Node, wtype: int):
	var kind := String(n.get_meta("mw_actor", ""))
	if kind == "creature":
		# stworzenia z flagą „Weapon & Shield” i grupami broni (dwunożne – xbase_anim): jak NPC
		var crec: Dictionary = combat.fighter_of(n).get("rec", {})
		if not bool(crec.get("weapon_and_shield", false)):
			# bez broni w rękach: tylko czary i tylko z grupą „spellcast” (atronachy, duchy, wampiry Szóstego Domu)
			var cap := _death_player(n)
			if wtype != WeaponAnim.W_SPELL or cap == null or not cap.has_animation("spellcast"):
				if n.has_meta("mw_weapon_anim"):
					n.set_meta("mw_want_weapon", WeaponAnim.W_NONE)
				return null
			if n.has_meta("mw_weapon_anim") and not creature_attacking(n):
				var cwa = n.get_meta("mw_weapon_anim")
				cwa.la.text_key_listener = cwa._text_key       # po ataku pazurami (creature_attack) klucze znów dla czaru
	elif kind != "npc":
		return null
	var ap := _death_player(n)
	if ap == null:
		return null
	var wa = n.get_meta("mw_weapon_anim") if n.has_meta("mw_weapon_anim") else null
	lua_layers(String(n.get_meta("mw_sid", "")), AnimLayers.of(ap))
	if wa != null and (not is_instance_valid(wa.la.ap) or wa.la.ap != ap):
		wa.rebind(AnimLayers.of(ap))
	if wa == null:
		wa = WeaponAnim.new(AnimLayers.of(ap), kind == "npc" or bool(combat.fighter_of(n).get("rec", {}).get("bipedal", false)))
		wa.choose_attack = func(): return String(n.get_meta("mw_attack_type", "chop"))
		var wsid := String(n.get_meta("mw_sid", ""))
		wa.play_hook = func(g, pr, m, ad, sp, st, so, sp0, lp): return char_play(wsid, wa.la, g, pr, m, ad, sp, st, so, sp0, lp, false)
		wa.on_hit = func(st, t): _npc_weapon_hit(n, st, t)
		wa.on_release = func(st): _npc_weapon_release(n, st)
		wa.on_show_weapons = func(on): ActorVisual.set_weapon_visible(n.get_node_or_null("Model"), on)
		wa.on_show_carried_left = func(on): ActorVisual.set_carried_left_visible(n.get_node_or_null("Model"), on)
		wa.on_cast = func(): _npc_cast(n)
		n.set_meta("mw_weapon_anim", wa)
	if not wa.supported(wtype):
		return null
	n.set_meta("mw_want_weapon", wtype)
	n.set_meta("mw_want_frame", Engine.get_process_frames())
	return wa

## Klatka animacji broni NPC: AiCombatStorage::updateAttack – trzymanie ataku, dopóki zamach < siły docelowej.
func _update_npc_weapon(n: Node) -> void:
	if not n.has_meta("mw_weapon_anim"):
		return
	var wa = n.get_meta("mw_weapon_anim")
	if not is_instance_valid(wa.la.ap):                       # model przebudowany (ekwipunek, śmierć) od ostatniej klatki
		var nap := _death_player(n)
		if nap == null:
			return
		wa.rebind(AnimLayers.of(nap))
	var want := int(n.get_meta("mw_want_weapon", -1))
	if Engine.get_process_frames() - int(n.get_meta("mw_want_frame", 0)) > 30:
		want = WeaponAnim.W_NONE
		n.set_meta("mw_attack", false)
	var attacking := bool(n.get_meta("mw_attack", false))
	var w: Dictionary = combat.weapon(combat.fighter_of(n))
	if attacking and wa.state != wa.EQUIPPED:
		# updateAttack przed updateWeaponState tej samej klatki: siła = pierwszy zamach ≥ docelowy (sprawdzane po kroku
		# dawało puszczenie o klatkę później, czyli przy małej liczbie klatek zauważalnie mocniejsze ciosy)
		var wu: float = wa._wind_up()
		if wa.state <= wa.EQUIPPED or wu >= float(n.get_meta("mw_attack_strength", 1.0)) or wu == -1.0:
			attacking = false
			n.set_meta("mw_attack", false)
	wa.update(want, attacking, maxf(0.25, float(w.rec.get("speed", 1.0))) if not w.is_empty() else 1.0)
	ActorVisual.drive_weapon_controllers(n.get_node_or_null("Model"), wa.controller_time())

func _npc_weapon_hit(n: Node, strength: float, at: int) -> void:
	var target = n.get_meta("mw_attack_target", null)
	var f: Dictionary = combat.fighter_of(n)
	if target == null or not is_instance_valid(target) or f.is_empty() or combat.is_dead(f):
		return
	var tf: Dictionary = combat.fighter_of(target)
	if tf.is_empty():
		return
	# trafienie tylko, gdy cel jest w zasięgu i przed aktorem (Class::hit: getHitContact)
	if not npc_hit_contact(n, target, float(combat.reach(f, combat.weapon(f)))):
		return
	var mr: Dictionary = combat.melee(f, tf, at if at >= 0 else 0, strength)
	_cdiag({"ev": "weapon_hit", "actor": String(n.get_meta("mw_base", "")), "kind": String(n.get_meta("mw_actor", "")),
		"group": String(n.get_meta("mw_weapon_anim").group) if n.has_meta("mw_weapon_anim") else "", "strength": snappedf(strength, 0.01),
		"success": bool(mr.get("success", false))})

## Czar NPC na kluczu „<zasięg> release” (World::castSpell): akcja zapamiętana przy początku animacji.
func _npc_cast(n: Node) -> void:
	var act: Dictionary = n.get_meta("mw_cast_action", {})
	n.remove_meta("mw_cast_action")
	var f: Dictionary = combat.fighter_of(n)
	if act.is_empty() or f.is_empty() or combat.is_dead(f):
		return
	if bool(act.get("scripted", false)):
		var tg = act.get("target")
		scripted_cast(n, tg if tg is Node3D and is_instance_valid(tg) else n, String(act.spell))
		return
	var target = act.get("target")
	var tf: Dictionary = combat.fighter_of(target) if target != null and is_instance_valid(target) else {}
	var touch: Dictionary = ai.combat_ai._touched(n, target, tf, builder.actors.record("spell", String(act.spell).to_lower()).get("effects", [])) \
			if ai != null and not tf.is_empty() else {}
	var res: Dictionary = magic.cast_spell(f, String(act.spell), touch, -1, true)
	if bool(res.get("success", false)) and not (res.get("bolt", []) as Array).is_empty() and target != null and not _underwater(_torso(n)) \
			and is_instance_valid(target) and has_method("launch_bolt_from"):
		launch_bolt_from(n, target, f, res.bolt, res.source, res.get("spell", {}))

## getHitContact dla aktora AI (cel – tylko wróg z AiCombat): zasięg i różnica wysokości < zasięg broni, kąt poziomy
## (fCombatAngleXY) i pionowy (fCombatAngleZ – bez pływających i latających), linia wzroku.
func npc_hit_contact(n: Node3D, target: Node3D, reach_units: float) -> bool:
	if ai == null:
		return true
	var a := MWCoords.godot_to_mw(n.global_position)
	var b := MWCoords.godot_to_mw(target.global_position)
	if absf(a.z - b.z) >= reach_units or float(ai.combat_ai._distance(n, target)) >= reach_units:
		return false
	var z: float = ai.rot_z(n)
	var dir := Vector2(sin(z), cos(z))
	var to := Vector2(b.x - a.x, b.y - a.y).normalized()
	if to.dot(dir) <= 0.0 or absf(to.x * dir.y - to.y * dir.x) > float(combat._gmst("fCombatAngleXY", 60.0)) / 90.0:
		return false
	if not (n.has_method("can_move_by_z") and n.can_move_by_z()):
		var az := float(combat._gmst("fCombatAngleZ", 60.0)) / 90.0
		var eye := a + Vector3(0, 0, _half_extents(n).z * 2.0 * 0.85)
		var feet := (b - eye).normalized()
		var head := (b + Vector3(0, 0, _half_extents(target).z * 2.0) - eye).normalized()
		if -head.z > az or -feet.z < -az:
			return false
	return ai._los(n, target)

## Atak stworzenia w toku (grupa attackN jeszcze gra).
func creature_attacking(n: Node) -> bool:
	var cur: Dictionary = n.get_meta("mw_creature_attack", {})
	var ap := _death_player(n)
	return not cur.is_empty() and ap != null and AnimLayers.of(ap).has_state(String(cur.group))

## Wygląd po zmianie broni przez AI (ActionWeapon::prepare → NpcAnimation::updateParts): model broni w ręce, tarcza
## zdjęta przy broni dwuręcznej.
func refresh_actor_equipment(n: Node) -> void:
	var m: Node = n.get_node_or_null("Model")
	if m == null or builder == null or builder.actors == null:
		return
	var eq: Dictionary = combat.equipment(combat.fighter_of(n))
	builder.actors.swap_weapon(m, eq.get(EQ.SLOT_CARRIED_RIGHT, {}).get("rec", {}))
	if n.has_meta("mw_weapon_anim"):
		var wa = n.get_meta("mw_weapon_anim")
		ActorVisual.set_weapon_visible(m, wa.state != wa.NONE)
	if not eq.has(EQ.SLOT_CARRIED_LEFT):
		ActorVisual.set_carried_left_visible(m, false)

## Atak stworzenia bez grup broni (updateWeaponState: chooseRandomAttackAnimation – attackN / swimattackN):
## grupa od „start” do „stop”, priorytet Weapon, całe ciało, bez zamachu (siła prepareHit: min(1, 0,1 + los)),
## trafienie na kluczu „hit”, a gdy go nie ma – na „start”; attack1/2/3 → chop/slash/thrust, dźwięk zamachu.
## Zwraca 0 – brak animacji (dawna ścieżka), 1 – atak rozpoczęty, 2 – poprzedni atak w toku.
## spell – czar stworzenia bez grupy „spellcast” (albo bez kluczy jego zasięgu): zawsze attack1 / swimattack1 (0.52), bez ciosu;
## czar rzuca od razu wywołujący (brak klucza „release”).
func creature_attack(n: Node, target: Node, spell := false) -> int:
	if String(n.get_meta("mw_actor", "")) != "creature":
		return 0
	var ap := _death_player(n)
	if ap == null:
		return 0
	var la = AnimLayers.of(ap)
	var cur: Dictionary = n.get_meta("mw_creature_attack", {})
	if not cur.is_empty() and la.has_state(String(cur.group)):
		return 2
	var group := ""
	if bool(n.get("swimming")):
		group = _random_group(ap, "swimattack") if not spell else ("swimattack1" if ap.has_animation("swimattack1") else "")
	if group.is_empty():
		group = _random_group(ap, "attack") if not spell else "attack1"
	if group.is_empty() or not ap.has_animation(group):
		return 0
	var has_hit := false
	for k in ap.get_animation(group).get_meta("mw_text_keys", []):
		if String(k[1]) == "hit":
			has_hit = true
	n.set_meta("mw_creature_attack", {"group": group, "target": target, "hit_key": has_hit, "ready": not spell})
	la.text_key_listener = func(g, key, _t): _creature_key(n, g, key)
	if not char_play(String(n.get_meta("mw_sid", "")), la, group, AnimLayers.PRIORITY_WEAPON, AnimLayers.MASK_ALL, true, 1.0, "start", "stop", 0.0, 0, false):
		n.remove_meta("mw_creature_attack")
		return 0
	_cdiag({"ev": "creature_attack", "group": group, "hit_key": has_hit, "actor": String(n.get_meta("mw_base", ""))})
	return 1

var _cdiag_t := 0.0
## Co 0,25 s: stworzenia dwunożne we wczytanych komórkach – grupa ruchu, tempo, położenie stopy względem aktora
## (zmiana = nogi się ruszają).
func _combat_diag_tick(dt: float) -> void:
	_cdiag_t += dt
	if _cdiag_t < 0.25:
		return
	_cdiag_t = 0.0
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			var m: Node = n.get_node_or_null("Model")
			if m == null or not m.has_meta("mw_bipedal"):
				continue
			var ap := _death_player(n)
			var foot := m.find_child("Bip01 L Foot", true, false) as Node3D
			var fp := (n as Node3D).global_transform.affine_inverse() * foot.global_position if foot != null else Vector3.ZERO
			var sk := m.find_children("*", "Skeleton3D", true, false)
			var fb := -1
			if not sk.is_empty():
				fb = (sk[0] as Skeleton3D).find_bone("Bip01 L Foot")
			_cdiag({"ev": "bipedal", "actor": String(n.get_meta("mw_base", "")), "anim": String(ap.current_animation) if ap != null else "",
				"speed": snappedf(ap.speed_scale, 0.01) if ap != null else 0.0,
				"vel": snappedf(Vector2((n as CharacterBody3D).velocity.x, (n as CharacterBody3D).velocity.z).length(), 0.01) if n is CharacterBody3D else 0.0,
				"foot_node": foot != null, "foot_bone": fb, "foot": [snappedf(fp.x, 0.01), snappedf(fp.y, 0.01), snappedf(fp.z, 0.01)],
				"weapon": "none" if m.find_child("MWWeapon", true, false) == null else ("shown" if (m.find_child("MWWeapon", true, false) as Node3D).is_visible_in_tree() else "hidden"),
				"shield": m.find_child("MWShield", true, false) != null,
				"wa_state": int(n.get_meta("mw_weapon_anim").state) if n.has_meta("mw_weapon_anim") else -1})

## Wiersz diagnostyki walki (tylko liczby i identyfikatory rekordów).
func _cdiag(row: Dictionary) -> void:
	if combat_diag:
		row["t"] = snappedf(Time.get_ticks_msec() / 1000.0, 0.01)
		print("MWGODOT_COMBAT ", JSON.stringify(row))

func _creature_key(n: Node, group: String, key: String) -> void:
	if not is_instance_valid(n) or not n.has_meta("mw_creature_attack"):
		return
	var cur: Dictionary = n.get_meta("mw_creature_attack")
	if group != String(cur.group) or not bool(cur.ready):
		return
	if not ((key == "hit") or (key == "start" and not bool(cur.hit_key))):
		return
	cur.ready = false
	var f: Dictionary = combat.fighter_of(n)
	var target = cur.get("target")
	if f.is_empty() or combat.is_dead(f):
		return
	if audio != null:
		audio.play(swish_sound(f), (n as Node3D).global_position)     # playSwishSound
	if target == null or not is_instance_valid(target):
		return
	var tf: Dictionary = combat.fighter_of(target)
	if tf.is_empty():
		return
	var d: float = ai.combat_ai._distance(n, target) if ai != null else 0.0
	if not npc_hit_contact(n, target, float(combat.reach(f, combat.weapon(f)))):
		return                                   # getHitContact: poza zasięgiem albo z boku – chybienie
	var num := group.trim_prefix("swim").trim_prefix("attack")
	var at: int = {"1": 0, "2": 1, "3": 2}.get(num, 0)
	var mr: Dictionary = combat.melee(f, tf, at, minf(1.0, 0.1 + randf()))
	_cdiag({"ev": "creature_hit", "key": key, "group": group, "dist": snappedf(d, 0.1), "success": bool(mr.get("success", false)),
		"blocked": bool(mr.get("blocked", false))})

## World::castSpell(actor, manualSpell = true) dla Cast/ExplodeSpell (AiCast): zawsze udany, bez magii i postępu;
## efekty „na siebie” – rzucający, „dotyk” – cel, „cel” – pocisk do celu (ExplodeSpell: cel = rzucający – wybuch
## w miejscu rzucającego: efekty na niego i obszar).
func scripted_cast(n: Node3D, target: Node3D, spell_id: String) -> void:
	var f: Dictionary = combat.fighter_of(n)
	var sp: Dictionary = builder.actors.record("spell", spell_id.to_lower())
	if f.is_empty() or sp.is_empty() or magic == null:
		return
	var tf: Dictionary = combat.fighter_of(target) if target != null and target != n else f
	var src := {"id": spell_id.to_lower(), "name": String(sp.get("name", spell_id)), "kind": "spell"}
	var self_list: Array = magic.by_range(sp.get("effects", []), magic.RT_SELF)
	var touch: Array = magic.by_range(sp.get("effects", []), magic.RT_TOUCH)
	var tgt: Array = magic.by_range(sp.get("effects", []), 2)
	var at = magic.cast_hit_pos(f, tf)
	if not self_list.is_empty():
		magic.inflict(f, f, src, self_list, sp)
		magic.explode(self_list, magic.RT_SELF, at, f, f, src, sp)
	if not touch.is_empty() and not tf.is_empty():
		magic.inflict(tf, f, src, touch, sp)
		magic.explode(touch, magic.RT_TOUCH, at, f, tf, src, sp)
	if tgt.is_empty() or _underwater(_torso(n)):       # pod wodą aktor nie wystrzeli pocisku
		return
	if target != null and target != n and is_instance_valid(target):
		launch_bolt_from(n, target, f, tgt, src, sp)
	else:
		# cel = rzucający: pocisk leci pod nogi i wybucha o podłoże (rzucający poza trafieniem i obszarem)
		explode_bolt({"bolt": tgt, "att": f, "source": src, "spell": sp}, n.global_position, {})

## World::isUnderwater: punkt (Godot) poniżej poziomu wody komórki gracza.
func _underwater(p: Vector3) -> bool:
	return player != null and float(player.water_level) > -1e20 and p.y < float(player.water_level)

func _npc_weapon_release(n: Node, strength: float) -> void:
	_cdiag({"ev": "npc_shoot", "strength": snappedf(strength, 0.01), "actor": String(n.get_meta("mw_base", ""))})
	var target = n.get_meta("mw_attack_target", null)
	if target != null and is_instance_valid(target) and has_method("npc_shoot"):
		npc_shoot(n, target, combat.fighter_of(n), clampf(strength, 0.0, 1.0) if strength >= 0.0 else 1.0)

## Czar gracza z animacją spellcast (zaklęcia; przedmioty magiczne – bez animacji, [Game] use magic item
## animations wyłączone): rzut na kluczu „<zasięg> release”. Fałsz – brak animacji (rzut od razu, jak dotąd).
var _casting_spell := ""              # czar gracza w trakcie animacji (magia już pobrana)

func _player_cast_animated() -> bool:
	_rebind_weapon_anim()
	if weapon_anim == null or not weapon_anim.supported(WeaponAnim.W_SPELL):
		return false
	var sel := selected_magic()
	if sel.is_empty() or String(sel.get("kind", "")) != "spell":
		return false
	if weapon_anim.state != WeaponAnim.EQUIPPED or weapon_anim.weapon_type != WeaponAnim.W_SPELL:
		return true                                    # dobycie / poprzedni czar w toku – przycisk pominięty
	var sp: Dictionary = builder.actors.record("spell", String(sel.id).to_lower())
	var effs: Array = sp.get("effects", [])
	if effs.is_empty() or bool(player_stats().get("knocked_down", false)):
		return false
	# World::startSpellCast: moc już użyta – komunikat, bez animacji; brak magii – animacja i efekty bez rzucenia
	var st := spell_cast_state(combat.player_fighter(), String(sel.id))
	if st == CAST_POWER_USED:
		_toast(dialogue.gmst_text("sPowerAlreadyUsed", "You have already used this power today.") if dialogue != null else "You have already used this power today.", 2.0)
		return true
	if not weapon_anim.cast(int((effs[0] as Dictionary).get("range", 0)), st == CAST_OK):
		return false
	_casting_spell = String(sel.id).to_lower()       # setSelectedSpell na początku animacji: zmiana wyboru w trakcie nic nie zmienia
	if st == CAST_OK:
		magic.pay_spell(combat.player_fighter(), _casting_spell)
	elif st == CAST_NO_MAGICKA:
		_toast(dialogue.gmst_text("sMagicInsufficientSP", "You do not have enough magicka.") if dialogue != null else "You do not have enough magicka.", 2.0)
	if spell_vfx != null:
		spell_vfx.play_casting(combat.player_fighter(), effs, st == CAST_OK)
	return true

## World::startSpellCast: wynik przed animacją rzucania – 0 udane, 1 za mało magii, 2 moc już użyta.
const CAST_OK := 0
const CAST_NO_MAGICKA := 1
const CAST_POWER_USED := 2
func spell_cast_state(f: Dictionary, spell_id: String) -> int:
	var sp: Dictionary = builder.actors.record("spell", spell_id.to_lower())
	if sp.is_empty() or magic == null:
		return CAST_OK
	var typ := int(sp.get("spell_type", 0))
	var cost: int = magic.spell_cost(sp) if typ == 0 else 0
	if cost > 0 and magic.magicka(f) < float(cost) and not magic.god(f):
		return CAST_NO_MAGICKA
	if typ == 1 and not magic.can_use_power(f, spell_id):
		return CAST_POWER_USED
	return CAST_OK

func _player_weapon_speed() -> float:
	var w: Dictionary = combat.weapon(combat.player_fighter()) if combat != null else {}
	return maxf(0.25, float(w.rec.get("speed", 1.0))) if not w.is_empty() else 1.0

## Typ ataku gracza (getMovementBasedAttackType / [Game] best attack): 0 rąbanie, 1 cięcie, 2 pchnięcie.
func _player_attack_type() -> int:
	var w: Dictionary = combat.weapon(combat.player_fighter())
	if bool(settings.get("best_attack", false)):
		return best_attack_type(w) if not w.is_empty() else randi() % 3
	var mv: Vector2 = player.move_input
	if absf(mv.y) > absf(mv.x) + 0.2:
		return 2
	if absf(mv.x) > absf(mv.y) + 0.2:
		return 1
	return 0

func player_ready_to_block() -> bool:
	return weapon_drawn and _attack_hold < 0.0

func _equipment() -> Dictionary:
	var st := player_stats()
	if not st.get("equipment") is Dictionary:
		st["equipment"] = {}
	return st.equipment

## Miejsca dla przedmiotu (InventoryStore: broń w prawej ręce, amunicja, zbroja wg typu, tarcza i światło w lewej,
## ubrania wg typu, pierścienie – lewy, potem prawy).
func item_slots(id: String) -> Array:
	var it: Dictionary = interaction.inventory.item(id)
	if it.is_empty():
		return []
	match String(it.kind):
		"weapon":
			var t := int(it.rec.get("weapon_type", 0))
			return [EQ.SLOT_AMMUNITION] if t in [12, 13] else [EQ.SLOT_CARRIED_RIGHT]
		"armor":
			var at := int(it.rec.get("armor_type", -1))
			return [EQ.ARMOR_SLOTS[at]] if EQ.ARMOR_SLOTS.has(at) else []
		"clothing":
			return EQ.CLOTHING_SLOTS.get(int(it.rec.get("clothing_type", -1)), [])
		"light":
			return [EQ.SLOT_CARRIED_LEFT] if bool(it.rec.get("carry", false)) else []
		"lockpick", "probe":
			return [EQ.SLOT_CARRIED_RIGHT]              # wytrych/sonda w prawej ręce (etap 8: Security)
	return []

func equipped_slot_of(id: String) -> int:
	var eq := _equipment()
	var k := id.to_lower()
	for s in eq:
		if String(eq[s].id) == k:
			return int(s)
	if not k.contains("#"):                  # identyfikator rekordu (skrypty): też egzemplarz o niepełnym stanie
		for s in eq:
			if interaction.inventory.base_id(String(eq[s].id)) == k:
				return int(s)
	return -1

## Załóż przedmiot gracza. Broń dwuręczna zdejmuje tarczę i odwrotnie (okno ekwipunku – InventoryWindow::useItem);
## resolve = false – jak sama ActionEquip (przedmioty przywołane): bez zdejmowania kolidującej broni/tarczy.
## → komunikat ("" = gotowe)
func equip_item(id: String, resolve := true, force := false) -> String:
	var k := id.to_lower()
	if interaction.inventory.count_of("player", {}, k) <= 0 and not k.contains("#"):
		# identyfikator rekordu: egzemplarz o niepełnym stanie („id#c:N”), jeśli tylko taki jest
		for e in interaction.inventory.contents("player", {}):
			if int(e.count) > 0 and interaction.inventory.base_id(String(e.id)) == k:
				k = String(e.id)
				break
	k = interaction.inventory.resolve_id("player", interaction.inventory.contents("player", {}), k)
	if k.is_empty():
		return "You do not have this item."
	var slots := item_slots(k)
	if slots.is_empty():
		return "This item cannot be equipped."
	# ActionEquip (bez force) → Armor/Clothing::canBeEquipped: rasa zwierzęca nie założy pełnego hełmu
	# (sNotifyMessage13) ani butów (sNotifyMessage14 – pancerz, sNotifyMessage15 – odzież); komunikat i bez zmian
	if not force:
		var deny := _equip_denied(k)
		if not deny.is_empty():
			if dialogue != null:
				_toast(dialogue.gmst_text(deny, deny))
			return deny
	var eq := _equipment()
	# ActionEquip: pierwsze wolne miejsce; wszystkie zajęte (pierścienie) – przesunięcie o jedno ku początkowi i nowy
	# przedmiot na ostatnim
	for s0 in slots:
		if eq.has(str(s0)) and String(eq[str(s0)].id) == k:
			return ""                            # już założony
	var slot: int = slots[0]
	if slots.size() > 1:
		slot = -1
		for s0 in slots:
			if not eq.has(str(s0)):
				slot = int(s0)
				break
		if slot < 0:
			for i in slots.size() - 1:
				eq[str(slots[i])] = eq[str(slots[i + 1])]
			slot = int(slots[-1])
			eq.erase(str(slot))
	var it: Dictionary = interaction.inventory.item(k)
	if resolve and slot == EQ.SLOT_CARRIED_RIGHT and int(it.rec.get("weapon_type", 0)) in EQ.WEAPON_TWO_HANDED:
		eq.erase(str(EQ.SLOT_CARRIED_LEFT))
	if resolve and slot == EQ.SLOT_CARRIED_LEFT and eq.has(str(EQ.SLOT_CARRIED_RIGHT)):
		var w: Dictionary = interaction.inventory.item(String(eq[str(EQ.SLOT_CARRIED_RIGHT)].id))
		if not w.is_empty() and int(w.rec.get("weapon_type", 0)) in EQ.WEAPON_TWO_HANDED:
			eq.erase(str(EQ.SLOT_CARRIED_RIGHT))
	var prev := equipped_slot_of(k)
	if prev >= 0 and interaction.inventory.count_of("player", {}, k) <= 1:
		eq.erase(str(prev))
	eq[str(slot)] = {"id": k, "health": -1.0}
	interaction.inventory.sync_stacks("player")      # założona sztuka – osobny stos, zdjęta wraca do pasującego
	k = String(eq[str(slot)].id)
	_weight_cache = -1.0
	if scripts != null:
		scripts.item_equipped(k)             # OnPCEquip
	return ""

## canBeEquipped: broń, wytrych i sonda w trakcie ciosu lub rzucania przy otwartym oknie (sCantEquipWeapWarning; amunicja
## do dobytego łuku – można), zniszczona broń i pancerz (sInventoryMessage1), rasa zwierzęca.
func _equip_denied(k: String) -> String:
	var it: Dictionary = interaction.inventory.item(k)
	if it.is_empty():
		return ""
	var kind := String(it.kind)
	var busy: bool = weapon_anim != null and weapon_anim.state in [WeaponAnim.WINDUP, WeaponAnim.RELEASE, WeaponAnim.ATTACK_END, WeaponAnim.CASTING]
	if kind in ["weapon", "lockpick", "probe"] and busy and gui != null and gui.is_gui_mode():
		var casting: bool = weapon_anim.state == WeaponAnim.CASTING
		if kind != "weapon":
			if not casting:
				return "sCantEquipWeapWarning"
		elif weapon_drawn:
			var w: Dictionary = combat.weapon(combat.player_fighter())
			var aw := int(w.rec.get("weapon_type", -1)) if not w.is_empty() else -1
			var t := int(it.rec.get("weapon_type", 0))
			var ranged := aw in [9, 10]
			var same := aw == 9 and t == 12 or aw == 10 and t == 13
			if ranged and not same or not t in [12, 13]:
				return "sCantEquipWeapWarning"
	if kind in ["weapon", "armor"] and not int(it.rec.get("weapon_type", 0)) in [11, 12, 13] \
			and interaction.inventory.max_charge(it.rec) > 0.0 and interaction.inventory.charge_of(k) == 0.0:
		return "sInventoryMessage1"
	return _beast_equip_message(it)

func _beast_equip_message(it: Dictionary) -> String:
	if it.is_empty() or not String(it.get("kind", "")) in ["armor", "clothing"]:
		return ""
	var race: Dictionary = builder.actors.record("race", String(player_stats().get("race", ""))) if builder != null else {}
	if not bool(race.get("beast", false)):
		return ""
	for p in (it.get("rec", {}) as Dictionary).get("parts", []):
		var prt := int(p.get("part", -1))
		if prt == EQ.PRT_HEAD:
			return "sNotifyMessage13"
		if prt == EQ.PRT_LFOOT or prt == EQ.PRT_RFOOT:
			return "sNotifyMessage14" if String(it.kind) == "armor" else "sNotifyMessage15"
	return ""

func unequip_slot(slot: int) -> void:
	if _equipment().erase(str(slot)):
		interaction.inventory.sync_stacks("player")

## Zdejmuje założone rzeczy, których gracz już nie ma (sprzedane, odłożone).
func _check_equipment() -> void:
	var eq := _equipment()
	var have := {}
	for e in interaction.inventory.contents("player", {}):
		have[String(e.id)] = true
	for s in eq.keys():
		if not have.has(String(eq[s].id)):
			eq.erase(s)
	interaction.inventory.sync_stacks("player")

## Cel ataku wręcz (getHitContact): najbliższy żywy aktor w zasięgu, przed graczem (kąty fCombatAngleXY/Z),
## w linii wzroku.
func melee_target(reach_units: float) -> Dictionary:
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return {}
	var upm := MWCoords.UNITS_PER_METER
	var pmw := MWCoords.godot_to_mw(player.global_position)
	var fwd := -cam.global_transform.basis.z
	var dir_xy := Vector2(fwd.x, -fwd.z).normalized()           # MW: x, y (y = −z Godota)
	var vert := fwd.y
	var axy := float(combat._gmst("fCombatAngleXY", 60.0)) / 90.0
	var az := float(combat._gmst("fCombatAngleZ", 60.0)) / 90.0
	var eye := pmw + Vector3(0, 0, 128.0 * 0.85)
	var best := {}
	var best_d := INF
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if not n.has_meta("mw_actor") or n.get_meta("mw_disabled", false):
				continue
			var f: Dictionary = combat.fighter_of(n)
			if f.is_empty() or combat.is_dead(f):
				continue
			var tmw := MWCoords.godot_to_mw((n as Node3D).global_position)
			var he := _half_extents(n)
			var dist := tmw.distance_to(pmw) - 29.0 - he.y
			if dist >= best_d or absf(pmw.z - tmw.z) >= reach_units or dist >= reach_units:
				continue
			var to := Vector2(tmw.x - pmw.x, tmw.y - pmw.y).normalized()
			if to.dot(dir_xy) <= 0.0 or absf(to.x * dir_xy.y - to.y * dir_xy.x) > axy:
				continue
			var feet := (tmw - eye).normalized()
			var head := (tmw + Vector3(0, 0, he.z * 2.0) - eye).normalized()
			if vert - head.z > az or vert - feet.z < -az:
				continue
			if not _line_of_sight(cam.global_position, (n as Node3D).global_position + Vector3(0, he.z / upm, 0), n):
				continue
			best_d = dist
			best = f
	return best

## Połowa wymiarów aktora w jednostkach MW (OpenMW: kształt kolizji; tu: NPC – stałe, stworzenie – z modelu).
func _half_extents(n: Node) -> Vector3:
	# pudełko kolizji aktora (PhysicsSystem::getHalfExtents) – z Bounding Box modelu, ze skalą rasy
	var col := n.get_node_or_null("Capsule") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var sz := (col.shape as BoxShape3D).size * col.global_basis.get_scale() * MWCoords.UNITS_PER_METER * 0.5
		return Vector3(sz.x, sz.z, sz.y)
	if String(n.get_meta("mw_actor", "")) == "npc":
		return Vector3(29.0, 29.0, 64.0)
	var aabb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	if first:
		return Vector3(32.0, 32.0, 48.0)
	var s := aabb.size * MWCoords.UNITS_PER_METER * 0.5
	return Vector3(s.x, s.z, s.y)

func _line_of_sight(from: Vector3, to: Vector3, target: Node) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = MWCoords.MASK_WORLD
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var r := MWTravel.ref_of(hit.collider)
	return r == target or (r != null and r.has_meta("mw_actor"))

func _attack_strength() -> float:
	return clampf(_attack_hold / ATTACK_WINDUP_SECONDS, 0.0, 1.0)

## getBestAttack (character.cpp): suma min + max obrażeń; równe – cięcie, potem pchnięcie ≥, cięcie ≥, rąbanie.
## → 0 rąbanie, 1 cięcie, 2 pchnięcie.
static func best_attack_type(w: Dictionary) -> int:
	var sum := func(k: String) -> int:
		var a: Array = w.rec.get(k, [0, 0])
		return int(a[0]) + int(a[1]) if a.size() >= 2 else 0
	var slash: int = sum.call("slash")
	var chop: int = sum.call("chop")
	var thrust: int = sum.call("thrust")
	if slash == chop and slash == thrust:
		return 1
	if thrust >= chop and thrust >= slash:
		return 2
	if slash >= chop and slash >= thrust:
		return 1
	return 0

## Atak gracza po puszczeniu przycisku: broń biała/wręcz albo strzał (łuk, kusza, broń rzucana).
## anim_strength/anim_type ≥ 0 – trafienie z animacji broni (klucz „hit”, siła z zamachu; świst już w prepareHit).
func player_attack(roll := -1, anim_strength := -1.0, anim_type := -1) -> Dictionary:
	var strength := _attack_strength() if anim_strength < 0.0 else anim_strength
	_attack_hold = -1.0
	if bool(player_stats().get("knocked_down", false)):
		return {"success": false}                 # powalony gracz nie atakuje (CharacterController)
	var att: Dictionary = combat.player_fighter()
	var w: Dictionary = combat.weapon(att)
	var wt := int(w.rec.get("weapon_type", -1)) if not w.is_empty() else -1
	if wt in [9, 10, 11]:
		return _shoot(att, w, wt, strength)
	var mv: Vector2 = player.move_input
	var at := 0
	if bool(settings.get("best_attack", false)):
		# CharacterController: [Game] best attack – getBestAttack broni (bez broni – losowo)
		at = best_attack_type(w) if not w.is_empty() else randi() % 3
	elif absf(mv.y) > absf(mv.x) + 0.2:
		at = 2
	elif absf(mv.x) > absf(mv.y) + 0.2:
		at = 1
	if anim_type >= 0:
		at = anim_type
	var target := melee_target(combat.reach(att, w))
	if audio != null and anim_strength < 0.0:
		audio.play(swish_sound(att))
	var r: Dictionary = combat.melee(att, target, at, strength, roll)
	r["target"] = target.get("sid", "")
	return r

## Strzał: łuk/kusza zużywa amunicję z miejsca amunicji, broń rzucana – siebie; pocisk leci prosto z grawitacją
## 0,1 × (ProjectileManager), prędkość fProjectileMin…MaxSpeed (rzucana: fThrownWeaponMin…MaxSpeed) × siła.
func _shoot(att: Dictionary, w: Dictionary, wt: int, strength: float) -> Dictionary:
	if magic != null:
		magic.break_invisibility(att)             # CharacterController: zwolnienie ataku
	var ammo := w
	if wt != 11:
		var a: Dictionary = combat.equipment(att).get(EQ.SLOT_AMMUNITION, {})
		if a.is_empty() or int(a.rec.get("weapon_type", -1)) != (12 if wt == 9 else 13):
			return {"success": false, "no_ammo": true}
		ammo = a
	interaction.inventory.remove("player", {}, String(ammo.id), 1)
	set_fatigue_after_attack(att, w, strength)
	var mn := float(combat._gmst("fThrownWeaponMinSpeed" if wt == 11 else "fProjectileMinSpeed", 400.0))
	var mx := float(combat._gmst("fThrownWeaponMaxSpeed" if wt == 11 else "fProjectileMaxSpeed", 3000.0))
	var speed := (mn + (mx - mn) * strength) / MWCoords.UNITS_PER_METER
	var cam := player.get_node("Camera3D") as Camera3D
	var nd := Node3D.new()
	nd.name = "Projectile"
	add_child(nd)
	nd.global_position = cam.global_position - cam.global_transform.basis.z * 0.5
	_projectile_model(nd, ammo)
	_orient_projectile(nd, -cam.global_transform.basis.z)
	projectiles.append({"node": nd, "vel": -cam.global_transform.basis.z * speed, "att": att, "launcher": w,
		"ammo": ammo, "strength": strength, "life": 10.0})
	return {"success": true, "shot": true}

func set_fatigue_after_attack(att: Dictionary, w: Dictionary, strength: float) -> void:
	combat.set_fatigue(att, combat.fatigue(att) - combat.attack_fatigue(att, w, strength))

func _update_combat(dt: float) -> void:
	if _attack_hold >= 0.0:
		_attack_hold += dt
	if projectiles.is_empty():
		return
	var g := 9.8 * 64.0 * 0.1 / MWCoords.UNITS_PER_METER
	for p in projectiles.duplicate():
		if not is_instance_valid(p.node):        # usunięty podczas tej pętli (trafienie → skrypt, zmiana komórki)
			projectiles.erase(p)
			continue
		var nd: Node3D = p.node
		var from := nd.global_position
		if not p.has("bolt"):
			p.vel.y -= g * dt
		var to: Vector3 = from + p.vel * dt
		p.life -= dt
		var shooter = p.get("shooter", player)
		if p.has("bolt") and not (shooter != null and is_instance_valid(shooter)) \
				or p.has("bolt") and not p.att.is_empty() and combat.is_dead(p.att):
			_end_projectile(p)                    # moveMagicBolts: rzucający zniknął albo nie żyje
			continue
		if not is_instance_valid(shooter):
			shooter = null
		var valid := _valid_targets(shooter)
		var hit_actor := _projectile_actor(from, to, shooter, valid)
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = MWCoords.MASK_WORLD
		var ex: Array[RID] = _collision_rids(shooter) if shooter != null else ([] as Array[RID])
		q.exclude = ex
		var wall := player.get_world_3d().direct_space_state.intersect_ray(q)
		for k in 8:                              # ProjectileConvexCallback: aktor spoza celów strzelca – pocisk przelatuje
			if wall.is_empty() or valid.is_empty():
				break
			var wr: Node = player if wall.collider == player else MWTravel.ref_of(wall.collider as Node)
			if wr == null or not (wr == player or wr.has_meta("mw_actor")) or wr in valid:
				break
			ex.append(wall.rid)
			q.exclude = ex
			wall = player.get_world_3d().direct_space_state.intersect_ray(q)
		# ProjectileConvexCallback: pocisk trafia aktora, w którego obiekt kolizji (prostopadłościan z Bounding Box)
		# uderzył – nie tylko gdy przecina wymiary modelu; bez tego strzała zatrzymana na kształcie aktora
		# znikała bez trafienia (sprawdzone na danych: szczur, 2 z 3 strzał)
		if hit_actor.is_empty() and not wall.is_empty():
			hit_actor = _projectile_body_actor(wall.get("collider"), shooter)
		# PhysicsSystem: płaszczyzna wody koliduje z pociskami (CollisionType_Water → setHitWater); trafienie
		# w wodę – emitWaterRipple w miejscu trafienia (ProjectileManager::moveProjectiles)
		var wl: float = float(player.water_level) if player != null else -INF
		if wl > -1e20 and (from.y - wl) * (to.y - wl) < 0.0 and hit_actor.is_empty():
			var wt: float = (from.y - wl) / (from.y - to.y)
			var wp: Vector3 = from.lerp(to, wt)
			if wall.is_empty() or from.distance_to(wp) < from.distance_to(wall.position):
				wall = {"position": wp, "water": true}
		if bool(wall.get("water", false)) and envr != null:
			envr.emit_water_ripple(wall.position)          # Water::emitRipple (shader albo cząsteczki)
		if p.has("bolt"):
			if p.life <= 0.0 and hit_actor.is_empty() and wall.is_empty():
				_end_projectile(p)                 # poza wczytanym światem: bez wybuchu
			elif not hit_actor.is_empty() or not wall.is_empty():
				p["hit_object"] = MWTravel.ref_of(wall.collider as Node) if hit_actor.is_empty() and wall.get("collider") is Node else null
				explode_bolt(p, wall.get("position", to) if hit_actor.is_empty() else to, hit_actor)
				_end_projectile(p)
			else:
				nd.global_position = to
			continue
		if not hit_actor.is_empty():
			combat.projectile_hit(p.att, hit_actor, p.launcher, p.ammo, float(p.strength), -1, to)
			_end_projectile(p)
		elif not wall.is_empty() or p.life <= 0.0:
			if not wall.is_empty():
				combat.projectile_miss(p.att, p.launcher, p.ammo, wall.position)   # projectileHit bez celu: zużycie łuku/kuszy
			_end_projectile(p)
		else:
			nd.global_position = to
			_orient_projectile(nd, p.vel)             # moveProjectiles: setAttitude(lookAt(velocity))

## ProjectileManager::launchProjectile: model strzały/bełtu/broni rzucanej (bez kolizji), poświata zaklęcia.
func _projectile_model(nd: Node3D, ammo: Dictionary) -> void:
	if models == null or ammo.is_empty():
		return
	var o: Dictionary = db.get_object(String(ammo.get("id", ""))) if db != null else {}
	var glb := String(o.get("glb", ""))
	if glb.is_empty() or not bool(o.get("glb_ok", true)):
		return
	var m: Node3D = models.instantiate(glb)
	if m == null:
		return
	MWCellBuilder._strip_collision(m)
	m.name = "Model"
	nd.add_child(m)
	var gc = preload("res://scripts/mw/mw_glow.gd").enchantment_color(ammo.get("rec", {}), builder.actors.record)
	if gc is Color:
		preload("res://scripts/mw/mw_glow.gd").apply(m, gc, models.data_root)

## lookAt (projectilemanager.cpp): oś +Y modelu MW (−Z Godota) wzdłuż prędkości, bez przechyłu (góra – pion).
func _orient_projectile(nd: Node3D, v: Vector3) -> void:
	if v.length() < 1e-4:
		return
	var d := v.normalized()
	if absf(d.y) > 0.9999:
		nd.global_basis = Basis(Vector3(1, 0, 0), PI / 2.0 * signf(d.y))
		return
	nd.look_at(nd.global_position + d, Vector3.UP)

## Aktor na odcinku lotu pocisku (odległość od osi aktora < połowa szerokości, na wysokości aktora).
func _projectile_actor(a: Vector3, b: Vector3, shooter: Node = null, valid := []) -> Dictionary:
	if shooter != player and player != null and (valid.is_empty() or player in valid):
		var pc := player.global_position + Vector3(0, 0.9, 0)
		var pp := Geometry3D.get_closest_point_to_segment(pc, a, b)
		if Vector2(pp.x - pc.x, pp.z - pc.z).length() <= 0.4 and absf(pp.y - pc.y) <= 0.95:
			return combat.player_fighter()
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if not n.has_meta("mw_actor") or n.get_meta("mw_disabled", false) or n == shooter or not (valid.is_empty() or n in valid):
				continue
			var he := _half_extents(n) / MWCoords.UNITS_PER_METER
			var c := (n as Node3D).global_position + Vector3(0, he.z, 0)
			var p := Geometry3D.get_closest_point_to_segment(c, a, b)
			if Vector2(p.x - c.x, p.z - c.z).length() <= he.x and absf(p.y - c.y) <= he.z:
				var f: Dictionary = combat.fighter_of(n)
				if not f.is_empty() and not combat.is_dead(f):
					return f
	return {}

## Projectile::setValidTargets: pociski aktora AI trafiają tylko cele jego walki (getCombatTargets); gracz, obiekt
## albo aktor poza walką – każdego (pusta lista).
func _valid_targets(shooter) -> Array:
	var out := []
	if shooter == null or shooter == player or ai == null or not shooter.has_meta("mw_actor"):
		return out
	for sid in ai.combat_ai._combat_targets(shooter):
		var n: Node = player if String(sid) == "player" else ref_node(String(sid))
		if n != null:
			out.append(n)
	return out

func _collision_rids(n: Node) -> Array[RID]:
	var out: Array[RID] = []
	if n is CollisionObject3D:
		out.append((n as CollisionObject3D).get_rid())
	if n != player and not n.has_meta("mw_actor"):
		for c in n.find_children("*", "CollisionObject3D", true, false):
			out.append((c as CollisionObject3D).get_rid())
	return out

## Aktor, do którego należy obiekt kolizji trafiony przez pocisk (CollisionType_Actor); nie strzelający
## (ProjectileConvexCallback: „don't hit the caster”), nie martwy ani wyłączony.
func _projectile_body_actor(collider: Object, shooter: Node) -> Dictionary:
	if collider == null or not is_instance_valid(collider):
		return {}
	if collider == player:
		return combat.player_fighter() if shooter != player else {}
	var r := MWTravel.ref_of(collider as Node)
	if r == null or r == shooter or not r.has_meta("mw_actor") or r.get_meta("mw_disabled", false):
		return {}
	var f: Dictionary = combat.fighter_of(r)
	return f if not f.is_empty() and not combat.is_dead(f) else {}

func _end_projectile(p: Dictionary) -> void:
	projectiles.erase(p)
	if is_instance_valid(p.node):
		p.node.queue_free()

## Aktor zaatakowany przez gracza (MechanicsManager::actorAttacked): odpowiada walką (etap 8c); napaść jako
## przestępstwo – etap 8d (on_assault).
func on_actor_attacked(f: Dictionary) -> void:
	if ai == null or f.get("node") == null or not is_instance_valid(f.node) or combat.is_dead(f):
		return
	if not ai.in_combat_with(f.node, "player"):      # inCombat sprzed zgłoszenia napaści (0.52)
		if has_method("on_assault"):
			call("on_assault", f)
		# actorAttacked: aktor z OnPCHitMe w skrypcie i Fight 0 nie oddaje graczowi (chyba że StartCombat)
		var sc: String = String(db.get_object(String(f.get("base", "")).to_lower()).get("script", "")).to_lower()
		if not sc.is_empty() and scripts != null and scripts._var_type(sc, "onpchitme") != "" \
				and dialogue != null and int(dialogue.ai_setting(dialogue.make_actor(f.node), "fight")) == 0:
			return
		ai.actor_attacked(f.node, player, true)

func on_assault(f: Dictionary) -> void:
	if crime != null:
		crime.on_assault(f.node)

## Pakiety AI spoza mw_ai.gd: pościg strażnika (AiPursue – mw_crime.gd).
func ai_package(n: Node, p: Dictionary, dt: float) -> bool:
	if String(p.get("type", "")) == "pursue" and crime != null:
		return crime.pursue(n, p, dt)
	return true

## Pułapka (CastSpell z obiektu na aktywującego): wszystkie efekty czaru na gracza (z odpornością).
func _trap_spell(id: String, victim: Dictionary = {}) -> void:
	var sp: Dictionary = builder.actors.record("spell", id.to_lower())
	if sp.is_empty():
		return
	var me: Dictionary = victim if not victim.is_empty() else combat.player_fighter()
	magic.inflict(me, {}, {"id": id, "name": String(sp.get("name", id)), "kind": "spell"},
		sp.get("effects", []), sp)

const MWActorScript := preload("res://scripts/mw/mw_actor.gd")
var _last_bounty := -1

## WindowManager::update: sCrimeMessage raz na klatkę, gdy grzywna wzrosła; sNotifyMessage59 przy próbie ruchu
## z nadmiernym obciążeniem (widoczny komunikat – tylko licznik od nowa).
func _update_notices() -> void:
	var st := player_stats()
	if st.is_empty() or dialogue == null:
		return
	var b := int(st.get("bounty", 0))
	if b != _last_bounty:
		if _last_bounty >= 0 and b > _last_bounty:
			_toast(dialogue.gmst_text("sCrimeMessage", "Your crime has been reported."))
		_last_bounty = b
	if player != null and (player.move_input != Vector2.ZERO or player.want_jump) and player_weight() > character.capacity(st):
		var t: String = dialogue.gmst_text("sNotifyMessage59", "You are carrying too much to be able to move.")
		if message_boxes == null or not message_boxes.refresh_time(t):
			_toast(t)

var head_anim = null                  # mw_head_anim.gd – usta podczas mówienia, mruganie
var head_track = null                 # mw_head_track.gd – śledzenie wzrokiem
var sneak_visible := false            # HUD: ikona skradania (WindowManager::setSneakVisibility) – skradanie niezauważone
var _sneak_t := 0.0
var _sneak_skill_t := 0.0

## Actors::updateSneaking (0.52): obserwatorzy w min(fSneakUseDist, zasięg AI) – żywi, nie po stronie gracza, z linią
## wzroku – sprawdzani co klatkę. Licznik umiejętności rośnie, póki nikt nie zauważa (także bez obserwatorów), i zeruje
## się po zauważeniu; po fSneakUseDelay przy widzącym, a nieświadomym obserwatorze – postęp Skradania (Sneak_AvoidNotice).
## Ikona skradania zmienia się co fSneakUseDelay.
func _update_sneaking(dt: float) -> void:
	if ai == null or player == null or not (bool(player.get("want_sneak")) and not bool(player.swimming) and not bool(player.fly)):
		sneak_visible = false
		_sneak_skill_t = 0.0
		return
	var delay := float(combat._gmst("fSneakUseDelay", 1.0))
	if _sneak_t >= delay:
		_sneak_t = 0.0
	var avoided := false
	var detected := false
	var radius := minf(float(combat._gmst("fSneakUseDist", 500.0)), float(settings.get("actors_processing_range", 7168.0)))
	var pp: Vector3 = ai.mw_pos(player)
	var siding: Dictionary = ai.combat_ai.siding(player)
	for n in ai.actor_nodes():
		if n == player or ai.mw_pos(n).distance_to(pp) > radius or combat.is_dead(combat.fighter_of(n)) \
				or siding.has(String(n.get_meta("mw_sid", ""))) or not ai._los(player, n):
			continue
		if ai.awareness(player, n):
			detected = true
			avoided = false
			break
		avoided = true
	_sneak_skill_t = 0.0 if detected else _sneak_skill_t + dt
	if avoided and _sneak_skill_t > delay:
		_sneak_skill_t -= delay
		skill_used(19, "sneak_avoid")
	if _sneak_t == 0.0:
		sneak_visible = not detected
	_sneak_t += dt

## WindowManager::activateHitOverlay: czerwona nakładka po obrażeniach (interrupt = false – tylko gdy poprzednia zgasła).
func hit_overlay(interrupt := true) -> void:
	if mw_hud != null:
		mw_hud.hit_overlay(interrupt)

func player_sneaking() -> bool:
	return player != null and bool(player.get("want_sneak")) and player.is_on_floor()

## Pocisk czaru NPC (cel: gracz albo aktor) – jak launch_bolt, z głowy rzucającego w stronę celu.
func launch_bolt_from(n: Node3D, target: Node3D, caster: Dictionary, list: Array, source: Dictionary, spell := {}) -> void:
	var from := _torso(n)
	var to := target.global_position + Vector3(0, _half_extents(target).z / MWCoords.UNITS_PER_METER, 0)
	var mg: Dictionary = magic.effect(int((list[0] as Dictionary).get("effect", -1)))
	var speed := float(combat._gmst("fTargetSpellMaxSpeed", 1000.0)) * float(mg.get("speed", 1.0)) / MWCoords.UNITS_PER_METER
	speed *= magic.race_weight(caster)
	var actor: bool = n.has_meta("mw_actor")
	if not actor:
		from = n.global_position                # obiekt: od jego początku w kierunku celu
		if to.distance_to(from) < 1e-4:
			return
	elif target != player and not target.has_meta("mw_actor"):
		to = target.global_position
	else:
		to = _lead_target(n.global_position, from, to, target.get("step_velocity"), speed)
	var dir := (to - from).normalized() if to.distance_to(from) > 1e-4 else -n.global_transform.basis.z
	var nd := _bolt_node(list, source, spell, mg)
	add_child(nd)
	nd.global_position = from + dir * 0.6
	_aim_bolt(nd, dir)
	projectiles.append({"node": nd, "vel": dir * speed, "att": caster, "bolt": list, "source": source, "spell": spell,
		"life": 10.0, "shooter": n})

## Pocisk czaru AI (0.52, ProjectileManager: shouldLeadTarget, predictHitPosition): cel szybszy niż 30 j./s i dalej niż
## 512 j. – z wyprzedzeniem w poziomie, z pełną prędkością celu × 1,25, dwa przybliżenia czasu lotu. Metry, układ Godota.
func _lead_target(caster: Vector3, from: Vector3, pos: Vector3, vel, speed: float) -> Vector3:
	var u := MWCoords.UNITS_PER_METER
	if not vel is Vector3 or (vel as Vector3).length() * u <= 30.0 or pos.distance_to(caster) * u <= 512.0 or speed <= 0.0:
		return pos
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() * u <= 1e-6:
		return pos
	var lead: Vector3 = flat.normalized() * (vel as Vector3).length() * 1.25
	var out := pos
	for i in 2:
		out = pos + lead * (Vector2(out.x - from.x, out.z - from.z).length() / speed)
	return out

## Punkt wystrzału aktora: Constants::TorsoHeight (0,75) wysokości.
func _torso(n: Node3D) -> Vector3:
	return n.global_position + Vector3(0, _half_extents(n).z * 2.0 * 0.75 / MWCoords.UNITS_PER_METER, 0)

## Strzał NPC z łuku/kuszy/broni rzucanej: w kierunku celowania AiCombat (bez wyprzedzenia ruchu celu – 0.52), poza walką AI
## – do środka celu; bez poprawki na opadanie (jak OpenMW).
func npc_shoot(n: Node3D, target: Node3D, att: Dictionary, strength := 1.0) -> void:
	if magic != null:
		magic.break_invisibility(att)
	var w: Dictionary = combat.weapon(att)
	if w.is_empty():
		return
	var wt := int(w.rec.get("weapon_type", -1))
	var ammo := w
	if wt != 11:
		ammo = combat.equipment(att).get(EQ.SLOT_AMMUNITION, {})
		if ammo.is_empty():
			return
	interaction.inventory.remove(String(att.sid), att.rec, String(ammo.id), 1)
	var from := _torso(n)
	var to := target.global_position + Vector3(0, _half_extents(target).z / MWCoords.UNITS_PER_METER, 0)
	# WeaponAnimation::releaseArrow: prędkość min + (max − min) × siła naciągu (jak u gracza)
	var smn := float(combat._gmst("fThrownWeaponMinSpeed" if wt == 11 else "fProjectileMinSpeed", 400.0))
	var smx := float(combat._gmst("fThrownWeaponMaxSpeed" if wt == 11 else "fProjectileMaxSpeed", 3000.0))
	var speed := (smn + (smx - smn) * clampf(strength, 0.0, 1.0)) / MWCoords.UNITS_PER_METER
	var aim: Vector3 = ai.combat_ai.aim_dir(n) if ai != null else Vector3.ZERO
	var dir := aim if aim != Vector3.ZERO else (to - from).normalized()
	var vel := dir * speed
	var nd := Node3D.new()
	nd.name = "Projectile"
	add_child(nd)
	nd.global_position = from + dir * 0.6
	_projectile_model(nd, ammo)
	_orient_projectile(nd, vel)
	projectiles.append({"node": nd, "vel": vel, "att": att, "launcher": w, "ammo": ammo,
		"strength": clampf(strength, 0.0, 1.0), "life": 10.0, "shooter": n})

## Śmierć: aktor – stan, licznik zabitych (Dead w dialogach, GetDeadCount), OnDeath, ciało do przeszukania;
## gracz – koniec gry (wczytanie zapisu).
func on_actor_died(f: Dictionary, _att: Dictionary) -> void:
	if f.kind == "player":
		player_stats()["has_died"] = true      # notifyDied (OnDeath)
		_player_died()
		return
	if dialogue != null and f.get("node") != null and f.kind == "npc":
		dialogue.say_voice(f.node, "hit")    # ostatnie słowa (Actors::killDeadActors)
	if magic != null:
		magic.soul_trap(f)                 # Pułapka dusz: dusza stworzenia do kamienia gracza
	if crime != null and not _att.is_empty() and _att.get("kind", "") == "player" and f.get("node") != null:
		crime.on_killed(f.node)            # actorKilled: morderstwo (etap 8)
	# Npc::onHit/actorKilled: zabicie NPC przez gracza-wilkołaka – GetWerewolfKills
	if f.kind == "npc" and not _att.is_empty() and _att.get("kind", "") == "player" and bool(player_stats().get("werewolf", false)):
		player_stats()["werewolf_kills"] = int(player_stats().get("werewolf_kills", 0)) + 1
	if bool(f.rec.get("essential", false)) and dialogue != null:
		_toast(dialogue.gmst_text("sKilledEssential", "With this character's death, the thread of prophecy is severed. Restore a saved game to restore the weave of fate, or persist in the doomed world you have created."))
	var a: Dictionary = combat._actor_state(f)
	a["dead"] = true
	if not a.has("death_time"):
		a["death_time"] = magic._now_hours() if magic != null else 0.0   # CreatureStats::mTimeOfDeath (zwłoki, odradzanie)
	a["health"] = 0.0
	# Actors::killDeadActors: Result_DeathAnimStarted – animacja śmierci; Result_DeathAnimJustFinished (koniec
	# animacji) – notifyDied (licznik zabitych, OnDeath), ActiveSpells::clear, purgeSpellEffects
	var t := 0.0
	a["death_pending"] = true
	if f.node != null and is_instance_valid(f.node):
		t = apply_dead_pose(f.node, false)
	var ap := _death_player(f.node) if t > 0.0 else null
	if ap != null:
		# CharacterController::kill: koniec, gdy animacja śmierci przestała grać (isAnimPlaying)
		ap.animation_finished.connect(func(_name): _death_anim_finished(f), CONNECT_ONE_SHOT)
	else:
		_death_anim_finished(f)

func _death_player(n) -> AnimationPlayer:
	if n == null or not is_instance_valid(n):
		return null
	var ap := (n as Node).get_node_or_null("Model/MWAnimations") as AnimationPlayer
	if ap == null:
		var found := (n as Node).find_children("MWAnimations", "AnimationPlayer", true, false)
		ap = found[0] if not found.is_empty() else null
	return ap

## Result_DeathAnimJustFinished (CreatureStats::setDeathAnimationFinished – zapisywane).
func _death_anim_finished(f: Dictionary) -> void:
	var a: Dictionary = combat._actor_state(f)
	if not bool(a.get("dead", false)) or not bool(a.get("death_pending", false)):
		return                             # wskrzeszony albo już zakończone
	a.erase("death_pending")
	if magic != null:
		magic.clear_on_death(f)            # ActiveSpells::clear: przywołania znikają, efekty cofnięte
		magic.purge_caster(String(f.sid))  # purgeSpellEffects: czary zmarłego na innych aktorach usunięte
	var ds: Dictionary = dialogue._ds()
	ds.deaths[f.base] = int(ds.deaths.get(f.base, 0)) + 1     # Actors::notifyDied: ++mDeathCount
	a["has_died"] = true                   # CreatureStats::notifyDied – OnDeath
	if lua_host != null:
		lua_host.actor_died(String(f.sid))  # LuaManager::actorDied – zdarzenie „Died”

## Ciało: animacja śmierci jak CharacterController::playRandomDeath (swimdeath w wodzie, deathknockdown /
## deathknockout przy powaleniu, inaczej losowa deathN – chooseRandomGroup), ostatnia klatka zostaje; grupa
## zapisywana w stanie aktora (CreatureStats::mDeathAnimation), po wczytaniu od razu końcowa poza. Bez kolizji
## kapsuły. Bez grup śmierci w szkielecie – dawne położenie obrotem o 90°.
func apply_dead_pose(n: Node, instant := true) -> float:
	if n.get_meta("mw_dead", false):
		return 0.0
	n.set_meta("mw_dead", true)
	if n.has_meta("mw_hit_anim"):
		n.remove_meta("mw_hit_anim")
	var cap := n.get_node_or_null("Capsule") as CollisionShape3D
	if cap != null:
		cap.disabled = true
	var a: Dictionary = state.actors.get(String(n.get_meta("mw_sid", "")), {}) if state.get("actors") is Dictionary else {}
	var ap := _death_player(n)
	if ap != null and ap.has_meta("mw_layers"):
		ap.get_meta("mw_layers").clear()                # powalenie/broń ustępują animacji śmierci
	var group := String(a.get("death_anim", ""))
	if ap != null and (group.is_empty() or not ap.has_animation(group)):
		group = ""
		var kd := bool(a.get("knocked_down", false))
		if kd and float(a.get("fatigue", 1.0)) < 0.0 and ap.has_animation("deathknockout"):
			group = "deathknockout"
		elif kd and ap.has_animation("deathknockdown"):
			group = "deathknockdown"
		elif bool(n.get("swimming")) and ap.has_animation("swimdeath"):
			group = "swimdeath"
		else:
			var cnt := 0
			while ap.has_animation("death%d" % (cnt + 1)):
				cnt += 1
			if cnt > 0:
				group = "death%d" % (randi() % cnt + 1)
	if ap != null and not group.is_empty():
		if not a.is_empty():
			a["death_anim"] = group
		var anim := ap.get_animation(group)
		anim.loop_mode = Animation.LOOP_NONE
		ap.speed_scale = 1.0
		ap.play(group, 0.0 if instant else 0.15)
		if instant:
			ap.seek(anim.length, true)
			return 0.0
		return anim.length
	# obraca się sam model: przesunięcie aktora trafiało do zapisu i ciało „wędrowało” o 0,3 m przy każdym wczytaniu
	var body := n.get_node_or_null("Model") as Node3D
	if body == null:
		body = n as Node3D
	var t := body.transform
	t.basis = t.basis * Basis(Vector3.RIGHT, -PI / 2.0)
	body.transform = t.translated_local(Vector3(0, 0.3, 0))
	return 0.0

## Npc/Creature::ensureCustomData: aktor z danych ze zdrowiem < 1 jest martwy od początku. Trwały (Persistent) – animacja
## śmierci już skończona (bez zdarzenia śmierci i licznika zabitych); pozostali – killDeadActors: śmierć jak w grze.
func _data_corpses(refs: Node) -> void:
	if refs == null or combat == null or builder.editor_mode:
		return
	for n in refs.get_children():
		if not n.has_meta("mw_actor"):
			continue
		var st = state.actors.get(String(n.get_meta("mw_sid", "")))
		if st is Dictionary and (st.has("dead") or st.has("health")):
			continue
		var f: Dictionary = combat.fighter_of(n)
		if f.is_empty() or bool(f.rec.get("autocalc", false)) or float(f.rec.get("health", 1.0)) >= 1.0:
			continue
		if bool(f.rec.get("persistent", false)):
			var a: Dictionary = combat._actor_state(f)
			a["dead"] = true
			a["health"] = 0.0
			a["death_time"] = magic._now_hours() if magic != null else 0.0
		else:
			on_actor_died.call_deferred(f, {})

func _apply_dead_poses() -> void:
	if not state.get("actors") is Dictionary:
		return
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			var da: Dictionary = state.actors.get(String(n.get_meta("mw_sid", "")), {})
			if bool(da.get("dead", false)):
				apply_dead_pose(n)
				if bool(da.get("death_pending", false)):
					_death_anim_finished(combat.fighter_of(n))   # po wczytaniu animacja już skończona

# --- etap 7d: magia gracza -------------------------------------------------------------------------------

var _recharge_acc := 0.0

## Co klatkę: działające czary gracza i aktorów we wczytanych komórkach (śmierć od czarów), ładowanie przedmiotów.
var _far_magic := {}                   # sid → [czas (s) od ostatniego przetworzenia, _magic_inputs, czy co klatkę]

## Dane aktora, od których zależą jego efekty (tani skrót: liczby elementów i podstawy ze skryptów).
func _magic_inputs(sid: String, a) -> int:
	var inv = state.inventories.get(sid)
	var r: int = inv.size() + 1 if inv != null else 0
	if a == null:
		return r
	r = r * 64 + a.size()
	var sp = a.get("spells")
	if sp != null:
		r = r * 1021 + sp.size() + 1
	var eo = a.get("equip_override")
	if eo != null:
		r = r * 61 + eo.size() + 1
	var ac = a.get("active_spells")
	if ac != null:
		r = r * 251 + ac.size() + 1
	var eb = a.get("effect_base")
	if eb != null:
		r = r * 31 + hash(eb)
	return r * 2 + 1 if a.get("werewolf", false) else r * 2


func _update_magic(fdt: float) -> void:
	if magic == null or combat == null or player_stats().is_empty():
		return
	var _pm0 := Time.get_ticks_usec()
	magic.tick(combat.player_fighter(), fdt)
	_update_knockdown(player_stats(), fdt)      # powalenie i nokaut gracza (kondycja < 0) – jak NPC
	_update_hit(player_stats(), player_body.active_player() if player_body != null else null, player)
	_update_block(player_stats(), player_body.active_player() if player_body != null else null)
	if player != null:
		player.move_flags = player_stats().get("move_flags", {})
		magic.apply_movement(combat.player_fighter(), player)
		magic.update_drowning(combat.player_fighter(), player, fdt)
	var _pf := perf_enabled()
	var _pt := Time.get_ticks_usec()
	var _ps := {"fighter": 0, "tick": 0, "move": 0, "drown": 0, "fatigue": 0, "knock": 0, "hit": 0, "block": 0, "weapon": 0, "scan": 0}
	var _t0 := 0
	for n in (ai.actor_refs() if ai != null else _actor_refs_scan()):
		if not is_instance_valid(n):
			continue                               # przywołane stworzenie zniknęło w tej pętli (koniec czaru, śmierć)
		var asid := String(n.get_meta("mw_sid", ""))
		var a = state.actors.get(asid)
		if _pf: _t0 = Time.get_ticks_usec()
		# Actors::update: poza zasięgiem przetwarzania (nieaktywny – MWAi.set_range_state) działają tylko efekty czarów;
		# bez tonięcia, ruchu, ciosów i broni. Aktor z działającymi czarami, chorobą albo stałym zaklęciem liczącym się w
		# czasie – co klatkę. Bez nich nie dzieje się nic poza odnową kondycji (liniowa – suma czasu daje to samo), więc
		# wystarczy co 8. klatkę, a zmiana danych (AddSpell, Equip, Set… ze skryptu) działa od razu (_magic_inputs).
		var far: bool = n.process_mode == Node.PROCESS_MODE_DISABLED
		var dt := fdt
		var fm = _far_magic.get(asid)
		if fm != null:
			dt += float(fm[0])
			if far and not bool(fm[2]) and fm[1] == _magic_inputs(asid, a) and (Engine.get_process_frames() + n.get_index()) % 8 != 0:
				fm[0] = dt
				continue
		var fa: Dictionary = combat.fighter_of(n)
		if far:
			_far_magic[asid] = [0.0, _magic_inputs(asid, a), (a is Dictionary and not (a.get("active_spells", []) as Array).is_empty())
				or magic.needs_tick(fa)]
		elif fm != null:
			_far_magic.erase(asid)
		if _pf: _ps.fighter += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
		if (a is Dictionary and not (a.get("active_spells", []) as Array).is_empty()) or magic.needs_tick(fa):
			magic.tick(fa, dt)
			if not is_instance_valid(n):
				continue
		if _pf:
			if Time.get_ticks_usec() - _t0 > 5000:
				perf_add("magic.slow(%s)" % n.get_meta("mw_base", ""), (Time.get_ticks_usec() - _t0) / 1000.0)
			_ps.tick += Time.get_ticks_usec() - _t0
			_t0 = Time.get_ticks_usec()
		magic.apply_movement(fa, n)
		if _pf: _ps.move += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
		# Actors::update: updateDrowning tylko dla NPC (isNpc) – stworzenia (np. błotne kraby pod wodą) nie toną
		# nad wodą, bez licznika oddechu, nie na wodzie: updateDrowning nic nie zmienia
		if not far and String(n.get_meta("mw_actor", "")) == "npc" and ((a is Dictionary and a.has("drown_time")) \
				or (n as Node3D).global_position.y < float(n.water_level) or n.get("on_water") == true):
			magic.update_drowning(fa, n, dt)
		if _pf: _ps.drown += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
		if a is Dictionary and a.has("fatigue") and not bool(a.get("dead", false)):
			_restore_actor_fatigue(combat.fighter_of(n), a, dt)
		if not far:
			_actor_movement_fatigue(n, fa, dt)
		if _pf: _ps.fatigue += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
		if not far and a is Dictionary and not bool(a.get("dead", false)):
			_update_knockdown(a, dt, n)
			if _pf: _ps.knock += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
			_update_hit(a, _death_player(n), n)
			if _pf: _ps.hit += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
			_update_block(a, _death_player(n))
			if _pf: _ps.block += Time.get_ticks_usec() - _t0; _t0 = Time.get_ticks_usec()
			if not bool(a.get("knocked_down", false)):
				_update_npc_weapon(n)
			if _pf: _ps.weapon += Time.get_ticks_usec() - _t0
		if a is Dictionary and "move_flags" in n:
			n.move_flags = a.get("move_flags", {})
	if _pf:
		var tot := Time.get_ticks_usec() - _pt
		var sub := 0
		for k in _ps:
			sub += int(_ps[k])
			perf_add("magic.actors." + k, _ps[k] / 1000.0)
		perf_add("magic.actors.scan_rest", (tot - sub) / 1000.0)
		perf_add("magic.player", (_pt - _pm0) / 1000.0)
	_recharge_acc += fdt
	if _recharge_acc >= 1.0:
		magic.recharge(player_stats(), _recharge_acc)
		_recharge_acc = 0.0

func _actor_refs_scan() -> Array:
	var out := []
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs != null:
			for n in refs.get_children():
				if n.has_meta("mw_actor"):
					out.append(n)
	return out

const KNOCKDOWN_TIME := 2.0     # czas powalenia bez grupy knockdown w szkielecie

## Powalenie (CharacterController::refreshHitRecoilAnims, Actors::update): kondycja < 0 – nieprzytomny (knockout,
## trwa do odzyskania kondycji), powalenie od ciosu – do końca animacji knockdown (swimknockdown w wodzie); bez
## animacji – KNOCKDOWN_TIME. Nokaut zapętla odcinek „loop start” → „loop stop” grupy knockout, dopóki kondycja
## < 0, potem gra do końca (wstawanie) – warstwa animacji z Priority_Knockdown (MWAnimLayers). OnKnockout: dokładnie jedna klatka po powaleniu (knockedDownOneFrame →
## knockedDownOverOneFrame); wstanie kasuje oba.
## refreshHitRecoilAnims (odrzut): po trafieniu bez powalenia (setHitRecovery) losowa grupa hit1…hitN
## (chooseRandomGroup; w wodzie swimhit, bez niej – hit), priorytet Hit, całe ciało; w trakcie odrzutu nowe
## trafienia nie zaczynają go od nowa, po końcu flaga znika. Stworzenia w trakcie ataku – bez odrzutu.
func _update_hit(a: Dictionary, ap: AnimationPlayer, n: Node) -> void:
	var cur := String(a.get("hit_anim", ""))
	if not cur.is_empty():
		if ap != null and AnimLayers.of(ap).is_playing(cur):
			return
		a.erase("hit_anim")
		a.erase("hit_recovery")
		return
	if not bool(a.get("hit_recovery", false)):
		return
	if bool(a.get("knocked_down", false)):
		return                                   # powalenie ma pierwszeństwo (refreshHitRecoilAnims)
	# stworzenie w trakcie ataku albo czaru (mUpperBodyState > WeaponEquipped) nie wzdraga się od ciosu
	if n != null and is_instance_valid(n) and String(n.get_meta("mw_actor", "")) == "creature" and (bool(n.get_meta("mw_attack", false)) \
			or creature_attacking(n) or (n.has_meta("mw_weapon_anim") and int(n.get_meta("mw_weapon_anim").state) in [3, 4, 5, 7])):
		a.erase("hit_recovery")
		return
	if ap == null:
		a.erase("hit_recovery")
		return
	var swim: bool = n != null and is_instance_valid(n) and bool(n.get("swimming"))
	var group := _random_group(ap, "swimhit" if swim else "hit")
	if group.is_empty() and swim:
		group = _random_group(ap, "hit")
	if group.is_empty():
		a.erase("hit_recovery")
		return
	a["hit_anim"] = group
	_cdiag({"ev": "hit_recovery", "group": group})
	AnimLayers.of(ap).play(group, AnimLayers.PRIORITY_HIT, AnimLayers.MASK_ALL, true, 1.0, "start", "stop", 0.0, 0x7fffffff)

## chooseRandomGroup: prefiks + losowy numer 1…N (N – kolejne istniejące grupy); bez numerowanych – sam prefiks.
func _random_group(ap: AnimationPlayer, prefix: String) -> String:
	var k := 0
	while ap.has_animation(prefix + str(k + 1)):
		k += 1
	if k == 0:
		return prefix if ap.has_animation(prefix) else ""
	return prefix + str(randi_range(1, k))

## refreshHitRecoilAnims (blok): po udanym bloku (setBlock) grupa „shield” od „block start” do „block stop”,
## priorytet Hit, lewe ramię Block, dół WeaponLowerBody; nie w czasie powalenia; gracz – blok od nowa.
func _update_block(a: Dictionary, ap: AnimationPlayer) -> void:
	if not bool(a.get("block", false)):
		return
	a.erase("block")
	if bool(a.get("knocked_down", false)) or ap == null or not ap.has_animation("shield"):
		return
	var la = AnimLayers.of(ap)
	_cdiag({"ev": "block_anim"})
	if la.is_playing("shield"):
		la.disable("shield")
	var prio := [AnimLayers.PRIORITY_WEAPON_LOWER_BODY, AnimLayers.PRIORITY_HIT, AnimLayers.PRIORITY_BLOCK, AnimLayers.PRIORITY_HIT]
	char_play(_anim_sid(ap), la, "shield", prio, AnimLayers.MASK_ALL, true, 1.0, "block start", "block stop", 0.0, 0x7fffffff, false)

## refreshHitRecoilAnims: powalenie przerywa atak, czar i dobywanie broni.
func cancel_upper_body(n: Node) -> void:
	var wa = weapon_anim if n == player else (n.get_meta("mw_weapon_anim") if n.has_meta("mw_weapon_anim") else null)
	if wa != null and is_instance_valid(wa.la.ap):
		wa.cancel()
	n.remove_meta("mw_cast_action")
	n.set_meta("mw_attack", false)
	if n.has_meta("mw_creature_attack"):
		var ap := _death_player(n)
		if ap != null:
			AnimLayers.of(ap).disable(String(n.get_meta("mw_creature_attack").get("group", "")))
		n.remove_meta("mw_creature_attack")

func _update_knockdown(a: Dictionary, dt: float, n: Node = null) -> void:
	var knockout := a.has("fatigue") and float(a.fatigue) < 0.0
	if knockout and not bool(a.get("knocked_down", false)):
		a["knocked_down"] = true
	if not bool(a.get("knocked_down", false)):
		return
	a["knocked_down_t"] = float(a.get("knocked_down_t", 0.0)) + dt
	if bool(a.get("knocked_one", false)) and not bool(a.get("knocked_over", false)):
		a.erase("knocked_one")
		a["knocked_over"] = true
	elif not bool(a.get("knocked_one", false)) and not bool(a.get("knocked_over", false)):
		a["knocked_one"] = true
	var ap := _death_player(n) if n != null and is_instance_valid(n) else null
	var group := String(a.get("knock_anim", ""))
	if ap != null and (group.is_empty() or not ap.has_animation(group)):
		var base := "knockout" if knockout else "knockdown"
		group = "swim" + base if bool(n.get("swimming")) and ap.has_animation("swim" + base) else base
		group = group if ap.has_animation(group) else ""
		if not group.is_empty():
			a["knock_anim"] = group
	var done := false
	if ap != null and not group.is_empty():
		# refreshHitRecoilAnims: play(grupa, Priority_Knockdown, BlendMask_All, autodisable, 1, start, stop, 0, ~0);
		# nokaut – setLoopingEnabled(knockout); meta węzła = stan uruchomiony w tej sesji (po wczytaniu – od początku)
		var la = AnimLayers.of(ap)
		if String(n.get_meta("mw_hit_anim", "")) != group:
			n.set_meta("mw_hit_anim", group)
			cancel_upper_body(n)
			char_play(String(n.get_meta("mw_sid", "player" if n == player else "")), la, group, AnimLayers.PRIORITY_KNOCKDOWN, AnimLayers.MASK_ALL, true, 1.0, "start", "stop", 0.0, 0x7fffffff, false)
		if not knockout:
			la.set_looping_enabled(group, false)
		done = not knockout and not la.has_state(group)
	else:
		done = not knockout and float(a.knocked_down_t) >= KNOCKDOWN_TIME
	if done:
		for k in ["knocked_down", "knocked_down_t", "knocked_one", "knocked_over", "knock_anim"]:
			a.erase(k)
		if n != null and is_instance_valid(n):
			n.remove_meta("mw_hit_anim")

## Odnawianie kondycji NPC/stworzeń we wczytanych komórkach (Actors::calculateRestoration, co klatkę):
## (fFatigueReturnBase + fFatigueReturnMult × wytrzymałość) × czas, tylko poniżej podstawy (wzmocnienie – bez zmian).
## Dotyczy aktorów ze zmienioną kondycją (walka, ModCurrentFatigue) – pozostali mają pełną.
func _restore_actor_fatigue(f: Dictionary, a: Dictionary, dt: float) -> void:
	if f.is_empty():
		return
	var cur := float(a.fatigue)
	var base: float = combat.max_fatigue(f)
	if cur >= base:
		return
	var en: float = float(combat.attributes(f)[5])
	var x: float = float(character._gmst("ffatiguereturnbase", 2.5)) + float(character._gmst("ffatiguereturnmult", 0.02)) * en
	a["fatigue"] = minf(cur + dt * x, base)

## CharacterController::update: bieg, pływanie i skradanie męczą także NPC i stworzenia (nie w locie; przeciążonych nie).
func _actor_movement_fatigue(n: Node, f: Dictionary, dt: float) -> void:
	if f.is_empty() or not "move_input" in n or (n.move_input as Vector2) == Vector2.ZERO:
		return
	var swims: bool = n.swimming
	if not swims and not n.want_run and not n.want_sneak:
		return                                       # chód nie męczy
	if not swims and (n.levitate or n.can_fly or n.no_gravity):
		return
	if (n.swim_speed if swims else (n.run_speed if n.want_run else n.walk_speed)) <= 0.0 or combat.is_dead(f):
		return
	var sneaks: bool = n.want_sneak and not swims
	var enc: float = magic.normalized_encumbrance(f)
	var loss: float = character.movement_loss(enc, n.want_run, swims, sneaks) * dt * minf((n.move_input as Vector2).length(), 1.0) if enc <= 1.0 else 0.0
	if loss <= 0.0:
		return
	var a: Dictionary = combat._actor_state(f)
	if bool(a.get("knocked_down", false)) or bool(a.get("hit_recovery", false)):
		return
	var cur := float(a.get("fatigue", combat.max_fatigue(f)))
	a["fatigue"] = cur - loss if cur < 0.0 else maxf(0.0, cur - loss)

## Actors::rest(hours, sleep) + World::advanceTime (odpoczynek, czekanie, podróż, trening, więzienie):
## czas efektów = godziny × 3600 / skala czasu gry (sekundy rzeczywiste, nie godziny gry); NPC i stworzenia –
## kondycja przy czekaniu (restoreDynamicStats bez snu: 3600 × x × godziny), efekty magii aktorów w zasięgu
## przetwarzania (adjustMagicEffects), martwi – tylko efekty; gracz – czary i ładowanie przedmiotów
## (rechargeItems); na końcu fastForwardAi. Odnowa zdrowia/magii gracza – MWCharacter.rest_hour (wołający).
## DateTimeManager::getGameTimeScale: zmienna globalna „timescale” (Morrowind.esm: 30); dane bez tej zmiennej –
## skala zegara portu (MWEnvironment.TIMESCALE).
func game_time_scale() -> float:
	if scripts != null and (state.globals.has("timescale") or not scripts._global_rec("timescale").is_empty()):
		return float(scripts.get_global("timescale"))
	return MWEnvironment.TIMESCALE
const ACTORS_PROCESSING_RANGE := 7168.0     # [Game] actors processing range (domyślnie)
func rest_actors(hours: float, sleep: bool) -> void:
	var ts := game_time_scale()
	var duration := hours * 3600.0 / ts if ts != 0.0 else hours * 3600.0
	pass_magic_time(duration)
	if combat != null and ai != null:
		var ppos := MWCoords.godot_to_mw(player.global_position) if player != null else Vector3.ZERO
		for n in ai.actor_refs():
			var fa: Dictionary = combat.fighter_of(n)
			if fa.is_empty():
				continue
			var a = state.actors.get(String(n.get_meta("mw_sid", "")))
			if combat.is_dead(fa):
				magic.tick(fa, duration)
				continue
			if not sleep and a is Dictionary and a.has("fatigue"):
				var base: float = combat.max_fatigue(fa)
				var cur := float(a.fatigue)
				if cur < base:
					var en: float = float(combat.attributes(fa)[5])
					var x: float = (float(character._gmst("ffatiguereturnbase", 2.5)) + float(character._gmst("ffatiguereturnmult", 0.02))) \
						* (float(character._gmst("fendfatiguemult", 0.04)) * en)
					a["fatigue"] = cur + 3600.0 * x * hours
			if MWCoords.godot_to_mw((n as Node3D).global_position).distance_to(ppos) > ACTORS_PROCESSING_RANGE:
				continue
			magic.tick(fa, duration)
	if ai != null:
		ai.fast_forward_ai()

## Upływ czasu (odpoczynek, podróż): czary i ładowanie przedmiotów gracza (Actors::rest, rechargeItems).
func pass_magic_time(seconds: float) -> void:
	if magic == null or player_stats().is_empty():
		return
	var steps := maxi(1, int(ceilf(seconds / 60.0)))
	for i in steps:
		magic.tick(combat.player_fighter(), seconds / steps)
	magic.recharge(player_stats(), seconds)

func fighter_by_sid(sid: String) -> Dictionary:
	if sid == "player":
		return combat.player_fighter()
	var n := ref_node(sid)
	return combat.fighter_of(n) if n != null else {}

var _sid_index := {}                  # sid → węzeł referencji we wczytanych komórkach
var _sid_index_sig := -1
var _sid_index_frame := -1

## Węzeł referencji o danym sid (wczytane komórki). Indeks budowany przy braku trafienia, najwyżej raz na klatkę
## i zmianę liczby węzłów – przeglądanie całej sceny przy każdym zapytaniu (skrypty Lua: tysiące na klatkę) trwało
## sekundy.
func ref_node(sid: String) -> Node:
	var n = _sid_index.get(sid)
	if n != null and is_instance_valid(n) and n.is_inside_tree() and not n.is_queued_for_deletion() \
			and String(n.get_meta("mw_sid", "")) == sid:
		return n
	var sig := 0
	var lists := []
	for key in loaded:
		var refs: Node = loaded[key].get_node_or_null("Refs")
		if refs != null:
			lists.append(refs)
			sig = sig * 31 + refs.get_child_count()
	var fr := Engine.get_process_frames() * 1000003 + Engine.get_physics_frames()
	if sig == _sid_index_sig and fr == _sid_index_frame:
		return null
	_sid_index_sig = sig
	_sid_index_frame = fr
	_sid_index.clear()
	for refs in lists:
		for c in refs.get_children():
			var s := String(c.get_meta("mw_sid", ""))
			if not s.is_empty() and not _sid_index.has(s):
				_sid_index[s] = c
	return _sid_index.get(sid)

## Przywołanie (Recall): miejsce Znaku (Mark) – wnętrze albo świat zewnętrzny.
func recall_to_mark() -> void:
	var m: Dictionary = state.player.get("mark", {})
	var p: PackedStringArray = String(m.get("pos", "")).split(",")
	if p.size() != 3:
		return
	var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
	travel_to_cell(String(m.get("interior", "")), pos, float(m.get("rot", rad_to_deg(-player.rotation.y))))

## Wybrana magia: {"kind": "spell"|"item", "id"}.
func selected_magic() -> Dictionary:
	var sel = player_stats().get("selected_magic", {})
	return sel if sel is Dictionary else {}

func select_magic(kind: String, id: String) -> void:
	player_stats()["selected_magic"] = {"kind": kind, "id": id.to_lower()}

func selected_magic_name() -> String:
	var sel := selected_magic()
	if sel.is_empty():
		return ""
	if sel.kind == "spell":
		var sp: Dictionary = builder.actors.record("spell", String(sel.id))
		return String(sp.get("name", sel.id))
	var it: Dictionary = interaction.inventory.item(String(sel.id))
	return interaction.item_name(String(it.get("kind", "")), String(sel.id), it.get("rec", {})) if not it.is_empty() else ""

## Rzucenie wybranej magii (lewy przycisk przy gotowej magii): zaklęcie/moc albo przedmiot; dotyk – aktor
## w zasięgu fCombatDistance (getHitContact) albo obiekt (Otwarcie/Zamknięcie); cel – pocisk czaru.
func player_cast(roll := -1, animated := false) -> Dictionary:
	if bool(player_stats().get("knocked_down", false)):
		return {"success": false}                 # powalony gracz nie rzuca czarów
	var paid := animated and not _casting_spell.is_empty()
	var sel := selected_magic() if not paid else {"kind": "spell", "id": _casting_spell}
	_casting_spell = ""
	if sel.is_empty():
		_toast(dialogue.gmst_text("sNoSpellSelected", "No spell selected.") if dialogue != null else "No spell selected.", 2.0)
		return {"success": false}
	var me: Dictionary = combat.player_fighter()
	var touch := melee_target(float(combat._gmst("fCombatDistance", 128.0)))
	var r: Dictionary
	if sel.kind == "spell":
		if not String(sel.id) in (player_stats().get("spells", []) as Array):
			return {"success": false}
		if not animated and spell_vfx != null:
			# bez animacji spellcast: efekty rzucania w chwili rzutu (OpenMW – na początku animacji)
			var st := spell_cast_state(me, String(sel.id))
			if st != CAST_POWER_USED:
				var spr: Dictionary = builder.actors.record("spell", String(sel.id).to_lower())
				spell_vfx.play_casting(me, spr.get("effects", []), st == CAST_OK)
		r = magic.cast_spell(me, String(sel.id), touch, roll, paid)
	else:
		if interaction.inventory.count_of("player", {}, String(sel.id)) <= 0:
			player_stats().erase("selected_magic")
			return {"success": false}
		r = magic.use_item(me, String(sel.id), touch)
	if not String(r.get("message", "")).is_empty():
		_toast(String(r.message), 2.0)
	if not bool(r.get("success", false)):
		return r
	# dźwięk rzucenia gra playSpellCastingEffects (początek rzucania); przedmioty magiczne bez animacji – bez dźwięku
	if touch.is_empty():
		_touch_object(r)
	if not (r.get("bolt", []) as Array).is_empty() and not _underwater(_torso(player)):
		launch_bolt(me, r.bolt, r.source, r.get("spell", {}))
	return r

## Dotyk obiektu (World::castSpell – promień do odległości aktywacji): Otwarcie/Zamknięcie zamków.
func _touch_object(r: Dictionary) -> void:
	var src: Dictionary = r.get("spell", {})
	var list: Array = src.get("effects", []) if not src.is_empty() else []
	if src.is_empty():
		var it: Dictionary = interaction.inventory.item(String(r.get("source", {}).get("id", "")))
		list = magic.item_enchantment(it).get("effects", []) if not it.is_empty() else []
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return
	var node := MWTravel.pick(cam)
	if node == null or node.has_meta("mw_actor"):
		return
	_lock_effects(node, magic.by_range(list, magic.RT_TOUCH), combat.player_fighter(), r.get("source", {}), src)
	var h: float = minf(_half_extents(node).z, _half_extents(player).z) * 2.0 * 0.7 / MWCoords.UNITS_PER_METER
	magic.explode(list, magic.RT_TOUCH, node.global_position + Vector3(0, h, 0), combat.player_fighter(), {},
			r.get("source", {}), src, false, node)

## CastSpell::inflict na obiekcie (nie aktorze): Zamknięcie/Otwarcie – skrypt lockable.lua (zdarzenie
## ApplyMagicEffects drzwi i pojemników, OpenMW 0.52) albo GDScript.
func _lock_effects(node: Node, list: Array, caster: Dictionary, source: Dictionary, spell := {}) -> void:
	if node == null or list.is_empty():
		return
	if lua_owns("spell_application") and not node.has_meta("mw_actor"):
		var sid := String(interaction.sid_of(node))
		if lua_host.runtime.has_local_scripts(lua_host._alias(sid)):
			var fx: Array = magic.lua_effects(caster, source, list, spell)
			if not fx.is_empty():
				mechanic_ran("spell_application", "lua")
				var d: Dictionary = magic.lua_source(source, caster)
				d["effects"] = fx
				lua_host.runtime.apply_magic_effects(lua_host._alias(sid), d)
			return
	for e in list:
		_lock_effect(node, e, caster.get("kind", "") == "player")

## applyMagicEffect (spelleffects.cpp) dla obiektu: Zamknięcie – gdy poziom < wielkość, zamyka na wielkość;
## Otwarcie – unlockAttempted (przestępstwo na rzecz gracza), otwiera przy poziomie ≤ wielkość. Tylko canLock
## (drzwi, pojemniki nieorganiczne); inne obiekty – efekt nieprawidłowy. Zwraca true, gdy efekt zadziałał.
func _lock_effect(node: Node, e: Dictionary, caster_is_player := true) -> bool:
	var id := int(e.get("effect", -1))
	if id != magic.FX_OPEN and id != magic.FX_LOCK:
		return false
	var k := String(interaction.kind_of(node))
	if not (k == "door" or (k == "container" and not bool(interaction.container_record(
			String(node.get_meta("mw_base", ""))).get("organic", false)))):
		return false
	# Animation::addSpellCastGlow: poświata w kolorze efektu przez 1,5 s
	var gm := node.get_node_or_null("Model")
	if gm != null and models != null:
		var gcol: Array = magic.effect(id).get("color", [255, 255, 255])
		preload("res://scripts/mw/mw_glow.gd").apply(gm, Color8(int(gcol[0]), int(gcol[1]), int(gcol[2])), models.data_root, 1.5)
	var sid: String = interaction.sid_of(node)
	var lvl: int = interaction.lock_level(node)
	var mag := int(magic._roll_magnitude({"min": float(e.get("min", 0)), "max": float(e.get("max", 0))}))
	if id == magic.FX_OPEN:
		if crime != null:
			crime.unlock_attempted(interaction.extra_of(node), lvl > 0 or not interaction.trap(node).is_empty())
		if lvl <= mag:
			if interaction.is_locked(node):
				interaction.unlock_sid(sid, interaction.extra_of(node))
				if caster_is_player:
					_toast(dialogue.gmst_text("sMagicOpenSuccess", "The lock is open."), 2.0)
				if audio != null:
					audio.play("Open Lock")
		elif audio != null and interaction.is_locked(node):
			audio.play("Open Lock Fail")
	elif lvl < mag or not interaction.is_locked(node):
		# lockable.lua (0.52): otwarty zamek zamyka się też na niższy poziom
		state.lock(sid, mag)                      # CellRef::lock (czar nie zamyka drzwi od razu)
		if caster_is_player:
			_toast(dialogue.gmst_text("sMagicLockSuccess", "The lock is closed."), 2.0)
		if audio != null:
			audio.play("Open Lock")
	return true

## Pocisk czaru (ProjectileManager::launchMagicBolt): prędkość fTargetSpellMaxSpeed × szybkość efektu, bez grawitacji.
func launch_bolt(caster: Dictionary, list: Array, source: Dictionary, spell := {}) -> void:
	var cam := player.get_node("Camera3D") as Camera3D
	var mg: Dictionary = magic.effect(int((list[0] as Dictionary).get("effect", -1)))
	var speed: float = float(combat._gmst("fTargetSpellMaxSpeed", 1000.0)) * float(mg.get("speed", 1.0)) / MWCoords.UNITS_PER_METER \
			* magic.race_weight(caster)
	var nd := _bolt_node(list, source, spell, mg)
	add_child(nd)
	nd.global_position = cam.global_position - cam.global_transform.basis.z * 0.6
	_aim_bolt(nd, -cam.global_transform.basis.z)
	projectiles.append({"node": nd, "vel": -cam.global_transform.basis.z * speed, "att": caster, "bolt": list,
		"source": source, "spell": spell, "life": 10.0})

## Węzeł pocisku czaru: model Bolt Visual z obrotem i światłem (mw_spell_vfx.bolt_node), dźwięki lotu w pętli;
## bez modelu (dane bez efektów) – kula w kolorze efektu.
func _bolt_node(list: Array, source: Dictionary, spell: Dictionary, mg: Dictionary) -> Node3D:
	var all: Array = spell.get("effects", list) if not spell.is_empty() else list
	if String(source.get("kind", "")) == "enchantment" and spell.is_empty() and interaction != null:
		var en: Dictionary = magic.item_enchantment(interaction.inventory.item(String(source.get("id", ""))))
		all = en.get("effects", list) if not en.is_empty() else list
	var nd := Node3D.new()
	nd.name = "MagicBolt"
	var model: Node3D = spell_vfx.bolt_node(all, list) if spell_vfx != null else null
	if model != null:
		nd.add_child(model)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		var col: Array = mg.get("color", [255, 128, 64])
		mat.albedo_color = Color8(int(col[0]), int(col[1]), int(col[2]))
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = MWLit.gamma_material(mat)
		nd.add_child(mi)
	if audio != null and spell_vfx != null:
		for sid in spell_vfx.bolt_sounds(list):
			var sp = audio.play(String(sid), Vector3.ZERO)
			if sp != null:
				if sp.finished.is_connected(sp.queue_free):
					sp.finished.disconnect(sp.queue_free)
				sp.finished.connect(sp.play)
				sp.get_parent().remove_child(sp)
				nd.add_child(sp)
				sp.position = Vector3.ZERO
				sp.set_meta("mw_bolt_sound", true)          # odtwarzanie po wstawieniu pocisku do drzewa
	return nd

## Orientacja pocisku: oś lotu modelu (+Y MW = −Z Godota) w kierunku lotu; start dźwięków lotu (węzeł w drzewie).
func _aim_bolt(nd: Node3D, dir: Vector3) -> void:
	for sp in nd.find_children("*", "AudioStreamPlayer3D", true, false):
		if sp.has_meta("mw_bolt_sound") and not (sp as AudioStreamPlayer3D).playing:
			(sp as AudioStreamPlayer3D).play()
	if dir.length() < 1e-4:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD
	nd.look_at(nd.global_position + dir, up)

## Wybuch czaru (explodeSpell): efekty z obszarem na aktorów w promieniu obszar × 22 jednostki (stopy).
func explode_bolt(p: Dictionary, at: Vector3, hit: Dictionary) -> void:
	# CastSpell::inflict(cel, RT_Target): trafiony aktor dostaje wszystkie efekty zasięgu „cel”, także obszarowe;
	# explodeSpell: efekty obszarowe dla aktorów w promieniu obszar × 22 j. od miejsca trafienia (pozycja aktora),
	# z pominięciem rzucającego i trafionego celu, każdy aktor raz ze wszystkimi efektami, które go objęły
	var obj: Node = p.get("hit_object")
	if lua_owns("spell_application"):
		# ProjectileManager::processHits (0.52): LuaManager::magicProjectileHit → I.Projectiles → spellcasting/global.lua
		# (nałożenie na cel, model bez obszaru, wybuch); obiekt trafiony albo aktor – hitObject
		mechanic_ran("spell_application", "lua")
		var hd: Dictionary = magic.lua_source(p.source, p.att)
		var vs := ""
		if not hit.is_empty():
			vs = "player" if hit.get("kind", "") == "player" else String(hit.get("sid", ""))
		elif obj != null:
			vs = String(interaction.sid_of(obj))
		hd["victim"] = lua_host._alias(vs) if vs != "" else ""
		hd["pos"] = MWCoords.godot_to_mw(at)
		var hn: Vector3 = p.get("hit_normal", -(p.get("vel", Vector3.ZERO) as Vector3).normalized())
		hd["normal"] = MWCoords.godot_to_mw(hn).normalized() if hn != Vector3.ZERO else Vector3.ZERO
		lua_host.runtime.magic_projectile_hit(hd)
		return
	if not hit.is_empty():
		magic.bolt_hit(p.att, hit, p.source, p.bolt, p.spell)
	elif obj != null:                          # inflict(obiekt): Otwarcie/Zamknięcie pociskiem na drzwiach i pojemnikach
		_lock_effects(obj, p.bolt, p.att, p.source, p.spell)
	explode_spell(p.bolt, 2, at, p.att, hit, p.source, p.spell, false, obj)

## CastSpell::explodeSpell: list – efekty zasięgu rng_type; at – miejsce (Godot); ignore – cel, który już dostał
## efekty ({} – brak), obj – trafiony obiekt nie-aktor; projectile – z zaczarowanej strzały (bez efektów bez obszaru).
## Aktorzy i obiekty z zamkiem w promieniu obszar × 22 j. (położenie obiektu), bez rzucającego i ignore.
func explode_spell(list: Array, rng_type: int, at: Vector3, caster: Dictionary, ignore: Dictionary, source: Dictionary, spell := {}, projectile := false, obj: Node = null) -> void:
	if not projectile and rng_type == magic.RT_TOUCH and ignore.is_empty() and obj != null \
			and interaction != null and String(interaction.kind_of(obj)).is_empty() and String(interaction.base_of(obj).get("name", "")).is_empty() and not caster.is_empty():
		return                                  # dotyk obiektu bez podpowiedzi – bez wybuchu
	var skip := [String(caster.get("sid", "")), String(ignore.get("sid", ""))]
	var per := {}
	var locks := []
	for e in list:
		var area := int(e.get("area", 0))
		if area <= 0:
			if rng_type == 2 and ignore.is_empty() and not projectile and spell_vfx != null:
				spell_vfx.explode_point(e, at)      # „cel” bez obszaru o świat: model obszaru bez dźwięku
			continue
		var radius := area * 22.0 / MWCoords.UNITS_PER_METER
		var targets := []
		if player.global_position.distance_to(at) <= radius:
			targets.append(combat.player_fighter())
		for key in loaded:
			var refs: Node = loaded[key].get_node_or_null("Refs")
			if refs == null:
				continue
			for n in refs.get_children():
				if n.get_meta("mw_disabled", false) or (n as Node3D).global_position.distance_to(at) > radius:
					continue
				if n.has_meta("mw_actor"):
					targets.append(combat.fighter_of(n))
				elif n != obj and int(e.get("effect", -1)) in [magic.FX_OPEN, magic.FX_LOCK]:
					if locks.is_empty() or locks[-1][0] != n:
						var li := locks.find_custom(func(x): return x[0] == n)
						if li < 0:
							locks.append([n, []])
							li = locks.size() - 1
						(locks[li][1] as Array).append(e)
					else:
						(locks[-1][1] as Array).append(e)
		for t in targets:
			var sid := String(t.get("sid", "")) if not t.is_empty() else ""
			if sid.is_empty() or sid in skip:
				continue
			if not per.has(sid):
				per[sid] = [t, []]
			(per[sid][1] as Array).append(e)
	for sid in per:
		magic.bolt_hit(caster, per[sid][0], source, per[sid][1], spell)
	for l in locks:
		_lock_effects(l[0], l[1], caster, source, spell)
	# model i dźwięk obszaru (explodeSpell); dźwięk trafienia gra playEffects przy nałożeniu efektu na cel
	if spell_vfx != null:
		spell_vfx.explode(list, at)

var death_screen = null                 # zgodność: dawny ekran śmierci (zastąpiony askLoadRecent)
var _death_handled := false

## Śmierć gracza jak OpenMW: Engine – StateManager::endGame (stan „Ended”, bez zapisu i powrotu do gry), po końcu
## animacji śmierci Actors → StateManager::askLoadRecent: bez zapisów – menu główne; inaczej pytanie
## „Ostatni zapis to ''…''. Czy chcesz go wczytać?” (Tak – wczytanie, Nie – menu główne).
func _player_died() -> void:
	player_stats()["health"] = 0.0
	if music != null and not _death_handled:
		music.player_died()
	if _death_handled:
		return
	_death_handled = true
	game_state = "ended"
	if lua_host != null:
		lua_host.actor_died("player")      # Actors::notifyDied gracza
		lua_host.runtime.game_ended()      # StateManager::endGame → onStateChanged w MENU
	# CharacterController::playRandomDeath: animacje pierwszej osoby nie mają śmierci – World::useDeathCamera
	# (trzecia osoba), potem losowa animacja śmierci; askLoadRecent po jej końcu (Result_DeathAnimJustFinished)
	var cam = player_camera()
	if cam != null:
		cam.use_death_camera()
	var t := 0.0
	if player_body != null:
		var st := player_stats()
		var fat_out: bool = st.has("fatigue") and float(st.fatigue) < 0.0
		var kd := bool(st.get("knocked_down", false))
		t = player_body.play_death(player != null and bool(player.swimming), kd and not fat_out, kd and fat_out)
	# czas animacji śmierci – czas gry (skala czasu jak animacje; wcześniej czas rzeczywisty: przy długich klatkach
	# pytanie o wczytanie pojawiało się przed końcem animacji liczonej w klatkach – test_camera w pełnym przebiegu)
	# bez grupy śmierci (playRandomDeath bez animacji): isAnimPlaying(mCurrentDeath) = false – w następnej klatce
	# Result_DeathAnimJustFinished i askLoadRecent
	if t > 0.0:
		get_tree().create_timer(t, true, false, false).timeout.connect(ask_load_recent)
	else:
		get_tree().process_frame.connect(ask_load_recent, CONNECT_ONE_SHOT)

## Postać gracza zbudowana (rasa/klasa/atrybuty) – kontrola śmierci killDeadActors nie dotyczy danych zerowych.
func _player_built() -> bool:
	if combat != null and combat.max_health(combat.player_fighter()) > 0.0:
		return true
	for a in player_stats().get("attributes", []):
		if float(a) > 0.0:
			return true
	return false

const DEATH_ANIM_SECONDS := 3.0         # zgodność (test_start_game): górna granica oczekiwania na pytanie

## Resurrect na graczu (StateManager::resumeGame): koniec gry cofnięty, pytanie o wczytanie już się nie pojawi.
func resume_after_death() -> void:
	if game_state == "ended":
		game_state = "running"
	# CreatureStats::resurrect: zdrowie = maksimum – inaczej kontrola śmierci w _process zabiłaby gracza ponownie
	if combat != null and float(player_stats().get("health", 1.0)) < 1.0:
		player_stats()["health"] = float(combat.max_health(combat.player_fighter()))
		player_stats().erase("has_died")
	_death_handled = false
	if player_body != null:
		player_body.revive()

func ask_load_recent() -> void:
	if game_state != "ended":
		return
	if main_menu != null and main_menu.is_open():
		return
	if last_savegame.is_empty() or not FileAccess.file_exists(last_savegame):
		open_main_menu()
		return
	var desc := last_savegame.get_file().get_basename()
	var h = saves.read_header(last_savegame) if saves != null else null
	if h != null:
		desc = String(h.get("description", desc))
	show_message_box(L10n.text("AskLoadLastSave", "The most recent save is ''{save}''. Do you want to load it?", {"save": desc}),
			[dialogue.gmst_text("sYes", "Yes") if dialogue != null else "Yes", dialogue.gmst_text("sNo", "No") if dialogue != null else "No"], func(i):
		if i == 0:
			load_slot_confirmed(saves.current, last_savegame)
		else:
			open_main_menu(), true)

static func _load_settings(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

## Ustawienia z launchera (plik --settings): tylko opcje obsługiwane przez Runtime.
## Etap 10: ustawienia zmienione w grze – plik obok ustawień z launchera (albo w katalogu zapisów).
func ingame_settings_path() -> String:
	var sp := arg("settings")
	return (sp.get_base_dir() if not sp.is_empty() else saves_dir()).path_join("ingame_settings.json")

func _load_ingame_settings() -> Dictionary:
	var p := ingame_settings_path()
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return (d.get("values", {}) as Dictionary) if d is Dictionary and d.get("values") is Dictionary else {}

## Zapis atomowy (plik tymczasowy + zamiana): dotychczasowe zmiany z gry + nowe.
func save_ingame_settings(changes: Dictionary) -> bool:
	var vals := _load_ingame_settings()
	vals.merge(changes, true)
	var p := ingame_settings_path()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"format": "mwgodot-ingame-settings", "version": 1, "values": vals}, " "))
	f.close()
	return DirAccess.rename_absolute(tmp, p) == OK

# --- [Windows]: ustawienia okien poza zapisem gry (OpenMW: settings.cfg użytkownika) ---------------------------
## Położenie i rozmiar (ułamki ekranu), przypięcie, ukrycie i maksymalizacja okien trybu menu są globalne jak
## sekcja [Windows] w OpenMW – nie zależą od zapisu. Plik window_settings.json obok ustawień z gry (zapis
## atomowy przy każdej zmianie); --window-settings=PLIK wskazuje inny plik; przebiegi testowe (-s) bez pliku
## trzymają ustawienia tylko w pamięci. Zgodność: dawne zapisy z kluczami ui_* w postaci – przy pierwszym
## wczytaniu, gdy pliku jeszcze nie ma, ustawienia są przejmowane do pliku; klucze usuwane z postaci.
const WINDOW_KEYS := ["ui_windows", "ui_pins", "ui_hidden", "ui_max"]
var window_settings := {}
var _window_settings_loaded := false

## Ustawienia skryptów (zakładka Scripts: OMWCamera, OMWControls) – mw_script_settings.gd; plik
## player_storage.json obok ustawień z gry (OpenMW: player_storage.bin); przebiegi testowe (-s) bez pliku.
var script_settings = null

func player_storage_path() -> String:
	var p := arg("player-storage")
	if not p.is_empty():
		return p
	var a := OS.get_cmdline_args()
	if "-s" in a or "--script" in a:
		return ""
	return ingame_settings_path().get_base_dir().path_join("player_storage.json")

func window_settings_path() -> String:
	var p := arg("window-settings")
	if not p.is_empty():
		return p
	var a := OS.get_cmdline_args()
	if "-s" in a or "--script" in a:
		return ""
	return ingame_settings_path().get_base_dir().path_join("window_settings.json")

func _ensure_window_settings() -> void:
	if _window_settings_loaded:
		return
	_window_settings_loaded = true
	var p := window_settings_path()
	if p.is_empty() or not FileAccess.file_exists(p):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary and d.get("windows") is Dictionary:
		for k in WINDOW_KEYS:
			if (d.windows as Dictionary).get(k) is Dictionary:
				window_settings[k] = (d.windows[k] as Dictionary).duplicate(true)

## Słownik jednego rodzaju ustawień okien (ui_windows / ui_pins / ui_hidden / ui_max).
func window_store(key: String) -> Dictionary:
	_ensure_window_settings()
	if not window_settings.get(key) is Dictionary:
		window_settings[key] = {}
	return window_settings[key]

func save_window_settings() -> bool:
	_ensure_window_settings()
	var p := window_settings_path()
	if p.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"format": "mwgodot-window-settings", "version": 1, "windows": window_settings}, " "))
	f.close()
	return DirAccess.rename_absolute(tmp, p) == OK

## Zapis sprzed etapu 9 z ustawieniami okien w postaci gracza: przejęcie (tylko gdy globalnych jeszcze nie ma).
func migrate_window_settings_from_save() -> void:
	_ensure_window_settings()
	var found := false
	for k in WINDOW_KEYS:
		if state.player.has(k):
			found = true
	if not found:
		return
	var p := window_settings_path()
	var have_global := (not p.is_empty() and FileAccess.file_exists(p)) or not window_settings.is_empty()
	if not have_global:
		for k in WINDOW_KEYS:
			if state.player.get(k) is Dictionary:
				window_settings[k] = (state.player[k] as Dictionary).duplicate(true)
	for k in WINDOW_KEYS:
		state.player.erase(k)
	if not have_global:
		save_window_settings()

## Opcje zmieniane w trakcie gry: dźwięk, napisy, mysz, pole widzenia, odległość widzenia, cienie, mgła,
## V-Sync, limit FPS (bez przebudowy świata).
func apply_live_settings() -> void:
	# [Game] smooth animation transitions (OpenMW, domyślnie wyłączone) – AnimBlendController w warstwach animacji
	AnimLayers.smooth_transitions = bool(settings.get("smooth_animation_transitions", false))
	# [Game] use additional anim sources (etap 11): nowe biblioteki animacji postaci (już zbudowane – bez zmian,
	# jak w OpenMW, gdzie zmiana wymaga ponownego uruchomienia)
	ActorVisual.use_additional_anim_sources = bool(settings.get("use_additional_anim_sources", false))
	if water_reflection != null:
		water_reflection.configure(int(settings.get("water_reflection_detail", 2)), int(settings.get("water_rtt_size", 512)))
	preload("res://scripts/mw/mw_environment.gd").set_water_features(bool(settings.get("water_refraction", false)),
		bool(settings.get("sunlight_scattering", true)), bool(settings.get("wobbly_shores", true)))
	get_viewport().anisotropic_filtering_level = anisotropy_level(int(settings.get("anisotropy", 4)))
	_apply_light_settings()
	_apply_engine_settings()
	if audio != null:
		audio.voice_volume = float(settings.get("voice_volume", 0.8))
		audio.sfx_volume = float(settings.get("sfx_volume", 1.0))
		audio.footsteps_volume = float(settings.get("footsteps_volume", 0.2))
	if music != null:
		music.volume = float(settings.get("music_volume", 0.5))
		if music.is_playing() and music._fade <= 0.0:
			music._player.volume_db = linear_to_db(maxf(music.volume, 0.0001))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.get("master_volume", 1.0)), 0.0001)))
	if player != null:
		player.mouse_sens = float(settings.get("mouse_sensitivity", 0.0025))
		player.invert_y = bool(settings.get("invert_y", false))
		if player.controller != null:
			player.controller.invert_x = bool(settings.get("invert_x", false))
			player.controller.always_run = bool(settings.get("always_run", false))
		var cam := player.get_node_or_null("Camera3D") as Camera3D
		if cam != null and arg("fov").is_empty():
			cam.fov = float(settings.get("fov", 60))
			cam.far = float(settings.get("view_distance", 1500))
			if envr != null:
				envr.fog_distance = cam.far
	Engine.max_fps = int(settings.get("max_fps", 0))
	if envr != null:
		_apply_shadow_settings()
		envr.env.fog_enabled = bool(settings.get("fog", true))
		if envr.has_method("set_water_mode"):
			envr.set_water_mode("shader" if bool(settings.get("water_shader", true)) else "simple")
		envr.rain_ripple_detail = int(settings.get("rain_ripple_detail", 1))      # [Water] rain ripple detail
	# ustawienia z okna opcji OpenMW (Prefs/Controls/Video)
	UI.set_window_alpha(float(settings.get("menu_transparency", 0.84)))
	if tooltips != null:
		tooltips.delay = float(settings.get("tooltip_delay", 0.0))
	if gamepad != null:
		gamepad.enabled = bool(settings.get("enable_controller", true))
	if controller_menus != null:
		controller_menus.configure(settings)
	if combat != null:
		combat.difficulty = int(settings.get("difficulty", 0))
	if mw_hud != null and mw_hud.get("crosshair") != null and mw_hud.crosshair != null:
		mw_hud.crosshair_enabled = bool(settings.get("crosshair", true))
	if mw_hud != null and "hud_fog_of_war" in mw_hud:
		mw_hud.hud_fog_of_war = bool(settings.get("hud_map_fog_of_war", false))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(vsync_mode_value())
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, not bool(settings.get("window_border", true)))

## Ustawienia OpenMW 0.52 z odpowiednikiem w Godocie (docs/USTAWIENIA-OPENMW.md).
func _apply_engine_settings() -> void:
	# [Shaders] soft particles
	preload("res://scripts/mw/mw_lit.gd").apply_soft_particles(get_tree().root, bool(settings.get("soft_particles", false)))
	# wygładzanie krawędzi: MSAA (OpenMW [Video] antialiasing) nie współpracuje z mgłą kompozytora, więc FXAA/SMAA Godota
	get_viewport().screen_space_aa = {"fxaa": Viewport.SCREEN_SPACE_AA_FXAA, "smaa": Viewport.SCREEN_SPACE_AA_SMAA}.get(
		String(settings.get("antialiasing", "off")), Viewport.SCREEN_SPACE_AA_DISABLED)
	# [Video] contrast, gamma
	_apply_screen_gamma(float(settings.get("screen_contrast", 1.0)), float(settings.get("screen_gamma", 1.0)))
	# [Sound] device: nazwa urządzenia Godota; pusta – domyślne systemu
	var dev := String(settings.get("sound_device", ""))
	if dev.is_empty() or not dev in AudioServer.get_output_device_list():
		dev = "Default"
	if AudioServer.output_device != dev:
		AudioServer.output_device = dev
	# [Input] camera y multiplier
	var cy := float(settings.get("camera_y_multiplier", 1.0))
	if gamepad != null:
		gamepad.camera_y_multiplier = cy
	if player != null and player.controller != null:
		player.controller.camera_y_multiplier = cy
	if envr != null:
		envr.stomp_mode = clampi(int(settings.get("stomp_mode", 2)), 0, 2)
		envr.stomp_intensity = clampi(int(settings.get("stomp_intensity", 1)), 0, 2)
		var df := {}
		if bool(settings.get("use_distant_fog", false)):
			df = {"land_start": float(settings.get("distant_land_fog_start", 16384)), "land_end": float(settings.get("distant_land_fog_end", 40960)),
				"underwater_start": float(settings.get("distant_underwater_fog_start", -4096)), "underwater_end": float(settings.get("distant_underwater_fog_end", 2457.6)),
				"interior_start": float(settings.get("distant_interior_fog_start", 0)), "interior_end": float(settings.get("distant_interior_fog_end", 16384))}
		if envr.distant_fog != df:
			envr.distant_fog = df
			if envr.interior:
				envr.set_interior(envr._interior_cell)
			elif not envr.wm.result.is_empty():
				envr.apply()

var _gamma_layer: CanvasLayer = null

## setGammaContrast: v = (v − 0,5) · kontrast + 0,5, potem v^(1/gamma) – na gotowym obrazie razem z interfejsem.
func _apply_screen_gamma(contrast: float, gamma: float) -> void:
	if is_equal_approx(contrast, 1.0) and is_equal_approx(gamma, 1.0):
		if _gamma_layer != null:
			_gamma_layer.queue_free()
			_gamma_layer = null
		return
	if _gamma_layer == null:
		_gamma_layer = CanvasLayer.new()
		_gamma_layer.layer = 128
		_gamma_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var r := ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = "shader_type canvas_item;\nuniform sampler2D scr : hint_screen_texture, repeat_disable, filter_nearest;\nuniform float contrast = 1.0;\nuniform float inv_gamma = 1.0;\nvoid fragment() {\n\tvec3 c = texture(scr, SCREEN_UV).rgb;\n\tCOLOR = vec4(pow(clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0), vec3(inv_gamma)), 1.0);\n}"
		r.material = sm
		_gamma_layer.add_child(r)
		add_child(_gamma_layer)
	var m := (_gamma_layer.get_child(0) as ColorRect).material as ShaderMaterial
	m.set_shader_parameter("contrast", contrast)
	m.set_shader_parameter("inv_gamma", 1.0 / maxf(gamma, 0.1))

## [Shadows]: poziom z programu startowego („shadows”) i ustawienia szczegółowe (zakładka Shadows okna opcji).
func _apply_shadow_settings() -> void:
	envr.shadow_casters = {"actors": bool(settings.get("shadow_actors", true)), "player": bool(settings.get("shadow_player", true)),
		"terrain": bool(settings.get("shadow_terrain", true)), "objects": bool(settings.get("shadow_objects", true))}
	envr.indoor_shadows = bool(settings.get("indoor_shadows", true))
	envr.shadow_resolution = int(settings.get("shadow_map_resolution", -1))
	envr.shadow_distance = float(settings.get("shadow_distance", -1))
	envr.configure_shadows(String(settings.get("shadows", "medium")))

## [Shaders] maximum light distance, light fade start, minimum interior brightness (ustawienia gry
## „maximum_light_distance”, „light_fade_start”, „minimum_interior_brightness”), od 0.52 light radius multiplier
## i particle point lighting – zakładka Lights w oknie opcji.
func _apply_light_settings() -> void:
	MWCellBuilder.set_radius_mult(get_tree(), clampf(float(settings.get("light_radius_multiplier", 1.75)), 0.0, 100.0))
	MWTravel.terrain_obstructs = bool(settings.get("terrain_obstructs_focus", false))   # [Game] terrain obstructs focus
	RenderingServer.global_shader_parameter_set("mw_particle_points", 1.0 if bool(settings.get("particle_point_lighting", true)) else 0.0)
	if envr != null:
		envr.match_sunlight_to_sun = bool(settings.get("match_sunlight_to_sun", false))
	var fe := clampf(float(settings.get("maximum_light_distance", 8192.0)), 0.0, 8192.0)
	var fs := clampf(float(settings.get("light_fade_start", 0.85)), 0.0, 1.0)
	var mb := clampf(float(settings.get("minimum_interior_brightness", 0.08)), 0.0, 1.0)
	var changed := fe != MWCellBuilder.light_fade_end or fs != MWCellBuilder.light_fade_start
	MWCellBuilder.light_fade_end = fe
	MWCellBuilder.light_fade_start = fs
	# LightAttenuation (Fallback::Map; brakujące – domyślne Morrowind.ini) dla tłumienia świateł MWLit
	var fa: Dictionary = MWCellBuilder.att_fallback
	for pair in [["UseConstant", "use_constant", "b"], ["ConstantValue", "constant", "f"], ["UseLinear", "use_linear", "b"],
			["LinearMethod", "linear_method", "i"], ["LinearValue", "linear", "f"], ["LinearRadiusMult", "linear_radius_mult", "f"],
			["UseQuadratic", "use_quadratic", "b"], ["QuadraticMethod", "quadratic_method", "i"], ["QuadraticValue", "quadratic", "f"],
			["QuadraticRadiusMult", "quadratic_radius_mult", "f"], ["OutQuadInLin", "out_quad_in_lin", "b"]]:
		var v := fallback("LightAttenuation_" + String(pair[0])).strip_edges()
		if v.is_empty():
			continue
		match String(pair[2]):
			"b": fa[pair[1]] = v.to_int() != 0
			"i": fa[pair[1]] = v.to_int()
			_: fa[pair[1]] = v.to_float()
	if changed:
		for l in get_tree().root.find_children("*", "OmniLight3D", true, false):
			MWCellBuilder.apply_light_fade(l)
	var env_script := preload("res://scripts/mw/mw_environment.gd")
	if env_script.min_interior_brightness != mb:
		env_script.min_interior_brightness = mb
		if envr != null and not interior.is_empty():
			envr.set_interior(db.get_cell("int:" + interior.to_lower()))

## [General] anisotropy (0–16) → poziom filtrowania anizotropowego widoku (wyłączone, 2×, 4×, 8×, 16×).
static func anisotropy_level(a: int) -> Viewport.AnisotropicFiltering:
	if a >= 16:
		return Viewport.ANISOTROPY_16X
	if a >= 8:
		return Viewport.ANISOTROPY_8X
	if a >= 4:
		return Viewport.ANISOTROPY_4X
	if a >= 2:
		return Viewport.ANISOTROPY_2X
	return Viewport.ANISOTROPY_DISABLED

## [Video] vsync mode: 0 wyłączone, 1 włączone, 2 adaptacyjne (ustawienia: vsync + vsync_adaptive).
func vsync_mode_value() -> int:
	if not bool(settings.get("vsync", true)):
		return DisplayServer.VSYNC_DISABLED
	return DisplayServer.VSYNC_ADAPTIVE if bool(settings.get("vsync_adaptive", false)) else DisplayServer.VSYNC_ENABLED

## --no-focus=1: okno pomiarowe nie przyjmuje klawiatury ani myszy (bez fokusu, mysz przechodzi do okien pod
## spodem, kursor nie jest przechwytywany) – sondy i pomiary nie zależą od pracy użytkownika przy komputerze.
var _no_input_cached := -1

func no_input_window() -> bool:
	return not arg("no-focus").is_empty() and arg("no-focus") != "0"

## Tryb okna i rozdzielczość (SettingsWindow::onWindowModeChanged / onResolutionAccept).
func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		# --headless-size=SZERxWYS: rozmiar ekranu w trybie bez okna (sterownik headless ma 64×64) – układ okien w testach
		var hs := arg("headless-size").split("x")
		if hs.size() == 2:
			get_window().size = Vector2i(int(hs[0]), int(hs[1]))
		return
	# --no-focus=1 (pomiary, sondy z oknem): okno nie przejmuje fokusu, więc nie przechwytuje klawiatury i myszy
	# użytkownika pracującego obok
	if no_input_window():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)   # mysz przechodzi dalej
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# [Video] screen: numer ekranu (−1 – bieżący ekran okna)
	var scr_no := int(settings.get("screen", -1))
	if scr_no >= 0 and scr_no < DisplayServer.get_screen_count() and scr_no != DisplayServer.window_get_current_screen():
		DisplayServer.window_set_current_screen(scr_no)
	match String(settings.get("window_mode", "windowed")):
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"exclusive":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var r := String(settings.get("resolution", "1280x720")).split("x")
			if r.size() == 2:
				var want := Vector2i(int(r[0]), int(r[1]))
				var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				# okno pomiarowe (--no-focus): stały rozmiar (wskazówki min = max) – menedżer okien z kafelkowaniem nie
				# zmienia go wtedy (zrzuty 2026-12-17/18 miały 3440×1331, 1719×661, 1152×648 zamiast zadanego)
				_set_window_size(want, no_input_window())
				if scr.size.x > 0:
					DisplayServer.window_set_position(scr.position + (scr.size - want).max(Vector2i.ZERO) / 2)
				_want_window = want
				_window_checks = 3

var _want_window := Vector2i.ZERO
var _window_checks := 0

## Rozmiar okna po zastosowaniu (menedżer okien może go zmienić po chwili – także długo po starcie: zrzut fpcmp
## 2026-12-18 05:56 miał 1152×648 przy żądanym 1920×1080). Okno pomiarowe (--no-focus): sprawdzane przez cały
## czas pracy (okno i obszar widoku), przywracane; pozostałe – do 3 prób. MWGODOT_WARN window_size przy każdej
## rozbieżności (narzędzia pomiarowe odrzucają zrzut o innym rozmiarze).
func _check_window_size() -> void:
	if _window_checks <= 0 or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		_window_checks = 0
		return
	var cur := DisplayServer.window_get_size()
	var vp := Vector2i(get_viewport().get_visible_rect().size)
	if cur == _want_window and vp == _want_window:
		return
	print("MWGODOT_WARN window_size ", cur, " widok ", vp, " zamiast ", _want_window)
	if not no_input_window():
		_window_checks -= 1
		if _window_checks <= 0:
			return
	_set_window_size(_want_window, no_input_window())

## Rozmiar przez węzeł Window (nie bezpośrednio DisplayServer): okno główne Godota przechowuje własny rozmiar
## i z niego liczy obszar widoku – po DisplayServer.window_set_size okno systemowe miało 1920×1080, a widok gry
## został 1152×648 (rekord fpcmp 2026-12-18 06:30, MWGODOT_WARN „widok (1152, 648)”).
func _set_window_size(want: Vector2i, fixed: bool) -> void:
	var w := get_window()
	if fixed:
		w.unresizable = true
		w.min_size = want
		w.max_size = want
	else:
		w.min_size = Vector2i.ZERO
		w.max_size = Vector2i.ZERO
	w.size = want
	if DisplayServer.window_get_size() != want:
		DisplayServer.window_set_size(want)

func _apply_settings() -> void:
	apply_live_settings()
	if settings.is_empty():
		return
	apply_display()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(vsync_mode_value())
	Engine.max_fps = int(settings.get("max_fps", 0))
	get_viewport().scaling_3d_scale = float(settings.get("scale_3d", 1.0))
	_apply_shadow_settings()
	envr.set_water_mode("shader" if bool(settings.get("water_shader", true)) else "simple")
	envr.env.fog_enabled = bool(settings.get("fog", true))
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.far = float(settings.get("view_distance", 1500))
		envr.fog_distance = cam.far

func _start_position() -> Vector3:
	return _start_transform().origin

## Miejsce startu. Kolejność: --pos (jednostki MW) → nazwane miejsce (--start, ustawienie „start_location”,
## potem Balmora i Seyda Neen) → środek pierwszej komórki zewnętrznej.
## Nazwane miejsce: punkt wyjścia z budynku tego miasta (cel drzwi wnętrza „<miasto>, …” prowadzących na
## zewnątrz) najbliższy środka komórek miasta – ulica przed drzwiami, nie dach ani rzeka.
func _start_transform() -> Transform3D:
	var p := arg("pos")
	if not p.is_empty():
		var v := p.split(",")
		return Transform3D(Basis(), MWCoords.mw_to_godot(Vector3(float(v[0]), float(v[1]), float(v[2]))))
	if interior.is_empty():
		for name in [arg("start"), arg("cell"), String(settings.get("start_location", "")), "Balmora", "Seyda Neen"]:
			if name.is_empty():
				continue
			var t = _named_start(name)
			if t != null:
				start_name = name
				return t
	if not interior.is_empty():
		var ip = find_interior_position(interior)
		if ip != null:
			return ip
	# środek pierwszej komórki zewnętrznej z indeksu, nad terenem
	for c in db.cell_index():
		if not c.get("interior", false) and interior.is_empty():
			var g: Array = c["grid"]
			var mw := Vector3((g[0] + 0.5) * MWCoords.CELL_SIZE, (g[1] + 0.5) * MWCoords.CELL_SIZE, 0)
			var pos := MWCoords.mw_to_godot(mw)
			var cell := db.get_cell(c["key"])
			if cell.get("terrain") != null:
				var t := db.get_terrain(cell["terrain"])
				var o: Array = t["origin_godot"]
				pos.y = MWTerrain.height_at(t, pos - Vector3(o[0], o[1], o[2])) + 2.0
			return Transform3D(Basis(), pos)
	return Transform3D(Basis(), Vector3(0, 2, 0))

var start_name := ""

## World::findInteriorPosition (start w komórce wewnętrznej, COC): drzwi teleportujące z tej komórki posortowane
## wg identyfikatora i komórki docelowej; w komórce, do której prowadzą, szukane są dowolne drzwi z celem w naszej
## komórce – ich miejsce docelowe (bez obrotu). Bez takich drzwi – miejsce pierwszego obiektu statycznego.
## (Znaczniki cocmarkerheading/xmarkerheading OpenMW szuka tylko wśród obiektów ESM4.) → Transform3D albo null
func find_interior_position(name: String) -> Variant:
	var cell := db.get_cell("int:" + name.to_lower())
	if cell.is_empty():
		return null
	var doors := []
	for r in cell.get("refs", []):
		var ex: Dictionary = r.get("extra", {}) if r.get("extra") is Dictionary else {}
		if ex.get("door_dest") is Dictionary:
			doors.append(r)
	doors.sort_custom(func(a, b):
		var ia := String(a.base).to_lower()
		var ib := String(b.base).to_lower()
		if ia != ib:
			return ia < ib
		return String(a.extra.get("door_dest_cell", "")).to_lower() < String(b.extra.get("door_dest_cell", "")).to_lower())
	for d in doors:
		var dc := String(d.extra.get("door_dest_cell", ""))
		var dd: Dictionary = d.extra.door_dest
		var src := {}
		if not dc.is_empty():
			src = db.get_cell("int:" + dc.to_lower())
		elif dd.get("godot") is Dictionary:
			var o: Array = dd.godot.origin
			src = db.get_cell(db.exterior_key(MWCoords.cell_of(Vector3(o[0], o[1], o[2]))))
		for r2 in src.get("refs", []):
			var ex2: Dictionary = r2.get("extra", {}) if r2.get("extra") is Dictionary else {}
			if String(ex2.get("door_dest_cell", "")).to_lower() == name.to_lower() and ex2.get("door_dest") is Dictionary:
				var o2: Array = ex2.door_dest.godot.origin
				return Transform3D(Basis(), Vector3(o2[0], o2[1], o2[2]))
	for r in cell.get("refs", []):
		if String(db.get_object(String(r.base)).get("type", "")) == "STAT":
			var o3: Array = r.godot.origin
			return Transform3D(Basis(), Vector3(o3[0], o3[1], o3[2]))
	return null

## OpCOC (CenterOnCell): findInteriorPosition, a gdy nie ma takiego wnętrza – findExteriorPosition (komórka
## zewnętrzna o tej nazwie, środek nad terenem). → false, gdy komórki nie ma.
func center_on_cell(name: String) -> bool:
	var ip = find_interior_position(name)
	if ip != null:
		var nm := String(db.find_cell("int:" + name.to_lower()).get("name", name))
		travel({"cell_key": "int:" + name.to_lower(), "cell_name": nm, "transform": ip})
		return true
	for c in db.cell_index():
		if not c.get("interior", false) and String(c.get("name", "")).to_lower() == name.to_lower():
			var g: Array = c["grid"]
			center_on_exterior(int(g[0]), int(g[1]))
			return true
	return false

## OpCOE (CenterOnExterior): środek komórki zewnętrznej x, y, nad terenem.
func center_on_exterior(x: int, y: int) -> void:
	var pos := MWCoords.mw_to_godot(Vector3((x + 0.5) * MWCoords.CELL_SIZE, (y + 0.5) * MWCoords.CELL_SIZE, 0))
	var cell := db.get_cell(db.exterior_key(Vector2i(x, y)))
	if cell.get("terrain") != null:
		var t := db.get_terrain(cell["terrain"])
		var o: Array = t["origin_godot"]
		pos.y = MWTerrain.height_at(t, pos - Vector3(o[0], o[1], o[2]))
	pos.y += 2.0
	travel({"cell_key": "", "cell_name": "", "transform": Transform3D(Basis(), pos)})

## OpTCL (ToggleCollision): bez kolizji gracz porusza się swobodnie (lot przez ściany). → kolizja włączona
func toggle_collision() -> bool:
	if player == null:
		return true
	player.fly = not player.fly
	return not player.fly

## OpFillMap: wszystkie nazwane komórki zewnętrzne znane na mapie świata.
func fill_map() -> void:
	var visited: Dictionary = state.player.get("map_visited", {})
	for c in db.cell_index():
		if not c.get("interior", false) and not String(c.get("name", "")).is_empty():
			var g: Array = c["grid"]
			visited["%d,%d" % [int(g[0]), int(g[1])]] = true
	state.player["map_visited"] = visited

func _named_start(name: String) -> Variant:
	var lname := name.to_lower()
	var centre := Vector3.ZERO
	var n_ext := 0
	for c in db.cell_index():
		if not c.get("interior", false) and String(c.get("name", "")).to_lower() == lname:
			var g: Array = c["grid"]
			centre += MWCoords.mw_to_godot(Vector3((g[0] + 0.5) * MWCoords.CELL_SIZE, (g[1] + 0.5) * MWCoords.CELL_SIZE, 0))
			n_ext += 1
	# punkty wyjścia z budynków miasta (cele drzwi wnętrz „<miasto>, …” prowadzących na zewnątrz)
	var exits: Array[Transform3D] = []
	for c in db.cell_index():
		if not c.get("interior", false) or not String(c.get("name", "")).to_lower().begins_with(lname + ","):
			continue
		for r in db.get_cell(c["key"]).get("refs", []):
			var ex: Dictionary = r.get("extra", {})
			if not ex.has("door_dest") or not String(ex.get("door_dest_cell", "")).is_empty():
				continue  # tylko drzwi prowadzące na zewnątrz
			var g: Dictionary = ex["door_dest"].get("godot", {})
			var o: Array = g.get("origin", [0, 0, 0])
			var q: Array = g.get("quat", [0, 0, 0, 1])
			var pos := Vector3(o[0], o[1], o[2])
			if db.find_cell(db.exterior_key(MWCoords.cell_of(pos))).is_empty():
				continue  # komórka poza przekonwertowanym zakresem
			exits.append(Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3])), pos + Vector3(0, 0.1, 0)))
	if n_ext > 0:
		centre /= n_ext
	elif not exits.is_empty():
		for t in exits:
			centre += t.origin
		centre /= exits.size()
	else:
		return null
	if not exits.is_empty():
		var best: Transform3D = exits[0]
		var best_d := INF
		for t in exits:
			var d := Vector2(t.origin.x - centre.x, t.origin.z - centre.z).length()
			if d < best_d:
				best_d = d
				best = t
		return best
	# brak wnętrz: środek komórek miasta, nad terenem (może wypaść na dachu – lepsze niż góry obok)
	var cell := db.get_cell(db.exterior_key(MWCoords.cell_of(centre)))
	if cell.is_empty() or cell.get("terrain") == null:
		return null
	var tr := db.get_terrain(cell["terrain"])
	var to: Array = tr["origin_godot"]
	centre.y = MWTerrain.height_at(tr, centre - Vector3(to[0], to[1], to[2])) + 2.0
	return Transform3D(Basis(), centre)

func _setup_hud() -> void:
	# wygląd Morrowinda dla wszystkich okien gry (motyw okna głównego dziedziczą wszystkie kontrolki)
	UI.setup(data_dir)
	var th: Theme = UI.theme(UI.ui_scale())
	var dt := ThemeDB.get_default_theme()       # domyślny motyw (dziedziczą go wszystkie kontrolki, także pod CanvasLayer)
	dt.merge_with(th)
	dt.default_font = th.default_font
	dt.default_font_size = th.default_font_size
	ThemeDB.fallback_font = th.default_font
	ThemeDB.fallback_font_size = th.default_font_size
	var cl := CanvasLayer.new()
	hud = RichTextLabel.new()      # BBCode: formatowanie z tłumaczeń ([c] [b] [i]) i znacznik QA
	hud.bbcode_enabled = true
	hud.fit_content = true
	hud.scroll_active = false
	hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = Vector2(12, 8)
	hud.size = Vector2(1600, 120)
	hud.visible = show_coords
	cl.add_child(hud)
	add_child(cl)

var _frames := 0

## Tryb zrzutu (porównania z OpenMW, np. ujęcia MCP-openMW openmw_capture_plan):
##   --camera=x,y,z   pozycja kamery (jednostki MW)      --look=yaw,pitch  radiany jak w OpenMW
##                    (yaw 0 = północ/+Y, zgodnie z ruchem wskazówek; pitch > 0 = w dół)
##   --hour=12  --weather=clear  --fov=60 (pionowe, jak OpenMW)  --screenshot=PLIK.png  --shot-frames=120
##   --save=PLIK.mwsave (zapis gry w chwili zrzutu)   --load=PLIK.mwsave (także poza trybem zrzutu: wczytanie przy starcie)
##   --console="twa;tcl" (polecenia konsoli przed zrzutem)
## Kamera stoi w miejscu (latanie), czas zatrzymany, pasek ukryty; po zrzucie gra kończy się (--quit=0: zostaje).
func _apply_capture() -> void:
	var c := arg("camera")
	if not c.is_empty():
		var v := c.split(",")
		player.fly = true
		player.global_position = MWCoords.mw_to_godot(Vector3(float(v[0]), float(v[1]), float(v[2]))) - Vector3(0, 1.65, 0)
		player.velocity = Vector3.ZERO
	var look := arg("look")
	if not look.is_empty():
		var l := look.split(",")
		player.rotation.y = -float(l[0])
		var cam := player.get_node_or_null("Camera3D") as Camera3D
		if cam and l.size() > 1:
			cam.rotation.x = -float(l[1])
	var fov := arg("fov")
	if not fov.is_empty():
		var cam2 := player.get_node_or_null("Camera3D") as Camera3D
		if cam2:
			cam2.fov = float(fov)
	# etap 10: DaysPassed (faza i położenie księżyców) i obrót kopuły nocy z OpenMW (porównania zrzutów)
	var dp := arg("days-passed")
	if not dp.is_empty() and scripts != null:
		scripts.set_global("dayspassed", float(dp))
	var roll := arg("star-roll")
	if not roll.is_empty():
		envr.night_roll = float(roll)
	var hour := arg("hour")
	if not hour.is_empty():
		envr.time_running = false
		envr.game_hour = float(hour)
		envr.apply()
	var w := arg("weather").to_lower()
	if not w.is_empty():
		envr.forced_weather = envr.wm.canon(w)        # także nazwy OpenMW (Thunderstorm, Ashstorm)
		envr.pick_weather()
	# polecenia konsoli przed zrzutem (porównania MCP, np. --console="twa" – woda wyłączona), rozdzielane „;”
	var cc := arg("console")
	if not cc.is_empty() and console != null:
		for cmd in cc.split(";", false):
			console.execute(cmd.strip_edges())
	if not arg("screenshot").is_empty() and hud:
		hud.visible = false
		if mw_hud != null:
			mw_hud.set_hud_visible(false)

## --wolf-diag=1: co 5 s stan wyglądu wilkołaka gracza (MWGODOT_WOLF – kształty, kości, grupy animacji, wysokość
## modelu, pole widzenia, nakładka) – sprawdzenie na danych gracza bez zrzutów ekranu.
var _wolf_diag_t := 0.0

var _wolf_diag_become := false

func _wolf_diag_tick(dt: float) -> void:
	if arg("wolf-diag").is_empty() or player_body == null:
		return
	_wolf_diag_t += dt
	# --wolf-diag=become: po 3 s gry gracz zmienia się w wilkołaka (jak BecomeWerewolf ze skryptu)
	if arg("wolf-diag") == "become" and not _wolf_diag_become and _wolf_diag_t >= 3.0 and scripts != null \
			and not player_stats().is_empty():
		_wolf_diag_become = true
		scripts.set_werewolf(combat.player_fighter(), true)
	if _wolf_diag_t < 5.0:
		return
	_wolf_diag_t = 0.0
	var out := {"werewolf": bool(player_stats().get("werewolf", false)), "fov": (player.get_node("Camera3D") as Camera3D).fov,
		"first_person": player_camera() == null or player_camera().is_first_person(),
		"overlay": mw_hud != null and mw_hud.wolf_fader != null and mw_hud.wolf_fader.visible}
	for pair in [["model", player_body.model], ["fp", player_body.fp_model]]:
		var m: Node3D = pair[1]
		if m == null:
			continue
		var d := {"werewolf": bool(m.get_meta("mw_werewolf", false)), "skinned": 0, "rigid": 0}
		var aabb := AABB()
		var first := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			if mm.mesh == null:
				continue
			d[("skinned" if mm.skin != null else "rigid")] += 1
			if mm.skin == null:
				var b := mm.global_transform * mm.get_aabb()
				aabb = b if first else aabb.merge(b)
				first = false
		var sk := m.get_node_or_null("Skeleton") as Skeleton3D
		d["bones"] = sk.get_bone_count() if sk != null else 0
		if sk != null and sk.find_bone("Head") >= 0:
			d["head_y"] = snappedf((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin.y - player.global_position.y, 0.001)
		var ap := m.get_node_or_null("MWAnimations") as AnimationPlayer
		d["anims"] = ap.get_animation_list().size() if ap != null else 0
		d["playing"] = String(ap.current_animation) if ap != null else ""
		d["rigid_top"] = snappedf(aabb.end.y - player.global_position.y, 0.001) if not first else 0.0
		out[pair[0]] = d
	print("MWGODOT_WOLF ", JSON.stringify(out))

## Czas klatki w trybie zrzutu (druga połowa klatek przed zrzutem – po wczytaniu): średnia, percentyle, GPU –
## porównanie wydajności wariantów (np. oświetlenie MWLit) przy identycznej kamerze, bez sterowania oknem.
var _shot_ft := PackedFloat32Array()
var _shot_gpu := 0.0

func _shot_perf_tick(delta: float) -> void:
	var n := int(arg("shot-frames", "120"))
	if arg("screenshot").is_empty():
		return
	if _frames == n / 2:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	elif _frames > n / 2 and _frames <= n:
		_shot_ft.append(delta * 1000.0)
		_shot_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())

func _shot_perf_line() -> String:
	if _shot_ft.is_empty():
		return "{}"
	var fr := _shot_ft.duplicate()
	fr.sort()
	var tot := 0.0
	for f in fr:
		tot += f
	var pct := func(q: float) -> float: return snappedf(fr[clampi(int(ceil(q * fr.size())) - 1, 0, fr.size() - 1)], 0.01)
	return JSON.stringify({"n": fr.size(), "mean_ms": snappedf(tot / fr.size(), 0.01), "p50": pct.call(0.5),
		"p95": pct.call(0.95), "p99": pct.call(0.99), "max": snappedf(fr[fr.size() - 1], 0.01),
		"gpu_ms": snappedf(_shot_gpu / fr.size(), 0.01),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})

var _shot_delay := 0
var _shot_win := 0
var _seq_k := 0

func _capture_tick() -> void:
	var shot := arg("screenshot")
	if not shot.is_empty() and is_revealing():
		_shot_delay += 1                     # ekran wczytywania (nawigacja, potoki) – klatki liczone od odsłonięcia świata
	if shot.is_empty() or _frames != int(arg("shot-frames", "120")) + _shot_delay:
		return
	# --shot-sequence=N[,obrót_rad]: N kolejnych klatek (co 2 klatki, kamera obracana o zadany kąt w poziomie) –
	# analiza migotania (gwiazdy, cienkie linie) w jednym procesie; pliki <zrzut>-seqK.png
	var seq := arg("shot-sequence").split(",")
	if _seq_k > 0:
		shot = shot.get_basename() + "-seq%d.png" % _seq_k
	# okno o innym rozmiarze niż żądany (menedżer okien): przywrócenie i do 60 klatek odroczenia zrzutu
	if _want_window != Vector2i.ZERO and Vector2i(get_viewport().get_visible_rect().size) != _want_window and _shot_win < 60:
		_window_checks = maxi(_window_checks, 1)
		_check_window_size()
		_shot_win += 1
		_shot_delay += 1
		return
	if player and player.fly:
		player.velocity = Vector3.ZERO
	var img := get_viewport().get_texture().get_image()
	if envr != null and envr.sky_mat != null and not envr.interior:
		# stan nieba w chwili zrzutu (porównania z OpenMW): dzień, księżyce, kierunek kamery
		var vc := get_viewport().get_camera_3d()
		print("MWGODOT_SKY day=", envr.time_day(), " hour=", snappedf(envr.game_hour, 0.01), " moons=", JSON.stringify(envr.moon_states),
			" moon_on=", envr.sky_mat.get_shader_parameter("moon_on"), " glare=", envr.wm.result.get("glare", 0.0),
			" forward=", (-vc.global_transform.basis.z) if vc != null else Vector3.ZERO)
		var pr = envr.precip
		if pr != null:
			print("MWGODOT_PRECIP rain=", pr.rain, " drops=", pr.pos.size(), " drawn=", pr._mm.multimesh.visible_instance_count,
				" rate=", snappedf(pr.rate, 0.1), " alpha=", snappedf(pr.alpha, 0.01),
				" effect=", pr.effect_node.name if pr.get("effect_node") != null else "", " weather=", envr.weather, " flash=", snappedf(envr.flash, 0.01))
	# kamera w chwili zrzutu (MW): porównania z OpenMW wymagają identycznego położenia i kierunku
	var vcam := get_viewport().get_camera_3d()
	if vcam != null:
		var cp := MWCoords.godot_to_mw(vcam.global_position)
		var fw := -vcam.global_transform.basis.z
		print("MWGODOT_SHOT_CAMERA ", JSON.stringify({"pos": [snappedf(cp.x, 0.1), snappedf(cp.y, 0.1), snappedf(cp.z, 0.1)],
			"yaw": snappedf(atan2(fw.x, -fw.z), 0.0001), "pitch": snappedf(-asin(clampf(fw.y, -1.0, 1.0)), 0.0001),
			"fov": vcam.fov, "keep_aspect": vcam.keep_aspect, "requested": arg("camera")}))
	DirAccess.make_dir_recursive_absolute(shot.get_base_dir())
	var err := img.save_png(shot)
	print("MWGODOT_SHOT_PERF ", _shot_perf_line())
	print("MWGODOT_SHOT ", shot, " ", img.get_width(), "x", img.get_height(), " err=", err,
		" flora=", JSON.stringify(builder.flora.stats if builder.flora else {}))
	if seq.size() >= 1 and not seq[0].is_empty() and _seq_k + 1 < int(seq[0]):
		_seq_k += 1
		if seq.size() >= 2:
			player.rotation.y -= float(seq[1])              # odchylenie jak --look (MW: dodatnie w prawo)
		_shot_delay += 2
		return
	var sp := arg("save")
	if not sp.is_empty():
		print("MWGODOT_SAVED ", sp, " ", save_game(sp))
	if arg("quit", "1") != "0":
		get_tree().quit(0 if err == OK else 4)

var _last_pos := Vector3.ZERO
const SmallFeatureCull := preload("res://scripts/mw/mw_small_feature_cull.gd")
var _sfc_last := -1.0

## Mnożnik promienia dla small feature culling z ustawień, rozmiaru okna i pola widzenia kamery widoku.
func _sfc_factor() -> float:
	var vs := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	var fov := cam.fov if cam != null else float(settings.get("fov", 60))
	return SmallFeatureCull.factor(bool(settings.get("small_feature_culling", true)),
			float(settings.get("small_feature_culling_pixel_size", 2.0)), vs.y, vs.x, fov)

func _update_small_feature_culling() -> void:
	var f := _sfc_factor()
	if is_equal_approx(f, _sfc_last):
		return
	_sfc_last = f
	for key in loaded:
		SmallFeatureCull.apply_all(loaded[key].get_node_or_null("Refs"), f)

## PhysicsTaskScheduler::calculateStepConfig: najwyżej 2 kroki fizyki na klatkę, 1 gdy krok kosztuje ≥ 0,95 czasu
## kroku, ceil(1 / koszt) (≤ 10) gdy < 0,5. Godot domyślnie do 8 kroków: po długiej klatce wczytywania gra
## wpadała w spiralę (8 kroków na klatkę → dłuższa klatka → znów 8) i zostawała na 7,5 FPS (133 ms) na stałe
## (RTX, Vivec, § 20). Koszt kroku – średnia krocząca Performance.TIME_PHYSICS_PROCESS (jak mBudget).
## Etap 11: przy limicie kroków OpenMW nie spowalnia symulacji – wydłuża krok (actualDelta = timeAccum / kroki).
## Godot przy limicie gubi resztę czasu (fizyka wolniejsza od zegara gry), więc krok wydłużany jest przez
## physics_ticks_per_second na podstawie poprzedniej klatki; cały czas symulacji ograniczony do 200 ms na klatkę
## (Engine::run: maxSimulationInterval) – patrz _clamp_after_long_work.
const MAX_SIM_INTERVAL := 0.2
var _phys_steps_fixed := 0
var _phys_budget := -1.0
var _phys_base_ticks := 0
var _phys_last_usec := 0
func _physics_step_config(frame_dt: float = 0.0) -> void:
	if Engine.get_process_frames() == _phys_hold_frame:
		return
	if _phys_base_ticks == 0:
		_phys_base_ticks = Engine.physics_ticks_per_second
	var dt0 := 1.0 / float(_phys_base_ticks)
	var steps := 2
	if _phys_steps_fixed > 0:
		steps = _phys_steps_fixed
	else:
		var cost := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		_phys_budget = cost if _phys_budget < 0.0 else lerpf(_phys_budget, cost, 0.1)
		var b := maxf(0.00001, _phys_budget / dt0)
		if b > 0.95:
			steps = 1
		if b < 0.5:
			steps = int(ceil(1.0 / b))
		steps = mini(10, steps)
	Engine.max_physics_steps_per_frame = steps
	# czas do zasymulowania (realny czas klatki × skala czasu, najwyżej 200 ms) większy niż kroki × krok bazowy –
	# dłuższy krok, żeby fizyka nadążała za zegarem gry jak w OpenMW (nie krótszy niż bazowy). Czas klatki mierzony
	# zegarem: delta Godota jest przy limicie kroków przycięta do kroki × krok (MainTimerSync) – cała gra zwalniała
	var now := Time.get_ticks_usec()
	var real_dt := (now - _phys_last_usec) / 1e6 if _phys_last_usec > 0 else frame_dt
	_phys_last_usec = now
	var sim := minf(real_dt * Engine.time_scale, MAX_SIM_INTERVAL * Engine.time_scale)
	var ticks := _phys_base_ticks
	if sim > float(steps) * dt0 * 1.05:
		ticks = clampi(int(floor(float(steps) / sim)), 1, _phys_base_ticks)
	if Engine.physics_ticks_per_second != ticks:
		Engine.physics_ticks_per_second = ticks

## Engine::run (OpenMW): czas klatki dla symulacji najwyżej 200 ms – po długiej klatce gra posuwa się o 200 ms.
## Godot po długiej klatce przycina deltę do (kroki fizyki × krok); po znanej długiej pracy (wczytanie komórek,
## podróż, wczytanie zapisu) krok następnej klatki jest dobierany tak, by limit wynosił 200 ms jak w OpenMW.
func _clamp_after_long_work(t0_usec: int) -> void:
	var el := (Time.get_ticks_usec() - t0_usec) / 1e6
	if el + 1.0 / 60.0 <= MAX_SIM_INTERVAL:
		return
	if _phys_base_ticks == 0:
		_phys_base_ticks = Engine.physics_ticks_per_second
	# co najmniej 4 kroki po 50 ms: MainTimerSync (physics_jitter_fix) dopuszcza dodatkowy krok – przy 1 kroku delta
	# wychodziła ~2 × 200 ms, przy 4 najwyżej ~250 ms
	var steps := maxi(4, Engine.max_physics_steps_per_frame)
	Engine.max_physics_steps_per_frame = steps
	Engine.physics_ticks_per_second = clampi(int(floor(float(steps) / MAX_SIM_INTERVAL)), 1, _phys_base_ticks)
	_phys_last_usec = Time.get_ticks_usec()    # długa praca nie wydłuża kroku w kolejnych klatkach
	_phys_hold_frame = Engine.get_process_frames()   # do końca tej klatki bez przeliczania kroku

var _phys_hold_frame := -1

func _process(_d: float) -> void:
	_prof_tick(_d)
	_physics_step_config(_d)
	if _no_input_cached == 1 and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # okno pomiarowe nie przechwytuje kursora (--no-focus)
	elif _no_input_cached < 0:
		_no_input_cached = 1 if no_input_window() and DisplayServer.get_name() != "headless" else 0
		if _no_input_cached == 1:
			# okno bez fokusu: kompozytor bywa, że pomija zmianę rozmiaru sprzed zmapowania okna – ponownie po 1 s
			get_tree().create_timer(1.0).timeout.connect(apply_display)
	if _window_checks > 0 and Engine.get_process_frames() % 30 == 0:
		_check_window_size()
	_perf_mark("")
	_update_small_feature_culling()
	if not get_tree().paused:
		if player_body != null:
			_update_weapon_anim()
		preload("res://scripts/mw/mw_anim_queue.gd").update_all()   # CharacterController::updateAnimQueue
		AnimLayers.update_all(_d)            # warstwy animacji aktorów (broń, czary – MWRender::Animation)
		if combat_diag:
			_combat_diag_tick(_d)
	_perf_mark("weapon+anim_layers")
	_frames += 1
	_shot_perf_tick(_d)
	if game_state == "nogame":
		return
	_apply_lua_ownership()
	if lua_host != null:
		lua_host.frame_begin()               # LuaManager::synchronizedUpdate – opóźnione akcje Lua, onFrame gracza
		if player != null and player.controller != null and player.controller.has_method("lua_frame") \
				and not get_tree().paused:
			player.controller.lua_frame()    # Actors::update → updateLuaControls gracza (raz na klatkę)
	if player != null and audio != null:
		var moved: float = Vector2(player.global_position.x - _last_pos.x, player.global_position.z - _last_pos.z).length()
		_last_pos = player.global_position
		if moved < 2.0 and not player.fly:
			audio.footsteps(player, moved, player.is_on_floor(), player.swimming, _player_step_sound)
	_perf_mark("")
	_update_torches(_d)
	_perf_mark("torches")
	_update_water_level()
	_perf_mark("water")
	_update_sound_world(_d)
	_perf_mark("sound")
	_update_map(_d)
	_perf_mark("map")
	if not get_tree().paused:
		_update_player_rpg(_d)
		# Actors::update → killDeadActors: śmierć gracza z każdego źródła (cios, czar, skrypt SetHealth, choroba);
		# is_dead(gracz) wynika z samego zdrowia, więc ścieżki „health ≤ 0 i nie martwy” nie widziały śmierci gracza
		# CreatureStats::setDynamic: zdrowie < 1 → mDead (także przy ujemnym maksimum, np. z Lua – PCP)
		# (postać zbudowana: dane bez ras/klas, np. test launchera, mają same zera – tam bez śmierci)
		if game_state == "running" and not _death_handled and combat != null \
				and float(player_stats().get("health", 1.0)) < 1.0 and _player_built():
			on_actor_died(combat.player_fighter(), {})
		_update_werewolf_view()
		if ai != null and player_body != null:              # setVisibility(1) gracza: Niewidzialność, Kameleon
			var pa: float = ai.actor_alpha(combat.player_fighter(), true)
			ai.apply_alpha(player_body.model, pa)
			ai.apply_alpha(player_body.fp_model, pa)
		_perf_mark("rpg")
		_update_combat(_d)
		_perf_mark("combat")
		_update_magic(_d)
		_perf_mark("magic")
		if doors != null:
			doors.process(_d)                     # World::processDoors
		if ai != null and arg("screenshot").is_empty():
			ai.tick(_d)
			if ai.enabled:
				crime.tick(_d)
		_update_sneaking(_d)
		_update_notices()
		MWActorScript.storm = MWCoords.mw_to_godot(envr.storm_dir).normalized() * float(combat._gmst("fStromWalkMult", 0.25)) \
			if envr != null and envr.is_in_storm() else Vector3.ZERO
		if head_track == null:
			head_track = preload("res://scripts/mw/mw_head_track.gd").new()
			head_track.main = self
		head_track.tick(_d)
		if head_anim == null:
			head_anim = preload("res://scripts/mw/mw_head_anim.gd").new()
			head_anim.main = self
			head_anim.rng.randomize()
		if _seed_ticks > 0:
			_seed_ticks -= 1
			_seed_rngs()
		head_anim.tick(_d)
		_perf_mark("ai+crime")
	if scripts != null and player != null and not get_tree().paused and arg("scripts", "1") != "0" and scripts_enabled:
		scripts.tick(_d, script_host.scripted_refs())
	_perf_mark("scripts.mws")
	if lua_host != null and player != null:
		lua_host.frame_end(_d, get_tree().paused)   # LuaManager::update (pauza okien albo world.pause)
	_perf_mark("scripts")
	_capture_tick()
	_wolf_diag_tick(_d)
	var autotest := int(arg("autotest-frames", "0"))
	if autotest > 0 and _frames == autotest:
		# tryb testu integracyjnego (launcher): raport i wyjście z kodem zależnym od błędów ładowania
		var st := {"cells": loaded.size(), "models": models.stats if models else {}, "data": db.data_root if db else "",
			"base_roots": MWModelCache.base_roots, "settings_profile": settings.get("profile", ""),
			"max_fps": Engine.max_fps, "flora": builder.flora.stats if builder.flora else {}}
		print("MWGODOT_STATS ", JSON.stringify(st))
		get_tree().quit(0 if models and models.stats.failed == 0 and loaded.size() > 0 else 3)
	if player == null:
		return
	if builder != null and builder.actors != null:
		builder.actors.poll_records()
		builder.actors.warm_libraries()
	if interior.is_empty():
		_update_streaming(false)
		_migrate_secs += _d
		if _migrate_secs >= 0.25:
			_migrate_secs = 0.0
			migrate_actors()
	_prefetch_tick()
	if cell_ahead != null:
		var pmw := MWCoords.godot_to_mw(player.global_position)
		cell_ahead.tick(Vector2(pmw.x, pmw.y), radius, interior.is_empty() and not is_revealing())
	if navmesh != null:
		navmesh.tick()
	if interior.is_empty():
		var g := MWCoords.cell_of(player.global_position)
		var c := db.get_cell(db.exterior_key(g))
		var reg := _str_or(c.get("region"))
		if reg != current_region:
			current_region = reg
			envr.set_region(reg)
			var wo: Dictionary = state.player.get("weather_override", {})
			if wo.has(reg.to_lower()):                  # ChangeWeather ze skryptu ma pierwszeństwo przed losowaniem
				envr.weather = String(wo[reg.to_lower()])
				envr.apply()
	SwitchNodes.update(get_tree(), SwitchNodes.night_day_mode(envr.wm, envr.game_hour, interior.is_empty()))
	_perf_mark("streaming")
	var hint := ""
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		for ch in player.get_children():
			if ch is Camera3D:
				cam = ch
	if cam:
		var r := activation_pick(cam)
		# podpowiedź tylko dla tego, co klawisz E faktycznie obsługuje (drzwi, przedmioty, pojemniki)
		var h: String = interaction.hint(r) if r and interaction != null else ""
		if h.is_empty() and r and dialogue != null and dialogue.is_actor_node(r) and dialogue.available():
			h = dialogue.actor_name(dialogue.make_actor(r))     # ToolTips::getToolTipViaPtr: aktor – sama nazwa
		if not h.is_empty():
			hint = "\n[lb]E] %s" % Loc.escape_bbcode(h)
		_focus_hint = h if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless" else ""
		# World::updateFocusObject – obiekt pod celownikiem dla ToolTips (podpowiedź nad obiektem poza trybem GUI)
		focus_node = r if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless" else null
	var stats_line := ""
	var pst := player_stats()
	if not pst.is_empty() and character != null:
		var dd: Dictionary = character.derived(pst)
		stats_line = "\n%s  |  health %d/%d  |  magicka %d/%d  |  fatigue %d/%d" % [Loc.escape_bbcode(String(pst.get("name", ""))),
				roundi(float(pst.get("health", 0))), roundi(dd.health.modified), roundi(float(pst.get("magicka", 0))),
				roundi(dd.magicka.modified), roundi(float(pst.get("fatigue", 0))), roundi(dd.fatigue.modified)]
		var sm := selected_magic_name()
		if not sm.is_empty():
			stats_line += "  |  %s: %s" % ["magic ready" if magic_ready else "[lb]R] magic", Loc.escape_bbcode(sm)]
		elif weapon_drawn:
			stats_line += "  |  weapon drawn"
	var rname := display_location()
	hud.text = "%s  |  day %d, %02d:%02d  |  %s%s%s" % [rname, envr.day + 1, int(envr.game_hour), int(fmod(envr.game_hour, 1.0) * 60), envr.weather, coords_text() + stats_line, hint]
	_perf_mark("hud")
	_perf_report(_d)

## Pomiar czasu podsystemów w klatce (--perf=1): co 5 s średni i największy czas każdej części (ms) oraz
## najdłuższa klatka – do szukania przycięć (MWGODOT_PERF w logu).
var _perf_on := -1
var _perf_t := 0
var _perf_acc := {}
var _perf_time := 0.0
var _perf_n := 0
var _perf_worst := 0.0
var _perf_last_us := 0
var _perf_frames := PackedFloat32Array()   # czasy klatek okresu raportu (p50/p95/p99)

func _perf_mark(label: String) -> void:
	if _perf_on < 0:
		_perf_on = 1 if arg("perf", "0") != "0" else 0
		if _perf_on == 1:
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if _perf_on == 0:
		return
	var now := Time.get_ticks_usec()
	if not label.is_empty():
		var a: Array = _perf_acc.get(label, [0.0, 0.0])
		var dt := (now - _perf_t) / 1000.0
		_perf_acc[label] = [a[0] + dt, maxf(a[1], dt)]
	_perf_t = now

## Czas fragmentu poza głównym _process (inne węzły, podetapy AI) – ms do raportu --perf.
func perf_add(label: String, ms: float) -> void:
	if _perf_on != 1:
		return
	var a: Array = _perf_acc.get(label, [0.0, 0.0])
	_perf_acc[label] = [a[0] + ms, maxf(a[1], ms)]

func perf_enabled() -> bool:
	if _perf_on < 0:
		_perf_mark("")
	return _perf_on == 1

func _perf_report(delta: float) -> void:
	if _perf_on != 1:
		return
	# czas rzeczywisty: delta jest dociągana do kroków fizyki (physics_jitter_fix), więc mediana skakała co 3,33 ms
	var now_us := Time.get_ticks_usec()
	var real := (now_us - _perf_last_us) / 1000000.0 if _perf_last_us > 0 else delta
	_perf_last_us = now_us
	_perf_n += 1
	_perf_time += real
	_perf_worst = maxf(_perf_worst, real * 1000.0)
	_perf_frames.append(real * 1000.0)
	if _perf_time < 5.0:
		return
	var parts := {}
	for k in _perf_acc:
		parts[k] = [snappedf(_perf_acc[k][0] / _perf_n, 0.01), snappedf(_perf_acc[k][1], 0.01)]
	var fr := _perf_frames.duplicate()
	fr.sort()
	var pct := func(q: float) -> float: return snappedf(fr[clampi(int(ceil(q * fr.size())) - 1, 0, fr.size() - 1)], 0.01)
	var line := JSON.stringify({"fps": snappedf(_perf_n / _perf_time, 0.1), "worst_frame_ms": snappedf(_perf_worst, 0.1),
			"frame_ms": {"mean": snappedf(_perf_time * 1000.0 / _perf_n, 0.01), "p50": pct.call(0.5), "p95": pct.call(0.95),
				"p99": pct.call(0.99), "n": fr.size()},
			"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
			"parts_avg_max_ms": parts, "pos": position_string(), "cells": loaded.size(),
			# praca gry wobec dławienia prezentacji (okno w tle, kompozytor, V-Sync)
			"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
			"gpu_ms": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.01),
			"render_cpu_ms": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()), 0.01),
			"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"render_info": _perf_render_info(),
			"focused": DisplayServer.window_is_focused(), "vsync": DisplayServer.window_get_vsync_mode(),
			"max_fps": Engine.max_fps, "window": str(DisplayServer.window_get_size()),
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "engine": _perf_engine_counts()})
	print("MWGODOT_PERF ", line)
	if not arg("perf-out").is_empty():                  # --perf-out=plik: te same wiersze JSON do pliku (dopisywane)
		var pf := FileAccess.open(arg("perf-out"), FileAccess.READ_WRITE if FileAccess.file_exists(arg("perf-out")) else FileAccess.WRITE)
		if pf != null:
			pf.seek_end()
			pf.store_line(line)
	_perf_frames.clear()
	_perf_tree_report()
	if scripts != null and not (scripts.perf_scr as Dictionary).is_empty():
		var ps: Dictionary = scripts.perf_scr
		var ks := ps.keys()
		ks.sort_custom(func(a, b): return int(ps[a]) > int(ps[b]))
		var top := {}
		for i in mini(15, ks.size()):
			top[ks[i]] = snappedf(int(ps[ks[i]]) / 1000.0 / _perf_n, 0.001)
		print("MWGODOT_PERF_SCR ", JSON.stringify({"count": ks.size(), "top_ms": top}))
		ps.clear()
		var pfn: Dictionary = scripts.perf_fn
		var fk := pfn.keys()
		fk.sort_custom(func(a, b): return int(pfn[a][0]) > int(pfn[b][0]))
		var tf := {}
		for k in fk.slice(0, 25):
			tf[k] = [snappedf(int(pfn[k][0]) / 1000.0 / _perf_n, 0.001), snappedf(float(pfn[k][1]) / _perf_n, 0.1)]
		if not tf.is_empty():
			print("MWGODOT_PERF_FN ", JSON.stringify(tf))      # funkcja: [ms na klatkę, wywołań na klatkę]
		pfn.clear()
	_perf_ab_step()
	_perf_acc.clear()
	_perf_n = 0
	_perf_time = 0.0
	_perf_worst = 0.0

## --perf-tree=1: czas przebiegu _process w poddrzewach (sondy MWPerfProbe) – szuka kosztu poza main._process.
var _perf_tree := {}

func _perf_tree_report() -> void:
	if arg("perf-tree", "0") == "0":
		return
	if _perf_tree.has("acc") and _perf_n > 0:
		var acc: Dictionary = _perf_tree.acc
		var keys := acc.keys()
		keys.sort_custom(func(a, b): return int(acc[a]) > int(acc[b]))
		var top := {}
		var sum := 0
		for k in keys:
			sum += int(acc[k])
		var kinds := {}                       # suma po rodzaju węzła (np. wszyscy aktorzy razem)
		for k in keys:
			var leaf: String = String(k).get_slice("/", String(k).get_slice_count("/") - 1)
			var kind := leaf.get_slice(":", 1).get_slice("(", 0) if leaf.contains(":") else leaf
			kinds[kind] = int(kinds.get(kind, 0)) + int(acc[k])
		for i in mini(25, keys.size()):
			top[keys[i]] = snappedf(int(acc[keys[i]]) / 1000.0 / _perf_n, 0.01)
		var kk := kinds.keys()
		kk.sort_custom(func(a, b): return int(kinds[a]) > int(kinds[b]))
		var kinds_ms := {}
		for i in mini(15, kk.size()):
			kinds_ms[kk[i]] = snappedf(int(kinds[kk[i]]) / 1000.0 / _perf_n, 0.01)
		var phase := {}
		var ph: Dictionary = _perf_tree.get("phase", {})
		for k in ph:
			phase[k] = snappedf(int(ph[k]) / 1000.0 / _perf_n, 0.01)
		print("MWGODOT_PERF_TREE ", JSON.stringify({"phase_ms": phase, "span_ms": snappedf(int(_perf_tree.get("span", 0)) / 1000.0 / _perf_n, 0.01),
				"slots_ms": snappedf(sum / 1000.0 / _perf_n, 0.01), "kinds_ms": kinds_ms, "top_ms": top}))
	call_deferred("_perf_tree_install")      # nie w trakcie przebiegu _process (sondy są w nim węzłami)

func _perf_tree_install() -> void:
	if not _perf_tree.has("hooked"):
		_perf_tree.hooked = true
		# przy rysowaniu w osobnym wątku frame_pre_draw przychodzi z tamtego wątku – fazy klatki nie mają wtedy sensu
		if RenderingServer.is_on_render_thread():
			RenderingServer.frame_pre_draw.connect(_perf_frame_hook.bind(true))
			RenderingServer.frame_post_draw.connect(_perf_frame_hook.bind(false))
	_perf_tree.phase = {}
	preload("res://scripts/mw/mw_perf_probe.gd").install(get_tree().root, _perf_tree)

## Fazy klatki poza przebiegiem węzłów (--perf-tree): po przebiegu → przed rysowaniem, rysowanie (CPU), po
## rysowaniu → początek następnego przebiegu (fizyka, wejście, oczekiwanie na GPU/V-Sync).
func _perf_frame_hook(pre: bool) -> void:
	var now := Time.get_ticks_usec()
	var ph: Dictionary = _perf_tree.get("phase", {})
	if pre:
		if _perf_tree.has("frame_end"):
			ph.after_pass = int(ph.get("after_pass", 0)) + now - int(_perf_tree.frame_end)
		_perf_tree.pre = now
	elif _perf_tree.has("pre"):
		ph.draw = int(ph.get("draw", 0)) + now - int(_perf_tree.pre)
		_perf_tree.post = now
	_perf_tree.phase = ph

## Wywołania rysowania i obiekty osobno dla przebiegu widocznego i cieni (viewport_get_render_info).
func _perf_render_info() -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	var out := {}
	for t in [[RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, "visible"], [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, "shadow"]]:
		out[t[1]] = [RenderingServer.viewport_get_render_info(vp, t[0], RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, t[0], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, t[0], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	var wr := get_node_or_null("WaterReflection")
	if wr != null and wr.get("vp") is SubViewport:
		var rv: RID = (wr.vp as SubViewport).get_viewport_rid()
		out["reflection"] = [RenderingServer.viewport_get_render_info(rv, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			RenderingServer.viewport_get_render_info(rv, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			bool(wr.get("active"))]
	return out

## Liczniki węzłów silnika poza skryptami (miksery animacji, szkielety, cząsteczki, światła) – do --perf.
var _perf_ab_state := 0

func _perf_engine_counts() -> Dictionary:
	var c := {"mixers": 0, "mixers_active": 0, "skeletons": 0, "particles": 0, "lights": 0, "ab": ["on", "off"][_perf_ab_state]}
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationMixer:
			c.mixers += 1
			if (n as AnimationMixer).active:
				c.mixers_active += 1
		elif n is Skeleton3D:
			c.skeletons += 1
		elif n is GPUParticles3D or n is CPUParticles3D:
			c.particles += 1
		elif n is Light3D and (n as Light3D).visible:
			c.lights += 1
		stack.append_array(n.get_children())
	return c

## --perf-ab=anim: co raport na przemian wyłącza i włącza wszystkie miksery animacji (diagnostyka kosztu
## animacji w silniku – zmienia zachowanie, tylko do pomiarów).
func _perf_ab_step() -> void:
	if arg("perf-ab") != "anim":
		return
	_perf_ab_state = 1 - _perf_ab_state
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationMixer:
			if _perf_ab_state == 1:
				n.set_meta("mw_perf_ab_active", (n as AnimationMixer).active)
				(n as AnimationMixer).active = false
			elif n.has_meta("mw_perf_ab_active"):
				(n as AnimationMixer).active = bool(n.get_meta("mw_perf_ab_active"))
				n.remove_meta("mw_perf_ab_active")
		stack.append_array(n.get_children())

## Widok z ostatniej sesji – zapisywany lokalnie (katalog zapisów profilu), launcher pokazuje go na ekranie głównym.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		var l10n := preload("res://scripts/mw/mw_l10n.gd")
		if l10n.gmst_lookup.is_valid() and dialogue != null and l10n.gmst_lookup.get_object() == dialogue:
			l10n.gmst_lookup = Callable()
	# [Video] minimize on focus loss: tylko pełny ekran na wyłączność (jak SDL)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and bool(settings.get("minimize_on_focus_loss", false)) \
			and DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		write_scripts_report()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and DisplayServer.get_name() != "headless":
		var saves := arg("saves")
		if not saves.is_empty() and player != null:
			var img := get_viewport().get_texture().get_image()
			if img:
				DirAccess.make_dir_recursive_absolute(saves)
				img.resize(640, int(640.0 * img.get_height() / max(1, img.get_width())), Image.INTERPOLATE_BILINEAR)
				img.save_png(saves.path_join("last_view.png"))

## Nazwa miejsca w pasku: wnętrze (CELL|nazwa|NAME) albo region (REGN|id|FNAM) – przetłumaczona, jeśli jest.
func display_location() -> String:
	if not interior.is_empty():
		return Loc.escape_bbcode(loc.plain(Loc.key("CELL", interior, "NAME"), interior))
	var reg := current_region.to_lower()
	var name := String(envr.regions.get(reg, {}).get("name", current_region))
	return Loc.escape_bbcode(loc.plain(Loc.key("REGN", reg, "FNAM"), name))

## Współrzędne do testów (F3 – pokaż/ukryj, F4 – kopiuj do schowka i zapisz w logu).
## Pozycja w jednostkach Morrowinda (jak w Construction Set i konsoli gry); „--pos=x,y,z” uruchamia grę w tym miejscu.
var show_coords := false                 # pasek z informacjami (F3) – domyślnie ukryty, jak w Morrowindzie
var _focus_hint := ""
var focus_node: Node3D = null            # World::getFocusObject (ToolTips poza trybem GUI)
var mw_hud = null                        # etap 10: HUD jak w Morrowindzie (paski, broń, czar, minimapa)

## Podpowiedź nad celem (HUD): co obsłuży klawisz aktywacji.
func focus_text() -> String:
	return _focus_hint

func position_string() -> String:
	if player == null:
		return ""
	var mw := MWCoords.godot_to_mw(player.global_position)
	return "%d,%d,%d" % [roundi(mw.x), roundi(mw.y), roundi(mw.z)]

func coords_text() -> String:
	if not show_coords or player == null:
		return ""
	var cell := ""
	if interior.is_empty():
		var g := MWCoords.cell_of(player.global_position)
		cell = "cell %d,%d" % [g.x, g.y]
	else:
		cell = "interior \"%s\"" % interior
	var yaw := fposmod(-rad_to_deg(player.rotation.y), 360.0)
	return "\n%s  |  position %s  |  heading %d°  [lb]F3 hide, F4 copy]" % [Loc.escape_bbcode(cell), position_string(), roundi(yaw)]

## playercontrols.lua: movementAllowed – świat nie w pauzie, sterowanie włączone, bez trybu GUI.
func _movement_allowed() -> bool:
	return player != null and player.controller != null and control_allowed("controls") and _no_window_open()

## AlwaysRun, AutoMove (playercontrols.lua) i Cycle* (ActionManager::executeAction, z padem także
## Użyj/Skok przy wciśniętym „broń”/„magia” – BindingsManager::actionValueChanged). → zdarzenie obsłużone
func _player_controls_action(e: InputEvent) -> bool:
	var lua_pc := lua_owns("player_controls")
	if lua_pc and (e.is_action_pressed("always_run") or e.is_action_pressed("auto_move")):
		return false                       # playercontrols.lua: wyzwalacze AlwaysRun / AutoMove
	if e.is_action_pressed("always_run"):
		if _movement_allowed():
			player.controller.always_run = not player.controller.always_run
			settings["always_run"] = player.controller.always_run
			save_ingame_settings({"always_run": player.controller.always_run})
		return true
	if e.is_action_pressed("auto_move"):
		if _movement_allowed():
			player.controller.auto_move = not player.controller.auto_move
		return true
	var pad := e is InputEventJoypadButton or e is InputEventJoypadMotion
	var weapon_held := pad and Input.is_action_pressed("ready_weapon")
	var magic_held := pad and Input.is_action_pressed("ready_magic")
	if e.is_action_pressed("cycle_weapon_left") or (weapon_held and e.is_action_pressed("jump")):
		cycle_weapon(false)
		return true
	if e.is_action_pressed("cycle_weapon_right") or (weapon_held and e.is_action_pressed("attack")):
		cycle_weapon(true)
		return true
	if e.is_action_pressed("cycle_spell_left") or (magic_held and e.is_action_pressed("jump")):
		cycle_spell(false)
		return true
	if e.is_action_pressed("cycle_spell_right") or (magic_held and e.is_action_pressed("attack")):
		cycle_spell(true)
		return true
	return false

## checkAllowedToUseItems: wilkołak – sWerewolfRefusal.
func _allowed_to_use_items() -> bool:
	if bool(player_stats().get("werewolf", false)):
		_toast(dialogue.gmst_text("sWerewolfRefusal", "You cannot do this as a werewolf."))
		return false
	return true

## InventoryWindow::cycle / SpellWindow::cycle: bez ataku/rzucania, paraliżu, powalenia, śmierci.
func _can_cycle() -> bool:
	if player == null or _attack_hold >= 0.0:
		return false
	var me: Dictionary = combat.player_fighter()
	if combat.knocked_down(me) or combat.is_dead(me):
		return false
	if combat.magic_effect(me, 45) > 0.0:     # Paralyze
		return false
	return true

## A_CycleWeaponLeft/Right → WindowManager::cycleWeapon (bez trybu GUI) → InventoryWindow::cycle: kolejna broń
## jednoręczna/dwuręczna (gniazdo prawej ręki) w kolejności SortFilterItemModel bez grupowania typów, z pominięciem
## innych stosów tego samego przedmiotu; założenie jak użycie w ekwipunku (InventoryWindow::useItem).
func cycle_weapon(next: bool) -> void:
	if not _allowed_to_use_items() or not menu_allowed("inventory") or not _no_window_open() or not _can_cycle():
		return
	var items: Array = menu_mode.sorted_items("player")
	for it in items:
		it["stype"] = 2                        # setSortByType(false)
	items.sort_custom(menu_mode.item_less)
	if items.is_empty():
		return
	var eq := _equipment()
	var cur_id := String((eq.get(str(EQ.SLOT_CARRIED_RIGHT), {}) as Dictionary).get("id", ""))
	var selected := -1
	for i in items.size():
		if String(items[i].id) == cur_id and String(items[i].kind) == "weapon":
			selected = i
	var last: String = interaction.inventory.base_id(String(items[selected].id)) if selected >= 0 else ""
	var cycled := selected
	var found := false
	for _i in items.size():
		cycled = (cycled + (1 if next else -1) + items.size()) % items.size()
		var id := String(items[cycled].id)
		var base: String = interaction.inventory.base_id(id)
		if base == last:
			continue
		last = base
		var slots := item_slots(id)
		if String(items[cycled].kind) == "weapon" and not slots.is_empty() and int(slots[0]) == EQ.SLOT_CARRIED_RIGHT:
			found = true
			break
	if not found or cycled == selected:
		return
	menu_mode.use_item(String(items[cycled].id))

## A_CycleSpellLeft/Right → WindowManager::cycleSpell → SpellWindow::cycle: kolejna pozycja SpellModel (moce, czary,
## przedmioty magiczne); bez wyboru – pierwsza.
func cycle_spell(next: bool) -> void:
	if not _allowed_to_use_items() or not menu_allowed("magic") or not _no_window_open() or not _can_cycle():
		return
	var rows := []
	for g in menu_mode.spell_model():
		rows.append_array(g.rows)
	if rows.is_empty():
		return
	var sel := selected_magic()
	var cur := -1
	for i in rows.size():
		if not sel.is_empty() and String(rows[i].kind) == String(sel.get("kind", "")) and String(rows[i].id) == String(sel.get("id", "")):
			cur = i
	var nxt := 0 if cur < 0 else (cur + (1 if next else -1) + rows.size()) % rows.size()
	if nxt != cur:
		menu_mode.select_spell(String(rows[nxt].kind), String(rows[nxt].id))

## Katalog zrzutów ekranu (ConfigurationManager::getScreenshotPath – „screenshots” w katalogu danych użytkownika).
func screenshots_dir() -> String:
	if not arg("screenshots").is_empty():
		return arg("screenshots")
	if launched_by_launcher:
		return saves_dir().get_base_dir().get_base_dir().path_join("screenshots")
	return ProjectSettings.globalize_path("user://screenshots")

## ActionManager::screenshot → WriteScreenshotToFileOperation: pierwszy wolny „screenshotNNN.<format>”
## ([General] screenshot format, domyślnie png), komunikat ScreenshotMade/ScreenshotFailed tylko przy
## [General] notify on saved screenshot (domyślnie wyłączone). Zrzut następnej narysowanej klatki. → ścieżka
func take_screenshot() -> String:
	var fmt := String(settings.get("screenshot_format", "png")).to_lower()
	if not fmt in ["png", "jpg", "jpeg", "webp"]:
		fmt = "png"
	var dir := screenshots_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var n := 0
	var path := ""
	while true:
		path = dir.path_join("screenshot%03d.%s" % [n, fmt])
		if not FileAccess.file_exists(path):
			break
		n += 1
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := ERR_CANT_CREATE
	if img != null and not img.is_empty():
		match fmt:
			"jpg", "jpeg": err = img.save_jpg(path)
			"webp": err = img.save_webp(path)
			_: err = img.save_png(path)
	if bool(settings.get("notify_on_saved_screenshot", false)):
		if err == OK:
			_toast(L10n.ctx_text("OMWEngine", "ScreenshotMade", "{file} has been saved").replace("{file}", path))
		else:
			_toast(L10n.ctx_text("OMWEngine", "ScreenshotFailed", "Failed to save screenshot"))
	return path if err == OK else ""

func _unhandled_input(e: InputEvent) -> void:
	if game_state == "nogame":
		return
	if e.is_action_pressed("quick_save"):
		quick_save()                     # InputManager: StateManager::quickSave („Quicksave”)
	elif e.is_action_pressed("quick_load"):
		quick_load()                     # StateManager::quickLoad – najnowszy zapis bieżącej postaci
	elif e.is_action_pressed("toggle_coords"):
		show_coords = not show_coords
		if hud != null:
			hud.visible = show_coords
	elif e.is_action_pressed("toggle_hud") and mw_hud != null:
		mw_hud.set_hud_visible(not mw_hud.hud_visible)     # F11 (OpenMW A_ToggleHUD)
	elif e.is_action_pressed("screenshot"):
		take_screenshot()                    # A_Screenshot (F12) – ActionManager::screenshot
	elif e.is_action_pressed("copy_position") and player:
		var line := "--pos=%s" % position_string()
		if not interior.is_empty():
			line = "--cell=\"%s\" %s" % [interior, line]
		DisplayServer.clipboard_set(line)
		print("MWGODOT_POS ", line)
	if _player_controls_action(e):
		get_viewport().set_input_as_handled()
		return
	# Lua (playercontrols.lua) prowadzi ToggleWeapon/ToggleSpell (Actor.setStance), Use (self.controls.use)
	# i Inventory (I.UI) – ActionManager::executeAction ich nie obsługuje
	if lua_owns("player_controls") and (e.is_action("ready_weapon") or e.is_action("ready_magic") \
			or e.is_action("attack") or e.is_action("inventory") or e.is_action("menu_mode")):
		return
	if e.is_action_pressed("ready_weapon") and player and control_allowed("fighting"):
		weapon_drawn = not weapon_drawn
		if weapon_drawn:
			magic_ready = false
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ready_magic") and player and control_allowed("magic"):
		magic_ready = not magic_ready
		if magic_ready:
			weapon_drawn = false
		get_viewport().set_input_as_handled()
		return
	if (e.is_action_pressed("magic_menu") or e.is_action_pressed("map_menu") or e.is_action_pressed("inventory") \
			or e.is_action_pressed("menu_mode")) and player and menu_mode != null and not menu_mode.visible and _no_window_open() \
			and (menu_allowed("magic") or menu_allowed("map") or menu_allowed("inventory") or menu_allowed("stats")):
		menu_mode.open()                       # etap 10: tryb menu – statystyki, ekwipunek, magia, mapa naraz
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("attack") and player and magic_ready and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not _player_cast_animated():
			player_cast()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("attack") and player and weapon_drawn and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_attack_hold = 0.0
		get_viewport().set_input_as_handled()
		return
	if e.is_action_released("attack") and _attack_hold >= 0.0:
		if weapon_anim_active():
			_attack_hold = -1.0                  # updateWeaponState: puszczenie → prepareHit, trafienie na kluczu „hit”
		else:
			player_attack()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("rest") and player and rest_window != null and not rest_window.visible and menu_allowed("rest"):
		rest_window.open()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("activate") and player and control_allowed("controls"):
		for ch in player.get_children():
			if ch is Camera3D:
				var r := activation_pick(ch)
				if r:
					activate(r)

## Obiekt w zasięgu aktywacji (World::getFacedObject): iMaxActivateDist + Telekineza (wielkość w stopach ×
## 21,33 j.); poza zwykłym zasięgiem tylko obiekty pozwalające na telekinezę (nie aktorzy, nie otwarte drzwi
## teleportujące bez pułapki – Class::allowTelekinesis).
func activation_pick(cam: Camera3D) -> Node3D:
	var upm := MWCoords.UNITS_PER_METER
	var base := float(combat._gmst("iMaxActivateDist", 192)) / upm
	var tk: float = magic.magnitude_of(combat.player_fighter(), magic.FX_TELEKINESIS) if magic != null else 0.0
	# World::getFocusObject: promień z kamery widoku (w trzeciej osobie dłuższy o odległość kamery, bez gracza)
	var pc = player_camera()
	var cam_dist := 0.0
	if pc != null and not pc.is_first_person():
		cam = pc.render_camera()
		cam_dist = float(pc.camera_distance) / upm
	var ex: Array[RID] = [player.get_rid()]
	var hit := MWTravel.pick_hit(cam, base + tk * (64.0 / 3.0) / upm + cam_dist, ex)
	hit.dist = float(hit.dist) - cam_dist
	var r = hit.node
	if r == null or tk <= 0.0 or float(hit.dist) <= base:
		return r
	if r.has_meta("mw_actor") or dialogue != null and dialogue.is_actor_node(r):
		return null
	if not MWTravel.door_destination(r).is_empty() and interaction != null and not interaction.is_locked(r) \
			and interaction.trap(r).is_empty():
		return null
	return r

## ActionTeleport::getFollowers: aktorzy podążający za graczem (AiFollow, którego nie poprzedza pakiet inny niż walka
## i wędrówka) oraz podążający za nimi, nie dalej niż 800 j.; do wnętrza nie idą aktorzy ze zmienną skryptu
## StayOutside = 1 stojący na zewnątrz; hostile = false (podróż) – bez walczących z graczem.
func followers(to_exterior: bool, hostile := true) -> Array:
	var out := []
	if ai == null or player == null:
		return out
	var all := []
	_collect_following("player", all)
	var pp := MWCoords.godot_to_mw(player.global_position)
	for n in all:
		if not hostile and ai.in_combat_with(n, "player"):
			continue
		if not to_exterior and interior.is_empty() and scripts != null \
				and int(scripts.local_value(String(n.get_meta("mw_sid", "")), "stayoutside")) == 1:
			continue
		if MWCoords.godot_to_mw(n.global_position).distance_to(pp) <= 800.0:
			out.append(String(n.get_meta("mw_sid", "")))
	return out

## Actors::getActorsFollowing (rekurencyjnie).
func _collect_following(sid: String, out: Array) -> void:
	var tid := sid if sid == "player" else ""
	var tn := player if sid == "player" else ref_node(sid)
	if tn != null and tid.is_empty():
		tid = String(tn.get_meta("mw_base", "")).to_lower()
	for n in ai.actor_nodes():
		if n in out or n == tn or combat.is_dead(combat.fighter_of(n)):
			continue
		for pk in ai.ai_state(n).packages:
			var ty := String(pk.get("type", ""))
			if ty == "follow" and String(pk.get("target", "")).to_lower() in [tid, sid]:
				out.append(n)
				_collect_following(String(n.get_meta("mw_sid", "")), out)
				break
			if not ty in ["combat", "wander"]:
				break

## ActionTeleport::teleport towarzyszy do miejsca gracza: walczący z graczem tylko przestaje walczyć.
func teleport_followers(sids: Array, key: String, pos: Vector3, rot_z := NAN) -> void:
	for sid in sids:
		var n := ref_node(String(sid))
		if n != null and ai != null and ai.in_combat_with(n, "player"):
			ai.stop_combat(n)
			continue
		var rot := Vector3(0, 0, -(n as Node3D).rotation.y if n is Node3D else (0.0 if is_nan(rot_z) else rot_z))
		var sc: float = script_host.ref_scale({"sid": sid, "node": n}) if script_host != null else 1.0
		if n != null:
			n.get_parent().remove_child(n)         # węzeł ze starej komórki; nowy powstaje przy budowie celu
			n.queue_free()
		if state.dynamic.has(sid):
			state.move_ref(sid, key, {}, pos, rot, sc, "", false)
		else:
			state.move_ref(sid, key, {} if state.refs.get(sid, {}).has("ref") else base_ref(sid), pos, rot, sc, base_ref_cell(sid), false)
	if script_host != null:
		script_host.dirty = true

## Aktywacja referencji (etap 3): drzwi (zamki, pułapki, podróż), przedmioty (podnoszenie), pojemniki (okno).
## Aktywacja przez gracza (Player::activate) i obj:activateBy. Z wbudowanym activationhandlers.lua (mechanika
## „activation” należy do Lua) – jak OpenMW 0.51: tylko LuaManager::objectActivated (onActivate globalny
## i onActivated lokalny); domyślną akcję wykonuje world._runStandardActivationAction z Lua (activate_standard),
## o ile handlery jej nie zablokują. Bez Lua – od razu domyślna akcja. MWScript Activate (force_default) nie
## przechodzi przez Lua (InterpreterContext::executeActivation).
func activate(r: Node, force_default := false) -> bool:
	if not force_default:                         # MWScript Activate nie powiadamia Lua (executeActivation)
		events.activated.emit(String(r.get_meta("mw_sid", "")), String(r.get_meta("mw_base", "")), "player")
	if not force_default and lua_owns("activation"):
		mechanic_ran("activation", "lua")
		return true
	return activate_standard(r, force_default)

## Użycie przedmiotu z ekwipunku przeciągnięciem na postać (InventoryWindow::onAvatarClicked →
## LuaManager::useItem): z usehandlers.lua (I.ItemUsage) przez Lua – domyślne użycie z world._runStandardUseAction;
## bez Lua – od razu (WindowManager::useItem). Szybkie klawisze i cykl przedmiotów – bez Lua (jak OpenMW).
func use_item_dragged(id: String) -> void:
	if lua_owns("item_usage"):
		mechanic_ran("item_usage", "lua")
		lua_host.runtime.use_item(lua_host.inv_sid("player", id), "player", false)
		return
	mechanic_ran("item_usage", "default")
	menu_mode.use_item(id)

## Domyślna aktywacja (RefData::activate + Class::activate(...)->execute): skrypt z OnActivate przejmuje ją,
## inaczej akcja klasy obiektu.
func activate_standard(r: Node, force_default := false) -> bool:
	mechanic_ran("activation", "default")
	# skrypt z OnActivate przejmuje aktywację (domyślna akcja tylko po „Activate” w skrypcie) – jak w Morrowindzie
	var scr := String(db.get_object(String(r.get_meta("mw_base", ""))).get("script", ""))
	if not force_default and scripts != null and not scr.is_empty() and scripts.uses(scr, "onactivate"):
		scripts.activated[String(r.get_meta("mw_sid", ""))] = true
		return true
	if dialogue != null and dialogue.is_actor_node(r):
		# Npc/Creature::activate: gracz-wilkołak nie rozmawia ani nie przeszukuje (sWerewolfRefusal, WolfNPC*/WolfCreature*)
		var fa: Dictionary = combat.fighter_of(r) if combat != null else {}
		var is_npc := String(r.get_meta("mw_actor", "")) == "npc" or String(fa.get("kind", "")) == "npc"
		if bool(player_stats().get("werewolf", false)):
			_werewolf_refusal("WolfNPC" if is_npc else "WolfCreature", r)
			return true
		if combat != null and combat.is_dead(fa) and not bool(settings.get("loot_during_death", true)) and bool(combat._actor_state(fa).get("death_pending", false)):
			return true                                          # [Game] can loot during death animation = false
		if combat != null and combat.is_dead(combat.fighter_of(r)):
			var f: Dictionary = combat.fighter_of(r)           # martwy aktor – przeszukanie (jak pojemnik)
			if magic != null:
				magic.disease_contact(combat.player_fighter(), f)   # ActionOpen: diseaseContact
			menu_mode.open_container(f.sid, f.rec, dialogue.actor_name(dialogue.make_actor(r)), true)
			return true
		var knocked: bool = not fa.is_empty() and combat.knocked_down(fa)
		if not is_npc:
			if knocked:
				return true                                          # Creature::activate: powalone – FailedAction
			open_dialogue(r)                                          # ActionTalk
			return true
		# Npc::activate: walka z graczem (isInCombat(actor) albo pościg) – bez rozmowy i kradzieży (sActorInCombat);
		# powalony – przeszukanie (PickpocketItemModel bez ukrywania), gracz skrada się – kradzież kieszonkowa
		var in_combat: bool = ai != null and (ai.in_combat_with(r, "player") or (crime != null and crime._in_pursuit(r)))
		if (knocked and (not in_combat or bool(settings.get("steal_from_knocked_out", false)))) or (player_sneaking() and not in_combat):
			menu_mode.open_container(String(fa.sid), fa.rec, dialogue.actor_name(dialogue.make_actor(r)), false, r, knocked)
			return true
		var npc_werewolf: bool = not fa.is_empty() and state.actors.has(String(fa.sid)) and bool(state.actors[String(fa.sid)].get("werewolf", false))
		if not in_combat and not npc_werewolf:
			open_dialogue(r)                  # ActionTalk; bez powitania okno się nie otwiera
			return true
		var refusal: String = dialogue.gmst_text("sActorInCombat", "") if in_combat else ""
		if not refusal.is_empty():
			_toast(refusal)
		return true
	var at: Vector3 = (r as Node3D).global_position
	var snap: Dictionary = interaction.snapshot(r)
	if bool(player_stats().get("werewolf", false)):
		# Container/Book/Activator::activate, Class::defaultItemActivate: wilkołak – sWerewolfRefusal z dźwiękiem
		# WolfContainer*/WolfItem*/WolfActivator*; przedmiot – tylko przy dozwolonym ekwipunku (isAllowed, nie
		# forceHide); drzwi bez zmian
		var btype := String(interaction.base_of(r).get("type", ""))
		match String(snap.kind):
			"container":
				if bool((state.player.get("menus", {}) as Dictionary).get("inventory", true)):
					_werewolf_refusal("WolfContainer", r)
				return true
			"item":
				if btype == "BOOK" or bool((state.player.get("menus", {}) as Dictionary).get("inventory", true)):
					_werewolf_refusal("WolfItem", r)
				return true
			"":
				if btype == "ACTI":
					_werewolf_refusal("WolfActivator", r)
					return true
	# wytrych/sonda w ręce: próba na zamku/pułapce zamiast aktywacji (Security)
	var tool: Dictionary = _equipment().get(str(EQ.SLOT_CARRIED_RIGHT), {})
	var tool_it: Dictionary = interaction.inventory.item(String(tool.get("id", ""))) if not tool.is_empty() else {}
	if not tool_it.is_empty() and crime != null and snap.kind in ["door", "container"]:
		var use := ""
		if tool_it.kind == "probe" and not String(snap.trap).is_empty():
			use = "probe"
		elif tool_it.kind == "lockpick" and int(snap.lock) > 0:
			use = "lockpick"
		if not use.is_empty():
			var sr: Dictionary = crime.use_tool(r, String(tool.id), use)
			if not String(sr.get("message", "")).is_empty():
				_toast(String(sr.message))
			if audio != null and not String(sr.get("sound", "")).is_empty():
				audio.play(String(sr.sound), at)
			return true
	if String(snap.kind) == "item" and String(db.get_object(String(snap.base)).get("type", "")) == "BOOK":
		return read_book(String(snap.base), r)     # ActionRead: okno z przyciskiem „Weź”
	var res: Dictionary = interaction.activate(r)
	if not is_instance_valid(r):
		# klucz/pułapka zmieniły stan referencji – _on_ref_changed przebudował jej węzeł (Door::activate działa dalej
		# na tej samej referencji)
		r = doors.node_of(String(snap.sid)) if doors != null else null
		if r == null:
			return true
	if String(res.get("action", "")) == "trap" and magic != null:
		_trap_spell(String(res.get("trap", snap.trap)))   # ActionTrap: czar pułapki na gracza (obiekt się nie otwiera)
	if bool(res.get("disarmed", false)) and audio != null:
		audio.play("Disarm Trap", at)            # klucz rozbraja pułapkę
	if not String(res.get("message", "")).is_empty():
		_toast(String(res["message"]))
	if audio != null and not String(res.get("sound", "")).is_empty():
		audio.play(String(res["sound"]), null if res.get("action") in ["take", "harvest"] else at)
	match String(res.get("action", "")):
		"travel":
			var dt: Transform3D = res["dest"]["transform"]
			var dk := String(res["dest"].get("cell_key", ""))
			teleport_followers(followers(dk.is_empty()), dk if not dk.is_empty() else String(db.exterior_key(MWCoords.cell_of(dt.origin))),
					MWCoords.godot_to_mw(dt.origin))
			travel(res["dest"])
		"harvest":
			if bool((state.player.get("menus", {}) as Dictionary).get("inventory", true)):
				_toast(interaction.harvest(r))
		"open_container":
			menu_mode.open_container(String(res["sid"]), interaction.container_record(String(res["base"])),
					String(res.get("name", "")))
		"door":
			if doors != null:
				doors.activate(r)              # dźwięk otwarcia/zamknięcia wybiera Door::activate
		"take", "locked", "trap", "failed":
			pass
		_:
			return false
	return true

## CharacterController::updateMagicEffects → NpcAnimation::setVampire: zmiana wampiryzmu żywego NPC (nie wilkołaka)
## przebudowuje wygląd (głowa wampira); gracz – sygnatura w mw_player_body (reattachPlayerCamera).
func update_vampire_visual(f: Dictionary) -> void:
	var n = f.get("node")
	if not (n is Node3D) or not is_instance_valid(n) or builder == null or builder.actors == null:
		return
	if combat != null and combat.is_dead(f):
		return
	var sid := String(f.get("sid", ""))
	if state.actors.has(sid) and bool((state.actors[sid] as Dictionary).get("werewolf", false)):
		return
	var v: bool = builder.actors.is_vampire(builder.actors.record("npc", String((n as Node).get_meta("mw_base", "")).to_lower()), sid)
	if v != bool((n as Node).get_meta("mw_vampire", false)) and builder.has_method("rebuild_npc"):
		builder.rebuild_npc(n)

## MechanicsManager::sleepInBed → true – odmowa (bez okna odpoczynku): wilkołak (sWerewolfRefusal), wrogowie w pobliżu
## (sNotifyMessage2), cudze łóżko (isAllowedToUse: aktywator ze skryptem „Bed…” i nazwą) i zgłoszone przestępstwo
## OT_SleepingInOwnedBed (sNotifyMessage64).
func sleep_in_bed(bed: Node) -> bool:
	if bool(player_stats().get("werewolf", false)):
		_toast(dialogue.gmst_text("sWerewolfRefusal", "You cannot do this as a werewolf."))
		return true
	if rest_window != null and rest_window.enemies_nearby():
		_toast(dialogue.gmst_text("sNotifyMessage2", "You can't rest with enemies nearby."))
		return true
	if crime == null:
		return false
	var b: Dictionary = interaction.base_of(bed)
	var t := String(b.get("type", ""))
	if t == "DOOR" or t in ["NPC_", "CREA"]:
		return false
	if t == "ACTI":
		var arec: Dictionary = interaction.records.record("activator", String(bed.get_meta("mw_base", "")).to_lower())
		if String(arec.get("name", b.get("name", ""))).is_empty():
			return false                             # bez podpowiedzi (hasToolTip) – wolno
		if not String(arec.get("script", b.get("script", ""))).to_lower().begins_with("bed"):
			return false
	var o: Dictionary = crime.ownership(interaction.extra_of(bed))
	if not bool(o.owned):
		return false
	if crime.commit(o.victim, crime.SLEEPING, String(o.faction)):
		_toast(dialogue.gmst_text("sNotifyMessage64", "You cannot sleep in someone else's bed."))
		return true
	return false

## FailedAction("#{sWerewolfRefusal}") z losowym dźwiękiem o danym prefiksie (Store<Sound>::searchRandom) przy obiekcie.
func _werewolf_refusal(sound_prefix: String, r: Node) -> void:
	_toast(dialogue.gmst_text("sWerewolfRefusal", "You cannot do this as a werewolf.") if dialogue != null else "You cannot do this as a werewolf.")
	var snd := random_sound(sound_prefix)
	if audio != null and not snd.is_empty():
		audio.play(snd, (r as Node3D).global_position if r is Node3D else null)

## ActionRead (etap 10): okno książki albo zwoju; node – referencja w świecie (przycisk „Weź”), null – z ekwipunku.
## W walce nie można czytać z ekwipunku (sInventoryMessage4). Pierwsze przeczytanie książki z umiejętnością
## podnosi ją o 1 (skillLevelUp „book”, flagAsUsed – player.books_read).
var _book_node: Node = null

func read_book(id: String, node: Node = null) -> bool:
	if book_window == null:
		return false
	var rid := id.to_lower()
	var rec: Dictionary = interaction.records.record("book", rid)
	if rec.is_empty():
		return false
	if node == null and _player_in_combat():
		_toast(dialogue.gmst_text("sInventoryMessage4", "You cannot do that during combat.") if dialogue != null else "You cannot do that during combat.")
		return false
	_book_node = node
	book_window.open(rid, rec, node != null)
	var skill := int(rec.get("skill", -1))
	var read: Dictionary = state.player.get("books_read", {})
	if skill >= 0 and not read.has(rid) and character != null and not player_stats().is_empty():
		read[rid] = true
		state.player["books_read"] = read
		skill_level_up_source(player_stats(), skill, "book")
	return true

func _player_in_combat() -> bool:
	if ai == null:
		return false
	for n in ai.actor_nodes():
		for p in ai.ai_state(n).packages:
			if String(p.get("type", "")) == "combat" and String(p.get("target", "")) == "player":
				return true
	return false

func _on_book_closed(taken: bool) -> void:
	if taken and _book_node != null and is_instance_valid(_book_node):
		var snap: Dictionary = interaction.snapshot(_book_node)
		interaction.take_ref(snap)
	_book_node = null
	if item_window != null and item_window.visible:
		get_tree().paused = true             # powrót do ekwipunku (okno książki było nad nim)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Rozmowa (etap 6): okno dialogu, jeśli rozmówca ma powitanie.
func open_dialogue(node: Node) -> bool:
	if dialogue_window == null or dialogue_window.visible or not dialogue.available():
		return false
	return dialogue_window.open(node)

func on_dialogue_closed() -> void:
	if script_host != null:
		script_host.dirty = true

## Odłożenie przedmiotu z ekwipunku przed graczem (na ziemi pod punktem 0,8 m przed nim).
func drop_item(id: String, count: int, screen = null) -> String:
	if player == null:
		return ""
	# WorldItemModel::dropItemImpl: canPlaceObject → placeObject (punkt trafienia promienia kamery przez kursor),
	# inaczej dropObjectOnGround – pozycja gracza, wysokość z promienia w dół od 20 j. nad nim
	var ground: Vector3 = player.global_position
	var hit := cursor_place_hit(screen) if screen is Vector2 else {}
	var placed := not hit.is_empty() and _flat(hit)
	if placed:
		ground = hit.position
	else:
		var at: Vector3 = player.global_position + Vector3(0, 20.0 / MWCoords.UNITS_PER_METER, 0)
		var q := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 1000000.0 / MWCoords.UNITS_PER_METER, 0))
		q.collision_mask = MWCoords.MASK_RENDER
		q.exclude = [player.get_rid()]
		var down := player.get_world_3d().direct_space_state.intersect_ray(q)
		if not down.is_empty():
			ground.y = float(down.position.y)
	var key := ("int:" + interior.to_lower()) if not interior.is_empty() else db.exterior_key(MWCoords.cell_of(ground))
	var sid: String = interaction.drop(id, count, key, MWCoords.godot_to_mw(ground), -player.rotation.y)
	if scripts != null and not sid.is_empty():
		scripts.item_dropped(id, sid)            # World::PCDropped: zmienne skryptu z przedmiotem, OnPCDrop = 1
	if lua_host != null and not sid.is_empty():
		lua_host.object_dropped(sid, "player", MWCoords.godot_to_mw(ground), -player.rotation.y, placed)
	return sid

## RenderingManager::castCameraToViewportRay(kursor, 200 j., bez gracza i aktorów): trafienie {position, normal}
## albo {}. Zasięg 200 j. liczony wzdłuż osi widoku kamery (koniec odcinka na głębokości 200).
func cursor_place_hit(screen: Vector2) -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or player == null:
		return {}
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var fwd := -cam.global_transform.basis.z
	var depth := maxf(dir.dot(fwd), 0.05)
	var to := from + dir * (200.0 / MWCoords.UNITS_PER_METER / depth)
	var space := player.get_world_3d().direct_space_state
	var excl: Array[RID] = [player.get_rid()]
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = MWCoords.MASK_RENDER
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var n: Node = hit.collider
		while n != null and not n.has_meta("mw_sid"):
			n = n.get_parent()
		if n != null and dialogue != null and dialogue.is_actor_node(n) and hit.collider is CollisionObject3D:
			excl.append((hit.collider as CollisionObject3D).get_rid())      # ignoreActors
			continue
		return hit
	return {}

## World::getFocusObject w trybie GUI: promień kamery przez kursor myszy, zasięg iMaxInfoDist + Telekineza (+ odległość kamery),
## bez gracza (aktorzy trafiani). → węzeł referencji albo null.
func gui_focus_object(screen: Vector2) -> Node:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or player == null:
		return null
	var units := float(combat._gmst("iMaxInfoDist", 200)) if combat != null else 200.0
	var tk: float = magic.magnitude_of(combat.player_fighter(), magic.FX_TELEKINESIS) if magic != null and combat != null else 0.0
	units += tk * (64.0 / 3.0)                           # + feetToGameUnits(Telekineza)
	var off: Vector3 = cam.global_position - player.global_position
	var cam_dist := Vector2(off.x, off.z).length()       # getCameraDistance: 0 w pierwszej osobie
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var depth := maxf(dir.dot(-cam.global_transform.basis.z), 0.05)
	var to := from + dir * ((units / MWCoords.UNITS_PER_METER + cam_dist) / depth)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = MWCoords.MASK_RENDER
	q.exclude = [player.get_rid()]
	var hit := MWTravel.focus_ray(player.get_world_3d().direct_space_state, q)
	if hit.is_empty():
		return null
	var n: Node = hit.collider
	while n != null and not n.has_meta("mw_sid"):
		n = n.get_parent()
	return n

## World::canPlaceObject: trafienie promienia kursora na powierzchni nachylonej mniej niż 30°.
func can_place_object(screen: Vector2) -> bool:
	var hit := cursor_place_hit(screen)
	return not hit.is_empty() and _flat(hit)

static func _flat(hit: Dictionary) -> bool:
	var nrm: Vector3 = (hit.get("normal", Vector3.UP) as Vector3).normalized()
	return acos(clampf(nrm.dot(Vector3.UP), -1.0, 1.0)) < deg_to_rad(30.0)

func travel(dest: Dictionary) -> void:
	if load_diag != null:
		load_diag.begin("travel")
	if scripts != null:
		scripts.cell_changed = true
	if ai != null:
		ai.store_positions()
	if interior.is_empty() and player != null:          # ostatnia pozycja zewnętrzna (najbliższy znacznik – więzienie)
		var lp := MWCoords.godot_to_mw(player.global_position)
		state.player["last_exterior"] = [lp.x, lp.y, lp.z]
	# Scene::changeToInteriorCell/changeToExteriorCell: fadeScreenOut(0.5), gdy była już wczytana komórka – zaciemnienie
	# postępuje w klatkach rysowanych przez ekran ładowania (długie ładowanie → czerń), po wczytaniu fadeScreenIn(0.5)
	var had_cell := not loaded.is_empty()
	if had_cell and fader != null:
		fader.fade_screen_out(0.5)
	if loading != null:                       # ekran ładowania obejmuje też odsłonięcie świata (_begin_reveal)
		loading.loading_on()
	for key in loaded.keys():
		events.cell_unloaded.emit(key)
		if magic != null:
			magic.unload_cell(loaded[key])
		loaded[key].hide()                    # stara scena znika od razu (zwolnienie po klatce – queue_free)
		loaded[key].queue_free()
		if navmesh != null:
			navmesh.clear_cell(key)           # siatka komórki z mapy (wcześniej zostawała po przejściu/teleporcie)
	loaded.clear()
	models.trim()
	var t: Transform3D = dest["transform"]
	if String(dest.get("cell_key", "")) != "":
		interior = String(dest["cell_name"])
		if loading != null:                   # Scene::changeToInteriorCell: „Wczytywanie obszaru wewnętrznego”
			loading.set_label(L10n.text("LoadingInterior", "Loading Area"))
			loading.set_progress_range(1)
		var tl := Time.get_ticks_usec()
		_load(dest["cell_key"])
		_clamp_after_long_work(tl)
		if LoadProf.on:
			_prof_report("interior", [dest["cell_key"]], Time.get_ticks_usec() - tl)
		if loading != null:
			loading.increase_progress()
		envr.set_interior(db.get_cell(dest["cell_key"]))
	else:
		interior = ""
		envr.set_interior({})
		player.global_position = t.origin
		_update_streaming(true)
	player.global_position = t.origin
	player.rotation.y = t.basis.get_euler().y
	if look_diag != null:
		look_diag.mark("state")
	player.velocity = Vector3.ZERO
	# World::adjustPosition: postawienie na podłożu po wczytaniu kolizji (teleport z Lua bez onGround – bez zmiany wysokości)
	_place_on_ground_frames = 2
	_place_on_ground_snap = not bool(dest.get("no_snap", false))
	player.set_physics_process(false)
	player._fall_start = NAN
	_begin_reveal(had_cell)
	if loading != null:
		loading.loading_off()                 # zostaje zagnieżdżenie odsłonięcia – ekran do gotowości świata

# --- odsłonięcie świata po przejściu (gotowość pierwszej klatki) -------------------------------------------
## OpenMW wczytuje komórki synchronicznie i rysuje nową scenę od razu kompletną. W Godocie ta sama klatka może być
## jeszcze niegotowa: kolizje Jolt są widoczne dla zapytań dopiero po kroku fizyki (postawienie gracza na podłożu
## – World::adjustPosition), a potoki shaderów nowych materiałów kompilują się w trakcie rysowania. Ekran ładowania
## (zamrożona klatka) zostaje więc, dopóki: gracz nie stoi na podłożu i jedna klatka z nową kamerą nie zostanie
## narysowana bez nowych kompilacji potoków (gotowość wizualna). Mechanika i AI działają dalej normalnie; nawigacja
## i mapa lokalna mogą kończyć się po odsłonięciu. Limit REVEAL_MAX_FRAMES chroni przed zawieszeniem (ostrzeżenie).
const REVEAL_MAX_FRAMES := 240
var _reveal := {}                            # {"fade": bool, "frames": int, "pipelines": int, "drawn": int}

func _pipeline_compilations() -> int:
	var n := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(k)
	return n

## Odmiany shaderów modeli narysowane raz pod pierwszym ekranem wczytywania (MWLit.warm_materials, poświata zaklęć).
var _warm_node: Node3D = null
var _warm_done := false
func _warm_shaders() -> void:
	if _warm_done or arg("warm-shaders", "1") == "0" or not MWGamma.active() or DisplayServer.get_name() == "headless":
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_warm_done = true
	var glow := preload("res://scripts/mw/mw_glow.gd")
	var mats: Array = preload("res://scripts/mw/mw_lit.gd").warm_materials(preload("res://scripts/mw/mw_fog_effect.gd").in_use)
	for cull_off in [false, true]:
		var gm := ShaderMaterial.new()
		gm.shader = glow._shader(cull_off)
		mats.append(gm)
	_warm_node = Node3D.new()
	_warm_node.name = "ShaderWarmup"
	for i in mats.size():
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.002, 0.002)
		mi.mesh = q
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.position = Vector3(0.004 * (i - mats.size() / 2), 0, -0.5)
		_warm_node.add_child(mi)
	cam.add_child(_warm_node)

func _begin_reveal(fade: bool) -> void:
	if loading == null:
		return
	_warm_shaders()
	if _reveal.is_empty():
		loading.loading_on()
		loading.hold()                       # zamrożona klatka zasłania scenę, także przy szybkim ładowaniu
		if not RenderingServer.frame_post_draw.is_connected(_on_reveal_frame_drawn):
			RenderingServer.frame_post_draw.connect(_on_reveal_frame_drawn)
	_reveal = {"fade": fade or bool(_reveal.get("fade", false)), "frames": 0, "pipelines": _pipeline_compilations(),
		"drawn": 0, "t0": Time.get_ticks_msec()}
const NAV_WAIT_MS := 8000

## Po każdej narysowanej klatce: czy po postawieniu gracza powstała klatka bez nowych kompilacji potoków.
func _on_reveal_frame_drawn() -> void:
	if _reveal.is_empty():
		return
	var p := _pipeline_compilations()
	if _place_on_ground_frames <= 0:
		_reveal.drawn = int(_reveal.drawn) + 1 if p == int(_reveal.pipelines) else 0
	_reveal.pipelines = p

## Wołane co klatkę przez ekran ładowania (PROCESS_MODE_ALWAYS) – działa także w pauzie (film, okna).
func _update_reveal() -> void:
	if _reveal.is_empty():
		return
	_reveal.frames = int(_reveal.frames) + 1
	if get_tree().paused:
		_place_on_ground_step()              # przejście w trybie GUI (np. podróż z rozmowy)
	var headless := DisplayServer.get_name() == "headless"
	var ready := _place_on_ground_frames <= 0 and (int(_reveal.drawn) >= 1 or headless)
	# Scene::changeCellGrid → Navigator::wait: ekran wczytywania do gotowej siatki nawigacji wokół gracza (najwyżej
	# NAV_WAIT_MS – pierwszy raz bez pamięci podręcznej); bez tego AI przez kilka–kilkanaście sekund chodziło bez niej
	if ready and not headless and navmesh != null and navmesh.enabled and player != null:
		if get_tree().paused:
			navmesh.tick()
		var nk := ("int:" + interior.to_lower()) if not interior.is_empty() else db.exterior_key(MWCoords.cell_of(player.global_position))
		if not navmesh.settled(nk) and Time.get_ticks_msec() - int(_reveal.get("t0", 0)) < NAV_WAIT_MS:
			return
	if not ready and int(_reveal.frames) < REVEAL_MAX_FRAMES:
		return
	if not ready:
		push_warning("Odsłonięcie świata po %d klatkach bez pełnej gotowości (potoki: %d)" % [_reveal.frames, _reveal.pipelines])
	var fade := bool(_reveal.fade)
	reveal_frames_last = int(_reveal.frames)
	if is_instance_valid(_warm_node):
		_warm_node.queue_free()
		_warm_node = null
	_reveal = {}
	if loading != null:
		loading.loading_off()
	if fade and fader != null:
		fader.fade_screen_in(0.5)            # Scene: fadeScreenIn(0.5) po zmianie komórki

## JailScreen: zaciemnienie zostaje po przeniesieniu (fadeScreenOut(0) zastępuje fadeScreenIn po zmianie komórki).
func cancel_reveal_fade() -> void:
	if not _reveal.is_empty():
		_reveal["fade"] = false

var reveal_frames_last := 0                  # testy i sonda: ile klatek trwało odsłonięcie

func is_revealing() -> bool:
	return not _reveal.is_empty()

var _place_on_ground_frames := 0
var _place_on_ground_snap := true

## Po teleporcie (drzwi, podróż, skrypt): gracz stawiany na podłożu pod celem (promień z wysokości), bez obrażeń
## od upadku – jak World::adjustPosition w OpenMW (cel drzwi bywa w schodach albo tuż pod/nad podłogą).
func _physics_process(_delta: float) -> void:
	_place_on_ground_step()

## Krok postawienia gracza (klatki fizyki; w pauzie – z odsłaniania świata, bo serwer fizyki kroczy dalej).
func _place_on_ground_step() -> void:
	if _place_on_ground_frames <= 0 or player == null:
		return
	_place_on_ground_frames -= 1
	if _place_on_ground_frames > 0:
		return
	var space := player.get_world_3d().direct_space_state
	var from: Vector3 = player.global_position + Vector3(0, 0.6, 0)   # nie wyżej – sufit, nadproże
	var q := PhysicsRayQueryParameters3D.create(from, player.global_position - Vector3(0, 6.0, 0))
	q.collision_mask = MWCoords.MASK_WORLD
	q.exclude = [player.get_rid()]
	var hit: Dictionary = preload("res://scripts/mw/mw_script_host.gd").ray_world(space, q)
	# stan pływania w nowym miejscu – flaga gracza pochodzi jeszcze sprzed przeniesienia (fizyka stoi)
	_update_water_level()
	var swims: bool = player.global_position.y + player.height * player.swim_height_scale < player.water_level
	if not _place_on_ground_snap:
		pass
	elif not hit.is_empty() and not swims:
		player.global_position.y = float(hit.position.y) + 0.02
	elif not swims and script_host != null:
		script_host._snap_player()           # cel wysoko nad podłożem: traceDown na wysokość komórki (8192 j.)
	player.velocity = Vector3.ZERO
	player._fall_start = NAN
	player.set_physics_process(true)
	# ActionTeleport: Chodzenie po wodzie usuwane, gdy w miejscu celu nie dałoby się go rzucić (za głęboko)
	if magic != null and magic.magnitude_of(combat.player_fighter(), magic.FX_WATER_WALKING) > 0.0 \
			and not magic.water_walking_castable(combat.player_fighter()):
		magic._purge_effect(combat.player_fighter(), magic.FX_WATER_WALKING)

var _stream_done := []        # [komórka gracza, promień, liczba wczytanych] – siatka komórek bez zmian od ostatniej klatki

func _update_streaming(_force: bool) -> void:
	var g := MWCoords.cell_of(player.global_position)
	if not _force and _stream_done == [g, radius, loaded.size()]:
		_update_distant(g, false)
		return
	_stream_done = []
	var want := {}
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var key := db.exterior_key(g + Vector2i(dx, dy))
			if not db.find_cell(key).is_empty():
				want[key] = true
			elif lua_host != null and lua_host.enabled:
				_lua_new_exterior(g + Vector2i(dx, dy))
				if db.created_exteriors.has(key):
					want[key] = true             # pusta komórka utworzona w grze – obiekty z Lua (ryby) w niej
	var todo := want.keys().filter(func(k): return not loaded.has(k))
	if not _force and cell_ahead != null and not todo.is_empty() and _can_stream_ahead(g, todo):
		# nowe komórki po jednej na klatkę, bez ekranu wczytywania (niegotowe – daleko od gracza – kończą budowę w tle);
		# stare zwalniane po ostatniej
		if navmesh != null and not _stream_batch:
			navmesh.begin_batch()
		_stream_batch = true
		var ta := Time.get_ticks_usec()
		var ready := todo.filter(func(k): return cell_ahead.is_ready(k))
		cell_ahead.urgent = todo.filter(func(k): return not cell_ahead.is_ready(k))
		if ready.is_empty():
			return
		_load(ready[0])
		if LoadProf.on:
			_prof_report("ahead", ready.slice(0, 1), Time.get_ticks_usec() - ta)
		return
	if _stream_batch and todo.is_empty():
		# po ostatniej nowej komórce, w kolejnych klatkach: aktorzy na granicy, stare komórki po jednej, daleki teren
		if not _force and cell_ahead != null and cell_ahead.enabled:
			var old := loaded.keys().filter(func(k): return not want.has(k))
			if not old.is_empty():
				if not _stream_migrated:
					_stream_migrated = true
					migrate_actors()
					return
				_unload_cell(old[0])
				return
			_stream_migrated = false
			navmesh_end_batch()
			_update_distant(g, true)
			return
		navmesh_end_batch()
	if not todo.is_empty() and loading != null:   # Scene::changeCellGrid: „Wczytywanie obszaru zewnętrznego”
		loading.loading_on()
		loading.set_label(L10n.text("LoadingExterior", "Loading Area"))
		loading.set_progress_range(todo.size())
	var tl := Time.get_ticks_usec()
	if navmesh != null and todo.size() > 1:
		navmesh.begin_batch()
	for key in todo:
		_load(key)
		if loading != null:
			var tdr := Time.get_ticks_usec()
			loading.increase_progress()
			LoadProf.add("load.progress_draw", Time.get_ticks_usec() - tdr)
	if navmesh != null and todo.size() > 1:
		var tn := Time.get_ticks_usec()
		navmesh.end_batch(loaded.size() > todo.size())     # pierwsze wczytanie (ekran wczytywania) – od razu
		LoadProf.add("load.navmesh_batch", Time.get_ticks_usec() - tn)
	if not todo.is_empty():
		_clamp_after_long_work(tl)
	if LoadProf.on and not todo.is_empty():
		_prof_report("stream", todo, Time.get_ticks_usec() - tl)
	if not todo.is_empty() and loading != null:
		_begin_reveal(false)                  # nowe komórki pokazywane po gotowości pierwszej klatki (potoki shaderów)
		loading.loading_off()
	migrate_actors()                              # przed usunięciem komórek: aktorzy, którzy z nich wyszli
	_unload_unwanted(want)
	_stream_migrated = false
	_update_distant(g, _force or not todo.is_empty())
	_stream_done = [g, radius, loaded.size()]

## Wszystkie nowe komórki gotowe albo niegotowe leżą dalej niż STREAM_FAR od gracza (którego komórka jest wczytana).
const STREAM_FAR := 4096.0
func _can_stream_ahead(g: Vector2i, todo: Array) -> bool:
	if not cell_ahead.enabled or not loaded.has(db.exterior_key(g)):
		return false
	var p := MWCoords.godot_to_mw(player.global_position)
	for k in todo:
		if cell_ahead.is_ready(k):
			continue
		var c := String(k).substr(4).split(",")
		if c.size() != 2:
			return false
		var r := Rect2(float(c[0]) * 8192.0, float(c[1]) * 8192.0, 8192.0, 8192.0)
		if Vector2(p.x, p.y).clamp(r.position, r.end).distance_to(Vector2(p.x, p.y)) < STREAM_FAR:
			return false
	return true

func navmesh_end_batch() -> void:
	_stream_batch = false
	if navmesh != null:
		navmesh.end_batch(true)

## Komórki poza siatką: stan aktorów zapisany, zdarzenie, węzły zwalniane po trochu (mw_cell_ahead.gd).
func _unload_unwanted(want: Dictionary) -> void:
	for key in loaded.keys():
		if not want.has(key):
			_unload_cell(key)

var _stream_migrated := false

func _unload_cell(key: String) -> void:
	if ai != null:
		ai.store_positions(key)
	events.cell_unloaded.emit(key)
	if magic != null:
		magic.unload_cell(loaded[key])
	if cell_ahead != null and cell_ahead.enabled:
		cell_ahead.trash(loaded[key])
	else:
		loaded[key].queue_free()
	loaded.erase(key)
	models.trim()
	if navmesh != null:
		navmesh.clear_cell(key)

## [Cells] preload enabled (OpenMW CellPreloader): modele komórek pierścienia za siatką wczytanych komórek
## wczytywane w tle (sceny wypieczone w wątkach ResourceLoader), dane komórek odczytywane po jednej na klatkę –
## przejście do sąsiedniej komórki nie czyta już modeli z dysku w klatce wczytania. --preload=0 wyłącza.
var _prefetch_cell := Vector2i(1 << 30, 0)
var _prefetch_queue: Array = []
const PREFETCH_MAX_PENDING := 400
## [Cells] preload doors / preload distance (1000 j.): także komórki za drzwiami w pobliżu gracza (wnętrza,
## wyjścia z wnętrz) – podróż przez drzwi nie czyta modeli celu z dysku w klatce przejścia.
const PREFETCH_DOOR_DISTANCE := 1000.0
var _prefetch_doors := {}            # klucz komórki → [węzły drzwi z celem]
var _prefetch_door_done := {}        # klucze celów już zleconych
var _prefetch_door_frame := 0
var _prefetch_models = null
var _prefetch_flora: Array = []      # modele roślinności tych komórek
var _prefetch_npcs: Array = []       # rekordy NPC komórek zleconych do wczytania z wyprzedzeniem
var _prefetch_crea: Array = []       # stworzenia tych komórek (biblioteki animacji), także z list poziomowanych
var _prefetch_crea_done := {}
func _prefetch_creature(id: String) -> void:
	id = id.to_lower()
	if _prefetch_crea_done.has(id):
		return
	_prefetch_crea_done[id] = true
	models.prefetch(String(db.get_object(id).get("glb", "")))
	_prefetch_crea.append(id)

func _prefetch_tick() -> void:
	if models == null or arg("preload", "1") == "0" or not bool(settings.get("preload", true)):
		return
	if _prefetch_models == null:
		_prefetch_models = arg("preload-models", str(settings.get("preload_models", true))).to_lower() in ["1", "true"]
	models.pump_prefetch()
	if not models.finish_one_prefetch() and not _prefetch_flora.is_empty() and builder != null and builder.flora != null:
		var fg: String = _prefetch_flora.pop_front()
		models.prefetch(fg)
		if models.is_pending(fg):
			_prefetch_flora.append(fg)           # jeszcze w tle – następna próba w kolejnej klatce
		else:
			builder.flora.prepare_model(fg)
	if not _prefetch_npcs.is_empty() and builder != null and builder.actors != null and models.pending_count() < PREFETCH_MAX_PENDING:
		for glb in builder.actors.npc_model_list(String(_prefetch_npcs.pop_front())):      # jeden NPC na klatkę
			models.prefetch(glb)
	if not _prefetch_crea.is_empty() and builder != null and builder.actors != null:
		var cid: String = _prefetch_crea.pop_front()
		if models.is_pending(String(db.get_object(cid).get("glb", ""))):
			_prefetch_crea.append(cid)           # model jeszcze w tle
		else:
			builder.actors.warm_creature(cid)
	var g := MWCoords.cell_of(player.global_position)
	if interior.is_empty() and g != _prefetch_cell:
		_prefetch_cell = g
		_prefetch_queue.clear()
		var r := radius + 1
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r:
					var key := db.exterior_key(g + Vector2i(dx, dy))
					if not loaded.has(key) and not db.find_cell(key).is_empty():
						_prefetch_queue.append(key)
	_prefetch_door_frame += 1
	if _prefetch_door_frame % 30 == 0:
		_prefetch_door_scan()
	if _prefetch_queue.is_empty() or models.pending_count() >= PREFETCH_MAX_PENDING:
		return
	var tp := Time.get_ticks_usec()
	var pk := String(_prefetch_queue.pop_front())
	_prefetch_door_done[pk] = true                 # modele komórki zlecone (pamięć podręczna modeli nie jest zwalniana)
	var c := db.get_cell(pk)
	# modele w tle (ResourceLoader w wątkach, najwyżej MWModelCache.prefetch_concurrency naraz); --preload-models=0
	# wyłącza (zostaje odczyt danych komórek). Spadek do 6–7 FPS w Vivec przypisywany najpierw wczytywaniu w tle
	# okazał się spiralą kroków fizyki (_physics_step_config) – z jej poprawką wczytywanie w tle bez wpływu (§ 20.5)
	if _prefetch_models:
		for r0 in c.get("refs", []):
			var o: Dictionary = db.get_object(String(r0.get("base", "")))
			var glb := String(o.get("glb", ""))
			if String(o.get("type", "")) == "NPC_":
				_prefetch_npcs.append(String(r0.get("base", "")))
			elif String(o.get("type", "")) == "CREA":
				_prefetch_creature(String(r0.get("base", "")))
			elif String(o.get("type", "")) == "LEVC" and builder != null and builder.actors != null:
				for ci in builder.leveled_candidates(String(r0.get("base", "")), int(player_stats().get("level", 1))):
					_prefetch_creature(ci)
			elif not glb.is_empty() and o.get("glb_ok") != false:
				models.prefetch(glb)
	if not c.get("interior", false) and _prefetch_models and builder != null and builder.flora != null:
		for fm in builder.flora.cell_models(pk):
			if not _prefetch_flora.has(fm):
				_prefetch_flora.append(fm)
	if not c.get("interior", false) and c.get("terrain") != null:
		MWTerrain.preload_async(db.get_terrain(c["terrain"]), db.data_root)
	LoadProf.add("prefetch.cell", Time.get_ticks_usec() - tp)

func _prefetch_door_scan() -> void:
	var pmw := MWCoords.godot_to_mw(player.global_position)
	for key in loaded:
		if not _prefetch_doors.has(key) or not is_instance_valid(loaded[key]):
			var list := []
			var refs: Node = loaded[key].get_node_or_null("Refs") if is_instance_valid(loaded[key]) else null
			if refs != null:
				for n in refs.get_children():
					if n is Node3D and n.has_meta("mw_extra") and (n.get_meta("mw_extra") as Dictionary).has("door_dest"):
						list.append(n)
			_prefetch_doors[key] = list
		for n in _prefetch_doors[key]:
			if not is_instance_valid(n) or MWCoords.godot_to_mw((n as Node3D).global_position).distance_to(pmw) > PREFETCH_DOOR_DISTANCE:
				continue
			var d := MWTravel.door_destination(n)
			var dk := String(d.get("cell_key", ""))
			if dk.is_empty() and d.has("transform"):
				dk = db.exterior_key(MWCoords.cell_of((d["transform"] as Transform3D).origin))
			if dk.is_empty() or loaded.has(dk) or _prefetch_door_done.has(dk) or _prefetch_queue.has(dk) \
					or db.find_cell(dk).is_empty():
				continue
			_prefetch_queue.push_front(dk)
	for key in _prefetch_doors.keys():
		if not loaded.has(key):
			_prefetch_doors.erase(key)

## --load-prof: części wczytania komórek + klatki po nim (czas klatki, GPU, procesor renderowania, potoki shaderów).
var _prof_after := 0
var _prof_frames := []
var _prof_pipe := 0
func _prof_out(tag: String, line: String) -> void:
	print(tag, " ", line)
	var pth := arg("load-prof-out")                     # --load-prof-out=plik: te same wiersze JSON (dopisywane)
	if not pth.is_empty():
		var pf := FileAccess.open(pth, FileAccess.READ_WRITE if FileAccess.file_exists(pth) else FileAccess.WRITE)
		if pf != null:
			pf.seek_end()
			pf.store_line(tag + " " + line)

func _prof_report(kind: String, keys: Array, us: int) -> void:
	_prof_out("MWGODOT_CELLPROF", JSON.stringify({"kind": kind, "cells": keys, "total_ms": snappedf(us / 1000.0, 0.1),
		"parts_ms_n": LoadProf.take(), "t": Time.get_ticks_msec(),
		"prefetched": models.stats.get("prefetched", 0) if models else 0, "models_loaded": models.stats.get("loaded", 0) if models else 0}))
	_prof_after = 30
	_prof_frames = []
	_prof_pipe = LoadProf.pipelines()
	_prof_acc = _perf_acc.duplicate(true)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

## Części --perf (główna pętla, AI, skrypty…) z poprzedniej klatki powyżej 2 ms – do klatek po wczytaniu.
var _prof_acc := {}
func _prof_top_parts() -> Dictionary:
	var out := {}
	for k in _perf_acc:
		var d := float(_perf_acc[k][0]) - float((_prof_acc.get(k, [0.0, 0.0]) as Array)[0])
		if d > 2.0:
			out[k] = snappedf(d, 0.1)
	_prof_acc = _perf_acc.duplicate(true)
	return out

func _prof_tick(delta: float) -> void:
	if _prof_after <= 0:
		return
	var vp := get_viewport().get_viewport_rid()
	var p := LoadProf.pipelines()
	_prof_frames.append([snappedf(delta * 1000.0, 0.1), snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp), 0.1),
		snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp), 0.1), p - _prof_pipe,
		snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
		snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1),
		snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.1),
		snappedf(distant_land.last_frame_ms, 0.1) if distant_land != null else 0.0, _prof_top_parts()])
	_prof_pipe = p
	_prof_after -= 1
	if _prof_after == 0:
		_prof_out("MWGODOT_CELLPROF_FRAMES", JSON.stringify({"frame_gpu_rcpu_pipe_proc_phys_nav_distant_parts": _prof_frames}))

## [Terrain] distant terrain (domyślnie wyłączony, jak OpenMW): MWDistantLand poza aktywną siatką; punkt widzenia –
## kamera, przeliczenie wyboru kawałków po przesunięciu o 1/8 komórki albo zmianie siatki (wymuszone – pod ekranem
## wczytywania wszystkie kawałki od razu).
var distant_land = null                  # mw_distant_land.gd
var _distant_at := Vector3(INF, INF, INF)
var _distant_grid := Vector4i()
var _distant_diag_t := 0.0

func _update_distant(g: Vector2i, force: bool) -> void:
	if not bool(settings.get("distant_terrain", false)) and arg("distant").is_empty():
		if distant_land != null:
			distant_land.queue_free()
			distant_land = null
		return
	if distant_land == null:
		distant_land = preload("res://scripts/mw/mw_distant_land.gd").new()
		distant_land.name = "DistantLand"
		var t0 := Time.get_ticks_msec()
		var ok: bool = distant_land.setup(data_dir)
		print("MWGODOT_DISTANT ", JSON.stringify({"setup_ms": Time.get_ticks_msec() - t0, "ok": ok,
			"cells": (distant_land.header.get("cells", {}) as Dictionary).size(),
			"from_terrain_json": bool(distant_land.header.get("from_terrain_json", false))}))
		if not ok:
			distant_land.free()
			distant_land = null
			settings["distant_terrain"] = false       # dane bez world/distant – bez dalekiego terenu
			return
		if bool(settings.get("object_paging", true)):
			var pg = preload("res://scripts/mw/mw_object_paging.gd").new()
			pg.db = db
			pg.state = state
			pg.models = models
			pg.min_size = float(settings.get("object_paging_min_size", 0.01))
			distant_land.paging = pg
		if arg("distant") == "mask":
			distant_land.debug_color = Color(1, 0, 1)
			distant_land.water_enabled = false
		add_child(distant_land)
	distant_land.visible = interior.is_empty()
	if not interior.is_empty():
		return
	# punkt widzenia: oko gracza (kamera Camera3D gracza – nie bieżąca kamera widoku, którą chwilowo bywa kamera
	# mapy lokalnej czy odbicia), odległość widzenia z ustawień
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	var vp: Vector3 = cam.global_position if cam != null else player.global_position
	distant_land.view_distance = (cam.far if cam != null else float(settings.get("view_distance", 1500))) * MWCoords.UNITS_PER_METER
	distant_land.lod_factor = float(settings.get("lod_factor", 1.0))
	var grid := Vector4i(g.x - radius, g.y - radius, g.x + radius + 1, g.y + radius + 1)
	_distant_diag_t += get_process_delta_time()
	if not arg("distant").is_empty() and _distant_diag_t > 5.0:
		_distant_diag_t = 0.0
		force = force or false
		_distant_at = Vector3(INF, INF, INF)            # diagnostyka: ponowny wybór i raport co 5 s
	if force or grid != _distant_grid or vp.distance_to(_distant_at) > MWCoords.CELL_SIZE / 8.0 / MWCoords.UNITS_PER_METER:
		_distant_at = vp
		_distant_grid = grid
		var t1 := Time.get_ticks_msec()
		distant_land.update_view(vp, grid, force)
		if not arg("distant").is_empty():
			var inf := 0
			var near_d := INF
			var hy := Vector2(INF, -INF)
			if cam != null:
				for c in distant_land.get_children():
					var mi := c.get_node_or_null("Mesh") as MeshInstance3D
					if mi == null:
						continue
					var bb := mi.global_transform * mi.get_aabb()
					hy = Vector2(minf(hy.x, bb.position.y), maxf(hy.y, bb.end.y))
					near_d = minf(near_d, bb.get_center().distance_to(vp))
					if cam.is_position_in_frustum(bb.get_center()):
						inf += 1
			print("MWGODOT_DISTANT ", JSON.stringify({"in_frustum": inf, "nearest_center_m": near_d, "chunk_y": str(hy),
				"cam": str(vp), "cam_far": cam.far if cam != null else 0.0}))
			if distant_land.paging != null:
				print("MWGODOT_DISTANT ", JSON.stringify({"objects": distant_land.object_keys().size(), "paging": distant_land.paging.stats}))
			print("MWGODOT_DISTANT ", JSON.stringify({"update_ms": Time.get_ticks_msec() - t1, "force": force,
				"chunks": distant_land.chunk_keys().size(), "pending": distant_land.pending(), "visited": distant_land.stats.visited,
				"view_distance": distant_land.view_distance, "grid": str(grid)}))

## Scene::testExteriorCells / testInteriorCells (TestCells, TestInteriorCells – tylko bez gry): każda komórka po kolei
## wczytana i od razu zwolniona pod ekranem ładowania z etykietą „Testing … (i/N)...”. → liczba komórek
func test_cells(interiors: bool) -> int:
	var keys := []
	for c in db.cell_index():
		if bool(c.get("interior", false)) == interiors:
			keys.append(String(c["key"]))
	var label := L10n.ctx_text("OMWEngine", "TestingInteriorCells" if interiors else "TestingExteriorCells",
		"Testing Interior Cells" if interiors else "Testing Exterior Cells")
	if loading != null:
		loading.loading_on()
		loading.set_progress_range(keys.size())
	var i := 0
	for key in keys:
		i += 1
		if loading != null:
			loading.set_label("%s (%d/%d)..." % [label, i, keys.size()])
		if loaded.has(key):
			continue
		_load(key, false)
		if loaded.has(key):
			events.cell_unloaded.emit(key)
			loaded[key].free()
			loaded.erase(key)
			if navmesh != null:
				navmesh.clear_cell(key)
		if loading != null:
			loading.increase_progress()
	if loading != null:
		loading.loading_off()
	return keys.size()

const LoadProf := preload("res://scripts/mw/mw_load_prof.gd")

var respawn = null                   # mw_respawn.gd – CellStore::respawn
var _no_respawn := false             # wczytywanie zapisu: Scene::loadCell z respawn = false (changeEvent)

var cell_ahead = null                  # mw_cell_ahead.gd – sąsiednie komórki budowane przed przekroczeniem granicy
var _stream_batch := false             # przejście z gotowymi komórkami rozłożone na klatki

## Znaczniki wyświetlania jednej referencji (jak dla całej komórki w _load).
func mark_ref(n: Node, key: String) -> void:
	SmallFeatureCull.tag(n, _sfc_factor())
	preload("res://scripts/mw/mw_water_reflection.gd").mark_submerged(n, cell_water_m(key))

func _load(key: String, do_respawn := true) -> void:
	loaded_ever[key] = true
	if do_respawn and not _no_respawn:
		if respawn == null:
			respawn = preload("res://scripts/mw/mw_respawn.gd").new()
			respawn.main = self
		respawn.enter_cell(key)
	var from_ahead: bool = cell_ahead != null and cell_ahead.is_ready(key)
	if script_host != null:
		script_host.dirty = true
	if builder.actors != null:
		builder.actors.torches = use_torches(key)
	var tp := Time.get_ticks_usec()
	var n: Node3D = cell_ahead.take(key) if from_ahead else null
	if n == null:
		if cell_ahead != null:
			cell_ahead.drop(key)
		n = builder.build_cell(key)
	LoadProf.add("load.build_cell", Time.get_ticks_usec() - tp)
	if n:
		tp = Time.get_ticks_usec()
		add_child(n)
		loaded[key] = n
		LoadProf.add("load.enter_tree", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
		if from_ahead:
			cell_ahead.queue_marks(key, n)     # te same znaczniki rozłożone na kilka klatek
		else:
			SmallFeatureCull.tag(n.get_node_or_null("Refs"), _sfc_factor())   # [Camera] small feature culling
		# ClipCullNode: statyczne całkiem pod wodą poza kamerą odbicia
		if not from_ahead:
			preload("res://scripts/mw/mw_water_reflection.gd").mark_submerged(n.get_node_or_null("Refs"), cell_water_m(key))
		LoadProf.add("load.cull_marks", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
		if navmesh != null:
			navmesh.bake_cell(key, n)          # siatka nawigacji AI (DetourNavigator) – w tle
		LoadProf.add("load.navmesh_main", Time.get_ticks_usec() - tp)
		tp = Time.get_ticks_usec()
		if doors != null:
			doors.resume_cell(key)             # Door::insertObject: dokończenie ruchu drzwi
		if not arg("screenshot").is_empty():
			# ujęcia porównawcze: aktorzy zamrożeni w pozycjach z danych – jak MCP zamraża aktorów w OpenMW
			for a in n.get_node("Refs").get_children():
				if a.has_meta("mw_actor"):
					a.set_physics_process(false)
		_data_corpses(n.get_node_or_null("Refs"))
		events.cell_loaded.emit(key)
		_apply_dead_poses()
		LoadProf.add("load.scripts_events", Time.get_ticks_usec() - tp)

## Poziom wody dla gracza (pływanie): komórka zewnętrzna albo wnętrze z wodą (water_height_m z konwertera).
## Etap 10: obszar mapy lokalnej (zewnętrze / wnętrze z NorthMarker), mgła wojny wokół gracza, odwiedzone
## nazwane komórki zewnętrzne (znaczniki mapy świata – WindowManager::changeCell → addVisitedLocation).
func _update_map(delta: float) -> void:
	if local_map == null or player == null or get_tree().paused:
		return
	var want := "ext" if interior.is_empty() else "int:" + interior.to_lower()
	if want != local_map.area:
		var refs: Node = null
		if loaded.has(want):
			refs = loaded[want].get_node_or_null("Refs")
		if want == "ext" or refs != null:
			local_map.set_area(want, refs)
	local_map.tick(delta, player.global_position)
	if interior.is_empty():
		var g := MWCoords.cell_of(player.global_position)
		var vk := "%d,%d" % [g.x, g.y]
		var visited: Dictionary = state.player.get("map_visited", {})
		if not visited.has(vk) and not String(db.get_cell(db.exterior_key(g)).get("name", "")).is_empty():
			visited[vk] = true
			state.player["map_visited"] = visited

## helpers.isInCombat: walka tylko przy włączonym AI (debug.isAIEnabled).
func debug_ai_enabled() -> bool:
	return ai == null or bool(ai.enabled)

## Etap 10: muzyka (walka, gdy któryś aktor w zasięgu walczy), dźwięki otoczenia regionu, pętle pogody,
## dźwięk pod wodą (głowa gracza pod powierzchnią).
func _update_sound_world(delta: float) -> void:
	if audio == null or player == null or get_tree().paused:
		return
	var fighting := false
	if ai != null:
		for n in ai.fighting_now():
			if combat.health(combat.fighter_of(n)) > 0.0:
				fighting = true
				break
	_perf_mark("sound.fighting")
	var dead: bool = combat != null and combat.is_dead(combat.player_fighter())
	if music != null:
		# playlisty prowadzi scripts/omw/music/music.lua, gdy działa (wbudowane skrypty Lua) – bez podwójnej obsługi
		music.lua_playlists = lua_owns("music")
		music.tick(delta, fighting and debug_ai_enabled(), dead)
	_perf_mark("sound.music")
	if anim_sounds != null:
		anim_sounds.tick(delta)
	_perf_mark("sound.anim_sounds")
	var exterior: bool = interior.is_empty() or bool(db.get_cell("int:" + interior.to_lower()).get("behave_like_exterior", false))
	audio.region_tick(delta, envr.regions.get(current_region.to_lower(), {}) if envr != null else {}, exterior)
	audio.cull_tick(delta, audio.listener(self))
	_perf_mark("sound.region")
	var cam := view_camera() as Node3D             # RenderingManager: pod wodą wg pozycji kamery
	var head_y: float = cam.global_position.y if cam != null else player.global_position.y + 1.6
	audio.ambient_tick(envr.wm.result if envr != null and not envr.interior else {}, exterior, head_y < float(player.water_level))
	if envr != null:
		envr.set_underwater(head_y < float(player.water_level))
		envr.set_water(float(player.water_level))
		if builder != null and builder.flora != null and int(builder.flora.stats.instances) > 0:
			envr.set_grass(player.global_position, delta)

func _player_step_sound(left: bool) -> String:
	if anim_sounds == null:
		return "FootBareLeft" if left else "FootBareRight"
	var cam := player.get_node_or_null("Camera3D") as Node3D
	var feet_in_water: bool = player.global_position.y < float(player.water_level)
	return anim_sounds.footstep(player, left, player.swimming, feet_in_water, player.is_on_floor())

func _update_water_level() -> void:
	if player == null or db == null:
		return
	var key := ("int:" + interior.to_lower()) if not interior.is_empty() else db.exterior_key(MWCoords.cell_of(player.global_position))
	player.water_level = cell_water_m(key)

## Poziom wody komórki w metrach Godota (−INF – bez wody): SetWaterLevel/ModWaterLevel (CellStore::setWaterLevel,
## zapisywane ze stanem gry w player.cell_water, jednostki MW), potem dane komórki.
## Komórka bez wody (Cell::hasWater) pozostaje bez wody także po SetWaterLevel (zapamiętany sam poziom).
func cell_water_m(key: String) -> float:
	var c := db.get_cell(key)
	if not c.get("has_water", false):
		return -INF
	var ov: Dictionary = state.player.get("cell_water", {})
	if ov.has(key):
		return float(ov[key]) / MWCoords.UNITS_PER_METER
	return MWCellBuilder.water_height_m(c)

## Nowy poziom wody wnętrza (jednostki MW): stan, płaszczyzna wody i poziom dla pływania gracza i aktorów.
func set_cell_water(key: String, level_mw: float) -> void:
	if not state.player.get("cell_water") is Dictionary:
		state.player["cell_water"] = {}
	state.player.cell_water[key] = level_mw
	var h := level_mw / MWCoords.UNITS_PER_METER
	if loaded.has(key):
		var root: Node = loaded[key]
		var w := root.get_node_or_null("Water") as Node3D
		if w != null:
			w.position.y = h
		var refs: Node = root.get_node_or_null("Refs")
		preload("res://scripts/mw/mw_water_reflection.gd").mark_submerged(refs, h)
		if refs != null and db.get_cell(key).get("has_water", false):
			for n in refs.get_children():
				if n.has_meta("mw_actor") and "water_level" in n:
					n.water_level = h
	_update_water_level()

## Actors::updateEquippedLight: światło w lewej ręce gracza wypala się (czas z rekordu; −1 – bez końca), gdy je widać
## (bez broni dwuręcznej, walki wręcz i magii w gotowości); w wodzie gaśnie – znika (gracz: dźwięk „torch out”), także
## u NPC. Pozostały czas – stan egzemplarza (CellRef::mChargeFloat, „id#c:s”), zapisywany co sekundę i przy zdjęciu.
var _light_used := 0.0

func _update_held_lights(dt: float, npcs: bool) -> void:
	var eq := _equipment()
	var key := str(EQ.SLOT_CARRIED_LEFT)
	if eq.has(key) and player != null:
		var id := String(eq[key].id)
		var it: Dictionary = interaction.inventory.item(id)
		if not it.is_empty() and it.kind == "light" and _left_hand_shown():
			var total := float(it.rec.get("time", -1))
			var gone := false
			if total != -1.0:
				_light_used += dt
				var c: float = interaction.inventory.charge_of(id)
				var left := (c if c >= 0.0 else maxf(total, 0.0)) - _light_used
				if left <= 0.0:
					gone = true
				elif _light_used >= 1.0:
					_light_used = 0.0
					interaction.inventory.change_state("player", {}, id, interaction.inventory.charged_id(id, snappedf(left, 0.01), total))
			if not gone and bool(player.swimming):
				gone = true
				if audio != null:
					audio.play("torch out")
			if gone:
				_light_used = 0.0
				unequip_slot(EQ.SLOT_CARRIED_LEFT)
				interaction.inventory.remove("player", {}, String(interaction.inventory.resolve_id("player", interaction.inventory.contents("player", {}), id)), 1)
				_weight_cache = -1.0
	if not npcs or ai == null or not use_torches():
		return
	for n in ai.actor_nodes():
		if n.get_meta("mw_actor", "") != "npc" or not bool(n.get("swimming")):
			continue
		var f: Dictionary = combat.fighter_of(n)
		var h: Dictionary = combat.equipment(f).get(EQ.SLOT_CARRIED_LEFT, {})
		if not h.is_empty() and h.kind == "light" and not combat.is_dead(f):
			interaction.inventory.remove(String(f.sid), f.rec, String(h.id), 1)
			_on_ref_changed(String(f.sid))

## Animation::updateCarriedLeftVisible: typ broni w gotowości bez flagi TwoHanded (walka wręcz i czar też ją mają).
func _left_hand_shown() -> bool:
	if magic_ready:
		return false
	if not weapon_drawn:
		return true
	var w: Dictionary = combat.weapon(combat.player_fighter())
	return not w.is_empty() and not int(w.rec.get("weapon_type", 0)) in EQ.WEAPON_TWO_HANDED

## World::useTorches: na zewnątrz po zmroku (przed 6:00 i po 20:00 – wschód 6, zachód 18 + 2 h zmierzchu) i przy
## pogodzie z canUseTorches (bez opadów; burza popiołu – tak); we wnętrzach – gdy suma składowych światła
## otoczenia ≤ 201 i spanie nie jest zabronione.
func use_torches(key := "") -> bool:
	var k := key if not key.is_empty() else ("" if interior.is_empty() else "int:" + interior.to_lower())
	if k.begins_with("int:"):
		var c := db.get_cell(k)
		if c.get("behave_like_exterior", false):
			pass
		else:
			var amb: Array = (c.get("ambient", {}) as Dictionary).get("ambient_rgb", [255, 255, 255])
			return (int(c.get("flags", 0)) & 0x04) == 0 and int(amb[0]) + int(amb[1]) + int(amb[2]) <= 201
	var h := float(envr.game_hour)
	return (h < 6.0 or h > 20.0) and bool(envr.wm.result.get("torches", true))       # Weather::mUseTorches (0.52)

## Co sekundę (jak Actors::update): zmiana pory/pogody → NPC biorą albo odkładają pochodnie.
var _torch_timer := 0.0
func _update_torches(delta: float) -> void:
	_left_queue_step()
	_torch_timer += delta
	if combat != null and interaction != null and not get_tree().paused and not player_stats().is_empty():
		_update_held_lights(delta, _torch_timer >= 1.0)
	if _torch_timer < 1.0 or builder == null or builder.actors == null:
		return
	_torch_timer = 0.0
	if envr == null:                    # bez danych świata (_ready kończy się przed utworzeniem środowiska)
		return
	builder.actors.torches = use_torches()
	if ai == null or combat == null:
		return
	# przebudowa wyglądu tylko NPC, któremu zmienia się lewa ręka (wcześniej o świcie i zmierzchu wszyscy naraz, jako nowe
	# węzły – długa klatka i utrata AI), po jednym na klatkę
	var fighting := {}
	for n in ai.actor_nodes():
		var sid := String(n.get_meta("mw_sid", ""))
		if ai.in_combat(n):
			fighting[sid] = true
	builder.actors.fighting = fighting
	for n in ai.actor_nodes():
		if n.get_meta("mw_actor", "") != "npc" or not n.has_meta("mw_left_shown") or _left_queue.has(n):
			continue
		var f: Dictionary = combat.fighter_of(n)
		if combat.is_dead(f):
			continue
		if String(combat.equipment(f).get(EQ.SLOT_CARRIED_LEFT, {}).get("id", "")) != String(n.get_meta("mw_left_shown")):
			_left_queue.append(n)

var _left_queue: Array = []            # NPC do przebudowy wyglądu po zmianie lewej ręki

func _left_queue_step() -> void:
	while not _left_queue.is_empty():
		var n = _left_queue.pop_front()
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		builder.rebuild_npc(n)
		if n.has_meta("mw_weapon_anim"):
			var wa = n.get_meta("mw_weapon_anim")
			ActorVisual.set_weapon_visible(n.get_node_or_null("Model"), wa.state != wa.NONE)
		return

## WindowManager::messageBox (MessageBoxManager::createMessageBox) – komunikat u dołu ekranu.
func _toast(text: String, _seconds := 3.0, static_box := false) -> void:
	if text.is_empty():
		return
	if message_boxes == null:
		message_boxes = preload("res://scripts/mw/mw_message_boxes.gd").new()
		message_boxes.name = "MessageBoxManager"
		message_boxes.main = self
		add_child(message_boxes)
	message_boxes.create(text, static_box)

## WindowManager::staticMessageBox / removeStaticMessageBox.
func static_message_box(text: String) -> void:
	_toast(text, 0.0, true)

func remove_static_message_box() -> void:
	if message_boxes != null:
		message_boxes.remove_static()

func _add_message(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(20, 20)
	var cl := CanvasLayer.new()
	cl.add_child(l)
	add_child(cl)


# --- stan gry: zapis i odczyt (etap 0) ---------------------------------------------------------------

## Katalog zapisów: --saves (launcher podaje go zawsze); bez niego przy --project – <projekt>/saves (testy
## i uruchomienia bez launchera nie piszą do zapisów użytkownika), inaczej user://saves.
func saves_dir() -> String:
	var s := arg("saves")
	if s.is_empty() and not arg("project").is_empty():
		return arg("project").path_join("saves")
	return s if not s.is_empty() else ProjectSettings.globalize_path("user://saves")

## Ścieżka szybkiego zapisu bieżącej postaci (zgodność z dawnymi wywołaniami; F5 używa quick_save()).
func quicksave_path() -> String:
	if saves != null and saves.current != null:
		var q = saves.quick_slot(saves.current, "Quicksave")
		if q != null:
			return String(q.path)
	return saves_dir().path_join("quicksave.mwsave")

## Nagłówek zapisu: profil, lista treści z manifestu konwersji (wtyczki + SHA-256, kolejność ładowania),
## odcisk danych bazowych – do wykrywania niezgodności przy odczycie.
func save_header() -> Dictionary:
	var content := []
	var man = MWWorldDB._read_json(db.wpath("manifest.json"))
	if man is Dictionary:
		for c in man.get("content", []):
			content.append({"name": c.get("name", ""), "sha256": c.get("sha256", "")})
	# SavedGame::mContentFiles: wszystkie wpisy content= (także .omwscripts i builtin.omwscripts)
	var files: Array = content.map(func(c): return String(c.name))
	if lua_host != null and lua_host.enabled:
		files = lua_host.lua_call("content.list", [])
	return {"profile": arg("profile", "default"), "character": "", "content": content, "content_files": files,
		"base_fingerprint": JSON.stringify(content).sha256_text(), "world_format": 1,
		"created": Time.get_datetime_string_from_system(), "created_unix": Time.get_unix_time_from_system(), "game": "OpenMWGodot"}

func capture_state() -> void:
	if ai != null:
		ai.store_positions()
	state.time = {"day": envr.day, "hour": envr.game_hour, "weather": envr.weather_state()}
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	var p := MWCoords.godot_to_mw(player.global_position)
	var keep: Dictionary = state.player.duplicate()      # np. poziom gracza (etap 4)
	keep.merge({"interior": interior, "fly": player.fly,
		"mw": {"pos": [p.x, p.y, p.z], "rot": [-(cam.rotation.x if cam else 0.0), 0.0, -player.rotation.y]}}, true)
	if player_camera() != null:
		keep["camera"] = player_camera().save_data()     # REC_CAM_ FIRS + odległość (camera.lua onSave)
	state.player = keep
	if lua_host != null and lua_host.enabled:
		state.lua = lua_host.save_state()

## Zwraca "" albo opis błędu.
func save_game(path: String, profile := {}) -> String:
	if player == null:
		return "the game is not running"
	capture_state()
	var header := save_header()
	state.stat_ids = StatIds.current(builder.actors.records_index())    # atrybuty i umiejętności z modów
	if profile.is_empty():
		profile = save_profile(path.get_file().get_basename())
	header.merge(profile, true)
	header["character"] = String(header.get("player_name", ""))
	var err := GameStateScript.write_file(path, state.to_dict(header))
	if err != OK:
		return "error %d" % err
	print("MWGODOT_SAVE ", path)
	write_scripts_report()
	events.game_saved.emit(path)
	return ""

## Zwraca listę ostrzeżeń (pusta = zgodny); błąd jako jedyny element "BŁĄD: …". Oryginalny plik zostaje.
func load_game(path: String) -> Array:
	var t_load := Time.get_ticks_usec()
	_no_respawn = true
	_last_bounty = -1                     # WindowManager::clear
	var r := _load_game_impl(path)
	_no_respawn = false
	_clamp_after_long_work(t_load)
	return r

func _load_game_impl(path: String) -> Array:
	custom_markers.version += 1           # WindowManager::clear/readRecord – znaczniki z zapisu
	var raw := GameStateScript.read_file(path)
	if raw.has("error"):
		return ["BŁĄD: " + String(raw["error"])]
	var old_version := int(raw.get("version", 0))
	var m := GameStateScript.migrate(raw)
	if m.has("error"):
		return ["BŁĄD: " + String(m["error"])]
	if m.get("migrated", false):
		GameStateScript.backup_before_migration(path, old_version)
	var d: Dictionary = m["data"]
	var warnings := GameStateScript.compatibility(d.get("header", {}), save_header())
	warnings.append_array(state.from_dict(d))
	for id in StatIds.remap(state, state.stat_ids, builder.actors.records_index()):
		warnings.append("missing attribute or skill \"%s\" – its values are kept in the save" % id)
	state.player["chargen_flags"] = {"race": true, "class": true}    # MechanicsManager::playerLoaded
	migrate_window_settings_from_save()
	if scripts != null:
		scripts.inactive.clear()           # ScriptManager::clear przy wczytaniu: wyłączone po błędzie – znowu aktywne
	game_state = "running"
	_death_handled = false
	if player != null:
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.set_physics_process(true)    # _enter_nogame wyłącza fizykę gracza – wczytanie z menu głównego
		player.visible = true
	if mw_hud != null:
		mw_hud.visible = true
		mw_hud.clear_enemy()                   # WindowManager::clear → HUD::clear
	time_played = float((d.get("header", {}) as Dictionary).get("time_played", 0.0))
	last_savegame = path
	_apply_state()
	if lua_host != null and lua_host.enabled:
		_created_exteriors.clear()          # nowy WorldModel po wczytaniu
		lua_host.load_state(state.lua)
		if interior == "":
			_update_streaming(true)         # StateManager::loadGame → changeToCell po stanie Lua: onNewExterior
	print("MWGODOT_LOAD ", path, " ostrzeżenia=", warnings.size())
	events.game_loaded.emit(path, warnings)
	return warnings

func _apply_state() -> void:
	if cell_ahead != null:
		cell_ahead.clear()
	builder.actors.dynamic = state.created         # rekordy utworzone w grze (etap 7d) – nowy słownik po wczytaniu
	db.created = state.created
	if character != null and (state.player.get("character", {}) as Dictionary).is_empty():
		state.player["character"] = character.build(default_choice())     # zapis sprzed etapu 4
	envr.day = int(state.time.get("day", 0))
	envr.moon_red = false                 # RenderingManager::clear → setMoonColour(false)
	envr.game_hour = float(state.time.get("hour", 9.0))
	envr.apply()
	var pl: Dictionary = state.player
	var mw: Dictionary = pl.get("mw", {})
	var pos: Array = mw.get("pos", [])
	var rot: Array = mw.get("rot", [0, 0, 0])
	for key in loaded.keys():
		events.cell_unloaded.emit(key)
		loaded[key].free()
		if navmesh != null:
			navmesh.clear_cell(key)
	loaded.clear()
	var inter := String(pl.get("interior", ""))
	interior = inter
	if pos.size() == 3:
		player.global_position = MWCoords.mw_to_godot(Vector3(pos[0], pos[1], pos[2]))
	player.rotation.y = -float(rot[2])
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.rotation.x = -float(rot[0])
	if player_body != null:
		player_body.revive()
		player_body.rebuild()
	if player_camera() != null:
		player_camera().load_data(pl.get("camera", {}) if pl.get("camera") is Dictionary else {})
	if look_diag != null:
		look_diag.mark("state")
	player.fly = bool(pl.get("fly", false))
	player.velocity = Vector3.ZERO
	# WeatherManager::readRecord – pogoda z zapisu (region: komórka gracza, we wnętrzu – ostatnia zewnętrzna);
	# bez tego po wczytaniu trwało przejście od pogody poprzedniej sesji
	var reg_at: Vector3 = player.global_position
	var lx: Array = pl.get("last_exterior", [])
	if not inter.is_empty() and lx.size() == 3:
		reg_at = MWCoords.mw_to_godot(Vector3(lx[0], lx[1], lx[2]))
	var reg_id := _str_or(db.get_cell(db.exterior_key(MWCoords.cell_of(reg_at))).get("region")) \
		if inter.is_empty() or lx.size() == 3 else current_region
	var wst = state.time.get("weather", {})
	envr.restore_weather(wst if wst is Dictionary else {}, reg_id)
	if inter.is_empty():
		current_region = reg_id
	if not inter.is_empty():
		var key := "int:" + inter.to_lower()
		_load(key)
		envr.set_interior(db.get_cell(key))
	else:
		envr.set_interior({})
		_update_streaming(true)

## Zmiana referencji w GameState → przebudowa tylko jej węzła w wczytanych komórkach.
func _on_ref_changed(sid: String) -> void:
	_ref_replaced = []
	if script_host != null:
		script_host.dirty = true
	if cell_ahead != null:
		cell_ahead.ref_changed(sid)
	if ai != null:
		ai.invalidate_actors()               # przebudowany węzeł ma to samo miejsce i liczbę dzieci – podpis listy by go nie zauważył
	var dyn: bool = state.dynamic.has(sid)
	# węzeł znany z listy hosta Lua (skrypty modów włączają i wyłączają setki obiektów naraz) – bez przeglądu komórek
	var known: Node = null
	if lua_host != null and lua_host.enabled and not lua_host._dirty:
		var kn = lua_host._nodes.get(sid)
		if is_instance_valid(kn) and kn.get_parent() != null and loaded.has(lua_host._node_cell.get(sid, "")) \
				and kn.get_parent() == loaded[lua_host._node_cell[sid]].get_node_or_null("Refs"):
			known = kn
	for key in loaded if known == null else [lua_host._node_cell[sid]]:
		var refs_node: Node = loaded[key].get_node_or_null("Refs")
		if refs_node == null:
			continue
		for n in (refs_node.get_children() if known == null else [known]):
			if String(n.get_meta("mw_sid", "")) == sid:
				if navmesh != null:
					navmesh.invalidate(String(key))
				if dyn and String((state.dynamic[sid] as Dictionary).get("cell", "")) != String(key):
					n.free()                       # obiekt z gry przeniesiony do innej komórki
					break
				var r := _data_ref(sid, String(key))
				if r.is_empty():
					return
				var nr: Dictionary = state.apply_to_ref(r)
				if magic != null and n.has_meta("mw_actor") and (bool(nr.get("deleted", false)) or bool(nr.get("disabled", false))):
					magic.unload_actor(n)         # MechanicsManager::remove
				var nn := builder.build_ref(nr)
				if nn == null:
					return
				if script_host != null:
					script_host.keep_rotation_order(n, nn, sid)
				refs_node.add_child(nn)
				refs_node.move_child(nn, n.get_index())
				_cell_levels(nn, n)
				n.free()
				if nn.has_meta("mw_actor"):
					_apply_dead_poses()
				_ref_replaced = [sid, nn, String(key)]
				return
	if dyn:
		_on_dynamic_changed(sid)
	else:
		_ref_replaced = [sid, null, ""]          # referencja spoza wczytanych komórek – żaden węzeł się nie zmienił

## Wynik ostatniego _on_ref_changed: [sid, nowy węzeł albo null, komórka] – lista węzłów hosta Lua poprawiana w miejscu
## zamiast pełnego przeglądu wczytanych komórek po każdej zmianie (setEnabled setek obiektów na raz).
var _ref_replaced := []

## Referencja z danych komórki key, utworzona w grze albo przeniesiona do niej z innej komórki (bez stanu gry).
func _data_ref(sid: String, key: String) -> Dictionary:
	if state.dynamic.has(sid):
		return state.dynamic_ref(sid)
	var rs: Array = db.get_cell(key).get("refs", [])
	var ix = _ref_ix.get(key)
	if ix == null or not is_same(ix[0], rs) or ix[2] != rs.size():
		var m := {}
		for i in range(rs.size() - 1, -1, -1):
			m[String(rs[i].get("sid", ""))] = i
		if _ref_ix.size() > 32:
			_ref_ix.clear()
		ix = [rs, m, rs.size()]
		_ref_ix[key] = ix
	var at = ix[1].get(sid)
	if at != null:
		return rs[at]
	var mr = state.refs.get(sid, {}).get("ref")
	if mr is Dictionary:
		var out: Dictionary = (mr as Dictionary).duplicate(true)
		out["sid"] = sid
		return out
	return {}

var _ref_ix := {}                      # klucz komórki → [lista referencji, {sid: numer}, długość] (_data_ref)

## Poziom wody i terenu komórki dla przebudowanego aktora (ustawia je budowa komórki).
func _cell_levels(nn: Node, old: Node) -> void:
	for k in ["water_level", "terrain_height"]:
		if k in nn and k in old:
			nn.set(k, old.get(k))

## World::getTerrainHeightAt: wysokość terenu (y w Godocie) pod punktem świata zewnętrznego; wnętrze albo brak danych – −INF.
func terrain_height_at(p: Vector3) -> float:
	if not interior.is_empty():
		return -INF
	var key: String = db.exterior_key(MWCoords.cell_of(p))
	var c: Dictionary = db.get_cell(key) if not db.find_cell(key).is_empty() else {}
	if c.is_empty():
		return -INF
	var t: Dictionary = db.get_terrain(c["terrain"]) if c.get("terrain") != null else db.default_terrain(MWCoords.cell_of(p))
	if t.is_empty():
		return -INF
	var o: Array = t["origin_godot"]
	return MWTerrain.height_at(t, p - Vector3(o[0], o[1], o[2]))

var _migrate_secs := 0.0

## World::moveObject: aktor, który przeszedł granicę komórki zewnętrznej, należy odtąd do nowej komórki (razem z nią
## się wczytuje i znika); wejście do niewczytanej komórki usuwa go ze sceny, stan zostaje.
func migrate_actors() -> void:
	if not interior.is_empty():
		return
	for key in loaded.keys():
		var refs_node: Node = loaded[key].get_node_or_null("Refs")
		if refs_node == null or not String(key).begins_with("ext:"):
			continue
		for n in refs_node.get_children():
			if not (n is CharacterBody3D) or not n.has_meta("mw_actor") or n.get_meta("mw_disabled", false):
				continue
			var nk: String = db.exterior_key(MWCoords.cell_of((n as Node3D).global_position))
			if nk != String(key):
				_migrate_actor(n, nk)

func _migrate_actor(n: CharacterBody3D, nk: String) -> void:
	var sid := String(n.get_meta("mw_sid", ""))
	if sid.is_empty() or (not loaded.has(nk) and db.find_cell(nk).is_empty()):
		return
	var pos := MWCoords.godot_to_mw(n.global_position)
	var rot := Vector3(0, 0, -n.rotation.y)
	var sc: float = script_host.ref_scale({"sid": sid, "node": n}) if script_host != null else 1.0
	var base: Dictionary = {} if state.refs.get(sid, {}).has("ref") else base_ref(sid)
	state.move_ref(sid, nk, base, pos, rot, sc, base_ref_cell(sid), false)
	if loaded.has(nk) and loaded[nk].get_node_or_null("Refs") != null:
		var dest: Node = loaded[nk].get_node("Refs")
		n.reparent(dest, true)
		var c: Dictionary = db.get_cell(nk)
		if "water_level" in n:
			n.water_level = builder.actor_water_level(nk, c)
		if "terrain_height" in n:
			n.terrain_height = terrain_height_at(n.global_position)
	else:
		n.get_parent().remove_child(n)
		n.queue_free()
	if script_host != null:
		script_host.dirty = true
	if lua_host != null:
		lua_host.set("_dirty", true)

## Raport skryptów (nieobsługiwane i częściowe funkcje, błędy) – w katalogu zapisów, dla MCP i diagnostyki.
func write_scripts_report() -> void:
	if scripts == null:
		return
	var path := saves_dir().path_join("scripts_report.json")
	DirAccess.make_dir_recursive_absolute(saves_dir())
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(scripts.report(), " "))
		f.close()
		DirAccess.rename_absolute(path + ".tmp", path)

## Referencja z danych bazowych (wczytane komórki) – pozycja startowa dla skryptów.
## Pole tekstowe rekordu; null (np. komórka zewnętrzna bez regionu) → „”.
static func _str_or(v) -> String:
	return v if v is String else ""

func base_ref(sid: String) -> Dictionary:
	return _base_ref_hit(sid)[0]

## Klucz komórki z danych, w której jest referencja („” – brak we wczytanych i odwiedzonych przez Lua).
func base_ref_cell(sid: String) -> String:
	return _base_ref_hit(sid)[1]

var loaded_ever := {}          # komórki wczytane w tej grze (CellStore::State_Loaded – Cell.hasBeenLoaded)
var far_cells := {}            # komórki spoza sceny, których obiekty czytał Lua (GCell:getAll – CellStore::load)

var _base_ref_cache := {}      # sid → [referencja, klucz komórki, lista refs] – ostatnie trafienie

func _base_ref_hit(sid: String) -> Array:
	if sid.begins_with("inv|") or sid.begins_with("lua#"):
		return [{}, ""]                        # przedmioty w ekwipunku i obiekty poza komórkami
	if state.dynamic.has(sid):
		return [state.dynamic_ref(sid), String(state.dynamic[sid].get("cell", ""))]      # utworzone w grze
	var ch = _base_ref_cache.get(sid)
	if ch is Array and (loaded.has(ch[1]) or far_cells.has(ch[1])) and is_same(db.get_cell(ch[1]).get("refs"), ch[2]):
		return [ch[0], ch[1]]
	for key in (loaded if far_cells.is_empty() else loaded.keys() + far_cells.keys()):
		var refs: Array = db.get_cell(key).get("refs", [])
		# indeks sid → pierwsza referencja komórki (lista refs komórki nie zmienia się po zbudowaniu w MWWorldDB)
		var e = _base_ref_index.get(key)
		if not (e is Array and is_same(e[0], refs) and int(e[1]) == refs.size()):
			var m := {}
			for r in refs:
				var s := String(r.get("sid", ""))
				if not m.has(s):
					m[s] = r
			e = [refs, refs.size(), m]
			_base_ref_index[key] = e
		var hit = (e[2] as Dictionary).get(sid)
		if hit != null:
			_base_ref_cache[sid] = [hit, String(key), refs]
			return [hit, String(key)]
	return [{}, ""]

var _base_ref_index := {}

## PositionCell: przejście do wnętrza (albo świata zewnętrznego) i ustawienie gracza.
## snap = false – bez stawiania na podłożu (SetAtStart; Position/PositionCell stawiają: adjustPosition(gracz, force)).
func travel_to_cell(cell: String, mw_pos: Vector3, rot_z_deg: float, snap := true) -> void:
	var key := "int:" + cell.to_lower()
	var t := Transform3D(Basis(Vector3.UP, -deg_to_rad(rot_z_deg)), MWCoords.mw_to_godot(mw_pos))
	if db.find_cell(key).is_empty():
		travel({"cell_key": "", "cell_name": "", "transform": t, "no_snap": not snap})
	else:
		# nazwa z rekordu komórki (kompilator zamienia nazwy w argumentach „c” na małe litery jak OpenMW;
		# findCell nie rozróżnia wielkości liter)
		var nm := String(db.find_cell(key).get("name", cell))
		travel({"cell_key": key, "cell_name": nm if not nm.is_empty() else cell, "transform": t, "no_snap": not snap})

## MessageBox ze skryptu: bez przycisków – komunikat; z przyciskami – okno (tryb menu), wybór → GetButtonPressed.
func show_message_box(text: String, buttons: Array, on_button := Callable(), engine := false) -> void:
	if buttons.is_empty():
		_toast(text)
		return
	if message_boxes == null:
		message_boxes = preload("res://scripts/mw/mw_message_boxes.gd").new()
		message_boxes.name = "MessageBoxManager"
		message_boxes.main = self
		add_child(message_boxes)
	var gui_mode: bool = get_tree().paused or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	var box: Control = message_boxes.create_interactive(text, buttons, func(idx: int):
		if not engine:
			scripts.button_pressed = idx
		msgbox = null
		var resume: bool = game_state == "running" and not (main_menu != null and main_menu.is_open())
		if resume:
			gui.update_visible()             # pauza i kursor wg stosu trybów GUI
		if on_button.is_valid():
			on_button.call(idx), gui_mode)
	msgbox = box.get_meta("layer")
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Automatyzacja/testy: naciśnięcie przycisku otwartego MessageBox (jak kliknięcie).
func press_message_button(i: int) -> bool:
	if msgbox == null or not is_instance_valid(msgbox) or not msgbox.visible:
		return false
	var btns: Array = msgbox.find_children("*", "Button", true, false)
	if i >= btns.size():
		return false
	(btns[i] as Button).pressed.emit()
	return true

## Przedmiot położony/podniesiony w świecie (dyn#N) → dodanie albo usunięcie węzła we wczytanej komórce.
func _on_dynamic_changed(sid: String) -> void:
	if ai != null:
		ai.invalidate_actors()
	if cell_ahead != null:
		cell_ahead.ref_changed(sid)
	if script_host != null:
		script_host.dirty = true
	for key in loaded:
		var refs_node: Node = loaded[key].get_node_or_null("Refs")
		if refs_node == null:
			continue
		for n in refs_node.get_children():
			if is_instance_valid(n) and String(n.get_meta("mw_sid", "")) == sid:
				if magic != null and n.has_meta("mw_actor") and not state.dynamic.has(sid):
					magic.unload_actor(n)
				n.free()
		for r in state.dynamic_refs(key):
			if String(r["sid"]) == sid:
				var nn := builder.build_ref(r)
				if nn:
					refs_node.add_child(nn)

## Referencja przeniesiona do innej komórki: węzeł usunięty z komórki źródłowej, zbudowany w docelowej (jeśli wczytana).
func _on_ref_moved(sid: String) -> void:
	if script_host != null:
		script_host.dirty = true
	for key in loaded:
		var refs_node: Node = loaded[key].get_node_or_null("Refs")
		if refs_node == null:
			continue
		for n in refs_node.get_children():
			if String(n.get_meta("mw_sid", "")) == sid:
				n.free()
	var to: String = state.moved_cell(sid)
	if to.is_empty():
		to = base_ref_cell(sid)                    # powrót do komórki z danych
	if not loaded.has(to) or loaded[to].get_node_or_null("Refs") == null:
		return
	var r := _data_ref(sid, to)
	var nn: Node3D = builder.build_ref(state.apply_to_ref(r)) if not r.is_empty() else null
	if nn != null:
		loaded[to].get_node("Refs").add_child(nn)
		if "water_level" in nn and nn.has_meta("mw_actor"):
			nn.water_level = builder.actor_water_level(to, db.get_cell(to))
			nn.terrain_height = terrain_height_at(nn.global_position)

## Przeniesienie referencji świata (nie gracza) do komórki cell_key (MWScript PositionCell, teleport z Lua):
## World::moveObject – ten sam obiekt w nowej komórce. Komórka zewnętrzna wg położenia (8192 jednostek).
func move_ref_to_cell(sid: String, cell_key: String, pos: Vector3, rot: Vector3, scale := 1.0) -> void:
	var key := cell_key
	if key.is_empty() or key.begins_with("ext:"):
		key = "ext:%d,%d" % [int(floor(pos.x / 8192.0)), int(floor(pos.y / 8192.0))]
	var base := base_ref(sid)
	if base.is_empty() and not state.refs.get(sid, {}).has("ref"):
		push_warning("move_ref_to_cell: brak referencji %s" % sid)
		return
	var from := base_ref_cell(sid)                     # komórka z danych, w której stoi referencja
	state.move_ref(sid, key, base, pos, rot, scale, from)

## Menu pauzy (Esc): wróć, szybki zapis/odczyt, wyjście. Szkielet UI etapu 0.
var settings_window = null

func open_settings() -> void:
	if settings_window == null:
		settings_window = preload("res://scripts/mw/mw_settings_window.gd").new()
		settings_window.name = "SettingsWindow"
		settings_window.main = self
		add_child(settings_window)
	settings_window.open()

## Esc w grze (bez otwartych okien): menu główne w trybie gry (OpenMW GM_MainMenu – „Wróć”, zapis, wczytanie…).
func toggle_pause_menu() -> void:
	if main_menu == null:
		return
	if main_menu.is_open():
		if game_state == "running" and not save_dialog.visible and not confirm.is_open():
			close_main_menu()
	else:
		open_main_menu()


# --- start gry, menu główne, zapisy (etap: pełny start gry – OpenMW Engine::go, StateManager, MainMenu) ----------

const SavesScript := preload("res://scripts/mw/mw_saves.gd")
const UIStyle := preload("res://scripts/mw/mw_ui.gd")
const MONTH_GMST := ["sMonthMorningstar", "sMonthSunsdawn", "sMonthFirstseed", "sMonthRainshand", "sMonthSecondseed",
	"sMonthMidyear", "sMonthSunsheight", "sMonthLastseed", "sMonthHeartfire", "sMonthFrostfall", "sMonthSunsdusk",
	"sMonthEveningstar"]

## Stan jak MWBase::StateManager: "nogame" (menu główne bez gry), "running", "ended" (gracz nie żyje).
var game_state := "running"
var video = null                      # mw_video.gd – WindowManager::playVideo
var fader = null                      # mw_fader.gd – ScreenFader (FadeIn/FadeOut/FadeTo)
var loading = null                    # mw_loading_screen.gd – LoadingScreen
var main_menu = null                  # mw_main_menu.gd – MainMenu (także menu pauzy)
var save_dialog = null                # mw_save_dialog.gd – SaveGameDialog
var confirm = null                    # mw_confirm_dialog.gd – ConfirmationDialog
var count_dialog = null               # mw_count_dialog.gd – CountDialog (WindowManager::getCountDialog)

func get_edit_note_dialog():
	if edit_note == null or not is_instance_valid(edit_note):
		edit_note = preload("res://scripts/mw/mw_edit_note.gd").new()
		edit_note.name = "EditNoteDialog"
		edit_note.main = self
		add_child(edit_note)
	return edit_note

func get_count_dialog():
	if count_dialog == null or not is_instance_valid(count_dialog):
		count_dialog = preload("res://scripts/mw/mw_count_dialog.gd").new()
		count_dialog.name = "CountDialog"
		count_dialog.main = self
		add_child(count_dialog)
	return count_dialog
var saves = null                      # mw_saves.gd – CharacterManager
var time_played := 0.0                # StateManager::mTimePlayed (s)
var last_savegame := ""               # StateManager::mLastSavegame
var quit_requested := false
var startup_log: Array = []           # sondy/testy: kolejność kroków startu

func _data_roots() -> Array:
	var r := [data_dir]
	for b in MWModelCache.base_roots:
		if String(b) != data_dir:
			r.append(String(b))
	return r

func _setup_start_ui() -> void:
	video = preload("res://scripts/mw/mw_video.gd").new()
	video.name = "Video"
	video.main = self
	video.data_roots = _data_roots()
	add_child(video)
	fader = preload("res://scripts/mw/mw_fader.gd").new()
	fader.name = "ScreenFader"
	add_child(fader)
	loading = preload("res://scripts/mw/mw_loading_screen.gd").new()
	loading.name = "LoadingScreen"
	loading.main = self
	loading.data_roots = _data_roots()
	add_child(loading)
	loading.find_splash_screens()
	confirm = preload("res://scripts/mw/mw_confirm_dialog.gd").new()
	confirm.name = "ConfirmationDialog"
	confirm.main = self
	add_child(confirm)
	save_dialog = preload("res://scripts/mw/mw_save_dialog.gd").new()
	save_dialog.name = "SaveGameDialog"
	save_dialog.main = self
	add_child(save_dialog)
	main_menu = preload("res://scripts/mw/mw_main_menu.gd").new()
	main_menu.name = "MainMenu"
	main_menu.main = self
	main_menu.version_text = "OpenMWGodot %s" % String(ProjectSettings.get_setting("application/config/version", ""))
	add_child(main_menu)
	pause_menu = main_menu                 # tryb menu dla skryptów (MenuMode)
	var content := []
	var man = MWWorldDB._read_json(db.wpath("manifest.json"))
	if man is Dictionary:
		content = man.get("content", [])
	saves = SavesScript.new(saves_dir(), SavesScript.first_game_file(content))
	saves.max_quicksaves = int(settings.get("max_quicksaves", 1))
	saves.refresh()
	var lc := _read_saves_character()
	if not lc.is_empty():
		settings["saves_character"] = lc

## Start przez menu główne (OpenMW bez --skip-menu): gra z launchera bez wczytywania zapisu, wskazanego miejsca
## ani wymuszonej nowej gry; --menu=1 wymusza (sondy/testy), --skip-menu=1 pomija.
func menu_start_wanted() -> bool:
	if arg("menu") == "1":
		return true
	if not launched_by_launcher or arg("skip-menu", "0") == "1":
		return false
	return arg("load").is_empty() and arg("cell").is_empty() and arg("pos").is_empty() and arg("newgame").is_empty() \
		and arg("screenshot").is_empty() and arg("autotest-frames", "0") == "0"

## Player::update: wilkołak w pierwszej osobie – pole widzenia General_Werewolf_FOV (overrideFieldOfView, gdy
## różne od 0), inaczej resetFieldOfView (pole widzenia z ustawień).
var _wolf_fov := false

func _update_werewolf_view() -> void:
	var cam := player.get_node_or_null("Camera3D") as Camera3D if player != null else null
	if cam == null:
		return
	var pc = player_camera()
	var fp: bool = pc == null or pc.is_first_person()
	var wf := 0.0
	if fp and bool(player_stats().get("werewolf", false)):
		wf = fallback("General_Werewolf_FOV").to_float()
	if wf != 0.0:
		cam.fov = clampf(wf, 1.0, 179.0)
		_wolf_fov = true
	elif _wolf_fov:
		_wolf_fov = false
		cam.fov = float(arg("fov")) if not arg("fov").is_empty() else float(settings.get("fov", 60))
	_update_werewolf_sounds()

## CharacterController: wilkołak – „WolfEquip*” przy dobyciu (broń/czar), „WolfRun” w pętli przy biegu gracza
## bez dobytej broni (nie skradając się, nie pływając, bez trafienia), „WolfSwing*” zamiast „Weapon Swish”.
var _wolf_drawn := false

func _update_werewolf_sounds() -> void:
	if audio == null or player == null:
		return
	var st := player_stats()
	var wolf := bool(st.get("werewolf", false)) and not bool(st.get("dead", false))
	var drawn := weapon_drawn or magic_ready
	if wolf and drawn and not _wolf_drawn:
		var eq_snd := random_sound("WolfEquip")
		if not eq_snd.is_empty():
			audio.play(eq_snd)
	_wolf_drawn = drawn
	var run: bool = wolf and not drawn and player.move_input.length() > 0.01 and bool(player.want_run) \
			and not bool(player.want_sneak) and not bool(player.swimming) and not bool(st.get("knocked_down", false))
	if run:
		if not audio.is_playing_on("player", "WolfRun"):
			audio.play_on("player", "WolfRun", null, audio.footsteps_volume / maxf(audio.sfx_volume, 0.01), 1.0, true)
	elif audio.is_playing_on("player", "WolfRun"):
		audio.stop_on("player", "WolfRun")

## Store<Sound>::searchRandom: losowy rekord dźwięku o identyfikatorze zaczynającym się od prefiksu.
var _snd_prefix := {}

func random_sound(prefix: String) -> String:
	var key := prefix.to_lower()
	if not _snd_prefix.has(key):
		var ids := []
		var all: Dictionary = builder.actors._all("sound") if builder != null and builder.actors != null else {}
		for id in all:
			if String(id).to_lower().begins_with(key):
				var r = all[id]
				ids.append(String(r.get("id", id)) if r is Dictionary else String(id))
		ids.sort()
		_snd_prefix[key] = ids
	var list: Array = _snd_prefix[key]
	return "" if list.is_empty() else String(list[randi() % list.size()])

## playSwishSound: wilkołak (NPC) – losowy „WolfSwing*”, inaczej „Weapon Swish”.
func swish_sound(f: Dictionary) -> String:
	if f.get("kind", "") != "creature" and not f.is_empty():
		var h: Dictionary = player_stats() if f.kind == "player" else combat._actor_state(f)
		if bool(h.get("werewolf", false)):
			var w := random_sound("WolfSwing")
			if not w.is_empty():
				return w
	return "Weapon Swish"

var lit_lights: Node = null            # MWLitLights – dane świateł dla materiałów MWLit

## Wartość Fallback::Map (world/fallbacks.json gracza, brakujące – domyślne OpenMW).
func fallback(key: String) -> String:
	var fb = UIStyle._fallbacks()
	return String(fb.fb.get(key, "")) if fb != null else ""

func set_scene_visible(on: bool) -> void:
	if player != null:
		var pc = player_camera()
		if pc != null and on:
			pc.make_current()

## Brak gry: świat pusty, gracz i HUD ukryte (MWState::StateManager::State_NoGame).
func _enter_nogame() -> void:
	game_state = "nogame"
	if player != null:
		player.visible = false
		player.set_physics_process(false)
		player.process_mode = Node.PROCESS_MODE_DISABLED
	if mw_hud != null:
		mw_hud.visible = false
	if hud != null:
		hud.visible = false
	get_tree().paused = false            # menu główne bez gry – bez pauzy świata

## Engine::go: logo firmy (Movies_Company_Logo) w trakcie wczytywania danych, potem menu główne, muzyka tytułowa
## (music/special/morrowind title.mp3) i logo Morrowinda (Movies_Morrowind_Logo, bez wyciszania dźwięków).
func _startup_sequence() -> void:
	var logo := fallback("Movies_Company_Logo")
	startup_log.append("company_logo:" + logo)
	if not logo.is_empty():
		await video.play(logo, true)
	open_main_menu()
	startup_log.append("main_menu")
	if music != null:
		music.play_title()
		startup_log.append("title_music:" + String(music.track))
	var mwlogo := fallback("Movies_Morrowind_Logo")
	startup_log.append("morrowind_logo:" + mwlogo)
	if not mwlogo.is_empty():
		await video.play(mwlogo, true, false)

func open_main_menu() -> void:
	if main_menu == null:
		return
	var was_open: bool = main_menu.is_open()
	if not was_open and gui != null:
		gui.main_menu_over(true)
	main_menu.open()
	if game_state != "nogame":
		get_tree().paused = true
	if not was_open and lua_host != null:
		lua_host.on_ui_mode_changed()       # pushGuiMode(GM_MainMenu) → LuaManager::uiModeChanged

func close_main_menu() -> void:
	if main_menu == null:
		return
	var was_open: bool = main_menu.is_open()
	main_menu.close()
	if was_open and gui != null and int(main_menu.base_depth) >= gui.stack.size():
		gui.main_menu_over(false)
	if was_open and lua_host != null:
		lua_host.on_ui_mode_changed()       # popGuiMode(GM_MainMenu)
	if gui != null and not gui.stack.is_empty():
		gui.update_visible()                # zostaje tryb pod menu (kursor i pauza wg niego)
		return
	if game_state == "running" and not (msgbox != null and is_instance_valid(msgbox) and msgbox.visible):
		release_gui_pause()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func settings_window_open() -> bool:
	return settings_window != null and settings_window.visible

func close_settings() -> void:
	if settings_window != null and settings_window.visible:
		settings_window.close()

func request_quit() -> void:
	if quit_requested:
		return
	quit_requested = true
	# dźwięki zatrzymane przed wyjściem: kilka kroków miksowania i przebieg pętli zwalniający odtwarzanie (wyżej)
	if _stop_all_audio():
		await get_tree().create_timer(0.1, true, false, true).timeout
		await get_tree().process_frame
	get_tree().quit(0)

func message_box(text: String) -> void:
	show_message_box(text, ["OK"], Callable(), true)

func message_count() -> int:
	return 1 if msgbox != null and is_instance_valid(msgbox) and msgbox.visible else 0

func month_name(m: int) -> String:
	var id: String = MONTH_GMST[clampi(m, 0, 11)]
	return dialogue.gmst_text(id, id.substr(6)) if dialogue != null else id.substr(6)

## StateManager::quickSave / saveGame warunek: gra trwa, CharGenState −1, WindowManager::isSavingAllowed (bez okien
## poza menu głównym i odpoczynkiem).
func saving_allowed() -> bool:
	if game_state != "running" or scripts == null or scripts.get_global("chargenstate") != -1.0:
		return false
	for w in [item_window, chargen, msgbox, dialogue_window, journal_window, trade_window, get("book_window"),
			get("map_window"), get("repair_window"), get("service_window"), get("alchemy_window"),
			get("enchanting_window"), get("spellcreation_window"), get("recharge_window"), get("levelup_window")]:
		if w != null and is_instance_valid(w) and w.visible and not (w.get("pinned_mode") == true):
			return false
	if menu_mode != null and menu_mode.visible:
		return false
	return true

## StateManager::cleanup – stan gry wyczyszczony przed nową grą / wczytaniem.
func cleanup() -> void:
	loaded_ever.clear()
	for key in loaded.keys():
		events.cell_unloaded.emit(key)
		loaded[key].free()
		if navmesh != null:
			navmesh.clear_cell(key)
	loaded.clear()
	state.from_dict({"format": GameStateScript.FORMAT, "version": GameStateScript.VERSION})
	if ai != null:
		ai.rt.clear()
		ai.graphs.clear()
	if doors != null:
		doors.moving.clear()
	if fader != null:
		fader.clear()
	for w in [item_window, dialogue_window, journal_window, trade_window, get("book_window"),
			get("map_window"), menu_mode, rest_window, get("repair_window"), get("service_window"), get("alchemy_window"),
			get("enchanting_window"), get("spellcreation_window"), get("recharge_window"), get("levelup_window")]:
		if w != null and is_instance_valid(w) and w.visible and w.has_method("close"):
			w.close()
	if msgbox != null and is_instance_valid(msgbox):
		msgbox.queue_free()
		msgbox = null
	if message_boxes != null:
		message_boxes.clear()
	if saves != null:
		saves.current = null
	time_played = 0.0
	last_savegame = ""
	_death_handled = false
	weapon_drawn = false
	magic_ready = false
	interior = ""

## StateManager::newGame: cleanup, skrypty startowe, World::startNewGame (komórka startowa, film
## Movies_New_Game – mw_intro.bik), stan „running”, fadeScreenOut(0) i fadeScreenIn(1).
## Etap 11B: skrypty Lua – konfiguracja z konwersji (world/lua.json: katalogi VFS i pliki .omwscripts modów
## w kolejności ładowania) albo z argumentów testów (--lua-data=a;b, --lua-scripts=x.omwscripts;…, --lua-builtin=1).
## Bez skryptów Lua – bez środowiska (zero kosztu).
## Pauza świata jak DateTimeManager::updateIsPaused: okna gry (tryby GUI) albo znaczniki world.pause(tag) skryptów Lua.
## Miejsca, które zdejmują pauzę okien, zostawiają ją, gdy trwa pauza z Lua.
## Właściciel mechaniki (godot/mwlua/mechanics.json): true – wykonuje ją wbudowany skrypt Lua OpenMW, a kod
## GDScript tej mechaniki nie może jej wykonać drugi raz; false – GDScript (także gdy brak środowiska Lua).
func lua_owns(mechanic: String) -> bool:
	return lua_host != null and lua_host.lua_owns(mechanic)

## Etap 11B, blok A: właściciel sterowania gracza (player_controls) i logiki kamery (camera) – kontroler gracza
## czyta self.controls, kamera portu wykonuje tylko część silnika (MWRender::Camera), a tryby, zoom, podgląd,
## vanity, kołysanie głowy, move360 i ramię prowadzą scripts/omw/camera/*.lua.
func _apply_lua_ownership() -> void:
	if player == null or player.controller == null:
		return
	var pc = player.controller
	var lua_pc: bool = lua_owns("player_controls")
	if pc.get("lua_host") != null or lua_pc:
		pc.lua_host = lua_host if lua_pc else null
	var cam = pc.get("camera")
	if cam != null:
		cam.lua_owned = lua_owns("camera")

## Sterowanie „use” gracza z Lua (updateLuaControls: setAttackingOrSpell(use != NoAttack)): w postawie broni
## początek trzymania (zamach) i puszczenie (cios/strzał), w postawie magii – rzucenie wybranego czaru.
func lua_player_use(attacking: bool) -> void:
	var was := _lua_attacking
	_lua_attacking = attacking
	if player == null or attacking == was:
		return
	mechanic_ran("player_controls", "lua_use")
	if attacking and magic_ready:
		if not _player_cast_animated():
			player_cast()
	elif attacking and weapon_drawn:
		_attack_hold = 0.0
	elif not attacking and _attack_hold >= 0.0:
		if weapon_anim_active():
			_attack_hold = -1.0
		else:
			player_attack()

var _lua_attacking := false

## sid aktora właściciela AnimationPlayera (gracz – „player”).
func _anim_sid(ap: Node) -> String:
	var n := ap
	while n != null and not n.has_meta("mw_sid") and n != player:
		n = n.get_parent()
	if n == player:
		return "player"
	return String(n.get_meta("mw_sid", "")) if n != null else ""

## WorldModel::getOrCreateExterior → LuaManager::exteriorCreated: komórka zewnętrzna spoza danych wchodzi do
## siatki pierwszy raz w tej sesji (wczytanie gry tworzy WorldModel od nowa) – onNewExterior (cellhandlers.lua).
var _created_exteriors := {}

func _lua_new_exterior(g: Vector2i) -> void:
	if _created_exteriors.has(g) or db.exterior_in_data(g) or not lua_host._player_set:
		return                                # World::startNewGame: newGameStarted przed wczytaniem komórek
	_created_exteriors[g] = true
	db.create_exterior(g)
	mechanic_ran("cell_handlers", "lua")
	lua_host.runtime.new_exterior("Esm3ExteriorCell:%d:%d" % [g.x, g.y])

## Warstwy animacji aktora ze skryptami lokalnymi: klucze tekstowe i koniec animacji do Lua
## (CharacterController::handleTextKey → LuaManager::animationTextKey, Animation::animationEnded).
func lua_layers(sid: String, la) -> void:
	if la == null or sid.is_empty():
		return
	var on: bool = lua_host != null and lua_host.enabled and lua_host.runtime.has_local_scripts(lua_host._alias(sid))
	if on and la.lua_sid != lua_host._alias(sid):
		la.lua_sid = lua_host._alias(sid)
		la.lua_host = lua_host
	elif not on and la.lua_sid != "":
		la.lua_sid = ""
		la.lua_host = null

## CharacterController::playBlendedAnimation: z włączonymi animacjami Lua (animationcontroller.lua) odtwarzanie
## idzie przez _onPlayAnimation skryptów aktora (handlery mogą zmienić opcje albo pominąć), inaczej – wprost.
func char_play(sid: String, la, group: String, priority, blend_mask: int, autodisable: bool, speed: float,
		start_key: String, stop_key: String, start_point: float, loops: int, loop_fallback: bool) -> bool:
	if lua_host != null and lua_host.enabled and lua_host.ext.lua_anim_actors.has(sid):
		var pr = priority if priority is Array else [int(priority), int(priority), int(priority), int(priority)]
		var opts := {"priority": pr, "blendMask": blend_mask, "autoDisable": autodisable, "speed": speed,
			"startKey": start_key, "stopKey": stop_key, "startPoint": start_point, "loops": loops, "forceLoop": loop_fallback}
		mechanic_ran("animation", "lua")
		if lua_host.runtime.play_animation(lua_host._alias(sid), group, opts):
			return la.has_state(group)
	mechanic_ran("animation", "gdscript")
	return la.play(group, priority, blend_mask, autodisable, speed, start_key, stop_key, start_point, loops, loop_fallback)

## Actors::updateLuaControls dla NPC/stworzenia: controls.use → setAttackingOrSpell. Postawa broni – zamach trwa,
## dopóki skrypt trzyma „use” (puszczenie = cios z siłą z czasu zamachu), typ z controls.use (getDesiredAttackType)
## albo losowy; cel – getHitContact w chwili zamachu (aktor przed napastnikiem w zasięgu broni). Postawa magii –
## rzucenie wybranego czaru (ActionSpell).
func npc_lua_use(n: Node, attacking: bool, attack_type: String) -> void:
	mechanic_ran("npc_controls", "lua_use")
	if not attacking:
		n.set_meta("mw_attack", false)          # AttackWindUp → AttackRelease
		if n.has_meta("mw_lua_attack_t0"):
			# bez animacji broni (szkielet bez grup): cios od razu, siła z czasu trzymania jak u gracza
			var held := (Time.get_ticks_msec() - int(n.get_meta("mw_lua_attack_t0"))) / 1000.0
			n.remove_meta("mw_lua_attack_t0")
			var at := ["chop", "slash", "thrust"].find(String(n.get_meta("mw_attack_type", "chop")))
			_npc_weapon_hit(n, clampf(held / ATTACK_WINDUP_SECONDS, 0.0, 1.0), at)
		return
	var f: Dictionary = combat.fighter_of(n)
	if f.is_empty() or ai == null:
		return
	var ds: int = ai.draw_state(n)
	if ds == 1:
		var w: Dictionary = combat.weapon(f)
		var wt := int(w.rec.get("weapon_type", -3)) if not w.is_empty() else -3
		if npc_weapon_anim(n, wt) == null:
			n.set_meta("mw_lua_attack_t0", Time.get_ticks_msec())
		n.set_meta("mw_attack", true)
		n.set_meta("mw_attack_strength", 2.0)  # bez automatycznego puszczenia (AiCombatStorage) – trzyma skrypt
		n.set_meta("mw_attack_type", attack_type if attack_type in ["chop", "slash", "thrust"] else ["chop", "slash", "thrust"][randi() % 3])
		n.set_meta("mw_attack_target", actor_hit_contact(n, float(combat.reach(f, w))))
	elif ds == 2:
		var sel: String = ai.selected_spell(n)
		if sel.is_empty():
			return
		var tgt = actor_hit_contact(n, float(combat._gmst("fCombatDistance", 128.0)) * 30.0)
		scripted_cast(n, tgt if tgt != null else n, sel)

## getHitContact dla aktora: najbliższy żywy aktor (także gracz) przed nim w zasięgu (kąt fCombatAngleXY).
func actor_hit_contact(n: Node, reach_units: float):
	var nmw := MWCoords.godot_to_mw((n as Node3D).global_position)
	var fwd := -(n as Node3D).global_transform.basis.z
	var dir := Vector2(fwd.x, -fwd.z).normalized()
	var axy := float(combat._gmst("fCombatAngleXY", 60.0)) / 90.0
	var best = null
	var best_d := INF
	var cands: Array = ai.actor_nodes() if ai != null else []
	cands = cands + [player]
	for c in cands:
		if c == n or c == null or not is_instance_valid(c):
			continue
		var cf: Dictionary = combat.fighter_of(c)
		if cf.is_empty() or combat.is_dead(cf):
			continue
		var cmw := MWCoords.godot_to_mw((c as Node3D).global_position)
		var d := cmw.distance_to(nmw) - 58.0
		if d >= reach_units or d >= best_d:
			continue
		var to := Vector2(cmw.x - nmw.x, cmw.y - nmw.y).normalized()
		if to.dot(dir) <= 0.0 or absf(to.x * dir.y - to.y * dir.x) > axy:
			continue
		best = c
		best_d = d
	return best

## Actor.setStance gracza (apps/openmw/mwlua/types/actor.cpp): 0 brak, 1 broń, 2 magia. Magia tylko z wybranym
## czarem albo przedmiotem; przygotowanie ataku (zamach) przerwane, trwający cios/rzucanie – zmiana pominięta.
func set_player_stance(v: int) -> bool:
	var cur := 2 if magic_ready else (1 if weapon_drawn else 0)
	if v == cur:
		return true
	if v == 2 and selected_magic().is_empty():
		return false
	if _attack_hold >= 0.0 or (weapon_anim != null and weapon_anim.state == WeaponAnim.WINDUP):
		_attack_hold = -1.0                     # isAttackPreparing → setAttackingOrSpell(false)
		_lua_attacking = false
	elif weapon_anim != null and weapon_anim.state in [WeaponAnim.RELEASE, WeaponAnim.ATTACK_END, WeaponAnim.CASTING]:
		return false                            # isAttackingOrSpell – nie da się przerwać
	weapon_drawn = v == 1
	magic_ready = v == 2
	return true

## Licznik wykonań mechanik „replace” po stronie Lua i GDScript (test_mechanics_owner: każda mechanika jedną stroną).
var mechanic_runs := {}

func mechanic_ran(mechanic: String, side: String) -> void:
	var k := mechanic + ":" + side
	mechanic_runs[k] = int(mechanic_runs.get(k, 0)) + 1

func lua_pause_active() -> bool:
	return lua_host != null and not lua_host.paused_tags.is_empty()

func release_gui_pause() -> void:
	get_tree().paused = lua_pause_active()

func _setup_lua() -> void:
	if arg("lua") == "0":                    # --lua=0: pomiar i diagnostyka tego samego profilu bez środowiska Lua
		return
	var cfg = MWWorldDB._read_json(db.wpath("lua.json"))
	var dirs := PackedStringArray()
	var files := PackedStringArray()
	if cfg is Dictionary:
		for d in cfg.get("data_dirs", []):
			dirs.append(String(d))
		for f in cfg.get("omwscripts", []):
			files.append(String(f))
	if not arg("lua-data").is_empty():
		dirs = PackedStringArray(arg("lua-data").split(";", false))
	if not arg("lua-scripts").is_empty():
		files = PackedStringArray(arg("lua-scripts").split(";", false))
	# ConfigurationManager::filterOutNonExistingPaths: katalogi „data=”, których nie ma na dysku, są pomijane z ostrzeżeniem
	# (jeden taki wpis zatrzymywał całe środowisko Lua)
	var present := PackedStringArray()
	for d in dirs:
		if DirAccess.dir_exists_absolute(d):
			present.append(d)
		else:
			push_warning("No such dir: %s" % d)
	dirs = present
	# Jak OpenMW: środowisko Lua z modami zawsze ładuje wbudowane skrypty (builtin.omwscripts) – podział mechanik
	# (mechanics.json) nie zależy wtedy od zestawu modów. --lua-builtin=0 tylko w testach samego rdzenia Lua.
	var builtin_def := "1" if (cfg is Dictionary and bool(cfg.get("builtin", false))) or not files.is_empty() else "0"
	var builtin := arg("lua-builtin", builtin_def) == "1"
	if files.is_empty() and not builtin:
		return
	var LuaHost := preload("res://scripts/mw/mw_lua_host.gd")
	if not LuaHost.available():
		push_warning("Lua scripts requested but the mw_lua extension is not available (tools/build_mw_lua.sh)")
		return
	lua_host = LuaHost.new(self)
	if not lua_host.setup(dirs, files, settings.get("lua", {}), builtin):
		push_error("Lua setup failed: " + "\n".join(lua_host.take_log()))
		lua_host = null
		return
	events.cell_loaded.connect(func(_k): lua_host.mark_dirty())
	events.cell_unloaded.connect(func(_k): lua_host.mark_dirty())
	events.activated.connect(func(sid, _b, actor): lua_host.on_activated(sid, "player" if actor == "player" else actor))
	state.ref_changed.connect(func(s): lua_host.ref_changed(s, _ref_replaced))
	state.ref_moved.connect(func(_s): lua_host.mark_dirty())
	state.dynamic_changed.connect(func(_s): lua_host.mark_dirty())     # przywołańcy, PlaceAtPC, upuszczone przedmioty
	print("MWGODOT_LUA ", JSON.stringify({"scripts": lua_host.runtime.script_count(), "builtin": builtin,
		"version": lua_host.runtime.lua_version()}))

## --seed=N (narzędzia porównawcze, jak --random-seed OpenMW): generatory wszystkich podsystemów z ziarna i nazwy
## podsystemu. Bez argumentu – ziarna losowe. Wywoływane, dopóki podsystemy powstają (nowe obiekty dostają ziarno raz).
var _seeded := {}
var _seed_ticks := 0
func _seed_rngs() -> void:
	var n := arg("seed")
	for p in get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or int(p.type) != TYPE_OBJECT and int(p.type) != TYPE_NIL:
			continue
		var o = get(p.name)
		if not is_instance_valid(o) or not o is Object or o is Node and o == self or _seeded.has(o.get_instance_id()):
			continue
		_seeded[o.get_instance_id()] = true
		for k in ["rng", "wind_rng", "prng"]:
			var r = o.get(k)
			if r is RandomNumberGenerator:
				r.seed = hash("%s|%s|%s" % [n, p.name, k])

## bypass – StateManager::newGame(true): bez tworzenia postaci i filmu, CharGenState = −1 (menu.newGame({bypass = true})).
func new_game(bypass := false) -> void:
	custom_markers.version += 1
	var from_menu := game_state == "nogame"
	cleanup()
	if loading != null:
		loading.loading_on()
		loading.set_label(L10n.text("InitializingData", "Initializing Data..."))
	state.seed = randi()
	_new_player_character()           # gracz istnieje od razu (rekord „player”, Npc::getNpcData)
	game_state = "running"
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.set_physics_process(true)
	player.visible = true
	if mw_hud != null:
		mw_hud.visible = true
		mw_hud.clear_enemy()
	var t := _start_transform()
	player.global_position = t.origin
	player.rotation.y = t.basis.get_euler().y
	if player_body != null:
		player_body.revive()
	if player_camera() != null:
		player_camera().load_data({"first_person": true, "distance": 192.0})    # Camera::reset, nowe skrypty Lua
	if look_diag != null:
		look_diag.mark("state")
	player.velocity = Vector3.ZERO
	_update_streaming(true)
	if bypass:
		if scripts != null:
			scripts.set_global("chargenstate", -1.0)
			scripts.start_new_game()
	elif scripts != null and _scripted_chargen_wanted_menu():
		_start_scripted_chargen()
	else:
		if scripts != null:
			scripts.start_new_game()
		if bool(settings.get("character_creation", true)) and builder.actors.available():
			chargen.open(default_choice())
		else:
			_new_player_character()
	_init_player_items()
	if lua_host != null:
		_created_exteriors.clear()
		lua_host.start_new_game()
		if interior == "":
			_update_streaming(true)
	if loading != null:
		loading.loading_off()
	startup_log.append("new_game" + (" (z menu)" if from_menu else ""))
	var intro := fallback("Movies_New_Game") if not bypass else ""
	startup_log.append("new_game_video:" + intro)
	if not intro.is_empty():
		if music != null:
			music.stop_music()          # bez muzyki tytułowej po filmie nowej gry
		await video.play(intro, true)
	if fader != null:
		fader.fade_screen_out(0)
		fader.fade_screen_in(1)
	release_gui_pause()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _scripted_chargen_wanted_menu() -> bool:
	var mode := String(settings.get("chargen_mode", "morrowind"))
	if arg("newgame") in ["morrowind", "quick"]:
		mode = arg("newgame")
	return mode == "morrowind" and not scripts.script_rec("chargen").is_empty() and not scripts.script_rec("main").is_empty()

## Nazwa komórki do zapisu (World::getCellName: wnętrze, nazwa komórki zewnętrznej albo regionu).
func cell_name_for_save() -> String:
	if not interior.is_empty():
		return loc.plain(Loc.key("CELL", interior, "NAME"), interior) if loc != null else interior
	var c: Dictionary = db.get_cell(db.exterior_key(MWCoords.cell_of(player.global_position)))
	var n := String(c.get("name", ""))
	if not n.is_empty():
		return n
	var reg := _str_or(c.get("region", current_region)).to_lower()
	return String(envr.regions.get(reg, {}).get("name", reg))

## Zrzut do zapisu jak StateManager::writeScreenshot (518×266, JPEG): sama scena, bez interfejsu.
func save_screenshot_b64() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var hidden := []
	for c in get_children():
		if c is CanvasLayer and c.visible:
			c.visible = false
			hidden.append(c)
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	for c in hidden:
		c.visible = true
	if img == null or img.is_empty():
		return ""
	var want := 518.0 / 266.0
	var w := img.get_width()
	var h := img.get_height()
	if float(w) / h > want:
		var nw := int(h * want)
		img = img.get_region(Rect2i((w - nw) / 2, 0, nw, h))
	else:
		var nh := int(w / want)
		img = img.get_region(Rect2i(0, (h - nh) / 2, w, nh))
	img.resize(518, 266, Image.INTERPOLATE_BILINEAR)
	return Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.85))

## ESM::SavedGame: opis slotu w nagłówku zapisu.
func save_profile(description: String) -> Dictionary:
	var st := player_stats()
	var cls_id := String(st.get("class", ""))
	var cls_rec: Dictionary = builder.actors.record("class", cls_id.to_lower()) if not cls_id.is_empty() else {}
	var d: Dictionary = character.derived(st) if character != null and not st.is_empty() else {}
	return {"description": description, "player_name": String(st.get("name", "")),
		"player_level": int(st.get("level", 1)), "player_class_id": cls_id,
		"player_class_name": String(cls_rec.get("name", st.get("class_name", cls_id))),
		"cell_name": cell_name_for_save(),
		"game_time": {"day": int(scripts.get_global("day")) if scripts != null else 1,
			"month": int(scripts.get_global("month")) if scripts != null else 0,
			"year": int(scripts.get_global("year")) if scripts != null else 427,
			"hour": float(envr.game_hour) if envr != null else 9.0},
		"current_day": int(scripts.get_global("dayspassed")) if scripts != null else 0,
		"health": float(st.get("health", 0.0)),
		"max_health": float(d.health.modified) if d.has("health") else 0.0,
		"time_played": time_played, "screenshot": save_screenshot_b64()}

## StateManager::saveGame(description, slot): postać tworzona przy pierwszym zapisie, slot nadpisywany albo nowy.
func save_to_slot(description: String, slot = null) -> String:
	if not saving_allowed():
		message_box(L10n.text("SaveGameDenied", "The game cannot be saved right now."))
		return "saving is not allowed"
	var ch = saves.current
	if ch == null or bool(ch.get("legacy", false)):
		ch = saves.create_character(String(player_stats().get("name", "")))
		saves.current = ch
	var path: String = String(slot.path) if slot != null else saves.new_slot_path(ch, description)
	if loading != null:
		loading.loading_on()
		loading.set_label(L10n.text("SavingInProgress", "Saving..."), true)
	var err := save_game(path, save_profile(description))
	if loading != null:
		loading.loading_off()
	if not err.is_empty():
		show_message_box(L10n.text("SavingFailed", "Failed to save game") + ": " + err, ["OK"], Callable(), true)
		return err
	last_savegame = path
	_write_saves_character(String(ch.dir))
	saves.forget(path)
	saves.refresh()
	var f = saves.find_slot(path)
	if not f.is_empty():
		saves.current = f[0]
	return ""

## StateManager::quickSave(name): opis „Quicksave” (albo „Autosave” przed odpoczynkiem), najstarszy z max
## quicksaves o tym opisie nadpisywany.
func quick_save(name := "Quicksave") -> String:
	if not saving_allowed():
		message_box(L10n.text("SaveGameDenied", "The game cannot be saved right now."))
		return "saving is not allowed"
	return save_to_slot(name, saves.quick_slot(saves.current, name))

## StateManager::quickLoad: najnowszy zapis bieżącej postaci.
func quick_load() -> Array:
	var p: String = saves.latest(saves.current) if saves != null else ""
	if p.is_empty():
		return []
	return load_slot_confirmed(saves.current, p)

## SavedGame::getMissingContentFiles: pliki zawartości z nagłówka zapisu, których nie ma w bieżącej konfiguracji
## (bez rozróżniania wielkości liter; nowe pliki i zmiana kolejności nie są brakami).
func missing_content_files(path: String) -> Array:
	var raw := GameStateScript.read_file(path)
	if raw.has("error"):
		return []
	var cur := {}
	var hd := save_header()
	for c in hd.get("content", []):
		cur[String(c.get("name", "")).to_lower()] = true
	for n in hd.content_files:
		cur[String(n).to_lower()] = true
	var lua_on: bool = lua_host != null and lua_host.enabled
	var out := []
	var h: Dictionary = raw.get("header", {})
	# pliki konwersji (content – z odciskami) i pełna lista SavedGame::mContentFiles (content_files)
	var names: Array = (h.get("content", []) as Array).map(func(c): return String(c.get("name", "")))
	for x in h.get("content_files", []):
		if not names.has(String(x)):
			names.append(String(x))
	for n: String in names:
		if n.to_lower() == "builtin.omwscripts" or (n.to_lower().ends_with(".omwscripts") and not lua_on):
			continue                               # wbudowane skrypty i skrypty przy wyłączonym Lua – nie są brakiem moda
		if not n.is_empty() and not cur.has(n.to_lower()):
			out.append(n)
	return out

## StateManager::loadGame + confirmLoading (OpenMW 0.51): przy brakujących plikach zawartości (np. wyłączony mod)
## – cleanup bieżącej gry, pytanie #{OMWEngine:MissingContentFilesConfirmation} z listą (do 12 nazw) i przyciskami
## Yes / Copy (nazwy do schowka, pytanie ponownie) / No (menu główne bez gry). Bez braków – zwykłe wczytanie.
## Świadoma różnica (zasada 2.4 planu wdrożenia): po „Yes” obiekty brakującego pliku zostają w stanie gry i w
## ponownym zapisie (OpenMW je pomija) – ponowne włączenie moda przywraca ich stan; oryginalny zapis nietknięty.
## Zwraca wynik load_slot albo [] przy oczekiwaniu na odpowiedź.
func load_slot_confirmed(ch, path: String) -> Array:
	var missing := missing_content_files(path)
	if missing.is_empty():
		return load_slot(ch, path)
	for m in missing:
		print("MWGODOT_LOAD Warning: Saved game dependency %s is missing." % m)
	cleanup()
	_enter_nogame()
	_ask_missing_content(ch, path, missing)
	return []

func _ask_missing_content(ch, path: String, missing: Array) -> void:
	var n := missing.size()
	var shown := "\n".join(missing) if n <= 12 else "\n".join(missing.slice(0, 11)) + "\n..."
	var text := L10n.text("MissingContentFilesConfirmation") + L10n.text("MissingContentFilesList", "", {"files": n}) \
			+ shown + L10n.text("MissingContentFilesListCopy", "", {"files": n})
	text = text.replace("\\n", "\n")
	var buttons := [L10n.ctx_text("Interface", "Yes", "Yes"), L10n.ctx_text("Interface", "Copy", "Copy"),
			L10n.ctx_text("Interface", "No", "No")]
	show_message_box(text, buttons, func(i: int):
		if i == 0:
			load_slot(ch, path)
		elif i == 1:
			DisplayServer.clipboard_set("\n".join(missing))
			_ask_missing_content.call_deferred(ch, path, missing)
		else:
			open_main_menu(), true)

## StateManager::loadGame(character, path): ekran ładowania, odczyt; błąd – stan wyczyszczony, menu główne
## i komunikat (printSavegameFormatError); oryginalny plik zostaje bez zmian.
func load_slot(ch, path: String) -> Array:
	if load_diag != null:
		load_diag.begin("load")
	var raw_ok := not GameStateScript.read_file(path).has("error")
	var prev_state := game_state
	if raw_ok:
		# StateManager::loadGame: cleanup() (State_NoGame) przed ScopedLoad – ekran ładowania z tapetą (Splash),
		# nie zamrożona klatka poprzedniej gry; świat poprzedniej gry usuwany pod zasłoną
		cleanup()
		game_state = "nogame"
	if loading != null:
		loading.loading_on()
		loading.set_label(L10n.text("LoadingInProgress", "Loading Save Game"))
	var w := load_game(path)
	if not (not w.is_empty() and String(w[0]).begins_with("BŁĄD")):
		_begin_reveal(false)                 # świat z zapisu odsłaniany po gotowości pierwszej klatki
	if loading != null:
		loading.loading_off()
	if not w.is_empty() and String(w[0]).begins_with("BŁĄD"):
		if prev_state != "nogame" or raw_ok:
			cleanup()
		_enter_nogame()
		open_main_menu()
		show_message_box(L10n.text("LoadingFailed", "Failed to load saved game") + ": " + String(w[0]).substr(6), ["OK"], Callable(), true)
		return w
	var f = saves.find_slot(path) if saves != null else []
	saves.current = f[0] if not f.is_empty() and not bool(f[0].get("legacy", false)) else null
	if saves.current != null:
		_write_saves_character(String(saves.current.dir))
	if not w.is_empty():
		_toast("\n".join(w), 8.0)
	# StateManager::loadGame → WindowManager::updateVisible: po wczytaniu (także z menu głównego bez gry) bez trybów GUI
	# – kursor ukryty i przechwycony, bez pauzy, bez fokusu klawiatury z zamkniętego okna zapisów (wcześniej przy
	# wczytaniu z menu głównego kursor zostawał widoczny do zamknięcia menu pauzy)
	if game_state == "running" and not (main_menu != null and main_menu.is_open()):
		get_viewport().gui_release_focus()
		if gui != null:
			gui.update_visible()
	return w

func delete_save(ch, slot) -> void:
	var p := String(slot.path)
	saves.delete_slot(ch, slot)
	if last_savegame == p:                 # StateManager::deleteGame
		last_savegame = saves.latest(ch) if ch != null and saves.characters.has(ch) else ""

func _saves_character_file() -> String:
	return saves_dir().path_join("character.json")

func _read_saves_character() -> String:
	var p := _saves_character_file()
	if not FileAccess.file_exists(p):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return String(d.get("character", "")) if d is Dictionary else ""

## [Saves] character – ostatnio używana postać (wybierana w oknie wczytywania).
func _write_saves_character(dir: String) -> void:
	settings["saves_character"] = dir
	DirAccess.make_dir_recursive_absolute(saves_dir())
	var p := _saves_character_file()
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"character": dir}))
		f.close()
		DirAccess.rename_absolute(p + ".tmp", p)
