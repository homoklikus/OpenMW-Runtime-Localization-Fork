extends SceneTree
## Zgodność zapisów gry między wersjami portu (stabilizacja względem OpenMW 0.52).
##   --make=PLIK [--start=…]   : świat z bogatym stanem (ekwipunek, śmierć NPC, zaklęcia czasowe, dziennik, rzeczy odłożone
##                               i usunięte, zamki, mikstura własna, pogoda) → zapis; działa też na starszym kodzie portu
##   --check=PLIK --out=PLIK2  : wczytanie, zapis bez upływu czasu gry, porównanie pól PLIK → PLIK2, wczytanie PLIK2
## Wynik: MWGODOT_SAVECOMPAT {…}; oryginalny plik jest tylko czytany.

const GameState = preload("res://scripts/mw/mw_game_state.gd")
## Pola zależne od chwili zapisu albo liczone od nowa przy wczytaniu.
const VOLATILE := ["header/created", "header/created_unix", "header/time_played", "header/screenshot", "header/description",
	"header/profile", "header/content_files", "version"]
var main

func arg(n: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _norm(v):
	return JSON.parse_string(JSON.stringify(v))

func _diff(a, b, path: String, out: Array) -> void:
	if path in VOLATILE:
		return
	if a is Dictionary and b is Dictionary:
		for k in a:
			if b.has(k):
				_diff(a[k], b[k], path + "/" + String(k) if path != "" else String(k), out)
			else:
				out.append(["brak", path + "/" + String(k), str(a[k]).left(80)])
		for k in b:
			if not a.has(k):
				out.append(["nowe", path + "/" + String(k), str(b[k]).left(80)])
	elif a is Array and b is Array:
		if a.size() != b.size():
			out.append(["długość", path, "%d → %d" % [a.size(), b.size()]])
		for i in mini(a.size(), b.size()):
			_diff(a[i], b[i], "%s/%d" % [path, i], out)
	elif (a is float or a is int) and (b is float or b is int):
		if absf(float(a) - float(b)) > 0.002 * maxf(1.0, absf(float(a))):
			out.append(["wartość", path, "%s → %s" % [a, b]])
	elif typeof(a) != typeof(b) or a != b:
		out.append(["wartość", path, "%s → %s" % [str(a).left(60), str(b).left(60)]])

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(60)
	var r := {}
	if arg("make") != "":
		r = await _make(arg("make"))
	else:
		r = await _check(arg("check"), arg("out"))
	print("MWGODOT_SAVECOMPAT ", JSON.stringify(r))
	quit(0)

func _npcs() -> Array:
	var out := []
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if n is Node3D and n.has_meta("mw_actor") and not main.combat.is_dead(main.combat.fighter_of(n)):
				out.append(n)
	return out

func _make(path: String) -> Dictionary:
	var st = main.state
	var inv = main.interaction.inventory
	st.player["character"] = main.character.build(main.default_choice())
	for it in [["gold_001", 1234], ["iron dagger", 2], ["p_restore_health_s", 3], ["ingred_bread_01", 5], ["misc_soulgem_grand", 1], ["iron arrow", 50]]:
		inv.add("player", {}, it[0], it[1])
	st.player.character["skills"][5] = 77.0
	st.player.character["bounty"] = 40
	st.player.character["reputation"] = 3
	st.journal["a1_1_findspymaster"] = 1
	var ns := _npcs()
	var me: Dictionary = main.combat.player_fighter()
	var done := {"npcs": ns.size()}
	if ns.size() > 2:
		var f0: Dictionary = main.combat.fighter_of(ns[0])
		main.combat.on_hit(f0, me, {"health": 9999.0}, true, false, {"type": 0, "strength": 1.0, "source": "melee"})
		done["zabity"] = f0.sid
		var f1: Dictionary = main.combat.fighter_of(ns[1])
		var sp: Dictionary = main.builder.actors.record("spell", "fortify health")
		if sp.is_empty():
			sp = main.builder.actors.record("spell", "hearth heal")
		if not sp.is_empty():
			main.magic.inflict(f1, me, {"id": String(sp.get("id", "")), "name": "x", "kind": "spell"}, sp.get("effects", []), sp)
			main.magic.inflict(me, me, {"id": String(sp.get("id", "")), "name": "x", "kind": "spell"}, sp.get("effects", []), sp)
			done["zaklęcie"] = String(sp.get("id", ""))
		main.combat.on_hit(main.combat.fighter_of(ns[2]), me, {"health": 3.0}, true, false, {"type": 0, "strength": 0.1, "source": "melee"})
	var cell: String = main.loaded.keys()[0]
	st.add_dynamic("iron dagger", cell, main.player.global_position + Vector3(1, 0, 0), Vector3.ZERO, 1)
	st.globals["gamehour"] = 14.0
	await _frames(40)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	done["błąd"] = main.save_game(path)
	return done

func _state() -> Dictionary:
	var c: Dictionary = main.character.derived(main.player_stats())
	return _norm({"attributes": c.attributes, "skills": c.skills, "health": c.health, "cells": main.loaded.keys().size(), "interior": main.interior})

func _check(path: String, out: String) -> Dictionary:
	paused = true                     # czas gry, AI i skrypty stoją: różnice pochodzą tylko z formatu zapisu
	var src: Dictionary = GameState.read_file(path)
	var warn: Array = main.load_game(path)
	var s1 := _state()
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var err: String = main.save_game(out)
	var dst: Dictionary = GameState.read_file(out)
	var d := []
	_diff(src, dst, "", d)
	var warn2: Array = main.load_game(out)
	var s2 := _state()
	var dd := []
	_diff(s1, s2, "", dd)
	var err2: String = main.save_game(out + "2")
	var d2 := []
	_diff(dst, GameState.read_file(out + "2"), "", d2)
	# gra działa dalej po wczytaniu
	paused = false
	await _frames(240)
	var sum := {}
	for x in d:
		var k := String(x[0]) + " " + "/".join(PackedStringArray(String(x[1]).split("/").slice(0, 3)))
		sum[k] = int(sum.get(k, 0)) + 1
	return {"plik": path.get_file(), "wersja": src.get("version"), "ostrzeżenia": warn, "błąd": err + err2, "ostrzeżenia2": warn2, "stan_po_2": dd,
		"różnice": d.size(), "rodzaje": sum, "przykłady": d.slice(0, 25), "drugi_cykl": d2.size(), "drugi_przykłady": d2.slice(0, 10), "aktorzy": _npcs().size()}
