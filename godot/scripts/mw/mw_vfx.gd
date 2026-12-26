extends Node3D
## Efekt wizualny magii jak OpenMW 0.51: Animation::addEffect (efekt przypięty do aktora albo kości, UpdateVfxCallback)
## i EffectManager::addEffect (efekt w świecie – World::spawnEffect). Kontrolery modelu (animacje kontrolerów NIF,
## emitery cząsteczek) dostają czas efektu (EffectAnimationTime) zamiast własnego odtwarzania: czas rośnie od 0,
## po osiągnięciu najdłuższego kontrolera (FindMaxControllerLengthVisitor – największy „stop”) efekt w pętli wraca
## do początku (z resztą), a jednorazowy znika od razu. Tekstura cząsteczek efektu (PTEX) podmienia teksturę węzłów
## oznaczonych przez konwerter (mw_override_fx – overrideFirstRootTexture); materiały bez oświetlenia sceny
## (configureSunAmbientOverride: białe światło otoczenia węzła efektów).

const Controllers := preload("res://scripts/mw/mw_controllers.gd")

var effect_id := ""
var bone_name := ""
var loop := false
var time := 0.0
var max_length := 0.0
var finished := false
var unbounded := false          # pocisk: czas rośnie bez końca (ProjectileManager::update – EffectAnimationTime::addTime)
var _players: Array = []        # [AnimationPlayer, nazwa animacji, timing, długość]
var _emitters: Array = []       # [CPUParticles3D, timing]

static var _tex_cache := {}

## Opakowuje instancję modelu efektu. texture – tekstura cząsteczek (ścieżka z danych, „” – bez podmiany).
static func make(inst: Node3D, id: String, looped: bool, texture: Texture2D = null) -> Node3D:
	var fx = load("res://scripts/mw/mw_vfx.gd").new()
	fx.name = "MWVfx"
	fx.add_to_group("mw_vfx")                 # nazwy węzłów nie są pewne (duplikaty dostają nazwy „@Node3D@n”)
	fx.effect_id = id
	fx.loop = looped
	fx.add_child(inst)
	fx._setup(inst, texture)
	return fx

## Tekstura z danych przekonwertowanych (textures/<nazwa>.png) – jak correctTexturePath.
static func load_texture(data_root: String, name: String) -> Texture2D:
	if name.is_empty() or data_root.is_empty():
		return null
	var rel := "textures/" + name.replace("\\", "/").get_file().get_basename().to_lower() + ".png"
	if _tex_cache.has(rel):
		return _tex_cache[rel]
	var t: Texture2D = null
	var p := MWModelCache.resolve_root(data_root, rel).path_join(rel)
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img != null:
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex_cache[rel] = t
	return t

func _setup(inst: Node, texture: Texture2D) -> void:
	# efekty nie kolidują (Mask_Effect – setIntersectionDisabledNodeMask, bez kształtów fizyki)
	for b in inst.find_children("*", "CollisionObject3D", true, false):
		b.get_parent().remove_child(b)
		b.free()
	var nodes: Array[Node] = []
	_collect(inst, nodes)
	for n in nodes:
		if n is AnimationPlayer:
			var ap := n as AnimationPlayer
			for an in ap.get_animation_list():
				var a := ap.get_animation(an)
				if a.has_meta("mw_ctl"):
					var c: Dictionary = a.get_meta("mw_ctl")
					ap.autoplay = ""
					ap.stop()
					_players.append([ap, an, c, a.length])
					max_length = maxf(max_length, float(c.stop))
				elif String(an) != "RESET" and not String(ap.name).begins_with("MWCtl_"):
					# animacja glTF z NiKeyframeController (ruch węzłów – np. emitery krążące wokół postaci w
					# efektach rzucania): ten sam czas efektu (AssignControllerSourcesVisitor), klamra do długości;
					# FindMaxControllerLengthVisitor – długość efektu obejmuje także te kontrolery
					ap.autoplay = ""
					ap.stop()
					var ck := {"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": a.length, "cycle": "clamp"}
					_players.append([ap, an, ck, a.length])
					max_length = maxf(max_length, a.length)
		elif n is CPUParticles3D and n.has_meta("mw_emit"):
			var cp := n as CPUParticles3D
			var c2: Dictionary = cp.get_meta("mw_emit")
			cp.emitting = false
			_emitters.append([cp, c2])
			max_length = maxf(max_length, float(c2.stop))
	# overrideFirstRootTexture: węzły z pierwszym NiTexturingProperty korzenia i ich potomkowie
	if texture != null:
		for n in nodes:
			if MWModelCache.extras_of(n).get("mw_override_fx", false):
				_override_texture(n, texture)
			elif n is CPUParticles3D and n.has_meta("mw_override_fx"):
				_override_texture(n, texture)            # cząsteczki pod emiterem spoza węzła overrideFx
	for n in nodes:
		_unshaded(n)

