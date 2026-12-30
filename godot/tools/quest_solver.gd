extends "res://tools/quest_playthrough.gd"
## Zadania po kolei w jednej ciągłej grze, bez ręcznie pisanych kroków: dla każdego zadania sterownik sam ustala, co
## przesuwa dziennik (rozmowa albo skrypt), jakie to ma warunki i jak je spełnić – kogo zapytać, co zabrać lub kupić, kogo
## pokonać, od kogo dowiedzieć się o temacie. Po każdym wykonanym działaniu plan jest liczony od nowa z bieżącego stanu gry.
## Dziennik zmieniają wyłącznie rozmowy i skrypty gry. Baza: tools/quest_auto.py.
## godot --headless --fixed-fps 60 --path godot -s res://tools/quest_solver.gd -- --data=DANE --scripts=1 --db=baza.json
##     --goals=fg_,mg_rat --load=zapis --save=katalog/nazwa --out=wynik.json [--skip=q1,q2] [--manual=kroki.json]

const INF := 1.0e6
const LIMIT := 2500.0              # droższa droga to błądzenie po cudzych zadaniach, nie rozwiązanie
var db := {}
var info := {}                    # "temat/id" → odpowiedź
var acts := []                    # działania: {k: d|s, pre, j, …}
var by_q := {}                    # zadanie → [[n, nr działania]]
var by_item := {}
var by_rank := {}
var by_var := {}
var by_fac_clear := {}
var fails := {}
var cost := []                    # koszt działania z bieżącego stanu (h_add)
var jc := {}                      # zadanie → {n: koszt}
var ic := {}
var rc := {}
var vc := {}
var oc := {}                      # ukryta postać → koszt ujawnienia
var pc := {}                      # frakcja → koszt następnego działania dającego w niej reputację
var fc := {}                      # towarzysz → koszt namówienia, żeby szedł
var sc := {}                      # skrypt globalny → koszt uruchomienia
var tc := {}                      # temat → koszt poznania
var by_topic := {}
var veil := {}                    # działania zasłonięte inną odpowiedzią – do najbliższej zmiany stanu
var used := {}                    # źródła rzeczy, które zawiodły
var btn := 0
var trace := []
var manual := {}
var deadline := 0
var ephemeral := {}               # działanie → dodatkowe warunki (odpowiedź zasłonięta inną)
var actor_use := {}               # postać → ile niezrobionych działań jej potrzebuje

# --- okna: przy pytaniu skryptu wybór przycisku z warunku (button == n) -----------------------------------------------

func _close_windows() -> void:
	for i in 12:
		if main.msgbox != null and is_instance_valid(main.msgbox) and main.msgbox.visible:
			if not main.press_message_button(btn):
				main.press_message_button(0)
		elif main.message_boxes != null and main.message_boxes.is_interactive():
			var bs: Array = main.message_boxes.interactive_buttons
			bs[btn if btn < bs.size() else 0].pressed.emit()
		elif main.book_window != null and main.book_window.visible:
			main.book_window.close()
		else:
			break
		await process_frame
	await super._close_windows()

# --- warunki ------------------------------------------------------------------------------------------------------------

func _j(q: String) -> int:
	return int(main.state.journal.get(q.to_lower(), 0))

var pseudo := {}
func _pseudo(base: String, sid := "") -> Dictionary:
	if sid.is_empty() and pseudo.has(base):
		return pseudo[base]
	var o: Dictionary = main.db.get_object(base)
	var npc := String(o.get("type", "")) == "NPC_"
	var rec: Dictionary = dl.records.record("npc" if npc else "creature", base)
	if sid.is_empty():
		var w: Array = db.where.get(base, [])
		sid = String(w[0].sid) if not w.is_empty() else ""
	pseudo[base] = {"sid": sid, "base": base, "node": null, "npc": npc, "rec": rec, "script": String(rec.get("script", o.get("script", ""))).to_lower()}
	return pseudo[base]

## Warunki łańcucha odpowiedzi jako lista „atomów”: [rodzaj, …].
func _atoms_of(chain: Array, t: String, base: String) -> Array:
	var out := [["on", base]]
	var moved := {}                                        # zadania zmieniane przez wcześniejsze odpowiedzi łańcucha
	var js := {}
	var a := _pseudo(base)
	if String(dl.dialogue(t).get("type", "")) == "topic":
		out.append(["topic", t])
	for c in chain:
		var i: Dictionary = info[t + "/" + String(c[0])]
		var pcf := String(i.get("pcfaction", "")).to_lower()
		if not pcf.is_empty():
			out.append(["rank", pcf, maxi(0, int(i.get("pcrank", -1)))])
		elif int(i.get("pcrank", -1)) != -1:
			out.append(["rank", dl.faction_of(a), int(i.pcrank)])
		for k in i.get("conditions", []):
			var f := String(k.func)
			var name := String(k.get("name", "")).to_lower()
			match f:
				"choice", "talkedtopc", "notid", "notfaction", "notclass", "notrace", "notcell":
					pass
				"journal":
					if not moved.has(name):
						if not js.has(name):
							js[name] = []
						js[name].append(k)
				"item": out.append(["item", name, k])
				"dead": out.append(["dead", name, k])
				"global": out.append(["var", "g:" + name, k])
				"local", "notlocal": out.append(["var", "l:" + base + ":" + name, k])
				"samefaction": out.append(["rank", dl.faction_of(a), 0] if dl.compare(k, 1.0) else ["out", dl.faction_of(a)])
				"pcexpelled": out.append(["expelled", dl.faction_of(a), k])
				"rankrequirement": out.append(["rankreq", base, k])
				_: out.append(["sel", base, k])
		for s in _calls(i.get("result_body", []), []):
			if String(s[2]).to_lower() in ["journal", "setjournalindex"] and not (s[3] as Array).is_empty():
				moved[String(s[3][0][1]).to_lower()] = true
	for q in js:
		out.append(["j", q, js[q]])
	return out

static func _calls(n, out: Array) -> Array:
	if n is Array:
		if n.size() >= 4 and n[0] is String and n[0] == "call" and n[2] is String:
			out.append(n)
		for x in n:
			_calls(x, out)
	return out

func _var_now(v: String) -> float:
	if v.begins_with("g:"):
		return main.scripts.get_global(v.substr(2))
	var p := v.split(":")
	var a := _pseudo(p[1])
	return float((main.scripts._sc().locals as Dictionary).get(a.sid, {}).get(p[2], 0.0))

func _holds(at: Array) -> bool:
	match String(at[0]):
		"j": return (at[2] as Array).all(func(c): return dl.compare(c, float(_j(at[1]))))
		"item": return dl.compare(at[2], float(_count(at[1])))
		"dead": return dl.compare(at[2], float(_deaths(at[1])))
		"var":
			var ok: bool = dl.compare(at[2], _var_now(at[1]))
			return not ok if String(at[2].func) == "notlocal" else ok
		"rank": return dl.player_rank(at[1]) >= int(at[2])
		"on": return _on(at[1])
		"follow": return _follows(at[1])
		"soul": return _has_soul(at[1])
		"run": return _runs(at[1])
		"out": return not String(at[1]).is_empty() and not dl.in_faction(at[1])
		"topic": return dl._ds().known.has(at[1])
		"expelled": return dl.compare(at[2], 1.0 if dl.expelled(at[1]) else 0.0)
		"rankreq": return dl.compare(at[2], float(dl._rank_requirement(_pseudo(at[1]))))
		"sel": return dl._test_select(at[2], _pseudo(at[1]))
	return true

func _repf(a: Dictionary, x: Array) -> String:            # frakcja reputacji; bez argumentu – frakcja rozmówcy
	return String(x[0]) if x[0] is String and not String(x[0]).is_empty() else dl.faction_of(_pseudo(a.who[0]))

func _need(k: Dictionary) -> int:                           # najmniejsza liczba spełniająca warunek „co najmniej”
	match String(k.get("cmp", "==")):
		">=", "==": return int(k.value)
		">": return int(k.value) + 1
	return 0

func _prim_item(i: String) -> float:                       # koszt zdobycia rzeczy ze świata
	var best := INF
	for p in db.where.get(i, []):
		if not used.has(p.sid) and main.state.is_enabled(p.sid):
			best = minf(best, 2.0 + 6.0 * float(p.get("own", 0)) + 6.0 * float(p.get("lev", 0)))
	for h in db.hold.get(i, []):
		if used.has(i + "|" + String(h[0])):
			continue
		var c := 3.0
		if h[1] == "npc":
			c = 3.0 if _sells(h[0]) else 4.0 + _kill_cost(h[0])
		elif h[1] == "creature":
			c = 4.0
		best = minf(best, c + 8.0 * float(h[3]))
	return best

var no_sale := {}
func _prim_cached(i: String) -> float:
	if not prim.has(i):
		prim[i] = _prim_item(i)
	return prim[i]

func _sells(base: String) -> bool:
	var r: Dictionary = dl.records.record("npc", base)
	return (int((r.get("ai", {}) as Dictionary).get("services", 0)) & 0x3FFF) != 0 and not no_sale.has(base) and not _corpse(base)

func _corpse(base: String) -> bool:                         # zwłoki z danych gry (zdrowie 0) albo postać już pokonana
	return _deaths(base) > 0 or int(dl.records.record("npc", base).get("health", 1)) <= 0 and dl.records.record("npc", base).has("health")

func _kill_cost(base: String) -> float:
	if _corpse(base):
		return 0.0
	if String(db.kind.get(base, "")) == "npc":
		return (300.0 if goal_q != "" and int(speakers.get(base, 0)) > _j(goal_q) else 0.0) + (6.0 if int((dl.records.record("npc", base).get("ai", {}) as Dictionary).get("fight", 30)) >= 70 else 20.0) + 10.0 * minf(60.0, float(actor_use.get(base, 0)))     # rozmówca niezrobionych zadań
	return 3.0

func _atom_cost(at: Array) -> float:
	return 0.0 if _holds(at) else _open_cost(at)

var prim := {}                                             # koszt rzeczy ze świata, liczony raz na plan
func _open_cost(at: Array) -> float:
	match String(at[0]):
		"j":
			var best := INF
			var cur := _j(at[1])
			for n in jc.get(at[1], {}):
				if int(n) > cur and (at[2] as Array).all(func(c): return dl.compare(c, float(n))):
					best = minf(best, jc[at[1]][n])
			return best
		"item":
			if _need(at[2]) <= 0:
				return 3.0 if _count(at[1]) > 0 and at[1] != "gold_001" else INF        # nadmiar – odłożyć na ziemię
			var one := minf(float(ic.get(at[1], INF)), _prim_cached(at[1]))
			if one >= INF and oc.has(at[1]) and not _on(at[1]):
				one = 2.0 + float(oc[at[1]])                    # leży ukryta, dopóki czegoś się nie zrobi
			return one + 0.5 * (_need(at[2]) - 1)
		"dead":
			return INF if _need(at[2]) <= _deaths(at[1]) or not db.where.has(at[1]) and not db.spawn.has(at[1]) and _live(at[1], true) == null else _kill_cost(at[1]) + (_need(at[2]) - 1) + (0.0 if _on(at[1]) else float(oc.get(at[1], INF)))
		"rank":
			var next: int = dl.player_rank(at[1]) + 1              # dalsze rangi tą samą drogą, po jednej
			var one := float(rc.get(at[1], {}).get(next, INF))
			return one + 12.0 * (int(at[2]) - next) if one < INF else INF
		"expelled":
			return INF if not dl.expelled(at[1]) else float(vc.get("x:" + String(at[1]), INF))
		"var":
			if String(at[1]) == "g:random100":                 # los – nie da się tego spełnić działaniem
				return INF
			var bv := 90.0
			for n in vc.get(at[1], {}):
				if n is String or dl.compare(at[2], float(n)) != (String(at[2].func) == "notlocal"):
					bv = minf(bv, vc[at[1]][n])
			return bv
		"rankreq":
			var fa: String = dl.faction_of(_pseudo(at[1]))
			return float(pc.get(fa, INF)) if int(at[2].value) == 3 and dl._rank_requirement(_pseudo(at[1])) == 1 else INF
		"run":
			return minf(float(sc.get(at[1], INF)), 40.0 if db.sstart.has(at[1]) else INF)      # uruchamiany innym skryptem – nie wiadomo kiedy
		"soul":
			return 15.0 if db.where.has(at[1]) else INF
		"follow":
			return float(fc.get(at[1], INF))
		"on":
			return float(oc.get(at[1], INF))
		"topic":
			return float(tc.get(at[1], INF))
		"sel":
			if String(at[2].func) == "pcclothingmodifier":          # Crassius Curio: trzeba się rozebrać
				return 2.0
			if String(at[2].func) in ["detected", "attacked", "alarmed", "samesex", "weather", "pchealth", "pcfatigue", "pcmagicka"]:
				return 40.0
	return INF

func _on(b: String) -> bool:                               # czy choć jedno wystąpienie jest włączone
	var w: Array = db.where.get(b, [])
	return w.is_empty() or w.any(func(p): return main.state.is_enabled(p.sid))

func _runs(s: String) -> bool:
	return db.boot.has(s) or (main.scripts._sc().running as Array).any(func(x): return String(x.get("id", x.get("script", "")) if x is Dictionary else x).to_lower() == s)

## Wampiryzm jak u gracza: walka z wampirami klanu bez trybu boga, aż któryś zarazi, potem trzy doby choroby i sen.
func _infect(clan: String) -> String:
	var blood := "vampire blood " + clan
	var has := func() -> bool: return (main.player_stats().spells as Array).any(func(x): return String(x).to_lower() == blood)
	main.god_mode = false
	var t0 := 0
	for b in db.where:
		if has.call() or t0 > 5:
			break
		if String(db.kind.get(b, "")) != "npc" or String(dl.records.record("npc", b).get("script", "")).to_lower() != "vampire_" + clan:
			continue
		var n := await _reach(b)
		if n == null:
			continue
		t0 += 1
		main.scripts.run_dialogue([["call", null, "startcombat", [["str", "player"]]]], _who(n))
		for i in 2400:                                      # gracz stoi i przyjmuje ciosy; zdrowie uzupełniane, żeby nie zginął
			await process_frame
			main.player_stats()["health"] = maxf(float(main.player_stats().health), 200.0)
			if i % 20 == 19:
				await _close_windows()
			if i % 60 == 0 and is_instance_valid(n):
				_beside(n, 1.2)
			if has.call():
				print("QS zarażenie %s od %s po %d klatkach" % [blood, b, i])
				break
	main.god_mode = true
	if not has.call():
		_aid("AddSpell %s – żaden z wampirów nie zaraził" % blood)
		main.scripts.run_dialogue([["call", "player", "addspell", [["str", blood]]]], {"sid": "player", "base": "player", "script": "", "node": main.player})
	await _travel(db.where.get("caius cosades", db.where["ajira"])[0], "")
	for i in 8:
		await _close_windows()
		if main.scripts.get_global("pcvampire") == 1.0:
			break
		await _step(["rest", 24])
		await _close_windows()
		if main.rest_window.open():
			main.rest_window.sleeping = true
			main.rest_window.rest(6)
		for k in 900:
			await process_frame
			if k % 30 == 29:
				await _close_windows()
	print("QS wampir: PCVampire %s klan %s czary %s" % [main.scripts.get_global("pcvampire"), main.scripts.get_global("vampclan"), (main.player_stats().spells as Array).filter(func(x): return String(x).to_lower().begins_with("vampire"))])
	return "" if main.scripts.get_global("pcvampire") == 1.0 else "nie został wampirem"

