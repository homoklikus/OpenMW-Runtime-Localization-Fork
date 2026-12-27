extends CompositorEffect
## Etap 11B, blok D: post-processing OpenMW (pliki .omwfx, MWRender::PostProcessor, PingPongCanvas i components/fx)
## na kompozytorze Godota – openmw.postprocessing (Lua) i łańcuch technik.
##
## Przebiegi pikselowe jak w OpenMW: shader wierzchołków (własny albo s_DefaultVertex) i fragmentów rysują trójkąt
## pełnoekranowy (−1,−1), (−1,3), (3,−1) w potoku rastrowym RenderingDevice, z mieszaniem przebiegu
## (blend=(równanie, źródło, cel)). Nagłówek przebiegu jak Fx::Pass::getPassHeader (OMW_*, omw_Get*, światła
## przebiegu, normalne, adaptacja oka HDR). Obrazy w układzie pamięci GL (wiersz 0 = dół obrazu – ten sam układ
## w pamięci daje w Vulkanie to samo mapowanie NDC → wiersz, bez odwracania w shaderach), w przestrzeni
## wyświetlanej jak bufor OpenMW (RGBA8). Bufory wymiany (3 × RGBA8, logika PingPongCanvas::drawImplementation),
## render targety z formatem, filtrami, zawijaniem, mipmapami i kolorem czyszczenia (Fx::Types::RenderTarget),
## samplery 1D/2D/3D z VFS. Głębia: bufor Godota (odwrócone Z, 0..1) z macierzą rzutowania z tą samą korektą
## (OMW_REVERSE_Z = 1), widok i rzutowanie w jednostkach MW (omw_GetWorldPosFromUV – współrzędne świata MW).
##
## Bloki compute: OpenMW 0.51 parsuje je, ale PingPongCanvas rysuje przebieg geometrią z programem obliczeniowym
## (brak glDispatchCompute – wynik nieokreślony), więc technika z blokiem compute nie jest wczytywana (błąd).

const RenderThread := preload("res://scripts/mw/mw_render_thread.gd")
const MWGamma := preload("res://scripts/mw/mw_gamma.gd")

class Technique:
	extends RefCounted
	var name := ""                 # nazwa pliku bez rozszerzenia (Fx::Technique::getName)
	var file := ""                 # ścieżka VFS
	var description := ""
	var author := ""
	var version := ""
	var passes: Array = []         # [{name, vertex, fragment, target, rts, blend}] w kolejności technique.passes
	var pass_order: Array = []
	var uniforms := {}             # nazwa → {type, value, default, size, static}
	var uniform_order: Array = []
	var targets := {}              # nazwa → {width_ratio, height_ratio, width, height, format, min_filter, …}
	var samplers := {}             # nazwa → {source, dims, min_filter, mag_filter, wrap_s/t/r, image|volume}
	var shared := ""
	var flags := 0
	var dynamic := false
	var hidden := false
	var glsl_version := 330        # mGLSLVersion: 330 (UBO) albo więcej z glsl_version
	var hdr := false
	var normals := false
	var lights := false
	var error := ""
	var valid := false
	var debug := false             # ShaderManager::Mode::Debug (otwarty panel F2): uniformy statyczne też w bloku – zmiana bez kompilacji
	func constant(u: Dictionary) -> bool:
		return bool(u.static) and not debug
	# zasoby RD (wątek renderowania)
	var shaders: Array = []        # RID shadera (wierzchołki + fragmenty) na przebieg
	var pipelines: Array = []      # na przebieg: {format framebuffera → RID potoku}
	var ubo := RID()
	var ubo_dirty := true
	var ubo_data := PackedByteArray()   # zawartość bloku do wysłania (wątek renderowania)
	var compiled := false
	var target_tex := {}           # nazwa → {tex, view (próbkowanie), fb, size, mips, fmt, mip_views, mip_fbs}
	var sampler_tex := {}          # nazwa → RID
	var samplers_rd := {}          # nazwa targetu/samplera → RID próbnika
	var targets_dirty := true      # setDirtyAttachments: czyszczenie targetów przy pierwszym użyciu w łańcuchu

	func to_string_lua() -> String:
		return "Shader(%s, %s)" % [name, file]

const FLAG_DISABLE_INTERIORS := 1
const FLAG_DISABLE_EXTERIORS := 2
const FLAG_DISABLE_UNDERWATER := 4
const FLAG_DISABLE_ABOVEWATER := 8
const FLAG_DISABLE_SUNGLARE := 16
const FLAG_HIDDEN := 32
const FLAG_NAMES := {"disable_interiors": FLAG_DISABLE_INTERIORS, "disable_exteriors": FLAG_DISABLE_EXTERIORS,
	"disable_underwater": FLAG_DISABLE_UNDERWATER, "disable_abovewater": FLAG_DISABLE_ABOVEWATER,
	"disable_sunglare": FLAG_DISABLE_SUNGLARE, "hidden": FLAG_HIDDEN}

const UNIFORM_TYPES := {"uniform_float": "float", "uniform_int": "int", "uniform_bool": "bool",
	"uniform_vec2": "vec2", "uniform_vec3": "vec3", "uniform_vec4": "vec4"}

const API_REVISION := 5                     # OPENMW_POSTPROCESSING_API_REVISION (OpenMW 0.51)
const MAX_PP_LIGHTS := 40                   # SceneUtil::PPLightBuffer::sMaxPPLights
const AUTO_EXPOSURE_SPEED := 0.9            # [Post Processing] auto exposure speed (domyślnie)

# parseconstants.hpp → RenderingDevice
const INTERNAL_FORMATS := {
	"red": [RenderingDevice.DATA_FORMAT_R8_UNORM, false], "r16f": [RenderingDevice.DATA_FORMAT_R16_SFLOAT, false],
	"r32f": [RenderingDevice.DATA_FORMAT_R32_SFLOAT, false], "rg": [RenderingDevice.DATA_FORMAT_R8G8_UNORM, false],
	"rg16f": [RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, false], "rg32f": [RenderingDevice.DATA_FORMAT_R32G32_SFLOAT, false],
	# GL_RGB*: przechowywane z kanałem alfa, próbkowane z alfa = 1 (widok z przestawieniem kanałów)
	"rgb": [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, true], "rgb16f": [RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, true],
	"rgb32f": [RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT, true], "rgba": [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, false],
	"rgba16f": [RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, false], "rgba32f": [RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT, false]}
const DEPTH_FORMATS := ["depth_component16", "depth_component24", "depth_component32", "depth_component32f"]
const FILTERS := {"linear": [RenderingDevice.SAMPLER_FILTER_LINEAR, -1], "nearest": [RenderingDevice.SAMPLER_FILTER_NEAREST, -1],
	"linear_mipmap_linear": [RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_FILTER_LINEAR],
	"linear_mipmap_nearest": [RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_FILTER_NEAREST],
	"nearest_mipmap_linear": [RenderingDevice.SAMPLER_FILTER_NEAREST, RenderingDevice.SAMPLER_FILTER_LINEAR],
	"nearest_mipmap_nearest": [RenderingDevice.SAMPLER_FILTER_NEAREST, RenderingDevice.SAMPLER_FILTER_NEAREST]}
const WRAPS := {"clamp_to_edge": RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE,
	"clamp_to_border": RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_BORDER, "repeat": RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT,
	"mirror": RenderingDevice.SAMPLER_REPEAT_MODE_MIRRORED_REPEAT}
const BLEND_FACTORS := {"dst_alpha": RenderingDevice.BLEND_FACTOR_DST_ALPHA, "dst_color": RenderingDevice.BLEND_FACTOR_DST_COLOR,
	"one": RenderingDevice.BLEND_FACTOR_ONE, "one_minus_dst_alpha": RenderingDevice.BLEND_FACTOR_ONE_MINUS_DST_ALPHA,
	"one_minus_dst_color": RenderingDevice.BLEND_FACTOR_ONE_MINUS_DST_COLOR,
	"one_minus_src_alpha": RenderingDevice.BLEND_FACTOR_ONE_MINUS_SRC_ALPHA,
	"one_minus_src_color": RenderingDevice.BLEND_FACTOR_ONE_MINUS_SRC_COLOR, "src_alpha": RenderingDevice.BLEND_FACTOR_SRC_ALPHA,
	"src_alpha_saturate": RenderingDevice.BLEND_FACTOR_SRC_ALPHA_SATURATE, "src_color": RenderingDevice.BLEND_FACTOR_SRC_COLOR,
	"constant_color": RenderingDevice.BLEND_FACTOR_CONSTANT_COLOR,
	"one_minus_constant_color": RenderingDevice.BLEND_FACTOR_ONE_MINUS_CONSTANT_COLOR,
	"constant_alpha": RenderingDevice.BLEND_FACTOR_CONSTANT_ALPHA,
	"one_minus_constant_alpha": RenderingDevice.BLEND_FACTOR_ONE_MINUS_CONSTANT_ALPHA, "zero": RenderingDevice.BLEND_FACTOR_ZERO}
# równanie → [kolor, alfa] (ALPHA_MIN/MAX – tylko alfa, kolor dodawany)
const BLEND_EQUATIONS := {"add": [RenderingDevice.BLEND_OP_ADD, RenderingDevice.BLEND_OP_ADD], "subtract": [RenderingDevice.BLEND_OP_SUBTRACT, RenderingDevice.BLEND_OP_SUBTRACT],
	"reverse_subtract": [RenderingDevice.BLEND_OP_REVERSE_SUBTRACT, RenderingDevice.BLEND_OP_REVERSE_SUBTRACT],
	"rgba_min": [RenderingDevice.BLEND_OP_MINIMUM, RenderingDevice.BLEND_OP_MINIMUM], "rgba_max": [RenderingDevice.BLEND_OP_MAXIMUM, RenderingDevice.BLEND_OP_MAXIMUM],
	"alpha_min": [RenderingDevice.BLEND_OP_ADD, RenderingDevice.BLEND_OP_MINIMUM], "alpha_max": [RenderingDevice.BLEND_OP_ADD, RenderingDevice.BLEND_OP_MAXIMUM]}
