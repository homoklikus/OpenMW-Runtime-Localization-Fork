extends "res://tools/quest_scenes.gd"
## Ciągłe przejście głównego wątku: jedna postać i jeden stan gry od statku do końca, w kolejnych procesach połączonych
## zapisem i wczytaniem. Rozmowy tak, jak prowadzi je gracz: aktywacja postaci, powitanie, tylko tematy znane graczowi
## i dostępne u rozmówcy (nieznany temat – szukany w odpowiedziach na inne), odpowiedzi tylko z zadanych pytań; rzeczy są
## podnoszone z miejsca albo z ciała i pojemnika; walka zwykłymi ciosami. Plan: tools/main_quest.py.
## Ułatwienia (wypisane w wyniku jako „aid”): teleport między miejscami, tryb boga, rozwinięta postać, złoto.
## godot --headless --path godot -s res://tools/quest_playthrough.gd -- --data=DANE --scripts=1 --plan=plan.json
##     --load=zapis --save=zapis --from=N --out=wynik.json     (koniec procesu na kroku „save”)

var dl
var aids := []
var notes := []

func _aid(t: String) -> void:
	aids.append(t)
	print("QP pomoc ", t)

func _note(t: String) -> void:
	notes.append(t)
	print("QP uwaga ", t)

func _live(base: String) -> Node3D:
	var any: Node3D = null
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base.to_lower():
				if not bool(n.get_meta("mw_disabled", false)):
					return n
				any = n
	return any

func _beside(n: Node3D, d := 1.3) -> void:
	var v: Vector3 = main.player.global_position - n.global_position
	v.y = 0
	main.player.global_position = n.global_position + (v.normalized() if v.length() > 0.01 else Vector3.BACK) * d + Vector3(0, 0.2, 0)

func _get_to(base: String, place: Dictionary) -> Node3D:
	var n := _live(base)
	if n == null or bool(n.get_meta("mw_disabled", false)):
		await _travel({"key": place.key, "name": place.name, "pos": place.pos}, "")
		await _frames(30)
		n = _live(base)
	return n

func _win() -> bool:
	return main.dialogue_window != null and main.dialogue_window.visible and not dl.actor.is_empty()

## Rozmowa: okno otwarte przez aktywację; items – tematy, odpowiedzi, perswazja.
func _converse(n: Node3D, items: Array, stay := false) -> String:
	var base := String(n.get_meta("mw_base", "")).to_lower()
	if not _win() or String(dl.actor.get("base", "")).to_lower() != base:
		await _close_windows()
		_beside(n)
		await _frames(3)
		if not _win():
			main.activate(n)
		for i in 60:
			if _win():
				break
			await process_frame
	if not _win():
		return "%s nie rozmawia (walka %s, martwy %s)" % [base, main.ai.in_combat(n), main.combat.is_dead(main.combat.fighter_of(n))]
	for it in items:
		if not _win():
			return "%s: rozmowa skończona przed %s" % [base, it]
		if it is String:
			if dl.in_choice:
				return "%s: pytanie bez odpowiedzi %s przed tematem %s" % [base, dl.choices.map(func(c): return c[1]), it]
			if dl.goodbye_flag:
				await _close_windows()
				var e: String = await _converse(n, [], true)
				if not e.is_empty():
					return e
			for again in 8:                                  # inne powitanie (np. o chorobie gracza, losowe) – rozmowa jeszcze raz
				if not dl.available_topics().has(it):
					_seek(it)
				if dl.available_topics().has(it) or dl.in_choice:
					break
				main.dialogue_window.close(true)
				await _frames(10)
				var e2: String = await _converse(n, [], true)
				if not e2.is_empty():
					return e2
			if not dl.available_topics().has(it):
				return "%s: temat %s niedostępny (znany %s, rozmówca go ma %s)" % [base, it, dl._ds().known.has(it), dl.actor_known.has(it)]
			dl.select_topic(it)
		elif it is Array and String(it[0]) == "persuade":
			var k := 0
			while dl.derived_disposition(dl.actor, false) < int(it[1]) and k < 60:
				dl.persuade("admire")
				k += 1
			if dl.derived_disposition(dl.actor, false) < int(it[1]):
				_note("%s: postawa %d zamiast %d" % [base, dl.derived_disposition(dl.actor, false), int(it[1])])
		elif it is Array:                                  # pierwsza zadana odpowiedź z listy (albo brak pytania)
			for w in it.slice(1):
				if dl.choices.any(func(c): return int(c[1]) == int(w)):
					dl.answer(int(w))
					break
		else:
			if not dl.choices.any(func(c): return int(c[1]) == int(it)):
				return "%s: brak odpowiedzi %d (są %s, temat %s)" % [base, int(it), dl.choices.map(func(c): return c[1]), dl.last_topic]
			dl.answer(int(it))
		await process_frame
	await _frames(2)
	if stay:
		return ""
	if _win():
		if dl.in_choice:
			_note("%s: zostało pytanie %s" % [base, dl.choices.map(func(c): return c[1])])
			dl.choices = []
			dl.in_choice = false
		main.dialogue_window.close(true)
	await _frames(20)
	return ""

