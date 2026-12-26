class_name MWControllers
extends RefCounted
## Odtwarzanie kontrolerów NIF opisanych przez konwerter w `extras`:
##   węzły:     mw_controllers   – vis (widoczność), uv (przesuw tekstury), lookat, roll
##   materiały: mw_mat_controllers – alpha, color (diffuse/emissive/…), flip (animacja tekstur)
##   węzły:     mw_particles     – system cząsteczek → CPUParticles3D (działa też w trybie zgodności)
##   pliki .anim.json (z .kf)    – biblioteka animacji z klipami wg kluczy tekstowych
## Każdy kontroler dostaje własny AnimationPlayer (różne okresy i tryby cyklu).

const NifNode := preload("res://scripts/mw/mw_nif_node.gd")

static var _tex_cache := {}

static func apply(root: Node, base_dir: String) -> Dictionary:
	var st := {"controllers": 0, "particles": 0, "skipped": []}
	var nodes: Array[Node] = []
	_collect(root, nodes)
	var by_name := {}
	for n in nodes:
		var ex := MWModelCache.extras_of(n)
		if ex.has("mw_name"):
			by_name[String(ex["mw_name"])] = n
	for n in nodes:
		var ex := MWModelCache.extras_of(n)
		if ex.has("mw_lod_levels"):
			var ln := NifNode.new()
			ln.name = "MWLod"
			ln.kind = "lod"
			ln.levels = ex["mw_lod_levels"]
			var lc: Array = ex.get("mw_lod_center", [0, 0, 0])
			ln.center = Vector3(float(lc[0]), float(lc[1]), float(lc[2]))
			n.add_child(ln)
		for c in ex.get("mw_controllers", []):
			if _node_controller(root, n, c, base_dir, by_name):
				st.controllers += 1
			else:
				st.skipped.append(String(c.get("type", "?")))
		if ex.has("mw_particles"):
			if _particles(n, ex["mw_particles"], base_dir, by_name):
				st.particles += 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				var mex := MWModelCache.extras_of(m)
				if mex.has("mw_mat_controllers"):
					m = m.duplicate()
					mi.set_surface_override_material(s, m)
					for c in mex["mw_mat_controllers"]:
						if _mat_controller(root, mi, s, m, c, base_dir):
							st.controllers += 1
	return st

static func _collect(n: Node, out: Array[Node]) -> void:
	out.append(n)
	for c in n.get_children():
		_collect(c, out)

# --- czas -------------------------------------------------------------------------------------
static func _new_anim(c: Dictionary) -> Animation:
	var a := Animation.new()
	var f: float = c.get("frequency", 1.0)
	if f == 0.0:
		f = 1.0
	var length := (float(c.get("stop", 0.0)) - float(c.get("start", 0.0))) / absf(f)
	a.length = maxf(length, 0.001)
	a.loop_mode = Animation.LOOP_NONE if c.get("cycle", "loop") == "clamp" else \
		(Animation.LOOP_PINGPONG if c.get("cycle") == "reverse" else Animation.LOOP_LINEAR)
	a.set_meta("mw_ctl", timing(c))           # czas efektu (MWVfx: EffectAnimationTime)
	return a

## Parametry czasu kontrolera NIF (ControllerFunction): częstotliwość, faza, start, stop, cykl.
static func timing(c: Dictionary) -> Dictionary:
	return {"frequency": float(c.get("frequency", 1.0)), "phase": float(c.get("phase", 0.0)),
		"start": float(c.get("start", 0.0)), "stop": float(c.get("stop", 0.0)), "cycle": String(c.get("cycle", "loop"))}

## ControllerFunction::calculate: czas kontrolera dla czasu wejścia (t × częstotliwość + faza, w zakresie
## start–stop wg cyklu: clamp, loop, reverse).
static func controller_time(c: Dictionary, value: float) -> float:
	var f := float(c.get("frequency", 1.0))
	var t := f * value + float(c.get("phase", 0.0))
	var t0 := float(c.get("start", 0.0))
	var t1 := float(c.get("stop", 0.0))
	if t >= t0 and t <= t1:
		return t
	var d := t1 - t0
	match String(c.get("cycle", "loop")):
		"clamp":
			return clampf(t, t0, t1)
		"reverse":
			if d <= 0.0:
				return t0
			var r := fposmod(t - t0, 2.0 * d)
			return t0 + (r if r <= d else 2.0 * d - r)
		_:
			if d <= 0.0:
				return t0
			return t0 + fposmod(t - t0, d)

## czas klucza → czas animacji Godota (t_klucza = t · f + phase, liczony od start)
static func _t(c: Dictionary, key_t: float) -> float:
	var f: float = c.get("frequency", 1.0)
	if f == 0.0:
		f = 1.0
	return clampf((key_t - float(c.get("phase", 0.0)) - float(c.get("start", 0.0))) / f, 0.0, 1e6)

