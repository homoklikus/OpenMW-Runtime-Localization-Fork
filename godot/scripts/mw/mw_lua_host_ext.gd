extends RefCounted
## Etap 11B: operacje gospodarza Lua dla pakietów openmw.ui, openmw.input, openmw.ambient, core.sound,
## core.stats / Actor.stats / NPC.stats, openmw.menu oraz l10n (GMST). Wywoływane z MWLuaHost.lua_call.
## Każda operacja odpowiada funkcji silnika OpenMW 0.51, z której korzysta powiązanie (komentarze), i działa na
## stanie gry portu – bez wartości zastępczych: nieobsługiwany przypadek zwraca błąd albo nil jak OpenMW.

const SPECIALIZATIONS := ["combat", "magic", "stealth"]     # ESM::Class::specializationIndexToLuaId
const DYN := ["health", "magicka", "fatigue"]
const MWActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")
const NOPE := {"__nope": true}

# --- tryby GUI ↔ nazwy OpenMW (uibindings.cpp modeToName) ------------------------------------------------
const PORT_TO_MODE := {"inventory": "Interface", "map": "Interface", "container": "Container",
	"companion": "Companion", "journal": "Journal", "scroll": "Scroll", "book": "Book", "alchemy": "Alchemy",
	"repair": "Repair", "dialogue": "Dialogue", "barter": "Barter", "rest": "Rest", "spellbuying": "SpellBuying",
	"travel": "Travel", "spellcreation": "SpellCreation", "enchanting": "Enchanting", "recharge": "Recharge",
	"training": "Training", "merchantrepair": "MerchantRepair", "levelup": "LevelUp", "jail": "Jail",
	"quickkeys": "QuickKeysMenu", "chargenname": "ChargenName", "chargenrace": "ChargenRace", "chargenbirth": "ChargenBirth",
	"chargenclass": "ChargenClass", "chargenclassgenerate": "ChargenClassGenerate", "chargenclasspick": "ChargenClassPick",
	"chargenclasscreate": "ChargenClassCreate", "chargenclassreview": "ChargenClassReview"}
const CHARGEN_STEP := {"ChargenName": "name", "ChargenRace": "race", "ChargenBirth": "birth", "ChargenClass": "class",
	"ChargenClassGenerate": "class_generate", "ChargenClassPick": "class_pick", "ChargenClassCreate": "class_create",
	"ChargenClassReview": "statreview"}
const MODE_TO_PORT := {"Interface": "inventory", "Container": "container", "Companion": "companion",
	"Journal": "journal", "Scroll": "scroll", "Book": "book", "Alchemy": "alchemy", "Repair": "repair",
	"Dialogue": "dialogue", "Barter": "barter", "Rest": "rest", "SpellBuying": "spellbuying", "Travel": "travel",
	"SpellCreation": "spellcreation", "Enchanting": "enchanting", "Recharge": "recharge", "Training": "training",
	"MerchantRepair": "merchantrepair", "LevelUp": "levelup", "Jail": "jail", "QuickKeysMenu": "quickkeys"}
# WindowManager::getAllowedWindowIds (GuiModeState okien; Interface – mapa, ekwipunek, magia, statystyki)
const ALLOWED_WINDOWS := {"Interface": ["Map", "Inventory", "Magic", "Stats"], "Container": ["Container", "Inventory"],
	"Companion": ["Inventory", "Companion"], "Barter": ["Inventory", "Trade"], "Dialogue": ["Dialogue"],
	"Journal": ["Journal"], "Scroll": ["Scroll"], "Book": ["Book"], "Alchemy": ["Alchemy"], "Repair": ["Repair"],
	"Rest": ["WaitDialog"], "SpellBuying": ["SpellBuying"], "Travel": ["Travel"],
	"SpellCreation": ["SpellCreationDialog"], "Enchanting": ["EnchantingDialog"], "Recharge": ["Recharge"],
	"Training": ["Training"], "MerchantRepair": ["MerchantRepair"], "LevelUp": ["LevelUpDialog"],
	"Jail": ["JailScreen"], "QuickKeysMenu": ["QuickKeys"]}
const WINDOW_IDS := ["Alchemy", "Book", "Companion", "Container", "Dialogue", "EnchantingDialog", "Inventory",
	"Journal", "JailScreen", "LevelUpDialog", "Magic", "Map", "MerchantRepair", "QuickKeys", "Recharge", "Repair",
	"Scroll", "SpellBuying", "SpellCreationDialog", "Stats", "Trade", "Training", "Travel", "WaitDialog"]

# --- atrybuty i umiejętności (MWWorld::Store<ESM::Attribute/Skill>::setUp) ---------------------------------
var host                       # MWLuaHost
var main
var disabled_windows := {}     # WindowBase::setDisabledByLua
var hud_visible := true
var loading_mode := false      # chwilowo: GM_Loading na wierzchu stosu (host.loading_screen_modes)
var settings_pages: Array = []
var ui = null                  # MWLuaUI (renderer widżetów)
var lua_ui_modes := false      # wbudowany scripts/omw/ui.lua aktywny: pauza GUI pochodzi z Lua (ui.lua → Pause 'ui')
var mouse_move := Vector2.ZERO
var console_mode := ""
var state_nogame := false      # StateManager::cleanup – stan NoGame w trakcie LuaManager::noGame

func _init(lua_host) -> void:
	host = lua_host
	main = lua_host.main

var content = null              # openmw.content / rekordy w układzie Lua (mw_lua_content.gd)
var postprocessing:             # openmw.postprocessing (mw_postprocessing.gd) – wspólny z panelem F2 (main.post_processor)
	get: return host.main.get("post_processor")
	set(v): host.main.set("post_processor", v)

func call_op(op: String, args: Array) -> Variant:
	var dot := op.find(".")
	var ns := op.substr(0, dot) if dot > 0 else op
	match op:
		"obj.boundingBox": return _bounding_box(String(args[0]))
		"cell.pathgrid": return _cell_pathgrid(String(args[0]))
		"land.heightAt": return _land_height(float(args[0]), float(args[1]))
		"land.textureAt": return _land_texture(float(args[0]), float(args[1]))
		"regions.ids":
			var rg = main.envr.get("regions") if main.get("envr") != null and main.envr != null else null
			var out := []
			if rg is Dictionary:
				for k in rg:
					out.append(String(k).to_lower())
			out.sort()
			return out
		"regions.raw":
			var rg2 = main.envr.get("regions") if main.get("envr") != null and main.envr != null else null
			if not (rg2 is Dictionary):
				return null
			for k in rg2:
				if String(k).to_lower() == String(args[0]).to_lower():
					return rg2[k]
			return null
		"regions.probabilities":
			var wr = _weather_wm()
			var ch: Dictionary = main.envr.region_chances(String(args[0]))
			var pr := {}
			for i in wr.NAMES.size():
				pr[String(wr.INI[i]).to_lower()] = int(ch.get(wr.NAMES[i], 0))
			return pr
		"regions.setProbability":
			var ws = _weather_wm()
			var c2: Dictionary = main.envr.region_chances(String(args[0])).duplicate()
			c2[ws.NAMES[ws.index_of_record(String(args[1]))]] = int(args[2])
			main.envr.mod_region(String(args[0]), c2)
			return null
		"regions.resetProbability":
			var rg3: Dictionary = main.envr.regions.get(String(args[0]).to_lower(), {})
			main.envr.mod_region(String(args[0]), (rg3.get("weather", {}) as Dictionary).duplicate())
			return null
		"spells.list", "spells.add", "spells.remove", "spells.clear", "spells.canUsePower", "spells.selected", "spells.select", "spells.selectedItem", "spells.selectItem", "active.list", "active.byId", "active.isActive", "active.remove", "active.add":
			return _spells_op(op, args)
		"mws.global", "mws.local", "mws.vars", "mws.get", "mws.set", "mws.running", "mws.object", "mws.target", "mws.exists", "mws.start", "mws.stop", "mws.runResult", "mws.runLocal", "mws.pauseLocal", "mws.resumeLocal":
			return _mws_op(op, args)
		"quests.list", "quests.get", "quests.setStage", "quests.setFinished", "quests.addEntry", "journal.entries", "journal.topics":
			return _journal_op(op, args)
		"world.advanceTime":
			# World::advanceTime: ładowanie przedmiotów (czas / skala czasu gry), kalendarz i pogoda; potem fastForwardAi
			if main.envr != null:
				var hrs := float(args[0])
				var tsc: float = main.game_time_scale()
				if main.magic != null and main.has_method("player_stats"):
					main.magic.recharge(main.player_stats(), hrs * 3600.0 / (tsc if tsc != 0.0 else 1.0))
				main.envr.advance(hrs)
				if main.get("ai") != null and main.ai != null:
					main.ai.fast_forward_ai()
			return null
		"dialogue.ids": return _dialogue_ids(String(args[0]))
		"dialogue.get": return _dialogue_get(String(args[0]))
	match ns:
		"weather": return _weather_op(op, args)
		"pp":
			if postprocessing == null:
				postprocessing = preload("res://scripts/mw/mw_postprocessing.gd").new(host.main)
			return postprocessing.call_op(op, args)
		"records", "content":
			if content == null:
				content = preload("res://scripts/mw/mw_lua_content.gd").new(host)
			return content.call_op(op, args)
		"stats": return _stats_op(op, args)
		"actor":
			match op:
				"actor.stat": return _actor_stat(String(args[0]), String(args[1]), args[2], String(args[3]))
				"actor.onHit":
					# Actor._onHit → Class::onHit (obrażenia już po pancerzu i trudności z combat/local.lua)
					var vf: Dictionary = host._fighter(String(args[0]))
					if vf.is_empty():
						return _ext_err("Actor expected")
					var af: Dictionary = host._fighter(String(args[3])) if String(args[3]) != "" else {}
					main.combat.apply_hit(vf, af, args[1] if args[1] is Dictionary else {}, String(args[2]), bool(args[4]))
					return null
				"actor.voiceHit":
					var vh: Dictionary = host._fighter(String(args[0]))
					if not vh.is_empty() and main.combat != null:
						main.combat.voice_hit(vh)
					return null
				"actor.setHitState":
					# CreatureStats::setKnockedDown / setHitRecovery
					var hs: Dictionary = _hit_state(String(args[0]))
					if bool(args[2]):
						hs[String(args[1])] = true
					else:
						hs.erase(String(args[1]))
					return null
				"actor.hitState":
					return bool(_hit_state(String(args[0])).get(String(args[1]), false))
				"actor.setStats":
					_actor_set_stats(String(args[0]), args[1])
					return null
		"player": return _player_op(op, args)
		"core":
			if op == "core.gmstString":
				var v = gmst_value(String(args[0]))
				return v if v is String else null
		"sound", "music": return _sound_op(op, args)
		"input": return _input_op(op, args)
		"ui": return _ui_op(op, args)
		"menu": return _menu_op(op, args)
		"camera": return _camera_op(op, args)
		"anim": return _anim_op(op, args)
		"vfx": return _vfx_op(op, args)
		"item":
			if op in ["item.hasData", "item.data", "item.setData"]:
				return _item_data_op(op, args)
		"lockable":
			if op in ["lockable.lock", "lockable.unlock"]:
				return _lock_op(op, args)
		"ai": return _ai_op(op, args)
		"debug": return _debug_op(op, args)
		"magic": return _magic_op(op, args)
		"actorx": return _actorx_op(op, args)
		"npcx": return _npcx_op(op, args)
		"door":
			if main.doors != null and op in ["door.state", "door.isOpen", "door.isClosed", "door.activateDoor"]:
				var dsid := String(args[0])
				match op:
					"door.state": return main.doors.state_of(dsid)
					"door.isOpen": return main.doors.is_open_idle(dsid)
					"door.isClosed": return main.doors.is_closed_idle(dsid)
					"door.activateDoor":
						main.doors.activate_door(dsid, int(args[1]))
						return null
		"world":
			if op == "world.runStandardActivation":
				run_standard_activation(String(args[0]), String(args[1]))
				return null
			if op == "world.runStandardUse":
				run_standard_use(String(args[0]), String(args[1]), bool(args[2]))
				return null
		"nearby":
			if op in ["nearby.findPath", "nearby.randomPoint", "nearby.navRay", "nearby.nearestNav"]:
				return _nav_op(op, args)
			if op == "nearby.castRenderingRay":
				return cast_rendering_ray(args[0], args[1], (args[2] as Dictionary).values() if args[2] is Dictionary else args[2])
			if op == "nearby.castRay":
				return cast_ray(args[0], args[1], (args[2] as Dictionary).values() if args[2] is Dictionary else args[2], int(args[3]), float(args[4]))
	if op == "actor.agentBounds":
		var an = _actor_node(String(args[0]))
		var nmv = main.get("navmesh")
		var b: Dictionary = nmv.agent_bounds_of(an) if nmv != null else {"shape": 0, "half": MWNavmesh.PATHFIND_HALF}
		var hh: Vector3 = b.half
		return [int(b.shape), [hh.x, hh.y, hh.z]]
	if op == "actor.inProcessingRange":
		var n = _actor_node(String(args[0]))
		if n == null:
			return false
		if n == main.player:
			return true
		return main.player != null and main.ai != null \
			and MWCoords.godot_to_mw((n as Node3D).global_position).distance_to(MWCoords.godot_to_mw(main.player.global_position)) <= main.ai.processing_range()
	return NOPE

# =============================================================================================================
# types.Actor.activeEffects (magicbindings.cpp: ActorActiveEffects) – MagicEffects aktora portu (MWMagic.effects:
# czary, ekwipunek, modifyBase „effect_base”); efekty z argumentem kluczowane „indeks:numer atrybutu/umiejętności”
# =============================================================================================================

const FX_ATTR_IDX := [17, 22, 74, 79, 85]
const FX_SKILL_IDX := [21, 26, 78, 83, 89]

func _fx_key(idx: int, arg) -> String:
	if arg == null:
		return str(idx)
	var names: Array = attribute_ids() if idx in FX_ATTR_IDX else (main.character.skill_names() as Array).map(func(x): return String(x).to_lower())
	var i := names.find(String(arg).to_lower())
	return "%d:%d" % [idx, i] if i >= 0 else ""

func _fx_arg_name(idx: int, i: int) -> Variant:
	if idx in FX_ATTR_IDX:
		return attribute_ids()[i] if i >= 0 and i < attribute_ids().size() else null
	var names: Array = main.character.skill_names()
	return String(names[i]).to_lower() if i >= 0 and i < names.size() else null

func _magic_op(op: String, args: Array) -> Variant:
	var f: Dictionary = host._fighter(String(args[0]))
	if f.is_empty() or main.magic == null:
		return null
	match op:
		"magic.effects":
			var fx: Dictionary = main.magic.effects(f)
			var eb: Dictionary = (main.combat._actor_state(f) if f.kind != "player" else main.player_stats()).get("effect_base", {})
			var out := []
			var keys := fx.keys()
			keys.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
			for k in keys:
				var mag := float(fx[k])
				if mag == 0.0 or not String(k).left(1).is_valid_int():
					continue                       # „b83:14” (część ze zdolności), „_tmp80” – klucze pomocnicze portu
				var parts := String(k).split(":")
				var idx := int(parts[0])
				if parts.size() == 1 and (idx in FX_ATTR_IDX or idx in FX_SKILL_IDX):
					continue                       # suma pomocnicza portu – w OpenMW klucz efektu zawsze ma argument
				var arg = _fx_arg_name(idx, int(parts[1])) if parts.size() > 1 else null
				out.append([idx, arg, mag, float(eb.get(String(k), 0.0))])
			return out
		"magic.effect":
			var key := _fx_key(int(args[1]), args[2])
			if key.is_empty() or (args[2] == null and (int(args[1]) in FX_ATTR_IDX or int(args[1]) in FX_SKILL_IDX)):
				return [0.0, 0.0]
			var eb: Dictionary = (main.combat._actor_state(f) if f.kind != "player" else main.player_stats()).get("effect_base", {})
			return [float(main.magic.effects(f).get(key, 0.0)), float(eb.get(key, 0.0))]
		"magic.purgeEffect":
			main.magic._purge_effect(f, int(args[1]))       # ActiveSpells::purgeEffect (port: wszystkie argumenty)
			return null
		"magic.modifyBase":
			var key := _fx_key(int(args[1]), args[2])
			if key.is_empty():
				return null
			var st: Dictionary = main.combat._actor_state(f) if f.kind != "player" else main.player_stats()
			if not st.get("effect_base") is Dictionary:
				st["effect_base"] = {}
			st.effect_base[key] = float(st.effect_base.get(key, 0.0)) + float(args[3])
			main.magic.sync_dynamic(f)
			return null
	return NOPE

# =============================================================================================================
# types.Actor (actor.cpp): obciążenie, udźwig, złoto handlowe, prędkości, podłoże, pływanie
# =============================================================================================================

func _actorx_op(op: String, args: Array) -> Variant:
	var sid := String(args[0])
	var f: Dictionary = host._fighter(sid)
	var n = _actor_node(sid)
	match op:
		"actorx.encumbrance":
			if sid == "player":
				return float(main.player_weight())
			return float(main.magic.encumbrance(f)) if not f.is_empty() and main.magic != null else 0.0
		"actorx.capacity":
			if sid == "player":
				return float(main.character.capacity(main.player_stats()))
			if f.is_empty():
				return 0.0
			var strength := float(main.combat.attributes(f)[0])
			return strength * (5.0 if f.kind == "creature" else float(main.combat._gmst("fEncumbranceStrMult", 5.0)))
		"actorx.barterGold":
			if sid == "player" or main.get("trade") == null or f.is_empty():
				return 0
			return main.trade.merchant_gold(main.dialogue.make_actor(n)) if n != null else int(f.rec.get("gold", 0))
		"actorx.setBarterGold":
			if n != null and main.get("trade") != null and sid != "player":
				main.trade.set_merchant_gold(main.dialogue.make_actor(n), int(args[1]))
			return null
		"actorx.speed":
			if main.ai == null or n == null and (f.is_empty() or not String(args[1]) in ["walk", "run"]):
				return 0.0
			match String(args[1]):
				"walk": return main.ai.class_speeds(n, f).x
				"run": return main.ai.class_speeds(n, f).y
				_:
					return _current_speed(n)
		"actorx.onGround":
			return n is MWActorBody and (n as MWActorBody).on_floor()
		"actorx.swimming":
			return n != null and bool(n.get("swimming"))
	return NOPE

# =============================================================================================================
# types.NPC (npc.cpp): dyspozycja, frakcje, reputacja, wydalenie, wilkołak – stan dialogów portu
# (frakcje gracza: state.player.character.factions, ranga NPC: state.dialogue.npcs[sid].rank)
# =============================================================================================================

func _npcx_op(op: String, args: Array) -> Variant:
	var sid := String(args[0])
	var dl = main.dialogue
	if op == "npcx.factionExists":
		return host._records() != null and not host._records().record("faction", sid).is_empty()
	var n = _actor_node(sid)
	var a: Dictionary = (dl.make_actor(n) if n != null else _dlg_actor(sid)) if sid != "player" else {}
	match op:
		"npcx.disposition":
			if a.is_empty():
				return 0
			return dl.derived_disposition(a) if String(args[1]) == "derived" else dl.base_disposition(a)
		"npcx.setDisposition":
			if not a.is_empty():
				dl.set_base_disposition(a, int(args[1]) + (dl.base_disposition(a) if bool(args[2]) else 0))
			return null
		"npcx.setFactionRank":
			var fac := String(args[1])
			var ranks := _faction_ranks(fac)
			var v := int(args[2])
			var modify := bool(args[3])
			if sid == "player":
				var pf: Dictionary = dl.player_factions()
				if not pf.has(fac) or int(pf[fac].get("rank", -1)) < 0:
					return "Target actor is not a member of faction \"%s\"" % _faction_display_id(fac)
				if modify:
					dl.set_player_rank(fac, clampi(int(pf[fac].rank) + v, 0, ranks - 1))
				else:
					if v <= 0 or v > ranks:
						return "Requested rank does not exist"
					dl.set_player_rank(fac, v - 1)
				return null
			if a.is_empty() or String(a.rec.get("faction", "")).to_lower() != fac:
				return "Only players can modify ranks in non-primary factions"
			if not modify and (v <= 0 or v > ranks):
				return "Requested rank does not exist"
			var cur: int = dl.faction_rank_of(a)
			dl._npc_state(a)["rank"] = clampi(cur + v, 0, ranks - 1) if modify else v - 1
			return null
		"npcx.joinFaction":
			if sid != "player":
				return "Only player can join factions" if bool(args[2]) else "Only player can leave factions"
			var fac := String(args[1])
			if bool(args[2]):
				dl.join_faction(fac)
			else:
				dl.set_player_rank(fac, -1)
			return null
		"npcx.reputation":
			return dl.faction_reputation(String(args[1])) if sid == "player" else 0
		"npcx.setReputation":
			if sid == "player":
				var fac := String(args[1])
				dl.set_faction_reputation(fac, int(args[2]) + (dl.faction_reputation(fac) if bool(args[3]) else 0))
			return null
		"npcx.expel":
			if sid == "player":
				if bool(args[2]):
					dl.expel(String(args[1]), false)
				else:
					dl.clear_expelled(String(args[1]))
			return null
		"npcx.isExpelled":
			if sid != "player":
				return false
			return bool((dl.player_factions().get(String(args[1]), {}) as Dictionary).get("expelled", false))
		"npcx.setWerewolf":
			var f: Dictionary = host._fighter(sid)
			if not f.is_empty() and main.scripts != null:
				main.scripts.set_werewolf(f, bool(args[1]))
			return null
	return NOPE

## identyfikator frakcji z pisownią z danych (RefId::toDebugString – w cudzysłowie w komunikatach)
func _faction_display_id(fac: String) -> String:
	var r: Dictionary = host._records().record("faction", fac) if host._records() != null else {}
	return String(r.get("id", fac))

## liczba rang frakcji (getValidRanksCount: niepuste nazwy rang)
func _faction_ranks(fac: String) -> int:
	var r: Dictionary = host._records().record("faction", fac) if host._records() != null else {}
	var cnt := 0
	for x in r.get("ranks", []):
		if String(x).is_empty():
			break
		cnt += 1
	return cnt

# =============================================================================================================
# world._runStandardActivationAction (worldbindings.cpp): RefData::activate + Class::activate(obj, actor)->execute
# – wykonywane jako akcja po aktualizacji Lua (addAction w api.lua)
# =============================================================================================================

