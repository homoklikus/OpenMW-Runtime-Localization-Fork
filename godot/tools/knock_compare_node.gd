extends Node
## Porównanie nokautu z OpenMW (roadmapa 1.2, MCP-openMW knockcmp.py): ten sam scenariusz co
## lua/scripts/rlf_knock – gracz w punkcie, po ustabilizowaniu kondycja ofiary (najbliższy aktor o danym recordId)
## ustawiona na `fatigue`, potem co `step` s próbka [t, grupa dolna, tułów, kondycja, knockout, knockdown, czas]
## przez `duration` s. Wynik: --out=plik.json {"results": [{kind, id, data}]}. Uruchamiane jako skrypt
## (tools/knock_compare.gd) albo scena (tools/knock_compare.tscn, argumenty z override.cfg [mwgodot] cli/*).

const AnimLayers := preload("res://scripts/mw/mw_anim_layers.gd")

var results := []

func _ready() -> void:
	_run.call_deferred()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	var ps := "mwgodot/cli/" + name
	if ProjectSettings.has_setting(ps):
		return str(ProjectSettings.get_setting(ps))
	return def

func _seconds(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(s * 1000.0):
		await get_tree().process_frame

func _out(kind: String, id: String, data: Dictionary) -> void:
	results.append({"kind": kind, "id": id, "data": data})

func _run() -> void:
	var req := {}
	var rf := _arg("request")
	if not rf.is_empty():
		req = JSON.parse_string(FileAccess.get_file_as_string(rf))
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)
	for i in 3:
		await get_tree().process_frame
	await _seconds(float(req.get("settle", 3)))
	var ai = main.ai
	var victim: Node3D = null
	var bd := INF
	for n in ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower() == String(req.get("victim", "")).to_lower():
			var d: float = ai.mw_pos(n).distance_to(ai.mw_pos(main.player))
			if d < bd:
				victim = n
				bd = d
	if victim == null:
		_out("error", "victim", {"victim": req.get("victim", "")})
	else:
		_out("meta", "victim", {"recordId": String(victim.get_meta("mw_base", "")).to_lower(), "distance": bd})
		var f: Dictionary = main.combat.fighter_of(victim)
		main.combat.set_fatigue(f, float(req.get("fatigue", -20)))
		var ap := victim.get_node_or_null("Model/MWAnimations") as AnimationPlayer
		var samples := []
		var t0 := Time.get_ticks_msec()
		var step := float(req.get("step", 0.1))
		var dur := float(req.get("duration", 20))
		while true:
			var t := (Time.get_ticks_msec() - t0) / 1000.0
			var la = AnimLayers.of(ap) if ap != null else null
			samples.append([snappedf(t, 0.001), la.get_active_group(0) if la != null else "", la.get_active_group(1) if la != null else "",
				main.combat.fatigue(f), la != null and la.is_playing("knockout"), la != null and la.is_playing("knockdown"),
				la.current_time("knockout") if la != null else -1.0])
			if t >= dur:
				break
			await _seconds(step)
		_out("samples", String(victim.get_meta("mw_base", "")).to_lower(), {"samples": samples})
	var fo := FileAccess.open(_arg("out"), FileAccess.WRITE)
	fo.store_string(JSON.stringify({"results": results}, " "))
	fo.close()
	print("KNOCK_COMPARE ", results.size())
	get_tree().quit(0)
