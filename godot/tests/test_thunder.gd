extends SceneTree
## Etap 10 (roadmapa 1.8): błyskawice burzy jak Weather::calculateThunder (OpenMW 0.51) – próg Thunder_Threshold,
## szansa Thunder_Frequency × 10 / 60 na sekundę (skalowana udziałem pogody ponad progiem), spadek Flash_Decrement
## na sekundę, błysk 1 − 0,25 × odległość i grzmot Thunder_Sound_ID_<odległość>; błysk dodany do mgły, otoczenia
## i słońca (calculateWeatherResult).
## godot --headless --path godot -s res://tests/test_thunder.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const W := preload("res://scripts/mw/mw_weather.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var w = W.new()
	w.load("")
	w.rng.seed = 12345
	check(W.canon("Thunderstorm") == "thunder" and W.canon("Ashstorm") == "ash" and W.canon("rain") == "rain", "nazwy pogód OpenMW → port")
	# pogoda bez burzy: nigdy błysku
	w.force(4)
	var any := false
	for i in 6000:
		any = any or w.thunder(0.1) > 0.0
	check(not any and w.thunder_sounds.is_empty(), "Rain: bez Thunder_Frequency brak błyskawic")
	# Thunderstorm: częstość ≈ 0,4 × 10 = 4 uderzenia na minutę
	w.force(5)
	var strikes := 0
	var dt := 1.0 / 60.0
	var minutes := 30.0
	for i in int(minutes * 60.0 / dt):
		w.thunder(dt)
		strikes += w.thunder_sounds.size()
		w.thunder_sounds.clear()
	var per_min := strikes / minutes
	check(per_min > 3.0 and per_min < 5.0, "Thunderstorm: ok. 4 uderzenia/min (jest %.2f)" % per_min)
	# spadek: 4 jednostki na sekundę, błysk 1 − 0,25 × odległość
	w.flash[5] = 1.0
	w.rng.seed = 7
	var f1: float = w.calculate_thunder(5, 1.0, 0.1, false)
	check(f1 >= 0.6 - 1e-4, "spadek błysku 4/s: 1,0 → ≥ 0,6 po 0,1 s (jest %.3f)" % f1)
	w.thunder_sounds.clear()
	w.flash[5] = 0.0
	w._lightning(5)
	check(w.flash[5] in [1.0, 0.75, 0.5, 0.25], "błysk 1 − 0,25 × odległość (jest %.2f)" % w.flash[5])
	var dist := int(round((1.0 - w.flash[5]) / 0.25))
	check(w.thunder_sounds == ["Thunder%d" % dist], "grzmot Thunder_Sound_ID_<odległość> (%s)" % str(w.thunder_sounds))
	w._lightning(5)
	check(w.flash[5] > 1.0 - dist * 0.25, "błyski się sumują")
	# pauza: błysk stały
	var keep: float = w.flash[5]
	check(is_equal_approx(w.calculate_thunder(5, 1.0, 1.0, true), keep), "pauza: błysk bez zmian")
	# poniżej progu (przejście Clear → Thunderstorm, udział 0,5 < 0,6): zero
	w.force(0)
	w.add_transition(5)
	w.transition = 0.5
	w.flash[5] = 0.8
	check(is_zero_approx(w.thunder(0.01)), "przejście poniżej Thunder_Threshold: brak błysku")
	# w grze: błysk rozjaśnia mgłę, otoczenie i słońce
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var env = main.envr
	env.interior = false
	env.time_running = false
	env.weather = "thunder"
	env.wm.force(5)
	env.flash = 0.0
	env.apply()
	var amb0: Color = env.env.ambient_light_color
	var fog0: Color = env.env.fog_light_color
	var sun0: Color = env.sun.light_color
	env.flash = 0.5
	env.apply()
	check(is_equal_approx(env.env.ambient_light_color.r, amb0.r + 0.5), "błysk + do światła otoczenia")
	check(is_equal_approx(env.env.fog_light_color.g, fog0.g + 0.5), "błysk + do koloru mgły")
	check(is_equal_approx(env.sun.light_color.b, sun0.b + 0.5), "błysk + do koloru słońca")
	env.flash = 0.0
	env.apply()
	check(is_equal_approx(env.env.ambient_light_color.r, amb0.r), "po błysku kolory wracają")
	# grzmot w kolejce trafia do dźwięku (MWAudio.play) i kolejka się czyści
	env.wm.thunder_sounds.append("Thunder0")
	await _frames(2)
	check(env.wm.thunder_sounds.is_empty(), "grzmot odebrany przez środowisko")
	print("RESULT ", JSON.stringify({"test": "thunder", "checks": checks, "failures": failures, "per_min": per_min}))
	quit(1 if failures.size() > 0 else 0)