func run_standard_activation(sid: String, actor: String) -> void:
	host._rebuild_nodes()
	var n = host._nodes.get(sid)
	if n == null or not is_instance_valid(n):
		return
	if actor == "player":
		main.activate_standard(n)
		return
	var a = _actor_node(actor)
	if a == null:
		return
	# RefData::activate: obiekt ze skryptem OnActivate – tylko flaga (skrypt sam decyduje)
	var scr := String(main.db.get_object(String((n as Node).get_meta("mw_base", ""))).get("script", ""))
	if main.scripts != null and not scr.is_empty() and main.scripts.uses(scr, "onactivate"):
		main.mechanic_ran("activation", "default")
		main.scripts.activated[sid] = true
		return
	if main.doors != null and main.doors.node_of(sid) != null:
		main.ai.door_activated_by(a, n)          # Door::activate dla aktora
		return
	push_warning("MWGodot: standard activation of %s by actor %s is not supported by the port (only doors and scripted objects)" % [sid, actor])

## world._runStandardUseAction: gracz – WindowManager::useItem (okno przedmiotów portu: mikstury, składniki,
## księgi, zakładanie…); inny aktor – Class::use → akcja na aktorze (port: nieobsługiwane – ostrzeżenie).
func run_standard_use(sid: String, actor: String, force: bool) -> void:
	var parts := sid.split("|")
	if parts.size() < 3 or parts[0] != "inv":
		push_warning("MWGodot: _runStandardUseAction: %s is not an inventory item" % sid)
		return
	if actor == "player" and parts[1] == "player":
		main.mechanic_ran("item_usage", "default")
		main.menu_mode.use_item("|".join(parts.slice(2)), force)
		return
	push_warning("MWGodot: standard use of %s by actor %s is not supported by the port (only the player)" % [sid, actor])

# =============================================================================================================
# nearby: findPath, findRandomPointAroundCircle, castNavigationRay, findNearestNavMeshPosition (DetourNavigator)
# na siatce portu (MWNavmesh) w przestrzeni świata komórki gracza
# =============================================================================================================

const MWNavmesh := preload("res://scripts/mw/mw_navmesh.gd")

func _nav_layers(flags: int) -> int:
	var l := 0
	if flags & 1:
		l |= MWNavmesh.LAYER_GROUND
	if flags & 2:
		l |= MWNavmesh.LAYER_WATER
	if flags & 4:
		l |= MWNavmesh.LAYER_DOOR
	if flags & 8:
		l |= MWNavmesh.LAYER_PATHGRID
	return l

## Opcje agentBounds (indeks 5) i areaCosts (indeks 6) wywołania nawigacji → mapa zapytania MWNavmesh.query_map.
func _nav_query(nm, key: String, args: Array) -> Dictionary:
	var shape: int = nm.default_shape()
	var half: Vector3 = MWNavmesh.PATHFIND_HALF
	if args.size() > 5 and args[5] is Array:
		var b: Array = args[5]
		if b.size() > 0 and b[0] != null and int(b[0]) >= 0:
			shape = int(b[0])
		if b.size() > 1 and b[1] is Array:
			half = _v(b[1])
	var costs := {}
	if args.size() > 6 and args[6] is Dictionary:
		for k in ["ground", "water", "door", "pathgrid"]:
			if (args[6] as Dictionary).get(k) != null:
				costs[k] = maxf(0.0, float(args[6][k]))
	return nm.query_map(key, shape, half, costs)

func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

## Półwymiary agenta zapytania (agentBounds.halfExtents albo domyślne) w osiach i metrach Godota.
func _nav_half(args: Array) -> Vector3:
	var h: Vector3 = MWNavmesh.PATHFIND_HALF
	if args.size() > 5 and args[5] is Array and (args[5] as Array).size() > 1 and args[5][1] is Array:
		h = _v(args[5][1])
	return Vector3(h.x, h.z, h.y) / MWCoords.UNITS_PER_METER

## Odcinek drogi między punktami siatki: [osiągnięto cel, punkty Godota] – droga z przecięciami krawędzi wielokątów.
func _nav_segment(nm, m: MWNavMap, regions: Array, a: Vector3, b: Vector3, layers: int, costs: PackedFloat32Array) -> Array:
	var pts := m.find_path(a, b, layers, costs)
	if pts.is_empty():
		return [false, []]
	var out: Array = [pts[0]]
	for i in range(1, pts.size()):
		out.append_array(nm.crossings(regions, pts[i - 1], pts[i], layers))
		out.append(pts[i])
	if out.size() == 1:
		out.append(pts[0])
	var e: Vector3 = pts[pts.size() - 1]
	return [Vector2(e.x - b.x, e.z - b.z).length() < 0.1 and absf(e.y - b.y) < 1.0, out]

func _nav_op(op: String, args: Array) -> Variant:
	var nm = main.get("navmesh")
	var key: String = host._player_cell_key()
	var nq: Dictionary = _nav_query(nm, key, args) if nm != null else {"state": "no_navmesh"}
	var ready: bool = String(nq.state) == "ok"
	var qmap: MWNavMap = nq.get("map")
	var qcosts: PackedFloat32Array = nq.get("costs", PackedFloat32Array())
	var layers := _nav_layers(int(args[2]))
	match op:
		"nearby.findPath":
			if String(nq.state) == "pending":
				return [3, []]                                  # siatka granic agenta w budowie – StartPolygonNotFound
			if not ready:
				return [2, []]                                  # NavMeshNotFound
			# findSmoothPath (findsmoothpath.hpp): wielokąty początku, celu i punktów pośrednich w 4 × półwymiarach
			# agenta (cel dodatkowo + tolerancja w jednostkach recast), punkt pośredni nieosiągalny – pomijany,
			# Success – droga kończy się w wielokącie celu, PartialPath – najbliżej, jak się da
			var regions: Array = nq.get("regions", [])
			var poly_half := _nav_half(args) * 4.0
			var tol := float(args[3]) / MWNavmesh.RECAST_SCALE / MWCoords.UNITS_PER_METER
			var sp: Array = nm.nearest_pos(regions, MWCoords.mw_to_godot(_v(args[0])), layers, poly_half)
			if sp.is_empty():
				return [3, []]                                  # StartPolygonNotFound
			var ep: Array = nm.nearest_pos(regions, MWCoords.mw_to_godot(_v(args[1])), layers, poly_half + Vector3.ONE * tol)
			if ep.is_empty():
				return [4, []]                                  # EndPolygonNotFound
			var path: Array = []
			var cur: Vector3 = sp[1]
			for c in args[4]:
				var cp: Array = nm.nearest_pos(regions, MWCoords.mw_to_godot(_v(c)), layers, poly_half)
				if cp.is_empty():
					continue
				var seg := _nav_segment(nm, qmap, regions, cur, cp[1], layers, qcosts)
				if not bool(seg[0]):
					continue
				path.append_array(seg[1] if path.is_empty() else (seg[1] as Array).slice(1))
				cur = cp[1]
			var last := _nav_segment(nm, qmap, regions, cur, ep[1], layers, qcosts)
			path.append_array(last[1] if path.is_empty() else (last[1] as Array).slice(1))
			return [0 if bool(last[0]) else 1, path.map(func(p):
				var q := MWCoords.godot_to_mw(p)
				return [q.x, q.y, q.z])]
		"nearby.nearestNav":
			if not ready:
				return null
			# domyślny obszar: (1 + 2 · CellGridRadius) · rozmiar komórki w każdej osi
			var he: Vector3 = _v(args[1]) if args[1] != null else Vector3.ONE * 24576.0
			var np: Array = nm.nearest_pos(nq.get("regions", []), MWCoords.mw_to_godot(_v(args[0])), layers,
				Vector3(he.x, he.z, he.y) / MWCoords.UNITS_PER_METER)
			if np.is_empty():
				return null
			var qm := MWCoords.godot_to_mw(np[1])
			return [qm.x, qm.y, qm.z]
		"nearby.randomPoint":
			if not ready:
				return null
			var rp = nm.random_point_around(nq.get("regions", []), MWCoords.mw_to_godot(_v(args[0])),
				float(args[1]) / MWCoords.UNITS_PER_METER, layers, _nav_half(args))
			if rp == null:
				return null
			var rq := MWCoords.godot_to_mw(rp)
			return [rq.x, rq.y, rq.z]
		"nearby.navRay":
			# DetourNavigator::raycast: wielokąt startowy w półwymiarach agenta (findNearestPoly), przejście przez
			# wielokąty wzdłuż odcinka (najwyżej 16), wynik – najbliższy punkt ostatniego wielokąta do końca odcinka
			if not ready:
				return null
			var half_g := _nav_half(args)
			var hit = nm.raycast(nq.get("regions", []), MWCoords.mw_to_godot(_v(args[0])), MWCoords.mw_to_godot(_v(args[1])),
				layers, half_g)
			if hit == null:
				return null
			var hm := MWCoords.godot_to_mw(hit)
			return [hm.x, hm.y, hm.z]
	return NOPE

# =============================================================================================================
# nearby.castRay (nearbybindings.cpp → RayCastingInterface::castRay/castSphere, MWPhysics::CollisionType)
# =============================================================================================================

const CT_WORLD := 1
const CT_DOOR := 2
const CT_ACTOR := 4
const CT_HEIGHTMAP := 8
const CT_PROJECTILE := 16
const CT_WATER := 32
const CT_CAMERA := 64
const CT_VISUAL := 128

## Klasa kolizji trafionego ciała portu (warstwy fizyki portu nie rozróżniają klas OpenMW): gracz i NPC/stworzenia –
## Actor, drzwi – Door, teren (węzły Terrain_x_y) – HeightMap, ciała na warstwie kamery/wizualnej – Camera/VisualOnly,
## pozostałe – World. Zwraca [klasa, sid obiektu albo null].
func _ray_class(collider: Object) -> Array:
	if collider is CollisionObject3D:
		var co := collider as CollisionObject3D
		if co.collision_layer & MWCoords.LAYER_CAMERA_ONLY:
			return [CT_CAMERA, null]
		if co.collision_layer & MWCoords.LAYER_VISUAL_ONLY:
			return [CT_VISUAL, null]
	var n: Node = collider as Node
	while n != null:
		if n == main.player:
			return [CT_ACTOR, "player"]
		if n.has_meta("mw_sid"):
			var sid := String(n.get_meta("mw_sid"))
			var t := String(host._type_of(sid))
			if t in ["NPC", "Creature"]:
				return [CT_ACTOR, sid]
			if t == "Door":
				return [CT_DOOR, sid]
			return [CT_WORLD, sid]
		if String(n.name).begins_with("Terrain_"):
			return [CT_HEIGHTMAP, null]
		n = n.get_parent()
	return [CT_WORLD, null]

## Promień (radius 0) albo kula (radius > 0) od from do to (jednostki MW). Ciała klas spoza collision_type
## i obiekty z ignore są pomijane (kolejne zapytanie z wykluczeniem); woda (Water) – płaszczyzna poziomu wody
## bieżącej komórki gracza. Projectile – pociski portu nie są ciałami fizyki, więc nie są trafiane.
## Wynik: null (brak trafienia) albo [true, pozycja, normalna, sid|null].
func cast_ray(from_a: Array, to_a: Array, ignore: Array, collision_type: int, radius: float) -> Variant:
	if main.player == null:
		return null
	var from := MWCoords.mw_to_godot(Vector3(float(from_a[0]), float(from_a[1]), float(from_a[2])))
	var to := MWCoords.mw_to_godot(Vector3(float(to_a[0]), float(to_a[1]), float(to_a[2])))
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var mask := MWCoords.MASK_WORLD
	if collision_type & CT_CAMERA:
		mask |= MWCoords.LAYER_CAMERA_ONLY
	if collision_type & CT_VISUAL:
		mask |= MWCoords.LAYER_VISUAL_ONLY
	var exclude: Array[RID] = []
	host._rebuild_nodes()
	for id in ignore:
		var n = main.player if String(id) == "player" else host._nodes.get(String(id))
		if n is CollisionObject3D:
			exclude.append((n as CollisionObject3D).get_rid())
		elif n is Node:
			for c in (n as Node).find_children("*", "CollisionObject3D", true, false):
				exclude.append((c as CollisionObject3D).get_rid())
	var best: Variant = null
	for _i in 32:
		var hit := {}
		if radius <= 0.0:
			var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
			hit = space.intersect_ray(q)
		else:
			var sph := SphereShape3D.new()
			sph.radius = radius / MWCoords.UNITS_PER_METER
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = sph
			sq.transform = Transform3D(Basis(), from)
			sq.motion = to - from
			sq.collision_mask = mask
			sq.exclude = exclude
			var frac := space.cast_motion(sq)
			if frac.size() == 2 and frac[1] < 1.0:
				sq.transform = Transform3D(Basis(), from + (to - from) * frac[1])
				sq.motion = Vector3.ZERO
				var info := space.get_rest_info(sq)
				if not info.is_empty():
					# RayCastingInterface::castSphere: punkt styku (m_hitPointWorld), nie środek kuli
					hit = {"position": info.point, "normal": info.normal,
						"collider": instance_from_id(int(info.collider_id)), "rid": info.rid}
		if hit.is_empty():
			break
		var cls := _ray_class(hit.collider)
		if int(cls[0]) & collision_type:
			best = [true, hit.position, hit.normal, cls[1]]
			break
		exclude.append(hit.rid)
	if collision_type & CT_WATER and main.player.water_level > -INF:
		var wl := float(main.player.water_level)
		if (from.y - wl) * (to.y - wl) < 0.0:
			var t := (from.y - wl) / (from.y - to.y)
			var wp := from + (to - from) * t
			if best == null or from.distance_to(wp) < from.distance_to(best[1]):
				best = [true, wp, Vector3.UP if from.y > wl else Vector3.DOWN, null]
	if best == null:
		return null
	var p := MWCoords.godot_to_mw(best[1])
	var nrm: Vector3 = best[2]
	nrm = Vector3(nrm.x, -nrm.z, nrm.y)   # osie Godot → MW (jak mw_to_godot bez skali)
	return [true, [p.x, p.y, p.z], [nrm.x, nrm.y, nrm.z], best[3]]

# =============================================================================================================
# nearby.castRenderingRay (World::castRenderingRay → RenderingManager::castRay, LineSegmentIntersector MODEL,
# LIMIT_NEAREST): przecięcie z trójkątami widocznej geometrii wczytanych komórek (obiekty, teren), aktorów
# (siatki ze skórą – wierzchołki w bieżącej pozie szkieletu) i gracza. Maska jak getIntersectionVisitor: bez
# nieba, efektów (mw_vfx), wody, roślinności (groundcover), debugowania. hitObject – obiekt świata węzła.
# =============================================================================================================

var _faces_cache := {}          # RID siatki → PackedVector3Array trójkątów (bez skóry)

func cast_rendering_ray(from_a: Array, to_a: Array, ignore: Array) -> Variant:
	var from := MWCoords.mw_to_godot(Vector3(float(from_a[0]), float(from_a[1]), float(from_a[2])))
	var to := MWCoords.mw_to_godot(Vector3(float(to_a[0]), float(to_a[1]), float(to_a[2])))
	var dir := to - from
	if dir.length_squared() < 1e-12:
		return null
	host._rebuild_nodes()
	var ignored: Array = []
	for id in ignore:
		var n = main.player if String(id) == "player" else host._nodes.get(String(id))
		if n is Node:
			ignored.append(n)
	var roots: Array = []
	for k in main.loaded:
		if main.loaded[k] != null:
			roots.append(main.loaded[k])
	if main.player != null:
		roots.append(main.player)
	if main.get("ai") != null and main.ai != null:
		for n in main.ai.actor_nodes():
			if not roots.has(n) and not roots.any(func(r): return (r as Node).is_ancestor_of(n)):
				roots.append(n)
	var seg_box := AABB(from, Vector3.ZERO).expand(to)
	var best_t := INF
	var best: Array = []
	for r in roots:
		for mi in (r as Node).find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree() or not _render_ray_mask(m):
				continue
			if ignored.any(func(ig): return ig == m or (ig as Node).is_ancestor_of(m)):
				continue
			var wb: AABB = m.global_transform * m.get_aabb()
			if not wb.grow(0.01).intersects(seg_box.grow(0.01)):
				continue
			var hit = _ray_mesh(m, from, dir)
			if hit != null and float(hit[0]) < best_t:
				best_t = float(hit[0])
				best = [m, hit[1]]
	if best.is_empty():
		return null
	var p := MWCoords.godot_to_mw(from + dir * best_t)
	var nrm: Vector3 = best[1]
	if nrm.dot(dir) > 0.0:
		nrm = -nrm
	nrm = Vector3(nrm.x, -nrm.z, nrm.y)
	return [true, [p.x, p.y, p.z], [nrm.x, nrm.y, nrm.z], _render_ray_object(best[0])]

## Maska przecięcia: warstwy wody i roślinności, efekty i węzły pomocnicze pominięte.
func _render_ray_mask(m: MeshInstance3D) -> bool:
	const WR := preload("res://scripts/mw/mw_water_reflection.gd")
	if m.layers & (WR.LAYER_WATER | WR.LAYER_GROUNDCOVER):
		return false
	var n: Node = m
	while n != null and n != main:
		if n.is_in_group("mw_vfx"):
			return false
		n = n.get_parent()
	return true

## Najbliższe przecięcie odcinka from + dir·t (t ∈ [0, 1]) z trójkątami siatki: [t, normalna świata] albo null.
func _ray_mesh(m: MeshInstance3D, from: Vector3, dir: Vector3) -> Variant:
	var tris := _world_triangles(m)
	var best := INF
	var nb := Vector3.ZERO
	var i := 0
	while i + 2 < tris.size():
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		i += 3
		var e1 := b - a
		var e2 := c - a
		var pv := dir.cross(e2)
		var det := e1.dot(pv)
		if absf(det) < 1e-12:
			continue
		var inv := 1.0 / det
		var tv := from - a
		var u := tv.dot(pv) * inv
		if u < 0.0 or u > 1.0:
			continue
		var qv := tv.cross(e1)
		var v := dir.dot(qv) * inv
		if v < 0.0 or u + v > 1.0:
			continue
		var t := e2.dot(qv) * inv
		if t >= 0.0 and t <= 1.0 and t < best:
			best = t
			nb = e1.cross(e2).normalized()
	return [best, nb] if best < INF else null

## Trójkąty siatki w układzie świata; siatka ze skórą – skinning na CPU w bieżącej pozie szkieletu
## (jak przecięcie z RigGeometry po aktualizacji wierzchołków w OSG).
func _world_triangles(m: MeshInstance3D) -> PackedVector3Array:
	var xf := m.global_transform
	var skel: Skeleton3D = m.get_node_or_null(m.skeleton) as Skeleton3D if m.skin != null else null
	var out := PackedVector3Array()
	if skel == null:
		var rid := m.mesh.get_rid()
		var faces: PackedVector3Array = _faces_cache.get(rid, PackedVector3Array())
		if faces.is_empty():
			faces = m.mesh.get_faces()
			_faces_cache[rid] = faces
		out.resize(faces.size())
		for k in faces.size():
			out[k] = xf * faces[k]
		return out
	var skin := m.skin
	var binds := []
	for bi in skin.get_bind_count():
		var bone := skin.get_bind_bone(bi)
		if bone < 0:
			bone = skel.find_bone(skin.get_bind_name(bi))
		var bt := skel.global_transform * (skel.get_bone_global_pose(bone) if bone >= 0 else Transform3D()) * skin.get_bind_pose(bi)
		binds.append(bt)
	for si in m.mesh.get_surface_count():
		var arr := m.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var weights = arr[Mesh.ARRAY_WEIGHTS]
		var idx = arr[Mesh.ARRAY_INDEX]
		var per := 4
		if bones != null and verts.size() > 0 and bones.size() >= verts.size() * 8:
			per = 8
		var sk := PackedVector3Array()
		sk.resize(verts.size())
		for vi in verts.size():
			if bones == null or weights == null or bones.size() < (vi + 1) * per:
				sk[vi] = xf * verts[vi]
				continue
			var acc := Vector3.ZERO
			var wsum := 0.0
			for j in per:
				var w := float(weights[vi * per + j])
				if w <= 0.0:
					continue
				var bidx := int(bones[vi * per + j])
				if bidx < binds.size():
					acc += (binds[bidx] as Transform3D) * verts[vi] * w
					wsum += w
			sk[vi] = acc / wsum if wsum > 0.0 else xf * verts[vi]
		if idx != null and idx.size() > 0:
			for k in idx:
				out.append(sk[k])
		else:
			out.append_array(sk)
	return out

## Obiekt świata przecięcia (getIntersectionResult: PtrHolder na ścieżce węzłów) – sid albo null (teren, statyka
## bez referencji Lua).
func _render_ray_object(m: Node) -> Variant:
	var n: Node = m
	while n != null and n != main:
		if n == main.player:
			return "player"
		if n.has_meta("mw_sid"):
			return String(n.get_meta("mw_sid"))
		if String(n.name).begins_with("Terrain_"):
			return null
		n = n.get_parent()
	return null

# =============================================================================================================
# AI (localscripts.cpp: _isFleeing, _getActiveAiPackage, _iterateAndFilterAiSequence, _startAi*) – MWAi
# =============================================================================================================

const AI_TYPE_NAMES := {"wander": "Wander", "travel": "Travel", "escort": "Escort", "follow": "Follow",
	"activate": "Activate", "combat": "Combat", "pursue": "Pursue", "avoiddoor": "AvoidDoor", "face": "Face",
	"breathe": "Breathe", "cast": "Cast"}

func _actor_node(id: String):
	if id == "player":
		return main.player
	host._rebuild_nodes()
	var n = host._nodes.get(id)
	if n != null and not is_instance_valid(n):           # węzeł przebudowany (skala, wygląd) po ostatnim spisie
		host._dirty = true
		host._rebuild_nodes()
		n = host._nodes.get(id)
	return n if is_instance_valid(n) and n is CharacterBody3D else null

## Cel pakietu jako obiekt Lua: walka/pościg – sid albo „player”; follow/escort/activate – id rekordu (AI_F/AI_E/
## AI_A) → pierwszy aktor z tym rekordem w zasięgu skryptów.
func _ai_target_id(t: String) -> Variant:
	if t.is_empty():
		return null
	if t == "player" or host._nodes.has(t):
		return t
	for sid in host._nodes:
		var n = host._nodes[sid]
		if is_instance_valid(n) and String(n.get_meta("mw_base", "")).to_lower() == t.to_lower():
			return sid
	return null