static func _player(root: Node, holder: Node, a: Animation, name: String) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "MWCtl_%s_%d" % [name, holder.get_child_count()]
	var lib := AnimationLibrary.new()
	lib.add_animation("ctl", a)
	ap.add_animation_library("", lib)
	ap.autoplay = "ctl"
	holder.add_child(ap)
	ap.owner = root
	ap.root_node = ap.get_path_to(root) if ap.is_inside_tree() else NodePath("..")
	return ap

static func _rel(root: Node, holder: Node, target: Node) -> String:
	# ścieżka od korzenia AnimationPlayera (= holder) do celu
	return String(holder.get_path_to(target)) if holder.is_inside_tree() else _path_without_tree(holder, target)

static func _path_without_tree(from: Node, to: Node) -> String:
	var a: Array[Node] = []
	var n := from
	while n:
		a.append(n)
		n = n.get_parent()
	var b: Array[Node] = []
	n = to
	while n and not a.has(n):
		b.push_front(n)
		n = n.get_parent()
	var ups := a.find(n)
	var parts: Array[String] = []
	for i in ups:
		parts.append("..")
	for x in b:
		parts.append(String(x.name))
	return "/".join(parts) if not parts.is_empty() else "."

# --- kontrolery węzłów --------------------------------------------------------------------------
static func _node_controller(root: Node, n: Node, c: Dictionary, base_dir: String, by_name: Dictionary) -> bool:
	match String(c.get("type", "")):
		"vis":
			var a := _new_anim(c)
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath(_rel(root, root, n) + ":visible"))
			a.value_track_set_update_mode(tr, Animation.UPDATE_CONTINUOUS)
			a.track_set_interpolation_type(tr, Animation.INTERPOLATION_NEAREST)
			var times: Array = c["times"]
			for i in times.size():
				a.track_insert_key(tr, _t(c, times[i]), c["values"][i] != 0)
			_player(root, root, a, "vis")
			return true
		"uv":
			if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
				return false
			var mi := n as MeshInstance3D
			var m := mi.mesh.surface_get_material(0)
			if not (m is BaseMaterial3D):
				return false
			m = m.duplicate()
			mi.set_surface_override_material(0, m)
			var a := _new_anim(c)
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath(_rel(root, root, mi) + ":surface_material_override/0:uv1_offset"))
			var ku: Dictionary = c.get("u_offset", {})
			var kv: Dictionary = c.get("v_offset", {})
			var ts := {}
			for k in [ku, kv]:
				for t in k.get("times", []):
					ts[float(t)] = true
			var keys := ts.keys()
			keys.sort()
			for t in keys:
				a.track_insert_key(tr, _t(c, t), Vector3(_sample(ku, t, 0.0), _sample(kv, t, 0.0), 0))
			_player(root, root, a, "uv")
			return true
		"lookat":
			var tn: Node = by_name.get(String(c.get("target", "")))
			if not (n is Node3D) or not (tn is Node3D):
				return false
			var la := NifNode.new()
			la.name = "MWLookAt"
			la.kind = "lookat"
			la.flags = int(c.get("look_flags", 0))
			la.target = n.get_path_to(tn)
			n.add_child(la)
			return true
		"roll":
			if not (n is Node3D) or not (c.get("keys") is Dictionary):
				return false
			var ro := NifNode.new()
			ro.name = "MWRoll"
			ro.kind = "roll"
			ro.roll = c
			n.add_child(ro)
			return true
	return false

static func _sample(k: Dictionary, t: float, def: float) -> float:
	var times: Array = k.get("times", [])
	var vals: Array = k.get("values", [])
	if times.is_empty():
		return def
	if t <= times[0]:
		return vals[0][0]
	for i in range(1, times.size()):
		if t <= times[i]:
			var x := (t - float(times[i - 1])) / maxf(float(times[i]) - float(times[i - 1]), 1e-9)
			return lerpf(vals[i - 1][0], vals[i][0], x)
	return vals[-1][0]

# --- kontrolery materiałów ----------------------------------------------------------------------
static func _mat_controller(root: Node, mi: MeshInstance3D, surf: int, m: Material, c: Dictionary, base_dir: String) -> bool:
	if not (m is BaseMaterial3D):
		return false
	var bm := m as BaseMaterial3D
	var path := _rel(root, root, mi) + ":surface_material_override/%d:" % surf
	match String(c.get("type", "")):
		"alpha":
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var a := _new_anim(c)
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath(path + "albedo_color"))
			var k: Dictionary = c["keys"]
			for i in k["times"].size():
				var col := bm.albedo_color
				col.a = float(k["values"][i][0])
				a.track_insert_key(tr, _t(c, k["times"][i]), col)
			_player(root, root, a, "alpha")
			return true
		"color":
			var prop := "albedo_color"
			if c.get("target") == "emissive":
				bm.emission_enabled = true
				prop = "emission"
			elif c.get("target") != "diffuse":
				return false  # ambient/specular – brak odpowiednika w BaseMaterial3D
			var a := _new_anim(c)
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath(path + prop))
			var k: Dictionary = c["keys"]
			for i in k["times"].size():
				var v: Array = k["values"][i]
				a.track_insert_key(tr, _t(c, k["times"][i]), Color(v[0], v[1], v[2], bm.albedo_color.a))
			_player(root, root, a, "color")
			return true
		"flip":
			var texs: Array[Texture2D] = []
			for uri in c.get("textures", []):
				var t := _load_tex(base_dir, uri)
				if t:
					texs.append(t)
			if texs.is_empty() or float(c.get("delta", 0.0)) <= 0.0:
				return false
			var cc := c.duplicate()
			var delta: float = c["delta"]
			cc["stop"] = float(c.get("start", 0.0)) + delta * texs.size()
			var a := _new_anim(cc)
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath(path + "albedo_texture"))
			a.value_track_set_update_mode(tr, Animation.UPDATE_CONTINUOUS)
			a.track_set_interpolation_type(tr, Animation.INTERPOLATION_NEAREST)
			for i in texs.size():
				a.track_insert_key(tr, _t(cc, float(c.get("start", 0.0)) + i * delta), texs[i])
			_player(root, root, a, "flip")
			return true
	return false

