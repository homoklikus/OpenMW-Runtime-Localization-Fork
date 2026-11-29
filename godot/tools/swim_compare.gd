extends SceneTree
## Porównanie pływania z OpenMW (roadmapa 1.1) bez okna: scenariusz scripts/mw/mw_swim_diag.gd.
## godot --headless --path godot -s res://tools/swim_compare.gd -- --data=DANE --request=swim_request.json
##     --out=wynik.json --pos=x,y,z --scripts=0

func _init() -> void:
	_run.call_deferred()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def

func _run() -> void:
	var req: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("request")))
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var d := preload("res://scripts/mw/mw_swim_diag.gd").new()
	root.add_child(d)
	await d.run(main, req, _arg("out"))
	quit(0)
