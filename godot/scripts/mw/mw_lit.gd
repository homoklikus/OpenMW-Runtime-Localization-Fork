
extends RefCounted
## Materiał oświetlany jak OpenMW 0.51 (shaders/mw_lighting.gdshaderinc): oświetlenie na wierzchołek w przestrzeni
## gamma, tekstura × światło, emisja i mapa poświaty po oświetleniu, alfa (mieszanie, addytywne, test).
## Wyjście: EMISSION = część bez słońca, część słońca przez light() kierunkowego (ATTENUATION – cień Godota).
## Warianty: tryb alfa × strona × mgła (efekt kompozytora dla nieprzezroczystych). Materiały, których shader nie
## obsługuje (billboard, kontrolery materiału, nietypowe mieszanie), zostają StandardMaterial3D.

const SHADER_TEMPLATE := """shader_type spatial;
render_mode %s;
#include "res://shaders/mw_lighting.gdshaderinc"

uniform sampler2D tex_albedo : %s;
uniform bool has_tex = false;
uniform sampler2D tex_glow : filter_linear_mipmap, repeat_enable;
uniform bool has_glow = false;
uniform vec4 mat_diffuse = vec4(1.0);     // NiMaterialProperty: diffuse (rgb) i alfa; bez cieniowania – kolor
uniform vec3 mat_ambient = vec3(1.0);
uniform vec3 mat_emission = vec3(0.0);
uniform int vc_mode = 0;                  // 0 – bez kolorów wierzchołków, 1 – AmbientAndDiffuse, 2 – Emission
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform float alpha_ref = 0.5;
uniform bool groundcover = false;         // shader groundcover OpenMW (roślinność gruntowa)
uniform float groundcover_fade_end = 0.0; // [m] groundcover.vert: kępa dalej od kamery nie jest rysowana (0 – bez)
// podgląd postaci (MWLit.set_preview_lighting – kopie materiałów podglądu): w > 0,5 – światło i otoczenie podglądu
// zamiast świata (zwykłe parametry materiału: parametry instancji zajmowały globalny bufor – za mało miejsca dla
// wszystkich obiektów świata, „Too many instances using shader instance variables”, RTX 5090 2026-12-18)
uniform vec4 mwi_light_dir = vec4(0.0);
uniform vec4 mwi_light_diffuse = vec4(0.0);
uniform vec4 mwi_ambient = vec4(0.0);
varying float v_preview;
%s
varying vec3 v_shaded;
varying vec3 v_lit;
varying float v_alpha;
varying vec3 f_sun;                       // fragment → light(): udział słońca (w wartościach bufora sceny)
%s
void vertex() {
%s%s
	UV = UV * uv1_scale.xy + uv1_offset.xy;
%s
	// groundcover.vert: length(gl_ModelViewMatrix * position) > groundcoverFadeEnd – każda kępa osobno (położenie
	// instancji w przestrzeni widoku), nie cały MultiMesh komórki
	if (groundcover) {
		VERTEX = mw_groundcover_displace(VERTEX, MODEL_MATRIX);
		if (groundcover_fade_end > 0.0 && length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz) > groundcover_fade_end)
			VERTEX = vec3(0.0);
	}
%s}

void fragment() {
	vec4 mw_cam = vec4(VIEW_MATRIX[1].xyz, INV_VIEW_MATRIX[3].y);
	vec4 t = has_tex ? texture(tex_albedo, UV) : vec4(1.0);
	vec3 glow = has_glow ? texture(tex_glow, UV).rgb : vec3(0.0);
%s	vec3 shaded = mw_to_scene(t.rgb * v_shaded + glow);
	vec3 lit = mw_to_scene(t.rgb * v_lit + glow);
	%s%s
}
%s"""

## Oświetlenie na wierzchołek (materiał cieniowany).
const VERTEX_LIT := """	vec3 wpos = (mw_model * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mw_nmat * NORMAL);
	vec3 dcol = vc_mode == 1 ? COLOR.rgb : mat_diffuse.rgb;
	vec3 acol = vc_mode == 1 ? COLOR.rgb : mat_ambient;
	v_alpha = vc_mode == 1 ? COLOR.a * mat_diffuse.a : mat_diffuse.a;
	vec3 sh;
	vec3 li;
	v_preview = mwi_light_dir.w;
	if (mwi_light_dir.w > 0.5)
		mw_preview_lighting(wn, dcol, acol, vc_mode == 2 ? COLOR.rgb : mat_emission, mwi_light_dir.xyz,
			mwi_light_diffuse.rgb, mwi_ambient.rgb, sh, li);
	else if (groundcover)
		mw_groundcover_lighting(wpos, wn, normalize(wpos - CAMERA_POSITION_WORLD), sh, li);
	else {
		mw_vertex_lighting(wpos, wn, dcol, acol, vc_mode == 2 ? COLOR.rgb : mat_emission, sh, li);
		if (MW_MAP_PASS)
			mw_map_lighting(normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz), dcol, acol, vc_mode == 2 ? COLOR.rgb : mat_emission, sh, li);
	}
	v_shaded = sh;
	v_lit = li;"""

## Oświetlenie na wierzchołek bez cienia słońca, wynik jako kolor bez cieniowania Godota (opcja vlit): cząsteczki
## („scene” – światła sceny) i efekty zaklęć („vfx” – otoczenie 1, 1, 1: configureSunAmbientOverride w addEffect;
## słońce i światła punktowe jak zwykle). Cząsteczki: normalna (0,3; 0,3; 0,3) ze stałej tablicy NifOsg::ParticleSystem.
static func _vlit_code(vlit: String, particle: bool) -> String:
	var c := VERTEX_LIT
	if particle:
		c = c.replace("vec3 wn = normalize(mw_nmat * NORMAL);", "vec3 wn = normalize(vec3(1.0, 1.0, -1.0));")
	return c.replace("mw_vertex_lighting(wpos, wn,", "mw_vertex_lighting_ex(%s, %s, wpos, wn," % [
		"vec3(1.0)" if vlit == "vfx" else "mw_ambient.rgb", "mw_particle_points" if particle else "1.0"])

## Bez cieniowania (StandardMaterial3D SHADING_MODE_UNSHADED: kolor albedo × tekstura × kolor wierzchołka).
const VERTEX_UNLIT := """	vec4 vcol = vc_mode == 1 ? COLOR : vec4(1.0);
	v_shaded = mat_diffuse.rgb * vcol.rgb;
	v_lit = v_shaded;
	v_alpha = mat_diffuse.a * vcol.a;
	v_preview = 0.0;"""

