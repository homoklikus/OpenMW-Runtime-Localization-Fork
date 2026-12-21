extends SceneTree
## Etap 11B: podział odpowiedzialności GDScript ↔ wbudowane skrypty Lua OpenMW (godot/mwlua/mechanics.json).
## Każda mechanika ma w danej konfiguracji jednego właściciela i wykonuje się dokładnie jedną stroną:
##  * bez skryptów Lua (gra bez modów) – wszystko GDScript;
##  * z modem Lua (bez --lua-builtin: wbudowane skrypty ładowane domyślnie jak w OpenMW) – mechaniki „replace”
##    z włączonymi skryptami należą do Lua; użycie umiejętności, awans z książki, odsiadka, playlisty muzyki
##    liczone po obu stronach (main.mechanic_runs, MWMusic.logic_runs).
## Spójność rejestru: każdy włączony wbudowany skrypt (builtin_scripts.json) należy do mechaniki, każdy skrypt
## mechaniki istnieje w builtin.omwscripts, mechaniki „gdscript” nie mają skryptów.
## godot --path godot -s res://tests/test_mechanics_owner.gd -- --data=… --project=… --pos=… [--lua-data=… --lua-scripts=…]

var failures: Array[String] = []
var checks := 0
var main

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

func _run() -> void:
	var LuaHost := preload("res://scripts/mw/mw_lua_host.gd")
	var mech: Dictionary = LuaHost.mechanics()
	var bcfg = JSON.parse_string(FileAccess.get_file_as_string("res://mwlua/builtin_scripts.json"))
	var enabled: Dictionary = bcfg.get("enabled", {})
	var blocked: Dictionary = bcfg.get("blocked", {})
	var builtin_txt := FileAccess.get_file_as_string("res://lua/omw/builtin.omwscripts")
	var owned := {}
	for id in mech:
		var m: Dictionary = mech[id]
		check(String(m.get("mode", "")) in ["replace", "hook", "gdscript"], "%s: tryb %s" % [id, m.get("mode")])
		var scr: Array = m.get("lua_scripts", [])
		check((String(m.mode) == "gdscript") == scr.is_empty(), "%s: skrypty tylko przy replace/hook" % id)
		for sc in scr:
			check(builtin_txt.is_empty() or builtin_txt.contains(String(sc)), "%s: %s jest w builtin.omwscripts OpenMW" % [id, sc])
			check(not owned.has(sc), "%s: skrypt %s przypisany do jednej mechaniki" % [id, sc])
			owned[sc] = id
	for sc in enabled:
		check(owned.has(sc) or String(sc).ends_with("/settings.lua"),
			"włączony wbudowany skrypt %s należy do mechaniki w mechanics.json" % sc)
	for sc in owned:
		check(enabled.has(sc) or blocked.has(sc), "skrypt mechaniki %s jest włączony albo zablokowany z powodem" % sc)

	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var lua_on: bool = main.lua_host != null and main.lua_host.enabled
	var lua_requested: bool = Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--lua-scripts="))
	check(lua_on == lua_requested, "środowisko Lua tylko z modami Lua (%s)" % lua_on)
	var owners: Dictionary = main.lua_host.mechanic_owners() if lua_on else {}
	if lua_on:
		check(main.lua_host.builtin_scripts.size() == enabled.size(),
			"z modem Lua wbudowane skrypty ładowane domyślnie (%d/%d)" % [main.lua_host.builtin_scripts.size(), enabled.size()])
		for id in mech:
			var all_on := true
			for sc in mech[id].get("lua_scripts", []):
				all_on = all_on and enabled.has(sc)
			var expect := "lua" if String(mech[id].mode) != "gdscript" and all_on and not (mech[id].lua_scripts as Array).is_empty() else "gdscript"
			check(String(owners.get(id, "")) == expect, "%s: właściciel %s (oczekiwany %s)" % [id, owners.get(id), expect])
	else:
		for id in mech:
			check(not main.lua_owns(String(id)), "%s: bez Lua właścicielem jest GDScript" % id)
	print("MECHANICS ", JSON.stringify(owners))

	# sterowanie gracza i kamera (blok A): co klatkę dokładnie jedna strona
	main.mechanic_runs.clear()
	await _frames(30)
	print("BLOCKA paused=%s gui=%s" % [paused, main.gui.get_mode() if main.get("gui") != null else ""])
	for mid in ["player_controls", "camera"]:
		var s_side := "lua" if main.lua_owns(mid) else "gdscript"
		var s_other := "gdscript" if s_side == "lua" else "lua"
		check(int(main.mechanic_runs.get(mid + ":" + s_side, 0)) > 0, "%s: wykonania po stronie %s (%s)" % [mid, s_side, main.mechanic_runs])
		check(int(main.mechanic_runs.get(mid + ":" + s_other, 0)) == 0, "%s: 0 wykonań po stronie %s (%s)" % [mid, s_other, main.mechanic_runs])

	# --- wykonanie jedną stroną
	var side := "lua" if main.lua_owns("skill_progression") else "gdscript"
	var other := "gdscript" if side == "lua" else "lua"
	main.mechanic_runs.clear()
	main.skill_used(0, "hit", 1.0)                       # użycie umiejętności
	main.skill_level_up_source(main.player_stats(), 1, "book")
	main.crime.serve_jail_time(1)
	await _frames(5)
	check(int(main.mechanic_runs.get("skill_progression:" + side, 0)) == 3,
		"rozwój umiejętności: 3 wykonania po stronie %s (%s)" % [side, main.mechanic_runs])
	check(int(main.mechanic_runs.get("skill_progression:" + other, 0)) == 0,
		"rozwój umiejętności: 0 wykonań po stronie %s" % other)
	var runs0: int = main.music.logic_runs
	await _frames(20)
	if main.lua_owns("music"):
		check(main.music.logic_runs == runs0, "playlisty: logika GDScript nie działa obok music.lua (%d)" % (main.music.logic_runs - runs0))
		check(main.music.lua_playlists, "MWMusic.lua_playlists")
	else:
		check(main.music.logic_runs > runs0, "playlisty: bez music.lua działa logika GDScript")
	print("RESULT ", JSON.stringify({"test": "mechanics_owner", "lua": lua_on, "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
