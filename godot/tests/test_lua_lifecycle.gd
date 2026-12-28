extends SceneTree
## Etap 11B: Lua a reszta gry jak w OpenMW 0.51 – śmierć aktora (LuaManager::actorDied → zdarzenie „Died”),
## teleportacja obiektu w komórce (TeleportAction, onTeleported) i gracza do wnętrza (zmiana komórki – obiekty
## nieaktywne, onInactive), tworzenie obiektu (world.createObject → teleport do świata) i usuwanie (remove),
## zapis i odczyt po tych zmianach, MWScript ↔ Lua (zmienne globalne), limit instrukcji na wywołanie: poprawne,
## kosztowne obliczenia (dziesiątki mln instrukcji, wiele klatek) bez przerwania; przerwanie dopiero powyżej limitu.
## godot --path godot -s res://tests/test_lua_lifecycle.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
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

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		logbuf.append_array(main.lua_host.take_log())

func _seconds(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await _frames(1)

func G(code: String) -> Variant:
	return main.lua_host.runtime.run_global_snippet(code)

func _logged(prefix: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find("MWGTEST " + prefix + " ")
		if i >= 0:
			out.append(l.substr(i + 9 + prefix.length()))
	return out

func _has_log(text: String) -> bool:
	for l in logbuf:
		if l.contains(text):
			return true
	return false

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	check(main.lua_host != null and main.lua_host.enabled, "środowisko Lua")
	main.ai.enabled = false                  # bez ruchu AI – pozycje po teleportacji porównywalne
	var npc := "mwg_lua.esp#2"
	check(G("return require('openmw.world').activeActors[2] ~= nil") == true, "aktywni aktorzy")

	# --- MWScript ↔ Lua ---
	main.scripts.set_global("mwgluatick", 5.0)
	check(G("return require('openmw.world').mwscript.getGlobalVariables().mwgluatick") == 5, "Lua czyta zmienną MWScript")
	G("require('openmw.world').mwscript.getGlobalVariables().mwgluatick = 77")
	check(main.scripts.get_global("mwgluatick") == 77.0, "Lua zapisuje zmienną MWScript")

	# --- teleport NPC w komórce (TeleportAction, onTeleported) ---
	logbuf.clear()
	var r = G("local w=require('openmw.world'); local util=require('openmw.util'); for _, a in ipairs(w.activeActors) do if a.id == '%s' then a:teleport(a.cell, a.position + util.vector3(0, -150, 0)); return a.position.y end end" % main.lua_host.lua_object_id(npc))
	await _frames(4)
	var nx = G("local w=require('openmw.world'); for _, a in ipairs(w.activeActors) do if a.id == '%s' then return a.position.y end end" % main.lua_host.lua_object_id(npc))
	check(typeof(r) in [TYPE_INT, TYPE_FLOAT] and typeof(nx) in [TYPE_INT, TYPE_FLOAT] and absf(float(nx) - float(r) + 150.0) < 1.0, "teleport NPC (%s → %s)" % [r, nx])
	check(_logged("teleported").has(main.lua_host.lua_object_id(npc)), "onTeleported NPC (%s)" % [_logged("teleported")])

	# --- createObject → teleport do świata, remove ---
	var made = G("local w=require('openmw.world'); local util=require('openmw.util'); local o=w.createObject('synth_helm', 2); local p=w.players[1]; o:teleport(p.cell, p.position + util.vector3(60, 0, 0)); return o.recordId .. '|' .. o.id")
	await _frames(4)
	var dyn := ""
	for k in main.state.dynamic:
		if String(main.state.dynamic[k].get("base", "")) == "synth_helm":
			dyn = String(k)
	# obiekt po teleporcie zachowuje identyfikator (ObjectId) – szukany po id zwróconym przy utworzeniu
	var made_id := str(made).get_slice("|", 1)
	made = str(made).get_slice("|", 0)
	check(made == "synth_helm" and dyn != "", "createObject + teleport → obiekt w świecie (%s, %s)" % [made, dyn])
	check(dyn == "" or G("local w=require('openmw.world'); for _, o in ipairs(w.players[1].cell:getAll()) do if o.id == '%s' then return o.count end end" % made_id) == 2,
		"liczba sztuk obiektu w świecie (to samo id po teleporcie)")
	if dyn != "":
		G("local w=require('openmw.world'); for _, o in ipairs(w.players[1].cell:getAll()) do if o.id == '%s' then o:remove() end end" % made_id)
		await _frames(4)
		check(bool(main.state.refs.get(dyn, {}).get("deleted", false)), "remove obiektu utworzonego przez Lua (cały stos 2 szt.)")

	# --- śmierć aktora → „Died” ---
	logbuf.clear()
	var f: Dictionary = main.fighter_by_sid(npc)
	check(not f.is_empty(), "NPC w walce portu")
	if not f.is_empty():
		main.combat.set_health(f, 0.0)
		main.on_actor_died(f, {})
		await _seconds(6.0)
	check(_logged("died").has(main.lua_host.lua_object_id(npc)), "LuaManager::actorDied → zdarzenie Died (%s)" % [_logged("died")])
	check(G("local w=require('openmw.world'); local T=require('openmw.types'); for _, a in ipairs(w.activeActors) do if a.id == '%s' then return T.Actor.isDead(a) end end" % main.lua_host.lua_object_id(npc)) == true,
		"types.Actor.isDead po śmierci")

	# --- limit instrukcji: poprawne kosztowne skrypty bez przerwania ---
	logbuf.clear()
	var t0 := Time.get_ticks_msec()
	for i in 5:
		main.lua_host.runtime.send_global_event("mwgtest_heavy", {"n": 200000, "rounds": 120})
		await _frames(2)
	var heavy := _logged("heavy")
	check(heavy.size() == 5, "5 kosztownych wywołań (~60 mln instrukcji każde) bez przerwania (%d, %d ms)" % [heavy.size(), Time.get_ticks_msec() - t0])
	check(not _has_log("instruction count exceeded"), "brak fałszywego przekroczenia limitu")
	check(heavy.is_empty() or String(heavy[0]).begins_with("17984 "), "wynik obliczeń (liczba pierwszych do 200000) %s" % [heavy.slice(0, 1)])
	logbuf.clear()
	main.lua_host.runtime.send_global_event("mwgtest_heavy", {"n": 1000, "rounds": 600})
	await _frames(3)
	# pętla skompilowana przez LuaJIT: OpenMW liczy instrukcje tylko w interpreterze i takiego wywołania nie przerywa
	# (sprawdzone w OpenMW 0.52 – tools/lua_compare/cases/heavy_loop.json); skrypt zawieszony przerywa HangGuard (test_lua_api)
	check(not _has_log("instruction count exceeded") and _logged("heavy").size() == 1, "skompilowana pętla ponad 100 mln instrukcji kończy się jak w OpenMW (%s)" % [_logged("heavy")])
	check(G("return 1 + 1") == 2, "Lua działa dalej po przerwaniu")

	# --- zmiana komórki: gracz do wnętrza (onInactive obiektów zewnętrza) ---
	logbuf.clear()
	G("local w=require('openmw.world'); local util=require('openmw.util'); w.players[1]:teleport('Synthville, Test House', util.vector3(0, 0, 50))")
	await _seconds(2.0)
	check(String(main.interior).to_lower() == "synthville, test house", "teleport gracza do wnętrza (%s)" % main.interior)
	check(_logged("inactive").size() > 0, "obiekty zewnętrza nieaktywne – onInactive (%d)" % _logged("inactive").size())
	check(G("return require('openmw.world').players[1].cell.name") != null, "komórka gracza po teleporcie")

	# --- zapis i odczyt po tych zmianach ---
	var path: String = main.saves_dir().path_join("lifecycle.mwsave")
	DirAccess.make_dir_recursive_absolute(main.saves_dir())
	check(main.save_game(path) == "", "zapis gry")
	logbuf.clear()
	var w: Array = main.load_game(path)
	await _frames(10)
	check(not (w.size() > 0 and String(w[0]).begins_with("BŁĄD")), "odczyt gry (%s)" % [w])
	check(_logged("load").size() > 0, "onLoad skryptu globalnego po odczycie")
	check(String(main.interior).to_lower() == "synthville, test house", "komórka gracza po odczycie")
	print("RESULT ", JSON.stringify({"test": "lua_lifecycle", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (run_tests sprawdza wycieki)
	if main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
