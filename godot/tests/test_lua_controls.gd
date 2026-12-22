extends SceneTree
## Etap 11B, blok A: kamera i sterowanie z wbudowanych skryptów OpenMW 0.51 (camera/*.lua, input/playercontrols.lua,
## actionbindings.lua, smoothmovement.lua, gamepadcontrols.lua, mechanics/playercontroller.lua):
##  * właściciele mechanik „camera” i „player_controls” = Lua, kontroler i logika kamery GDScript nie działają;
##  * self.controls (Actors::updateLuaControls): ruch, obrót yawChange/pitchChange, nadpisanie I.Controls;
##  * klawiatura (akcje → zdarzenia onInputAction, akcje Range/Boolean z isActionPressed), skok, przełączenie broni
##    (Actor.setStance), atak (controls.use), mysz (Movement::mRotation → controls), pad (smoothmovement);
##  * kamera: tryb statyczny z setStaticPosition, podgląd TogglePOV i powrót, zoom (ZoomIn → Zoom3rdPerson),
##    przejście ogniskowej, getViewTransform, przesunięcie projekcji, I.Camera;
##  * strony ustawień Lua (OMWCamera, OMWControls) w oknie opcji (LuaAdapter) – zmiana ustawienia działa w skrypcie.
## godot --path godot -s res://tests/test_lua_controls.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
var logbuf := PackedStringArray()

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
		logbuf.append_array(lh.take_log())

func _phys(n: int) -> void:
	for i in n:
		await physics_frame
	logbuf.append_array(lh.take_log())

func PS(code: String):
	return lh.runtime.run_local_snippet("player", code)

func _action(a: String, pressed: bool, strength := 1.0) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = pressed
	e.strength = strength
	Input.parse_input_event(e)