const LIGHT_FUNC := """
void light() {
	if (LIGHT_IS_DIRECTIONAL)
		SPECULAR_LIGHT += f_sun * ATTENUATION;
}
"""

## Dodatkowe tekstury NiTexturingProperty i mapa otoczenia NiTextureEffect (objects.vert / objects.frag OpenMW):
## dark (× przed testem alfa), detail (× 2), decal (mieszana alfą), env – mapa sferyczna dodawana po oświetleniu
## (np. szklane i hebanowe zbroje), z odchyleniem i jasnością z bump oraz maską gloss. Tylko w wariantach materiałów,
## które je mają (opcja „maps”: lista po przecinku; „2”–„4” – zestaw UV: UV2, CUSTOM0.xy, CUSTOM0.zw; „c” – bez powtarzania).
static func _maps_code(maps: String) -> Array:
	if maps.is_empty():
		return ["", "", ""]
	var uv := {}
	var decl := ""
	var vert := ""
	for m in maps.split(","):
		var name := m.trim_suffix("c").rstrip("234")
		uv[name] = "UV"
		if m.contains("2"):
			uv[name] = "UV2"
		elif m.contains("3"):
			uv[name] = "uv34.xy"
		elif m.contains("4"):
			uv[name] = "uv34.zw"
		if name != "glow":
			decl += "uniform sampler2D tex_%s : filter_linear_mipmap, %s;\n" % [name, "repeat_disable" if m.ends_with("c") else "repeat_enable"]
	if "uv34.xy" in uv.values() or "uv34.zw" in uv.values():
		decl += "varying vec4 uv34;\n"
		vert = "\tuv34 = CUSTOM0;\n"
	var frag := ""
	if uv.has("glow"):
		frag += "\tglow = texture(tex_glow, %s).rgb;\n" % uv.glow
	if uv.has("dark"):
		frag += "\tt *= texture(tex_dark, %s);\n" % uv.dark
	if uv.has("detail"):
		frag += "\tt.rgb *= texture(tex_detail, %s).rgb * 2.0;\n" % uv.detail
	if uv.has("decal"):
		frag += "\tvec4 dec = texture(tex_decal, %s);\n\tt.rgb = mix(t.rgb, dec.rgb, clamp(dec.a * v_alpha, 0.0, 1.0));\n" % uv.decal
	if uv.has("env"):
		decl += "varying vec2 env_uv;\nuniform vec4 bump_matrix = vec4(1.0, 0.0, 0.0, 1.0);\nuniform vec2 env_luma = vec2(0.0, 1.0);\n"
		vert += "\tvec3 ev = normalize((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);\n" \
			+ "\tvec3 er = reflect(ev, normalize(MODELVIEW_NORMAL_MATRIX * NORMAL));\n" \
			+ "\tenv_uv = er.xy / (2.0 * sqrt(er.x * er.x + er.y * er.y + (er.z + 1.0) * (er.z + 1.0))) + vec2(0.5);\n"
		frag += "\tvec2 euv = env_uv;\n\tvec3 env_k = vec3(1.0);\n"
		if uv.has("bump"):
			frag += "\tvec4 bmp = texture(tex_bump, %s);\n" % uv.bump \
				+ "\teuv += vec2(dot(bmp.rg, bump_matrix.xy), dot(bmp.rg, bump_matrix.zw));\n" \
				+ "\tenv_k *= clamp(bmp.b * env_luma.x + env_luma.y, 0.0, 1.0);\n"
		if uv.has("gloss"):
			frag += "\tenv_k *= texture(tex_gloss, %s).rgb;\n" % uv.gloss
		frag += "\tglow += texture(tex_env, euv).rgb * env_k;\n"
	return [decl, vert, frag]

## Opcja „maps” materiału (MWModelCache.attach_maps: meta mw_maps {slot: {tex, uv2, …}}).
static func maps_key(bm: BaseMaterial3D) -> String:
	if not bm.has_meta("mw_maps"):
		return ""
	var out := PackedStringArray()
	var maps: Dictionary = bm.get_meta("mw_maps")
	for slot in ["glow", "dark", "detail", "decal", "env", "bump", "gloss"]:
		if maps.has(slot) and (slot not in ["bump", "gloss"] or maps.has("env")):
			var k := int(maps[slot].get("uv", 0))
			out.append(slot + (str(k + 1) if k > 0 else "") + ("c" if bool(maps[slot].get("clamp", false)) else ""))
	return ",".join(out)

## Billboardy jak kod materiału standardowego Godota (BaseMaterial3D::_update_shader): 1 – BILLBOARD_ENABLED,
## 2 – BILLBOARD_FIXED_Y, 3 – BILLBOARD_PARTICLES (obrót z INSTANCE_CUSTOM.x), 4–6 – węzeł NiBillboardNode; skala węzła zachowana
## (billboard_keep_scale – BillboardCallback OpenMW). mw_model / mw_nmat – przekształcenie do świata po obrocie.
static func _billboard_code(mode: int, keep_scale: bool) -> String:
	var c := ""
	match mode:
		1:
			c = "\tMODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);\n"
		2:
			c = "\tMODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);\n"
		3:
			c = "\tmat4 mat_world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);\n" \
				+ "\tmat_world = mat_world * mat4(vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));\n" \
				+ "\tMODELVIEW_MATRIX = VIEW_MATRIX * mat_world;\n"
		4, 5, 6:
			# NiBillboardNode (OpenMW 0.52 nifosg/autotransform.cpp): dzieci węzła leżą w płaszczyźnie XY modelu MW
			# (Godot: X i −Z), czyli obrót węzła to osie MW x, y, z w świecie; n – oś y węzła (z jego obrotem bazowym)
			c = "\tvec3 bn = normalize(-MODEL_MATRIX[2].xyz);\n\tvec3 bz;\n\tvec3 by;\n"
			if mode == 5:                    # RotateAboutUp: tylko wokół osi y węzła, w stronę kamery
				c += "\tby = bn;\n\tbz = MAIN_CAM_INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;\n\tbz = normalize(bz - bn * dot(bn, bz) + vec3(1e-6));\n"
			elif mode == 6:                  # RigidFaceCamera: osie kamery, z w głąb ekranu
				c += "\tby = normalize(MAIN_CAM_INV_VIEW_MATRIX[1].xyz);\n\tbz = -normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);\n"
			else:                            # AlwaysFaceCamera: przodem do kamery, oś y – rzut n na płaszczyznę ekranu
				c += "\tbz = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);\n\tby = bn - bz * dot(bn, bz);\n" \
					+ "\tby = dot(by, by) > 1e-8 ? normalize(by) : normalize(MAIN_CAM_INV_VIEW_MATRIX[1].xyz);\n"
			c += "\tMODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(cross(by, bz), 0.0), vec4(bz, 0.0), vec4(-by, 0.0), MODEL_MATRIX[3]);\n"
		_:
			return "\tmat4 mw_model = MODEL_MATRIX;\n\tmat3 mw_nmat = MODEL_NORMAL_MATRIX;\n"
	if keep_scale:
		c += "\tMODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));\n"
	c += "\tMODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);\n"
	c += "\tmat4 mw_model = INV_VIEW_MATRIX * MODELVIEW_MATRIX;\n\tmat3 mw_nmat = mat3(mw_model);\n"
	return c

