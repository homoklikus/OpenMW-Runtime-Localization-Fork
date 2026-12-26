extends Node
## Kamera gracza jak OpenMW 0.51 – MWRender::Camera (camera.cpp) i skrypty omw/camera (camera.lua, third_person.lua):
##  - tryby FirstPerson / ThirdPerson / Preview / Vanity, tryb główny (primaryMode: pierwsza albo trzecia osoba);
##  - TogglePOV (Tab, prawa gałka): krótkie wciśnięcie (≤ 0,25 s) przełącza widok, przytrzymanie – podgląd (Preview,
##    mysz obraca kamerę wokół gracza); w trzeciej osobie podgląd od razu po wciśnięciu;
##  - Zoom3rdPerson (kółko myszy: ZoomIn ±10 j. na ząbek; pad – spusty przy wciśniętym TogglePOV, 100 j./s):
##    odległość bazowa 192 j. w zakresie 30–800, przybliżenie przy 30 → pierwsza osoba, oddalenie w pierwszej → trzecia
##    osoba z odległością 30 (camera.lua zoom, z poprawką o przeszkodę);
##  - Vanity: bezczynność dłuższa niż fVanityDelay (+0,5 s InputManager::isIdle) – kamera obraca się wokół gracza
##    (3°/s), dowolne wejście wraca do trybu głównego; blokada DisableVanityMode;
##  - punkt śledzenia: początek aktora + mHeight (124 j.) × skala, w pierwszej osobie – oko (węzeł „Camera3D”);
##  - kolizja (Camera::updatePosition): punkt ogniskowy sprawdzany sferą 10 j. w górę (+10 j. – głowa ponad kapsułą),
##    kamera – sferą 5 j. od punktu do pozycji docelowej; kolizje bez aktorów (CollisionType_Default & ~Actor);
##  - obrót odroczony po podglądzie (deferredPreviewRotation = false – mDeferredRotationDisabled): kamera wraca za
##    gracza z prędkością min(Δ, (Δ + 1) · 3 · dt);
##  - celownik (updateCrosshair): tylko w pierwszej osobie (viewOverShoulder = false), nie w trybie GUI.
## Ustawienia strony „Camera” (omw/camera/settings.lua; zakładka Scripts – mw_script_settings.gd): widok zza ramienia
## i przesunięcie ogniskowej z przejściem (third_person.lua, Camera::updateFocalPointOffset), automatyczna zmiana
## ramienia, oddalenie w ruchu, podgląd w bezruchu, obrót odroczony, kolizje z obiektami NC (ignoreNC), move360,
## płynna zmiana widoku, automatyczna pierwsza osoba przy przeszkodzie (first_person_auto_switch.lua), kołysanie
## głowy (head_bobbing.lua), maksymalna odległość.

const UPM := 69.99125109                  # MWCoords.UNITS_PER_METER
const HEIGHT := 124.0                     # Camera::mHeight
const CAMERA_OBSTACLE_LIMIT := 5.0
const FOCAL_OBSTACLE_LIMIT := 10.0
const MIN_DISTANCE := 30.0                # camera.lua minDistance
const MAX_DISTANCE := 800.0               # domyślne maxDistance (ustawienie strony Camera)
const COMBAT_OFFSET := Vector2(0, 15)     # third_person.lua combatOffset
## Warstwy kolizji obiektów NC (BulletNifLoader: „NC” – VisualOnly, „NCC”/pusty RootCollisionNode – CameraOnly).
const LAYER_CAMERA_ONLY := MWCoords.LAYER_CAMERA_ONLY
const LAYER_VISUAL_ONLY := MWCoords.LAYER_VISUAL_ONLY
const SWITCH_LIMIT := 0.25                # updatePOV switchLimit
const PITCH_LIMIT := PI / 2.0 - 0.000001  # Camera::setPitch

