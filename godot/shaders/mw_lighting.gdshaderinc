#include "res://shaders/mw_compat.gdshaderinc"
// Oświetlenie jak OpenMW 0.52 (objects.vert, lib/light/util.glsl, lighting_vertex_impl.glsl): na wierzchołek,
// w przestrzeni gamma (wartości tekstur, kolorów i świateł bez linearyzacji), obcięcie do [0, 1] („clamp lighting”).
//   shaded = diffuse × Σ światła punktowe + ambient × otoczenie + emisja;  lit = shaded + diffuse × słońce
// Światła punktowe: 1 / (c + l·d + q·d²) × (1 − fade((d/r − 0,75)/0,25)), poza promieniem r – brak (classic falloff
// wyłączony); otoczenie świateł punktowych = 0 (lightutil.cpp). Dane świateł: mw_lights (3 teksele na światło).

global uniform vec4 mw_sun_dir;        // świat Godota, kierunek do słońca (xyz)
global uniform vec4 mw_sun_diffuse;    // kolor słońca (gamma)
global uniform vec4 mw_ambient;        // otoczenie sceny = ambient słońca (gamma)
global uniform sampler2D mw_lights : filter_nearest, repeat_disable;
global uniform int mw_light_count;
// Mgła fog.glsl (MWEnvironment.set_fog): kolor wyświetlany (gamma), start/koniec/far/start sky blending (m),
// flagi: wykładnicza, radialna, sky blending, w – mgła w shaderze (efekt kompozytora w użyciu).
global uniform vec4 mw_fog_disp;
global uniform vec4 mw_fog_range;
global uniform vec4 mw_fog_flags;
// Woda komórki (MWEnvironment.set_water): poziom (m), 1 – woda widoczna, length(otoczenie), krycie powierzchni:
// < 0 – woda z shaderem (Fresnel), ≥ 0 – zwykła woda (Water_World_Alpha)
global uniform vec4 mw_water;
// MWGamma: 1 – bufor sceny w wartościach gamma (jak OpenMW), 0 – bufor liniowy (wyświetlany jako L^(1/2,2))
global uniform float mw_gamma;

const float MW_UPM = 69.99125;         // jednostki MW na metr (MWCoords.UNITS_PER_METER)

float mw_fade(float x) {
	x = clamp(x, 0.0, 1.0);
	x = 1.0 - x * x;
	return 1.0 - x * x;
}

// lib/light/util.glsl lambert; groundcover (GROUNDCOVER): obie strony, przyciemnienie pod kątem patrzenia.
float mw_lambert(vec3 n, vec3 l, vec3 view_dir, bool gc) {
	float lam = dot(n, l);
	if (!gc)
		return max(lam, 0.0);
	float eye = dot(n, view_dir);
	if (lam < 0.0) {
		lam = -lam;
		eye = -eye;
	}
	return lam * clamp(-8.0 * (1.0 - 0.3) * eye + 1.0, 0.3, 1.0);
}

// Światła punktowe: Σ diffuse × lambert × tłumienie (gamma). wpos – metry (świat Godota).
vec3 mw_point_diffuse_gc(vec3 wpos, vec3 wnrm, vec3 view_dir, bool gc) {
	vec3 diff = vec3(0.0);
	for (int i = 0; i < mw_light_count; i++) {
		vec4 a = texelFetch(mw_lights, ivec2(0, i), 0);   // położenie (m), promień (j. MW)
		vec4 b = texelFetch(mw_lights, ivec2(1, i), 0);   // diffuse (gamma, z wygaszaniem odległości), stałe
		vec4 c = texelFetch(mw_lights, ivec2(2, i), 0);   // liniowe, kwadratowe (na j. MW)
		vec3 l = a.xyz - wpos;
		float dm = length(l);
		float d = dm * MW_UPM;
		if (d > a.w || dm < 1e-5)
			continue;
		float att = 1.0 / (b.w + c.x * d + c.y * d * d);
		att *= 1.0 - mw_fade((d / a.w - 0.75) / 0.25);
		diff += b.rgb * mw_lambert(wnrm, l / dm, view_dir, gc) * att;
	}
	return diff;
}

