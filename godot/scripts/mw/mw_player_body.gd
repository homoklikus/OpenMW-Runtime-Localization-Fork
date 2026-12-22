extends Node
## Postać gracza w świecie (NpcAnimation gracza, VM_Normal): model z rekordu „player” z wyglądem z kreatora
## i założonymi rzeczami (main.player_doll – ten sam co podgląd w ekwipunku), widoczny w trzeciej osobie, podglądzie
## i vanity; w pierwszej osobie siatki są ukryte (OpenMW rysuje wtedy osobne ręce 1st – nieprzeniesione), światło
## trzymanej pochodni zostaje. Przebudowa po zmianie wyglądu albo ekwipunku (sprawdzana co 0,25 s).
## Animacje jak CharacterController dla ruchu: idle / idlesneak / idleswim, {walk|run|sneak|swimwalk|swimrun}
## {forward|back|left|right} z tempem wg prędkości (mw_speed grupy), skok (jump) w powietrzu; śmierć – losowa
## grupa deathN (chooseRandomGroup), swimdeath w wodzie, deathknockdown / deathknockout przy powaleniu, ostatnia
## klatka zostaje.

const CellBuilder := preload("res://scripts/mw/mw_cell_builder.gd")
const WeaponAnim := preload("res://scripts/mw/mw_weapon_anim.gd")
const FirstPerson := preload("res://scripts/mw/mw_first_person.gd")
const MWActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")

var actor: CharacterBody3D
var main = null
var model: Node3D = null
var fp_model: Node3D = null               # NpcAnimation VM_FirstPerson: ręce i broń w pierwszej osobie
var _neck = null                          # obrót szyi 1st wg nachylenia kamery (RotateController)
var shown := false                        # siatki widoczne (tryb inny niż pierwsza osoba)
var dead := false
var death_group := ""
var current := ""
var _sig := ""
var _fp_dirty := true                    # model 1st zmieniony (nowe węzły) – FOV i głębia do ustawienia
var fp_applied := 0                       # diagnostyka: powierzchnie z parametrami 1st
var _air_t := 0.0                         # czas w powietrzu (is_on_floor Godota migocze na stokach i stopniach)
var rebuilds := 0                         # diagnostyka: przebudowy modelu
var changes := 0                          # diagnostyka: zmiany grupy animacji
var last_changes: Array = []
var _check_t := 0.0

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if fp_model != null and n is GeometryInstance3D and fp_model.is_ancestor_of(n):
		_fp_dirty = true

## [Camera] first person field of view (OpenMW: clamp 1–179, domyślnie 60).
func first_person_fov() -> float:
	var st = main.get("settings") if main != null else null
	return clampf(float((st as Dictionary).get("first_person_fov", 60.0)) if st is Dictionary else 60.0, 1.0, 179.0)

## OverrideFieldOfViewCallback i DepthClearCallback modelu 1st (mw_first_person) – po każdej zmianie węzłów.
func apply_first_person() -> void:
	_fp_dirty = false
	if fp_model != null:
		var n := FirstPerson.apply(fp_model, first_person_fov())
		fp_applied += n
		if n > 0 and main.has_method("arg") and main.arg("fp-diag") == "1":
			var tot := 0
			var ok := 0
			for g in fp_model.find_children("*", "MeshInstance3D", true, false):
				var mi := g as MeshInstance3D
				for si in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
					var mat := mi.get_active_material(si)
					tot += 1
					ok += 1 if FirstPerson.is_applied(mat, first_person_fov()) and FirstPerson._capable(mat) else 0
			print("MWGODOT_FP ", JSON.stringify({"changed": n, "surfaces": tot, "applied": ok, "fov": first_person_fov(),
				"world_fov": (actor.get_node_or_null("Camera3D") as Camera3D).fov if actor.get_node_or_null("Camera3D") != null else 0.0,
				"clip": FirstPerson.Z_CLIP, "visible": fp_model.visible}))

func _process(delta: float) -> void:
	var _pt := Time.get_ticks_usec()
	_process_perf_impl(delta)
	var _pm = main if "main" in self else null
	if _pm != null and _pm.has_method("perf_add") and _pm.perf_enabled():
		_pm.perf_add("node.player_body", (Time.get_ticks_usec() - _pt) / 1000.0)

