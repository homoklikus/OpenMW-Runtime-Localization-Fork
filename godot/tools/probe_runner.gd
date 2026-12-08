extends Node
## Uruchamia sondę / scenariusz napisany jako skrypt SceneTree (tests/probe_*.gd, tools/stage*_*.gd) jako zwykłą
## scenę – np. przez MCP Godota (godot_run_start ze sceną res://tools/probe_runner.tscn), z oknem i GPU, bez
## wiersza poleceń. Ustawienia (override.cfg):
##   [mwgodot] probe/script="res://tests/probe_newgame.gd"
##             cli/<nazwa>="wartość"        – argumenty --nazwa=wartość (te same czyta main.gd)
##             probe/env/<NAZWA>="wartość"  – zmienne środowiska sondy (PROBE_SECONDS, PROBE_GOAL…)
##             probe/log="ścieżka"          – wydruki sondy (print/printerr) także do pliku
## Źródło sondy jest dostosowane tekstowo: extends Node, root/process_frame/physics_frame/quit/create_timer przez
## get_tree(), OS.get_cmdline_user_args / get_environment / has_environment z ustawień. Tylko narzędzie pomiarowe.

const HELPERS := """

var root: Window:
	get:
		return get_tree().root

func _probe_args() -> PackedStringArray:
	var out := PackedStringArray()
	for p in ProjectSettings.get_property_list():
		var n := String(p.name)
		if n.begins_with("mwgodot/cli/"):
			out.append("--%s=%s" % [n.trim_prefix("mwgodot/cli/"), str(ProjectSettings.get_setting(n))])
	return out

func _probe_env(name: String) -> String:
	var k := "mwgodot/probe/env/" + name
	return str(ProjectSettings.get_setting(k)) if ProjectSettings.has_setting(k) else OS.get_environment(name)

var _probe_log: FileAccess = null

func _probe_out(err: bool, args: Array) -> void:
	var line := ""
	for a in args:
		line += str(a)
	if err:
		printerr(line)
	else:
		print(line)
	if _probe_log == null and ProjectSettings.has_setting("mwgodot/probe/log"):
		_probe_log = FileAccess.open(str(ProjectSettings.get_setting("mwgodot/probe/log")), FileAccess.WRITE)
	if _probe_log != null:
		_probe_log.store_line(line)
		_probe_log.flush()

func _probe_print(...args: Array) -> void:
	_probe_out(false, args)

func _probe_printerr(...args: Array) -> void:
	_probe_out(true, args)

func _probe_has_env(name: String) -> bool:
	return ProjectSettings.has_setting("mwgodot/probe/env/" + name) or OS.has_environment(name)
"""

func _ready() -> void:
	var path := str(ProjectSettings.get_setting("mwgodot/probe/script", ""))
	if path.is_empty():
		push_error("probe_runner: brak mwgodot/probe/script")
		get_tree().quit(2)
		return
	var src := FileAccess.get_file_as_string(path)
	if src.is_empty():
		push_error("probe_runner: nie można odczytać %s" % path)
		get_tree().quit(2)
		return
	var s := adapt(src)
	var gd := GDScript.new()
	gd.source_code = s
	var err := gd.reload()
	if err != OK:
		push_error("probe_runner: błąd kompilacji dostosowanej sondy %s (%s)" % [path, error_string(err)])
		get_tree().quit(2)
		return
	print("PROBE_RUNNER ", path)
	var n: Node = gd.new()
	n.name = "Probe"
	add_child(n)

static func adapt(src: String) -> String:
	var s := src.replace("extends SceneTree", "extends Node")
	var rx := RegEx.new()
	# niekwalifikowane odwołania do SceneTree (bez kropki przed nazwą)
	for pair in [["(?<![\\w.])process_frame\\b", "get_tree().process_frame"],
			["(?<![\\w.])physics_frame\\b", "get_tree().physics_frame"],
			["(?<![\\w.])quit\\(", "get_tree().quit("],
			["(?<![\\w.])create_timer\\(", "get_tree().create_timer("],
			["(?<![\\w.])paused\\b", "get_tree().paused"],
			["(?<![\\w.])print\\(", "_probe_print("],
			["(?<![\\w.])printerr\\(", "_probe_printerr("],
			["OS\\.get_cmdline_user_args\\(\\)", "_probe_args()"],
			["OS\\.get_environment\\(", "_probe_env("],
			["OS\\.has_environment\\(", "_probe_has_env("]]:
		rx.compile(pair[0])
		s = rx.sub(s, pair[1], true)
	return s + HELPERS
