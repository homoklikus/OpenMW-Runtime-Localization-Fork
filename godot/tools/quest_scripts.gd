extends SceneTree
## Sprawdzenie, czy zadania da się wykonać, część 2: skrypty zapisujące dziennik (śmierć postaci, aktywacja, podejście, liczniki,
## skrypty globalne). Dla każdego wpisu: komórka z obiektem, warunki prowadzące do Journal ustawione w grze (zabicie, aktywacja,
## odległość, dziennik, przedmioty, zmienne), potem zwykłe klatki – skrypt ma sam zapisać indeks. Plan: tools/quest_plan.py.
## godot --headless --path godot -s res://tools/quest_scripts.gd -- --data=DANE --scripts=1 --plan=plan.json --out=wynik.json

const KEYS := ["journal", "dialogue", "globals", "scripts", "actors", "inventories", "player", "refs", "respawn", "dynamic", "extra"]
const WAIT := ["saydone", "getaipackagedone", "getsecondspassed", "random", "getlos", "getdetected", "menumode",
	"getsoundplaying", "cellchanged", "getinterior", "gettarget", "getstandingpc", "getbuttonpressed"]
var main
var results := []
var snap := {}

func _init() -> void:
	_run.call_deferred()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _close_windows() -> void:
	for i in 12:
		if main.msgbox != null and is_instance_valid(main.msgbox) and main.msgbox.visible:
			main.press_message_button(0)
		elif main.message_boxes != null and main.message_boxes.is_interactive():
			main.message_boxes.interactive_buttons[0].pressed.emit()
		elif main.dialogue_window != null and main.dialogue_window.visible:
			main.dialogue_window.close(true)
		elif main.gui.is_gui_mode():
			main.gui.pop_closing()
		else:
			return
		await process_frame

func _save_state() -> void:
	for k in KEYS:
		if main.state.get(k) is Dictionary:
			snap[k] = (main.state.get(k) as Dictionary).duplicate(true)

func _restore() -> void:
	for k in snap:
		var d: Dictionary = main.state.get(k)
		var s: Dictionary = (snap[k] as Dictionary).duplicate(true)
		if k == "player":
			var ch: Dictionary = d.get("character", {})
			ch.clear()
			ch.merge(s.get("character", {}))
			s["character"] = ch
		d.clear()
		d.merge(s)
	main.magic.invalidate_effects()
	main.scripts.inactive.clear()
	main.script_host._say_until.clear()                    # mowa z poprzedniego sprawdzenia
	if main.audio != null:
		main.audio.stop_say("player")

func _node(sid: String, base := "") -> Node3D:
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs != null:
			for n in refs.get_children():
				if (not sid.is_empty() and String(n.get_meta("mw_sid", "")) == sid) or (sid.is_empty() and String(n.get_meta("mw_base", "")).to_lower() == base):
					return n
	return null

func _pick(op: String, v: float) -> float:
	match op:
		"==", ">=", "<=": return v
		"!=": return v + 1.0 if v <= 0.0 else 0.0
		">": return v + 1.0
	return v - 1.0

func _spell_of_type(t: int) -> String:
	var all: Dictionary = main.dialogue.records._records.get("spell", {})
	for s in all:
		if int(all[s].get("spell_type", 0)) == t:
			return s
	return ""

func _who(n: Node3D) -> Dictionary:
	return {"sid": String(n.get_meta("mw_sid", "")), "base": String(n.get_meta("mw_base", "")).to_lower(), "script": "", "node": n}

## Wartość spełniająca wszystkie warunki na tę samą wielkość (inaczej tylko ten jeden).
func _value(c: Dictionary, s: Dictionary) -> float:
	var same: Array = (s.conds as Array).filter(func(x): return x.name == c.name and x.ref == c.ref and str(x.args) == str(c.args))
	var cand := [_pick(String(c.op), float(c.v))]
	for x in same:
		cand.append_array([float(x.v), float(x.v) + 1.0, float(x.v) - 1.0, 0.0])
	for v in cand:
		if same.all(func(x): return main.dialogue.compare({"cmp": x.op, "value": x.v}, v)):
			return v
	return cand[0]