static var _shaders := {}
const ShaderPin := preload("res://scripts/mw/mw_shader_pin.gd")

## Opcje wariantu (poza trybem alfa, stroną i mgłą) – domyślne jak materiał z konwertera.
const DEFAULT_OPTS := {"unshaded": false, "billboard": 0, "keep_scale": true, "blend": "", "depth": "",
	"no_depth_test": false, "filter": "filter_linear_mipmap", "repeat": true, "fog_off": false, "maps": "",
	"vlit": "", "particle": false, "soft": false}

static func _opts(o: Dictionary) -> Dictionary:
	var r := DEFAULT_OPTS.duplicate()
	r.merge(o, true)
	return r

## Kod shadera dla wariantu: alpha – "opaque" | "test" | "blend" | "add"; cull – "back" | "front" | "disabled";
## opts – DEFAULT_OPTS (bez cieniowania, billboard, mieszanie, głębia, próbkowanie tekstury).
static func shader_code(alpha: String, cull: String, fog_effect: bool, opts := {}) -> String:
	var o := _opts(opts)
	var unshaded: bool = o.unshaded
	var blend := "blend_add" if alpha == "add" else "blend_mix"
	if String(o.blend) != "":
		blend = "blend_" + String(o.blend)
	var depth := "depth_draw_opaque" if alpha in ["opaque", "test"] else "depth_draw_never"
	if String(o.depth) != "":
		depth = "depth_draw_" + String(o.depth)
	var modes := [blend, "cull_" + cull, depth]
	if unshaded:
		modes.append("unshaded")
	else:
		# bez ambient_light_disabled: w rendererze Compatibility wyłączało także EMISSION (cała jasność MWLit poza
		# słońcem w light()); światło otoczenia Godota i odbicia zerowe przez ALBEDO = 0 i SPECULAR = 0
		modes.append("specular_disabled")
	if o.no_depth_test:
		modes.append("depth_test_disabled")
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if compat:
		fog_effect = false          # w Compatibility nie ma efektu kompozytora – mgła zawsze w shaderze (niżej)
	if fog_effect or o.fog_off or (compat and not unshaded):
		modes.append("fog_disabled")
	# słońce: przez light() kierunkowego (cień Godota) – gdy w scenie nie ma światła kierunkowego, od razu w emisji
	# podgląd postaci (v_preview): całe światło w emisji – bez cieni jak CharacterPreview (disableShadowsForStateSet)
	# i bez światła kierunkowego świata gry w light()
	var out := "if (mw_sun_dir.w > 0.5 && v_preview < 0.5) { EMISSION = shaded; f_sun = lit - shaded; } else { EMISSION = lit; f_sun = vec3(0.0); }"
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Compatibility: light() z SPECULAR_LIGHT daje inne natężenie niż w Forward+ (słońce ~1,4×, render_lit) –
		# słońce w emisji jak bez światła kierunkowego (bez cieni słońca na modelach MWLit w tym rendererze)
		# Compatibility: mgła środowiska Godota nie liczy jak fog.glsl (zakres, przestrzeń wyświetlana) – w shaderze
		out = "if (v_preview < 0.5 && !MW_MAP_PASS) { lit = mw_apply_fog(lit, VERTEX, %s, mw_cam); }\n\tEMISSION = mw_display(lit); f_sun = vec3(0.0);" % ("true" if alpha == "add" else "false")
	if unshaded:
		out = "ALBEDO = mw_display(lit);"
	if fog_effect and alpha in ["blend", "add"]:
		# przezroczyste: efekt kompozytora działa przed nimi – mgła fog.glsl w shaderze (przestrzeń wyświetlana).
		# Odwzorowanie mgły T jest nieliniowe, a cień słońca dochodzi w light(): EMISSION = T(shaded),
		# słońce = T(lit) − T(shaded) – dokładnie przy pełnym słońcu i w pełnym cieniu, pomiędzy liniowo.
		var add := "true" if alpha == "add" else "false"
		out = ("if (v_preview < 0.5 && !MW_MAP_PASS) { shaded = mw_apply_fog(shaded, VERTEX, %s, mw_cam); lit = mw_apply_fog(lit, VERTEX, %s, mw_cam); }\n\t" % [add, add]) + out
	if not unshaded:
		out = "ALBEDO = vec3(0.0);\n\tSPECULAR = 0.0;\n\tMETALLIC = 0.0;\n\t" + out
	# nieprzezroczysty: bez zapisu ALPHA (zapis – nawet 1,0 – przenosi materiał do przebiegu przezroczystego Godota,
	# rysowanego po wodzie: zanurzone skały widoczne nad taflą, ujęcie mur-mwlit 2026-12-15)
	var at := ""
	if alpha == "test":
		at = "\n\tALPHA = t.a * v_alpha;\n\tALPHA_SCISSOR_THRESHOLD = alpha_ref;"
	elif alpha != "opaque":
		at = "\n\tALPHA = t.a * v_alpha;"
		if not o.fog_off and not o.no_depth_test:
			at += "\n\tif (v_preview < 0.5 && !MW_MAP_PASS && (CAMERA_VISIBLE_LAYERS & 524288u) == 0u) ALPHA *= mw_behind_water(VERTEX, mw_cam);"
	var soft_decl := ""
	if o.soft:                                 # [Shaders] soft particles (lib/particle/soft.glsl)
		soft_decl = SOFT_UNIFORMS
		at += "\n\tif (v_preview < 0.5 && !MW_MAP_PASS) ALPHA *= mw_soft_fade(VERTEX, texture(mw_depth_tex, SCREEN_UV).r, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, soft_size, (CAMERA_VISIBLE_LAYERS & 524288u) != 0u);"
	var sampler := "%s, %s" % [String(o.filter), "repeat_enable" if o.repeat else "repeat_disable"]
	# pierwsza osoba (MWFirstPerson: fp_clip / fp_fov – jak use_z_clip_scale / use_fov_override w BaseMaterial3D)
	const FP := preload("res://scripts/mw/mw_first_person.gd")
	var mc := _maps_code(String(o.maps))
	var vert_light := VERTEX_LIT
	if unshaded:
		vert_light = VERTEX_UNLIT if String(o.vlit).is_empty() else _vlit_code(String(o.vlit), bool(o.particle))
	return SHADER_TEMPLATE % [", ".join(modes), sampler, FP.SHADER_UNIFORMS, String(mc[0]) + soft_decl, FP.SHADER_VERTEX,
		_billboard_code(int(o.billboard), bool(o.keep_scale)), vert_light, mc[1], mc[2],
		out, at, "" if unshaded else LIGHT_FUNC]

