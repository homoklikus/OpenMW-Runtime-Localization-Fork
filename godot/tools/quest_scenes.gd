extends "res://tools/quest_scripts.gd"
## Sprawdzenie zadań, część 3: krótkie scenariusze dla skryptów, w których wpis w dzienniku wymaga kilku kroków po kolei
## (eskorta do miejsca, dźwignie, upływ dni, zabicie kilku postaci). Plan: tools/quest_scenes.py – lista kroków z identyfikatorami.
## godot --headless --path godot -s res://tools/quest_scenes.gd -- --data=DANE --scripts=1 --plan=sceny.json --out=wynik.json

func _obj(b: String) -> Node3D:
	return _node("", b.to_lower())

func _step(a: Array) -> String:
	match String(a[0]):
		"journal": main.state.journal[a[1]] = int(a[2])
		"go":
			await _travel({"key": a[1].key, "name": a[1].name, "pos": a[1].pos}, "")
			await _close_windows()
			await _frames(30)
		"cmd": main.console.execute(String(a[1]))
		"start": main.scripts.start(String(a[1]))
		"wait":
			var n := int(float(a[1]) * 60.0)
			for i in n:
				await process_frame
				if i % 20 == 19:
					await _close_windows()
		"days":
			for i in int(a[1]):
				main.scripts.calendar_add_days(1)
				main.envr.day += 1
				await _frames(10)
		"kill", "activate", "near", "bring", "equip":
			if a[0] == "equip":
				main.equip_item(String(a[1]))
				await _frames(10)
				return ""
			var n: Node3D = _obj(a[1])
			if n == null:
				return "brak %s" % a[1]
			if a[0] == "kill":
				main.scripts.run_dialogue([["call", null, "sethealth", [["num", 0.0]]]], _who(n))
			elif a[0] == "activate":
				main.activate(n)
			elif a[0] == "near":
				main.player.global_position = n.global_position + Vector3(float(a[2]) / MWCoords.UNITS_PER_METER, 0.3, 0)
			else:
				var t: Node3D = _obj(a[2])
				if t == null:
					return "brak %s" % a[2]
				n.global_position = t.global_position + Vector3(1.0, 0.1, 0)
			await _frames(20)
		"hit":                                              # ciosy tym, co gracz ma w ręce
			for i in int(a[2]):
				var hn: Node3D = _obj(a[1])
				if hn == null:
					return "brak %s" % a[1]
				main.player.global_position = hn.global_position + Vector3(1.2, 0.1, 0)
				main.combat.melee(main.combat.player_fighter(), main.combat.fighter_of(hn), 0, 1.0, 0)
				for k in 100:
					await process_frame
		"global":
			if main.scripts.get_global(String(a[1])) != float(a[2]):
				return "%s = %s zamiast %s" % [a[1], main.scripts.get_global(String(a[1])), a[2]]
		"lead":                                             # postać idzie z graczem do innej komórki (PositionCell jak teleport towarzysza)
			var c: Dictionary = a[2]
			var p := MWCoords.godot_to_mw(Vector3(c.pos[0] + 0.9, c.pos[1] + 0.1, c.pos[2] + 0.9))
			main.console.execute("\"%s\"->PositionCell %f %f %f 0 \"%s\"" % [a[1], p.x, p.y, p.z, String(c.name) if String(c.key).begins_with("int:") else "Seyda Neen"])
			await _frames(3)
			await _travel(c, "")
			await _frames(30)
		"shadow":                                           # śledzenie z odległości
			for i in int(a[3]):
				var n2: Node3D = _obj(a[1])
				if n2 == null:
					return "zniknął %s" % a[1]
				if i % 2 == 0:
					main.player.global_position = n2.global_position + n2.global_transform.basis.z.normalized() * float(a[2]) / MWCoords.UNITS_PER_METER + Vector3(0, 0.5, 0)
				for k in 30:
					await process_frame
				await _close_windows()
				if int(main.state.journal.get(a[4], 0)) >= int(a[5]):
					return ""
		"locals":
			var ln: Node3D = _obj(a[1])
			print("QL %s %s film %s menu %s mowa %s ukryty %s odl %s" % [a[1], main.scripts._locals(String(ln.get_meta("mw_sid", ""))) if ln != null else null, main.video.playing if main.get("video") != null else null,
					main.script_host.menu_mode(), main.audio.say_active(String(ln.get_meta("mw_sid", ""))) if ln != null else false, main.script_host._node(_who(ln)).get_meta("mw_disabled", false) if ln != null else null,
					main.player.global_position.distance_to(ln.global_position) * MWCoords.UNITS_PER_METER if ln != null else -1])
		"expect":
			if int(main.state.journal.get(a[1], 0)) < int(a[2]):
				return "%s = %d zamiast %d" % [a[1], int(main.state.journal.get(a[1], 0)), int(a[2])]
	return ""

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	await _close_windows()
	Engine.max_fps = 60
	main.player_stats()["health_base"] = 5000.0
	main.player_stats()["health"] = 5000.0
	_save_state()
	var only := _arg("only")
	for s in JSON.parse_string(FileAccess.get_file_as_string(_arg("plan"))):
		if not only.is_empty() and not String(s.name) in only.split(","):
			continue
		await _close_windows()
		_restore()
		main.god_mode = true
		var why := ""
		var at := 0
		for a in s.steps:
			why = await _step(a)
			if not why.is_empty():
				break
			at += 1
		results.append({"name": s.name, "ok": why.is_empty(), "why": why, "at": at})
		print("QM %s %s %s (krok %d)" % ["ok" if why.is_empty() else "--", s.name, why, at])
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify(results, " "))
	f.close()
	print("QUEST DONE scen %d ok %d błędy %s nieobsługiwane %s" % [results.size(), results.filter(func(x): return x.ok).size(), main.scripts.errors, main.scripts.unsupported])
	quit(0)
