class_name MWEnvironment
extends Node3D
const MWGamma := preload("res://scripts/mw/mw_gamma.gd")
## Niebo, słońce, pora dnia, pogoda wg regionu i woda.
## Czas gry jak w Morrowindzie: skala 30 (1 s rzeczywista = 30 s gry, doba ≈ 48 min).
## Etap 10: pogoda jak OpenMW (mw_weather.gd – wartości Morrowind.ini): kolory nieba, mgły, otoczenia i słońca
## wg pory dnia, przejścia między pogodami, mgła liniowa jak FogManager (początek = odległość × (1 − głębokość),
## koniec = odległość widzenia), niebo z chmurami pogody (tekstury Tx_Sky_*, przesuw wg Cloud_Speed, mieszanie
## przy przejściu), tarcza słońca (tx_sun_05) i gwiazdy nocą; światło słońca nocą = światło księżyców (kolor
## „Sun_Night”), kierunek jak w Morrowindzie.

const TIMESCALE := 30.0
const WeatherScript := preload("res://scripts/mw/mw_weather.gd")

var game_hour := 9.0
var day := 0
var time_running := true
var weather := "clear"
var forced_weather := ""   # tryb zrzutu: stała pogoda (porównania z OpenMW)
var region := ""
var interior := false
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var env: Environment
var sky_mat: ShaderMaterial
var regions := {}
var main = null                       # gra (stan: ModRegion)
var data_root := ""
var wm = WeatherScript.new()          # stan pogody (OpenMW WeatherManager)
var fog_distance := 7168.0 / MWCoords.UNITS_PER_METER   # koniec mgły (m) – ustawia gra (odległość widzenia)
# [Fog] OpenMW (ustawienia portu fog_exponential / fog_radial / fog_sky_blending / fog_sky_blending_start)
var fog_exponential := false
var fog_radial := false
var fog_sky_blending := false
var fog_sky_blending_start := 0.8
const FogEffect := preload("res://scripts/mw/mw_fog_effect.gd")
var fog_fx = null
var glare_fx = null
## [Shaders] match sunlight to sun (OpenMW, domyślnie false): światło (i odblask słońca na wodzie) z położenia
## tarczy (z = 400 − |x|) zamiast z −kierunku orbity (RenderingManager::setSunDirection).
var match_sunlight_to_sun := false                       # odblask słońca w przestrzeni wyświetlanej (mw_glare_effect.gd)              # mgła jak fog.glsl (kompozytor); null – mgła środowiska Godota
var _cloud_offset := Vector2.ZERO
var _cloud_timer := 0.0                 # SkyManager::mCloudAnimationTimer
var _cloud_state := 0                   # kopuła chmur: 0 – nie wczytana, 1 – gotowa, −1 – brak (chmury proceduralne)
var _tex_cache := {}
var _weather_started := false
var _interior_cell := {}

const SKY_SHADER := "shader_type sky;
#include \"res://shaders/mw_compat.gdshaderinc\"
// kolory i tekstury nieba – wartości gamma jak w OpenMW (bez dekodowania sRGB: krzywa sRGB przy czerni podnosiła
// kolor mgły nocy 9/10/11 do 17/18/19 na ekranie portu, wyświetlającego L^(1/2,2))
uniform vec3 sky_color = vec3(0.64, 0.75, 0.9);
uniform vec3 fog_color = vec3(0.9, 0.94, 1.0);
uniform sampler2D clouds_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D clouds_b : repeat_enable, filter_linear_mipmap;
uniform float has_a = 0.0;
uniform float has_b = 0.0;
uniform float cloud_blend = 0.0;
uniform vec2 cloud_offset = vec2(0.0);
// kopuła chmur sky_clouds_01.nif (SkyManager: mCloudMesh / mNextCloudMesh): profil pierścieni (promień, wysokość,
// alfa wierzchołków – ModVertexAlphaVisitor::Clouds: najniższy 0, drugi 0,25098, reszta 1) i liniowe UV modelu
// (rzut płaski w poziomie) z przesuwem v o mCloudAnimationTimer; obrót kopuły w kierunku burzy
uniform int cloud_rings = 0;
// walec atmosfery sky_atmosphere.nif (SkyManager: mAtmosphereDay, ModVertexAlphaVisitor::Atmosphere: alfa 1 w górnym
// pierścieniu, 0 w dolnym, pokrywa górna 1): kolor nieba (sky.frag paintAtmosphere) nad kolorem czyszczenia = kolor
// mgły, mieszanie w przestrzeni gamma; (promień, wysokość dolnego, wysokość górnego pierścienia), x = 0 – brak modelu
uniform vec3 atmo_cyl = vec3(0.0);
uniform vec3 cloud_ring[12];
uniform vec3 cloud_u = vec3(0.0);
uniform vec3 cloud_v = vec3(0.0);
uniform float cloud_timer = 0.0;
uniform float cloud_yaw = 0.0;
uniform sampler2D sun_tex : filter_linear;
uniform float has_sun_tex = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 sun_disc = vec4(1.0);      // a – przezroczystość tarczy (Glare_View × Sun_Disc_*_Color.a); rgb nieużywane
                                        // w sky.frag (SunUpdater: kolor tylko w emisji, którą paintSun pomija)
uniform float sun_radius = 0.22131;      // atan(225 / 1000): CelestialBody – bok 450 w odległości 1000
uniform float night_fade = 0.0;
// nocne niebo jak SkyManager (mAtmosphereNightNode): model sky_night_02.nif (albo _01) wyrenderowany do trzech
// map sześciennych w kolejności rysowania kształtów (przed kopułą gwiazd, kopuła gwiazd, po niej) –
// wartości kolorów w przestrzeni gamma przemnożone przez alfę (tekstura × alfa wierzchołka: 1 tylko gdy oryginalny
// kolor wierzchołka ma czerwony = 1, ModVertexAlphaVisitor::Stars); nieprzezroczystość = mNightFade × mGlareView;
// obrót o mAtmosphereNightRoll wokół osi pionowej (360° na 4 dni gry)
uniform samplerCube night_pre : filter_linear;
uniform samplerCube night_base : filter_linear;
uniform samplerCube night_top : filter_linear;
uniform float has_night = 0.0;
// kopuła gwiazd (tx_stars) próbkowana wprost z tekstury jak w OpenMW (mipmapy, filtrowanie anizotropowe), a nie z
// wypieczonej mapy kolorów (podwójne przepróbkowanie rozmywało i gasiło gwiazdy): mapy sześcienne niosą współrzędne
// tekstury kopuły zakodowane kątowo (cos/sin 2πu, 2πv – bez szwu zawinięcia przy interpolacji), alfę wierzchołka
// i pokrycie
uniform samplerCube night_uv0 : filter_linear;
uniform samplerCube night_uv1 : filter_linear;
uniform sampler2D night_stars : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float has_star_uv = 0.0;
uniform float night_opacity = 0.0;
uniform float night_roll = 0.0;
// księżyce (Moon, sky.frag paintMoon): 0 = Masser, 1 = Secunda
uniform sampler2D moon0_phase : filter_linear;
uniform sampler2D moon0_mask : filter_linear;
uniform sampler2D moon1_phase : filter_linear;
uniform sampler2D moon1_mask : filter_linear;
uniform vec3 moon_dir[2];
uniform vec3 moon_u[2];
uniform vec3 moon_v[2];
uniform float moon_half[2];          // połowa boku kwadratu / odległość
uniform vec4 moon_atmo[2];           // kolor nieba (gamma), przezroczystość (atmosphereFade)
uniform vec3 moon_blend[2];          // kolor księżyca (gamma) × mieszanie cienia (moonBlend)
uniform float moon_on[2];
// MWGamma: wartość wyświetlana (gamma) ↔ wartość bufora sceny (tryb gamma – bez zmian, bufor liniowy – potęga 2,2)
global uniform float mw_gamma;
vec3 gam(vec3 x) { return mw_gamma > 0.5 ? max(x, vec3(0.0)) : pow(max(x, vec3(0.0)), vec3(1.0 / 2.2)); }
vec3 lin(vec3 x) { return mw_gamma > 0.5 ? max(x, vec3(0.0)) : pow(max(x, vec3(0.0)), vec3(2.2)); }
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 fogc = lin(fog_color);
	vec3 skyc = lin(sky_color);
	vec3 col = mix(fogc, skyc, smoothstep(-0.02, 0.35, h));
	if (atmo_cyl.x > 0.0) {
		float hl = max(length(d.xz), 1e-6);
		float ya = h * atmo_cyl.x / hl;              // wysokość przecięcia ze ścianą walca
		float a = clamp((ya - atmo_cyl.y) / max(atmo_cyl.z - atmo_cyl.y, 1e-6), 0.0, 1.0);
		col = lin(mix(fog_color, sky_color, a));
	}
	if (night_opacity > 0.0 && has_night > 0.5) {
		// widok w układzie kopuły: obrót o −roll wokół osi pionowej (MW Z = Godot Y)
		float rc = cos(night_roll), rs = sin(night_roll);
		vec3 rd = vec3(d.x * rc - d.z * rs, d.y, d.x * rs + d.z * rc);
		vec4 np = texture(night_pre, rd);
		vec4 nb = texture(night_base, rd);
		if (has_star_uv > 0.5) {
			vec4 e0 = texture(night_uv0, rd);
			vec4 e1 = texture(night_uv1, rd);
			vec2 su = e0.rg * 2.0 - 1.0;
			vec2 sv = vec2(e0.b, e1.r) * 2.0 - 1.0;
			vec2 uv = vec2(atan(su.y, su.x), atan(sv.y, sv.x)) / TAU;
			vec2 dx = dFdx(uv);
			vec2 dy = dFdy(uv);
			dx -= round(dx);                           // zawinięcie kąta (−½…½) – bez skoku na szwie
			dy -= round(dy);
			vec4 st = textureGrad(night_stars, uv, dx, dy);
			float a = st.a * e1.g * e1.a;              // tekstura × alfa wierzchołka × pokrycie kopuły
			nb = vec4(st.rgb * a, a);                  // jak wypiekanie (blend_mix na przezroczystym tle)
		}
		vec4 nt = texture(night_top, rd);
		// sky.frag paintAtmosphereNight: alfa × opacity, mieszanie src·a + dst·(1 − a) w przestrzeni gamma,
		// kształty w kolejności z modelu (kopuła gwiazd przykrywa wcześniejsze gwiazdozbiory)
		vec3 g = gam(col);
		g = np.rgb * night_opacity + g * (1.0 - np.a * night_opacity);
		g = nb.rgb * night_opacity + g * (1.0 - nb.a * night_opacity);
		g = nt.rgb * night_opacity + g * (1.0 - nt.a * night_opacity);
		col = lin(g);
	}
	float cs = dot(d, sun_dir);
	if (sun_disc.a > 0.0 && cs > cos(sun_radius * 1.6)) {
		vec3 t1 = normalize(cross(sun_dir, abs(sun_dir.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 t2 = cross(sun_dir, t1);
		vec2 uv = vec2(dot(d, t1), dot(d, t2)) / tan(sun_radius) * 0.5 + 0.5;
		vec4 st = has_sun_tex > 0.5 ? texture(sun_tex, uv) : vec4(1.0, 1.0, 1.0, 1.0 - smoothstep(0.35, 0.5, length(uv - 0.5)));
		if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0)
			col = lin(mix(gam(col), st.rgb, st.a * sun_disc.a));   // sky.frag paintSun: tekstura, alfa × diffuse.a
	}
	for (int i = 0; i < 2; i++) {
		float cm = dot(d, moon_dir[i]);
		if (moon_on[i] < 0.5 || cm <= 0.0)
			continue;
		vec3 p = d / cm;
		vec2 uv = vec2(dot(p, moon_u[i]), dot(p, moon_v[i])) / (2.0 * moon_half[i]) + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0)
			continue;
		vec4 ph = i == 0 ? texture(moon0_phase, uv) : texture(moon1_phase, uv);
		vec4 mk = i == 0 ? texture(moon0_mask, uv) : texture(moon1_mask, uv);
		// premultiplied: maska w kolorze nieba (alfa maski) + faza (dodawana), dst × (1 − alfa maski) – w przestrzeni
		// gamma jak OpenMW (bez framebuffera sRGB; port: wartość liniowa L wyświetlana jako L^(1/2,2))
		float ma = mk.a * moon_atmo[i].a;
		vec3 src = mk.rgb * moon_atmo[i].rgb * ma + ph.rgb * moon_blend[i] * ph.a * moon_atmo[i].a;
		col = lin(src + gam(col) * (1.0 - ma));
	}
	if (h > 0.0 && cloud_rings >= 2) {
		// przecięcie promienia z kopułą (pierścienie od wierzchołka na zewnątrz, odcinki profilu liniowe)
		float yc = cos(cloud_yaw), ys = sin(cloud_yaw);
		vec3 rd = vec3(d.x * yc - d.z * ys, d.y, d.x * ys + d.z * yc);
		float hl = length(rd.xz);
		vec2 hit = vec2(0.0);
		float va = -1.0;
		for (int i = 0; i < 11; i++) {
			if (i + 1 >= cloud_rings)
				break;
			vec3 a = cloud_ring[i];
			vec3 b = cloud_ring[i + 1];
			float dr = b.x - a.x, dz = b.y - a.y;
			float det = dr * rd.y - hl * dz;
			if (abs(det) < 1e-6)
				continue;
			float t = (dr * a.y - a.x * dz) / det;
			float sg = (hl * a.y - rd.y * a.x) / det;
			if (t > 0.0 && sg >= -1e-4 && sg <= 1.0001) {
				hit = rd.xz * t;
				va = mix(a.z, b.z, clamp(sg, 0.0, 1.0));
				break;
			}
		}
		if (va >= 0.0) {
			vec2 uv = vec2(dot(cloud_u, vec3(hit, 1.0)), dot(cloud_v, vec3(hit, 1.0)) + cloud_timer);
			// sky.frag paintClouds: kolor tekstury × emisja (mgła + 0,13), przejście do koloru mgły wg alfy wierzchołka,
			// alfa tekstury × alfa wierzchołka × nieprzezroczystość warstwy; mieszanie w przestrzeni gamma
			vec3 em = min(fog_color + vec3(0.13), vec3(1.0));
			vec3 g = gam(col);
			if (has_a > 0.5) {
				vec4 ca = texture(clouds_a, uv);
				vec3 rgb = mix(fog_color, clamp(ca.rgb * em, 0.0, 1.0), va);
				g = mix(g, rgb, ca.a * va * (1.0 - cloud_blend));
			}
			if (has_b > 0.5 && cloud_blend > 0.0) {
				vec4 cb = texture(clouds_b, uv);
				vec3 rgb = mix(fog_color, clamp(cb.rgb * em, 0.0, 1.0), va);
				g = mix(g, rgb, cb.a * va * cloud_blend);
			}
			col = lin(g);
		}
	} else if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.18) * 0.45 + cloud_offset;
		vec4 ca = has_a > 0.5 ? texture(clouds_a, uv) : vec4(0.0);
		vec4 cb = has_b > 0.5 ? texture(clouds_b, uv) : ca;
		vec4 c = mix(ca, cb, cloud_blend);
		float a = c.a * smoothstep(0.0, 0.15, h);
		// OpenMW: emisja chmur = mgła + 0,13 i mieszanie – w przestrzeni gamma (jak sky.frag bez framebuffera sRGB)
		vec3 em = min(fog_color + vec3(0.13), vec3(1.0));
		col = lin(mix(gam(col), clamp(c.rgb * em, 0.0, 1.0), a));
	} else {
		col = fogc;
	}
	COLOR = mw_display(col);
}"