static func shader(alpha: String, cull: String, fog_effect: bool, opts := {}) -> Shader:
	var o := _opts(opts)
	var key := "%s|%s|%s|%s" % [alpha, cull, fog_effect, JSON.stringify(o, "", true)]
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = shader_code(alpha, cull, fog_effect, o)
		_shaders[key] = sh
	return _shaders[key]

## Czy materiał da się zastąpić (warianty obsługiwane przez shader). W buforze liniowym (MWGamma nieaktywny) bez
## billboardów, kontrolerów materiału, nietypowego mieszania i materiałów bez cieniowania – te zostają przy
## StandardMaterial3D Godota; w trybie gamma (bufor w wartościach gamma) zastępowane są wszystkie (MWGamma).
static func supported(bm: BaseMaterial3D, ex: Dictionary) -> bool:
	if bm == null:
		return false
	if preload("res://scripts/mw/mw_gamma.gd").active() or bm.has_meta("mw_node_billboard"):
		return true
	if bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return false
	if not (ex.get("mw_mat_controllers", []) as Array).is_empty():
		return false
	if bm.blend_mode not in [BaseMaterial3D.BLEND_MODE_MIX, BaseMaterial3D.BLEND_MODE_ADD]:
		return false
	if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return false
	return true

const _FILTERS := {
	BaseMaterial3D.TEXTURE_FILTER_NEAREST: "filter_nearest",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR: "filter_linear",
	BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS: "filter_nearest_mipmap",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: "filter_linear_mipmap",
	BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC: "filter_nearest_mipmap_anisotropic",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: "filter_linear_mipmap_anisotropic"}

## Wariant shadera odpowiadający materiałowi Godota: {alpha, cull, opts}.
static func variant_of(bm: BaseMaterial3D, unshaded: bool) -> Dictionary:
	ShaderPin.pin(bm)
	var alpha := "opaque"
	if bm.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
		alpha = "test"
	elif bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		alpha = "add"
	elif bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
		alpha = "blend"
	var cull := "back"
	if bm.cull_mode == BaseMaterial3D.CULL_DISABLED:
		cull = "disabled"
	elif bm.cull_mode == BaseMaterial3D.CULL_FRONT:
		cull = "front"
	var o := {"unshaded": unshaded}
	match bm.blend_mode:
		BaseMaterial3D.BLEND_MODE_SUB:
			o.blend = "sub"
		BaseMaterial3D.BLEND_MODE_MUL:
			o.blend = "mul"
		BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA:
			o.blend = "premul_alpha"
	if bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		o.billboard = int(bm.get_meta("mw_node_billboard", bm.billboard_mode))
		o.keep_scale = bm.billboard_keep_scale
	if bm.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS:
		o.depth = "always"
	elif bm.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED and alpha in ["opaque", "test"]:
		o.depth = "never"
	if bm.no_depth_test:
		o.no_depth_test = true
	o.filter = _FILTERS.get(bm.texture_filter, "filter_linear_mipmap")
	o.repeat = bm.texture_repeat
	if bm.disable_fog:
		o.fog_off = true
	o.maps = maps_key(bm)
	return {"alpha": alpha, "cull": cull, "opts": o}

## Odmiany używane przez modele gry (przegląd 7369 modeli danych gry, 2026-12-23): [alfa, strona, opcje].
const WARM_VARIANTS := [
	["opaque", "back", {}], ["opaque", "back", {"repeat": false}], ["opaque", "back", {"filter": "filter_linear"}],
	["opaque", "back", {"filter": "filter_nearest"}],
	["test", "back", {}], ["test", "back", {"repeat": false}], ["test", "disabled", {}],
	["blend", "back", {}], ["blend", "back", {"repeat": false}], ["blend", "back", {"filter": "filter_linear"}],
	["blend", "back", {"billboard": 1}], ["blend", "back", {"billboard": 3, "unshaded": true}],
	["add", "back", {}], ["add", "back", {"repeat": false}], ["add", "back", {"filter": "filter_linear"}],
	["add", "back", {"billboard": 1}], ["add", "back", {"billboard": 3, "unshaded": true}],
	["add", "back", {"billboard": 4, "unshaded": true, "vlit": "vfx"}],
	["blend", "back", {"billboard": 3, "unshaded": true, "vlit": "scene", "particle": true}],
	["add", "back", {"billboard": 3, "unshaded": true, "vlit": "scene", "particle": true}],
	["blend", "back", {"billboard": 3, "unshaded": true, "vlit": "vfx", "particle": true}],
	["add", "back", {"billboard": 3, "unshaded": true, "vlit": "vfx", "particle": true}]]

## Po jednym materiale na odmianę – do narysowania pod ekranem wczytywania (main._warm_shaders). Godot kompiluje
## shader dopiero przy pierwszym rysowaniu; przy pustej pamięci shaderów każda nowa odmiana spotkana w trakcie gry
## (np. pierwsza kolcza zbroja, głowa Argonianina) zatrzymywała ją na ok. 0,6 s (RTX 5090).
static func warm_materials(fog_effect: bool) -> Array:
	var out := []
	for v in WARM_VARIANTS:
		var sm := ShaderMaterial.new()
		sm.shader = shader(v[0], v[1], fog_effect, v[2])
		out.append(sm)
	return out

