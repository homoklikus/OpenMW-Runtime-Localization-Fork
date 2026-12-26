extends Node
## Kontroler gracza dla MWActor: akcje wejścia (ruch, bieg, skok, latanie), rozglądanie myszą i kamera (mw_camera.gd:
## pierwsza i trzecia osoba, podgląd, vanity – jak OpenMW 0.51).

const CameraScript := preload("res://scripts/mw/mw_camera.gd")

var actor: CharacterBody3D
var cam: Camera3D
var mouse_sens := 0.0025
var camera_y_multiplier := 1.0          # [Input] camera y multiplier
var invert_y := false
var invert_x := false               # [Input] invert x axis
var diag = null                     # mw_look_diag.gd (main.look_diag)
var allowed: Callable = Callable()   # etap 9: blokady sterowania ze skryptów (main.control_allowed)
var always_run := false             # ustawienie alwaysRun (playercontrols.lua: run = Run ~= alwaysRun)
var auto_move := false              # A_AutoMove (playercontrols.lua: ruch do przodu do pierwszego ruchu przód/tył)
var camera = null                   # mw_camera.gd
var _sneak_down := false
## Etap 11B: sterowanie gracza należy do Lua (mechanics.json „player_controls”: input/playercontrols.lua,
## mechanics/playercontroller.lua) – wejście czytają skrypty, ruch przychodzi z self.controls przez
## Actors::updateLuaControls (MWLuaRuntime.update_lua_controls). null – sterowanie GDScript (gra bez Lua).
var lua_host = null
var rot_input := Vector2.ZERO       # Movement::mRotation gracza z myszy/pada: x – [0] pochylenie, y – [2] obrót
var lua_use := {}                   # ostatnie sterowanie „use” (attacking, attackType) – main.lua_player_use
var lua_control_frames := 0         # klatki z zastosowanym sterowaniem Lua (test jednokrotnego wykonania)

func _ok(kind: String) -> bool:
	return not allowed.is_valid() or bool(allowed.call(kind))

func attach(a: CharacterBody3D) -> void:
	actor = a
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.position.y = 1.65
	cam.far = 4000.0
	a.add_child(cam)
	cam.current = true
	camera = CameraScript.new()
	camera.name = "Camera"
	add_child(camera)
	camera.setup(a, cam)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## main.mechanic_ran (test_mechanics_owner / test_lua_controls: każda mechanika wykonywana jedną stroną).
func _ran(side: String) -> void:
	var m = camera.main if camera != null else null
	if m != null and m.has_method("mechanic_ran"):
		m.mechanic_ran("player_controls", side)

func lua_controls() -> bool:
	return lua_host != null and lua_host.enabled

func control(a, _delta: float) -> void:
	if lua_controls():
		return                               # ruch z self.controls – lua_frame() po onFrame skryptów (main.gd)
	_ran("gdscript")
	if not _ok("controls"):          # DisablePlayerControls: bez ruchu i skoku (rozglądanie wg …Looking)
		a.move_input = Vector2.ZERO
		a.want_run = false
		a.want_jump = false
		return
	a.move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var run_pressed := Input.is_action_pressed("run")
	# smoothmovement.lua (smoothControllerMovement): gałka pada – wolny ruch to chód (×2), dalej bieg z prędkością
	# dopasowaną do chodu; akcje ruchu z wartości gałki, gdy > 0
	var smooth := _smooth_movement(a)
	if not smooth.is_empty():
		var sm: Vector2 = smooth.move
		var mv: Vector2 = a.move_input
		mv.x = sm.x if absf(sm.x) > 0.0 else mv.x
		mv.y = sm.y if absf(sm.y) > 0.0 else mv.y
		a.move_input = mv
	# processMovement: ruch przód/tył wyłącza AutoMove; bez niego AutoMove daje pełny ruch do przodu
	if a.move_input.y != 0.0:
		auto_move = false
	elif auto_move:
		a.move_input.y = -1.0
	if not smooth.is_empty() and (smooth.move as Vector2).length_squared() > 0.0:
		a.want_run = bool(smooth.run) != always_run         # ignore always run (bindAction 'Run')
	else:
		a.want_run = run_pressed != always_run
	# toggleSneak: przełącznik (ToggleSneak) zamiast przytrzymania
	var sneak_down := InputMap.has_action("sneak") and Input.is_action_pressed("sneak")
	if not _setting("toggleSneak"):
		a.want_sneak = sneak_down
	elif sneak_down and not _sneak_down:          # wyzwalacz ToggleSneak przy wciśnięciu
		a.want_sneak = not a.want_sneak
	_sneak_down = sneak_down
	if a.want_sneak:
		a.want_run = false
	if Input.is_action_just_pressed("jump") and _ok("jumping") and not pad_cycle_combo():
		a.want_jump = true
	if camera != null:
		camera.move360_controls(a, _delta)

