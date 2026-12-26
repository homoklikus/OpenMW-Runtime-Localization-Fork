extends SceneTree
## Skrypty MWScript przetłumaczone na GDScript (mw_script_compile.gd) wobec interpretera: każdy skrypt danych, kilka
## losowych stanów zmiennych i wyników funkcji – te same wywołania funkcji w tej samej kolejności, te same zmienne
## lokalne i globalne, to samo przerwanie. Funkcje gry zastąpione rejestratorem.
## godot --headless --path godot -s res://tests/test_script_compile.gd -- --data=WYNIKI [--rounds=6]

class Rec extends "res://scripts/mw/mw_scripts.gd":
	var log := []
	var rng := RandomNumberGenerator.new()
	func _call(ref, fname: String, args: Array, c: Ctx):
		if ref == null and _QUICK.has(fname) and int(_QUICK[fname]) <= 3:      # w kodzie GDScript bez wywołania
			return [0.0, 0.0 if game.main.interior.is_empty() else 1.0, delta][int(_QUICK[fname]) - 1]
		if ref == null and fname == "dontsaveobject":                          # pusta funkcja – w kodzie pominięta
			return null
		var vals := []
		var named := ref == null and fname in ["getjournalindex", "rotate", "playgroup"] and not args.is_empty()
		for a in args if not named else []:
			vals.append(_eval(a, c) if String(a[0]) in ["num", "id", "bin", "neg", "member"] else str(a))
		if named:
			vals = [_str(args, 0).to_lower()] + ([_num(args, 1, c)] if args.size() > 1 else [])
		log.append([str(ref), fname, vals])
		var r := rng.randi() % 12
		if fname in ["random", "cellchanged", "getjournalindex", "getcurrentweather"]:      # nigdy nie przerywają skryptu
			return [0.0, 1.0, 2.0, 3.0][r % 4]
		if r == 11 and rng.randi() % 4 == 0:
			_fail(c, "błąd próbny")
			return null
		return [0.0, 1.0, 2.0, -1.0, 0.5, 100.0, null, 1.0, 0.0, 3.0, 10.0, null][r]
	# skróty kodu przetłumaczonego: ten sam zapis w dzienniku i ten sam wynik losowy co wywołanie z interpretera
	func _val(e: Array, c: Ctx) -> float:
		var r = _call(e[1], String(e[2]), e[3], c)
		return float(r) if r != null else 0.0
	func _c_weather() -> float:
		return _val(["call", null, "getcurrentweather", []], null)
	func _c_random(n: float) -> float:
		return _val(["call", null, "random", [["num", n]]], null)
	func _c_cell() -> float:
		return _val(["call", null, "cellchanged", []], null)
	func _c_journal(id: String) -> float:
		return _val(["call", null, "getjournalindex", [["id", id]]], null)
	func _c_dist(e: Array, c: Ctx) -> float:
		return _val(e, c)
	func _c_rotate(st: Array, axis: String, v: float, c: Ctx) -> void:
		_call(null, "rotate", [[st[3][0][0], axis], ["num", v]], c)
	func _c_play(st: Array, group: String, mode: float, c: Ctx) -> void:
		_call(null, "playgroup", [[st[3][0][0], group]] + ([["num", mode]] if (st[3] as Array).size() > 1 else []), c)
	func _quick(_q: int, _e: Array, _c: Ctx):
		return null
	func _menu_mode() -> bool:
		return false
	func get_global(name: String) -> float:
		return float(globals_.get(name.to_lower(), 0.0))
	func set_global(name: String, v: float) -> void:
		globals_[name.to_lower()] = v
	var globals_ := {}
	func resolve(_id: String) -> Dictionary:
		return {}
	func _err(m: String) -> void:
		log.append(["err", m, []])

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var rounds := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rounds="):
			rounds = int(a.get_slice("=", 1))
	var s = main.scripts
	var r := Rec.new(s.records, s.state, s.game, s.db)
	var failures := []
	var n := 0
	var calls := 0
	var us := 0
	var biggest := 0
	for id in s.records._all("script"):
		var rec: Dictionary = r.script_rec(id)
		if not (rec.get("errors", []) as Array).is_empty() or (rec.get("body", []) as Array).is_empty():
			continue
		var t := Time.get_ticks_usec()
		var o = r.Compile.build(r, String(id).to_lower(), rec)
		var d := Time.get_ticks_usec() - t
		us += d
		biggest = maxi(biggest, d)
		n += 1
		if o == null:
			failures.append("nie skompilowany: %s" % id)
			continue
		for round in rounds:
			var res := []
			for compiled in [false, true]:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([id, round])
				var loc := {}
				for k in rec.get("locals", {}):
					loc[k] = float([0, 0, 1, 2, 10, -1][rng.randi() % 6])
				s.state.scripts.locals["zz:test"] = loc
				r.globals_ = {}
				r.log = []
				r.rng.seed = hash([id, round, 1])
				var c = r.Ctx.new()
				c.scr = String(id).to_lower()
				c.key = "zz:test"
				c.sid = "zz:test"
				if compiled:
					o.run(c)
				else:
					r._exec(rec.body, c)
				res.append([r.log.duplicate(), s.state.scripts.locals["zz:test"].duplicate(), r.globals_.duplicate(), c.stop, c.failed])
			calls += res[0][0].size()
			# przerwanie „return” na końcu: c.stop ustawiane w obu
			if str(res[0]) != str(res[1]):
				if failures.size() < 10:
					printerr("FAIL: ", id, " ", round, "\n  I ", str(res[0]).left(600), "\n  C ", str(res[1]).left(600))
				failures.append("%s/%d" % [id, round])
				break
	s.state.scripts.locals.erase("zz:test")
	print("RESULT ", JSON.stringify({"test": "script_compile", "scripts": n, "calls": calls, "avg_us": us / maxi(1, n), "max_us": biggest, "failures": failures.slice(0, 20), "failed": failures.size()}))
	quit(1 if failures.size() > 0 else 0)
