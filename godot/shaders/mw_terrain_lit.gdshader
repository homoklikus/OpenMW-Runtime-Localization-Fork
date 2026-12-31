shader_type spatial;
// Teren Morrowinda oświetlany jak OpenMW 0.51 (MWLit, shaders/mw_lighting.gdshaderinc): tekstury i ich mieszanie
// w przestrzeni gamma (bez linearyzacji), kolory wierzchołków (VCLR) jako ambient i diffuse (terrain.vert:
// ColorMode AmbientAndDiffuse), oświetlenie na wierzchołek. Siatka 16×16 indeksów tekstur na komórkę.
// Compatibility: ambient_light_disabled wyłącza tam także EMISSION, mgła środowiska Godota nie działa jak fog.glsl –
// całe światło w emisji, mgła w shaderze (mw_apply_fog), bez światła otoczenia i odbić (SPECULAR = 0)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode cull_back, specular_disabled, fog_disabled;
#else
render_mode cull_back, specular_disabled, ambient_light_disabled;
#endif
#include "res://shaders/mw_lighting.gdshaderinc"

uniform sampler2DArray layers : filter_linear_mipmap, repeat_enable;
uniform sampler2D index_map : filter_nearest, repeat_disable;  // R8: indeks w palecie (×255)
uniform float tiles = 16.0;       // kafli na komórkę
uniform float uv_repeat = 16.0;   // powtórzeń tekstury na komórkę (raz na kaflę, jak w grze)
uniform float layer_count = 1.0;
uniform float index_scale = 255.0;  // R8 – indeks × 255; daleki teren z dużą paletą (R16F) – 1
// Odbicie wody (OpenMW Reflection: ClipCullNode z płaszczyzną poziomu wody): w przebiegu odbicia (warstwa 20 kamery)
// teren poniżej wody odrzucony – inaczej dno zasłaniałoby odbicie.
global uniform float mw_water_clip_y;

varying vec2 cell_uv;
varying float world_y;
varying vec3 v_shaded;
varying vec3 v_lit;
varying vec3 f_sun;

void vertex() {
	cell_uv = UV;  // 0..1 w obrębie komórki: u = +X, v = północ MW (−Z)
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_y = wpos.y;
	vec3 sh;
	vec3 li;
	mw_vertex_lighting(wpos, normalize(MODEL_NORMAL_MATRIX * NORMAL), COLOR.rgb, COLOR.rgb, vec3(0.0), sh, li);
	if (MW_MAP_PASS)
		mw_map_lighting(normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * NORMAL, 0.0)).xyz), COLOR.rgb, COLOR.rgb, vec3(0.0), sh, li);
	v_shaded = sh;
	v_lit = li;
}

float layer_at(ivec2 t) {
	t = clamp(t, ivec2(0), ivec2(int(tiles) - 1));
	return floor(texelFetch(index_map, t, 0).r * index_scale + 0.5);
}

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & 524288u) != 0u && world_y < mw_water_clip_y)
		discard;
	vec2 t = cell_uv * tiles - 0.5;
	ivec2 i0 = ivec2(floor(t));
	vec2 f = fract(t);
	vec2 tex_uv = cell_uv * uv_repeat;
	vec3 c00 = texture(layers, vec3(tex_uv, layer_at(i0))).rgb;
	vec3 c10 = texture(layers, vec3(tex_uv, layer_at(i0 + ivec2(1, 0)))).rgb;
	vec3 c01 = texture(layers, vec3(tex_uv, layer_at(i0 + ivec2(0, 1)))).rgb;
	vec3 c11 = texture(layers, vec3(tex_uv, layer_at(i0 + ivec2(1, 1)))).rgb;
	vec3 c = mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
	ALBEDO = vec3(0.0);
	vec3 shaded = mw_to_scene(c * v_shaded);
	vec3 lit = mw_to_scene(c * v_lit);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	SPECULAR = 0.0;
	METALLIC = 0.0;
	EMISSION = mw_display(MW_MAP_PASS ? lit : mw_apply_fog(lit, VERTEX, false, vec4(VIEW_MATRIX[1].xyz, INV_VIEW_MATRIX[3].y)));
	f_sun = vec3(0.0);
#else
	if (mw_sun_dir.w > 0.5) {
		EMISSION = shaded;
		f_sun = lit - shaded;
	} else {
		EMISSION = lit;
		f_sun = vec3(0.0);
	}
#endif
}

void light() {
	if (LIGHT_IS_DIRECTIONAL)
		SPECULAR_LIGHT += f_sun * ATTENUATION;
}
