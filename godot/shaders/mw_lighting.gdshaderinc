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

// Wyjście: kolor gamma → wartość liniowa sceny (korekcja MWEnvironment.apply_gamma_space wyświetla L^(1/2,2)).
vec3 mw_to_scene(vec3 g) {
	return pow(max(g, vec3(0.0)), vec3(2.2));
}