static func _load_tex(base_dir: String, uri) -> Texture2D:
	if uri == null:
		return null
	var p := base_dir.path_join(String(uri)).simplify_path()
	if _tex_cache.has(p):
		return _tex_cache[p]
	var img := Image.load_from_file(p)
	var t: Texture2D = ImageTexture.create_from_image(img) if img else null
	_tex_cache[p] = t
	return t

# --- cząsteczki -----------------------------------------------------------------------------------
const GRAVITY_SCRIPT := preload("res://scripts/mw/mw_particle_gravity.gd")

## Obrót węzła względem korzenia modelu (iloczyn obrotów przodków; węzły poza drzewem sceny).
static func _model_basis(n: Node) -> Basis:
	var b := Basis.IDENTITY
	var x: Node = n
	while x != null:
		if x is Node3D:
			b = (x as Node3D).basis.orthonormalized() * b
		x = x.get_parent()
	return b

## Wiatr (NiGravity) jest w układzie węzła systemu cząsteczek `n`; CPUParticles3D leży pod emiterem `holder`.
## Zapis w układzie cząsteczek (gravity_local); MWParticleGravity obraca go do świata (GravityAffector).
static func _gravity_to_local(cp: CPUParticles3D, n: Node, holder: Node) -> void:
	var g_n := cp.gravity
	var rel := _model_basis(holder).inverse() * _model_basis(n)
	cp.set("gravity_local", rel * g_n)
	cp.gravity = _model_basis(holder) * rel * g_n   # wartość przed wejściem do drzewa (układ modelu)
	_positional_gravity(cp, n, holder)

