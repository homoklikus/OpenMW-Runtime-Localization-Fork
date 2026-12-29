extends SceneTree
## Skrypty MWScript przetłumaczone na GDScript wobec interpretera na żywych obiektach i z PRAWDZIWYMI funkcjami gry: każdy skrypt
## lokalny obiektów we wczytanych komórkach i każdy działający skrypt globalny wykonany z tego samego stanu dwa razy (interpreter,
## tłumaczenie, ta sama losowość), porównany stan gry po wykonaniu: zmienne, referencje, dziennik, ekwipunek, aktorzy, gracz,
## położenie obiektu i lista błędów. Warianty: zwykła klatka, gracz przy obiekcie, OnActivate, CellChanged, losowe zmienne lokalne.
## Zapis gry po obu przebiegach ma te same pola (stan jest tym, co trafia do zapisu).
## godot --headless --path godot -s res://tests/test_script_live.gd -- --data=DANE [--base=…] [--places="ext:x,y|int:nazwa"] [--mws-compile=0]

const KEYS := ["refs", "globals", "journal", "scripts", "inventories", "actors", "player", "dynamic", "dialogue", "created", "respawn"]
## Zmieniają komórki, okna albo położenie gracza w trakcie skryptu – bez wariantu z losowymi zmiennymi.
const WILD := ["position", "positioncell", "coc", "coe", "wakeuppc", "showrestmenu", "gotojail", "payfine", "playbink", "forcegreeting", "startcombat",
	"placeatpc", "placeatme", "placeitem", "placeitemcell", "journal", "setdelete", "raiserank", "messagebox"]
var main
var s
var failures: Array[String] = []
var stat := {"pairs": 0, "scripts": {}, "changed": 0, "calls": {}, "places": []}

