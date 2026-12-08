extends SceneTree
## Pozycje testowe w porcie (etap 10, MCP placecmp.py; odpowiednik lua/scripts/rlf_place): te same punkty co
## w OpenMW – teleport gracza (travel_to_cell, jak PositionCell z postawieniem na podłożu), po `settle` s zapis
## pozycji, potem ruch w 4 kierunkach (`move` s, bieg) przez akcje wejścia ustawiane skryptem, z powrotem do punktu
## przed każdym kierunkiem. Wynik: {"points": {id: {"settled": {pos, cell}, "moves": {"moves": [{dx, dy, dz, dist}]}}}}.
## godot --path godot -s res://tools/place_compare.gd -- --data=DANE --request=place_request.json --out=wynik.json
##     (albo przez tools/probe_runner.tscn)

const DIRS := [["move_forward"], ["move_back"], ["move_right"], ["move_left"]]

var main
var R: Dictionary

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

func _arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func _release() -> void:
	for d in DIRS:
		Input.action_release(d[0])
	Input.action_release("run")

func _goto(p: Dictionary) -> void:
	main.travel_to_cell(String(p.get("cell", "")), _v3(p.pos), rad_to_deg(float(p.get("yaw", 0.0))))
	# wczytanie komórki i postawienie na podłożu (kilka klatek fizyki)
	for i in 600:
		await process_frame
		if main.game_state == "running" and main._place_on_ground_frames <= 0 and i > 20:
			break

func _run() -> void:
	R = JSON.parse_string(FileAccess.get_file_as_string(_arg("request")))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 1500:
		await process_frame
		if main.game_state == "running" and main.loaded.size() > 0 and i > 90:
			break
	var out := {}
	for p in R.points:
		await _goto(p)
		await _wait(float(R.get("settle", 1.5)))
		var settled: Vector3 = main.ai.mw_pos(main.player)
		var res := {"settled": {"pos": _arr(settled), "cell": main.interior, "exterior": String(main.interior).is_empty()}}
		var moves := []
		for d in DIRS:
			main.player.global_position = MWCoords.mw_to_godot(settled)
			main.player.velocity = Vector3.ZERO
			main.player.rotation.y = -float(p.get("yaw", 0.0))
			await _wait(0.1)
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < int(float(R.get("move", 0.6)) * 1000.0):
				Input.action_press(d[0])
				Input.action_press("run")
				await process_frame
			_release()
			var dv: Vector3 = main.ai.mw_pos(main.player) - settled
			moves.append({"dx": dv.x, "dy": dv.y, "dz": dv.z, "dist": Vector2(dv.x, dv.y).length()})
			await _wait(0.2)
		res["moves"] = {"moves": moves}
		out[String(p.id)] = res
		print("PLACE ", p.id, " ", JSON.stringify(res))
	var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"points": out}, " "))
	f.close()
	quit(0)
