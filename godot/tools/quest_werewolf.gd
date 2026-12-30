extends "res://tools/quest_solver.gd"
## Droga wilkołaka w Bloodmoonie ciągiem: ugryzienie, sny co noc, łowcy Skaalów, Duch Niedźwiedzia, zamek Karstaaga po stronie
## Hircyna i porwanie na Dzikie Łowy. Dziennik zmieniają tylko skrypty gry (WereChangeScript, hunter2Script itd.).
##   godot --headless --path godot -s res://tools/quest_werewolf.gd -- --data=… --db=db.json --load=… --save=…

var bad := ""

func _wolf() -> bool:
	return bool(main.player_stats().get("werewolf", false))

func _hour() -> float:
	return main.scripts.get_global("gamehour")

func _line(t: String) -> void:
	print("QW %s | ceremonia %d niedźwiedź %d olbrzym %d łowy %d | wilk %s godz. %.1f kom. %s" % [t, _j("bm_ceremony2"), _j("bm_bearhunt2"), _j("bm_frostgiant2"), _j("bm_wildhunt"), _wolf(), _hour(), main.interior])

func _wait(secs: float, ok: Callable) -> bool:
	for i in int(secs * 60.0):
		if ok.call():
			return true
		await process_frame
		if i % 30 == 29:
			await _close_windows()
	return ok.call()

## Czekanie godzina po godzinie do następnej nocy: najpierw powrót do ludzkiej postaci, potem przemiana.
func _night(q: String, n: int) -> void:
	if not bad.is_empty():
		return
	if main.interior != HIDE:                                # przy wrogach nie można czekać
		await _close_windows()
		await _travel(_place_of((db.where["azura spirit"] as Array)[0]), "")
		await _frames(60)
	for want in [false, true]:
		for h in 26:
			if _wolf() == want:
				break
			var e: String = await _step(["rest", 1])
			if not e.is_empty():
				print("QW czekanie: ", e)
			await _wait(3.0, func(): return _wolf() == want)
	await _wait(12.0, func(): return _j(q) >= n)
	_line("noc po %s %d" % [q, n])
	if _j(q) < n:
		bad = "noc nie dała %s %d" % [q, n]

func _go(cell: String, base: String) -> void:
	for p in db.where.get(base, []):
		if cell.is_empty() or String(p.name).to_lower().begins_with(cell):
			await _close_windows()
			await _travel(_place_of(p), "")
			await _frames(60)
			return
	print("QW brak miejsca %s" % base)

func _slay(bases: Array, q: String, n: int, tries: int, spot := "") -> void:
	if not bad.is_empty():
		return
	for t in tries:
		if _j(q) >= n:
			return
		var hit := false
		for b in bases:
			var node := _live(b, true)
			if node == null or bool(node.get_meta("mw_disabled", false)):
				node = await _reach(b)
			if node != null:
				await _fight(node, b)
				hit = true
				break
		if not hit:                                          # nowi przychodzą dopiero przy graczu, czasem tylko do wilkołaka
			if not spot.is_empty():
				await _go("", spot)
				for h in 26:
					if _wolf():
						break
					await _step(["rest", 1])
					await _wait(3.0, func(): return _wolf())
			await _wait(35.0, func(): return _j(q) >= n or bases.any(func(b): return _live(b, true) != null))
	if _j(q) < n:
		bad = "%s zostało na %d (miało być %d)" % [q, _j(q), n]
	_line("walka %s" % q)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(60)
	dl = main.dialogue
	await _close_windows()
	Engine.max_fps = 0
	main.god_mode = true
	db = JSON.parse_string(FileAccess.get_file_as_string(_arg("db")))
	print("QW dziennik ", (main.state.journal as Dictionary).keys().filter(func(k): return String(k).begins_with("bm_")).map(func(k): return "%s=%d" % [k, _j(k)]))
	if _arg("tylko") == "dziennik":
		quit(0)
		return
	if _arg("tylko") == "rytual":                            # dalszy ciąg BM_WolfGiver 110: walka z ofiarą rytuału
		await _human()
		await _slay(["wolfgiver_f_nord"], "bm_wolfgiver", 120, 3)
		print("QUEST DONE rytuał %s wolfgiver %d PCWerewolf %s błędy %s" % ["ok" if bad.is_empty() else bad, _j("bm_wolfgiver"), main.scripts.get_global("pcwerewolf"), main.scripts.errors])
		quit(0 if bad.is_empty() else 4)
		return
	await _lycan()
	_line("zarażenie")
	await _go("", "skaal_hunter2")
	await _night("bm_ceremony2", 10)
	await _go("", "skaal_hunter2")
	await _slay(["skaal_hunter2", "skaal_hunter"], "bm_ceremony2", 50, 40, "active_bm_huntercentral")
	await _night("bm_ceremony2", 100)
	await _night("bm_bearhunt2", 10)
	await _slay(["skaal_tracker", "skaal_tracker2", "skaal_tracker3"], "bm_bearhunt2", 30, 40, "active_bm_skaaltrackcentral")
	await _slay(["bm_bear_spr_unique"], "bm_bearhunt2", 50, 3)
	await _night("bm_bearhunt2", 100)
	await _night("bm_frostgiant2", 10)
	if bad.is_empty():
		await _go("", "bm_riekling_dulk_unique")
		var d := _live("bm_riekling_dulk_unique", true)
		if d != null:
			_beside(d, 3.0)
		if not await _wait(20.0, func(): return _j("bm_frostgiant2") >= 50):
			bad = "Dulk nie zagadał wilkołaka"
		_line("Dulk")
	await _slay(["bm_riekling_krish_uniqu", "bm_icetroll_fg_uni"], "bm_frostgiant2", 70, 16)
	await _night("bm_frostgiant2", 100)
	await _night("bm_wildhunt", 25)
	await _close_windows()
	main.save_game(_arg("save") + ".mwsave")
	_line("koniec")
	print("QUEST DONE wilkołak %s błędy %s" % ["ok" if bad.is_empty() else bad, main.scripts.errors])
	quit(0 if bad.is_empty() else 4)