func arg(n: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	_run.call_deferred()

func _snap() -> Dictionary:
	var d := {}
	for k in KEYS:
		d[k] = main.state.get(k).duplicate(true)
	d.scripts = main.state.to_dict({}).scripts.duplicate(true)           # postać z zapisu gry (bez pustych zmiennych)
	d["hour"] = main.envr.game_hour
	d["day"] = main.envr.day
	d["ppos"] = main.player.global_position
	return d

func _restore(d: Dictionary, after: Dictionary) -> void:
	for k in KEYS:
		main.state.set(k, d[k].duplicate(true))
	main.envr.game_hour = d.hour
	main.envr.day = d.day
	main.player.global_position = d.ppos
	for sid in after.refs:
		var a: Dictionary = d.refs.get(sid, {})
		var b: Dictionary = after.refs[sid]
		if a.get("enabled") != b.get("enabled") or a.get("deleted") != b.get("deleted") or str(a.get("ref")) != str(b.get("ref")):
			main.state.ref_changed.emit(sid)

func _node(sid: String):
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_sid", "")) == sid:
				return n
	return null

func _once(c, prog, n, xf: Transform3D, seed_: int) -> Dictionary:
	seed(seed_)
	c.stop = false
	c.failed = false
	s.errors.clear()
	s._mm = -1
	s.button_pressed = seed_ % 3 - 1              # GetButtonPressed: brak, przycisk 0 albo 1
	if n != null:
		(n as Node3D).transform = xf
	if prog != null:
		prog.run(c)
	else:
		s._exec(s.script_rec(c.scr).get("body", []), c)
	var d := _snap()
	d["err"] = s.errors.duplicate()
	d["failed"] = c.failed
	d["xf"] = (n as Node3D).transform if n != null and is_instance_valid(n) else null
	if main.msgbox != null and main.msgbox.visible and main.has_method("press_message_button"):
		main.press_message_button(0)
	return d

func _cmp(a, b, path: String, out: Array) -> void:
	if out.size() > 5:
		return
	if a is Dictionary and b is Dictionary:
		for k in a:
			if b.has(k):
				_cmp(a[k], b[k], path + "/" + str(k), out)
			else:
				out.append("%s/%s brak w tłumaczeniu" % [path, k])
		for k in b:
			if not a.has(k):
				out.append("%s/%s tylko w tłumaczeniu" % [path, k])
	elif a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			_cmp(a[i], b[i], "%s/%d" % [path, i], out)
	elif typeof(a) != typeof(b) or a != b:
		out.append("%s: %s | %s" % [path, str(a).left(60), str(b).left(60)])

func _pair(sid: String, base: String, scr: String, key: String, variant: String, k: int) -> void:
	var rec: Dictionary = s.script_rec(scr)
	if rec.is_empty() or not (rec.get("errors", []) as Array).is_empty() or not s._refs_known(scr, rec):
		return
	if not _progs.has(scr):
		_progs[scr] = MWScriptProgram.build(s, scr, rec)
	var prog = _progs[scr]
	if prog == null:
		failures.append("nie przetłumaczony: " + scr)
		return
	var n = _node(sid) if not sid.is_empty() else null
	if n == null and not sid.is_empty():
		return
	var before := _snap()
	if variant != "klatka" and n != null:
		main.player.global_position = (n as Node3D).global_position + Vector3(1.2, 0.3, 0.4)
	if variant == "losowe":
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([scr, k])
		var loc := {}
		for v in rec.get("locals", {}):
			loc[v] = float([0, 0, 1, 1, 2, 10, -1][rng.randi() % 7])
		main.state.scripts.locals[key] = loc
	var start := _snap()
	start["ppos"] = main.player.global_position
	var res := []
	for compiled in [false, true]:
		n = _node(sid) if not sid.is_empty() else null
		var c = s.Ctx.new()
		c.sid = sid
		c.base = base
		c.scr = scr
		c.key = key
		c.node = n
		s.activated.clear()
		if variant == "aktywacja":
			s.activated[sid] = true
		s.cell_changed = variant == "komorka"
		var xf: Transform3D = (n as Node3D).transform if n != null else Transform3D()
		if res.size() == 1:
			xf = _xf0
		else:
			_xf0 = xf
		var r := _once(c, prog if compiled else null, n, xf, hash([scr, variant, k]))
		res.append(r)
		_restore(start, r)
	stat.pairs += 1
	stat.scripts[scr] = true
	var ch := []
	_cmp(start.refs, res[0].refs, "refs", ch)
	_cmp(start.scripts.locals.get(key, {}), res[0].scripts.locals.get(key, {}), "locals", ch)
	if not ch.is_empty():
		stat.changed += 1
	var diff := []
	_cmp(res[0], res[1], "", diff)
	if not diff.is_empty():
		failures.append("%s (%s) %s: %s" % [scr, sid, variant, "; ".join(diff.slice(0, 3))])
	_restore(before, start)

var _progs := {}
var _xf0 := Transform3D()

class OrderDb extends RefCounted:
	func get_object(b: String) -> Dictionary:
		return {"type": {"n": "NPC_", "c": "CREA", "d": "DOOR", "a": "ACTI"}[b.left(1)], "script": "s"}

class OrderMain extends RefCounted:
	var loaded := {}
	var db := OrderDb.new()
	var state := {"refs": {}}

## LocalScripts::addCell: komórki po kolei, w komórce typ po typie (aktywatory … stworzenia, drzwi … NPC), w typie – kolejność
## referencji. Od tego zależy, czy skrypt kruka zdąży wyłączyć wiedźmę, zanim ta zacznie rozmowę (Gloomy Cave).
func _order() -> void:
	var m := OrderMain.new()
	for ids in [["n1", "d1", "c1", "a1", "c2", "n2"], ["d3", "a3"]]:
		var cell := Node.new()
		var refs := Node.new()
		refs.name = "Refs"
		cell.add_child(refs)
		for id in ids:
			var x := Node.new()
			x.set_meta("mw_base", id)
			x.set_meta("mw_sid", id)
			refs.add_child(x)
		m.loaded[ids[0]] = cell
	var got: Array = load("res://scripts/mw/mw_script_host.gd").new(m).scripted_refs().map(func(n): return String(n.get_meta("mw_base")))
	if got != ["a1", "c1", "c2", "d1", "n1", "n2", "a3", "d3"]:
		failures.append("kolejność skryptów w komórce: %s" % [got])
	for c in m.loaded.values():
		c.free()

func _place() -> void:
	s._entries(main.script_host.scripted_refs())
	var list := []
	var per := {}
	for n in main.script_host.scripted_refs().duplicate():
		if not is_instance_valid(n):
			continue
		var b := String(n.get_meta("mw_base", "")).to_lower()
		var scr := String(main.db.get_object(b).get("script", "")).to_lower()
		per[scr] = int(per.get(scr, 0)) + 1
		if int(per[scr]) <= 3 and not scr.is_empty():                # trzy obiekty na skrypt w miejscu
			list.append([String(n.get_meta("mw_sid", "")), b, scr])
	for e in list:
		var wild: bool = (s.script_rec(e[2]).get("functions", []) as Array).any(func(f): return String(f) in WILD)
		for v in ["klatka", "blisko", "aktywacja", "komorka", "losowe", "losowe", "losowe"]:
			if v == "losowe" and wild:
				continue
			if v == "aktywacja" and String(main.db.get_object(e[1]).get("type", "")) == "DOOR" \
					and "activate" in (s.script_rec(e[2]).get("functions", []) as Array):
				continue                                             # Activate na drzwiach przenosi gracza do innej komórki
			_pair(e[0], e[1], e[2], e[0], v, stat.pairs)
	for g in (main.state.scripts.running as Array).duplicate():
		for v in ["klatka", "komorka"]:
			_pair("", "", String(g), "global:" + String(g), v, stat.pairs)

func _run() -> void:
	_order()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	s = main.scripts
	s._in_tick = true
	main.set_process(false)                      # stan zmieniają tylko porównywane skrypty
	main.set_physics_process(false)
	for p in arg("places", "").split("|", false):
		main.set_process(true)
		if p.begins_with("int:"):
			main.travel({"cell_key": p.to_lower(), "cell_name": String(main.db.find_cell(p.to_lower()).get("name", "")), "transform": main.find_interior_position(p.substr(4))})
		else:
			var xy := p.substr(4).split(",")
			main.travel({"cell_key": "", "cell_name": "", "transform": Transform3D(Basis(), MWCoords.mw_to_godot(Vector3((float(xy[0]) + 0.5) * 8192.0, (float(xy[1]) + 0.5) * 8192.0, 2000.0)))})
		for i in 60:
			await process_frame
		main.set_process(false)
		_place()
		stat.places.append([p, stat.pairs])
	if stat.places.is_empty():
		_place()
	if stat.pairs == 0:
		failures.append("brak skryptów do porównania")
	print("RESULT ", JSON.stringify({"test": "script_live", "pairs": stat.pairs, "scripts": stat.scripts.size(), "changed_state": stat.changed, "places": stat.places,
		"failed": failures.size(), "failures": failures.slice(0, 25)}))
	quit(1 if failures.size() > 0 else 0)