## Zarażenie likantropią: czar-choroba ze skutkiem po trzech dobach, potem przemiana co noc.
func _lycan() -> String:
	_aid("AddSpell werewolf blood zamiast ugryzienia")
	main.scripts.run_dialogue([["call", "player", "addspell", [["str", "werewolf blood"]]]], {"sid": "player", "base": "player", "script": "", "node": main.player})
	for i in 10:
		await _close_windows()
		if main.scripts.get_global("pcwerewolf") == 1.0:
			break
		await _step(["rest", 24])
		for k in 300:
			await process_frame
			if k % 30 == 29:
				await _close_windows()
	await _human()
	print("QS wilkołak: PCWerewolf %s, postać %s" % [main.scripts.get_global("pcwerewolf"), main.player_stats().get("werewolf", false)])
	return "" if main.scripts.get_global("pcwerewolf") == 1.0 else "nie został wilkołakiem"

## W nocy gracz jest wilkołakiem i nikt z nim nie rozmawia – przeczekać do rana.
const HIDE := "Dagoth Ur, Facility Cavern"
func _human() -> void:
	if main.scripts.get_global("pcwerewolf") != 1.0 and not bool(main.player_stats().get("werewolf", false)):
		return
	for i in 30:                                           # z zapasem przed 21, żeby przemiana nie zaskoczyła w rozmowie
		var h: float = main.scripts.get_global("gamehour")
		if h >= 7.0 and h < 17.0 and not bool(main.player_stats().get("werewolf", false)):
			return
		await _close_windows()
		if i == 0 and main.interior != HIDE:                  # noc z dala od ludzi – kto zobaczy wilkołaka, ten potem walczy
			await _travel(_place_of((db.where["azura spirit"] as Array)[0]), "")
			await _frames(30)
		await _step(["rest", 1])
		await _frames(60)

func _follows(b: String) -> bool:
	for sid in main.followers(true, false) + main.followers(false, false):
		var n := _node(String(sid))
		if n != null and String(n.get_meta("mw_base", "")).to_lower() == b:
			return true
	return false

func _script_atoms(conds: Array) -> Array:
	var pre := []
	var js := {}
	for c in conds:
		var k := {"cmp": c.op, "value": c.v, "func": "script"}
		var arg := String(c.args[0]).to_lower() if not (c.args as Array).is_empty() else ""
		match String(c.name):
			"getjournalindex":
				if not js.has(arg):
					js[arg] = []
				js[arg].append(k)
			"getdeadcount": pre.append(["dead", arg, k])
			"getitemcount":
				if String(c.ref) in ["", "player"]:
					pre.append(["item", arg, k])
			"hassoulgem": pre.append(["soul", arg])
			"drink":
				if String(c.op) == "==" and int(c.v) == 1:     # wypicie Bitter Cup niszczy go – to nie jest krok zadania
					pre.append(["out", ""])
			"pcvampire", "pcwerewolf", "stronghold", "colonystate": pre.append(["var", "g:" + String(c.name), k])
	for q in js:
		pre.append(["j", q, js[q]])
	return pre

## Licznik fazy: skrypt idzie dalej tylko z poprzedniej wartości tej samej zmiennej globalnej.
func _state_atoms(v: Dictionary, timer: bool) -> Array:
	if not timer:
		return []
	return (v.conds as Array).filter(func(c): return String(c.k) == "var" and "g:" + String(c.name) == String(v["var"])).map(func(c): return ["var", v["var"], {"cmp": c.op, "value": c.v, "func": "script"}])

func _build() -> void:
	db = JSON.parse_string(FileAccess.get_file_as_string(_arg("db")))
	for t in dl._data:
		for i in dl._data[t].get("infos", []):
			info[String(t) + "/" + String(i.id)] = i
	for s in db.sets:
		effs["%s/%s" % [s.t, s.id]] = s.e
		var multi: bool = String(info[s.t + "/" + s.id].get("actor", "")).is_empty()
		var seen := {}
		for o in s.o:
			var key := JSON.stringify(o[1])
			if multi and seen.has(key):
				acts[seen[key]].who.append(o[0])
				continue
			var a := {"k": "d", "t": s.t, "id": s.id, "chain": o[1], "who": [o[0]], "e": s.e, "cell": o[2], "pre": _atoms_of(o[1], s.t, o[0])}
			seen[key] = acts.size()
			_index(a, s.e)
	var have := {}
	for a in acts:
		have["%s/%s/%s" % [a.t, a.id, a.who[0]]] = a
	for t in db.src:                                       # odpowiedzi, z których gracz poznaje temat
		var cnt := 0
		for s in db.src[t]:
			var k := "%s/%s/%s" % [s[0], s[1], s[2]]
			if not have.has(k):
				if cnt >= 30 and not String(s[0]).begins_with("greeting"):
					continue
				var side := {}                                   # skutki uboczne: wstąpienie, wydalenie, walka, cudze zadania
				var ef: Dictionary = effs.get("%s/%s" % [s[0], s[1]], {})
				for y in ["join", "raise", "expel", "fight", "j", "jm"]:
					if ef.has(y):
						side[y] = ef[y]
				have[k] = {"k": "d", "t": s[0], "id": s[1], "chain": s[3], "who": [s[2]], "e": side, "cell": "", "pre": _atoms_of(s[3], s[0], s[2])}
				_index(have[k], side)
			cnt += 1
			if not have[k].has("learn"):
				have[k]["learn"] = []
			have[k].learn.append(t)
			if not by_topic.has(t):
				by_topic[t] = []
			by_topic[t].append(have[k].n)
	var fol := {}                                            # kto w ogóle umie iść za graczem
	for s in db.sets:
		for b in s.e.get("follow", []):
			fol[String(b)] = true
	for s in db.scripts:                                    # „doprowadź X do Y”: warunek odległości między postaciami
		for c in s.conds:
			if String(c.name) == "getdistance" and not (c.args as Array).is_empty() and String(c.args[0]).to_lower() != "player" and String(c.op) in ["<", "<="]:
				if fol.has(String(s.base)):
					s["bring"] = [String(s.base), String(c.args[0]).to_lower()]
				elif fol.has(String(c.args[0]).to_lower()):
					s["bring"] = [String(c.args[0]).to_lower(), String(s.base)]
	for s in db.scripts:
		var odd := 2.0
		for c in s.conds:
			if String(c.k) == "other" or (String(c.k) == "var" and not String(c.name) in ["doonce", "done", "button", "timer", "dream", "questionstate", "messageon"]):
				odd += 6.0
		_index({"k": "s", "odd": odd, "s": s, "pre": ([["item", String(s.base), {"cmp": ">=", "value": 1, "func": "item"}]] if String(s.kind) == "item" else []) + _script_atoms(s.conds) + ([["on", s.base], ["follow", s.base]] if (s.conds as Array).any(func(c): return String(c.name) == "getcurrentaipackage" and String(c.op) == "==" and int(c.v) == 3 and String(c.ref) == "") else [["on", s.bring[0]], ["follow", s.bring[0]]] if s.has("bring") else []) + ([["run", s.script]] if String(s.kind) == "global" else []), "who": []}, {"j": [[s.q, s.n]], "topic": s.get("topics", [])})
	for v in db.varset:                                    # zmienne z warunków rozmów ustawiane skryptami
		var timer := String(v.kind) == "global" and String(v.script) in ["colonytimer", "colonyservtimer", "colonyestatetimer"] and String(v["var"]).begins_with("g:colony")      # Raven Rock: fazy budowy po kilku dobach
		if timer and v.cell == null:
			v["cell"] = db.where["caius cosades"][0]          # czekać z dala od kolonii
		if v.cell == null and not String(v.kind) in ["item", "soul"] and not timer:
			continue
		var od := 6.0
		for c in v.conds:
			if String(c.k) == "other" or (String(c.k) == "var" and not String(c.name) in ["doonce", "done", "button", "timer", "messageon"]):
				od += 4.0
		var own_item := [["item", String(v.base), {"cmp": ">=", "value": 1, "func": "item"}]] if String(v.kind) == "item" else []
		_index({"k": "s", "odd": od, "s": v, "goal": v["var"], "pre": own_item + ([["run", String(v.script)]] if timer else []) + _state_atoms(v, timer) + _script_atoms((v.conds as Array).filter(func(c): return String(c.name) != "getitemcount" or String(c.ref) == "player" or v.rec != "container")) + _inserts(v).map(func(x): return x.slice(0, 3)), "who": []}, {"vx": [[v["var"], v.val]]})
	for v in KITS:                                          # licznik ze skryptu: kilka czarów albo dusz naraz
		var kp := []
		var kv := 1.0
		if KITS[v][1] == "kills":                             # zabici z obcych klanów liczą się tylko w trakcie zadania własnego klanu
			if _arg("vamp").is_empty():
				continue
			var kj: Array = KITS[v][2][_arg("vamp")]
			kp = [["j", kj[0], [{"cmp": "==", "value": float(kj[1]), "func": "script"}]]]
			kv = 12.0
		_index({"k": "s", "odd": 3.0, "s": {"kind": "kit", "val": kv, "script": KITS[v][0], "conds": [], "base": "", "rec": "", "cell": null}, "goal": v, "pre": kp, "who": []}, {"vx": [[v, kv]]})
	for q in db.quests:                                     # zakończenia nikt w danych gry nie zapisuje – celem jest ostatni osiągalny wpis
		var fin: Array = db.quests[q].fin
		var odq: Array = db.odm.get(q, [])
		if not fin.is_empty() and not by_q.get(q, []).any(func(x): return fin.any(func(f): return int(f) == x[0] and not odq.any(func(o): return int(o) == x[0]))) and by_q.has(q):
			db.quests[q].fin = [(by_q[q] as Array).map(func(x): return x[0]).max()]
			open_end[q] = true
	print("QS działań %d zadań %d tematów %d" % [acts.size(), by_q.size(), by_topic.size()])

## Kolejność: odpowiedź, od której zaczyna się zadanie q, bywa zasłaniana na stałe przez wcześniejszą (po ukończeniu Y).
## before[Y] = [[od jakiego indeksu, q], …] – najpierw q, potem Y.
var before := {}
const KITS := {
	"l:aryon:learnedwizardspells": ["countwizardspells", "spells", ["levitate", "fireball", "recall"]],
	"g:vampkills": ["", "kills", {"aundae": ["va_vamphunter", 90], "quarra": ["va_vampamulet", 30], "berne": ["va_vampcountess", 50]}],
	"l:llunela hleran:hassoul": ["strongsoulcheck", "souls", ["atronach_storm", 2]],
}
var shown := {}
var trap := {}
func _precedence(goals: Array) -> void:
	for q in goals:
		var givers := {}
		var lo := 1 << 30
		for x in by_q.get(q, []):
			if x[0] > 0:
				lo = mini(lo, x[0])
		for x in by_q.get(q, []):
			var a: Dictionary = acts[x[1]]
			if a.k != "d" or x[0] != lo:
				continue
			givers[a.n] = true
			for n in by_topic.get(a.t, []):
				if acts[n].who[0] == a.who[0]:
					givers[n] = true
		for n in givers:
			var g: Dictionary = acts[n]
			var own := {}
			for c in info[g.t + "/" + String(g.chain[0][0])].get("conditions", []):
				own[String(c.get("name", "")).to_lower()] = true
			if own.has(q):                                 # powitanie w trakcie tego samego zadania
				continue
			for i in dl.dialogue(g.t).get("infos", []):
				if String(i.id) == String(g.chain[0][0]):
					break
				if not dl._test_actor(i, _pseudo(g.who[0])):
					continue
				if (i.get("conditions", []) as Array).filter(func(c): return String(c.func) == "journal").size() != 1:
					continue                                    # kilka zadań naraz – zasłoni dopiero po ostatnim
				for c in i.get("conditions", []):
					var y := String(c.get("name", "")).to_lower()
					if String(c.func) == "journal" and String(c.cmp) in [">=", ">", "=="] and int(c.value) > 0 and y != q and not own.has(y):
						if not before.has(y):
							before[y] = []
						if not (before[y] as Array).any(func(b): return b[1] == q and b[2] == (String(c.cmp) != "==")):
							before[y].append([int(c.value), q, String(c.cmp) != "=="])
	for q in by_q:                                         # wpis, po którym rozmówca już nigdy nie da zakończenia („== 60”)
		for x in by_q[q]:
			var a: Dictionary = acts[x[1]]
			if a.k != "d" or not db.quests.has(q) or not (db.quests[q].fin as Array).any(func(f): return int(f) == x[0]):
				continue
			for i in dl.dialogue(a.t).get("infos", []):
				if String(i.id) == String(a.chain[0][0]):
					break
				if String(i.get("actor", "")).to_lower() != a.who[0] or not String(i.get("result", "")).strip_edges().is_empty() or (i.get("conditions", []) as Array).size() != 1:
					continue
				var c: Dictionary = i.conditions[0]
				if String(c.func) == "journal" and String(c.cmp) == "==" and int(c.value) > 0 and String(c.name).to_lower() == q:
					trap["%s/%d" % [q, int(c.value)]] = true
	print("QS kolejność %d ślepe %s" % [before.size(), trap.keys().slice(0, 30)])

var gone := {}                                             # cele uznane za niewykonalne – już nie wstrzymują innych
func _too_early(q: String, n: int) -> float:
	var k := 0
	for b in before.get(q, []):
		if (n >= int(b[0]) if b[2] else n == int(b[0])) and _j(b[1]) == 0 and not gone.has(b[1]):
			k += 1
	return 150.0 * mini(k, 3)

## Skrypt pojemnika czeka na włożoną rzecz: najpierw trzeba ją mieć.
func _inserts(v: Dictionary) -> Array:
	var out := []
	for c in v.conds:
		var box := String(c.ref) if not String(c.ref).is_empty() else String(v.get("base", "")) if v.get("rec", "") == "container" else ""
		if String(c.name) == "getitemcount" and String(db.kind.get(box, "")) == "container" and not (c.args as Array).is_empty() \
				and dl.compare({"cmp": c.op, "value": c.v}, 1.0) and not dl.compare({"cmp": c.op, "value": c.v}, 0.0):
			out.append(["item", String(c.args[0]).to_lower(), {"cmp": ">=", "value": 1, "func": "item"}, box])
	return out