## Widzenie w ciemności gracza (Player::update → RenderingManager::setNightEyeFactor: min(1, wielkość/100);
## updateAmbient: światło otoczenia + 0,7 × współczynnik).
var night_eye := 0.0:
	set(v):
		if not is_equal_approx(v, night_eye):
			night_eye = v
			if env != null:
				if interior:
					set_interior(_interior_cell)
				else:
					apply()

func _night_eye_add() -> Color:
	return Color(0.7, 0.7, 0.7, 0.0) * night_eye if night_eye > 0.0 else Color(0, 0, 0, 0)

## OpenMW liczy oświetlenie w przestrzeni gamma (bez framebuffera sRGB: wynik = tekstura × światło na wartościach
## zakodowanych), Godot – liniowo z kodowaniem sRGB na wyjściu. Przy potęgowej gammie 2,2 oba dają to samo, ale
## krzywa sRGB ma przy czerni odcinek liniowy (×12,92): ciemne wnętrza wychodziły ok. 2–3 × ciemniejsze (zmierzone na
## zrzutach OpenMW 0.51 – mediana luminancji 12 wobec 4–6/255; przy otoczeniu 0,1 i albedo 0,5: 0,027 zamiast 0,05).
## Korekcja kolorów środowiska zamienia kodowanie sRGB na czystą potęgę 1/2,2: s → (sRGB⁻¹(s))^(1/2,2) – bez
## przyciemniania ani rozjaśniania półtonów (0,5 × 0,5 → 0,247 zamiast 0,25). Działa w Forward+ i Mobile; renderer
## Compatibility stosuje tablicę w innym miejscu potoku (tablica tożsamościowa zmienia czernie) – tam bez korekcji.
## Tablica: MWGamma.lut() (w trybie gamma bufor zawiera wartości gamma – tablica daje tożsamość wyjścia).

## Mgła (FogManager::configure → fog.glsl): kolor i zakres w m. Kolor wyświetlany jak dotąd w porcie
## (wewnętrznie srgb_to_linear, na ekranie x^(1/2,2) – LUT apply_gamma_space). Efekt kompozytora i woda mieszają
## w przestrzeni wyświetlanej; bez RenderingDevice – mgła środowiska Godota (liniowo, przybliżenie).
## [Fog] use distant fog: osobne zakresy mgły (FogManager::configure). Wartości w jednostkach MW; {} – wyłączone.
var distant_fog := {}

func _distant_range(kind: String, density := 0.0) -> Vector2:
	var u := MWCoords.UNITS_PER_METER
	var a := float(distant_fog.get(kind + "_start", 0.0)) / u
	var b := float(distant_fog.get(kind + "_end", 0.0)) / u
	if kind == "interior":
		var d := maxf(0.2, density)
		return Vector2(b * (1.0 - d) + a * d, b)
	if kind == "land":
		var f := float(wm.result.get("dl_fog_factor", 1.0))
		var o := float(wm.result.get("dl_fog_offset", 0.0))
		return Vector2(f * (a - o * b), f * (1.0 - o) * b)
	return Vector2(a, b)

func set_fog(color: Color, begin: float, end: float) -> void:
	fog_color_mw = color
	env.fog_light_color = gamma_color(color)
	env.fog_depth_begin = begin
	env.fog_depth_end = end
	env.fog_density = 1.0
	var disp := Color(color.r, color.g, color.b)
	if fog_fx != null:
		fog_fx.fog_color = disp
		fog_fx.fog_start = begin
		fog_fx.fog_end = end
		fog_fx.far = fog_distance
		fog_fx.exponential = fog_exponential
		fog_fx.radial = fog_radial
		fog_fx.sky_blending = fog_sky_blending and not underwater
		fog_fx.sky_blending_start = fog_sky_blending_start
	_fog_uniforms = {"fog_disp": Vector3(disp.r, disp.g, disp.b),
		"fog_range": Vector4(begin, end, fog_distance, fog_distance * fog_sky_blending_start),
		"fog_flags": Vector4(1.0 if fog_exponential else 0.0, 1.0 if fog_radial else 0.0,
			1.0 if fog_sky_blending and not underwater else 0.0, 1.0)}      # woda: zawsze własna mgła (fog_disabled w shaderze)
	# MWLit przezroczyste (mw_apply_fog): te same parametry jako zmienne globalne shaderów
	RenderingServer.global_shader_parameter_set("mw_fog_disp", Vector4(disp.r, disp.g, disp.b, 1.0))
	RenderingServer.global_shader_parameter_set("mw_fog_range", _fog_uniforms["fog_range"])
	var ff: Vector4 = _fog_uniforms["fog_flags"]
	# w shaderze: obiekty przezroczyste przy efekcie kompozytora; w rendererze Compatibility – wszystkie MWLit i teren
	ff.w = 1.0 if fog_fx != null or RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0
	RenderingServer.global_shader_parameter_set("mw_fog_flags", ff)
	for m in [_water_mat, _simple_mat]:
		if m != null:
			_apply_fog_uniforms(m)

static var _fog_uniforms := {}
## Kolor mgły gry (gamma, jak FogManager) – ostatni ustawiony przez set_fog.
var fog_color_mw := Color(0.5, 0.5, 0.5)

## Kolor gry (gamma, OpenMW wyświetla go bez zmian) jako kolor Godota (sRGB, dekodowany do liniowej wartości sceny):
## wartość sceny c^2,2 – na ekranie portu (L^(1/2,2)) dokładnie c. Bez tej zamiany krzywa sRGB podnosi ciemne kolory
## (tło i mgła nocy 9/255 → 17/255).
static func gamma_color(c: Color) -> Color:
	return MWGamma.scene_color(c)

static func _apply_fog_uniforms(m: ShaderMaterial) -> void:
	for k in _fog_uniforms:
		m.set_shader_parameter(k, _fog_uniforms[k])

static func apply_gamma_space(e: Environment) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	e.adjustment_enabled = true
	e.adjustment_color_correction = MWGamma.lut()

func _ready() -> void:
	world_env = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# OpenMW nie ma odbić otoczenia (IBL) na zwykłych modelach – światło: otoczenie + słońce + światła punktowe;
	# odbicie nieba z tła Godota dodawało niebieskawą poświatę ścianom i terenowi
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	env.fog_light_energy = 1.0
	# OpenMW nie stosuje tonemappingu (bez post-processingu HDR): wynik oświetlenia obcięty do [0, 1]
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	apply_gamma_space(env)
	world_env.environment = env
	if FogEffect.supported() and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		fog_fx = FogEffect.new()
		var comp := Compositor.new()
		glare_fx = preload("res://scripts/mw/mw_glare_effect.gd").new()
		comp.compositor_effects = [fog_fx, glare_fx]
		world_env.compositor = comp
		FogEffect.in_use = true          # mgła środowiska zostaje dla obiektów przezroczystych
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	add_child(sun)
	wm.load(data_root)
	_apply_storm_gmst()
	apply()

## Cienie słońca: kaskady PSSM (4 przy średniej i wysokiej), zasięg i rozdzielczość wg jakości, łagodne
## przejścia między kaskadami; we wnętrzach słońce bez cieni (kolor „sunlight” komórki, jak OpenMW).
const SHADOW_PRESETS := {"low": [1024, 60.0, 2], "medium": [2048, 120.0, 4], "high": [4096, 220.0, 4]}
var shadow_quality := "medium"

## [Shadows] (0.52 – także w oknie opcji): rzucający cienie (warstwy MWWaterReflection), cienie we wnętrzach,
## rozdzielczość jednej mapy i zasięg w j. MW (0 – bez ograniczenia; −1 – z poziomu jakości SHADOW_PRESETS).
var shadow_casters := {"actors": true, "player": true, "terrain": true, "objects": true}
var indoor_shadows := true
var shadow_resolution := -1
var shadow_distance := -1.0

const _L_ACTOR := 1 << 11
const _L_PLAYER := 1 << 15
const _L_TERRAIN := 1 << 13

## getOutdoorShadowCastingMask / getIndoorShadowCastingMask: we wnętrzach tylko aktorzy i gracz.
func shadow_mask(indoor: bool) -> int:
	var m := 0
	if bool(shadow_casters.actors):
		m |= _L_ACTOR
	if bool(shadow_casters.player):
		m |= _L_PLAYER
	if indoor:
		return m
	if bool(shadow_casters.terrain):
		m |= _L_TERRAIN
	if bool(shadow_casters.objects):
		m |= 0xFFFFF & ~(_L_ACTOR | _L_PLAYER | _L_TERRAIN)
	return m

## Wartość ustawienia cieni wynikająca z poziomu jakości (okno opcji, gdy gracz jej nie zmienił).
func shadow_value(key: String) -> float:
	var p: Array = SHADOW_PRESETS.get(shadow_quality, SHADOW_PRESETS.medium)
	return float(p[0]) / 2.0 if key == "shadow_map_resolution" else roundf(float(p[1]) * MWCoords.UNITS_PER_METER)

func configure_shadows(q: String) -> void:
	shadow_quality = q
	if sun == null:
		return
	var mask := shadow_mask(interior)
	sun.shadow_enabled = q != "off" and SHADOW_PRESETS.has(q) and mask != 0 and (not interior or indoor_shadows)
	if not sun.shadow_enabled:
		return
	sun.shadow_caster_mask = mask
	var p: Array = SHADOW_PRESETS[q]
	# kaskady w atlasie 2 × 2: bok atlasu = 2 × rozdzielczość jednej mapy
	RenderingServer.directional_shadow_atlas_set_size(shadow_resolution * 2 if shadow_resolution > 0 else int(p[0]), true)
	var dist := float(p[1])
	if shadow_distance == 0.0:
		dist = fog_distance
	elif shadow_distance > 0.0:
		dist = shadow_distance / MWCoords.UNITS_PER_METER
	sun.directional_shadow_max_distance = minf(dist, maxf(fog_distance, 30.0))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(p[2]) == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = q == "high"
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.0

## Ponowne wczytanie wartości pogody (po ustawieniu data_root).
## GMST fStromWindSpeed (Weather::mIsStorm = Wind_Speed > próg, WeatherManager::addWeather) – z rekordów gry.
func _apply_storm_gmst() -> void:
	if main == null or main.get("builder") == null or main.builder == null or main.builder.get("actors") == null:
		return
	var g = main.builder.actors.record("gmst", "fstromwindspeed")
	if g is Dictionary and not g.is_empty() and g.has("value"):
		wm.storm_wind_speed = float(g.value)
		wm.build_weathers()

func load_weather(root: String) -> void:
	data_root = root
	wm.load(root)
	_apply_storm_gmst()
	_tex_cache.clear()
	apply()

var flash := 0.0                       # błysk burzy w tej klatce (Weather::calculateThunder)

func _process(delta: float) -> void:
	var _pt := Time.get_ticks_usec()
	_process_perf_impl(delta)
	var _pm = main if "main" in self else null
	if _pm != null and _pm.has_method("perf_add") and _pm.perf_enabled():
		_pm.perf_add("node.environment", (Time.get_ticks_usec() - _pt) / 1000.0)

func _process_perf_impl(delta: float) -> void:
	if interior:
		_update_water({}, Vector3.UP)
		wm.reset_wind()                 # WeatherManager::update we wnętrzu: mWindSpeed = 0
	if not interior:
		wm.update_transition(delta)
		flash = wm.thunder(delta, get_tree().paused)
		while not wm.thunder_sounds.is_empty():
			var snd: String = wm.thunder_sounds.pop_front()
			if main != null and main.get("audio") != null:
				main.audio.play(snd)
		_cloud_offset += Vector2(1.0, 0.35) * float(wm.result.get("cloud_speed", 1.0)) * delta * 0.004
		# SkyManager::update: mCloudAnimationTimer += czas × Cloud_Speed / 400 (bez [Weather] timescale clouds),
		# zawijany przy 4
		_cloud_timer = fposmod(_cloud_timer + delta * float(wm.result.get("cloud_speed", 1.0)) / 400.0, 4.0)
		if sky_mat != null:
			sky_mat.set_shader_parameter("cloud_timer", _cloud_timer)
	if time_running and not interior:
		advance(delta * TIMESCALE / 3600.0)
	elif not interior:
		apply()

