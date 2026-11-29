extends Node
## Kręgi na wodzie od aktorów i pocisków jak OpenMW 0.51 przy wodzie z shaderem (RipplesSurface, ripples.glsl,
## ripples_blobber.frag, ripples_simulate.frag): mapa 1024 × 1024 tekseli (2,5 j. na teksel) wokół gracza,
## RGBA16F: r, g – wysokość fali teraz i krok wcześniej, b, a – normalna. Na krok: „wbicie” kręgów w punktach
## emiterów (mix(−1, stara, przesunięcie) – wielkość 12 tekseli × getTemporalWaveSizeMultiplier) i równanie
## falowe z tłumieniem (applySprings). Krok symulacji raz na klatkę, gdy od poprzedniego upłynęło ≥ 1/60 s
## (updateState: ticks = floor(czas × 60)); przesunięcie mapy o tyle tekseli, o ile przesunął się gracz.
## Port: obie przebiegi OpenMW w jednym (wbicie liczone także dla próbek sąsiadów), dwa SubViewporty na zmianę
## (czytany poprzedni wynik).
##
## RippleSimulation::update: emiterem jest każdy aktor w wodzie, który nie jest całkiem zanurzony (isUnderwater
## i !isSubmerged) albo chodzi po wodzie – emituje w każdej klatce (ciągły impuls utrzymuje falę).

const SIZE := 1024                        # RipplesSurface::sRTTSize
const WORLD_SCALE := 2.5                  # sWorldScaleFactor (j. MW na teksel)
const MAX_POSITIONS := 100
const ACTOR_RIPPLE_SIZE := 12.0           # particleRippleSizeInUnits