static func _finish(sm: ShaderMaterial, bm: BaseMaterial3D, v: Dictionary) -> void:
	if bm.albedo_texture != null:
		sm.set_shader_parameter("tex_albedo", bm.albedo_texture)
		sm.set_shader_parameter("has_tex", true)
	if not String((v.opts as Dictionary).get("maps", "")).is_empty():
		var maps: Dictionary = bm.get_meta("mw_maps")
		for slot in maps:
			sm.set_shader_parameter("tex_" + String(slot), maps[slot].tex)
		if maps.has("bump"):
			sm.set_shader_parameter("bump_matrix", maps.bump.get("matrix", Vector4(1, 0, 0, 1)))
			sm.set_shader_parameter("env_luma", maps.bump.get("luma", Vector2(0, 1)))
	sm.set_shader_parameter("uv1_scale", bm.uv1_scale)
	sm.set_shader_parameter("uv1_offset", bm.uv1_offset)
	sm.set_shader_parameter("alpha_ref", bm.alpha_scissor_threshold)
	sm.render_priority = bm.render_priority
	sm.set_meta("mw_lit", true)
	sm.set_meta("mw_lit_alpha", v.alpha)        # tryb alfa i strona – dla nakładek (poświata zaklęć, mw_glow)
	sm.set_meta("mw_lit_cull", v.cull)
	sm.set_meta("mw_lit_opts", v.opts)
	sm.set_meta("mw_lit_fog", v.get("fog_effect", false))
	if bm.has_meta("extras"):
		sm.set_meta("extras", bm.get_meta("extras"))

## ShaderMaterial z materiału glTF (NiMaterialProperty w extras mw_material; nifloader.cpp: diffuse/ambient domyślnie
## 1, kolory wierzchołków – AmbientAndDiffuse, gdy siatka je ma).
static func from_material(bm: BaseMaterial3D, ex: Dictionary, has_vc: bool, fog_effect: bool, opts := {}) -> ShaderMaterial:
	var v := variant_of(bm, bool(opts.get("unshaded", false)))
	(v.opts as Dictionary).merge(opts, true)
	v.fog_effect = fog_effect
	var sm := ShaderMaterial.new()
	sm.shader = shader(v.alpha, v.cull, fog_effect, v.opts)
	var mat: Dictionary = ex.get("mw_material", {})
	var dif: Array = mat.get("diffuse", [1.0, 1.0, 1.0])
	var amb: Array = mat.get("ambient", [1.0, 1.0, 1.0])
	var emi: Array = mat.get("emissive", [0.0, 0.0, 0.0])
	var a: float = float(mat.get("alpha", 1.0))
	if mat.is_empty():
		a = bm.albedo_color.a
	var d3 := Vector3(float(dif[0]), float(dif[1]), float(dif[2]))
	var a3 := Vector3(float(amb[0]), float(amb[1]), float(amb[2]))
	var e3 := Vector3(float(emi[0]), float(emi[1]), float(emi[2]))
	var vc_mode := 1 if has_vc and bool(ex.get("mw_vertex_colors", true)) else 0
	# applyMaterialProperties (konwerter: mw_color_mode / mw_light_emissive / mw_vc_missing; dane sprzed
	# 2026-12-17 bez tych pól – kolory wierzchołków AmbientAndDiffuse jak dotąd)
	if ex.has("mw_color_mode") and has_vc:
		vc_mode = {"off": 0, "amb_diff": 1, "emission": 2}.get(String(ex["mw_color_mode"]), vc_mode)
	if bool(ex.get("mw_light_emissive", false)):          # LightMode_Emissive: diffuse (0, 0, 0, a), ambient 0
		d3 = Vector3.ZERO
		a3 = Vector3.ZERO
	match String(ex.get("mw_vc_missing", "")):            # tryb z kolorami bez kolorów: kolor domyślny
		"amb_diff":
			d3 = Vector3.ONE
			a3 = Vector3.ONE
			a = 1.0
		"emission":
			e3 = Vector3.ONE
	if vc_mode == 1 and bool(opts.get("particle", false)):
		a = 1.0                              # getDiffuseColor: alfa z koloru cząsteczki, nie z materiału
	sm.set_shader_parameter("mat_diffuse", Vector4(d3.x, d3.y, d3.z, a))
	sm.set_shader_parameter("mat_ambient", a3)
	sm.set_shader_parameter("mat_emission", e3)
	sm.set_shader_parameter("vc_mode", vc_mode)
	if bm.emission_enabled and bm.emission_texture != null:
		sm.set_shader_parameter("tex_glow", bm.emission_texture)
		sm.set_shader_parameter("has_glow", true)
	_finish(sm, bm, v)
	return sm

## Materiał bez cieniowania (StandardMaterial3D SHADING_MODE_UNSHADED): kolor albedo × tekstura × kolor
## wierzchołka (vertex_color_use_as_albedo) – w wartościach gamma, bez dekodowania sRGB (MWGamma).
static func unlit(bm: BaseMaterial3D, fog_effect: bool) -> ShaderMaterial:
	if bm.has_meta("mw_particle"):
		return _particle(bm, fog_effect)
	var v := variant_of(bm, true)
	v.fog_effect = fog_effect
	var sm := ShaderMaterial.new()
	sm.shader = shader(v.alpha, v.cull, fog_effect, v.opts)
	var c := bm.albedo_color
	sm.set_shader_parameter("mat_diffuse", Vector4(c.r, c.g, c.b, c.a))
	sm.set_shader_parameter("vc_mode", 1 if bm.vertex_color_use_as_albedo else 0)
	_finish(sm, bm, v)
	return sm

const SOFT_UNIFORMS := "uniform sampler2D mw_depth_tex : hint_depth_texture, repeat_disable, filter_nearest;\nuniform float soft_size = 0.1;\n"

## [Shaders] soft particles (domyślnie wyłączone jak w OpenMW): materiały cząsteczek NIF wtapiane w geometrię i taflę wody.
static var soft_particles := false

## Materiał cząsteczek z miękką krawędzią albo bez – według ustawienia (size – rozmiar cząsteczki w m, getSizeRange().maximum).
static func soft_variant(m: Material, size: float) -> Material:
	if m is StandardMaterial3D:                    # bufor liniowy (Compatibility): odpowiednik Godota
		(m as StandardMaterial3D).proximity_fade_enabled = soft_particles
		(m as StandardMaterial3D).proximity_fade_distance = maxf(size * 0.33, 0.001)
		return m
	if not (m is ShaderMaterial and m.has_meta("mw_lit")):
		return m
	var cur: bool = bool((m.get_meta("mw_lit_opts", {}) as Dictionary).get("soft", false))
	var out := m if cur == soft_particles else with_opts(m as ShaderMaterial, {"soft": soft_particles})
	if soft_particles:
		(out as ShaderMaterial).set_shader_parameter("soft_size", size)
	return out

## Zmiana ustawienia w trakcie gry: cząsteczki istniejących obiektów.
static func apply_soft_particles(root: Node, on: bool) -> void:
	if soft_particles == on:
		return
	soft_particles = on
	for n in root.find_children("*", "CPUParticles3D", true, false):
		_soft_node(n as CPUParticles3D)

