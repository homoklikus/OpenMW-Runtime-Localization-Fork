extends SceneTree
## Etap 11 (pkt 7): ograniczenie kroków fizyki z etapu 10 nie spowalnia symulacji. Przy limicie kroków OpenMW
## wydłuża krok (PhysicsTaskScheduler::calculateStepConfig – actualDelta), a czas klatki dla symulacji ogranicza do
## 200 ms (Engine::run – maxSimulationInterval). Sprawdzane: (1) klatki po 100 ms przy limicie 2 kroków – czas
## fizyki ≈ czas rzeczywisty (bez wydłużania kroku: ~1/3); (2) po długiej pracy w klatce (1 s) delta następnej
## klatki ≤ 200 ms dla wszystkich węzłów, potem skala czasu wraca; (3) w zwykłych klatkach krok bazowy.
## godot --headless --path godot -s res://tests/test_physics_time.gd -- --data=DANE --project=KATALOG --pos=…

var failures: Array[String] = []
var checks := 0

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

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var probe := Probe.new()
	root.add_child(probe)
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
	await process_frame                  # początek następnej klatki (delta już policzona)
	await process_frame                  # po jej przetworzeniu – probe.last_delta = delta klatki po pracy
	var d1 := probe.last_delta
	# OpenMW: dokładnie 200 ms; Godot (physics_jitter_fix) dopuszcza kilkanaście ms więcej
	check(d1 <= 0.25 and d1 >= 0.15, "delta po 1 s pracy ograniczona do ~200 ms (%.3f s)" % d1)
	await _frames(3)
	check(is_equal_approx(Engine.time_scale, ts0) and Engine.physics_ticks_per_second == 60,
		"skala czasu bez zmian, krok bazowy wrócił (%.3f, %d Hz)" % [Engine.time_scale, Engine.physics_ticks_per_second])
	check(probe.last_delta < 0.1, "następne klatki z normalną deltą (%.3f s)" % probe.last_delta)
	print("RESULT ", JSON.stringify({"test": "physics_time", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