# PingPongCanvas: buffers[i] – dwa pozostałe bufory po buforze i
const BUFFERS := [[1, 2], [0, 2], [0, 1]]

var chain: Array = []              # włączone techniki (kolejność łańcucha)
var frame := {}                    # parametry klatki (MWPostprocessing – wątek główny)
var lights_data := PackedFloat32Array()   # omw_PointLights (MWPostprocessing – pass_lights)
var lights_count := 0
# Kopia dla wątku rysowania (_apply, kolejką serwera renderowania): _render_callback używa tylko tych pól
var _rt_chain: Array = []
var _rt_frame := {}
var _rt_lights := PackedFloat32Array()
var _rt_lights_count := 0
var _chain_dirty := false          # łańcuch ustawiony od nowa – targety do wyczyszczenia (setDirtyAttachments)
var frames_rendered := 0           # liczba klatek z wykonanym łańcuchem (testy)
var last_error := ""

var _rd: RenderingDevice
var _sampler := RID()              # liniowy, krawędź (wejścia przebiegu – jak tekstury sceny OpenMW)
var _sampler_nearest := RID()
var _copy_shader := RID()
var _copy_pipeline := RID()
var _out_shader := RID()
var _out_pipeline := RID()
var _lum_shader := RID()
var _lum_pipeline := RID()
var _lumres_shader := RID()
var _lumres_pipeline := RID()
var _mip_shader := RID()           # przebieg rastrowy: poziom mipmapy z poprzedniego (glGenerateMipmap)
var _mip_pipelines := {}
var _vformat := -1
var _vbuffer := RID()
var _varray := RID()
var _tex := {}                     # scene, depth, normals, distortion, fbo0..2, dest – RID
var _fb := {}                      # framebuffery fbo0..2, dest
var _tex_size := Vector2i.ZERO
var _lum := {}                     # luminancja: mip (tekstura), size, levels, cur/prev (1×1), blank
var _omw_ubo := RID()
var _lights_ubo := RID()
var _frame_parity := 0

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_init_rd)

# =============================================================================================================
# Parser .omwfx (components/fx/technique.cpp – składnia bloków)
# =============================================================================================================

static func _strip_comments(src: String) -> String:
	var out := ""
	var i := 0
	var n := src.length()
	var in_str := false
	while i < n:
		var c := src[i]
		if in_str:
			out += c
			if c == "\"":
				in_str = false
			i += 1
			continue
		if c == "\"":
			in_str = true
			out += c
			i += 1
		elif c == "/" and i + 1 < n and src[i + 1] == "/":
			while i < n and src[i] != "\n":
				i += 1
		elif c == "/" and i + 1 < n and src[i + 1] == "*":
			i += 2
			while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"):
				i += 1
			i += 2
		else:
			out += c
			i += 1
	return out

## Bloki najwyższego poziomu: [{kind, name, args, body}] albo błąd (String).
static func _blocks(src: String) -> Variant:
	var s := _strip_comments(src)
	var out := []
	var i := 0
	var n := s.length()
	var re_head := RegEx.create_from_string("\\G\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*([A-Za-z_][A-Za-z0-9_]*)?\\s*(\\(([^)]*(\\([^)]*\\)[^)]*)*)\\))?\\s*\\{")
	while i < n:
		while i < n and s[i] in [" ", "\t", "\n", "\r", ";"]:
			i += 1
		if i >= n:
			break
		var m := re_head.search(s, i)
		if m == null or m.get_start() != i:
			return "Unexpected token near: %s" % s.substr(i, 40).strip_edges()
		var depth := 1
		var j := m.get_end()
		var body_start := j
		while j < n and depth > 0:
			if s[j] == "{":
				depth += 1
			elif s[j] == "}":
				depth -= 1
			j += 1
		if depth != 0:
			return "Unterminated block '%s'" % m.get_string(1)
		out.append({"kind": m.get_string(1), "name": m.get_string(2), "args": m.get_string(4),
			"body": s.substr(body_start, j - 1 - body_start)})
		i = j
	return out

## Pola bloku „klucz = wartość;” (bez kodu).
static func _fields(body: String) -> Dictionary:
	var out := {}
	for stmt in body.split(";"):
		var t := String(stmt).strip_edges()
		if t.is_empty():
			continue
		var eq := t.find("=")
		if eq < 0:
			continue
		out[t.substr(0, eq).strip_edges().to_lower()] = t.substr(eq + 1).strip_edges()
	return out

static func _str(v: String) -> String:
	v = v.strip_edges()
	if v.begins_with("\"") and v.ends_with("\"") and v.length() >= 2:
		return v.substr(1, v.length() - 2)
	return v

static func _value(type: String, v: String) -> Variant:
	v = v.strip_edges()
	match type:
		"bool":
			return v.to_lower() == "true"
		"int":
			return int(v)
		"float":
			return float(v)
	var inner := v
	var p := v.find("(")
	if p >= 0 and v.ends_with(")"):
		inner = v.substr(p + 1, v.length() - p - 2)
	var parts := inner.split(",", false)
	var f := []
	for x in parts:
		f.append(float(String(x).strip_edges()))
	var nn: int = {"vec2": 2, "vec3": 3, "vec4": 4}.get(type, 1)
	while f.size() < nn:
		f.append(f[0] if f.size() == 1 else 0.0)
	return f.slice(0, nn)

## widget_type = choice("Nazwa" = wartość, …) → [[nazwa, wartość]]; błąd – napis (Technique::parseWidgetType).
static func _choices(type: String, v: String) -> Variant:
	if v.is_empty():
		return []
	var p := v.find("(")
	if p < 0 or v.substr(0, p).strip_edges() != "choice":
		return "unrecognized widget type '%s'" % v.substr(0, maxi(p, 0)).strip_edges()
	var out := []
	var re := RegEx.create_from_string("\"([^\"]*)\"\\s*=\\s*([A-Za-z0-9_]*\\([^)]*\\)|[^,)]+)")
	for m in re.search_all(v.substr(p + 1)):
		out.append([m.get_string(1), _value(type, m.get_string(2))])
	return out

## Argumenty nagłówka bloku „(target=x, rt1=y, blend=(add, one, one))” → [[klucz, wartość]].
static func _header_args(args: String) -> Array:
	var out := []
	var depth := 0
	var cur := ""
	for ch in args:
		if ch == "(":
			depth += 1
		elif ch == ")":
			depth -= 1
		if ch == "," and depth == 0:
			out.append(cur)
			cur = ""
		else:
			cur += ch
	if not cur.strip_edges().is_empty():
		out.append(cur)
	var kv := []
	for a in out:
		var e := String(a).find("=")
		if e < 0:
			kv.append([String(a).strip_edges(), ""])
		else:
			kv.append([String(a).substr(0, e).strip_edges().to_lower(), String(a).substr(e + 1).strip_edges()])
	return kv

static func _pass_entry(t: Technique, name: String) -> Dictionary:
	for p in t.passes:
		if p.name == name:
			return p
	var p := {"name": name, "vertex": "", "fragment": "", "compute": "", "target": "", "rts": [], "blend": null}
	t.passes.append(p)
	return p

