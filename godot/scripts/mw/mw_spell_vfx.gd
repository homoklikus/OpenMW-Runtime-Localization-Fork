extends RefCounted
## Efekty wizualne i dźwięki czarów jak OpenMW 0.51:
##  * CastSpell::playSpellCastingEffects – przy początku rzucania (CharacterController, także przy braku magii):
##    Casting Visual każdego efektu (VFX_DefaultCast, bez powtórzeń tego samego modelu) na aktorze, dźwięk rzucenia
##    (Cast Sound albo „<szkoła> cast”), przy udanym rzucaniu VFX_Hands na obu dłoniach (tekstura ostatniego efektu);
##  * playEffects – nałożenie efektu: dźwięk trafienia (Hit Sound albo „<szkoła> hit”) i Hit Visual (VFX_DefaultHit),
##    w pętli dla efektów ContinuousVfx, usuwany po wygaśnięciu (removeEffect, gdy wielkość efektu ≤ 0);
##  * explodeSpell – wybuch efektu z obszarem: Area Visual (VFX_DefaultArea) w świecie w skali obszar × 2,
##    dźwięk obszaru (Area Sound albo „<szkoła> area”);
##  * ProjectileManager::launchMagicBolt – model pocisku (Bolt Visual, VFX_DefaultBolt; kilka efektów –
##    VFX_Multiple<n> z modelami na węzłach Dummy01…), obrót 2π rad/s wokół osi lotu (RotateCallback), światło
##    w średnim kolorze efektów (promień 66), tekstura cząsteczek tylko przy jednym efekcie na cel, dźwięk lotu
##    w pętli (Bolt Sound albo „<szkoła> bolt”).

const Vfx := preload("res://scripts/mw/mw_vfx.gd")
const UNITS := MWCoords.UNITS_PER_METER
const SCHOOLS := {11: "alteration", 13: "conjuration", 10: "destruction", 12: "illusion", 14: "mysticism", 15: "restoration"}

var main = null
var spawned := 0                 # diagnostyka/testy: efekty w świecie
var added := 0                   # diagnostyka/testy: efekty na aktorach

func _init(game_main) -> void:
	main = game_main

func _effect(idx: int) -> Dictionary:
	return main.magic.effect(idx) if main != null and main.magic != null else {}

## Dźwięk szkoły (Skill::mSchool): z rekordu umiejętności, gdy zmieniły ją skrypty LOAD albo szkoła jest nowa.
func school_sound(mg: Dictionary, what: String) -> String:
	var i := int(mg.get("school_skill", 11))
	var av = main.builder.actors if main.get("builder") != null and main.builder != null else null
	if av != null:
		var l: Array = av.records_index().get("skills", [])
		if i >= 0 and i < l.size():
			var r: Dictionary = av.record("skill", String(l[i]))
			if r.get("school") is Dictionary:
				return String(r.school.get(what + "Sound", ""))
	return "%s %s" % [_base_school(mg), what]

static func _base_school(mg: Dictionary) -> String:
	return SCHOOLS.get(int(mg.get("school_skill", 11)), "alteration")

## Model statyki/broni efektu (objects.json) – ścieżka GLB albo „”.
func model_of(id: String) -> String:
	if id.is_empty() or main == null or main.db == null:
		return ""
	var o: Dictionary = main.db.get_object(id)
	var glb := String(o.get("glb", ""))
	if glb.is_empty() or not bool(o.get("glb_ok", true)):
		return ""
	return glb

func instantiate(glb: String) -> Node3D:
	return main.models.instantiate(glb) if main.models != null else null

func texture(name: String) -> Texture2D:
	if name.is_empty() or main == null or main.models == null:
		return null
	var rel := "textures/" + name.replace("\\", "/").get_file().get_basename().to_lower() + ".png"
	return Vfx.load_texture(MWModelCache.resolve_root(main.models.data_root, rel), name)

## Węzeł aktora, do którego przypinane są efekty (mInsert): gracz albo węzeł referencji aktora.
func holder_of(f_or_node) -> Node3D:
	if f_or_node is Node3D:
		return f_or_node
	if f_or_node is Dictionary:
		var f: Dictionary = f_or_node
		if String(f.get("sid", "")) == "player" or String(f.get("kind", "")) == "player":
			return main.player
		var n = f.get("node")
		if is_instance_valid(n) and n is Node3D:
			return n
		if main.magic != null and main.magic.has_method("_node_by_sid"):
			return main.magic._node_by_sid(String(f.get("sid", "")))
	return null

func _model_of_holder(h: Node3D) -> Node:
	if h == main.player and main.player_body != null:
		return main.player_body.active_model()
	return h.get_node_or_null("Model")

func _is_npc(h: Node3D) -> bool:
	return h == main.player or String(h.get_meta("mw_actor", "")) == "npc"