func advance(hours: float) -> void:
	game_hour += hours
	while game_hour >= 24.0:
		game_hour -= 24.0
		day += 1
		# DateTimeManager::advanceTime: nowy dzień – DaysPassed (day) i kalendarz (Day/Month/Year)
		if main != null and main.get("scripts") != null:
			main.scripts.calendar_add_days(1)
	if wm.advance_hours(hours):
		if main != null and main.get("state") != null:
			main.state.player.erase("weather_override")       # updateWeatherTime: pogody wszystkich regionów wygasają
		pick_weather()
	apply()

## Wysokość słońca w południe w Morrowindzie: kierunek (0, 75, 100) → atan(100 / 75) ≈ 53,13°.
static func sun_elevation_deg(hour: float) -> float:
	var w = WeatherScript.new()
	var d: Vector3 = w.sun_direction_mw(hour)
	return rad_to_deg(asin(clampf(d.z, -1.0, 1.0)))

func _tex(file: String) -> Texture2D:
	if file.is_empty():
		return null
	var rel := "textures/" + file.replace("\\", "/").get_basename().to_lower() + ".png"
	if _tex_cache.has(rel):
		return _tex_cache[rel]
	var t: Texture2D = null
	var p := MWModelCache.resolve_root(data_root, rel).path_join(rel)   # etap 11: profil z modami – zasoby bazy
	if not data_root.is_empty() and FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img != null:
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex_cache[rel] = t
	return t

func apply() -> void:
	if sun == null:
		return
	if interior:
		return                      # słońce wnętrza ustawia set_interior (kolor komórki, stały kierunek)
	# pogoda ustawiona z zewnątrz (ChangeWeather, nadpisanie regionu) – przejście jak addWeatherTransition
	var want: int = wm.idx(weather)
	if (wm.in_transition() and want != wm.next_w) or (not wm.in_transition() and want != wm.current):
		wm.add_transition(want)
	var r: Dictionary = wm.compute(game_hour, true).duplicate()
	in_storm = bool(r.get("is_storm", false))    # WeatherManager::mIsStorm (tylko na zewnątrz – we wnętrzu bez zmian)
	if flash > 0.0:
		# błysk burzy (calculateWeatherResult): + flash do mgły, otoczenia i słońca
		var fc := Color(flash, flash, flash, 0.0)
		for k in ["fog", "ambient", "sun"]:
			r[k] = (r[k] as Color) + fc
	var d_mw: Vector3 = wm.sun_direction_mw(game_hour)
	var to_sun := Vector3(d_mw.x, d_mw.z, -d_mw.y).normalized()          # światło (−kierunek)
	var dd: Vector3 = wm.sun_disc_direction_mw(game_hour)
	var to_disc := Vector3(dd.x, dd.z, -dd.y).normalized()               # tarcza, poświata, błysk (z = 400 − |x|)
	if match_sunlight_to_sun:
		to_sun = to_disc                                                  # sunlightPos = position
	sun.visible = true
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.FORWARD if absf(to_sun.y) > 0.99 else Vector3.UP)
	sun.light_color = r.sun
	sun.light_energy = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = r.ambient + _night_eye_add()
	env.ambient_light_energy = 1.0
	env.background_mode = Environment.BG_SKY if sky_enabled else Environment.BG_COLOR
	env.background_color = gamma_color(r.fog)
	var depth: float = r.fog_depth
	if not distant_fog.is_empty():
		var lr := _distant_range("land")
		set_fog(r.fog, lr.x, lr.y)
	elif depth <= 0.0:
		set_fog(r.fog, 0.0, 1e6)
	else:
		set_fog(r.fog, fog_distance * (1.0 - depth), fog_distance)
	# Vector3/Vector4, nie Color: kolor przypisany do uniformu bywa dekodowany jak sRGB – shader nieba bierze gamma
	var skc: Color = r.sky
	var fgc: Color = r.fog
	sky_mat.set_shader_parameter("sky_color", Vector3(skc.r, skc.g, skc.b))
	sky_mat.set_shader_parameter("fog_color", Vector3(fgc.r, fgc.g, fgc.b))
	var ca := _tex(String(r.cloud_texture))
	var cb := _tex(String(r.get("next_cloud_texture", "")))
	sky_mat.set_shader_parameter("clouds_a", ca)
	sky_mat.set_shader_parameter("has_a", 1.0 if ca != null else 0.0)
	sky_mat.set_shader_parameter("clouds_b", cb)
	sky_mat.set_shader_parameter("has_b", 1.0 if cb != null else 0.0)
	sky_mat.set_shader_parameter("cloud_blend", float(r.get("cloud_blend", 0.0)))
	sky_mat.set_shader_parameter("cloud_offset", _cloud_offset)
	if _cloud_state == 0:
		setup_cloud_dome()
	# Weather::mStormDirection: kopuła obracana z kierunku domyślnego (północ) w kierunek burzy (popiół, zaraza)
	var sdir := Vector3(0, 1, 0)
	sdir = storm_direction(String(r.get("particle_effect_path", "")), r)
	sky_mat.set_shader_parameter("cloud_yaw", cloud_yaw_for(sdir))
	var st := _tex("tx_sun_05.dds")
	sky_mat.set_shader_parameter("sun_tex", st)
	sky_mat.set_shader_parameter("has_sun_tex", 1.0 if st != null else 0.0)
	sky_mat.set_shader_parameter("sun_dir", to_disc)
	var disc: Color = r.sun_disc
	if wm.is_night(game_hour):
		disc.a = 0.0                     # sunDisable w nocy
	# SkyManager::updateRain…: mSun->adjustTransparency(mGlareView × mSunDiscColor.a) – przy zachmurzeniu
	# (Glare_View 0: pochmurno, deszcz, burze) tarcza znika
	disc.a *= float(r.get("glare", 0.0))
	sky_mat.set_shader_parameter("sun_disc", Vector4(disc.r, disc.g, disc.b, disc.a))
	_apply_sunglare(to_disc, disc.a)
	sky_mat.set_shader_parameter("night_fade", float(r.night_fade))
	# SkyManager::updateWeather: nextStarsOpacity = mNightFade × mGlareView (węzeł nocy tylko w nocy)
	var night_op := float(r.night_fade) * float(r.get("glare", 0.0)) if wm.is_night(game_hour) else 0.0
	sky_mat.set_shader_parameter("night_opacity", night_op)
	sky_mat.set_shader_parameter("night_roll", current_night_roll())
	if night_op > 0.0 and _night_state == 0:
		bake_night_sky()
	_apply_moons(r)
	_apply_precip(r)
	_update_water(r, to_sun)
	_apply_underwater()

## [Water] rain ripple detail (0 – pierścienie, 1 – rzadkie szczegółowe, 2 – gęste).
var rain_ripple_detail := 1
## Kręgi od aktorów (RippleSimulation + RipplesSurface) – mw_ripples.gd, tylko woda z shaderem.
var ripples = null
## Kręgi bez shadera wody (RippleSimulation – cząsteczki) – mw_ripple_particles.gd.
var ripple_particles = null
var _ripple_emitters := {}                 # id aktora → [czas do kolejnego kręgu, ostatnia pozycja (j. MW)]

## Water::emitRipple (pociski trafiające w wodę i inne źródła): z shaderem – RipplesSurface, bez – cząsteczka.
func emit_water_ripple(pos: Vector3) -> void:
	if water_mode == "simple":
		if ripple_particles != null:
			ripple_particles.emit(pos)
	elif ripples != null:
		var rp := MWCoords.godot_to_mw(pos)
		ripples.emit(Vector2(rp.x, rp.y))

## RippleSimulation::update bez RipplesSurface: emiter (aktor w wodzie, nie całkiem zanurzony, albo chodzący po
## wodzie) emituje krąg, gdy minęło 1,5 s albo przesunął się o ponad 10 j.; poza wodą licznik się zeruje.
func _update_simple_ripples() -> void:
	if main == null or main.get("player") == null or main.player == null or not is_inside_tree():
		return
	if ripple_particles == null:
		ripple_particles = preload("res://scripts/mw/mw_ripple_particles.gd").new()
		ripple_particles.name = "RippleParticles"
		add_child(ripple_particles)
		var name := wm.text("Water_RippleTexture")
		if name.is_empty():
			name = "ripple"
		var fr := []
		for i in clampi(int(wm.num("Water_RippleFrameCount", 4.0)), 0, 100):
			var t := _tex("water/%s%02d.dds" % [name, i])
			if t == null:
				break
			fr.append(t)
		ripple_particles.setup(fr, wm.num("Water_RippleLifetime", 3.0), wm.num("Water_RippleRotSpeed", 0.5),
			int(wm.num("Water_MaxNumberRipples", 75.0)))
	var pl = main.player
	var wy: float = float(pl.get("water_level")) if pl.get("water_level") != null else -INF
	ripple_particles.water_y = wy if wy > -1e20 else 0.0
	ripple_particles.paused = get_tree().paused                # Water::update(dt, paused)
	var dt := get_process_delta_time()
	if not ripple_particles.paused:
		# RippleSimulation::update: aktor w wodzie emituje co 1,5 s albo po przejściu 10 j.; poza wodą zaczyna od nowa
		var bodies: Array = [pl]
		if main.get("ai") != null and main.ai != null:
			bodies.append_array(main.ai.actor_nodes())
		var seen := {}
		for a in MWActorAI.water_emitters(bodies):
			var id: int = (a as Node).get_instance_id()
			seen[id] = true
			var e: Array = _ripple_emitters.get(id, [0.0, Vector3.ZERO])
			e[0] = float(e[0]) - dt
			var pos: Vector3 = (a as Node3D).global_position
			var cur := MWCoords.godot_to_mw(pos)
			if float(e[0]) <= 0.0 or cur.distance_to(e[1]) > 10.0:
				e[1] = cur
				e[0] = 1.5
				ripple_particles.emit(Vector3(pos.x, ripple_particles.water_y, pos.z))
			_ripple_emitters[id] = e
		for id in _ripple_emitters.keys():
			if not seen.has(id):
				_ripple_emitters.erase(id)
	ripple_particles.tick(dt)

var _ripple_diag_t := 0.0

## Water::changeCell: węzeł wody zewnętrza w środku komórki gracza (getSceneNodeCoordinates).
func _cell_origin_mw() -> Vector2:
	if main == null or main.get("player") == null or main.player == null:
		return Vector2.ZERO
	var pm := MWCoords.godot_to_mw(main.player.global_position)
	if interior:
		return Vector2.ZERO
	return Vector2(floorf(pm.x / 8192.0) * 8192.0 + 4096.0, floorf(pm.y / 8192.0) * 8192.0 + 4096.0)

func _update_ripples(m: ShaderMaterial) -> void:
	if main == null or main.get("player") == null or main.player == null or not is_inside_tree():
		return
	if ripples == null:
		ripples = preload("res://scripts/mw/mw_ripples.gd").new()
		ripples.name = "Ripples"
		add_child(ripples)
	var pl = main.player
	var bodies: Array = [pl]
	if main.get("ai") != null and main.ai != null:
		bodies.append_array(main.ai.actor_nodes())
	for a in MWActorAI.water_emitters(bodies):
		if (a as Node3D).visible:
			var ap := MWCoords.godot_to_mw((a as Node3D).global_position)
			ripples.emit(Vector2(ap.x, ap.y))
	if main.has_method("arg") and main.arg("ripple-diag") == "1":
		_ripple_diag_t -= get_process_delta_time()
		if _ripple_diag_t <= 0.0:
			_ripple_diag_t = 1.0
			var img: Image = ripples.texture().get_image() if ripples.steps > 2 else null
			var amp := 0.0
			if img != null:
				for i in 64:
					var px := img.get_pixel(448 + (i % 8) * 16, 448 + int(i / 8) * 16)
					amp = maxf(amp, absf(px.r))
			print("MWGODOT_RIPPLE ", JSON.stringify({"steps": ripples.steps, "emitters": ripples._positions.size(),
				"rain": snappedf(float(m.get_shader_parameter("rain")), 0.001), "detail": int(m.get_shader_parameter("rain_detail")),
				"amp": snappedf(amp, 0.0001), "player_swim": bool(pl.get("swimming")), "weather": weather,
				"fps": Engine.get_frames_per_second()}))
	# Water::setPaused: przy zatrzymanym świecie (menu, okna) symulacja stoi
	ripples.paused = get_tree().paused or (main.has_method("arg") and main.arg("ripple-off") == "1")
	var pm := MWCoords.godot_to_mw(pl.global_position)
	ripples.step(get_process_delta_time(), Vector2(pm.x, pm.y), Time.get_ticks_msec() / 1000.0)
	m.set_shader_parameter("ripple_map", ripples.texture())
	m.set_shader_parameter("ripple_on", ripples.steps > 0)
	m.set_shader_parameter("ripple_center", ripples.center_mw)

