extends Node3D
## Opady jak SkyManager (sky.cpp, OpenMW 0.51): deszcz – cząsteczki z tx_raindrop_01 (createRain: rozmiar 5–15 j.,
## wyrównanie FIXED – pion, ściśnięcie poziome 0,1, życie 1 s, emisja w prostopadłościanie Rain_Diameter ×
## Rain_Diameter × (Rain_Height_Min + Rain_Height_Max) / 2 wokół kamery, tempo Max_Raindrops / Rain_Entrance_Speed × 20
## na sekundę – RainCounter z dt ≤ 0,2 s, prędkość (0, v·sin a, −v / cos a), a = −atan(wiatr / 50), v =
## Weather_Precip_Gravity – RainShooter, zawijanie względem ruchu kamery – WrapAroundOperator, alfa = alfa opadów ×
## 0,6 – WeatherAlphaOperator, zamrożenie pod wodą); efekty cząsteczkowe pogody (ashcloud, blightcloud, snow,
## blizzard – modele NIF z cząsteczkami) przy kamerze, obrócone w kierunku burzy (Weather::defaultDirection → kierunek).

const UNITS := MWCoords.UNITS_PER_METER
## Model efektu cząsteczkowego pogody (Weather::mParticleEffect, ścieżka VFS NIF) → przekonwertowany GLB.
static func effect_glb(path: String) -> String:
	var p := path.to_lower().replace("\\", "/")
	if p.is_empty():
		return ""
	if not p.begins_with("meshes/"):
		p = "meshes/" + p
	return p.get_basename() + ".glb"

var models = null                 # MWModelCache (efekty pogody)
var data_root := ""
var camera: Camera3D = null

# stan deszczu (jednostki MW, układ MW względem kamery)
var rain := false
var rate := 0.0
var range_mw := Vector3(600, 600, 450)
var velocity := Vector3.ZERO
var angle := 0.0
var alpha := 1.0
var frozen := false
var pos := PackedVector3Array()
var age := PackedFloat32Array()
var size := PackedFloat32Array()
var _emit_acc := 0.0
var _prev_cam := Vector3.INF
var _mm: MultiMeshInstance3D = null
var _mat: StandardMaterial3D = null

# efekt cząsteczkowy
var effect_path := ""                 # SkyManager::mCurrentParticleEffect
var is_storm := false                 # SkyManager::mIsStorm – obrót efektu w kierunek burzy tylko w czasie burzy
var effect_node: Node3D = null
var storm_dir := Vector3(0, 1, 0)   # MW
var storm_rotation := Vector3(0, 1, 0)
const PREPROCESS_FPS := 4
const WrapParticles := preload("res://scripts/mw/mw_wrap_particles.gd")
var _wraps: Array = []
var _prev_cam_g := Vector3.INF
var _restore_fps := 0                # klatki do przywrócenia fixed_fps = 0 po symulacji wstępnej

const MAX_DROPS := 4096

func _ready() -> void:
	top_level = true
	_mm = MultiMeshInstance3D.new()
	_mm.name = "Rain"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_texture = _load_tex("tx_raindrop_01")
	q.material = preload("res://scripts/mw/mw_lit.gd").gamma_material(_mat)   # MWGamma: wartości gamma
	mm.instance_count = MAX_DROPS
	mm.visible_instance_count = 0
	_mm.multimesh = mm
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm.extra_cull_margin = 16384.0
	add_child(_mm)

func _load_tex(name: String) -> Texture2D:
	var p := MWModelCache.resolve_root(data_root, "textures/%s.png" % name).path_join("textures/%s.png" % name)
	if data_root.is_empty() or not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(p)
	return ImageTexture.create_from_image(img) if img != null else null

## SkyManager::setWeather – parametry z wyniku pogody (mw_weather.compute).
func set_weather(r: Dictionary, light: Color) -> void:
	rain = bool(r.get("rain", false))
	var diameter := float(r.get("rain_diameter", 600.0))
	range_mw = Vector3(diameter, diameter, (float(r.get("rain_height_min", 200.0)) + float(r.get("rain_height_max", 700.0))) / 2.0)
	var entrance := maxf(float(r.get("rain_entrance_speed", 7.0)), 0.001)
	rate = float(r.get("rain_max_raindrops", 450)) / entrance * 20.0
	var speed := float(r.get("rain_speed", 575.0))
	angle = -atan(float(r.get("wind_speed", 0.0)) / 50.0)
	velocity = Vector3(0.0, speed * sin(angle), -speed / cos(angle))
	alpha = float(r.get("precip_alpha", 1.0))
	if _mat != null and _mm != null:
		preload("res://scripts/mw/mw_lit.gd").set_color((_mm.multimesh.mesh as PrimitiveMesh).material,
			Color(light.r, light.g, light.b, alpha * 0.6))
	_set_effect(String(r.get("particle_effect_path", "")))
	is_storm = bool(r.get("is_storm", false))
	storm_dir = r.get("storm_dir", Vector3(0, 1, 0))
	storm_rotation = r.get("storm_rotation", Vector3(0, 1, 0))
	if not rain:
		pos.clear()
		age.clear()
		size.clear()

