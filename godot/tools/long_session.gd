extends SceneTree
## Dłuższa sesja rozgrywki w jednym procesie: wnętrza z rozmowami, podróże pieszo przez granice komórek i pogody, walka,
## czary i zapis/odczyt – w pętli, z obrazem i prawdziwą fizyką, animacjami, AI, skryptami. Każda klatka jest mierzona
## i przypisana do fazy; po odczycie zapisu stan musi być identyczny. Dziennik tylko z id i liczbami (bez treści gry).
## godot --path godot -s res://tools/long_session.gd -- --data=DANE --project=KATALOG --saves=KATALOG --start="Seyda Neen"
##     [--seconds=1500] [--towns=A|B] [--interiors=X|Y] [--out=wynik.json] [--seed=1]
## Kod wyjścia 1: błąd stanu (różnica po odczycie, upadek pod teren, NaN, śmierć mimo leczenia, nieobsłużone skrypty).

const INTERIORS := ["Seyda Neen, Arrille's Tradehouse", "Balmora, Council Club", "Balmora, Guild of Mages", "Vivec, Foreign Quarter Plaza",
	"Ald-ruhn, Ald Skar Inn", "Vivec, Hlaalu Canalworks", "Addamasartus", "Caldera Mine", "Arkngthand, Hall of Centrifuge",
	"Ghostgate, Tower of Dusk Lower Level", "Seyda Neen, Census and Excise Office", "Balmora, Guild of Fighters"]
const TOWNS := ["Seyda Neen", "Balmora", "Pelagiad", "Caldera", "Ald-ruhn", "Suran", "Vivec", "Gnisis"]
const FOES := ["mudcrab", "rat", "nix-hound", "scamp", "alit", "skeleton", "clannfear", "kagouti", "atronach_flame", "dreugh"]

## Błędy silnika z fazą i miejscem, w którym padły (render w osobnym wątku nie podaje stosu skryptu).
class EngineErrors extends Logger:
	var ses
	var seen := {}
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		var k := "%s:%d %s %s" % [file.get_file(), line, function, rationale if rationale != "" else code]
		seen[k] = int(seen.get(k, 0)) + 1
		if int(seen[k]) == 1:
			print("LS_ENGINE %s [%s] %s" % [ses.phase, ses.note, k])

var engine_errors := EngineErrors.new()
var main
var t0 := 0
var last_us := 0
var frames := {}                  # faza → PackedFloat32Array (ms)
var phase := "start"
var errors := []
var stats := {"dialogues": 0, "topics": 0, "fights": 0, "kills": 0, "hits": 0, "casts": 0, "casts_ok": 0, "spells": {}, "saves": 0, "cells": {},
	"interiors": {}, "loads_ms": [], "saves_ms": [], "unstuck": 0}
var mem := []
var slow := []
var note := ""                    # bieżące miejsce / stworzenie / czar
var _acc := {}

func _init() -> void:
	_run.call_deferred()

func _t() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0

func _step() -> void:
	await process_frame
	var now := Time.get_ticks_usec()
	var ms := (now - last_us) / 1000.0
	last_us = now
	if not frames.has(phase):
		frames[phase] = PackedFloat32Array()
	frames[phase].append(ms)
	if ms > 50.0:
		# części klatki z liczników --perf=1 (main._perf_acc: [suma ms, …]) – co zajęło długą klatkę
		var parts := []
		for k in main._perf_acc:
			var d: float = float(main._perf_acc[k][0]) - float(_acc.get(k, 0.0))
			if d > 5.0:
				parts.append("%s %.0f" % [k, d])
		slow.append([snappedf(_t(), 0.1), phase, snappedf(ms, 0.1), note, parts])
	_acc.clear()
	for k in main._perf_acc:
		_acc[k] = main._perf_acc[k][0]
	if main.player != null:
		var p: Vector3 = main.player.global_position
		if not p.is_finite():
			_err("pozycja gracza nie jest liczbą")
		if String(main.interior).is_empty():
			stats.cells[str(MWCoords.cell_of(p))] = true

func _wait(s: float) -> void:
	var e := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < e:
		await _step()
		_windows()

func _err(m: String) -> void:
	if errors.size() < 100 and not m in errors:
		errors.append(m)
		print("LS_ERR %.1f %s: %s" % [_t(), phase, m])