func _ai_op(op: String, args: Array) -> Variant:
	var n = _actor_node(String(args[0]))
	if n == null or main.ai == null:
		return host._err("Actor expected") if op != "ai.isFleeing" else false
	match op:
		"ai.isFleeing":
			return main.ai.is_fleeing(n)
		"ai.packages":
			var out := []
			for p in main.ai.ai_state(n).packages:
				var t := String(p.get("type", ""))
				var pos = p.get("pos", null)
				var d := {"type": String(AI_TYPE_NAMES.get(t, "Unknown")),
					"sideWithTarget": t in ["follow", "escort"],
					"destPosition": pos if pos is Array else [0.0, 0.0, 0.0],
					"distance": float(p.get("distance", 0)) if t == "wander" else 0.0,
					"duration": float(p.get("duration", 0)) if t in ["wander", "follow", "escort"] else 0.0,
					"isRepeat": bool(p.get("repeat", false))}
				var tid = _ai_target_id(String(p.get("target", "")))
				if tid != null:
					d["target"] = host._alias(String(tid))
				if t == "wander" and p.get("idle") is Array and not (p.idle as Array).is_empty():
					d["idle"] = p.idle
				out.append(d)
			return out
		"ai.filter":
			# AiSequence::erasePackagesIf – pakiety, dla których wywołanie zwróciło false, są usuwane
			var keep: Array = args[1] if args[1] is Array else []
			var st: Dictionary = main.ai.ai_state(n)
			var kept := []
			for i in (st.packages as Array).size():
				if i >= keep.size() or bool(keep[i]):
					kept.append(st.packages[i])
			if kept.size() != (st.packages as Array).size():
				st.packages = kept
				main.ai._rt(n).reset_path()
			return null
		"ai.start":
			var kind := String(args[1])
			var o: Dictionary = args[2] if args[2] is Dictionary else {}
			var cancel := bool(o.get("cancelOther", true))
			var tgt = null
			if o.has("target"):                         # aktor z world.createObject: Lua zna go jako lua#N, port jako dyn#N
				o = o.merged({"target": String(host._resolve_arg(String(o.target)))}, true)
				tgt = _actor_node(String(o.target))
			match kind:
				"combat":
					if tgt == null:
						return host._err("target required")
					# AiSequence::stack(AiCombat) – AiCombat nie anuluje innych pakietów (mShouldCancelPreviousAi)
					main.ai.add_combat(n, String(o.target))
					if main.has_method("on_combat_started"):
						main.on_combat_started(n, tgt)
				"pursue":
					main.ai.stack(n, {"type": "pursue", "target": String(o.target)}, cancel)
				"follow", "escort":
					var rec := "player" if String(o.get("target", "")) == "player" \
						else String(tgt.get_meta("mw_base", "")) if tgt != null else ""
					var dur := float(o.get("duration", 0))
					if kind == "escort":
						dur = ceilf(dur / 3600.0)        # AiEscort: godziny gry
					main.ai.stack(n, {"type": kind, "target": rec, "pos": o.get("dest", [0.0, 0.0, 0.0]), "duration": dur,
						"cell": String(o.get("cell", "")), "repeat": bool(o.get("isRepeat", false))}, cancel)
				"wander":
					var idv = o.get("idle", [])              # pusta tabela Lua przychodzi jako słownik
					var idle: Array = idv if idv is Array else []
					main.ai.stack(n, {"type": "wander", "distance": int(o.get("distance", 0)), "duration": int(o.get("duration", 0)),
						"time_of_day": 0, "idle": idle, "repeat": bool(o.get("isRepeat", false))}, cancel)
				"travel":
					main.ai.stack(n, {"type": "travel", "pos": o.get("dest", [0.0, 0.0, 0.0]), "repeat": bool(o.get("isRepeat", false))}, cancel)
				_:
					return host._err("Unsupported AI Package: " + kind)
			return null
	return NOPE

# =============================================================================================================
# openmw.debug – przełączniki konsoli portu
# =============================================================================================================

var nav_mesh_render_mode := 0    # openmw.debug.setNavMeshRenderMode (Settings::NavMeshRenderMode)
const RENDER_MODES := ["CollisionDebug", "Wireframe", "Pathgrid", "Water", "Scene", "NavMesh", "ActorsPaths", "RecastMesh"]

func _debug_op(op: String, args: Array) -> Variant:
	match op:
		"debug.toggleRenderMode":
			var i := int(args[0])
			if i < 0 or i >= RENDER_MODES.size():
				return host._err("invalid render mode")
			if main.console != null:
				main.console.toggle_render_mode(RENDER_MODES[i])          # RenderingManager::toggleRenderMode
			return null
		"debug.toggle":
			match String(args[0]):
				"god": main.god_mode = not main.god_mode
				"ai": main.ai.enabled = not main.ai.enabled
				"collision": main.toggle_collision()
				"mwscript": main.scripts_enabled = not main.scripts_enabled
			return null
		"debug.takeScreenshot":
			main.take_screenshot.call_deferred()
			return null
		"debug.reloadLua":
			host.reload_requested = true
			return null
		"debug.shaderReload", "debug.shaderHotReload":
			if postprocessing == null:
				postprocessing = preload("res://scripts/mw/mw_postprocessing.gd").new(host.main)
			if op == "debug.shaderReload":
				postprocessing.trigger_reload = true
			else:
				postprocessing.live_reload = bool(args[0])
			return null
		"debug.navMeshMode":
			# RenderingManager::setNavMeshMode: kolor wielokątów trybu NavMesh (AreaType / UpdateFrequency)
			nav_mesh_render_mode = int(args[0])
			if main.get("debug_render") != null:
				main.debug_render.set_nav_mode(nav_mesh_render_mode)
			return null
		"debug.state":
			match String(args[0]):
				"god": return bool(main.god_mode)
				"ai": return main.ai != null and bool(main.ai.enabled)
				"collision": return main.player == null or not bool(main.player.fly)
				"mwscript": return bool(main.scripts_enabled)
	return NOPE

# =============================================================================================================
# GMST po wczytaniu treści (files/data-mw/scripts/omw/esmfallbacks.lua – kontekst LOAD OpenMW 0.51):
# wartości domyślne brakujących GMST oraz wszystkie fallbacki z openmw.cfg (Fallback::Map) w magazynie GMST.
# Port nie ma kontekstu LOAD, więc warstwa jest liczona tutaj z tego samego pliku skryptu.
# =============================================================================================================

var _gmst_defaults = null
var _fallback_gmst = null

func _load_gmst_layers() -> void:
	_gmst_defaults = {}
	_fallback_gmst = {}
	var src := FileAccess.get_file_as_string("res://lua/omw/scripts/omw/esmfallbacks.lua")
	var a := src.find("local function generateDefaultGMSTs()")
	if a >= 0:
		var b := src.find("local store = content.gameSettings.records", a)
		var re := RegEx.create_from_string("^\\s*([A-Za-z0-9_]+)\\s*=\\s*('([^']*)'|\"([^\"]*)\"|(-?[0-9.]+))\\s*,")
		for line in src.substr(a, b - a).split("\n"):
			var m := re.search(line)
			if m == null:
				continue
			var v: Variant
			if m.get_string(5) != "":
				v = float(m.get_string(5)) if m.get_string(5).contains(".") else int(m.get_string(5))
			else:
				v = m.get_string(3) if m.get_string(3) != "" or line.contains("''") else m.get_string(4)
			_gmst_defaults[m.get_string(1).to_lower()] = v
	var fb: Dictionary = preload("res://scripts/mw/mw_ui.gd")._fallbacks().fb
	for k in fb:
		var t := String(fb[k])
		var v: Variant = t
		if t.is_valid_int():
			v = int(t)                                 # Fallback::Map: liczby całkowite, zmiennoprzecinkowe, tekst
		elif t.is_valid_float():
			v = float(t)
		_fallback_gmst[String(k).to_lower()] = v

## core.getGMST: fallback (nadpisuje) → rekord GMST → wartość domyślna esmfallbacks.lua
func gmst_value(id: String) -> Variant:
	var k := id.to_lower()
	if main.has_method("lua_owns") and main.lua_owns("esm_fallbacks"):
		# esmfallbacks.lua (LOAD) zapisało wartości domyślne i [Fallback] jako GMST – tylko magazyn rekordów
		var lr: Dictionary = host._record("gmst", k)
		if lr.is_empty():
			return null
		match String(lr.get("type", "")):
			"float": return float(lr.value)
			"int", "short", "long": return int(lr.value)
		return lr.get("value", "")
	if _gmst_defaults == null:
		_load_gmst_layers()
	if main.has_method("mechanic_ran"):
		main.mechanic_ran("esm_fallbacks", "gdscript")
	if _fallback_gmst.has(k):
		return _fallback_gmst[k]
	var r: Dictionary = host._record("gmst", k)
	if not r.is_empty():
		match String(r.get("type", "")):
			"float": return float(r.value)
			"int", "short", "long": return int(r.value)
		return r.get("value")
	return _gmst_defaults.get(k)

# =============================================================================================================
# statystyki (stats.cpp)
# =============================================================================================================

func _records_index() -> Dictionary:
	var r = host._records()
	return r.records_index() if r != null else {}

func attribute_ids() -> Array:
	return _records_index().get("attributes", [])

func skill_ids() -> Array:
	return _records_index().get("skills", [])

func _gmst_str(id: String) -> String:
	var g: Dictionary = host._record("gmst", id.to_lower())
	return String(g.get("value", "")) if not g.is_empty() else ""

## correctIconPath (VFS).
func _icon(p: String) -> String:
	return host.correct_resource_path(["icons"], p)

func _stats_op(op: String, args: Array) -> Variant:
	match op:
		"stats.attributeIds": return attribute_ids()
		"stats.skillIds": return skill_ids()
		"stats.record":
			var kind := String(args[0])
			var id := String(args[1])
			var by: Dictionary = main.builder.actors.stat_record(kind, id)
			if by.is_empty():
				return null
			if kind == "attribute":
				return {"id": id, "name": by.name, "description": by.description, "icon": _icon(by.icon), "werewolfValue": by.werewolf_value,
					"_shown": by.shown}
			var attrs := attribute_ids()
			var ai := int(by.attribute)
			var o := {"id": id, "_shown": by.shown, "name": by.name, "description": by.description, "werewolfValue": by.werewolf_value,
				"specialization": SPECIALIZATIONS[clampi(int(by.specialization), 0, 2)], "icon": _icon(by.icon),
				"attribute": String(attrs[ai]) if ai >= 0 and ai < attrs.size() else "",
				"skillGain": (by.use_values as Array).map(func(v): return float(v))}
			if by.get("school") is Dictionary:
				var sc := {}
				for k in by.school:
					if not (by.school[k] is String and String(by.school[k]).is_empty() and k != "name"):
						sc[k] = by.school[k]
				o["school"] = sc
			return o
	return NOPE

func _character():
	return main.character

func _actor_stat(sid: String, kind: String, index, prop: String) -> Variant:
	if sid == "player":
		return _player_stat(kind, index, prop)
	return _npc_stat(sid, kind, index, prop)

func _player_stat(kind: String, index, prop: String) -> Variant:
	var st: Dictionary = main.player_stats()
	var ch = _character()
	ch._ensure_progress(st)
	var d: Dictionary = ch.derived(st)
	match kind:
		"level":
			if prop == "current":
				return int(st.get("level", 1))
			return int(st.get("level_progress", 0))
		"skillIncreasesForAttribute":
			var i := attribute_ids().find(String(index))
			return int(st.skill_increases[i]) if i >= 0 else null
		"skillIncreasesForSpecialization":
			var s := SPECIALIZATIONS.find(String(index))
			return int(st.spec_increases[s]) if s >= 0 else null
		"dynamic":
			var k: String = DYN[int(index)]
			var dd: Dictionary = d[k]
			match prop:
				"base": return float(dd.base)
				"current": return float(st.get(k, dd.modified))
				"modifier": return float(dd.modified) - float(dd.base)
		"attribute":
			var i := attribute_ids().find(String(index))
			if i < 0:
				return null
			var base := float(d.base_attributes[i])
			var dmg := _damage(st, "attributes", i)
			match prop:
				"base": return base
				"damage": return dmg
				"modifier": return float(d.attributes[i]) - base + dmg
		"skill":
			var i := skill_ids().find(String(index))
			if i < 0:
				return null
			var base := float(d.base_skills[i])
			var dmg := _damage(st, "skills", i)
			match prop:
				"base": return base
				"damage": return dmg
				"modifier": return float(d.skills[i]) - base + dmg
				"progress": return float(st.skill_progress[i])
		"ai":
			var ai: Dictionary = st.get("ai_settings", {})
			# rekord NPC „player” (AIDT) – w Morrowindzie wszystkie ustawienia poza Alarm: 30
			var pai: Dictionary = main.builder.actors.record("npc", "player").get("ai", {}) if main.get("builder") != null else {}
			return int(ai.get(String(index) + ":" + prop, 0 if prop == "modifier" else pai.get(String(index), 30 if String(index) == "hello" else 0)))
		"reputation":
			return int(st.get("reputation", 0))
	return null

static func _damage(st: Dictionary, key: String, i: int) -> float:
	var a: Array = st.get("magic_damage", {}).get(key, [])
	return float(a[i]) if i < a.size() else 0.0

func _npc_stat(sid: String, kind: String, index, prop: String) -> Variant:
	var rec: Dictionary = host._owner_rec(sid)
	if rec.is_empty():
		return null
	var f: Dictionary = host._fighter(sid)
	var stx = _stats_layer()
	match kind:
		"level":
			# CreatureStats::getLevel (SetLevel, Lua), NpcStats::getLevelProgress
			if f.is_empty():
				return int(rec.get("level", 1)) if prop == "current" else 0
			if prop == "current":
				return stx.get_level(f)
			return int(stx.holder(f).get("level_progress", 0))
		"skillIncreasesForAttribute", "skillIncreasesForSpecialization":
			if f.is_empty():
				return 0
			var arr = stx.holder(f).get("skill_increases" if kind == "skillIncreasesForAttribute" else "spec_increases")
			var ii: int = attribute_ids().find(String(index)) if kind == "skillIncreasesForAttribute" else SPECIALIZATIONS.find(String(index))
			if ii < 0:
				return null
			return int(arr[ii]) if arr is Array and ii < (arr as Array).size() else 0
		"dynamic":
			# CreatureStats::getDynamic: bieżąca ze stanu walki/magii, zmodyfikowana – maksimum portu
			# (MWCombat.max_health/max_fatigue, MWMagic.max_magicka), modyfikator – DynamicStat::setModifier z Lua
			var k := int(index)
			if f.is_empty():
				return float(rec.get(DYN[k], 0)) if prop != "modifier" else 0.0
			match prop:
				"base": return float(stx.dyn_base(f, k))
				"current": return float(stx.dyn_current(f, k))
				"modifier": return float(stx._dyn_modifier(f, k))
			return null
		"attribute", "skill":
			# AttributeValue/SkillValue: podstawa (rekord/autoobliczenie/zapis), modyfikator – efekty wzmocnienia
			# i korekta skryptów (mod_adjust), ubytek – magic_damage; zmodyfikowana = max(0, baza − ubytek + mod.)
			var ids := attribute_ids() if kind == "attribute" else skill_ids()
			var i := ids.find(String(index))
			if i < 0 or f.is_empty() or (kind == "skill" and String(f.get("kind", "")) != "npc"):
				return null
			var key2 := "attributes" if kind == "attribute" else "skills"
			var h: Dictionary = stx.holder(f)
			match prop:
				"base": return float(stx.base_value(f, key2, i))
				"damage":
					var dm: Array = (h.get("magic_damage", {}) as Dictionary).get(key2, []) if h.get("magic_damage") is Dictionary else []
					return float(dm[i]) if i < dm.size() else 0.0
				"modifier":
					var ad: Array = (h.get("mod_adjust", {}) as Dictionary).get(key2, []) if h.get("mod_adjust") is Dictionary else []
					return stx._effect_mod(f, key2, i) + (float(ad[i]) if i < ad.size() else 0.0)
				"progress":
					var pr = h.get("skill_progress")
					return float(pr[i]) if pr is Array and i < (pr as Array).size() else 0.0
			return null
		"ai":
			# AiSetting (CreatureStats::getAiSetting): podstawa – stan rozmów/MWScript (SetFight…) albo rekord,
			# modyfikator – efekty magii (ai_mod), wartość – suma ograniczona od dołu do 0
			var a := _dlg_actor(sid)
			if a.is_empty() or main.get("dialogue") == null or main.dialogue == null:
				var ai: Dictionary = rec.get("ai", {})
				return int(ai.get(String(index), 0)) if prop == "base" else 0
			match prop:
				"base": return main.dialogue.ai_setting(a, String(index), false)
				"modifier":
					var stm = main.state.actors.get(sid, {})
					return int((stm.get("ai_mod", {}) as Dictionary).get(String(index), 0)) if stm is Dictionary else 0
				"modified": return main.dialogue.ai_setting(a, String(index), true, true)
			return 0
		"reputation":
			# NpcStats::getReputation – stan rozmów (MWScript SetReputation) albo rekord
			var ar := _dlg_actor(sid)
			if not ar.is_empty() and main.get("dialogue") != null and main.dialogue != null:
				return int(main.dialogue.reputation_of(ar))
			return int(rec.get("reputation", 0))
	return null

## Actor::getCurrentSpeed: getMaxSpeed × Movement::mSpeedFactor (min(|ruch|, 1)), × 0,75 w ruchu w bok
## (mIsStrafing). getMaxSpeed: 0 dla sparaliżowanego/powalonego/martwego i przeciążonego, lewitacja, pływanie,
## bieg (bez skradania), chód – prędkości aktora portu (MWAI.speeds, swim_speed, levitate_speed).
func _current_speed(n: Node) -> float:
	if n == null or not "move_input" in n:
		return 0.0
	var f: Dictionary = main.combat.fighter_of(n)
	if f.is_empty() or main.combat.is_dead(f) or main.combat.knocked_down(f):
		return 0.0
	if main.magic != null and main.magic.paralyzed(f):
		return 0.0
	var mi: Vector2 = n.move_input
	var factor := minf(mi.length(), 1.0)
	if factor <= 0.0:
		return 0.0
	var mx: float
	if bool(n.get("levitate")):
		mx = float(n.levitate_speed)
	elif bool(n.get("swimming")):
		mx = float(n.swim_speed)
	elif bool(n.get("want_run")) and not bool(n.get("want_sneak")):
		mx = float(n.run_speed)
	else:
		mx = float(n.walk_speed)
	var v := mx * factor
	if absf(mi.x) > absf(mi.y) * 2.0:
		v *= 0.75
	return v * MWCoords.UNITS_PER_METER

## Opis aktora dla MWDialogue (sid, base, rekord) – węzeł w świecie.
func _dlg_actor(sid: String) -> Dictionary:
	if main.get("dialogue") == null or main.dialogue == null:
		return {}
	var n = host._nodes.get(sid)
	if n != null and is_instance_valid(n):
		return main.dialogue.make_actor(n)
	var f: Dictionary = host._fighter(sid)       # aktor spoza wczytanych komórek
	if f.is_empty() or f.kind == "player":
		return {}
	return {"sid": sid, "base": f.base, "node": null, "npc": f.kind == "npc", "rec": f.rec, "script": String(f.rec.get("script", "")).to_lower()}

## Kolejność setterów w apps/openmw/mwlua/stats.cpp (SelfObject::mStatsCache to std::map<CachedStat> porządkowana
## wskaźnikiem settera – w praktyce kolejnością definicji funkcji – potem indeksem i nazwą pola).
const STAT_SETTER_ORDER := {"level:current": 0, "level:progress": 1, "skillIncreasesForAttribute": 1,
	"skillIncreasesForSpecialization": 1, "dynamic": 2, "attribute": 3, "skill": 4, "ai": 5, "reputation": 6}

static func _stat_order(e: Dictionary) -> Array:
	var kind := String(e.get("kind", ""))
	var k := kind + ":" + String(e.get("prop", "")) if kind == "level" else kind
	return [int(STAT_SETTER_ORDER.get(k, 9)), str(e.get("index")), String(e.get("prop", ""))]

## LocalScripts::applyStatsCache – zapisy w kolejności klucza pamięci podręcznej (StatUpdateAction).
func _actor_set_stats(sid: String, entries: Array) -> void:
	entries = entries.duplicate()
	entries.sort_custom(func(a, b): return _stat_order(a) < _stat_order(b))
	if sid == "player":
		var st: Dictionary = main.player_stats()
		_character()._ensure_progress(st)
		for e in entries:
			_set_player_stat(st, String(e.kind), e.get("index"), String(e.prop), e.value)
		if main.has_method("player_stats_changed"):
			main.player_stats_changed()
		return
	var f: Dictionary = host._fighter(sid)
	if f.is_empty():
		return
	var stx = _stats_layer()
	for e in entries:
		_set_npc_stat(f, stx, sid, String(e.kind), e.get("index"), String(e.prop), e.value)

## Warstwa statystyk aktorów (MWScript) – ta sama, z której korzystają Set*/Mod*.
func _stats_layer():
	if _stats_obj == null:
		_stats_obj = preload("res://scripts/mw/mw_actor_stats.gd").new(main)
	return _stats_obj

var _stats_obj = null