## Actors::updateLuaControls dla gracza (isPlayer = true): stan Movement i flag → self.controls zmienione przez
## skrypty w tej klatce zastępują ruch, obrót (pitchChange/yawChange), bieg, skradanie, skok i atak; obrót z myszy
## (mRotation) wraca do controls.pitchChange/yawChange (stosowany w następnej klatce, gdy Lua zmienia sterowanie –
## jak w OpenMW). Potem CharacterController: obrót postaci i oka, skok przy ruchu.
## Raz na klatkę Lua (po LuaManager::synchronizedUpdate, przed fizyką – jak Actors::update w OpenMW).
func lua_frame() -> void:
	if not lua_controls() or actor == null:
		return
	_lua_control(actor)
	_ran("lua")

func _lua_control(a) -> void:
	var rt = lua_host.runtime
	var st := {"side": a.move_input.x, "move": -a.move_input.y, "jump": a.want_jump, "rotX": rot_input.x,
		"rotZ": rot_input.y, "run": a.want_run, "sneak": a.want_sneak, "attacking": bool(lua_use.get("attacking", false))}
	rot_input = Vector2.ZERO
	var r: Dictionary = rt.update_lua_controls("player", true, st)
	if r.is_empty():
		return
	rt.reset_lua_jump("player")              # Actors::update po CharacterController: skok przetworzony → mJump = false
	if bool(r.changed):
		lua_control_frames += 1
		a.move_input = Vector2(float(r.side), -float(r.move)).limit_length(1.0)
		a.want_run = bool(r.run)
		a.want_sneak = bool(r.sneak)
		if bool(r.jump):
			a.want_jump = true
		lua_use = {"attacking": bool(r.attacking), "attackType": String(r.attackType)}
		if camera != null and camera.main != null and camera.main.has_method("lua_player_use"):
			camera.main.lua_player_use(bool(r.attacking))
	var rz := float(r.rotZ)
	var rx := float(r.rotX)
	if rz != 0.0:
		actor.rotate_y(-rz)                  # mRotation[2] – zgodnie ze wskazówkami zegara (Lua yawChange)
	if rx != 0.0:
		cam.rotation.x = clampf(cam.rotation.x - rx, -1.5, 1.5)

func _setting(key: String) -> bool:
	var m = camera.main if camera != null else null
	var ss = m.get("script_settings") if m != null else null
	if ss != null:
		return bool(ss.get_value("SettingsOMWControls", key))
	return bool(preload("res://scripts/mw/mw_script_settings.gd").default_of("SettingsOMWControls", key))

## computeSmoothMovement / remapToWalkRun: {move, run} z lewej gałki aktywnego pada albo {} (brak, wyłączone).
func _smooth_movement(a) -> Dictionary:
	if not _setting("smoothControllerMovement"):
		return {}
	var GP = load("res://scripts/mw/mw_gamepad.gd")
	var dev: int = GP.active_device
	if dev == GP.NO_DEVICE:
		return {}
	var v := Vector2(GP.dead(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)), GP.dead(Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)))
	return remap_walk_run(v, bool(a.want_sneak) or not a.is_on_floor() or bool(a.swimming),
			float(a.walk_speed) / maxf(float(a.run_speed), 0.001))

