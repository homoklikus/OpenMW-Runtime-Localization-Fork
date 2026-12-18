extends RefCounted
## Poświata zaklętych przedmiotów jak OpenMW 0.51 (SceneUtil::addEnchantedGlow, GlowUpdater, shader obiektów
## z @envMap): tekstury textures/magicitem/caust00–31 zmieniane 16 razy na sekundę (indeks = czas × 16 mod 32),
## współrzędne z mapy sferycznej (odbicie kierunku widoku od normalnej w przestrzeni widoku – objects.vert),
## kolor = kolor pierwszego efektu zaklęcia (Class::getEnchantmentColor), dodawane po oświetleniu
## (preLightEnv = 0: gl_FragData.xyz += envEffect). W porcie: drugi przebieg materiału (next_pass) addytywny,
## bez oświetlenia. addSpellCastGlow – poświata czasowa (1,5 s) na obiekcie (zamki: Lock/Open).

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, %s;
// surowe wartości (gamma); w buforze liniowym dekodowane jak dawne source_color (MWGamma.mw_tex)
uniform sampler2DArray caust : filter_linear_mipmap, repeat_enable;
uniform vec4 glow_color = vec4(1.0);
uniform sampler2D base_tex : filter_linear_mipmap, repeat_enable;
global uniform float mw_gamma;
vec3 mw_tex(vec3 s) {
	if (mw_gamma > 0.5) return s;
	return mix(pow((s + 0.055) / 1.055, vec3(2.4)), s / 12.92, vec3(lessThanEqual(s, vec3(0.04045))));
}
uniform int alpha_mode = 0;
uniform float scissor = 0.5;
uniform float frames = 32.0;
%s
varying vec2 env_uv;
void vertex() {
%s
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 r = reflect(normalize(vp), vn);
	float m = 2.0 * sqrt(r.x * r.x + r.y * r.y + (r.z + 1.0) * (r.z + 1.0));
	env_uv = vec2(r.x / m + 0.5, r.y / m + 0.5);
}
void fragment() {
	float a = 1.0;
	if (alpha_mode != 0) {
		a = texture(base_tex, UV).a;
	}
	if (alpha_mode == 1 && a < scissor) {
		discard;
	}
	float idx = mod(floor(TIME * 16.0), frames);
	vec3 e = mw_tex(texture(caust, vec3(env_uv, idx)).rgb) * mw_tex(glow_color.rgb);
	ALBEDO = alpha_mode == 2 ? e * a : e;
}
"""

const FirstPerson := preload("res://scripts/mw/mw_first_person.gd")

static var _shaders := {}
static var _array: Texture2DArray = null
static var _array_root := ""

static func _shader(cull_off: bool) -> Shader:
	var key := "off" if cull_off else "back"
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = SHADER_CODE % ["cull_disabled" if cull_off else "cull_back", FirstPerson.SHADER_UNIFORMS, FirstPerson.SHADER_VERTEX]
		_shaders[key] = s
	return _shaders[key]

## Tekstury caust00–31 (glowTextureNames) z danych przekonwertowanych; null, gdy brak.
static func textures(data_root: String) -> Texture2DArray:
	if _array != null and _array_root == data_root:
		return _array
	var imgs: Array[Image] = []
	var size := Vector2i.ZERO
	for i in 32:
		var rel := "textures/magicitem/caust%02d.png" % i
		var p := MWModelCache.resolve_root(data_root, rel).path_join(rel)
		if not FileAccess.file_exists(p):
			return null
		var img := Image.load_from_file(p)
		if img == null:
			return null
		img.convert(Image.FORMAT_RGBA8)
		if size == Vector2i.ZERO:
			size = img.get_size()
		elif img.get_size() != size:
			img.resize(size.x, size.y)
		img.generate_mipmaps()
		imgs.append(img)
	var arr := Texture2DArray.new()
	if arr.create_from_images(imgs) != OK:
		return null
	_array = arr
	_array_root = data_root
	return arr

## Kolor zaklęcia przedmiotu (getEnchantmentColor): kolor pierwszego efektu zaklęcia; null – bez zaklęcia.
static func enchantment_color(rec: Dictionary, record_fn: Callable) -> Variant:
	var en := String(rec.get("enchant", ""))
	if en.is_empty():
		return null
	var e: Dictionary = record_fn.call("enchantment", en.to_lower())
	var list: Array = e.get("effects", [])
	if list.is_empty():
		return Color(1, 1, 1)
	var mg: Dictionary = record_fn.call("magiceffect", str(int((list[0] as Dictionary).get("effect", -1))))
	if mg.is_empty():
		return Color(1, 1, 1)
	var c: Array = mg.get("color", [255, 255, 255])
	return Color8(int(c[0]), int(c[1]), int(c[2]))

static func _glow_material(base: Material, color: Color, arr: Texture2DArray) -> ShaderMaterial:
	var cull_off := false
	var mode := 0
	var tex: Texture2D = null
	var sc := 0.5
	if base is BaseMaterial3D:
		var bm := base as BaseMaterial3D
		cull_off = bm.cull_mode == BaseMaterial3D.CULL_DISABLED
		tex = bm.albedo_texture
		match bm.transparency:
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
				mode = 1
				sc = bm.alpha_scissor_threshold
			BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				mode = 2
	elif base is ShaderMaterial and base.has_meta("mw_lit"):          # MWLit (mw_lit.gd)
		cull_off = String(base.get_meta("mw_lit_cull", "back")) == "disabled"
		tex = preload("res://scripts/mw/mw_lit.gd").albedo_texture(base)
		match String(base.get_meta("mw_lit_alpha", "opaque")):
			"test":
				mode = 1
				sc = float((base as ShaderMaterial).get_shader_parameter("alpha_ref"))
			"blend", "add":
				mode = 2
	if tex == null:
		mode = 0
	var g := ShaderMaterial.new()
	g.shader = _shader(cull_off)
	g.set_shader_parameter("caust", arr)
	g.set_shader_parameter("glow_color", color)
	g.set_shader_parameter("alpha_mode", mode)
	g.set_shader_parameter("scissor", sc)
	if tex != null:
		g.set_shader_parameter("base_tex", tex)
	g.set_meta("mw_glow", true)
	# poświata na modelu pierwszej osoby (FOV i ściśnięcie głębi jak materiał bazowy – mw_first_person)
	if base is BaseMaterial3D and (base as BaseMaterial3D).use_z_clip_scale:
		g.set_shader_parameter("fp_clip", (base as BaseMaterial3D).z_clip_scale)
		g.set_shader_parameter("fp_fov", (base as BaseMaterial3D).fov_override if (base as BaseMaterial3D).use_fov_override else 0.0)
		g.set_meta("mw_fp", base.get_meta("mw_fp", []))
	elif base is ShaderMaterial and base.has_meta("mw_fp"):
		g.set_shader_parameter("fp_clip", (base as ShaderMaterial).get_shader_parameter("fp_clip"))
		g.set_shader_parameter("fp_fov", (base as ShaderMaterial).get_shader_parameter("fp_fov"))
		g.set_meta("mw_fp", base.get_meta("mw_fp", []))
	return g

## addEnchantedGlow: poświata na wszystkich siatkach węzła (duration < 0 – stała). Zwraca liczbę powierzchni.
static func apply(node: Node, color: Color, data_root: String, duration := -1.0) -> int:
	var arr := textures(data_root)
	if node == null or arr == null:
		return 0
	var n := 0
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var base := m.get_active_material(s)
			if base == null:
				continue
			var mat := base.duplicate() as Material
			# istniejąca poświata (np. stała) – zastąpiona, nie dokładana
			var top := mat
			while top.next_pass != null and not top.next_pass.has_meta("mw_glow"):
				top = top.next_pass
			top.next_pass = _glow_material(base, color, arr)
			m.set_surface_override_material(s, mat)
			n += 1
	if duration >= 0.0 and n > 0 and node.is_inside_tree():
		var t := node.get_tree().create_timer(duration, false)
		t.timeout.connect(func(): if is_instance_valid(node): remove(node))
	return n

## Usuwa poświatę (GlowUpdater::removeTexture).
static func remove(node: Node) -> void:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mi in meshes:
		var m := mi as MeshInstance3D
		for s in m.get_surface_override_material_count():
			var mat := m.get_surface_override_material(s)
			var prev: Material = mat
			while prev != null and prev.next_pass != null:
				if prev.next_pass.has_meta("mw_glow"):
					prev.next_pass = prev.next_pass.next_pass
					break
				prev = prev.next_pass

## Liczba powierzchni z poświatą (diagnostyka/testy).
static func count(node: Node) -> int:
	var k := 0
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mi in meshes:
		var m := mi as MeshInstance3D
		for s in m.get_surface_override_material_count():
			var mat := m.get_surface_override_material(s)
			while mat != null:
				if mat.has_meta("mw_glow"):
					k += 1
					break
				mat = mat.next_pass
	return k
