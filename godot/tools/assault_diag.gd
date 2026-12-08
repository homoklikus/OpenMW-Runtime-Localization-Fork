extends SceneTree
## Diagnostyka napaści przy strażniku (etap 10, P2 „strażnik nie zaczął rozmowy”): ten sam przebieg co krok
## „napaść przy strażniku” scenariusza etapu 8 (gracz przed ofiarą, strażnik 6 m od gracza, napaść z rzutem 99),
## poprzedzony --wander s zwykłej gry. Co 0,1 s: pakiety AI strażnika i ofiary (typ, cel), ścieżka, odległość,
## linia wzroku w obie strony, zasięg przetwarzania, walka, okno rozmowy, grzywna, stan gry, czas gry i klatka.
## Zdarzenia: zgłoszenie (report), zmiany stosu pakietów, otwarcie rozmowy. Wynik: --out (JSON).
## godot --path godot -s res://tools/assault_diag.gd -- --data=DANE --pos=x,y,z --scripts=0 --out=wynik.json
##     [--wander=30] [--seconds=25]   (albo przez tools/probe_runner.tscn)

var main
var events := []
var samples := []
var t0 := 0

func _init() -> void:
	_run.call_deferred()

func _arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
	return d

func _seconds(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(s * 1000.0):
		await process_frame

func _base(n: Node) -> String:
	return String(n.get_meta("mw_base", "")).to_lower()

func _class(n: Node) -> String:
	return String(main.builder.actors.record("npc", _base(n)).get("class", "")).to_lower()

func _pk(n: Node) -> Array:
	return (main.ai.ai_state(n).packages as Array).map(func(p): return "%s:%s" % [String(p.get("type", "")), String(p.get("target", ""))])

func _ev(kind: String, data := {}) -> void:
	data["t"] = (Time.get_ticks_msec() - t0) / 1000.0
	data["frame"] = Engine.get_process_frames()
	data["kind"] = kind
	events.append(data)

## Strażnik 6 m od gracza na tym samym poziomie: kierunek poziomy (od strażnika), wysokość z promienia w dół;
## kierunek obracany co 45°, aż podłoże jest w ±1 m wysokości gracza. Wcześniej strażnik był przenoszony po linii
## 3D od swojej pozycji – z dolnego terenu trafiał pod pomost Seyda Neen (w wodzie), skąd nie mógł dojść do gracza.
func _place_guard(main, guard: Node3D) -> void:
	var pp: Vector3 = main.player.global_position
	var d0: Vector3 = guard.global_position - pp
	d0.y = 0.0
	d0 = d0.normalized() if d0.length() > 0.01 else Vector3.FORWARD
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	for k in 8:
		var dir := d0.rotated(Vector3.UP, k * PI / 4.0)
		var top := pp + dir * 6.0 + Vector3(0, 3.0, 0)
		var q := PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 8.0, 0))
		q.collision_mask = MWCoords.MASK_WORLD
		q.exclude = [main.player.get_rid(), guard.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(hit.position.y - (pp.y - 0.3)) < 1.0:
			guard.global_position = hit.position + Vector3(0, 0.1, 0)
			return
	guard.global_position = pp + d0 * 6.0

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 15:
		await process_frame
	var ai = main.ai
	var cr = main.crime
	var st: Dictionary = main.player_stats()
	st.health_base = 2000.0
	st.health = 2000.0
	t0 = Time.get_ticks_msec()
	await _seconds(float(_arg("wander", "30")))       # jak krok „ruch NPC wg pakietów” scenariusza etapu 8
	var guard: Node3D = null
	var victim: Node3D = null
	for n in ai.actor_nodes():
		if String(n.get_meta("mw_actor", "")) == "npc" and _class(n) == "guard" and guard == null:
			guard = n
	if guard != null:
		for n in ai.actor_nodes():
			if String(n.get_meta("mw_actor", "")) == "npc" and n != guard and _class(n) != "guard":
				if victim == null or ai.mw_pos(n).distance_to(ai.mw_pos(guard)) < ai.mw_pos(victim).distance_to(ai.mw_pos(guard)):
					victim = n
	if guard == null or victim == null:
		_finish({"error": "brak strażnika albo ofiary"})
		return
	# jak scenariusz etapu 8: gracz 100 j. przed ofiarą, strażnik 6 m od gracza, przodem do niego
	var dir: Vector3 = -Vector3(sin(victim.rotation.y), 0, cos(victim.rotation.y))
	main.player.global_position = victim.global_position + dir * (100.0 / MWCoords.UNITS_PER_METER) + Vector3(0, 0.3, 0)
	_place_guard(main, guard)
	var d: Vector3 = main.player.global_position - guard.global_position
	guard.rotation.y = atan2(-d.x, -d.z)
	for i in 5:
		await process_frame
	_ev("setup", {"guard": _base(guard), "victim": _base(victim), "guard_pos": main.ai.mw_pos(guard), "player_pos": main.ai.mw_pos(main.player),
		"guard_pk": _pk(guard), "victim_pk": _pk(victim), "processing_range": ai.processing_range()})
	cr.test_roll = 99
	var b0: int = cr.bounty()
	cr.on_assault(victim)
	cr.test_roll = -1
	_ev("assault", {"bounty_before": b0, "bounty": cr.bounty(), "guard_pk": _pk(guard), "victim_pk": _pk(victim),
		"guard_alarmed": bool(main.combat._actor_state(main.combat.fighter_of(guard)).get("alarmed", false))})
	var last_g := _pk(guard)
	var last_v := _pk(victim)
	var talk := -1.0
	var ts := Time.get_ticks_msec()
	var next_sample := 0.0
	var secs := float(_arg("seconds", "25"))
	while (Time.get_ticks_msec() - ts) / 1000.0 < secs:
		await process_frame
		var t := (Time.get_ticks_msec() - ts) / 1000.0
		var g := _pk(guard)
		var v := _pk(victim)
		if g != last_g:
			_ev("guard_packages", {"from": last_g, "to": g, "d": ai.mw_pos(guard).distance_to(ai.mw_pos(main.player)),
				"dialogue": main.dialogue_window != null and main.dialogue_window.visible})
			last_g = g
		if v != last_v:
			_ev("victim_packages", {"from": last_v, "to": v})
			last_v = v
		var dlg: bool = main.dialogue_window != null and main.dialogue_window.visible
		if dlg and talk < 0.0:
			talk = t
			_ev("dialogue", {"with": _base(main.dialogue.actor.get("node")) if main.dialogue.actor.get("node") is Node else ""})
		if t >= next_sample:
			next_sample = t + 0.1
			var rt: Dictionary = ai._rt(guard)
			samples.append({"t": snappedf(t, 0.01), "frame": Engine.get_process_frames(), "hour": snappedf(float(main.envr.game_hour), 0.0001),
				"d": snappedf(ai.mw_pos(guard).distance_to(ai.mw_pos(main.player)), 0.1),
				"dz": snappedf(ai.mw_pos(guard).z - ai.mw_pos(main.player).z, 0.1),
				"gpk": g, "vpk": v, "path": (rt.get("path", []) as Array).size(),
				"los_pg": ai._los(main.player, guard), "los_gp": ai._los(guard, main.player),
				"in_range": ai.mw_pos(guard).distance_to(ai.mw_pos(main.player)) <= ai.processing_range(),
				"g_combat": ai.in_combat(guard), "v_combat": ai.in_combat(victim), "dialogue": dlg,
				"bounty": cr.bounty(), "state": String(main.game_state), "paused": paused,
				"g_vel": snappedf((guard as CharacterBody3D).velocity.length(), 0.01) if guard is CharacterBody3D else 0.0,
				"g_proc": guard.process_mode, "g_disabled": bool(guard.get_meta("mw_disabled", false)),
				"msgbox": main.message_count(), "menu": main.menu_mode != null and main.menu_mode.visible})
		if dlg and t > talk + 0.5:
			break
	_finish({"guard": _base(guard), "victim": _base(victim), "dialogue_after_s": talk, "bounty": cr.bounty()})

func _finish(res: Dictionary) -> void:
	res["events"] = events
	res["samples"] = samples
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("ASSAULT_DIAG ", JSON.stringify({"dialogue_after_s": res.get("dialogue_after_s", -1), "guard": res.get("guard", ""), "victim": res.get("victim", "")}))
	quit(0)
