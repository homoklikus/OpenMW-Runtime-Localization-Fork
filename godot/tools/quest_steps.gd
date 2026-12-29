extends SceneTree
## Sprawdzenie, czy zadania da się wykonać: każda odpowiedź w rozmowie, której skrypt wyniku zapisuje dziennik, jest naprawdę
## wybierana w grze – komórka z rozmówcą, powitanie, temat (albo pytanie po pytaniu), skrypt wyniku, indeks w dzienniku.
## Plan (kto, gdzie, które odpowiedzi i warunki) przygotowuje tools/quest_plan.py; warunki spoza rozmowy (inne zadania,
## przedmioty, ranga, poziom) ustawia tu sterownik, wybór odpowiedzi – zwykły filtr rozmowy. W wyniku tylko identyfikatory.
## godot --headless --path godot -s res://tools/quest_steps.gd -- --data=DANE --scripts=1 --ai=0 --plan=plan.json --out=wynik.json

const KEYS := ["journal", "dialogue", "globals", "scripts", "actors", "inventories", "player"]
var main
var dl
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
	for i in 8:
		if main.msgbox != null and is_instance_valid(main.msgbox) and main.msgbox.visible:
			main.press_message_button(0)
		elif main.message_boxes != null and main.message_boxes.is_interactive():
			main.message_boxes.interactive_buttons[0].pressed.emit()
		elif main.gui.is_gui_mode():
			main.gui.pop_closing()
		else:
			return
		await process_frame

func _save_state() -> void:
	for k in KEYS:
		snap[k] = (main.state.get(k) as Dictionary).duplicate(true)

func _restore() -> void:
	for k in KEYS:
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

# --- warunki ------------------------------------------------------------------------------------------------

static func _key(c: Dictionary) -> String:
	return String(c.func) + "|" + String(c.get("name", "")).to_lower()

static func _neg(c: Dictionary) -> Dictionary:
	var d := c.duplicate()
	d["cmp"] = {"==": "!=", "!=": "==", ">": "<=", "<=": ">", "<": ">=", ">=": "<"}[String(c.get("cmp", "=="))]
	return d

func _value(list: Array, now: float) -> Variant:
	var cand := [now, 0.0]
	for c in list:
		var w := float(c.get("value", 0))
		cand.append_array([w, w + 1.0, w - 1.0])
	for v in cand:
		if (v >= 0.0 or String(list[0].func) in ["global", "local", "notlocal"]) and list.all(func(c): return dl.compare(c, v)):
			return v
	return null

func _now(c: Dictionary, a: Dictionary) -> float:
	match String(c.func):
		"global": return main.scripts.get_global(String(c.name))
		"local", "notlocal":
			var v = dl._local_value(c, a)
			return float(v) if v != null else 0.0
	var pc := String(c.func).substr(2)
	if String(c.func) in dl.T_INTEGER or (String(c.func).begins_with("pc") and (pc in dl.ATTRS or pc in dl.SKILLS)):
		return float(dl._select_int(c, a))
	if pc in ["health", "magicka", "fatigue"]:
		return float(main.player_stats().get(pc, 0.0))
	if String(c.func) in dl.T_BOOLEAN:
		return 1.0 if dl._select_bool(c, a) else 0.0
	return 0.0