func _set_effect(path: String) -> void:
	if path == effect_path:
		return
	effect_path = path
	if effect_node != null:
		effect_node.queue_free()
		effect_node = null
	for w in _wraps:
		if is_instance_valid(w):
			w.queue_free()
	_wraps.clear()
	if not path.is_empty() and models != null:
		var inst: Node3D = models.instantiate(effect_glb(path))
		if inst != null:
			effect_node = Node3D.new()
			effect_node.name = "WeatherEffect"
			effect_node.add_child(inst)
			add_child(effect_node)
			# handleParticleInitialState: OpenMW startuje system ze stanem cząsteczek zapisanym w NIF (śnieg i pył
			# są od razu w powietrzu); CPUParticles3D nie przyjmuje gotowego stanu – symulacja wstępna przez pełny czas
			# życia daje stan ustalony (konwerter nie przenosi stanu z NIF)
			# symulacja wstępna krokami 1/4 s (fixed_fps na czas pierwszej klatki): przy domyślnych 1/30 s śnieg
			# (2000 cząstek × 33 s) to ~2 mln kroków w jednej klatce – zauważalny przestój przy zmianie pogody
			for cp in inst.find_children("*", "CPUParticles3D", true, false):
				(cp as CPUParticles3D).fixed_fps = PREPROCESS_FPS
				(cp as CPUParticles3D).preprocess = (cp as CPUParticles3D).lifetime
				var q := (cp as CPUParticles3D).mesh as PrimitiveMesh
				if q != null and q.material != null:  # własny materiał (scena modelu w pamięci podręcznej – wspólna)
					q = q.duplicate() as PrimitiveMesh
					q.material = preload("res://scripts/mw/mw_lit.gd").plain_material(q.material)
					(cp as CPUParticles3D).mesh = q
			_restore_fps = 2
			# SkyManager: efekt pod CameraRelativeTransform – cząsteczki w układzie kamery (przesuwają się z nią);
			# śnieg (i efekt przy deszczu) dodatkowo WrapAroundOperator (ruch kamery odejmowany, zawijanie wokół kamery)
			_wraps.clear()
			for cp in inst.find_children("*", "CPUParticles3D", true, false):
				var c := cp as CPUParticles3D
				if rain or path == "meshes/snow.nif":      # occlusionEnabledForEffect: mRainEffect albo weathersnow
					var rel := global_transform.affine_inverse() * c.global_transform
					var w := WrapParticles.new()
					w.name = "Wrap_" + c.name
					w.setup(c, rel.origin, rel.basis)
					c.emitting = false
					c.visible = false
					add_child(w)
					_wraps.append(w)
				else:
					c.local_coords = true
					c.set_notify_transform(true)
					if c.has_method("_update_gravity"):
						c.call("_update_gravity")

## Oświetlenie cząsteczek pogody jak w OpenMW 0.51: system cząsteczek ma kolory wierzchołków, więc materiał NIF
## dostaje colorMode = AMBIENT_AND_DIFFUSE (nifloader.cpp, applyDrawableProperties(…, true)) – kolor cząsteczki
## zastępuje ambient i diffuse materiału (także diffuse = (0, 0, 0, alfa) z AlphaFadera); SkyManager zostawia
## tylko słońce (simpleLighting: endLight = 0): kolor = kolor cząsteczki × (otoczenie + słońce × N·L) + emissive NIF.
## NifOsg::ParticleSystem::drawImplementation: jedna normalna (0,3; 0,3; 0,3) dla całego systemu, w układzie jego
## węzła – N·L zależy więc od obrotu węzła w NIF i obrotu efektu w kierunek burzy, nie od kamery ani cząsteczki.
## Liczone tu, bez oświetlenia Godota; alfa × alfa opadów (WeatherAlphaOperator). Materiał z konwertera (mw_material).
var sun_color := Color.BLACK
var ambient_color := Color.WHITE
var sun_dir_mw := Vector3(0, 0, 1)            # kierunek DO światła (układ MW)
const PARTICLE_NORMAL := Vector3(0.57735, 0.57735, -0.57735)      # (1, 1, 1) / √3 układu węzła MW → (x, z, −y) Godota