func _ready() -> void:
	_apply()                                  # stan kontrolerów w chwili 0 (emitery wymagają drzewa sceny)

static func _collect(n: Node, out: Array[Node]) -> void:
	out.append(n)
	for c in n.get_children():
		_collect(c, out)

## overrideTexture: tekstura 0 wymuszona na węźle i potomkach, zawijanie CLAMP_TO_EDGE.
static func _override_texture(root: Node, tex: Texture2D) -> void:
	var nodes: Array[Node] = []
	_collect(root, nodes)
	for n in nodes:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is StandardMaterial3D:
					var mm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					mm.albedo_texture = tex
					mm.texture_repeat = false
					mi.set_surface_override_material(s, mm)
				elif m is ShaderMaterial and m.has_meta("mw_lit"):           # tryb gamma (MWGamma): MWLit
					mi.set_surface_override_material(s, _lit_with_texture(m as ShaderMaterial, tex))
		elif n is CPUParticles3D and (n as CPUParticles3D).mesh != null:
			var cp := n as CPUParticles3D
			var q := cp.mesh.duplicate() as Mesh
			var pm := q.surface_get_material(0) if q.get_surface_count() > 0 else null
			if q is PrimitiveMesh and (q as PrimitiveMesh).material is StandardMaterial3D:
				var m2 := ((q as PrimitiveMesh).material as StandardMaterial3D).duplicate() as StandardMaterial3D
				m2.albedo_texture = tex
				m2.texture_repeat = false
				(q as PrimitiveMesh).material = m2
			elif q is PrimitiveMesh and (q as PrimitiveMesh).material is ShaderMaterial \
					and (q as PrimitiveMesh).material.has_meta("mw_lit"):
				(q as PrimitiveMesh).material = _lit_with_texture((q as PrimitiveMesh).material as ShaderMaterial, tex)
			elif pm is StandardMaterial3D:
				var m3 := (pm as StandardMaterial3D).duplicate() as StandardMaterial3D
				m3.albedo_texture = tex
				m3.texture_repeat = false
				q.surface_set_material(0, m3)
			cp.mesh = q

## Materiał MWLit z teksturą wymuszoną i zawijaniem CLAMP_TO_EDGE (kopia – wariant shadera repeat_disable).
static func _lit_with_texture(sm: ShaderMaterial, tex: Texture2D) -> ShaderMaterial:
	var out := preload("res://scripts/mw/mw_lit.gd").with_opts(sm, {"repeat": false})
	out.set_shader_parameter("tex_albedo", tex)
	out.set_shader_parameter("has_tex", true)
	return out

