extends SceneTree
## Porównanie walki dystansowej z OpenMW (MCP rangedcmp.py, scenariusz lua/scripts/rlf_ranged): to samo żądanie –
## gracz z atrybutami i umiejętnościami z żądania strzela do stojącej ofiary (AI zdjęte, zdrowie odnawiane, powrót
## na miejsce przed każdym strzałem). Wynik w formacie silnika: {"meta", "shots": [{series, n, hits, victim,
## cond_before/after, ammo_before/after, magicka_used, world_ammo_before/after}]}.
## Kontakt pocisku = ustawienie last_hit_attempt ofiary (onHit, także chybienie rzutu); udany = utrata zdrowia.
## godot --path godot -s res://tools/ranged_compare.gd -- --data=DANE --request=ranged_request.json --out=wynik.json
##     --cell=KOMÓRKA albo --pos=x,y,z (punkt gracza z żądania) --scripts=1   (albo przez tools/probe_runner.tscn)

const ATTR := {"strength": 0, "intelligence": 1, "willpower": 2, "agility": 3, "speed": 4, "endurance": 5,
	"personality": 6, "luck": 7}
const SKILL := {"marksman": 23, "sneak": 19, "destruction": 10}

var main
var R: Dictionary
var victim: Node3D = null
var vpos := Vector3.ZERO

func _init() -> void:
	_run.call_deferred()

func _arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
	return d

func _frames(n: int) -> void:
	for k in n:
		await process_frame

func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await process_frame
		_hold_victim()

func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _set_stats(p: Dictionary) -> void:
	var st: Dictionary = main.player_stats()
	for k in p.get("attributes", {}):
		(st.attributes as Array)[ATTR[k]] = int(p.attributes[k])
	for k in p.get("skills", {}):
		(st.skills as Array)[SKILL[k]] = int(p.skills[k])
	if p.has("health"):
		st.health_base = float(p.health)
		st.health = float(p.health)
	if p.has("magicka"):
		st.magicka_base = float(p.magicka)
		st.magicka = float(p.magicka)
	st.fatigue = main.combat.max_fatigue(main.combat.player_fighter())

## Ofiara bez AI (AI.removePackages co klatkę jak w skrypcie OpenMW), w miejscu z żądania.
func _hold_victim() -> void:
	if victim == null or not is_instance_valid(victim):
		return
	var st: Dictionary = main.ai.ai_state(victim)
	if not (st.packages as Array).is_empty():
		main.ai.stop_combat(victim)
		st.packages = []

func _place_victim() -> void:
	victim.global_position = vpos
	victim.velocity = Vector3.ZERO if victim is CharacterBody3D else Vector3.ZERO
	var d: Vector3 = main.player.global_position - vpos
	victim.rotation.y = atan2(-d.x, -d.z) + PI

func _count_base(inv, id: String) -> int:
	var n := 0
	for e in inv.contents("player", {}):
		if String(e.id).get_slice("#", 0).to_lower() == id.to_lower():
			n += int(e.count)
	return n

func _ammo_id(s: Dictionary) -> String:
	return String(s.get("ammo", s.get("weapon", "")))

func _world_count(id: String) -> int:
	var n := 0
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for c in refs.get_children():
			if String(c.get_meta("mw_base", "")).to_lower() == id and not c.get_meta("mw_disabled", false):
				n += 1
	return n

