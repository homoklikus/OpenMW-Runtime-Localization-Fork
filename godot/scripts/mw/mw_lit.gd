
extends RefCounted
## Materiał oświetlany jak OpenMW 0.51 (shaders/mw_lighting.gdshaderinc): oświetlenie na wierzchołek w przestrzeni
## gamma, tekstura × światło, emisja i mapa poświaty po oświetleniu, alfa (mieszanie, addytywne, test).
## Wyjście: EMISSION = część bez słońca, część słońca przez light() kierunkowego (ATTENUATION – cień Godota).
## Warianty: tryb alfa × strona × mgła (efekt kompozytora dla nieprzezroczystych). Materiały, których shader nie
## obsługuje (billboard, kontrolery materiału, nietypowe mieszanie), zostają StandardMaterial3D.

const SHADER_TEMPLATE := """shader_type spatial;
render_mode %s, %s, %s, specular_disabled, ambient_light_disabled%s;
#include "res://shaders/mw_lighting.gdshaderinc"

uniform sampler2D tex_albedo : filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform sampler2D tex_glow : filter_linear_mipmap, repeat_enable;
uniform bool has_glow = false;
uniform vec4 mat_diffuse = vec4(1.0);     // NiMaterialProperty: diffuse (rgb) i alfa
uniform vec3 mat_ambient = vec3(1.0);
uniform vec3 mat_emission = vec3(0.0);
uniform int vc_mode = 0;                  // 0 – bez kolorów wierzchołków, 1 – AmbientAndDiffuse, 2 – Emission
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform float alpha_ref = 0.5;
uniform bool groundcover = false;         // shader groundcover OpenMW (roślinność gruntowa)
// podgląd postaci (MWLit.set_preview_lighting): w > 0,5 – światło i otoczenie podglądu zamiast świata
instance uniform vec4 mwi_light_dir = vec4(0.0);
instance uniform vec4 mwi_light_diffuse = vec4(0.0);
instance uniform vec4 mwi_ambient = vec4(0.0);
varying float v_preview;
%s
varying vec3 v_shaded;
varying vec3 v_lit;
varying float v_alpha;
varying vec3 f_sun;                       // fragment → light(): udział słońca (liniowo)

void vertex() {
%s
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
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
	else
		mw_vertex_lighting(wpos, wn, dcol, acol, vc_mode == 2 ? COLOR.rgb : mat_emission, sh, li);
	v_shaded = sh;
	v_lit = li;
}

void fragment() {
	vec4 t = has_tex ? texture(tex_albedo, UV) : vec4(1.0);
	vec3 glow = has_glow ? texture(tex_glow, UV).rgb : vec3(0.0);
	vec3 shaded = mw_to_scene(t.rgb * v_shaded + glow);
	vec3 lit = mw_to_scene(t.rgb * v_lit + glow);
	ALBEDO = vec3(0.0);
	%s%s
}

void light() {
	if (LIGHT_IS_DIRECTIONAL)
		SPECULAR_LIGHT += f_sun * ATTENUATION;
}
"""

static var _shaders := {}