func _index(a: Dictionary, e: Dictionary) -> void:
	var n := acts.size()
	a["n"] = n
	acts.append(a)
	a["e"] = e
	a["j"] = (e.get("j", []) as Array) + (e.get("jm", []) as Array)
	for x in a.j:
		if not by_q.has(x[0]):
			by_q[x[0]] = []
		by_q[x[0]].append([int(x[1]), n])
	var facs := []
	if a.k == "d":
		facs.append(dl.faction_of(_pseudo(a.who[0])))
	a["raise"] = (e.get("raise", []) as Array).map(func(f): return f if f is String and not f.is_empty() else facs[0])
	a["join"] = (e.get("join", []) as Array).map(func(f): return f if f is String and not f.is_empty() else facs[0])
	a["clear"] = (e.get("clear", []) as Array).map(func(f): return f if f is String and not f.is_empty() else facs[0])

func _plan_costs() -> void:
	actor_use = {}
	for a in acts:
		if (a.j as Array).any(func(x): return _j(x[0]) < int(x[1])):
			if a.k == "d" and (a.who as Array).size() == 1:
				actor_use[a.who[0]] = int(actor_use.get(a.who[0], 0)) + 1
			elif a.k == "s" and String(a.s.kind) != "global" and (a.s.conds as Array).any(func(c): return String(c.name) == "ondeath"):
				actor_use[a.s.base] = int(actor_use.get(a.s.base, 0)) + 4       # śmierć liczy się dopiero po otrzymaniu zlecenia
	jc = {}
	ic = {}
	rc = {}
	vc = {}
	tc = {}
	oc = {}
	pc = {}
	fc = {}
	sc = {}
	cost.resize(acts.size())
	cost.fill(INF)
	prim = {}
	var pend := []
	var left := []                                         # niespełnione warunki działania
	left.resize(acts.size())
	for n in acts.size():
		if int(fails.get(n, 0)) > 2 or veil.has(n):
			continue
		var l := []
		var dead := false
		for x in acts[n].pre:
			if not _holds(x):
				if x[0] == "out":
					dead = true
					break
				l.append(x)
		if dead:
			continue
		for x in ephemeral.get(n, []):
			if not _holds(x):
				l.append(x)
		left[n] = l
		pend.append(n)
	var hidden := {}
	for n in pend:
		for x in left[n]:
			if x[0] == "on" or x[0] in ["item", "dead"] and db.where.has(x[1]) and not _on(x[1]):
				hidden[x[1]] = true
	for round in 40:
		var ch := false
		for b in hidden:
			if not _on(b):
				for cs in _ways_on(b):
					var ec := 1.0
					for x in _script_atoms(cs):
						ec += _atom_cost(x)
					oc[b] = minf(ec, float(oc.get(b, INF)))
		for n in pend:
			var a: Dictionary = acts[n]
			var c := 1.0 + 25.0 * float(fails.get(n, 0))
			for x in left[n]:
				c += _open_cost(x)
				if c >= INF:
					break
			if c >= INF or c >= float(cost[n]) - 0.01:
				continue
			var e: Dictionary = a.e
			if goal_q != "" and not (a.j as Array).is_empty() and not (a.j as Array).any(func(x): return x[0] == goal_q or x[0] in near):
				c += 4.0                                     # nie ruszać po drodze cudzych zadań, jeżeli nie trzeba
			if not ban.is_empty() and (a.j as Array).any(func(x): return ban.has("%s/%d" % [x[0], int(x[1])])):
				continue
			for x in a.j:
				if x[0].left(2) in ["a1", "a2", "b1", "b2", "b3", "b4", "b5", "b6", "b7", "b8", "c0", "c2", "c3"] and not x[0] in near:
					c += 600.0                                  # główny wątek zamyka odpowiedzi w rodach
				if late.has(x[0]) and x[0] != goal_q and int(x[1]) > _j(x[0]):
					c += 800.0 if late[x[0]] < 5000.0 else 3000.0
				if x[0] in near and x[0] != goal_q and int(x[1]) > _j(x[0]) and (db.quests[x[0]].fin as Array).any(func(f): return int(f) == int(x[1])):
					c += _poor(x[0], int(x[1]))               # nie kończyć cudzego zadania porażką
				if int(x[1]) > _j(x[0]) and (db.odm.get(x[0], []) as Array).any(func(f): return int(f) == int(x[1])):
					c += 400.0 if not near.has(x[0]) else 1.0e6           # odmowa albo porażka zamyka zadanie
				if trap.has("%s/%d" % [x[0], int(x[1])]) and x[0] in near:
					c += 400.0
				if x[0] != goal_q and before.has(x[0]) and int(x[1]) > _j(x[0]):
					c += _too_early(x[0], int(x[1]))
			if a.k == "s":
				c += a.odd
			for f in a.join + a.raise:                      # rody się wykluczają – nie wstępować przy okazji
				if dl.player_rank(f) < 0 and f in ["hlaalu", "redoran", "telvanni"] and f != home:
					c += LIMIT
			if e.has("expel"):
				c += 100.0
			if e.has("fight"):
				c += 8.0
			if c >= float(cost[n]) - 0.01:
				continue
			cost[n] = c
			ch = true
			for x in a.j:
				if int(x[1]) > _j(x[0]):
					if not jc.has(x[0]):
						jc[x[0]] = {}
					jc[x[0]][int(x[1])] = minf(c, float(jc[x[0]].get(int(x[1]), INF)))
			for t in a.get("learn", []) + e.get("topic", []):
				tc[t] = minf(c, float(tc.get(t, INF)))
			for x in e.get("rep", []):
				if (a.j as Array).any(func(y): return int(y[1]) > _j(y[0])):
					pc[_repf(a, x)] = minf(c, float(pc.get(_repf(a, x), INF)))
			for b in e.get("start", []):
				sc[b] = minf(c, float(sc.get(b, INF)))
			for b in e.get("follow", []):
				fc[b] = minf(c, float(fc.get(b, INF)))
			for b in e.get("enable", []):
				oc[b] = minf(c, float(oc.get(b, INF)))
			for x in e.get("give", []):
				ic[x[0]] = minf(c, float(ic.get(x[0], INF)))
			for f in a.join:
				if dl.player_rank(f) < 0:
					if not rc.has(f):
						rc[f] = {}
					rc[f][0] = minf(c, float(rc[f].get(0, INF)))
			for f in a.raise:
				var r: int = dl.player_rank(f) + 1
				if r >= 0:                                       # PCRaiseRank poza gildią – przyjęcie
					if not rc.has(f):
						rc[f] = {}
					rc[f][r] = minf(c, float(rc[f].get(r, INF)))
			for f in a.clear:
				vc["x:" + String(f)] = minf(c, float(vc.get("x:" + String(f), INF)))
			for x in e.get("vx", []):
				if not vc.has(x[0]):
					vc[x[0]] = {}
				vc[x[0]][x[1]] = minf(c, float(vc[x[0]].get(x[1], INF)))
			for x in e.get("v", []):
				for v in ["g:" + String(x[0])] + ((a.who as Array).map(func(w): return "l:" + String(w) + ":" + String(x[0]))):
					if not vc.has(v):
						vc[v] = {}
					vc[v][x[1]] = minf(c, float(vc[v].get(x[1], INF)))
		if round == 0:
			pend = pend.filter(func(n): return not (left[n] as Array).is_empty())
		if not ch:
			break

## Pierwsze wykonalne działanie drogi do celu: ["act", n] | ["item", id, ile] | ["kill", baza] | ["drop", id].
func _first(at: Array, seen: Dictionary) -> Array:
	match String(at[0]):
		"j":
			return _support(by_q.get(at[1], []).filter(func(x): return x[0] > _j(at[1]) and (at[2] as Array).all(func(c): return dl.compare(c, float(x[0])))).map(func(x): return x[1]), seen)
		"item":
			if _need(at[2]) <= 0:
				return ["drop", at[1]]
			var i := String(at[1])
			if _prim_item(i) >= INF and float(ic.get(i, INF)) >= INF and not _on(i):
				return _first(["on", i], seen)
			if _prim_item(i) <= float(ic.get(i, INF)):
				return ["item", i, _need(at[2])]
			return _support(range(acts.size()).filter(func(n): return (acts[n].e.get("give", []) as Array).any(func(g): return g[0] == i)), seen)
		"dead":
			if not _on(at[1]):                                  # najpierw musi się pojawić
				return _first(["on", at[1]], seen)
			return ["kill", at[1]]
		"soul": return ["soul", at[1]]
		"sel": return ["undress", "gracz"] if String(at[2].func) == "pcclothingmodifier" else []
		"run":
			return _support(range(acts.size()).filter(func(n): return (acts[n].e.get("start", []) as Array).has(at[1])), seen)
		"follow":
			return _support(range(acts.size()).filter(func(n): return (acts[n].e.get("follow", []) as Array).has(at[1])), seen)
		"rankreq":
			var fa: String = dl.faction_of(_pseudo(at[1]))
			return _support(range(acts.size()).filter(func(n): return (acts[n].e.get("rep", []) as Array).any(func(x): return _repf(acts[n], x) == fa) and (acts[n].j as Array).any(func(y): return int(y[1]) > _j(y[0]))), seen)
		"on":
			var ways := []
			for cs in _ways_on(at[1]):
				var l2 := _script_atoms(cs)
				var ec := 0.0
				for x in l2:
					ec += _atom_cost(x)
				ways.append([ec, l2])
			ways.sort_custom(func(x, y): return x[0] < y[0])
			for w in ways:
				if w[0] >= INF:
					break
				for x in w[1]:
					if not _holds(x):
						var r2 := _first(x, seen)
						if not r2.is_empty():
							return r2
				if w[0] == 0.0:
					return ["see", at[1]]
			return _support(range(acts.size()).filter(func(n): return (acts[n].e.get("enable", []) as Array).has(at[1])), seen)
		"topic":
			return _support(by_topic.get(at[1], []) + range(acts.size()).filter(func(n): return (acts[n].e.get("topic", []) as Array).has(at[1])), seen)
		"rank":
			var f := String(at[1])
			return _support(range(acts.size()).filter(func(n): return acts[n].raise.has(f) or dl.player_rank(f) < 0 and acts[n].join.has(f)), seen)
		"expelled":
			return _support(range(acts.size()).filter(func(n): return (acts[n].clear as Array).has(at[1])), seen)
		"var":
			var nm := String(at[1]).get_slice(":", String(at[1]).get_slice_count(":") - 1)
			var full := String(at[1])
			var l := range(acts.size()).filter(func(n): return (acts[n].e.get("vx", []) as Array).any(func(v): return v[0] == full and dl.compare(at[2], float(v[1])) != (String(at[2].func) == "notlocal")) or (acts[n].e.get("v", []) as Array).any(func(v): return v[0] == nm and (v[1] is String or dl.compare(at[2], float(v[1])) != (String(at[2].func) == "notlocal"))))
			return _support(l, seen) if not l.is_empty() else []
	return []

func _support(cands: Array, seen: Dictionary) -> Array:
	var ns := cands.filter(func(n): return float(cost[n]) < LIMIT and not seen.has(n))
	ns.sort_custom(func(x, y): return float(cost[x]) < float(cost[y]))
	for n in ns:
		seen[n] = true
		var a: Dictionary = acts[n]
		var open := ((a.pre as Array) + (ephemeral.get(n, []) as Array)).filter(func(x): return not _holds(x))
		# najpierw to, co nieodwracalnie nie przeszkadza: tematy i dziennik, rzeczy na końcu, zabójstwa ostatnie
		var order := {"rank": 0, "expelled": 0, "on": 0.5, "run": 1, "follow": 6, "j": 1, "topic": 0.9 if flip else 1.5, "var": 2, "item": 3, "dead": 4}
		open.sort_custom(func(x, y): return float(order.get(x[0], 5)) < float(order.get(y[0], 5)))
		if open.is_empty():
			if a.k == "d" and not _clear_way(a):
				if ephemeral.get(n, []).is_empty() or (ephemeral[n] as Array).all(func(x): return _holds(x)):
					veil[n] = true
					if not shown.has(n):
						shown[n] = true
						print("QS   zasłonięte %s@%s %s przez %s" % [a.t, a.who[0], a.chain[0][0], _would(a.t, a.who[0])])
					continue
				open = (ephemeral[n] as Array).filter(func(x): return not _holds(x))
			else:
				return ["act", n]
		var ok := true
		for x in open:
			var r := _first(x, seen)
			if not r.is_empty():
				return r
			if String(x[0]) != "var" and String(x[0]) != "run" and String(x[0]) != "sel":
				ok = false
		if ok:
			return ["act", n]
	return []

# --- działania ------------------------------------------------------------------------------------------------------------

## Miejsce obok postaci: kierunek bez ściany i z podłogą (inaczej gracz ląduje w ścianie i spada poza komórkę).
func _beside(n: Node3D, d := 1.3) -> void:
	var v: Vector3 = main.player.global_position - n.global_position
	v.y = 0
	v = v.normalized() if v.length() > 0.01 else Vector3.BACK
	var sp: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var ex := [main.player.get_rid()]
	if n is CollisionObject3D:
		ex.append((n as CollisionObject3D).get_rid())
	var from: Vector3 = n.global_position + Vector3(0, 1.0, 0)
	for k in [0, 1, -1, 2, -2, 3, -3, 4]:
		var to := from + v.rotated(Vector3.UP, k * PI / 4.0) * d
		var q := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * 0.3)
		q.exclude = ex
		if not sp.intersect_ray(q).is_empty():
			continue
		q = PhysicsRayQueryParameters3D.create(to, to - Vector3(0, 2.6, 0))
		q.exclude = ex
		var h := sp.intersect_ray(q)
		if h.is_empty():
			continue
		main.player.global_position = Vector3(to.x, h.position.y + 0.1, to.z)
		main.player.velocity = Vector3.ZERO
		return
	main.player.global_position = n.global_position + Vector3(0, 0.3, 0) + v * minf(d, 0.4)      # ciasno (np. podest) – prawie w tym samym miejscu
	main.player.velocity = Vector3.ZERO

var unseen := {}                   # postać nadal ukryta mimo spełnionych warunków – nie wracać, dopóki dziennik się nie zmieni
func _ways_on(b: String) -> Array:
	return [] if unseen.has(b) and unseen[b] == str(main.state.journal) else db.enab.get(b, [])

func _place_of(p: Dictionary) -> Dictionary:
	var e: Dictionary = main.state.refs.get(p.sid, {})
	if bool(e.get("deleted", false)):
		return {}
	if e.has("cell") and e.has("mw"):
		var g := MWCoords.mw_to_godot(Vector3(e.mw.pos[0], e.mw.pos[1], e.mw.pos[2]))
		var c: Dictionary = main.db.get_cell(String(e.cell)) if String(e.cell).begins_with("int:") else {}
		return {"key": e.cell, "name": String(c.get("name", "")), "pos": [g.x, g.y, g.z]}
	return p

