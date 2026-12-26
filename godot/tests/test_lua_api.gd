extends SceneTree
## Etap 11B: testy regresji API Lua (zachowanie zgodne z OpenMW 0.51 – apps/openmw/mwlua; MTA dodatkowo porównany
## z oryginalnym OpenMW przez tools/lua_compare.py). Świat syntetyczny z mwg_actors.esp i mwg_lua.esp, skrypty
## testowe tests/data/lua (GLOBAL, NPC, CUSTOM) oraz fragmenty kodu w kontekście globalnym i lokalnym.
## godot --path godot -s res://tests/test_lua_api.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<godot>/tests/data/lua/mwgtest.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var logbuf := PackedStringArray()

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		logbuf.append_array(main.lua_host.take_log())

func G(code: String) -> Variant:
	return main.lua_host.runtime.run_global_snippet(code)

func L(sid: String, code: String) -> Variant:
	return main.lua_host.runtime.run_local_snippet(sid, code)

func _logged(prefix: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find("MWGTEST " + prefix + " ")
		if i >= 0:
			out.append(l.substr(i + 9 + prefix.length()))
	return out

func eq(a, b) -> bool:
	return typeof(a) == typeof(b) and a == b

func _err(v) -> String:
	return String(v.get("__error", "")) if v is Dictionary else ""

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(12)
	check(main.lua_host != null and main.lua_host.enabled, "środowisko Lua")
	if main.lua_host == null:
		_finish()
		return
	var guard := "mwg_actors.esp#9004"         # synth_guard: Synth Guild, ranga 1
	var villager := "mwg_actors.esp#9001"
	var chest := "mwg_actors.esp#9005"
	# --- cykl życia: onNewGame, onPlayerAdded, onActorActive ---------------------------------------------------
	check(_logged("newgame").size() == 1, "onNewGame raz (%s)" % [_logged("newgame")])
	check(_logged("playeradded") == ["player"], "onPlayerAdded(player) (%s)" % [_logged("playeradded")])
	var st = G("return require('openmw.interfaces') and nil")
	var counts = G("local w = require('openmw.world'); return #w.activeActors")
	check(counts is int and counts >= 8, "world.activeActors: gracz + NPC (%s)" % [counts])
	# --- openmw.core ------------------------------------------------------------------------------------------
	check(G("return require('openmw.core').API_REVISION") == 167, "core.API_REVISION 167")
	var t1 = G("return require('openmw.core').getSimulationTime()")
	await _frames(5)
	var t2 = G("return require('openmw.core').getSimulationTime()")
	check(float(t2) > float(t1), "core.getSimulationTime rośnie (%s → %s)" % [t1, t2])
	var gt = G("return require('openmw.core').getGameTime()")
	var exp_gt: float = (float(main.scripts.get_global("dayspassed")) * 24.0 + float(main.scripts.get_global("gamehour"))) * 3600.0
	check(absf(float(gt) - exp_gt) < 60.0, "core.getGameTime = (dni·24 + godzina)·3600 (%s / %s)" % [gt, exp_gt])
	check(G("return require('openmw.core').getGMST('fAlarmRadius')") == 2000, "core.getGMST float")
	check(G("return require('openmw.core').getGMST('fNoSuchSetting') == nil") == true, "core.getGMST brak → nil")
	check(eq(G("local c = require('openmw.core').contentFiles; return {c.has('MWG_ACTORS.ESP'), c.indexOf('mwg_actors.esp'), #c.list}"),
		[true, 4, 6]), "core.contentFiles – builtin.omwscripts, ESM, .omwscripts moda jak World::getContentFiles (%s)" % [G("local c = require('openmw.core').contentFiles; return {c.has('MWG_ACTORS.ESP'), c.indexOf('mwg_actors.esp'), #c.list}")])
	check(G("return require('openmw.core').isWorldPaused()") == false, "core.isWorldPaused")
	check(G("return require('openmw.core').getRealFrameDuration == nil") == true, "core.getRealFrameDuration brak w global")
	# --- obiekty ----------------------------------------------------------------------------------------------
	var code_obj := "local w = require('openmw.world'); local T = require('openmw.types'); local o; " + \
		"for _, a in ipairs(w.activeActors) do if a.id == '%s' then o = a end end; " % main.lua_host.lua_object_id(guard)
	var oi = G(code_obj + "return {o.recordId, o.type == T.NPC, T.Actor.objectIsInstance(o), T.Creature.objectIsInstance(o), o.contentFile, o.count, o.enabled, o.cell.name, o:isValid(), tostring(o):find('synth_guard') ~= nil}")
	check(str(oi) == str(["synth_guard", true, true, false, "mwg_actors.esp", 1, true, "Synthville", true, true]), "pola GameObject (%s)" % [oi])
	var pos = G(code_obj + "local p = o.position; return {p.x, p.y}")
	check(pos is Array and absf(float(pos[0]) - 2350.0) < 300.0 and absf(float(pos[1]) - 2700.0) < 300.0, "GameObject.position (%s)" % [pos])
	check(G(code_obj + "local w2 = require('openmw.world'); local o2; for _, a in ipairs(w2.activeActors) do if a.id == o.id then o2 = a end end; return o == o2") == true, "GameObject == po id")
	# --- types: frakcje, rekordy, inwentarz, ekwipunek ---------------------------------------------------------
	var fr = G(code_obj + "return {T.NPC.getFactions(o)[1], T.NPC.getFactionRank(o, 'Synth Guild'), T.NPC.getFactionRank(o, 'other')}")
	check(eq(fr, ["synth guild", 2, 0]), "NPC.getFactions/getFactionRank (indeks Lua) (%s)" % [fr])
	var rec = G(code_obj + "local r = T.NPC.record(o); return {r.id, r.race, r.primaryFaction, T.NPC.record('SYNTH_GUARD').id, T.Armor.record('synth_cuirass').type}")
	check(eq(rec, ["synth_guard", "synth elf", "synth guild", "synth_guard", 1]), "record() (%s)" % [rec])
	var inv = G(code_obj + "local i = T.Actor.inventory(o); local arm = i:getAll(T.Armor); return {#arm > 0, i:countOf('synth_cuirass'), i:find('synth_cuirass').recordId, i:find('synth_cuirass').parentContainer == o, i:find('nothing') == nil}")
	check(inv is Array and inv[0] == true and int(inv[1]) >= 1 and inv[2] == "synth_cuirass" and inv[3] == true and inv[4] == true, "Inventory: getAll/countOf/find/parentContainer (%s)" % [inv])
	var slot_err = G("return pcall(function() return require('openmw.types').Actor.EQUIPMENT_SLOT.NoSuchSlot end)")
	check(slot_err == false or (slot_err is Array and slot_err[0] == false), "EQUIPMENT_SLOT strict read-only (%s)" % [slot_err])
	var eq_cur = G(code_obj + "local e = T.Actor.getEquipment(o); return e[T.Actor.EQUIPMENT_SLOT.Cuirass] and e[T.Actor.EQUIPMENT_SLOT.Cuirass].recordId")
	check(eq_cur == "synth_cuirass", "getEquipment: kirys strażnika (%s)" % [eq_cur])
	var se_err = _err(G(code_obj + "T.Actor.setEquipment(o, {})"))
	check(se_err.contains("SelfObject"), "setEquipment w kontekście globalnym – błąd typu (%s)" % se_err)
	# lokalnie: self, nearby, setEquipment (opóźnione)
	var ls = L(guard, "local s = require('openmw.self'); local n = require('openmw.nearby'); local found = false; for _, a in ipairs(n.actors) do if a == s then found = true end end; return {s.recordId, s:isActive(), found, #n.players}")
	# SelfObject i LObject to różne usertype (różne __eq) – w OpenMW 0.51 `a == self` dla obiektu z nearby daje false
	# (porównanie partials: self == self.object → false)
	check(eq(ls, ["synth_guard", true, false, 1]), "openmw.self / nearby.actors (%s)" % [ls])
	var ls2 = L(guard, "local s = require('openmw.self'); local found = false; for _, a in ipairs(require('openmw.nearby').actors) do if a == s.object then found = true end end; return found")
	check(ls2 == true, "nearby.actors zawiera self.object (%s)" % [ls2])
	# statystyki AI i reputacja NPC: zapis z własnego skryptu lokalnego (StatUpdateAction) → mechanika portu
	L(guard, "local S=require('openmw.types').Actor.stats; local s=require('openmw.self'); S.ai.fight(s).base = 77; S.ai.flee(s).modifier = 5; require('openmw.types').NPC.stats.reputation(s).current = 12")
	await _frames(3)
	var gnode: Node = main.lua_host._nodes.get(guard)
	if gnode != null:
		var ga: Dictionary = main.dialogue.make_actor(gnode)
		check(main.dialogue.ai_setting(ga, "fight", false) == 77 and int(main.state.actors.get(guard, {}).get("ai_mod", {}).get("flee", 0)) == 5,
			"AIStat: podstawa i modyfikator w mechanice (Fight %d)" % main.dialogue.ai_setting(ga, "fight", false))
		check(main.dialogue.reputation_of(ga) == 12, "ReputationStat w stanie rozmów (%d)" % main.dialogue.reputation_of(ga))
		var rd = L(guard, "local S=require('openmw.types').Actor.stats; local s=require('openmw.self'); return S.ai.fight(s).modified .. '|' .. S.ai.flee(s).modified .. '|' .. require('openmw.types').NPC.stats.reputation(s).current")
		check(str(rd).begins_with("77|") and str(rd).ends_with("|12"), "odczyt po zapisie (%s)" % [rd])
		# atrybuty, umiejętności, statystyki dynamiczne i poziom NPC – zapis trafia do mechaniki portu (stats.cpp)
		var gf: Dictionary = main.lua_host._fighter(guard)
		var mh0: float = main.combat.max_health(gf)
		L(guard, "local T=require('openmw.types'); local s=require('openmw.self'); local A=T.Actor.stats; "
			+ "A.attributes.strength(s).base = 61; A.attributes.agility(s).modifier = -7; A.attributes.speed(s).damage = 4; "
			+ "T.NPC.stats.skills.longblade(s).base = 55; T.NPC.stats.skills.longblade(s).progress = 0.25; "
			+ "A.dynamic.health(s).modifier = 20; A.level(s).current = 17; A.level(s).progress = 3")
		await _frames(3)
		var at: Array = main.combat.attributes(gf)
		var rb: Array = main.combat._npc_stats(gf).attributes
		check(float(rb[0]) == 61.0, "AttributeStat.base → podstawa w walce (%s)" % rb[0])
		var ag = L(guard, "local s=require('openmw.self'); local a=require('openmw.types').Actor.stats.attributes.agility(s); return a.base .. '|' .. a.modifier .. '|' .. a.damage .. '|' .. a.modified")
		var agp: PackedStringArray = str(ag).split("|")
		check(agp.size() == 4 and float(agp[1]) == 0.0 and float(agp[2]) == 7.0 and is_equal_approx(float(agp[3]), float(agp[0]) - 7.0)
			and is_equal_approx(float(at[3]), float(agp[3])), "ujemny modyfikator → ubytek, walka widzi zmodyfikowaną (%s, walka %s)" % [ag, at[3]])
		var sp = L(guard, "local s=require('openmw.self'); local a=require('openmw.types').Actor.stats.attributes.speed(s); return a.damage .. '|' .. a.modified")
		check(str(sp).begins_with("4|"), "AttributeStat.damage (%s)" % [sp])
		check(is_equal_approx(main.combat.skill(gf, 5), 55.0), "SkillStat.base → umiejętność w walce (%s)" % main.combat.skill(gf, 5))
		var pr = L(guard, "return require('openmw.types').NPC.stats.skills.longblade(require('openmw.self')).progress")
		check(is_equal_approx(float(pr), 0.25), "SkillStat.progress (%s)" % [pr])
		check(is_equal_approx(main.combat.max_health(gf), mh0 + 20.0), "DynamicStat.modifier → maksimum zdrowia (%s → %s)" % [mh0, main.combat.max_health(gf)])
		# osobna partia: zmiana siły przelicza podstawę kondycji (CreatureStats::setAttribute)
		L(guard, "require('openmw.types').Actor.stats.dynamic.fatigue(require('openmw.self')).base = 333")
		await _frames(3)
		check(is_equal_approx(main.combat.max_fatigue(gf), 333.0), "DynamicStat.base → maksimum kondycji (%s)" % main.combat.max_fatigue(gf))
		var dy = L(guard, "local s=require('openmw.self'); local A=require('openmw.types').Actor.stats; return A.dynamic.health(s).modifier .. '|' .. A.dynamic.fatigue(s).base .. '|' .. A.level(s).current .. '|' .. A.level(s).progress")
		check(str(dy) == "20|333|17|3", "odczyt statystyk dynamicznych i poziomu (%s)" % [dy])
		var mws_stats = load("res://scripts/mw/mw_actor_stats.gd").new(main)
		check(mws_stats.get_level(gf) == 17, "LevelStat.current = GetLevel MWScript (%d)" % mws_stats.get_level(gf))
	else:
		check(false, "węzeł strażnika")
	L(guard, "local s = require('openmw.self'); local T = require('openmw.types'); local e = T.Actor.getEquipment(s); e[T.Actor.EQUIPMENT_SLOT.Cuirass] = nil; T.Actor.setEquipment(s, e)")
	var eq_same = G(code_obj + "local e = T.Actor.getEquipment(o); return e[T.Actor.EQUIPMENT_SLOT.Cuirass] ~= nil")
	check(eq_same == true, "setEquipment opóźnione – przed akcją bez zmian")
	await _frames(2)
	var eq_after = G(code_obj + "local e = T.Actor.getEquipment(o); return e[T.Actor.EQUIPMENT_SLOT.Cuirass] == nil")
	check(eq_after == true, "setEquipment po akcji: kirys zdjęty")
	check(_err(L(guard, "require('openmw.world')")).contains("not found") or _err(L(guard, "require('openmw.world')")) != "", "openmw.world niedostępny lokalnie")
	# --- world: createObject, moveInto, remove ------------------------------------------------------------------
	var before = G(code_obj + "return T.Actor.inventory(o):countOf('synth_helm')")
	var cobj = G(code_obj + "local it = require('openmw.world').createObject('synth_helm', 2); local r = {it.count, it.recordId, it.cell == nil}; it:moveInto(T.Actor.inventory(o)); r[4] = it.count; return r")
	check(eq(cobj, [2, "synth_helm", true, 0]), "createObject + moveInto: liczba zerowana od razu (%s)" % [cobj])
	check(G(code_obj + "return T.Actor.inventory(o):countOf('synth_helm')") == before, "moveInto opóźnione")
	await _frames(2)
	check(int(G(code_obj + "return T.Actor.inventory(o):countOf('synth_helm')")) == int(before) + 2, "moveInto po akcji: +2")
	# założony hełm to osobny stos (InventoryStore::stacks) – sprawdzany największy
	var rm = G(code_obj + "local it for _, x in ipairs(T.Actor.inventory(o):findAll('synth_helm')) do if it == nil or x.count > it.count then it = x end end; local n = it.count; local ok, e = pcall(function() it:remove(n + 3) end); it:remove(1); return {ok, it.count, n}")
	check(rm is Array and rm[0] == false and int(rm[2]) >= 2 and int(rm[1]) == int(rm[2]) - 1, "remove: walidacja liczby i natychmiastowa liczba (%s)" % [rm])
	await _frames(2)
	check(int(G(code_obj + "return T.Actor.inventory(o):countOf('synth_helm')")) == int(before) + 1, "remove po akcji")
	check(_err(G("require('openmw.world').createObject('no_such_record')")) != "", "createObject: nieznany rekord – błąd")
	# --- komórki ------------------------------------------------------------------------------------------------
	var cells = G("local w = require('openmw.world'); local c = w.getExteriorCell(0, 0); local i = w.getCellByName('Synthville, Test House'); return {c.isExterior, c.gridX, c.id, i.isExterior, i.id, c.worldSpaceId}")
	check(str(cells) == str([true, 0, "Esm3ExteriorCell:0:0", false, "synthville, test house", "sys::default"]), "Cell (%s)" % [cells])
	var cnt = G("local w = require('openmw.world'); local T = require('openmw.types'); return #w.getExteriorCell(0, 0):getAll(T.NPC)")
	check(int(cnt) >= 5, "Cell:getAll(types.NPC) (%s)" % [cnt])
	# --- MWScript: zmienne globalne -----------------------------------------------------------------------------
	var gv = G("local g = require('openmw.world').mwscript.getGlobalVariables(); g.synthbroken = 7; local ok = pcall(function() g.no_such_global = 1 end); return {g.synthbroken, ok, g.no_such_global}")
	check(gv is Array and int(gv[0]) == 7 and gv[1] == false and gv.size() == 2, "mwscript.getGlobalVariables (%s)" % [gv])
	check(int(main.scripts.get_global("synthbroken")) == 7, "zmienna globalna zapisana w MWScript")
	# --- zdarzenia: kolejka do następnej klatki, obiekty w danych ------------------------------------------------
	G("local w = require('openmw.world'); local o; for _, a in ipairs(w.activeActors) do if a.id == '%s' then o = a end end; require('openmw.core').sendGlobalEvent('mwgtest_ping', {n = 1, target = o})" % main.lua_host.lua_object_id(villager))
	check(_logged("ping").is_empty(), "zdarzenie globalne nie od razu")
	await _frames(5)
	check(_logged("ping") == ["1"], "zdarzenie globalne w następnej klatce (%s)" % [_logged("ping")])
	var back := _logged("back")
	check(back.size() == 1 and String(back[0]).begins_with("3 " + main.lua_host.lua_object_id(villager)), "zdarzenie lokalne + odpowiedź (%s)" % [back])
	# --- addScript (CUSTOM) z initData ---------------------------------------------------------------------------
	G(code_obj + "o:addScript('scripts/mwgtest/custom.lua', {value = 'x'})")
	var hs = G(code_obj + "return {o:hasScript('scripts/mwgtest/custom.lua'), o:hasScript('scripts/mwgtest/npc.lua'), pcall(function() o:addScript('scripts/mwgtest/npc.lua') end)}")
	check(hs is Array and hs[0] == true and hs[1] == true and hs[2] == false, "addScript/hasScript; skrypt bez CUSTOM – błąd (%s)" % [hs])
	await _frames(3)
	check(_logged("custom") == ["x@synth_guard"], "onInit(initData) skryptu CUSTOM (%s)" % [_logged("custom")])
	# nowy, jeszcze nieumieszczony aktor: kontener powstaje w addScript, interfejsy wbudowane już są
	var nid := String(G("local w = require('openmw.world'); MWG_P = w.createObject('synth_guard', 1); MWG_P:addScript('scripts/mwgtest/custom.lua', {value = 'p'}); return MWG_P.id"))
	var ltypes: Dictionary = main.lua_host.runtime.save().get("local_types", {})
	check(ltypes.values().any(func(t): return String(t[1]) == "synth_guard" and String(t[0]) == "NPC") and ltypes.size() == (main.lua_host.runtime.save().get("locals", {}) as Dictionary).size(),
		"zapis: typ każdego obiektu ze skryptami, także nieumieszczonego (%s, %s)" % [nid, ltypes])
	G("MWG_P:remove(); MWG_P = nil")
	await _frames(2)
	logbuf = PackedStringArray(Array(logbuf).filter(func(l): return not String(l).contains("p@synth_guard")))
	G("local w = require('openmw.world'); MWG_N = w.createObject('synth_guard', 1); MWG_N:addScript('scripts/mwgtest/custom.lua', {value = 'n'}); MWG_N:teleport(w.players[1].cell, w.players[1].position + require('openmw.util').vector3(0, 200, 0))")
	await _frames(5)
	check(_logged("custom") == ["x@synth_guard", "n@synth_guard"], "addScript przed teleport: interfaces.AI (%s)" % [_logged("custom")])
	G("MWG_N:remove()")
	G(code_obj + "o:removeScript('scripts/mwgtest/custom.lua')")
	check(G(code_obj + "return o:hasScript('scripts/mwgtest/custom.lua')") == false, "removeScript")
	# --- enabled: wyłączenie → nieaktywny (onInactive) ----------------------------------------------------------
	G("local w = require('openmw.world'); for _, a in ipairs(w.activeActors) do if a.id == '%s' then a.enabled = false end end" % main.lua_host.lua_object_id(villager))
	await _frames(4)
	check(not main.state.is_enabled(villager), "enabled = false (opóźnione) wyłącza obiekt")
	check(_logged("inactive").has(main.lua_host.lua_object_id(villager)), "onInactive po wyłączeniu (%s)" % [_logged("inactive")])
	# --- piaskownica -----------------------------------------------------------------------------------------------
	check(eq(G("return {io == nil, os.execute == nil, os.exit == nil, loadstring == nil, dofile == nil, require('string') ~= nil}"),
		[true, true, true, true, true, true]), "piaskownica: brak io, os.execute/exit, loadstring, dofile")
	# zawieszony skrypt (pętla skompilowana przez JIT) – przerwany limitem instrukcji na wywołanie, gra działa dalej;
	# błąd w handlerze – zgłoszony, kolejne zdarzenia obsługiwane (ScriptsContainer: błąd jednego handlera)
	var t_hang := Time.get_ticks_msec()
	G("require('openmw.core').sendGlobalEvent('mwgtest_hang', {})")
	G("require('openmw.core').sendGlobalEvent('mwgtest_error', {})")
	await _frames(3)
	var hang_ms := Time.get_ticks_msec() - t_hang
	var lt := "\n".join(logbuf)
	check(lt.contains("instruction count exceeded"), "pętla nieskończona przerwana limitem instrukcji")
	check(lt.contains("mwgtest deliberate error"), "błąd handlera zgłoszony w dzienniku")
	check(hang_ms < 30000, "przerwanie pętli w rozsądnym czasie (%d ms)" % hang_ms)
	G("local w = require('openmw.world'); local o; for _, a in ipairs(w.activeActors) do if a.id == '%s' then o = a end end; require('openmw.core').sendGlobalEvent('mwgtest_ping', {n = 10, target = o})" % main.lua_host.lua_object_id(guard))
	await _frames(4)
	check(_logged("ping").has("10"), "po przerwaniu i błędzie skrypt nadal obsługuje zdarzenia (%s)" % [_logged("ping")])
	# --- zapis i wczytanie ----------------------------------------------------------------------------------------
	var saves := arg("saves")
	DirAccess.make_dir_recursive_absolute(saves)
	var path := saves.path_join("lua_api.mwsave")
	check(main.save_game(path) == "", "zapis")
	main.load_game(path)
	await _frames(10)
	check(_logged("load") == ["1"], "onLoad skryptu globalnego (%s)" % [_logged("load")])
	check(int(main.scripts.get_global("synthbroken")) == 7, "po wczytaniu: zmienna MWScript")
	check(int(G(code_obj + "return T.Actor.inventory(o):countOf('synth_helm')")) == int(before) + 1, "po wczytaniu: inwentarz z Lua")
	# aktor z createObject + teleport: Lua zna go jako lua#N, port jako dyn#N – sprawca czaru i cel pakietu AI to ten sam obiekt
	var who = G("local w = require('openmw.world'); local c = w.createObject('synth_guard', 1); c:teleport(w.players[1].cell, w.players[1].position + require('openmw.util').vector3(0, 300, 0)); return c.id")
	await _frames(8)
	var find_c := "local w = require('openmw.world'); local A = require('openmw.types').Actor; local c; for _, a in ipairs(w.activeActors) do if a.id == '%s' then c = a end end; " % str(who)
	check(eq(G(find_c + "A.activeSpells(w.players[1]):add({id = 'synth_power', effects = {{index = 0, magnitudeMin = 5, magnitudeMax = 5, duration = 60}}, caster = c}); return c ~= nil"), true), "czar od obiektu z createObject (%s)" % [who])
	await _frames(3)
	var mine: Array = main.magic.active(main.combat.player_fighter()).filter(func(x): return String(x.get("id", "")) == "synth_power")
	var cn: Node = main.ref_node(String(mine[0].get("caster", ""))) if mine.size() == 1 else null
	check(cn != null and String(cn.get_meta("mw_base", "")).to_lower() == "synth_guard", "sprawca czaru: aktor portu (%s)" % [main.magic.active(main.combat.player_fighter())])
	check(eq(G(find_c + "for _, x in pairs(A.activeSpells(w.players[1])) do if x.id == 'synth_power' then return x.caster == c end end"), true), "activeSpell.caster == obiekt z createObject")
	var stats: Dictionary = main.lua_host.runtime.stats()
	check(int(stats.get("memory_bytes", 0)) > 0 and int(stats.get("local_containers", 0)) >= 5, "statystyki środowiska (%s)" % [stats])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_api", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
