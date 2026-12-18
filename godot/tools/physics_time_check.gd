extends Node
## Etap 11 (pkt 7) na RTX: te same sprawdzenia co tests/test_physics_time.gd, ale w grze na prawdziwych danych
## (MCP Godota: godot_run_start ze sceną res://tools/physics_time_check.tscn, okno bez fokusu). Dane:
## res://tools/soak_config.json („data”, „start”, „cli”); zapisy i ustawienia w user://soak – bez zmian u gracza.

var failures: Array[String] = []
var checks := 0
var main: Node

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

class Probe extends Node:
	var phys := 0.0
	var last_delta := 0.0
	var delay_ms := 0
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _physics_process(d: float) -> void:
		phys += d
	func _process(d: float) -> void:
		last_delta = d
		if delay_ms > 0:
			OS.delay_msec(delay_ms)

func _ready() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/soak_config.json"))
	if not cfg is Dictionary:
		get_tree().quit(2)
		return
	var dir := ProjectSettings.globalize_path("user://soak")
	DirAccess.make_dir_recursive_absolute(dir.path_join("saves"))
	var sp := dir.path_join("settings.json")
	var f := FileAccess.open(sp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"window_mode": "windowed", "resolution": "1600x900", "vsync": false}))
	f.close()
	for kv in [["data", str(cfg.get("data", ""))], ["settings", sp], ["no-focus", "1"], ["project", dir],
			["saves", dir.path_join("saves")], ["start", str(cfg.get("start", "Seyda Neen"))], ["player-storage", dir.path_join("player")]]:
		ProjectSettings.set_setting("mwgodot/cli/" + kv[0], kv[1])
	if cfg.get("cli") is Dictionary:
		for k in cfg["cli"]:
			ProjectSettings.set_setting("mwgodot/cli/" + String(k), str(cfg["cli"][k]))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _run() -> void:
	while main.get("game_state") != "running":
		await _frames(1)
	await _frames(120)
	var probe := Probe.new()
	get_tree().root.add_child(probe)
	# (3) zwykłe klatki: krok bazowy 60 Hz (limit 8 kroków – obciążenie maszyny testów nie wydłuża kroku)
	main._phys_steps_fixed = 8
	await _frames(5)
	check(Engine.physics_ticks_per_second == 60, "krok bazowy w zwykłych klatkach (%d Hz)" % Engine.physics_ticks_per_second)
	# (1) klatki po 100 ms, limit 2 kroków: fizyka nadąża za czasem rzeczywistym
	main._phys_steps_fixed = 2
	probe.delay_ms = 100
	await _frames(5)
	var p0 := probe.phys
	var t0 := Time.get_ticks_usec()
	await _frames(30)
	var real := (Time.get_ticks_usec() - t0) / 1e6
	var sim := probe.phys - p0
	check(Engine.max_physics_steps_per_frame == 2, "limit kroków 2")
	check(sim / real > 0.85 and sim / real < 1.15,
		"czas fizyki ≈ rzeczywisty przy limicie kroków (%.2f s / %.2f s, krok %d Hz)" % [sim, real, Engine.physics_ticks_per_second])
	probe.delay_ms = 0
	main._phys_steps_fixed = 8
	await _frames(10)
	check(Engine.physics_ticks_per_second == 60, "powrót do kroku bazowego (%d Hz)" % Engine.physics_ticks_per_second)
	# (2) długa praca w klatce (jak wczytanie komórek): następna delta ≤ 200 ms, potem skala czasu wraca
	var ts0 := Engine.time_scale
	var tw := Time.get_ticks_usec()
	OS.delay_msec(1000)
	main._clamp_after_long_work(tw)
	await get_tree().process_frame                  # początek następnej klatki (delta już policzona)
	await get_tree().process_frame                  # po jej przetworzeniu – probe.last_delta = delta klatki po pracy
	var d1 := probe.last_delta
	# OpenMW: dokładnie 200 ms; Godot (physics_jitter_fix) dopuszcza kilkanaście ms więcej
	check(d1 <= 0.25 and d1 >= 0.15, "delta po 1 s pracy ograniczona do ~200 ms (%.3f s)" % d1)
	await _frames(3)
	check(is_equal_approx(Engine.time_scale, ts0) and Engine.physics_ticks_per_second == 60,
		"skala czasu bez zmian, krok bazowy wrócił (%.3f, %d Hz)" % [Engine.time_scale, Engine.physics_ticks_per_second])
	check(probe.last_delta < 0.1, "następne klatki z normalną deltą (%.3f s)" % probe.last_delta)
	print("RESULT ", JSON.stringify({"test": "physics_time_rtx", "gpu": RenderingServer.get_video_adapter_name(), "checks": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