var actor: CharacterBody3D
var eye: Camera3D                         # oko gracza (pierwsza osoba; kierunek celowania, pociski, linia wzroku)
var view: Camera3D                        # kamera trzeciej osoby / podglądu / vanity
var main = null                           # main.gd (GMST, blokady, efekty, tryb GUI)
var mode := "first"                       # first | third | preview | vanity | static
## Etap 11B: logika skryptów kamery (camera.lua, third_person, head_bobbing, move360, first_person_auto_switch)
## należy do Lua (mechanics.json „camera”) – ten węzeł wykonuje wtedy tylko MWRender::Camera (tryby z kolejką,
## obrót odroczony, przejście ogniskowej, kolizje, pozycja, celownik); bez Lua – całość w GDScript.
var lua_owned := false
var static_position := Vector3.ZERO       # mPosition w trybie Static (camera.setStaticPosition), metry Godota
var projection_offset := Vector2.ZERO     # RenderingManager::mProjectionOffset (piksele)
var lua_frames := 0                       # klatki samej części silnika (test jednokrotnego wykonania)
var primary := "first"
var first_person_view := true             # mFirstPersonView
var base_distance := 192.0                # third_person.baseDistance (zapisywane – onSave)
var preferred_distance := 0.0             # third_person.preferredDistance
var camera_distance := 0.0                # mCameraDistance (po kolizji)
var _pref_camera_distance := 0.0          # mPreferredCameraDistance
var yaw := 0.0                            # obrót kamery wokół Y (jak rotation.y w Godocie)
var pitch := 0.0                          # pochylenie kamery (jak rotation.x – dodatnie w górę)
var deferred := Vector2.ZERO              # mDeferredRotation (x – pochylenie, y – obrót)
var deferred_disabled := false
var deferred_allowed := false             # allowCharacterDeferredRotation(deferredPreviewRotation = false)
var preview_timer := 0.0
var idle_input := 0.0                     # ActionManager::mTimeIdle
var idle_timer := 0.0                     # camera.lua idleTimer
var zoom_input := 0.0                     # zebrane ZoomIn/ZoomOut (×10) do następnej klatki
var cam_position := Vector3.ZERO          # mPosition
var tracked := Vector3.ZERO               # mTrackedPosition
var queued := ""                          # mQueuedMode – zmiana z/na pierwszą osobę czeka na upperBodyReady
var listener: AudioListener3D            # World::updateSoundListener poza pierwszą osobą
var _no_tpp_last_frame := true           # third_person.lua noThirdPersonLastFrame
# Camera: przesunięcie ogniskowej (mFocalPoint*), dodatkowe kąty i przesunięcie pierwszej osoby (Lua onUpdate je zeruje)
var focal_current := Vector2.ZERO
var focal_target := Vector2.ZERO
var focal_speed_coef := 1.0
var _skip_focal := true
var _prev_extra := Vector2.ZERO
var _prev_influence := 0.0
var _prev_speed := Vector2.ZERO
var _focal_speed := Vector2.ZERO
var extra_pitch := 0.0                    # mExtraPitch/Yaw/Roll (kąty silnika, nie Lua)
var extra_yaw := 0.0
var extra_roll := 0.0
var roll := 0.0                           # mRoll (camera.setRoll z Lua)
var fp_offset := Vector3.ZERO             # mFirstPersonOffset (jednostki MW, z – w górę)
var show_crosshair := true                # camera.showCrosshair
var smoothed_speed := 0.0                 # camera.lua smoothedSpeed
var tp_state := -1                        # third_person.lua state: 0 prawe ramię, 1 lewe, 2 walka, 3 pływanie
var standing_preview := false             # third_person.standingPreview
var move360_active := false
var _forced_first := false                # first_person_auto_switch forcedFirstPerson
var _bob_weight := 0.0                    # head_bobbing effectWeight
var _bob_total := 0.0                     # head_bobbing totalMovement
var collision_mask := 0xFFFFFFFF & ~(LAYER_VISUAL_ONLY | MWCoords.LAYER_ITEM)   # camera.setCollisionType (Default & ~Actor | Camera)
var _exclude: Array[RID] = []
var _exclude_t := 0.0
var _sphere_cam := SphereShape3D.new()
var _sphere_focal := SphereShape3D.new()

func setup(a: CharacterBody3D, e: Camera3D) -> void:
	actor = a
	eye = e
	eye.cull_mask = 0xFFFFF & ~(1 << 19)   # warstwa 20 – znacznik przebiegu odbicia wody (mw_water_reflection)
	view = Camera3D.new()
	view.name = "ViewCamera"
	view.cull_mask = eye.cull_mask
	view.top_level = true
	view.far = eye.far
	view.fov = eye.fov
	a.add_child(view)
	listener = AudioListener3D.new()
	listener.name = "Listener"
	a.add_child(listener)
	_sphere_cam.radius = CAMERA_OBSTACLE_LIMIT / UPM
	_sphere_focal.radius = FOCAL_OBSTACLE_LIMIT / UPM
	yaw = a.rotation.y
	pitch = eye.rotation.x

func is_first_person() -> bool:
	return mode == "first"

## Kamera, przez którą widać świat (bieżąca kamera widoku).
func render_camera() -> Camera3D:
	return eye if mode == "first" else view

func make_current() -> void:
	var c := render_camera()
	var other := view if c == eye else eye
	if not c.current:
		c.cull_mask = other.cull_mask          # TCL/TW z konsoli działa na bieżącą kamerę
		c.current = true

func _allowed(kind: String) -> bool:
	return main == null or not main.has_method("control_allowed") or bool(main.control_allowed(kind))

func _gmst(id: String, def: float) -> float:
	if main != null and main.get("combat") != null and main.combat != null:
		return float(main.combat._gmst(id, def))
	return def

func _gui_or_paused() -> bool:
	if actor.get_tree().paused:
		return true
	return main != null and main.get("gui") != null and main.gui != null and main.gui.is_gui_mode()

func _paralyzed() -> bool:
	if main == null or bool(main.get("god_mode")) or main.get("magic") == null or main.magic == null or main.combat == null:
		return false
	return float(main.magic.magnitude_of(main.combat.player_fighter(), main.magic.FX_PARALYZE)) > 0.0

## Wartość ustawienia skryptu (storage.playerSection); bez okna ustawień – domyślna.
func _s(group: String, key: String):
	var ss = main.get("script_settings") if main != null else null
	if ss != null:
		return ss.get_value(group, key)
	return preload("res://scripts/mw/mw_script_settings.gd").default_of(group, key)