## Technika z tekstu .omwfx (Fx::Technique::compile – część składniowa).
static func parse(name: String, file: String, src: String) -> Technique:
	var t := Technique.new()
	t.name = name
	t.file = file
	var blocks = _blocks(src)
	if blocks is String:
		t.error = blocks
		return t
	var have_technique := false
	for b in blocks:
		var kind := String(b.kind)
		if UNIFORM_TYPES.has(kind):
			var ty: String = UNIFORM_TYPES[kind]
			if t.uniforms.has(b.name) or t.samplers.has(b.name):
				t.error = "redeclaration of uniform '%s'" % b.name
				return t
			var f := _fields(b.body)
			var size := int(f.get("size", "0"))
			if ty == "bool" and f.has("size"):
				t.error = "bool arrays currently unsupported"
				return t
			if size <= 1:
				size = 0
			var dv: Variant = _value(ty, String(f.get("default", "0" if ty != "bool" else "false")))
			var val: Variant = dv
			if size > 0:
				val = []
				for k in size:
					val.append(dv)
			var choices: Variant = _choices(ty, String(f.get("widget_type", "")))
			if choices is String:
				t.error = choices
				return t
			t.uniforms[b.name] = {"type": ty, "default": dv, "value": val, "size": size,
				"static": size == 0 and String(f.get("static", "true")).to_lower() != "false",
				# panel F2 (Fx::Types::UniformBase): zakres, krok, opis i lista wyboru
				"min": _value(ty, String(f.min)) if f.has("min") else null, "max": _value(ty, String(f.max)) if f.has("max") else null,
				"step": float(f.get("step", "1.0")), "header": _str(String(f.get("header", ""))),
				"display_name": _str(String(f.get("display_name", ""))), "description": _str(String(f.get("description", ""))),
				"choices": choices}
			t.uniform_order.append(b.name)
		elif kind == "render_target":
			if t.targets.has(b.name):
				t.error = "redeclaration of render target '%s'" % b.name
				return t
			var f := _fields(b.body)
			var fmt := String(f.get("internal_format", "rgb")).to_lower()
			if fmt in DEPTH_FORMATS:
				t.error = "Render target '%s': depth format '%s' cannot be a color attachment" % [b.name, fmt]
				return t
			if not INTERNAL_FORMATS.has(fmt):
				t.error = "unrecognized internal format '%s'" % fmt
				return t
			var cc: Array = _value("vec4", String(f.get("clear_color", "vec4(0.0, 0.0, 0.0, 1.0)")))
			t.targets[b.name] = {"width_ratio": float(f["width_ratio"]) if f.has("width_ratio") else -1.0,
				"height_ratio": float(f["height_ratio"]) if f.has("height_ratio") else -1.0,
				"width": int(f.get("width", "0")), "height": int(f.get("height", "0")), "format": fmt,
				"min_filter": String(f.get("min_filter", "linear_mipmap_linear")).to_lower(),
				"mag_filter": String(f.get("mag_filter", "linear")).to_lower(),
				"wrap_s": String(f.get("wrap_s", "clamp_to_edge")).to_lower(),
				"wrap_t": String(f.get("wrap_t", "clamp_to_edge")).to_lower(),
				"mipmaps": String(f.get("mipmaps", "false")).to_lower() == "true",
				"clear_color": Color(cc[0], cc[1], cc[2], cc[3])}
			for k in ["min_filter", "mag_filter"]:
				if not FILTERS.has(t.targets[b.name][k]):
					t.error = "unrecognized filter mode '%s'" % t.targets[b.name][k]
					return t
			for k in ["wrap_s", "wrap_t"]:
				if not WRAPS.has(t.targets[b.name][k]):
					t.error = "unrecognized wrap mode '%s'" % t.targets[b.name][k]
					return t
		elif kind in ["sampler_1d", "sampler_2d", "sampler_3d"]:
			if t.uniforms.has(b.name) or t.samplers.has(b.name):
				t.error = "redeclaration of uniform '%s'" % b.name
				return t
			var f := _fields(b.body)
			if not f.has("source"):
				t.error = "%s '%s' requires a filename" % [kind, b.name]
				return t
			var s := {"source": _str(String(f.source)), "dims": int(kind.substr(8, 1)),
				"min_filter": String(f.get("min_filter", "linear_mipmap_linear")).to_lower(),
				"mag_filter": String(f.get("mag_filter", "linear")).to_lower(),
				"wrap_s": String(f.get("wrap_s", "clamp_to_edge")).to_lower(),
				"wrap_t": String(f.get("wrap_t", "clamp_to_edge")).to_lower(),
				"wrap_r": String(f.get("wrap_r", "clamp_to_edge")).to_lower()}
			if int(s.dims) == 1:
				s.min_filter = "linear_mipmap_linear"           # sampler_1d: bez min/mag_filter (domyślne)
				s.mag_filter = "linear"
			for k in ["min_filter", "mag_filter"]:
				if not FILTERS.has(s[k]):
					t.error = "unrecognized filter mode '%s'" % s[k]
					return t
			for k in ["wrap_s", "wrap_t", "wrap_r"]:
				if not WRAPS.has(s[k]):
					t.error = "unrecognized wrap mode '%s'" % s[k]
					return t
			t.samplers[b.name] = s
		elif kind == "shared":
			if not t.shared.is_empty():
				t.error = "repeated 'shared' block, only one allowed per technique file"
				return t
			t.shared = b.body + "\n"
		elif kind in ["vertex", "fragment", "compute"]:
			var p := _pass_entry(t, String(b.name))
			if kind == "compute":
				if not String(p.fragment).is_empty():
					t.error = "'fragment' block already defined. Usage is ambiguous."
				elif not String(p.vertex).is_empty():
					t.error = "'vertex' block already defined. Usage is ambiguous."
				else:
					t.error = "Pass '%s': compute passes are not dispatched by OpenMW 0.51 (PingPongCanvas draws geometry) – unsupported" % b.name
				return t
			if not String(p[kind]).is_empty():
				t.error = "duplicate %s shader for block '%s'" % [kind, b.name]
				return t
			p[kind] = String(b.body)
			for kv in _header_args(String(b.args)):
				match String(kv[0]):
					"target":
						p.target = String(kv[1])
					"rt1", "rt2", "rt3":
						p.rts.append(String(kv[1]))
					"blend":
						var inner := String(kv[1]).strip_edges().trim_prefix("(").trim_suffix(")")
						var parts := inner.split(",")
						if parts.size() != 3:
							t.error = "malformed block header"
							return t
						var eq := String(parts[0]).strip_edges().to_lower()
						var sf := String(parts[1]).strip_edges().to_lower()
						var df := String(parts[2]).strip_edges().to_lower()
						if not BLEND_EQUATIONS.has(eq):
							t.error = "unrecognized blend equation '%s'" % eq
							return t
						if not BLEND_FACTORS.has(sf) or not BLEND_FACTORS.has(df):
							t.error = "unrecognized blend function '%s'" % (sf if not BLEND_FACTORS.has(sf) else df)
							return t
						p.blend = [eq, sf, df]
					"":
						pass
					_:
						t.error = "unrecognized key '%s' in block header" % kv[0]
						return t
		elif kind == "technique":
			if have_technique:
				t.error = "exactly one 'technique' block can appear per file"
				return t
			have_technique = true
			var f := _fields(b.body)
			t.description = _str(String(f.get("description", "")))
			t.author = _str(String(f.get("author", "")))
			t.version = _str(String(f.get("version", "")))
			t.dynamic = String(f.get("dynamic", "false")).to_lower() == "true"
			t.hdr = String(f.get("hdr", "false")).to_lower() == "true"
			t.normals = String(f.get("pass_normals", "false")).to_lower() == "true"
			t.lights = String(f.get("pass_lights", "false")).to_lower() == "true"
			if f.has("glsl_version"):
				t.glsl_version = maxi(t.glsl_version, int(f.glsl_version))
			for fl in String(f.get("flags", "")).split(",", false):
				for fl2 in String(fl).split("|", false):
					var key := String(fl2).strip_edges().to_lower()
					if not FLAG_NAMES.has(key):
						t.error = "unrecognized flag '%s'" % key
						return t
					t.flags |= int(FLAG_NAMES[key])
			t.hidden = (t.flags & FLAG_HIDDEN) != 0
			for p in String(f.get("passes", "")).split(",", false):
				t.pass_order.append(String(p).strip_edges())
		else:
			t.error = "Unknown block '%s'" % kind
			return t
	if not have_technique:
		t.error = "Missing technique block"
		return t
	if t.pass_order.is_empty():
		t.error = "pass list in 'technique' block cannot be empty."
		return t
	var ordered := []
	for pn in t.pass_order:
		var found = null
		for p in t.passes:
			if p.name == pn:
				found = p
		if found == null or String(found.fragment).is_empty():
			t.error = "pass '%s' was found in the pass list, but there was no matching 'fragment' or 'compute' block" % pn
			return t
		if String(found.target) != "" and not t.targets.has(String(found.target)):
			t.error = "Render target '%s' is not defined" % found.target
			return t
		for rt in found.rts:
			if not t.targets.has(String(rt)):
				t.error = "Render target '%s' is not defined" % rt
				return t
		ordered.append(found)
	t.passes = ordered
	t.valid = true
	return t

# =============================================================================================================
# GLSL przebiegu (Fx::Pass::getPassHeader + kod użytkownika) – shadery wierzchołków i fragmentów Vulkan GLSL 450
# =============================================================================================================

const OMW_STRUCT := """
layout(set = 0, binding = 6, std140) uniform _omw_data {
	mat4 projectionMatrix;
	mat4 invProjectionMatrix;
	mat4 viewMatrix;
	mat4 prevViewMatrix;
	mat4 invViewMatrix;
	vec4 eyePos;
	vec4 eyeVec;
	vec4 fogColor;
	vec4 ambientColor;
	vec4 skyColor;
	vec4 sunColor;
	vec4 sunPos;
	vec4 sunVec;
	vec2 resolution;
	vec2 rcpResolution;
	float fogNear;
	float fogFar;
	float near;
	float far;
	float fov;
	float gameHour;
	float sunVis;
	float waterHeight;
	bool isWaterEnabled;
	float simulationTime;
	float deltaSimulationTime;
	int frameNumber;
	float windSpeed;
	float weatherTransition;
	int weatherID;
	int nextWeatherID;
	bool isUnderwater;
	bool isInterior;
} omw;
"""

## Funkcje nagłówka przebiegu (pass.cpp, bez multiview) – po deklaracjach samplerów i bloku omw.
const OMW_FUNCS := """
int omw_GetPointLightCount() { return omw_PointLightsCount; }
vec3 omw_GetPointLightWorldPos(int index) { return omw_PointLights[(index * 3)].xyz; }
vec3 omw_GetPointLightDiffuse(int index) { return omw_PointLights[(index * 3) + 1].xyz; }
vec3 omw_GetPointLightAttenuation(int index) { return omw_PointLights[(index * 3) + 2].xyz; }
float omw_GetPointLightRadius(int index) { return omw_PointLights[(index * 3) + 2].w; }
mat4 omw_ProjectionMatrix() { return omw.projectionMatrix; }
mat4 omw_InvProjectionMatrix() { return omw.invProjectionMatrix; }
float omw_GetDepth(vec2 uv)
{
	float depth = omw_Texture2D(omw_SamplerDepth, uv).r;
#if OMW_REVERSE_Z
	return 1.0 - depth;
#else
	return depth;
#endif
}
vec4 omw_GetDistortion(vec2 uv) { return omw_Texture2D(omw_SamplerDistortion, uv); }
vec4 omw_GetLastShader(vec2 uv) { return omw_Texture2D(omw_SamplerLastShader, uv); }
vec4 omw_GetLastPass(vec2 uv) { return omw_Texture2D(omw_SamplerLastPass, uv); }
vec3 omw_GetNormals(vec2 uv) { return omw_Texture2D(omw_SamplerNormals, uv).rgb * 2.0 - 1.0; }
vec3 omw_GetNormalsWorldSpace(vec2 uv) { return (vec4(omw_GetNormals(uv), 0.0) * omw.viewMatrix).rgb; }
vec3 omw_GetWorldPosFromUV(vec2 uv)
{
	float depth = omw_GetDepth(uv);
#if (OMW_REVERSE_Z == 1)
	float flippedDepth = 1.0 - depth;
#else
	float flippedDepth = depth * 2.0 - 1.0;
#endif
	vec4 clip_space = vec4(uv * 2.0 - 1.0, flippedDepth, 1.0);
	vec4 world_space = omw.invViewMatrix * (omw.invProjectionMatrix * clip_space);
	return world_space.xyz / world_space.w;
}
float omw_GetLinearDepth(vec2 uv)
{
#if (OMW_REVERSE_Z == 1)
	float depth = omw_GetDepth(uv);
	float dist = omw.near * omw.far / (omw.far + depth * (omw.near - omw.far));
#else
	float depth = omw_GetDepth(uv) * 2.0 - 1.0;
	float dist = 2.0 * omw.near * omw.far / (omw.far + omw.near - depth * (omw.far - omw.near));
#endif
	return dist;
}
float omw_EstimateFogCoverageFromUV(vec2 uv)
{
#if OMW_RADIAL_FOG
	vec3 uvPos = omw_GetWorldPosFromUV(uv);
	float dist = length(uvPos - omw.eyePos.xyz);
#else
	float dist = omw_GetLinearDepth(uv);
#endif
#if OMW_EXPONENTIAL_FOG
	float fogValue = 1.0 - exp(-2.0 * max(0.0, dist - omw.fogNear/2.0) / (omw.fogFar - omw.fogNear/2.0));
#else
	float fogValue = clamp((dist - omw.fogNear) / (omw.fogFar - omw.fogNear), 0.0, 1.0);
#endif
	return fogValue;
}
float omw_GetEyeAdaptation()
{
#if OMW_HDR
	return omw_Texture2D(omw_EyeAdaptation, vec2(0.5, 0.5)).r;
#else
	return 1.0;
#endif
}
"""