## Kod shadera dla wariantu: alpha – "opaque" | "test" | "blend" | "add"; cull – "back" | "front" | "disabled".
static func shader_code(alpha: String, cull: String, fog_effect: bool) -> String:
	var blend := "blend_add" if alpha == "add" else "blend_mix"
	var depth := "depth_draw_opaque" if alpha in ["opaque", "test"] else "depth_draw_never"
	var fog := ", fog_disabled" if fog_effect else ""
	# słońce: przez light() kierunkowego (cień Godota) – gdy w scenie nie ma światła kierunkowego, od razu w emisji
	# podgląd postaci (v_preview): całe światło w emisji – bez cieni jak CharacterPreview (disableShadowsForStateSet)
	# i bez światła kierunkowego świata gry w light()
	var out := "if (mw_sun_dir.w > 0.5 && v_preview < 0.5) { EMISSION = shaded; f_sun = lit - shaded; } else { EMISSION = lit; f_sun = vec3(0.0); }"
	if fog_effect and alpha in ["blend", "add"]:
		# przezroczyste: efekt kompozytora działa przed nimi – mgła fog.glsl w shaderze (przestrzeń wyświetlana).
		# Odwzorowanie mgły T jest nieliniowe, a cień słońca dochodzi w light(): EMISSION = T(shaded),
		# słońce = T(lit) − T(shaded) – dokładnie przy pełnym słońcu i w pełnym cieniu, pomiędzy liniowo.
		var add := "true" if alpha == "add" else "false"
		out = ("if (v_preview < 0.5) { shaded = mw_apply_fog(shaded, VERTEX, %s); lit = mw_apply_fog(lit, VERTEX, %s); }\n\t" % [add, add]) + out
	# nieprzezroczysty: bez zapisu ALPHA (zapis – nawet 1,0 – przenosi materiał do przebiegu przezroczystego Godota,
	# rysowanego po wodzie: zanurzone skały widoczne nad taflą, ujęcie mur-mwlit 2026-12-15)
	var at := ""
	if alpha == "test":
		at = "\n\tALPHA = t.a * v_alpha;\n\tALPHA_SCISSOR_THRESHOLD = alpha_ref;"
	elif alpha != "opaque":
		at = "\n\tALPHA = t.a * v_alpha;"
	# pierwsza osoba (MWFirstPerson: fp_clip / fp_fov – jak use_z_clip_scale / use_fov_override w BaseMaterial3D)
	const FP := preload("res://scripts/mw/mw_first_person.gd")
	return SHADER_TEMPLATE % [blend, "cull_" + cull, depth, fog, FP.SHADER_UNIFORMS, FP.SHADER_VERTEX, out, at]

static func shader(alpha: String, cull: String, fog_effect: bool) -> Shader:
	var key := "%s|%s|%s" % [alpha, cull, fog_effect]
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = shader_code(alpha, cull, fog_effect)
		_shaders[key] = sh
	return _shaders[key]

## Czy materiał da się zastąpić (warianty obsługiwane przez shader).
static func supported(bm: BaseMaterial3D, ex: Dictionary) -> bool:
	if bm == null or bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return false
	if not (ex.get("mw_mat_controllers", []) as Array).is_empty():
		return false
	if bm.blend_mode not in [BaseMaterial3D.BLEND_MODE_MIX, BaseMaterial3D.BLEND_MODE_ADD]:
		return false
	if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return false
	return true

## ShaderMaterial z materiału glTF (NiMaterialProperty w extras mw_material; nifloader.cpp: diffuse/ambient domyślnie
## 1, kolory wierzchołków – AmbientAndDiffuse, gdy siatka je ma).
static func from_material(bm: BaseMaterial3D, ex: Dictionary, has_vc: bool, fog_effect: bool) -> ShaderMaterial:
	var alpha := "opaque"
	if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		alpha = "test"
	elif bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		alpha = "add"
	elif bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		alpha = "blend"
	var cull := "back"
	if bm.cull_mode == BaseMaterial3D.CULL_DISABLED:
		cull = "disabled"
	elif bm.cull_mode == BaseMaterial3D.CULL_FRONT:
		cull = "front"
	var sm := ShaderMaterial.new()
	sm.shader = shader(alpha, cull, fog_effect)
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
	sm.set_shader_parameter("mat_diffuse", Vector4(d3.x, d3.y, d3.z, a))
	sm.set_shader_parameter("mat_ambient", a3)
	sm.set_shader_parameter("mat_emission", e3)
	sm.set_shader_parameter("vc_mode", vc_mode)
	if bm.albedo_texture != null:
		sm.set_shader_parameter("tex_albedo", bm.albedo_texture)
		sm.set_shader_parameter("has_tex", true)
	if bm.emission_enabled and bm.emission_texture != null:
		sm.set_shader_parameter("tex_glow", bm.emission_texture)
		sm.set_shader_parameter("has_glow", true)
	sm.set_shader_parameter("uv1_scale", bm.uv1_scale)
	sm.set_shader_parameter("uv1_offset", bm.uv1_offset)
	sm.set_shader_parameter("alpha_ref", bm.alpha_scissor_threshold)
	sm.render_priority = bm.render_priority
	sm.set_meta("mw_lit", true)
	sm.set_meta("mw_lit_alpha", alpha)          # tryb alfa i strona – dla nakładek (poświata zaklęć, mw_glow)
	sm.set_meta("mw_lit_cull", cull)
	if bm.has_meta("extras"):
		sm.set_meta("extras", bm.get_meta("extras"))
	return sm