## Błysk i odblask słońca (Sun::createSunFlash, createSunGlare) – mw_sunglare.gd.
var sunglare = null
var _sun_diag_t := 0.0
func _apply_sunglare(to_sun: Vector3, glare_view: float) -> void:
	if sunglare == null:
		sunglare = preload("res://scripts/mw/mw_sunglare.gd").new()
		sunglare.name = "SunGlare"
		sunglare.main = main
		sunglare.glare_fx = glare_fx
		add_child(sunglare)
		var img: Image = null
		var p := MWModelCache.resolve_root(data_root, "textures/tx_sun_05.png").path_join("textures/tx_sun_05.png")
		if not data_root.is_empty() and FileAccess.file_exists(p):
			img = Image.load_from_file(p)
		sunglare.setup(img, _tex("tx_sun_flash_grey_05.dds"))
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var wy := -INF
	if main != null and main.get("player") != null and main.player != null and main.player.get("water_level") != null:
		wy = float(main.player.water_level)
	sunglare.update(cam, to_sun, glare_view, wm.sun_visibility(1.0, game_hour), sky_enabled and not interior and not underwater,
		get_process_delta_time(), wy)
	if main != null and main.has_method("arg") and main.arg("sun-diag") == "aim" and main.get("player") != null and main.player != null:
		# diagnostyka: kamera gracza na słońce (+ odchylenie z --sun-diag-off, stopnie: poziomo, pionowo)
		var off: PackedStringArray = String(main.arg("sun-diag-off", "0,0")).split(",")
		var tgt := to_sun.rotated(Vector3.UP, deg_to_rad(float(off[0])))
		var yaw := atan2(-tgt.x, -tgt.z)
		main.player.rotation.y = yaw
		var eye := main.player.get_node_or_null("Camera3D") as Node3D
		if eye != null:
			eye.rotation.x = asin(clampf(tgt.y, -1.0, 1.0)) + deg_to_rad(float(off[1]) if off.size() > 1 else 0.0)
	if main != null and main.has_method("arg") and main.arg("sun-diag") in ["1", "aim"]:
		_sun_diag_t -= get_process_delta_time()
		if _sun_diag_t <= 0.0:
			_sun_diag_t = 1.0
			var ang := rad_to_deg(acos(clampf((-cam.global_transform.basis.z).dot(to_sun), -1.0, 1.0))) if cam != null else -1.0
			print("MWGODOT_SUN ", JSON.stringify({"hour": snappedf(game_hour, 0.01), "weather": weather, "ratio": snappedf(sunglare.ratio, 0.001),
				"glare_view": snappedf(glare_view, 0.001), "glare_alpha": snappedf(sunglare.glare_alpha, 0.001),
				"flash_scale": snappedf(sunglare.flash_scale, 0.001), "flash_opacity": snappedf(sunglare.flash_opacity, 0.001),
				"angle": snappedf(ang, 0.1), "mask": sunglare.mask.size(), "sun_elev": snappedf(rad_to_deg(asin(to_sun.y)), 0.1)}))

## calculateStormDirection: efekt [Models] weatherashcloud / weatherblightcloud – od Czerwonej Góry (25000, 70000)
## do gracza, inaczej Weather::defaultDirection (0, 1, 0). Porównanie ścieżek dokładne (jak std::string w OpenMW).
var storm_dir := Vector3(0, 1, 0)      # WeatherManager::mStormDirection (ostatnie obliczenie, MW)
var in_storm := false                  # WeatherManager::isInStorm

## World::isInStorm: na zewnątrz i we wnętrzu „jak na zewnątrz”.
func is_in_storm() -> bool:
	if not in_storm or main == null:
		return false
	var inter := String(main.interior)
	return inter.is_empty() or bool(main.db.get_cell("int:" + inter.to_lower()).get("behave_like_exterior", false))
func storm_direction(effect_path: String, r := {}) -> Vector3:
	var sd := Vector3(0, 1, 0)
	if main != null and main.has_method("lua_owns") and main.lua_owns("storm_direction"):
		# 0.52: weather.lua ustawia Weather::mStormDirection popiołu i zarazy; WeatherResult bierze ją z pogody
		sd = (r.get("storm_direction", sd) as Vector3).normalized()
	elif effect_path in wm.ASH_EFFECTS and main != null and main.get("player") != null and main.player != null:
		var pp := MWCoords.godot_to_mw(main.player.global_position)
		sd = Vector3(pp.x - 25000.0, pp.y - 70000.0, 0.0).normalized()
	storm_dir = sd
	return sd

## Opady (SkyManager::setWeather): deszcz i efekty cząsteczkowe przy kamerze; kierunek burzy popiołu/zarazy od
## Czerwonej Góry (25000, 70000) do gracza (calculateStormDirection), inaczej (0, 1, 0).
var precip = null
func _apply_precip(r: Dictionary) -> void:
	if precip == null:
		precip = preload("res://scripts/mw/mw_precip.gd").new()
		precip.name = "Precipitation"
		precip.data_root = data_root
		precip.models = main.models if main != null and main.get("models") != null else null
		add_child(precip)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	precip.camera = cam
	var sd := storm_direction(String(r.get("particle_effect_path", "")), r)
	var rr := r.duplicate()
	rr["storm_dir"] = sd
	var light: Color = (r.ambient as Color) + (r.sun as Color) * 0.5
	precip.sun_color = r.sun
	precip.ambient_color = r.ambient
	precip.sun_dir_mw = wm.sun_direction_mw(game_hour)
	precip.set_weather(rr, Color(minf(light.r, 1.0), minf(light.g, 1.0), minf(light.b, 1.0)))
	precip.frozen = underwater

## Secunda w kolorze Moons_Script_Color (TurnMoonRed); niezapisywane – jak SkyManager::setMoonColour.
var moon_red := false
var moon_states := [{}, {}]          # ostatni MoonState Massera i Secundy (fazy dla GetMasserPhase/GetSecundaPhase)

## Dzień jak TimeStamp::getDay (DaysPassed).
func time_day() -> int:
	if main != null and main.get("scripts") != null and main.scripts.has_method("get_global"):
		return int(main.scripts.get_global("dayspassed"))
	return day + 1

## Faza księżyca 0 (nów) … 4 (pełnia) – Moon::getPhaseInt.
func moon_phase_int(i: int) -> int:
	if (moon_states[i] as Dictionary).is_empty():
		_moon_state_update()
	return WeatherScript.MOON_PHASE_INT[int(moon_states[i].phase)]

func _moon_state_update() -> void:
	var ms: Array = wm.moons()
	var dd := time_day()
	for i in 2:
		moon_states[i] = ms[i].state(dd, game_hour)

## WeatherManager::update → setMasserState/setSecundaState, SkyManager::setWeather (kolor nieba, Glare_View).
func _apply_moons(r: Dictionary) -> void:
	_moon_state_update()
	var ms: Array = wm.moons()
	var dirs := []
	var us := []
	var vs := []
	var halfs := []
	var atmo := []
	var blend := []
	var on := []
	var sky_c: Color = r.sky                                    # wartości gamma (sky.frag)
	for i in 2:
		var st: Dictionary = moon_states[i]
		var axes: Array = WeatherScript.MoonModel.direction_mw(st)
		var name := "masser" if i == 0 else "secunda"
		var ph := _tex("tx_%s_%s.dds" % [name, WeatherScript.MOON_PHASE_TEX[int(st.phase)]])
		var mk := _tex("tx_mooncircle_full_%s.dds" % name.substr(0, 1))
		dirs.append(_mw_to_godot(axes[0]))
		us.append(_mw_to_godot(axes[1]))
		vs.append(_mw_to_godot(axes[2]))
		# CelestialBody: bok 450 × Size / 115 w odległości 1000 (do 0.51: / 125)
		halfs.append(0.5 * 450.0 * ms[i].size / 115.0 / 1000.0)
		atmo.append(Vector4(sky_c.r, sky_c.g, sky_c.b, float(st.alpha) * float(r.get("glare", 0.0))))
		var mc := wm.colour("Moons_Script_Color") if i == 1 and moon_red else Color.WHITE
		blend.append(Vector3(mc.r, mc.g, mc.b) * float(st.shadow_blend))
		on.append(1.0 if ph != null and mk != null else 0.0)
		sky_mat.set_shader_parameter("moon%d_phase" % i, ph)
		sky_mat.set_shader_parameter("moon%d_mask" % i, mk)
	sky_mat.set_shader_parameter("moon_dir", PackedVector3Array(dirs))
	sky_mat.set_shader_parameter("moon_u", PackedVector3Array(us))
	sky_mat.set_shader_parameter("moon_v", PackedVector3Array(vs))
	sky_mat.set_shader_parameter("moon_half", PackedFloat32Array(halfs))
	sky_mat.set_shader_parameter("moon_atmo", PackedVector4Array(atmo))
	sky_mat.set_shader_parameter("moon_blend", PackedVector3Array(blend))
	sky_mat.set_shader_parameter("moon_on", PackedFloat32Array(on))

static func _mw_to_godot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)

var underwater := false

## Kamera pod wodą: mgła jak FogManager – kolor Water_UnderwaterColor × waga + mgła × (1 − waga), koniec =
## min(odległość widzenia, 7168 j.), początek = koniec × (1 − gęstość) (Water_Underwater*Fog wg pory dnia albo
## Water_UnderwaterIndoorFog we wnętrzach; gęstość > 1 daje mgłę już przy kamerze).
## Poziom i widoczność wody bieżącej komórki, otoczenie – dla mgły podwodnej (0.52: SceneUtil::StateUpdater
## waterHeight / waterEnabled, fog.glsl computeFog) i obiektów przezroczystych za powierzchnią. Co klatkę; zmiany
## wysyłane tylko, gdy coś się zmieniło.
var _water_state := Vector4(INF, 0, 0, 0)

func set_water(level: float) -> void:
	var on := level > -1e6 and water_visible
	var amb: Color = env.ambient_light_color * env.ambient_light_energy
	var opacity := -1.0 if water_mode != "simple" else wm.num("Water_World_Alpha", 0.75)
	var st := Vector4(level if on else 0.0, 1.0 if on else 0.0, Vector3(amb.r, amb.g, amb.b).length(), opacity)
	if st == _water_state:
		return
	_water_state = st
	RenderingServer.global_shader_parameter_set("mw_water", st)
	if fog_fx != null:
		fog_fx.water_y = st.x
		fog_fx.water_on = on
		fog_fx.water_ambient = st.z

## [Groundcover] stomp mode / stomp intensity: [zasięg, przesunięcie] w jednostkach MW (groundcover.vert).
const STOMP := [[50.0, 20.0], [80.0, 40.0], [150.0, 60.0]]
var stomp_mode := 2
var stomp_intensity := 1
var _grass_time := 0.0

## Kołysanie i rozchylanie traw (mw_groundcover_displace): położenie stóp gracza, wiatr pogody (getBaseWindSpeed), czas.
func set_grass(feet: Vector3, dt: float) -> void:
	_grass_time = fmod(_grass_time + dt, 20.0 * PI)          # okres wspólny składowych (1, 2, 3, 5)
	var p := MWCoords.godot_to_mw(feet)
	var s: Array = STOMP[clampi(stomp_intensity, 0, 2)] if stomp_mode > 0 else [0.0, 0.0]
	RenderingServer.global_shader_parameter_set("mw_grass", Vector4(p.x, p.y, p.z, float(wm.result.get("base_wind_speed", 0.0)) if not interior else 0.0))
	RenderingServer.global_shader_parameter_set("mw_grass_opts", Vector4(_grass_time, s[0], s[1], 1.0 if stomp_mode == 2 else 0.0))

func set_underwater(on: bool) -> void:
	if on == underwater:
		return
	underwater = on
	if interior:
		set_interior(_interior_cell)
	else:
		apply()

func _apply_underwater() -> void:
	if not underwater:
		return
	var w := wm.num("Water_UnderwaterColorWeight", 0.85)
	var uc := wm.colour("Water_UnderwaterColor")
	var fc := fog_color_mw
	var f := wm.num("Water_UnderwaterIndoorFog", 3.0) if interior else wm.underwater_fog(game_hour)
	var d := minf(fog_distance, 7168.0 / MWCoords.UNITS_PER_METER)
	set_fog(Color(uc.r * w + fc.r * (1.0 - w), uc.g * w + fc.g * (1.0 - w), uc.b * w + fc.b * (1.0 - w)), _distant_range("underwater").x if not distant_fog.is_empty() else d * (1.0 - f), _distant_range("underwater").y if not distant_fog.is_empty() else d)
	if interior:
		env.background_color = gamma_color(fog_color_mw)

## WeatherManager::write (ESM::WeatherState): region, czas do zmiany, przejście (bieżąca, następna, w kolejce,
## mTransitionFactor) – zapis gry.
func weather_state() -> Dictionary:
	return {"name": weather, "region": region, "current": wm.current, "next": wm.next_w, "queued": wm.queued,
		"transition": wm.transition, "update_time": wm.update_time, "change_index": wm.change_index,
		# 0.52 (format zapisu 41): pogody z identyfikatorem – numer dodanej skryptem zależy od zestawu modów
		"ids": [wm.record_id(wm.current), wm.record_id(wm.next_w), wm.record_id(wm.queued)]}

## WeatherManager::readRecord: stan pogody z zapisu bez nowego przejścia. Zapis bez stanu pogody (sprzed tej
## zmiany) – pogoda regionu od razu (jak początek gry), nie przejście od pogody poprzedniej sesji.
func restore_weather(st: Dictionary, region_id: String) -> void:
	if not forced_weather.is_empty():
		return
	if st.is_empty():
		region = region_id
		_weather_started = false
		pick_weather()
		return
	weather = String(st.get("name", "clear"))
	region = String(st.get("region", region_id))
	var ids: Array = st.get("ids", [])
	var ix := func(i: int, key: String, def: int) -> int:
		if i < ids.size() and not String(ids[i]).is_empty():
			return wm.index_of_record(String(ids[i]))      # −1 – pogody już nie ma
		var v := int(st.get(key, def))
		return v if v < 10 else -1
	wm.current = ix.call(0, "current", wm.idx(weather))
	if wm.current < 0:
		wm.current = 0                                     # nieznana pogoda (wyłączony mod) – bezchmurnie
		weather = "clear"
	wm.next_w = ix.call(1, "next", -1)
	wm.queued = ix.call(2, "queued", -1)
	wm.transition = float(st.get("transition", 0.0))
	wm.update_time = float(st.get("update_time", wm.update_time))
	wm.change_index = int(st.get("change_index", 0))
	_weather_started = true
	apply()

func set_region(region_id: String, at_once := false) -> void:
	if region_id.to_lower() == region.to_lower():
		return
	region = region_id
	pick_weather(at_once)

## Pogoda regionu: rzut 0..99 wg szans REGN (deterministyczny dla regionu i numeru zmiany pogody); na początku gry
## od razu, potem przejście (addWeatherTransition).
## Szanse pogód regionu: ModRegion (WeatherManager::modRegion – trwałe, w stanie gry) albo rekord regionu.
func region_chances(rid: String) -> Dictionary:
	var ov = main.state.player.get("region_weather", {}).get(rid.to_lower()) if main != null and main.state.player.get("region_weather") is Dictionary else null
	if ov is Dictionary:
		return ov
	return (regions.get(rid.to_lower(), {}) as Dictionary).get("weather", {"clear": 100})