## Szukanie tematu jak gracz: pytanie o inne tematy (tylko takie, których odpowiedź nie ma skutków).
func _seek(t: String) -> void:
	var asked := {}
	for round in 80:
		var av: Array = dl.available_topics()
		if av.has(t):
			if not asked.is_empty():
				print("QP temat %s znaleziony po %d pytaniach" % [t, asked.size()])
			return
		var next := ""
		for x in av:
			if not asked.has(x):
				var r: Array = dl.search(x, dl.actor, true)
				if not r.is_empty() and String(r[1].get("result", "")).strip_edges().is_empty():
					next = x
					break
		if next.is_empty():
			return
		asked[next] = true
		dl.select_topic(next)

func _hits(n: Node3D) -> int:
	return int(main.combat.health(main.combat.fighter_of(n)))

func _fight(n: Node3D, base: String) -> String:
	main.weapon_drawn = true
	if not main.ai.in_combat(n) and String(n.get_meta("mw_actor", "")) == "npc":
		await _close_windows()                             # prowokacja, żeby nie było morderstwa
		_beside(n)
		main.activate(n)
		await _frames(20)
		var k := 0
		while _win() and k < 40 and not main.ai.in_combat(n):
			dl.persuade("taunt")
			k += 1
			if k % 5 == 0:
				await _close_windows()
				await _frames(5)
				if not main.ai.in_combat(n):
					main.activate(n)
					await _frames(15)
		await _close_windows()
		await _frames(10)
		if not main.ai.in_combat(n):
			_note("%s: prowokacja nieudana, walkę zaczyna gracz" % base)
	var i := 0
	while is_instance_valid(n) and not main.combat.is_dead(main.combat.fighter_of(n)):
		_beside(n, 1.0)
		var to: Vector3 = n.global_position - main.player.global_position
		main.player.rotation.y = atan2(-to.x, -to.z)
		main.combat.melee(main.combat.player_fighter(), main.combat.fighter_of(n), 0, 1.0)
		await _frames(25)
		await _close_windows()
		i += 1
		if i >= 200:
			_aid("SetHealth 0 na %s po %d ciosach (zostało %d)" % [base, i, _hits(n)])
			main.scripts.run_dialogue([["call", null, "sethealth", [["num", 0.0]]]], _who(n))
			await _frames(5)
	print("QP walka %s, ciosów %d" % [base, i])
	for w in 900:                                          # do końca animacji śmierci (OnDeath, licznik zabitych)
		await process_frame
		if int(dl._ds().deaths.get(base, 0)) > 0:
			break
	await _frames(20)
	await _close_windows()
	if main.crime.bounty() > 0:
		_note("grzywna %d po walce z %s" % [main.crime.bounty(), base])
	return ""

func _count(id: String) -> int:
	return main.interaction.inventory.count_of("player", {}, id.to_lower())

func _loot(n: Node3D, item: String) -> String:
	var base := String(n.get_meta("mw_base", ""))
	var had := _count(item)
	var mm = main.menu_mode
	for k in 3:                                             # pierwsza próba może uruchomić pułapkę
		n = _live(base)
		if n == null:
			return "brak %s" % base
		_beside(n)
		await _frames(3)
		main.activate(n)
		await _frames(10)
		if mm.visible and not String(mm.get("cont_sid")).is_empty():
			break
	if String(mm.get("cont_sid")).is_empty() or not mm.visible:
		return "%s się nie otwiera" % base
	main.interaction.move(mm.cont_sid, mm.cont_rec, "player", {}, item.to_lower(), 1)
	mm.close()
	await _frames(10)
	await _close_windows()
	return "" if _count(item) > had else "brak %s w %s" % [item, base]

