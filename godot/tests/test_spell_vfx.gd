extends SceneTree
## Etap 10 (roadmapa 1.7): efekty wizualne czarów jak OpenMW 0.51 – czas efektu (EffectAnimationTime,
## UpdateVfxCallback: najdłuższy kontroler, pętla z resztą, efekt jednorazowy znika), emisja cząsteczek w zakresie
## emit_start–emit_stop, podmiana tekstury cząsteczek (overrideFirstRootTexture), efekty rzucania
## (playSpellCastingEffects: bez powtórzeń modelu, VFX_Hands przy udanym rzucaniu), trafienia (playEffects: pętla
## dla ContinuousVfx, usuwanie po wygaśnięciu), wybuchu (explodeSpell: skala obszar × 2) i pocisku (VFX_Multiple,
## obrót, światło w średnim kolorze). Dane testowe nie mają modeli efektów – modele z kontrolerami budowane w teście.
## godot --headless --path godot -s res://tests/test_spell_vfx.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const Vfx := preload("res://scripts/mw/mw_vfx.gd")
const Ctl := preload("res://scripts/mw/mw_controllers.gd")
const SpellVfx := preload("res://scripts/mw/mw_spell_vfx.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## Model efektu: kontroler (animacja z mw_ctl, stop = length), emiter (emisja 0,5–1,5), siatka z mw_override_fx
## i siatka bez; „multiple” – węzeł Dummy01.
static func fake_model(stop := 2.0, cycle := "clamp", multiple := false) -> Node3D:
	var root := Node3D.new()
	root.name = "FxModel"
	var target := Node3D.new()
	target.name = "Moved"
	root.add_child(target)
	var a := Animation.new()
	a.length = stop
	var tr := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(tr, NodePath("Moved:position:x"))
	a.track_insert_key(tr, 0.0, 0.0)
	a.track_insert_key(tr, stop, stop)
	a.set_meta("mw_ctl", {"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": stop, "cycle": cycle})
	var ap := AnimationPlayer.new()
	ap.name = "MWCtl_test"
	var lib := AnimationLibrary.new()
	lib.add_animation("ctl", a)
	ap.add_animation_library("", lib)
	ap.autoplay = "ctl"
	root.add_child(ap)
	var cp := CPUParticles3D.new()
	cp.name = "MWParticles"
	cp.set_meta("mw_emit", {"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": stop, "cycle": cycle,
		"emit_start": 0.5, "emit_stop": 1.5})
	cp.preprocess = 0.4                             # cząsteczki zapisane w NIF (konwerter: „initial”)
	var q := QuadMesh.new()
	q.material = StandardMaterial3D.new()
	cp.mesh = q
	root.add_child(cp)
	var cp2 := CPUParticles3D.new()
	cp2.name = "FxParticles"
	cp2.set_meta("mw_override_fx", true)            # cząsteczki węzła overrideFx pod emiterem gdzie indziej
	var q2 := QuadMesh.new()
	q2.material = StandardMaterial3D.new()
	cp2.mesh = q2
	root.add_child(cp2)
	var fxn := Node3D.new()
	fxn.name = "FxNode"
	fxn.set_meta("extras", {"mw_override_fx": true})
	root.add_child(fxn)
	var m1 := MeshInstance3D.new()
	m1.name = "Over"
	var bm := BoxMesh.new()
	bm.material = StandardMaterial3D.new()
	m1.mesh = bm
	fxn.add_child(m1)
	var m2 := MeshInstance3D.new()
	m2.name = "Keep"
	var bm2 := BoxMesh.new()
	bm2.material = StandardMaterial3D.new()
	m2.mesh = bm2
	root.add_child(m2)
	if multiple:
		var d := Node3D.new()
		d.name = "Dummy01"
		root.add_child(d)
	return root

class FakeSpellVfx extends "res://scripts/mw/mw_spell_vfx.gd":
	var made := []
	func _init(m) -> void:
		super(m)
	func model_of(id: String) -> String:
		return "" if id.is_empty() or id.to_lower() == "vfx_missing" else "fx/" + id.to_lower()
	func instantiate(glb: String) -> Node3D:
		made.append(glb)
		return load("res://tests/test_spell_vfx.gd").fake_model(2.0, "clamp", glb.contains("multiple"))
	func texture(name: String) -> Texture2D:
		if name.is_empty():
			return null
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		var t := ImageTexture.create_from_image(img)
		t.set_meta("name", name)
		return t

func _run() -> void:
	# --- ControllerFunction ---
	check(is_equal_approx(Ctl.controller_time({"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": 2.0, "cycle": "clamp"}, 3.0), 2.0), "clamp: 3 → 2")
	check(is_equal_approx(Ctl.controller_time({"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": 2.0, "cycle": "loop"}, 2.5), 0.5), "loop: 2,5 → 0,5")
	check(is_equal_approx(Ctl.controller_time({"frequency": 1.0, "phase": 0.0, "start": 0.0, "stop": 2.0, "cycle": "reverse"}, 2.5), 1.5), "reverse: 2,5 → 1,5")
	check(is_equal_approx(Ctl.controller_time({"frequency": 2.0, "phase": 0.5, "start": 0.0, "stop": 10.0, "cycle": "clamp"}, 1.0), 2.5), "częstotliwość i faza: 1 × 2 + 0,5")
	# --- MWVfx: czas efektu ---
	var holder := Node3D.new()
	root.add_child(holder)
	var tex := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	var fx = Vfx.make(fake_model(), "14", false, tex)
	holder.add_child(fx)
	fx.set_process(false)
	check(is_equal_approx(fx.max_length, 2.0), "najdłuższy kontroler: 2 s")
	var cp: CPUParticles3D = fx.find_child("MWParticles", true, false)
	check(not cp.emitting, "emiter przed emit_start wyłączony")
	# handleParticleInitialState: stan z NIF od chwili 0, także przed oknem emisji – symulacja wstępna po restart()
	check(cp.has_meta("mw_prewarmed") and not (fx.find_child("FxParticles", true, false) as CPUParticles3D).has_meta("mw_prewarmed"),
		"stan początkowy cząsteczek z NIF od chwili 0 (tylko systemy z preprocess)")
	# efekt na kości: stan początkowy dopiero po aktualizacji szkieletu (poza po modyfikatorach)
	var sk := Skeleton3D.new()
	sk.add_bone("Bip01 L Hand")
	holder.add_child(sk)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Bip01 L Hand"
	sk.add_child(ba)
	var fxb = Vfx.make(fake_model(), "15", false, tex)
	ba.add_child(fxb)
	var cpb: CPUParticles3D = fxb.find_child("MWParticles", true, false)
	check(cpb.has_meta("mw_prewarmed") and fxb._prewarm_pending.has(cpb), "efekt na kości: symulacja wstępna czeka na aktualizację szkieletu")
	sk.set_bone_pose_position(0, Vector3(0.1, 0, 0))
	await _frames(4)
	check(fxb._prewarm_pending.is_empty(), "efekt na kości: symulacja wstępna po aktualizacji szkieletu")
	fxb.queue_free()
	fx.advance(1.0)
	await _frames(1)
	var moved: Node3D = fx.find_child("Moved", true, false)
	check(absf(moved.position.x - 1.0) < 0.05, "kontroler w czasie efektu 1 s (x = %.3f)" % moved.position.x)
	check(cp.emitting, "emiter w zakresie emit_start–emit_stop")
	fx.advance(0.7)
	check(not cp.emitting, "emiter po emit_stop wyłączony")
	var over: MeshInstance3D = fx.find_child("Over", true, false)
	var keep: MeshInstance3D = fx.find_child("Keep", true, false)
	var om := over.get_active_material(0) as StandardMaterial3D
	check(om.albedo_texture == tex and not om.texture_repeat, "overrideFx: tekstura cząsteczek, CLAMP")
	check((keep.get_active_material(0) as StandardMaterial3D).albedo_texture == null, "węzeł bez overrideFx – własna tekstura")
	check(om.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "efekt bez cieniowania sceny (białe otoczenie)")
	check(((cp.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_texture == null, "emiter poza węzłem overrideFx bez podmiany")
	var cpo: CPUParticles3D = fx.find_child("FxParticles", true, false)
	check(((cpo.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_texture == tex, "cząsteczki z overrideFx: tekstura PTEX")
	fx.advance(0.5)
	check(fx.finished and not fx.visible, "efekt jednorazowy znika po najdłuższym kontrolerze")
	var lp = Vfx.make(fake_model(2.0, "loop"), "14", true)
	holder.add_child(lp)
	lp.set_process(false)
	lp.advance(2.5)
	check(not lp.finished and is_equal_approx(lp.time, 0.5), "pętla: od początku z resztą (0,5 s)")
	check(Vfx.find(holder, "14").size() == 1 and Vfx.remove(holder, "14") == 1, "removeEffect po id")
	# --- gra: efekty czarów ---
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var sv = FakeSpellVfx.new(main)
	main.spell_vfx = sv
	var me: Dictionary = main.combat.player_fighter()
	var effs := [{"effect": 14, "range": 2, "area": 0}, {"effect": 14, "range": 0}, {"effect": 75, "range": 0}]
	var mg14: Dictionary = main.magic.effect(14)
	mg14["cast_vfx"] = "VFX_DestructCast"
	mg14["particle"] = "vfx_fire.tga"
	var mg75: Dictionary = main.magic.effect(75)
	mg75.erase("cast_vfx")
	sv.made.clear()
	sv.play_casting(me, effs, false)
	check(sv.made == ["fx/vfx_destructcast", "fx/vfx_defaultcast"], "rzucanie: Casting Visual bez powtórzeń modelu, VFX_DefaultCast (%s)" % str(sv.made))
	var cast_fx := Vfx.find(main.player, "14")
	check(cast_fx.size() == 1 and not bool(cast_fx[0].loop), "efekt rzucania na graczu, jednorazowy")
	check(Vfx.find(main.player, "", "*").is_empty(), "nieudane rzucanie (brak magii): bez VFX_Hands")
	sv.made.clear()
	sv.play_casting(me, effs, true)
	var hands: Array = Vfx.find(main.player, "", "*")
	var bones := []
	for h in hands:
		bones.append(String(h.bone_name))
	var has_bones: bool = main.player_body != null and main.player_body.active_model() != null \
		and not main.player_body.active_model().find_children("*", "Skeleton3D", true, false).is_empty() \
		and (main.player_body.active_model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).find_bone("Bip01 L Hand") >= 0
	if has_bones:
		check(bones.has("Bip01 L Hand") and bones.has("Bip01 R Hand"), "VFX_Hands na obu dłoniach (%s)" % str(bones))
	check(sv.made.count("fx/vfx_hands") == (2 if has_bones else 0), "VFX_Hands: model tylko przy kościach dłoni")
	# trafienie: pętla dla ContinuousVfx, usunięcie po wygaśnięciu
	mg14["continuous_vfx"] = true
	check(bool(main.magic.effect(14).get("continuous_vfx", false)), "rekord efektu modyfikowalny w teście")
	mg14["hit_vfx"] = "VFX_DestructHit"
	sv.made.clear()
	main.magic.inflict(me, me, {"id": "vfx_t", "name": "t", "kind": "spell"}, [{"effect": 14, "min": 1, "max": 1, "duration": 2}])
	check(sv.made.has("fx/vfx_destructhit"), "nałożenie: Hit Visual (%s)" % str(sv.made))
	var hit := Vfx.find(main.player, "14")
	var looped := false
	for x in hit:
		looped = looped or bool(x.loop)
	check(looped, "ContinuousVfx: efekt trafienia w pętli")
	sv.made.clear()
	main.magic.inflict(me, me, {"id": "vfx_t2", "name": "t2", "kind": "spell"}, [{"effect": 14, "min": 1, "max": 1, "duration": 2}])
	var loops := 0
	for x in Vfx.find(main.player, "14"):
		if bool(x.loop):
			loops += 1
	check(loops == 1, "pętla tego samego efektu nie jest dodawana drugi raz")
	for i in 4:
		main.magic.tick(me, 1.0)
	await _frames(2)
	var left := 0
	for x in Vfx.find(main.player, "14"):
		if bool(x.loop):
			left += 1
	check(left == 0, "wygaśnięcie efektu: removeEffect")
	mg14["continuous_vfx"] = false
	# wybuch: model obszaru w świecie w skali obszar × 2
	mg14["area_vfx"] = "VFX_DestructArea"
	var before: int = sv.spawned
	sv.explode([{"effect": 14, "area": 5}, {"effect": 14, "area": 0}], Vector3(1, 2, 3))
	check(sv.spawned == before + 1, "explodeSpell: tylko efekty z obszarem")
	var wfx: Node3D = null
	for c in main.get_children():
		if String(c.name).contains("MWVfxWorld"):
			wfx = c
	check(wfx != null and wfx.global_position.distance_to(Vector3(1, 2, 3)) < 1e-3 and is_equal_approx(wfx.scale.x, 10.0), "model obszaru w punkcie trafienia, skala 10")
	# pocisk
	mg14["bolt_vfx"] = "VFX_DestructBolt"
	mg14["color"] = [200, 100, 0]
	sv.made.clear()
	var b1: Node3D = sv.bolt_node([{"effect": 14, "range": 2}], [{"effect": 14, "range": 2}])
	check(b1 != null and sv.made == ["fx/vfx_destructbolt"], "pocisk: Bolt Visual")
	var bl := b1.find_child("BoltLight", true, false) as OmniLight3D
	check(bl != null and bl.light_color.is_equal_approx(Color8(200, 100, 0)), "światło pocisku w kolorze efektu")
	check(b1.find_child("Spin", true, false) != null, "obrót pocisku (RotateCallback)")
	var bfx = b1.find_child("MWVfx", true, false)
	check(bfx != null and bool(bfx.unbounded), "pocisk: czas efektu bez zawijania")
	var over2: MeshInstance3D = b1.find_child("Over", true, false)
	var t2 := (over2.get_active_material(0) as StandardMaterial3D).albedo_texture
	check(t2 != null and String(t2.get_meta("name", "")) == "vfx_fire.tga", "jeden pocisk: tekstura cząsteczek pierwszego efektu")
	sv.made.clear()
	var all3 := [{"effect": 14, "range": 2}, {"effect": 75, "range": 0}, {"effect": 14, "range": 2}]
	var b2: Node3D = sv.bolt_node(all3, [all3[0], all3[2]])
	check(sv.made.size() == 2 and sv.made[0] == "fx/vfx_multiple3", "kilka pocisków: VFX_Multiple<liczba efektów> (%s)" % str(sv.made))
	var dm := b2.find_child("Dummy01", true, false)
	check(dm != null and dm.get_child_count() == 1, "drugi model na węźle Dummy01")
	var over3: MeshInstance3D = b2.find_child("Over", true, false)
	check((over3.get_active_material(0) as StandardMaterial3D).albedo_texture == null, "kilka pocisków: bez tekstury cząsteczek")
	check(sv.bolt_sounds([{"effect": 14}, {"effect": 14}]).size() == 1, "dźwięki lotu bez powtórzeń")
	b1.free()
	b2.free()
	# odbicie: VFX_Reflect na celu (ActiveSpells)
	var vn: Node3D = null
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == "synth_villager":
				vn = n
	if vn != null:
		var vic: Dictionary = main.combat.fighter_of(vn)
		# dane testowe bez rekordu Odbicia (68) – rekord dopisany w teście
		main.magic.records._all("magiceffect")["68"] = {"index": 68, "name": "Reflect", "school": 3, "school_skill": 14,
			"base_cost": 10.0, "flags": 0, "color": [255, 255, 255]}
		main.magic.inflict(vic, vic, {"id": "refl_t", "name": "r", "kind": "spell"}, [{"effect": 68, "min": 100, "max": 100, "duration": 30}])
		main.magic.tick(vic, 0.1)
		check(float(main.magic.effects(vic).get("68", 0.0)) >= 100.0, "cel z odbiciem 100 (%s)" % str(main.magic.effects(vic).get("68")))
		sv.made.clear()
		var rr: Dictionary = main.magic.inflict(vic, me, {"id": "fire_t", "name": "f", "kind": "spell"}, [{"effect": 14, "min": 1, "max": 1, "duration": 0}])
		check(bool(rr.get("reflected", false)) and sv.made.has("fx/vfx_reflect"), "odbicie: VFX_Reflect na celu (%s)" % str(sv.made))
		check(not Vfx.find(vn, "68").is_empty(), "efekt odbicia przypięty do celu")
	else:
		check(false, "brak NPC synth_villager w komórce testu")
	# animacja glTF z NiKeyframeController (emiter krążący w efekcie rzucania): prowadzona czasem efektu,
	# długość efektu obejmuje ją (FindMaxControllerLengthVisitor)
	var km := Node3D.new()
	var em := Node3D.new()
	em.name = "Emitter"
	km.add_child(em)
	var kap := AnimationPlayer.new()
	kap.name = "AnimationPlayer"
	km.add_child(kap)
	var ka := Animation.new()
	ka.length = 1.5
	var kt := ka.add_track(Animation.TYPE_POSITION_3D)
	ka.track_set_path(kt, NodePath("Emitter"))
	ka.position_track_insert_key(kt, 0.0, Vector3.ZERO)
	ka.position_track_insert_key(kt, 1.5, Vector3(3, 0, 0))
	var klib := AnimationLibrary.new()
	klib.add_animation("default", ka)
	kap.add_animation_library("", klib)
	var kfx = Vfx.make(km, "kf", false)
	root.add_child(kfx)
	check(absf(float(kfx.max_length) - 1.5) < 1e-4, "długość efektu z animacji ruchu węzłów (%s)" % kfx.max_length)
	kfx.advance(0.75)
	check(absf(em.position.x - 1.5) < 1e-3, "emiter przesunięty czasem efektu (%s)" % em.position)
	kfx.queue_free()
	print("RESULT ", JSON.stringify({"test": "spell_vfx", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