## ModRegion: nowe szanse; bieżący region bez obecnej pogody wśród możliwych – zmiana pogody
## (regionalWeatherChanged).
func mod_region(rid: String, chances: Dictionary) -> void:
	if not main.state.player.get("region_weather") is Dictionary:
		main.state.player["region_weather"] = {}
	main.state.player.region_weather[rid.to_lower()] = chances
	var set_w := String(main.state.player.get("weather_override", {}).get(rid.to_lower(), ""))
	if not set_w.is_empty() and int(chances.get(set_w, 0)) <= 0:
		main.state.player.weather_override.erase(rid.to_lower())
	if rid.to_lower() == region.to_lower() and forced_weather.is_empty() and int(chances.get(weather, 0)) <= 0:
		pick_weather()

func pick_weather(at_once := false) -> void:
	if not forced_weather.is_empty():
		weather = forced_weather
		wm.force(wm.idx(weather))
		_weather_started = true
		apply()
		return
	var chances := region_chances(region)
	var total := 0
	for k in chances:
		total += int(chances[k])
	# RegionWeather::getWeather: pogoda z ChangeWeather zostaje do najbliższej zmiany pogody
	var set_by_script := String(main.state.player.get("weather_override", {}).get(region.to_lower(), "")) if main != null and main.get("state") != null else ""
	if not set_by_script.is_empty():
		weather = set_by_script
	elif total <= 0:
		weather = "clear"
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%d" % [region.to_lower(), int(wm.change_index)])
		var roll := rng.randi_range(0, total - 1)
		weather = WeatherScript.choose(chances, roll)
	if not _weather_started or at_once:
		wm.force(wm.idx(weather))
		_weather_started = true
	apply()

## Kierunek padania słońca we wnętrzu: pozycja (−1, 0,785, 0,785) w układzie MW → kierunek do sceny w Godocie.
const INTERIOR_SUN_DIR := Vector3(1.0, -0.785398, 0.785398)
const MIN_INTERIOR_BRIGHTNESS := 0.08          # [Shaders] minimum interior brightness (OpenMW, domyślnie)
static var min_interior_brightness := MIN_INTERIOR_BRIGHTNESS   # ustawienie gry „minimum_interior_brightness”

## RenderingManager::configureAmbient: ambient wnętrza podniesiony do luminancji 0,08 (współczynniki Rec. 709
## na wartościach z rekordu), czarny – do szarości 0,08.
static func interior_ambient(c: Color) -> Color:
	var lum := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	var mb := min_interior_brightness
	if lum >= mb:
		return c
	if c.r == 0.0 and c.g == 0.0 and c.b == 0.0:
		return Color(mb, mb, mb)
	var k := mb / lum
	return Color(c.r * k, c.g * k, c.b * k)

## Wnętrze: światło otoczenia z rekordu komórki (AMBI), mgła liniowa z gęstości komórki (FogManager::configure),
## bez słońca i nieba.
func set_interior(cell: Dictionary) -> void:
	interior = not cell.is_empty() and cell.get("interior", false) and not cell.get("behave_like_exterior", false)
	_interior_cell = cell
	if interior and precip != null:
		precip.set_weather({"rain": false, "particle_effect_path": ""}, Color.WHITE)      # wnętrze: bez opadów
	if interior and sunglare != null:
		sunglare.update(null, Vector3.UP, 0.0, 0.0, false, 1.0)                  # wnętrze: bez słońca
	if interior:
		var a: Dictionary = cell.get("ambient", {})
		var amb: Array = a.get("ambient_rgb", [60, 60, 60])
		var fog: Array = a.get("fog_rgb", [20, 20, 20])
		env.background_mode = Environment.BG_COLOR
		var fog_c := Color8(fog[0], fog[1], fog[2])
		env.background_color = gamma_color(fog_c)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = interior_ambient(Color8(amb[0], amb[1], amb[2])) + _night_eye_add()
		# RenderingManager::configureAmbient: we wnętrzu słońce w kolorze „sunlight” komórki, stały kierunek
		# (−1, 45°, 45°) – „total nonsense but it's what Morrowind uses”
		var sl: Array = a.get("sunlight_rgb", [0, 0, 0])
		sun.light_color = Color8(sl[0], sl[1], sl[2])
		sun.light_energy = 1.0
		sun.look_at_from_position(Vector3.ZERO, INTERIOR_SUN_DIR, Vector3.UP)
		env.ambient_light_energy = 1.0
		var dens := clampf(float(a.get("fog_density", 0.0)), 0.0, 1.0)
		if not distant_fog.is_empty():
			var ir := _distant_range("interior", dens)
			set_fog(fog_c, ir.x, ir.y)
		elif dens <= 0.0:
			set_fog(fog_c, 0.0, 1e6)
		else:
			set_fog(fog_c, fog_distance * (1.0 - dens), fog_distance)
		sun.visible = true
		configure_shadows(shadow_quality)
		_update_water({}, Vector3.UP)
		_apply_underwater()
	else:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		configure_shadows(shadow_quality)
		apply()

# --- woda -----------------------------------------------------------------------------------------
## Woda jak OpenMW (apps/openmw/mwrender/water.cpp):
## * „shader” – port files/shaders/compatibility/water.frag (OpenMW 0.52): 6 warstw mapy normalnych (water_nm z OpenMW) przesuwanych
##   wiatrem, Fresnel, obraz dna (tekstura ekranu – z mgłą podwodną z efektu mgły), rozpraszanie światła słońca,
##   odblask słońca (kolor słońca × Glare_View), „chwiejne brzegi”; deszcz wzmacnia fale. Odbicie: tekstura kamery
##   odbicia (mw_water_reflection.gd, [Water] reflection detail i rtt size); bez niej (pod wodą) – niebo i mgła.
## * „simple” – domyślna woda OpenMW: animowane tekstury textures/water/water00–31 (Water_SurfaceFPS), jedno
##   powtórzenie na 8192 × 150 / 900 j., przezroczystość Water_World_Alpha, oświetlenie słońcem i otoczeniem.
## Współrzędne liczone w układzie świata – sąsiednie komórki łączą się bez szwów.
const WATER_SHADER := "shader_type spatial;
#include \"res://shaders/mw_compat.gdshaderinc\"
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_map : repeat_enable, filter_linear_mipmap;
uniform float upm = 70.0;
uniform vec3 sun_dir = vec3(0.0, 0.0, 1.0);
uniform vec4 sun_spec = vec4(1.0);
uniform vec3 ambient = vec3(0.5);
uniform vec3 sky_color = vec3(0.37, 0.53, 0.8);
uniform vec3 fog_color = vec3(0.8, 0.88, 1.0);
uniform vec3 fog_disp = vec3(0.5);       // kolor mgły wyświetlany (gamma) – set_fog
uniform vec4 fog_range = vec4(0.0, 1e6, 468.0, 374.0);   // start, koniec, far, start sky blending (m)
uniform vec4 fog_flags = vec4(0.0);     // wykładnicza, radialna, sky blending, włączona (efekt kompozytora)
// wartość sceny ↔ wartość wyświetlana (gamma, jak w water.frag OpenMW) – MWGamma: w trybie gamma bufor zawiera
// wartości gamma (bez zmian), w buforze liniowym potęga 2,2 (port wyświetla L^(1/2,2) – LUT apply_gamma_space;
// nie krzywa sRGB – ta przy czerni podnosiła kolor wody nocą: 0,09 × słońce wody wyświetlane 29/255 zamiast
// 23/255, a mętne odbicie – szara tafla)
global uniform float mw_gamma;
vec3 to_srgb(vec3 c) { return mw_gamma > 0.5 ? max(c, vec3(0.0)) : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)); }
vec3 to_linear(vec3 c) { return mw_gamma > 0.5 ? max(c, vec3(0.0)) : pow(max(c, vec3(0.0)), vec3(2.2)); }
uniform float rain = 0.0;               // rainIntensity: przezroczystość opadów × kręgi pogody (Weather_Rain_Ripples)
uniform int rain_detail = 1;            // [Water] rain ripple detail: 0 – same pierścienie, 1 – rzadkie, 2 – gęste
uniform vec2 cell_origin = vec2(0.0);   // środek komórki gracza (j. MW) – position.xy w water.vert (węzeł wody komórki)
uniform sampler2D ripple_map : filter_linear, repeat_disable;
uniform bool ripple_on = false;
uniform vec2 ripple_center = vec2(0.0); // środek mapy kręgów (j. MW)
uniform bool refraction_on = true;
uniform bool scattering_on = true;
uniform bool wobbly_on = true;
uniform sampler2D reflection_tex : filter_linear, repeat_disable;
uniform bool reflection_on = false;
uniform sampler2D frame_tex : repeat_enable, filter_linear_mipmap;   // klatka zwykłej wody – mapa okolicy
uniform float has_tex = 0.0;
uniform float map_alpha = 1.0;          // Water_Map_Alpha
uniform bool debug_solid = false;       // diagnostyka (--water-flicker): woda jednolita, bez przezroczystości
uniform bool debug_depth = false;       // diagnostyka: R = głębokość wody wzdłuż osi widoku / 64 j., G = brzeg (wobbly), B = 1
uniform float depth_bias = 0.00005;     // względne przesunięcie głębokości wody (wygrywa z terenem w tej samej płaszczyźnie)
varying vec3 wpos;
const float VISIBILITY = 2500.0;
const vec2 BIG_WAVES = vec2(0.1, 0.1);
const vec2 MID_WAVES = vec2(0.1, 0.1);
const vec2 MID_WAVES_RAIN = vec2(0.2, 0.2);
const vec2 SMALL_WAVES = vec2(0.1, 0.1);
const vec2 SMALL_WAVES_RAIN = vec2(0.3, 0.3);
const float WAVE_CHOPPYNESS = 0.05;
const float WAVE_SCALE = 75.0;
const float BUMP = 0.5;
const float BUMP_RAIN = 2.5;
const float REFL_BUMP = 0.10;
const float SCATTER_AMOUNT = 0.3;
const vec3 SCATTER_COLOUR = vec3(0.0, 1.0, 0.95);
const vec3 SUN_EXT = vec3(0.45, 0.55, 0.68);
const float SUN_SPEC_FADING_THRESHOLD = 0.15;
const float SPEC_HARDNESS = 256.0;
const float SPEC_BUMPINESS = 5.0;
const float SPEC_BRIGHTNESS = 1.5;
const float BUMP_SUPPRESS_DEPTH = 300.0;
const vec2 WIND_DIR = vec2(0.5, -0.8);
const float WIND_SPEED = 0.2;
const vec3 WATER_COLOR = vec3(0.090195, 0.115685, 0.12745);
const float WOBBLY_SHORE_FADE_DISTANCE = 6200.0;
// lib/water/rain_ripples.glsl (OpenMW 0.51)
const float RAIN_RIPPLE_GAPS = 10.0;
const float RAIN_RIPPLE_RADIUS = 0.2;
const float RAIN_RING_TIME_OFFSET = 1.0 / 6.0;
float scramble(float x, float z) { return fract(pow(fract(x) * 3.0 + 1.0, z)); }
vec2 rand_offset(vec2 c, float time) {
	time = fract(time / 1000.0);
	c = vec2(c.x * c.y / 8.0 + c.y * 0.3 + c.x * 0.2, c.x * c.y / 14.0 + c.y * 0.5 + c.x * 0.7);
	c.x *= scramble(scramble(time + c.x / 1000.0, 4.0), 3.0) + 1.0;
	c.y *= scramble(scramble(time + c.y / 1000.0, 3.5), 3.0) + 1.0;
	return fract(c);
}
float rand_phase(vec2 c) { return fract((c.x * c.y) / (c.x + c.y + 0.1)); }
float blip(float x) { x = max(0.0, 1.0 - x * x); return x * x * x; }
float blip_derivative(float x) { x = clamp(x, -1.0, 1.0); float n = x * x - 1.0; return -6.0 * x * n * n; }
vec4 circle(vec2 coords, vec2 corner, float adjusted_time) {
	vec2 center = vec2(0.5, 0.5) + (0.5 - RAIN_RIPPLE_RADIUS) * (2.0 * rand_offset(corner, floor(adjusted_time)) - 1.0);
	float phase = fract(adjusted_time);
	vec2 to_center = coords - center;
	float r = RAIN_RIPPLE_RADIUS;
	float d = length(to_center);
	float ringfollower = (phase - d / r) / RAIN_RING_TIME_OFFSET - 1.0;
	if (rain_detail > 0) {
		if (ringfollower < -1.0 || ringfollower > 1.0)
			return vec4(0.0);
		if (d > 1.0)
			to_center /= d;
		float height = blip(ringfollower * 2.0 + 0.5);
		float range_limit = blip(min(0.0, ringfollower));
		float energy = 1.0 - phase;
		vec2 normal2d = -to_center * blip_derivative(ringfollower) * 5.0;
		vec4 ret = vec4(normal2d, 0.5, height);
		ret.xyw *= energy * energy;
		ret.xyz = normalize(ret.xyz) * energy * range_limit;
		ret.z *= range_limit;
		return ret;
	}
	if (ringfollower < -1.0 || ringfollower > 0.5)
		return vec4(0.0);
	float energy0 = 1.0 - phase;
	return vec4(0.0, 0.0, 0.0, blip(ringfollower * 2.0 + 0.5) * energy0 * energy0);
}
vec4 rain_one(vec2 uv, float time) {
	uv *= RAIN_RIPPLE_GAPS;
	vec2 f_part = fract(uv);
	vec2 i_part = floor(uv);
	float adjusted_time = time * 1.2 + rand_phase(i_part);
	if (rain_detail > 0) {
		vec4 a = circle(f_part, i_part, adjusted_time);
		vec4 b = circle(f_part, i_part, adjusted_time - RAIN_RING_TIME_OFFSET);
		vec4 c = circle(f_part, i_part, adjusted_time - RAIN_RING_TIME_OFFSET * 2.0);
		vec4 d = circle(f_part, i_part, adjusted_time - RAIN_RING_TIME_OFFSET * 3.0);
		vec4 ret;
		ret.xy = a.xy - b.xy / 2.0 + c.xy / 4.0 - d.xy / 8.0;
		ret.z = a.z + b.z / 2.0 + c.z / 4.0 + d.z / 8.0;
		ret.w = (a.w + c.w / 8.0) * 1.5;
		return ret;
	}
	return circle(f_part, i_part, adjusted_time) * 1.5;
}
vec2 complex_mult(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec4 rain_combined(vec2 uv, float time) {
	vec4 r = rain_one(uv, time) + rain_one(complex_mult(uv, vec2(0.4, 0.7)) + vec2(1.2, 3.0), time);
	if (rain_detail == 2)
		r += rain_one(uv * 0.75 + vec2(3.7, 18.9), time) + rain_one(uv * 0.9 + vec2(5.7, 30.1), time) + rain_one(uv * 1.0 + vec2(10.5, 5.7), time);
	return r;
}
vec2 normal_coords(vec2 uv, float scale, float speed, float time, float t1, float t2, vec3 prev) {
	return uv * (WAVE_SCALE * scale) + WIND_DIR * time * (WIND_SPEED * speed) - (prev.xy / prev.zz) * WAVE_CHOPPYNESS + vec2(time * t1, time * t2);
}
vec3 nm(vec2 c) { return 2.0 * texture(normal_map, c).rgb - 1.0; }
float fresnel_dielectric(vec3 incoming, vec3 normal, float eta) {
	float c = abs(dot(incoming, normal));
	float g = eta * eta - 1.0 + c * c;
	if (g > 0.0) {
		g = sqrt(g);
		float A = (g - c) / (g + c);
		float B = (c * (g + c) - 1.0) / (c * (g - c) + 1.0);
		return 0.5 * A * A * (1.0 + B * B);
	}
	return 1.0;
}
vec3 mw(vec3 g) { return vec3(g.x, -g.z, g.y); }
float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w * upm;
}
// water.frag 0.52 hasOpaqueGeometry: cała okolica 3×3 z geometrią (głębia ≠ tło; odwrócone Z – tło 0)
bool has_opaque(vec2 uv, vec2 px) {
	for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++)
			if (texture(depth_tex, uv + vec2(float(x), float(y)) * px).r <= 0.0)
				return false;
	return true;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Teren na wysokości wody (płaskie bagna, wysokość 0) leży w tej samej płaszczyźnie co woda: bez przesunięcia
	// test głębokości rozstrzyga się raz tak, raz tak przy każdym ruchu kamery (migotanie). OpenMW rysuje wodę
	// z AutoDepth (GEQUAL przy odwróconym Z) – przy równej głębokości wygrywa woda; tu ten sam efekt daje względne
	// przesunięcie głębokości wody ku kamerze (odwrócone Z: z_ndc · (1 + k), ok. k · odległość w świecie).
	POSITION.z *= 1.0 + depth_bias;