vec3 mw_point_diffuse(vec3 wpos, vec3 wnrm) {
	return mw_point_diffuse_gc(wpos, wnrm, vec3(0.0), false);
}

// groundcover.vert: shaded = Σ punktowe + otoczenie, lit = shaded + słońce (bez kolorów materiału), lambert GROUNDCOVER.
void mw_groundcover_lighting(vec3 wpos, vec3 wnrm, vec3 view_dir, out vec3 shaded, out vec3 lit) {
	vec3 s = mw_point_diffuse_gc(wpos, wnrm, view_dir, true) + mw_ambient.rgb;
	shaded = clamp(s, 0.0, 1.0);
	lit = clamp(s + mw_sun_diffuse.rgb * mw_lambert(wnrm, normalize(mw_sun_dir.xyz), view_dir, true), 0.0, 1.0);
}

// [Shaders] particle point lighting (0.52): 0 – cząsteczki bez świateł punktowych
global uniform float mw_particle_points;

// objects.vert dla cząsteczek i efektów zaklęć: amb – światło otoczenia, points – udział świateł punktowych.
void mw_vertex_lighting_ex(vec3 amb, float points, vec3 wpos, vec3 wnrm, vec3 dcol, vec3 acol, vec3 ecol, out vec3 shaded, out vec3 lit) {
	if (dcol == vec3(0.0) && acol == vec3(0.0)) {
		shaded = clamp(ecol, 0.0, 1.0);
		lit = shaded;
		return;
	}
	vec3 s = acol * amb + ecol;
	if (points > 0.5)
		s += dcol * mw_point_diffuse(wpos, wnrm);
	shaded = clamp(s, 0.0, 1.0);
	lit = clamp(s + dcol * mw_sun_diffuse.rgb * max(dot(wnrm, normalize(mw_sun_dir.xyz)), 0.0), 0.0, 1.0);
}

// shaded (bez słońca) i lit (ze słońcem), oba obcięte do [0, 1].
void mw_vertex_lighting(vec3 wpos, vec3 wnrm, vec3 dcol, vec3 acol, vec3 ecol, out vec3 shaded, out vec3 lit) {
	if (dcol == vec3(0.0) && acol == vec3(0.0)) {       // skipLighting (specular zawsze 0 w Morrowindzie)
		shaded = clamp(ecol, 0.0, 1.0);
		lit = shaded;
		return;
	}
	vec3 s = dcol * mw_point_diffuse(wpos, wnrm) + acol * mw_ambient.rgb + ecol;
	shaded = clamp(s, 0.0, 1.0);
	lit = clamp(s + dcol * mw_sun_diffuse.rgb * max(dot(wnrm, normalize(mw_sun_dir.xyz)), 0.0), 0.0, 1.0);
}

// Mapa okolicy (LocalMapRenderToTexture: configureStateSetSunOverride): zamiast słońca i otoczenia pory dnia stałe
// światło – otoczenie 0,3, kierunkowe 0,7 z (−0,3, −0,3, 0,7) w przestrzeni widoku kamery mapy; vnrm – normalna w widoku.
void mw_map_lighting(vec3 vnrm, vec3 dcol, vec3 acol, vec3 ecol, inout vec3 shaded, inout vec3 lit) {
	if (dcol != vec3(0.0) || acol != vec3(0.0))
		lit = clamp(acol * 0.3 + ecol + dcol * 0.7 * max(dot(vnrm, normalize(vec3(-0.3, -0.3, 0.7))), 0.0), 0.0, 1.0);
	shaded = lit;
}

// CharacterPreview (podgląd postaci w ekwipunku i kreatorze): jedno światło kierunkowe i otoczenie modelu oświetlenia
// (Inventory_Directional*), bez świateł punktowych i mgły – zamiast zmiennych globalnych świata.
void mw_preview_lighting(vec3 wnrm, vec3 dcol, vec3 acol, vec3 ecol, vec3 to_light, vec3 diffuse, vec3 ambient,
		out vec3 shaded, out vec3 lit) {
	if (dcol == vec3(0.0) && acol == vec3(0.0)) {
		shaded = clamp(ecol, 0.0, 1.0);
		lit = shaded;
		return;
	}
	vec3 s = acol * ambient + ecol;
	shaded = clamp(s, 0.0, 1.0);
	lit = clamp(s + dcol * diffuse * max(dot(wnrm, normalize(to_light)), 0.0), 0.0, 1.0);
}

