extends SceneTree
## Gra bez danych świata (--data na pusty katalog): komunikat o braku danych, a pętla gry działa dalej bez
## błędów skryptu (aktualizacja pochodni co sekundę wymagała środowiska – błąd w każdej klatce, 2026-12-17).
## godot --headless --path godot -s res://tests/test_no_data.gd -- --data=/tmp/pusty

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await process_frame
	check(main.get("envr") == null, "bez danych: środowisko nie powstaje")
	check(float(main.get("_torch_timer")) < 1.0, "bez danych: licznik pochodni kończy obieg bez błędu")
	main.queue_free()
	await process_frame
	print("RESULT ", JSON.stringify({"test": "no_data", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
