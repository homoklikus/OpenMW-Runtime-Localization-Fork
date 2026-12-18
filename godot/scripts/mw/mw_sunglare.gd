extends Node3D
## Błysk i odblask słońca jak OpenMW 0.51 (Sun: SunFlashCallback, SunGlareCallback, OcclusionCallback):
## * zasłonięcie: OpenMW liczy piksele tarczy (tx_sun_05, alfa > 0,8) widoczne na najdalszej głębi wobec
##   wszystkich pikseli tarczy na ekranie; port – promienie z kamery w kierunkach punktów tej samej maski
##   (tylko punkty na ekranie), zmiana stosunku ograniczona do 10/s (getVisibleRatio);
## * błysk (tx_sun_flash_grey_05, kwadrat 2,6 × słońca, bez testu głębi): stosunek < 0,1 – przezroczystość
##   1 − (0,1 − v) / 0,1, inaczej skala v × 0,4 + 0,6 (1 przy pełnej widoczności); nieprzezroczystość =
##   Glare_View × alfa tarczy (adjustTransparency);
## * odblask: pełny ekran addytywnie (SRC_ALPHA, ONE), kolor Weather_Sun_Glare_Fader_Color × 2 (obcięty do 1 –
##   „design flaw” MW), alfa = (1 − min(1, kąt / Fader_Angle_Max)) × Fader_Max × pora dnia (glareFade) ×
##   Glare_View × alfa tarczy × widoczność.

const QUAD_HALF := 0.225                  # CelestialBody: bok 450 w odległości 1000 → połowa / odległość
const FLASH_SCALE := 2.6                  # createSunFlash: createTexturedQuad(1, 2.6)
const MASK_GRID := 24                     # siatka próbek maski zapytania (alfa > 0,8 – processSunflashQuery)
const DIST := 40.0                        # odległość kwadratu błysku od kamery (m) – rysowany bez głębi

const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D tex : filter_linear;   // surowe wartości (gamma) – MWGamma.mw_tex
uniform float opacity = 1.0;
global uniform float mw_gamma;
vec3 mw_tex(vec3 s) {
	if (mw_gamma > 0.5) return s;
	return mix(pow((s + 0.055) / 1.055, vec3(2.4)), s / 12.92, vec3(lessThanEqual(s, vec3(0.04045))));
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = mw_tex(c.rgb);
	ALPHA = c.a * opacity;
}
"""
const GLARE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 color = vec4(1.0, 0.75, 0.3, 0.0);
void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}
void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
"""

var main = null
var mask: PackedVector2Array = PackedVector2Array()   # punkty maski w płaszczyźnie kwadratu słońca (−0,5…0,5)
var ratio := 0.0                          # widoczność po wygładzeniu (getVisibleRatio)
var raw_ratio := 0.0
var glare_alpha := 0.0
var flash_scale := 0.0
var flash_opacity := 0.0
var fader_max := 0.5
var fader_angle := 30.0
var fader_color := Color(1.0, 0.745, 0.306)
var _flash: MeshInstance3D
var _glare: MeshInstance3D
var _flash_mat: ShaderMaterial
var _glare_mat: ShaderMaterial
var glare_fx = null                       # MWGlareEffect – gdy jest, odblask dodawany w przestrzeni wyświetlanej