## Postać albo rzecz: najpierw tu, potem po kolei miejsca z danych i zapisanego stanu.
func _reach(base: String, alive := true, sid := "", cell := "") -> Node3D:
	var n := _live(base, alive)
	if n != null and not bool(n.get_meta("mw_disabled", false)) and (cell.is_empty() or dl._cell_name().to_lower().begins_with(cell)):
		return n
	var ps: Array = db.where.get(base, [])
	for p in ps:
		if not cell.is_empty() and not String(p.name).to_lower().begins_with(cell):
			continue
		if not sid.is_empty() and String(p.sid) != sid:
			continue
		if not main.state.is_enabled(p.sid):
			continue
		var st = main.state.actors.get(p.sid)
		if alive and st is Dictionary and bool(st.get("dead", false)):
			continue
		var q := _place_of(p)
		if q.is_empty():
			continue
		await _close_windows()
		await _travel(q, "")
		await _frames(40)
		await _close_windows()
		n = _live(base, alive)
		if n != null and not bool(n.get_meta("mw_disabled", false)):
			return n
	return null

## Odpowiedź, którą dałaby teraz ta postać na temat (bez szukania jej w świecie); "" – nie da się ustalić.
func _would(t: String, base: String, at_cell := "") -> String:
	var a := _pseudo(base)
	var w: Array = db.where.get(base, [])
	var cell := at_cell if not at_cell.is_empty() else String(w[0].name).to_lower() if not w.is_empty() else ""
	dl.choice = -1
	for i in dl.dialogue(t).get("infos", []):
		if not dl._test_actor(i, a) or not dl._test_selects(i, a):
			continue
		if not String(i.get("cell", "")).is_empty() and not cell.begins_with(String(i.cell).to_lower()):
			continue
		var pcf := String(i.get("pcfaction", "")).to_lower()
		if pcf.is_empty() and int(i.get("pcrank", -1)) != -1:
			pcf = dl.faction_of(a)
		if not pcf.is_empty() and dl.player_rank(pcf) < maxi(0, int(i.get("pcrank", -1))):
			continue
		return String(i.id)
	return ""

func _clear_way(a: Dictionary) -> bool:
	if String(dl.dialogue(a.t).get("type", "")) != "topic":
		return true
	var got := ""
	for w in a.who:
		got = _would(a.t, w, String(a.cell))
		if got == String(a.chain[0][0]) or got.is_empty():
			return true
	var i: Dictionary = info.get(a.t + "/" + got, {})
	if (i.get("conditions", []) as Array).any(func(c): return String(c.func) in ["samesex", "detected", "talkedtopc", "local", "notlocal", "weather"]):
		return true
	_shadow(a, got)
	return false

func _do_talk(a: Dictionary) -> String:
	var why := "nikogo z %s" % [(a.who as Array).slice(0, 3)]
	var tried := 0
	await _human()
	for w in a.who:
		if used.has("w|%d|%s" % [a.n, w]):
			continue
		var pre := _atoms_of(a.chain, a.t, w)
		var bad := pre.filter(func(x): return not _holds(x) and not String(x[0]) in ["var", "sel"])
		if not bad.is_empty() and (a.who as Array).size() > 1:
			continue
		var n := await _reach(w, true, "", String(a.cell))
		if n == null:
			continue
		tried += 1
		var eph := (ephemeral.get(a.n, []) as Array).size()
		why = await _ask(n, a)
		if why.is_empty() or (ephemeral.get(a.n, []) as Array).size() > eph:      # znamy już warunek, który odsłoni odpowiedź
			return why
		used["w|%d|%s" % [a.n, w]] = true
		if tried >= 3:
			break
	if tried == 0 and _on(a.who[0]):
		fails[a.n] = 9
	return why

func _ask(n: Node3D, a: Dictionary) -> String:
	var base := String(n.get_meta("mw_base", "")).to_lower()
	if bool(main.player_stats().get("werewolf", false)):
		await _human()
		if not is_instance_valid(n):
			n = await _reach(base)
			if n == null:
				return "%s zniknął" % base
	if main.ai.in_combat(n) and _peaceful(n):
		await _law()
		await _frames(30)
	for k in 4:                                              # rozmówcę ktoś napadł – pomóc mu
		var foe := String(main.ai.combat_target(n))
		if foe.is_empty() or foe == "player":
			break
		var fn: Node3D = main.ref_node(foe)
		if fn == null:
			break
		print("QS   %s walczy z %s – pomoc" % [base, fn.get_meta("mw_base", "")])
		await _fight(fn, String(fn.get_meta("mw_base", "")).to_lower())
		await _frames(90)
		if not is_instance_valid(n) or main.combat.is_dead(main.combat.fighter_of(n)):
			return "%s zginął" % base
	if main.ai.in_combat(n):
		return "%s walczy" % base
	for w in 6:                                              # „wróć jutro”: skrypt rozmówcy liczy doby, gdy gracz jest obok
		var dv: Array = _atoms_of(a.chain, a.t, base).filter(func(x): return String(x[0]) == "var" and (String(x[1]).ends_with("dayspassed") and String(x[2].cmp) in [">=", ">"] or String(x[1]).ends_with(":eraldilhere")) and not _holds(x))
		if dv.is_empty():
			break
		await _close_windows()
		_beside(n)
		await _step(["rest", 24])
		await _frames(30)
		if not is_instance_valid(n):
			n = await _reach(base)
			if n == null:
				return "%s zniknął" % base
	var need := 0
	for c in a.chain:
		need = maxi(need, int(info[a.t + "/" + String(c[0])].get("disposition", 0)))
	var greet := String(dl.dialogue(a.t).get("type", "")) == "greeting"
	var j0: Dictionary = main.state.journal.duplicate()
	known0 = dl._ds().known.duplicate()
	fac0 = str(dl.player_factions())
	glob0 = str(_plain_globals()) + str(main.state.scripts.get("locals", {}).hash())
	if not (_win() and base in ONE_TALK):
		await _close_windows()
	var hi0 := []
	for again in 10:                                       # powitanie bywa losowe albo o chorobie gracza
		var e: String = await _converse(n, [], true)
		if not e.is_empty():
			return e
		if greet and _win():
			hi0 = _greeting()
		if need > 0 and dl.actor.npc and dl.derived_disposition(dl.actor) < need and not dl.in_choice:
			var k := 0
			while _win() and dl.derived_disposition(dl.actor) < need and k < 80:
				dl.persuade("bribe100" if k % 2 == 0 and main.trade.player_gold() > 1000 else "admire")
				k += 1
			if _win() and dl.derived_disposition(dl.actor) < need:
				return "%s: postawa %d z %d" % [base, dl.derived_disposition(dl.actor), need]
			if greet:
				await _close_windows()
				await _frames(10)
				continue
		if greet:
			if (a.chain as Array).size() > 1 and dl.in_choice and dl.choices.any(func(c): return int(c[1]) == int(a.chain[1][1])):
				break
			if (a.chain as Array).size() == 1 and _effect(a, j0):
				break
			await _close_windows()
			await _frames(20)
			if not is_instance_valid(n):
				break
			continue
		if dl.in_choice:                                   # powitanie samo zadało pytanie
			await _go_on(a)
			if dl.in_choice or dl.goodbye_flag:
				await _close_windows()
				await _frames(5)
				continue
		if dl.goodbye_flag:                                # powitanie, po którym rozmówca nie chce mówić (np. legionista bez munduru)
			var hi := _greeting()
			if not hi.is_empty() and again == 1:
				var had := (ephemeral.get(a.n, []) as Array).size()
				_shadow(a, hi[1].id, hi[0])
				if (ephemeral.get(a.n, []) as Array).size() > had:
					await _close_windows()
					return "%s: odprawia powitaniem %s %s" % [base, hi[0], hi[1].id]
			await _close_windows()
			await _frames(10)
			continue
		if not dl.available_topics().has(a.t):
			_seek(a.t)
		if dl.available_topics().has(a.t):
			break
		if not _win():
			continue
		if dl.actor_known.has(a.t):
			await _close_windows()
			var le: String = await _learn(a.t)
			if not le.is_empty():
				return le
			n = await _reach(base)
			if n == null:
				return "%s zniknął" % base
			continue
		if again >= 3:
			return "%s nie ma tematu %s %s" % [base, a.t, _why_not(a)]
		await _close_windows()
		await _frames(10)
	var from := 1
	if not greet:
		if not _win() or not dl.available_topics().has(a.t):
			return "%s: temat %s niedostępny" % [base, a.t]
		var r: Array = dl.search(a.t, dl.actor, true)
		var got := String(r[1].id) if not r.is_empty() else ""
		dl.select_topic(a.t)
		await _frames(2)
		if got != String(a.chain[0][0]):
			if not _effect(a, j0):
				_shadow(a, got)
				await _finish_talk()
				return "%s %s: odpowiada %s zamiast %s %s" % [base, a.t, got, a.chain[0][0], _why_not(a)]
	for c in (a.chain as Array).slice(from):
		if not _win():
			break
		if not dl.choices.any(func(x): return int(x[1]) == int(c[1])):
			if _effect(a, j0):
				break
			await _finish_talk()
			return "%s %s: brak odpowiedzi %s (są %s)" % [base, a.t, c[1], dl.choices.map(func(x): return x[1])]
		dl.answer(int(c[1]))
		await _frames(2)
	await _go_on(a)
	await _finish_talk()
	if _effect(a, j0):
		return ""
	if greet and not hi0.is_empty() and String(hi0[1].id) != String(a.chain[0][0]):      # inne powitanie zasłania właściwe
		_shadow(a, hi0[1].id, hi0[0])
	return "%s %s: bez skutku %s" % [base, a.t, _why_not(a)]

## Rozmowa zadała kolejne pytanie: odpowiedź, która najbardziej posuwa bieżące zadanie (inaczej pierwsza).
func _go_on(a: Dictionary) -> void:
	for k in 8:
		if not _win() or not dl.in_choice:
			return
		var best: int = int(dl.choices[0][1])
		var top := -1.0e9
		for i in dl.choices.size():
			dl.choice = int(dl.choices[i][1])
			var r: Array = dl.search(dl.last_topic, dl.actor, true)
			dl.choice = -1
			var e: Dictionary = {} if r.is_empty() else effs.get("%s/%s" % [r[0], r[1].id], {})
			var v: float = -50.0 * float((e.get("join", []) as Array).any(func(f): return f is String and f in ["hlaalu", "redoran", "telvanni"] and f != home)) - 0.1 * i - 20.0 * float(e.has("expel")) - 10.0 * float(e.has("fight")) + 2.0 * float(e.has("give")) + 2.0 * float(e.has("follow")) + 3.0 * float(e.has("rep"))
			for x in (e.get("j", []) as Array) + (e.get("jm", []) as Array):
				var fin: bool = db.quests.has(x[0]) and (db.quests[x[0]].fin as Array).any(func(f): return int(f) == int(x[1]))
				v += (4.0 if not fin or _poor(x[0], int(x[1])) == 0.0 else -8.0) - (12.0 if trap.has("%s/%d" % [x[0], int(x[1])]) else 0.0) if int(x[1]) > _j(x[0]) else 0.0
			if v > top:
				top = v
				best = int(dl.choices[i][1])
		dl.answer(best)
		await _frames(2)

func _greeting() -> Array:
	dl.choice = -1
	for k in 10:
		var r: Array = dl.search("greeting %d" % k, dl.actor)
		if not r.is_empty():
			return r
	return []

const ONE_TALK := ["mastrius", "sinyaramen"]             # przerwana rozmowa kończy się walką (powitanie dla wampirów) – wszystko w jednej
func _finish_talk() -> void:
	if _win() and not dl.in_choice and String(dl.actor.get("base", "")).to_lower() in ONE_TALK:
		await _frames(5)
		return
	if _win() and dl.in_choice:
		dl.choices = []
		dl.in_choice = false
	await _close_windows()
	await _frames(20)

func _effect(a: Dictionary, j0: Dictionary) -> bool:
	if not (a.j as Array).is_empty():
		return (a.j as Array).any(func(x): return _j(x[0]) != int(j0.get(x[0], 0)))
	if str(dl.player_factions()) != fac0:
		return true
	if a.e.has("v") and not a.e.has("give") and not a.has("learn"):   # licznik albo zmienna naprawdę się zmieniła
		return str(_plain_globals()) + str(main.state.scripts.get("locals", {}).hash()) != glob0
	if a.has("learn"):
		return (a.learn as Array).any(func(t): return dl._ds().known.has(t) and not known0.has(t))
	return true                                             # inne skutki sprawdza następne liczenie planu

func _why_not(a: Dictionary) -> String:
	if a.k != "d":
		return ""
	var p := _pseudo(a.who[0])
	return str(a.pre.filter(func(x): return not _holds(x)).map(func(x): return [x[0], x[1], x[2] if not x[2] is Dictionary else "%s%s" % [x[2].cmp, x[2].value]]))

## Inna, wcześniejsza odpowiedź zasłania potrzebną: dodatkowy warunek – niech przestanie pasować.
func _shadow(a: Dictionary, got: String, t := "") -> void:
	var i: Dictionary = info.get((a.t if t.is_empty() else t) + "/" + got, {})
	for c in i.get("conditions", []):
		if String(c.func) == "rankrequirement" and int(c.value) == 3:         # „zasługujesz na awans” zasłania resztę – najpierw awans
			var fa := String(dl.faction_of(_pseudo(a.who[0])))
			var ra := ["rank", fa, dl.player_rank(fa) + 1]
			if not fa.is_empty() and _atom_cost(ra) < INF:
				if not ephemeral.has(a.n):
					ephemeral[a.n] = []
				ephemeral[a.n].append(ra)
				return
		if String(c.func) in ["journal", "item", "global"] and not String(c.get("name", "")).is_empty():
			var inv := {"==": "!=", "!=": "==", ">": "<=", "<=": ">", "<": ">=", ">=": "<"}
			var k := {"func": c.func, "name": c.name, "cmp": inv[String(c.cmp)], "value": c.value}
			var at := ["j", String(c.name).to_lower(), [k]] if String(c.func) == "journal" else ["var", "g:" + String(c.name).to_lower(), k] if String(c.func) == "global" else ["item", String(c.name).to_lower(), k]
			if not _holds(at) and _atom_cost(at) < (60.0 if at[0] == "var" else INF):
				if not ephemeral.has(a.n):
					ephemeral[a.n] = []
				ephemeral[a.n].append(at)
				return

var effs := {}                    # "temat/id" → skutki odpowiedzi
var known0 := {}
var fac0 := ""
var glob0 := ""
var learning := {}
func _learn(t: String) -> String:                         # od kogo gracz dowiaduje się o temacie
	if learning.has(t):
		return "temat %s: krąg źródeł" % t
	learning[t] = true
	var l := []
	for s in db.src.get(t, []):
		var c := 0.0
		for at in _atoms_of(s[3], s[0], s[2]):
			c += _atom_cost(at)
		if s[0].begins_with("greeting"):
			c -= 0.5
		if not dl._ds().known.has(s[0]) and not s[0].begins_with("greeting"):
			c += 5.0
		if c < 0.6 or (c >= 5.0 and c < 5.6):
			l.append([c, s])
	l.sort_custom(func(x, y): return x[0] < y[0])
	var tries := 0
	for x in l:
		var s: Array = x[1]
		var n := await _reach(s[2])
		if n == null:
			continue
		tries += 1
		if tries > 8:
			break
		await _ask(n, {"k": "d", "n": -1, "t": s[0], "chain": s[3], "who": [s[2]], "j": [], "pre": [], "e": {}})
		if dl._ds().known.has(t):
			learning.erase(t)
			print("QS temat %s od %s" % [t, s[2]])
			return ""
	learning.erase(t)
	return "temat %s nieznany, źródeł %d z %d" % [t, l.size(), db.src.get(t, []).size()]

