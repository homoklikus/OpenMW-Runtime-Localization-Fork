extends Node
## Dłuższa sesja gry (etap 10): gra z danymi gracza w oknie bez fokusu, kolejne miasta i wnętrza co `STAY` s,
## w każdym miejscu marsz do przodu z obrotem; co 5 s wiersz MWGODOT_SOAK z wydajnością i pamięcią
## (Performance), na końcu podsumowanie. Uruchamiane przez MCP Godota (godot_run_start ze sceną
## res://tools/soak_session.tscn) – argumenty z ustawień projektu mwgodot/cli/* (main.arg), bez wiersza poleceń.
## Zapisy, ustawienia i profil gry w osobnym katalogu user://soak – bez zmian w profilu i zapisach gracza.
## Konfiguracja: res://tools/soak_config.json (lokalna, poza repozytorium): {"data": katalog danych z konwertera,
## "minutes": czas (domyślnie 12)}.

const STAY := 45.0
const TOWNS := ["Seyda Neen", "Balmora", "Ald-ruhn", "Vivec", "Caldera", "Pelagiad", "Suran", "Gnisis"]
const INTERIORS := ["Seyda Neen, Arrille's Tradehouse", "Balmora, Guild of Mages", "Vivec, Arena Pit",
	"Ald-ruhn, Manor District", "Caldera Mine"]

var main: Node
var t := 0.0
var stop_t := 720.0
var next_place := 0.0
var place_i := 0
var log_t := 0.0
var rows := []
var places := []
var walk := false
var paused_t := 0.0
var paused_total := 0.0
var unpaused := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS              # dziennik także przy pauzie (okna, MessageBox)
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/soak_config.json"))
	if not cfg is Dictionary:
		push_error("MWGODOT_SOAK brak res://tools/soak_config.json")
		get_tree().quit(2)
		return
	var data := str(cfg.get("data", ""))
	stop_t = float(cfg.get("minutes", 12.0)) * 60.0
	var dir := ProjectSettings.globalize_path("user://soak")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/soak_out"))
	DirAccess.make_dir_recursive_absolute(dir.path_join("saves"))
	var sp := dir.path_join("settings.json")
	var f := FileAccess.open(sp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"window_mode": "windowed", "resolution": "1920x1080", "vsync": false,
		"shadows": "medium", "view_distance": 468.2, "distant_terrain": true, "water": true, "grass": true}))
	f.close()
	for kv in [["data", data], ["settings", sp], ["no-focus", "1"], ["project", dir], ["saves", dir.path_join("saves")],
			["start", str(cfg.get("start", "Seyda Neen"))], ["perf-ab", str(cfg.get("perf_ab", ""))], ["player-storage", dir.path_join("player")], ["load-prof", "1"],
			["load-prof-out", ProjectSettings.globalize_path("res://tools/soak_out/cellprof.jsonl")],
			["perf-out", ProjectSettings.globalize_path("res://tools/soak_out/perf.jsonl")],
			["perf", str(cfg.get("perf", "0"))]]:
		ProjectSettings.set_setting("mwgodot/cli/" + kv[0], kv[1])
	if cfg.get("cli") is Dictionary:                      # dodatkowe opcje gry, np. {"preload": "0"}
		for k in cfg["cli"]:
			ProjectSettings.set_setting("mwgodot/cli/" + String(k), str(cfg["cli"][k]))
	for i in max(TOWNS.size(), INTERIORS.size()):
		if i < TOWNS.size():
			places.append(["ext", TOWNS[i]])
		if i < INTERIORS.size():
			places.append(["int", INTERIORS[i]])
	if cfg.get("places") is Array and not (cfg["places"] as Array).is_empty():   # np. [["ext", "Vivec"]]
		places = cfg["places"]
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)
	print("MWGODOT_SOAK_START ", JSON.stringify({"minutes": stop_t / 60.0, "places": places.size(), "data": data}))

func _process(dt: float) -> void:
	t += dt
	if main == null or not is_instance_valid(main) or main.get("game_state") != "running":
		return
	# pauza gry (MessageBox skryptu, okno): pierwszy przycisk po 1 s, potem zamknięcie trybów GUI – jak gracz
	if get_tree().paused:
		paused_t += dt
		paused_total += dt
		if paused_t > 1.0 and main.has_method("press_message_button") and main.press_message_button(0):
			unpaused += 1
			paused_t = 0.0
		elif paused_t > 3.0 and main.get("gui") != null and main.gui.has_method("clear"):
			main.gui.clear()
			unpaused += 1
			paused_t = 0.0
	else:
		paused_t = 0.0
	if t >= next_place:
		next_place = t + STAY
		_go(places[place_i % places.size()])
		place_i += 1
	# marsz do przodu z powolnym obrotem (ruch po komórce, doczytywanie terenu i obiektów)
	var pl = main.get("player")
	if pl != null and is_instance_valid(pl):
		Input.action_press("move_forward")
		pl.rotation.y += dt * 0.25
	log_t += dt
	if log_t >= 5.0:
		log_t = 0.0
		var r := {"t": snappedf(t, 0.1), "fps": Performance.get_monitor(Performance.TIME_FPS),
			"frame_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
			"mem_static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
			"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
			"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"paused": get_tree().paused,
			"place": places[(place_i - 1) % places.size()][1] if place_i > 0 else ""}
		rows.append(r)
		print("MWGODOT_SOAK ", JSON.stringify(r))
		_out("MWGODOT_SOAK " + JSON.stringify(r))
	if t >= stop_t:
		_finish()

func _go(p: Array) -> void:
	var tr = null
	var key := ""
	if p[0] == "ext":
		tr = main._named_start(String(p[1]))
	else:
		key = "int:" + String(p[1]).to_lower()
		tr = main.find_interior_position(String(p[1]))
	if tr == null:
		print("MWGODOT_SOAK_SKIP ", p[1])
		return
	var nm := ""
	if not key.is_empty():
		nm = String(main.db.find_cell(key).get("name", p[1]))
	main.travel({"cell_key": key, "cell_name": nm, "transform": tr})
	print("MWGODOT_SOAK_PLACE ", JSON.stringify({"t": snappedf(t, 0.1), "place": p[1]}))

func _finish() -> void:
	Input.action_release("move_forward")
	var fps := rows.map(func(r): return float(r.fps))
	var mem := rows.map(func(r): return float(r.mem_static_mb))
	var half := rows.slice(rows.size() / 2)
	var summary := {"rows": rows.size(), "fps_min": fps.min() if not fps.is_empty() else 0, "fps_avg": snappedf(fps.reduce(func(a, b): return a + b, 0.0) / maxf(1, fps.size()), 0.1),
		"mem_first_mb": mem[0] if not mem.is_empty() else 0, "mem_max_mb": mem.max() if not mem.is_empty() else 0,
		"mem_last_mb": mem[-1] if not mem.is_empty() else 0,
		"mem_second_half_growth_mb": snappedf(float(half[-1].mem_static_mb) - float(half[0].mem_static_mb), 0.1) if half.size() > 1 else 0.0,
		"places_visited": place_i, "paused_s": snappedf(paused_total, 0.1), "unpaused": unpaused}
	print("MWGODOT_SOAK_END ", JSON.stringify(summary))
	_out("MWGODOT_SOAK_END " + JSON.stringify(summary))
	get_tree().quit(0)

func _out(line: String) -> void:
	var pth := ProjectSettings.globalize_path("res://tools/soak_out/soak.jsonl")
	var f := FileAccess.open(pth, FileAccess.READ_WRITE if FileAccess.file_exists(pth) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