func setup(sun_img: Image, flash_tex: Texture2D) -> void:
	mask = mask_points(sun_img)
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = Shader.new()
	_flash_mat.shader.code = FLASH_SHADER
	_flash_mat.set_shader_parameter("tex", flash_tex)
	_flash_mat.render_priority = Material.RENDER_PRIORITY_MAX - 1
	_flash = MeshInstance3D.new()
	_flash.name = "SunFlash"
	_flash.mesh = QuadMesh.new()
	_flash.material_override = _flash_mat
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	_glare_mat = ShaderMaterial.new()
	_glare_mat.shader = Shader.new()
	_glare_mat.shader.code = GLARE_SHADER
	_glare_mat.render_priority = Material.RENDER_PRIORITY_MAX
	_glare = MeshInstance3D.new()
	_glare.name = "SunGlare"
	_glare.mesh = QuadMesh.new()
	_glare.material_override = _glare_mat
	_glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glare.extra_cull_margin = 16384.0
	_glare.visible = false
	add_child(_glare)
	if main != null and main.has_method("fallback"):
		fader_max = _num("Weather_Sun_Glare_Fader_Max", 0.5)
		fader_angle = _num("Weather_Sun_Glare_Fader_Angle_Max", 30.0)
		var c := String(main.fallback("Weather_Sun_Glare_Fader_Color")).split(",")
		if c.size() == 3:
			fader_color = Color(float(c[0]) / 255.0, float(c[1]) / 255.0, float(c[2]) / 255.0)
		else:
			fader_color = Color8(222, 95, 39)
		fader_color = Color(minf(1.0, fader_color.r * 2.0), minf(1.0, fader_color.g * 2.0), minf(1.0, fader_color.b * 2.0))

func _num(key: String, def: float) -> float:
	var v := String(main.fallback(key))
	return float(v) if v.is_valid_float() else def

## Punkty maski zapytania: środki komórek siatki, w których alfa tekstury słońca > 0,8 (współrzędne kwadratu
## −0,5…0,5; v w dół jak createTexturedQuad). Bez tekstury – koło o promieniu 0,28.
static func mask_points(img: Image) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in MASK_GRID:
		for i in MASK_GRID:
			var u := (i + 0.5) / MASK_GRID
			var v := (j + 0.5) / MASK_GRID
			var inside := false
			if img != null and img.get_width() > 0:
				inside = img.get_pixel(clampi(int(u * img.get_width()), 0, img.get_width() - 1),
					clampi(int(v * img.get_height()), 0, img.get_height() - 1)).a > 0.8
			else:
				inside = Vector2(u - 0.5, v - 0.5).length() < 0.28
			if inside:
				pts.append(Vector2(u - 0.5, v - 0.5))
	return pts

## OcclusionCallback::getVisibleRatio: zmiana o najwyżej dt × 10 na klatkę.
static func smooth(last: float, target: float, dt: float) -> float:
	var change := dt * 10.0
	return minf(target, last + change) if target > last else maxf(target, last - change)

## SunFlashCallback: [skala, mnożnik przezroczystości] z widoczności.
static func flash_params(v: float) -> Vector2:
	if v <= 0.0:
		return Vector2.ZERO
	if v < 0.1:
		return Vector2(v, 1.0 - (0.1 - v) / 0.1)
	if v < 1.0:
		return Vector2(v * (1.0 - 0.6) + 0.6, 1.0)
	return Vector2(1.0, 1.0)

## SunGlareCallback: alfa odblasku z kąta między kierunkiem patrzenia a słońcem.
func glare_fade(angle_rad: float, tod_fade: float, glare_view: float, v: float) -> float:
	var value := 1.0 - minf(1.0, angle_rad / deg_to_rad(fader_angle))
	return value * fader_max * tod_fade * glare_view * v

## Widoczność tarczy: punkty maski na ekranie i bez przeszkody na drodze promienia (bez gracza).
func occlusion(cam: Camera3D, to_sun: Vector3, blocked_below_y := -INF) -> float:
	if cam == null or mask.is_empty():
		return 0.0
	var t1 := to_sun.cross(Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.RIGHT).normalized()
	var t2 := t1.cross(to_sun)
	var origin := cam.global_position
	if origin.y < blocked_below_y and to_sun.y > 0.0:
		return 0.0                                  # pod wodą: powierzchnia wody zasłania niebo
	var space := cam.get_world_3d().direct_space_state if cam.is_inside_tree() else null
	var vp := cam.get_viewport().get_visible_rect().size if cam.is_inside_tree() else Vector2.ZERO
	var far := cam.far
	var excl: Array[RID] = []
	if main != null and main.get("player") != null and main.player != null:
		excl.append(main.player.get_rid())
	var total := 0
	var visible := 0
	for p in mask:
		var dir := (to_sun + (t1 * p.x - t2 * p.y) * 2.0 * QUAD_HALF).normalized()
		if dir.dot(-cam.global_transform.basis.z) <= 0.0:
			continue
		var sp := cam.unproject_position(origin + dir * 10.0)
		if sp.x < 0.0 or sp.y < 0.0 or sp.x > vp.x or sp.y > vp.y:
			continue
		total += 1
		if space == null:
			visible += 1
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * far)
		q.exclude = excl
		if space.intersect_ray(q).is_empty():
			visible += 1
	return float(visible) / float(total) if total > 0 else 0.0