func _process_perf_impl(delta: float) -> void:
	if actor == null or main == null:
		return
	if _fp_dirty:
		apply_first_person()
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.25
		var s := signature()
		if s != _sig:
			rebuild()
	_air_t = 0.0 if actor.is_on_floor() or actor.swimming or actor.fly else _air_t + delta
	if model != null and shown:
		_animate()
	elif fp_model != null and not dead:
		_animate()
		_place_first_person()

## Wygląd i ekwipunek gracza (rasa, płeć, głowa, włosy, wampiryzm, założone przedmioty).
func signature() -> String:
	if not main.has_method("player_stats") or main.get("builder") == null or main.builder == null:
		return ""
	var st: Dictionary = main.player_stats()
	var eq: Dictionary = main._equipment() if main.has_method("_equipment") else {}
	# NpcAnimation::updateParts: zmiana typu postaci (wilkołak) – rebuild
	return "%s|%s|%s|%s|%s|%s|%s" % [st.get("race", ""), st.get("head", ""), st.get("hair", ""), st.get("female", false),
		(st.get("spells", []) as Array).size(), equipment_key(eq), bool(st.get("werewolf", false))]

## Ekwipunek w podpisie wyglądu: rekord, bez stanu egzemplarza („#c:…” – wytrzymałość). Zużycie broni przy
## strzale/trafieniu nie zmienia wyglądu, a przebudowa postaci przerywała animację (kusza – brak „shoot follow
## attach/stop”, porównanie fpcmp etap 10); NpcAnimation::updateParts porównuje modele części, nie egzemplarze.
static func equipment_key(eq: Dictionary) -> String:
	var parts := []
	for sl in eq:
		parts.append("%s=%s" % [sl, String((eq[sl] as Dictionary).get("id", "")).get_slice("#", 0)])
	parts.sort()
	return ",".join(parts)

func rebuild() -> void:
	_sig = signature()
	rebuilds += 1
	if model != null:
		model.queue_free()
		model = null
	if fp_model != null:
		fp_model.queue_free()
		fp_model = null
		_neck = null
	current = ""
	_build_first_person()
	var m: Node3D = main.player_doll() if main.has_method("player_doll") else null
	if m == null:
		return
	CellBuilder._strip_collision(m)
	preload("res://scripts/mw/mw_water_reflection.gd").set_layers(m, 1 << 11)          # Mask_Player
	m.name = "Body"
	actor.add_child(m)
	model = m
	# Npc::adjustScale (wzrost i waga rasy gracza) i poziom pływania z wymiarów renderowania
	MWActorVisual.apply_collision_box(actor, m)
	var hz := MWActorVisual.apply_race_scale(m)
	if fp_model != null:
		MWActorVisual.apply_race_scale(fp_model)
	if hz > 0.0:
		actor.render_half_z = hz
		actor.height = hz * 2.0
	_apply_shown()
	if dead and not death_group.is_empty():
		var ap := player()
		if ap != null and ap.has_animation(death_group):
			ap.play(death_group)
			ap.seek(ap.get_animation(death_group).length, true)
			current = death_group

func player() -> AnimationPlayer:
	if model == null:
		return null
	return model.get_node_or_null("MWAnimations") as AnimationPlayer

## Model pierwszej osoby (getActorSkeleton(1st)) – ręce, broń; w trzeciej osobie ukryty.
func _build_first_person() -> void:
	var m: Node3D = main.player_doll(true) if main.has_method("player_doll") else null
	if m == null:
		return
	CellBuilder._strip_collision(m)
	m.name = "FirstPerson"
	actor.add_child(m)
	fp_model = m
	_fp_dirty = true
	var sk := m.get_node_or_null("Skeleton") as Skeleton3D
	if sk != null and sk.find_bone("Bip01 Neck") >= 0:
		_neck = NeckRotate.new()
		_neck.bone = sk.find_bone("Bip01 Neck")
		sk.add_child(_neck)
	_apply_shown()

func fp_player() -> AnimationPlayer:
	return fp_model.get_node_or_null("MWAnimations") as AnimationPlayer if fp_model != null else null

## Model, który gra animacje (pierwsza osoba – ręce 1st, inaczej postać).
func active_model() -> Node3D:
	return fp_model if not shown and fp_model != null and not dead else model

func active_player() -> AnimationPlayer:
	var m := active_model()
	return m.get_node_or_null("MWAnimations") as AnimationPlayer if m != null else null