func _tp(key: String):
	return _s("SettingsOMWCameraThirdPerson", key)

func max_distance() -> float:
	return float(_tp("maxDistance"))

## Prędkość gracza (Actor.getCurrentSpeed) w j./s.
func _current_speed() -> float:
	return Vector2(actor.velocity.x, actor.velocity.z).length() * UPM

func _stance_nothing() -> bool:
	return main == null or not (bool(main.get("weapon_drawn")) or bool(main.get("magic_ready")))

## Kierunek w poziomie dla kąta Lua (util.transform.rotateZ – zgodnie ze wskazówkami zegara).
static func _lua_dir(a: float) -> Vector3:
	return Basis(Vector3.UP, -a) * Vector3(0, 0, -1)

## camera.getYaw()/getPitch() w Lua (kąty zgodne z rot gracza: odwrotność kątów silnika).
func lua_yaw() -> float:
	return -yaw

func lua_pitch() -> float:
	return -pitch

# --- Camera::setMode / instantTransition / obrót odroczony -----------------------------------------------------

func set_mode(new_mode: String, force := false) -> void:
	if mode == new_mode:
		queued = ""
		return
	var old := mode
	if not force and (new_mode == "first" or old == "first") and not _upper_body_ready():
		queued = new_mode                  # zmiana widoku przerwałaby ważną animację (śmierć, powalenie…)
		return
	queued = ""
	mode = new_mode
	if new_mode == "first":
		first_person_view = true
	elif new_mode == "third":
		first_person_view = false
	_calculate_deferred_rotation()
	if old == "first" or new_mode == "first":
		instant_transition()
	make_current()
	_view_changed()

## Camera::toggleViewMode (TogglePOV ze skryptu, PCForce1st/3rdPerson).
func toggle_view_mode(force := false) -> void:
	set_mode("third" if first_person_view else "first", force)
	primary = mode if mode in ["first", "third"] else primary

## Camera::toggleVanityMode (ToggleVanityMode ze skryptu).
func toggle_vanity_mode(enable: bool) -> bool:
	if not enable:
		set_mode("first" if first_person_view else "third")
	elif _allowed("vanitymode"):
		set_mode("vanity")
	return (mode == "vanity") == enable

## World::useDeathCamera: animacje pierwszej osoby nie mają śmierci – przełączenie na trzecią osobę.
func use_death_camera() -> void:
	set_mode("third", true)

## Animation::upperBodyReady: brak animacji o priorytecie trafienia, broni, powalenia albo śmierci.
func _upper_body_ready() -> bool:
	return actor == null or not actor.has_method("upper_body_ready") or bool(actor.upper_body_ready())

func instant_transition() -> void:
	_skip_focal = true
	deferred_disabled = false
	deferred = Vector2.ZERO
	rotate_to_player()

## Camera::setFocalPointTargetOffset (camera.setFocalPreferredOffset).
func set_focal_target(v: Vector2) -> void:
	focal_target = v
	_prev_speed = _focal_speed
	_prev_influence = 1.0

## Camera::updateFocalPointOffset.
func _update_focal(dt: float) -> void:
	if dt <= 0.0:
		return
	if _skip_focal:
		_skip_focal = false
		_prev_extra = Vector2.ZERO
		_prev_influence = 0.0
		focal_current = focal_target
	var old := focal_current
	if _prev_influence > 0.0:
		focal_current -= _prev_extra
		_prev_extra = _prev_extra / _prev_influence + _prev_speed * dt
		_prev_influence = maxf(0.0, _prev_influence - dt * focal_speed_coef)
		_prev_extra *= _prev_influence
		focal_current += _prev_extra
	var delta := focal_target - focal_current
	if delta.length_squared() > 0.0:
		var coef := dt * (1.0 + 5.0 / delta.length()) * focal_speed_coef * (1.0 - _prev_influence)
		focal_current += delta * minf(coef, 1.0)
	else:
		_prev_extra = Vector2.ZERO
		_prev_influence = 0.0
	_focal_speed = (focal_current - old) / dt

## Camera::rotateCameraToTrackingPtr.
func rotate_to_player() -> void:
	if mode == "static":
		return                             # rotateCameraToTrackingPtr: Static – bez śledzenia
	pitch = clampf(eye.rotation.x - deferred.x, -PITCH_LIMIT, PITCH_LIMIT)
	yaw = wrapf(actor.rotation.y - deferred.y, -PI, PI)

func _calculate_deferred_rotation() -> void:
	if mode == "static":
		deferred = Vector2.ZERO
		return
	if mode in ["preview", "vanity"]:
		return
	if first_person_view:
		instant_transition()
		return
	deferred = Vector2(wrapf(eye.rotation.x - pitch, -PI, PI), wrapf(actor.rotation.y - yaw, -PI, PI))
	if not deferred_allowed:
		deferred_disabled = true

## Camera::applyDeferredPreviewRotationToPlayer (tylko trzecia osoba).
func _apply_deferred(dt: float) -> void:
	if mode != "third":
		return
	var rot := deferred
	var delta := rot.length()
	if delta > 0.0:
		rot /= delta
	delta = minf(delta, (delta + 1.0) * 3.0 * dt)
	rot *= delta
	deferred -= rot
	if deferred_disabled:
		deferred_disabled = delta > 0.0001
		rotate_to_player()
		return
	actor.rotate_y(rot.y)                  # movement.mRotation – obrót gracza (deferredPreviewRotation = true)
	eye.rotation.x = clampf(eye.rotation.x + rot.x, -1.5, 1.5)