## Przekształcenie węzła względem korzenia modelu (z przesunięciem i skalą).
static func _model_xform(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = n
	while x != null:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t

## NiGravity zależne od położenia (GravityAffector::operate, OpenMW 0.51):
## – punkt (ForceType::Point): v += normalize(pozycja − cząsteczka) × siła × 1,6 × exp(−decay × odległość) × dt;
##   punkt w początku emitera → przyspieszenie radialne CPUParticles3D (radial_accel < 0 = przyciąganie),
##   punkt przesunięty → stały kierunek od początku emitera do punktu (przybliżenie dla cząsteczek blisko emitera);
## – wiatr z zanikiem (decay ≠ 0): współczynnik exp(−decay × odległość od płaszczyzny siły) liczony
##   w początku emitera. Odległość w jednostkach Morrowinda.
static func _positional_gravity(cp: CPUParticles3D, n: Node, holder: Node) -> void:
	var lst: Array = cp.get_meta("mw_gravity_positional", [])
	cp.radial_accel_min = 0.0
	cp.radial_accel_max = 0.0
	if lst.is_empty():
		return
	var to_h := _model_xform(holder).affine_inverse() * _model_xform(n)
	var gl: Vector3 = cp.get("gravity_local")
	var radial := 0.0
	for e in lst:
		var pa: Array = e["position"]
		var da: Array = e["direction"]
		var pos_h := to_h * Vector3(pa[0], pa[1], pa[2])
		var acc := float(e["accel"])
		var decay := float(e["decay"])
		if String(e["kind"]) == "point":
			var d := pos_h.length()
			if d < 1e-3:
				radial -= acc
			else:
				var f := exp(-decay * d * MWCoords.UNITS_PER_METER) if decay != 0.0 else 1.0
				gl += pos_h / d * acc * f
		else:
			var dir_h := (to_h.basis * Vector3(da[0], da[1], da[2])).normalized()
			var dist := absf(dir_h.dot(pos_h)) * MWCoords.UNITS_PER_METER
			gl += dir_h * acc * exp(-decay * dist)
	cp.set("gravity_local", gl)
	cp.gravity = _model_basis(holder) * gl
	cp.radial_accel_min = radial
	cp.radial_accel_max = radial
static func _particles(n: Node, p: Dictionary, base_dir: String, by_name: Dictionary) -> bool:
	var holder: Node = by_name.get(String(p.get("emitter", "")), n)
	var cp := CPUParticles3D.new()
	cp.set_script(GRAVITY_SCRIPT)
	cp.name = "MWParticles"
	configure_particles(cp, p)
	var local := local_space(n)
	_gravity_to_local(cp, n, n if local else holder)
	var quad := cp.mesh as QuadMesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# skala cząsteczki (GrowFadeAffector – scale_amount_curve) i węzła: bez keep_scale billboard Godota ją gubi –
	# cząsteczki rzucania miały cały czas pełny rozmiar (kula magic_cast_dst ~2× za duża, rekord fpcmp 2026-12-18)
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if p.get("blend", "alpha") == "add":
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var tex := _load_tex(base_dir, p.get("texture"))
	if tex:
		mat.albedo_texture = tex
	if p.has("material"):
		mat.set_meta("mw_particle", {"material": p["material"], "vc_mode": String(p.get("vc_mode", "amb_diff"))})
	quad.material = mat
	if local:
		n.add_child(cp)
		_setup_local(cp, n, holder)
	else:
		holder.add_child(cp)
		cp.set_meta("mw_system", cp.get_path_to(n))   # układ koliderów (mw_particle_sim.gd)
	cp.set_meta("mw_particles", true)
	var em := timing(p)
	em["emit_start"] = float(p.get("emit_start", 0.0))
	em["emit_stop"] = float(p.get("emit_stop", 0.0))
	cp.set_meta("mw_emit", em)                # czas efektu (MWVfx): emisja w zakresie emit_start–emit_stop
	_mark_override_fx(cp, n)
	return true

## ParticleFlag_LocalSpace (0x80) najbliższego węzła NiBSAnimationNode/NiBSParticleNode (OpenMW nifloader:
## args.mAnimFlags dziedziczone w dół): cząsteczki w układzie węzła systemu (RELATIVE_RF) – podążają za efektem,
## np. ogień rzucania przy poruszającym się graczu (magic_cast_dst: glow, flare, glow01 – flagi 138).
static func local_space(n: Node) -> bool:
	var x: Node = n
	while x != null:
		var ex := MWModelCache.extras_of(x)
		if ex.has("mw_bs_flags"):
			return (int(ex["mw_bs_flags"]) & 0x80) != 0
		x = x.get_parent()
	return false

## Układ lokalny: CPUParticles3D pod węzłem systemu `n` (local_coords), emisja w punkcie emitera `holder`
## przeliczanym co klatkę (Emitter::emitParticles: emitterToPs bez skali – orthoNormalize), kierunek obrócony tak samo.
## Punkty startowe: próbki prostopadłościanu BoxPlacer w układzie emitera (MWParticleGravity._update_local).
static func _setup_local(cp: CPUParticles3D, n: Node, holder: Node) -> void:
	cp.local_coords = true
	var ext := cp.emission_box_extents if cp.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX else Vector3.ZERO
	var directed := cp.emission_shape == CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	var pts := cp.emission_points if directed else PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(n.name))
	for i in (0 if directed else 64 if ext != Vector3.ZERO else 1):
		pts.append(Vector3(rng.randf_range(-ext.x, ext.x), rng.randf_range(-ext.y, ext.y), rng.randf_range(-ext.z, ext.z)))
	cp.set_meta("mw_local_points", pts)
	cp.set_meta("mw_local_dir", cp.direction)
	cp.set_meta("mw_local_emitter", n.get_path_to(holder))
	if directed:
		cp.set_meta("mw_local_normals", cp.emission_normals)
	else:
		if cp.has_meta("mw_local_normals"):
			cp.remove_meta("mw_local_normals")
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	var rel := _model_xform(n).affine_inverse() * _model_xform(holder)
	var b := rel.basis.orthonormalized()
	var first := PackedVector3Array()
	for q in pts:
		first.append(rel.origin + b * q)
	cp.emission_points = first
	if directed:
		cp.emission_normals = Transform3D(b, Vector3.ZERO) * cp.emission_normals
	else:
		cp.direction = (b * cp.direction).normalized() if cp.direction != Vector3.ZERO else cp.direction

## overrideFx węzła cząsteczek `n` albo przodka (emiter może leżeć gdzie indziej – tekstura należy do cząsteczek):
## znacznik na CPUParticles3D pod emiterem, by MWVfx podmienił teksturę (overrideFirstRootTexture).
static func _mark_override_fx(cp: CPUParticles3D, n: Node) -> void:
	var up: Node = n
	while up != null:
		if MWModelCache.extras_of(up).get("mw_override_fx", false):
			cp.set_meta("mw_override_fx", true)
			return
		up = up.get_parent()