## Ustawienie jednej wielkości; "" – udane.
func _put(c: Dictionary, v: float, a: Dictionary) -> String:
	var f := String(c.func)
	var name := String(c.get("name", "")).to_lower()
	var st: Dictionary = main.player_stats()
	var actors: Dictionary = main.state.actors
	if f.begins_with("pc") and f.substr(2) in dl.ATTRS:
		st.attributes[dl.ATTRS.find(f.substr(2))] = int(v)
		return ""
	if f.begins_with("pc") and f.substr(2) in dl.SKILLS:
		st.skills[dl.SKILLS.find(f.substr(2))] = int(v)
		return ""
	match f:
		"journal":
			main.state.journal[name] = int(v)
		"dead":
			dl._ds().deaths[name] = int(v)
		"item":
			var inv = main.interaction.inventory
			var have: int = inv.count_of("player", {}, name)
			if not inv.is_item(name):
				return "" if v == 0.0 else "nieznany przedmiot " + name
			if int(v) > have:
				inv.add("player", {}, name, int(v) - have)
			elif int(v) < have:
				inv.remove("player", {}, name, have - int(v))
		"global":
			main.scripts.set_global(name, v)
		"local", "notlocal":
			if dl._local_value(c, a) == null:
				return "brak zmiennej lokalnej " + name
			main.scripts._locals(a.sid)[name] = v
		"pclevel": st["level"] = int(v)
		"pcreputation": st["reputation"] = int(v)
		"pccrimelevel": st["bounty"] = int(v)
		"pchealth", "pcmagicka", "pcfatigue": st[f.substr(2)] = v
		"pcgender": st["female"] = v == 1.0
		"samesex": st["female"] = bool(a.rec.get("female", false)) == (v == 1.0)
		"samerace":
			if v == 1.0:
				st["race"] = a.rec.get("race", "")
		"samefaction", "pcexpelled":
			var nf: String = dl.faction_of(a)
			if nf.is_empty():
				return "rozmówca bez frakcji"
			if f == "samefaction":
				if v == 1.0:
					dl.join_faction(nf)
				else:
					dl.player_factions().erase(nf)
			else:
				dl.join_faction(nf)
				dl.player_factions()[nf]["expelled"] = v == 1.0
		"rankrequirement":
			var nf2: String = dl.faction_of(a)
			dl.join_faction(nf2)
			for i in 8:
				st.attributes[i] = 100 if int(v) & 1 else 10
			for i in 27:
				st.skills[i] = 100 if int(v) & 1 else 5
			dl.set_faction_reputation(nf2, 1000 if int(v) & 2 else 0)
		"pcvampire":
			(st.spells as Array).erase("vampire sun damage")
			if v == 1.0:
				st.spells.append("vampire sun damage")
			main.magic.invalidate_effects()
		"talkedtopc":
			dl._npc_state(a)["talked"] = v == 1.0
			dl.talked = v == 1.0
		"pcclothingmodifier":
			if v == 0.0:
				st["equipment"] = {}
			else:
				return "ubranie o wartości %d" % int(v)
		"attacked", "alarmed":
			main.combat._actor_state({"sid": a.sid})[f] = v == 1.0
		"friendhit":
			main.combat._actor_state({"sid": a.sid})["friendly_hits"] = int(v)
		_:
			return "" if v == _now(c, a) else "warunek poza sterownikiem: " + f
	return ""

func _apply(cons: Dictionary, a: Dictionary) -> String:
	for k in cons:
		var list: Array = cons[k]
		var c: Dictionary = list[0]
		if String(c.func) in ["choice", "random100"]:
			continue
		if String(c.func) in dl.T_INVERTED:
			if not dl._select_bool(c, a):
				return "rozmówca nie spełnia " + k
			continue
		var l2: Array = list.map(func(x): return _neg(x)) if String(c.func) == "notlocal" else list
		if String(c.func) == "notlocal" and dl._local_value(c, a) == null:
			continue
		var v = _value(l2, _now(c, a))
		if v == null:
			return "sprzeczne warunki " + k
		var err := _put(c, v, a)
		if not err.is_empty():
			return err
		if String(c.func) != "dead" and absf(_now(c, a) - float(v)) > 0.01:
			return "nie dało się ustawić %s = %s (jest %s)" % [k, v, _now(c, a)]
	return ""

func _merge(cons: Dictionary, conds: Array) -> void:
	for c in conds:
		var k := _key(c)
		if not cons.has(k):
			cons[k] = []
		cons[k].append(c)

func _player_for(info: Dictionary, a: Dictionary, want: int, nofac: Dictionary) -> void:
	var pcf := String(info.get("pcfaction", "")).to_lower()
	var rank := int(info.get("pcrank", -1))
	if pcf.is_empty() and rank != -1:
		pcf = dl.faction_of(a)
	if not pcf.is_empty():
		if dl.player_rank(pcf) < maxi(rank, 0):
			dl.player_factions()[pcf] = {"rank": maxi(rank, 0), "expelled": false}
	for f in nofac:                             # odpowiedź dla członka frakcji zasłaniała szukaną
		if f != pcf:
			dl.player_factions().erase(f)
	if a.npc:
		dl.set_base_disposition(a, 100)
		if want < 100:                          # postawa tuż pod progiem odpowiedzi, która zasłaniała szukaną
			dl.set_base_disposition(a, 0)
			dl.set_base_disposition(a, want - dl.derived_disposition(a, false))

