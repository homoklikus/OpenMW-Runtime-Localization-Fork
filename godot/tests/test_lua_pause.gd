extends SceneTree
## Etap 11B: world.pause/unpause i synchronizacja czasu jak OpenMW 0.51 (DateTimeManager, OMW::Engine::frame):
## w pauzie stoją czas gry i symulacji, fizyka, AI i animacje (pauza drzewa Godota), timery Lua (symulacji i gry) nie
## odpalają, onUpdate dostaje dt = 0; MWScript działa dalej (GetSecondsPassed rośnie – czas klatki), okna gry nie
## zdejmują pauzy z Lua; setSimulationTimeScale skaluje cały czas symulacji.
## godot --path godot -s res://tests/test_lua_pause.gd -- --data=… --project=… --pos=2300,2400,900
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

func _anim_pos() -> float:
	var n = main.fighter_by_sid("mwg_actors.esp#9001")
	if n.is_empty() or not n.has("node"):
		return -1.0
	var ap: AnimationPlayer = n.node.find_child("AnimationPlayer", true, false)
	return ap.current_animation_position if ap != null else -1.0

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	check(main.lua_host != null and main.lua_host.enabled, "środowisko Lua")
	main.scripts.start("mwg_lua_tick")
	await _frames(30)
	check(not paused, "start bez pauzy")
	var tick0: float = main.scripts.get_global("mwgluatick")
	check(tick0 > 10, "MWScript działa (%s)" % tick0)
	G("require('openmw.core').sendGlobalEvent('mwgtest_timers', {sim = 0.5, game = 30 * 0.5})")
	await _frames(2)
	# --- pauza ---
	G("require('openmw.world').pause('test')")
	G("require('openmw.core').sendGlobalEvent('mwgtest_dtlog', true)")
	await _frames(3)
	check(paused, "world.pause → pauza świata")
	check(G("return require('openmw.world').getPausedTags()['test']") == "test", "getPausedTags")
	check(G("return require('openmw.core').isWorldPaused()") == true, "core.isWorldPaused (%s, stats %s)" % [G("return require('openmw.core').isWorldPaused()"), main.lua_host.runtime.stats()])
	var hour0: float = main.scripts.get_global("gamehour")
	var sim0 = G("return require('openmw.core').getSimulationTime()")
	var gt0 = G("return require('openmw.core').getGameTime()")
	var tickp0: float = main.scripts.get_global("mwgluatick")
	var secs0: float = main.scripts.get_global("mwgluasecs")
	var anim0 := _anim_pos()
	var ppos: Vector3 = main.player.global_position
	logbuf.clear()
	await _seconds(1.2)
	check(main.scripts.get_global("gamehour") == hour0, "pauza: czas gry stoi")
	check(G("return require('openmw.core').getSimulationTime()") == sim0, "pauza: czas symulacji stoi")
	check(G("return require('openmw.core').getGameTime()") == gt0, "pauza: core.getGameTime stoi")
	check(main.scripts.get_global("mwgluatick") > tickp0 + 5, "pauza: MWScript działa dalej (jak Engine::frame)")
	check(main.scripts.get_global("mwgluasecs") > secs0 + 0.5, "pauza: GetSecondsPassed = czas klatki")
	check(_logged("simtimer").is_empty() and _logged("gametimer").is_empty(), "pauza: timery Lua nie odpalają (%s)" % [logbuf.size()])
	var dts := _logged("dt")
	check(dts.size() > 5 and dts.all(func(x): return float(x) == 0.0), "pauza: onUpdate z dt = 0 (%s)" % [dts.slice(0, 3)])
	check(anim0 < 0.0 or is_equal_approx(_anim_pos(), anim0), "pauza: animacje aktorów stoją (%s → %s)" % [anim0, _anim_pos()])
	check(main.player.global_position.distance_to(ppos) < 0.01, "pauza: fizyka gracza stoi")
	# okno gry otwarte i zamknięte w czasie pauzy z Lua – pauza zostaje
	main.gui.push("Inventory", [])
	await _frames(2)
	main.gui.pop()
	await _frames(2)
	check(paused, "zamknięcie okna nie zdejmuje pauzy z Lua")
	# --- wznowienie ---
	G("require('openmw.world').unpause('test')")
	G("require('openmw.core').sendGlobalEvent('mwgtest_dtlog', false)")
	await _frames(3)
	check(not paused, "world.unpause zdejmuje pauzę")
	await _seconds(1.0)
	check(main.scripts.get_global("gamehour") > hour0, "po wznowieniu czas gry płynie")
	check(_logged("simtimer") == ["sim"], "timer symulacji po wznowieniu (%s)" % [_logged("simtimer")])
	check(_logged("gametimer") == ["game"], "timer czasu gry po wznowieniu (%s)" % [_logged("gametimer")])
	# --- skala czasu symulacji ---
	var s1 = G("return require('openmw.core').getSimulationTime()")
	var t1 := Time.get_ticks_msec()
	G("require('openmw.world').setSimulationTimeScale(2)")
	await _frames(2)                              # LuaManager::addAction – po aktualizacji Lua
	check(is_equal_approx(Engine.time_scale, 2.0) and G("return require('openmw.world').getSimulationTimeScale()") == 2, "setSimulationTimeScale → Engine.time_scale")

	await _seconds(1.0)
	var ds := float(G("return require('openmw.core').getSimulationTime()")) - float(s1)
	var dr := (Time.get_ticks_msec() - t1) / 1000.0
	check(ds > dr * 1.5, "czas symulacji płynie ~2× szybciej (%.2f s / %.2f s)" % [ds, dr])
	G("require('openmw.world').setSimulationTimeScale(1)")
	print("RESULT ", JSON.stringify({"test": "lua_pause", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