#endif
}
void fragment() {
	vec3 p = mw(wpos) * upm;
	vec3 cam = mw(CAMERA_POSITION_WORLD) * upm;
	float water_z = MODEL_MATRIX[3].y * upm;
	bool above = cam.z >= water_z;
	vec2 wuv = p.xy / (8192.0 * 5.0) * 3.0;
	float t = TIME;
	vec3 n0 = nm(normal_coords(wuv, 0.05, 0.04, t, -0.015, -0.005, vec3(0.0, 0.0, 1.0)));   // water.frag: previousNormal (0, 0, 1) – nie 0/0
	vec3 n1 = nm(normal_coords(wuv, 0.1, 0.08, t, 0.02, 0.015, n0));
	vec3 n2 = nm(normal_coords(wuv, 0.25, 0.07, t, -0.04, -0.03, n1));
	vec3 n3 = nm(normal_coords(wuv, 0.5, 0.09, t, 0.03, 0.04, n2));
	vec3 n4 = nm(normal_coords(wuv, 1.0, 0.4, t, -0.02, 0.1, n3));
	vec3 n5 = nm(normal_coords(wuv, 2.0, 0.7, t, 0.1, -0.06, n4));
	vec4 rain_ripple = rain > 0.01 ? rain_combined((p.xy - cell_origin) / 1000.0, t) * clamp(rain, 0.0, 1.0) : vec4(0.0);
	vec3 ripple_add = rain_ripple.xyz * 10.0;
	if (ripple_on) {
		vec2 ruv = (p.xy - ripple_center + 1024.0 * 2.5 / 2.0) / 1024.0 / 2.5;
		float dc = length(ruv - vec2(0.5));
		float blend_close = smoothstep(0.001, 0.02, dc);
		float blend_far = 1.0 - smoothstep(0.3, 0.4, dc);
		ripple_add += 2.0 * vec3(texture(ripple_map, ruv).ba * blend_far * blend_close, 0.0);
	}
	vec2 mid_w = mix(MID_WAVES, MID_WAVES_RAIN, rain);
	vec2 small_w = mix(SMALL_WAVES, SMALL_WAVES_RAIN, rain);
	float bump = mix(BUMP, BUMP_RAIN, rain);
	vec3 n = n0 * BIG_WAVES.x + n1 * BIG_WAVES.y + n2 * mid_w.x + n3 * mid_w.y + n4 * small_w.x + n5 * small_w.y + ripple_add;
	n = normalize(vec3(-n.x * bump, -n.y * bump, n.z));
	vec3 sun_w = normalize(mw(sun_dir));
	vec3 view_dir = normalize(p - cam);
	float sun_fade = length(ambient);
	float ior = above ? 1.333 : (1.0 / 1.333);
	float fresnel = clamp(fresnel_dielectric(view_dir, n, ior), 0.0, 1.0);
	vec2 off = n.xy * REFL_BUMP;
	float surf = -VERTEX.z * upm;
	float real_depth = lin_depth(SCREEN_UV, INV_PROJECTION_MATRIX) - surf;
	float fog_scale;
	vec3 fog_off;
	mw_surface_fog(VERTEX, fog_disp, fog_range, fog_flags, fog_scale, fog_off);
	// [Water] refraction (0.52): tylko zniekształcenie obrazu pod wodą; nie z punktu nad wodą, na płyciźnie słabsze
	vec2 roff = vec2(0.0);
	if (refraction_on && lin_depth(SCREEN_UV - off, INV_PROJECTION_MATRIX) > surf)
		roff = off * clamp(real_depth / BUMP_SUPPRESS_DEPTH, 0.0, 1.0);
	// odbicie: niebo w kierunku odbitym (mgła przy horyzoncie → kolor nieba)
	vec3 rdir = reflect(view_dir, n);
	vec3 reflection = mix(fog_color, sky_color, smoothstep(-0.02, 0.35, abs(rdir.z)));
	// water.frag: sampleReflectionMap(screenCoords + screenCoordsOffset), screenCoords.y = 1 − y
	if (reflection_on && above)
		reflection = texture(reflection_tex, clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + off, vec2(0.0), vec2(1.0))).rgb;
	// obraz kamery odbicia ma własną mgłę, a mgła na drodze do powierzchni – jak w water.frag
	reflection = reflection * fog_scale + fog_off;
	vec3 water_color = WATER_COLOR * sun_fade;
	vec4 ss = sun_spec;
	ss.a = min(1.0, ss.a / SUN_SPEC_FADING_THRESHOLD);
	vec3 spec_n = normalize(vec3(n.x * SPEC_BUMPINESS, n.y * SPEC_BUMPINESS, n.z));
	float phong = max(dot(reflect(view_dir, spec_n), sun_w), 0.0);
	float specular = clamp(pow(atan(phong * 1.55), SPEC_HARDNESS) * SPEC_BRIGHTNESS, 0.0, 1.0) * ss.a;
	// sztuczny połysk kręgów deszczu (rainSpecular), wygaszany przezroczystością wody
	vec3 rain_spec = abs(rain_ripple.w) * mix(vec3(max(0.0, mix(-0.3, 1.0, sun_fade))), vec3(1.0), 0.05) * 0.5;
	rain_spec *= clamp(fresnel * 6.0 + specular, 0.0, 1.0);
	// Kolor pod powierzchnią – zawsze obraz geometrii nieprzezroczystej, już z mgłą podwodną i zwykłą (0.52:
	// opaqueColorTex); powyżej 2 · VISIBILITY głębokości i nad tłem (niebo, koniec terenu) – kolor głębokiej wody
	vec2 ruv = SCREEN_UV - roff;
	vec3 raw_refr = to_srgb(textureLod(screen_tex, ruv, 0.0).rgb);
	vec3 refraction = raw_refr;
	if (!above) {
		refraction = clamp(refraction * 1.5, 0.0, 1.0);
	} else {
		vec3 deep = water_color * fog_scale + fog_off;
		refraction = has_opaque(ruv, 1.0 / VIEWPORT_SIZE) ? mix(refraction, deep, clamp(real_depth / VISIBILITY - 1.0, 0.0, 1.0)) : deep;
	}
	if (scattering_on) {
		vec3 sn = n0 * BIG_WAVES.x * 0.5 + n1 * BIG_WAVES.y * 0.5 + n2 * mid_w.x * 0.2 + n3 * mid_w.y * 0.2 + n4 * small_w.x * 0.1 + n5 * small_w.y * 0.1 + ripple_add;
		sn = normalize(vec3(-sn.xy * bump, sn.z));
		float sun_h = sun_w.z;
		vec3 scol = mix(SCATTER_COLOUR * vec3(1.0, 0.4, 0.0), SCATTER_COLOUR, max(1.0 - exp(-sun_h * SUN_EXT), 0.0));
		float sl = max(dot(sun_w, sn) * 0.7 + 0.3, 0.0);
		float sra = max(dot(reflect(sun_w, sn), view_dir) * 2.0 - 1.2, 0.0);
		refraction = mix(refraction, scol * fog_scale + fog_off, sl * sra * SCATTER_AMOUNT * sun_fade * ss.a * max(1.0 - exp(-sun_h), 0.0));
	}
	vec3 col = mix(refraction, reflection, fresnel) + (specular * ss.rgb + rain_spec) * fog_scale;
	// chwiejne brzegi: na płyciźnie przejście w czysty obraz dna
	if (wobbly_on) {
		vec3 sr = texture(normal_map, normal_coords(wuv, 2.0, 2.7, -t, 0.05, 0.1, n3)).rgb - 0.5 + texture(normal_map, normal_coords(wuv, 2.0, 2.7, t, 0.04, -0.13, n4)).rgb - 0.5;
		float vf = mix(abs(view_dir.z), 1.0, 0.2);
		float shore = real_depth * vf - (n2.r + mix(0.0, sr.r, rain) + 0.15) * 8.0;
		shore *= min(1.0, 1000.0 / max(surf, 1.0)) * vf;
		shore = clamp(mix(shore, 1.0, clamp(surf / WOBBLY_SHORE_FADE_DISTANCE, 0.0, 1.0)), 0.0, 1.0);
		col = mix(raw_refr, col, shore);
	}
	ALBEDO = mw_display(to_linear(clamp(col, 0.0, 1.0)));
	ALPHA = 1.0;
	if (MW_MAP_PASS) {                     // Water::Water: druga geometria Mask_SimpleWater tylko dla mapy okolicy
		vec4 mc = has_tex > 0.5 ? texture(frame_tex, vec2(wpos.x, -wpos.z) * upm / (8192.0 * 150.0 / 900.0)) : vec4(0.12, 0.25, 0.3, 1.0);
		ALBEDO = mw_display(to_linear(mc.rgb * 0.898652));      // światło mapy (mw_map_lighting) na poziomej powierzchni
		ALPHA = mc.a * map_alpha;
	}
	if (debug_solid) {
		ALBEDO = vec3(1.0, 0.0, 1.0);
		ALPHA = 1.0;
	}
	if (debug_depth) {
		float vfd = mix(abs(view_dir.z), 1.0, 0.2);
		float sh = real_depth * vfd - (n2.r + 0.15) * 8.0;
		sh *= min(1.0, 1000.0 / max(surf, 1.0)) * vfd;
		sh = clamp(mix(sh, 1.0, clamp(surf / WOBBLY_SHORE_FADE_DISTANCE, 0.0, 1.0)), 0.0, 1.0);
		ALBEDO = vec3(clamp(real_depth / 64.0, 0.0, 1.0), sh, 1.0);
		ALPHA = 1.0;
	}
}"