## Odpowiedź, którą wybrałby filtr: temat albo powitanie (pierwsze pasujące z „Greeting 0–9”).
func _hit(t: String, a: Dictionary, greeting: bool) -> Array:
	if greeting:
		for g in dl._greeting_ids:
			var r: Array = dl.search(g, a, false)
			if not r.is_empty():
				return r
		return []
	return dl.search(t, a, true)

## Doprowadza do tego, że filtr wybiera info: ustawia jego warunki, a wcześniejszą pasującą odpowiedź wyklucza, zmieniając
## jeden z jej warunków. "" – udane.
func _aim(t: String, info: Dictionary, a: Dictionary, greeting: bool, cons: Dictionary) -> String:
	_merge(cons, info.get("conditions", []))
	var tried := {}
	var last := ""
	var want := 100
	var nofac := {}
	for round in 60:
		_player_for(info, a, want, nofac)
		var err := _apply(cons, a)
		if not err.is_empty():
			if last.is_empty():
				return err
			# ostatnie wykluczenie sprzeczne z warunkami – cofnięcie i następny warunek
			(cons[last] as Array).pop_back()
			if (cons[last] as Array).is_empty():
				cons.erase(last)
			_apply(cons, a)
		if greeting:
			dl.talked = dl.talked_to_player(a)
		dl._cand.clear()
		var r := _hit(t, a, greeting)
		if r.is_empty():
			return "żadna odpowiedź nie pasuje"
		var h: Dictionary = r[1]
		if String(h.id) == String(info.id):
			return ""
		last = ""
		if int(h.get("disposition", 0)) > int(info.get("disposition", 0)) and want >= int(h.disposition):
			want = int(h.disposition) - 1
			continue
		var hf := String(h.get("pcfaction", "")).to_lower()
		if hf.is_empty() and int(h.get("pcrank", -1)) >= 0:
			hf = dl.faction_of(a)
		if not hf.is_empty() and not nofac.has(hf) and String(info.get("pcfaction", "")).is_empty() and int(info.get("pcrank", -1)) < 0:
			nofac[hf] = true
			continue
		for c in h.get("conditions", []):
			var tk := String(h.id) + _key(c) + String(c.cmp) + str(c.value)
			if tried.has(tk) or String(c.func) in ["choice", "random100"] or String(c.func) in dl.T_INVERTED:
				continue
			tried[tk] = true
			last = _key(c)
			if not cons.has(last):
				cons[last] = []
			cons[last].append(_neg(c))
			break
		if last.is_empty():
			return "zasłania %s:%s" % [r[0], h.id]
	return "nie znaleziono stanu"

func _find(t: String, id: String) -> Dictionary:
	for i in dl.dialogue(t).get("infos", []):
		if String(i.id) == id:
			return i
	return {}

func _node(sid: String) -> Node3D:
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs != null:
			for n in refs.get_children():
				if String(n.get_meta("mw_sid", "")) == sid:
					return n
	return null

## Pierwsza droga (rozmówca + łańcuch pytań), która działa; bez żadnej – wynik pierwszej.
func _step(s: Dictionary) -> Dictionary:
	var first := {}
	for o in s.options:
		var x: Dictionary = s.duplicate()
		x.merge(o, true)
		_restore()
		dl.actor = {}
		dl._cand.clear()
		var r := _try(x)
		if bool(r.get("ok", false)):
			return r
		if first.is_empty():
			first = r
	return first

