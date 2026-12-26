extends MultiMeshInstance3D
## Cząsteczki z koliderami (NiPlanarCollider, NiSphericalCollider) i bombą (NiParticleBomb) – operatory z nifosg/particle.cpp
## OpenMW 0.52. CPUParticles3D Godota nie zna zderzeń, więc te systemy (w danych gry tylko light_sotha_sparks) liczy ten
## węzeł: dziecko CPUParticles3D, które oddaje parametry (emisja, grawitacja, materiał, krzywe), ale samo nie jest rysowane.
##
## Kolejność jak w osgParticle: emiter, operatory z krokiem klatki (grawitacja, bomba, kolidery w kolejności NIF), potem
## przesunięcie o prędkość × dt. Płaszczyzny i kule są w układzie węzła systemu (Program::ABSOLUTE_RF – do świata).

var cp: CPUParticles3D
var ops: Array = []
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var rate := 1.0
var quota := 1
var life0 := 1.0
var life_random := 0.0
var time := 0.0
var bounces := 0                      # diagnostyka/testy
var _carry := 0.0
var _rng := RandomNumberGenerator.new()
var _node: Node3D                     # węzeł systemu (układ koliderów)
var _layers := 0

func _ready() -> void:
	cp = get_parent() as CPUParticles3D
	var m: Dictionary = cp.get_meta("mw_ops")
	ops = m.ops
	rate = float(m.rate)
	quota = int(m.quota)
	life0 = float(m.life)
	life_random = float(m.life_random)
	_rng.randomize()
	top_level = not cp.local_coords
	if top_level:
		global_transform = Transform3D.IDENTITY
	_layers = cp.layers
	layers = _layers
	cp.layers = 0                           # rysuje ten węzeł
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 64.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = cp.mesh                       # ten sam kwadrat i materiał (MWLit podmienia go w miejscu)
	mm.instance_count = quota
	mm.visible_instance_count = 0
	multimesh = mm
	_prewarm()

func _prewarm() -> void:
	# handleParticleInitialState – stan zapisany w NIF: jak preprocess CPUParticles3D
	var t := cp.preprocess
	while t > 0.0:
		step(minf(t, 1.0 / 30.0), true)
		t -= 1.0 / 30.0

func _process(dt: float) -> void:
	if not cp.is_visible_in_tree():
		return
	if cp.layers != 0:                      # zmiana warstw (np. model postaci w odbiciu)
		_layers = cp.layers
		layers = _layers
		cp.layers = 0
	if multimesh.mesh != cp.mesh:
		multimesh.mesh = cp.mesh
	step(dt * cp.speed_scale, cp.emitting)
	_draw()

func _space() -> Transform3D:
	return Transform3D.IDENTITY if cp.local_coords else cp.global_transform

## Układ węzła systemu cząsteczek (tam są kolidery): przy emisji w układzie świata CPUParticles3D leży pod emiterem.
func _program_xform() -> Transform3D:
	if cp.local_coords:
		return Transform3D.IDENTITY
	if _node == null or not is_instance_valid(_node):
		_node = cp.get_node_or_null(cp.get_meta("mw_system", ^".")) as Node3D
		if _node == null:
			_node = cp
	return _node.global_transform

func step(dt: float, emit: bool) -> void:
	if dt <= 0.0:
		return
	var xf := _space()
	time += dt
	if emit:
		_carry += rate * dt
		var n := int(_carry)
		_carry -= n
		for i in n:
			if pos.size() >= quota:
				break
			_spawn(xf)
	var px := _program_xform()
	var grav := cp.gravity
	var radial := cp.radial_accel_min
	for i in pos.size():
		var v := vel[i]
		v += grav * dt
		if radial != 0.0:
			var d := pos[i] - xf.origin
			if d.length_squared() > 1e-9:
				v += d.normalized() * radial * dt
		for o in ops:
			match String(o.type):
				"collider_plane": v = _plane(o, px, pos[i], v, dt)
				"collider_sphere": v = _sphere(o, px, pos[i], v, dt)
				"bomb": v = _bomb(o, px, pos[i], v, dt)
		vel[i] = v
	var k := 0
	for i in pos.size():
		age[i] += dt
		if age[i] >= life[i]:
			continue
		if k != i:
			vel[k] = vel[i]
			age[k] = age[i]
			life[k] = life[i]
		pos[k] = pos[i] + vel[k] * dt
		k += 1
	pos.resize(k)
	vel.resize(k)
	age.resize(k)
	life.resize(k)