## Jeden warunek; "" – ustawiony albo do odczekania.
func _apply(c: Dictionary, s: Dictionary, target: Node3D) -> String:
	var v := _value(c, s)
	var name := String(c.name)
	var arg := String(c.args[0]).to_lower() if not (c.args as Array).is_empty() else ""
	var on: Node3D = target
	if String(c.ref) == "player":
		on = main.player
	elif not String(c.ref).is_empty():
		on = _node("", String(c.ref))
	var st: Dictionary = main.player_stats()
	if c.k == "var":
		if name == "dream":                       # wynik GetPCCell w tej samej klatce
			return ""
		if name == "pcvampire" and v == 1.0:
			if not "vampire sun damage" in st.spells:
				st.spells.append("vampire sun damage")
				main.magic.invalidate_effects()
		if name == "button":
			main.scripts.button_pressed = int(v)
		if main.scripts.script_has_local(s.script, name):
			main.scripts._locals(s.key)[name] = v
		else:
			main.scripts.set_global(name, v)
		return ""
	if name in WAIT:
		return ""
	match name:
		"getjournalindex": main.state.journal[arg] = int(v)
		"getdeadcount": main.dialogue._ds().deaths[arg] = int(v)
		"getitemcount":
			var inv = main.interaction.inventory
			if String(c.ref) == "player" or (String(c.ref).is_empty() and target == null):
				var have: int = inv.count_of("player", {}, arg)
				if int(v) > have:
					inv.add("player", {}, arg, int(v) - have)
				elif int(v) < have:
					inv.remove("player", {}, arg, have - int(v))
			elif on != null:
				var f: Dictionary = main.combat.fighter_of(on)
				if f.is_empty():
					return "getitemcount na " + String(c.ref)
				var h2: int = inv.count_of(f.sid, f.rec, arg)
				if int(v) > h2:
					inv.add(f.sid, f.rec, arg, int(v) - h2)
				elif int(v) < h2:
					inv.remove(f.sid, f.rec, arg, h2 - int(v))
		"ondeath", "onknockout", "gethealth":
			if on == null:
				return "brak obiektu dla " + name
			if name == "ondeath" and v == 1.0 or name == "gethealth" and v <= 0.0:
				main.scripts.run_dialogue([["call", null, "sethealth", [["num", 0.0]]]], _who(on))
			elif name == "gethealth":
				main.scripts.run_dialogue([["call", null, "sethealth", [["num", v]]]], _who(on))
			elif name == "onknockout":
				main.scripts.run_dialogue([["call", null, "setfatigue", [["num", -50.0]]]], _who(on))
		"onactivate":
			if on == null:
				return "brak obiektu do aktywacji"
			if v == 1.0:
				main.activate(on)
		"getdistance":
			var to: Node3D = _node("", arg) if arg != "player" else target
			if to == null:
				return "brak celu odległości " + arg
			var d: float = (maxf(v * 0.4, 0.0) if String(c.op) in ["<", "<="] else v + 300.0) / MWCoords.UNITS_PER_METER
			if String(c.op) in ["<", "<="] and d > 1.5:
				d = 1.5
			if arg != "player" and String(c.ref).is_empty() and target != null:
				to.global_position = target.global_position + Vector3(d, 0.2, 0)      # drugi aktor do obiektu skryptu
				return ""
			main.player.global_position = to.global_position + Vector3(d, 0.2, 0)
		"getdisabled":
			if on != null:
				main.scripts.run_dialogue([["call", null, "disable" if v == 1.0 else "enable", []]], _who(on))
		"getspelleffects":
			var spr: Dictionary = main.dialogue.records.record("spell", arg)
			if v == 1.0:
				main.magic.inflict(main.combat.player_fighter(), {}, {"id": arg, "name": "q", "kind": "spell"}, spr.get("effects", []), spr)
		"getspell":
			if on != null and on != main.player:
				main.scripts.run_dialogue([["call", null, "addspell" if v == 1.0 else "removespell", [["str", arg]]]], _who(on))
			elif v == 1.0:
				(st.spells as Array).append(arg)
			else:
				(st.spells as Array).erase(arg)
		"getcommondisease", "getblightdisease":
			if on != null and on != main.player:
				var fd: Dictionary = main.combat.fighter_of(on)
				if not fd.is_empty() and v == 0.0:
					for sp in main.magic.actor_spells(fd).duplicate():
						if int(main.dialogue.records.record("spell", String(sp)).get("spell_type", 0)) in [2, 3]:
							main.scripts.run_dialogue([["call", null, "removespell", [["str", sp]]]], _who(on))
				return ""
			if v == 1.0:
				(st.spells as Array).append(_spell_of_type(3 if name == "getcommondisease" else 2))
				main.magic.invalidate_effects()
		"getrace": st["race"] = arg if v == 1.0 else "dark elf"
		"getpcsleep":
			if v != 0.0 and not main.rest_window.is_resting():
				main.rest_window.sleeping = true
				main.rest_window.rest(4)
		"getpccell": pass
		"getcurrentaipackage":
			if on == null:
				return "brak obiektu dla getcurrentaipackage"
			if String(c.op) == "==" and int(v) == 3 and s.has("follow"):
				if not s.has("followed"):
					main.scripts.run_dialogue([s.follow], _who(on))
					s["followed"] = true
			elif String(c.op) == "==" and int(v) == 3:
				main.scripts.run_dialogue([["call", null, "aifollow", [["str", "player"], ["num", 0.0], ["num", 0.0], ["num", 0.0], ["num", 0.0]]]], _who(on))
		"geteffect":
			var id: int = main.scripts._effect_index(arg)
			if v == 1.0:
				main.magic.inflict(main.combat.player_fighter() if on == null or on == main.player else main.combat.fighter_of(on), {}, {"id": "quest", "name": "q", "kind": "potion"}, [{"effect": id, "min": 1, "max": 1, "duration": 60}])
		_: return "warunek poza sterownikiem: " + name
	return ""

