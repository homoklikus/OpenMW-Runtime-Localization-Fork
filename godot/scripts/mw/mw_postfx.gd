extends CompositorEffect
## Etap 11B, blok D: post-processing OpenMW (pliki .omwfx, MWRender::PostProcessor + components/fx) na kompozytorze
## Godota – openmw.postprocessing (Lua) i łańcuch technik.
##
## Technika .omwfx: bloki uniform_* (wartości domyślne, statyczne, tablice), render_target, sampler_2d (tekstura
## z VFS), shared (wspólny kod GLSL), fragment <nazwa>(target=…) (przebieg pełnoekranowy) i technique (passes,
## flags, opis). Przebieg fragmentu jest tłumaczony na shader obliczeniowy GLSL 450: kod użytkownika bez zmian
## (main → omw_user_main), makra omw_* i blok `omw` z parametrami klatki jak w OpenMW. Obrazy pośrednie są w układzie
## GL (wiersz 0 na dole, jak tekstury OpenMW), w przestrzeni wyświetlanej (bez sRGB – jak bufor OpenMW); kopia
## wejściowa sceny i zapis końcowy odwracają oś Y i przeliczają gammę bufora portu (MWGamma).
##
## Nieobsługiwane elementy (blok vertex/compute, blend przebiegu, sampler_1d/3d) powodują błąd wczytania techniki
## (load → „Failed loading shader”), a nie ciche pominięcie.

const MWGamma := preload("res://scripts/mw/mw_gamma.gd")

class Technique:
	extends RefCounted
	var name := ""                 # nazwa pliku bez rozszerzenia (Fx::Technique::getName)
	var file := ""                 # ścieżka VFS
	var description := ""
	var author := ""
	var version := ""
	var passes: Array = []         # [{name, code, target}]
	var pass_order: Array = []
	var uniforms := {}             # nazwa → {type, value, default, size, static}
	var uniform_order: Array = []
	var targets := {}              # nazwa → {width_ratio, height_ratio, width, height}
	var samplers := {}             # nazwa → {source, image}
	var shared := ""
	var flags := 0
	var dynamic := false
	var hidden := false
	var error := ""
	var valid := false
	# zasoby RD (wątek renderowania)
	var shaders: Array = []        # RID shadera na przebieg
	var pipelines: Array = []
	var ubo := RID()
	var ubo_dirty := true
	var compiled := false
	var target_tex := {}           # nazwa → [RID, Vector2i]
	var sampler_tex := {}          # nazwa → RID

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

var chain: Array = []              # włączone techniki (kolejność łańcucha)
var frame := {}                    # parametry klatki (MWPostprocessing – wątek główny)
var frames_rendered := 0           # liczba klatek z wykonanym łańcuchem (testy)
var last_error := ""