## Animation::addEffect: model efektu przypięty do aktora (bone „” – węzeł aktora) albo kości modelu; efekt w pętli
## nie jest dodawany drugi raz, gdy ten sam (id, kość) jeszcze trwa. Stworzenia: skala i przesunięcie wg rozmiaru.
func add_effect(h: Node3D, glb: String, id: String, looped := false, bone := "", tex_name := "", auto_transform := true, extra = null) -> Node3D:
	if h == null or glb.is_empty():
		return null
	if looped:
		for x in Vfx.find(h, id, bone):
			if bool(x.loop):
				return null
	var parent: Node3D = h
	if not bone.is_empty():
		var model := _model_of_holder(h)
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false).front() if model != null and not model.find_children("*", "Skeleton3D", true, false).is_empty() else null
		if sk == null or sk.find_bone(bone) < 0:
			return null
		var an := "Vfx_" + bone.replace(" ", "_")
		var ba := sk.get_node_or_null(an) as BoneAttachment3D
		if ba == null:
			ba = BoneAttachment3D.new()
			ba.name = an
			ba.bone_name = bone
			sk.add_child(ba)
		parent = ba
	var inst: Node3D = instantiate(glb)
	if inst == null:
		return null
	var fx = Vfx.make(inst, id, looped, texture(tex_name))
	fx.bone_name = bone
	# Animation::addEffect (0.52): autoTransform – dopasowanie do stworzenia; transform – dodatkowa macierz
	if auto_transform and not _is_npc(h):
		fx.transform = _creature_transform(h)
	if extra is Transform3D:
		fx.transform = extra * fx.transform
	parent.add_child(fx)
	added += 1
	return fx

## autoTransform stworzeń: skala max(x, y, z / 2) / 64 (gdy > 1) i przesunięcie w pionie wg wysokości.
func _creature_transform(h: Node3D) -> Transform3D:
	var cap := h.get_node_or_null("Capsule") as CollisionShape3D
	if cap == null or not (cap.shape is CapsuleShape3D):
		return Transform3D.IDENTITY
	var cs := cap.shape as CapsuleShape3D
	var bx := cs.radius * 2.0 * UNITS
	var bz := cs.height * UNITS
	var scale := maxf(bx, bz / 2.0) / 64.0
	var s := scale if scale > 1.0 else 1.0
	var offset := 0.0
	if bz < 128.0:
		offset = bz - 128.0
	elif bz < bx + bx:
		offset = 128.0 - bz
	if bool(h.get_meta("mw_flying", false)):
		offset /= 20.0
	return Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(0, offset * scale / UNITS, 0))

## World::spawnEffect / EffectManager::addEffect: efekt jednorazowy w świecie (pozycja Godota, skala).
func spawn_effect(glb: String, tex_name: String, pos: Vector3, scale: float, id := "", looped := false) -> Node3D:
	if glb.is_empty():
		return null
	var inst: Node3D = instantiate(glb)
	if inst == null:
		return null
	var fx = Vfx.make(inst, id, looped, texture(tex_name))
	fx.name = "MWVfxWorld"
	main.add_child(fx)
	fx.global_position = pos
	fx.scale = Vector3(scale, scale, scale)
	spawned += 1
	return fx

func _sound(id: String, h: Node3D) -> void:
	if main.audio == null or id.is_empty():
		return
	if h == null or h == main.player:
		main.audio.play(id)
	else:
		main.audio.play(id, h.global_position)

## playSpellCastingEffects (+ VFX_Hands przy udanym rzucaniu – can).
func play_casting(caster, list: Array, can := true) -> void:
	var h := holder_of(caster)
	if h == null:
		return
	var models := []
	for e in list:
		var mg := _effect(int((e as Dictionary).get("effect", -1)))
		if mg.is_empty():
			continue
		var glb := model_of(String(mg.get("cast_vfx", "")))
		if glb.is_empty():
			glb = model_of("VFX_DefaultCast")
		if glb in models:
			continue
		add_effect(h, glb, str(int(mg.get("index", -1))), false, "", String(mg.get("particle", "")))
		models.append(glb)
		var snd := String(mg.get("cast_sound", ""))
		_sound(snd if not snd.is_empty() else school_sound(mg, "cast"), h)
	if can and not list.is_empty():
		var last := _effect(int((list[-1] as Dictionary).get("effect", -1)))
		var hands := model_of("VFX_Hands")
		for bone in ["Bip01 L Hand", "Bip01 R Hand"]:
			add_effect(h, hands, "", false, bone, String(last.get("particle", "")))