func _spawn(xf: Transform3D) -> void:
	var e := Vector3.ZERO
	var idx := -1
	match cp.emission_shape:
		CPUParticles3D.EMISSION_SHAPE_BOX:
			var x := cp.emission_box_extents
			e = Vector3(_rng.randf_range(-x.x, x.x), _rng.randf_range(-x.y, x.y), _rng.randf_range(-x.z, x.z))
		CPUParticles3D.EMISSION_SHAPE_POINTS:
			var pts := cp.emission_points
			if not pts.is_empty():
				e = pts[_rng.randi() % pts.size()]
		CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS:
			idx = _rng.randi() % cp.emission_points.size()
			e = cp.emission_points[idx]
	var dir := cp.direction.normalized() if cp.direction != Vector3.ZERO else Vector3.UP
	if idx >= 0:
		dir = cp.emission_normals[idx]
	if cp.spread > 0.0:
		var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
		dir = dir.rotated(side, deg_to_rad(cp.spread) * _rng.randf()).rotated(cp.direction.normalized(), _rng.randf() * TAU)
	var b := xf.basis.orthonormalized()
	pos.append(xf * e)
	vel.append(b * dir * _rng.randf_range(cp.initial_velocity_min, cp.initial_velocity_max))
	age.append(0.0)
	life.append(life0 + life_random * _rng.randf())

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## PlanarCollider::operate.
func _plane(o: Dictionary, px: Transform3D, p: Vector3, v: Vector3, dt: float) -> Vector3:
	var b := px.basis.orthonormalized()
	var n0 := _v(o.normal)
	var n := b * n0
	var dist := n.dot(p - px * (n0 * float(o.distance)))
	var vn := v.dot(n)
	if dist * vn >= 0.0 or dist * (dist + vn * dt) > 0.0:
		return v
	var rel := p - px * _v(o.position)
	# składowe extents celowo zamienione miejscami (uwaga w particle.cpp)
	if absf(rel.dot(b * _v(o.x))) > float(o.extents[1]) * 0.5 or absf(rel.dot(b * _v(o.y))) > float(o.extents[0]) * 0.5:
		return v
	bounces += 1
	return (v - n * (2.0 * vn)) * float(o.bounce)

## SphericalCollider::operate – odbicie od powierzchni (od środka i z zewnątrz).
func _sphere(o: Dictionary, px: Transform3D, p: Vector3, v: Vector3, dt: float) -> Vector3:
	var center := px * _v(o.center)
	var r2 := float(o.radius) * float(o.radius)
	var cent := p - center
	var v2 := v.length_squared()
	if v2 <= 0.0:
		return v
	var inside := cent.length_squared() <= r2
	if not inside and cent.dot(v) >= 0.0:
		return v
	var bb := -cent.dot(v) / v2
	var u := cent + v * bb
	if not inside and u.length_squared() >= r2:
		return v
	var d := sqrt(maxf(0.0, (r2 - u.length_squared()) / v2))
	var k := d + bb if inside else bb - d
	if k >= dt:
		return v
	var n := (p + v * k - center).normalized()
	bounces += 1
	return (v - n * (2.0 * v.dot(n))) * float(o.bounce)

## ParticleBomb::operate – od startu przez czas trwania.
func _bomb(o: Dictionary, px: Transform3D, p: Vector3, v: Vector3, dt: float) -> Vector3:
	if time < float(o.start) or time >= float(o.start) + float(o.duration):
		return v
	var rel := p - px * _v(o.position)
	var dist := rel.length()
	var dir := rel.normalized()
	var decay := 1.0
	match int(o.decay):
		1: decay = 1.0 - dist / float(o.range)
		2: decay = exp(-dist / float(o.range))
	if decay <= 0.0:
		return v
	var axis := (px.basis.orthonormalized() * _v(o.direction)).normalized()
	match int(o.symmetry):
		1: dir = (dir - axis * axis.dot(dir)).normalized()
		2: dir = -axis if axis.dot(dir) < 0.0 else axis
	return v + dir * float(o.strength) * decay * dt

func _draw() -> void:
	var mm := multimesh
	mm.visible_instance_count = pos.size()
	var sc := cp.scale_amount_curve
	var ramp := cp.color_ramp
	var ns := cp.global_basis.get_scale() if not cp.local_coords else Vector3.ONE
	for i in pos.size():
		var t := clampf(age[i] / life[i], 0.0, 1.0)
		var s := sc.sample_baked(t) if sc != null else 1.0
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(ns * maxf(s, 1e-4)), pos[i]))
		mm.set_instance_color(i, cp.color * (ramp.sample(t) if ramp != null else Color.WHITE))
		mm.set_instance_custom_data(i, Color(0, t, 0, 0))