const SIMPLE_WATER_SHADER := "shader_type spatial;
#include \"res://shaders/mw_compat.gdshaderinc\"
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_lambert, specular_disabled;
uniform vec3 fog_disp = vec3(0.5);       // kolor mgły wyświetlany (gamma) – set_fog
uniform vec4 fog_range = vec4(0.0, 1e6, 468.0, 374.0);   // start, koniec, far, start sky blending (m)
uniform vec4 fog_flags = vec4(0.0);     // wykładnicza, radialna, sky blending, włączona (efekt kompozytora)
global uniform float mw_gamma;
vec3 to_srgb(vec3 c) { return mw_gamma > 0.5 ? max(c, vec3(0.0)) : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)); }
vec3 to_linear(vec3 c) { return mw_gamma > 0.5 ? max(c, vec3(0.0)) : pow(max(c, vec3(0.0)), vec3(2.2)); }
vec3 apply_fog_disp(vec3 x, vec3 vpos) {
	if (fog_flags.w < 0.5) return x;
	float dist = fog_flags.y > 0.5 ? length(vpos) : abs(vpos.z);
	float s = fog_range.x, e = fog_range.y;
	float f = fog_flags.x > 0.5 ? 1.0 - exp(-2.0 * max(0.0, dist - s / 2.0) / max(e - s / 2.0, 1e-6))
		: clamp((dist - s) / max(e - s, 1e-6), 0.0, 1.0);
	vec3 g = mix(to_srgb(x), fog_disp, f);
	if (fog_flags.z > 0.5) {
		float fade = clamp((fog_range.z - dist) / max(fog_range.z - fog_range.w, 1e-6), 0.0, 1.0);
		g = mix(fog_disp, g, fade * fade);
	}
	return to_linear(g);
}
// surowe wartości tekstury (gamma) – w buforze liniowym dekodowane jak dotychczasowe source_color (mw_tex)
uniform sampler2D frame_tex : repeat_enable, filter_linear_mipmap;
// MWGamma: tryb gamma – oświetlenie jak SimpleWaterMaterial OpenMW (materiał w gamma, otoczenie + słońce z
// globalnych MWLit, bez świateł Godota w wartościach liniowych)
global uniform vec4 mw_sun_dir;
global uniform vec4 mw_sun_diffuse;
global uniform vec4 mw_ambient;
vec3 mw_tex(vec3 s) {
	if (mw_gamma > 0.5) return s;
	return mix(pow((s + 0.055) / 1.055, vec3(2.4)), s / 12.92, vec3(lessThanEqual(s, vec3(0.04045))));
}
uniform float has_tex = 0.0;
uniform float alpha = 0.75;
uniform float map_alpha = 1.0;          // Water_Map_Alpha
uniform float upm = 70.0;
uniform float depth_bias = 0.00005;
varying vec2 uvw;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	uvw = vec2(wp.x, -wp.z) * upm / (8192.0 * 150.0 / 900.0);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	POSITION.z *= 1.0 + depth_bias;   // jak w shaderze wody: woda wygrywa z terenem w tej samej płaszczyźnie
#endif
}
void fragment() {
	vec4 c = has_tex > 0.5 ? texture(frame_tex, uvw) : vec4(0.12, 0.25, 0.3, 1.0);
	ALPHA = c.a * alpha;
	ROUGHNESS = 1.0;
	if (mw_gamma > 0.5) {
		// woda pozioma (normalna w górę): otoczenie + słońce × max(n·l, 0), obcięte jak lighting OpenMW
		float nl = mw_sun_dir.w > 0.5 ? max(mw_sun_dir.y, 0.0) : 0.0;
		ALBEDO = vec3(0.0);
		vec3 g = c.rgb * clamp(mw_ambient.rgb + mw_sun_diffuse.rgb * nl, 0.0, 1.0);
		if (MW_MAP_PASS) {
			g = c.rgb * 0.898652;          // światło mapy (mw_map_lighting) na poziomej powierzchni
			ALPHA = c.a * map_alpha;
		} else {
			float fs;
			vec3 fo;
			mw_surface_fog(VERTEX, fog_disp, fog_range, fog_flags, fs, fo);
			g = g * fs + fo;
		}
		EMISSION = mw_display(g);
	} else {
		ALBEDO = mw_tex(c.rgb);
	}
	if (fog_flags.w > 0.5 && mw_gamma < 0.5) {   // mgła środowiska wyłączona – po oświetleniu przez FOG (przybliżenie)
		float dist = fog_flags.y > 0.5 ? length(VERTEX) : abs(VERTEX.z);
		FOG = vec4(to_linear(fog_disp), clamp((dist - fog_range.x) / max(fog_range.y - fog_range.x, 1e-6), 0.0, 1.0));
	}
}"

static var water_mode := "shader"      # „shader” albo „simple” (ustawienie gry „water”)
static var water_root := ""            # katalog danych (tekstury wody)
static var _water_mat: ShaderMaterial
static var _simple_mat: ShaderMaterial
static var _simple_frames: Array = []
static var _simple_fps := 12.0
static var _nm_tex: Texture2D

## Zwykła woda w trybie gamma (gra): kolor liczony w całości w shaderze – wariant unshaded. Wariant oświetlany przez
## Godota (bufor liniowy) z zapisem FOG gubił EMISSION – powierzchnia wychodziła czarna.
static func simple_water_code() -> String:
	if not MWGamma.active():
		return SIMPLE_WATER_SHADER
	return SIMPLE_WATER_SHADER.replace("diffuse_lambert, specular_disabled;", "unshaded, fog_disabled;") \
		.replace("\tROUGHNESS = 1.0;\n", "").replace("\t\tALBEDO = vec3(0.0);\n", "") \
		.replace("EMISSION = mw_display(g);", "ALBEDO = mw_display(g);").replace("\t\tFOG = ", "\t\tvec4 unused_fog = ")

static func _water_material() -> ShaderMaterial:
	if water_mode == "simple":
		if _simple_mat == null:
			var sh := Shader.new()
			sh.code = simple_water_code()
			_simple_mat = ShaderMaterial.new()
			_simple_mat.shader = sh
			_simple_mat.render_priority = -1
			_simple_mat.set_shader_parameter("upm", MWCoords.UNITS_PER_METER)
			_apply_fog_uniforms(_simple_mat)
		return _simple_mat
	if _water_mat == null:
		var sh := Shader.new()
		sh.code = WATER_SHADER
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = sh
		_water_mat.render_priority = -1
		_water_mat.set_shader_parameter("upm", MWCoords.UNITS_PER_METER)
		if _nm_tex == null:
			const NM := "res://data/water_nm.png"
			if ResourceLoader.exists(NM):            # zaimportowana (edytor, wydanie)
				_nm_tex = load(NM) as Texture2D
				# SceneManager::applyFilterSettings: mapa normalnych wody z mipmapami (bez nich fale w oddali
				# migoczą i dają fałszywe odblaski); stary import bez mipmap – mipmapy tutaj
				var im: Image = _nm_tex.get_image() if _nm_tex != null else null
				if im != null and not im.has_mipmaps():
					im.decompress()
					im.generate_mipmaps()
					_nm_tex = ImageTexture.create_from_image(im)
			else:                                    # uruchomienie bez importu (testy)
				var img := Image.load_from_file(ProjectSettings.globalize_path(NM))
				if img != null and not img.is_empty():
					img.generate_mipmaps()
					_nm_tex = ImageTexture.create_from_image(img)
		_water_mat.set_shader_parameter("normal_map", _nm_tex)
		_apply_water_features(_water_mat)
		_apply_fog_uniforms(_water_mat)
	return _water_mat

## Klatki prostej wody: textures/water/<Water_SurfaceTexture>NN (Water_SurfaceFrameCount, FPS z fallbacków).
func _load_simple_frames() -> void:
	_simple_frames.clear()
	var name := wm.text("Water_SurfaceTexture")
	if name.is_empty():
		name = "water"
	var count := clampi(int(wm.num("Water_SurfaceFrameCount", 32.0)), 0, 320)
	_simple_fps = maxf(wm.num("Water_SurfaceFPS", 12.0), 0.1)
	for i in count:
		var t := _tex("water/%s%02d.dds" % [name, i])
		if t == null:
			break
		_simple_frames.append(t)

## ToggleSky (World::toggleSky → setSkyEnabled): bez nieba tło w kolorze mgły (kolor czyszczenia OpenMW).
var sky_enabled := true
## ToggleWater (Render_Water): płaszczyzny wody ukryte – także w komórkach wczytanych później.
static var water_visible := true

func toggle_sky() -> bool:
	sky_enabled = not sky_enabled
	apply()
	return sky_enabled

func toggle_water() -> bool:
	water_visible = not water_visible
	for n in get_tree().root.find_children("Water", "MeshInstance3D", true, false):
		if n.has_meta("mw_water"):
			(n as MeshInstance3D).visible = water_visible
	return water_visible