var _rd: RenderingDevice
var _sampler := RID()
var _copy_shader := RID()
var _copy_pipeline := RID()
var _out_shader := RID()
var _out_pipeline := RID()
var _tex := {}                     # nazwa → RID (scene, a, b, depth)
var _tex_size := Vector2i.ZERO
var _omw_ubo := RID()
var _dead: Array = []              # zasoby do zwolnienia na wątku renderowania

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
			var f := _fields(b.body)
			var size := int(f.get("size", "0"))
			var dv: Variant = _value(ty, String(f.get("default", "0" if ty != "bool" else "false")))
			var val: Variant = dv
			if size > 0:
				val = []
				for k in size:
					val.append(dv)
			t.uniforms[b.name] = {"type": ty, "default": dv, "value": val, "size": size,
				"static": String(f.get("static", "true")).to_lower() != "false"}
			t.uniform_order.append(b.name)
		elif kind == "render_target":
			var f := _fields(b.body)
			t.targets[b.name] = {"width_ratio": float(f.get("width_ratio", "1.0")), "height_ratio": float(f.get("height_ratio", "1.0")),
				"width": int(f.get("width", "0")), "height": int(f.get("height", "0"))}
		elif kind == "sampler_2d":
			var f := _fields(b.body)
			t.samplers[b.name] = {"source": _str(String(f.get("source", "")))}
		elif kind == "shared":
			t.shared += b.body + "\n"
		elif kind == "fragment":
			var target := ""
			for a in String(b.args).split(","):
				var kv := String(a).split("=")
				if kv.size() == 2 and String(kv[0]).strip_edges() == "target":
					target = String(kv[1]).strip_edges()
				elif kv.size() == 2 and String(kv[0]).strip_edges() == "blend":
					t.error = "Pass '%s': blend is not supported by the port" % b.name
					return t
				# rt1=…, rt2=… – render targety czytane w przebiegu (wszystkie targety techniki są dostępne jako samplery)
			t.passes.append({"name": String(b.name), "code": String(b.body), "target": target})
		elif kind in ["vertex", "compute", "sampler_1d", "sampler_3d"]:
			t.error = "Block '%s' is not supported by the port" % kind
			return t
		elif kind == "technique":
			have_technique = true
			var f := _fields(b.body)
			t.description = _str(String(f.get("description", "")))
			t.author = _str(String(f.get("author", "")))
			t.version = _str(String(f.get("version", "")))
			t.dynamic = String(f.get("dynamic", "false")).to_lower() == "true"
			for fl in String(f.get("flags", "")).split("|", false):
				t.flags |= int(FLAG_NAMES.get(String(fl).strip_edges().to_lower(), 0))
			t.hidden = (t.flags & FLAG_HIDDEN) != 0
			for p in String(f.get("passes", "")).split(",", false):
				t.pass_order.append(String(p).strip_edges())
		else:
			t.error = "Unknown block '%s'" % kind
			return t
	if not have_technique:
		t.error = "Missing technique block"
		return t
	var ordered := []
	for pn in t.pass_order:
		var found = null
		for p in t.passes:
			if p.name == pn:
				found = p
		if found == null:
			t.error = "Pass '%s' is not defined" % pn
			return t
		if String(found.target) != "" and not t.targets.has(String(found.target)):
			t.error = "Render target '%s' is not defined" % found.target
			return t
		ordered.append(found)
	if ordered.is_empty():
		t.error = "Technique has no passes"
		return t
	t.passes = ordered
	t.valid = true
	return t

# =============================================================================================================
# GLSL przebiegu (shader obliczeniowy)
# =============================================================================================================

const OMW_BLOCK := """
layout(set = 0, binding = 4, std140) uniform OmwBlock {
	mat4 projectionMatrix;
	mat4 invProjectionMatrix;
	mat4 viewMatrix;
	mat4 prevViewMatrix;
	mat4 invViewMatrix;
	vec4 eyePos;
	vec4 eyeVec;
	vec4 fogColor;
	vec4 sunColor;
	vec4 sunPos;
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
	float simulationTime;
	float deltaSimulationTime;
	float frameNumber;
	float windSpeed;
	float weatherTransition;
	int weatherID;
	int nextWeatherID;
	bool isUnderwater;
	bool isInterior;
	bool reverseZ;
	float _pad0;
	float _pad1;
} omw;
"""

static func _glsl_uniform_decl(t: Technique) -> String:
	var decl := "layout(set = 0, binding = 5, std140) uniform UserBlock {\n"
	var defs := ""
	var any := false
	for n in t.uniform_order:
		var u: Dictionary = t.uniforms[n]
		var ty := String(u.type)
		any = true
		if int(u.size) > 0:
			var gt: String = {"float": "float", "int": "int", "bool": "int", "vec2": "vec2", "vec3": "vec3", "vec4": "vec4"}[ty]
			decl += "\t%s %s[%d];\n" % [gt, n, int(u.size)]
		else:
			var slot := "ivec4" if ty in ["int", "bool"] else "vec4"
			decl += "\t%s _mw_u_%s;\n" % [slot, n]
			var sw := {"float": ".x", "int": ".x", "vec2": ".xy", "vec3": ".xyz", "vec4": ""}
			if ty == "bool":
				defs += "#define %s (_mw_u_%s.x != 0)\n" % [n, n]
			else:
				defs += "#define %s _mw_u_%s%s\n" % [n, n, sw[ty]]
	if not any:
		decl += "\tvec4 _mw_unused;\n"
	decl += "};\n"
	return decl + defs

