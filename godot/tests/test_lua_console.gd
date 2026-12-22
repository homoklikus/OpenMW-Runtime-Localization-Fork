extends SceneTree
## Etap 11B: konsola Lua (wbudowane scripts/omw/console/*.lua) – Console::execute → handleConsoleCommand:
## „luap” (kontekst gracza), wyrażenie i wynik w konsoli, „exit()”, „luag” (kontekst globalny – world),
## „lua” bez argumentu (pomoc), tryb w tytule konsoli, polecenia MWScript dalej bez Lua; bez środowiska Lua –
## „No Lua handlers for console”.
## godot --path godot -s res://tests/test_lua_console.gd -- --data=… --project=… --pos=… [--lua-data=… --lua-scripts=…]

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

func _exec(cmd: String) -> String:
	var before: String = main.console.plain_log
	main.console.execute(cmd)
	await _frames(8)
	return String(main.console.plain_log).substr(before.length())

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var lua_on: bool = main.lua_host != null and main.lua_host.enabled
	if not lua_on:
		var out := await _exec("luap")
		check(out.contains("No Lua handlers for console"), "bez Lua: brak obsługi (%s)" % out)
		_finish(lua_on)
		return
	check(main.lua_owns("console_lua"), "konsola Lua należy do wbudowanych skryptów")
	var out := await _exec("luap")
	check(out.contains("Lua mode ON") and out.contains("Context: Player"), "luap: tryb Lua gracza (%s)" % out)
	check(main.console.console_mode() != "", "tryb konsoli ustawiony (%s)" % main.console.console_mode())
	if main.console.title != null:
		check(String(main.console.title.text).begins_with(main.console.console_mode()), "tryb w tytule (%s)" % main.console.title.text)
	out = await _exec("1 + 2")
	check(out.contains("3"), "wyrażenie: wynik 3 (%s)" % out)
	out = await _exec("self.recordId")
	check(out.contains("player"), "self w kontekście gracza (%s)" % out)
	out = await _exec("nosuchvar.x")
	check(out.contains("attempt to index"), "błąd wyrażenia w konsoli (%s)" % out)
	out = await _exec("exit()")
	check(out.contains("Lua mode OFF") and main.console.console_mode() == "", "exit(): koniec trybu Lua (%s)" % out)
	out = await _exec("luag")
	check(out.contains("Context: Global"), "luag: kontekst globalny (%s)" % out)
	out = await _exec("#world.players")
	check(out.contains("1"), "kontekst globalny: world.players (%s)" % out)
	out = await _exec("exit()")
	out = await _exec("lua")
	check(out.contains("Usage:"), "lua bez argumentu – pomoc (%s)" % out)
	# luas: kontekst lokalny zaznaczonego NPC (global.lua dodaje scripts/omw/console/local.lua)
	var npc: Node = null
	for n in main.ai.actor_nodes():
		npc = n
		break
	if npc != null:
		main.console.set_selected(npc)
		out = await _exec("luas")
		check(out.contains("Context: Local"), "luas: kontekst lokalny (%s)" % out)
		out = await _exec("self.recordId")
		check(out.contains(String(npc.get_meta("mw_base", ""))), "self w kontekście lokalnym = zaznaczony NPC (%s)" % out)
		out = await _exec("exit()")
		main.console.set_selected(null)
	out = await _exec("set mwgluatick to 5")
	check(not out.contains("No Lua handlers"), "MWScript bez trybu Lua (%s)" % out)
	_finish(lua_on)

func _finish(lua_on: bool) -> void:
	print("RESULT ", JSON.stringify({"test": "lua_console", "lua": lua_on, "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
