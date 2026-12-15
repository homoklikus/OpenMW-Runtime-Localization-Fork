extends SceneTree
## Etap 10 (roadmapa 2.4): wygląd wilkołaka jak OpenMW 0.51 – NpcAnimation z Type_Werewolf (skóra [Models] wolfskin /
## wolfskin1st w wariancie „x”, jej kształty i animacje, głowa i włosy z części WerewolfHead/WerewolfHair, bez części
## ciała rasy; kolizja z modelu klasy), rebuild przy zmianie typu postaci, nakładka ekranu i pole widzenia
## General_Werewolf_FOV w pierwszej osobie (Player::update), dźwięki WolfEquip/WolfSwing/WolfRun.
## godot --headless --path godot -s res://tests/test_werewolf.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _mesh_names(n: Node) -> Array:
	var out := []
	if n == null:
		return out
	for m in n.find_children("*", "MeshInstance3D", true, false):
		out.append(String(m.name))
	return out

func _has(names: Array, prefix: String) -> bool:
	for nm in names:
		if String(nm).begins_with(prefix):
			return true
	return false

## Obrót kości „Bip01 Spine” w animacji idle (kąt wokół X w stopniach) – rozpoznanie źródła animacji.
func _idle_spine_deg(model: Node) -> float:
	var ap := model.get_node_or_null("MWAnimations") as AnimationPlayer
	if ap == null or not ap.has_animation("idle"):
		return -999.0
	var a := ap.get_animation("idle")
	for ti in a.get_track_count():
		if String(a.track_get_path(ti)).ends_with(":Bip01 Spine") and a.track_get_type(ti) == Animation.TYPE_ROTATION_3D \
				and a.track_get_key_count(ti) > 0:
			var q: Quaternion = a.track_get_key_value(ti, 0)
			return rad_to_deg(q.get_euler().x)
	return -998.0

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var vn: Node3D = null
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == "synth_villager" and n.get_node_or_null("Model") != null:
				vn = n
	check(vn != null, "NPC synth_villager w komórce")
	if vn == null:
		_end()
		return
	# --- NPC ---------------------------------------------------------------------------------------------
	var before := _mesh_names(vn.get_node("Model"))
	check(_has(before, "Tri Left Hand") and not _has(before, "Tri Wolf"), "zwykły NPC: części rasy, bez skóry wilkołaka (%s)" % str(before))
	var shape_before = null
	for c in vn.get_children():
		if c is CollisionShape3D:
			shape_before = (c as CollisionShape3D).shape
	check(vn.get_node("Model").has_meta("mw_half_extents"), "NPC: półwymiary kolizji z „Bounding Box” szkieletu")
	var he_before = vn.get_node("Model").get_meta("mw_half_extents", Vector3.ZERO)
	var f: Dictionary = main.combat.fighter_of(vn)
	main.scripts.set_werewolf(f, true)
	await _frames(2)
	var wm := vn.get_node_or_null("Model")
	check(wm != null and bool(wm.get_meta("mw_werewolf", false)), "NPC po BecomeWerewolf: nowy wygląd wilkołaka")
	var wn := _mesh_names(wm)
	check(_has(wn, "Tri Wolf Chest"), "skóra wilkołaka: tułów ze skinningiem (%s)" % str(wn))
	check(_has(wn, "Tri Wolf Snout"), "skóra wilkołaka: sztywny kształt na węźle Head")
	check(_has(wn, "Tri B_N_Werewolf_Head") and _has(wn, "Tri B_N_Werewolf_Hair"), "głowa i włosy z WerewolfHead/WerewolfHair")
	check(not _has(wn, "Tri Left Hand") and not _has(wn, "Tri Chest") and not _has(wn, "Tri B_N_Synth_M_Head"),
		"bez części ciała rasy i głowy NPC (getBodyParts dla wilkołaka – pusto)")
	var skin_mesh: MeshInstance3D = null
	for m in wm.find_children("Tri Wolf Chest", "MeshInstance3D", true, false):
		skin_mesh = m
	check(skin_mesh != null and skin_mesh.skin != null and skin_mesh.get_node_or_null(skin_mesh.skeleton) is Skeleton3D,
		"tułów przepięty na szkielet wilkołaka")
	check(absf(_idle_spine_deg(wm) - 30.0) < 1.0, "animacje z xskin.kf (idle: kręgosłup 30°, %s)" % _idle_spine_deg(wm))
	check(wm.has_meta("mw_half_extents") and wm.get_meta("mw_half_extents", Vector3.ZERO) == he_before,
		"kolizja z modelu klasy (base_anim) bez zmian (%s)" % str(he_before))
	var shape_after = null
	for c in vn.get_children():
		if c is CollisionShape3D:
			shape_after = (c as CollisionShape3D).shape
	if shape_before is BoxShape3D and shape_after is BoxShape3D:
		check((shape_before as BoxShape3D).size.is_equal_approx((shape_after as BoxShape3D).size), "kształt kolizji bez zmian")
	check(main.swish_sound(main.combat.fighter_of(vn)).begins_with("WolfSwing"), "wilkołak: zamach – WolfSwing*")
	main.scripts.set_werewolf(main.combat.fighter_of(vn), false)
	await _frames(2)
	var back := _mesh_names(vn.get_node_or_null("Model"))
	check(_has(back, "Tri Left Hand") and not _has(back, "Tri Wolf"), "UndoWerewolf: zwykły wygląd z powrotem")
	check(main.swish_sound(main.combat.fighter_of(vn)) == "Weapon Swish", "zwykły NPC: Weapon Swish")
	check(main.random_sound("WolfEquip") == "WolfEquip1", "searchRandom: WolfEquip1")
	# --- gracz -------------------------------------------------------------------------------------------
	var pb = main.player_body
	var pc = main.player_camera()
	var cam := main.player.get_node("Camera3D") as Camera3D
	var fov0 := cam.fov
	main.scripts.set_werewolf(main.combat.player_fighter(), true)
	await _frames(3)
	check(pb.model != null and bool(pb.model.get_meta("mw_werewolf", false)), "gracz: skóra wilkołaka w 3. osobie")
	check(pb.fp_model != null and _has(_mesh_names(pb.fp_model), "Tri Wolf Claw"), "gracz: pazury wilkołaka w 1. osobie (skin.1st)")
	check(pb.fp_model != null and not _has(_mesh_names(pb.fp_model), "Tri B_N_Werewolf_Head"), "1. osoba bez głowy wilkołaka")
	if pc != null and not pc.is_first_person():
		pc.toggle_view_mode(true)
		await _frames(2)
	var fp: bool = pc == null or pc.is_first_person()
	check(fp, "widok pierwszej osoby")
	check(is_equal_approx(cam.fov, 150.0), "pole widzenia General_Werewolf_FOV = 150 (%s)" % cam.fov)
	var wf = main.mw_hud.wolf_fader
	check(wf != null and wf.visible and wf.texture != null, "nakładka ekranu wilkołaka widoczna")
	check(wf != null and wf.get_index() < main.mw_hud.blind_fader.get_index(), "nakładka pod oślepieniem (kolejność ScreenFader)")
	main.settings["werewolf_overlay"] = false
	await _frames(2)
	check(wf != null and not wf.visible, "[GUI] werewolf overlay = false – bez nakładki")
	main.settings["werewolf_overlay"] = true
	if pc != null:
		pc.toggle_view_mode(true)
		await _frames(2)
		check(not pc.is_first_person() and is_equal_approx(cam.fov, fov0), "3. osoba: pole widzenia z ustawień (%s)" % cam.fov)
		check(wf != null and not wf.visible, "3. osoba: bez nakładki")
		pc.toggle_view_mode(true)
		await _frames(2)
	# dźwięki: bieg wilkołaka (pętla), dobycie (WolfEquip)
	main.player.want_run = true
	main.player.move_input = Vector2(0, -1)
	main._update_werewolf_sounds()
	check(main.audio.is_playing_on("player", "WolfRun"), "bieg wilkołaka: WolfRun w pętli")
	main.weapon_drawn = true
	main._update_werewolf_sounds()
	check(not main.audio.is_playing_on("player", "WolfRun"), "z dobytymi pazurami – bez WolfRun")
	check(main._wolf_drawn, "dobycie zarejestrowane (WolfEquip)")
	main.weapon_drawn = false
	main.player.move_input = Vector2.ZERO
	main.player.want_run = false
	check(main.swish_sound(main.combat.player_fighter()).begins_with("WolfSwing"), "gracz wilkołak: WolfSwing*")
	main.scripts.set_werewolf(main.combat.player_fighter(), false)
	await _frames(3)
	check(pb.model != null and not bool(pb.model.get_meta("mw_werewolf", false)), "gracz: zwykły wygląd po UndoWerewolf")
	check(is_equal_approx(cam.fov, fov0), "pole widzenia z ustawień po UndoWerewolf")
	check(wf == null or not wf.visible, "bez nakładki po UndoWerewolf")
	_end()

func _end() -> void:
	print("RESULT ", JSON.stringify({"test": "werewolf", "checks": checks, "failures": failures}))
	quit(1 if not failures.is_empty() else 0)