## playEffects: nałożenie efektu na cel.
func play_hit(target, mg: Dictionary, play_non_looping: bool) -> void:
	var h := holder_of(target)
	if h == null or mg.is_empty():
		return
	if play_non_looping:
		var snd := String(mg.get("hit_sound", ""))
		_sound(snd if not snd.is_empty() else school_sound(mg, "hit"), h)
	var glb := model_of(String(mg.get("hit_vfx", "")))
	if glb.is_empty():
		glb = model_of("VFX_DefaultHit")
	var looped := bool(mg.get("continuous_vfx", false))
	if play_non_looping or looped:
		add_effect(h, glb, str(int(mg.get("index", -1))), looped, "", String(mg.get("particle", "")))

## removeEffect po wygaśnięciu efektu (onMagicEffectRemoved: wielkość efektu ≤ 0).
func remove_effect(target, idx: int) -> void:
	Vfx.remove(holder_of(target), str(idx))

## explodeSpell (pocisk): efekty z obszarem – model obszaru w punkcie trafienia, dźwięk obszaru.
## Efekt „cel” bez obszaru, który trafił świat: model obszaru w skali 1, bez dźwięku.
func explode_point(e: Dictionary, at: Vector3) -> void:
	var mg := _effect(int(e.get("effect", -1)))
	if mg.is_empty():
		return
	var glb := model_of(String(mg.get("area_vfx", "")))
	spawn_effect(glb if not glb.is_empty() else model_of("VFX_DefaultArea"), String(mg.get("particle", "")), at, 1.0)

func explode(list: Array, at: Vector3) -> void:
	for e in list:
		var area := int((e as Dictionary).get("area", 0))
		if area <= 0:
			continue
		var mg := _effect(int(e.get("effect", -1)))
		if mg.is_empty():
			continue
		var glb := model_of(String(mg.get("area_vfx", "")))
		if glb.is_empty():
			glb = model_of("VFX_DefaultArea")
		spawn_effect(glb, String(mg.get("particle", "")), at, float(area * 2))
		var snd := String(mg.get("area_sound", ""))
		snd = snd if not snd.is_empty() else school_sound(mg, "area")
		if main.audio != null:
			main.audio.play(snd, at)

## Model pocisku czaru (createModel): all – wszystkie efekty czaru, target – efekty na cel (pociski).
## Zwraca węzeł z obracanym modelem i światłem; null, gdy brak modelu (pocisk zastępczy).
func bolt_node(all: Array, target: Array) -> Node3D:
	if target.is_empty():
		return null
	var ids := []
	for e in target:
		var mg := _effect(int((e as Dictionary).get("effect", -1)))
		var b := String(mg.get("bolt_vfx", ""))
		ids.append(b if not b.is_empty() else "VFX_DefaultBolt")
	if target.size() > 1:
		ids.insert(0, "VFX_Multiple%d" % all.size())
	var glb := model_of(String(ids[0]))
	if glb.is_empty():
		return null
	var inst: Node3D = instantiate(glb)
	if inst == null:
		return null
	for i in range(1, ids.size()):
		var dummy := inst.find_child("Dummy%02d" % i, true, false)
		var g2 := model_of(String(ids[i]))
		if dummy != null and not g2.is_empty():
			var sub: Node3D = instantiate(g2)
			if sub != null:
				dummy.add_child(sub)
	var tex_name := ""
	if target.size() == 1 and not all.is_empty():
		tex_name = String(_effect(int((all[0] as Dictionary).get("effect", -1))).get("particle", ""))
	var fx = Vfx.make(inst, "", true, texture(tex_name))
	fx.unbounded = true
	var root := Node3D.new()
	root.name = "MagicBoltModel"
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.set_script(load("res://scripts/mw/mw_bolt_spin.gd"))
	root.add_child(spin)
	spin.add_child(fx)
	# światło pocisku: średni kolor efektów na cel, promień 66, tłumienie liniowe 0,1
	var col := Color(0, 0, 0)
	for e in target:
		var c: Array = _effect(int((e as Dictionary).get("effect", -1))).get("color", [255, 255, 255])
		col += Color8(int(c[0]), int(c[1]), int(c[2]))
	col /= float(target.size())
	var ol := OmniLight3D.new()
	ol.name = "BoltLight"
	ol.light_color = Color(col.r, col.g, col.b)
	ol.omni_range = 66.0 / UNITS
	ol.omni_attenuation = 1.0
	ol.shadow_enabled = false
	root.add_child(ol)
	return root

## Dźwięki lotu pocisku (Bolt Sound albo „<szkoła> bolt”, bez powtórzeń).
func bolt_sounds(target: Array) -> Array:
	var out := []
	for e in target:
		var mg := _effect(int((e as Dictionary).get("effect", -1)))
		var s := String(mg.get("bolt_sound", ""))
		s = s if not s.is_empty() else school_sound(mg, "bolt")
		if not s in out:
			out.append(s)
	return out