## Kod GLSL przebiegu `pi`: bindingi 0–5 (wejścia, wyjście, bloki), 6+ – render targety i samplery techniki.
static func glsl(t: Technique, pi: int) -> String:
	var p: Dictionary = t.passes[pi]
	var s := "#version 450\nlayout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;\n"
	s += "layout(set = 0, binding = 0) uniform sampler2D omw_SamplerLastShader;\n"
	s += "layout(set = 0, binding = 1) uniform sampler2D omw_SamplerLastPass;\n"
	s += "layout(set = 0, binding = 2) uniform sampler2D omw_SamplerDepth;\n"
	s += "layout(rgba16f, set = 0, binding = 3) uniform writeonly image2D omw_OutImage;\n"
	s += OMW_BLOCK
	s += _glsl_uniform_decl(t)
	var b := 6
	for tn in t.targets:
		s += "layout(set = 0, binding = %d) uniform sampler2D %s;\n" % [b, tn]
		b += 1
	for sn in t.samplers:
		s += "layout(set = 0, binding = %d) uniform sampler2D %s;\n" % [b, sn]
		b += 1
	s += """
#define omw_In
#define omw_Out
#define omw_Texture1D texture
#define omw_Texture2D texture
#define omw_Texture3D texture
#define omw_GetLastShader(uv) texture(omw_SamplerLastShader, (uv))
#define omw_GetLastPass(uv) texture(omw_SamplerLastPass, (uv))
#define omw_GetDepth(uv) texture(omw_SamplerDepth, (uv)).r
vec4 omw_FragColor;
float omw_GetLinearDepth(vec2 uv) {
	float d = texture(omw_SamplerDepth, uv).r;
	vec4 v = omw.invProjectionMatrix * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}
float omw_EstimateFogCoverageFromUV(vec2 uv) {
	float z = omw_GetLinearDepth(uv);
	return clamp((z - omw.fogNear) / max(omw.fogFar - omw.fogNear, 1e-5), 0.0, 1.0);
}
"""
	# słowa zastrzeżone w GLSL 4.x, a dozwolone jako nazwy w GLSL 1.20/3.30 shaderów OpenMW
	s += "#define sample _omw_kw_sample\n#define patch _omw_kw_patch\n#define subroutine _omw_kw_subroutine\n"
	s += t.shared + "\n"
	var code := String(p.code)
	var re := RegEx.create_from_string("void\\s+main\\s*\\(\\s*(void)?\\s*\\)")
	if re.search(code) == null:
		return ""
	code = re.sub(code, "void omw_user_main()", false)
	s += code + "\n"
	s += """
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(omw_OutImage);
	if (px.x >= sz.x || px.y >= sz.y) return;
	omw_TexCoord = (vec2(px) + 0.5) / vec2(sz);
	omw_FragColor = vec4(0.0);
	omw_user_main();
	imageStore(omw_OutImage, px, omw_FragColor);
}
"""
	return s

const COPY_SHADER := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform readonly image2D scene;
layout(rgba16f, set = 0, binding = 1) uniform writeonly image2D outc;
layout(set = 0, binding = 2) uniform sampler2D depth_in;
layout(r32f, set = 0, binding = 3) uniform writeonly image2D outd;
layout(push_constant, std430) uniform P { vec4 p; } pc;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(pc.p.xy);
	if (px.x >= sz.x || px.y >= sz.y) return;
	ivec2 src = ivec2(px.x, sz.y - 1 - px.y);       // układ GL: wiersz 0 na dole
	vec4 c = imageLoad(scene, src);
	if (pc.p.z < 0.5) c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	imageStore(outc, px, c);
	imageStore(outd, px, vec4(texelFetch(depth_in, src, 0).r));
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

