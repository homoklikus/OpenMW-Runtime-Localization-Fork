extends SceneTree
## Etap 12: obciążenie nawigacji na danych gry – podróże między miejscami (wczytywanie i zwalnianie komórek w toku) i co
## klatkę wiele zapytań o drogę: aktorzy → punkty siatki ścieżek, losowe pary punktów. Zlicza błędy silnika nawigacji
## i zapisuje dane zapytania do powtórzenia (MWNavmesh.last_query).
##   godot --headless --path godot -s res://tools/nav_stress.gd -- --data=… [--base=…] --towns=A|B [--seconds=600] [--per-frame=150]

var main
var errors := []
var queries := 0
var place := ""

class ErrLog extends Logger:
	var tool
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _e: bool, _t: int, _b: Array[ScriptBacktrace]) -> void:
		if file.contains("nav") and (rationale.contains("Invalid navigation") or code.contains("Invalid navigation")):
			tool.on_error.call_deferred("%s:%d %s" % [file.get_file(), line, function])

var _log := ErrLog.new()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def

func on_error(what: String) -> void:
	errors.append(what)

func _init() -> void:
	_log.tool = self
	OS.add_logger(_log)
	_run.call_deferred()

func _run() -> void:
	seed(int("0" + _arg("seed", "1")))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 60:
		await process_frame
	var towns := _arg("towns", "Balmora").split("|")
	var secs := float(_arg("seconds", "600"))
	var stay := float(_arg("stay", "20"))
	var per := int(_arg("per-frame", "150"))
	var t0 := Time.get_ticks_msec()
	var k := 0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		place = towns[k % towns.size()]
		k += 1
		main.travel({"cell_key": "", "cell_name": "", "transform": main._named_start(place)})
		var te := Time.get_ticks_msec()
		while Time.get_ticks_msec() - te < stay * 1000.0:
			await process_frame
			_queries(per)
		print("NAV_STRESS %s t=%d zapytania=%d błędy=%d" % [place, (Time.get_ticks_msec() - t0) / 1000, queries, errors.size()])
	print("RESULT ", JSON.stringify({"queries": queries, "errors": errors.size(), "test": "nav_stress"}))
	quit(0 if errors.is_empty() else 1)

func _queries(per: int) -> void:
	var nodes: Array = main.ai.actor_nodes()
	if nodes.is_empty():
		return
	for i in per:
		var n = nodes[randi() % nodes.size()]
		if n == main.player:
			continue
		var here: Vector3 = main.ai.mw_pos(n)
		var key: String = main.ai.cell_key_at(here)
		var dest: Vector3
		var g = main.ai.graph(key)
		match randi() % 3:
			0:
				dest = main.ai.mw_pos(nodes[randi() % nodes.size()])
			1:
				dest = here + Vector3(randf_range(-3000, 3000), randf_range(-3000, 3000), randf_range(-300, 300))
			_:
				dest = g.points[randi() % g.size()] if g != null and g.size() > 0 else main.ai.mw_pos(main.player)
		var before := errors.size()
		main.navmesh.find_path(key, here, dest, main.ai.nav_layers(n, main.ai._rt(n)))
		queries += 1