## Rozmiar (w lokalizacjach) typu zmiennej przekazywanej między etapami.
static func _loc_size(ty: String, arr: int) -> int:
	var n := 1
	if ty.begins_with("mat") or ty.begins_with("dmat"):
		n = int(ty.right(1)) if ty.right(1).is_valid_int() else 4
	return n * maxi(arr, 1)

## Deklaracje omw_In / omw_Out / varying / in / out na poziomie globalnym – kwalifikatory layout(location)
## wymagane przez Vulkan GLSL; zmienne między etapami – wspólna mapa nazw → lokalizacji.
static func _locate_io(code: String, stage: String, locs: Dictionary, state: Dictionary, legacy := false) -> String:
	var re := RegEx.create_from_string("(?m)^([ \\t]*)((?:(?:flat|noperspective|smooth|centroid)\\s+)*)(omw_In|omw_Out|varying|in|out)\\s+(?:(?:lowp|mediump|highp)\\s+)?(\\w+)\\s+(\\w+)\\s*(\\[\\s*(\\d+)\\s*\\])?\\s*;")
	var out := ""
	var pos := 0
	for m in re.search_all(code):
		out += code.substr(pos, m.get_start() - pos)
		pos = m.get_end()
		var q := m.get_string(3)
		var ty := m.get_string(4)
		var nm := m.get_string(5)
		var arr := int(m.get_string(7)) if m.get_string(7) != "" else 0
		var dir := ""
		if legacy and q in ["omw_In", "omw_Out"]:
			q = "varying"                                  # GLSL 1.20: omw_In/omw_Out = varying
		if q == "omw_In" or q == "in":
			dir = "in"
		elif q == "omw_Out" or q == "out":
			dir = "out"
		else:
			dir = "out" if stage == "vertex" else "in"          # varying
		var loc := 0
		if stage == "vertex" and dir == "in":
			if nm in ["omw_Vertex", "_omw_Vertex"]:
				loc = 0
				state["vertex_declared"] = true
			else:
				loc = int(state.get("next_attr", 1))
				state["next_attr"] = loc + _loc_size(ty, arr)
		elif stage == "fragment" and dir == "out":
			loc = 0
			state["frag_out"] = nm
		else:
			if not locs.has(nm):
				locs[nm] = int(locs.get("__next", 0))
				locs["__next"] = int(locs[nm]) + _loc_size(ty, arr)
			loc = int(locs[nm])
		out += "%slayout(location = %d) %s%s %s %s%s;" % [m.get_string(1), loc, m.get_string(2), dir, ty, nm,
			("[%d]" % arr) if arr > 0 else ""]
	out += code.substr(pos)
	return out

## Deklaracje uniformów użytkownika (Types::UniformBase::getGLSL): statyczne – stałe, pozostałe – blok std140.
static func _uniform_glsl(t: Technique) -> String:
	var consts := ""
	var block := ""
	for n in t.uniform_order:
		var u: Dictionary = t.uniforms[n]
		var ty := String(u.type)
		if t.constant(u):
			consts += "const %s %s = %s;\n" % [ty, n, _glsl_literal(ty, u.value)]
		elif int(u.size) > 0:
			block += "\t%s %s[%d];\n" % [ty if ty != "bool" else "int", n, int(u.size)]
		else:
			block += "\t%s %s;\n" % [ty, n]
	var s := consts
	if not block.is_empty():
		s += "layout(set = 0, binding = 7, std140) uniform _omw_user {\n" + block + "};\n"
	return s

static func _glsl_literal(ty: String, v) -> String:
	match ty:
		"bool":
			return "true" if bool(v) else "false"
		"int":
			return str(int(v))
		"float":
			return _f(float(v))
	var a: Array = v
	return "%s(%s)" % [ty, ", ".join(a.map(func(x): return _f(float(x))))]

static func _f(x: float) -> String:
	var s := String.num(x, 9)
	return s if s.contains(".") or s.contains("e") else s + ".0"

## Bajty bloku _omw_user (std140): kolejność deklaracji, wyrównanie skalarów 4, vec2 8, vec3/vec4 16, tablice
## z krokiem 16 B.
static func _ubo_bytes(t: Technique) -> PackedByteArray:
	var out := PackedByteArray()
	for n in t.uniform_order:
		var u: Dictionary = t.uniforms[n]
		if t.constant(u):
			continue
		var ty := String(u.type)
		var arr := int(u.size) > 0
		var vals: Array = u.value if arr else [u.value]
		var align: int = 16 if arr else {"float": 4, "int": 4, "bool": 4, "vec2": 8, "vec3": 16, "vec4": 16}[ty]
		while out.size() % align != 0:
			out.append(0)
		for v in vals:
			var start := out.size()
			match ty:
				"float":
					out.resize(start + 4)
					out.encode_float(start, float(v))
				"int", "bool":
					out.resize(start + 4)
					out.encode_s32(start, int(v) if ty == "int" else (1 if bool(v) else 0))
				_:
					var a: Array = v
					out.resize(start + 4 * a.size())
					for k in a.size():
						out.encode_float(start + 4 * k, float(a[k]))
			if arr:
				while out.size() % 16 != 0:
					out.append(0)
	while out.size() % 16 != 0 or out.is_empty():
		out.append(0)
	return out

const S_DEFAULT_VERTEX := """
#if OMW_USE_BINDINGS
    omw_In vec2 omw_Vertex;
#endif
omw_Out vec2 omw_TexCoord;

void main()
{
    omw_Position = vec4(omw_Vertex.xy, 0.0, 1.0);
    omw_TexCoord = omw_Position.xy * 0.5 + 0.5;
}
"""

## Wspólna część nagłówka przebiegu (oba etapy).
static func _header(t: Technique, p: Dictionary, stage: String) -> String:
	var legacy := t.glsl_version < 330
	var s := "#version 450\n"
	s += "#define OMW_API_VERSION %d\n#define OMW_REVERSE_Z 1\n#define OMW_RADIAL_FOG 0\n#define OMW_EXPONENTIAL_FOG 0\n" % API_REVISION
	s += "#define OMW_HDR %d\n#define OMW_NORMALS %d\n#define OMW_USE_BINDINGS %d\n#define OMW_MULTIVIEW 0\n" % [
		1 if t.hdr else 0, 1 if t.normals else 0, 0 if legacy else 1]
	s += "#define omw_In %s\n#define omw_Out %s\n" % ["in" if stage == "fragment" else ("in" if not legacy else "out"), "out"]
	s += "#define omw_Position gl_Position\n#define omw_Texture1D texture\n#define omw_Texture2DArray texture\n"
	s += "#define omw_Texture2D texture\n#define omw_Texture3D texture\n"
	s += "#define omw_Vertex %s\n#define omw_FragColor _omw_FragColor\n" % ("gl_Vertex" if legacy else "_omw_Vertex")
	# GLSL 1.20 shaderów OpenMW (glsl_version < 330) – nazwy zgodne z Vulkan GLSL
	s += "#define texture1D texture\n#define texture2D texture\n#define texture3D texture\n#define gl_FragColor _omw_FragColor\n"
	# słowa zastrzeżone w GLSL 4.x, a dozwolone jako nazwy w GLSL 1.20/3.30
	s += "#define sample _omw_kw_sample\n#define patch _omw_kw_patch\n#define subroutine _omw_kw_subroutine\n"
	s += "layout(set = 0, binding = 0) uniform sampler2D omw_SamplerLastShader;\n"
	s += "layout(set = 0, binding = 1) uniform sampler2D omw_SamplerLastPass;\n"
	s += "layout(set = 0, binding = 2) uniform sampler2D omw_SamplerDepth;\n"
	s += "layout(set = 0, binding = 3) uniform sampler2D omw_SamplerNormals;\n"
	s += "layout(set = 0, binding = 4) uniform sampler2D omw_SamplerDistortion;\n"
	s += "layout(set = 0, binding = 5) uniform sampler2D omw_EyeAdaptation;\n"
	s += "layout(set = 0, binding = 8, std140) uniform _omw_lights { vec4 omw_PointLights[%d]; int omw_PointLightsCount; };\n" % (MAX_PP_LIGHTS * 3)
	s += OMW_STRUCT
	s += OMW_FUNCS
	var b := 9
	for rt in p.rts:
		s += "layout(set = 0, binding = %d) uniform sampler2D %s;\n" % [b, rt]
		b += 1
	for sn in t.samplers:
		var dims := int(t.samplers[sn].dims)
		s += "layout(set = 0, binding = %d) uniform sampler%dD %s;\n" % [b, dims, sn]
		b += 1
	s += _uniform_glsl(t)
	return s

## Kod etapu: nagłówek, wspólny kod, kod przebiegu z lokalizacjami wejść/wyjść.
static func glsl_stage(t: Technique, pi: int, stage: String, locs: Dictionary) -> String:
	var p: Dictionary = t.passes[pi]
	var code := String(p.vertex) if stage == "vertex" else String(p.fragment)
	if stage == "vertex" and code.strip_edges().is_empty():
		code = S_DEFAULT_VERTEX
	code = RegEx.create_from_string("(?m)^\\s*#version[^\\n]*").sub(code, "", true)
	var state := {}
	var legacy := t.glsl_version < 330
	var shared := _locate_io(t.shared, stage, locs, state, legacy)
	code = _locate_io(code, stage, locs, state, legacy)
	var s := _header(t, p, stage)
	if stage == "vertex":
		if t.glsl_version < 330:
			s += "layout(location = 0) in vec3 _omw_VertexIn;\n#define gl_Vertex vec4(_omw_VertexIn, 1.0)\n"
	elif not state.has("frag_out"):
		s += "layout(location = 0) out vec4 _omw_FragColor;\n"
	return s + shared + "\n" + code + "\n"

