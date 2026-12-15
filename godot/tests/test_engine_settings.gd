extends SceneTree
## Ustawienia silnika zależne od wersji Godota (migracja 4.7 → 4.8): zachowanie gry bez zmian.
## Godot 4.8 włącza domyślnie wbudowany skrót pełnego ekranu (Alt+Enter, GH-39708) – gra steruje trybem okna sama
## (ustawienia window_mode), więc skrót jest wyłączony jak w 4.7.

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	var key := "display/window/size/enable_toggle_fullscreen_shortcut"
	if ProjectSettings.has_setting(key):
		check(ProjectSettings.get_setting(key) == false, "wbudowany skrót pełnego ekranu wyłączony (jak 4.7)")
	var v := Engine.get_version_info()
	print("RESULT ", JSON.stringify({"test": "engine_settings", "checks": checks, "failures": failures,
		"godot": "%d.%d.%d" % [v.major, v.minor, v.patch]}))
	quit(1 if failures.size() > 0 else 0)