static func _soft_node(cp: CPUParticles3D) -> void:
	var q := cp.mesh as QuadMesh
	if q != null and cp.has_meta("mw_particles") and q.material != null:
		q.material = soft_variant(q.material, q.size.x * 0.5)

## Cząsteczki NIF (meta mw_particle: {material, vc_mode} z konwertera): NiMaterialProperty i kolor cząsteczki jako
## kolor wierzchołka – tryby jak applyDrawableProperties (AmbientAndDiffuse / Emission / None).
static func _particle(bm: BaseMaterial3D, fog_effect: bool) -> ShaderMaterial:
	var p: Dictionary = bm.get_meta("mw_particle")
	var ex := {"mw_material": p.get("material", {}), "mw_vertex_colors": true}
	match String(p.get("vc_mode", "amb_diff")):
		"off":
			ex["mw_color_mode"] = "off"
		"emission":
			ex["mw_color_mode"] = "emission"
		"emissive_light":
			ex["mw_color_mode"] = "off"
			ex["mw_light_emissive"] = true
	return from_material(bm, ex, true, fog_effect, {"unshaded": true, "vlit": "scene", "particle": true})

## Materiał Godota → materiał bufora gamma (MWGamma aktywny); w buforze liniowym – bez zmian. unshaded – efekty
## (MWVfx: białe otoczenie) niezależnie od trybu materiału. Wyniki zapamiętywane (materiały wspólne zostają wspólne).
static var _gamma_cache := {}
static func gamma_material(m: Material, has_vc := true, unshaded := false) -> Material:
	if not preload("res://scripts/mw/mw_gamma.gd").active() or not (m is BaseMaterial3D):
		return m
	var key := "%d|%s|%s" % [m.get_instance_id(), has_vc, unshaded]
	if _gamma_cache.has(key) and is_instance_valid(_gamma_cache[key]):
		return _gamma_cache[key]
	var bm := m as BaseMaterial3D
	var fog_fx: bool = preload("res://scripts/mw/mw_fog_effect.gd").in_use
	var out: ShaderMaterial
	if unshaded or bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		out = unlit(bm, fog_fx)
	else:
		var ex: Dictionary = bm.get_meta("extras", {}) if bm.has_meta("extras") else {}
		out = from_material(bm, ex, has_vc, fog_fx)
	if bm.next_pass != null:
		out.next_pass = gamma_material(bm.next_pass, has_vc, unshaded)
	_gamma_cache[key] = out
	stats.converted += 1
	return out

## Kopia materiału MWLit z innym wariantem (opcje scalane z obecnymi).
static func with_opts(sm: ShaderMaterial, opts: Dictionary) -> ShaderMaterial:
	var o: Dictionary = (sm.get_meta("mw_lit_opts", {}) as Dictionary).duplicate()
	o.merge(opts, true)
	var out := sm.duplicate() as ShaderMaterial
	out.shader = shader(String(sm.get_meta("mw_lit_alpha", "opaque")), String(sm.get_meta("mw_lit_cull", "back")),
		bool(sm.get_meta("mw_lit_fog", false)), o)
	out.set_meta("mw_lit_opts", o)
	return out

## Efekt zaklęcia: materiał z otoczeniem 1 (Animation::addEffect, EffectManager::addEffect – useAmbientLight).
static func vfx_material(m: Material) -> Material:
	if not (m is ShaderMaterial and m.has_meta("mw_lit")):
		return m
	var o: Dictionary = m.get_meta("mw_lit_opts", {})
	if String(o.get("vlit", "")) == "vfx" or (bool(o.get("unshaded", false)) and String(o.get("vlit", "")).is_empty()):
		return m
	var key := "vfx|%d" % m.get_instance_id()
	if not _gamma_cache.has(key) or not is_instance_valid(_gamma_cache[key]):
		_gamma_cache[key] = with_opts(m, {"unshaded": true, "vlit": "vfx"})
	return _gamma_cache[key]

## Cząsteczki, których światło liczy gra (opady – MWPrecip._light_effect): wariant bez oświetlenia, kolor cząsteczki ×
## mat_diffuse. Zawsze kopia.
static func plain_material(m: Material) -> Material:
	if not (m is ShaderMaterial and m.has_meta("mw_lit")):
		return m.duplicate()
	var out := with_opts(m as ShaderMaterial, {"unshaded": true, "vlit": "", "particle": false})
	out.set_shader_parameter("vc_mode", 1)
	return out

## Kolor materiału bez cieniowania (albedo_color / mat_diffuse) – dla materiałów Godota i MWLit.
static func set_color(m: Material, c: Color) -> void:
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).albedo_color = c
	elif m is ShaderMaterial and m.has_meta("mw_lit"):
		(m as ShaderMaterial).set_shader_parameter("mat_diffuse", Vector4(c.r, c.g, c.b, c.a))

## Tryb oświetlenia modeli: "godot" (StandardMaterial3D) albo "openmw" (MWLit); only_models – podciągi ścieżek
## modeli (małe litery) objętych MWLit w prototypie (puste – wszystkie).
static var mode := "godot"
static var only_models := PackedStringArray()
## CharacterPreview (OpenMW characterpreview.cpp): podgląd postaci oświetlony światłem kierunkowym podglądu
## (Inventory_DirectionalDiffuse, kierunek do światła w układzie świata podglądu) i otoczeniem modelu oświetlenia
## (Inventory_DirectionalAmbient) – bez świateł punktowych, słońca i mgły świata (zmienne globalne MWLit dotyczą
## świata gry). Materiały MWLit geometrii pod `root` zastępowane kopiami z parametrami podglądu (nadpisania
## powierzchni – ścieżki animacji kontrolerów materiału wskazują te same miejsca). Zwraca liczbę zmienionych.
static func set_preview_lighting(root: Node, to_light: Vector3, diffuse: Color, ambient: Color) -> int:
	var n := 0
	var geoms: Array = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		geoms.append(root)
	var d := to_light.normalized()
	var params := {"mwi_light_dir": Vector4(d.x, d.y, d.z, 1.0),
		"mwi_light_diffuse": Vector4(diffuse.r, diffuse.g, diffuse.b, 1.0),
		"mwi_ambient": Vector4(ambient.r, ambient.g, ambient.b, 1.0)}
	var cache := {}
	for g in geoms:
		var gi := g as GeometryInstance3D
		if gi.material_override != null:
			var mo := _preview_mat(gi.material_override, params, cache)
			if mo != gi.material_override:
				gi.material_override = mo
				n += 1
			continue
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi := gi as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				var pm := _preview_mat(m, params, cache)
				if pm != m:
					mi.set_surface_override_material(si, pm)
					n += 1
	return n