## World::vanityRotateCamera: w podglądzie i vanity mysz obraca kamerę zamiast gracza.
func rotate_view(dyaw: float, dpitch: float) -> bool:
	if not (mode in ["preview", "vanity"]):     # World::vanityRotateCamera: tylko Preview/Vanity (nie Static)
		return false
	pitch = clampf(pitch + dpitch, -PITCH_LIMIT, PITCH_LIMIT)
	yaw = wrapf(yaw + dyaw, -PI, PI)
	return true

## Wejście gracza (MouseManager/BindingsManager::resetIdleTime).
func note_input() -> void:
	idle_input = 0.0

## ZoomIn / ZoomOut (actionbindings.lua: zoomInOut × 10).
func add_zoom(clicks: float) -> void:
	if lua_owned:
		return                             # actionbindings.lua: ZoomIn/ZoomOut → Zoom3rdPerson (camera.lua)
	zoom_input += clicks * 10.0

# --- camera.lua -------------------------------------------------------------------------------------------------

func _update_pov(dt: float) -> void:
	if Input.is_action_pressed("toggle_pov") and _allowed("viewswitch"):
		preview_timer += dt
		if primary == "third" or preview_timer >= SWITCH_LIMIT:
			standing_preview = false
			set_mode("preview")
	elif preview_timer > 0.0:
		if preview_timer <= SWITCH_LIMIT:
			primary = "third" if primary == "first" else "first"
		set_mode(primary)
		if mode == "preview":
			# zmiana Preview → pierwsza osoba w kolejce: najpierw wyjście z podglądu do trzeciej osoby
			set_mode("third")
			set_mode("first")
		preview_timer = 0.0

func _update_vanity(dt: float) -> void:
	var allowed := _allowed("vanitymode")
	if allowed and idle_timer > _gmst("fVanityDelay", 30.0) and mode != "vanity":
		set_mode("vanity")
	if mode == "vanity":
		if not allowed or idle_timer == 0.0:
			set_mode(primary)
		else:
			yaw = wrapf(yaw - deg_to_rad(3.0) * dt, -PI, PI)     # camera.setYaw(getYaw() + 3°·dt) – yaw Lua rośnie w prawo

## ActionManager::update: czas bezczynności wejścia (mTimeIdle) – aktywne akcje ruchu, skoku, skradania,
## TogglePOV i zoomu zerują go co klatkę; InputManager::isIdle = mTimeIdle > 0,5 s (input.isIdle w Lua).
func _input_idle_tick(dt: float) -> void:
	for act in ["move_forward", "move_back", "move_left", "move_right", "jump", "sneak", "toggle_pov", "zoom_in", "zoom_out"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			idle_input = 0.0
			return
	idle_input += dt

func input_idle() -> bool:
	return idle_input > 0.5

## camera.lua updateIdleTimer.
func _update_idle(dt: float) -> void:
	var moving: bool = actor.get("move_input") != Vector2.ZERO or bool(actor.get("want_jump"))
	if not input_idle():                   # !input.isIdle()
		idle_timer = 0.0
	elif moving:
		idle_timer = 0.0
	else:
		idle_timer += dt

func zoom(delta: float) -> void:
	if not _allowed("viewswitch") or not _allowed("controls"):
		return
	if mode != "first":
		var obstacle_delta := preferred_distance - camera_distance
		if delta > 0.0 and base_distance == MIN_DISTANCE and (mode != "preview" or standing_preview):
			primary = "first"
			set_mode(primary)
		elif delta > 0.0 or obstacle_delta < -delta:
			base_distance = clampf(base_distance - delta - obstacle_delta, MIN_DISTANCE, max_distance())
	elif delta < 0.0:
		primary = "third"
		set_mode(primary)
		base_distance = MIN_DISTANCE

func _pad_zoom(dt: float) -> float:
	if not Input.is_action_pressed("toggle_pov"):
		return 0.0
	var GP = load("res://scripts/mw/mw_gamepad.gd")
	var dev: int = GP.active_device
	if dev == GP.NO_DEVICE:
		return 0.0
	return (Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)) * 100.0 * dt

