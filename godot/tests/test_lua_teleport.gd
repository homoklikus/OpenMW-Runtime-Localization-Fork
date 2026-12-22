extends SceneTree
## Etap 11B, blok D: GameObject:teleport obiektu świata do innej komórki (World::moveObject) i MWScript PositionCell –
## ten sam obiekt (id) w komórce docelowej, węzeł usunięty ze źródłowej, stan w zapisie gry.
## godot --path godot -s res://tests/test_lua_teleport.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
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

func _nodes_of(sid: String) -> Array:
	var out := []
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_sid", "")) == sid:
				out.append(key)
	return out

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	# przedmiot w komórce gracza (zewnętrznej) → wnętrze „Synthville, Test House”
	var info = G(H + "local o; for _, x in ipairs(p.cell:getAll(T.Miscellaneous)) do if not o then o = x end end; if not o then return 'none' end; o:teleport('Synthville, Test House', util.vector3(10, 20, 30)); return o.id .. '|' .. o.recordId")
	check(str(info) != "none" and str(info).contains("|"), "przedmiot w komórce zewnętrznej (%s)" % [info])
	var oid := str(info).get_slice("|", 0)
	var sid := ""
	for s in lh._nodes:
		if lh.lua_object_id(String(s)) == oid:
			sid = String(s)
	await _frames(5)
	check(sid != "" and _nodes_of(sid).is_empty(), "węzeł usunięty z komórki źródłowej (%s %s)" % [sid, _nodes_of(sid)])
	check(main.state.moved_cell(sid) == "int:synthville, test house", "stan: referencja w nowej komórce (%s)" % main.state.moved_cell(sid))
	# gracz do wnętrza – obiekt tam jest, ten sam id
	G(H + "p:teleport('Synthville, Test House', util.vector3(0, 0, 50))")
	await _frames(60)
	var there = G(H + "for _, x in ipairs(p.cell:getAll()) do if x.id == '" + oid + "' then return x.cell.name .. '|' .. string.format('%.0f,%.0f,%.0f', x.position.x, x.position.y, x.position.z) end end; return 'missing'")
	check(str(there) == "Synthville, Test House|10,20,30", "obiekt w komórce docelowej, to samo id i położenie (%s)" % [there])
	check(_nodes_of(sid).size() == 1, "jeden węzeł obiektu w komórce docelowej (%s)" % [_nodes_of(sid)])
	# zapis gry: stan przeniesienia w referencjach
	var d: Dictionary = main.state.to_dict({})
	check(String((d.refs as Dictionary).get(sid, {}).get("cell", "")) == "int:synthville, test house" and (d.refs[sid] as Dictionary).has("ref"), "przeniesienie w zapisie gry")
	var errors := Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("not supported"))
	check(errors.is_empty(), "bez błędów (%s)" % [errors.slice(0, 3)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_teleport", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