## Klatka: kamera, kierunek do słońca, Glare_View × alfa tarczy, pora dnia (glareFade), czy słońce rysowane.
func update(cam: Camera3D, to_sun: Vector3, glare_view: float, tod_fade: float, enabled: bool, dt: float,
		water_y := -INF) -> void:
	raw_ratio = occlusion(cam, to_sun, water_y) if enabled and cam != null and glare_view > 0.0 else 0.0
	ratio = smooth(ratio, raw_ratio, dt)
	var fp := flash_params(ratio)
	flash_scale = fp.x
	flash_opacity = fp.y * glare_view
	var flash_on := enabled and flash_scale > 0.0 and flash_opacity > 0.0 and cam != null
	if glare_fx != null and _flash != null:
		# błysk w efekcie kompozytora (mieszanie w przestrzeni wyświetlanej): środek i połowa boku na ekranie
		_flash.visible = false
		glare_fx.flash_opacity = 0.0
		if flash_on and (-cam.global_transform.basis.z).dot(to_sun) > 0.0:
			var vp := cam.get_viewport().get_visible_rect().size
			var c0 := cam.global_position + to_sun * DIST
			var half := QUAD_HALF * FLASH_SCALE * DIST * flash_scale
			var sc := cam.unproject_position(c0)
			var sx := cam.unproject_position(c0 + cam.global_transform.basis.x * half)
			var sy := cam.unproject_position(c0 + cam.global_transform.basis.y * half)
			glare_fx.flash_tex = _flash_mat.get_shader_parameter("tex")
			glare_fx.flash_center = sc / vp
			glare_fx.flash_half = Vector2((sx - sc).length() / vp.x, (sy - sc).length() / vp.y)
			glare_fx.flash_opacity = flash_opacity
	elif _flash != null:
		_flash.visible = flash_on
		if _flash.visible:
			var c := cam.global_position
			var w := 2.0 * QUAD_HALF * FLASH_SCALE * DIST * flash_scale
			# skala w osiach kwadratu (Basis.scaled skaluje w osiach świata – kwadrat przy horyzoncie robił się smugą)
			var fb := Basis.looking_at(to_sun, Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(w, w, 1.0))
			_flash.global_transform = Transform3D(fb, c + to_sun * DIST)
			_flash_mat.set_shader_parameter("opacity", flash_opacity)
	var angle := 0.0
	if cam != null:
		angle = acos(clampf((-cam.global_transform.basis.z).dot(to_sun), -1.0, 1.0))
	glare_alpha = glare_fade(angle, tod_fade, glare_view, ratio) if enabled else 0.0
	if glare_fx != null:
		glare_fx.active = glare_alpha > 0.0
		glare_fx.add_color = Color(fader_color.r * glare_alpha, fader_color.g * glare_alpha, fader_color.b * glare_alpha)
		if _glare != null:
			_glare.visible = false
	elif _glare != null:
		_glare.visible = glare_alpha > 0.0
		if _glare.visible:
			_glare.global_position = cam.global_position - cam.global_transform.basis.z
			_glare_mat.set_shader_parameter("color", Color(fader_color.r, fader_color.g, fader_color.b, glare_alpha))