## remapToWalkRun: zawsze bieg przy skradaniu, w powietrzu i w wodzie; poniżej połowy wychylenia chód (×2).
static func remap_walk_run(v: Vector2, always: bool, walk_over_run: float) -> Dictionary:
	if always:
		return {"move": v, "run": true}
	var speed := v.length()
	if speed < 0.5:
		return {"move": v * 2.0, "run": false}
	var ratio := 2.0 * (speed - 0.5) * (1.0 - walk_over_run) + walk_over_run
	return {"move": v.normalized() * minf(1.0, ratio), "run": true}

## BindingsManager::actionValueChanged: z padem skok przy wciśniętym „broń”/„magia” to Cycle*Left, nie skok.
static func pad_cycle_combo() -> bool:
	var pad := false
	for d in Input.get_connected_joypads():
		if Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > 0.6 or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.6:
			pad = true
	return pad and (Input.is_action_pressed("ready_weapon") or Input.is_action_pressed("ready_magic"))

func _process(delta: float) -> void:
	if camera != null:
		camera.frame(delta)

## Obrót widoku (mysz, prawa gałka): w podglądzie i vanity obraca kamerę (World::vanityRotateCamera), inaczej gracza.
func look(yaw: float, pitch: float) -> void:
	if camera != null and camera.rotate_view(-yaw, -pitch):
		return
	if not _ok("looking"):
		if lua_controls() and camera != null:
			camera.deferred_disabled = true  # World::disableDeferredPreviewRotation
		return
	if lua_controls():
		rot_input += Vector2(pitch, yaw)     # Player::yaw/pitch: movement.mRotation += (MouseManager::mouseMoved)
		return
	actor.rotate_y(-yaw)
	cam.rotation.x = clampf(cam.rotation.x - pitch, -1.5, 1.5)

static func _bound(e: InputEvent) -> bool:
	for a in InputMap.get_actions():
		if not String(a).begins_with("ui_") and e.is_action(a):
			return true
	return false

func _input(e: InputEvent) -> void:
	# MouseManager::mouseMoved zeruje czas bezczynności; klawisze i przyciski myszy – tylko przypisane do akcji
	# (BindingsManager::actionValueChanged – zmiana wartości kanału)
	if (e is InputEventKey or e is InputEventMouseButton) and (e.is_echo() or not _bound(e)):
		pass
	elif camera != null and (e is InputEventMouseMotion or e is InputEventKey or e is InputEventMouseButton \
			or e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.2)):
		camera.note_input()

func _unhandled_input(e: InputEvent) -> void:
	if actor == null:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var yaw: float = e.relative.x * (-1.0 if invert_x else 1.0) * mouse_sens
		var dy: float = e.relative.y * (-1.0 if invert_y else 1.0)
		var p0 := cam.rotation.x
		look(yaw, dy * mouse_sens * camera_y_multiplier)
		if diag != null:
			diag.add("mouse", yaw, cam.rotation.x - p0, {"relative": e.relative})
	elif camera != null and e is InputEventMouseButton and (e as InputEventMouseButton).pressed \
			and (e.is_action("zoom_in") or e.is_action("zoom_out")):
		# ZoomIn / ZoomOut (kółko): zoomInOut ± 1 na ząbek
		camera.add_zoom(1.0 if e.is_action("zoom_in") else -1.0)
	elif camera != null and e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo \
			and (e.is_action("zoom_in") or e.is_action("zoom_out")):
		camera.add_zoom(1.0 if e.is_action("zoom_in") else -1.0)
	elif e.is_action_pressed("toggle_fly"):
		actor.fly = not actor.fly