func _compile(src: String) -> Array:
	var s := RDShaderSource.new()
	s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	s.source_compute = src
	var spirv := _rd.shader_compile_spirv_from_source(s)
	if not spirv.compile_error_compute.is_empty():
		return [RID(), spirv.compile_error_compute]
	var sh := _rd.shader_create_from_spirv(spirv)
	return [sh, ""]

func _init_rd() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(ss)
	var c := _compile(COPY_SHADER)
	_copy_shader = c[0]
	if _copy_shader.is_valid():
		_copy_pipeline = _rd.compute_pipeline_create(_copy_shader)
	var o := _compile(OUT_SHADER)
	_out_shader = o[0]
	if _out_shader.is_valid():
		_out_pipeline = _rd.compute_pipeline_create(_out_shader)
	_omw_ubo = _rd.uniform_buffer_create(512)

static func available() -> bool:
	return RenderingServer.get_rendering_device() != null and RenderingServer.get_current_rendering_method() != "gl_compatibility"

## Kompilacja przebiegów techniki (wątek renderowania; wywołanie synchroniczne z MWPostprocessing.load).
func compile_technique(t: Technique) -> void:
	if _rd == null or not t.valid:
		return
	for i in t.passes.size():
		var src := glsl(t, i)
		if src.is_empty():
			t.error = "Pass '%s': missing main()" % t.passes[i].name
			t.valid = false
			return
		var r := _compile(src)
		if not (r[0] as RID).is_valid():
			t.error = "Pass '%s': %s" % [t.passes[i].name, r[1]]
			t.valid = false
			for sh in t.shaders:
				_rd.free_rid(sh)
			t.shaders.clear()
			t.pipelines.clear()
			return
		t.shaders.append(r[0])
		t.pipelines.append(_rd.compute_pipeline_create(r[0]))
	t.ubo = _rd.uniform_buffer_create(max(16, _ubo_bytes(t).size()))
	for sn in t.samplers:
		var img: Image = t.samplers[sn].get("image")
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		var fmt := RDTextureFormat.new()
		fmt.width = img.get_width()
		fmt.height = img.get_height()
		fmt.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		t.sampler_tex[sn] = _rd.texture_create(fmt, RDTextureView.new(), [img.get_data()])
	t.compiled = true

func free_technique(t: Technique) -> void:
	if _rd == null:
		return
	for r in t.pipelines + t.shaders:
		if (r as RID).is_valid():
			_rd.free_rid(r)
	for tn in t.target_tex:
		_rd.free_rid(t.target_tex[tn][0])
	for sn in t.sampler_tex:
		_rd.free_rid(t.sampler_tex[sn])
	if t.ubo.is_valid():
		_rd.free_rid(t.ubo)
	t.shaders.clear()
	t.pipelines.clear()
	t.target_tex.clear()
	t.sampler_tex.clear()
	t.ubo = RID()
	t.compiled = false

## Bajty bloku UserBlock (std140): skalary w slotach vec4, tablice z krokiem 16 B.
static func _ubo_bytes(t: Technique) -> PackedByteArray:
	var out := PackedByteArray()
	for n in t.uniform_order:
		var u: Dictionary = t.uniforms[n]
		var vals: Array = u.value if int(u.size) > 0 else [u.value]
		for v in vals:
			var slot := PackedByteArray()
			slot.resize(16)
			match String(u.type):
				"float":
					slot.encode_float(0, float(v))
				"int":
					slot.encode_s32(0, int(v))
				"bool":
					slot.encode_s32(0, 1 if bool(v) else 0)
				_:
					var a: Array = v
					for k in a.size():
						slot.encode_float(4 * k, float(a[k]))
			out.append_array(slot)
	if out.is_empty():
		out.resize(16)
	return out

