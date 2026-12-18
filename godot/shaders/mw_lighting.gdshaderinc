#include "res://shaders/mw_compat.gdshaderinc"
// Oświetlenie jak OpenMW 0.51 (objects.vert, lib/light/util.glsl, lighting_vertex_impl.glsl): na wierzchołek,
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

// fog.glsl applyFogAtDist dla wartości sceny x (mw_from_scene – wartość wyświetlana); vpos – przestrzeń widoku (m).
// additive – ADDITIVE_BLENDING (objects.frag): kolor × (1 − mgła) zamiast mieszania z kolorem mgły; sky blending –
// zanik w kolor mgły (horyzont nieba portu), jak efekt kompozytora.
vec3 mw_apply_fog(vec3 x, vec3 vpos, bool additive) {
	if (mw_fog_flags.w < 0.5)
		return x;
	float dist = mw_fog_flags.y > 0.5 ? length(vpos) : abs(vpos.z);
	float s = mw_fog_range.x, e = mw_fog_range.y;
	float f = mw_fog_flags.x > 0.5 ? 1.0 - exp(-2.0 * max(0.0, dist - s / 2.0) / max(e - s / 2.0, 1e-6))
		: clamp((dist - s) / max(e - s, 1e-6), 0.0, 1.0);
	vec3 g = mw_from_scene(x);
	g = additive ? g * (1.0 - f) : mix(g, mw_fog_disp.rgb, f);
	if (mw_fog_flags.z > 0.5) {
		float fade = clamp((mw_fog_range.z - dist) / max(mw_fog_range.z - mw_fog_range.w, 1e-6), 0.0, 1.0);
		fade *= fade;
		g = additive ? g * fade : mix(mw_fog_disp.rgb, g, fade);
	}
	return mw_to_scene(g);
}