## onUpdate + onFrame (camera.lua i moduły: third_person, head_bobbing, move360, first_person_auto_switch)
## + Camera::update.
func frame(dt: float) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var gui := _gui_or_paused()
	if not queued.is_empty() and _upper_body_ready():
		set_mode(queued)
	var z := 0.0
	if dt > 0.0:
		_input_idle_tick(dt)
	if lua_owned:
		zoom_input = 0.0
		if not gui and dt > 0.0:
			lua_frames += 1
			if main != null and main.has_method("mechanic_ran"):
				main.mechanic_ran("camera", "lua")   # logika w camera.lua, tu tylko MWRender::Camera
			_apply_deferred(dt)            # World::applyDeferredPreviewRotationToPlayer
			_update_focal(dt)              # Camera::update: tylko bez pauzy
	elif not gui and dt > 0.0:
		if main != null and main.has_method("mechanic_ran"):
			main.mechanic_ran("camera", "gdscript")
		# onUpdate
		extra_pitch = 0.0
		extra_yaw = 0.0
		extra_roll = 0.0
		fp_offset = Vector3.ZERO
		_update_smoothed_speed(dt)
		_pov_auto_switch()
		# onFrame
		_apply_settings()
		_update_idle(dt)
		if mode in ["first", "third"] and queued.is_empty():
			primary = mode
		if not _paralyzed():
			_update_pov(dt)
			_update_vanity(dt)
		_update_standing_preview()
		_update_crosshair_flag()
		z = zoom_input + _pad_zoom(dt)
		zoom_input = 0.0
		if z != 0.0:
			zoom(z)
		_third_person_update(dt)
		_head_bobbing(dt)
		if bool(_tp("slowViewChange")):
			_pref_camera_distance = minf(camera_distance + dt * (100.0 + base_distance), preferred_distance)
		_move360_frame(dt, z)
		_apply_deferred(dt)
		_update_focal(dt)                  # Camera::update: tylko bez pauzy
	else:
		zoom_input = 0.0
	if mode in ["first", "third"]:
		rotate_to_player()                 # RenderingManager::rotateObject → rotateCameraToTrackingPtr
	_update_position()
	_update_crosshair(gui)
	_update_listener()

## updateSettings (camera.lua): obrót odroczony, rodzaj kolizji (ignoreNC), move360.
func _apply_settings() -> void:
	deferred_allowed = bool(_tp("deferredPreviewRotation"))
	collision_mask = (0xFFFFFFFF & ~MWCoords.LAYER_ITEM) if bool(_tp("ignoreNC")) else (0xFFFFFFFF & ~(LAYER_VISUAL_ONLY | MWCoords.LAYER_ITEM))

func _update_smoothed_speed(dt: float) -> void:
	var sp := _current_speed()
	sp = sp / (1.0 + sp / 500.0)
	var md := 300.0 * dt
	smoothed_speed += clampf(sp - smoothed_speed, -md, md)

## updateStandingPreview: podgląd w bezruchu (previewIfStandStill) – broń schowana, prędkość 0.
func _update_standing_preview() -> void:
	if not bool(_tp("previewIfStandStill")) or move360_active or mode in ["first", "vanity"]:
		if standing_preview and mode == "preview":
			set_mode(primary)
		standing_preview = false
		return
	var still := _current_speed() == 0.0 and _stance_nothing()
	if still and mode == "third":
		standing_preview = true
		set_mode("preview")
	elif not still and standing_preview:
		standing_preview = false
		set_mode(primary)

## updateCrosshair: pierwsza osoba albo widok zza ramienia (trzecia osoba / podgląd w bezruchu).
func _update_crosshair_flag() -> void:
	show_crosshair = mode == "first" or (bool(_tp("viewOverShoulder")) and (mode == "third" or standing_preview))

## third_person.lua: promień w poziomie (camera.getCollisionType) – odległość do przeszkody albo limit.
func _ray(from: Vector3, angle: float, limit: float) -> float:
	var to := from + _lua_dir(angle) * limit / UPM
	var hit := _cast_ray(from, to, collision_mask)
	return from.distance_to(hit.position) * UPM if not hit.is_empty() else limit

func _cast_ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var space := actor.get_world_3d().direct_space_state
	_refresh_exclude(space)
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = _exclude
	return space.intersect_ray(q)

func _try_switch_shoulder(default_state: int) -> void:
	var lim_switch := 120.0
	var lim_back := 300.0
	var pos := tracked_position()
	var r_right := _ray(pos, lua_yaw() + deg_to_rad(90.0), lim_back + 1.0)
	var r_left := _ray(pos, lua_yaw() - deg_to_rad(90.0), lim_back + 1.0)
	var r_rf := _ray(pos, lua_yaw() + deg_to_rad(30.0), lim_back + 1.0)
	var r_lf := _ray(pos, lua_yaw() - deg_to_rad(30.0), lim_back + 1.0)
	var d_right := minf(r_right, r_rf)
	var d_left := minf(r_left, r_lf)
	if d_left < lim_switch and d_right > lim_back:
		tp_state = 0
	elif d_right < lim_switch and d_left > lim_back:
		tp_state = 1
	elif d_right > lim_back and d_left > lim_back:
		tp_state = default_state