func _omw_bytes(size: Vector2i) -> PackedByteArray:
	var f := PackedFloat32Array()
	for key in ["projectionMatrix", "invProjectionMatrix", "viewMatrix", "prevViewMatrix", "invViewMatrix"]:
		var m: Array = frame.get(key, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])
		for x in m:
			f.append(float(x))
	for key in ["eyePos", "eyeVec", "fogColor", "sunColor", "sunPos"]:
		var v: Array = frame.get(key, [0, 0, 0, 0])
		for k in 4:
			f.append(float(v[k]) if k < v.size() else 0.0)
	f.append_array([float(size.x), float(size.y), 1.0 / maxf(1.0, size.x), 1.0 / maxf(1.0, size.y)])
	for key in ["fogNear", "fogFar", "near", "far", "fov", "gameHour", "sunVis", "waterHeight", "simulationTime",
			"deltaSimulationTime", "frameNumber", "windSpeed", "weatherTransition"]:
		f.append(float(frame.get(key, 0.0)))
	var b := f.to_byte_array()
	var tail := PackedByteArray()
	tail.resize(28)
	tail.encode_s32(0, int(frame.get("weatherID", 0)))
	tail.encode_s32(4, int(frame.get("nextWeatherID", 0)))
	tail.encode_u32(8, 1 if frame.get("isUnderwater", false) else 0)
	tail.encode_u32(12, 1 if frame.get("isInterior", false) else 0)
	tail.encode_u32(16, 1)
	b.append_array(tail)
	while b.size() % 16 != 0:
		b.append(0)
	return b

func _texture(size: Vector2i, format: int) -> RID:
	var fmt := RDTextureFormat.new()
	fmt.width = size.x
	fmt.height = size.y
	fmt.format = format
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return _rd.texture_create(fmt, RDTextureView.new())