static func _preview_mat(m: Material, params: Dictionary, cache: Dictionary) -> Material:
	if not (m is ShaderMaterial and m.has_meta("mw_lit")):
		return m
	if m.get_meta("mw_preview", false):
		for k in params:
			(m as ShaderMaterial).set_shader_parameter(k, params[k])
		return m
	var key := m.get_instance_id()
	if not cache.has(key):
		var c := (m as ShaderMaterial).duplicate() as ShaderMaterial
		for k in params:
			c.set_shader_parameter(k, params[k])
		c.set_meta("mw_preview", true)
		cache[key] = c
	return cache[key]

## Parametry światła podglądu z fallbacków Morrowind.ini (Inventory_Directional*): fb(klucz) → tekst wartości.
## to_light – kierunek do światła w osiach Godota: MW (−cos az · sin alt, sin az · sin alt, cos alt) → (x, z, −y).
static func preview_params(fb: Callable) -> Dictionary:
	var f := func(k: String, d: float) -> float:
		var v := String(fb.call(k))
		return float(v) if v.is_valid_float() else d
	var az := deg_to_rad(f.call("Inventory_DirectionalRotationX", 110.0))
	var alt := deg_to_rad(f.call("Inventory_DirectionalRotationY", 90.0))
	var mw := Vector3(-cos(az) * sin(alt), sin(az) * sin(alt), cos(alt))
	return {"to_light": Vector3(mw.x, mw.z, -mw.y).normalized(),
		"diffuse": Color(f.call("Inventory_DirectionalDiffuseR", 1.0), f.call("Inventory_DirectionalDiffuseG", 1.0), f.call("Inventory_DirectionalDiffuseB", 1.0)),
		"ambient": Color(f.call("Inventory_DirectionalAmbientR", 0.0), f.call("Inventory_DirectionalAmbientG", 0.0), f.call("Inventory_DirectionalAmbientB", 0.0))}

## Tekstura bazowa materiału (StandardMaterial3D albo MWLit) – nakładki i podglądy biorą ją z obu rodzajów.
static func albedo_texture(m: Material) -> Texture2D:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_texture
	if m is ShaderMaterial and m.has_meta("mw_lit") and (m as ShaderMaterial).get_shader_parameter("has_tex") == true:
		return (m as ShaderMaterial).get_shader_parameter("tex_albedo")
	return null

## Modele zawsze przy StandardMaterial3D: efekty zaklęć (meshes/e/ – MWVfx podmienia teksturę i włącza białe
## otoczenie na materiałach Godota) i modele nieba (meshes/sky_* – wypiekane do map nieba własnym shaderem).
const EXCLUDED := ["meshes/e/", "meshes/sky_"]

## Etap 1 wdrożenia (2026-12-15): kategorie porównane z OpenMW 0.51 na RTX 5090 (dzień, świt, noc, wnętrze z wieloma
## światłami – zgodność ≤ 2/255 w mierzonych obszarach): teren i roślinność gruntowa, budowle i elementy wnętrz
## (meshes/x, meshes/i), flora i skały (meshes/f), światła (meshes/l), przedmioty (meshes/m, meshes/o).
## Postacie, pancerze, ubrania, broń i stworzenia – nadal StandardMaterial3D do porównania ujęciami postaci.
const PHASE1 := ["terrain", "flora", "meshes/x/", "meshes/i/", "meshes/f/", "meshes/l/", "meshes/m/", "meshes/o/"]
static var stats := {"converted": 0, "kept": 0}

static func enabled_for(glb_rel: String) -> bool:
	if mode != "openmw":
		return false
	var p := glb_rel.to_lower()
	for e in EXCLUDED:
		if p.begins_with(e) or p.contains("/" + e):
			return false
	if only_models.is_empty():
		return true
	for s in only_models:
		if p.contains(String(s).to_lower()):
			return true
	return false

## Materiały powierzchni siatek modelu (zasoby wspólne sceny – zmiana obejmuje wszystkie instancje). W trybie gamma
## (MWGamma) także materiały nadpisane w węzłach (kontrolery materiału), cząsteczki i efekty (meshes/e/ – bez
## cieniowania, jak MWVfx) – wtedy zwraca nową scenę (właściwości węzłów i ścieżki animacji kontrolerów).
static func apply_packed(ps: PackedScene, glb_rel: String) -> PackedScene:
	if ps == null:
		return ps
	var gamma: bool = preload("res://scripts/mw/mw_gamma.gd").active()
	var p := glb_rel.to_lower()
	var vfx := p.begins_with("meshes/e/") or p.contains("/meshes/e/")
	if gamma and (p.begins_with("meshes/sky_") or p.contains("/meshes/sky_")):
		return ps                       # modele nieba – tylko wypiekane do map nieba (tekstury, własny shader)
	if not gamma and not enabled_for(glb_rel):
		return ps
	var inst := ps.instantiate()
	if inst == null:
		return ps
	var changed := apply_node(inst, vfx)
	var out := ps
	if changed:
		MWModelCache._own(inst, inst)
		var fresh := PackedScene.new()
		if fresh.pack(inst) == OK:
			out = fresh
	inst.free()
	return out