func _step(a: Array) -> String:
	match String(a[0]):
		"talk", "here":
			var n: Node3D = _live(a[1]) if a[0] == "here" else await _get_to(a[1], a[3])
			if n == null or bool(n.get_meta("mw_disabled", false)):
				return "brak %s (%s)" % [a[1], "ukryty" if n != null else main.interior]
			return await _converse(n, a[2])
		"take":
			var t: Node3D = await _get_to(a[1], a[2])
			await _close_windows()
			if t == null:
				return "brak %s" % a[1]
			var had := _count(a[1])
			for k in 3:
				if t == null or not is_instance_valid(t):
					break
				main.player.global_position = t.global_position + Vector3(0.7, 0.2, 0)
				await _frames(3)
				main.activate(t)
				await _frames(10)
				if main.book_window != null and main.book_window.visible:
					main.book_window.take()
					await _frames(5)
				if _count(a[1]) > had:
					break
			await _frames(5)
			if _count(a[1]) <= had:
				return "%s nie trafił do ekwipunku" % a[1]
			if main.crime.bounty() > 0:
				_note("grzywna %d po zabraniu %s" % [main.crime.bounty(), a[1]])
		"present":                                         # postać sama przeniesiona przez grę do komórki gracza
			var pr := _live(a[1])
			if pr == null or bool(pr.get_meta("mw_disabled", false)):
				return "nie ma tu %s (%s)" % [a[1], main.interior]
			print("QP obecny %s, walczy %s" % [a[1], main.ai.in_combat(pr)])
		"open":
			var c: Node3D = await _get_to(a[1], a[3])
			if c == null:
				return "brak %s" % a[1]
			var lk: Dictionary = main.interaction.snapshot(c)
			if int(lk.get("lock", lk.get("lock_level", 0))) > 0:
				_aid("Unlock na %s" % a[1])
				main.scripts.run_dialogue([["call", null, "unlock", []]], _who(c))
				await _frames(5)
				c = _live(a[1])
			return await _loot(c, a[2])
		"fight":
			var f: Node3D = await _get_to(a[1], a[2])
			if f == null:
				return "brak %s" % a[1]
			return await _fight(f, a[1])
		"loot":
			var l := _live(a[1])
			return "brak ciała %s" % a[1] if l == null else await _loot(l, a[2])
		"follow":                                          # towarzysz przechodzi z graczem jak przez drzwi
			var g: Node3D = _live(a[1])
			if g == null:
				return "brak %s" % a[1]
			await _close_windows()
			_beside(g)
			await _frames(60)
			var inside: bool = String(a[2].key).begins_with("int:")
			var who: Array = main.followers(not inside)
			if who.is_empty():
				return "%s nie idzie za graczem" % a[1]
			var to := Vector3(a[2].pos[0] + 0.9, a[2].pos[1] + 0.1, a[2].pos[2])
			main.teleport_followers(who, String(a[2].key), MWCoords.godot_to_mw(to))
			await _travel({"key": a[2].key, "name": a[2].name, "pos": a[2].pos}, "")
			await _frames(30)
		"rest":
			for i in ceili(float(a[1]) / 24.0):
				await _close_windows()
				if not main.rest_window.open():
					return "nie można czekać"
				main.rest_window.sleeping = false
				main.rest_window.rest(mini(24, int(a[1]) - i * 24))
				for w in 6000:
					await process_frame
					if not main.rest_window.is_resting():
						break
				await _frames(10)
		"aid":
			var st: Dictionary = main.player_stats()
			if a[1] == "character":
				_aid("postać na 10. poziomie, atrybuty i umiejętności 100, zdrowie 500")
				st["level"] = 10
				for i in 8:
					st.attributes[i] = 100
				for i in 27:
					st.skills[i] = 100
				st["health_base"] = 500.0
				st["health"] = 500.0
			else:
				_aid("złoto %d" % int(a[2]))
				main.interaction.inventory.add("player", {}, "gold_001", int(a[2]))
		"wait":
			for i in int(float(a[1]) * 60.0):
				await process_frame
				if i % 20 == 19 and not _win():
					await _close_windows()
		_:
			return await super._step(a)
	return ""

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(60)
	dl = main.dialogue
	await _close_windows()
	Engine.max_fps = 60
	var steps: Array = JSON.parse_string(FileAccess.get_file_as_string(_arg("plan")))
	var i := int(_arg("from", "0"))
	var why := ""
	main.god_mode = true
	print("QP start %d komórka %s dziennik %d rzeczy %d poziom %d" % [i, main.interior, main.state.journal.size(), main.interaction.inventory.contents("player", {}).size(), int(main.player_stats().get("level", 0))])
	while i < steps.size():
		var a: Array = steps[i]
		if a[0] == "save":
			await _close_windows()
			why = main.save_game(_arg("save"))
			i += 1
			break
		var j0: Dictionary = main.state.journal.duplicate()
		why = await _step(a)
		var jd := {}
		for q in main.state.journal:
			if int(main.state.journal[q]) != int(j0.get(q, 0)):
				jd[q] = main.state.journal[q]
		print("QP %d %s %s %s %s" % [i, "ok" if why.is_empty() else "--", a[0], a[1] if a[1] is String else "", jd if why.is_empty() else why])
		if not why.is_empty():
			main.save_game(_arg("save") + ".stop")         # stan sprzed nieudanego kroku i po nim – do szukania przyczyny
			break
		i += 1
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"next": i, "why": why, "aids": aids, "notes": notes, "journal": main.state.journal, "errors": main.scripts.errors,
			"unsupported": main.scripts.unsupported, "done": i >= steps.size() and why.is_empty()}, " "))
	f.close()
	print("QUEST DONE next %d %s błędy %s nieobsługiwane %s" % [i, why, main.scripts.errors, main.scripts.unsupported])
	quit(0 if why.is_empty() else 4)