func set_shown(on: bool) -> void:
	shown = on
	_apply_shown()

func _apply_shown() -> void:
	if model != null:
		for g in model.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visible = shown
	if fp_model != null:
		fp_model.visible = not shown and not dead

## CharacterController::playRandomDeath → długość animacji śmierci (s); 0 – brak grupy.
func play_death(swimming: bool, knockdown: bool, knockout: bool) -> float:
	dead = true
	var ap := player()
	var group := ""
	if ap != null:
		if knockout and ap.has_animation("deathknockout"):
			group = "deathknockout"
		elif knockdown and ap.has_animation("deathknockdown"):
			group = "deathknockdown"
		elif swimming and ap.has_animation("swimdeath"):
			group = "swimdeath"
		else:
			var n := 0
			while ap.has_animation("death%d" % (n + 1)):
				n += 1
			if n > 0:
				group = "death%d" % (randi() % n + 1)
	death_group = group
	if group.is_empty():
		return 0.0
	var a := ap.get_animation(group)
	a.loop_mode = Animation.LOOP_NONE
	ap.play(group, 0.1)
	ap.speed_scale = 1.0
	current = group
	return a.length

## Resurrect: koniec animacji śmierci.
func revive() -> void:
	dead = false
	death_group = ""
	current = ""

## Animation::upperBodyReady – animacja śmierci (Priority_Death) albo powalenia blokuje zmianę widoku.
func upper_body_ready() -> bool:
	if dead:
		return false
	return not (main.has_method("player_stats") and bool(main.player_stats().get("knocked_down", false)))

## Ręce 1st względem kamery: węzeł „Camera” szkieletu 1st w punkcie oka (Camera śledzi ten węzeł w OpenMW),
## szyja obrócona o nachylenie kamery × (0,75 + 0,25 × celowanie) (NpcAnimation::runAnimation).
func _place_first_person() -> void:
	var sk := fp_model.get_node_or_null("Skeleton") as Skeleton3D
	var cam := actor.get_node_or_null("Camera3D") as Camera3D
	if sk == null or cam == null:
		return
	if _neck != null:
		var wa = main.get("weapon_anim")
		# setAccurateAiming(mUpperBodyState > WeaponEquipped): zamach, uderzenie, koniec ataku, rzucanie – bez
		# chowania broni (Unequipping jest w OpenMW przed WeaponEquipped)
		var aiming: bool = wa != null and int(wa.state) > wa.EQUIPPED and int(wa.state) != wa.UNEQUIPPING
		_aim = 1.0 if aiming else maxf(0.0, _aim - get_process_delta_time() * 0.5)
		_neck.pitch = cam.rotation.x * (0.75 + 0.25 * _aim)
	# Camera::processViewChange: węzeł „Camera”, a bez niego „Head”
	var cbn := "Camera" if sk.find_bone("Camera") >= 0 else "Head"
	var cb := sk.find_bone(cbn)
	if cb >= 0:
		var local: Vector3 = _neck.tracked.get(cbn, sk.get_bone_global_pose(cb).origin) if _neck != null else sk.get_bone_global_pose(cb).origin
		# Camera::processViewChange: w pierwszej osobie kamera śledzi węzeł „Camera” szkieletu 1st (ze skalą
		# rasy i obrotem szyi) – wysokość oka z tego węzła, nie stała (OpenMW: 124,7 j. nad stopami Dunmera)
		var in_model: Vector3 = fp_model.transform.basis * (sk.transform * local)
		# calculateFirstPersonPosition: przesunięcie pierwszej osoby (kołysanie głowy) przesuwa tylko widok
		var ctl = actor.get("controller")
		var camc = ctl.get("camera") if ctl != null else null
		var off: Vector3 = camc.first_person_offset() if camc != null and camc.has_method("first_person_offset") else Vector3.ZERO
		var applied := Vector3.ZERO
		if in_model.y > 0.3 and _track_eye():
			# Camera::updatePosition: kamera w punkcie węzła „Camera” – wszystkie trzy osie (węzeł przesuwa się z animacją,
			# np. przy rzucaniu czaru o 3–7 j. do przodu); korzeń modelu zostaje w korzeniu aktora (mInsert), więc efekty
			# przypięte do aktora (Animation::addEffect) mają względem kamery to samo położenie co w OpenMW
			cam.position = in_model + off                   # osie aktora (model i kamera – dzieci aktora)
			applied = off
		fp_model.global_position += (cam.global_position - actor.global_basis * applied) - sk.global_transform * local