const SIM_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D image_in : filter_linear, repeat_disable;
uniform vec3 positions[100];
uniform int position_count = 0;
uniform vec2 offset = vec2(0.0);
uniform float sim_time = 0.0;
uniform float size = 1024.0;
float wave_mult(float t) { return 1.0 + 0.055 * sin(16.0 * t) + 0.065 * sin(12.87645 * t); }
// ripples_blobber: stara wartość z przesunięciem mapy, potem wbicie kręgów (uv poza mapą – zero jak CLAMP_TO_BORDER)
vec2 blob(vec2 frag) {
	vec2 uv = (frag + offset) / size;
	vec2 c = (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? vec2(0.0) : texture(image_in, uv).rg;
	float wm = wave_mult(sim_time);
	for (int i = 0; i < position_count; i++) {
		float ws = wm * positions[i].z;
		float displace = clamp(0.2 * abs(length((positions[i].xy + offset) - frag) / ws - 1.0) + 0.8, 0.0, 1.0);
		c = mix(vec2(-1.0), c, displace);
	}
	return c;
}
void fragment() {
	vec2 f = FRAGCOORD.xy;
	vec2 col = blob(f);
	vec4 n = vec4(blob(f + vec2(1.0, 0.0)).r, blob(f + vec2(-1.0, 0.0)).r, blob(f + vec2(0.0, 1.0)).r, blob(f + vec2(0.0, -1.0)).r);
	vec4 n2 = vec4(blob(f + vec2(1.5, 0.0)).r, blob(f + vec2(-1.5, 0.0)).r, blob(f + vec2(0.0, 1.5)).r, blob(f + vec2(0.0, -1.5)).r);
	// applySprings: równanie falowe z tłumieniem, normalna w b, a
	const float a = 0.28;
	const float udamp = 0.04;
	const float vdamp = 0.04;
	float nsum = n.x + n.y + n.z + n.w;
	vec4 st = vec4(0.0, col.r, 0.0, 0.0);
	st.r = a * nsum + ((2.0 - udamp - vdamp) - 4.0 * a) * col.r - (1.0 - vdamp) * col.g;
	st.ba = 2.0 * (n.xz - n.yw) + 0.5 * (n2.xz - n2.yw);
	COLOR = st;
}
"""

var _vp: Array[SubViewport] = []
var _mat: Array[ShaderMaterial] = []
var _cur := 0                             # bufor z ostatnim wynikiem
var _remaining := 0.0
var _last_cell := Vector2.ZERO
var _have_center := false
var _positions := PackedVector3Array()
var steps := 0                            # diagnostyka: liczba kroków symulacji
var paused := false
var center_mw := Vector2.ZERO             # środek mapy (j. MW) – floor(gracz / 2,5) × 2,5

func _ready() -> void:
	for i in 2:
		var vp := SubViewport.new()
		vp.name = "Ripples%d" % i
		vp.size = Vector2i(SIZE, SIZE)
		vp.use_hdr_2d = true                       # RGBA16F (GL_RGBA16F w OpenMW)
		vp.transparent_bg = true                     # alfa = składowa normalnej (bez wymuszenia 1)
		vp.disable_3d = true
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var rect := ColorRect.new()
		rect.size = Vector2(SIZE, SIZE)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = SIM_SHADER
		m.set_shader_parameter("size", float(SIZE))
		rect.material = m
		vp.add_child(rect)
		add_child(vp)
		_vp.append(vp)
		_mat.append(m)
	_mat[0].set_shader_parameter("image_in", _vp[1].get_texture())
	_mat[1].set_shader_parameter("image_in", _vp[0].get_texture())

## Tekstura mapy fal do shadera wody (ostatni wynik).
func texture() -> Texture2D:
	return _vp[_cur].get_texture() if not _vp.is_empty() else null

## RipplesSurface::emit – punkt (j. MW) i wielkość (teksele); bufor 100 na krok, nadmiar pomijany.
func emit(pos_mw: Vector2, size_texels := ACTOR_RIPPLE_SIZE) -> void:
	if _positions.size() < MAX_POSITIONS:
		_positions.append(Vector3(pos_mw.x, pos_mw.y, size_texels))

## Krok: czas od poprzedniej klatki, pozycja gracza (j. MW). Zwraca true, gdy policzono krok.
var _frame := -1

func step(dt: float, player_mw: Vector2, time: float) -> bool:
	if Engine.get_process_frames() == _frame:
		return false                               # najwyżej jeden krok na klatkę
	_frame = Engine.get_process_frames()
	if paused or _vp.is_empty():
		_positions.clear()
		return false
	_remaining += dt
	var ticks := floorf(_remaining * 60.0)
	_remaining -= ticks / 60.0
	if ticks <= 0.0:
		return false                               # bez kroku – emitery z tej klatki czekają (jak mPositionCount)
	var cell := Vector2(floorf(player_mw.x / WORLD_SCALE), floorf(player_mw.y / WORLD_SCALE))
	var off := cell - _last_cell if _have_center else Vector2.ZERO
	_last_cell = cell
	_have_center = true
	center_mw = cell * WORLD_SCALE
	var half := SIZE * WORLD_SCALE / 2.0
	var pts: Array[Vector3] = []
	for p in _positions:
		var t := Vector3(p.x - center_mw.x + half, p.y - center_mw.y + half, 0.0) / WORLD_SCALE
		pts.append(Vector3(t.x, t.y, p.z))
	while pts.size() < MAX_POSITIONS:
		pts.append(Vector3.ZERO)
	var nxt := 1 - _cur
	var m := _mat[nxt]
	m.set_shader_parameter("positions", pts)
	m.set_shader_parameter("position_count", mini(_positions.size(), MAX_POSITIONS))
	m.set_shader_parameter("offset", off)
	m.set_shader_parameter("sim_time", time)
	_vp[nxt].render_target_update_mode = SubViewport.UPDATE_ONCE
	_cur = nxt
	_positions.clear()
	steps += 1
	return true

## Aktor emituje kręgi (RippleSimulation::update): w wodzie i nie całkiem zanurzony albo chodzi po wodzie.
static func actor_emits(feet_y: float, height: float, swim_scale: float, water_y: float, on_water: bool) -> bool:
	if on_water:
		return true
	if water_y <= -1e20:
		return false
	var under := feet_y < water_y                               # World::isUnderwater (heightRatio 0)
	var submerged := feet_y + height / maxf(swim_scale, 0.01) < water_y   # isSubmerged: 1 / fSwimHeightScale
	return under and not submerged