func _third_person_update(dt: float) -> void:
	if mode == "first":
		_no_tpp_last_frame = true
		return
	var shoulder: bool = bool(_tp("viewOverShoulder"))
	if not shoulder:
		preferred_distance = base_distance
		_pref_camera_distance = base_distance
		if _no_tpp_last_frame:
			set_focal_target(Vector2.ZERO)
			instant_transition()
			_no_tpp_last_frame = false
		return
	var off := Vector2(float(_tp("shoulderOffsetX")), float(_tp("shoulderOffsetY")))
	var default_state := 0 if off.x > 0.0 else 1
	# updateState
	var old := tp_state
	if not _stance_nothing() and mode == "third":
		tp_state = 2
	elif bool(actor.get("swimming")):
		tp_state = 3
	elif old == 2 or old == 3 or old < 0:
		tp_state = default_state
	if (mode == "third" or _current_speed() > 0.0 or tp_state != old or _no_tpp_last_frame) and tp_state in [0, 1]:
		if bool(_tp("autoSwitchShoulder")):
			_try_switch_shoulder(default_state)
		else:
			tp_state = default_state
	if old != tp_state or _no_tpp_last_frame:
		if mode == "vanity":
			focal_speed_coef = 0.2
		elif (old == 2 or tp_state == 2) and (mode != "preview" or standing_preview):
			focal_speed_coef = 5.0
		else:
			focal_speed_coef = 1.0
		if tp_state == 0:
			set_focal_target(Vector2(absf(off.x), off.y))
		elif tp_state == 1:
			set_focal_target(Vector2(-absf(off.x), off.y))
		else:
			set_focal_target(COMBAT_OFFSET)
	# calculateDistance
	var ss := smoothed_speed * smoothed_speed
	preferred_distance = base_distance + maxf(lua_pitch(), 0.0) * 50.0 + ss / (ss + 300.0 * 300.0) * float(_tp("zoomOutWhenMoveCoef"))
	if _no_tpp_last_frame:
		_pref_camera_distance = preferred_distance
		instant_transition()
		_no_tpp_last_frame = false
	else:
		_pref_camera_distance = minf(preferred_distance, camera_distance + dt * (100.0 + base_distance))

## head_bobbing.lua: łuk 60° na krok, przesunięcie w pionie i przechył w pierwszej osobie.
func _head_bobbing(dt: float) -> void:
	var g := "SettingsOMWCameraHeadBobbing"
	var sp := _current_speed()
	sp = sp / (1.0 + sp / 500.0)
	_bob_total += sp * dt
	if not bool(_s(g, "enabled")) or mode != "first":
		_bob_weight = 0.0
		return
	if actor.is_on_floor():
		_bob_weight = minf(1.0, _bob_weight + dt * 5.0)
	else:
		_bob_weight = maxf(0.0, _bob_weight - dt * 5.0)
	var half_arc := deg_to_rad(30.0)
	var arc_h := 1.0 - cos(half_arc)
	var dbl := _bob_total / (float(_s(g, "step")) * 2.0)
	dbl -= floorf(dbl)
	var step_state := absf(dbl * 4.0 - 2.0) - 1.0
	var effect := (1.0 - cos(step_state * half_arc)) / arc_h
	var coef := minf(smoothed_speed / 300.0, 1.0) * _bob_weight
	var z_off := (0.5 - effect) * coef * float(_s(g, "height"))
	var roll := (1.0 if step_state > 0.0 else -1.0) * effect * coef * deg_to_rad(float(_s(g, "roll")))
	fp_offset += Vector3(0, 0, z_off)
	extra_roll -= roll                     # camera.setExtraRoll(lua) = −mExtraRoll

## Przesunięcie oka pierwszej osoby w osiach postaci (calculateFirstPersonPosition: x/y obrócone o kąt widoku,
## który w pierwszej osobie jest kątem postaci), metry.
func first_person_offset() -> Vector3:
	return MWCoords.mw_to_godot(fp_offset)

## first_person_auto_switch.lua (onUpdate): przeszkoda tuż za graczem → pierwsza osoba, powrót gdy zniknie.
func _pov_auto_switch() -> void:
	if mode != "first":
		_forced_first = false
	if not bool(_tp("povAutoSwitch")):
		if _forced_first:
			set_mode("third", false)
			_forced_first = false
		return
	if mode == "third" and camera_distance < 40.0 and absf(wrapf(lua_yaw() - (-actor.rotation.y), -PI, PI)) < deg_to_rad(10.0):
		if _cast_backward() <= 40.0:
			set_mode("first", true)
			_forced_first = true
		return
	if _forced_first and _cast_backward() > 65.0:
		set_mode("third", false)
		_forced_first = false

func _cast_backward() -> float:
	var from := tracked_position()
	var b := _view_basis()
	var best := 66.0
	for sx in [-30.0, 30.0]:
		var to := from + b * Vector3(sx, 0, 65.0) / UPM
		var hit := _cast_ray(from, to, MWCoords.MASK_WORLD)
		if not hit.is_empty():
			best = minf(best, from.distance_to(hit.position) * UPM)
	return best

## move360.lua (onFrame): przy schowanej broni kierunek ruchu niezależny od kamery – podgląd, postać obraca się
## w stronę ruchu (move360TurnSpeed).
func _move360_frame(dt: float, zoom_value: float) -> void:
	var active: bool = bool(_tp("move360")) and _stance_nothing()
	if active and not move360_active:
		move360_active = true
	elif not active and move360_active:
		move360_active = false
		if mode == "preview":
			set_mode("third")
	if not move360_active:
		return
	# processZoom3rdPerson
	if _allowed("viewswitch") and _allowed("controls") and not Input.is_action_pressed("toggle_pov"):
		if zoom_value > 0.0 and mode == "preview" and base_distance == MIN_DISTANCE:
			actor.rotation.y = yaw                 # controls.yawChange = camera yaw − yaw gracza
			set_mode("first")
		elif zoom_value < 0.0 and mode == "first":
			set_mode("preview")
			base_distance = MIN_DISTANCE
	if mode == "third":
		set_mode("preview")
	if mode == "preview" and not Input.is_action_pressed("toggle_pov"):
		show_crosshair = focal_target.length() > 5.0

