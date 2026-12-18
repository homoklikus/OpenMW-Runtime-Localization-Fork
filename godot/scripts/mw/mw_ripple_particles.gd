extends Node3D
## Kręgi na wodzie bez shadera wody jak OpenMW 0.51 (RippleSimulation bez RipplesSurface): cząsteczki płaskie
## (ParticleSystem FIXED, oś X w prawo, Y w dół) na wysokości wody, tekstura textures/water/<Water_RippleTexture>NN.dds
## przełączana co 0,3 / Water_RippleFrameCount s (FlipController, czas klatek), rozmiar 15 → 180 j. przez
## Water_RippleLifetime, kolor (1, 1, 1, 0,7) × alfa 1 → 0, obrót Water_RippleRotSpeed rad/s z losowego kąta,
## najwyżej Water_MaxNumberRipples żywych (ponad – najstarsza użyta ponownie). Materiał: oświetlenie otoczenia
## i rozproszone (ambient 1, diffuse = kolor cząsteczki), bez zapisu głębi, z przesunięciem ku kamerze.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, blend_mix;
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;   // surowe wartości (gamma) – MWGamma.mw_tex
instance uniform float alpha = 0.7;
global uniform float mw_gamma;
vec3 mw_tex(vec3 s) {
	if (mw_gamma > 0.5) return s;
	return mix(pow((s + 0.055) / 1.055, vec3(2.4)), s / 12.92, vec3(lessThanEqual(s, vec3(0.04045))));
}
global uniform vec4 mw_sun_dir;
global uniform vec4 mw_sun_diffuse;
global uniform vec4 mw_ambient;
void fragment() {
	vec4 c = texture(tex, UV);
	ALPHA = c.a * alpha;
	ROUGHNESS = 1.0;
	if (mw_gamma > 0.5) {
		// ripplesimulation.cpp: materiał ambient 1, diffuse = kolor cząsteczki (biały), oświetlenie w gamma
		// z globalnych MWLit (słońce na poziomą taflę); bez świateł punktowych
		float nl = mw_sun_dir.w > 0.5 ? max(mw_sun_dir.y, 0.0) : 0.0;
		ALBEDO = vec3(0.0);
		EMISSION = c.rgb * clamp(mw_ambient.rgb + mw_sun_diffuse.rgb * nl, 0.0, 1.0);
	} else {
		ALBEDO = mw_tex(c.rgb);
	}
}
"""

var frames: Array[Texture2D] = []
var frame_time := 0.075            # 0,3 / liczba klatek
var lifetime := 3.0
var rot_speed := 0.5
var max_ripples := 75
var water_y := 0.0                 # wysokość wody (m, Godot)
var paused := false
var parts: Array = []              # [{"node": MeshInstance3D, "age": s, "angle": rad}]
var _mat: ShaderMaterial = null
var _mesh: PlaneMesh = null
var _time := 0.0

func setup(frame_textures: Array, life: float, rot: float, max_n: int) -> void:
	frames.assign(frame_textures)
	frame_time = 0.3 / maxf(1.0, float(frames.size()))
	lifetime = maxf(life, 0.001)
	rot_speed = rot
	max_ripples = max_n
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	_mat.render_priority = 1
	if not frames.is_empty():
		_mat.set_shader_parameter("tex", frames[0])
	_mesh = PlaneMesh.new()
	_mesh.size = Vector2.ONE
	_mesh.material = _mat

func alive() -> int:
	return parts.size()

## RippleSimulation::emitRipple: tylko blisko wysokości wody (< 20 j.); pozycja w płaszczyźnie wody.
func emit(pos: Vector3) -> bool:
	if absf(pos.y - water_y) * MWCoords.UNITS_PER_METER >= 20.0 or frames.is_empty() or _mesh == null:
		return false
	if max_ripples <= 0:
		return false
	var p: Dictionary
	if parts.size() > max_ripples:
		var oldest := 0
		for i in parts.size():
			if float(parts[i].age) > float(parts[oldest].age):
				oldest = i
		p = parts[oldest]
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 << 10                       # jak woda (LAYER_WATER – Mask_Water)
		add_child(mi)
		p = {"node": mi}
		parts.append(p)
	p.age = 0.0
	p.angle = randf() * TAU - PI
	p.pos = Vector3(pos.x, water_y + 0.01, pos.z)
	_place(p)
	return true

func _place(p: Dictionary) -> void:
	var t := clampf(float(p.age) / lifetime, 0.0, 1.0)
	var s := lerpf(15.0, 180.0, t) / MWCoords.UNITS_PER_METER
	var mi: MeshInstance3D = p.node
	mi.transform = Transform3D(Basis(Vector3.UP, -float(p.angle)).scaled(Vector3(s, 1.0, s)), p.pos)
	mi.set_instance_shader_parameter("alpha", 0.7 * (1.0 - t))

func tick(dt: float) -> void:
	if paused:
		return
	_time += dt
	if not frames.is_empty() and _mat != null:
		_mat.set_shader_parameter("tex", frames[int(_time / frame_time) % frames.size()])
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		p.age = float(p.age) + dt
		if float(p.age) >= lifetime:
			(p.node as Node).queue_free()
			parts.remove_at(i)
		else:
			p.angle = float(p.angle) + rot_speed * dt
			_place(p)
		i -= 1

func clear() -> void:
	for p in parts:
		(p.node as Node).queue_free()
	parts.clear()