## Zwraca true, gdy zmieniono właściwości węzłów (nadpisane materiały, ścieżki animacji) – wymagane ponowne
## spakowanie sceny. force_unshaded – efekty zaklęć (MWVfx: białe otoczenie zamiast cieniowania sceną).
static func apply_node(root: Node, force_unshaded := false) -> bool:
	var fog_fx: bool = preload("res://scripts/mw/mw_fog_effect.gd").in_use
	var gamma: bool = preload("res://scripts/mw/mw_gamma.gd").active()
	var changed := false
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.push_front(root)
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.has_meta("mw_collision_only"):
			continue
		if not gamma and _has_uv_controller(mi):
			stats.kept += mi.mesh.get_surface_count()     # NiUVController animuje uv1_offset materiału BaseMaterial3D
			continue
		for s in mi.mesh.get_surface_count():
			var has_vc: bool = (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0
			var m := mi.mesh.surface_get_material(s)
			if not (m is ShaderMaterial and m.has_meta("mw_lit")):
				var bm := m as BaseMaterial3D
				_mark_node_billboard(bm)
				var ex: Dictionary = bm.get_meta("extras", {}) if bm != null and bm.has_meta("extras") else {}
				if not supported(bm, ex):
					stats.kept += 1
					if bm != null:
						ShaderPin.pin(bm)
				else:
					mi.mesh.surface_set_material(s, _convert(bm, ex, has_vc, fog_fx, force_unshaded))
					stats.converted += 1
			if gamma:
				var ov := mi.get_surface_override_material(s)
				if ov is BaseMaterial3D:
					_mark_node_billboard(ov)
					var oex: Dictionary = ov.get_meta("extras", {}) if ov.has_meta("extras") else {}
					mi.set_surface_override_material(s, _convert(ov, oex, has_vc, fog_fx, force_unshaded))
					stats.converted += 1
					changed = true
		if gamma and mi.material_override is BaseMaterial3D:
			mi.material_override = gamma_material(mi.material_override, true, force_unshaded)
			changed = true
	if gamma:
		for n in root.find_children("*", "CPUParticles3D", true, false):
			var cp := n as CPUParticles3D
			var q := cp.mesh as PrimitiveMesh
			if q != null and q.material is BaseMaterial3D:
				q.material = gamma_material(q.material, true, true)
				stats.converted += 1
			if soft_particles:
				_soft_node(cp)
			if cp.material_override is BaseMaterial3D:
				cp.material_override = gamma_material(cp.material_override, true, true)
				changed = true
		if _retarget_controllers(root):
			changed = true
	return changed

## Billboard materiału siatki modelu pochodzi z NiBillboardNode (MWModelCache._fix_materials; także w scenach
## wypieczonych wcześniej, bez oznaczenia) – obrót osi węzła NIF, nie kwadratu XY Godota (cząsteczki).
static func _mark_node_billboard(bm: BaseMaterial3D) -> void:
	if bm != null and bm.billboard_mode in [BaseMaterial3D.BILLBOARD_ENABLED, BaseMaterial3D.BILLBOARD_FIXED_Y] \
			and not bm.has_meta("mw_node_billboard"):
		bm.set_meta("mw_node_billboard", 5 if bm.billboard_mode == BaseMaterial3D.BILLBOARD_FIXED_Y else 4)

static func _convert(bm: BaseMaterial3D, ex: Dictionary, has_vc: bool, fog_fx: bool, force_unshaded: bool) -> ShaderMaterial:
	var out: ShaderMaterial
	if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		out = unlit(bm, fog_fx)
	elif force_unshaded:                       # efekty zaklęć: oświetlenie z otoczeniem 1 (addEffect)
		out = from_material(bm, ex, has_vc, fog_fx, {"unshaded": true, "vlit": "vfx"})
	else:
		out = from_material(bm, ex, has_vc, fog_fx)
	if bm.next_pass != null:
		out.next_pass = gamma_material(bm.next_pass, has_vc, force_unshaded)
	return out

## Ścieżki animacji kontrolerów materiału (MWControllers: alpha, color, flip, uv – właściwości BaseMaterial3D
## nadpisanego materiału powierzchni) przepisane na parametry MWLit: mat_diffuse (alfa i diffuse), mat_emission,
## tex_albedo, uv1_offset. Klucze kolorów zachowują część materiału nieanimowaną przez kontroler (NiAlphaController –
## kolor diffuse, NiMaterialColorController – alfa).
const _CTL_PROPS := {"albedo_color": "mat_diffuse", "emission": "mat_emission", "albedo_texture": "tex_albedo",
	"uv1_offset": "uv1_offset"}

static func _retarget_controllers(root: Node) -> bool:
	var changed := false
	for ap_node in root.find_children("*", "AnimationPlayer", true, false):
		var ap := ap_node as AnimationPlayer
		var base := ap.get_node_or_null(ap.root_node)
		if base == null:
			continue
		var kind := String(ap.name).get_slice("_", 1)          # MWCtl_<rodzaj>_N
		for lib_name in ap.get_animation_library_list():
			var lib := ap.get_animation_library(lib_name)
			for an in lib.get_animation_list():
				var a := lib.get_animation(an)
				for t in a.get_track_count():
					if a.track_get_type(t) != Animation.TYPE_VALUE:
						continue
					var path := a.track_get_path(t)
					if path.get_subname_count() != 2:
						continue
					var slot := String(path.get_subname(0))
					var prop := String(path.get_subname(1))
					if not slot.begins_with("surface_material_override/") or not _CTL_PROPS.has(prop):
						continue
					var target := base.get_node_or_null(NodePath(String(path).get_slice(":", 0)))
					if not (target is MeshInstance3D):
						continue
					var sm := (target as MeshInstance3D).get_surface_override_material(int(slot.get_slice("/", 1)))
					if not (sm is ShaderMaterial and sm.has_meta("mw_lit")):
						continue
					_retarget_track(a, t, path, slot, prop, kind, sm as ShaderMaterial)
					changed = true
	return changed

static func _retarget_track(a: Animation, t: int, path: NodePath, slot: String, prop: String, kind: String,
		sm: ShaderMaterial) -> void:
	var node_part := String(path).get_slice(":", 0)
	a.track_set_path(t, NodePath("%s:%s:shader_parameter/%s" % [node_part, slot, _CTL_PROPS[prop]]))
	var so: Dictionary = sm.get_meta("mw_lit_opts", {})
	var unshaded := bool(so.get("unshaded", false)) and String(so.get("vlit", "")).is_empty()
	var d: Vector4 = sm.get_shader_parameter("mat_diffuse") if sm.get_shader_parameter("mat_diffuse") != null else Vector4.ONE
	for k in a.track_get_key_count(t):
		var v = a.track_get_key_value(t, k)
		match prop:
			"albedo_color":
				var c := v as Color
				if unshaded:
					v = Vector4(c.r, c.g, c.b, c.a)
				elif kind == "alpha":
					v = Vector4(d.x, d.y, d.z, c.a)
				else:
					v = Vector4(c.r, c.g, c.b, d.w)
			"emission":
				var c2 := v as Color
				v = Vector3(c2.r, c2.g, c2.b)
		a.track_set_key_value(t, k, v)
	if prop == "albedo_texture":
		sm.set_shader_parameter("has_tex", true)

static func _has_uv_controller(mi: Node) -> bool:
	var ex = mi.get_meta("extras") if mi.has_meta("extras") else {}
	if not (ex is Dictionary):
		return false
	for c in (ex as Dictionary).get("mw_controllers", []):
		if c is Dictionary and String(c.get("type", "")) == "uv":
			return true
	return false

## Shader terenu: oświetlany jak OpenMW (mw_terrain_lit), gdy tryb „openmw” obejmuje teren („terrain” na liście
## lub lista pusta); inaczej podany (dotychczasowy).
static func terrain_base(base: Shader) -> Shader:
	if enabled_for("terrain"):
		return preload("res://shaders/mw_terrain_lit.gdshader")
	return base