## Tryb oświetlenia modeli: "godot" (StandardMaterial3D) albo "openmw" (MWLit); only_models – podciągi ścieżek
## modeli (małe litery) objętych MWLit w prototypie (puste – wszystkie).
static var mode := "godot"
static var only_models := PackedStringArray()
## CharacterPreview (OpenMW characterpreview.cpp): podgląd postaci oświetlony światłem kierunkowym podglądu
## (Inventory_DirectionalDiffuse, kierunek do światła w układzie świata podglądu) i otoczeniem modelu oświetlenia
## (Inventory_DirectionalAmbient) – bez świateł punktowych, słońca i mgły świata (zmienne globalne MWLit dotyczą
## świata gry). Ustawia parametry instancji na wszystkich geometriach z materiałem MWLit pod `root`.
static func set_preview_lighting(root: Node, to_light: Vector3, diffuse: Color, ambient: Color) -> int:
	var n := 0
	var geoms: Array = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		geoms.append(root)
	var d := to_light.normalized()
	for g in geoms:
		var gi := g as GeometryInstance3D
		if not _uses_mwlit(gi):
			continue
		gi.set_instance_shader_parameter("mwi_light_dir", Vector4(d.x, d.y, d.z, 1.0))
		gi.set_instance_shader_parameter("mwi_light_diffuse", Vector4(diffuse.r, diffuse.g, diffuse.b, 1.0))
		gi.set_instance_shader_parameter("mwi_ambient", Vector4(ambient.r, ambient.g, ambient.b, 1.0))
		n += 1
	return n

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

static func _uses_mwlit(gi: GeometryInstance3D) -> bool:
	if gi.material_override != null:
		return gi.material_override.has_meta("mw_lit")
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
		var mi := gi as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m != null and m.has_meta("mw_lit"):
				return true
	return false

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

## Materiały powierzchni siatek modelu (zasoby wspólne sceny – zmiana obejmuje wszystkie instancje).
static func apply_packed(ps: PackedScene, glb_rel: String) -> void:
	if ps == null or not enabled_for(glb_rel):
		return
	var inst := ps.instantiate()
	if inst == null:
		return
	apply_node(inst)
	inst.free()

static func apply_node(root: Node) -> void:
	var fog_fx: bool = preload("res://scripts/mw/mw_fog_effect.gd").in_use
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.has_meta("mw_collision_only"):
			continue
		if _has_uv_controller(mi):
			stats.kept += mi.mesh.get_surface_count()     # NiUVController animuje uv1_offset materiału BaseMaterial3D
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is ShaderMaterial and m.has_meta("mw_lit"):
				continue
			var bm := m as BaseMaterial3D
			var ex: Dictionary = bm.get_meta("extras", {}) if bm != null and bm.has_meta("extras") else {}
			if not supported(bm, ex):
				stats.kept += 1
				continue
			var has_vc: bool = (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0
			mi.mesh.surface_set_material(s, from_material(bm, ex, has_vc, fog_fx))
			stats.converted += 1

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