# =============================================================================================================
# Shadery pomocnicze portu (kopiowanie sceny, wyjście, luminancja, mipmapy)
# =============================================================================================================

## Scena Godota → obraz sceny OpenMW (układ GL, przestrzeń wyświetlana), głębia (odwrócone Z) i normalne widoku.
const COPY_SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform readonly image2D scene;
layout(rgba8, set = 0, binding = 1) uniform writeonly image2D outc;
layout(set = 0, binding = 2) uniform sampler2D depth_in;
layout(r32f, set = 0, binding = 3) uniform writeonly image2D outd;
layout(set = 0, binding = 4) uniform sampler2D normal_in;
layout(rgba8, set = 0, binding = 5) uniform writeonly image2D outn;
layout(push_constant, std430) uniform P { vec4 p; } pc;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(pc.p.xy);
	if (px.x >= sz.x || px.y >= sz.y) return;
	ivec2 src = ivec2(px.x, sz.y - 1 - px.y);       // układ GL: wiersz 0 na dole
	vec4 c = imageLoad(scene, src);
	if (pc.p.z < 0.5) c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	imageStore(outc, px, clamp(c, 0.0, 1.0));
	imageStore(outd, px, vec4(texelFetch(depth_in, src, 0).r));
	if (pc.p.w > 0.5) {
		// normal_roughness Godota: normalna widoku × 0,5 + 0,5 (jak tekstura normalnych OpenMW, GL_RGB)
		imageStore(outn, px, vec4(texelFetch(normal_in, src, 0).rgb, 1.0));
	}
}
"""

const OUT_SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform writeonly image2D scene;
layout(set = 0, binding = 1) uniform sampler2D result;
layout(push_constant, std430) uniform P { vec4 p; } pc;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(pc.p.xy);
	if (px.x >= sz.x || px.y >= sz.y) return;
	vec4 c = texelFetch(result, ivec2(px.x, sz.y - 1 - px.y), 0);
	if (pc.p.z < 0.5) c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(2.2));
	imageStore(scene, px, c);
}
"""