## Sterowanie move360 (self.controls): ruch obrócony o różnicę kątów kamery i postaci, pochylenie z kamery,
## obrót postaci ku kierunkowi ruchu. Wywoływane z kontrolera po odczycie wejścia.
func move360_controls(a: CharacterBody3D, dt: float) -> void:
	if not move360_active or mode != "preview" or Input.is_action_pressed("toggle_pov"):
		return
	var mv := Vector2(a.move_input.x, -a.move_input.y)          # (sideMovement, movement)
	var yaw_delta := lua_yaw() - (-a.rotation.y)
	mv = mv.rotated(-yaw_delta)
	a.move_input = Vector2(mv.x, -mv.y)
	if eye != null:
		eye.rotation.x = clampf(pitch * cos(yaw_delta), -1.5, 1.5)
	if mv.length() > 0.05:
		var delta := atan2(mv.x, mv.y)
		var max_delta := maxf(delta, 1.0) * float(_tp("move360TurnSpeed")) * dt
		a.rotation.y -= clampf(delta, -max_delta, max_delta)     # controls.yawChange (Lua – zgodnie ze wskazówkami)

## World::updateSoundListener ([Sound] camera listener = false): w pierwszej osobie – kamera, inaczej gracz na
## wysokości 1,85 × połowy wysokości kształtu, z obrotem gracza.
func _update_listener() -> void:
	if listener == null:
		return
	# [Sound] camera listener: słuchacz zawsze w kamerze
	if mode == "first" or (main != null and bool(main.settings.get("camera_listener", false))):
		if listener.is_current():
			listener.clear_current()
		return
	listener.position = Vector3(0, 1.85 * float(actor.get("height")) * 0.5, 0)
	listener.rotation = Vector3(eye.rotation.x, 0, 0)
	if not listener.is_current():
		listener.make_current()

func _update_crosshair(gui: bool) -> void:
	var hud = main.get("mw_hud") if main != null else null
	if hud != null and hud.get("camera_crosshair") != null:
		hud.camera_crosshair = show_crosshair and not gui

func _view_basis() -> Basis:
	return Basis(Vector3.UP, yaw + extra_yaw) * Basis(Vector3.RIGHT, pitch + extra_pitch)

## Camera::getFocalPointOffset (x – w prawo w poziomie, y – w górę), w osiach Godota.
func focal_point_offset() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(focal_current.x, focal_current.y, 0) / UPM

func _actor_scale() -> float:
	# mHeightScale = skala węzła bazowego (skala odwołania × wzrost rasy – Npc::adjustScale przy renderowaniu)
	var s := actor.global_transform.basis.get_scale().y
	var b = actor.get("body")
	var m: Node3D = b.get("model") if b != null and b.get("model") is Node3D else null
	if m != null and m.has_meta("mw_race_scale"):
		s *= (m.get_meta("mw_race_scale") as Vector3).y
	return s

## Camera::calculateTrackedPosition.
func tracked_position() -> Vector3:
	if mode == "first":
		return eye.global_position
	return actor.global_position + Vector3.UP * HEIGHT * _actor_scale() / UPM

## camera.setCollisionType: bity MWPhysics::CollisionType (World 1, Door 2, Actor 4, HeightMap 8 …) i klasyfikator
## ciała portu (Callable collider → bit klasy; ustawia most Lua). −1 – domyślnie (Default & ~Actor | CameraOnly).
var collision_classes := -1
var class_of: Callable

func set_collision_classes(t: int, classifier: Callable) -> void:
	collision_classes = t
	class_of = classifier
	_exclude_t = 0.0
	_exclude.clear()

func _refresh_exclude(space: PhysicsDirectSpaceState3D) -> void:
	_exclude_t -= get_process_delta_time()
	if _exclude_t > 0.0 and not _exclude.is_empty():
		return
	_exclude_t = 0.5
	_exclude.clear()
	_exclude.append(actor.get_rid())
	var scene := actor.get_parent()
	if scene == null:
		return
	if collision_classes < 0 or (collision_classes & 4) == 0:
		# aktorzy z listy AI (bez przeglądu całej sceny – dziesiątki tysięcy węzłów co 0,5 s); bez AI – pełny przegląd
		var ai = scene.get("ai")
		var bodies: Array = ai.actor_bodies() if ai != null and ai.has_method("actor_bodies") \
				else scene.find_children("*", "CharacterBody3D", true, false)
		for n in bodies:
			if is_instance_valid(n) and n != actor:
				_exclude.append((n as CharacterBody3D).get_rid())
	if collision_classes >= 0 and (collision_classes & 11) != 11 and class_of.is_valid():
		# świat/drzwi/teren poza rodzajem kolizji: ciała w zasięgu kamery tych klas wykluczone z zapytań
		var q := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = maxf(float(_tp("maxDistance")) if _tp("maxDistance") != null else 800.0, 400.0) / UPM + 2.0
		q.shape = sph
		q.transform = Transform3D(Basis(), actor.global_position)
		q.collision_mask = MWCoords.MASK_WORLD
		for r in space.intersect_shape(q, 256):
			var co = r.get("collider")
			if co is CollisionObject3D and co != actor and (int(class_of.call(co)) & collision_classes) == 0:
				_exclude.append((co as CollisionObject3D).get_rid())