func particle_lambert(b: Basis) -> float:
	var l := Vector3(sun_dir_mw.x, sun_dir_mw.z, -sun_dir_mw.y)
	return clampf((b.orthonormalized() * PARTICLE_NORMAL).dot(l), 0.0, 1.0)

func _light_effect(a: float) -> void:
	if effect_node == null:
		return
	for cp in effect_node.find_children("*", "CPUParticles3D", true, false):
		var q := (cp as CPUParticles3D).mesh as PrimitiveMesh
		var mat: Material = q.material if q != null else null
		if not (mat is StandardMaterial3D or (mat is ShaderMaterial and mat.has_meta("mw_lit"))):
			continue
		var m: Dictionary = cp.get_meta("mw_material", {})
		var me: Array = m.get("emissive", [0.0, 0.0, 0.0])
		var k := particle_lambert((cp as Node3D).global_basis)
		var light := ambient_color + sun_color * k
		preload("res://scripts/mw/mw_lit.gd").set_color(mat,
			Color(minf(light.r + me[0], 1.0), minf(light.g + me[1], 1.0), minf(light.b + me[2], 1.0), a))

func _process(dt: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var cam_mw := MWCoords.godot_to_mw(camera.global_position)
	global_position = camera.global_position
	global_basis = Basis.IDENTITY
	if _restore_fps > 0:
		_restore_fps -= 1
		if _restore_fps == 0 and effect_node != null:
			for cp in effect_node.find_children("*", "CPUParticles3D", true, false):
				(cp as CPUParticles3D).fixed_fps = 0
	var cg := camera.global_position
	var cdelta := Vector3.ZERO if _prev_cam_g == Vector3.INF else cg - _prev_cam_g
	_prev_cam_g = cg
	for w in _wraps:
		w.visible = not frozen
		if not frozen:
			w.step(dt, cdelta)
	if effect_node != null:
		effect_node.visible = not frozen
	if effect_node != null and is_storm:
		# SkyManager::setWeather (0.52): obrót efektu z Weather::mStormParticleRotation (Blizzard: (−1, 0, 0)) w kierunek burzy
		var from := storm_rotation
		var a := atan2(from.x, from.y) - atan2(storm_dir.x, storm_dir.y)
		effect_node.basis = Basis(Vector3.UP, a)
	_light_effect(alpha)                      # po obrocie efektu
	if not rain:
		_prev_cam = cam_mw
		_mm.multimesh.visible_instance_count = 0
		return
	if not frozen:
		_simulate(dt, cam_mw)
	_prev_cam = cam_mw
	_draw()

func _simulate(dt: float, cam_mw: Vector3) -> void:
	var diff := Vector3.ZERO if _prev_cam == Vector3.INF else cam_mw - _prev_cam
	var half := range_mw / 2.0
	var i := 0
	while i < pos.size():
		age[i] += dt
		if age[i] >= 1.0:                                  # życie 1 s
			pos.remove_at(i)
			age.remove_at(i)
			size.remove_at(i)
			continue
		var p: Vector3 = pos[i] + velocity * dt - diff
		for j in 3:                                        # WrapAroundOperator
			if p[j] < -half[j]:
				p[j] = half[j] + fmod(p[j] - half[j], range_mw[j])
			elif p[j] > half[j]:
				p[j] = fmod(p[j] + half[j], range_mw[j]) - half[j]
		pos[i] = p
		i += 1
	_emit_acc += rate * minf(dt, 0.2)                      # RainCounter: dt ≤ 0,2 s
	while _emit_acc >= 1.0 and pos.size() < MAX_DROPS:
		_emit_acc -= 1.0
		pos.append(Vector3(randf_range(-half.x, half.x), randf_range(-half.y, half.y), randf_range(-half.z, half.z)))
		age.append(0.0)
		size.append(randf_range(5.0, 15.0))
	_emit_acc = minf(_emit_acc, 1.0)

func _draw() -> void:
	var mm := _mm.multimesh
	var n := mini(pos.size(), MAX_DROPS)
	mm.visible_instance_count = n
	# kwadrat w płaszczyźnie X–Z (MW), szerokość 0,1 × rozmiar, wysokość = rozmiar, pochylony o −a wokół X (RainShooter)
	var tilt := Basis(Vector3.RIGHT, angle)
	for k in n:
		var s := size[k] / UNITS
		var b := tilt * Basis(Vector3(s * 0.1, 0, 0), Vector3(0, s, 0), Vector3(0, 0, 1))
		var p: Vector3 = pos[k]
		mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, p.z, -p.y) / UNITS))