## Białe światło otoczenia węzła efektów: materiały siatek efektu bez cieniowania sceną.
static func _unshaded(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is CPUParticles3D and (n as CPUParticles3D).mesh is PrimitiveMesh:
		var q := (n as CPUParticles3D).mesh as PrimitiveMesh
		var pv := preload("res://scripts/mw/mw_lit.gd").vfx_material(q.material)
		if pv != q.material:                        # siatka wspólna sceny modelu – kopia
			q = q.duplicate() as PrimitiveMesh
			q.material = pv
			(n as CPUParticles3D).mesh = q
		return
	if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
		return
	var mi := n as MeshInstance3D
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			var mm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.set_surface_override_material(s, mm)
		elif m is ShaderMaterial and m.has_meta("mw_lit"):
			# MWGamma: model efektu spoza meshes/e/ z materiałem MWLit – wariant z otoczeniem 1
			var vm := preload("res://scripts/mw/mw_lit.gd").vfx_material(m)
			if vm != m:
				mi.set_surface_override_material(s, vm)

func _process(dt: float) -> void:
	advance(dt)
	if not _prewarm_pending.is_empty():
		_prewarm_wait += 1
		if _prewarm_wait > 2:                 # szkielet bez aktualizacji (np. statyczny) – bez dalszego czekania
			_prewarm_now()

var _prewarm_pending: Array = []
var _prewarm_wait := 0

## Symulacja wstępna (preprocess) od chwili 0: restart() zeruje czas systemu – CPUParticles3D liczy stan od razu,
## w bieżącym położeniu emitera; potem emisja zgodnie z oknem.
static func _prewarm(cp: CPUParticles3D, on: bool) -> void:
	cp.restart()
	cp.emitting = on

func _prewarm_now() -> void:
	for cp in _prewarm_pending:
		if is_instance_valid(cp):
			_prewarm(cp, (cp as CPUParticles3D).emitting)
	_prewarm_pending.clear()

static func _bone_skeleton(n: Node) -> Skeleton3D:
	var x := n.get_parent()
	while x != null:
		if x is BoneAttachment3D:
			var p := x.get_parent()
			return p as Skeleton3D if p is Skeleton3D else null
		x = x.get_parent()
	return null

## UpdateVfxCallback: czas efektu; koniec pętli – od początku z resztą, koniec efektu jednorazowego – ukrycie.
func advance(dt: float) -> void:
	if finished:
		return
	time += dt
	if unbounded:
		_apply()
		return
	if time >= max_length:
		if loop and max_length > 0.0:
			time = fposmod(time - max_length, max_length)
		else:
			finished = true
			visible = false
			queue_free()
			return
	_apply()

func _apply() -> void:
	for p in _players:
		var ap: AnimationPlayer = p[0]
		if not is_instance_valid(ap):
			continue
		var c: Dictionary = p[2]
		var kt := Controllers.controller_time(c, time)
		var f := absf(float(c.frequency)) if float(c.frequency) != 0.0 else 1.0
		var pos := clampf((kt - float(c.phase) - float(c.start)) / f, 0.0, float(p[3]))
		if ap.current_animation != String(p[1]):
			ap.play(String(p[1]))
			ap.pause()
		ap.seek(pos, true)
	for e in _emitters:
		var cp: CPUParticles3D = e[0]
		if not is_instance_valid(cp):
			continue
		var c2: Dictionary = e[1]
		var kt2 := Controllers.controller_time(c2, time)
		var on := kt2 >= float(c2.emit_start) and kt2 <= float(c2.emit_stop)
		if cp.preprocess > 0.0 and not cp.has_meta("mw_prewarmed"):
			# handleParticleInitialState: cząsteczki zapisane w NIF istnieją od wczytania efektu, niezależnie od
			# okna emisji; w układzie świata ustawiane w pierwszym przejściu aktualizacji
			# (InitWorldSpaceParticlesCallback – położenie węzła po animacji). Efekt na kości: dopiero po aktualizacji
			# szkieletu (skeleton_updated – po modyfikatorach, np. obrocie szyi w pierwszej osobie). Wcześniej
			# BoneAttachment3D miał pozę bez modyfikatora – kula dłoni rzucania ~3 jedn. (≈ 100 px) nad dłonią
			# (rekord fpcmp 2026-12-18 06:43, znaczniki emiterów).
			cp.set_meta("mw_prewarmed", true)
			var sk := _bone_skeleton(cp)
			if sk != null:
				_prewarm_pending.append(cp)
				if not sk.skeleton_updated.is_connected(_prewarm_now):
					sk.skeleton_updated.connect(_prewarm_now, CONNECT_ONE_SHOT)
			else:
				_prewarm(cp, on)
				continue
		cp.emitting = on

static func _effects_under(holder: Node) -> Array:
	var out := []
	if not holder.is_inside_tree():
		return out
	for n in holder.get_tree().get_nodes_in_group("mw_vfx"):
		if holder.is_ancestor_of(n):
			out.append(n)
	return out

## Efekt o danym id przypięty do węzła (FindVfxCallbacksVisitor).
static func find(holder: Node, id: String, bone := "") -> Array:
	var out := []
	if holder == null:
		return out
	for n in _effects_under(holder):
		if String(n.get("effect_id")) == id and (bone == "*" or String(n.get("bone_name")) == bone) and not bool(n.get("finished")):
			out.append(n)
	return out

## Animation::removeEffect: usuwa efekty o danym id (all – wszystkie, np. przy usunięciu modelu).
static func remove(holder: Node, id: String, all := false) -> int:
	var k := 0
	if holder == null:
		return k
	for n in _effects_under(holder):
		if bool(n.get("finished")):
			continue
		if all or String(n.get("effect_id")) == id:
			n.set("finished", true)
			n.queue_free()
			k += 1
	return k