var _aim := 0.0
var _eye_track = null

## Tryb zrzutu (--camera): oko stoi dokładnie w zadanym punkcie – bez przesuwania na wysokość węzła „Camera”.
func _track_eye() -> bool:
	if _eye_track == null:
		_eye_track = not (main.has_method("arg") and not String(main.arg("camera")).is_empty())
	return bool(_eye_track)

## RotateController szyi 1st (obrót względem korzenia modelu) jako modyfikator szkieletu (po animacji); zapamiętuje
## położenia węzła „Camera” i dłoni po obrocie (przestrzeń szkieletu) – poza modyfikatorem Godot przywraca pozę.
class NeckRotate extends SkeletonModifier3D:
	var bone := -1
	var pitch := 0.0
	var tracked := {}                     # nazwa kości → położenie po modyfikacji (przestrzeń szkieletu)
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null or bone < 0:
			return
		var parent := sk.get_bone_parent(bone)
		var pw: Quaternion = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		var r := Quaternion(Vector3.RIGHT, pitch)
		var q: Quaternion = pw.inverse() * r * pw * sk.get_bone_pose_rotation(bone)
		sk.set_bone_pose_rotation(bone, q)
		for bn in ["Camera", "Head", "Bip01 R Hand", "Bip01 L Hand"]:
			var bi := sk.find_bone(bn)
			if bi >= 0:
				tracked[bn] = sk.get_bone_global_pose(bi).origin