func _travel(cell: Dictionary, sid: String) -> void:
	main.travel({"cell_key": cell.key if String(cell.key).begins_with("int:") else "", "cell_name": cell.name if String(cell.key).begins_with("int:") else "",
			"transform": Transform3D(Basis(), Vector3(cell.pos[0] + 0.9, cell.pos[1] + 0.1, cell.pos[2])), "no_snap": true})
	for i in 900:
		await process_frame
		if i > 15 and (sid.is_empty() or _node(sid) != null) and not main.loaded.is_empty():
			break

func _try(s: Dictionary) -> Dictionary:
	var r := {"script": s.script, "q": s.q, "n": s.n, "ok": false, "conds": (s.conds as Array).map(func(c): return "%s%s %s %s%s" % [
			String(c.ref) + "->" if not String(c.ref).is_empty() else "", c.name, c.args, c.op, c.v])}
	var err0: Dictionary = main.scripts.errors.duplicate()
	var uns0: Dictionary = main.scripts.unsupported.duplicate()
	await _close_windows()
	_restore()
	main.state.journal["zz_quest_tool"] = 1
	await _travel(s.cell, String(s.sid))
	await _close_windows()
	main.god_mode = true
	var target: Node3D = _node(String(s.sid)) if not String(s.sid).is_empty() else null
	if not String(s.sid).is_empty() and target == null:
		r["why"] = "brak obiektu w komórce"
		return r
	if String(s.kind) == "spawn":                          # postać albo rzecz, którą stawia inny skrypt
		main.scripts.run_dialogue([["call", "player", "placeatpc", [["str", s.base], ["num", 1.0], ["num", 100.0], ["num", 1.0]]]], {})
		await _frames(5)
		target = _node("", String(s.base))
		if target == null:
			r["why"] = "PlaceAtPC nie postawiło obiektu"
			return r
		s.sid = String(target.get_meta("mw_sid", ""))
	if String(s.kind) == "item":
		main.interaction.inventory.add("player", {}, String(s.base), 1)
	s["key"] = String(s.sid) if target != null else ("inv:" + String(s.base) if String(s.kind) == "item" else "global:" + String(s.script))
	if String(s.kind) == "global":
		main.scripts.start(s.script)
	await _frames(2)
	if int(main.state.journal.get(s.q, 0)) >= int(s.n):
		r.ok = true
		return r
	if s.has("dest"):                                       # z towarzyszem w miejsce docelowe
		if s.dest.get("pos") == null:
			var w := MWCoords.mw_to_godot(Vector3(s.dest.mw[0], s.dest.mw[1], s.dest.mw[2]))
			s.dest["pos"] = [w.x, w.y, w.z]
		if target != null and target.has_meta("mw_actor"):
			var p: Vector3 = MWCoords.godot_to_mw(Vector3(s.dest.pos[0] + 0.9, s.dest.pos[1] + 0.1, s.dest.pos[2] + 0.9))
			# Position nie wyprowadza aktora z komórki (jak w OpenMW), więc PositionCell: nazwa komórki albo regionu
			var body: Array = [["call", null, "positioncell", [["num", p.x], ["num", p.y], ["num", p.z], ["num", 0.0], ["str", String(s.dest.name).to_lower() if String(s.dest.key).begins_with("int:") else "seyda neen"]]]]
			main.scripts.run_dialogue(body, _who(target))
			await _frames(2)
		await _travel(s.dest, String(s.sid))
		await _close_windows()
		target = _node(String(s.sid)) if not String(s.sid).is_empty() else null
		if not String(s.sid).is_empty() and target == null:
			r["why"] = "obiektu nie ma w miejscu docelowym"
			r["ref_state"] = str(main.state.refs.get(String(s.sid), {})).left(200)
			r["where"] = [main.interior, main.loaded.keys().slice(0, 3)]
			return r
	var order := {"getpcsleep": 4, "onactivate": 3, "ondeath": 2, "getdistance": 1}
	var conds: Array = (s.conds as Array).duplicate()
	conds.sort_custom(func(a, b): return int(order.get(a.name, 0)) < int(order.get(b.name, 0)))
	var why := ""
	for round in 4:
		main.state.journal.erase(s.q)
		for c in conds:
			if c.name in ["ondeath", "onactivate"] and round > 0 and String(c.name) == "ondeath":
				continue
			var e := _apply(c, s, target if is_instance_valid(target) else null)
			if not e.is_empty():
				why = e
		if String(s.kind) == "item":                       # OnPCEquip, założenie, użycie
			main.scripts.set_event_var("inv:" + String(s.base), s.script, "onpcequip")
		for i in 90:
			await process_frame
			if i % 15 == 14:
				await _close_windows()
			if int(main.state.journal.get(s.q, 0)) >= int(s.n):
				r.ok = true
				break
		if r.ok:
			r["round"] = round
			break
	if not r.ok:
		if target != null and is_instance_valid(target) and target.has_meta("mw_actor"):
			var ast: Dictionary = main.combat._actor_state(main.combat.fighter_of(target))
			r["dbg"] = [ast.get("has_died"), ast.get("death_pending"), main.scripts.get_global("pcvampire"), main.script_host.menu_mode(), main.scripts.get_global("gamehour"),
					main.scripts.inactive.keys().slice(0, 3), main.dialogue._select_bool({"func": "pcvampire"}, {}), float(main.ai.current_type(target))]
		r["dead"] = target != null and is_instance_valid(target) and target.has_meta("mw_actor") and main.combat.is_dead(main.combat.fighter_of(target))
		r["why"] = why if not why.is_empty() else "indeks %d zamiast %d" % [int(main.state.journal.get(s.q, 0)), int(s.n)]
		if target != null and is_instance_valid(target):
			r["locals"] = main.scripts._locals(s.key).duplicate()
	var ne := {}
	for e in main.scripts.errors:
		if int(main.scripts.errors[e]) != int(err0.get(e, 0)):
			ne[e] = true
	for u in main.scripts.unsupported:
		if int(main.scripts.unsupported[u]) != int(uns0.get(u, 0)):
			ne["nieobsługiwane " + String(u)] = true
	if not ne.is_empty():
		r["errors"] = ne.keys()
	return r

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	await _close_windows()
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("plan")))
	var from := int(_arg("from", "0"))
	var list: Array = plan.scripts.slice(from, from + int(_arg("count", "100000")))
	var only := _arg("only")
	if not only.is_empty():
		list = plan.scripts.filter(func(x): return String(x.script) in only.split(","))
	var t0 := Time.get_ticks_msec()
	Engine.max_fps = 60
	main.player_stats()["health_base"] = 5000.0
	main.player_stats()["health"] = 5000.0
	_save_state()
	var stopped := false
	for s in list:
		var r: Dictionary = await _try(s)
		results.append(r)
		print("QS %d %s %s %d %s" % [results.size() + from - 1, "ok" if r.ok else "--", s.script, int(s.n), r.get("why", "")])
		await _close_windows()
		if float(main.player_stats().get("health", 0)) <= 0.0 or paused:
			r["player_dead"] = true                      # koniec gry – dalej w nowym procesie (--from)
			stopped = true
			break
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"steps": results, "errors": main.scripts.errors, "unsupported": main.scripts.unsupported, "next": from + results.size()}, " "))
	f.close()
	print("QUEST DONE %d ok %d t %d s (%d s)" % [results.size(), results.filter(func(x): return x.ok).size(), 1 if stopped else 0, (Time.get_ticks_msec() - t0) / 1000])
	quit(3 if stopped else 0)
