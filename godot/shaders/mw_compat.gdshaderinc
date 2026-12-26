// Renderer Compatibility (drivers/gles3/shaders/scene.glsl, sky.glsl): ALBEDO/EMISSION/COLOR traktowane jako sRGB –
// najpierw przybliżenie srgb_to_linear (wielomian 3. stopnia), na końcu inne przybliżenie linear_to_srgb
// (1,055·x^(1/2,4) − 0,055, obcięte do 0). Złożenie nie jest tożsamością przy czerni: 0,05 → 0,0275, 0,02 → 0
// (pomiar § 20). Bufor sceny portu jest już w wartościach wyświetlanych (gamma, jak OpenMW), więc wartość
// wyjściową trzeba odwrócić przez oba przybliżenia: L = ((x + 0,055) / 1,055)^2,4 (odwrotność linear_to_srgb),
// y = wielomian⁻¹(L) (Newton). W Forward+/Mobile – bez zmian.
vec3 mw_display(vec3 x) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 l = pow((max(x, vec3(0.0)) + vec3(0.055)) / 1.055, vec3(2.4));
	vec3 y = max(vec3(1.055) * pow(l, vec3(0.416666667)) - vec3(0.055), vec3(0.0));
	for (int i = 0; i < 3; i++) {
		vec3 f = y * (y * (y * 0.305306011 + 0.682171111) + 0.012522878) - l;
		vec3 d = y * (y * (3.0 * 0.305306011) + 2.0 * 0.682171111) + 0.012522878;
		y = max(y - f / d, vec3(0.0));
	}
	return y;
#else
	return x;
#endif
}

// Przebieg mapy okolicy (mw_local_map.gd): kamera bez bitów 17 i 19 warstw – bez mgły, woda jak na mapie OpenMW
#define MW_MAP_PASS ((CAMERA_VISIBLE_LAYERS & 655360u) == 0u)

// fog.glsl computeFog dla powierzchni wody (waterSurface – bez mgły podwodnej): kolor · scale + offset
void mw_surface_fog(vec3 vpos, vec3 col, vec4 rg, vec4 fl, out float scale, out vec3 offset) {
	scale = 1.0;
	offset = vec3(0.0);
	if (fl.w < 0.5) return;
	float dist = fl.y > 0.5 ? length(vpos) : abs(vpos.z);
	float s = rg.x, e = rg.y;
	float f = fl.x > 0.5 ? 1.0 - exp(-2.0 * max(0.0, dist - s / 2.0) / max(e - s / 2.0, 1e-6))
		: clamp((dist - s) / max(e - s, 1e-6), 0.0, 1.0);
	scale = 1.0 - f;
	offset = col * f;
	if (fl.z > 0.5) {
		float fade = clamp((rg.z - dist) / max(rg.z - rg.w, 1e-6), 0.0, 1.0);
		fade *= fade;
		scale *= fade;
		offset = offset * fade + col * (1.0 - fade);
	}
}
