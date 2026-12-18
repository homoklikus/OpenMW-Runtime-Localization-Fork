extends RefCounted
## (bez class_name – ładowany przez preload: pamięć klas globalnych projektu nie wymaga ponownego importu)
## Przestrzeń bufora koloru sceny jak w OpenMW 0.51.
##
## OpenMW rysuje do bufora bez sRGB: tekstury, kolory wierzchołków i światła są wartościami „gamma” (bez
## linearyzacji), a mieszanie (alfa, addytywne – efekty zaklęć, cząsteczki, mgła, woda) odbywa się na tych
## wartościach. Port do etapu 10 trzymał w buforze wartości liniowe L = g^2,2 i pokazywał je jako L^(1/2,2)
## (LUT MWEnvironment.apply_gamma_space). Pojedyncza nieprzezroczysta powierzchnia wychodziła tak samo, ale
## mieszanie nie: suma addytywna g₁^2,2 + g₂^2,2 nasyca się dużo wolniej niż g₁ + g₂, więc nakładające się
## miękkie cząsteczki kuli rzucania (magic_cast_dst) były w porcie pomarańczowe i rozmyte zamiast nasyconych,
## żółtych i ostrych (rekordy fpcmp 2026-12-18-001936 i -002905), a półprzezroczyste powierzchnie mieszały się
## inaczej niż w OpenMW.
##
## Tryb gamma (aktywny przy oświetleniu „openmw” dla wszystkich modeli; w Compatibility bez tablicy korekcji):
## bufor przechowuje wartości gamma g; korekcja kolorów środowiska zamienia kodowanie sRGB wyjścia Godota na
## tożsamość (s → sRGB⁻¹(s)), więc na ekranie jest dokładnie g – jak w OpenMW. Shadery portu przestają potęgować
## (mw_gamma w zmiennych globalnych shaderów), materiały Godota (StandardMaterial3D – dekodują tekstury i kolory
## z sRGB) są zastępowane materiałami MWLit (oświetlane) i MWUnlit (bez cieniowania) próbkującymi surowe wartości.
## W trybie „godot” – dotychczasowy bufor liniowy.

static var _active := false
static var _configured := false

## Ustala tryb na podstawie MWLit (wywołać po ustawieniu MWLit.mode / only_models, przed ładowaniem modeli
## i przed utworzeniem środowiska).
static func configure() -> void:
	var lit := preload("res://scripts/mw/mw_lit.gd")
	# Compatibility: bufor 3D pokazywany bez konwersji (wartość bufora = wartość wyświetlana, pomiar 2026-12-18) –
	# tryb gamma bez tablicy korekcji; bufor liniowy byłby tam za ciemny (g^2,2 wyświetlane wprost)
	set_active(lit.mode == "openmw" and lit.only_models.is_empty())

static func set_active(on: bool) -> void:
	_active = on
	_configured = true
	RenderingServer.global_shader_parameter_set("mw_gamma", 1.0 if on else 0.0)

static func active() -> bool:
	return _active

## Kolor gry (gamma) jako kolor właściwości Godota dekodowanej z sRGB (tło, mgła i otoczenie środowiska, kolor
## światła): wartość wewnętrzna = c w trybie gamma, c^2,2 w buforze liniowym (wyświetlana jako c).
static func scene_color(c: Color) -> Color:
	if _active:
		return Color(maxf(c.r, 0.0), maxf(c.g, 0.0), maxf(c.b, 0.0), c.a).linear_to_srgb()
	return Color(pow(maxf(c.r, 0.0), 2.2), pow(maxf(c.g, 0.0), 2.2), pow(maxf(c.b, 0.0), 2.2), c.a).linear_to_srgb()

## Wartość wyświetlana (gamma) → wartość bufora sceny i odwrotnie (dla obliczeń po stronie skryptów).
static func to_scene(g: float) -> float:
	return maxf(g, 0.0) if _active else pow(maxf(g, 0.0), 2.2)

static func from_scene(x: float) -> float:
	return maxf(x, 0.0) if _active else pow(maxf(x, 0.0), 1.0 / 2.2)

## Funkcje dla shaderów portu (wklejane do kodu shaderów budowanych w skryptach; shadery w plikach – przez
## shaders/mw_gamma.gdshaderinc).
const SHADER_FUNCS := """
global uniform float mw_gamma;
// wartość wyświetlana (gamma) → wartość bufora sceny (tryb gamma: bez zmian, bufor liniowy: g^2,2)
vec3 mw_lin(vec3 g) { return mw_gamma > 0.5 ? max(g, vec3(0.0)) : pow(max(g, vec3(0.0)), vec3(2.2)); }
// wartość bufora sceny → wartość wyświetlana
vec3 mw_gam(vec3 x) { return mw_gamma > 0.5 ? max(x, vec3(0.0)) : pow(max(x, vec3(0.0)), vec3(1.0 / 2.2)); }
// surowa próbka tekstury (bez source_color) → wartość sceny: tryb gamma bez zmian (jak OpenMW), bufor liniowy –
// dekodowanie sRGB jak dotychczasowe source_color
vec3 mw_tex(vec3 s) {
	if (mw_gamma > 0.5) return s;
	vec3 lo = s / 12.92;
	vec3 hi = pow((s + 0.055) / 1.055, vec3(2.4));
	return mix(hi, lo, vec3(lessThanEqual(s, vec3(0.04045))));
}
"""

## Tablica korekcji kolorów środowiska (Environment.adjustment_color_correction): wyjście Godota s = sRGB(x)
## → tryb gamma: x (bufor zawiera wartości gamma), bufor liniowy: x^(1/2,2).
static var _luts := {}
static func lut() -> ImageTexture:
	var key := _active
	if not _luts.has(key):
		var n := 4096
		var img := Image.create(n, 1, false, Image.FORMAT_RGBF)
		for i in n:
			var v := i / float(n - 1)
			var x := v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
			var g := x if _active else pow(x, 1.0 / 2.2)
			img.set_pixel(i, 0, Color(g, g, g))
		_luts[key] = ImageTexture.create_from_image(img)
	return _luts[key]