## Okna otwierane przez skrypty (MessageBox, książki) – jak gracz: pierwszy przycisk, zamknięcie.
func _windows() -> void:
	if main.msgbox != null and is_instance_valid(main.msgbox) and main.msgbox.visible:
		main.press_message_button(0)
	if main.book_window != null and main.book_window.visible:
		main.book_window.close()

func _heal() -> void:
	main.console.execute("player->SetHealth 400")
	main.console.execute("player->SetFatigue 400")
	main.console.execute("player->SetMagicka 400")

func _actors(alive := true) -> Array:
	return main.ai.actor_nodes().filter(func(n): return n != main.player and is_instance_valid(n) and (not alive or not main.combat.is_dead(main.combat.fighter_of(n))))

func _face(target: Vector3) -> void:
	var to: Vector3 = target - main.player.global_position
	main.player.rotation.y = atan2(-to.x, -to.z)

func _dialogue(n: Node3D) -> void:
	main.player.global_position = n.global_position + Vector3(sin(n.rotation.y), 0.15, cos(n.rotation.y)) * -1.2
	_face(n.global_position)
	await _wait(0.3)
	if not main.open_dialogue(n):
		return
	stats.dialogues += 1
	await _wait(0.5)
	var dl = main.dialogue
	for tp in (dl.available_topics() as Array).slice(0, 6):
		if main.dialogue_window == null or not main.dialogue_window.visible:
			break
		dl.select_topic(String(tp))
		stats.topics += 1
		if main.dialogue_window.has_method("refresh"):
			main.dialogue_window.refresh()
		await _wait(0.25)
		var guard := 0
		while dl.in_choice and not dl.choices.is_empty() and guard < 5:
			guard += 1
			dl.answer(int(dl.choices[0][1]))
			await _wait(0.1)
	if main.dialogue_window != null and main.dialogue_window.visible:
		main.dialogue_window.close(true)
	await _wait(0.2)

func _walk(seconds: float, turn := 0.25) -> void:
	Input.action_press("move_forward")
	var e := Time.get_ticks_msec() + int(seconds * 1000.0)
	var mark: Vector3 = main.player.global_position
	var mt := _t()
	var dir := turn
	while Time.get_ticks_msec() < e:
		await _step()
		_windows()
		main.player.rotation.y += dir * root.get_process_delta_time()
		if _t() - mt > 1.5:
			if main.player.global_position.distance_to(mark) < 0.7 and not paused:
				main.player.rotation.y += 1.9          # przeszkoda – inny kierunek
				stats.unstuck += 1
			mark = main.player.global_position
			mt = _t()
	Input.action_release("move_forward")
	if String(main.interior).is_empty():
		var h: float = main.terrain_height_at(main.player.global_position)
		if main.player.global_position.y < h - 1.5:
			_err("gracz pod terenem %s (%.1f < %.1f)" % [main.player.global_position.round(), main.player.global_position.y, h])

func _interior(name: String) -> void:
	phase = "wnętrze"
	note = name
	var tr = main.find_interior_position(name)
	if tr == null:
		_err("brak wnętrza " + name)
		return
	var key := "int:" + name.to_lower()
	main.travel({"cell_key": key, "cell_name": String(main.db.find_cell(key).get("name", name)), "transform": tr})
	stats.interiors[name] = true
	phase = "wejście"
	await _step()
	phase = "wnętrze"
	await _wait(1.0)
	await _walk(8.0, 0.6)
	phase = "dialog"
	var npcs := _actors().filter(func(n): return String(n.get_meta("mw_actor", "")) == "npc" and not main.ai.in_combat(n))
	npcs.shuffle()
	for n in npcs.slice(0, 2):
		if is_instance_valid(n):
			await _dialogue(n)

func _town(name: String) -> void:
	phase = "wejście"
	note = name
	main.travel({"cell_key": "", "cell_name": "", "transform": main._named_start(name)})
	await _step()
	phase = "podróż"
	if main.envr != null and main.envr.get("wm") != null:
		main.envr.wm.add_transition(randi() % 8)
	await _walk(35.0, 0.04)