## Część drogi [0, 1] do pierwszej przeszkody sferą (btCollisionWorld::convexSweepTest), 1 – bez przeszkody.
func _sweep(shape: SphereShape3D, from: Vector3, motion: Vector3) -> float:
	if motion.length_squared() < 1e-10:
		return 1.0
	var space := actor.get_world_3d().direct_space_state
	_refresh_exclude(space)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), from)
	q.motion = motion
	q.exclude = _exclude
	q.collide_with_areas = false
	q.collision_mask = collision_mask
	var r := space.cast_motion(q)
	return float(r[0]) if r.size() > 0 else 1.0

## Camera::setStaticPosition (tylko w trybie Static).
func set_static_position(p: Vector3) -> bool:
	if mode != "static":
		return false
	static_position = p
	return true

## Camera::updatePosition.
func _update_position() -> void:
	tracked = tracked_position()
	if mode == "static":
		cam_position = static_position
		eye.rotation.z = 0.0
		view.global_transform = Transform3D(_view_basis() * Basis(Vector3(0, 0, -1), roll + extra_roll), cam_position)
		view.fov = eye.fov
		view.far = eye.far
		view.near = eye.near
		_apply_projection(view)
		return
	if mode == "first":
		cam_position = tracked
		camera_distance = 0.0
		eye.rotation.z = roll + extra_roll
		return
	eye.rotation.z = 0.0
	var fpo := focal_point_offset()
	var focal := tracked + fpo
	var focal_offset := fpo + Vector3(0, FOCAL_OBSTACLE_LIMIT / UPM, 0)   # +10 j. – głowa ponad kształtem
	if focal_offset.length() > 0.0:
		var f := _sweep(_sphere_focal, focal - focal_offset, focal_offset)
		if f < 1.0:
			focal = focal - focal_offset + focal_offset * f
	camera_distance = _pref_camera_distance
	var b := _view_basis()
	var offset := b.z * camera_distance / UPM                          # orient · (0, −d, 0): za kamerą
	var c := _sweep(_sphere_cam, focal, offset)
	if c < 1.0:
		camera_distance *= c
		offset = b.z * camera_distance / UPM
	cam_position = focal + offset
	view.global_transform = Transform3D(b * Basis(Vector3(0, 0, -1), roll + extra_roll), cam_position)
	view.fov = eye.fov
	view.far = eye.far
	view.near = eye.near
	_apply_projection(view)

## RenderingManager::updateProjectionMatrix z mProjectionOffset: przesunięcie obrazu o (x, y) pikseli –
## translacja w przestrzeni NDC (2x/szer., 2y/wys.) → ostrosłup przesunięty (Camera3D.PROJECTION_FRUSTUM
## o tym samym polu widzenia); bez przesunięcia – zwykła perspektywa.
func _apply_projection(c: Camera3D) -> void:
	if c == null:
		return
	if projection_offset == Vector2.ZERO:
		if c.projection != Camera3D.PROJECTION_PERSPECTIVE:
			c.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var vs := c.get_viewport().get_visible_rect().size if c.get_viewport() != null else Vector2(1280, 720)
	var aspect := vs.x / vs.y if vs.y > 0.0 else 1.0
	var half_h := c.near * tan(deg_to_rad(c.fov) * 0.5)
	var ndc := Vector2(projection_offset.x / vs.x * 2.0, projection_offset.y / vs.y * 2.0)
	c.projection = Camera3D.PROJECTION_FRUSTUM
	c.size = half_h * 2.0                     # keep_aspect = KEEP_HEIGHT: wysokość ostrosłupa przy near
	c.frustum_offset = Vector2(-ndc.x * half_h * aspect, -ndc.y * half_h)

func set_projection_offset(v: Vector2) -> void:
	projection_offset = v
	_apply_projection(eye)
	_apply_projection(view)

func _view_changed() -> void:
	if actor != null and actor.has_method("camera_view_changed"):
		actor.camera_view_changed(mode == "first")

# --- zapis (REC_CAM_ FIRS + camera.lua onSave: distance) ---------------------------------------------------------

func save_data() -> Dictionary:
	return {"first_person": first_person_view, "distance": base_distance}

## StateManager::loadGame: toggleVanityMode(false), potem togglePOV, gdy zapis ma inny widok.
func load_data(d: Dictionary) -> void:
	queued = ""
	preview_timer = 0.0
	idle_timer = 0.0
	idle_input = 0.0
	if d.has("distance"):
		base_distance = float(d.distance)          # onLoad: bez przycinania (zoom przycina do maxDistance)
	toggle_vanity_mode(false)
	if mode == "preview":
		set_mode("first" if first_person_view else "third")
	var fp := bool(d.get("first_person", true))
	if fp != first_person_view:
		toggle_view_mode(true)
	primary = "first" if first_person_view else "third"
	instant_transition()
	make_current()
