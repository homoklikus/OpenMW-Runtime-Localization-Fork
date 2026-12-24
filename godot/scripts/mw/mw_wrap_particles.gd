extends MultiMeshInstance3D
## Cząsteczki opadów zawijane wokół kamery jak SkyManager (OpenMW 0.51, sky.cpp) dla śniegu: efekt pogody leży
## pod CameraRelativeTransform (układ względny kamery), a WrapAroundOperator co klatkę odejmuje ruch kamery
## (cząsteczki stoją w świecie) i zawija położenia do prostopadłościanu 1024 × 1024 × 800 j. wokół kamery.
## Parametry symulacji z systemu NIF (CPUParticles3D z MWControllers): liczba, czas życia, prędkość i kierunek,
## prostopadłościan i położenie emitera, rozmiar, materiał. CPUParticles3D Godota nie zawija – stąd własna
## symulacja (jak deszcz w mw_precip). Bez obrotu płatków (NiParticleRotation) – billboard bez kąta.
## Węzeł jest dzieckiem węzła opadów (położenie kamery, bez obrotu); pozycje w metrach względem kamery.

const WRAP_MW := Vector3(1024.0, 1024.0, 800.0)     # defaultWrapRange (x, y, z MW)

var half := Vector3.ZERO           # połowa zakresu w osiach Godota (m)
var rng := RandomNumberGenerator.new()
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var emit_origin := Vector3.ZERO     # położenie emitera względem kamery (m, osie Godota)
var emit_basis := Basis.IDENTITY
var emit_extents := Vector3.ZERO
var dir := Vector3.DOWN
var speed_min := 0.0
var speed_max := 0.0
var life_max := 1.0
var life_rand := 0.0
var delay := PackedFloat32Array()
var quad := 1.0

func setup(cp: CPUParticles3D, origin: Vector3, basis_to_holder: Basis) -> void:
	var u := MWCoords.UNITS_PER_METER
	half = Vector3(WRAP_MW.x, WRAP_MW.z, WRAP_MW.y) / u * 0.5
	emit_origin = origin
	emit_basis = basis_to_holder
	emit_extents = cp.emission_box_extents if cp.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX else Vector3.ZERO
	dir = (basis_to_holder * cp.direction).normalized()
	speed_min = cp.initial_velocity_min
	speed_max = cp.initial_velocity_max
	life_max = cp.lifetime
	life_rand = cp.randomness
	var qm := cp.mesh as QuadMesh
	quad = qm.size.x if qm != null else 0.1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mat: Material = qm.material if qm != null else null
	if mat is StandardMaterial3D:
		q.material = mat                                  # ten sam materiał (światło pogody z _light_effect)
		(mat as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		(mat as StandardMaterial3D).billboard_keep_scale = true
	elif mat is ShaderMaterial and mat.has_meta("mw_lit"):
		# MWGamma: wariant MWLit z billboardem węzła, wspólny z quadem CPUParticles3D (jak wyżej – światło pogody
		# z _light_effect ustawiane na materiale quadu)
		var lm := preload("res://scripts/mw/mw_lit.gd").with_opts(mat as ShaderMaterial, {"billboard": 1, "keep_scale": true})
		qm.material = lm
		q.material = lm
	mm.mesh = q
	mm.instance_count = cp.amount
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	rng.randomize()
	# handleParticleInitialState: na starcie tylko cząsteczki zapisane w NIF (śnieg 1172 z 2000), reszta dochodzi w tempie
	# emitera – liczba / (życie + los / 2) na sekundę
	var init: Dictionary = cp.get_meta("mw_initial", {})
	var active := mini(int(init.get("count", cp.amount)), cp.amount)
	var rate := cp.amount / maxf(life_max * (1.0 - life_rand * 0.5), 0.001)
	# stan ustalony: cząsteczki rozłożone w całym zakresie zawijania, w różnym wieku (OpenMW: stan z NIF zawinięty)
	for i in cp.amount:
		pos.append(Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y), rng.randf_range(-half.z, half.z)))
		vel.append(dir * rng.randf_range(speed_min, speed_max))
		var l := life_max * (1.0 - life_rand * rng.randf())
		life.append(l)
		age.append(rng.randf() * l)
		delay.append(0.0 if i < active else (i - active + 1) / rate)

func _wrap(p: Vector3) -> Vector3:
	# WrapAroundOperator::operateParticles – osobno w każdej osi
	for j in 3:
		var h: float = half[j]
		var r := 2.0 * h
		if p[j] < -h:
			p[j] = h + fmod(p[j] - h, r)
		elif p[j] > h:
			p[j] = fmod(p[j] + h, r) - h
	return p

func _spawn(i: int) -> void:
	var e := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * emit_extents
	pos[i] = _wrap(emit_origin + emit_basis * e)
	vel[i] = dir * rng.randf_range(speed_min, speed_max)
	life[i] = life_max * (1.0 - life_rand * rng.randf())
	age[i] = 0.0

## dt – czas symulacji, cam_delta – ruch kamery od poprzedniej klatki (m, osie Godota).
func step(dt: float, cam_delta: Vector3) -> void:
	for i in pos.size():
		if delay[i] > 0.0:                   # jeszcze niewyemitowana
			delay[i] -= dt
			if delay[i] <= 0.0:
				_spawn(i)
			continue
		age[i] += dt
		if age[i] >= life[i]:
			_spawn(i)
			continue
		pos[i] = _wrap(pos[i] + vel[i] * dt - cam_delta)
	var mm := multimesh
	var b := Basis.IDENTITY.scaled(Vector3(quad, quad, quad))
	var none := Basis.from_scale(Vector3.ZERO)
	for i in pos.size():
		mm.set_instance_transform(i, Transform3D(none if delay[i] > 0.0 else b, pos[i]))