func _lua_errors() -> Array:
	var out := []
	for l in logbuf:
		if l.contains("Lua error") or l.contains("[E]"):
			out.append(l)
	return out

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	var pc = main.player.controller
	var cam = main.player_camera()
	# --- właściciele i skrypty
	for sc in ["scripts/omw/camera/camera.lua", "scripts/omw/camera/settings.lua", "scripts/omw/input/settings.lua",
			"scripts/omw/input/playercontrols.lua", "scripts/omw/input/actionbindings.lua",
			"scripts/omw/input/smoothmovement.lua", "scripts/omw/input/gamepadcontrols.lua",
			"scripts/omw/mechanics/playercontroller.lua"]:
		check(lh.builtin_scripts.has(sc), "wbudowany skrypt włączony: " + sc)
	check(main.lua_owns("camera") and main.lua_owns("player_controls"), "camera i player_controls należą do Lua")
	check(pc.lua_host == lh and pc.lua_controls(), "kontroler gracza czyta self.controls")
	check(cam.lua_owned, "kamera portu: tylko część MWRender::Camera")
	check(PS("return require('openmw.interfaces').Controls ~= nil and require('openmw.interfaces').Camera ~= nil and require('openmw.interfaces').GamepadControls ~= nil") == true,
		"interfejsy I.Controls, I.Camera, I.GamepadControls")
	check(PS("local s=require('openmw.self'); return s.ATTACK_TYPE.Any == 1 and s.ATTACK_TYPE.Thrust == 4") == true, "self.ATTACK_TYPE")
	check(_lua_errors().is_empty(), "start bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])

	# --- jednokrotne wykonanie (co klatkę jedna strona)
	main.mechanic_runs.clear()
	await _phys(20)
	await _frames(10)
	check(int(main.mechanic_runs.get("player_controls:lua", 0)) > 0 and int(main.mechanic_runs.get("player_controls:gdscript", 0)) == 0,
		"sterowanie: tylko Lua (%s)" % [main.mechanic_runs])
	check(int(main.mechanic_runs.get("camera:lua", 0)) > 0 and int(main.mechanic_runs.get("camera:gdscript", 0)) == 0,
		"kamera: logika tylko w camera.lua (%s)" % [main.mechanic_runs])

	# --- klawiatura: MoveForward (akcja Range z isActionPressed) → controls.movement → ruch
	var p0: Vector3 = main.player.global_position
	var fwd: Vector3 = -main.player.global_transform.basis.z
	Input.action_press("move_forward")
	await _phys(30)
	check(float(PS("return require('openmw.input').getRangeActionValue('MoveForward')")) == 1.0, "MoveForward = 1 przy wciśniętym klawiszu")
	check(float(PS("return require('openmw.self').controls.movement")) == 1.0, "self.controls.movement = 1")
	var moved: Vector3 = main.player.global_position - p0
	check(moved.dot(fwd) > 0.2, "gracz idzie do przodu z klawiatury przez Lua (%.2f m)" % moved.dot(fwd))
	Input.action_release("move_forward")
	await _phys(10)
	check(float(PS("return require('openmw.self').controls.movement")) == 0.0, "po puszczeniu movement = 0")
	check(main.player.move_input == Vector2.ZERO, "po puszczeniu bez ruchu (%s)" % [main.player.move_input])

	# --- gamepad: lewa gałka → oś MoveForwardBackward (actionbindings.lua: getAxisValue) → controls.movement;
	# prawa gałka → obrót gracza (ControllerManager → Player::yaw → controls.yawChange)
	# Input.joy_connection_changed nie jest dostępne ze skryptu: aktywny pad wybierany przez mw_gamepad
	# (refresh_device z metadaną test_device = urządzenie 0) – zdarzenia pada w akcjach przypięte do urządzenia 0
	main.gamepad.set_meta("test_device", 0)
	main.gamepad.refresh_device()
	var jm := InputEventJoypadMotion.new()
	jm.device = 0
	jm.axis = JOY_AXIS_LEFT_Y
	jm.axis_value = 1.0              # do tyłu: z klawiatury gracz doszedł do przeszkody przed sobą
	Input.parse_input_event(jm)
	var pp0: Vector3 = main.player.global_position
	var pfwd: Vector3 = -main.player.global_transform.basis.z
	await _phys(30)
	check(float(PS("return require('openmw.input').getAxisValue(require('openmw.input').CONTROLLER_AXIS.MoveForwardBackward)")) > 0.9,
		"oś MoveForwardBackward z lewej gałki (%s)" % [PS("return require('openmw.input').getAxisValue(require('openmw.input').CONTROLLER_AXIS.MoveForwardBackward)")])
	check(float(PS("return require('openmw.self').controls.movement")) < -0.9, "gałka: self.controls.movement ≈ −1 (%s)" % [PS("return require('openmw.self').controls.movement")])
	check((main.player.global_position - pp0).dot(-pfwd) > 0.2, "gracz idzie do tyłu z gałki pada przez Lua (%.2f m)" % (main.player.global_position - pp0).dot(-pfwd))
	jm = InputEventJoypadMotion.new()
	jm.device = 0
	jm.axis = JOY_AXIS_LEFT_Y
	jm.axis_value = 0.0
	Input.parse_input_event(jm)
	await _phys(10)
	check(float(PS("return require('openmw.self').controls.movement")) == 0.0, "gałka puszczona: movement = 0")
	var ryp: float = main.player.rotation.y
	var rs := InputEventJoypadMotion.new()
	rs.device = 0
	rs.axis = JOY_AXIS_RIGHT_X
	rs.axis_value = 1.0
	Input.parse_input_event(rs)
	await _phys(20)
	rs = InputEventJoypadMotion.new()
	rs.device = 0
	rs.axis = JOY_AXIS_RIGHT_X
	rs.axis_value = 0.0
	Input.parse_input_event(rs)
	await _phys(5)
	var dyaw := wrapf(ryp - main.player.rotation.y, -PI, PI)
	check(absf(dyaw) > 0.05, "prawa gałka obraca gracza (%.3f rad)" % dyaw)
	main.gamepad.remove_meta("test_device")
	main.gamepad.refresh_device()
	# gracz wraca na miejsce sprzed próby pada (cofnięty stał obok NPC sprawdzanego niżej i blokował mu drogę)
	main.player.global_position = pp0
	main.player.rotation.y = ryp
	await _phys(3)

	# --- self.controls z innego skryptu (I.Controls.overrideMovementControls) i obrót yawChange
	var ry0: float = main.player.rotation.y
	PS("local I=require('openmw.interfaces'); I.Controls.overrideMovementControls(true); local s=require('openmw.self'); s.controls.sideMovement = 1; s.controls.yawChange = 0.5")
	await _phys(3)
	check(is_equal_approx(wrapf(ry0 - main.player.rotation.y, -PI, PI), 0.5), "yawChange 0,5 rad obraca gracza raz (%.3f)" % wrapf(ry0 - main.player.rotation.y, -PI, PI))
	check(main.player.move_input.x > 0.9, "sideMovement z nadpisanego sterowania (%s)" % [main.player.move_input])
	await _phys(5)
	check(is_equal_approx(wrapf(ry0 - main.player.rotation.y, -PI, PI), 0.5), "obrót nie powtarza się bez zmiany controls")
	PS("local I=require('openmw.interfaces'); local s=require('openmw.self'); s.controls.sideMovement = 0; I.Controls.overrideMovementControls(false)")
	await _phys(3)

	# --- mysz: Player::yaw → mRotation → controls.yawChange (opóźnienie jednej klatki, jak w OpenMW)
	var ry1: float = main.player.rotation.y
	pc.look(0.2, 0.0)
	await _phys(4)
	check(is_equal_approx(wrapf(ry1 - main.player.rotation.y, -PI, PI), 0.2), "ruch myszy obraca gracza dokładnie raz (%.3f)" % wrapf(ry1 - main.player.rotation.y, -PI, PI))

	# --- skok: akcja Jump → onInputAction → wyzwalacz Jump (playercontrols.lua) → controls.jump
	for i in 120:
		if main.player.is_on_floor():
			break
		await physics_frame
	var sent0: int = lh.actions_sent
	_action("jump", true)
	await _frames(2)
	_action("jump", false)
	var jumped := false
	for i in 30:
		await physics_frame
		if bool(main.player.jumping) or main.player.velocity.y > 0.5:
			jumped = true
			break
	check(lh.actions_sent > sent0, "zdarzenie akcji do Lua (LuaManager::inputEvent Action)")
	check(jumped, "skok gracza z wyzwalacza Lua (na ziemi: %s, akcje: %d)" % [main.player.is_on_floor(), lh.actions_sent - sent0])
	await _phys(60)

	# --- ToggleWeapon → Actor.setStance(Weapon); Use → controls.use (zamach i cios)
	main.weapon_drawn = false
	main.magic_ready = false
	var sent1: int = lh.actions_sent
	_action("ready_weapon", true)
	await _frames(3)
	_action("ready_weapon", false)
	await _frames(3)
	check(main.weapon_drawn and int(PS("return require('openmw.types').Actor.getStance(require('openmw.self'))")) == 1,
		"ToggleWeapon przez playercontrols.lua → postawa broni")
	main.mechanic_runs.clear()
	_action("attack", true)
	await _phys(4)
	await _frames(2)
	check(int(PS("return require('openmw.self').controls.use")) == 1, "Use → self.controls.use = Any")
	check(main._attack_hold >= 0.0 or main.weapon_anim_active(), "atak: zamach rozpoczęty (setAttackingOrSpell)")
	_action("attack", false)
	await _phys(4)
	await _frames(2)
	check(int(PS("return require('openmw.self').controls.use")) == 0, "puszczenie Use → NoAttack")
	check(int(main.mechanic_runs.get("player_controls:lua_use", 0)) == 2, "atak: początek i koniec raz (%s)" % [main.mechanic_runs])
	_action("ready_weapon", true)
	await _frames(3)
	_action("ready_weapon", false)
	await _frames(3)
	check(not main.weapon_drawn, "ToggleWeapon ponownie → postawa Nothing")
	PS("require('openmw.types').Actor.setStance(require('openmw.self'), 2)")
	await _frames(2)
	check(main.magic_ready == not main.selected_magic().is_empty(), "setStance(Spell) tylko z wybranym czarem (%s)" % main.magic_ready)
	PS("require('openmw.types').Actor.setStance(require('openmw.self'), 0)")
	var bad = PS("require('openmw.types').Actor.setStance(require('openmw.self'), 7)")
	check(bad is Dictionary and String(bad.get("__error", "")).contains("Incorrect stance"), "setStance: błędna postawa (%s)" % [bad])

	# --- self.controls aktora (NPC): enableAI(false), ruch, obrót, postawa i atak z Lua
	var npc: Node3D = null
	for n in main.ai.actor_nodes():
		var nf: Dictionary = main.combat.fighter_of(n)
		if String(n.get_meta("mw_actor", "")) == "npc" and not nf.is_empty() and not main.combat.is_dead(nf) \
				and lh.runtime.run_local_snippet(String(n.get_meta("mw_sid")), "return 1") == 1:
			npc = n
			break
	check(npc != null, "NPC ze skryptem lokalnym")
	if npc != null:
		var nsid := String(npc.get_meta("mw_sid"))
		var NS := func(code: String): return lh.runtime.run_local_snippet(nsid, code)
		var np0 := npc.global_position
		var nr0 := npc.rotation.y
		var sk0: int = main.ai.lua_ai_skipped
		NS.call("local s=require('openmw.self'); s:enableAI(false); s.controls.movement = 1; s.controls.yawChange = 0.3")
		await _phys(32)                  # czas symulacji (klatki fizyki), niezależnie od liczby klatek okna
		check(lh.runtime.actor_ai_disabled(nsid) and main.ai.lua_ai_skipped > sk0, "self:enableAI(false) wyłącza pakiety AI aktora")
		check(is_equal_approx(wrapf(nr0 - npc.rotation.y, -PI, PI), 0.3), "yawChange obraca NPC raz (%.3f)" % wrapf(nr0 - npc.rotation.y, -PI, PI))
		var nmv: Vector3 = npc.global_position - np0
		check(nmv.length() > 0.3 and nmv.dot(-npc.global_transform.basis.z) > 0.0, "NPC idzie do przodu ze self.controls (%.2f m)" % nmv.length())
		NS.call("local s=require('openmw.self'); s.controls.movement = 0")
		await _frames(3)
		check(float(NS.call("return require('openmw.self').controls.movement")) == 0.0, "controls aktora odczytują stan ruchu")
		NS.call("require('openmw.types').Actor.setStance(require('openmw.self'), 1)")
		await _frames(3)
		check(main.ai.draw_state(npc) == 1 and int(NS.call("return require('openmw.types').Actor.getStance(require('openmw.self'))")) == 1, "setStance NPC → broń")
		await _frames(40)
		main.mechanic_runs.clear()
		NS.call("local s=require('openmw.self'); s.controls.use = s.ATTACK_TYPE.Slash")
		await _frames(6)
		var anim_ok: bool = npc.has_meta("mw_weapon_anim") and int(npc.get_meta("mw_weapon_anim").state) != 0
		check((bool(npc.get_meta("mw_attack", false)) or npc.has_meta("mw_lua_attack_t0")) and String(npc.get_meta("mw_attack_type", "")) == "slash",
			"controls.use NPC → zamach (slash, animacja broni: %s)" % anim_ok)
		NS.call("local s=require('openmw.self'); s.controls.use = s.ATTACK_TYPE.NoAttack")
		await _frames(4)
		check(not bool(npc.get_meta("mw_attack", false)) and not npc.has_meta("mw_lua_attack_t0"), "NoAttack → puszczenie ciosu")
		check(int(main.mechanic_runs.get("npc_controls:lua_use", 0)) == 2, "atak NPC: początek i koniec raz (%s)" % [main.mechanic_runs])
		NS.call("local s=require('openmw.self'); require('openmw.types').Actor.setStance(s, 0); s:enableAI(true)")
		await _frames(3)
		check(not lh.runtime.actor_ai_disabled(nsid), "self:enableAI(true)")

	# --- pad: smoothmovement.lua – mała wychyłka to chód, pełna to bieg
	_action("move_forward", true, 0.3)
	await _phys(6)
	var mv_small := float(PS("return require('openmw.self').controls.movement"))
	var run_small: bool = PS("return require('openmw.self').controls.run")
	_action("move_forward", true, 1.0)
	await _phys(6)
	var mv_full := float(PS("return require('openmw.self').controls.movement"))
	var run_full: bool = PS("return require('openmw.self').controls.run")
	_action("move_forward", false)
	await _phys(4)
	print("PAD small=%s/%s full=%s/%s" % [mv_small, run_small, mv_full, run_full])
	check(mv_small > 0.0 and mv_full >= mv_small, "pad: ruch rośnie z wychyleniem (%.2f, %.2f)" % [mv_small, mv_full])
	check(PS("return require('openmw.interfaces').GamepadControls.isGamepadCursorActive()") == main.gamepad.gui_cursor, "isGamepadCursorActive")
	PS("require('openmw.interfaces').GamepadControls.setGamepadCursorActive(false)")
	check(not main.gamepad.gui_cursor and not main.controller_menus.cursor_active, "setGamepadCursorActive(false) → kursor GUI pada wyłączony")
	PS("require('openmw.interfaces').GamepadControls.setGamepadCursorActive(true)")

	# --- kamera: TogglePOV przytrzymane → Preview, puszczenie po > 0,25 s → powrót do trybu głównego
	var primary := int(PS("return require('openmw.interfaces').Camera.getPrimaryMode()"))
	Input.action_press("toggle_pov")
	await _frames(40)
	check(int(PS("return require('openmw.camera').getMode()")) == 4 and cam.mode == "preview", "TogglePOV przytrzymane → Preview (%s)" % cam.mode)
	Input.action_release("toggle_pov")
	await _frames(5)
	check(int(PS("return require('openmw.camera').getMode()")) == primary, "puszczenie TogglePOV → tryb główny (%s)" % cam.mode)
	# krótkie wciśnięcie (< 0,25 s) – zmiana perspektywy
	Input.action_press("toggle_pov")
	await _frames(2)
	Input.action_release("toggle_pov")
	await _frames(40)
	var primary2 := int(PS("return require('openmw.interfaces').Camera.getPrimaryMode()"))
	check(primary2 != primary and int(PS("return require('openmw.camera').getMode()")) == primary2, "krótki TogglePOV zmienia perspektywę (%d → %d, %s)" % [primary, primary2, cam.mode])
	check(cam.first_person_view == (primary2 == 1), "MWRender::Camera: widok %s" % cam.mode)
	if primary2 != 2:
		PS("require('openmw.camera').setMode(2, true)")
		await _frames(5)
	# zoom: ZoomOut/ZoomIn (kółko) → Zoom3rdPerson → camera.lua zoom() – odległość bazowa
	var d0 := float(PS("return require('openmw.interfaces').Camera.getBaseThirdPersonDistance()"))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _frames(3)
	var d1 := float(PS("return require('openmw.interfaces').Camera.getBaseThirdPersonDistance()"))
	check(d1 > d0, "ZoomOut oddala kamerę (%.0f → %.0f)" % [d0, d1])
	check(cam.zoom_input == 0.0, "zoom GDScript nie zbiera kółka (logika w camera.lua)")
	PS("require('openmw.interfaces').Camera.disableZoom('t')")
	Input.parse_input_event(wheel)
	await _frames(3)
	check(is_equal_approx(float(PS("return require('openmw.interfaces').Camera.getBaseThirdPersonDistance()")), d1), "I.Camera.disableZoom blokuje zoom")
	PS("require('openmw.interfaces').Camera.enableZoom('t')")
	# przejście ogniskowej (Camera::updateFocalPointOffset) – płynne
	PS("local c=require('openmw.camera'); local I=require('openmw.interfaces'); I.Camera.disableThirdPersonOffsetControl('t'); c.setFocalTransitionSpeed(1); c.setFocalPreferredOffset(require('openmw.util').vector2(60, 0))")
	await _frames(2)
	var fx1: float = cam.focal_current.x
	await _frames(30)
	var fx2: float = cam.focal_current.x
	check(fx1 < 60.0 and fx2 > fx1, "przejście ogniskowej stopniowe (%.1f → %.1f)" % [fx1, fx2])
	PS("require('openmw.camera').instantTransition()")
	await _frames(2)
	check(is_equal_approx(cam.focal_current.x, 60.0), "instantTransition – od razu (%.1f)" % cam.focal_current.x)
	PS("require('openmw.interfaces').Camera.enableThirdPersonOffsetControl('t')")
	# tryb statyczny
	var sp := Vector3(2300.0, 2400.0, 1400.0)
	var r_st = PS("local c=require('openmw.camera'); local I=require('openmw.interfaces'); I.Camera.disableModeControl('t'); c.setMode(c.MODE.Static); c.setStaticPosition(require('openmw.util').vector3(2300, 2400, 1400)); c.setYaw(0); c.setPitch(0.3); return c.getMode()")
	await _frames(5)
	var vpos: Vector3 = MWCoords.godot_to_mw(cam.view.global_position)
	check(int(r_st) == 0 and cam.mode == "static", "camera.MODE.Static (%s)" % [r_st])
	check(vpos.distance_to(sp) < 1.0, "setStaticPosition – pozycja kamery (%s)" % [vpos])
	var pr0: float = main.player.rotation.y
	pc.look(0.3, 0.0)
	await _phys(3)
	await _frames(2)
	check(MWCoords.godot_to_mw(cam.view.global_position).distance_to(sp) < 1.0, "kamera statyczna nie śledzi gracza")
	check(not is_equal_approx(main.player.rotation.y, pr0), "w trybie statycznym mysz obraca gracza (nie kamerę)")
	var e_st = PS("local c=require('openmw.camera'); c.setMode(c.MODE.ThirdPerson, true); c.setStaticPosition(require('openmw.util').vector3(0,0,0))")
	check(e_st is Dictionary and String(e_st.get("__error", "")).contains("Static mode"), "setStaticPosition poza Static – błąd (%s)" % [e_st])
	PS("require('openmw.interfaces').Camera.enableModeControl('t')")
	await _frames(5)
	# getViewTransform: pozycja kamery → (0,0,0), punkt przed kamerą → −z
	var vt = PS("""local c=require('openmw.camera'); local util=require('openmw.util')
		local m=c.getViewTransform(); local p=c.getPosition()
		local a=m:apply(p); local yaw, pitch = c.getYaw()+c.getExtraYaw(), c.getPitch()+c.getExtraPitch()
		local dir=util.vector3(math.sin(yaw)*math.cos(pitch), math.cos(yaw)*math.cos(pitch), -math.sin(pitch))
		local b=m:apply(p + dir*100)
		return {a.x, a.y, a.z, b.x, b.y, b.z}""")
	check(vt is Array and vt.size() == 6 and Vector3(vt[0], vt[1], vt[2]).length() < 0.5 \
		and Vector3(vt[3], vt[4], vt[5]).distance_to(Vector3(0, 0, -100)) < 2.0, "getViewTransform (kamera → 0, przód → −z) %s" % [vt])
	# przesunięcie projekcji
	PS("require('openmw.camera').setProjectionOffset(require('openmw.util').vector2(40, -20))")
	await _frames(2)
	var po = PS("local v=require('openmw.camera').getProjectionOffset(); return {v.x, v.y}")
	var rc: Camera3D = cam.render_camera()
	check(po is Array and is_equal_approx(float(po[0]), 40.0) and is_equal_approx(float(po[1]), -20.0), "get/setProjectionOffset %s" % [po])
	check(rc.projection == Camera3D.PROJECTION_FRUSTUM and rc.frustum_offset.x < 0.0 and rc.frustum_offset.y > 0.0, "przesunięty ostrosłup kamery (%s)" % [rc.frustum_offset])
	PS("require('openmw.camera').setProjectionOffset(require('openmw.util').vector2(0, 0))")
	await _frames(2)
	check(rc.projection == Camera3D.PROJECTION_PERSPECTIVE, "przesunięcie 0 → zwykła perspektywa")

	# --- strony ustawień Lua (OMWCamera, OMWControls) i działanie ustawienia w skrypcie
	var pages: Array = lh.ext.settings_pages
	var names := pages.map(func(p): return String(p.get("name", "")))
	print("PAGES ", names)
	check(pages.size() >= 2, "strony ustawień Lua zarejestrowane (%s)" % [names])
	main.open_settings()
	await _frames(3)
	var sw = main.get("settings_window")
	if sw != null and sw.visible:
		check(sw.lua_pages_mode() and sw.script_list.item_count == pages.size(), "okno opcji: strony Lua (%d)" % sw.script_list.item_count)
		sw._on_script_list_selection(0)
		await _frames(2)
		var att: Dictionary = lh.ui_renderer.attached
		var holder = att.values()[0] if att.size() == 1 else null
		check(holder != null and holder.get_child_count() == 1 and holder.custom_minimum_size.y > 0.0, "strona Lua podpięta (LuaAdapter)")
		sw.close()
		await _frames(2)
		check(lh.ui_renderer.attached.is_empty(), "zamknięcie okna odpina stronę (element żyje dalej)")
	else:
		check(false, "okno opcji otwarte")
	PS("require('openmw.storage').playerSection('SettingsOMWCameraHeadBobbing'):set('enabled', true)")
	await _frames(1)
	check(PS("return require('openmw.interfaces').Camera.isHeadBobbingEnabled()") == true, "ustawienie z magazynu Lua działa w camera.lua (head bobbing)")
	PS("require('openmw.storage').playerSection('SettingsOMWCameraHeadBobbing'):set('enabled', false)")

	# camera.setCollisionType: klasy ciał (świat/drzwi/aktorzy/teren) w zapytaniach kamery
	var camc = main.player_camera()
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	PS("local c=require('openmw.camera'); local n=require('openmw.nearby'); c.setCollisionType(n.COLLISION_TYPE.HeightMap + n.COLLISION_TYPE.Actor)")
	await _frames(2)
	camc._exclude_t = 0.0
	camc._refresh_exclude(space)
	var ext = main.lua_host.ext
	var n_world := 0
	var n_actor := 0
	for rid in camc._exclude:
		var o = instance_from_id(PhysicsServer3D.body_get_object_instance_id(rid))
		if o == null or o == main.player:
			continue
		var cls := int(ext._ray_class(o)[0])
		if cls == 1 or cls == 2:
			n_world += 1
		elif cls == 4:
			n_actor += 1
	check(n_world > 0 and n_actor == 0, "setCollisionType(HeightMap|Actor): świat/drzwi wykluczone (%d), aktorzy nie (%d)" % [n_world, n_actor])
	check(PS("return require('openmw.camera').getCollisionType()") == 12, "getCollisionType po zmianie")
	PS("local c=require('openmw.camera'); local n=require('openmw.nearby'); c.setCollisionType(n.COLLISION_TYPE.World + n.COLLISION_TYPE.Door + n.COLLISION_TYPE.HeightMap + n.COLLISION_TYPE.Camera)")
	await _frames(2)
	camc._exclude_t = 0.0
	camc._refresh_exclude(space)
	var w2 := 0
	for rid in camc._exclude:
		var o2 = instance_from_id(PhysicsServer3D.body_get_object_instance_id(rid))
		if o2 != null and o2 != main.player and int(ext._ray_class(o2)[0]) in [1, 2, 8]:
			w2 += 1
	check(w2 == 0, "domyślny rodzaj kolizji kamery: bez wykluczeń świata (%d)" % w2)

	await _frames(5)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_controls", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