// Wyjście: kolor gamma → wartość bufora sceny (MWGamma: w trybie gamma bez zmian, w buforze liniowym g^2,2 –
// korekcja MWEnvironment.apply_gamma_space wyświetla L^(1/2,2)).
vec3 mw_to_scene(vec3 g) {
	return mw_gamma > 0.5 ? max(g, vec3(0.0)) : pow(max(g, vec3(0.0)), vec3(2.2));
}
vec3 mw_from_scene(vec3 x) {
	return mw_gamma > 0.5 ? max(x, vec3(0.0)) : pow(max(x, vec3(0.0)), vec3(1.0 / 2.2));
}

// fog.glsl computeFog (OpenMW 0.52) dla wartości sceny x (mw_from_scene – wartość wyświetlana); vpos – przestrzeń
// widoku (m); cam – xyz: kierunek „w górę” świata w przestrzeni widoku, w: wysokość kamery w świecie (m).
// Część drogi pod wodą (kamera nad wodą, punkt pod wodą) ma mgłę podwodną w kolorze wody i nie liczy się do zwykłej
// mgły. additive – ADDITIVE_BLENDING (objects.frag): kolor × przepuszczalność bez dodawania koloru mgły; sky
// blending – zanik w kolor mgły (horyzont nieba portu), nie pod wodą i nie w odbiciu.
const vec3 MW_WATER_COLOR = vec3(0.090195, 0.115685, 0.12745);
vec3 mw_apply_fog(vec3 x, vec3 vpos, bool additive, vec4 cam) {
	if (mw_fog_flags.w < 0.5)
		return x;
	float dist = mw_fog_flags.y > 0.5 ? length(vpos) : abs(vpos.z);
	float u = 0.0;
	float cam_h = cam.w - mw_water.x;                       // kamera względem wody
	if (mw_water.y > 0.5 && cam_h >= 0.0) {
		float h = cam_h + dot(cam.xyz, vpos);
		if (h < 0.0) {
			float wd = dist * clamp(-h / (cam_h - h), 0.0, 1.0);
			const float FADE = 0.25;
			float dc = sqrt(1.0 + 4.0 * FADE * FADE);
			u = clamp(FADE * FADE / (-0.5 * dc + 0.5 - wd * MW_UPM / 2500.0) + 0.5 * dc + 0.5, 0.0, 1.0);
			dist -= wd;
		}
	}
	float s = mw_fog_range.x, e = mw_fog_range.y;
	float f = mw_fog_flags.x > 0.5 ? 1.0 - exp(-2.0 * max(0.0, dist - s / 2.0) / max(e - s / 2.0, 1e-6))
		: clamp((dist - s) / max(e - s, 1e-6), 0.0, 1.0);
	vec3 g = mw_from_scene(x);
	vec3 off = mw_fog_disp.rgb * f + MW_WATER_COLOR * mw_water.z * u * (1.0 - f);
	g = g * (1.0 - f) * (1.0 - u) + (additive ? vec3(0.0) : off);
	if (mw_fog_flags.z > 0.5 && (mw_water.y < 0.5 || cam_h >= 0.0)) {
		float fade = clamp((mw_fog_range.z - dist) / max(mw_fog_range.z - mw_fog_range.w, 1e-6), 0.0, 1.0);
		fade *= fade;
		g = additive ? g * fade : mix(mw_fog_disp.rgb, g, fade);
	}
	return mw_to_scene(g);
}