func _run() -> void:
	R = JSON.parse_string(FileAccess.get_file_as_string(_arg("request")))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 1200:
		await process_frame
		if main.game_state == "running" and main.loaded.size() > 0 and i > 90:
			break
	if not String(R.get("cell", "")).is_empty():
		main.player.global_position = MWCoords.mw_to_godot(_v3(R.pos)) + Vector3(0, 0.3, 0)
		var dd: Vector3 = MWCoords.mw_to_godot(_v3(R.victim_pos)) - main.player.global_position
		main.player.rotation.y = atan2(-dd.x, -dd.z)
	await _wait(float(R.get("settle", 3)))
	var cb = main.combat
	var inv = main.interaction.inventory
	# inni aktorzy w pobliżu wyłączeni (jak w scenariuszu OpenMW)
	var pmw: Vector3 = main.ai.mw_pos(main.player)
	for n in main.ai.actor_refs():
		if main.ai.mw_pos(n).distance_to(pmw) < float(R.get("calm_radius", 3000)):
			main.state.set_enabled(String(n.get_meta("mw_sid", "")), false)
	await _frames(5)
	main.console.execute("PlaceAtPC \"%s\" 1 100 0" % String(R.victim))
	await _frames(10)
	for n in main.ai.actor_refs():
		if String(n.get_meta("mw_base", "")).to_lower() == String(R.victim) and not n.get_meta("mw_disabled", false):
			victim = n
	if victim == null:
		_finish({"error": "victim"}, [])
		return
	# punkt ofiary: x, y z żądania, wysokość – teren pod punktem (onGround)
	var vp := MWCoords.mw_to_godot(_v3(R.victim_pos))
	var q := PhysicsRayQueryParameters3D.create(vp + Vector3(0, 50, 0), vp - Vector3(0, 200, 0))
	q.collision_mask = MWCoords.MASK_WORLD
	q.exclude = [victim.get_rid(), main.player.get_rid()]
	var hit: Dictionary = main.player.get_world_3d().direct_space_state.intersect_ray(q)
	vpos = hit.position if not hit.is_empty() else vp
	_place_victim()
	_set_stats(R.get("player", {}))
	await _wait(1.5)
	var vf: Dictionary = cb.fighter_of(victim)
	var col := victim.get_node_or_null("Capsule") as CollisionShape3D
	var meta := {"victim": String(R.victim), "victim_pos": MWCoords.godot_to_mw(victim.global_position),
		"player_pos": MWCoords.godot_to_mw(main.player.global_position)}
	if col != null and col.shape is BoxShape3D:
		meta["box_half"] = (col.shape as BoxShape3D).size * 0.5 * MWCoords.UNITS_PER_METER
		meta["box_center_dz"] = col.position.y * MWCoords.UNITS_PER_METER
	meta["victim_pos"] = [meta.victim_pos.x, meta.victim_pos.y, meta.victim_pos.z]
	meta["player_pos"] = [meta.player_pos.x, meta.player_pos.y, meta.player_pos.z]
	if meta.has("box_half"):
		meta["box_half"] = [meta.box_half.x, meta.box_half.z, meta.box_half.y]
	var shots := []
	var cam := main.player.get_node("Camera3D") as Camera3D
	for s in R.series:
		_set_stats({"skills": s.get("skills", {})})
		var st: Dictionary = main.player_stats()
		if String(s.get("kind", "weapon")) == "spell":
			if not String(s.spell) in (st.spells as Array):
				(st.spells as Array).append(String(s.spell))
			main.select_magic("spell", String(s.spell))
		else:
			if _count_base(inv, String(s.weapon)) < 1:            # jak countOf(recordId): także stosy ze stanem

				inv.add("player", {}, String(s.weapon), 1 if s.has("ammo") else int(s.get("count", 10)) + 5)
			if s.has("ammo"):
				inv.add("player", {}, String(s.ammo), int(s.get("count", 10)) + 5)
			main.equip_item(String(s.weapon))
			if s.has("ammo"):
				main.equip_item(String(s.ammo))
		await _wait(1.0)
		for k in int(s.get("count", 10)):
			_place_victim()
			_hold_victim()
			vf = cb.fighter_of(victim)
			cb.set_health(vf, cb.max_health(vf))
			var vst: Dictionary = cb._actor_state(vf)
			vst.erase("last_hit_attempt")
			var h0: float = cb.health(vf)
			var me: Dictionary = cb.player_fighter()
			st.fatigue = cb.max_fatigue(me)
			st.magicka = float(st.get("magicka_base", st.magicka))
			st.health = float(st.get("health_base", st.health))
			var w: Dictionary = cb.weapon(me)
			var aid := _ammo_id(s)
			var cur := {"series": s.name, "n": k + 1, "hits": [], "ammo": aid,
				"world_ammo_before": _world_count(aid) if s.has("ammo") else 0,
				"dist": main.ai.mw_pos(victim).distance_to(main.ai.mw_pos(main.player)),
				"cond_before": cb.item_health(w) if not w.is_empty() else null,
				"ammo_before": inv.count_of("player", {}, aid) if String(s.get("kind", "weapon")) != "spell" else 0}
			var m0 := float(st.magicka)
			# celowanie: punkt ofiary + aim_dz (jednostki MW) z kamery, skradanie przez cały strzał
			main.player.want_sneak = bool(s.get("sneak", false))
			await _wait(0.3)
			var tp: Vector3 = victim.global_position + Vector3(0, float(s.get("aim_dz", 0)) / MWCoords.UNITS_PER_METER, 0)
			var d: Vector3 = tp - main.player.global_position
			main.player.rotation.y = atan2(-d.x, -d.z)
			main.player.want_sneak = bool(s.get("sneak", false))
			cam.look_at(tp, Vector3.UP)
			var r: Dictionary
			if String(s.get("kind", "weapon")) == "spell":
				r = main.player_cast()
			else:
				main._attack_hold = main.ATTACK_WINDUP_SECONDS
				r = main.player_attack()
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < int(float(s.get("wait", 1.5)) * 1000.0):
				await process_frame
				main.player.want_sneak = bool(s.get("sneak", false))
				_hold_victim()
			main.player.want_sneak = false
			var lost: float = h0 - cb.health(vf)
			# kontakt i wynik rzutu tylko dla broni (OpenMW: I.Combat onHit); czar – sama utrata zdrowia
			if String(s.get("kind", "weapon")) != "spell" and (vst.has("last_hit_attempt") or lost > 0.0):
				cur.hits.append({"successful": lost > 0.0, "damage": lost if lost > 0.0 else null, "strength": 1.0 if lost > 0.0 else null,
					"source": "magic" if String(s.get("kind", "weapon")) == "spell" else "ranged"})
			w = cb.weapon(me)
			cur["cond_after"] = cb.item_health(w) if not w.is_empty() else null
			cur["weapon_after"] = String(w.get("id", "")) if not w.is_empty() else null
			cur["ammo_after"] = inv.count_of("player", {}, aid) if String(s.get("kind", "weapon")) != "spell" else 0
			cur["magicka_used"] = m0 - float(st.magicka)
			cur["fired"] = bool(r.get("success", false))
			cur["victim"] = {"health": cb.health(vf), "health_base": cb.max_health(vf), "health_lost": lost,
				"dead": cb.is_dead(vf), "ammo_in_inventory": inv.count_of(String(vf.sid), vf.get("rec", {}), aid),
				"in_combat": main.ai.in_combat(victim)}
			cur["world_ammo_after"] = _world_count(aid) if s.has("ammo") else 0
			shots.append(cur)
	_finish(meta, shots)

func _finish(meta: Dictionary, shots: Array) -> void:
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"meta": meta, "shots": shots, "status": "done"}, " "))
	f.close()
	print("RANGED_COMPARE DONE shots=%d" % shots.size())
	quit(0)