## stats.cpp setValue dla NPC/stworzenia (LocalScripts::applyStatsCache).
func _set_npc_stat(f: Dictionary, stx, sid: String, kind: String, index, prop: String, value) -> void:
	var h: Dictionary = stx.holder(f)
	match kind:
		"level":
			if prop == "current":
				stx.set_level(f, int(value))                       # CreatureStats::setLevel
			elif String(f.kind) == "npc":
				h["level_progress"] = int(value)                   # NpcStats::setLevelProgress
		"skillIncreasesForAttribute", "skillIncreasesForSpecialization":
			if String(f.kind) != "npc":
				return
			var attr: bool = kind == "skillIncreasesForAttribute"
			var ii: int = attribute_ids().find(String(index)) if attr else SPECIALIZATIONS.find(String(index))
			if ii < 0:
				return
			var key := "skill_increases" if attr else "spec_increases"
			var n := 8 if attr else 3
			if not h.get(key) is Array or (h[key] as Array).size() != n:
				var z := []
				z.resize(n)
				z.fill(0)
				h[key] = z
			h[key][ii] = int(value)
		"dynamic":
			var k := int(index)
			var v := float(value)
			if prop != "current":
				# bieżąca zapamiętana przed zmianą maksimum (DynamicStat::setBase/setModifier jej nie ruszają)
				var cur0: float = stx.dyn_current(f, k)
				if not h.has(DYN[k]):
					h[DYN[k]] = cur0
			match prop:
				"base":
					stx._set_dyn_base(f, k, v)                     # DynamicStat::setBase – bieżąca bez zmian
				"current":
					match k:                                       # DynamicStat::setCurrent(v, true, true)
						0: stx._set_current(f, 0, v, true, true)   # < 1 – śmierć (setDynamic)
						1:
							if main.magic != null:
								main.magic.set_magicka(f, v)
						2: main.combat.set_fatigue(f, v)
				"modifier":
					if not h.get("lua_dyn_mod") is Dictionary:
						h["lua_dyn_mod"] = {}
					h.lua_dyn_mod[DYN[k]] = v                       # Stat::setModifier – bieżąca bez zmian
					if k > 0:
						h["_max_" + DYN[k]] = stx.dyn_modified(f, k)
		"attribute", "skill":
			var ids := attribute_ids() if kind == "attribute" else skill_ids()
			var i := ids.find(String(index))
			if i < 0 or (kind == "skill" and String(f.kind) != "npc"):
				return
			var key2 := "attributes" if kind == "attribute" else "skills"
			var n2: int = stx._kind_size(key2)
			var v2 := float(value)
			match prop:
				"base":
					stx._base_array(f, key2)[i] = v2 - stx.ability_part(f, key2, i)               # AttributeValue::setBase(v) – modyfikator zostaje
				"modifier":
					# AttributeValue::setModifier: ujemny modyfikator staje się ubytkiem
					var adj: Array = stx._arr(h, ["mod_adjust", key2], n2)
					var fxm: float = stx._effect_mod(f, key2, i)
					if v2 < 0.0:
						adj[i] = -fxm
						var dm: Array = stx._arr(h, ["magic_damage", key2], n2)
						dm[i] = float(dm[i]) - v2
					else:
						adj[i] = v2 - fxm
				"damage":
					stx._arr(h, ["magic_damage", key2], n2)[i] = v2   # restore(getDamage()); damage(v)
				"progress":
					var pr: Array = stx._arr(h, ["skill_progress"], n2)
					pr[i] = v2
			stx._after_attribute_change(f, key2, i)
		"ai":
			# AIStat: base – setAiSetting (jak SetFight), modifier – modyfikator (efekty)
			var aa := _dlg_actor(sid)
			if aa.is_empty():
				return
			if prop == "base":
				main.dialogue.set_ai_setting(aa, String(index), int(value))
			elif prop == "modifier":
				if not main.state.actors.get(sid) is Dictionary:
					main.state.actors[sid] = {}
				var mods: Dictionary = main.state.actors[sid].get("ai_mod", {})
				mods[String(index)] = int(value)
				main.state.actors[sid]["ai_mod"] = mods
		"reputation":
			var ar2 := _dlg_actor(sid)
			if not ar2.is_empty():
				main.dialogue._npc_state(ar2)["reputation"] = int(value)     # NpcStats::setReputation

func _set_player_stat(st: Dictionary, kind: String, index, prop: String, value) -> void:
	var ch = _character()
	match kind:
		"level":
			if prop == "current":
				st["level"] = int(value)                        # CreatureStats::setLevel
			else:
				st["level_progress"] = int(value)               # NpcStats::setLevelProgress
		"skillIncreasesForAttribute":
			var i := attribute_ids().find(String(index))
			if i >= 0:
				st.skill_increases[i] = int(value)
		"skillIncreasesForSpecialization":
			var s := SPECIALIZATIONS.find(String(index))
			if s >= 0:
				st.spec_increases[s] = int(value)
		"dynamic":
			var k: String = DYN[int(index)]
			var d: Dictionary = ch.derived(st)
			match prop:
				"base":
					if k == "health":
						st["health_base"] = float(value)
					else:
						var keys: Dictionary = d.get("dyn_keys", {})
						if not st.get("dyn_base") is Dictionary:
							st["dyn_base"] = {}
						st.dyn_base[k] = [float(value), keys.get(k, [])]
				"current":
					# DynamicStat::setCurrent(value, allowDecreaseBelowZero = true, allowIncreaseAboveModified = true);
					# CreatureStats::setDynamic: zdrowie < 1 → śmierć i bieżące zdrowie 0
					st[k] = 0.0 if k == "health" and float(value) < 1.0 else float(value)
				"modifier":
					if not st.get("lua_dyn_mod") is Dictionary:
						st["lua_dyn_mod"] = {}
					st.lua_dyn_mod[k] = float(value) - (float(d[k].modified) - float(d[k].base) - float(st.lua_dyn_mod.get(k, 0.0)))
		"attribute", "skill":
			var ids := attribute_ids() if kind == "attribute" else skill_ids()
			var key := "attributes" if kind == "attribute" else "skills"
			var i := ids.find(String(index))
			if i < 0:
				return
			match prop:
				"base":
					if kind == "skill":
						ch.set_skill_base(st, i, float(value))
					else:
						st[key][i] = ch.f32(float(value) - ch.ability_attribute(st, i))
				"damage":
					if not st.get("magic_damage") is Dictionary:
						st["magic_damage"] = {}
					var a: Array = st.magic_damage.get(key, [])
					while a.size() < ids.size():
						a.append(0.0)
					a[i] = maxf(0.0, float(value))
					st.magic_damage[key] = a
				"modifier":
					# AttributeValue::setModifier: modyfikator = wartość (część stałych efektów nadal liczona osobno)
					var d: Dictionary = ch.derived(st)
					if not st.get("mod_adjust") is Dictionary:
						st["mod_adjust"] = {}
					var adj: Array = st.mod_adjust.get(key, [])
					while adj.size() < ids.size():
						adj.append(0.0)
					var cur_mod := float(d[key][i]) - float(d["base_" + key][i]) + _damage(st, key, i)
					adj[i] = float(adj[i]) + float(value) - cur_mod
					st.mod_adjust[key] = adj
				"progress":
					ch.set_skill_progress(st, i, float(value))
		"ai":
			if not st.get("ai_settings") is Dictionary:
				st["ai_settings"] = {}
			st.ai_settings[String(index) + ":" + prop] = int(value)
		"reputation":
			st["reputation"] = int(value)

func _player_op(op: String, args: Array) -> Variant:
	match op:
		"player.isCharGenFinished":
			# MWWorld::Globals::sCharGenState == -1
			return main.scripts != null and int(main.scripts.get_global("chargenstate")) == -1
		"player.crimeLevel":
			return int(main.player_stats().get("bounty", 0))
		"player.commitCrime":
			# MechanicsManager::commitCrime (MWCrime.commit): OFFENSE_TYPE → typ przestępstwa portu
			var fac := String(args[2])
			if not fac.is_empty() and (host._records() == null or host._records().record("faction", fac).is_empty()):
				return host._err("Faction does not exist")
			var types := [main.crime.THEFT, main.crime.ASSAULT, main.crime.MURDER, main.crime.TRESPASS,
				main.crime.SLEEPING, main.crime.PICKPOCKET]
			var victim = null
			if args[0] != null:
				victim = _actor_node(String(args[0]))
			return main.crime.commit(victim, types[int(args[1])], fac, int(args[3]), bool(args[4]))
		"player.isTeleportingEnabled":
			# World::isTeleportingEnabled – ten sam stan co MWScript EnableTeleporting/DisableTeleporting
			return bool(main.state.player.get("teleport_enabled", true))
		"player.setTeleportingEnabled":
			main.state.player["teleport_enabled"] = bool(args[0])
			return null
		"player.setCrimeLevel":
			# NpcStats::setBounty (bez obcinania), przy 0 – Player::recordCrimeId
			main.player_stats()["bounty"] = int(args[0])
			if int(args[0]) == 0 and main.get("crime") != null and main.crime != null:
				main.crime.record_crime_id()
			return null
		"player.birthSign":
			return String(main.player_stats().get("birthsign", "")).to_lower()
		"player.setBirthSign":
			main.player_stats()["birthsign"] = String(args[0]).to_lower()
			return null
		"player.addTopic":
			var tid := String(args[0]).to_lower()
			var dlg = _dialogue_get(tid)
			if dlg == null:
				return host._err("Failed to add topic \"%s\": topic record not found" % String(args[0]))
			if String(dlg.type) != "topic":
				return host._err("Failed to add topic \"%s\": record is not a topic" % String(args[0]))
			if main.dialogue != null:
				main.dialogue.add_topic(tid)
			return null
	return NOPE

## Rekord NPC gracza (types/npc.cpp record() dla gracza – rekord dynamiczny z kreatora postaci).
func player_record() -> Dictionary:
	# rekord NPC „player” z danych (ESMStore: dynamiczna kopia rekordu gracza) z polami z kreatora postaci
	var base = host._record_lua("NPC", "player")
	var st: Dictionary = main.player_stats()
	# nazwa: z kreatora (World::getPlayer… setName), a bez niej – z rekordu NPC „player” danych (jak OpenMW)
	var nm := String(st.get("name", ""))
	if nm.is_empty():
		var r = host._records()
		if r != null:
			nm = String((r.record("npc", "player") as Dictionary).get("name", ""))
	var o: Dictionary = base if base is Dictionary else {"baseDisposition": 0, "baseGold": 0, "isEssential": false,
		"isRespawning": false, "primaryFaction": null, "primaryFactionRank": 0, "mwscript": null, "model": "meshes/",
		"_travel": []}
	o["id"] = "player"
	o["name"] = nm
	for k in ["race", "class", "hair", "head"]:
		if String(st.get(k, "")) != "":
			o[k] = String(st.get(k, "")).to_lower()
	if st.has("female"):
		o["isMale"] = not bool(st.female)
	return o

## classbindings.cpp / racebindings.cpp
func class_record(id: String):
	var r = host._records()
	if r == null:
		return null
	var rec: Dictionary = {}
	for k in r._all("class"):
		if String(k).to_lower() == id:
			rec = r.record("class", k)
			break
	if rec.is_empty():
		var cc: Dictionary = main.player_stats().get("custom_class", {})
		if not cc.is_empty() and String(cc.get("id", "")).to_lower() == id:
			rec = cc
		else:
			return null
	var attrs := attribute_ids()
	var skills := skill_ids()
	var pick := func(a: Array, ids: Array) -> Array:
		var o := []
		for v in a:
			if int(v) >= 0 and int(v) < ids.size():
				o.append(ids[int(v)])
		return o
	return {"id": id, "name": String(rec.get("name", "")), "description": String(rec.get("description", "")),
		"attributes": pick.call(rec.get("attributes", []), attrs),
		"majorSkills": pick.call(rec.get("major_skills", []), skills),
		"minorSkills": pick.call(rec.get("minor_skills", []), skills),
		"specialization": SPECIALIZATIONS[clampi(int(rec.get("specialization", 0)), 0, 2)],
		"isPlayable": bool(rec.get("playable", false))}

func race_record(id: String):
	var r = host._records()
	if r == null:
		return null
	var rec: Dictionary = {}
	for k in r._all("race"):
		if String(k).to_lower() == id:
			rec = r.record("race", k)
			break
	if rec.is_empty():
		return null
	var skills := {}
	var sids := skill_ids()
	for b in rec.get("skill_bonuses", []):
		var i := int(b.get("skill", -1))
		if i >= 0 and i < sids.size():
			skills[sids[i]] = int(b.get("bonus", 0))
	var attrs := {}
	var aids := attribute_ids()
	var am: Array = rec.get("attributes", {}).get("male", [])
	var af: Array = rec.get("attributes", {}).get("female", [])
	for i in aids.size():
		attrs[aids[i]] = {"male": int(am[i]) if i < am.size() else 0, "female": int(af[i]) if i < af.size() else 0}
	return {"id": id, "name": String(rec.get("name", "")), "description": String(rec.get("description", "")),
		"spells": (rec.get("powers", []) as Array).map(func(s): return String(s).to_lower()), "skills": skills,
		"isPlayable": bool(rec.get("playable", false)), "isBeast": bool(rec.get("beast", false)),
		"height": rec.get("height", {"male": 1.0, "female": 1.0}),
		"weight": rec.get("weight", {"male": 1.0, "female": 1.0}), "attributes": attrs}

# =============================================================================================================
# dźwięk (soundbindings.cpp)
# =============================================================================================================

func _owner_key(sid: String) -> String:
	return "lua:" + sid if sid != "" else "lua:ambient"

func _sound_op(op: String, args: Array) -> Variant:
	var audio = main.audio
	match op:
		"sound.isEnabled":
			return audio != null and audio.enabled
		"music.stream":
			if main.music != null:
				main.music.stream_lua(String(args[0]), float(args[1]))
			return null
		"music.isPlaying":
			return main.music != null and main.music.is_playing()
		"music.stop":
			if main.music != null:
				main.music.stop_lua()
			return null
	if audio == null:
		return null if not op.begins_with("sound.is") else false
	var sid := String(args[0]) if not args[0] is Array else ""      # sound.playAt: pozycja zamiast obiektu
	match op:
		"sound.play":
			var o: Dictionary = args[2]
			var at = null
			if sid != "":
				var n = host._nodes.get(sid) if sid != "player" else main.player
				at = (n as Node3D).global_position if n is Node3D else null
			# MWSound::PlayMode: scale = false → bez skalowania czasem (dźwięk w pauzie gra dalej)
			audio.play_on(_owner_key(sid), String(args[1]), at, float(o.get("volume", 1.0)), float(o.get("pitch", 1.0)),
				bool(o.get("loop", false)))
			return null
		"sound.playAt":
			var ao: Dictionary = args[2]
			audio.play_on("", String(args[1]), MWCoords.mw_to_godot(Vector3(float(args[0][0]), float(args[0][1]), float(args[0][2]))),
				float(ao.get("volume", 1.0)), float(ao.get("pitch", 1.0)), bool(ao.get("loop", false)))
			return null
		"sound.playFile":
			var o: Dictionary = args[2]
			var s: AudioStream = audio.file_stream(String(args[1]))
			if s == null:
				return null
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.volume_db = linear_to_db(maxf(float(o.get("volume", 1.0)) * float(audio.sfx_volume), 0.0001))
			p.pitch_scale = maxf(float(o.get("pitch", 1.0)), 0.01)
			p.process_mode = Node.PROCESS_MODE_ALWAYS
			p.set_meta("lua_file", _owner_key(sid) + "|" + String(args[1]).to_lower())
			audio.add_child(p)
			if bool(o.get("loop", false)):
				var ls: AudioStream = audio.looped(s)
				if ls != null:
					p.stream = ls
				else:
					p.finished.connect(p.play)
			else:
				p.finished.connect(p.queue_free)
			p.play(float(o.get("timeOffset", 0.0)))
			return null
		"sound.stop":
			audio.stop_on(_owner_key(sid), String(args[1]))
			return null
		"sound.stopFile":
			for c in audio.get_children():
				if String(c.get_meta("lua_file", "")) == _owner_key(sid) + "|" + String(args[1]).to_lower():
					c.queue_free()
			return null
		"sound.isPlaying":
			return audio.is_playing_on(_owner_key(sid), String(args[1])) \
				or (sid == "" and String(audio.last_played).to_lower() == String(args[1]) and _any_playing(audio, String(args[1])))
		"sound.isFilePlaying":
			for c in audio.get_children():
				if String(c.get_meta("lua_file", "")) == _owner_key(sid) + "|" + String(args[1]).to_lower() \
						and not c.is_queued_for_deletion():
					return true
			return false
		"sound.say":
			var n = host._nodes.get(sid) if sid != "" and sid != "player" else null
			audio.say(_owner_key(sid), String(args[1]), n)
			if args.size() > 2 and args[2] is String and bool(main.settings.get("subtitles", false)):
				main._toast(String(args[2]))
			return null
		"sound.stopSay":
			audio.stop_say(_owner_key(sid))
			return null
		"sound.isSayActive":
			return audio.say_active(_owner_key(sid))
	return NOPE

func _any_playing(audio, sound_id: String) -> bool:
	for c in audio.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).playing and String(c.get_meta("sound_id", "")) == sound_id:
			return true
	return false

# =============================================================================================================
# wejście (inputbindings.cpp) – stan klawiatury, myszy i akcji gry portu
# =============================================================================================================

# MWInput::Actions → akcje InputMap portu
const ACTION_NAMES := {0: "menu", 2: "screenshot", 3: "inventory", 4: "console", 5: "move_left", 6: "move_right",
	7: "move_forward", 8: "move_back", 9: "activate", 10: "attack", 11: "jump", 12: "auto_move", 13: "rest",
	14: "journal", 17: "run", 18: "cycle_spell_left", 19: "cycle_spell_right", 20: "cycle_weapon_left",
	21: "cycle_weapon_right", 23: "always_run", 24: "sneak", 25: "quick_save", 26: "quick_load", 27: "quick_menu",
	28: "ready_weapon", 29: "ready_magic", 30: "toggle_pov", 41: "quick_keys_menu", 42: "toggle_hud", 43: "toggle_debug",
	48: "zoom_in", 49: "zoom_out", 50: "toggle_postprocessor_hud"}

# akcje portu → MWInput::Actions dla LuaManager::inputEvent (Action) – ActionManager::executeAction; „menu_mode”
# (prawy przycisk) to A_Inventory OpenMW, „inventory” (I) – dodatkowe przypisanie tej samej akcji
const ACTION_EVENTS := {"menu": 0, "screenshot": 2, "menu_mode": 3, "inventory": 3, "console": 4, "move_left": 5,
	"move_right": 6, "move_forward": 7, "move_back": 8, "activate": 9, "attack": 10, "jump": 11, "auto_move": 12,
	"rest": 13, "journal": 14, "run": 17, "cycle_spell_left": 18, "cycle_spell_right": 19, "cycle_weapon_left": 20,
	"cycle_weapon_right": 21, "always_run": 23, "sneak": 24, "quick_save": 25, "quick_load": 26, "ready_weapon": 28,
	"ready_magic": 29, "toggle_pov": 30, "quick_key_1": 31, "quick_key_2": 32, "quick_key_3": 33, "quick_key_4": 34,
	"quick_key_5": 35, "quick_key_6": 36, "quick_key_7": 37, "quick_key_8": 38, "quick_key_9": 39, "quick_key_10": 40,
	"quick_keys_menu": 41, "toggle_hud": 42, "toggle_debug": 43, "zoom_in": 48, "zoom_out": 49, "toggle_postprocessor_hud": 50}

## BindingsManager::actionValueChanged: akcje, które zdarzenie właśnie uaktywniło (z padem Użyj/Skok przy
## wciśniętym „broń”/„magia” → Cycle*Right/Left, gdy sterowanie gracza włączone).
func actions_pressed(e: InputEvent) -> Array:
	var out := []
	if e is InputEventKey and (e as InputEventKey).echo:
		return out
	var pad := e is InputEventJoypadButton or e is InputEventJoypadMotion
	for name in ACTION_EVENTS:
		if InputMap.has_action(name) and e.is_action_pressed(name):
			var a: int = ACTION_EVENTS[name]
			if pad and (not main.has_method("control_allowed") or main.control_allowed("controls")):
				if a == 10 and Input.is_action_pressed("ready_weapon"):
					a = 21
				elif a == 10 and Input.is_action_pressed("ready_magic"):
					a = 19
				elif a == 11 and Input.is_action_pressed("ready_weapon"):
					a = 20
				elif a == 11 and Input.is_action_pressed("ready_magic"):
					a = 18
			if not out.has(a):
				out.append(a)
	return out

func _input_op(op: String, args: Array) -> Variant:
	match op:
		"input.isIdle":
			# InputManager::isIdle: ActionManager::mTimeIdle > 0,5 s (licznik w kamerze portu – mw_camera.gd)
			var cam = main.player_camera() if main.has_method("player_camera") else null
			if cam != null:
				return bool(cam.input_idle())
			return Time.get_ticks_msec() - host.last_input_msec > 500
		"input.isActionPressed":
			var a := int(args[0])
			if a >= 31 and a <= 40:
				return Input.is_key_pressed(KEY_1 + (a - 31)) if a < 40 else Input.is_key_pressed(KEY_0)
			if a == 3:
				return (InputMap.has_action("menu_mode") and Input.is_action_pressed("menu_mode")) \
					or (InputMap.has_action("inventory") and Input.is_action_pressed("inventory"))
			var name := String(ACTION_NAMES.get(a, ""))
			return name != "" and InputMap.has_action(name) and Input.is_action_pressed(name)
		"input.isKeyPressed":
			var k := MWSdlKeys.godot_key_of_scancode(int(args[0]))
			return k != KEY_NONE and Input.is_physical_key_pressed(k)
		"input.modState":
			return MWSdlKeys.mod_state()
		"input.isControllerButtonPressed":
			var b := MWSdlKeys.godot_joy_button(int(args[0]))
			for dev in Input.get_connected_joypads():
				if b >= 0 and Input.is_joy_button_pressed(dev, b):
					return true
			return false
		"input.isMouseButtonPressed":
			# SDL_BUTTON: 1 lewy, 2 środkowy, 3 prawy, 4/5 dodatkowe
			var mb := {1: MOUSE_BUTTON_LEFT, 2: MOUSE_BUTTON_MIDDLE, 3: MOUSE_BUTTON_RIGHT, 4: MOUSE_BUTTON_XBUTTON1,
				5: MOUSE_BUTTON_XBUTTON2}
			return mb.has(int(args[0])) and Input.is_mouse_button_pressed(mb[int(args[0])])
		"input.mouseMoveX": return mouse_move.x
		"input.mouseMoveY": return mouse_move.y
		"input.controllerAxis":
			var ax := MWSdlKeys.godot_joy_axis(int(args[0]))
			var pads := Input.get_connected_joypads()
			return Input.get_joy_axis(pads[0], ax) if ax >= 0 and not pads.is_empty() else 0.0
		"input.actionValue":
			# ActionManager::getActionValue (osie analogowe akcji) – 0.5 = położenie spoczynkowe
			# Kanały analogowe mają tylko osie pada (BindingsManager::loadControllerDefaults) i – dla rozglądania –
			# klawisze numeryczne; klawisze ruchu to osobne kanały (A_MoveForward …) i osi nie zmieniają
			var a := int(args[0])
			var jax: int = {44: JOY_AXIS_RIGHT_Y, 45: JOY_AXIS_RIGHT_X, 46: JOY_AXIS_LEFT_Y, 47: JOY_AXIS_LEFT_X}.get(a, -1)
			if jax < 0:
				return 0.5
			var jp := Input.get_connected_joypads()
			var av := Input.get_joy_axis(jp[0] if not jp.is_empty() else 0, jax)
			if a == 44:
				av += float(Input.is_physical_key_pressed(KEY_KP_2)) - float(Input.is_physical_key_pressed(KEY_KP_8))
			elif a == 45:
				av += float(Input.is_physical_key_pressed(KEY_KP_6)) - float(Input.is_physical_key_pressed(KEY_KP_4))
			return 0.5 + 0.5 * clampf(av, -1.0, 1.0)
		"input.getControlSwitch":
			return main.control_allowed(_switch_name(String(args[0]))) if main.has_method("control_allowed") else true
		"input.setControlSwitch":
			# types.Player.setControlSwitch: (klucz, wartość); input.setControlSwitch (port_input.cpp): jedna tablica
			var sa: Array = args[0] if args[0] is Array else args
			if main.get("script_host") != null and main.script_host != null:
				main.script_host.set_control(_switch_name(String(sa[0])), bool(sa[1]))
			return null
		"input.isGamepadCursorActive":
			# InputManager::isGamepadGuiCursorEnabled – ControllerManager::mGamepadGuiCursorEnabled (mw_gamepad.gd)
			return main.get("gamepad") != null and main.gamepad != null and bool(main.gamepad.gui_cursor)
		"input.isControllerMenusEnabled":
			return main.get("controller_menus") != null and main.controller_menus != null and main.controller_menus.enabled
		"input.setGamepadCursorActive":
			# setGamepadGuiCursorEnabled + WindowManager::setCursorActive (kursor GUI z gałki)
			if main.get("gamepad") != null and main.gamepad != null:
				main.gamepad.gui_cursor = bool(args[0])
			if main.get("controller_menus") != null and main.controller_menus != null:
				main.controller_menus.cursor_active = bool(args[0])
			return null
	return NOPE