func _fight() -> void:
	phase = "walka"
	var foe: String = FOES[stats.fights % FOES.size()]
	stats.fights += 1
	var before := {}
	for n in _actors():
		before[n.get_instance_id()] = true
	note = foe
	main.console.execute("player->PlaceAtPC \"%s\" 2 200 0" % foe)
	await _wait(1.0)
	var foes := _actors().filter(func(n): return not before.has(n.get_instance_id()) and String(n.get_meta("mw_base", "")).to_lower() == foe)
	if foes.is_empty():
		_err("PlaceAtPC %s: brak aktora" % foe)
		return
	main.magic_ready = false
	main.weapon_drawn = true
	for n in foes:
		main.ai.start_combat(n, main.player)
	var e := _t() + 25.0
	while _t() < e:
		foes = foes.filter(func(n): return is_instance_valid(n) and not main.combat.is_dead(main.combat.fighter_of(n)))
		if foes.is_empty():
			break
		var f: Node3D = foes[0]
		if f.global_position.distance_to(main.player.global_position) > 2.2:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		_face(f.global_position)
		var h0: float = main.combat.health(main.combat.fighter_of(f))
		main.lua_player_use(true)
		await _wait(0.45)
		main.lua_player_use(false)
		await _wait(0.35)
		if is_instance_valid(f) and main.combat.health(main.combat.fighter_of(f)) < h0:
			stats.hits += 1
		if main.combat.health(main.combat.player_fighter()) < 150.0:
			_heal()
	Input.action_release("move_forward")
	var left := 0
	for n in foes:
		if is_instance_valid(n) and not main.combat.is_dead(main.combat.fighter_of(n)):
			left += 1
			main.combat.set_health(main.combat.fighter_of(n), 0.0)      # niedobity – nie ciągnie się przez kolejne fazy
	stats.kills += maxi(0, 2 - left)

var _spells := []
func _magic() -> void:
	phase = "magia"
	if _spells.is_empty():
		var seen := {}
		for id in _spell_ids():
			var r: Dictionary = main.builder.actors.record("spell", id)
			var ef: Array = r.get("effects", [])
			if ef.is_empty() or int(r.get("type", r.get("spell_type", 0))) != 0 or seen.has(int(ef[0].get("effect", -1))):
				continue
			seen[int(ef[0].get("effect", -1))] = true
			_spells.append(id)
		if _spells.is_empty():
			_err("brak czarów w bazie")
			return
	main.weapon_drawn = false
	main.magic_ready = true
	await _wait(1.2)
	for i in 6:
		var id: String = _spells[(stats.casts) % _spells.size()]
		note = id
		main.magic.add_spell(main.combat.player_fighter(), id)
		main.select_magic("spell", id)
		_heal()
		var m0 := float(main.player_stats().get("magicka", 0.0))
		main.lua_player_use(true)
		await _wait(1.6)
		main.lua_player_use(false)
		stats.casts += 1
		stats.spells[id] = true
		if float(main.player_stats().get("magicka", 0.0)) < m0 - 0.5:
			stats.casts_ok += 1
		await _wait(0.3)
	main.magic_ready = false
	main.console.execute("player->RemoveEffects 10")       # lewitacja / przyzwania nie zostają na podróż
	main.console.execute("player->RemoveEffects 9")

func _spell_ids() -> Array:
	main.builder.actors.record("spell", "")               # wczytanie pliku rekordów
	var d = main.builder.actors._records.get("spell", {})
	var ids: Array = d.keys() if d is Dictionary else []
	ids.sort()
	return ids

func _snap() -> Dictionary:
	var inv := []
	for e in main.interaction.inventory.contents("player", {}):
		inv.append([String(e.id), int(e.count)])
	inv.sort()
	var dead := []
	for sid in main.state.actors:
		if bool((main.state.actors[sid] as Dictionary).get("dead", false)):
			dead.append(sid)
	dead.sort()
	var pf: Dictionary = main.combat.player_fighter()
	return {"cell": String(main.interior), "pos": main.ai.mw_pos(main.player).round(), "health": roundf(main.combat.health(pf)), "inv": inv,
		"journal": main.state.journal.duplicate(true), "dead": dead, "globals": main.state.globals.size(), "spells": (main.player_stats().get("spells", []) as Array).duplicate(),
		"day": int(main.state.globals.get("dayspassed", 0)), "topics": (main.dialogue.known_topics as Dictionary).size() if main.dialogue.get("known_topics") is Dictionary else -1}

