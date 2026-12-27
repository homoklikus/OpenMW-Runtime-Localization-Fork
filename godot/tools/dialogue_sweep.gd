extends SceneTree
## Etap 12 (pkt 7): przegląd rozmów w podanych miejscach – z każdym rozmówcą powitanie, wszystkie tematy (także odkryte
## w trakcie) i pytania do końca; wynik (id odpowiedzi, wpisy dziennika, przedmioty, frakcje) porównywany między
## przebiegiem z Lua i bez niego
## (tools/dialogue_sweep_diff.py; --ai=0 – rozmówcy stoją, ten sam stan w obu). Dziennik tylko z id i liczbami, bez treści gry.
## godot --headless --path godot -s res://tools/dialogue_sweep.gd -- --data=DANE --scripts=1 --ai=0 --lua=1|0
##     --places="Balmora, Council Club|ext:Balmora|…" --out=wynik.json [--answer=first|last] [--limit=60]

var main
var out := {"places": {}, "errors": []}
var sent := 0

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

func _history_ids(dl, seen: int) -> Array:
	return (dl.history as Array).slice(seen).map(func(h): return String(h.kind) + ":" + String(h.text).md5_text().left(8))

## Losowość jednakowa w obu przebiegach: generator i zmienna Random100 (skrypt „Main” losuje ją co klatkę).
func _fix_random(key: String) -> void:
	seed(key.hash())
	main.scripts.set_global("random100", float(absi(key.hash()) % 100))

func _talk(n: Node3D, pick_last: bool) -> Dictionary:
	var dl = main.dialogue
	var r := {"base": String(n.get_meta("mw_base", "")).to_lower(), "steps": []}
	_fix_random(String(n.get_meta("mw_sid", "")))
	if not main.open_dialogue(n):
		r["greeting"] = false
		return r
	await process_frame
	r["greeting"] = String(dl.last_topic) + "/" + str(_history_ids(dl, 0))
	var done := {}
	var guard := 0
	while guard < 120 and main.dialogue_window.visible and not dl.goodbye_flag:
		guard += 1
		var n0: int = dl.history.size()
		var act := ""
		_fix_random("%s|%d" % [n.get_meta("mw_sid", ""), guard])
		if dl.in_choice and not dl.choices.is_empty():
			var c: Array = dl.choices.back() if pick_last else dl.choices[0]
			act = "=%d" % int(c[1])
			dl.answer(int(c[1]))
		else:
			var next := ""
			for t in dl.available_topics():
				if not done.has(t):
					next = t
					break
			if next.is_empty():
				break
			done[next] = true
			act = next
			dl.select_topic(next)
		main.dialogue_window.refresh()
		await process_frame
		(r.steps as Array).append(act + " " + str(_history_ids(dl, n0)))
	r["goodbye"] = dl.goodbye_flag
	r["disposition"] = dl.derived_disposition(dl.make_actor(n)) if is_instance_valid(n) else -1
	if main.dialogue_window.visible:
		main.dialogue_window.close(true)
	await _close_windows()
	return r

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	await _close_windows()
	main.console.execute("player->AddItem gold_001 20000")
	main.console.execute("player->SetHealth 9000")
	var last := _arg("answer", "first") == "last"
	for p in _arg("places").split("|", false):
		var key := ""
		if p.begins_with("ext:"):
			main.console.execute("coc \"%s\"" % p.substr(4))
		else:
			main.console.execute("coc \"%s\"" % p)
		await create_timer(float(_arg("settle", "4"))).timeout
		await _close_windows()
		var nodes: Array = main.ai.actor_nodes().filter(func(n): return n != main.player and is_instance_valid(n) and not main.combat.is_dead(main.combat.fighter_of(n)) and (n as Node3D).visible)
		nodes.sort_custom(func(a, b): return String(a.get_meta("mw_sid", "")) < String(b.get_meta("mw_sid", "")))
		var res := {}
		for n in nodes.slice(0, int(_arg("limit", "60"))):
			if is_instance_valid(n) and n.is_inside_tree():
				res[String(n.get_meta("mw_sid", ""))] = await _talk(n, last)
		out.places[p] = res
		print("SWEEP %s %d" % [p, res.size()])
	var st = main.state
	out["journal"] = st.journal
	out["quests"] = (st.dialogue.get("quests", {}) as Dictionary).keys()
	out["known"] = (st.dialogue.get("known", {}) as Dictionary).keys()
	out["factions"] = main.dialogue.player_factions()
	var inv := {}
	for e in st.inventories.get("player", []):
		inv[String(e.id)] = int(inv.get(String(e.id), 0)) + int(e.count)
	out["inventory"] = inv
	out["script_errors"] = main.scripts.errors
	out["lua"] = main.lua_host != null and main.lua_host.enabled
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("SWEEP DONE lua=%s" % out.lua)
	quit(0)