var spare := {}
func _get_item(i: String, want: int) -> String:
	var why := "brak źródła %s" % i
	for turn in 24:
		if _count(i) >= want:
			return ""
		var best := []
		for p in db.where.get(i, []):
			if not used.has(p.sid) and main.state.is_enabled(p.sid):
				best.append([2.0 + 6.0 * float(p.get("own", 0)) + 6.0 * float(p.get("lev", 0)), "ref", p])
		for h in db.hold.get(i, []):
			if not used.has(i + "|" + String(h[0])):
				var c := 3.0
				if h[1] == "npc":
					c = 3.0 if _sells(h[0]) else 4.0 + _kill_cost(h[0])
				elif h[1] == "creature":
					c = 4.0
				best.append([c + 8.0 * float(h[3]), h[1], h[0]])
		if best.is_empty():
			break
		best.sort_custom(func(x, y): return x[0] < y[0])
		var b: Array = best[0]
		var had := _count(i)
		if b[1] == "npc" and float(b[0]) >= 300.0 and not spare.has(i):
			spare[i] = true                                     # rozmówca tego zadania – najpierw spróbować bez zabijania
			used[i + "|" + String(b[2])] = true
			prim.erase(i)
			return "%s ma jeszcze coś do powiedzenia" % b[2]
		if b[1] == "ref":
			used[b[2].sid] = true
			why = await _pick_up(i, b[2])
		else:
			var u: String = i + "|" + String(b[2])
			match String(b[1]):
				"container":
					var c2 := await _holder(i, b[2], false)
					why = "brak %s" % b[2] if c2 == null else await _empty(c2, i, want)
					if c2 == null:
						used[u] = true
				"npc", "creature":
					if b[1] == "npc" and _sells(b[2]):
						why = await _buy(b[2], i, want - _count(i))
						if _count(i) <= had:                     # nie na sprzedaż – zostaje w kieszeni
							no_sale[b[2]] = true
						else:
							used[u] = true
					else:
						var f := await _holder(i, b[2], not _corpse(b[2]))
						if f == null and not _corpse(b[2]):
							f = await _holder(i, b[2], false)
						if f == null:
							used[u] = true
							why = "brak %s" % b[2]
							continue
						var fs := String(f.get_meta("mw_sid", ""))
						if not main.combat.is_dead(main.combat.fighter_of(f)):
							why = await _fight(f, b[2])
							f = _node(fs)
						why = await _empty(f, i, want) if f != null else "ciało %s zniknęło" % b[2]
		print("QS rzecz %s ← %s %s: %d %s" % [i, b[1], b[2] if b[2] is String else b[2].name, _count(i), why])
		await _law()
	return "" if _count(i) >= want else why

## Kolejne wystąpienie posiadacza, u którego jeszcze nie szukaliśmy tej rzeczy.
func _holder(i: String, base: String, alive: bool) -> Node3D:
	for p in db.where.get(base, []):
		var m := i + "|" + String(p.sid)
		if used.has(m) or not main.state.is_enabled(p.sid):
			continue
		var st = main.state.actors.get(p.sid)
		if alive and st is Dictionary and bool(st.get("dead", false)):
			continue
		var q := _place_of(p)
		if q.is_empty():
			continue
		var n := _node(p.sid)
		if n == null:
			await _close_windows()
			await _travel(q, "")
			await _frames(40)
			await _close_windows()
			n = _node(p.sid)
		if n == null or bool(n.get_meta("mw_disabled", false)):
			used[m] = true
			continue
		if alive and main.combat.is_dead(main.combat.fighter_of(n)):
			continue
		used[m] = true
		return n
	var o := _live(base, alive)                              # postać postawiona przez skrypt
	if o != null and not used.has(i + "|" + String(o.get_meta("mw_sid", ""))) and not bool(o.get_meta("mw_disabled", false)):
		used[i + "|" + String(o.get_meta("mw_sid", ""))] = true
		return o
	return null

func _pick_up(i: String, p: Dictionary) -> String:
	await _close_windows()
	btn = 1                                                  # skrypt pyta „użyć czy zabrać?” – zabrać to drugi przycisk
	var why: String = await _pick_it(i, p)
	btn = 0
	return why

func _pick_it(i: String, p: Dictionary) -> String:
	var q := _place_of(p)
	if q.is_empty():
		return "nie ma go"
	if _node(p.sid) == null:
		await _travel(q, "")
		await _frames(20)
	await _close_windows()
	var t := _node(p.sid)
	if t == null:
		return "brak w %s" % p.name
	if bool(t.get_meta("mw_disabled", false)):
		return "ukryty w %s" % p.name
	var had := _count(i)
	for k in 3:
		if t == null or not is_instance_valid(t):
			break
		main.player.global_position = t.global_position + Vector3(0.7, 0.2, 0)
		await _frames(3)
		if not is_instance_valid(t):
			break
		main.activate(t)
		await _frames(10)
		if main.book_window != null and main.book_window.visible:
			main.book_window.take()
			await _frames(5)
		await _close_windows()
		await _frames(5)
		if _count(i) > had:
			return ""
	return "nie trafił do ekwipunku"

func _unlock(n: Node3D) -> Node3D:                          # otwarcie zamka buduje pojemnik od nowa
	if String(n.get_meta("mw_actor", "")).is_empty() and main.interaction.is_locked(n):
		_aid("Unlock na %s" % n.get_meta("mw_base", ""))
		var sid := String(n.get_meta("mw_sid", ""))
		main.scripts.run_dialogue([["call", null, "unlock", []]], _who(n))
		await _frames(5)
		return _node(sid)
	return n

func _empty(n: Node3D, i: String, want: int) -> String:
	n = await _unlock(n)
	if n == null:
		return "zniknął"
	var had := _count(i)
	var mm = main.menu_mode
	var sid := String(n.get_meta("mw_sid", ""))
	for k in 3:
		if not is_instance_valid(n):                           # pułapka też buduje pojemnik od nowa
			n = _node(sid)
			if n == null:
				return "zniknął"
		await _close_windows()
		_beside(n)
		await _frames(3)
		main.activate(n)
		await _frames(10)
		if mm.visible and not String(mm.get("cont_sid")).is_empty():
			break
	if String(mm.get("cont_sid")).is_empty() or not mm.visible:
		return "%s się nie otwiera" % n.get_meta("mw_base", "")
	main.interaction.move(mm.cont_sid, mm.cont_rec, "player", {}, i, maxi(1, want - had))
	mm.close()
	await _frames(10)
	await _close_windows()
	return "" if _count(i) > had else "nie ma tego w %s" % n.get_meta("mw_base", "")

func _buy(base: String, i: String, n: int) -> String:
	var m := await _reach(base)
	if m == null:
		return "brak %s" % base
	var e: String = await _converse(m, [], true)
	if not e.is_empty():
		return e
	var tr = main.trade
	tr.restock(dl.actor)
	var have := 0
	for x in tr.merchant_items(dl.actor):
		if String(x.id).to_lower() == i:
			have += int(x.count)
	var why := "%s tego nie sprzedaje" % base
	if have > 0:
		var k := mini(n, have)
		var o: Dictionary = tr.offer(dl.actor, {i: k}, {}, tr.merchant_offer(dl.actor, {i: k}, {}))
		why = "" if bool(o.ok) else String(o.message)
	await _close_windows()
	return why

func _peaceful(n: Node3D) -> bool:                          # nie napada sam z siebie (z danych)
	return String(n.get_meta("mw_actor", "")) == "npc" and int((_pseudo(String(n.get_meta("mw_base", "")).to_lower()).rec.get("ai", {}) as Dictionary).get("fight", 30)) < 80

func _calm() -> void:                                       # świadkowie kradzieży albo walki przestają gonić gracza
	var who := []
	for n in main.ai.actor_nodes():
		if main.ai.in_combat_with(n, "player") and _peaceful(n) and not main.combat.is_dead(main.combat.fighter_of(n)):
			who.append(String(n.get_meta("mw_base", "")))
			main.scripts.run_dialogue([["call", null, "stopcombat", []]], _who(n))
	if not who.is_empty():
		_aid("StopCombat po przestępstwie na oczach: %s" % [who.slice(0, 6)])

func _law() -> void:
	var chased: bool = main.ai.actor_nodes().any(func(n): return main.ai.in_combat_with(n, "player") and _peaceful(n))
	if main.crime.bounty() > 0 or chased:
		_aid("grzywna %d spłacona (PayFineThief) bez chodzenia do Gildii Złodziei" % main.crime.bounty())
		main.scripts.run_dialogue([["call", null, "payfinethief", []]], {"sid": "player", "base": "player", "script": "", "node": main.player})
		main.player_stats()["bounty"] = 0
		await _frames(30)
	_calm()
	for f in dl.player_factions().keys():                   # kradzież albo zabójstwo u swoich = wydalenie
		if dl.expelled(f) and int(dl.player_rank(f)) >= 0:
			_aid("PCClearExpelled %s zamiast zadośćuczynienia" % f)
			dl.clear_expelled(f)

func _has_soul(creature: String, want := 1) -> bool:
	var c := 0
	for e in main.interaction.inventory.contents("player", {}):
		if String(e.id).to_lower().ends_with("@" + creature):
			c += int(e.get("count", 1))
	return c >= want

## Dusza stworzenia: pusty kamień ze świata, czar Uwięzienie duszy rzucony na nie, potem zwykła walka.
func _capture(creature: String, want := 1) -> String:
	for t in 4 * want:
		for gem in ["misc_soulgem_grand", "misc_soulgem_greater", "misc_soulgem_common"]:
			if main.interaction.inventory.contents("player", {}).any(func(e): return String(e.id).to_lower() == gem and int(e.get("count", 1)) > 0) or (await _get_item(gem, _count(gem) + 1)).is_empty():
				break
		var n := await _reach(creature)
		if n == null:
			return "nie ma żywego %s" % creature
		var f: Dictionary = main.combat.fighter_of(n)
		await _cast_on(n, "soul trap", func(): return main.magic.active(f).any(func(s): return (s.effects as Array).any(func(e): return int(e.effect) == 58)))
		for k in 40:                                          # czar trwa minutę – potem dusza przepada (atronachów zwykła broń nie rani)
			if not is_instance_valid(n) or main.combat.is_dead(f):
				break
			_beside(n, 1.0)
			main.combat.melee(main.combat.player_fighter(), f, 0, 1.0)
			await _frames(25)
		if is_instance_valid(n) and not main.combat.is_dead(f):
			_aid("SetHealth 0 na %s pod Pułapką dusz (zostało %d)" % [creature, _hits(n)])
			main.scripts.run_dialogue([["call", null, "sethealth", [["num", 0.0]]]], _who(n))
		await _frames(150)
		await _close_windows()
		if _has_soul(creature, want):
			return ""
		print("QS   dusza %s: próba %d, kamienie %s" % [creature, t, main.interaction.inventory.contents("player", {}).filter(func(e): return String(e.id).to_lower().contains("soulgem")).map(func(e): return "%s x%s" % [e.id, e.get("count", 1)])])
	return "dusza %s nie trafiła do kamienia" % creature

## Czar dotykowy rzucany zwykłą drogą, aż zadziała.
func _cast_on(n: Node3D, spell: String, done: Callable) -> bool:
	if not (main.player_stats().spells as Array).has(spell):
		_aid("AddSpell %s zamiast kupna u kupca" % spell)
		main.scripts.run_dialogue([["call", "player", "addspell", [["str", spell]]]], {"sid": "player", "base": "player", "script": "", "node": main.player})
	main.select_magic("spell", spell)
	for k in 15:
		if not is_instance_valid(n):
			return false
		_beside(n, 1.0 + 0.2 * (k % 5))
		var to: Vector3 = n.global_position - main.player.global_position
		main.player.rotation.y = atan2(-to.x, -to.z)
		await _frames(3)
		main.player_cast(1)
		await _frames(40)
		if done.call():
			return true
	return false

func _kill(base: String) -> String:
	var n := await _reach(base)
	if n == null and db.spawn.has(base):                       # pojawia się po walce z kimś innym
		for o in db.spawn[base]:
			if _deaths(o) == 0:
				await _kill(o)
			n = _live(base, true)
			if n != null:
				break
	if n == null:
		return "nie ma żywego %s" % base
	var e: String = await _fight(n, base)
	await _law()
	return e

# --- skrypty ----------------------------------------------------------------------------------------------------------------

