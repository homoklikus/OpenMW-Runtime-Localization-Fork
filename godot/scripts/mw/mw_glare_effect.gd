extends CompositorEffect
const MWGamma := preload("res://scripts/mw/mw_gamma.gd")
const RenderThread := preload("res://scripts/mw/mw_render_thread.gd")
## Odblask słońca (SunGlareCallback, Sun::createSunGlare) jako efekt kompozytora po obiektach przezroczystych:
## OpenMW dodaje pełnoekranowy kwadrat addytywnie (SRC_ALPHA, ONE) w przestrzeni wyświetlanej (bez sRGB) –
## wyświetlany kolor + Fader_Color × alfa, obcięty do 1. Addytywny kwadrat Godota dodaje w przestrzeni liniowej,
## a port pokazuje wartość wewnętrzną x jako x^(1/2,2) (LUT apply_gamma_space), przez co ta sama alfa dawała
## kilka razy silniejszy pomarańczowy odcień (np. 0,07 → 0,29 na czarnym tle). Tu: x' = (x^(1/2,2) + c·a)^2,2.

var add_color := Color(0, 0, 0):      # kolor × alfa w przestrzeni wyświetlanej
	set(v):
		add_color = v
		_touch()
var active := false:
	set(v):
		active = v
		_touch()
# błysk (Sun::createSunFlash, tx_sun_flash_grey_05): kwadrat wokół tarczy mieszany alfą w przestrzeni wyświetlanej
# (OpenMW bez sRGB; QuadMesh Godota mieszał liniowo – jaśniejsza, szersza poświata)
var flash_tex: Texture2D = null:
	set(v):
		flash_tex = v
		_touch()
var flash_center := Vector2(-1, -1):      # UV ekranu (0–1)
	set(v):
		flash_center = v
		_touch()
var flash_half := Vector2.ZERO:      # połowa boku w UV ekranu
	set(v):
		flash_half = v
		_touch()
var flash_opacity := 0.0:
	set(v):
		flash_opacity = v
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
	_box.post([active, add_color, flash_tex, flash_center, flash_half, flash_opacity])

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _blank: RID                          # przezroczysta tekstura 1 × 1, gdy błysku nie ma

const SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D flash_tex;
layout(push_constant, std430) uniform Params {
	vec4 add;     // rgb – dodawany kolor (gamma), a – nieprzezroczystość błysku
	vec4 size;    // szerokość, wysokość, 1 = błysk włączony, 1 = bufor w wartościach gamma (MWGamma)
	vec4 flash;   // środek (UV), połowa boku (UV)
} p;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec4 c = imageLoad(color_image, px);
	vec3 g = p.size.w > 0.5 ? max(c.rgb, vec3(0.0)) : pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	if (p.size.z > 0.5) {
		vec2 uv = ((vec2(px) + 0.5) / p.size.xy - p.flash.xy) / (2.0 * p.flash.zw) + 0.5;
		if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
			vec4 f = texture(flash_tex, uv);
			g = mix(g, f.rgb, clamp(f.a * p.add.a, 0.0, 1.0));
		}
	}
	g = min(g + p.add.rgb, max(g, vec3(1.0)));      // obcięcie do 1 jak bufor 8-bitowy (jasność HDR > 1 bez zmian)
	c.rgb = p.size.w > 0.5 ? g : pow(g, vec3(2.2));
	imageStore(color_image, px, c);
}
"""

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	_commit()
	RenderingServer.call_on_render_thread(_init_compute)

## Wartość wyświetlana po dodaniu odblasku (do testów i diagnostyki – ten sam wzór co shader).
static func blend(internal: Color, add: Color) -> Color:
	var r := Color()
	for i in 3:
		var g := MWGamma.from_scene(internal[i])
		g = minf(g + add[i], maxf(g, 1.0))
		r[i] = MWGamma.to_scene(g)
	r.a = internal.a
	return r

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		RenderThread.free_rids(_rd, [_pipeline, _shader, _sampler, _blank])

func _init_compute() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = SHADER
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if not spirv.compile_error_compute.is_empty():
		push_error("MWGlareEffect: " + spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipeline = _rd.compute_pipeline_create(_shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(ss)
	var fmt := RDTextureFormat.new()
	fmt.width = 1
	fmt.height = 1
	fmt.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_blank = _rd.texture_create(fmt, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])

func _render_callback(callback_type: int, render_data: RenderData) -> void:
	var p: Array = _box.data
	if p.is_empty():
		return
	var on: bool = p[0]
	var tex: Texture2D = p[2]
	var opacity: float = p[5]
	if not (on or opacity > 0.0) or _rd == null or not _pipeline.is_valid() or callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	for view in buffers.get_view_count():
		var u0 := RDUniform.new()
		u0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u0.binding = 0
		u0.add_id(buffers.get_color_layer(view))
		var ft := RID()
		if tex != null and opacity > 0.0:
			ft = RenderingServer.texture_get_rd_texture(tex.get_rid())
		var u1 := RDUniform.new()
		u1.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u1.binding = 1
		u1.add_id(_sampler)
		u1.add_id(ft if ft.is_valid() else _blank)
		var set := UniformSetCacheRD.get_cache(_shader, 0, [u0, u1])
		var fl_on := 1.0 if ft.is_valid() else 0.0
		if opacity > 0.0 and not ft.is_valid():
			push_warning("MWGlareEffect: brak tekstury RD błysku")
		var ac: Color = p[1] if on else Color(0, 0, 0)
		var pc := PackedFloat32Array([ac.r, ac.g, ac.b, opacity,
			float(size.x), float(size.y), fl_on, 1.0 if MWGamma.active() else 0.0,
			p[3].x, p[3].y, p[4].x, p[4].y])
		var cl := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
		_rd.compute_list_bind_uniform_set(cl, set, 0)
		_rd.compute_list_set_push_constant(cl, pc.to_byte_array(), pc.size() * 4)
		_rd.compute_list_dispatch(cl, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		_rd.compute_list_end()