func _try(s: Dictionary) -> Dictionary:
	var r := {"base": s.base, "t": s.t, "id": s.chain.back(), "sets": s.sets, "ok": false}
	var node := _node(String(s.sid))
	var a: Dictionary
	if node != null:
		a = dl.make_actor(node)
	else:
		r["far"] = true
		var npc: bool = dl.records.record("npc", String(s.base)).size() > 0
		var rec: Dictionary = dl.records.record("npc" if npc else "creature", String(s.base))
		if rec.is_empty():
			r["why"] = "brak rekordu rozmówcy"
			return r
		a = {"sid": String(s.sid) if not String(s.sid).is_empty() else "quest:" + String(s.base), "base": String(s.base), "node": null, "npc": npc,
				"rec": rec, "script": String(rec.get("script", "")).to_lower()}
	var greeting: bool = String(dl.dialogue(s.t).get("type", "")) == "greeting"
	var err0: Dictionary = main.scripts.errors.duplicate()
	var uns0: Dictionary = main.scripts.unsupported.duplicate()
	var cons := {}
	if not greeting:
		if not dl.start(node, a):
			r["no_greeting"] = true
		var act: Dictionary = dl.actor if not dl.actor.is_empty() else a
		_restore()
		dl.actor = act
		dl.in_choice = false
		dl.goodbye_flag = false
		dl.choices = []
		dl.choice = -1
		dl._ds().known[String(s.t)] = true
	else:
		dl.actor = {}
		dl.choice = -1
	for i in (s.chain as Array).size():
		var info := _find(s.t, String(s.chain[i]))
		if i == 0:
			var e := _aim(s.t, info, a, greeting, cons)
			if not e.is_empty():
				r["why"] = e
				r["at"] = i
				return r
			if greeting:
				if not dl.start(node, a):
					r["why"] = "powitanie nie ruszyło"
					return r
			elif String(dl.dialogue(s.t).get("type", "")) == "persuasion":
				dl._execute_topic(String(s.t))          # wynik udanej perswazji (podziw, groźba, łapówka)
			else:
				if r.has("no_greeting"):
					var gr := _hit("", a, true)
					if not gr.is_empty():                   # powitanie zależne od stanu zadania
						r.erase("no_greeting")
				if not dl.available_topics().has(String(s.t)):
					r["why"] = "temat niedostępny"
					return r
				dl.last_topic = ""
				dl.select_topic(s.t)
		else:
			var n := int(s.choices[i])
			if not dl.choices.any(func(c): return int(c[1]) == n):
				r["why"] = "brak pytania z odpowiedzią %d (są %s)" % [n, dl.choices.map(func(c): return c[1])]
				r["at"] = i
				return r
			cons = {}
			var jb: Dictionary = main.state.journal.duplicate()
			dl.choice = n
			var e2 := _aim(String(dl.last_topic), info, a, false, cons)
			dl.choice = -1
			if not e2.is_empty():
				r["why"] = e2
				r["at"] = i
				return r
			if jb != main.state.journal:
				r["mid"] = true                 # po drodze trzeba było przestawić dziennik
			dl.answer(n)
	var bad := []
	for q in s.sets:
		if int(main.state.journal.get(String(q[0]), 0)) < int(q[1]):        # Journal nie cofa indeksu
			bad.append([q[0], q[1], int(main.state.journal.get(String(q[0]), 0))])
	r.ok = bad.is_empty()
	if not bad.is_empty():
		r["why"] = "dziennik %s" % [bad]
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

func _go(g: Dictionary) -> bool:
	var t := Transform3D(Basis(), Vector3(g.pos[0], g.pos[1], g.pos[2]))
	main.travel({"cell_key": g.key if String(g.key).begins_with("int:") else "", "cell_name": g.name if String(g.key).begins_with("int:") else "",
			"transform": t, "no_snap": true})
	var sid := String(g.steps[0].options[0].sid)
	for i in 900:
		await process_frame
		if i > 20 and (sid.is_empty() or _node(sid) != null) and not main.loaded.is_empty():
			break
	await _frames(3)
	await _close_windows()
	return true

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	await _close_windows()
	dl = main.dialogue
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("plan")))
	var from := int(_arg("from", "0"))
	var groups: Array = plan.groups.slice(from, from + int(_arg("count", "100000")))
	var t0 := Time.get_ticks_msec()
	_save_state()
	var gi := 0
	for g in groups:
		_restore()
		await _go(g)
		for s in g.steps:
			_restore()
			var r := _step(s)
			r["cell"] = g.name
			if not r.has("base"):
				r["base"] = s.options[0].base
			results.append(r)
			dl.actor = {}
			dl._cand.clear()
			await _close_windows()
		gi += 1
		if gi % 20 == 0:
			print("QUEST %d/%d kroków %d ok %d %d s" % [gi, groups.size(), results.size(), results.filter(func(x): return x.ok).size(), (Time.get_ticks_msec() - t0) / 1000])
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"steps": results, "partial": dl.partial, "errors": main.scripts.errors, "unsupported": main.scripts.unsupported}, " "))
	f.close()
	print("QUEST DONE kroków %d ok %d" % [results.size(), results.filter(func(x): return x.ok).size()])
	quit(0)
