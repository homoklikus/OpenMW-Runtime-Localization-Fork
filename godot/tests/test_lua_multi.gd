extends SceneTree
## Etap 11B: wiele modów Lua naraz – PCP i Dynamic Morag Tong Armor (mody z GitHuba, poza repozytorium) oraz trzy
## mody testowe: A (interfejs MWGA, onSave/onLoad, sekcja storage), B (korzysta z I.MWGA i I.PCP, zdarzenia
## globalne ↔ gracz), C (błąd w onUpdate co 30 klatek, błąd składni, błąd w handlerze zdarzenia). Sprawdza:
## start wszystkich poza skryptem z błędem składni, komunikację między modami (interfejsy, zdarzenia, kolejność
## handlerów – błąd jednego nie przerywa pozostałych), izolację błędów (A i B działają dalej), trwałość danych
## w zapisie (onSave/onLoad skryptów gracza i globalnych, storage gracza), ponowną komunikację po wczytaniu.
## godot --path godot -s res://tests/test_lua_multi.gd -- --data=<lua_pcp_out> --project=… --saves=… --pos=2300,2400,900
##     --lua-builtin=1 --lua-data=<A>;<B>;<C>;<MTA>;<PCP> --lua-scripts=<…omwscripts;…>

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

func _has(s: String) -> int:
	var c := 0
	for l in logbuf:
		if l.contains(s):
			c += 1
	return c

func _line(s: String) -> String:
	for i in range(logbuf.size() - 1, -1, -1):
		if logbuf[i].contains(s):
			return logbuf[i]
	return ""

func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return ""

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var lh = main.lua_host
	check(lh != null and lh.enabled, "środowisko Lua")
	if lh == null or not lh.enabled:
		_finish()
		return
	main.god_mode = true
	# --- start: błąd składni tylko w skrypcie moda C
	var syn := _has("mwgmc/syntax.lua")
	check(syn >= 1, "błąd składni skryptu moda C zgłoszony (%d)" % syn)
	var other_err := []
	for l in logbuf:
		# wyjątek: własny błąd moda MTA dla najniższej rangi (armorSetsByRank[1] = nil) – ten sam w OpenMW 0.51
		# (tools/lua_compare mta_equipment)
		if (l.contains("[E]") or l.contains("Lua error") or l.contains("Can't start")) and not l.contains("mwgmc") \
				and not l.contains("GMST ") and not l.contains("dynamicmoragtongarmor/global.lua\"]:134"):
			other_err.append(l)
	check(other_err.is_empty(), "pozostałe mody bez błędów startu: %s" % [other_err.slice(0, 5)])
	# --- komunikacja: zdarzenie globalne → gracz (B) → interfejs A → zdarzenie globalne (B)
	lh.runtime.send_global_event("mwgm_start", {"n": 2})
	await _frames(6)
	var ping := _line("MWGM\tB\tping")
	var pp := ping.split("\t")
	var pcp_ver := String(pp[pp.size() - 1]) if pp.size() > 0 else "nil"
	check(ping.contains("ping\t2\t2\t3\t") and pcp_ver != "nil", "mod B: I.MWGA.inc (A) i I.PCP.version (PCP = %s) z innego moda (%s)" % [pcp_ver, ping])
	check(_line("MWGM\tBg\tpong").ends_with("pong\t2\t1"), "odpowiedź do skryptu globalnego B (%s)" % _line("MWGM\tBg\tpong"))
	check(_has("mwgmc deliberate event error") >= 1, "błąd handlera moda C zgłoszony, handler moda B wykonany mimo to")
	# --- izolacja: błędy onUpdate moda C, A dalej dostaje onUpdate
	await _frames(70)
	check(_has("mwgmc deliberate update error") >= 1, "błędy onUpdate moda C zgłaszane (%d)" % _has("mwgmc deliberate update error"))
	lh.runtime.send_local_event("player", "mwgm_report", {})
	await _frames(3)
	check(_line("MWGM\tA\treport").ends_with("report\t2\ttrue\ttrue"), "mod A działa obok błędów moda C (%s)" % _line("MWGM\tA\treport"))
	# --- zapis i odczyt
	var saves := _arg("saves")
	DirAccess.make_dir_recursive_absolute(saves)
	var path := saves.path_join("multi.mwsave")
	check(main.save_game(path) == "", "zapis gry z wieloma modami")
	logbuf.clear()
	var w: Array = main.load_game(path)
	check(w.is_empty(), "wczytanie bez ostrzeżeń (%s)" % [w])
	await _frames(20)
	check(_line("MWGM\tA\tloaded").ends_with("loaded\t2"), "onLoad moda A – licznik z zapisu (%s)" % _line("MWGM\tA\tloaded"))
	check(_line("MWGM\tBg\tloaded").ends_with("loaded\t1"), "onLoad globalny moda B (%s)" % _line("MWGM\tBg\tloaded"))
	var st = lh.runtime.run_local_snippet("player", "return tostring(require('openmw.storage').playerSection('MWGA'):get('frames_seen'))")
	check(str(st) == "true", "storage gracza moda A po wczytaniu (%s)" % str(st))
	lh.runtime.send_global_event("mwgm_start", {"n": 3})
	await _frames(6)
	check(_line("MWGM\tB\tping").contains("ping\t3\t5\t3"), "komunikacja po wczytaniu (%s)" % _line("MWGM\tB\tping"))
	check(_line("MWGM\tBg\tpong").ends_with("pong\t5\t2"), "stan globalny po wczytaniu (%s)" % _line("MWGM\tBg\tpong"))
	check(_line("MWGM\tB\tping").ends_with("\t" + pcp_ver), "PCP po wczytaniu (%s)" % _line("MWGM\tB\tping"))
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_multi", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