func _ensure_textures(size: Vector2i) -> void:
	if _tex_size == size and not _tex.is_empty():
		return
	for k in _tex:
		_rd.free_rid(_tex[k])
	_tex.clear()
	for k in ["a", "b", "c"]:
		_tex[k] = _texture(size, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	_tex["depth"] = _texture(size, RenderingDevice.DATA_FORMAT_R32_SFLOAT)
	_tex_size = size

func _target_size(spec: Dictionary, size: Vector2i) -> Vector2i:
	var w := int(spec.width) if int(spec.width) > 0 else int(maxf(1.0, size.x * float(spec.width_ratio)))
	var h := int(spec.height) if int(spec.height) > 0 else int(maxf(1.0, size.y * float(spec.height_ratio)))
	return Vector2i(w, h)

func _image(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(rid)
	return u

func _sampled(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_sampler)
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

## Technika aktywna w bieżących warunkach (flagi disable_interiors/exteriors/underwater/abovewater).
func _active(t: Technique) -> bool:
	var interior: bool = frame.get("isInterior", false)
	var under: bool = frame.get("isUnderwater", false)
	if interior and (t.flags & FLAG_DISABLE_INTERIORS):
		return false
	if not interior and (t.flags & FLAG_DISABLE_EXTERIORS):
		return false
	if under and (t.flags & FLAG_DISABLE_UNDERWATER):
		return false
	if not under and (t.flags & FLAG_DISABLE_ABOVEWATER):
		return false
	return true

func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or _rd == null or not _copy_pipeline.is_valid():
		return
	var techs: Array = chain.filter(func(t): return t.compiled and _active(t))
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
		var proj: Projection = scene.get_cam_projection()
		var inv := proj.inverse()
		frame["projectionMatrix"] = _proj_array(proj)
		frame["invProjectionMatrix"] = _proj_array(inv)
	_rd.buffer_update(_omw_ubo, 0, _omw_bytes(size).size(), _omw_bytes(size))
	var color := buffers.get_color_layer(0)
	var depth := buffers.get_depth_layer(0)
	_dispatch(_copy_pipeline, _copy_shader, [_image(0, color), _image(1, _tex.a), _sampled(2, depth), _image(3, _tex.depth)],
		size, PackedFloat32Array([size.x, size.y, gamma, 0.0]))
	var last_shader: RID = _tex.a
	var spare := [_tex.b, _tex.c]
	for t in techs:
		if t.ubo_dirty:
			var ub := _ubo_bytes(t)
			_rd.buffer_update(t.ubo, 0, ub.size(), ub)
			t.ubo_dirty = false
		for tn in t.targets:
			var tsz := _target_size(t.targets[tn], size)
			if not t.target_tex.has(tn) or t.target_tex[tn][1] != tsz:
				if t.target_tex.has(tn):
					_rd.free_rid(t.target_tex[tn][0])
				t.target_tex[tn] = [_texture(tsz, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT), tsz]
		var last_pass: RID = last_shader
		var out_tex: RID = last_shader
		for pi in t.passes.size():
			var p: Dictionary = t.passes[pi]
			var dst: RID
			var dsz := size
			if String(p.target) != "":
				dst = t.target_tex[p.target][0]
				dsz = t.target_tex[p.target][1]
			else:
				dst = spare[0] if spare[0] != last_pass and spare[0] != last_shader else spare[1]
			var us := [_sampled(0, last_shader), _sampled(1, last_pass), _sampled(2, _tex.depth), _image(3, dst),
				_buffer(4, _omw_ubo), _buffer(5, t.ubo)]
			var b := 6
			for tn in t.targets:
				# render target zapisywany w tym przebiegu – próbkowanie z wejścia (bez odczytu i zapisu naraz)
				us.append(_sampled(b, t.target_tex[tn][0] if tn != String(p.target) else last_pass))
				b += 1
			for sn in t.samplers:
				us.append(_sampled(b, t.sampler_tex.get(sn, last_pass)))
				b += 1
			_dispatch(t.pipelines[pi], t.shaders[pi], us, dsz)
			last_pass = dst
			if String(p.target) == "":
				out_tex = dst
		if out_tex != last_shader:
			var old := last_shader
			last_shader = out_tex
			spare = [_tex.a, _tex.b, _tex.c].filter(func(x): return x != last_shader)
	_dispatch(_out_pipeline, _out_shader, [_image(0, color), _sampled(1, last_shader)], size,
		PackedFloat32Array([size.x, size.y, gamma, 0.0]))
	frames_rendered += 1

static func _proj_array(p: Projection) -> Array:
	var a := []
	for c in 4:
		var col: Vector4 = p[c]
		a.append_array([col.x, col.y, col.z, col.w])
	return a

func _notification(what: int) -> void:
	# PREDELETE: metod skryptu nie wolno już wywoływać – zwolnienie bezpośrednio (zwykle wszystko jest już zwolnione
	# przez MWPostprocessing.shutdown)
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for k in _tex:
			if (_tex[k] as RID).is_valid():
				_rd.free_rid(_tex[k])
		for r in [_copy_pipeline, _out_pipeline, _copy_shader, _out_shader, _sampler, _omw_ubo]:
			if (r as RID).is_valid():
				_rd.free_rid(r)

## Zasoby wspólne efektu (tekstury robocze, shadery kopiowania/wyjścia, próbnik, blok OMW) – raz.
func free_global() -> void:
	if _rd == null:
		return
	for k in _tex:
		if (_tex[k] as RID).is_valid():
			_rd.free_rid(_tex[k])
	_tex.clear()
	# potok przed shaderem (potok zależy od shadera); próbnik i bufor osobno
	for r in [_copy_pipeline, _out_pipeline, _copy_shader, _out_shader, _sampler, _omw_ubo]:
		if (r as RID).is_valid():
			_rd.free_rid(r)
	_copy_pipeline = RID()
	_out_pipeline = RID()
	_copy_shader = RID()
	_out_shader = RID()
	_sampler = RID()
	_omw_ubo = RID()
