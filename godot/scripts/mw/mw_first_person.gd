extends RefCounted
## Model pierwszej osoby jak NpcAnimation OpenMW 0.51 (VM_FirstPerson):
## * OverrideFieldOfViewCallback – ręce, broń i efekty na nich rysowane z własnym pionowym polem widzenia
##   [Camera] first person field of view (domyślnie 60°), niezależnym od pola widzenia świata;
## * setRenderBin → RenderBin_FirstPerson z DepthClearCallback – przed rysowaniem modelu 1st bufor głębi jest
##   czyszczony, więc ręce i broń nigdy nie wchodzą w ściany ani w innych aktorów.
## W Godot: BaseMaterial3D.use_fov_override (projekcja jak kamera z keep_height – pionowe FOV jak OpenMW)
## i Z_CLIP_SCALE (głębokość modelu ściśnięta w stronę bliskiej płaszczyzny – przy 0,01 model zasłania wszystko
## dalsze niż ~1 % odległości bliskiej płaszczyzny, czyli praktycznie jak wyczyszczony bufor głębi; oświetlenie
## i cienie bez zmian). Materiały shaderowe (poświata zaklęć) mają te same parametry: fp_clip i fp_fov.

const Z_CLIP := 0.01                      # najmniejsza wartość z zakresu z_clip_scale (hint_range 0.01–1)
## Efekty na modelu 1st (cząsteczki i siatki efektów zaklęć na kościach): w OpenMW wszystkie są w tym samym koszyku
## RenderBin_FirstPerson co ręce (OVERRIDE_RENDERBIN_DETAILS, sortowanie po stanie), a ręce przykrywają je w całości
## – zrzuty fpcmp 2026-12-18 05:52 (kula rzucania i iskry hand01 w całości za dłonią). W Godot przezroczyste rysuje
## się po nieprzezroczystych, więc efekty dostają 2× słabsze ściśnięcie głębi: są za modelem 1st (dłonie je
## zasłaniają), ale nadal przed całym światem (wyczyszczony bufor głębi w OpenMW).
const Z_CLIP_EFFECT := 0.02

## Ustawia FOV i ściśnięcie głębi na wszystkich materiałach węzła (z next_pass). Zwraca liczbę zmienionych
## powierzchni. Wywołanie wielokrotne nic nie zmienia (znacznik mw_fp na materiale).
static func apply(node: Node, fov: float, clip := Z_CLIP) -> int:
	if node == null:
		return 0
	var n := 0
	var geoms: Array = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		geoms.append(node)
	var cache := {}
	for gi in geoms:
		var g := gi as GeometryInstance3D
		var gclip := clip * Z_CLIP_EFFECT / Z_CLIP if is_effect(g, node) else clip
		if g.material_override != null:
			var m := _fp(g.material_override, fov, gclip, cache)
			if m != g.material_override:
				g.material_override = m
				n += 1
		if g.material_overlay != null:
			var o := _fp(g.material_overlay, fov, gclip, cache)
			if o != g.material_overlay:
				g.material_overlay = o
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null and g.material_override == null:
			var mi := g as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var base := mi.get_active_material(s)
				if base == null:
					continue
				var m2 := _fp(base, fov, gclip, cache)
				if m2 != base:
					mi.set_surface_override_material(s, m2)
					n += 1
		elif g is CPUParticles3D and (g as CPUParticles3D).mesh != null and g.material_override == null:
			var p := g as CPUParticles3D
			for s in p.mesh.get_surface_count():
				var pm := p.mesh.surface_get_material(s)
				if pm != null:
					var m3 := _fp(pm, fov, gclip, cache)
					if m3 != pm:
						p.material_override = m3
						n += 1
					break
	return n

## Węzeł efektu na modelu 1st: cząsteczki albo geometria pod przyczepem efektu do kości (MWSpellVfx: „Vfx_<kość>”).
static func is_effect(g: Node, root: Node) -> bool:
	if g is CPUParticles3D or g is GPUParticles3D:
		return true
	var p := g.get_parent()
	while p != null and p != root:
		if String(p.name).begins_with("Vfx_"):
			return true
		p = p.get_parent()
	return false

## Czy materiał (z next_pass) ma już parametry pierwszej osoby; materiały, których nie da się ustawić
## (shader bez fp_clip), są pomijane.
static func is_applied(mat: Material, fov: float, clip := Z_CLIP) -> bool:
	if mat == null:
		return true
	if _capable(mat) and mat.get_meta("mw_fp", []) != [fov, clip]:
		return false
	return is_applied(mat.next_pass, fov, clip)

static func _capable(mat: Material) -> bool:
	return mat is BaseMaterial3D or (mat is ShaderMaterial and _has_fp_uniforms(mat as ShaderMaterial))

static func _fp(mat: Material, fov: float, clip: float, cache: Dictionary) -> Material:
	if mat == null or is_applied(mat, fov, clip):
		return mat
	var key := "%d|%s" % [mat.get_instance_id(), clip]
	if cache.has(key):
		return cache[key]
	var out := mat.duplicate() as Material
	if out is BaseMaterial3D:
		var b := out as BaseMaterial3D
		b.use_fov_override = true
		b.fov_override = fov
		b.use_z_clip_scale = true
		b.z_clip_scale = clip
		out.set_meta("mw_fp", [fov, clip])
	elif _capable(out):
		(out as ShaderMaterial).set_shader_parameter("fp_clip", clip)
		(out as ShaderMaterial).set_shader_parameter("fp_fov", fov)
		out.set_meta("mw_fp", [fov, clip])
	if mat.next_pass != null:
		out.next_pass = _fp(mat.next_pass, fov, clip, cache)
	cache[key] = out
	return out

static func _has_fp_uniforms(sm: ShaderMaterial) -> bool:
	if sm.shader == null:
		return false
	for u in sm.shader.get_shader_uniform_list():
		if String(u.get("name", "")) == "fp_clip":
			return true
	return false

## Kod wierzchołków dla shaderów rysowanych na modelu 1st (jak w materiale standardowym Godot: Z_CLIP_SCALE
## i projekcja z fov_override poza przebiegiem cieni). Wymaga uniformów fp_clip i fp_fov.
const SHADER_UNIFORMS := "uniform float fp_clip = 1.0;\nuniform float fp_fov = 0.0;\n"
const SHADER_VERTEX := """
	Z_CLIP_SCALE = fp_clip;
	if (fp_fov > 0.0 && !IN_SHADOW_PASS) {
		float flip_y = sign(PROJECTION_MATRIX[1][1]);
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float f = flip_y / tan(fp_fov * PI / 360.0);
		PROJECTION_MATRIX[0][0] = f / aspect;
		PROJECTION_MATRIX[1][1] = f;
	}
"""