static func _switch_name(key: String) -> String:
	var m := {"playercontrols": "controls", "playerfighting": "fighting", "playerjumping": "jumping",
		"playerlooking": "looking", "playermagic": "magic", "playerviewswitch": "viewswitch", "vanitymode": "vanitymode"}
	return String(m.get(key, key))

# =============================================================================================================
# openmw.ui (uibindings.cpp) i tryby GUI
# =============================================================================================================

func mode_stack() -> Array:
	var out := []
	var mm = main.get("main_menu")
	# GM_MainMenu port trzyma poza stosem trybów okien (mw_main_menu.gd) – miejsce na stosie: base_depth
	var at: int = int(mm.base_depth) if mm != null and mm.is_open() else -1
	if main.get("gui") != null and main.gui != null:
		var ms: Array = main.gui.modes()
		for i in ms.size():
			if i == at:
				out.append("MainMenu")
			var n := String(PORT_TO_MODE.get(String(ms[i]), ""))
			if n != "" and (out.is_empty() or out.back() != n):
				out.append(n)
		if at >= ms.size():
			out.append("MainMenu")
	elif at >= 0:
		out.append("MainMenu")
	if loading_mode:
		out.append("Loading")
	return out

func is_window_disabled(window_id: String) -> bool:
	return disabled_windows.has(window_id)

const CursorScript := preload("res://scripts/mw/mw_cursor.gd")
var _cursor_mode := 1

## Tekstura kursora: dane gry (konwersja) albo plik z katalogów danych Lua.
func _cursor_image(path: String) -> Image:
	var t = ui.load_texture(path) if ui != null else null
	return t.get_image() if t != null else null

func _ui_op(op: String, args: Array) -> Variant:
	match op:
		"ui.render":
			if ui == null:
				return "UI renderer unavailable"
			return ui.render(int(args[0]), args[1], String(args[2]), bool(args[3]))
		"ui.destroy":
			if ui != null:
				ui.destroy(int(args[0]))
			return null
		"ui.layers":
			return ui.layer_list() if ui != null else []
		"ui.insertLayer":
			return ui.insert_layer(String(args[0]), String(args[1]), bool(args[2]), int(args[3])) if ui != null else "UI renderer unavailable"
		"ui.screenSize":
			var s: Vector2 = main.get_viewport().get_visible_rect().size if main.is_inside_tree() else Vector2(1920, 1080)
			return [s.x, s.y]
		"ui.setHudVisibility":
			hud_visible = bool(args[0])
			if main.get("mw_hud") != null and main.mw_hud != null:
				main.mw_hud.set_hud_visible(hud_visible)
			return null
		"ui.isHudVisible":
			if main.get("mw_hud") != null and main.mw_hud != null:
				return bool(main.mw_hud.hud_visible)
			return hud_visible
		"ui.defaultFontSize":
			return int(main.settings.get("font size", 16)) if main.get("settings") is Dictionary else 16
		"ui.menuTransparency":
			return float(main.settings.get("menu transparency", 0.84)) if main.get("settings") is Dictionary else 0.84
		"ui.messageBox":
			# MWGui::ShowInDialogueMode: only – tylko w oknie rozmowy, never – nigdy w nim, ifPossible – tam, gdy otwarte
			var mode := String(args[1])
			var dlg = main.get("dialogue_window")
			var in_dialogue: bool = dlg != null and is_instance_valid(dlg) and dlg.visible
			var text := _replace_gmst_tokens(String(args[0]))
			if in_dialogue and mode != "never" and main.dialogue != null:
				main.dialogue.message(text)                    # DialogueWindow::addMessageBox
				if dlg.has_method("refresh"):
					dlg.refresh()
			elif mode != "only":
				main._toast(text)
			return null
		"ui.interactiveMessage":
			main.message_box(_replace_gmst_tokens(String(args[0])))
			return null
		"ui.printToConsole":
			if main.console != null:
				var c: Array = args[1]
				main.console.print_line(String(args[0]).trim_suffix("\n") + "\n", "#" + Color(float(c[0]), float(c[1]), float(c[2])).to_html(false))
			return null
		"ui.setConsoleMode":
			console_mode = String(args[0])
			if main.console != null and main.console.has_method("_update_title"):
				main.console._update_title()
			return null
		"ui.getConsoleMode":
			return console_mode
		"ui.setConsoleSelectedObject":
			# Console::setSelectedObject (z akcji po aktualizacji Lua)
			if main.console != null:
				var node = null
				if args.size() > 0 and args[0] != null:
					host._rebuild_nodes()
					node = main.player if String(args[0]) == "player" else host._nodes.get(String(args[0]))
				main.console.set_selected(node)
			return null
		"ui.settingsPages":
			settings_pages = args[0]
			return null
		"ui.modeStack":
			return mode_stack()
		"ui.setModeStack":
			set_mode_stack(args[0] if args[0] is Array else [], args[1] if args.size() > 1 else null)
			return null
		"ui.windowIds":
			return WINDOW_IDS
		"ui.allowedWindows":
			var m := String(args[0])
			if m == "Interface" and main.has_method("menu_allowed"):
				var out := []
				for w in [["Map", "map"], ["Inventory", "inventory"], ["Magic", "magic"], ["Stats", "stats"]]:
					if main.menu_allowed(w[1]):
						out.append(w[0])
				return out
			return ALLOWED_WINDOWS.get(m, [])
		"ui.setWindowDisabled":
			if bool(args[1]):
				disabled_windows[String(args[0])] = true
			else:
				disabled_windows.erase(String(args[0]))
			_apply_window_disabled(String(args[0]))
			return null
		"ui.elements":
			return ui.element_order(String(args[0])) if ui != null else []
		"ui.cursorRegister":
			var csz: Array = args[2]
			var chs: Array = args[3]
			CursorScript.register(String(args[0]), _cursor_image(String(args[1])), Vector2i(int(csz[0]), int(csz[1])),
				Vector2i(int(chs[0]), int(chs[1])), float(args[4]))
			return null
		"ui.cursorRemove":
			CursorScript.remove(String(args[0]))
			return null
		"ui.cursorOverride":
			CursorScript.set_override(String(args[0]))
			return null
		"ui.cursorCurrent": return CursorScript.current()
		"ui.setCursorMode":
			# InputManager::setCursorMode: LOCKED – mysz obraca kamerą; FREE/CONFINED – kursor dla okien
			Input.mouse_mode = [Input.MOUSE_MODE_CONFINED, Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CAPTURED][clampi(int(args[0]), 0, 2)]
			_cursor_mode = clampi(int(args[0]), 0, 2)
			return null
		"ui.getCursorMode":
			match Input.mouse_mode:
				Input.MOUSE_MODE_CAPTURED: return 2
				Input.MOUSE_MODE_CONFINED, Input.MOUSE_MODE_CONFINED_HIDDEN: return 0
			return 1 if DisplayServer.get_name() != "headless" else _cursor_mode
		"ui.setCursorPosition":
			var vp2: Viewport = main.get_viewport()
			var vs: Vector2 = vp2.get_visible_rect().size
			vp2.warp_mouse(Vector2(clampf(float(args[0][0]), 0.0, vs.x - 1.0), clampf(float(args[0][1]), 0.0, vs.y - 1.0)))
			return null
		"ui.getCursorPosition":
			var mp: Vector2 = main.get_viewport().get_mouse_position()
			return [mp.x, mp.y]
		"ui.setCursorVisible":
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				var conf := Input.mouse_mode in [Input.MOUSE_MODE_CONFINED, Input.MOUSE_MODE_CONFINED_HIDDEN]
				if bool(args[0]):
					Input.mouse_mode = Input.MOUSE_MODE_CONFINED if conf else Input.MOUSE_MODE_VISIBLE
				else:
					Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if conf else Input.MOUSE_MODE_HIDDEN
			return null
		"ui.getCursorVisible":
			return Input.mouse_mode in [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CONFINED]
		"ui.isWindowVisible":
			var w := String(args[0])
			if not w in WINDOW_IDS:
				return null
			if disabled_windows.has(w):
				return false
			var top: String = mode_stack().back() if not mode_stack().is_empty() else ""
			return w in ALLOWED_WINDOWS.get(top, [])
	return NOPE

## „#{GMST}” w komunikatach (MyGUI::LanguageManager::replaceTags – np. #{sLevelUpMsg})
func _replace_gmst_tokens(text: String) -> String:
	var out := text
	var re := RegEx.create_from_string("#\\{([^}:]+)\\}")
	for m in re.search_all(text):
		var v := _gmst_str(m.get_string(1))
		out = out.replace(m.get_string(0), v)
	return out

## WindowManager::setDisabledByLua → updateVisible: okno trybu ukryte, gdy Lua je zastąpiła
func _apply_window_disabled(window_id: String) -> void:
	if window_id == "LevelUpDialog" and main.get("levelup_window") != null and main.levelup_window != null:
		var lw = main.levelup_window
		if disabled_windows.has(window_id) and lw.visible:
			lw.visible = false
			if lw.get("win") != null and is_instance_valid(lw.win):
				lw.win.visible = false

## ui._setUiModeStack („Set UI modes”): wspólny początek stosu zostaje, nadmiar zdjęty (popGuiMode), brakujące
## tryby dołożone (pushGuiMode) – okna trybów, których port nie otwiera z Lua, tylko gdy wszystkie ich okna
## zastąpiła Lua (wtedy tryb nie ma własnych okien silnika); inaczej błąd w dzienniku.
func set_mode_stack(new_stack: Array, arg) -> void:
	var cur := mode_stack()
	var common := 0
	while common < mini(cur.size(), new_stack.size()) and cur[common] == String(new_stack[common]):
		common += 1
	for i in range(cur.size() - 1, common - 1, -1):
		if cur[i] == "MainMenu":
			main.close_main_menu()
		else:
			main.gui.pop_closing()
	if common == new_stack.size() and common > 0 and arg != null and String(new_stack[-1]) != "MainMenu":
		_push_mode(String(new_stack[-1]), arg)           # ten sam tryb z nowym celem (setPtr)
	for i in range(common, new_stack.size()):
		if String(new_stack[i]) == "MainMenu":
			main.open_main_menu()
		else:
			_push_mode(String(new_stack[i]), arg)

const TARGET_MODES := ["Dialogue", "Barter", "SpellBuying", "Travel", "Training", "MerchantRepair", "SpellCreation", "Enchanting",
	"Companion", "Container", "Book", "Scroll", "Repair", "Recharge"]

## WindowBase::setPtr – okno trybu z celem: aktor (rozmowa i usługi, bez odmowy jak w OpenMW), pojemnik, książka, narzędzie.
func _open_with_target(mode: String, sid: String) -> bool:
	match mode:
		"Dialogue":
			var n = host._nodes.get(sid)
			if n != null and is_instance_valid(n):
				main.dialogue_window.open(n)                 # bez powitania okno znika (albo okno towarzysza)
				return true
			var far := _dlg_actor(sid)                       # aktor z niewczytanej komórki: OpenMW też otwiera rozmowę
			if not far.is_empty():
				main.dialogue_window.open(null, far)
				return true
		"Barter", "SpellBuying", "Travel", "Training", "MerchantRepair", "SpellCreation", "Enchanting", "Companion":
			var a := _dlg_actor(sid)
			if a.is_empty():
				return false
			match mode:
				"Barter": main.trade_window.open_barter(a)
				"SpellBuying": main.service_window.open("spells", a)
				"Travel": main.service_window.open("travel", a)
				"Training": main.service_window.open("training", a)
				"MerchantRepair": main.service_window.open("repair", a)
				"SpellCreation": main.spellcreation_window.open(a)
				"Enchanting": main.enchanting_window.open_for(a)
				"Companion": main.menu_mode.open_companion(a)
			return true
		"Container":
			var t: String = host._type_of(sid)
			if t == "Container":
				var rec: Dictionary = main.interaction.container_record(host._base_of(sid))
				main.menu_mode.open_container(sid, rec, String(rec.get("name", "")))
				return true
			if t in ["NPC", "Creature"]:                         # ContainerWindow::setPtr aktora: łup albo kradzież
				var f: Dictionary = host._fighter(sid)
				var a := _dlg_actor(sid)
				if f.is_empty() or a.is_empty():
					return false
				var dead: bool = main.combat.is_dead(f)
				var knocked: bool = not dead and main.combat.knocked_down(f)
				main.menu_mode.open_container(String(f.sid), f.rec, main.dialogue.actor_name(a), dead, null if dead else a.node, knocked)
				return true
		"Book", "Scroll":
			if host._type_of(sid) == "Book":
				var n = host._nodes.get(sid)
				var br: Dictionary = main.interaction.records.record("book", host._base_of(sid).to_lower())
				if br.is_empty() or main.book_window == null:
					return false
				main._book_node = n if n != null and is_instance_valid(n) else null
				main.book_window.open(host._base_of(sid).to_lower(), br, main._book_node != null)
				return true
		"Repair", "Recharge":
			if not sid.begins_with("inv|") and not host.inv_alias.has(sid):
				return false
			var owner: String = String(host.inv_alias[sid]) if host.inv_alias.has(sid) else sid.get_slice("|", 1)
			var tok := sid if host.inv_alias.has(sid) else sid.get_slice("|", 2)
			for e in host._inv_items(owner):
				if String(host.MWInventory.token_of(e)) == tok or String(e.id) == tok:
					if mode == "Repair":
						main.repair_window.open(String(e.id))
					else:
						main.recharge_window.open(String(e.id))
					return true
	return false

func _push_mode(mode: String, arg) -> void:
	var port := String(MODE_TO_PORT.get(mode, ""))
	var windows: Array = ALLOWED_WINDOWS.get(mode, [])
	var all_disabled := not windows.is_empty()
	for w in windows:
		if not disabled_windows.has(w):
			all_disabled = false
	if port != "" and all_disabled:
		main.gui.push(port, [], func(): main.gui.remove(port))
		return
	if arg != null and _open_with_target(mode, String(arg)):
		return
	if CHARGEN_STEP.has(mode):
		main.open_chargen_step(CHARGEN_STEP[mode])
		return
	match mode:
		"Interface":
			if main.menu_mode != null and not main.menu_mode.visible:
				main.menu_mode.open()
				return
		"Alchemy":
			main.alchemy_window.open()                       # AlchemyWindow::onOpen – aparat z ekwipunku gracza
			return
		"LevelUp":
			main.levelup_window.open()
			return
		"Rest":
			if main.rest_window != null:
				main.rest_window.open()
				return
		"Journal":
			if main.journal_window != null and main.journal_window.has_method("open"):
				main.journal_window.open()
				return
		"QuickKeysMenu":
			if main.quick_keys != null and main.quick_keys.has_method("open"):
				main.quick_keys.open()
				return
	if mode in TARGET_MODES and arg == null:
		host.log_lines.append("[E] UI mode %s needs a target" % mode)
		return
	host.log_lines.append("[E] UI mode %s cannot be opened by Lua in the port (no engine window opener)" % mode)

# =============================================================================================================
# openmw.menu (menuscripts.cpp)
# =============================================================================================================

func _menu_op(op: String, args: Array) -> Variant:
	match op:
		"menu.state":
			# MWBase::StateManager::State: NoGame 0, Ended 1, Running 2
			if main.player == null or state_nogame:
				return 0
			return 1 if String(main.get("game_state")) == "ended" else 2
		"menu.newGame":
			# requestNewGame(bypass): z pominięciem tworzenia postaci
			main.call_deferred("new_game", args.size() > 0 and bool(args[0]))
			return null
		"menu.currentSaveDir":
			if main.saves != null and main.saves.current != null:
				return String(main.saves.current.dir)
			return null
		"menu.saves":
			var c = _character_dir(String(args[0]))
			return _saves_of(c) if c != null else null
		"menu.allSaves":
			var out := {}
			if main.saves != null:
				main.saves.refresh()
				for c in main.saves.characters:
					out[String(c.dir)] = _saves_of(c)
			return out
		"menu.loadGame":
			var slot = _find_slot(String(args[0]), String(args[1]))
			if slot == null:
				return "Save game slot not found: %s/%s" % [args[0], args[1]]
			main.call_deferred("load_slot_confirmed", _character_dir(String(args[0])), String(slot.path))   # requestLoad
			return null
		"menu.deleteGame":
			var c = _character_dir(String(args[0]))
			var slot = _find_slot(String(args[0]), String(args[1]))
			if slot == null:
				return "Save game slot not found: %s/%s" % [args[0], args[1]]
			main.saves.delete_slot(c, slot)
			return null
		"menu.saveGame":
			# StateManager::saveGame(opis, slot): istniejący slot bieżącej postaci o tej nazwie pliku – nadpisany,
			# inaczej nowy slot (postać tworzona przy pierwszym zapisie)
			if main.saves == null:
				host.log_lines.append("[E] Saving failed: no save manager")
				return null
			var sslot = null
			if args.size() > 1 and args[1] is String and main.saves.current != null:
				for sl in main.saves.current.slots:
					if String(sl.path).get_file() == String(args[1]):
						sslot = sl
			var err: String = main.save_to_slot(String(args[0]), sslot)
			if err != "":
				host.log_lines.append("[E] Saving failed: " + err)
			return null
	return NOPE

func _character_dir(dir: String):
	if main.saves == null:
		return null
	main.saves.refresh()
	for c in main.saves.characters:
		if String(c.dir) == dir:
			return c
	return null

func _find_slot(dir: String, slot_name: String):
	var c = _character_dir(dir)
	if c == null:
		return null
	for s in c.slots:
		if String(s.path).get_file() == slot_name:
			return s
	return null

func _saves_of(c: Dictionary) -> Dictionary:
	var out := {}
	for s in c.slots:
		var h: Dictionary = s.header
		out[String(s.path).get_file()] = {"description": String(h.get("description", "")),
			"playerName": String(h.get("player_name", "")), "playerLevel": int(h.get("player_level", 0)),
			"timePlayed": float(h.get("time_played", 0.0)), "creationTime": float(h.get("created_unix", s.get("mtime", 0))),
			"contentFiles": (h.get("content_files", (h.get("content", []) as Array).map(func(x): return x.get("name", ""))) as Array)
				.map(func(x): return String(x).to_lower())}
	return out

# =============================================================================================================
# openmw.camera (camerabindings.cpp) – kamera gracza portu (mw_camera.gd)
# =============================================================================================================

const CAMERA_MODES := {"static": 0, "first": 1, "third": 2, "vanity": 3, "preview": 4}
const CAMERA_MODE_NAMES := {0: "static", 1: "first", 2: "third", 3: "vanity", 4: "preview"}
var camera_collision_type := 15 | 64        # nearby.COLLISION_TYPE.Default | Camera (camera.lua)

static func _gd_to_mw_dir(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.z, v.y)            # osie Godota → Morrowinda, bez skali (kierunek)