func _saveload() -> void:
	phase = "zapis"
	var path: String = str(main.arg("saves", "user://ls")).path_join("ls_%d.mwsave" % (stats.saves % 3))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var a := _snap()
	var t := Time.get_ticks_usec()
	var er: String = main.save_game(path)
	stats.saves_ms.append(snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1))
	if er != "":
		_err("zapis: " + er)
		return
	await _wait(1.0)
	phase = "odczyt"
	t = Time.get_ticks_usec()
	var w: Array = main.load_game(path)
	stats.loads_ms.append(snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1))
	for x in w:
		_err("odczyt: " + String(x))
	var b := _snap()
	for k in a:
		if k == "pos":
			if (a.pos as Vector3).distance_to(b.pos) > 8.0:
				_err("po odczycie inna pozycja: %s → %s" % [a.pos, b.pos])
		elif JSON.stringify(a[k]) != JSON.stringify(b[k]):
			_err("po odczycie inne „%s”: %s → %s" % [k, JSON.stringify(a[k]).left(160), JSON.stringify(b[k]).left(160)])
	stats.saves += 1
	await _wait(1.0)

func _mem() -> void:
	mem.append({"t": snappedf(_t(), 1), "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))})
	print("LS_MEM ", JSON.stringify(mem[-1]))

func _run() -> void:
	seed(int("0" + _arg("seed", "1")))
	engine_errors.ses = self
	OS.add_logger(engine_errors)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 120:
		await process_frame
	t0 = Time.get_ticks_msec()
	last_us = Time.get_ticks_usec()
	var secs := float(_arg("seconds", "1500"))
	# --towns=A|B, --interiors=X|Y: inne miejsca (np. Tamriel Rebuilt)
	var towns: Array = TOWNS if _arg("towns").is_empty() else Array(_arg("towns").split("|"))
	var inns: Array = INTERIORS if _arg("interiors").is_empty() else Array(_arg("interiors").split("|"))
	for c in ["player->SetHealth 400", "player->SetFatigue 400", "player->SetMagicka 400", "player->SetSpeed 100", "player->SetAthletics 100",
			"player->SetLongBlade 100", "player->SetStrength 100", "player->SetWillpower 100", "player->AddItem \"iron longsword\" 1", "player->Equip \"iron longsword\"",
			"player->SetDestruction 100", "player->SetAlteration 100", "player->SetIllusion 100", "player->SetConjuration 100",
			"player->SetMysticism 100", "player->SetRestoration 100"]:
		main.console.execute(c)
	var i := 0
	# --casts=OD:ILE: tylko czary o tych numerach (odtworzenie błędu)
	if not _arg("casts").is_empty():
		stats.casts = int(_arg("casts").get_slice(":", 0))
		await _town(towns[0])
		while stats.casts < int(_arg("casts").get_slice(":", 0)) + int(_arg("casts").get_slice(":", 1)):
			await _magic()
			await _saveload()
		secs = 0.0
	while _t() < secs:
		print("LS_LOOP %d t=%.0f" % [i, _t()])
		await _interior(inns[i % inns.size()])
		await _town(towns[i % towns.size()])
		await _fight()
		await _magic()
		await _saveload()
		_heal()
		_mem()
		i += 1
	var rep: Dictionary = main.scripts.report()
	if not (rep.get("unsupported", {}) as Dictionary).is_empty():
		_err("nieobsłużone funkcje skryptów: " + JSON.stringify(rep.unsupported).left(300))
	var tab := {}
	for k in frames:
		var s: Array = Array(frames[k])
		s.sort()
		tab[k] = {"n": s.size(), "śr": snappedf(s.reduce(func(a, b): return a + b, 0.0) / s.size(), 0.1), "med": snappedf(s[s.size() / 2], 0.1),
			"p95": snappedf(s[int(s.size() * 0.95)], 0.1), "p99": snappedf(s[int(s.size() * 0.99)], 0.1), "maks": snappedf(s[-1], 0.1),
			">50": s.filter(func(x): return x > 50.0).size(), ">100": s.filter(func(x): return x > 100.0).size()}
	stats.spells = stats.spells.size()
	stats.cells = stats.cells.size()
	stats.interiors = stats.interiors.size()
	for k in engine_errors.seen:
		_err("błąd silnika ×%d: %s" % [engine_errors.seen[k], k])
	var out := {"loops": i, "seconds": snappedf(_t(), 1), "stats": stats, "frames": tab, "mem": mem, "slow": slow, "errors": errors, "script_errors": rep.get("errors")}
	for k in tab:
		print("LS_FRAMES ", k, " ", JSON.stringify(tab[k]))
	print("LS_STATS ", JSON.stringify(stats))
	print("RESULT ", JSON.stringify({"loops": i, "errors": errors, "script_errors": rep.get("errors")}))
	if not _arg("out").is_empty():
		var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
		f.store_string(JSON.stringify(out, " "))
		f.close()
	quit(0 if errors.is_empty() else 1)

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def