static func water_plane(size_m: float, height_m: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.visible = water_visible
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	pm.material = _water_material()
	mi.mesh = pm
	mi.position.y = height_m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("mw_water", true)
	mi.layers = 1 << 10                  # mw_water_reflection.LAYER_WATER – woda nie odbija się sama w sobie
	return mi

## [Water] refraction / sunlight scattering / wobbly shores (@waterRefraction, @sunlightScattering, @wobblyShores
## shadera wody OpenMW): rozpraszanie światła i chwiejne brzegi działają tylko z załamaniem.
static var water_features := {"refraction": false, "scattering": true, "wobbly": true}

static var _reflection_tex: Texture2D = null

## Tekstura kamery odbicia (null – brak: odbicie nieba).
static func set_reflection(tex: Texture2D) -> void:
	if tex == _reflection_tex and _water_mat != null and _water_mat.get_shader_parameter("reflection_on") == (tex != null):
		return
	_reflection_tex = tex
	if _water_mat != null:
		_water_mat.set_shader_parameter("reflection_tex", tex)
		_water_mat.set_shader_parameter("reflection_on", tex != null)

static func set_water_features(refraction: bool, scattering: bool, wobbly: bool) -> void:
	water_features = {"refraction": refraction, "scattering": scattering, "wobbly": wobbly}
	if _water_mat != null:
		_apply_water_features(_water_mat)

static func _apply_water_features(m: ShaderMaterial) -> void:
	m.set_shader_parameter("refraction_on", bool(water_features.refraction))
	m.set_shader_parameter("scattering_on", bool(water_features.scattering))
	m.set_shader_parameter("wobbly_on", bool(water_features.wobbly))

## Zmiana rodzaju wody w trakcie gry (ustawienia): podmiana materiału istniejących płaszczyzn.
func set_water_mode(mode: String) -> void:
	mode = "simple" if mode == "simple" else "shader"
	if mode == water_mode:
		return
	water_mode = mode
	var mat := _water_material()
	for n in get_tree().root.find_children("Water", "MeshInstance3D", true, false):
		if n.has_meta("mw_water") and (n as MeshInstance3D).mesh is PlaneMesh:
			((n as MeshInstance3D).mesh as PlaneMesh).material = mat
	apply()

func _update_water(r: Dictionary, to_sun: Vector3) -> void:
	var m := _water_material()
	if _simple_frames.is_empty() and not data_root.is_empty():
		_load_simple_frames()
	if not _simple_frames.is_empty():
		var f := int(Time.get_ticks_msec() / 1000.0 * _simple_fps) % _simple_frames.size()
		m.set_shader_parameter("frame_tex", _simple_frames[f])
	m.set_shader_parameter("has_tex", 1.0 if not _simple_frames.is_empty() else 0.0)
	m.set_shader_parameter("map_alpha", wm.num("Water_Map_Alpha", 1.0))
	if water_mode == "simple":
		m.set_shader_parameter("alpha", wm.num("Water_World_Alpha", 0.75))
		_update_simple_ripples()
		return
	if ripple_particles != null:
		ripple_particles.clear()                     # Water::updateWaterMaterial: z shaderem – RipplesSurface
	var sun_col: Color = r.get("sun", Color.WHITE)
	var vis := 0.0 if interior else wm.sun_visibility(float(r.get("glare", 0.0)), game_hour)
	m.set_shader_parameter("sun_dir", to_sun)
	m.set_shader_parameter("sun_spec", Vector4(sun_col.r, sun_col.g, sun_col.b, vis))
	var amb: Color = env.ambient_light_color
	m.set_shader_parameter("ambient", Vector3(amb.r, amb.g, amb.b))
	var sky: Color = r.get("sky", Color(0.37, 0.53, 0.8))
	var fog: Color = r.get("fog", fog_color_mw)
	if interior:
		sky = fog_color_mw
		fog = fog_color_mw
	m.set_shader_parameter("sky_color", Vector3(sky.r, sky.g, sky.b))
	m.set_shader_parameter("fog_color", Vector3(fog.r, fog.g, fog.b))
	# RenderingManager: setRainIntensity(getRainRipplesEnabled ? getPrecipitationAlpha : 0) – także fale i brzegi
	m.set_shader_parameter("rain", float(r.get("precip_alpha", 0.0)) if bool(r.get("ripples", false)) and not interior else 0.0)
	m.set_shader_parameter("rain_detail", clampi(int(rain_ripple_detail), 0, 2))
	m.set_shader_parameter("cell_origin", _cell_origin_mw())
	_update_ripples(m)

# --- kopuła chmur ---------------------------------------------------------------------------------------------------

## Kąt obrotu kopuły chmur wokół pionu (Godot): makeRotate(defaultDirection = (0, 1, 0) MW, kierunek burzy).
## Shader obraca kierunek widoku o ten kąt (odwrotność obrotu kopuły).
static func cloud_yaw_for(storm_dir_mw: Vector3) -> float:
	var g := Vector3(storm_dir_mw.x, 0.0, -storm_dir_mw.y)      # osie Godota; północ MW (+Y) = (0, 0, −1)
	if g.length() < 1e-6:
		return 0.0
	return atan2(-g.x, -g.z)                        # R_y(kąt) · (0, 0, −1) = kierunek burzy

## Profil kopuły z modelu sky_clouds_01 (Settings models skyclouds): pierścienie wierzchołków wg wysokości
## (promień średni, wysokość względem środka nieba, alfa: najniższy 0, drugi 0,25098, pozostałe 1 – jak
## ModVertexAlphaVisitor::Clouds dla indeksów 49–64 i 33–48) oraz UV dopasowane liniowo do położenia poziomego
## (kopuła Morrowinda ma płaski rzut UV). Zwraca {} gdy model nie pasuje (wtedy chmury proceduralne).
static func cloud_dome_profile(model: Node3D) -> Dictionary:
	var pts := []                                    # [x, y, z, u, v] w układzie modelu
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var xf := model.global_transform.affine_inverse() * m3.global_transform if m3.is_inside_tree() else _rel_xform(model, m3)
		for si in m3.mesh.get_surface_count():
			var arr := m3.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			if uvs == null or (uvs as PackedVector2Array).size() != vs.size():
				continue
			for i in vs.size():
				var p := xf * vs[i]
				pts.append([p.x, p.y, p.z, uvs[i].x, uvs[i].y])
	if pts.size() < 8:
		return {}
	# pierścienie: wysokości z tolerancją 1 cm
	var levels := []
	for p in pts:
		var found := false
		for L in levels:
			if absf(float(L.y) - float(p[1])) < 0.01:
				L.n += 1
				L.r += Vector2(p[0], p[2]).length()
				found = true
				break
		if not found:
			levels.append({"y": float(p[1]), "n": 1, "r": Vector2(p[0], p[2]).length()})
	if levels.size() < 2 or levels.size() > 12:
		return {}
	levels.sort_custom(func(a, b): return float(a.y) > float(b.y))      # od wierzchołka w dół
	var rings := []
	for i in levels.size():
		var L: Dictionary = levels[i]
		var va := 1.0
		if i == levels.size() - 1:
			va = 0.0
		elif i == levels.size() - 2:
			va = 0.25098
		rings.append(Vector3(float(L.r) / float(L.n), float(L.y), va))
	# UV = a + b·x + c·z (najmniejsze kwadraty, równania normalne 3 × 3)
	var m := Basis()
	var bu := Vector3.ZERO
	var bv := Vector3.ZERO
	var ata := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	for p in pts:
		var row := [float(p[0]), float(p[2]), 1.0]
		for a in 3:
			for b in 3:
				ata[a][b] += row[a] * row[b]
			bu[a] += row[a] * float(p[3])
			bv[a] += row[a] * float(p[4])
	m = Basis(Vector3(ata[0][0], ata[1][0], ata[2][0]), Vector3(ata[0][1], ata[1][1], ata[2][1]), Vector3(ata[0][2], ata[1][2], ata[2][2]))
	if absf(m.determinant()) < 1e-9:
		return {}
	var inv := m.inverse()
	var cu := inv * bu
	var cv := inv * bv
	var err := 0.0
	for p in pts:
		err = maxf(err, absf(cu.x * p[0] + cu.y * p[2] + cu.z - p[3]) + absf(cv.x * p[0] + cv.y * p[2] + cv.z - p[4]))
	if err > 0.05:
		return {}                                    # UV nie jest rzutem płaskim (model z modu) – chmury proceduralne
	return {"rings": rings, "u": cu, "v": cv, "uv_error": err}

static func _rel_xform(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != root:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t

## Walec atmosfery z modelu sky_atmosphere (Settings models skyatmosphere): (promień średni, wysokość dolnego
## i górnego pierścienia) względem środka nieba; Vector3.ZERO, gdy model nie jest walcem z dwoma pierścieniami.
static func atmosphere_cylinder(model: Node3D) -> Vector3:
	var ys := {}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var xf := model.global_transform.affine_inverse() * m3.global_transform if m3.is_inside_tree() else _rel_xform(model, m3)
		for si in m3.mesh.get_surface_count():
			var vs: PackedVector3Array = m3.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in vs:
				var p := xf * v
				var r := Vector2(p.x, p.z).length()
				if r < 1e-3:
					continue                         # środek pokrywy
				var k := snappedf(p.y, 0.01)
				if not ys.has(k):
					ys[k] = [0.0, 0]
				ys[k][0] += r
				ys[k][1] += 1
	if ys.size() != 2:
		return Vector3.ZERO
	var keys := ys.keys()
	keys.sort()
	var r := (float(ys[keys[0]][0]) + float(ys[keys[1]][0])) / float(int(ys[keys[0]][1]) + int(ys[keys[1]][1]))
	return Vector3(r, float(keys[0]), float(keys[1]))

func setup_atmosphere() -> void:
	var models = main.models if main != null and main.get("models") != null else null
	if models == null or sky_mat == null:
		return
	var rel := "meshes/sky_atmosphere.glb"
	if not FileAccess.file_exists(MWModelCache.resolve_root(models.data_root, rel).path_join(rel)):
		return
	var model: Node3D = models.instantiate(rel)
	if model == null:
		return
	sky_mat.set_shader_parameter("atmo_cyl", atmosphere_cylinder(model))
	model.free()

func setup_cloud_dome() -> void:
	_cloud_state = -1
	var models = main.models if main != null and main.get("models") != null else null
	if models == null or sky_mat == null:
		return
	setup_atmosphere()
	var rel := "meshes/sky_clouds_01.glb"
	if not FileAccess.file_exists(MWModelCache.resolve_root(models.data_root, rel).path_join(rel)):
		return                                       # brak modelu (dane syntetyczne) – chmury proceduralne, bez błędu ładowania
	var model: Node3D = models.instantiate(rel)
	if model == null:
		return
	var prof := cloud_dome_profile(model)
	model.free()
	if prof.is_empty():
		return
	var rings: Array = prof.rings
	sky_mat.set_shader_parameter("cloud_rings", rings.size())
	sky_mat.set_shader_parameter("cloud_ring", PackedVector3Array(rings))
	sky_mat.set_shader_parameter("cloud_u", prof.u)
	sky_mat.set_shader_parameter("cloud_v", prof.v)
	_cloud_state = 1

# --- nocne niebo: model kopuły OpenMW wyrenderowany do map sześciennych ------------------------------------------

## SkyManager::update (0.52): obrót kopuły gwiazd wprost z czasu gry – 360° na 4 dni, przeciwnie do ruchu wskazówek
## zegara dla gracza (−): (DaysPassed × 24 + godzina) × 3600 × −360° / (3600 × 96). Do 0.51 obrót rósł z upływem czasu
## sesji od zera. night_roll – wartość wymuszona (--star-roll, porównania zrzutów); NAN – z czasu gry.
var night_roll := NAN

func current_night_roll() -> float:
	if not is_nan(night_roll):
		return night_roll
	return fmod((float(time_day()) * 24.0 + game_hour) * -TAU / 96.0, TAU)
var _night_state := 0                  # 0 – nie zaczęte, 1 – w toku, 2 – gotowe, −1 – niedostępne (brak modelu/okna)
const NIGHT_CUBE := 1024
## Współrzędne tekstury kopuły gwiazd: part 0 – (cos 2πu, sin 2πu, cos 2πv), part 1 – (sin 2πv, alfa wierzchołka, 1);
## nieprzezroczyste (alfa obrazu = pokrycie kopuły na przezroczystym tle).
const NIGHT_UV_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform int part = 0;
varying float va;
void vertex() {
	va = COLOR.r > 0.9999 ? 1.0 : 0.0;
}
void fragment() {
	float pu = UV.x * TAU;
	float pv = UV.y * TAU;
	if (part == 0)
		ALBEDO = vec3(cos(pu), sin(pu), cos(pv)) * 0.5 + 0.5;
	else
		ALBEDO = vec3(sin(pv) * 0.5 + 0.5, va, 1.0);
}"
const NIGHT_BAKE_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;   // wartości z pliku (gamma), bez konwersji
varying float va;
void vertex() {
	// ModVertexAlphaVisitor::Stars: alfa wierzchołka 1 tylko dla oryginalnego koloru z czerwonym = 1 (interpolowana)
	va = COLOR.r > 0.9999 ? 1.0 : 0.0;
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a * va;
}"

## Kopuła nocy (sky_night_02.nif, bez niej sky_night_01.nif – SkyManager::create) renderowana raz do dwóch map
## sześciennych: kształt z teksturą „tx_stars” (pierwsza warstwa) i reszta (gwiazdozbiory, mgławice). Kolory w
## przestrzeni gamma z alfą (bufor HDR – bez konwersji sRGB); w niebie mieszane jak paintAtmosphereNight.
func bake_night_sky() -> void:
	if _night_state != 0:
		return
	_night_state = 1
	var models = main.models if main != null and main.get("models") != null else null
	var model: Node3D = null
	if models != null and DisplayServer.get_name() != "headless":
		model = models.instantiate("meshes/sky_night_02.glb")
		if model == null:
			model = models.instantiate("meshes/sky_night_01.glb")
	if model == null:
		_night_state = -1
		return
	# kopuła gwiazd: kształt z największą bryłą (cała półsfera, tekstura tx_stars); kształty przed nią w kolejności
	# węzłów (gwiazdozbiory) i po niej (mgławice) – osobne mapy, by mieszanie z nieprzezroczystością było dokładne
	var order := {}
	var best := [null, -1.0]
	var k := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		order[String(m3.name)] = k
		k += 1
		if m3.mesh != null:
			var sz: Vector3 = m3.mesh.get_aabb().size
			if sz.x * sz.y * sz.z > float(best[1]):
				best = [m3.name, sz.x * sz.y * sz.z]
	var bi: int = order.get(String(best[0]), -1)
	# rozdzielczość ściany: gęstość tekseli mapy w środku ściany (N/2 na radian) nie mniejsza niż gęstość pikseli
	# ekranu (H / (2·tg(fov/2)) na radian) – przy 1024 gwiazdy tx_stars (512², powtarzana) były ~2× powiększone
	# i rozmyte (zrzut m-noc 2026-12-17: najjaśniejszy piksel gwiazdy 69 wobec 134 w OpenMW)
	var base_n := night_cube_size()
	var pre_imgs := await _bake_dome(model, func(m3: MeshInstance3D, _si: int) -> bool: return order.get(String(m3.name), -1) < bi, NIGHT_CUBE)
	var base_imgs := await _bake_dome(model, func(m3: MeshInstance3D, _si: int) -> bool: return order.get(String(m3.name), -1) == bi, base_n)
	var top_imgs := await _bake_dome(model, func(m3: MeshInstance3D, _si: int) -> bool: return order.get(String(m3.name), -1) > bi, NIGHT_CUBE)
	# kopuła gwiazd: współrzędne tekstury zamiast kolorów (próbkowanie tekstury w niebie – jedno przepróbkowanie)
	var star_tex: Texture2D = null
	var uv_imgs := [[], []]
	if base_imgs.size() == 6:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if order.get(String(mi.name), -1) == bi and (mi as MeshInstance3D).mesh != null:
				star_tex = preload("res://scripts/mw/mw_lit.gd").albedo_texture((mi as MeshInstance3D).get_active_material(0))
		if star_tex != null:
			for part in 2:
				uv_imgs[part] = await _bake_dome(model, func(m3: MeshInstance3D, _si: int) -> bool: return order.get(String(m3.name), -1) == bi, base_n, part)
	model.free()
	if pre_imgs.size() != 6 or base_imgs.size() != 6 or top_imgs.size() != 6:
		_night_state = -1
		return
	var cp := Cubemap.new()
	cp.create_from_images(pre_imgs)
	sky_mat.set_shader_parameter("night_pre", cp)
	var cb := Cubemap.new()
	cb.create_from_images(base_imgs)
	var ct := Cubemap.new()
	ct.create_from_images(top_imgs)
	sky_mat.set_shader_parameter("night_base", cb)
	sky_mat.set_shader_parameter("night_top", ct)
	if star_tex != null and (uv_imgs[0] as Array).size() == 6 and (uv_imgs[1] as Array).size() == 6:
		var u0 := Cubemap.new()
		u0.create_from_images(uv_imgs[0])
		var u1 := Cubemap.new()
		u1.create_from_images(uv_imgs[1])
		sky_mat.set_shader_parameter("night_uv0", u0)
		sky_mat.set_shader_parameter("night_uv1", u1)
		sky_mat.set_shader_parameter("night_stars", star_tex)
		sky_mat.set_shader_parameter("has_star_uv", 1.0)
	sky_mat.set_shader_parameter("has_night", 1.0)
	_night_state = 2

## Ścianki mapy sześciennej (konwencja OpenGL, jak samplerCube): kamera patrzy wzdłuż osi ściany, „góra” = −t ściany;
## obraz kamery jest lustrzany względem ściany sześcianu (R = F × U = −s), więc odbicie w poziomie.
const CUBE_FACES := [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.FORWARD],
	[Vector3.DOWN, Vector3.BACK], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]

## Bok ściany mapy gwiazd: ≥ H / tg(fov/2) dla bieżącego okna i kamery (wielokrotność 256, 1024–4096).
func night_cube_size() -> int:
	var h := 1080.0
	var fov := 60.0
	if is_inside_tree() and get_viewport() != null:
		h = float(get_viewport().get_visible_rect().size.y)
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			fov = cam.fov
	return cube_size_for(h, fov)

static func cube_size_for(h: float, fov_deg: float) -> int:
	var need := h / tan(deg_to_rad(clampf(fov_deg, 10.0, 170.0)) * 0.5)
	return clampi(int(ceil(need / 256.0)) * 256, NIGHT_CUBE, 4096)     # wielokrotność 256 (pamięć: 6 × N² × 4 B)

## uv_part ≥ 0: współrzędne tekstury (NIGHT_UV_SHADER, część uv_part) w obrazach RGBAH – bez kwantyzacji.
func _bake_dome(model: Node3D, include: Callable, size := NIGHT_CUBE, uv_part := -1) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.transparent_bg = true
	vp.use_hdr_2d = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var holder := Node3D.new()
	vp.add_child(holder)
	var inst := model.duplicate() as Node3D
	holder.add_child(inst)
	var sh := Shader.new()
	sh.code = NIGHT_BAKE_SHADER if uv_part < 0 else NIGHT_UV_SHADER
	var order := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for si in m3.mesh.get_surface_count():
			var src := m3.get_active_material(si)
			var tex: Texture2D = preload("res://scripts/mw/mw_lit.gd").albedo_texture(src)
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("tex", tex)
			if uv_part >= 0:
				mat.set_shader_parameter("part", uv_part)
			mat.render_priority = order
			order += 1
			m3.set_surface_override_material(si, mat)
			m3.visible = true
			if tex == null or not include.call(m3, si):
				m3.set_surface_override_material(si, _invisible_mat())
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.near = 0.01
	cam.far = 1000.0
	holder.add_child(cam)
	cam.current = true
	add_child(vp)
	var out := []
	for f in CUBE_FACES:
		cam.look_at_from_position(Vector3.ZERO, f[0], f[1])
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			break
		img.flip_x()
		if uv_part < 0:
			img.convert(Image.FORMAT_RGBA8)      # surowe wartości gamma (kwantyzacja, bez konwersji sRGB)
		else:
			img.convert(Image.FORMAT_RGBAH)      # współrzędne tekstury – połowa precyzji (~0,1 teksela 512²)
		out.append(img)
	vp.queue_free()
	return out

func _invisible_mat() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