func _camera_op(op: String, args: Array) -> Variant:
	if op == "camera.focusRay":
		# World::getFocusObject: promień kamery do zasięgu aktywacji (+ Telekineza)
		var fc: Camera3D = main.get_viewport().get_camera_3d()
		if fc == null or main.player == null or not fc.is_inside_tree():
			return [false]
		var reach: float = float(main.combat._gmst("iMaxActivateDist", 192))
		if main.magic != null:
			reach += float(main.magic.magnitude_of(main.combat.player_fighter(), main.magic.FX_TELEKINESIS)) * (64.0 / 3.0)
		var fo: Vector3 = fc.global_position - main.player.global_position
		var fdist := reach / MWCoords.UNITS_PER_METER + (Vector2(fo.x, fo.z).length() if Vector2(fo.x, fo.z).length() > 0.3 else 0.0)
		var frm := fc.global_position
		var fq := PhysicsRayQueryParameters3D.create(frm, frm - fc.global_basis.z * fdist)
		fq.collision_mask = MWCoords.MASK_RENDER
		fq.exclude = [main.player.get_rid()]
		var fh: Dictionary = MWTravel.focus_ray(main.player.get_world_3d().direct_space_state, fq)
		if fh.is_empty():
			return [false]
		var fhp := MWCoords.godot_to_mw(fh.position)
		var fhn := MWCoords.godot_to_mw(fh.normal).normalized()
		var fnode: Node = fh.collider
		while fnode != null and not fnode.has_meta("mw_sid"):
			fnode = fnode.get_parent()
		return [true, [fhp.x, fhp.y, fhp.z], [fhn.x, fhn.y, fhn.z],
			host._alias(String(fnode.get_meta("mw_sid"))) if fnode != null else null]
	var cam = main.player_camera() if main.has_method("player_camera") else null
	if cam == null:
		return _ext_err("camera is not available")
	match op:
		"camera.get":
			match String(args[0]):
				"mode": return CAMERA_MODES.get(cam.mode, 1)
				"queuedMode": return CAMERA_MODES.get(cam.queued) if String(cam.queued) != "" else null
				"position":
					var p: Vector3 = MWCoords.godot_to_mw(cam.render_camera().global_position)
					return [p.x, p.y, p.z]
				"trackedPosition":
					var t: Vector3 = MWCoords.godot_to_mw(cam.tracked_position())
					return [t.x, t.y, t.z]
				"pitch": return cam.lua_pitch()
				"yaw": return cam.lua_yaw()
				"roll": return -float(cam.roll)
				"extraPitch": return -float(cam.extra_pitch)
				"extraYaw": return -float(cam.extra_yaw)
				"extraRoll": return -float(cam.extra_roll)
				"thirdPersonDistance": return float(cam.camera_distance)
				"firstPersonOffset": return [cam.fp_offset.x, cam.fp_offset.y, cam.fp_offset.z]
				"focalPreferredOffset": return [cam.focal_target.x, cam.focal_target.y]
				"focalTransitionSpeed": return float(cam.focal_speed_coef)
				"collisionType": return camera_collision_type
				"baseFieldOfView": return deg_to_rad(float(main.settings.get("fov", 60.0)))      # ustawienie portu (okno opcji)
				"fieldOfView": return deg_to_rad(cam.render_camera().fov)
				"baseViewDistance": return float(main.settings.get("view_distance", 1500)) * MWCoords.UNITS_PER_METER
				"viewDistance": return cam.render_camera().far * MWCoords.UNITS_PER_METER
				"projectionOffset": return [cam.projection_offset.x, cam.projection_offset.y]
				"viewTransform":
					# Camera::getViewMatrix: świat MW (jednostki) → przestrzeń kamery OSG (x w prawo, y w górę,
					# −z przed kamerą, jednostki MW) = skala(UPM) · odwrotność transformacji kamery · (MW → Godot).
					# Zwracane jako obrót (oś, kąt) i przesunięcie: util.transform.move(t) * rotate(kąt, oś).
					var ct: Transform3D = cam.render_camera().global_transform
					var a := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))   # kolumny: MW x,y,z → Godot
					var r: Basis = ct.basis.orthonormalized().transposed() * a
					var t: Vector3 = -(ct.basis.orthonormalized().transposed() * ct.origin) * MWCoords.UNITS_PER_METER
					var q := r.get_rotation_quaternion()
					var ang := q.get_angle()
					var ax := q.get_axis() if ang > 1e-9 else Vector3(0, 0, 1)
					return [t.x, t.y, t.z, ax.x, ax.y, ax.z, ang]
		"camera.set":
			var v = args[1]
			match String(args[0]):
				"mode":
					var m := int(v)
					if not CAMERA_MODE_NAMES.has(m):
						return _ext_err("Invalid camera mode: %d" % m)
					cam.set_mode(CAMERA_MODE_NAMES[m], bool(args[2]) if args.size() > 2 else false)
				"deferredRotation": cam.deferred_allowed = bool(v)
				"crosshair": cam.show_crosshair = bool(v)
				"staticPosition":
					if not cam.set_static_position(MWCoords.mw_to_godot(Vector3(float(v[0]), float(v[1]), float(v[2])))):
						return _ext_err("setStaticPosition can be used only if camera is in Static mode")
				# Camera::setPitch(-v, true) / setYaw(-v, true); w trzeciej osobie calculateDeferredRotation
				"pitch":
					cam.pitch = clampf(-float(v), -cam.PITCH_LIMIT, cam.PITCH_LIMIT)
					if cam.mode == "third":
						cam._calculate_deferred_rotation()
				"yaw":
					cam.yaw = wrapf(-float(v), -PI, PI)            # Misc::normalizeAngle
					if cam.mode == "third":
						cam._calculate_deferred_rotation()
				"roll": cam.roll = -float(v)
				"extraPitch": cam.extra_pitch = -float(v)
				"extraYaw": cam.extra_yaw = -float(v)
				"extraRoll": cam.extra_roll = -float(v)
				# Camera::setPreferredCameraDistance (mPreferredCameraDistance – przed kolizją)
				"preferredThirdPersonDistance": cam._pref_camera_distance = float(v)
				"firstPersonOffset": cam.fp_offset = Vector3(float(v[0]), float(v[1]), float(v[2]))
				"focalPreferredOffset": cam.set_focal_target(Vector2(float(v[0]), float(v[1])))
				"focalTransitionSpeed": cam.focal_speed_coef = float(v)
				"instantTransition": cam.instant_transition()
				"collisionType":
					# bity nearby.COLLISION_TYPE: Camera (64) i VisualOnly (128) – warstwy kamery portu; świat, drzwi,
					# aktorzy i teren – klasy ciał portu (_ray_class) wykluczane z zapytań kamery
					camera_collision_type = int(v)
					cam.set_collision_classes(camera_collision_type, func(co): return int(_ray_class(co)[0]))
					var mask := 0xFFFFFFFF & ~MWCoords.LAYER_ITEM
					if (camera_collision_type & 128) == 0:
						mask &= ~MWCoords.LAYER_VISUAL_ONLY
					if (camera_collision_type & 64) == 0:
						mask &= ~MWCoords.LAYER_CAMERA_ONLY
					cam.collision_mask = mask
				"fieldOfView":
					for c in [cam.eye, cam.view]:
						if c != null:
							c.fov = rad_to_deg(float(v))
							cam._apply_projection(c)
				"projectionOffset": cam.set_projection_offset(Vector2(float(v[0]), float(v[1])))
				"viewDistance":
					for c in [cam.eye, cam.view]:
						if c != null:
							c.far = float(v) / MWCoords.UNITS_PER_METER
			return null
		"camera.viewportToWorld":
			# (x·2−1)·aspect·tan(fov/2), (1−y·2)·tan(fov/2), −1 w przestrzeni widoku → obrót kamery (bez przesunięcia)
			var c: Camera3D = cam.render_camera()
			var vs: Vector2 = main.get_viewport().get_visible_rect().size
			var aspect := vs.x / vs.y if vs.y > 0 else 1.0
			var t := tan(deg_to_rad(c.fov) * 0.5)
			var local := Vector3((float(args[0]) * 2.0 - 1.0) * aspect * t, (1.0 - float(args[1]) * 2.0) * t, -1.0)
			var d := _gd_to_mw_dir(c.global_transform.basis * local)
			return [d.x, d.y, d.z]
		"camera.worldToViewport":
			# piksele od lewego górnego rogu, z – odległość od kamery w jednostkach świata
			var c: Camera3D = cam.render_camera()
			var wp: Vector3 = MWCoords.mw_to_godot(Vector3(float(args[0]), float(args[1]), float(args[2])))
			var sp := c.unproject_position(wp)
			var dist := (wp - c.global_position).length() * MWCoords.UNITS_PER_METER
			return [sp.x, sp.y, dist]
	return NOPE

func _ext_err(msg: String) -> Dictionary:
	return {"__error": msg}

# =============================================================================================================
# openmw.animation (animationbindings.cpp) – warstwy animacji portu (MWAnimLayers ≈ MWRender::Animation)
# =============================================================================================================

const AnimLayersScript := preload("res://scripts/mw/mw_anim_layers.gd")
const AnimQueueScript := preload("res://scripts/mw/mw_anim_queue.gd")
const Vfx := preload("res://scripts/mw/mw_vfx.gd")

func _is_actor_sid(sid: String) -> bool:
	return sid == "player" or host._type_of(sid) in ["NPC", "Creature", "Player"]

var lua_anim_actors := {}      # sid → true: animacje postaci przez _onPlayAnimation (enableLuaAnimations)

## MechanicsManager::enableLuaAnimations: warstwy aktora zgłaszają klucze tekstowe i koniec animacji do Lua,
## a CharacterController (main.char_play) kieruje odtwarzanie przez _onPlayAnimation (animationcontroller.lua).
func _lua_anim_actor(sid: String, la, enable: bool) -> void:
	if enable:
		lua_anim_actors[sid] = true
	else:
		lua_anim_actors.erase(sid)
	if la != null:
		la.lua_sid = host._alias(sid)
		la.lua_host = host
# Animation::isLoopingAnimation – grupy zawsze zapętlone w Morrowindzie (bez sufiksu grupy broni)
const LOOPING_GROUPS := ["walkforward", "walkback", "walkleft", "walkright", "swimwalkforward", "swimwalkback",
	"swimwalkleft", "swimwalkright", "runforward", "runback", "runleft", "runright", "swimrunforward", "swimrunback",
	"swimrunleft", "swimrunright", "sneakforward", "sneakback", "sneakleft", "sneakright", "turnleft", "turnright",
	"swimturnleft", "swimturnright", "spellturnleft", "spellturnright", "torch", "idle", "idle2", "idle3", "idle4",
	"idle5", "idle6", "idle7", "idle8", "idle9", "idlesneak", "idlestorm", "idleswim", "jump", "inventoryhandtohand",
	"inventoryweapononehand", "inventoryweapontwohand", "inventoryweapontwowide"]
const WEAPON_SHORT_GROUPS := ["1b", "1h", "1s", "1t", "2b", "2c", "2w", "bow", "crossbow", "hh", "spell"]

func _anim_player(sid: String) -> AnimationPlayer:
	if sid == "player" and main.get("player_body") != null and main.player_body != null:
		var pap: AnimationPlayer = main.player_body.active_player()
		if pap != null:
			return pap                          # NpcAnimation gracza (aktywny model: 1. albo 3. osoba)
	var n: Node = main.player if sid == "player" else host._nodes.get(sid)
	if n == null or not is_instance_valid(n):
		host._rebuild_nodes()
		n = host._nodes.get(sid)
	if n == null or not is_instance_valid(n):
		return null
	# aktorzy złożeni przez MWActorBuilder: „MWAnimations”; modele GLB z własną animacją: „AnimationPlayer”
	var nap := n.find_child("MWAnimations", true, false) as AnimationPlayer
	return nap if nap != null else n.find_child("AnimationPlayer", true, false) as AnimationPlayer

## MWRender::Objects::getAnimation: ObjectAnimation ma każdy obiekt z modelem w scenie (także bez kontrolerów).
func _anim_model(sid: String) -> Node:
	host._rebuild_nodes()
	var n = host._nodes.get(sid)
	if n == null or not is_instance_valid(n):
		return null
	return (n as Node).get_node_or_null("Model")

## Ścieżka modelu z Lua („meshes/e/x.nif”, „e\\x.nif”) → GLB konwersji (meshes/…/x.glb, małe litery).
static func model_glb(path: String) -> String:
	var p := path.replace("\\", "/").to_lower().strip_edges()
	if not p.begins_with("meshes/"):
		p = "meshes/" + p
	if p.ends_with(".nif"):
		p = p.substr(0, p.length() - 4) + ".glb"
	return p

var world_vfx := {}            # vfxId → efekt w świecie (World::spawnEffect z id, world.vfx.remove)
var vfx_log: Array = []        # testy: [op, model, id]

## openmw.world.vfx: World::spawnEffect (model, tekstura cząsteczek, pozycja, skala, id, pętla) i removeEffect.
func _vfx_op(op: String, args: Array) -> Variant:
	if main.get("spell_vfx") == null or main.spell_vfx == null:
		return _ext_err("VFX unavailable")
	match op:
		"vfx.spawn":
			var o: Dictionary = args[2]
			var glb := model_glb(String(args[0]))
			var pos := MWCoords.mw_to_godot(Vector3(float(args[1][0]), float(args[1][1]), float(args[1][2])))
			var fx = main.spell_vfx.spawn_effect(glb, String(o.get("particleTextureOverride", "")), pos,
				float(o.get("scale", 1.0)), String(o.get("vfxId", "")), bool(o.get("loop", false)))
			vfx_log.append(["spawn", glb, String(o.get("vfxId", "")), fx != null])
			if fx == null:
				host.log_lines.append("[E] Failed to spawn effect: " + String(args[0]))
			elif String(o.get("vfxId", "")) != "":
				world_vfx[String(o.vfxId)] = fx
			return null
		"vfx.remove":
			var id := String(args[0])
			var fx = world_vfx.get(id)
			world_vfx.erase(id)
			if fx != null and is_instance_valid(fx):
				fx.set("finished", true)
				fx.queue_free()
			vfx_log.append(["remove", "", id, fx != null])
			return null
	return NOPE

## itemdata.cpp: stan (wytrzymałość/użycia; światło – pozostały czas), ładunek zaklęcia, dusza kamienia.
func _item_parts(sid: String) -> Dictionary:
	if sid.begins_with("inv|"):
		return {"owner": sid.get_slice("|", 1), "id": sid.get_slice("|", 2)}
	var id: String = String(host.loose.get(sid, {}).get("base", "")) if sid.begins_with("lua#") else host._stack_base(sid)
	return {"owner": "", "id": id, "ref": sid}

func _item_data_op(op: String, args: Array) -> Variant:
	var sid := String(args[0])
	var pr := _item_parts(sid)
	var inv = main.interaction.inventory
	var it: Dictionary = inv.item(String(pr.id))
	if op == "item.hasData":
		return not it.is_empty()
	if it.is_empty():
		return null
	var prop := String(args[1])
	var owner := String(pr.owner)
	var id := String(pr.id)
	match prop:
		"condition":
			if String(it.kind) == "light":
				var lt = main.state.refs.get(sid, {}).get("light_time") if not pr.has("ref") else null
				return float(lt) if lt != null else float(it.rec.get("time", 0))
			if not inv.has_item_health(String(it.kind), it.rec):
				return null
			if op == "item.data":
				var slot := _equipped_slot(owner, id)
				if slot >= 0:
					return float(main.combat.item_health(main.combat.equipment(host._fighter(owner)).get(slot, {})))
				if pr.has("ref"):
					var rc = main.state.refs.get(sid, {}).get("health")
					if rc == null and not sid.begins_with("lua#"):
						rc = host._ref_extra(sid).get("health")
					return float(rc) if rc != null else inv.item_charge(id)
				return inv.item_charge(id)
			var v := maxf(0.0, float(args[2]))
			var slot2 := _equipped_slot(owner, id)
			if slot2 >= 0:
				main.combat._set_item_health(host._fighter(owner), slot2, floorf(v))
			elif pr.has("ref"):
				main.state._entry(sid)["health"] = int(v)
			elif owner != "":
				var new_id: String = inv.charged_id(id, floorf(v), inv.max_charge(it.rec))
				inv.change_state(owner, host._owner_rec(owner), id, new_id)
			return null
		"enchantmentCharge":
			var en := String(it.rec.get("enchant", ""))
			if en.is_empty():
				return null
			var ench: Dictionary = main.builder.actors.record("enchantment", en.to_lower())
			var full: float = float(main.magic.enchantment_charge(ench)) if main.magic != null and not ench.is_empty() else 0.0
			var st: Dictionary = main.player_stats() if owner == "player" else main.combat._actor_state({"sid": owner if owner != "" else sid})
			if not st.get("item_charge") is Dictionary:
				st["item_charge"] = {}
			if op == "item.data":
				return float(st.item_charge.get(id, full))
			if args[2] == null:
				st.item_charge.erase(id)
			else:
				st.item_charge[id] = maxf(0.0, float(args[2]))
			return null
		"soul":
			var base := id.get_slice("#", 0)
			if pr.has("ref"):
				# CellRef::getSoul/setSoul referencji w świecie: nadpisanie w GameState albo XSOL z danych
				var ov: Dictionary = main.state.refs.get(sid, {})
				if op == "item.data":
					if ov.has("soul"):
						return ov.soul if String(ov.soul) != "" else null
					var xs := String(host._ref_extra(sid).get("soul", ""))
					if xs == "" and base.contains("@"):
						xs = base.get_slice("@", 1)
					return xs.to_lower() if xs != "" else null
				if args[2] != null and main.builder.actors.record("creature", String(args[2]).to_lower()).is_empty():
					return _ext_err("Cannot use non-existent creature as a soul: " + String(args[2]))
				main.state._entry(sid)["soul"] = String(args[2]).to_lower() if args[2] != null else ""
				return null
			if op == "item.data":
				return base.get_slice("@", 1) if base.contains("@") else null
			var b0 := base.get_slice("@", 0)
			var nid := b0
			if args[2] != null:
				if main.builder.actors.record("creature", String(args[2]).to_lower()).is_empty():
					return _ext_err("Cannot use non-existent creature as a soul: " + String(args[2]))
				nid = b0 + "@" + String(args[2]).to_lower()
			if owner != "":
				inv.change_state(owner, host._owner_rec(owner), id, nid)
			return null
	return null

func _equipped_slot(owner: String, id: String) -> int:
	if owner.is_empty():
		return -1
	var f: Dictionary = host._fighter(owner)
	if f.is_empty():
		return -1
	var eq: Dictionary = main.combat.equipment(f)
	for s in eq:
		if String(eq[s].get("id", "")).to_lower() == id.to_lower():
			return int(s)
	return -1

## types/lockable.cpp lock/unlock (CellRef::setLocked, setLockLevel).
func _lock_op(op: String, args: Array) -> Variant:
	var sid := String(args[0])
	var base := int(host._ref_extra(sid).get("lock_level", 0))
	var cur: int = main.state.lock_of(sid, base)
	if op == "lockable.lock":
		var level := 1
		if args.size() > 1 and args[1] != null:
			level = int(args[1])
		elif cur < 0:
			level = -cur
		elif cur > 0:
			level = cur
		var e: Dictionary = main.state._entry(sid)
		e["lock"] = level
		e["locked"] = true
		main.state.ref_changed.emit(sid)
	else:
		if not main.state.is_locked(sid, host._ref_extra(sid)):
			return null
		var e2: Dictionary = main.state._entry(sid)
		e2["lock"] = -cur
		e2["locked"] = false
		main.state.ref_changed.emit(sid)
	return null

## Animation::hasAnimation (TextKeyMap::hasGroupStart): czy źródło animacji zna grupę.
static func has_group_start(ap: AnimationPlayer, g: String) -> bool:
	# TextKeyMap::mGroups: grupa istnieje, gdy ma jakikolwiek klucz „grupa: …”. Grupy broni i czarów mają tylko „chop start”,
	# „equip start”, „self start” – wymóg samego „start” blokował ich odtwarzanie przez Lua (NPC zastygał w zamachu)
	return ap != null and ap.has_animation(g) and not (ap.get_animation(g).get_meta("mw_text_keys", []) as Array).is_empty()

## Animation::isLoopingAnimation bez kluczy „loop start”: grupa bazowa (bez skrótu broni) na liście pętli.
func _group_loops(g: String) -> bool:
	var suffix := 0
	for sfx in WEAPON_SHORT_GROUPS:
		if sfx.length() > suffix and g.ends_with(sfx):
			suffix = sfx.length()
	return g.substr(0, g.length() - suffix) in LOOPING_GROUPS

## Grupa grana jako podstawa (AnimationPlayer – bezczynność, ruch, skok), czyli stan kontrolera postaci OpenMW.
static func _base_anim(ap: AnimationPlayer, g: String) -> bool:
	return g != "" and MWActorVisual.movement_group_of(String(ap.current_animation)).to_lower() == g

func _anim_op(op: String, args: Array) -> Variant:
	var sid := String(args[0])
	if not main.state.is_enabled(sid) and sid != "player" and not sid.begins_with("lua#") and not sid.begins_with("inv|"):
		return _ext_err("Can't use a disabled object")
	if op == "anim.enableLua":
		# Actors::enableLuaAnimations: bez błędu, gdy obiekt nie ma CharacterControllera/animacji
		var eap := _anim_player(sid)
		_lua_anim_actor(sid, AnimLayersScript.of(eap) if eap != null else null, bool(args[1]))
		return null
	var ap := _anim_player(sid)
	if op == "anim.has":
		return ap != null or _anim_model(sid) != null
	if ap == null:
		var mdl := _anim_model(sid)
		if mdl == null:
			return _ext_err("Object has no animation")
		if op != "anim.query":
			return null                                  # brak grup – disable, adjustSpeedMult, play bez skutku
		match String(args[1]):
			"hasGroup", "isPlaying": return false
			"hasBone":
				var bn := String(args[2]).to_lower()
				return mdl.find_children("*", "Node3D", true, false).any(func(x): return String(x.name).to_lower() == bn)
			"isLooping": return _group_loops(String(args[2]))
			"activeGroup": return ""
		return null
	var la = AnimLayersScript.of(ap)
	match op:
		"anim.query":
			var what := String(args[1])
			# mStates/TextKeyMap: wyszukiwanie po dokładnej nazwie (klucze zapisane małymi literami)
			var g := String(args[2]) if args[2] is String else ""
			match what:
				"hasGroup": return has_group_start(ap, g)
				"hasBone":
					var sk: Skeleton3D = la.skeleton
					if sk == null:
						return false
					var want := String(args[2]).to_lower()       # NodeMap – bez rozróżniania wielkości liter
					for bi in sk.get_bone_count():
						if sk.get_bone_name(bi).to_lower() == want:
							return true
					return false
				"textKeyTime":
					# „grupa: klucz” – czas w pliku KF (Animation::getTextKeyTime)
					var full := String(args[2]).to_lower()
					var c := full.find(": ")
					if c < 0:
						return null
					var t: float = la.key_time_abs(full.substr(0, c), full.substr(c + 2))
					return t if t >= 0.0 else null
				"isPlaying":
					return la.is_playing(g) if la.states.has(g) else (_base_anim(ap, g) and ap.is_playing())
				"currentTime":
					if not la.states.has(g) and _base_anim(ap, g):
						return la.clip_time_abs(g, ap.current_animation_position)
					var ct: float = la.current_time_abs(g) if la.states.has(g) else -1.0
					return ct if ct >= 0.0 else null
				"isLooping":
					if la.key_time(g, "loop start") >= 0.0:
						return true
					return _group_loops(g)
				"completion":
					if not la.states.has(g):
						if not _base_anim(ap, g):
							return null
						if String(ap.current_animation).to_lower() != g:     # wstęp („start” → „loop start”) przed pętlą
							return clampf(ap.current_animation_position / maxf(ap.current_animation_length + ap.get_animation(g).length, 0.001), 0.0, 1.0)
						var bs: Dictionary = la._reset_state(g, ap.get_animation(g).get_meta("mw_text_keys", []), "start", "stop", 0.0, true)
						var b0 := float(bs.get("start", 0.0))
						var b1 := float(bs.get("stop", ap.current_animation_length))
						return clampf((ap.current_animation_position - b0) / (b1 - b0), 0.0, 1.0) if b1 > b0 else 1.0
					var info: Dictionary = la.get_info(g)
					return float(info.complete) if not info.is_empty() else null
				"loopCount":
					if not la.states.has(g):
						# CharacterController: bezczynność i ruch z numeric_limits<uint32_t>::max() powtórzeń
						return 4294967295 if _base_anim(ap, g) else null
					var info2: Dictionary = la.get_info(g)
					return int(info2.loops) if not info2.is_empty() else null
				"speed":
					var st = la.states.get(g)
					if st == null and _base_anim(ap, g):
						return ap.speed_scale
					return float(st.speed) if st != null else null
				"activeGroup":
					var ag: String = la.get_active_group(int(args[2]))
					return ag if ag != "" else MWActorVisual.movement_group_of(String(ap.current_animation)).to_lower()   # podstawa: bezczynność, ruch
		"anim.cancel":
			if la.states.has(String(args[1])):
				la.disable(String(args[1]))
			elif _base_anim(ap, String(args[1])):
				ap.seek(0.0)                             # kontroler wznawia bezczynność/ruch od początku
			return null
		"anim.setLooping":
			la.set_looping_enabled(String(args[1]), bool(args[2]))
			return null
		"anim.setSpeed":
			var st = la.states.get(String(args[1]))
			if st != null:
				st.speed = float(args[2])                        # Animation::adjustSpeedMult
			elif _base_anim(ap, String(args[1])):
				ap.speed_scale = float(args[2])
			return null
		"anim.playQueued":
			if not has_group_start(ap, String(args[1]).to_lower()):
				return null                      # playGroupLua: !hasAnimation(grupa) → false
			var q = AnimQueueScript.of(la, _is_actor_sid(sid))
			q.looping_check = func(g): return bool(_anim_op("anim.query", [sid, "isLooping", g]))
			var qo: Dictionary = args[2]
			q.play_group_lua(String(args[1]), float(qo.get("speed", 1.0)), String(qo.get("startKey", "start")),
				String(qo.get("stopKey", "stop")), int(qo.get("loops", 0)), bool(qo.get("forceLoop", false)))
			return null
		"anim.clearQueue":
			var q2 = AnimQueueScript.of(la, _is_actor_sid(sid))
			q2.clear(bool(args[1]))
			return null
		"anim.skip":
			la.skip_frame = true
			la._register()
			return null
		"anim.addVfx":
			var vo: Dictionary = args[2]
			var holder: Node3D = main.player if sid == "player" else host._nodes.get(sid)
			var fx = main.spell_vfx.add_effect(holder, model_glb(String(args[1])), String(vo.get("vfxId", "")),
				bool(vo.get("loop", false)), String(vo.get("boneName", "")), String(vo.get("particleTextureOverride", "")),
				bool(vo.get("autoTransform", true)), _vfx_transform(vo.get("transform")))
			vfx_log.append(["addVfx", model_glb(String(args[1])), String(vo.get("vfxId", "")), fx != null])
			return null
		"anim.addGlow":
			# Animation::addSpellCastGlow(color, duration)
			var gn = main.player if sid == "player" else host._nodes.get(sid)
			var gm = gn.get_node_or_null("Model") if gn != null else null
			if gm == null:
				gm = gn
			if gm != null and main.models != null:
				preload("res://scripts/mw/mw_glow.gd").apply(gm, Color(float(args[1][0]), float(args[1][1]), float(args[1][2]), float(args[1][3])), main.models.data_root, float(args[2]))
			vfx_log.append(["addGlow", "", "", gm != null])
			return null
		"anim.removeVfx":
			var h2: Node3D = main.player if sid == "player" else host._nodes.get(sid)
			Vfx.remove(h2, String(args[1]))
			vfx_log.append(["removeVfx", "", String(args[1]), true])
			return null
		"anim.removeAllVfx":
			var h3: Node3D = main.player if sid == "player" else host._nodes.get(sid)
			Vfx.remove(h3, "", true)
			vfx_log.append(["removeAllVfx", "", "", true])
			return null
		"anim.play":
			var o: Dictionary = args[2]
			var g := String(args[1])
			if not has_group_start(ap, g.to_lower()):
				return null                      # Animation::play: brak źródła grupy – bez stanu
			var force_loop := bool(o.get("forceLoop", false)) or bool(_anim_op("anim.query", [sid, "isLooping", g]))
			la.play(g, o.priority, int(o.get("blendMask", 15)), bool(o.get("autoDisable", true)), float(o.get("speed", 1.0)),
				String(o.get("startKey", "start")).to_lower(), String(o.get("stopKey", "stop")).to_lower(),
				float(o.get("startPoint", 0.0)), int(o.get("loops", 0)), force_loop)
			return null
	return NOPE

