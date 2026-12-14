extends SceneTree
## NPC przechodzący przez drzwi w pakiecie AiTravel (etap 10, MCP travelcmp.py; odpowiednik lua/scripts/rlf_travel):
## ten sam aktor, start i cel co w OpenMW, `trials` prób po `duration` s. Co 0,25 s pozycja aktora, pakiet i stan
## drzwi (bez teleportu) w promieniu `door_radius`. Wynik: wiersze MWGODOT_TRAVEL i plik --out (JSON).
## godot --headless --path godot -s res://tools/travel_compare.gd -- --data=DANE --request=travel_request.json --out=w.json

var main
var R: Dictionary
var rows := []

func _init() -> void:
	_run.call_deferred()

func _arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
	return d

func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await process_frame

func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _emit(kind: String, row: Dictionary) -> void:
	row["kind"] = kind
	rows.append(row)
	print("MWGODOT_TRAVEL ", kind, " ", JSON.stringify(row))

## Drzwi bez teleportu we wczytanych komórkach: [sid, węzeł].
func _doors() -> Array:
	var out := []
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			var sid := String(n.get_meta("mw_sid", ""))
			if sid.is_empty():
				continue
			var obj: Dictionary = main.db.get_object(String(n.get_meta("mw_base", "")))
			if String(obj.get("type", "")) != "DOOR":
				continue
			var br: Dictionary = main.base_ref(sid)
			var ex: Dictionary = br.get("extra", {}) if br.get("extra") is Dictionary else {}
			if ex.get("door_dest") is Dictionary:
				continue
			out.append([sid, n])
	return out

func _run() -> void:
	R = JSON.parse_string(FileAccess.get_file_as_string(_arg("request")))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 1500:
		await process_frame
		if main.game_state == "running" and main.loaded.size() > 0 and i > 90:
			break
	main.travel_to_cell(String(R.cell), _v3(R.pos), 0.0)
	for i in 600:
		await process_frame
		if main.game_state == "running" and main._place_on_ground_frames <= 0 and i > 20:
			break
	await _wait(2.0)
	var actor: Node3D = main.script_host.find_ref_by_base(String(R.actor)) if main.script_host != null else null
	if actor == null:
		_emit("ERROR", {"msg": "brak aktora"})
		_finish()
		return
	# siatka nawigacji komórki aktora gotowa (jak kafelki DetourNavigator po wczytaniu) – najwyżej 120 s
	var t_nav := Time.get_ticks_msec()
	var akey: String = main.ai.cell_key_at(main.ai.mw_pos(actor))
	var iters := []
	# komórka aktora i komórka celu (droga może prowadzić przez obie), bez wypieków w toku
	var dkey: String = main.ai.cell_key_at(_v3(R.dest)) if R.has("dest") else akey
	if R.has("actor_pos"):
		akey = main.ai.cell_key_at(_v3(R.actor_pos))    # aktor jest przenoszony tam na start każdej próby
	while main.navmesh != null and (not main.navmesh.has_cell(akey) or not main.navmesh.has_cell(dkey)
			or not main.navmesh.pending.is_empty()) and Time.get_ticks_msec() - t_nav < 120000:
		var d := _nav_diag(akey)
		if iters.is_empty() or int(iters.back()[1]) != int(d.get("iter", -1)):
			iters.append([Time.get_ticks_msec() - t_nav, int(d.get("iter", -1))])
		await process_frame
	_emit("NAV", {"key": akey, "dest_key": dkey, "ready": main.navmesh != null and main.navmesh.has_cell(akey) and main.navmesh.has_cell(dkey),
		"regions": main.navmesh.regions.keys() if main.navmesh != null else [], "loaded": main.loaded.keys(),
		"wait_ms": Time.get_ticks_msec() - t_nav, "iters": iters, "diag": _nav_diag(akey)})
	# diagnostyka siatki: najbliższe punkty siatki dla punktów próbnych i droga start → cel (warstwy NPC)
	if main.navmesh != null and not R.get("nav_probe", []).is_empty():
		var nm_map: RID = main.navmesh._map_for(akey)
		var pr := []
		for q in R.get("nav_probe", []):
			var g := MWCoords.mw_to_godot(_v3(q))
			var cp := MWCoords.godot_to_mw(NavigationServer3D.map_get_closest_point(nm_map, g))
			pr.append({"q": q, "closest": [snappedf(cp.x, 0.1), snappedf(cp.y, 0.1), snappedf(cp.z, 0.1)],
				"d": snappedf(cp.distance_to(_v3(q)), 0.1)})
		var fp: Dictionary = main.navmesh.find_path(akey, _v3(R.actor_pos), _v3(R.dest), main.ai.nav_layers(actor, {"pkg": {"type": "travel"}}))
		var pts := []
		for p in fp.path:
			pts.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)])
		_emit("PROBE", {"points": pr, "status": fp.status, "path": pts})
	var doors := _doors()
	_emit("DOORS", {"n": doors.size()})
	for id in R.get("actor_items", []):                    # np. klucz do drzwi (AiPackage::openDoors)
		main.interaction.inventory.add(String(actor.get_meta("mw_sid", "")), main.combat.fighter_of(actor).get("rec", {}), String(id), 1)
	var dest := _v3(R.dest)
	for trial in range(1, int(R.get("trials", 3)) + 1):
		actor.global_position = MWCoords.mw_to_godot(_v3(R.actor_pos))
		if "position_adjusted" in actor:
			actor.position_adjusted = false
			actor._adjust_wait = 1
		if "velocity" in actor:
			actor.velocity = Vector3.ZERO
		# jak types.Door.activateDoor(d, stan) w rlf_travel: drzwi zamknięte na start, open_doors – otwarte;
		# kierunek ruchu ustawiany także dla drzwi jeszcze obracających się po poprzedniej próbie
		doors = _doors()                                    # węzły drzwi mogły być przebudowane (zamek, klucz NPC)
		var want_open := {}
		for e in R.get("open_doors", []):
			var od = _door_at(doors, e)
			if od != null:
				want_open[String(od[0])] = true
		for d in doors:
			_set_door(d, want_open.has(String(d[0])))
		for e in R.get("lock_doors", []):                   # zamek [x, y, z, poziom]
			var ld = _door_at(doors, e)
			if ld != null:
				main.state.set_lock(String(ld[0]), int(e[3]) if (e as Array).size() > 3 else 0)
		if not R.get("lock_doors", []).is_empty():
			doors = _doors()                                # set_lock przebudowuje węzeł drzwi (main._on_ref_changed)
		await _wait(1.0)
		main.ai.stack(actor, {"type": "travel", "pos": [dest.x, dest.y, dest.z]})
		var t := 0.0
		var next_s := 0.0
		var last := Time.get_ticks_usec()
		var reached := false
		while t <= float(R.get("duration", 40.0)):
			await process_frame
			var now := Time.get_ticks_usec()
			t += (now - last) / 1e6
			last = now
			if t < next_s:
				continue
			next_s += float(R.get("sample", 0.25))
			var here: Vector3 = main.ai.mw_pos(actor)
			var near := []
			if doors.any(func(x): return not is_instance_valid(x[1])):
				doors = _doors()                            # NPC otworzył drzwi kluczem – węzeł przebudowany
			for d in doors:
				var dn: Node3D = d[1]
				var dp := MWCoords.godot_to_mw(dn.global_position)
				if dp.distance_to(here) < float(R.get("door_radius", 400.0)):
					near.append({"pos": [snappedf(dp.x, 0.1), snappedf(dp.y, 0.1), snappedf(dp.z, 0.1)],
						"state": main.doors.state_of(String(d[0])), "open": main.doors.is_open(String(d[0])),
						"lock": main.interaction.lock_level(dn)})
			var pk: Dictionary = main.ai.current_package(actor)
			var dd := Vector2(here.x - dest.x, here.y - dest.y).length()   # w poziomie (cel AiTravel)
			if absf(here.z - dest.z) > 150.0:
				dd = maxf(dd, absf(here.z - dest.z))             # inne piętro
			_emit("S", {"trial": trial, "t": snappedf(t, 0.01), "pos": [snappedf(here.x, 0.1), snappedf(here.y, 0.1), snappedf(here.z, 0.1)],
				"yaw": snappedf(-actor.rotation.y, 0.001),
				"ai": _ai_diag(actor),
				"walk": snappedf(main.ai.speeds(actor).x, 0.1),
				"speed": snappedf(Vector2(actor.velocity.x, actor.velocity.z).length() * MWCoords.UNITS_PER_METER, 0.1) if "velocity" in actor else -1.0,
				"dist": snappedf(dd, 0.1), "pkg": String(pk.get("type", "none")), "doors": near})
			if dd < float(R.get("reach", 64.0)):
				reached = true
				break
		_emit("END", {"trial": trial, "t": snappedf(t, 0.01), "reached": reached})
		await _wait(1.0)
	_finish()

