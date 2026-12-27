extends RefCounted
## Śledzenie wzrokiem (OpenMW 0.51: Actors::updateHeadTracking co 0,3 s, CharacterController::updateHeadTracking co
## klatkę, RotateController „Bip01 Head”). Cel: w walce i pościgu – cel bieżącego pakietu; inaczej najbliższy żywy,
## niewidoczny magicznie aktor przed postacią w zasięgu fMaxHeadTrackDistance (wnętrza × fInteriorHeadTrackMult),
## którego postać widzi (LOS) i zauważa (awarenessCheck). Gracz też śledzi (tylko w 3. osobie). Powalony – bez celu.
## Kąty: pochylenie ±40°, obrót ±30°, wygładzenie factor = min(1, 5 × dt); obrót głowy wokół osi modelu.

const PERIOD := 0.3
const X_LIMIT := deg_to_rad(40.0)
const Z_LIMIT := deg_to_rad(30.0)
const EPS := 0.001
const Near := preload("res://scripts/mw/mw_near_grid.gd")

## RotateController głowy (po animacji i przejściach): obrót względem korzenia modelu – najpierw pochylenie (X), potem
## obrót (Z świata Morrowinda = Y Godota).
class HeadRotate extends SkeletonModifier3D:
	var bone := -1
	var yaw := 0.0
	var pitch := 0.0
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null or bone < 0:
			return
		var parent := sk.get_bone_parent(bone)
		var pw: Quaternion = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		var r := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch)
		sk.set_bone_pose_rotation(bone, pw.inverse() * r * pw * sk.get_bone_pose_rotation(bone))

var main
var _t := PERIOD
var targets := {}                    # sid aktora („player”) → węzeł celu
var _mods := {}                      # sid → HeadRotate

func _body(n: Node3D) -> Node:
	if n == main.player:
		return main.player_body.model if main.player_body != null else null      # tylko ciało 3. osoby
	return n.get_node_or_null("Model")

func _modifier(sid: String, n: Node3D) -> HeadRotate:
	var m = _mods.get(sid)
	var body := _body(n)
	if body == null:
		return null
	if m != null and is_instance_valid(m) and body.is_ancestor_of(m):
		return m
	var sk: Skeleton3D = null
	for s in body.find_children("*", "Skeleton3D", true, false):
		if (s as Skeleton3D).find_bone("Bip01 Head") >= 0:
			sk = s
			break
	if sk == null:
		return null
	var h := HeadRotate.new()
	h.name = "HeadTrack"
	h.bone = sk.find_bone("Bip01 Head")
	h.active = false
	sk.add_child(h)
	_mods[sid] = h
	return h

func _head_pos(n: Node3D) -> Vector3:
	var body := _body(n)
	if body != null:
		for s in body.find_children("*", "Skeleton3D", true, false):
			for b in ["Head", "Bip01 Head"]:
				var i := (s as Skeleton3D).find_bone(b)
				if i >= 0:
					return (s as Skeleton3D).global_transform * (s as Skeleton3D).get_bone_global_pose(i).origin
	return n.global_position + Vector3(0, float(n.get("height") if n.get("height") != null else 1.8) * 0.5, 0)

func tick(dt: float) -> void:
	if main.ai == null or main.combat == null or main.player == null:
		return
	var actors: Array = main.ai.actor_nodes().filter(func(n): return is_instance_valid(n) and n.is_inside_tree() \
			and n.process_mode != Node.PROCESS_MODE_DISABLED)        # Actors::update: tylko w zasięgu przetwarzania
	if not main.player in actors:
		actors.append(main.player)
	_t += dt
	if _t >= PERIOD and main.ai.enabled:
		_t = 0.0
		_retarget(actors)
	var seen := {}
	for n in actors:
		var sid: String = "player" if n == main.player else String(n.get_meta("mw_sid", ""))
		seen[sid] = true
		if n.has_meta("mw_dead") or n.offscreen:
			continue
		_turn(sid, n, dt)
	for s in _mods.keys():
		if not seen.has(s) or not is_instance_valid(_mods[s]):
			_mods.erase(s)