# =============================================================================================================
# core.GameObject.getBoundingBox, core.Cell.pathGrid, core.land (blok C)
# =============================================================================================================

## RenderingManager::getCullSafeBoundingBox: AABB świata (MW) widocznych siatek węzła obiektu → [środek, połowa].
func _bounding_box(id: String) -> Variant:
	host._rebuild_nodes()
	var n = main.player if id == "player" else host._nodes.get(id)
	if not (n is Node3D):
		return null
	var have := false
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	for mi in (n as Node).find_children("*", "VisualInstance3D", true, false):
		var vi := mi as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var wb: AABB = vi.global_transform * vi.get_aabb()
		for k in 8:
			var p := MWCoords.godot_to_mw(wb.get_endpoint(k))
			if not have:
				lo = p
				hi = p
				have = true
			else:
				lo = lo.min(p)
				hi = hi.max(p)
	if not have:
		var p := MWCoords.godot_to_mw((n as Node3D).global_position)
		return [p.x, p.y, p.z, 0.0, 0.0, 0.0]
	var c := (lo + hi) * 0.5
	var h := (hi - lo) * 0.5
	return [c.x, c.y, c.z, h.x, h.y, h.z]

## ESM::Pathgrid komórki: punkty względem początku komórki (zewnętrzna – róg południowo-zachodni), flagi auto,
## krawędzie z rekordu; nil – brak siatki albo pusta.
func _cell_pathgrid(cell_id: String) -> Variant:
	var key: String = host._cell_key(cell_id)
	var c: Dictionary = main.db.get_cell(key) if not main.db.find_cell(key).is_empty() else {}
	var pg: Dictionary = c.get("pathgrid", {})
	var pts: Array = pg.get("points", [])
	if pts.is_empty():
		return null
	var ox := 0.0
	var oy := 0.0
	if key.begins_with("ext:"):
		var g := key.substr(4).split(",")
		ox = float(g[0]) * 8192.0
		oy = float(g[1]) * 8192.0
	var rel := []
	for p in pts:
		rel.append([float(p[0]) - ox, float(p[1]) - oy, float(p[2])])
	return {"points": rel, "auto": pg.get("auto", []), "edges": pg.get("edges", [])}

func _land_terrain(gx: int, gy: int) -> Variant:
	var key: String = main.db.exterior_key(Vector2i(gx, gy))
	var c: Dictionary = main.db.find_cell(key)
	if c.is_empty():
		if main.db.exterior_in_data(Vector2i(gx, gy)) and main.db.esm_exteriors != null:
			return "Terrain of cell %d,%d is not in the converted data" % [gx, gy]
		return {}                                   # komórka bez danych: teren domyślny (ESM::Land::DEFAULT_HEIGHT)
	var full: Dictionary = main.db.get_cell(key)
	if full.get("terrain") == null:
		return {}
	return main.db.get_terrain(full.terrain)

## World::getTerrainHeightAt (ESMTerrain::Storage::getHeightAt): wysokość terenu komórki; bez LAND – −2048.
func _land_height(x: float, y: float) -> Variant:
	var gx := int(floor(x / 8192.0))
	var gy := int(floor(y / 8192.0))
	var t = _land_terrain(gx, gy)
	if t is String:
		return t
	if (t as Dictionary).is_empty() or t.get("heights_f32_b64") == null:
		return main.db.LAND_DEFAULT_HEIGHT
	var o: Array = t["origin_godot"]
	var local := MWCoords.mw_to_godot(Vector3(x, y, 0.0)) - Vector3(float(o[0]), float(o[1]), float(o[2]))
	return MWTerrain.height_at(t, local) * MWCoords.UNITS_PER_METER

## landbindings getTextureAt: pozycja przesunięta o ¼ teksela (−x, +y), indeks VTEX w siatce 16×16; 0 – brak
## wyniku (tekstura podstawowa); nazwa LTEX i plik treści rekordu LAND.
func _land_texture(x: float, y: float) -> Variant:
	var off := (8192.0 / 16.0) * 0.25
	var cx := x - off
	var cy := y + off
	var gx := int(floor(cx / 8192.0))
	var gy := int(floor(cy / 8192.0))
	var t = _land_terrain(gx, gy)
	if t is String:
		return t
	if (t as Dictionary).is_empty() or not t.has("vtex"):
		return null
	var nx := (cx - gx * 8192.0) / 8192.0
	var ny := (cy - gy * 8192.0) / 8192.0
	var sx := clampi(int(nx * 16.0), 0, 15)
	var sy := clampi(int(ny * 16.0), 0, 15)
	var v := int((t.vtex as Array)[sy * 16 + sx])
	if v == 0:
		return null
	var name = (t.get("ltex_names", {}) as Dictionary).get(str(v))
	if name == null:
		return null
	return [String(name), String(t.get("source", ""))]


# --- core.dialogue (dialoguebindings.cpp): rekordy DIAL/INFO z world/records/dialogue.json ----------------------

const DIAL_TYPE_NAMES := ["topic", "voice", "greeting", "persuasion", "journal"]

func _dialogue_data() -> Dictionary:
	if main.get("dialogue") == null or main.dialogue == null:
		return {}
	return main.dialogue._load()

## FilteredDialogueStore: identyfikatory dialogów danego typu (ESM::Dialogue::Type) w kolejności Store<Dialogue>
## (mShared posortowane wg RefId – bez względu na wielkość liter).
func _dialogue_ids(type_name: String) -> Array:
	var d := _dialogue_data()
	if not is_same(d, _dial_ids_src) or d.size() != _dial_ids_size:
		_dial_ids_src = d
		_dial_ids_size = d.size()
		_dial_ids.clear()
	if _dial_ids.has(type_name):
		return _dial_ids[type_name]
	var out := []
	for k in d:
		if d[k] is Dictionary and String(d[k].get("type", "")) == type_name:
			out.append(String(k).to_lower())
	out.sort()
	_dial_ids[type_name] = out
	return out

var _dial_ids := {}                   # typ → identyfikatory (magazyn dialogów nie zmienia się w trakcie gry)
var _dial_ids_src = null
var _dial_ids_size := -1

func _dialogue_get(key: String) -> Variant:
	var d := _dialogue_data()
	var r = d.get(key.to_lower())
	if not (r is Dictionary):
		return null
	return {"key": key.to_lower(), "name": String(r.get("id", key)), "type": String(r.get("type", "")), "shown": r.get("shown"),
		"infos": r.get("infos", [])}


# --- types.Actor.spells / activeSpells / zaznaczona magia (magicbindings.cpp) -------------------------------------

func _spell_list(f: Dictionary) -> Array:
	if f.kind == "player":
		var sp = main.player_stats().get("spells", [])
		return (sp as Array).map(func(x): return String(x).to_lower()) if sp is Array else []
	return main.magic.actor_spells(f).map(func(x): return String(x).to_lower()) if main.magic != null else []

## Spells::remove(spell, false) – tylko ten aktor
func _spell_remove(f: Dictionary, spid: String) -> void:
	if main.magic != null:
		main.magic.remove_spell(f, spid, false)

## ActiveSpellParams → słownik dla Lua (tylko efekty z Flag_Applied – ActiveSpell.effects)
func _active_entry(e: Dictionary) -> Dictionary:
	var fx := []
	for x in e.get("effects", []):
		if not bool(x.get("applied", false)):
			continue
		fx.append({"effect": int(x.get("effect", -1)), "index": int(x.get("index", 0)), "skill": int(x.get("skill", -1)),
			"attribute": int(x.get("attribute", -1)), "magnitude": float(x.get("magnitude", 0.0)),
			"min": float(x.get("min", 0.0)), "max": float(x.get("max", 0.0)), "duration": float(x.get("duration", 0.0)),
			"time_left": float(x.get("time_left", 0.0))})
	var kind := String(e.get("kind", "spell"))
	return {"id": String(e.get("id", "")).to_lower(), "name": String(e.get("name", "")), "kind": kind,
		"caster": host._alias(String(e.get("caster", ""))), "item": String(e.get("item_sid", "")),
		"aid": String(e.get("aid", "")), "temporary": bool(e.get("temporary", true)),
		"stackable": bool(e.get("stackable", kind in ["potion", "ingredient"])), "effects": fx,
		"equipment": bool(e.get("equipment", false)), "base_values": bool(e.get("base_values", false))}

## applyEffectParams: wielkości i czas podane przez skrypt.
static func _effect_params(d: Dictionary, p: Dictionary) -> void:
	for k in ["min", "max", "duration"]:
		if p.get(k) != null:
			d[k] = maxi(0, int(p[k])) if k == "duration" else int(p[k])

func _hit_state(sid: String) -> Dictionary:
	if sid == "player":
		return main.player_stats()
	var f: Dictionary = host._fighter(sid)
	return main.combat._actor_state(f) if not f.is_empty() and main.combat != null else {}

## Identyfikator ActiveSpellParams (ESMStore::generateId – licznik wspólny z createRecord)
func _ensure_aid(e: Dictionary) -> String:
	if String(e.get("aid", "")) == "":
		e["aid"] = "Generated:0x%x" % (int(main.state.created_next) - 1)
		main.state.created_next = int(main.state.created_next) + 1
	return String(e.aid)

## ActiveSpells::addSpell odkłada czar do mQueue – activeSpells pokazuje go dopiero po ActiveSpells::update (następna
## klatka). Skrypty na tym polegają: Tamriel Data uznaje czary aktora widoczne przy pierwszym spotkaniu za stare, więc
## czar dodany nowemu stworzeniu w tej samej klatce (Wabbajack) nigdy by się nie skończył. {aid: klatka dodania}
var _queued := {}

func _is_queued(e: Dictionary) -> bool:
	if _queued.is_empty() or not _queued.has(e.get("aid", "")):
		return false
	if int(_queued[e.aid]) == Engine.get_process_frames():
		return true
	_queued.erase(e.aid)
	return false

## Numer listy czarów aktora bez czarów czasowych: nowy, gdy zmieni się cokolwiek, z czego lista powstaje (mapa efektów
## MWMagic.effects ma pełny klucz: czary, ekwipunek, śmierć…; do tego założone jawnie i światło w ręce). null – aktor
## ma działające czary (czas, wielkość zmieniają się co klatkę) albo jest graczem.
var _act_tok := {}
var _act_next := 0

func _active_token(f: Dictionary, sid: String) -> Variant:
	if main.magic == null or f.kind == "player":
		return null
	var st = main.state.actors.get(sid)
	if st is Dictionary and not (st.get("active_spells", []) as Array).is_empty():
		_act_tok.erase(sid)
		return null
	var fx: Dictionary = main.magic.effects(f)
	var av = main.builder.actors
	var eset = st.get("equip_set") if st is Dictionary else null
	var c = _act_tok.get(sid)
	var fight := bool(av.fighting.get(sid, false))
	if c != null and is_same(c[0], fx) and c[1] == eset and c[2] == av.torches and c[3] == fight:
		return c[4]
	_act_next += 1
	_act_tok[sid] = [fx, eset.duplicate() if eset is Dictionary else eset, av.torches, fight, _act_next]
	return _act_next

## api.lua activeTokens: numery list działających czarów podanych aktorów (bez tych, których lista zmienia się co klatkę).
func active_tokens(ids: Array) -> Dictionary:
	var out := {}
	var fr := Engine.get_process_frames()
	var i := 0
	for id in ids:
		i += 1
		if out.has(id):
			continue
		var sid := String(host._resolve_arg(id)) if String(id).begins_with("lua#") else String(id)
		# aktor poza zasięgiem przetwarzania (nieaktywny), bez działających czarów i chorób: numer listy bez zmian, dopóki
		# nie zmienią się dane, z których powstaje (MWActorAI.is_dormant); pełne sprawdzenie i tak co 8. klatkę
		var c = _act_tok.get(sid)
		if c != null and (fr + i) % 8 != 0:
			var n = host._nodes.get(sid)
			if is_instance_valid(n) and main.ai.native.is_dormant(n):
				out[id] = c[4]
				continue
		var f: Dictionary = host._fighter(sid)
		if f.is_empty():
			continue
		var tok = _active_token(f, sid)
		if tok != null:
			out[id] = tok
	return out

func _spells_op(op: String, args: Array) -> Variant:
	var f: Dictionary = host._fighter(String(args[0]))
	if f.is_empty():
		# aktor usunięty ze świata (przywołanie po czasie, remove): OpenMW ma jeszcze jego Ptr – puste magazyny czarów
		# (typ sprawdza warstwa Lua: checkType)
		match op:
			"spells.list": return []
			"active.list": return {"tok": null, "list": []}
			"active.isActive", "spells.canUsePower": return false
			"active.byId": return null
			"active.remove", "active.add", "spells.selected", "spells.selectedItem": return null
		return host._err("Actor expected")
	match op:
		"spells.list": return _spell_list(f)
		"spells.add":
			if main.magic != null:
				main.magic.add_spell(f, String(args[1]).to_lower(), false)
			return null
		"spells.remove":
			_spell_remove(f, String(args[1]).to_lower())
			return null
		"spells.clear":
			for spid in _spell_list(f):
				_spell_remove(f, spid)
			return null
		"spells.canUsePower":
			return main.magic != null and main.magic.can_use_power(f, String(args[1]).to_lower())
		"spells.selected":
			if f.kind == "player":
				var sel: Dictionary = main.selected_magic()
				return String(sel.id) if String(sel.get("kind", "")) == "spell" else null
			var ast0: Dictionary = main.combat._actor_state(f)
			return ast0.get("selected_spell")
		"spells.select":
			var spid2 = args[1]
			if spid2 != null and not String(spid2).to_lower() in _spell_list(f):
				return host._err("Actor doesn't know spell \"%s\"" % String(spid2))
			if f.kind == "player":
				if spid2 == null:
					main.player_stats().erase("selected_magic")
				else:
					main.select_magic("spell", String(spid2))
			else:
				var ast1: Dictionary = main.combat._actor_state(f)
				ast1.erase("selected_item")
				if spid2 == null:
					ast1.erase("selected_spell")
				else:
					ast1["selected_spell"] = String(spid2).to_lower()
			return null
		"spells.selectedItem":
			var rid := ""
			if f.kind == "player":
				var sel2: Dictionary = main.selected_magic()
				rid = String(sel2.id) if String(sel2.get("kind", "")) == "item" else ""
			else:
				rid = String(main.combat._actor_state(f).get("selected_item", ""))
			return host._inv_find(String(args[0]), rid) if rid != "" else null
		"spells.selectItem":
			var rid2 := String(args[1]).to_lower()
			if f.kind == "player":
				if rid2 == "":
					main.player_stats().erase("selected_magic")
				else:
					main.select_magic("item", rid2)
			else:
				var ast2: Dictionary = main.combat._actor_state(f)
				if rid2 == "":
					ast2.erase("selected_item")
				else:
					ast2["selected_item"] = rid2
			return null
		"active.list":
			# {tok, list}; true – lista bez zmian od numeru podanego przez Lua
			var tok = _active_token(f, String(args[0]))
			if tok != null and args.size() > 1 and int(args[1]) == int(tok):
				return true
			var out := []
			if main.magic != null:
				for e in main.magic.all_active(f):
					if _is_queued(e):
						continue
					_ensure_aid(e)
					var en := _active_entry(e)
					if en.equipment:
						var iref = host._inv_find(String(args[0]), String(e.get("item_id", "")))
						en.item = String(iref) if iref != null else ""
					out.append(en)
			return {"tok": tok, "list": out}
		"active.byId":
			if main.magic != null:
				for e in main.magic.all_active(f):
					if String(e.get("aid", "")) == String(args[1]) and not _is_queued(e):
						return _active_entry(e)
			return null
		"active.isActive":
			var key := String(args[1]).to_lower()
			if main.magic != null:
				for e in main.magic.all_active(f):
					if String(e.get("id", "")).to_lower() == key and not _is_queued(e):
						return true
			return false
		"active.remove":
			if main.magic == null:
				return null
			for e in main.magic.all_active(f):
				if _ensure_aid(e) == String(args[1]):
					if not bool(e.get("temporary", true)):
						return host._err("Can only remove temporary effects.")
					for x in e.get("effects", []):
						x["time_left"] = 0.0
					main.magic.invalidate_effects(String(f.get("sid", "")))
					main.magic._cleanup(f)                   # ActiveSpells::purge działa od razu, także w pauzie
			return null
		"active.add":
			# ActorActiveSpells.add: efekty z indeksami źródła (getNameAndMagicEffects), Flag_Lua | Flag_Temporary
			if main.magic == null:
				return null
			var o: Dictionary = args[1]
			var caster: Dictionary = host._fighter(String(host._resolve_arg(String(o.get("caster", ""))))) if String(o.get("caster", "")) != "" else {}
			var rid := String(o.get("id", "")).to_lower()
			# getNameAndMagicEffects: źródło wg typu rekordu (mikstura, składnik, przedmiot z zaklęciem, czar)
			var kind := "spell"
			var name := ""
			var srcfx := []
			for pair in [["potion", "potion"], ["ingredient", "ingredient"], ["armor", "enchantment"], ["book", "enchantment"],
					["clothing", "enchantment"], ["weapon", "enchantment"]]:
				var rec: Dictionary = host._record(pair[0], rid)
				if rec.is_empty():
					continue
				kind = pair[1]
				name = String(rec.get("name", ""))
				if kind == "enchantment":
					srcfx = host._record("enchantment", String(rec.get("enchant", "")).to_lower()).get("effects", [])
				else:
					srcfx = rec.get("effects", [])
				break
			if kind == "spell":
				var sp: Dictionary = host._record("spell", rid)
				if sp.is_empty():
					return host._err("Spell '\"%s\"' not found" % rid)
				name = String(sp.get("name", ""))
				srcfx = sp.get("effects", [])
			if o.has("name") and o.name != null:
				name = String(o.name)
			var src := {"id": rid, "name": name, "kind": kind, "stackable": bool(o.get("stackable", false))}
			var list := []
			var ev = o.get("effects", [])
			var idxs: Array = ev if ev is Array else ((ev as Dictionary).values() if ev is Dictionary else [])   # pusta tabela Lua → {}
			if idxs.is_empty():
				return host._err("Error:  Parameter 'effects': cannot be an empty list/table")
			if kind == "ingredient":
				var irec: Dictionary = host._record("ingredient", rid)
				for i in idxs:
					# 0.52: składnik – tylko tabele { index, magnitudeMin, magnitudeMax, duration } (rekord nie ma wielkości)
					if not (i is Dictionary):
						return host._err("Ingredient effects must be specified as tables")
					var ix := int(i.index)
					var ie: Dictionary = main.magic.ingredient_slot(irec, ix)
					if ie.is_empty() or int(ie.get("effect", -1)) < 0:
						return host._err("Ingredient has no effect at index %d" % ix)
					ie = ie.duplicate()
					ie["source_index"] = ix
					_effect_params(ie, i)
					list.append(ie)
			else:
				for i in idxs:
					var ix := int(i.index) if i is Dictionary else int(i)
					if ix < 0 or ix >= srcfx.size():
						return host._err("invalid effect index %d" % ix)
					var d: Dictionary = (srcfx[ix] as Dictionary).duplicate()
					d["source_index"] = ix
					if i is Dictionary:
						_effect_params(d, i)
					list.append(d)
			for d in list:
				# ActiveEffect::mFlags: Flag_Ignore_Resistances, Flag_Ignore_SpellAbsorption (odbicie – ignore_reflect)
				d["ignore_resist"] = bool(o.get("ignoreResistances", false))
				d["ignore_absorb"] = bool(o.get("ignoreSpellAbsorption", false))
			var tmp := {}
			src["lua"] = true
			src["aid"] = _ensure_aid(tmp)              # 0.52: add zwraca identyfikator ActiveSpellParams
			main.magic.inflict(f, caster, src, list, main.magic.records.record("spell", rid) if kind == "spell" else {}, true,
				bool(o.get("ignoreReflect", false)))
			for e in main.magic.active(f):
				if String(e.get("aid", "")) == String(src.aid):
					if String(o.get("item", "")) != "":
						e["item_sid"] = String(o.item)
					_queued[String(src.aid)] = Engine.get_process_frames()
			return src.aid
	return NOPE


