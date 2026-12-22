extends SceneTree
## Etap 11B: scripts/omw/ai.lua (I.AI – oryginalny skrypt OpenMW 0.51) na sekwencji AI portu (MWAi):
## getActivePackage, forEachPackage (pola AiPackage: type, target, destPosition, idle, isRepeat), getTargets,
## isFleeing, startPackage (Travel, Wander z idle, Combat, Follow), removePackages, filterPackages; openmw.debug
## (isAIEnabled/toggleAI i pozostałe przełączniki); types.Actor.isInActorsProcessingRange; scripts/omw/music/
## actor.lua → zdarzenie OMWMusicCombatTargetsChanged do gracza; playlisty muzyki prowadzi music.lua (logika
## GDScript wyłączona – bez podwójnego przełączania).
## godot --path godot -s res://tests/test_lua_ai.gd -- --data=… --project=… --pos=2300,2400,900 --lua-builtin=1
##     --lua-data=<godot>/tests/data/lua_ai --lua-scripts=<godot>/tests/data/lua_ai/mwgai.omwscripts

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

func _logged(who: String, what: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find("MWGAI\t%s\t%s" % [who, what])
		if i >= 0:
			out.append(l.substr(i + ("MWGAI\t%s\t%s" % [who, what]).length()).strip_edges())
	return out

func _last(who: String, what: String) -> String:
	var l := _logged(who, what)
	return String(l.back()) if not l.is_empty() else ""

func _node(rec: String) -> Node:
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower() == rec:
			return n
	return null

func _types(n: Node) -> Array:
	return (main.ai.ai_state(n).packages as Array).map(func(p): return String(p.get("type", "")))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var lh = main.lua_host
	check(lh != null and lh.enabled, "środowisko Lua z wbudowanymi skryptami")
	if lh == null or not lh.enabled:
		_finish()
		return
	for p in ["scripts/omw/ai.lua", "scripts/omw/music/music.lua", "scripts/omw/music/actor.lua", "scripts/omw/music/settings.lua"]:
		check(lh.builtin_scripts.has(p), "włączony wbudowany skrypt " + p)
	await _frames(2)
	check(main.music.lua_playlists, "playlisty muzyki prowadzi music.lua (GDScript wyłączony)")
	var errs := []
	for l in logbuf:
		if l.contains("[E]") or l.contains("Can't start") or l.contains("Lua error"):
			errs.append(l)
	check(errs.is_empty(), "start skryptów bez błędów: %s" % [errs.slice(0, 6)])

	main.god_mode = true                   # gracz nie ginie w walce testowej (pakiet Combat ze strażnikiem)
	var guard := _node("synth_guard")
	check(guard != null, "strażnik syntetyczny w komórce")
	if guard == null:
		_finish()
		return
	var gid: String = String(guard.get_meta("mw_sid", ""))
	main.ai.stop_combat(guard)
	var rt = lh.runtime
	# --- stan początkowy: pakiety z rekordu (AiSequence::fill)
	rt.send_local_event(gid, "mwgai_query", {})
	await _frames(3)
	var st0 := _last("synth_guard", "state")
	var port0 := _types(guard)
	check(st0 != "", "I.AI.getActivePackage / forEachPackage (%s; port: %s)" % [st0, port0])
	if not port0.is_empty():
		check(st0.begins_with(String(lh.ext.AI_TYPE_NAMES.get(port0[0], "?"))),
			"aktywny pakiet = pierwszy pakiet sekwencji portu (%s / %s)" % [st0, port0])
	# --- Travel (cancelOther domyślnie true)
	rt.send_local_event(gid, "mwgai_start", {"type": "Travel", "destPosition": [2400.0, 2500.0, 0.0]})
	await _frames(3)
	check(_last("synth_guard", "start") == "Travel\tok", "startPackage Travel (%s)" % _last("synth_guard", "start"))
	var pk: Array = main.ai.ai_state(guard).packages
	check(not pk.is_empty() and String(pk[0].type) == "travel" and is_equal_approx(float(pk[0].pos[0]), 2400.0),
		"pakiet travel w sekwencji portu (%s)" % [pk.slice(0, 2)])
	rt.send_local_event(gid, "mwgai_query", {})
	await _frames(3)
	check(_last("synth_guard", "state").begins_with("Travel") and _last("synth_guard", "state").contains("Travel(2400,2500)"),
		"Travel widoczny w Lua (%s)" % _last("synth_guard", "state"))
	# --- Wander z idle, powtarzany, bez anulowania
	rt.send_local_event(gid, "mwgai_start", {"type": "Wander", "distance": 300, "duration": 7200, "isRepeat": true,
		"cancelOther": false, "idle": {"idle2": 60, "idle9": 5}})
	await _frames(3)
	rt.send_local_event(gid, "mwgai_query", {})
	await _frames(3)
	check(_last("synth_guard", "state").contains("Wander#60,5!"), "Wander: idle i isRepeat (%s)" % _last("synth_guard", "state"))
	var wp = null
	for p in main.ai.ai_state(guard).packages:
		if String(p.type) == "wander":
			wp = p
	check(wp != null and int(wp.distance) == 300 and int(wp.duration) == 2 and int(wp.idle[0]) == 60 and int(wp.idle[7]) == 5,
		"Wander w porcie: dystans, czas w godzinach, idle (%s)" % [wp])
	rt.send_local_event(gid, "mwgai_filter", {})
	await _frames(3)
	check(not "wander" in _types(guard), "filterPackages usuwa Wander (%s)" % [_types(guard)])
	# --- Combat z graczem (bez anulowania): cele walki, music/actor.lua → gracz
	rt.send_local_event(gid, "mwgai_start", {"type": "Combat", "target": "player", "cancelOther": false})
	await _frames(5)
	check(main.ai.in_combat_with(guard, "player"), "startPackage Combat → walka z graczem w porcie")
	rt.send_local_event(gid, "mwgai_query", {})
	await _frames(3)
	check(_last("synth_guard", "state").contains("targets=player"), "getTargets('Combat') = gracz (%s)" % _last("synth_guard", "state"))
	for i in 300:                      # actor.lua: po dobyciu broni (postawa ≠ Nothing) albo z celem
		if _last("player", "music_targets").begins_with("synth_guard"):
			break
		await _frames(1)
	check(_last("player", "music_targets").begins_with("synth_guard"), "music/actor.lua: OMWMusicCombatTargetsChanged (%s)" % [_logged("player", "music_targets")])
	check(main.music.current == "", "playlista GDScript nie przełącza muzyki obok music.lua")
	rt.send_local_event(gid, "mwgai_remove", "Combat")
	await _frames(5)
	check(not main.ai.in_combat(guard), "removePackages('Combat') kończy walkę")
	# --- openmw.debug
	rt.send_local_event("player", "mwgai_debug", {})
	await _frames(3)
	check(_last("player", "debug") == "true\tfalse\ttrue\ttrue\ttrue\ttrue\t1", "openmw.debug: AI (włączone, po toggleAI wyłączone, z powrotem), god mode (włączony w teście), kolizje, MWScript, RENDER_MODE.Wireframe = 1 (%s)" % _last("player", "debug"))
	check(main.ai.enabled, "AI z powrotem włączone")
	# --- nearby.castRay
	rt.send_local_event("player", "mwgai_ray", {})
	await _frames(3)
	var ry := _last("player", "ray").split("\t")
	check(ry.size() == 12, "nearby.castRay: wynik (%s)" % [ry])
	if ry.size() == 12:
		check(ry[0] == "true" and absf(float(ry[1])) <= 20.0 and float(ry[2]) > 0.9 and ry[3] == "nil",
			"castRay w dół: trafienie podłoża pod graczem (Δz %s, normalna z %s, bez obiektu – teren)" % [ry[1], ry[2]])
		check(ry[4] == "true" and ry[5] == "true", "castRay COLLISION_TYPE.Actor trafia NPC na linii do strażnika (%s)" % ry[5])
		check(ry[6] == "false", "ignore z tablicą obiektów pomija strażnika")
		check(ry[7] == "true" and absf(float(ry[8])) <= 20.0, "castRay z radius (kula) trafia podłoże (Δz %s)" % ry[8])
		check(ry[9] == "true", "radius > 0 razem z ignore – błąd jak w OpenMW")
		check(ry[10] == "15" and ry[11] == "63", "COLLISION_TYPE.Default = 15, AnyPhysical = 63")
	# --- nawigacja (nearby.findPath i pozostałe) na siatce portu
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:                # wypiek w tle (pula wątków)
		if main.navmesh != null and main.navmesh.has_cell(lh._player_cell_key()):
			break
		await _frames(1)
	check(main.navmesh != null and main.navmesh.has_cell(lh._player_cell_key()), "siatka nawigacji komórki gracza wypieczona")
	rt.send_local_event("player", "mwgai_nav", {})
	await _frames(3)
	var nv := _last("player", "nav").split("\t")
	check(nv.size() == 9, "nearby nawigacja: wynik (%s)" % [nv])
	if nv.size() == 9:
		check(nv[0] in ["0", "1"] and int(nv[1]) >= 2, "findPath: Success/PartialPath i droga ≥ 2 punkty (%s, %s)" % [nv[0], nv[1]])
		check(nv[0] != "0" or float(nv[2]) <= 32.0, "findPath Success kończy się przy celu (odległość pozioma %s)" % nv[2])
		check(float(nv[3]) >= 0.0 and float(nv[3]) <= 80.0, "findNearestNavMeshPosition przy graczu (%s)" % nv[3])
		# Detour losuje w całych wielokątach dotykających okręgu – punkt może wypaść poza promieniem, ale leży na siatce
		check(float(nv[4]) >= 0.0 and float(nv[4]) <= 1.0, "findRandomPointAroundCircle: punkt na siatce (%s)" % nv[4])
		check(nv[5] == "v", "castNavigationRay zwraca punkt")
		check(nv[6] != "0", "findPath tylko po wodzie (Swim) na lądzie – bez drogi (%s)" % nv[6])
		check(nv[7] == "2" and nv[8] == "8", "FIND_PATH_STATUS / NAVIGATOR_FLAGS")
	rt.send_local_event("player", "mwgai_range", {})
	await _frames(3)
	var rg := _last("player", "range").split("\t")
	check(rg.size() == 2 and int(rg[0]) >= 1, "isInActorsProcessingRange (%s)" % [rg])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_ai", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