func _animate() -> void:
	var ap := active_player()
	if ap == null or dead:
		return
	var want := "idle"
	var speed := 1.0
	var mi: Vector2 = actor.move_input
	# tempo animacji wg prędkości zamierzonej (speed / mMovementAnimSpeed), nie chwilowej z ruchu animacji
	var swim: bool = actor.swimming
	# w wodzie (i w locie) pełna prędkość 3D – przy nurkowaniu pozioma składowa nie zwalnia animacji (speed z
	# getCurrentSpeed, nie z rzutu na poziom)
	var hv := (actor.velocity.length() if actor.levitate or actor.no_gravity else Vector2(actor.velocity.x, actor.velocity.z).length()) \
			/ maxf(actor.anim_move_factor, 0.2)
	if swim and mi != Vector2.ZERO:
		# speed = getCurrentSpeed (zamierzona): przy powierzchni wynurzanie jest obcinane, tempo animacji nie
		hv = actor.swim_speed * (0.75 if absf(mi.x) > absf(mi.y) * 2.0 else 1.0)
	var sneak: bool = actor.want_sneak and not swim
	var run: bool = actor.want_run
	# skok (JumpState_InAir): od skoku do lądowania albo dłuższy spadek – nie pojedyncze klatki bez podłoża
	var in_air: bool = actor.jumping or _air_t > 0.25
	var turn := _turning(sneak)
	if not swim and in_air and not actor.fly and not actor.levitate and ap.has_animation("jump"):
		want = "jump"
	elif mi != Vector2.ZERO and hv > 0.05:
		var dir := ""
		if absf(mi.y) >= absf(mi.x):
			dir = "back" if mi.y > 0.0 else "forward"
		else:
			dir = "right" if mi.x > 0.0 else "left"
		var prefix := "sneak" if sneak else ("run" if run else "walk")
		if swim:
			prefix = "swimrun" if run else "swimwalk"
		want = prefix + dir
		for alt in [prefix + "forward", ("swimwalkforward" if swim else "walkforward"), "walkforward"]:
			if ap.has_animation(want):
				break
			want = alt
		var a := ap.get_animation(want) if ap.has_animation(want) else null
		var anim_speed := float(a.get_meta("mw_speed", 0.0)) if a != null else 0.0
		if anim_speed > 0.01:
			speed = clampf(hv / anim_speed, 0.3, 3.0)
	elif turn != 0 and ap.has_animation(("swimturn" if swim else "turn") + ("right" if _turn_dir > 0 else "left")):
		# CharacterController: obrót w miejscu (tylko dwunożni, nie w pierwszej osobie i nie przy skradaniu) –
		# turnleft/turnright, w wodzie swimturnleft/swimturnright; tempo min(1,5; |obrót| / dt / π);
		# stan trzyma się 0,05 s po końcu obrotu (mTurnAnimationThreshold)
		want = ("swimturn" if swim else "turn") + ("right" if _turn_dir > 0 else "left")
		speed = _turn_speed
	elif swim and ap.has_animation("idleswim"):
		want = "idleswim"
	elif sneak and ap.has_animation("idlesneak"):
		want = "idlesneak"
	# CharacterController::refreshMovementAnims: brak grupy ruchu (po zamianach run→walk, swim→bez swim) – stan ruchu
	# wyzerowany, a stan bezczynności zostaje; isMovementAnimationControlled = mIdleState != None, więc ruch bierze się
	# z animacji idle (bez przesunięcia korzenia) – postać stoi (nie dotyczy skoku: mInJump).
	var idle_controlled := false
	if mi != Vector2.ZERO and not in_air and ap.has_animation("idle") \
			and not (main != null and main.get("settings") is Dictionary and bool(main.settings.get("player_movement_ignores_animation", false))):
		var pre := "sneak" if sneak else ("run" if run else "walk")
		if swim:
			pre = "swimrun" if run else "swimwalk"
		var has_move := false
		for g in [pre + "forward", pre + "back", pre + "left", pre + "right", "walkforward", "swimwalkforward", "runforward"]:
			if ap.has_animation(g):
				has_move = true
				break
		idle_controlled = not has_move
	if not ap.has_animation(want):
		want = "idle" if ap.has_animation("idle") else ""
	if want.is_empty():
		actor.anim_move_factor = 1.0
		return
	# z dobytą bronią: grupa z krótką nazwą broni (idle1h, walkforward1h…) – fallbackShortWeaponGroup
	var wa = main.get("weapon_anim")
	if wa != null and int(wa.weapon_type) != -1:
		want = WeaponAnim.movement_group(ap, want, int(wa.weapon_type))
	if MWActorVisual.play_movement(ap, want, 0.2):
		changes += 1
		last_changes.append(want)
		if last_changes.size() > 12:
			last_changes.pop_front()
	ap.speed_scale = speed
	current = want
	# CharacterController::updateIdleStormState (po refreshCurrentAnims)
	var envr = main.get("envr") if main != null else null
	if envr != null:
		var g := -actor.global_basis.z
		var busy: bool = wa != null and int(wa.state) != 0
		preload("res://scripts/mw/mw_anim_layers.gd").update_idle_storm(preload("res://scripts/mw/mw_anim_layers.gd").of(ap), ap,
			Vector3(g.x, -g.z, g.y), swim, busy, bool(envr.in_storm), envr.storm_dir)
	# ruch z animacji (movementFromAnimation): w pierwszej osobie grupy bez ruchu korzenia – stała prędkość
	var playing := String(ap.current_animation)
	var cur := ap.get_animation(playing) if ap.has_animation(playing) else null
	if idle_controlled:
		actor.anim_move_factor = 0.0
	else:
		actor.anim_move_factor = MWActorVisual.root_motion_factor(cur, ap.current_animation_position) if shown and cur != null and mi != Vector2.ZERO else 1.0

var _turn_dir := 0
var _turn_speed := 1.0
var _turn_hold := 0.0
var _last_yaw = null

## Obrót w miejscu od poprzedniej klatki (MW: dodatni – w prawo); 0 – bez stanu obrotu. Tylko trzecia osoba.
func _turning(sneak: bool) -> int:
	var dt := get_process_delta_time()
	var yaw := actor.global_rotation.y
	var rot := 0.0
	if _last_yaw != null:
		rot = -wrapf(yaw - float(_last_yaw), -PI, PI)        # Godot: obrót w prawo zmniejsza rotation.y
	_last_yaw = yaw
	_turn_hold = maxf(0.0, _turn_hold - dt)
	if not shown or sneak or dt <= 0.0:
		_turn_dir = 0
		return 0
	if absf(rot) > 1e-5:
		_turn_dir = 1 if rot > 0.0 else -1
		_turn_speed = minf(1.5, absf(rot) / dt / PI)
		_turn_hold = 0.05
	elif _turn_hold <= 0.0:
		_turn_dir = 0
	return _turn_dir
