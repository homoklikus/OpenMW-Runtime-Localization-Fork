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
	var doors := _doors()
	_emit("DOORS", {"n": doors.size()})
	var dest := _v3(R.dest)
	for trial in range(1, int(R.get("trials", 3)) + 1):
		actor.global_position = MWCoords.mw_to_godot(_v3(R.actor_pos))
		if "position_adjusted" in actor:
			actor.position_adjusted = false
			actor._adjust_wait = 1
		if "velocity" in actor:
			actor.velocity = Vector3.ZERO
		for d in doors:                                     # drzwi zamknięte na start
			if main.doors.is_open(String(d[0])):
				main.doors.activate(d[1])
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
			next_s += 0.25
			var here: Vector3 = main.ai.mw_pos(actor)
			var near := []
			for d in doors:
				var dn: Node3D = d[1]
				var dp := MWCoords.godot_to_mw(dn.global_position)
				if dp.distance_to(here) < float(R.get("door_radius", 400.0)):
					near.append({"pos": [snappedf(dp.x, 0.1), snappedf(dp.y, 0.1), snappedf(dp.z, 0.1)],
						"state": main.doors.state_of(String(d[0])), "open": main.doors.is_open(String(d[0]))})
			var pk: Dictionary = main.ai.current_package(actor)
			var dd := Vector2(here.x - dest.x, here.y - dest.y).length()   # w poziomie (cel AiTravel)
			if absf(here.z - dest.z) > 150.0:
				dd = maxf(dd, absf(here.z - dest.z))             # inne piętro
			_emit("S", {"trial": trial, "t": snappedf(t, 0.01), "pos": [snappedf(here.x, 0.1), snappedf(here.y, 0.1), snappedf(here.z, 0.1)],
				"dist": snappedf(dd, 0.1), "pkg": String(pk.get("type", "none")), "doors": near})
			if dd < float(R.get("reach", 64.0)):
				reached = true
				break
		_emit("END", {"trial": trial, "t": snappedf(t, 0.01), "reached": reached})
		await _wait(1.0)
	_finish()

func _finish() -> void:
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"rows": rows}, " "))
		f.close()
	quit(0)
