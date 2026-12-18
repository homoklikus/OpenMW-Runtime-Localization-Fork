extends Node
## Etap 11: uruchomienie narzędzia projektu na komputerze użytkownika przez MCP Godota (godot_run_start ze sceną
## res://tools/host_job.tscn, tryb bez okna) – dla kroków, które muszą widzieć ścieżki instalacji tak jak launcher
## (konwersja profilu na pełnej bazie). Polecenie: res://tools/host_job.json {"argv": [...], "log": plik} – plik
## lokalny, poza repozytorium; "argv": ["@godot", …] – ta sama binarka Godota. Wyjście w pliku dziennika; na końcu
## wiersz MWGODOT_HOST_JOB z kodem wyjścia.

func _ready() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/host_job.json"))
	if not cfg is Dictionary or not cfg.get("argv") is Array or (cfg.argv as Array).is_empty():
		print("MWGODOT_HOST_JOB ", JSON.stringify({"error": "brak res://tools/host_job.json"}))
		get_tree().quit(2)
		return
	var argv: Array = cfg.argv
	var log := String(cfg.get("log", ""))
	var args := PackedStringArray()
	for a in argv.slice(1):
		args.append(String(a))
	var exe := String(argv[0])
	if exe == "@godot":                           # binarka Godota, którą uruchomił MCP (np. testy -s res://tests/…)
		exe = OS.get_executable_path()
	var t0 := Time.get_ticks_msec()
	var out := []
	var code := OS.execute(exe, args, out, true, false)
	var text := "".join(out)
	if not log.is_empty():
		var f := FileAccess.open(log, FileAccess.WRITE)
		if f:
			f.store_string(text)
			f.close()
	print(text.right(3000))
	print("MWGODOT_HOST_JOB ", JSON.stringify({"exit": code, "seconds": (Time.get_ticks_msec() - t0) / 1000.0, "log": log}))
	get_tree().quit(0 if code == 0 else 1)