## Diagnostyka drogi: pierwszy punkt, liczba punktów, źródło (siatka nawigacji / siatka ścieżek), licznik reakcji.
func _ai_diag(actor: Node) -> Dictionary:
	var r: Dictionary = main.ai._rt(actor)
	var p: Array = r.get("path", [])
	var p0 = p[0] if not p.is_empty() else null
	return {"n": p.size(), "p0": [snappedf(p0.x, 0.1), snappedf(p0.y, 0.1)] if p0 is Vector3 else null,
		"nav": bool(r.get("path_nav", false)), "react": snappedf(float(r.get("path_react", -1.0)), 0.01),
		"navmesh": main.navmesh != null and main.navmesh.has_cell(main.ai.cell_key_at(main.ai.mw_pos(actor))),
		"key": main.ai.cell_key_at(main.ai.mw_pos(actor)),
		"nav_diag": _nav_diag(main.ai.cell_key_at(main.ai.mw_pos(actor)))}

func _nav_diag(key: String) -> Dictionary:
	var nav = main.navmesh
	if nav == null:
		return {}
	var m: RID = nav._map_for(key)
	return {"region": nav.regions.has(key), "pending": nav.pending.has(key), "ready": int(nav.ready_iter.get(key, -1)),
		"iter": NavigationServer3D.map_get_iteration_id(m), "active": NavigationServer3D.map_is_active(m),
		"bakes": nav.bakes, "regions": nav.regions.size(),
		"owner_ok": nav.probe.has(key) and nav.regions.has(key) and NavigationServer3D.map_get_closest_point_owner(m, nav.probe[key]) == nav.regions[key]}

## World::activateDoor(door, stan): aktywacja tylko, gdy drzwi nie zmierzają już do żądanego stanu.
func _set_door(d: Array, open: bool) -> void:
	var sid := String(d[0])
	var st: int = main.doors.state_of(sid)
	var heading_open: bool = st == main.doors.OPENING or (st == main.doors.IDLE and main.doors.is_open(sid))
	if heading_open != open:
		main.doors.activate(d[1])

func _door_at(doors: Array, e: Array):
	var p := _v3(e)
	for d in doors:
		if MWCoords.godot_to_mw((d[1] as Node3D).global_position).distance_to(p) < 16.0:
			return d
	return null

func _finish() -> void:
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"rows": rows}, " "))
		f.close()
	quit(0)
