extends SceneTree
## Skrypty MWScript w MWScriptProgram (mw_native) wobec interpretera: każdy skrypt danych, kilka
## losowych stanów zmiennych i wyników funkcji – te same wywołania funkcji w tej samej kolejności, te same zmienne
## lokalne i globalne, to samo przerwanie. Funkcje gry zastąpione rejestratorem.
## godot --headless --path godot -s res://tests/test_script_compile.gd -- --data=WYNIKI [--rounds=6]

class Rec extends "res://scripts/mw/mw_scripts.gd":
	var log := []
	var rng := RandomNumberGenerator.new()
	func _call(ref, fname: String, args: Array, c: Ctx):
		if ref == null and _QUICK.has(fname) and int(_QUICK[fname]) <= 3:      # bez wywołania
			return [0.0, 0.0 if game.main.interior.is_empty() else 1.0, delta][int(_QUICK[fname]) - 1]
		if ref == null:                                                        # stan przebiegu, bez wywołania funkcji gry
			match fname:
				"getcurrentweather": return weather_
				"cellchanged": return 1.0 if cell_changed else 0.0
				"random": if args.size() == 1: return float(randi() % maxi(1, int(_num(args, 0, c))))
				"getjournalindex": return float(int(journal_.get(_str(args, 0).to_lower(), 0)))
		if ref == null and fname == "dontsaveobject":                          # pusta funkcja – w kodzie pominięta
			return null
		var vals := []
		var named := ref == null and fname in ["rotate", "playgroup"] and not args.is_empty()
		for a in args if not named else []:
			vals.append(_eval(a, c) if String(a[0]) in ["num", "id", "bin", "neg", "member"] else str(a))
		if named:
			vals = [_str(args, 0).to_lower()] + ([_num(args, 1, c)] if args.size() > 1 else [])
		log.append([str(ref), fname, vals])
		var r := rng.randi() % 12
		if r == 11 and rng.randi() % 4 == 0:
			_fail(c, "błąd próbny")
			return null
		return [0.0, 1.0, 2.0, -1.0, 0.5, 100.0, null, 1.0, 0.0, 3.0, 10.0, null][r]
	func _c_weather() -> float:
		return weather_
	func _script_env() -> Dictionary:
		return {"locals": state.scripts.locals, "globals": globals_, "journal": journal_, "delta": delta, "cell_changed": cell_changed, "player": null}
	var weather_ := 0.0
	var journal_ := {}
	func _c_rotate(st: Array, axis: String, v: float, c: Ctx) -> void:
		_call(null, "rotate", [[st[3][0][0], axis], ["num", v]], c)
	func _c_play(st: Array, group: String, mode: float, c: Ctx) -> void:
		_call(null, "playgroup", [[st[3][0][0], group]] + ([["num", mode]] if (st[3] as Array).size() > 1 else []), c)
	func _quick(_q: int, _e: Array, _c: Ctx):
		return null
	func _menu_mode() -> bool:
		return false
	func get_global(name: String) -> float:
		return float(globals_.get(name.to_lower(), _global_rec(name.to_lower()).get("value", 0.0)))
	func set_global(name: String, v: float) -> void:
		globals_[name.to_lower()] = v
	var globals_ := {}
	func journal_ids(n) -> Array:
		var out := []
		if n is Array:
			if n.size() == 4 and n[0] is String and n[0] == "call" and n[2] is String and n[2] == "getjournalindex" and not (n[3] as Array).is_empty():
				out.append(String(n[3][0][1]).to_lower())
			for x in n:
				out.append_array(journal_ids(x))
		return out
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
		var o = MWScriptProgram.build(r, String(id).to_lower(), rec)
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
				seed(hash([id, round, 2]))
				r.weather_ = float(rng.randi() % 10)
				r.cell_changed = rng.randi() % 3 == 0
				r.journal_ = {}
				for q in r.journal_ids(rec.get("body", [])):
					r.journal_[q] = [0, 1, 10, 50, 100][rng.randi() % 5]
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