## Parametry symulacji (bez materiału) z opisu konwertera. Wspólne dla nowych systemów i odświeżania
## systemów zapisanych w wypieczonych scenach (.scn) starszą wersją kodu – patrz refresh_particles().
static func growfade_curve(grow: float, fade: float, life: float) -> Curve:
	var c := Curve.new()
	var g := maxf(grow, 0.0) / maxf(life, 1e-6)
	var f := maxf(fade, 0.0) / maxf(life, 1e-6)
	var xs := {}
	for i in 17:
		xs[i / 16.0] = true
	if g > 0.0 and g < 1.0:
		xs[g] = true
	if f > 0.0 and f < 1.0:
		xs[1.0 - f] = true
	var keys := xs.keys()
	keys.sort()
	for x in keys:
		var v := 1.0
		if g > 0.0:
			v *= minf(1.0, float(x) / g)
		if f > 0.0:
			v *= minf(1.0, (1.0 - float(x)) / f)
		c.add_point(Vector2(float(x), clampf(v, 0.0, 1.0)), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c

const SHOOT_POINTS := 512
static var _shoot_cache := {}

## [punkty, kierunki] dla ParticleShooter + BoxPlacer: ciąg Haltona (równe pokrycie rozkładu przy losowym wyborze punktu).
static func shoot_set(vd: float, va: float, hd: float, ha: float, half: Vector3) -> Array:
	var key := [snappedf(vd, 1e-4), snappedf(va, 1e-4), snappedf(hd, 1e-4), snappedf(ha, 1e-4), half.snappedf(1e-4)]
	var known = _shoot_cache.get(key)
	if known != null:
		return known
	var pts := PackedVector3Array()
	var dirs := PackedVector3Array()
	for i in SHOOT_POINTS:
		var h := hd + ha * (2.0 * _halton(i + 1, 2) - 1.0)
		var v := vd + va * (2.0 * _halton(i + 1, 3) - 1.0)
		dirs.append(Vector3(sin(v) * cos(h), cos(v), -sin(v) * sin(h)))       # MW (x, y, z) → Godot (x, z, −y)
		pts.append(Vector3(half.x * (2.0 * _halton(i + 1, 5) - 1.0), half.y * (2.0 * _halton(i + 1, 7) - 1.0), half.z * (2.0 * _halton(i + 1, 11) - 1.0)))
	var out := [pts, dirs]
	_shoot_cache[key] = out
	return out

static func _halton(i: int, b: int) -> float:
	var f := 1.0
	var r := 0.0
	while i > 0:
		f /= b
		r += f * (i % b)
		i /= b
	return r

static func configure_particles(cp: CPUParticles3D, p: Dictionary) -> void:
	cp.amount = maxi(1, int(p.get("amount", 8)))
	if p.has("initial"):
		cp.set_meta("mw_initial", p["initial"])
	if p.has("material"):
		cp.set_meta("mw_material", p["material"])   # NiMaterialProperty (konwerter ≥ etap 10) – oświetlenie pogody
	# ParticleShooter::shoot: czas życia = lifetime + lifetime_random × los[0, 1] (nie krótszy niż lifetime);
	# CPUParticles3D: lifetime × (1 − randomness × los) – więc lifetime = L + V, randomness = V / (L + V)
	var life0: float = maxf(0.05, float(p.get("lifetime", 1.0)))
	var lvar: float = maxf(0.0, float(p.get("lifetime_random", 0.0)))
	var life: float = life0 + lvar
	cp.lifetime = life
	# losowość CZASU ŻYCIA (lifetime_randomness); „randomness” CPUParticles3D to losowość chwili emisji – wcześniej
	# ustawiana zamiast niej: cząsteczki żyły zawsze L + V (kula rzucania świeciła dłużej niż w OpenMW)
	cp.randomness = 0.0
	cp.lifetime_randomness = clampf(lvar / life, 0.0, 1.0)
	if p.get("use_rate", false) and float(p.get("emit_rate", 0.0)) > 0.0:
		cp.amount = clampi(int(ceil(float(p["emit_rate"]) * life)), 1, 4096)
	# handleParticleInitialState: OpenMW tworzy przy wczytaniu modelu cząsteczki zapisane w NIF (wiek 0 … max_age) –
	# efekt (np. kula rzucania hand01: 46 cząsteczek) jest pełny od pierwszej klatki. CPUParticles3D nie przyjmuje
	# gotowych cząsteczek – odpowiednik: symulacja wstępna emitera przez max_age (ten sam rozkład wieku).
	# Konwerter ≥ etap 10 (pole „initial”); bez niego system startuje pusty jak dotąd.
	var init = p.get("initial")
	cp.preprocess = clampf(float(init.get("max_age", 0.0)), 0.0, life) if init is Dictionary and int(init.get("count", 0)) > 0 else 0.0
	cp.local_coords = false
	var d: Array = p.get("direction", [0, 1, 0])
	cp.direction = Vector3(d[0], d[1], d[2])
	cp.spread = clampf(float(p.get("spread_deg", 0.0)), 0.0, 180.0)
	# ParticleShooter: prędkość z zakresu speed ± speed_variation / 2 (handleParticleEmitter)
	var sp: float = p.get("speed", 0.0)
	var spr: float = p.get("speed_random", 0.0)
	cp.initial_velocity_min = maxf(0.0, sp - spr * 0.5)
	cp.initial_velocity_max = sp + spr * 0.5
	# BoxPlacer: zakres ±mEmitterDimensions / 2 (półwymiary prostopadłościanu = wymiary / 2)
	var ext: Array = p.get("emission_box_extents", [0, 0, 0])
	var half := Vector3(ext[0], ext[1], ext[2]) * 0.5
	var va := deg_to_rad(float(p.get("spread_deg", 0.0)))
	var ha := deg_to_rad(float(p.get("horizontal_angle_deg", 0.0)))
	var vd := acos(clampf(cp.direction.normalized().y, -1.0, 1.0)) if cp.direction != Vector3.ZERO else 0.0
	if va > 0.001 or (ha > 0.001 and sin(vd) > 0.001):
		# ParticleShooter::shoot: kąt od osi = vd ± va, azymut = hd ± ha – pierścień, stożek albo kula. CPUParticles3D ma
		# tylko „kierunek ± spread” (z pierścienia robił jeden promień: lewitacja, iskry lawy i Sothy, para centurionów),
		# więc kierunki są w normalnych punktów emisji (EMISSION_SHAPE_DIRECTED_POINTS: prędkość obrócona z osi z)
		var s := shoot_set(vd, va, atan2(-cp.direction.z, cp.direction.x) if sin(vd) > 0.001 else 0.0, ha, half)
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
		cp.emission_points = s[0]
		cp.emission_normals = s[1]
		cp.direction = Vector3(0, 0, 1)
		cp.spread = 0.0
	elif half != Vector3.ZERO:
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = half
	else:
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	cp.gravity = Vector3.ZERO
	var positional: Array = []
	var ops: Array = []
	var size: float = maxf(0.01, float(p.get("size", 0.1)))
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 1))
	for m in p.get("modifiers", []):
		match String(m.get("type", "")):
			"gravity":
				# GravityAffector::operate (wiatr): v += kierunek × siła × dt × 1,6 (j./s²) – wszystkie modyfikatory
				# sumują się; „accel” – przyspieszenie w m/s² (konwerter ≥ etap 10), „force” w starszych danych
				# zapisane jako siła × SCALE × 100 ⇒ przyspieszenie = force × 1,6 / 100
				var g: Array = m["direction"]
				var acc := float(m["accel"]) if m.has("accel") else float(m.get("force", 0.0)) * 0.016
				if String(m.get("kind", "wind")) == "point" or float(m.get("decay", 0.0)) != 0.0:
					positional.append({"kind": String(m.get("kind", "wind")), "direction": g,
						"position": m.get("position", [0, 0, 0]), "accel": acc, "decay": float(m.get("decay", 0.0))})
				else:
					cp.gravity += Vector3(g[0], g[1], g[2]).normalized() * acc
			"growfade":
				# GrowFadeAffector::operate: rozmiar × min(1, wiek / grow) × min(1, (życie − wiek) / fade) – czasy
				# bezwzględne (s); krzywa Godota w ułamku życia cząsteczki – względem średniego czasu życia
				# (dokładnie przy lifetime_random = 0). Iloczyn obu ramp próbkowany (nakładanie się grow i fade),
				# liniowo między próbkami. Wcześniej ułamki obcinane do 0,5 – przy fade = życie (hand01, kula
				# magic_cast_dst) cząsteczka miała pełny rozmiar przez pół życia zamiast maleć od narodzin.
				curve = growfade_curve(float(m["grow"]), float(m["fade"]), life0 + lvar * 0.5)
			"rotation":
				pass                             # NiParticleRotation: handleParticlePrograms go nie używa („unused”)
			"collider_plane", "collider_sphere", "bomb":
				ops.append(m)                    # mw_particle_sim.gd
	cp.scale_amount_curve = curve
	if not ops.is_empty():
		# ConstantRateCounter: liczba / (życie + los / 2) na sekundę albo birth rate
		cp.set_meta("mw_ops", {"ops": ops, "life": life0, "life_random": lvar, "rate": float(p.get("emit_rate", 0.0)) if p.get("use_rate", false) and float(p.get("emit_rate", 0.0)) > 0.0
			else float(p.get("amount", 8)) / maxf(life0 + lvar * 0.5, 0.001), "quota": maxi(1, int(p.get("amount", 8)))})
	elif cp.has_meta("mw_ops"):
		cp.remove_meta("mw_ops")
	cp.set_meta("mw_gravity_positional", positional)   # NiGravity punktowe / z zanikiem – _positional_gravity()
	var ck = p.get("color_keys")
	if ck is Dictionary:
		var gr := Gradient.new()
		var times: Array = ck["times"]
		var t0: float = times[0]
		var t1: float = maxf(float(times[-1]), t0 + 1e-6)
		var offsets := PackedFloat32Array()
		var cols := PackedColorArray()
		for i in times.size():
			var v: Array = ck["values"][i]
			offsets.append((float(times[i]) - t0) / (t1 - t0))
			cols.append(Color(v[0], v[1], v[2], v[3]))
		gr.offsets = offsets
		gr.colors = cols
		cp.color_ramp = gr
	var quad := cp.mesh as QuadMesh
	if quad == null:
		quad = QuadMesh.new()
		cp.mesh = quad
	# osgParticle::ParticleSystem::single_pass_render: rogi czworokąta = pozycja ± oś × rozmiar × sqrt(detail = 1) –
	# rozmiar to połowa boku (bok = 2 × rozmiar)
	quad.size = Vector2(size, size) * 2.0