# --- world.mwscript (mwscriptbindings.cpp): skrypty MWScript globalne i lokalne, zmienne lokalne -----------------

## Zmienne skryptu w kolejności Locals: short, long, float (kolejność deklaracji w każdej grupie)
func _mws_var_names(script_id: String) -> Array:
	var loc: Dictionary = main.scripts.script_rec(script_id).get("locals", {})
	var out := []
	for t in ["short", "long", "float"]:
		for n in loc:
			if String(loc[n]) == t:
				out.append(String(n))
	return out

func _mws_object(sid: String) -> Dictionary:
	return {"sid": sid, "base": host._base_of(sid), "node": main.player if sid == "player" else host._nodes.get(sid)}

func _mws_key(a: Array) -> String:
	# [scriptId, sid|null]: zmienne skryptu globalnego – „global:<id>”, lokalnego – sid obiektu
	return String(a[1]) if a.size() > 1 and a[1] != null and String(a[1]) != "" else "global:" + String(a[0]).to_lower()

func _mws_op(op: String, args: Array) -> Variant:
	if main.scripts == null:
		return null
	var sc = main.scripts
	match op:
		"mws.exists": return not sc.script_rec(String(args[0]).to_lower()).is_empty()
		"mws.start":
			sc.start(String(args[0]), String(args[1]) if args.size() > 1 and args[1] != null else "")
			return null
		"mws.stop":
			sc.stop(String(args[0]))
			return null
		"mws.runResult":
			# DialogueManager::executeScript(wynik odpowiedzi, aktor)
			var inf: Dictionary = (_dialogue_data().get(String(args[0]), {}).get("infos", []) as Array)[int(args[1]) - 1]
			var who := _mws_object(String(args[2]))
			who["script"] = String(main.db.get_object(String(who.base)).get("script", "")).to_lower()
			if sc.result_ok(inf):
				sc.run_dialogue(inf.get("result_body", []), who)
			return null
		"mws.runLocal":
			var ob := _mws_object(String(args[1]))
			var cx = sc.Ctx.new()
			cx.scr = String(args[0]).to_lower()
			cx.sid = String(ob.sid)
			cx.key = cx.sid
			cx.base = String(ob.base)
			cx.node = ob.node
			sc.run(cx)
			return null
		"mws.pauseLocal", "mws.resumeLocal":
			# RefData::setLocalScriptEnabled
			var ik := String(args[0]).to_lower() + "|" + String(args[1])
			if op == "mws.pauseLocal":
				sc.inactive[ik] = true
			else:
				sc.inactive.erase(ik)
			return null
		"mws.target":
			var tg: String = sc.global_target(String(args[0]))
			return tg if tg != "" else null
		"mws.global":
			# GlobalScripts::getScriptIfPresent: skrypt dodany (uruchomiony lub zatrzymany z zachowanymi zmiennymi)
			var gid := String(args[0]).to_lower()
			if sc.running(gid) or (sc._sc().locals as Dictionary).has("global:" + gid):
				return gid
			return null
		"mws.local":
			var sid := String(args[0])
			var base: String = host._base_of(sid)
			var scr := String(main.db.get_object(base).get("script", "")).to_lower()
			return scr if scr != "" else null
		"mws.running":
			if args.size() > 1 and args[1] != null:
				# LocalScripts::isRunning: obiekt w aktywnej komórce i skrypt nie wyłączony (inactive)
				return host._nodes.has(String(args[1])) and not sc.inactive.has(String(args[0]).to_lower() + "|" + String(args[1]))
			return sc.running(String(args[0]))
		"mws.vars":
			return _mws_var_names(String(args[0]))
		"mws.get":
			var names := _mws_var_names(String(args[0]))
			var name = args[2]
			if name is float or name is int:
				var i := int(name)
				if i < 1 or i > names.size():
					return null
				name = names[i - 1]
			name = String(name).to_lower()
			if not name in names:
				return null
			return float((sc._sc().locals.get(_mws_key(args), {}) as Dictionary).get(name, 0.0))
		"mws.set":
			var names2 := _mws_var_names(String(args[0]))
			var name2 = args[2]
			if name2 is float or name2 is int:
				var i2 := int(name2)
				if i2 < 1 or i2 > names2.size():
					return host._err("Index out of range in mwscript \"%s\"" % String(args[0]))
				name2 = names2[i2 - 1]
			name2 = String(name2).to_lower()
			if not name2 in names2:
				return host._err("No variable \"%s\" in mwscript \"%s\"" % [String(args[2]), String(args[0])])
			var loc: Dictionary = main.scripts.script_rec(String(args[0])).get("locals", {})
			var v := float(args[3])
			if String(loc.get(name2, "float")) != "float":
				v = float(int(v))
			sc._locals(_mws_key(args))[name2] = v
			return null
	return NOPE


# --- types.Player.quests / journal (player.cpp): stan dziennika MWDialogue portu ----------------------------------

func _journal_op(op: String, args: Array) -> Variant:
	var dlg = main.dialogue
	if dlg == null:
		return null
	var ds: Dictionary = dlg._ds()
	match op:
		"quests.list":
			# Journal::getQuests – zadania rozpoczęte (kolejność mapy: identyfikatory)
			var ids := []
			for k in ds.quests:
				ids.append(String(k).to_lower())
			ids.sort()
			return ids
		"quests.get":
			var q := String(args[0]).to_lower()
			var d = _dialogue_get(q)
			if d == null or String(d.type) != "journal":
				return null
			var started: bool = ds.quests.has(q)
			return {"id": q, "started": started, "stage": int(main.state.journal.get(q, 0)) if started else 0,
				"finished": bool(ds.quests.get(q, {}).get("finished", false)) if started else false}
		"quests.setStage":
			dlg.set_journal_index(String(args[0]), int(args[1]))
			return null
		"quests.setFinished":
			dlg._quest(String(args[0]).to_lower())["finished"] = bool(args[1])
			return null
		"quests.addEntry":
			var q2 := String(args[0]).to_lower()
			if dlg._journal_info(q2, int(args[1])).is_empty():
				return host._err("unknown journal index for topic \"%s\"" % String(args[0]))
			var who: Dictionary = host._fighter(String(args[2])) if args.size() > 2 and args[2] != null else {}
			dlg.add_entry(q2, int(args[1]), who)
			return null
		"journal.entries":
			var out := []
			for e in ds.get("entries", []):
				var qd = _dialogue_get(String(e.get("quest", "")))
				out.append({"id": String(e.get("info", "")).to_lower(), "text": String(e.get("text", "")),
					"questName": String(qd.name) if qd != null else String(e.get("quest", "")),
					"questId": String(e.get("quest", "")).to_lower(), "day": int(e.get("day", 0)),
					"month": int(e.get("month", 0)) + 1, "dayOfMonth": int(e.get("day_of_month", 0))})
			return out
		"journal.topics":
			var tout := []
			var keys: Array = ds.topics.keys()
			keys.sort()
			for t in keys:
				var dd = _dialogue_get(String(t))
				var ents := []
				for e in ds.topics[t]:
					ents.append({"id": String(e.get("info", "")).to_lower(), "text": String(e.get("text", "")),
						"actor": String(e.get("actor", ""))})
				tout.append({"id": String(t).to_lower(), "name": String(dd.name) if dd != null else String(t), "entries": ents})
			return tout
	return NOPE


# --- core.weather (weatherbindings.cpp) ------------------------------------------------------------------------
## Ustawienia pogód (MWWorld::Weather) żyją w MWWeather.wx – obliczenia pogody, dźwięki, opady i wiatr czytają je
## w każdej klatce, więc zmiana z Lua działa od razu (jak w OpenMW – bez zapisu w save).
const _WEATHER_COLOR_FIELDS := {"skyColor": "sky", "fogColor": "fog", "ambientColor": "ambient", "sunColor": "sun"}
const _TOD := ["sunrise", "day", "sunset", "night"]

static func _col4(c: Color) -> Array:
	return [c.r, c.g, c.b, c.a]

var _load_wm = null                # skrypty LOAD działają przed utworzeniem środowiska – pogody trafiają do MWWeather.content

func _weather_wm():
	if main.get("envr") != null and main.envr != null:
		return main.envr.wm
	if _load_wm == null:
		_load_wm = preload("res://scripts/mw/mw_weather.gd").new()
		_load_wm.load(main.db.data_root if main.get("db") != null and main.db != null else "")
	return _load_wm

func _weather_dict(wm, i: int) -> Dictionary:
	var d: Dictionary = wm.wset(i)
	var out := {"name": String(d.name), "scriptId": int(d.script_id), "recordId": String(wm.INI[clampi(i, 0, wm.INI.size() - 1)]).to_lower(), "shown": String(wm.INI[clampi(i, 0, wm.INI.size() - 1)]),
		"thunderSoundID": (d.thunder_sounds as Array).map(func(x): return String(x).to_lower()),
		"windSpeed": float(d.wind_speed), "cloudSpeed": float(d.cloud_speed), "cloudTexture": String(d.cloud_texture),
		"cloudsMaximumPercent": float(d.clouds_max), "isStorm": bool(d.is_storm),
		"stormDirection": [d.storm_direction.x, d.storm_direction.y, d.storm_direction.z], "glareView": float(d.glare_view),
		"rainSpeed": float(d.rain_speed), "rainEntranceSpeed": float(d.rain_entrance_speed), "rainEffect": String(d.rain_effect),
		"rainMaxRaindrops": int(d.rain_max_raindrops), "rainDiameter": float(d.rain_diameter),
		"rainThreshold": float(d.rain_threshold), "rainMaxHeight": float(d.rain_max_height),
		"rainMinHeight": float(d.rain_min_height), "rainLoopSoundID": String(d.rain_loop).to_lower(),
		"sunDiscSunsetColor": _col4(d.sun_disc_sunset), "ambientLoopSoundID": String(d.ambient_loop).to_lower(),
		"particleEffect": String(d.particle_effect), "distantLandFogFactor": float(d.dl_factor),
		"distantLandFogOffset": float(d.dl_offset), "transitionDelta": float(d.transition_delta),
		"thunderFrequency": float(d.thunder_frequency), "thunderThreshold": float(d.thunder_threshold),
		"flashDecrement": float(d.flash_decrement), "hasRipples": bool(d.ripples), "canUseTorches": bool(d.torches),
		"isOccluded": bool(d.occluded), "stormParticleRotation": [d.storm_rotation.x, d.storm_rotation.y, d.storm_rotation.z],
		"landFogDepth": (d.fog_depth as Array).duplicate()}
	for f in _WEATHER_COLOR_FIELDS:
		out[f] = (d[_WEATHER_COLOR_FIELDS[f]] as Array).map(func(c): return _col4(c))
	return out

func _weather_op(op: String, args: Array) -> Variant:
	var wm = _weather_wm()
	if wm == null:
		return null
	match op:
		"weather.count": return wm.NAMES.size()
		"weather.index":
			# WeatherManager::getWeather(RefId): mId == id (StringRefId nazwy, bez rozróżniania wielkości liter)
			var i: int = wm.index_of_record(String(args[0]))
			return i if i >= 0 else null
		"weather.get": return _weather_dict(wm, int(args[0]))
		"weather.set":
			var d: Dictionary = wm.wset(int(args[0]))
			var v = args[2]
			match String(args[1]):
				"windSpeed": d.wind_speed = float(v)
				"cloudSpeed": d.cloud_speed = float(v)
				"cloudTexture": d.cloud_texture = String(v)
				"cloudsMaximumPercent": d.clouds_max = float(v)
				"isStorm": d.is_storm = bool(v)
				"stormDirection": d.storm_direction = Vector3(float(v[0]), float(v[1]), float(v[2]))
				"glareView": d.glare_view = float(v)
				"rainSpeed": d.rain_speed = float(v)
				"rainEntranceSpeed": d.rain_entrance_speed = float(v)
				"rainEffect": d.rain_effect = String(v)
				"rainMaxRaindrops": d.rain_max_raindrops = int(v)
				"rainDiameter": d.rain_diameter = float(v)
				"rainThreshold": d.rain_threshold = float(v)
				"rainMaxHeight": d.rain_max_height = float(v)
				"rainMinHeight": d.rain_min_height = float(v)
				"rainLoopSoundID": d.rain_loop = String(v)
				"ambientLoopSoundID": d.ambient_loop = String(v)
				"sunDiscSunsetColor": d.sun_disc_sunset = Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
				"particleEffect": d.particle_effect = String(v)
				"distantLandFogFactor": d.dl_factor = float(v)
				"distantLandFogOffset": d.dl_offset = float(v)
				"transitionDelta": d.transition_delta = float(v)
				"thunderFrequency": d.thunder_frequency = float(v)
				"thunderThreshold": d.thunder_threshold = float(v)
				"flashDecrement": d.flash_decrement = float(v)
				"hasRipples": d.ripples = bool(v)
				"canUseTorches": d.torches = bool(v)
				"isOccluded": d.occluded = bool(v)
				"stormParticleRotation": d.storm_rotation = Vector3(float(v[0]), float(v[1]), float(v[2]))
				"name": d.name = String(v)
				"scriptId": d.script_id = int(v)
				"thunderSoundID": d.thunder_sounds = (v as Array).map(func(x): return String(x))
			return null
		"weather.contentBegin":
			wm.content_begin()
			return null
		"weather.contentEnd":
			wm.content_end()
			_load_wm = null
			return null
		"weather.contentNew":
			# kopia pogody (szablon) albo Weather::blank; zapis przez weather.set na nowym indeksie
			var src := int(args[1]) if args.size() > 1 and args[1] != null else -1
			wm.content_put(String(args[0]), (wm.wset(src) as Dictionary).duplicate(true) if src >= 0 else wm.blank_weather())
			return wm.index_of_record(String(args[0]))
		"weather.contentErase":
			wm.content_erase(String(args[0]))
			return null
		"weather.setTod":
			# TimeOfDayInterpolator<float|Vec4f>::set{Sunrise,Day,Sunset,Night}Value
			var d2: Dictionary = wm.wset(int(args[0]))
			var field := String(args[1])
			var k := _TOD.find(String(args[2]))
			if field == "landFogDepth":
				d2.fog_depth[k] = float(args[3])
			else:
				var c: Array = args[3]
				d2[_WEATHER_COLOR_FIELDS[field]][k] = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
			return null
		"weather.cellActive":
			# Scene::isCellActive (+ requireExterior: isExterior / isQuasiExterior)
			var key: String = host._cell_key(String(args[0]))
			if not main.loaded.has(key):
				return {"active": false}
			var ext := key.begins_with("ext:")
			var quasi := false
			if not ext:
				quasi = bool(main.db.get_cell(key).get("behave_like_exterior", false))
			return {"active": true, "exterior": ext or quasi}
		"weather.state":
			return {"current": int(wm.current), "next": int(wm.next_w), "transition": float(wm.transition),
				"wind": float(wm.wind_speed), "storm": [main.envr.storm_dir.x, main.envr.storm_dir.y, main.envr.storm_dir.z]}
		"weather.sunLight":
			# World::getSunLightPosition: położenie światła słońca (MW); wnętrze – (−1, 45°, 45°, 0)
			var hour := float(main.envr.game_hour)
			if bool(main.envr.interior):
				return [-1.0, deg_to_rad(45.0), deg_to_rad(45.0), 0.0]
			var sp: Vector3 = wm.sun_disc_direction_mw(hour) if bool(main.envr.match_sunlight_to_sun) else wm.sun_direction_mw(hour)
			return [sp.x, sp.y, sp.z, 0.0]
		"weather.moons":
			var out := []
			var names := ["Masser", "Secunda"]
			main.envr._moon_state_update()
			for i in 2:
				var st: Dictionary = main.envr.moon_states[i]
				out.append({"name": names[i], "phase": int(st.phase), "phaseValue": int(wm.MOON_PHASE_INT[int(st.phase)]), "alpha": float(st.alpha)})
			return out
		"weather.sunVisibility": return wm.glare_view()
		"weather.sunPercentage": return wm.sun_percentage(float(main.envr.game_hour))
		"weather.change":
			# WeatherManager::changeWeather(region, id) – jak ChangeWeather (MWScript)
			if main.get("scripts") != null and main.scripts != null and main.scripts.get("game") != null:
				main.scripts.game.change_weather(String(args[0]), int(args[1]))
			return null
	return null

## Macierz z Lua (jednostki i osie MW: przesunięcie, obrazy osi X, Y, Z) → transformacja węzła w Godocie.
static func _vfx_transform(m) -> Variant:
	if not (m is Array) or (m as Array).size() != 12:
		return null
	var v := func(i: int) -> Vector3: return Vector3(float(m[i]), float(m[i + 1]), float(m[i + 2]))
	# Godot (x, y, z) = MW (x, z, −y)
	var g := func(a: Vector3) -> Vector3: return Vector3(a.x, a.z, -a.y)
	return Transform3D(Basis(g.call(v.call(3)), g.call(v.call(9)), -g.call(v.call(6))), MWCoords.mw_to_godot(v.call(0)))

# --- 0.52: GameObject.saveState / setSaveState, world.getObjectsInRange / getObjectsByRecordId, getFocusRay --------

## Wpisy stanu gry obiektu (RefData::hasChanged: port trzyma tylko różnice względem danych).
func _state_entries(sid: String) -> Dictionary:
	var st = main.state
	var out := {}
	for k in ["refs", "inventories", "actors", "dynamic"]:
		var d: Dictionary = st.get(k)
		if d.has(sid):
			out[k] = d[sid]
	var loc: Dictionary = st.scripts.get("locals", {})
	if not (loc.get(sid, {}) as Dictionary).is_empty():
		out["locals"] = loc[sid]
	return out

func save_state(sid: String) -> bool:
	if sid == "player":
		return true
	var ov: Dictionary = main.state.save_override
	if ov.has(sid):
		if ov[sid] is bool:
			return true                      # setSaveState(true)
		if int(ov[sid]) == _state_entries(sid).hash():
			return false                     # setSaveState(false) i brak zmian od tej chwili
		ov.erase(sid)
	# RefData::setLuaScripts ustawia mChanged – obiekt z kontenerem skryptów lokalnych (drzwi, pojemniki, aktorzy)
	return not _state_entries(sid).is_empty() or host.runtime.has_local_scripts(host._alias(sid))

func set_save_state(sid: String, on: bool) -> void:
	if sid == "player":
		return
	var e := _state_entries(sid)
	if on:
		if e.is_empty():
			main.state.save_override[sid] = true
		else:
			main.state.save_override.erase(sid)
	else:
		main.state.save_override[sid] = e.hash()

## MechanicsManager::getObjectsInRange: aktorzy oraz obiekty z animacją (Class::useAnim – aktywatory, pojemniki,
## drzwi, światła) wczytanych komórek; odległość od położenia obiektu ≤ zasięg.
func objects_in_range(p: Array, radius: float) -> Array:
	var at := MWCoords.mw_to_godot(Vector3(float(p[0]), float(p[1]), float(p[2])))
	var r := radius / MWCoords.UNITS_PER_METER
	var out := []
	if main.player != null and main.player.global_position.distance_to(at) <= r:
		out.append("player")
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if not n is Node3D or n.is_queued_for_deletion() or bool(n.get_meta("mw_disabled", false)) \
					or (n as Node3D).global_position.distance_to(at) > r:
				continue
			var sid := String(n.get_meta("mw_sid", ""))
			if sid.is_empty():
				continue
			if n.has_meta("mw_actor") or String(main.db.get_object(String(n.get_meta("mw_base", ""))).get("type", "")) in ["ACTI", "CONT", "DOOR", "LIGH"]:
				out.append(host._alias(sid))
	return out

## WorldModel::getAll(id, przestrzeń, także niewczytane): obiekty rekordu we wszystkich komórkach.
func objects_by_record(id: String, space, loaded_only: bool) -> Array:
	var out := []
	if id == "player":
		return ["player"]
	var keys := {}
	for k in main.loaded:
		keys[k] = true
	for k in main.far_cells:
		keys[k] = true
	for k in main.loaded_ever:
		keys[k] = true
	if not loaded_only:
		for c in main.db.cell_index():
			keys[String(c.get("key", ""))] = true
	var ws = String(space).to_lower() if space != null else ""
	for k in keys:
		if ws != "" and (String(k).trim_prefix("int:") if String(k).begins_with("int:") else "sys::default") != ws:
			continue
		if not main.loaded.has(k) and not _cell_has_base(String(k), id):
			continue
		for sid in host._cell_objects(String(k).substr(4) if String(k).begins_with("int:")
				else "Esm3ExteriorCell:" + String(k).substr(4).replace(",", ":"), null):
			if host._base_of(host._resolve_arg(sid)).to_lower() == id and not sid in out:
				out.append(sid)
	return out

## CellStore::hasId bez wczytywania obiektów komórki: referencje z danych, przeniesione i utworzone w grze.
func _cell_has_base(key: String, id: String) -> bool:
	for r in main.db.get_cell(key).get("refs", []):
		if String(r.get("base", "")).to_lower() == id:
			return true
	for sid in main.state.dynamic:
		var d: Dictionary = main.state.dynamic[sid]
		if String(d.get("cell", "")) == key and String(d.get("base", "")).to_lower() == id:
			return true
	for r in main.state.moved_refs(key):
		if r is Dictionary and String(r.get("base", "")).to_lower() == id:
			return true
	return false