// Obiekt przezroczysty po drugiej stronie lustra wody niż kamera (OpenMW 0.52, WaterAwareTransparentBin: najpierw
// obiekty za wodą, potem woda, potem obiekty przed wodą). Godot rysuje przezroczyste po wodzie, a tekstura ekranu
// wody ich nie zawiera – zamiast kolejności: część światła przechodząca przez powierzchnię w punkcie przecięcia
// promienia widzenia (1 − Fresnel dla gładkiej wody; zwykła woda – 1 − krycie). Wynik – mnożnik alfy.
float mw_behind_water(vec3 vpos, vec4 cam) {
	if (mw_water.y < 0.5)
		return 1.0;
	float cam_h = cam.w - mw_water.x;
	float h = cam_h + dot(cam.xyz, vpos);
	if ((cam_h >= 0.0) == (h >= 0.0))
		return 1.0;
	if (mw_water.w >= 0.0)
		return 1.0 - mw_water.w;
	float c = abs(dot(normalize(vpos), cam.xyz));
	float eta = cam_h >= 0.0 ? 1.333 : 1.0 / 1.333;
	float g = eta * eta - 1.0 + c * c;
	if (g <= 0.0)
		return 0.0;                                          // całkowite wewnętrzne odbicie
	g = sqrt(g);
	float a = (g - c) / (g + c);
	float b = (c * (g + c) - 1.0) / (c * (g - c) + 1.0);
	return 1.0 - clamp(0.5 * a * a * (1.0 + b * b), 0.0, 1.0);
}

// lib/particle/soft.glsl (OpenMW 0.52): zanik cząsteczki przy nieprzezroczystej geometrii i tafli wody. v – punkt w układzie
// kamery, depth – głębokość sceny (bufor odwrócony), size – rozmiar cząsteczki (m).
float mw_soft_fade(vec3 v, float depth, mat4 inv_proj, mat4 inv_view, float size, bool reflection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;                      // OpenGL: z NDC w −1…1
#endif
	vec4 sp = inv_proj * vec4(0.0, 0.0, depth, 1.0);
	float delta = v.z - sp.z / sp.w;
	float fade = 0.845 * pow(clamp(delta / max(size * 0.33, 1e-4), 0.0, 1.0), 1.3);
	if (mw_water.y > 0.5 && !reflection) {
		float side = inv_view[3].y >= mw_water.x ? 1.0 : -1.0;
		fade *= smoothstep(0.0, max(size, 0.001), side * ((inv_view * vec4(v, 1.0)).y - mw_water.x));
	}
	return fade;
}

// groundcover.vert (OpenMW 0.52): kołysanie na wietrze i rozchylanie traw pod nogami gracza.
// mw_grass – położenie gracza (jednostki MW: x, y, z), wiatr; mw_grass_opts – czas (s), zasięg i przesunięcie rozchylania
// (0 – wyłączone), 1 – zależnie od wysokości.
global uniform vec4 mw_grass;
global uniform vec4 mw_grass_opts;
vec3 mw_groundcover_displace(vec3 v, mat4 model) {
	const float U = 69.99125;                       // jednostek MW na metr (MWCoords.UNITS_PER_METER)
	vec3 g = (model * vec4(v, 1.0)).xyz * U;
	vec3 wp = vec3(g.x, -g.z, g.y);
	float h = v.y * U;
	vec2 displace = vec2(2.0 * mw_grass.w + 0.1);
	float w = length(vec3(mw_grass.w, mw_grass.w, 1.0));
	float t = mw_grass_opts.x;
	vec2 harm = (1.0 - 0.10 * w) * sin(t + wp.xy / 1100.0) + (1.0 - 0.04 * w) * cos(2.0 * t + wp.xy / 750.0)
		+ (1.0 + 0.14 * w) * sin(3.0 * t + wp.xy / 500.0) + (1.0 + 0.28 * w) * sin(5.0 * t + wp.xy / 200.0);
	vec2 stomp = vec2(0.0);
	vec2 rel = wp.xy - mw_grass.xy;
	float d = length(rel);
	if (d < mw_grass_opts.y && d > 0.0) {
		stomp = (mw_grass_opts.z / d - mw_grass_opts.z / mw_grass_opts.y) * rel;
		if (mw_grass_opts.w > 0.5)
			stomp *= clamp((wp.z - mw_grass.z) / max(h, 1e-3), 0.0, 1.0);
	}
	vec2 off = clamp(0.02 * h, 0.0, 1.0) * (harm * displace + stomp) / U;
	mat3 m = mat3(model);
	return v + transpose(m) * vec3(off.x, 0.0, -off.y) / max(dot(m[0], m[0]), 1e-12);
}