## Systemy cząsteczek w wypieczonej scenie (.scn) mają parametry z wersji kodu z chwili wypiekania.
## Ustawia je ponownie z `extras` (mw_particles) – materiał i tekstura (już skompresowana) zostają.
## Kolejność: systemy wspólnego emitera w kolejności tworzenia przez apply(). Zwraca liczbę odświeżonych.
static func refresh_particles(root: Node) -> int:
	var nodes: Array[Node] = []
	_collect(root, nodes)
	var by_name := {}
	for n in nodes:
		var ex := MWModelCache.extras_of(n)
		if ex.has("mw_name"):
			by_name[String(ex["mw_name"])] = n
	var used := {}
	var count := 0
	for n in nodes:
		var ex := MWModelCache.extras_of(n)
		if not ex.has("mw_particles"):
			continue
		var p: Dictionary = ex["mw_particles"]
		var holder: Node = by_name.get(String(p.get("emitter", "")), n)
		var local := local_space(n)
		var found: CPUParticles3D = null
		for parent in ([n, holder] if local else [holder]):
			for c in (parent as Node).get_children():
				if c is CPUParticles3D and c.has_meta("mw_particles") and not used.has(c):
					found = c
					break
			if found != null:
				break
		if found == null:
			continue
		var c := found
		used[c] = true
		if c.get_script() == null:
			c.set_script(GRAVITY_SCRIPT)
		configure_particles(c, p)
		if not local:
			c.set_meta("mw_system", c.get_path_to(n))
		_gravity_to_local(c, n, n if local else holder)
		if local:
			if c.get_parent() != n:                  # sceny wypieczone przed układem lokalnym – pod węzeł systemu
				var own := c.owner
				c.owner = null                       # bez ostrzeżenia „owner inconsistent” przy przenoszeniu
				c.get_parent().remove_child(c)
				n.add_child(c)
				c.owner = own
			_setup_local(c, n, holder)
		_mark_override_fx(c, n)                  # sceny wypieczone przed znacznikiem – overrideFirstRootTexture
		count += 1
	return count

