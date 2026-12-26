class_name MWFogEffect
extends CompositorEffect
const MWGamma := preload("res://scripts/mw/mw_gamma.gd")
const RenderThread := preload("res://scripts/mw/mw_render_thread.gd")
## Mgła jak OpenMW 0.52 (files/shaders/compatibility/fog.glsl, computeFog) jako efekt kompozytora po niebie
## (przed obiektami przezroczystymi – woda ma mgłę we własnym shaderze):
##   odległość: radialna (length(pos), [Fog] radial fog) albo wzdłuż osi widoku (|pos.z|),
##   liniowa: clamp((d − start) / (end − start)), wykładnicza ([Fog] exponential fog):
##   1 − exp(−2 · max(0, d − start / 2) / (end − start / 2)),
##   mieszanie z kolorem mgły w przestrzeni wyświetlanej (OpenMW liczy w gamma, bez sRGB) – mgła Godota miesza w
##   przestrzeni liniowej i przez smoothstep, przez co przy dużej głębokości (zamieć 2,8) ciemne obiekty znikały
##   przy samej kamerze; sky blending ([Fog] sky blending): (far − d) / (far − far · start), do kwadratu – zanik
##   w kolor horyzontu nieba (w porcie: kolor mgły – horyzont nieba portu ma kolor mgły).
## Przestrzeń wyświetlana portu: w trybie gamma (MWGamma) bufor zawiera wartości wyświetlane, w buforze liniowym
## wartość wewnętrzna x jest pokazywana jako x^(1/2,2) (LUT apply_gamma_space).
## Od 0.52 geometria pod wodą widziana znad wody ma mgłę podwodną w kolorze wody na odcinku od powierzchni (także przy
## zwykłej wodzie i bez załamania) – woda nie dolicza jej już sama (mw_environment.gd, WATER_SHADER).
## Piksele nieba (głębia 0 – odwrócona Z) bez mgły, jak w OpenMW (niebo poza fog.glsl).

var fog_color := Color(0.5, 0.5, 0.5):    # kolor wyświetlany (gamma)
	set(v):
		fog_color = v
		_touch()
var fog_start := 0.0:                       # m
	set(v):
		fog_start = v
		_touch()
var fog_end := 1.0e6:                       # m
	set(v):
		fog_end = v
		_touch()
var far := 468.0:                           # m – zasięg widzenia (sky blending)
	set(v):
		far = v
		_touch()
var exponential := false:
	set(v):
		exponential = v
		_touch()
var radial := false:
	set(v):
		radial = v
		_touch()
var sky_blending := false:
	set(v):
		sky_blending = v
		_touch()
var sky_blending_start := 0.8:
	set(v):
		sky_blending_start = v
		_touch()
var active := true:
	set(v):
		active = v
		_touch()

# Woda komórki (fog.glsl computeFog 0.52): poziom (m), widoczna, length(otoczenie)
var water_y := 0.0:
	set(v):
		water_y = v
		_touch()
var water_on := false:
	set(v):
		water_on = v
		_touch()
var water_ambient := 0.0:
	set(v):
		water_ambient = v
		_touch()

# Parametry dla wątku rysowania – raz na klatkę, po wszystkich zmianach (mw_render_thread.gd)
var _box := RenderThread.Mailbox.new()
var _touched := false

func _touch() -> void:
	if not _touched:
		_touched = true
		_commit.call_deferred()

func _commit() -> void:
	_touched = false
	_box.post([active, PackedFloat32Array([fog_color.r, fog_color.g, fog_color.b, water_ambient, fog_start, fog_end, far, far * sky_blending_start,
		1.0 if exponential else 0.0, 1.0 if radial else 0.0, 1.0 if sky_blending else 0.0, 1.0 if water_on else 0.0]), water_y])

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID

const SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(push_constant, std430) uniform Params {
	vec4 proj_a;          // P00, P11, P20, P21 (rzutowanie sceny Godota)
	vec4 proj_b;          // P22, P32, 1 – rzutowanie prostokątne, wysokość kamery nad wodą (m)
	vec4 up;              // kierunek „w górę” świata w przestrzeni widoku
	vec4 fog_color;       // rgb – kolor wyświetlany, a – length(otoczenie) (kolor wody)
	vec4 range;           // start, end, far, sky blending start (m)
	vec4 flags;           // exponential, radial, sky blending, woda
	vec4 size;            // szerokość, wysokość, 1 – bufor w wartościach gamma (MWGamma), nieużywane
} p;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size.xy;
	float depth = texture(depth_tex, uv).r;
	if (depth <= 0.0) return;               // niebo (odwrócona głębia: 0 – nieskończoność)
	vec2 ndc = uv * 2.0 - 1.0;
	vec3 pos;
	if (p.proj_b.z > 0.5) {
		pos.z = (depth - p.proj_b.y) / p.proj_b.x;
		pos.xy = ndc / p.proj_a.xy;
	} else {
		pos.z = -p.proj_b.y / (depth + p.proj_b.x);
		pos.xy = -pos.z * (ndc + p.proj_a.zw) / p.proj_a.xy;
	}
	float dist = p.flags.y > 0.5 ? length(pos) : abs(pos.z);
	// część drogi pod wodą: mgła w kolorze wody (kamera nad wodą, punkt pod wodą); reszta – zwykła mgła
	float u = 0.0;
	float cam_h = p.proj_b.w;
	if (p.flags.w > 0.5 && cam_h >= 0.0) {
		float h = cam_h + dot(p.up.xyz, pos);
		if (h < 0.0) {
			float wd = dist * clamp(-h / (cam_h - h), 0.0, 1.0);
			const float FADE = 0.25;
			float dc = sqrt(1.0 + 4.0 * FADE * FADE);
			u = clamp(FADE * FADE / (-0.5 * dc + 0.5 - wd * 69.99125 / 2500.0) + 0.5 * dc + 0.5, 0.0, 1.0);
			dist -= wd;
		}
	}
	float s = p.range.x, e = p.range.y;
	float f;
	if (p.flags.x > 0.5)
		f = 1.0 - exp(-2.0 * max(0.0, dist - s / 2.0) / max(e - s / 2.0, 1e-6));
	else
		f = clamp((dist - s) / max(e - s, 1e-6), 0.0, 1.0);
	vec4 c = imageLoad(color_image, px);
	vec3 g = p.size.z > 0.5 ? max(c.rgb, vec3(0.0)) : pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	g = mix(g, vec3(0.090195, 0.115685, 0.12745) * p.fog_color.a, u);
	g = mix(g, p.fog_color.rgb, f);
	if (p.flags.z > 0.5 && (p.flags.w < 0.5 || cam_h >= 0.0)) {
		float fade = clamp((p.range.z - dist) / max(p.range.z - p.range.w, 1e-6), 0.0, 1.0);
		fade *= fade;
		g = mix(p.fog_color.rgb, g, fade);
	}
	c.rgb = p.size.z > 0.5 ? g : pow(g, vec3(2.2));
	imageStore(color_image, px, c);
}
"""

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_SKY
	_commit()
	RenderingServer.call_on_render_thread(_init_compute)

## true, gdy mgła obiektów nieprzezroczystych idzie przez ten efekt: ich materiały mają wtedy wyłączoną mgłę
## środowiska (disable_fog / fog_disabled), a obiekty przezroczyste zostają przy mgle środowiska Godota (efekt
## działa po niebie, przed przezroczystymi – mieszanie liniowe, przybliżenie; zakres jak OpenMW).
static var in_use := false
static var _terrain_shader: Shader = null

## Shader terenu bez mgły środowiska, gdy mgłę liczy efekt (inaczej – oryginał).
static func terrain_shader(base: Shader) -> Shader:
	if not in_use:
		return base
	if _terrain_shader == null:
		_terrain_shader = Shader.new()
		_terrain_shader.code = base.code.replace("render_mode ", "render_mode fog_disabled, ")
	return _terrain_shader

## Materiały nieprzezroczyste sceny modelu (PackedScene – zasoby wspólne dla wszystkich instancji): mgła
## środowiska wyłączona (liczy ją efekt kompozytora w przestrzeni wyświetlanej).
static func opaque_without_env_fog(ps: PackedScene) -> void:
	if not in_use or ps == null:
		return
	var st := ps.get_state()
	for i in st.get_node_count():
		for j in st.get_node_property_count(i):
			var v = st.get_node_property_value(i, j)
			if v is Mesh:
				for si in (v as Mesh).get_surface_count():
					_no_fog((v as Mesh).surface_get_material(si))
			elif v is Material:
				_no_fog(v)

static func _no_fog(m) -> void:
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		if bm.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
				BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
			bm.disable_fog = true

## Efekt działa tylko z RenderingDevice (Forward+ / Mobile); w trybie zgodności – mgła środowiska.
static func supported() -> bool:
	return RenderingServer.get_rendering_device() != null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		RenderThread.free_rids(_rd, [_pipeline, _shader, _sampler])

func _init_compute() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = SHADER
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if not spirv.compile_error_compute.is_empty():
		push_error("MWFogEffect: " + spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipeline = _rd.compute_pipeline_create(_shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	_sampler = _rd.sampler_create(ss)

func _render_callback(callback_type: int, render_data: RenderData) -> void:
	var p: Array = _box.data
	if p.is_empty() or not p[0] or _rd == null or not _pipeline.is_valid() or callback_type != EFFECT_CALLBACK_TYPE_POST_SKY:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := render_data.get_render_scene_data()
	if buffers == null or scene == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	for view in buffers.get_view_count():
		var color := buffers.get_color_layer(view)
		var depth := buffers.get_depth_layer(view)
		var u0 := RDUniform.new()
		u0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u0.binding = 0
		u0.add_id(color)
		var u1 := RDUniform.new()
		u1.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u1.binding = 1
		u1.add_id(_sampler)
		u1.add_id(depth)
		var set := UniformSetCacheRD.get_cache(_shader, 0, [u0, u1])
		var proj: Projection = scene.get_view_projection(view)
		var ct := scene.get_cam_transform()
		var ub := ct.basis.orthonormalized()
		var pc := PackedFloat32Array([proj.x.x, proj.y.y, proj.z.x, proj.z.y,
			proj.z.z, proj.w.z, 1.0 if proj.w.w > 0.5 else 0.0, ct.origin.y - float(p[2]),
			ub.x.y, ub.y.y, ub.z.y, 0.0])
		pc.append_array(p[1])
		pc.append_array([float(size.x), float(size.y), 1.0 if MWGamma.active() else 0.0, 0.0])
		var bytes := pc.to_byte_array()
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, set, 0)
		_rd.compute_list_set_push_constant(list, bytes, bytes.size())
		_rd.compute_list_dispatch(list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		_rd.compute_list_end()