## LuminanceCalculator: luminance.frag (log2 luminancji w zakresie −9..4) do tekstury R16F (potęga dwójki / 2,
## min 64) z przeskalowaniem uv (scaling) jak fullscreen_tri.vert.
const LUM_SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D sceneTex;
layout(r16f, set = 0, binding = 1) uniform writeonly image2D outl;
layout(push_constant, std430) uniform P { vec4 p; } pc;
const float minLog = -9.0;
const float maxLog = 4.0;
const float invLogLumRange = 1.0 / (maxLog - minLog);
const float epsilon = 0.004;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(pc.p.xy);
	if (px.x >= sz.x || px.y >= sz.y) return;
	vec2 uv = (vec2(px) + 0.5) / vec2(sz) * pc.p.zw;
	float lum = dot(texture(sceneTex, uv).rgb, vec3(0.2126, 0.7152, 0.0722));
	lum = max(lum, epsilon);
	imageStore(outl, px, vec4(clamp((log2(lum) - minLog) * invLogLumRange, 0.0, 1.0)));
}
"""

## resolve.frag: adaptacja – poprzednia + (średnia − poprzednia) × (1 − exp(−dt × hdrExposureTime)).
const LUMRES_SHADER := """
#version 450
layout(local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D luminanceSceneTex;
layout(set = 0, binding = 1) uniform sampler2D prevLuminanceSceneTex;
layout(r16f, set = 0, binding = 2) uniform writeonly image2D outl;
layout(push_constant, std430) uniform P { vec4 p; } pc;
const float minLog = -9.0;
const float maxLog = 4.0;
const float logLumRange = (maxLog - minLog);
void main() {
	float prevLum = texture(prevLuminanceSceneTex, vec2(0.5, 0.5)).r;
	float currLum = textureLod(luminanceSceneTex, vec2(0.5, 0.5), pc.p.z).r;
	float avgLum = exp2((currLum * logLumRange) + minLog);
	if (pc.p.w > 0.5) prevLum = avgLum;               // mIsBlank: pierwsza klatka – bez narastania
	imageStore(outl, ivec2(0), vec4(prevLum + (avgLum - prevLum) * (1.0 - exp(-pc.p.x * pc.p.y))));
}
"""

## glGenerateMipmap: poziom n z poziomu n−1 (filtr liniowy przy połowie rozmiaru = średnia 2×2).
const MIP_VERTEX := """
#version 450
layout(location = 0) in vec3 v;
layout(location = 0) out vec2 uv;
void main() { gl_Position = vec4(v.xy, 0.0, 1.0); uv = v.xy * 0.5 + 0.5; }
"""
const MIP_FRAGMENT := """
#version 450
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 c;
layout(set = 0, binding = 0) uniform sampler2D prev;
void main() { c = texture(prev, uv); }
"""

func _compile_compute(src: String) -> Array:
	var s := RDShaderSource.new()
	s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	s.source_compute = src
	var spirv := _rd.shader_compile_spirv_from_source(s)
	if not spirv.compile_error_compute.is_empty():
		return [RID(), spirv.compile_error_compute]
	return [_rd.shader_create_from_spirv(spirv), ""]

func _compile_raster(vs: String, fs: String) -> Array:
	var s := RDShaderSource.new()
	s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	s.source_vertex = vs
	s.source_fragment = fs
	var spirv := _rd.shader_compile_spirv_from_source(s)
	if not spirv.compile_error_vertex.is_empty():
		return [RID(), "vertex: " + spirv.compile_error_vertex]
	if not spirv.compile_error_fragment.is_empty():
		return [RID(), "fragment: " + spirv.compile_error_fragment]
	var sh := _rd.shader_create_from_spirv(spirv)
	if not sh.is_valid():
		return [RID(), "shader creation failed"]
	return [sh, ""]

func _linear_sampler(filter: int) -> RID:
	var ss := RDSamplerState.new()
	ss.min_filter = filter
	ss.mag_filter = filter
	ss.mip_filter = filter
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	return _rd.sampler_create(ss)

## Łańcuch technik (reloadTechniques → setDirtyAttachments).
func set_chain(techs: Array) -> void:
	chain = techs
	_chain_dirty = true
	commit()

## Stan bieżącej klatki do wątku rysowania (razem z klatką, której dotyczy).
func commit() -> void:
	var ubos := []
	for t in chain:
		if t.ubo_dirty and t.compiled:
			ubos.append([t, _ubo_bytes(t)])
			t.ubo_dirty = false
	RenderingServer.call_on_render_thread(_apply.bind(chain.duplicate(), frame.duplicate(), lights_data, lights_count, ubos, _chain_dirty))
	_chain_dirty = false

func _apply(ch: Array, fr: Dictionary, lights: PackedFloat32Array, n: int, ubos: Array, dirty: bool) -> void:
	_rt_chain = ch
	_rt_frame = fr
	_rt_lights = lights
	_rt_lights_count = n
	for u in ubos:
		u[0].ubo_data = u[1]
	if dirty:
		for t in ch:
			t.targets_dirty = true

func _init_rd() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	_sampler = _linear_sampler(RenderingDevice.SAMPLER_FILTER_LINEAR)
	_sampler_nearest = _linear_sampler(RenderingDevice.SAMPLER_FILTER_NEAREST)
	for pair in [["_copy", COPY_SHADER], ["_out", OUT_SHADER], ["_lum", LUM_SHADER], ["_lumres", LUMRES_SHADER]]:
		var c := _compile_compute(pair[1])
		set(pair[0] + "_shader", c[0])
		if (c[0] as RID).is_valid():
			set(pair[0] + "_pipeline", _rd.compute_pipeline_create(c[0]))
		else:
			push_error("MWPostFX: %s – %s" % [pair[0], c[1]])
	var m := _compile_raster(MIP_VERTEX, MIP_FRAGMENT)
	_mip_shader = m[0]
	var va := RDVertexAttribute.new()
	va.location = 0
	va.format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
	va.stride = 12
	_vformat = _rd.vertex_format_create([va])
	# PingPongCanvas: trójkąt (−1,−1,0), (−1,3,0), (3,−1,0)
	var verts := PackedFloat32Array([-1, -1, 0, -1, 3, 0, 3, -1, 0]).to_byte_array()
	_vbuffer = _rd.vertex_buffer_create(verts.size(), verts)
	_varray = _rd.vertex_array_create(3, _vformat, [_vbuffer])
	_omw_ubo = _rd.uniform_buffer_create(544)      # fx::StateUpdater::UniformData (Std140)
	_lights_ubo = _rd.uniform_buffer_create(MAX_PP_LIGHTS * 3 * 16 + 16)

static func available() -> bool:
	return RenderingServer.get_rendering_device() != null and RenderingServer.get_current_rendering_method() != "gl_compatibility"

## Kompilacja przebiegów techniki (wątek renderowania; wywołanie synchroniczne z MWPostprocessing.load).
func compile_technique(t: Technique) -> void:
	RenderThread.run_sync(_compile_rt.bind(t))

func _compile_rt(t: Technique) -> void:
	if _rd == null or not t.valid:
		return
	if t.normals and RenderingServer.get_current_rendering_method() != "forward_plus":
		t.normals = false                              # mNormals = pass_normals && mSupportsNormals
	for i in t.passes.size():
		var locs := {}
		var vs := glsl_stage(t, i, "vertex", locs)
		var fs := glsl_stage(t, i, "fragment", locs)
		var r := _compile_raster(vs, fs)
		if not (r[0] as RID).is_valid():
			t.error = "Pass '%s': %s" % [t.passes[i].name, r[1]]
			t.valid = false
			for sh in t.shaders:
				_rd.free_rid(sh)
			t.shaders.clear()
			t.pipelines.clear()
			return
		t.shaders.append(r[0])
		t.pipelines.append({})
	t.ubo = _rd.uniform_buffer_create(_ubo_bytes(t).size())
	for sn in t.samplers:
		var s: Dictionary = t.samplers[sn]
		var tex := _sampler_texture(s)
		if not tex.is_valid():
			t.error = "Failed loading texture '%s'" % s.source
			t.valid = false
			return
		t.sampler_tex[sn] = tex
		t.samplers_rd[sn] = _sampler_from(s, int(s.dims) != 1)
	for tn in t.targets:
		t.samplers_rd[tn] = _sampler_from(t.targets[tn], bool(t.targets[tn].mipmaps))
	if t.normals:
		needs_normal_roughness = true
	t.compiled = true

## Próbnik wg filtrów i zawijania (osg::Texture): mipmapy tylko, gdy tekstura je ma.
func _sampler_from(spec: Dictionary, has_mips: bool) -> RID:
	var ss := RDSamplerState.new()
	var mn: Array = FILTERS[String(spec.min_filter)]
	ss.min_filter = mn[0]
	ss.mag_filter = FILTERS[String(spec.mag_filter)][0]
	ss.mip_filter = mn[1] if int(mn[1]) >= 0 else RenderingDevice.SAMPLER_FILTER_NEAREST
	if int(mn[1]) < 0 or not has_mips:
		ss.max_lod = 0.0                              # filtr bez mipmap – tylko poziom 0
	ss.repeat_u = WRAPS[String(spec.get("wrap_s", "clamp_to_edge"))]
	ss.repeat_v = WRAPS[String(spec.get("wrap_t", "clamp_to_edge"))]
	ss.repeat_w = WRAPS[String(spec.get("wrap_r", "clamp_to_edge"))]
	ss.border_color = RenderingDevice.SAMPLER_BORDER_COLOR_FLOAT_TRANSPARENT_BLACK   # osg: kolor brzegu (0,0,0,0)
	return _rd.sampler_create(ss)

## Tekstura samplera z VFS (obraz 1D/2D z mipmapami jak osg::Texture z filtrem mipmapowym, 3D – dane wolumenu DDS).
func _sampler_texture(s: Dictionary) -> RID:
	var dims := int(s.dims)
	var fmt := RDTextureFormat.new()
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	if dims == 3:
		var vol: Dictionary = s.get("volume", {})
		if vol.is_empty():
			return RID()
		fmt.texture_type = RenderingDevice.TEXTURE_TYPE_3D
		fmt.width = int(vol.w)
		fmt.height = int(vol.h)
		fmt.depth = int(vol.d)
		fmt.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
		return _rd.texture_create(fmt, RDTextureView.new(), [vol.data])
	var img: Image = s.get("image")
	if img == null:
		return RID()
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var hdr: bool = img.get_format() in [Image.FORMAT_RF, Image.FORMAT_RGF, Image.FORMAT_RGBF, Image.FORMAT_RGBAF,
		Image.FORMAT_RH, Image.FORMAT_RGH, Image.FORMAT_RGBH, Image.FORMAT_RGBAH]
	img.convert(Image.FORMAT_RGBAF if hdr else Image.FORMAT_RGBA8)
	var mips := String(s.min_filter).contains("mipmap")
	if dims == 1:
		if img.get_height() != 1:
			img.crop(img.get_width(), 1)
		mips = false
	if img.has_mipmaps():
		img.clear_mipmaps()
	# osg::Image z pliku ma wiersz 0 na dole (czytniki OSG odwracają obraz, DDS z opcją dds_flip) – układ GL
	if dims == 2:
		img.flip_y()
	if mips:
		img.generate_mipmaps()
	fmt.texture_type = RenderingDevice.TEXTURE_TYPE_1D if dims == 1 else RenderingDevice.TEXTURE_TYPE_2D
	fmt.width = img.get_width()
	fmt.height = 1 if dims == 1 else img.get_height()
	fmt.mipmaps = img.get_mipmap_count() + 1
	fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT if hdr else RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	return _rd.texture_create(fmt, RDTextureView.new(), [img.get_data()])

func free_technique(t: Technique) -> void:
	RenderThread.run_sync(_free_technique_rt.bind(t))

func _free_technique_rt(t: Technique) -> void:
	if _rd == null:
		return
	for pm in t.pipelines:
		for k in pm:
			if (pm[k] as RID).is_valid():
				_rd.free_rid(pm[k])
	for sh in t.shaders:
		if (sh as RID).is_valid():
			_rd.free_rid(sh)
	for tn in t.target_tex:
		_free_target(t.target_tex[tn])
	for sn in t.sampler_tex:
		_rd.free_rid(t.sampler_tex[sn])
	for k in t.samplers_rd:
		_rd.free_rid(t.samplers_rd[k])
	if t.ubo.is_valid():
		_rd.free_rid(t.ubo)
	t.shaders.clear()
	t.pipelines.clear()
	t.target_tex.clear()
	t.sampler_tex.clear()
	t.samplers_rd.clear()
	t.ubo = RID()
	t.compiled = false

func _free_target(e: Dictionary) -> void:
	for fb in e.get("mip_fbs", []):
		if (fb as RID).is_valid() and _rd.framebuffer_is_valid(fb):
			_rd.free_rid(fb)
	for v in e.get("mip_views", []):
		if (v as RID).is_valid():
			_rd.free_rid(v)
	if (e.view as RID).is_valid() and e.view != e.tex:
		_rd.free_rid(e.view)
	if (e.copy as RID).is_valid():
		_rd.free_rid(e.copy)
	_rd.free_rid(e.tex)                              # framebuffer zależny – zwalniany razem z teksturą

func _omw_bytes(size: Vector2i) -> PackedByteArray:
	var f := PackedFloat32Array()
	for key in ["projectionMatrix", "invProjectionMatrix", "viewMatrix", "prevViewMatrix", "invViewMatrix"]:
		var m: Array = _rt_frame.get(key, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])
		for x in m:
			f.append(float(x))
	# kolejność i typy jak Std140::UBO fx::StateUpdater::UniformData (OpenMW 0.51)
	for key in ["eyePos", "eyeVec", "fogColor", "ambientColor", "skyColor", "sunColor", "sunPos", "sunVec"]:
		var v: Array = _rt_frame.get(key, [0, 0, 0, 0])
		for k in 4:
			f.append(float(v[k]) if k < v.size() else 0.0)
	f.append_array([float(size.x), float(size.y), 1.0 / maxf(1.0, size.x), 1.0 / maxf(1.0, size.y)])
	for key in ["fogNear", "fogFar", "near", "far", "fov", "gameHour", "sunVis", "waterHeight"]:
		f.append(float(_rt_frame.get(key, 0.0)))
	var b := f.to_byte_array()
	var tail := PackedByteArray()
	tail.resize(48)
	tail.encode_u32(0, 1 if _rt_frame.get("isWaterEnabled", false) else 0)
	tail.encode_float(4, float(_rt_frame.get("simulationTime", 0.0)))
	tail.encode_float(8, float(_rt_frame.get("deltaSimulationTime", 0.0)))
	tail.encode_s32(12, int(_rt_frame.get("frameNumber", 0)))
	tail.encode_float(16, float(_rt_frame.get("windSpeed", 0.0)))
	tail.encode_float(20, float(_rt_frame.get("weatherTransition", 0.0)))
	tail.encode_s32(24, int(_rt_frame.get("weatherID", 0)))
	tail.encode_s32(28, int(_rt_frame.get("nextWeatherID", 0)))
	tail.encode_u32(32, 1 if _rt_frame.get("isUnderwater", false) else 0)
	tail.encode_u32(36, 1 if _rt_frame.get("isInterior", false) else 0)
	b.append_array(tail)
	b.resize(544)
	return b

# =============================================================================================================
# Zasoby klatki i wykonanie łańcucha (PingPongCanvas::drawImplementation)
# =============================================================================================================

func _texture(size: Vector2i, format: int, usage: int, mips := 1) -> RID:
	var fmt := RDTextureFormat.new()
	fmt.width = size.x
	fmt.height = size.y
	fmt.format = format
	fmt.mipmaps = mips
	fmt.usage_bits = usage
	return _rd.texture_create(fmt, RDTextureView.new())

const U_SAMPLE := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
const U_STORE := RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
const U_COLOR := RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT
const U_COPY := RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
const RGBA8 := RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM

func _ensure_textures(size: Vector2i) -> void:
	if _tex_size == size and not _tex.is_empty():
		return
	for k in _tex:
		_rd.free_rid(_tex[k])
	_tex.clear()
	_fb.clear()
	_tex["scene"] = _texture(size, RGBA8, U_SAMPLE | U_STORE | U_COPY)
	_tex["depth"] = _texture(size, RenderingDevice.DATA_FORMAT_R32_SFLOAT, U_SAMPLE | U_STORE)
	_tex["normals"] = _texture(size, RGBA8, U_SAMPLE | U_STORE | U_COPY)
	# DistortionCallback: tekstura zniekształceń czyszczona na (0, 0, 0, 1); port nie rysuje obiektów zniekształceń
	# (w danych Morrowinda ich nie ma) – pozostaje wyczyszczona
	var dsz := Vector2i(maxi(1, int(size.x * 0.25)), maxi(1, int(size.y * 0.25)))    # DistortionRatio
	_tex["distortion"] = _texture(dsz, RGBA8, U_SAMPLE | U_COPY)
	_rd.texture_clear(_tex.distortion, Color(0, 0, 0, 1), 0, 1, 0, 1)
	_rd.texture_clear(_tex.normals, Color(0.5, 0.5, 1.0, 1.0), 0, 1, 0, 1)
	for k in ["fbo0", "fbo1", "fbo2", "dest"]:
		_tex[k] = _texture(size, RGBA8, U_SAMPLE | U_COLOR | U_COPY)
		_fb[k] = _rd.framebuffer_create([_tex[k]])
		# PingPongCanvas: nowe bufory czyszczone na (0,5; 0,5; 0,5; 1)
		_rd.texture_clear(_tex[k], Color(0.5, 0.5, 0.5, 1.0), 0, 1, 0, 1)
	_tex_size = size
	_lum_dirty(size)
	for t in _rt_chain:
		t.targets_dirty = true

## LuminanceCalculator::dirty: tekstura max(64, nextPowerOfTwo(w) / 2) × max(64, nextPowerOfTwo(h) / 2).
func _lum_dirty(size: Vector2i) -> void:
	if _lum.has("mip"):
		for fb in _lum.mip_fbs:
			if (fb as RID).is_valid():
				_rd.free_rid(fb)
		for mv in _lum.mip_views:
			_rd.free_rid(mv)
		for k in ["mip", "a", "b"]:
			_rd.free_rid(_lum[k])
	_lum.clear()
	var w := maxi(64, _next_pow2(size.x) / 2)
	var h := maxi(64, _next_pow2(size.y) / 2)
	var levels := int(floor(log(float(maxi(w, h))) / log(2.0))) + 1
	var mip := _texture(Vector2i(w, h), RenderingDevice.DATA_FORMAT_R16_SFLOAT, U_SAMPLE | U_STORE | U_COLOR | U_COPY, levels)
	var views := []
	var fbs := [RID()]
	for lv in levels:
		views.append(_rd.texture_create_shared_from_slice(RDTextureView.new(), mip, 0, lv, 1, RenderingDevice.TEXTURE_SLICE_2D))
		if lv > 0:
			fbs.append(_rd.framebuffer_create([views[lv]]))
	_lum = {"w": w, "h": h, "levels": levels, "scale": Vector2(float(size.x) / w, float(size.y) / h), "blank": true,
		"mip": mip, "mip_views": views, "mip_fbs": fbs, "mips": levels,
		"a": _texture(Vector2i.ONE, RenderingDevice.DATA_FORMAT_R16_SFLOAT, U_SAMPLE | U_STORE | U_COPY),
		"b": _texture(Vector2i.ONE, RenderingDevice.DATA_FORMAT_R16_SFLOAT, U_SAMPLE | U_STORE | U_COPY), "cur": 0}

static func _next_pow2(v: int) -> int:
	var p := 1
	while p < v:
		p <<= 1
	return p

## SizeProxy::get: współczynnik ma pierwszeństwo przed rozmiarem bezwzględnym.
func _target_size(spec: Dictionary, size: Vector2i) -> Vector2i:
	var w := size.x
	var h := size.y
	if float(spec.width_ratio) >= 0.0:
		w = int(size.x * float(spec.width_ratio))
	elif int(spec.width) > 0:
		w = int(spec.width)
	if float(spec.height_ratio) > 0.0:
		h = int(size.y * float(spec.height_ratio))
	elif int(spec.height) > 0:
		h = int(spec.height)
	return Vector2i(maxi(1, w), maxi(1, h))

func _ensure_target(t: Technique, tn: String, size: Vector2i) -> Dictionary:
	var spec: Dictionary = t.targets[tn]
	var tsz := _target_size(spec, size)
	var e: Dictionary = t.target_tex.get(tn, {})
	if not e.is_empty() and e.size == tsz:
		return e
	if not e.is_empty():
		_free_target(e)
	var fdef: Array = INTERNAL_FORMATS[String(spec.format)]
	var mips := 1
	if bool(spec.mipmaps):
		mips = int(floor(log(float(maxi(tsz.x, tsz.y))) / log(2.0))) + 1
	var tex := _texture(tsz, int(fdef[0]), U_SAMPLE | U_COLOR | U_COPY, mips)
	var view := tex
	if bool(fdef[1]):
		var v := RDTextureView.new()
		v.swizzle_a = RenderingDevice.TEXTURE_SWIZZLE_ONE      # GL_RGB: alfa próbkowana jako 1
		view = _rd.texture_create_shared(v, tex)
	var fb := tex
	var mip_views := []
	var mip_fbs := []
	if mips > 1:
		for lv in mips:
			var mv := _rd.texture_create_shared_from_slice(RDTextureView.new(), tex, 0, lv, 1, RenderingDevice.TEXTURE_SLICE_2D)
			mip_views.append(mv)
			mip_fbs.append(_rd.framebuffer_create([mv]))
		fb = mip_fbs[0]
	else:
		fb = _rd.framebuffer_create([tex])
	e = {"tex": tex, "view": view, "fb": fb, "size": tsz, "mips": mips, "fmt": int(fdef[0]),
		"mip_views": mip_views, "mip_fbs": mip_fbs, "copy": RID(), "cleared": false}
	t.target_tex[tn] = e
	return e

## Potok przebiegu dla formatu framebuffera (mieszanie przebiegu jak osg::BlendFunc/BlendEquation).
func _pipeline(t: Technique, pi: int, fb: RID) -> RID:
	var ff := _rd.framebuffer_get_format(fb)
	var pm: Dictionary = t.pipelines[pi]
	if pm.has(ff):
		return pm[ff]
	var att := RDPipelineColorBlendStateAttachment.new()
	var bl = t.passes[pi].blend
	if bl != null:
		att.enable_blend = true
		var eq: Array = BLEND_EQUATIONS[String(bl[0])]
		att.color_blend_op = eq[0]
		att.alpha_blend_op = eq[1]
		att.src_color_blend_factor = BLEND_FACTORS[String(bl[1])]
		att.dst_color_blend_factor = BLEND_FACTORS[String(bl[2])]
		att.src_alpha_blend_factor = BLEND_FACTORS[String(bl[1])]
		att.dst_alpha_blend_factor = BLEND_FACTORS[String(bl[2])]
	var cb := RDPipelineColorBlendState.new()
	cb.attachments = [att]
	var rs := RDPipelineRasterizationState.new()
	rs.cull_mode = RenderingDevice.POLYGON_CULL_DISABLED
	var p := _rd.render_pipeline_create(t.shaders[pi], ff, _vformat, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, rs,
		RDPipelineMultisampleState.new(), RDPipelineDepthStencilState.new(), cb)
	pm[ff] = p
	return p

func _mip_pipeline(fb: RID) -> RID:
	var ff := _rd.framebuffer_get_format(fb)
	if _mip_pipelines.has(ff):
		return _mip_pipelines[ff]
	var cb := RDPipelineColorBlendState.new()
	cb.attachments = [RDPipelineColorBlendStateAttachment.new()]
	var rs := RDPipelineRasterizationState.new()
	rs.cull_mode = RenderingDevice.POLYGON_CULL_DISABLED
	var p := _rd.render_pipeline_create(_mip_shader, ff, _vformat, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, rs,
		RDPipelineMultisampleState.new(), RDPipelineDepthStencilState.new(), cb)
	_mip_pipelines[ff] = p
	return p

## glGenerateMipmap targetu po przebiegu (poziom po poziomie).
func _generate_mips(e: Dictionary) -> void:
	for lv in range(1, int(e.mips)):
		var fb: RID = e.mip_fbs[lv]
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u.binding = 0
		u.add_id(_sampler)
		u.add_id(e.mip_views[lv - 1])
		var set := UniformSetCacheRD.get_cache(_mip_shader, 0, [u])
		var dl := _rd.draw_list_begin(fb)
		_rd.draw_list_bind_render_pipeline(dl, _mip_pipeline(fb))
		_rd.draw_list_bind_uniform_set(dl, set, 0)
		_rd.draw_list_bind_vertex_array(dl, _varray)
		_rd.draw_list_draw(dl, false, 1)
		_rd.draw_list_end()

func _clear_fb(fb: RID, c: Color) -> void:
	var dl := _rd.draw_list_begin(fb, RenderingDevice.DRAW_CLEAR_COLOR_0, PackedColorArray([c]))
	_rd.draw_list_end()

func _sampled(binding: int, rid: RID, sampler := RID()) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler if sampler.is_valid() else _sampler)
	u.add_id(rid)
	return u

func _image(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(rid)
	return u

func _buffer(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = binding
	u.add_id(rid)
	return u

func _dispatch(pipeline: RID, shader: RID, uniforms: Array, size: Vector2i, push := PackedFloat32Array()) -> void:
	var set := UniformSetCacheRD.get_cache(shader, 0, uniforms)
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, pipeline)
	_rd.compute_list_bind_uniform_set(cl, set, 0)
	if not push.is_empty():
		var bytes := push.to_byte_array()
		_rd.compute_list_set_push_constant(cl, bytes, bytes.size())
	_rd.compute_list_dispatch(cl, (size.x + 7) / 8, (size.y + 7) / 8, 1)
	_rd.compute_list_end()

## Technika aktywna w bieżących warunkach (PingPongCanvas::setMask: disable_interiors/exteriors/underwater/abovewater).
func _active(t: Technique) -> bool:
	var interior: bool = _rt_frame.get("isInterior", false)
	var under: bool = _rt_frame.get("isUnderwater", false)
	if interior and (t.flags & FLAG_DISABLE_INTERIORS):
		return false
	if not interior and (t.flags & FLAG_DISABLE_EXTERIORS):
		return false
	if under and (t.flags & FLAG_DISABLE_UNDERWATER):
		return false
	if not under and (t.flags & FLAG_DISABLE_ABOVEWATER):
		return false
	return true

## LuminanceCalculator::draw: log-luminancja sceny, mipmapy do 1×1, adaptacja z poprzedniej klatki.
func _luminance(dt: float) -> RID:
	var w := int(_lum.w)
	var h := int(_lum.h)
	_dispatch(_lum_pipeline, _lum_shader, [_sampled(0, _tex.scene), _image(1, _lum.mip_views[0])], Vector2i(w, h),
		PackedFloat32Array([w, h, float(_lum.scale.x), float(_lum.scale.y)]))
	_generate_mips(_lum)
	var cur: RID = _lum.a if int(_lum.cur) == 0 else _lum.b
	var prev: RID = _lum.b if int(_lum.cur) == 0 else _lum.a
	_dispatch(_lumres_pipeline, _lumres_shader, [_sampled(0, _lum.mip, _sampler_nearest), _sampled(1, prev, _sampler_nearest),
		_image(2, cur)], Vector2i.ONE, PackedFloat32Array([dt, AUTO_EXPOSURE_SPEED, float(int(_lum.levels) - 1),
		1.0 if bool(_lum.blank) else 0.0]))
	_lum.blank = false
	_lum.cur = 1 - int(_lum.cur)
	return cur

## Macierz rzutowania OpenMW z rzutowania sceny Godota (RenderSceneData: już z korektą głębi – odwrócone Z, 0..1 –
## i odwróceniem osi Y dla Vulkana): oś Y z powrotem jak w GL (obrazy w układzie GL), widok w jednostkach MW.
static func omw_projection(scene_proj: Projection) -> Projection:
	var unflip := Projection(Vector4(1, 0, 0, 0), Vector4(0, -1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1))
	var s := 1.0 / MWCoords.UNITS_PER_METER
	var scale := Projection(Vector4(s, 0, 0, 0), Vector4(0, s, 0, 0), Vector4(0, 0, s, 0), Vector4(0, 0, 0, 1))
	return unflip * scene_proj * scale

func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or _rd == null or not _copy_pipeline.is_valid():
		return
	var techs: Array = _rt_chain.filter(func(t): return t.compiled and _active(t))
	if techs.is_empty():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	_ensure_textures(size)
	var gamma := 1.0 if MWGamma.active() else 0.0
	var scene := render_data.get_render_scene_data()
	if scene != null:
		var proj := omw_projection(scene.get_cam_projection())
		_rt_frame["projectionMatrix"] = _proj_array(proj)
		_rt_frame["invProjectionMatrix"] = _proj_array(proj.inverse())
	var ob := _omw_bytes(size)
	_rd.buffer_update(_omw_ubo, 0, ob.size(), ob)
	var lb := PackedFloat32Array()
	lb.resize(MAX_PP_LIGHTS * 3 * 4 + 4)
	for i in mini(_rt_lights.size(), MAX_PP_LIGHTS * 3 * 4):
		lb[i] = _rt_lights[i]
	var lbytes := lb.to_byte_array()
	lbytes.encode_s32(MAX_PP_LIGHTS * 3 * 16, _rt_lights_count)
	_rd.buffer_update(_lights_ubo, 0, lbytes.size(), lbytes)
	var color := buffers.get_color_layer(0)
	var depth := buffers.get_depth_layer(0)
	var want_normals := techs.any(func(t): return t.normals)
	var nr := RID()
	if want_normals and buffers.has_texture("forward_clustered", "normal_roughness"):
		nr = buffers.get_texture("forward_clustered", "normal_roughness")
	_dispatch(_copy_pipeline, _copy_shader, [_image(0, color), _image(1, _tex.scene), _sampled(2, depth), _image(3, _tex.depth),
		_sampled(4, nr if nr.is_valid() else _tex.scene), _image(5, _tex.normals)], size,
		PackedFloat32Array([size.x, size.y, gamma, 1.0 if nr.is_valid() else 0.0]))
	var eye: RID = _tex.scene
	if techs.any(func(t): return t.hdr):
		eye = _luminance(float(_rt_frame.get("deltaSimulationTime", 0.0)))
	# wymiana buforów (PingPongCanvas): -1 – scena
	var fbos := [_tex.fbo0, _tex.fbo1, _tex.fbo2]
	var fbs := [_fb.fbo0, _fb.fbo1, _fb.fbo2]
	var buffer: Array = BUFFERS[0].duplicate()
	var last_draw := -1
	var last_shader := -1
	var resolved := false
	for ti in techs.size():
		var t: Technique = techs[ti]
		if not t.ubo_data.is_empty():
			_rd.buffer_update(t.ubo, 0, t.ubo_data.size(), t.ubo_data)
			t.ubo_data = PackedByteArray()
		for tn in t.targets:
			var e := _ensure_target(t, tn, size)
			if t.targets_dirty or not bool(e.cleared):
				# setDirtyAttachments: nowy albo zmieniony target czyszczony kolorem clear_color (i mipmapy)
				_rd.texture_clear(e.tex, t.targets[tn].clear_color, 0, int(e.mips), 0, 1)
				e.cleared = true
		t.targets_dirty = false
		# mResolve: ostatni przebieg bez render targetu
		var resolve_pi := -1
		for pi in range(t.passes.size() - 1, -1, -1):
			if String(t.passes[pi].target) == "":
				resolve_pi = pi
				break
		for pi in t.passes.size():
			var p: Dictionary = t.passes[pi]
			var last_pass_tex: RID = _tex.scene if last_draw < 0 else fbos[last_draw]
			var last_shader_tex: RID = _tex.scene if last_shader < 0 else fbos[last_shader]
			var fb: RID
			var tgt := {}
			if String(p.target) != "":
				tgt = t.target_tex[p.target]
				fb = tgt.fb
			elif pi == resolve_pi and ti == techs.size() - 1:
				fb = _fb.dest
				resolved = true
			elif pi == t.passes.size() - 1:
				last_draw = buffer[0]
				last_shader = buffer[0]
				fb = fbs[buffer[0]]
				buffer = BUFFERS[last_shader].duplicate()
			else:
				fb = fbs[buffer[0]]
				last_draw = buffer[0]
				var sw: int = buffer[0]
				buffer[0] = buffer[1]
				buffer[1] = sw
			var us := [_sampled(0, last_shader_tex), _sampled(1, last_pass_tex), _sampled(2, _tex.depth, _sampler_nearest),
				_sampled(3, _tex.normals), _sampled(4, _tex.distortion), _sampled(5, eye, _sampler_nearest),
				_buffer(6, _omw_ubo), _buffer(7, t.ubo), _buffer(8, _lights_ubo)]
			var b := 9
			for rt in p.rts:
				var re: Dictionary = t.target_tex[rt]
				var src: RID = re.view
				if not tgt.is_empty() and rt == String(p.target):
					# odczyt targetu zapisywanego w tym przebiegu (w OpenMW nieokreślony) – kopia sprzed przebiegu
					if not (re.copy as RID).is_valid():
						re.copy = _texture(re.size, int(re.fmt), U_SAMPLE | U_COPY)
					_rd.texture_copy(re.tex, re.copy, Vector3.ZERO, Vector3.ZERO, Vector3(re.size.x, re.size.y, 1), 0, 0, 0, 0)
					src = re.copy
				us.append(_sampled(b, src, t.samplers_rd[rt]))
				b += 1
			for sn in t.samplers:
				us.append(_sampled(b, t.sampler_tex[sn], t.samplers_rd[sn]))
				b += 1
			var set := UniformSetCacheRD.get_cache(t.shaders[pi], 0, us)
			var dl := _rd.draw_list_begin(fb)
			_rd.draw_list_bind_render_pipeline(dl, _pipeline(t, pi, fb))
			_rd.draw_list_bind_uniform_set(dl, set, 0)
			_rd.draw_list_bind_vertex_array(dl, _varray)
			_rd.draw_list_draw(dl, false, 1)
			_rd.draw_list_end()
			if not tgt.is_empty() and int(tgt.mips) > 1:
				_generate_mips(tgt)
	# wynik: bufor docelowy (przebieg mResolve ostatniej techniki); bez niego – poprzednia zawartość
	_dispatch(_out_pipeline, _out_shader, [_image(0, color), _sampled(1, _tex.dest)], size,
		PackedFloat32Array([size.x, size.y, gamma, 0.0]))
	frames_rendered += 1

static func _proj_array(p: Projection) -> Array:
	var a := []
	for c in 4:
		var col: Vector4 = p[c]
		a.append_array([col.x, col.y, col.z, col.w])
	return a

func _global_rids() -> Array:
	var out := []
	for k in _tex:
		out.append(_tex[k])
	if _lum.has("mip"):
		for fb in _lum.mip_fbs:
			if (fb as RID).is_valid():
				out.append(fb)
		out.append_array(_lum.mip_views)
		for k in ["mip", "a", "b"]:
			out.append(_lum[k])
	for k in _mip_pipelines:
		out.append(_mip_pipelines[k])
	out.append_array([_copy_pipeline, _out_pipeline, _lum_pipeline, _lumres_pipeline, _copy_shader, _out_shader,
		_lum_shader, _lumres_shader, _mip_shader, _varray, _vbuffer, _sampler, _sampler_nearest, _omw_ubo, _lights_ubo])
	return out

func _notification(what: int) -> void:
	# PREDELETE: metod skryptu nie wolno już wywoływać – zwolnienie bezpośrednio (zwykle wszystko jest już zwolnione
	# przez MWPostprocessing.shutdown)
	if what == NOTIFICATION_PREDELETE and _rd != null:
		var rids := []
		for k in _tex:
			rids.append(_tex[k])
		if _lum.has("mip"):
			for fb in _lum.mip_fbs:
				rids.append(fb)
			rids.append_array(_lum.mip_views)
			rids.append_array([_lum.mip, _lum.a, _lum.b])
		rids.append_array(_mip_pipelines.values())
		rids.append_array([_copy_pipeline, _out_pipeline, _lum_pipeline, _lumres_pipeline, _copy_shader, _out_shader,
			_lum_shader, _lumres_shader, _mip_shader, _varray, _vbuffer, _sampler, _sampler_nearest, _omw_ubo, _lights_ubo])
		RenderThread.free_rids(_rd, rids)

## Zasoby wspólne efektu (tekstury robocze, shadery pomocnicze, próbniki, bloki) – raz.
func free_global() -> void:
	RenderThread.run_sync(_free_global_rt)

func _free_global_rt() -> void:
	if _rd == null:
		return
	# potoki przed shaderami (potok zależy od shadera), tablica wierzchołków przed buforem
	for r in _global_rids():
		if (r as RID).is_valid():
			_rd.free_rid(r)
	_tex.clear()
	_fb.clear()
	_lum.clear()
	_mip_pipelines.clear()
	for k in ["_copy_pipeline", "_out_pipeline", "_lum_pipeline", "_lumres_pipeline", "_copy_shader", "_out_shader",
			"_lum_shader", "_lumres_shader", "_mip_shader", "_varray", "_vbuffer", "_sampler", "_sampler_nearest",
			"_omw_ubo", "_lights_ubo"]:
		set(k, RID())