func _retarget(actors: Array) -> void:
	targets.clear()
	var alive := []
	for n in actors:
		var f: Dictionary = main.combat.fighter_of(n)
		if f.is_empty() or main.combat.is_dead(f):
			continue
		alive.append([n, f, main.ai.mw_pos(n), float(main.combat.magic_effect(f, 39)) > 0.0 or float(main.combat.magic_effect(f, 40)) >= 75.0])
	var maxd := float(main.combat._gmst("fMaxHeadTrackDistance", 400.0))
	if not String(main.interior).is_empty() and not bool(main.db.get_cell("int:" + String(main.interior).to_lower()).get("behave_like_exterior", false)):
		maxd *= float(main.combat._gmst("fInteriorHeadTrackMult", 0.5))
	var pts := PackedVector2Array()
	for a in alive:
		pts.append(Vector2(a[2].x, a[2].y))
	var grid := Near.new(pts, maxd)
	for a in alive:
		var n: Node3D = a[0]
		var is_player: bool = n == main.player
		if main.combat.knocked_down(a[1]) or is_player and not (main.player_body != null and main.player_body.shown):
			continue
		var sid: String = "player" if is_player else String(n.get_meta("mw_sid", ""))
		var forced = null
		if not is_player:
			var p: Dictionary = main.ai.current_package(n)
			var fighting: bool = main.ai.in_combat(n)
			if fighting or String(p.get("type", "")) == "pursue":
				forced = main.ai._target_of(p) if p.has("target") else null
				if forced == null or forced == n:
					continue
		var best := INF
		# bez celu z walki liczą się tylko aktorzy w zasięgu maxd – z siatki, w tej samej kolejności co na liście
		for bi in (range(alive.size()) if forced != null else grid.around(Vector2(a[2].x, a[2].y))):
			var b: Array = alive[bi]
			var o: Node3D = b[0]
			if o == n or b[3] or forced != null and o != forced:
				continue
			var d: Vector3 = b[2] - a[2]
			var d2 := d.length_squared()
			if d2 > minf(maxd * maxd, best) and forced == null:
				continue
			var fwd := Vector2(-sin(n.rotation.y), cos(n.rotation.y))
			if (fwd.dot(Vector2(d.x, d.y)) > 0.0 or forced != null) and main.ai._los(n, o) and main.ai.awareness(o, n):
				best = d2
				targets[sid] = o

func _turn(sid: String, n: Node3D, dt: float) -> void:
	var t = targets.get(sid)
	if t != null and not is_instance_valid(t):
		t = null
		targets.erase(sid)
	var h: HeadRotate = _mods.get(sid) if _mods.has(sid) and is_instance_valid(_mods[sid]) else null
	if t == null and (h == null or absf(h.yaw) < 1e-4 and absf(h.pitch) < 1e-4):
		if h != null:
			h.active = false
		return
	h = _modifier(sid, n)
	if h == null:
		return
	var z := 0.0
	var x := 0.0
	if t != null:
		var dir := (_head_pos(t) - _head_pos(n)).normalized()
		var mw := Vector3(dir.x, -dir.z, dir.y)          # kierunek w osiach Morrowinda
		z = -n.global_rotation.y - atan2(mw.x, mw.y)     # kierunek aktora minus kierunek celu
		z = angle_difference(h.yaw, z) + h.yaw
		z *= 1.0 - mw.z * mw.z
		x = asin(clampf(mw.z, -1.0, 1.0))
	x = clampf(x, -X_LIMIT, X_LIMIT)
	z = clampf(z, -Z_LIMIT, Z_LIMIT)
	var k := minf(dt * 5.0, 1.0)
	h.pitch = lerpf(h.pitch, x, k)
	h.yaw = lerpf(h.yaw, z, k)
	h.active = absf(h.pitch) > EPS or absf(h.yaw) > EPS