# --- biblioteka animacji z .kf -------------------------------------------------------------------
static func load_anim_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

## Dodaje do modelu AnimationPlayer "MWAnimations" z animacjami klipów (lub całości, gdy brak klipów).
static func attach_anim_library(root: Node, doc: Dictionary) -> AnimationPlayer:
	if doc.is_empty():
		return null
	var targets := _anim_targets(root)
	var full := doc_full_animation(doc, targets)
	var missing := int(full.get_meta("mw_missing", 0))
	var lib := AnimationLibrary.new()
	var clips: Dictionary = doc.get("clips", {})
	if clips.is_empty():
		lib.add_animation("all", full)
	else:
		for name in clips:
			var c: Dictionary = clips[name]
			var a := slice(full, float(c["start"]), float(c["stop"]))
			if c.get("loop_start") != null:
				a.loop_mode = Animation.LOOP_LINEAR
			a.set_meta("mw_keys", sound_keys(doc, float(c["start"]), float(c["stop"])))
			a.set_meta("mw_clip_start", float(c["start"]))     # WeaponAnimationTime (czas bezwzględny broni białej)
			# klucze grupy (start, hit, stop…) – MWAnimLayers (ataki stworzeń: klucz „hit”)
			a.set_meta("mw_text_keys", group_text_keys(doc, String(name), float(c["start"]), float(c["stop"])))
			a.set_meta("mw_text_keys_abs", group_text_keys(doc, String(name), float(c["start"]), float(c["stop"]), true))
			lib.add_animation(String(name), a)
	var ap := AnimationPlayer.new()
	ap.name = "MWAnimations"
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.owner = root
	ap.set_meta("mw_missing_tracks", missing)
	return ap

## Cała animacja dokumentu .anim.json na węzłach/kościach modelu (targets – _anim_targets): ścieżki względem
## korzenia modelu; meta „mw_missing” – ścieżki bez węzła.
static func doc_full_animation(doc: Dictionary, targets: Dictionary) -> Animation:
	var full := Animation.new()
	full.length = maxf(float(doc.get("duration", 0.0)), 0.001)
	var missing := 0
	for tr in doc.get("tracks", []):
		var nm := String(tr["node"])
		if not targets.has(nm):
			missing += 1
			continue
		var tgt: Array = targets[nm]  # [ścieżka, czy kość]
		for kind in ["translation", "rotation", "scale"]:
			if not tr.has(kind):
				continue
			var ttype := Animation.TYPE_POSITION_3D if kind == "translation" else \
				(Animation.TYPE_ROTATION_3D if kind == "rotation" else Animation.TYPE_SCALE_3D)
			var ti := full.add_track(ttype)
			full.track_set_path(ti, NodePath(tgt[0]))
			if tr[kind].get("interp", "linear") == "step":
				full.track_set_interpolation_type(ti, Animation.INTERPOLATION_NEAREST)
			var times: Array = tr[kind]["times"]
			var vals: Array = tr[kind]["values"]
			for i in times.size():
				var v: Array = vals[i]
				if kind == "translation":
					full.position_track_insert_key(ti, times[i], Vector3(v[0], v[1], v[2]))
				elif kind == "rotation":
					full.rotation_track_insert_key(ti, times[i], Quaternion(v[0], v[1], v[2], v[3]).normalized())
				else:
					full.scale_track_insert_key(ti, times[i], Vector3(v[0], v[1], v[2]))
	full.set_meta("mw_missing", missing)
	return full

