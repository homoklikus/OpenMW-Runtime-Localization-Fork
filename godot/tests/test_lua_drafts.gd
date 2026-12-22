extends SceneTree
## Etap 11B, blok D: types.NPC/Creature.createRecordDraft, world.createRecord i world.createObject nowego aktora
## (rekord w części dynamicznej magazynu, obiekt w świecie z wyglądem z rekordu, zapis gry), servicesOffered.
## godot --path godot -s res://tests/test_lua_drafts.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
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

const H := "local T=require('openmw.types'); local w=require('openmw.world'); local util=require('openmw.util'); local p=w.players[1]; "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	var tr = G(H + "local r=T.NPC.record('synth_trader'); local s={}; for k,v in pairs(r.servicesOffered) do if v then s[#s+1]=k end end; table.sort(s); return table.concat(s, ',')")
	check(str(tr).contains("Barter") and str(tr).contains("Travel") and str(tr).contains("Spells"), "servicesOffered kupca (%s)" % [tr])
	var d = G(H + "local d=T.NPC.createRecordDraft({template=T.NPC.record('synth_trader'), name='Lua Clone', baseGold=123, isMale=false}); local r=w.createRecord(d); local o=w.createObject(r.id); o:teleport(p.cell, p.position + util.vector3(0, 150, 0)); return tostring(d) .. '|' .. d.name .. '|' .. d.baseGold .. '|' .. tostring(d.isMale) .. '#' .. tostring(r) .. '|' .. r.id .. '|' .. tostring(T.NPC.record(r.id) ~= nil)")
	check(str(d).begins_with("ESM3_NPC[Empty{}]|Lua Clone|123|false#ESM3_NPC[Generated:") and str(d).ends_with("|true"), "szkic NPC z szablonu, world.createRecord (%s)" % [d])
	var rid := str(d).get_slice("#", 1).get_slice("|", 1)
	await _frames(20)
	var o = G(H + "local o; for _, a in ipairs(p.cell:getAll(T.NPC)) do if a.recordId == '" + rid + "' then o = a end end; if not o then return 'noobj' end; return tostring(o.type == T.NPC) .. '|' .. tostring(T.Actor.objectIsInstance(o)) .. '|' .. T.NPC.record(o).name .. '|' .. tostring(T.Item.isRestocking(T.Actor.inventory(o):find('synth_potion')))")
	check(str(o) == "true|true|Lua Clone|true", "createObject nowego NPC: w komórce gracza, typ, aktor, ekwipunek z szablonu (%s)" % [o])
	var node: Node3D = null
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower().begins_with("generated:"):
			node = n
	check(node != null, "węzeł aktora utworzonego NPC w świecie")
	var cr = G(H + "local c=T.Creature.createRecordDraft({template=T.Creature.record('synth_creature'), name='Lua Beast', soulValue=99}); local r=w.createRecord(c); local o=w.createObject(r.id); o:teleport(p.cell, p.position + util.vector3(150, 0, 0)); return r.name .. '|' .. r.soulValue .. '|' .. tostring(r.model)")
	check(str(cr).begins_with("Lua Beast|99|meshes/"), "szkic i rekord stworzenia (%s)" % [cr])
	await _frames(20)
	var errors := Array(logbuf).filter(func(l): return String(l).contains("Lua error"))
	check(errors.is_empty(), "bez błędów Lua (%s)" % [errors.slice(0, 3)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_drafts", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
