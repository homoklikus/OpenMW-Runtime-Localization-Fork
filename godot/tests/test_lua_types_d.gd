extends SceneTree
## Etap 11B, blok D: pozostałe funkcje openmw.types – Door.destCell/destPosition/destRotation, Lockable
## getKeyRecord/setKeyRecord/getTrapSpell/setTrapSpell (stan zapisu, klucz otwiera zamek), Container.getCapacity/
## getEncumbrance, Item.setEnchantmentCharge, Miscellaneous.getSoul/setSoul, Player.setCrimeLevel,
## set/isTeleportingEnabled (ten sam stan co MWScript), getBirthSign/setBirthSign, addTopic.
## godot --path godot -s res://tests/test_lua_types_d.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
var logbuf := PackedStringArray()

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		logbuf.append_array(lh.take_log())

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

const H := "local T=require('openmw.types'); local w=require('openmw.world'); local p=w.players[1]; local function find(rid) for _, c in ipairs({p.cell}) do for _, o in ipairs(c:getAll()) do if o.recordId == rid then return o end end end end; "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	var dd = G(H + "local d; for _, o in ipairs(w.getExteriorCell(0, 1):getAll(T.Door)) do if o.recordId == 'synth_door' and T.Door.isTeleport(o) then d = o end end; if not d then return 'nodoor' end; local c=T.Door.destCell(d); local pos=T.Door.destPosition(d); local f=T.Door.destRotation(d):apply(require('openmw.util').vector3(0,1,0)); return tostring(T.Door.isTeleport(d)) .. '|' .. (c and c.name or 'nil') .. '|' .. string.format('%.0f,%.0f,%.0f', pos.x, pos.y, pos.z) .. '|' .. string.format('%.2f,%.2f', f.x, f.y)")
	check(String(dd).begins_with("true|Synthville, Test House|0,-300,0|0.00,1.00"), "Door.destCell/destPosition/destRotation (%s)" % [dd])
	var rs = G(H + "local t; for _, o in ipairs(w.getExteriorCell(0, 0):getAll(T.NPC)) do if o.recordId == 'synth_trader' then t = o end end; if not t then for _, a in ipairs(w.activeActors) do if a.recordId == 'synth_trader' then t = a end end end; if not t then return 'notrader' end; local inv = T.Actor.inventory(t); local pot = inv:find('synth_potion'); local sp = inv:find('misc_synth_spoon'); return tostring(pot and T.Item.isRestocking(pot)) .. '|' .. tostring(sp and T.Item.isRestocking(sp)) .. '|' .. tostring(T.Item.isRestocking(find('synth_chest') or p))")
	check(rs == "true|false|false", "Item.isRestocking: NPCO z liczbą ujemną u kupca (%s)" % [rs])
	var lm = G(H + "local d; for _, o in ipairs(w.getExteriorCell(0, 1):getAll(T.Door)) do if o.recordId == 'synth_door' and T.Door.isTeleport(o) then d = o end end; local ok, e = pcall(T.Door.activateDoor, d); return tostring(ok) .. '|' .. tostring(e)")
	check(lm == "false|load doors can't be moved", "activateDoor na drzwiach z teleportem – błąd jak MWClass::Door::setDoorState (%s)" % [lm])
	var nd = G(H + "local d=find('synth_door'); return tostring(T.Door.isTeleport(d)) .. '|' .. tostring(T.Door.destCell(d))")
	check(nd == "false|nil", "drzwi bez teleportu: destCell = nil (%s)" % [nd])
	var ch = G(H + "local c=find('synth_chest'); if not c then return 'nochest' end; return string.format('%.1f|%.2f', T.Container.getCapacity(c), T.Container.getEncumbrance(c)) .. '|' .. tostring(T.Container.capacity == T.Container.getCapacity)")
	check(String(ch).begins_with("100.0|") and String(ch).ends_with("|true"), "Container.getCapacity/getEncumbrance (%s)" % [ch])
	var kt = G(H + "local c=find('synth_chest'); T.Lockable.setKeyRecord(c, 'misc_synth_spoon'); T.Lockable.setTrapSpell(c, 'synth_spark'); local k=T.Lockable.getKeyRecord(c); local s=T.Lockable.getTrapSpell(c); return (k and k.id or 'nil') .. '|' .. (s and s.id or 'nil')")
	check(kt == "misc_synth_spoon|synth_spark", "Lockable set/getKeyRecord, set/getTrapSpell (%s)" % [kt])
	var csid := ""
	for k in main.state.refs:
		if String(main.state.refs[k].get("key", "")) == "misc_synth_spoon":
			csid = String(k)
	check(csid != "" and main.state.trap_of(csid, "") == "synth_spark", "klucz i pułapka w stanie zapisu (GameState)")
	var kn = G(H + "local c=find('synth_chest'); T.Lockable.setKeyRecord(c, nil); T.Lockable.setTrapSpell(c, nil); return tostring(T.Lockable.getKeyRecord(c)) .. '|' .. tostring(T.Lockable.getTrapSpell(c))")
	check(kn == "nil|nil", "usunięcie klucza i pułapki (%s)" % [kn])
	var bad = G(H + "local ok, e = pcall(T.Lockable.setKeyRecord, find('synth_chest'), 'no_such_key'); return tostring(ok) .. '|' .. tostring(e)")
	check(String(bad).begins_with("false|") and String(bad).contains("not found"), "setKeyRecord – nieznany rekord: błąd (%s)" % [bad])
	var ec = G(H + "local o=w.createObject('synth_dagger_fire'); o:teleport(p.cell, p.position); T.Item.setEnchantmentCharge(o, 5); local a=T.Item.getEnchantmentCharge(o); T.Item.setEnchantmentCharge(o, nil); return tostring(a) .. '|' .. tostring(T.Item.getEnchantmentCharge(o))")
	check(ec == "5|nil", "Item.setEnchantmentCharge / getEnchantmentCharge, nil – brak wartości (%s)" % [ec])
	# world.mwscript
	var ms = G(H + "local m=w.mwscript; local s=m.getGlobalScript('synth_start'); if not s then return 'none' end; return s.recordId .. '|' .. tostring(s.isRunning) .. '|' .. #s.variables .. '|' .. tostring(s.variables.ran) .. '|' .. tostring(s.variables[1]) .. '|' .. tostring(s.variables.nope) .. '|' .. tostring(m.getGlobalScript('nope_script')) .. '|' .. tostring(s)")
	check(String(ms).begins_with("synth_start|true|2|1|1|nil|nil|MWScript{"), "getGlobalScript: skrypt startowy ze zmiennymi (%s)" % [ms])
	var ml = G(H + "local m=w.mwscript; for _, a in ipairs(w.activeActors) do if a.recordId == 'synth_villager' then local s=m.getLocalScript(a); s.variables.helped = 3; local ok, e = pcall(function() s.variables.nope = 1 end); local names={} for k, v in pairs(s.variables) do names[#names+1]=k .. '=' .. v end; return s.recordId .. '|' .. tostring(s.isRunning) .. '|' .. tostring(s.object == a) .. '|' .. table.concat(names, ',') .. '|' .. tostring(ok) .. '|' .. tostring(e) end end; return 'novillager'")
	check(String(ml).begins_with("synth_talker|true|true|helped=3|false|") and String(ml).contains("No variable"), "getLocalScript: zmienne lokalne obiektu (%s)" % [ml])
	# gracz
	G(H + "T.Player.setCrimeLevel(p, 250)")
	check(G(H + "return T.Player.getCrimeLevel(p)") == 250 and int(main.player_stats().get("bounty", 0)) == 250, "setCrimeLevel / getCrimeLevel")
	G(H + "T.Player.setCrimeLevel(p, 0)")
	G(H + "T.Player.setTeleportingEnabled(p, false)")
	check(G(H + "return T.Player.isTeleportingEnabled(p)") == false and main.state.player.get("teleport_enabled", true) == false, "setTeleportingEnabled(false) – stan World (MWScript)")
	G(H + "T.Player.setTeleportingEnabled(p, true)")
	G(H + "T.Player.setBirthSign(p, 'Synth Sign')")
	check(G(H + "return T.Player.getBirthSign(p)") == "synth sign", "setBirthSign / getBirthSign")
	var bs = G(H + "local ok, e = pcall(T.Player.setBirthSign, p, 'nope'); return tostring(ok)")
	check(bs == "false", "setBirthSign – nieznany znak: błąd")
	# correctTexturePath z VFS: w danych tylko textures/birthsigns/synth_star.tga – oryginalne rozszerzenie
	var tex = G(H + "local bs = require('openmw.types').Player.birthSigns.records['synth star']; return bs and bs.texture")
	check(str(tex) == "textures/birthsigns/synth_star.tga", "BirthSignRecord.texture – .tga, gdy brak .dds w VFS (%s)" % [tex])
	# correctResourcePath: przypadki ze spisem obrazów podstawionym na czas sprawdzenia
	var lh = main.lua_host
	var saved = lh._vfs_images
	lh._vfs_images = {"textures/a.dds": true, "textures/b.tga": true, "textures/c.dds": true, "icons/k/x.dds": true}
	var cases := [[["textures", "bookart"], "A.TGA", "textures/a.dds"], [["textures", "bookart"], "b.tga", "textures/b.tga"],
		[["textures", "bookart"], "data\\Textures\\sub\\c.tga", "textures/c.dds"],
		[["textures", "bookart"], "missing.tga", "textures/missing.dds"], [["icons"], "k\\x.tga", "icons/k/x.dds"],
		[["textures", "bookart"], "bookart/p.tga", "bookart/p.dds"], [["icons"], "", "icons/"]]
	for c in cases:
		var r: String = lh.correct_resource_path(c[0], c[1])
		check(r == c[2], "correctResourcePath(%s) = %s (%s)" % [c[1], c[2], r])
	lh._vfs_images = saved
	G(H + "T.Player.addTopic(p, 'synth lore')")
	check(main.dialogue._ds().known.has("synth lore"), "addTopic – temat znany w dialogu")
	var at = G(H + "local ok, e = pcall(T.Player.addTopic, p, 'synth_q'); return tostring(ok) .. '|' .. tostring(e)")
	check(String(at).begins_with("false|") and String(at).contains("record is not a topic"), "addTopic – dziennik: błąd (%s)" % [at])
	# zadania i dziennik
	G(H + "local q=T.Player.quests(p)['synth_q']; q:addJournalEntry(10); q:addJournalEntry(30, p)")
	await _frames(2)
	var qj = G(H + "local q=T.Player.quests(p)['synth_q']; local j=T.Player.journal(p); local e=j.journalTextEntries; local ids={} for id, qq in pairs(T.Player.quests(p)) do ids[#ids+1]=id end; return q.stage .. '|' .. tostring(q.started) .. '|' .. tostring(q.finished) .. '|' .. #e .. '|' .. e[1].questId .. ':' .. e[1].id .. '|' .. table.concat(ids, ',') .. '|' .. tostring(T.Player.quests(p)['synth lore'])")
	check(qj == "30|true|true|2|synth_q:q10|synth_q|nil", "quests: addJournalEntry, stage, finished, pairs; journalTextEntries (%s)" % [qj])
	main.dialogue.add_topic_entry("synth lore", main.dialogue.dialogue("synth lore").infos[0], main.combat.player_fighter())
	var tp = G(H + "local t=T.Player.journal(p).topics; local x=t['synth lore']; return #t .. '|' .. x.id .. '|' .. x.name .. '|' .. #x.entries .. '|' .. x.entries[1].id .. '|' .. x.entries[1].text")
	check(String(tp).begins_with("1|synth lore|") and String(tp).contains("|1|l1|"), "journal.topics: temat i wpisy (%s)" % [tp])
	var lq = lh.runtime.run_local_snippet("player", "local T=require('openmw.types'); local s=require('openmw.self'); T.Player.quests(s)['synth_q'].finished = false; return 'ok'")
	await _frames(2)
	check(lq == "ok" and G(H + "return T.Player.quests(p)['synth_q'].finished") == false, "quest.finished = false ze skryptu gracza")
	await _frames(3)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_types_d", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