var want_var := ""
func _until(q: String, n: int, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	var i := 0
	while i < int(secs * 60.0) or (Time.get_ticks_msec() - t0 < int(minf(secs, 12.0) * 1000.0)):
		await process_frame
		i += 1
		if i % 20 == 19:
			await _close_windows()
		if _var_now(want_var) == float(n) if not want_var.is_empty() else _j(q) >= n:
			return true
		if i > int(secs * 600.0):
			break
	return false

func _do_script(a: Dictionary) -> String:
	var s: Dictionary = a.s
	want_var = String(a.get("goal", ""))
	var q := String(s.get("q", ""))
	var n := int(s.get("n", s.get("val", 0)))
	var names := {}
	btn = 0
	for c in s.conds:
		names[String(c.name)] = c
		if String(c.name) == "button" and String(c.op) == "==":
			btn = int(c.v)
	var why: String = await _script_steps(s, q, n, names)
	btn = 0
	want_var = ""
	await _close_windows()
	return why

func _script_steps(s: Dictionary, q: String, n: int, names: Dictionary) -> String:
	var base := String(s.get("base", ""))
	var o: Node3D = null
	if names.has("getpcsleep") or names.has("dream") or names.has("waking") or names.has("firstdream"):
		await _travel(s.cell, "")
		for i in 8:
			await _close_windows()
			if main.rest_window.open():
				main.rest_window.sleeping = true
				main.rest_window.rest(8)
			if await _until(q, n, 90.0 if names.has("saydone") else 15.0):
				return ""
		return "sen bez skutku"
	for c in s.conds:                                      # wcześniejsze śmierci i rzeczy załatwił plan
		if String(c.name) == "onpcequip" and not base.is_empty():
			if _count(base) <= 0:
				var ge: String = await _get_item(base, 1)
				if not ge.is_empty():
					return ge
			var foe := String(names.ondeath.ref).to_lower() if names.has("ondeath") else ""
			var fo2: Node3D = await _reach(foe) if not foe.is_empty() and foe != base else null
			main.menu_mode.use_item(base)
			await _frames(20)
			if fo2 != null:                                    # zabić właśnie tą bronią (Widelec Horypilacji)
				main.weapon_drawn = true
				for k in 600:
					if not is_instance_valid(fo2) or main.combat.is_dead(main.combat.fighter_of(fo2)):
						break
					_beside(fo2, 1.2)
					main.combat.melee(main.combat.player_fighter(), main.combat.fighter_of(fo2), 0, 1.0)
					await _frames(20)
			return "" if await _until(q, n, 10.0) else "założenie %s bez skutku" % base
	if String(s.kind) == "kit":
		var kit: Array = KITS[want_var]
		if kit[1] == "spells":
			for sp in kit[2]:
				if not (main.player_stats().spells as Array).has(sp):
					_aid("AddSpell %s zamiast kupna u kupca" % sp)
					main.scripts.run_dialogue([["call", "player", "addspell", [["str", sp]]]], {"sid": "player", "base": "player", "script": "", "node": main.player})
		elif kit[1] == "kills":
			for vb in db.where:
				if _var_now(want_var) >= float(n):
					return ""
				var vs := String(dl.records.record("npc", vb).get("script", "")).to_lower() if String(db.kind.get(vb, "")) == "npc" else ""
				if vs.begins_with("vampire_") and vs != "vampire_" + _arg("vamp"):
					var d0 := _var_now(want_var)
					var ke: String = await _kill(vb)
					await _until(q, int(d0) + 1, 3.0)
					print("QS wampir %s: %s, licznik %s" % [vb, ke, _var_now(want_var)])
			return "" if _var_now(want_var) >= float(n) else "licznik zabitych wampirów %s" % _var_now(want_var)
		else:
			var ce: String = await _capture(kit[2][0], kit[2][1])
			if not ce.is_empty():
				return ce
	if String(s.kind) in ["soul", "kit"]:                    # zmienną ustawia skrypt uruchamiany rozmową
		for x in acts:
			if x.k == "d" and (x.e.get("start", []) as Array).has(s.script):
				await _do_talk(x)
				if await _until(q, n, 3.0):
					return ""
		return "skrypt %s bez skutku" % s.script
	if String(s.kind) == "ref" or String(s.kind) == "spawn":
		o = await _reach(base, true) if String(s.kind) == "spawn" else _node(s.sid)
		if o == null and String(s.kind) == "ref":
			await _close_windows()
			var pl := _place_of({"sid": s.sid, "key": s.cell.key, "name": s.cell.name, "pos": s.cell.pos})
			if not pl.is_empty():
				await _travel(pl, s.sid)
				await _frames(40)
				await _close_windows()
			o = _node(s.sid)
	elif String(s.kind) == "item":
		if _count(base) <= 0:
			var gi: String = await _get_item(base, 1)
			if not gi.is_empty():
				return gi
		await _travel(s.cell, "")
	else:
		await _travel(s.cell, "")
	if await _until(q, n, 2.0):
		return ""
	var ins := _inserts(s)
	if not ins.is_empty():
		for x in ins:
			o = await _reach(x[3], false)
			if o != null:
				o = await _unlock(o)
			if o == null:
				return "%s zniknął" % x[3]
			_beside(o)
			await _frames(3)
			main.activate(o)
			await _frames(10)
			var mm = main.menu_mode
			if mm.visible and not String(mm.get("cont_sid")).is_empty():
				main.interaction.move("player", {}, mm.cont_sid, mm.cont_rec, x[1], 1)
				mm.close()
				await _frames(10)
		if await _until(q, n, 5.0):
			return ""
		if String(s.kind) == "ref" and not base.is_empty():       # skrypt sprawdzający skrzynię stoi na kimś innym
			await _reach(base, false)
		return "" if await _until(q, n, 10.0) else "włożenie rzeczy do %s bez skutku" % base
	if (names.has("getblightdisease") or names.has("getcommondisease")) and o != null:      # chorego trzeba uleczyć dotykiem
		var fo: Dictionary = main.combat.fighter_of(o)
		if await _cast_on(o, "rilm's gift", func(): return _j(q) >= n):
			return ""
		return "" if await _until(q, n, 10.0) else "leczenie %s bez skutku (martwy %s)" % [base, main.combat.is_dead(fo)]
	if String(s.script) == "gadaynscript":                    # ukochana przychodzi do sklepu po ponad dziesięciu dobach, gdy gracza tam nie ma
		if not _j("eb_unrequited") in [80, 95]:
			return "jeszcze nie ten etap"
		await _travel(db.where["caius cosades"][0], "")
		for k in 13:
			await _step(["rest", 24])
			await _frames(20)
		await _reach(base)
		return "" if await _until(q, n, 10.0) else "nikt nie przyszedł do sklepu"
	if String(s.script) in ["wolfinnocent", "wolfenderinnocent"] and _j("bm_wolfgiver") < 80:
		return "ofiara rytuału pojawia się później"
	if String(s.script) == "wolfenderinnocent":                # wilcze serce w miejsce wyciętego
		if _j(q) != 100 or _count("ingred_wolf_heart") <= 0:
			return "bez wilczego serca"
		var vb := await _reach(base, false)
		if vb == null:
			return "nie ma %s" % base
		if not main.combat.is_dead(main.combat.fighter_of(vb)):
			await _fight(vb, base)
			vb = _live(base, false)
		_beside(vb, 0.8)
		await _frames(5)
		main.activate(vb)
		await _frames(15)
		var mw = main.menu_mode
		if not mw.visible or String(mw.get("cont_sid")).is_empty():
			return "zwłoki się nie otwierają"
		main.interaction.move("player", {}, mw.cont_sid, mw.cont_rec, "ingred_wolf_heart", 1)
		mw.close()
		return "" if await _until(q, n, 15.0) else "serce włożone bez skutku"
	if String(s.script) == "barassscript":                    # zasadzka w komnatach Barenziah: po zmroku następnego dnia, za parawanem
		await _step(["rest", 24])
		for k in 24:
			if main.scripts.get_global("gamehour") >= 20.0 or main.scripts.get_global("gamehour") <= 3.0:
				break
			await _step(["rest", 1])
		o = _node(s.sid)
		if o != null:
			_beside(o, 0.8)
		return "" if await _until(q, n, 20.0) else "nikt nie przyszedł"
	if names.has("getweapondrawn") and names.has("hasitemequipped") and String(s.kind) == "ref" and not base.is_empty():      # pokazać komuś broń
		var wpn := String(names.hasitemequipped.args[0]).to_lower()
		if _count(wpn) <= 0:
			return "bez %s" % wpn
		o = await _reach(base)
		if o == null:
			return "nie ma %s" % base
		main.menu_mode.use_item(wpn)
		await _close_windows()
		main.weapon_drawn = true
		_beside(o, 2.5)
		return "" if await _until(q, n, 8.0) else "pokazanie %s bez skutku" % wpn
	if String(s.script) == "treestumpscript":                 # noc na wieży: obserwować Fargotha, aż schowa pieniądze
		if _j("ms_lookout") < 20:
			return "jeszcze nie ten etap"
		for k in 24:
			if main.scripts.get_global("gamehour") >= 22.0:
				break
			await _step(["rest", 1])
		var lo := await _reach("active_lookout_unique", false)
		if lo == null:
			return "nie ma wieży"
		main.player.global_position = lo.global_position + Vector3(0, 0.3, 0)
		for k in 300:
			if main.scripts.get_global("fargothwalk") >= 2.0:
				break
			await _until(q, n, 2.0)
		o = await _reach("flora_treestump_unique", false)
		if o == null:
			return "nie ma pnia"
		_beside(o)
		await _frames(5)
		main.activate(o)
		await _frames(10)
		print("QS Fargoth %s, dziennik %d" % [main.scripts.get_global("fargothwalk"), _j(q)])
		return "" if await _until(q, n, 5.0) else "pień bez skutku"
	if String(s.script) == "colonyspriggan4":                  # każdy z czterech wstaje dwa razy
		if _j("co_10") < 10:
			return "jeszcze nie ten etap"
		for k in 24:
			if _j(q) >= n:
				return ""
			var got := false
			for sb in ["bm_spriggan_co1", "bm_spriggan_co2", "bm_spriggan_co3", "bm_spriggan_co4"]:
				var sn := _live(sb, true)
				if sn == null and k == 0:
					sn = await _reach(sb)
				if sn != null and not bool(sn.get_meta("mw_disabled", false)):
					await _fight(sn, sb)
					got = true
			await _until(q, n, 4.0 if got else 8.0)
		return "" if _j(q) >= n else "drzewce bez skutku"
	if String(s.script) == "colonyuryn":                      # śledzenie z daleka: gracz podchodzi na chwilę, potem czeka na uboczu
		if _j("co_6") != 40 and _j("co_6a") != 40:
			return "jeszcze nie idzie"
		o = await _reach(base)
		if o == null:
			return "nie ma %s" % base
		var usid := String(o.get_meta("mw_sid", ""))
		var goal := 13 if _j("co_6") == 40 else 21
		var far: Vector3 = main.player.global_position
		_beside(o, 4.0)
		await _until(q, n, 3.0)
		main.player.global_position = far
		for k in 240:
			if int(main.scripts._locals(usid).get("urynmove", 0)) >= goal or _j("co_6") >= 100:
				break
			var un := _node(usid)
			if un != null and un.global_position.distance_to(main.player.global_position) < 15.0:      # trzymać się z dala
				var az: Vector3 = main.player.global_position - un.global_position
				az.y = 0.0
				main.player.global_position += az.normalized() * 12.0 if az.length() > 0.1 else Vector3(12, 0, 0)
			await _until(q, n, 2.0)
		print("QS śledzenie %s: urynmove %s, MarynDetect %s, dziennik %d" % [base, main.scripts._locals(usid).get("urynmove", 0), main.scripts.get_global("maryndetect"), _j(q)])
		o = _node(usid)
		if o != null:
			_beside(o, 1.5)
		return "" if await _until(q, n, 15.0) else "śledzenie bez skutku"
	if String(s.script) == "helsassscript":
		if _j(q) < 85:
			return "zabójców jeszcze nie ma"
		for hx in ["hels_assassin1", "hels_assassin2", "hels_assassin3"]:
			await _kill(hx)
		return "" if await _until(q, n, 10.0) else "zabójcy bez skutku"
	if names.has("onpchitme") and not base.is_empty():          # skrypt czeka na cios gracza
		var hv := await _reach(base)
		if hv == null:
			return "nie ma %s" % base
		await _until(q, n, 4.0)
		for k in 12:
			hv = _live(base, true)
			if hv == null:
				break
			_beside(hv, 1.0)
			main.combat.melee(main.combat.player_fighter(), main.combat.fighter_of(hv), 0, 0.2)
			if await _until(q, n, 1.0):
				await _law()
				return ""
		return "cios w %s bez skutku" % base
	if names.has("ondeath") or (names.has("gethealth") and String(names.gethealth.op) in ["<", "<="] and not names.has("getcurrentaipackage")):
		var hrs: Array = (s.conds as Array).filter(func(c): return String(c.name) == "gamehour")
		for k in 24 if not hrs.is_empty() else 0:                # śmierć o właściwej porze (OnDeath znika po pierwszym odczycie)
			var gh: float = main.scripts.get_global("gamehour")
			if hrs.all(func(c): return dl.compare({"cmp": c.op, "value": c.v}, gh) and dl.compare({"cmp": c.op, "value": c.v}, fposmod(gh + 0.7, 24.0))):
				break
			if main.interior != HIDE:                             # tu nikt nie przeszkodzi w czekaniu
				await _travel(_place_of((db.where["azura spirit"] as Array)[0]), "")
				await _frames(30)
			await _step(["rest", 1])
		var vic := String(names.gethealth.ref) if names.has("gethealth") and not String(names.gethealth.ref) in ["", "player"] else base
		if s.has("dest") and names.has("getpccell") and (s.dest as Dictionary).get("pos") != null:
			for cl in s.get("cells", [s.dest]):                 # skrypt żąda śmierci w tej komórce (pojedynek)
				await _travel(cl, "")
				await _step(["wait", 3])
				if _live(vic, true) != null:
					break
			if _live(vic, true) == null and not (db.where.get(vic, []) as Array).any(func(p): return (s.get("cells", []) as Array).any(func(cl): return cl.key == p.key)):
				return "%s nie przyszedł do %s" % [vic, s.dest.name]
		var v := _live(vic, true)
		if v == null:
			v = await _reach(vic)
		if v == null:
			return "nie ma żywego %s" % vic
		var gh0: float = main.scripts.get_global("gamehour")
		var fe: String = await _fight(v, vic)
		print("QS śmierć %s godz. %.1f–%.1f, dziennik %d" % [vic, gh0, main.scripts.get_global("gamehour"), _j(q)])
		await _law()
		if not fe.is_empty():
			return fe
		return "" if await _until(q, n, 12.0) else "śmierć %s bez skutku" % vic
	if s.has("dest") and (names.has("getaipackagedone") or names.has("getcurrentaipackage")):
		if o == null:
			return "brak towarzysza %s" % base
		var d: Dictionary = (s.dest as Dictionary).duplicate()
		if d.get("pos") == null:
			var g := MWCoords.mw_to_godot(Vector3(d.mw[0], d.mw[1], d.mw[2]))
			d["pos"] = [g.x, g.y, g.z]
			if String(d.key).is_empty():
				d["key"] = main.db.exterior_key(MWCoords.cell_of(g))
		_beside(o)
		await _frames(60)
		if main.followers(not String(d.key).begins_with("int:")).is_empty():
			var pk: Array = main.ai.ai_state(o).packages if is_instance_valid(o) and main.ai != null else []
			return "%s nie idzie za graczem (%.1f m, %s, pakiety %s, martwy %s, wnętrze %s)" % [base, o.global_position.distance_to(main.player.global_position) if is_instance_valid(o) else -1.0, o == _live(base, true) if is_instance_valid(o) else "węzeł zwolniony", pk.map(func(x): return "%s>%s" % [x.get("type", ""), x.get("target", "")]), main.combat.is_dead(main.combat.fighter_of(o)) if is_instance_valid(o) else "?", main.interior]
		var fo: String = await _step(["follow", base, d])
		if not fo.is_empty():
			return fo
		if await _until(q, n, 5.0):
			return ""
		var at := Vector3(d.pos[0], d.pos[1], d.pos[2])       # towarzysz staje kilka kroków za graczem – przejść za cel, żeby sam do niego doszedł
		for k in 8:
			main.player.global_position = at + Vector3(4.0, 0.4, 0).rotated(Vector3.UP, k * PI * 0.75)
			if await _until(q, n, 4.0):
				return ""
		return "" if await _until(q, n, 10.0) else "doprowadzenie %s do %s bez skutku" % [base, d.name]
	if s.has("bring") and _follows(s.bring[0]):
		for bp in db.where.get(s.bring[1], []):
			var pl2 := _place_of(bp)
			if pl2.is_empty():
				continue
			var be: String = await _step(["follow", s.bring[0], pl2])
			if not be.is_empty():
				return be
			var tn2 := _live(s.bring[1], false)
			for k in 8:
				if tn2 != null and is_instance_valid(tn2):
					main.player.global_position = tn2.global_position + Vector3(1.5, 0.4, 0).rotated(Vector3.UP, k * PI * 0.75)
				if await _until(q, n, 4.0):
					return ""
			break
	if names.has("getdistance"):
		var tgt := String(names.getdistance.args[0]).to_lower() if not (names.getdistance.args as Array).is_empty() else "player"
		var tn := o if tgt == "player" else await _reach(tgt, false)
		if tn != null:
			_beside(tn, 1.0)
			if await _until(q, n, 10.0):
				return ""
	if s.has("dest") and names.has("getpccell") and (s.dest as Dictionary).get("pos") != null:
		await _travel(s.dest, "")
		if await _until(q, n, 10.0):
			return ""
	if o != null and is_instance_valid(o):
		if String(o.get_meta("mw_actor", "")).is_empty() or names.has("onactivate"):
			_beside(o, 1.0)
			await _frames(5)
			main.activate(o)
			await _frames(5)
			if main.book_window != null and main.book_window.visible:
				main.book_window.take()
			if await _until(q, n, 90.0 if names.has("saydone") else 15.0):
				return ""
	if names.has("dayspassed") or names.has("daysgoneby") or names.has("timer") or names.has("stronghold"):
		for i in 6:
			await _step(["rest", 24])
			if await _until(q, n, 5.0):
				return ""
	return "" if await _until(q, n, 90.0 if names.has("saydone") else 15.0) else "bez skutku (%s) %s" % [s.script, (s.conds as Array).map(func(c): return "%s%s%s" % [c.name, c.op, c.v])]

# --- cele --------------------------------------------------------------------------------------------------------------------

func _goal_cost(q: String) -> float:
	var best := INF
	for n in db.quests[q].fin:
		if int(n) > _j(q):
			best = minf(best, float(jc.get(q, {}).get(int(n), INF)) + _poor(q, int(n)) + _too_early(q, int(n)))
	return best

var open_end := {}                # zadania, których wpisu końcowego dane gry nigdy nie robią
var runs := {}                    # zadanie|działanie → ile razy wykonane
var home := ""                    # ród, którego zadania są celem
var goal_q := ""
var near := {}
var late := {}                    # zadania, które zamykają inne u tego samego zleceniodawcy – na koniec
var poor := {}
func _poor(q: String, n: int) -> float:                    # zakończenie bez nagrody i reputacji – zwykle porażka
	var k := "%s/%d" % [q, n]
	if not poor.has(k):
		var keys := ["rep"] if by_q.get(q, []).any(func(x): return x[0] in (db.quests[q].fin as Array).map(func(v): return int(v)) and acts[x[1]].e.has("rep")) else ["rep", "fame", "give", "raise", "addspell"]
		var rich := func(m: int) -> bool: return by_q.get(q, []).any(func(x): return x[0] == m and keys.any(func(f): return acts[x[1]].e.has(f)))
		poor[k] = 400.0 if not rich.call(n) and (db.quests[q].fin as Array).any(func(m): return int(m) != n and rich.call(int(m))) else 0.0
		if (db.odm.get(q, []) as Array).any(func(m): return int(m) == n):
			poor[k] = 450.0                                 # odmowa wykonania zadania
	return poor[k]

## Dlaczego nie ma drogi: niespełnialne warunki najbliższych działań, w głąb.
func _blame(at: Array, depth: int, seen: Dictionary) -> String:
	var key := str(at.slice(0, 2))
	if depth > 6 or seen.has(key):
		return key
	seen[key] = true
	var l := []
	match String(at[0]):
		"j": l = by_q.get(at[1], []).filter(func(x): return x[0] > _j(at[1]) and (at[2] as Array).all(func(c): return dl.compare(c, float(x[0])))).map(func(x): return x[1])
		"topic": l = by_topic.get(at[1], [])
		"rank": l = range(acts.size()).filter(func(n): return acts[n].raise.has(at[1]) or dl.player_rank(at[1]) < 0 and acts[n].join.has(at[1]))
		"item": l = range(acts.size()).filter(func(n): return (acts[n].e.get("give", []) as Array).any(func(g): return g[0] == at[1]))
	var out := []
	for n in l:
		if out.size() >= 3:
			break
		var a: Dictionary = acts[n]
		var bad := (a.pre as Array).filter(func(x): return _atom_cost(x) >= INF)
		var w := "%s@%s" % [a.t, a.who[0]] if a.k == "d" else String(a.s.script)
		if bad.is_empty():
			out.append(w + " próby %d" % int(fails.get(n, 0)))
		else:
			var o := w + " ← " + _blame(bad[0], depth + 1, seen)
			if not out.has(o):
				out.append(o)
	return "%s %s{%s}" % [at[0], str(at[1]) + (str(at[2]) if at[2] is int else ""  ) if at.size() > 2 else at[1], "; ".join(out)] if not l.is_empty() else str(at)

func _done(q: String) -> bool:
	return bool(dl._quest(q).get("finished", false)) or (db.quests[q].fin as Array).any(func(n): return int(n) == _j(q))

func _plain_globals() -> Dictionary:                       # bez zegara i losów, które zmieniają się same
	var g: Dictionary = main.state.globals.duplicate()
	for k in g.keys():
		if String(k).to_lower() in ["gamehour", "day", "month", "year", "dayspassed", "random100", "timescale", "pchascrimegold", "pcgold", "secondspassed"]:
			g.erase(k)
	return g

func _sig() -> String:                                     # czy coś się zmieniło: dziennik, rangi, tematy, zmienne, rzeczy
	return str(main.state.journal) + str(dl.player_factions()) + str(dl._ds().known.size()) + str(main.interaction.inventory.contents("player", {}).size()) + str(main.state.scripts.get("locals", {}).hash()) + str(_plain_globals().hash())

## Wykonanie jednego działania planu; zwraca powód niepowodzenia.
func _act(q: String, r: Array) -> String:
	var why := ""
	await _human()
	var j0: Dictionary = main.state.journal.duplicate()
	var sig0 := _sig()
	var fac1 := str(dl.player_factions())
	var eph0: int = (ephemeral.get(r[1], []) as Array).size() if r[0] == "act" else 0
	var label := ""
	match String(r[0]):
		"act":
			var a: Dictionary = acts[r[1]]
			label = "%s@%s" % [a.t, a.who[0]] if a.k == "d" else "skrypt %s→%s %d" % [a.s.script, a.s.get("q", a.get("goal", "")), int(a.s.get("n", a.s.get("val", 0)))]
			if a.k == "d":
				why = await _do_talk(a)
			else:
				why = await _do_script(a)
			# działanie bez wpisu w dzienniku, po którym nic się nie zmieniło, nie może wracać bez końca
			var rk := "%s|%d" % [q, r[1]]
			runs[rk] = int(runs.get(rk, 0)) + 1
			var again: bool = int(runs[rk]) > (30 if (a.e.get("v", []) as Array).any(func(v): return v[1] is String) else 6) and not (a.j as Array).any(func(x): return _j(x[0]) != int(j0.get(x[0], 0))) and (a.raise as Array).is_empty()
			if (not why.is_empty() or _sig() == sig0 or again) and (ephemeral.get(r[1], []) as Array).size() == eph0:
				fails[r[1]] = int(fails.get(r[1], 0)) + 1
		"item":
			label = "rzecz %s x%d" % [r[1], int(r[2])]
			why = await _get_item(r[1], int(r[2]))
		"kill":
			label = "pokonać " + String(r[1])
			why = await _kill(r[1])
			if not why.is_empty():
				used["k|" + String(r[1])] = int(used.get("k|" + String(r[1]), 0)) + 1
				if int(used["k|" + String(r[1])]) >= 2:
					db.where.erase(r[1])
		"see":                                             # warunki spełnione – skrypt włączy postać, gdy gracz przyjdzie
			label = "przyjść do " + String(r[1])
			for p in db.where.get(r[1], []):
				await _close_windows()
				await _travel(_place_of(p) if not _place_of(p).is_empty() else p, "")
				await _frames(60)
				if _on(r[1]):
					break
			why = "" if _on(r[1]) else "nadal ukryty"
			if not why.is_empty():
				unseen[r[1]] = str(main.state.journal)
		"undress":
			label = "zdjąć ubranie"
			for sl in (main.player_stats().get("equipment", {}) as Dictionary).keys():
				main.unequip_slot(int(sl))
			await _frames(5)
			if _sig() == sig0 and int(used.get("undress", 0)) > 3:
				why = "nie pomogło"
			used["undress"] = int(used.get("undress", 0)) + 1
		"soul":
			label = "schwytać duszę " + String(r[1])
			why = await _capture(r[1])
			if not why.is_empty():
				db.where.erase(r[1])
		"drop":
			label = "odłożyć " + String(r[1])
			main.drop_item(r[1], _count(r[1]))
			await _frames(5)
			why = ""
	await _law()
	if _sig() != sig0:
		veil.clear()
	var jd := {}
	for x in main.state.journal:
		if int(main.state.journal[x]) != int(j0.get(x, 0)):
			jd[x] = main.state.journal[x]
	trace.append([q, label, why, jd])
	if str(dl.player_factions()) != fac1:
		label += " → " + str(dl.member_factions().keys().map(func(x): return "%s %d" % [x, dl.player_rank(x)]))
	print("QS   %s [%s] %s %s" % [q, label, jd, why])
	return why

## Wstąpienie do rodu przed resztą: niektóre odpowiedzi znikają, gdy główny wątek pójdzie dalej.
func _join_home() -> void:
	for i in 25:
		if home.is_empty() or dl.in_faction(home):
			return
		_plan_costs()
		var r := _first(["rank", home, 0], {})
		if r.is_empty():
			if veil.is_empty() and fails.is_empty():
				return
			fails.clear()
			used = {}
			veil.clear()
			continue
		await _act("wstąpienie do " + home, r)
	print("QS -- nie udało się wstąpić do %s" % home)

var jumps := []                    # kolejne wpisy bieżącego zadania w tej próbie
var jump0 := 0
var ckpt := ""                     # ostatni zapis między zadaniami
var backs := 0
var speakers := {}                 # rozmówcy bieżącego zadania → najdalszy wpis, który od nich zależy (nie zabijać po drodze)
var ban := {}                      # po wczytaniu zapisu: wpisy, które prowadziły w ślepy zaułek (zadanie/indeks)
var flip := false                  # druga próba: tematy przed dziennikiem (źródło tematu bywa tylko na wcześniejszym etapie)
## to > 0 – dojść dokładnie do tego wpisu (--steps), zamiast do najtańszego zakończenia.
func _solve(q: String, secs: int, to := 0) -> String:
	var t0 := Time.get_ticks_msec()
	var why := ""
	goal_q = q
	jump0 = _j(q)
	jumps = []
	var starts := 0
	var veils := 0
	var dead_ends := 0
	speakers = {}
	for x in by_q[q]:
		for w in acts[x[1]].who:
			if (acts[x[1]].who as Array).size() < 3:
				speakers[w] = maxi(int(speakers.get(w, 0)), int(x[0]))
	for b in keep:                                         # postacie potrzebne w dalszych krokach
		speakers[b] = 9999
	var many := 3 if q == "ms_jobashaabolitionist" else 1                    # ponad 30 uwolnionych niewolników
	for step in 120 * many:
		if _done(q) if to == 0 else _j(q) >= to:
			return ""
		if died:
			return "gracz zginął"
		if Time.get_ticks_msec() - t0 > secs * many * 1000:
			return "limit czasu; ostatnio: " + why
		if main.trade.player_gold() < 5000:
			_aid("złoto 20000")
			main.interaction.inventory.add("player", {}, "gold_001", 20000)
		_plan_costs()
		var goal := to if to > 0 else -1
		var best := INF
		if to == 0 and _j(q) == 0 and not used.has("start|" + q):          # najpierw zadanie trzeba dostać – jak gracz
			for n in by_q[q].map(func(x): return x[0]):
				if n > 0 and not (db.quests[q].fin as Array).any(func(f): return int(f) == n) and float(jc.get(q, {}).get(n, INF)) < LIMIT:
					goal = n if goal < 0 else mini(goal, n)
			if goal > 0:
				starts += 1
				if starts > 12:
					used["start|" + q] = true
		for n in db.quests[q].fin if goal < 0 else []:
			if (db.odm.get(q, []) as Array).any(func(f): return int(f) == int(n)):
				continue                                        # nie odmawiać tylko po to, żeby wpis się zamknął
			var c: float = float(jc.get(q, {}).get(int(n), INF)) + _poor(q, int(n))
			if int(n) > _j(q) and c < minf(best, LIMIT):
				best = c
				goal = int(n)
		if goal < 0 and _j(q) > 0:                             # końca jeszcze nie widać – choć o krok dalej
			for x in by_q[q]:
				var c3: float = float(jc.get(q, {}).get(x[0], INF)) + (400.0 if trap.has("%s/%d" % [q, x[0]]) else 0.0)
				if x[0] > _j(q) and c3 < LIMIT and (goal < 0 or x[0] < goal) and not (db.quests[q].fin as Array).any(func(f): return int(f) == x[0]):
					goal = x[0]
		if goal < 0:
			return "brak drogi do końca; ostatnio: " + why
		var r := _support(by_q[q].filter(func(x): return x[0] == goal).map(func(x): return x[1]), {})
		if r.is_empty() and veil.size() > veils and dead_ends < 8:
			veils = veil.size()                                # odpowiedź zasłonięta – jeszcze raz, już bez niej
			dead_ends += 1
			continue
		if r.is_empty() and _j(q) == 0 and not used.has("start|" + q):
			used["start|" + q] = true
			continue
		if r.is_empty():
			var opts := []
			for x in by_q[q]:
				if x[0] == goal and float(cost[x[1]]) < INF:
					opts.append("%s: %s" % [acts[x[1]].get("t", "skrypt"), acts[x[1]].pre.filter(func(y): return not _holds(y)).map(func(y): return "%s %s %d" % [y[0], y[1], int(_atom_cost(y))])])
			return "brak pierwszego kroku do %d %s; ostatnio: %s" % [goal, opts.slice(0, 3), why]
		var j0: Dictionary = main.state.journal.duplicate()
		why = await _act(q, r)
		if not why.is_empty() and why.contains("dayspassed") and why.contains("\"l:") and r[0] == "act" and int(waits.get(r[1], 0)) < 2:
			waits[r[1]] = int(waits.get(r[1], 0)) + 1            # postać liczy dni sama – poczekać przy niej
			for d in 8:
				await _step(["rest", 24])
				await _frames(90)
			fails.erase(r[1])
			for k in used.keys():
				if String(k).begins_with("w|%d|" % r[1]):
					used.erase(k)
		if _j(q) != int(j0.get(q, 0)):
			jumps.append(_j(q))
		if _j(q) != int(j0.get(q, 0)):                         # dziennik poszedł dalej – wcześniejsze niepowodzenia mogą się już udać
			for x in by_q[q]:
				fails.erase(x[1])
			for k in used.keys():
				if String(k).begins_with("w|") and acts[int(String(k).get_slice("|", 1))].j.any(func(x): return x[0] == q):
					used.erase(k)
		if veil.is_empty():
			veils = 0
	return "za dużo kroków; ostatnio: " + why

## CO_12a: łuk i strzała zostawione na dachu, zamachowiec odciąga strażników, Falco ma zginąć od tej jednej strzały.
func _snipe() -> String:
	var rug: Dictionary = db.where["ac_furn_rug_colony2"][0]
	await _close_windows()
	await _travel(_place_of(rug), "")
	await _frames(120)
	for it in ["steel longbow_carnius", "steel arrow_carnius"]:
		var e: String = await _pick_up(it, db.where[it][0])
		if not e.is_empty():
			return "%s: %s" % [it, e]
		main.menu_mode.use_item(it)
		await _close_windows()
	main.weapon_drawn = true
	var rn := _node(rug.sid)
	var top: Vector3 = rn.global_position if rn != null else Vector3(rug.pos[0], rug.pos[1], rug.pos[2])
	main.player.global_position = top + Vector3(0, 0.3, 0)
	if not await _until("co_12a", 30, 40.0):
		return "zamachowiec nie ruszył (strzał %d)" % _count("steel arrow_carnius")
	await _until("co_12a", 40, 3.0)
	for k in 40:
		if _j("co_12a") >= 40:
			return ""
		var f := _live("falco galenus", true)
		if f == null:
			return "nie ma Falca"
		if _count("steel arrow_carnius") <= 0:
			await _until("co_12a", 40, 10.0)
			return "" if _j("co_12a") >= 40 else "strzała chybiła"
		var cam: Camera3D = main.player.get_node("Camera3D")
		var d: Vector3 = f.global_position + Vector3(0, 1.1, 0) - cam.global_position
		var t := d.length() / (3000.0 / MWCoords.UNITS_PER_METER)
		d.y += 0.5 * 9.8 * 64.0 * 0.1 / MWCoords.UNITS_PER_METER * t * t
		main.player.rotation.y = atan2(-d.x, -d.z)
		cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		if k == 0:
			print("QS strzał z %.1f m, widać %s" % [d.length(), main._line_of_sight(cam.global_position, f.global_position + Vector3(0, 1.1, 0), f)])
		main.player_attack(-1, 1.0, 0)
		await _until("co_12a", 40, 4.0)
	return "bez skutku"

## Postać albo pojemnik, także włączane dopiero przez własny skrypt po wejściu do komórki.
func _come(b: String) -> Node3D:
	var n := _live(b, false)
	if n == null:
		await _close_windows()
		await _travel(_place_of((db.where[b] as Array)[0]), "")
		await _frames(120)
		await _close_windows()
		n = _live(b, false)
	return n

var keep := {}
var waits := {}
## --steps=zadanie/indeks,…: wpisy po kolei jak w opisie zadania (Raven Rock), bez szukania najkrótszej drogi.
func _story(secs: int) -> String:
	var list := []
	for x in _arg("steps").split(",", false):
		list.append([x.get_slice("/", 0), int(x.get_slice("/", 1))])
	for x in list:
		if not db.quests.has(x[0]):
			continue
		near[x[0]] = true
		for y in by_q.get(x[0], []):
			if (acts[y[1]].who as Array).size() < 3:
				for w in acts[y[1]].who:
					keep[w] = true
	for x in list:
		if String(x[0]).begins_with("kill:"):                 # kill:postać+postać/1
			for kb in String(x[0]).substr(5).replace("~", " ").split("+"):
				var kn: Node3D = await _come(kb)
				if _live(kb, true) != null:                      # kilka takich samych – następny żywy
					kn = _live(kb, true)
				var ke: String = "brak" if kn == null else await _fight(kn, kb)
				await _law()
				print("QS krok kill %s: %s, zabitych %d" % [kb, ke, _deaths(kb)])
			continue
		if String(x[0]).begins_with("say:"):                  # say:postać:temat+odpowiedź+…/1 („~” to odstęp)
			var sp := String(x[0]).replace("~", " ").split(":")
			var si := []
			for w in sp[2].split("+"):
				si.append(int(w) if w.is_valid_int() else w)
			var sn: Node3D = await _come(sp[1])
			print("QS krok say %s: %s" % [sp[1], "brak" if sn == null else await _converse(sn, si)])
			continue
		if String(x[0]).begins_with("idz:"):                  # idz:postać:zadanie/indeks – iść za przewodnikiem (AiEscort)
			var ip := String(x[0]).replace("~", " ").split(":")
			await _come(ip[1])
			print("QS krok idz %s: %s %d" % [ip[1], await _step(["escort", ip[1], ip[2], x[1], 300]), _j(ip[2])])
			continue
		if String(x[0]).begins_with("get:"):
			print("QS krok get %s: %s" % [x[0], await _get_item(String(x[0]).substr(4).replace("~", " "), _count(String(x[0]).substr(4).replace("~", " ")) + x[1])])
			continue
		if x[0] == "godzina":
			for k in 24:
				if int(main.scripts.get_global("gamehour")) == x[1]:
					break
				await _step(["rest", 1])
			continue
		if x[0] == "strzal":
			print("QS krok strzał: %s, dziennik %d" % [await _snipe(), _j("co_12a")])
			continue
		if x[0] == "czekaj":                                  # tyle dni poza osadą
			await _close_windows()
			await _travel(_place_of((db.where["azura spirit"] as Array)[0]), "")
			for d in x[1]:
				await _step(["rest", 24])
				await _frames(60)
			continue
		if String(x[0]).begins_with("take:"):                 # take:rzecz@pojemnik albo zwłoki/ile
			var ti := String(x[0]).substr(5).get_slice("@", 0)
			var tb := String(x[0]).get_slice("@", 1)
			var tn: Node3D = await _come(tb)
			print("QS krok take %s: %s, mam %d" % [ti, "brak" if tn == null else await _empty(tn, ti, _count(ti) + x[1]), _count(ti)])
			await _until("", 1, 3.0)
			continue
		if x[0] == "zamach":                                # CO_12: trzej zamachowcy na Falca, gracz go broni
			await _reach("falco galenus")
			for k in 60:
				if _j("co_12") >= 100:
					break
				for kb in ["baslod", "capiton popillius", "cimber valerius"]:
					var kn := _live(kb, true)
					if kn != null and not bool(kn.get_meta("mw_disabled", false)):
						await _fight(kn, kb)
				await _until("co_12", 100, 3.0)
			await _law()
			print("QS zamach: dziennik %d, etap %s" % [_j("co_12"), str(main.scripts._locals("global:colonyassassin").get("falcoguard"))])
			continue
		if x[0] == "zaklad":                                # MS_BattleBots1: postawić 50 i obejrzeć walkę
			var ig: Node3D = await _come("ignatius_flaccus")
			var be: String = await _converse(ig, ["friendly wager", 1, 3, 5])
			print("QS zakład %s, FightStart %s" % [be, _var_now("l:ignatius_flaccus:fightstart")])
			for k in 400:
				if _j("ms_battlebots1") >= 70:
					break
				await _until("ms_battlebots1", 70, 2.0)
				if k % 15 == 0:
					print("QS boty ", ["centurion_sphere_bbot1", "centurion_steam_bbot2"].map(func(b): return [_hits(_live(b)) if _live(b) != null else -1, main.ai.combat_target(_live(b)) if _live(b) != null else "", _live(b).global_position if _live(b) != null else ""]), " fs ", _var_now("l:ignatius_flaccus:fightstart"))
			print("QS zakład: %s, dziennik %d" % [be, _j("ms_battlebots1")])
			continue
		if _j(x[0]) >= x[1]:
			print("QS krok %s %d już jest (%d)" % [x[0], x[1], _j(x[0])])
			continue
		fails.clear()
		used = {}
		veil.clear()
		var e: String = await _solve(x[0], secs, x[1])
		print("QS krok %s %d → %d %s" % [x[0], x[1], _j(x[0]), e])
		if not e.is_empty():
			return "%s %d: %s" % [x[0], x[1], e]
		await _close_windows()
		main.save_game(_arg("save") + ".mwsave")
	return ""

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(60)
	dl = main.dialogue
	await _close_windows()
	Engine.max_fps = 0
	main.god_mode = true
	_build()
	var tp := Time.get_ticks_msec()
	_plan_costs()
	print("QS plan %d ms" % (Time.get_ticks_msec() - tp))
	var pst: Dictionary = main.player_stats()
	pst["health"] = main.combat.max_health(main.combat.player_fighter())
	main.crime.set_bounty(0)
	if _arg("aid") == "gold":
		_aid("złoto 100000")
		main.interaction.inventory.add("player", {}, "gold_001", 100000)
	var goals := []
	var skip := _arg("skip").split(",", false)
	for g in _arg("goals").split(",", false):
		var qs: Array = db.quests.keys().filter(func(q): return _is(q, g if db.quests.has(g) else g + "*") and not (db.quests[q].fin as Array).is_empty() and not goals.has(q) and not q in skip and not String(q).ends_with("_not"))
		qs.sort()
		goals.append_array(qs)
	var state := {}
	for q in goals:
		state[q] = "wcześniej" if _done(q) else ""
	var left := goals.filter(func(q): return state[q] == "")
	print("QS cele %d, zrobione wcześniej %d, komórka %s, frakcje %s" % [goals.size(), goals.size() - left.size(), main.interior, dl.player_factions()])
	for q in _arg("last").split(",", false):
		late[q] = 1000.0 + late.size()
	var secs := int(_arg("secs", "700"))
	for x in db.quests:                                     # znaczniki porażki, nie zadania
		if String(x).ends_with("_not"):
			late[x] = 5000.0
	for g in goals:
		near[g] = true
	for h in {"hh_": "hlaalu", "hr_": "redoran", "ht_": "telvanni"}:
		if goals.any(func(q): return String(q).begins_with(h)):
			home = {"hh_": "hlaalu", "hr_": "redoran", "ht_": "telvanni"}[h]
	_precedence(goals)
	var pfx: Array = Array(_arg("goals").split(",", false))
	if not _arg("vamp").is_empty():
		var ve: String = await _infect(_arg("vamp"))
		if not ve.is_empty():
			print("QS -- %s" % ve)
	if _arg("were") == "1":
		var le: String = await _lycan()
		if not le.is_empty():
			print("QS -- %s" % le)
	await _join_home()
	if not _arg("why").is_empty():                          # --why=zadanie,…: koszty działań i brakujące warunki
		for wq in _arg("why").split(","):
			goal_q = wq
			_plan_costs()
			for x in by_q.get(wq, []):
				var wa: Dictionary = acts[x[1]]
				print("QW %s %d koszt %.0f %s@%s %s fails %d veil %s | %s" % [wq, x[0], cost[x[1]], wa.get("t", wa.get("s", {}).get("script", "")), str(wa.who).left(60), str(wa.get("chain", "")).left(120), int(fails.get(x[1], 0)), veil.has(x[1]), str(wa.pre.filter(func(y): return not _holds(y)).map(func(y): return "%s %s %.0f" % [y[0], str(y.slice(1)).left(110), _atom_cost(y)])).left(500)])
		quit(0)
		return
	main.save_game(_arg("save") + ".mwsave")
	ckpt = _arg("save") + ".mwsave"
	if not _arg("steps").is_empty():
		var se: String = await _story(secs)
		for g in goals:
			state[g] = "ok" if _done(g) else se
		_write(state)
		print("QUEST DONE kroki %s błędy %s" % ["ok" if se.is_empty() else se, main.scripts.errors])
		quit(0 if se.is_empty() else 4)
		return
	for round in 4:                                        # zadanie z brakującą rangą wraca po innych
		var any := false
		var todo := left.duplicate()
		while not todo.is_empty():
			_plan_costs()
			todo = todo.filter(func(q): return not _done(q))
			var ord := {}                                  # --order=1: po kolei jak w --goals (dopóki jest droga)
			for x in todo:
				ord[x] = _goal_cost(x) + late.get(x, 0.0)
				if _arg("order") == "1" and _goal_cost(x) < LIMIT:
					ord[x] = -1.0e8 + 1.0e5 * float(pfx.find(x) if pfx.has(x) else pfx.find_custom(func(p): return String(x).begins_with(p))) + ord[x]
			todo.sort_custom(func(x, y): return ord[x] < ord[y])
			if todo.is_empty():
				break
			var q: String = todo.pop_front()
			if _goal_cost(q) >= LIMIT + 450.0:
				state[q] = "brak drogi (dziennik %d) %s" % [_j(q), _blame(["j", q, [{"cmp": ">=", "value": (db.quests[q].fin as Array).min()}]], 0, {})]
				if round == 0:
					print("QS ?? %s %s" % [q, state[q]])
				continue
			var why: String = await _solve(q, secs)
			for retry in 4:                                    # jak gracz: zadanie zepsute po drodze – wczytać zapis i iść inaczej
				if q.ends_with("stronghold") or q == "colony_update":                     # fazy budowy czekają na rangę – to nie ślepy zaułek
					break
				if why.is_empty() or died or (jumps as Array).is_empty() or _j(q) == jump0:
					break
				var bad: int = jumps.pop_back()
				if flip:
					ban["%s/%d" % [q, bad]] = true
				flip = true
				print("QS wczytanie zapisu: %s utknęło na %d (%s) – inną drogą" % [q, _j(q), why.left(120)])
				await _close_windows()
				var lw: Array = main.load_game(ckpt)
				if lw.any(func(x): return String(x).begins_with("BŁĄD")):
					print("QS błąd wczytania %s" % [lw])
					break
				backs += 1
				await _frames(90)
				dl = main.dialogue
				main.god_mode = true
				fails.clear()
				used = {}
				veil.clear()
				if retry == 3:
					break                                       # zostaje czysty stan sprzed zadania
				why = await _solve(q, secs)
			flip = false
			ban = {}
			state[q] = "ok" if why.is_empty() else why
			if not why.is_empty():
				gone[q] = true
			if why.is_empty():
				any = true
			print("QS %s %s %d %s" % ["OK" if why.is_empty() else "--", q, _j(q), why])
			if died:
				break
			await _close_windows()
			main.save_game(_arg("save") + ".mwsave")
			ckpt = _arg("save") + ".mwsave"
			_write(state)
		left = left.filter(func(q): return not _done(q))
		if died or not any or left.is_empty():
			break
		fails.clear()
		used = {}
	for q in goals:
		if _done(q) and state[q] != "wcześniej":
			state[q] = "ok"
	_write(state)
	var okn := goals.filter(func(q): return _done(q)).size()
	print("QS wczytań zapisu %d" % backs)
	print("QUEST DONE cele %d zrobione %d zginął %s błędy %s nieobsługiwane %s" % [goals.size(), okn, died, main.scripts.errors, main.scripts.unsupported])
	quit(0 if okn == goals.size() else 4)

func _write(state: Dictionary) -> void:
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"state": state, "aids": aids, "notes": notes, "trace": trace, "journal": main.state.journal, "errors": main.scripts.errors, "unsupported": main.scripts.unsupported}, " "))
	f.close()
