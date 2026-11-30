extends RefCounted
## Ustawienia skryptów OpenMW (strona „Scripts” okna opcji) przeniesione do GDScript: strony i grupy jak
## I.Settings.registerPage/registerGroup w files/data/scripts/omw/camera/settings.lua (OMWCamera) i
## omw/input/settings.lua (OMWControls), wartości jak storage.playerSection(grupa) z permanentStorage = true
## (OpenMW: player_storage.bin, niezależny od zapisu gry). Plik player_storage.json obok ustawień z gry (zapis
## atomowy przy zmianie); --player-storage=PLIK – inny plik; przebiegi testowe (-s) bez pliku trzymają wartości
## w pamięci. alwaysRun – wspólne z ustawieniem portu always_run (przełącznik AlwaysRun, launcher).
## Teksty z l10n OMWCamera / OMWControls (części OpenMW). Argumenty rendererów (disabled, min/max) jak
## updateRendererArgument w skryptach.

signal changed(group: String, key: String)

const L10n := preload("res://scripts/mw/mw_l10n.gd")

## [klucz strony, kontekst l10n, nazwa, opis, [grupy]]; grupa: [klucz, nazwa, kolejność, [ustawienia]];
## ustawienie: [klucz, renderer (checkbox|number), nazwa l10n, opis l10n, domyślna].
const PAGES := [
	["OMWCamera", "OMWCamera", "Camera", "settingsPageDescription", [
		["SettingsOMWCameraThirdPerson", "thirdPersonSettings", 0, [
			["maxDistance", "number", "maxDistance", "maxDistanceDescription", 800.0],
			["viewOverShoulder", "checkbox", "viewOverShoulder", "viewOverShoulderDescription", false],
			["shoulderOffsetX", "number", "shoulderOffsetX", "shoulderOffsetXDescription", 30.0],
			["shoulderOffsetY", "number", "shoulderOffsetY", "shoulderOffsetYDescription", -10.0],
			["autoSwitchShoulder", "checkbox", "autoSwitchShoulder", "autoSwitchShoulderDescription", false],
			["zoomOutWhenMoveCoef", "number", "zoomOutWhenMoveCoef", "zoomOutWhenMoveCoefDescription", 20.0],
			["previewIfStandStill", "checkbox", "previewIfStandStill", "previewIfStandStillDescription", false],
			["deferredPreviewRotation", "checkbox", "deferredPreviewRotation", "deferredPreviewRotationDescription", false],
			["ignoreNC", "checkbox", "ignoreNC", "ignoreNCDescription", false],
			["move360", "checkbox", "move360", "move360Description", false],
			["move360TurnSpeed", "number", "move360TurnSpeed", "move360TurnSpeedDescription", 5.0],
			["slowViewChange", "checkbox", "slowViewChange", "slowViewChangeDescription", false],
			["povAutoSwitch", "checkbox", "povAutoSwitch", "povAutoSwitchDescription", false],
		]],
		["SettingsOMWCameraHeadBobbing", "headBobbingSettings", 1, [
			["enabled", "checkbox", "headBobbing_enabled", "headBobbing_enabledDescription", false],
			["step", "number", "headBobbing_step", "headBobbing_stepDescription", 90.0],
			["height", "number", "headBobbing_height", "headBobbing_heightDescription", 3.0],
			["roll", "number", "headBobbing_roll", "headBobbing_rollDescription", 0.2],
		]],
	]],
	["OMWControls", "OMWControls", "ControlsPage", "ControlsPageDescription", [
		["SettingsOMWControls", "MovementSettings", 0, [
			["alwaysRun", "checkbox", "alwaysRun", "alwaysRunDescription", false],
			["toggleSneak", "checkbox", "toggleSneak", "toggleSneakDescription", false],
			["smoothControllerMovement", "checkbox", "smoothControllerMovement", "smoothControllerMovementDescription", true],
		]],
	]],
]

var values := {}                  # grupa → {klucz: wartość} (tylko zmienione względem domyślnych)
var path := ""
var main = null                   # main.gd – alwaysRun ↔ settings.always_run

func setup(m, file_path: String) -> void:
	main = m
	path = file_path
	values = {}
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary and d.get("sections") is Dictionary:
		for g in d.sections:
			if d.sections[g] is Dictionary:
				values[g] = (d.sections[g] as Dictionary).duplicate(true)

func page_l10n(page: Array) -> String:
	return String(page[1])

static func find_setting(group: String, key: String) -> Array:
	for p in PAGES:
		for g in p[4]:
			if String(g[0]) == group:
				for s in g[3]:
					if String(s[0]) == key:
						return s
	return []

static func default_of(group: String, key: String):
	var s := find_setting(group, key)
	return s[4] if not s.is_empty() else null

func get_value(group: String, key: String):
	if group == "SettingsOMWControls" and key == "alwaysRun" and main != null:
		return bool(main.settings.get("always_run", false))
	var g: Dictionary = values.get(group, {})
	if g.has(key):
		return g[key]
	return default_of(group, key)

## storage section:set – zapis i powiadomienie (subscribe); wartość liczbowa przycięta do min/max argumentu.
func set_value(group: String, key: String, v) -> void:
	var s := find_setting(group, key)
	if s.is_empty():
		return
	if String(s[1]) == "number":
		var a := argument(group, key)
		v = clampf(float(v), float(a.get("min", -INF)), float(a.get("max", INF)))
	else:
		v = bool(v)
	if group == "SettingsOMWControls" and key == "alwaysRun" and main != null:
		main.settings["always_run"] = v
		if main.player != null and main.player.controller != null:
			main.player.controller.always_run = v
		if main.has_method("save_ingame_settings"):
			main.save_ingame_settings({"always_run": v})
		changed.emit(group, key)
		return
	if not values.has(group):
		values[group] = {}
	values[group][key] = v
	save()
	changed.emit(group, key)

## Reset grupy (przycisk „Reset” grupy: wartości domyślne).
func reset_group(group: String) -> void:
	for p in PAGES:
		for g in p[4]:
			if String(g[0]) == group:
				for s in g[3]:
					set_value(group, String(s[0]), s[4])

## updateRendererArgument (camera/settings.lua: updateViewOverShoulderDisabled, updateHeadBobbingDisabled).
func argument(group: String, key: String) -> Dictionary:
	match group:
		"SettingsOMWCameraThirdPerson":
			if key == "maxDistance":
				return {"min": 30.0, "max": 2400.0}
			if key in ["shoulderOffsetX", "shoulderOffsetY", "autoSwitchShoulder", "zoomOutWhenMoveCoef"]:
				return {"disabled": not bool(get_value(group, "viewOverShoulder"))}
			if key == "move360TurnSpeed":
				return {"disabled": not bool(get_value(group, "move360"))}
		"SettingsOMWCameraHeadBobbing":
			var off := not bool(get_value(group, "enabled"))
			match key:
				"step": return {"disabled": off, "min": 1.0}
				"height": return {"disabled": off}
				"roll": return {"disabled": off, "min": 0.0, "max": 90.0}
	return {}

func save() -> bool:
	if path.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"format": "mwgodot-player-storage", "version": 1, "sections": values}, " "))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK

## Tekst l10n strony/grupy/ustawienia (kontekst strony).
static func text(ctx: String, key: String) -> String:
	return L10n.ctx_text(ctx, key, key)
