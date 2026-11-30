extends SceneTree
## Pomiar szybkości interpretera MWScript (nie test zgodności): µs na uruchomienie typowych krótkich skryptów
## lokalnych (syntetyczne odpowiedniki – warunek na zmiennej globalnej, MenuMode/GetDistance/GetSecondsPassed/
## Rotate, GetSoundPlaying). Wynik: RESULT {"us_per_run": {...}}.
## godot --headless --path godot -s res://tests/bench_mwscript.gd -- --data=WYNIKI(aktorzy) --project=KATALOG

const N := 4000

func _init() -> void:
	_run.call_deferred()

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var vm = main.scripts
	var node := _ref(main, "synth_banner")
	var scripts := {
		"bench_global_check": {"locals": {}, "body": [
			["if", [[["bin", ">=", ["id", "SynthTicks"], ["num", -1.0]], [["return"]]]], [["call", null, "disable", []]]]]},
		"bench_rotate": {"locals": {"timer": "float", "swingtime": "float"}, "body": [
			["if", [[["bin", "==", ["call", null, "menumode", []], ["num", 1.0]], [["return"]]]], []],
			["if", [[["bin", ">", ["call", null, "getdistance", [["str", "player"]]], ["num", 100000.0]], [["return"]]]], []],
			["set", ["id", "swingtime"], ["num", 1.0]],
			["set", ["id", "timer"], ["bin", "+", ["id", "timer"], ["call", null, "getsecondspassed", []]]],
			["if", [[["bin", "<", ["id", "timer"], ["id", "swingTime"]], [["call", null, "rotate", [["str", "y"], ["num", 0.0]]]]]], []]]},
		"bench_sound": {"locals": {}, "body": [
			["if", [[["bin", "==", ["call", null, "cellchanged", []], ["num", 0.0]],
				[["if", [[["bin", "==", ["call", null, "getsoundplaying", [["str", "synth_none"]]], ["num", 1.0]], [["return"]]]], []]]]], []]]},
	}
	var out := {}
	if OS.get_cmdline_user_args().has("--soak"):
		# do profilowania (tools/profile_server.gd): skrypty w pętli przez 40 s, po kawałku na klatkę
		var cs := []
		for id in scripts:
			vm._scripts[id] = scripts[id]
			var c0 = vm.Ctx.new()
			c0.sid = String(node.get_meta("mw_sid", "")) if node else ""
			c0.node = node
			c0.base = "synth_banner"
			c0.scr = id
			c0.key = c0.sid
			cs.append(c0)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 40000:
			for i in 50:
				for c0 in cs:
					c0.stop = false
					vm.run(c0)
			await process_frame
		quit(0)
		return
	for id in scripts:
		vm._scripts[id] = scripts[id]
		var c = vm.Ctx.new()
		c.sid = String(node.get_meta("mw_sid", "")) if node else ""
		c.node = node
		c.base = "synth_banner"
		c.scr = id
		c.key = c.sid
		vm.run(c)                                       # rozgrzanie
		var t := Time.get_ticks_usec()
		for i in N:
			c.stop = false
			vm.run(c)
		out[id] = snappedf(float(Time.get_ticks_usec() - t) / N, 0.01)
	var c2 = vm.Ctx.new()
	c2.sid = String(node.get_meta("mw_sid", "")) if node else ""
	c2.node = node
	c2.base = "synth_banner"
	c2.scr = "bench_rotate"
	c2.key = c2.sid
	if OS.get_cmdline_user_args().has("--parts"):
		var parts := {
			"read_global": func(): vm._read_var("SynthTicks", c2),
			"read_local": func(): vm._read_var("timer", c2),
			"call_menumode": func(): vm._call(null, "menumode", [], c2),
			"call_getsecondspassed": func(): vm._call(null, "getsecondspassed", [], c2),
			"call_cellchanged": func(): vm._call(null, "cellchanged", [], c2),
			"call_getdistance": func(): vm._call(null, "getdistance", [["str", "player"]], c2),
			"call_rotate": func(): vm._call(null, "rotate", [["str", "y"], ["num", 0.0]], c2),
			"call_getsoundplaying": func(): vm._call(null, "getsoundplaying", [["str", "synth_none"]], c2),
			"stat_family_miss": func(): vm._stat_family("getsoundplaying", null, [], c2),
			"menu_mode": func(): vm.game.menu_mode(),
			"script_rec": func(): vm.script_rec("bench_rotate"),
			"assign_local": func(): vm._assign(["id", "timer"], 0.5, c2),
			"eval_num": func(): vm._eval(["num", 1.0], c2),
			"eval_bin_nums": func(): vm._eval(["bin", ">=", ["num", 1.0], ["num", 0.0]], c2),
			"eval_id_local": func(): vm._eval(["id", "timer"], c2),
			"lambda_empty": func(): pass,
			"truthy": func(): vm._truthy(1.0),
		}
		for k in parts:
			var f: Callable = parts[k]
			var t := Time.get_ticks_usec()
			for i in N:
				f.call()
			out["part." + k] = snappedf(float(Time.get_ticks_usec() - t) / N, 0.01)
	# pętla tick z lokalnymi odniesieniami (koszt poza samym interpreterem)
	var refs: Array = main.script_host.scripted_refs()
	var t2 := Time.get_ticks_usec()
	for i in 200:
		vm.tick(0.016, refs)
	out["tick(%d refs)" % refs.size()] = snappedf(float(Time.get_ticks_usec() - t2) / 200, 0.01)
	print("RESULT ", JSON.stringify({"us_per_run": out, "checks": 0, "failures": []}))
	quit(0)
