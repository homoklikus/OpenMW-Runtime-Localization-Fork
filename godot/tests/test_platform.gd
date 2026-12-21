extends SceneTree
## Etap 11B: rozszerzenie mw_platform (gdextension_platform) – obejście zawieszenia przy zamykaniu w Godocie 4.8
## na Waylandzie. Zakres: tylko Linux, Godot 4.8.x, DisplayServer „Wayland”, poza edytorem, bez
## MWGODOT_WAYLAND_EXIT_FIX=0. Test sprawdza, że rozszerzenie jest załadowane niezależnie od Lua i że poza
## Waylandem (headless, X11) obejście się nie włącza. Działanie na Waylandzie – .mwgodot-e11/job_exit_diag.sh na RTX.

var checks := 0
var failures: Array = []

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		print("FAIL: ", what)

func _initialize() -> void:
	check(ClassDB.class_exists("MWPlatform"), "klasa MWPlatform (rozszerzenie mw_platform załadowane)")
	if ClassDB.class_exists("MWPlatform"):
		var st := String(ClassDB.class_call_static("MWPlatform", "wayland_exit_fix_status"))
		var drv := DisplayServer.get_name()
		var v := Engine.get_version_info()
		if OS.get_name() != "Linux":
			check(st == "nie Linux", "poza Linuksem obejście wyłączone (%s)" % st)
		elif OS.get_environment("MWGODOT_WAYLAND_EXIT_FIX") == "0":
			check(st.begins_with("wyłączone"), "wyłącznik MWGODOT_WAYLAND_EXIT_FIX=0 (%s)" % st)
		elif int(v.major) != 4 or int(v.minor) != 8:
			check(st == "inna wersja Godota niż 4.8", "inna wersja silnika – obejście wyłączone (%s)" % st)
		elif drv != "Wayland":
			check(st == "sterownik inny niż Wayland", "sterownik %s – obejście wyłączone (%s)" % [drv, st])
		else:
			check(st == "aktywne przy zamykaniu", "Wayland, Godot 4.8 – obejście aktywne przy zamykaniu (%s)" % st)
		print("MWPLATFORM ", drv, " → ", st)
	# niezależność od Lua: mw_platform nie wymaga klasy MWLuaRuntime i odwrotnie
	check(FileAccess.file_exists("res://mw_platform.gdextension"), "plik mw_platform.gdextension")
	print("RESULT ", JSON.stringify({"test": "platform", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
