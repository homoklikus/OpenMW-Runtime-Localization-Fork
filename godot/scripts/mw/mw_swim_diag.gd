extends Node
## Scenariusz porównania pływania z OpenMW (roadmapa 1.1, MCP-openMW swimcmp.py; ten sam co
## lua/scripts/rlf_swim): gracz w wodzie, kamera trzeciej osoby, fazy sterowania z żądania (ruch, bieg, obrót,
## pochylenie), co `step` s próbka: grupy animacji części ciała, czas i tempo grupy, pozycja (jednostki MW),
## poziom wody, pływanie. Wynik (tylko nazwy grup i liczby): {"samples": [...]} – zapis atomowy.
## Uruchomienie: tools/swim_compare.gd (bez okna) albo gra z --swim-compare=swim_request.json
## --swim-out=wynik.json (override.cfg [mwgodot] cli/swim-compare – przebieg na karcie użytkownika).

signal finished

const MWCoords := preload("res://scripts/mw/mw_coords.gd")

var samples := []
var eye := {}

## Wysokość oka na lądzie jak scenariusz Lua: pierwsza osoba – kamera nad stopami, trzecia – punkt śledzenia.
func _eye(main, pl, cam, req: Dictionary) -> void:
	var e: Array = req.eye_pos
	pl.global_position = MWCoords.mw_to_godot(Vector3(float(e[0]), float(e[1]), float(e[2])))
	pl.velocity = Vector3.ZERO
	cam.set_mode("first", true)
	await _wait(2.0)
	eye = {"first": [], "third": []}
	for key in ["first", "third"]:
		cam.set_mode(key, true)
		await _wait(0.5)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 700:
			await get_tree().process_frame
			var feet: float = MWCoords.godot_to_mw(pl.global_position).z
			var rc := cam.render_camera() as Camera3D
			(eye[key] as Array).append({"z": MWCoords.godot_to_mw(rc.global_position).z - feet,
				"tracked": MWCoords.godot_to_mw(cam.tracked_position()).z - feet})

func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await get_tree().process_frame

func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		if InputMap.has_action(a):
			Input.action_release(a)

func _press(ph: Dictionary) -> void:
	_release_all()
	var mv := float(ph.get("movement", 0))
	var sd := float(ph.get("side", 0))
	if mv > 0.0:
		Input.action_press("move_forward")
	elif mv < 0.0:
		Input.action_press("move_back")
	if sd > 0.0:
		Input.action_press("move_right")
	elif sd < 0.0:
		Input.action_press("move_left")
	if bool(ph.get("run", false)):
		Input.action_press("run")

func _groups(main) -> Dictionary:
	var out := {}
	var pb = main.player_body
	var ap: AnimationPlayer = pb.active_player() if pb != null else null
	var base := String(pb.current) if pb != null else ""
	var la = main.weapon_anim.la if main.get("weapon_anim") != null and main.weapon_anim.get("la") != null else null
	var parts := ["lower", "torso", "larm", "rarm"]
	for i in 4:
		var g := base
		var sp := ap.speed_scale if ap != null else 1.0
		var t := ap.current_animation_position if ap != null and ap.is_playing() else 0.0
		if la != null and i < (la.active as Array).size() and not String(la.active[i]).is_empty():
			g = String(la.active[i])
			var info: Dictionary = la.get_info(g)
			t = float(info.get("time", t))
			sp = float(info.get("speed", sp))
		if not g.is_empty():
			out[parts[i]] = {"group": g, "time": t, "speed": sp}
	return out

func run(main, req: Dictionary, out: String) -> void:
	for i in 30:
		await get_tree().process_frame
	var pl = main.player
	var st: Dictionary = main.player_stats()
	st.health_base = 2000.0
	st.health = 2000.0
	var cam = main.player_camera()
	if req.has("eye_pos") and cam != null:
		await _eye(main, pl, cam, req)
	var p: Array = req.get("pos", [0, 0, 0])
	pl.global_position = MWCoords.mw_to_godot(Vector3(float(p[0]), float(p[1]), float(p[2])))
	pl.velocity = Vector3.ZERO
	pl.rotation.y = -deg_to_rad(float(req.get("yaw", 0.0)))
	if cam != null:
		cam.set_mode("third", true)
	# 1 s czasu gry (jak scenariusz Lua), nie zegara – ładowanie komórek po przeniesieniu nie skraca opadania
	var gt := 0.0
	while gt < 1.0:
		await get_tree().process_frame
		gt += get_process_delta_time()
	var step := float(req.get("step", 0.1))
	var clock := 0.0
	var next_sample := 0.0
	var last_t := 0.0
	var last_pos = null
	var ctl = pl.controller
	for ph in req.get("phases", []):
		var phd: Dictionary = ph
		_press(phd)
		var pt := 0.0
		while pt < float(phd.get("duration", 1.0)):
			await get_tree().process_frame
			var dt := _dt()
			clock += dt
			pt += dt
			if phd.has("yaw") or phd.has("pitch"):
				ctl.look(deg_to_rad(float(phd.get("yaw", 0.0))) * dt, deg_to_rad(float(phd.get("pitch", 0.0))) * dt)
			st.health = maxf(float(st.health), 2000.0)
			if clock >= next_sample:
				next_sample = clock + step
				_calm(main, MWCoords.godot_to_mw(pl.global_position), float(req.get("calm_radius", 6000.0)))
				var mwp := MWCoords.godot_to_mw(pl.global_position)
				var eye := pl.get_node_or_null("Camera3D") as Camera3D
				var s := {"t": clock, "phase": String(phd.get("name", "?")), "pos": [mwp.x, mwp.y, mwp.z],
					"yaw": rad_to_deg(-pl.rotation.y), "pitch": rad_to_deg(-eye.rotation.x) if eye != null else 0.0,
					"swimming": bool(pl.swimming), "camera": String(cam.mode) if cam != null else "",
					"groups": _groups(main)}
				var wl = pl.get("water_level")
				if wl != null and float(wl) > -1e20:
					s["water"] = float(wl) * MWCoords.UNITS_PER_METER
				if last_pos != null and clock - last_t > 0.0:
					var d: Vector3 = mwp - last_pos
					s["speed"] = d.length() / (clock - last_t)
					s["hspeed"] = Vector2(d.x, d.y).length() / (clock - last_t)
				last_pos = mwp
				last_t = clock
				samples.append(s)
	_release_all()
	var tmp := out + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	var stp: Dictionary = main.player_stats()
	f.store_string(JSON.stringify({"samples": samples, "eye": eye, "actor": {"race": String(stp.get("race", "")),
		"male": not bool(stp.get("female", false)), "height_m": float(main.player.height),
		"swim_height_scale": float(main.player.swim_height_scale)}}))
	f.close()
	DirAccess.rename_absolute(tmp, out)
	print("SWIM_COMPARE ", samples.size(), " ", out)
	finished.emit()

## Stworzenia w pobliżu wyłączone jak w scenariuszu Lua (bez napaści ryb).
func _calm(main, at: Vector3, radius: float) -> void:
	for n in main.ai.actor_nodes():
		if is_instance_valid(n) and (n as Node3D).visible and main.ai.mw_pos(n).distance_to(at) < radius:
			main.state.set_enabled(String(n.get_meta("mw_sid", "")), false)

var _last_ms := -1

func _dt() -> float:
	var now := Time.get_ticks_usec()
	var d := 0.0 if _last_ms < 0 else float(now - _last_ms) / 1e6
	_last_ms = now
	return clampf(d, 0.0, 0.1)
