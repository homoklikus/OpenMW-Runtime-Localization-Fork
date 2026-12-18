extends SceneTree
## Wypiekanie modeli GLB → natywne sceny Godota (.scn) z teksturami skompresowanymi pod GPU.
## Uruchamiane LOKALNIE u gracza (naszym binarnym Godotem w trybie headless), wynik nie opuszcza komputera.
##   godot --headless --path godot -s res://tools/bake_models.gd -- --data=WYNIKI [--out=WYNIKI/baked]
##        [--compress=s3tc|bptc|etc2|astc|lossless] [--only=meshes/x/...glb]
## Logika: scripts/mw/mw_baker.gd.

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	var data := arg("data")
	var files: Array[String] = []
	var list := arg("list")  # plik z listą GLB (po jednym w linii) – wypiekanie przyrostowe
	if not list.is_empty():
		for line in FileAccess.get_file_as_string(list).split("\n"):
			if line.strip_edges() != "":
				files.append(line.strip_edges())
	elif not arg("only").is_empty():
		files.append(arg("only"))
	var stats := preload("res://scripts/mw/mw_baker.gd").new().bake(data, arg("out", data.path_join("baked")), arg("compress", "s3tc"), files)
	print("BAKE ", JSON.stringify(stats))
	quit(0 if stats.failed == 0 else 1)