## Mapa nazwa węzła NIF → [ścieżka względem korzenia, czy kość Skeleton3D].
static func _anim_targets(root: Node) -> Dictionary:
	var out := {}
	var nodes: Array[Node] = []
	_collect(root, nodes)
	for n in nodes:
		if n is Skeleton3D:
			var sk := n as Skeleton3D
			for b in sk.get_bone_count():
				out[sk.get_bone_name(b)] = [_path_without_tree(root, sk) + ":" + sk.get_bone_name(b), true]
	for n in nodes:
		var nm := String(MWModelCache.extras_of(n).get("mw_name", ""))
		if nm != "" and not out.has(nm) and n is Node3D:
			out[nm] = [_path_without_tree(root, n), false]
	return out

## Wycina fragment [t0, t1] animacji (z kluczami na brzegach) i przesuwa do zera.
## Klucze dźwięku z tekstów animacji (etap 10, jak CharacterController::handleTextKey): „Sound: <id>” i
## „SoundGen: <left|right|moan|roar|scream|land|swimleft|swimright> [głośność] [wysokość]” w zakresie grupy –
## czasy względem początku grupy (meta „mw_keys” animacji).
static func sound_keys(doc: Dictionary, t0: float, t1: float) -> Array:
	var out := []
	for k in doc.get("text_keys", []):
		var t := float(k[0])
		if t < t0 - 1e-4 or t > t1 + 1e-4:
			continue
		var line := String(k[1]).strip_edges().to_lower()
		if line.begins_with("sound:") or line.begins_with("soundgen:"):
			out.append([t - t0, line])
	return out

## Klucze tekstowe grupy („grupa: klucz”) w odcinku [t0, t1] jako [[czas względny, klucz], …] rosnąco
## (TextKeyMap: „start”, „loop start”, „chop min attack”, „hit”…) – do Animation::play/runAnimation w MWAnimLayers.
## absolute – czasy w pliku KF (Animation::getTextKeyTime), inaczej względem początku klipu.
static func group_text_keys(doc: Dictionary, group: String, t0: float, t1: float, absolute := false) -> Array:
	var out := []
	var pre := group.to_lower() + ": "
	for k in doc.get("text_keys", []):
		var t := float(k[0])
		if t < t0 - 1e-4 or t > t1 + 1e-4:
			continue
		for line in String(k[1]).to_lower().split("\n"):
			line = line.strip_edges()
			if line.begins_with(pre):
				out.append([t if absolute else maxf(t - t0, 0.0), line.substr(pre.length()).strip_edges()])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out

static func slice(src: Animation, t0: float, t1: float) -> Animation:
	var a := Animation.new()
	a.length = maxf(t1 - t0, 0.001)
	for i in src.get_track_count():
		var ty := src.track_get_type(i)
		var ti := a.add_track(ty)
		a.track_set_path(ti, src.track_get_path(i))
		a.track_set_interpolation_type(ti, src.track_get_interpolation_type(i))
		var edge := [t0, t1]
		for t in edge:
			var v = _sample_track(src, i, t)
			if v != null:
				_insert(a, ti, ty, t - t0, v)
		for k in src.track_get_key_count(i):
			var kt := src.track_get_key_time(i, k)
			if kt > t0 + 1e-5 and kt < t1 - 1e-5:
				_insert(a, ti, ty, kt - t0, src.track_get_key_value(i, k))
	return a

static func _sample_track(a: Animation, i: int, t: float):
	match a.track_get_type(i):
		Animation.TYPE_POSITION_3D:
			return a.position_track_interpolate(i, t)
		Animation.TYPE_ROTATION_3D:
			return a.rotation_track_interpolate(i, t)
		Animation.TYPE_SCALE_3D:
			return a.scale_track_interpolate(i, t)
		Animation.TYPE_VALUE:
			return a.value_track_interpolate(i, t)
	return null

static func _insert(a: Animation, ti: int, ty: int, t: float, v) -> void:
	match ty:
		Animation.TYPE_POSITION_3D:
			a.position_track_insert_key(ti, t, v)
		Animation.TYPE_ROTATION_3D:
			a.rotation_track_insert_key(ti, t, v)
		Animation.TYPE_SCALE_3D:
			a.scale_track_insert_key(ti, t, v)
		_:
			a.track_insert_key(ti, t, v)
