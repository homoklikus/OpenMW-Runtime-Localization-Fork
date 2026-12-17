extends SceneTree
## Roadmapa 1.1 (porównanie pływania z OpenMW – swimcmp): ruch w bok × 0,75 (Actor::getCurrentSpeed), ruch
## z animacji (movementFromAnimation – rytm przesunięcia korzenia), obrót w miejscu z grupami turn*/swimturn*
## (tylko trzecia osoba, tempo min(1,5; |obrót|/dt/π)), skala rasy NPC i poziom pływania z wymiarów renderowania.
## godot --headless --path godot -s res://tests/test_swim_move.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const MWActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")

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

func _add(ap: AnimationPlayer, name: String, length: float) -> void:
	var lib: AnimationLibrary = ap.get_animation_library(ap.get_animation_library_list()[0])
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	if lib.has_animation(name):
		lib.remove_animation(name)
	lib.add_animation(name, a)

func _run() -> void:
	# ruch korzenia: 1 m w 1 s, cały w pierwszej połowie (wyrzut) – chwilowe tempo 2× / 0× średniego
	var a := Animation.new()
	a.length = 1.0
	var tr := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tr, NodePath("Skeleton:Bip01"))
	a.position_track_insert_key(tr, 0.0, Vector3.ZERO)
	a.position_track_insert_key(tr, 0.5, Vector3(0, 0, 1.0))
	a.position_track_insert_key(tr, 1.0, Vector3(0, 0, 1.0))
	MWActorVisual.strip_root_motion(a)
	check(is_equal_approx(float(a.get_meta("mw_speed", 0.0)), 1.0), "średnie tempo (calcAnimVelocity) 1 m/s")
	check(absf(MWActorVisual.root_motion_factor(a, 0.25) - 2.0) < 0.01, "wyrzut: 2× średniego (%f)" % MWActorVisual.root_motion_factor(a, 0.25))
	check(absf(MWActorVisual.root_motion_factor(a, 0.75) - 0.2) < 0.01, "ślizg: dolna granica 0,2 (%f)" % MWActorVisual.root_motion_factor(a, 0.75))
	check(absf(MWActorVisual.root_motion_factor(a, 1.25) - 2.0) < 0.01, "pętla: następny cykl")
	check(is_equal_approx(float(a.position_track_interpolate(tr, 0.5).z), 0.0), "przesunięcie korzenia usunięte z pozy")
	check(is_equal_approx(MWActorVisual.root_motion_factor(Animation.new(), 0.3), 1.0), "bez danych ruchu – 1")
	# ResetAccumRootCallback (akumulacja (1, 1, 0)): poziome położenie Bip01 zerowane w każdej grupie, pion zostaje
	var ra := Animation.new()
	ra.length = 1.0
	var rt := ra.add_track(Animation.TYPE_POSITION_3D)
	ra.track_set_path(rt, NodePath("Skeleton:Bip01"))
	ra.position_track_insert_key(rt, 0.0, Vector3(-0.024, 1.096, -0.002))
	ra.position_track_insert_key(rt, 1.0, Vector3(0.03, 1.06, -0.027))
	MWActorVisual.reset_accum_root(ra)
	check((ra.track_get_key_value(rt, 0) as Vector3).is_equal_approx(Vector3(0, 1.096, 0))
		and (ra.track_get_key_value(rt, 1) as Vector3).is_equal_approx(Vector3(0, 1.06, 0)), "Bip01: poziomo 0, pion bez zmian")

	# wstęp grupy ruchu („start” → „loop start”) raz, potem pętla; ta sama grupa bez ponownego wstępu
	var apx := AnimationPlayer.new()
	var libx := AnimationLibrary.new()
	for nm in ["walkforward", "walkforward" + MWActorVisual.INTRO, "idle"]:
		var ax := Animation.new()
		ax.length = 0.5
		if nm == "walkforward":
			ax.loop_mode = Animation.LOOP_LINEAR
		libx.add_animation(nm, ax)
	apx.add_animation_library("", libx)
	root.add_child(apx)
	check(MWActorVisual.play_movement(apx, "walkforward"), "nowa grupa – start")
	check(String(apx.current_animation) == "walkforward" + MWActorVisual.INTRO, "najpierw wstęp (%s)" % apx.current_animation)
	check(not MWActorVisual.play_movement(apx, "walkforward"), "ta sama grupa w trakcie wstępu – bez restartu")
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 900:
		await process_frame
	check(String(apx.current_animation) == "walkforward", "po wstępie – pętla (%s)" % apx.current_animation)
	MWActorVisual.play_movement(apx, "idle")
	check(String(apx.current_animation) == "idle", "inna grupa bez wstępu (%s)" % apx.current_animation)
	apx.queue_free()

	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var pl = main.player
	pl.anim_move_factor = 1.0
	pl.move_input = Vector2(-1, 0)
	check(is_equal_approx(pl.move_mult(), 0.75), "ruch w bok × 0,75")
	pl.move_input = Vector2(-1, -0.6)
	check(is_equal_approx(pl.move_mult(), 1.0), "ukos (|x| ≤ 2|y|) bez zmiany")
	pl.move_input = Vector2(0, -1)
	pl.anim_move_factor = 1.5
	check(is_equal_approx(pl.move_mult(), 1.5), "mnożnik ruchu z animacji")
	pl.anim_move_factor = 1.0
	pl.move_input = Vector2.ZERO

	# obrót w miejscu w trzeciej osobie: turnright / turnleft, w pierwszej – bez
	var pb = main.player_body
	var ap: AnimationPlayer = pb.player() if pb != null else null
	check(ap != null, "postać gracza")
	if ap != null:
		for g in ["turnleft", "turnright", "swimturnleft", "swimturnright"]:
			_add(ap, g, 1.0)
		pb.set_shown(true)
		Input.action_release("move_forward")
		pl.velocity = Vector3.ZERO
		await _frames(3)
		var seen := ""
		for i in 10:
			pl.rotate_y(-0.03)                        # w prawo (MW: dodatni obrót)
			await process_frame
			seen = String(pb.current)
		check(seen == "turnright", "obrót w prawo – turnright (%s)" % seen)
		check(ap.speed_scale > 0.0 and ap.speed_scale <= 1.5, "tempo obrotu ≤ 1,5 (%f)" % ap.speed_scale)
		for i in 10:
			pl.rotate_y(0.03)
			await process_frame
			seen = String(pb.current)
		check(seen == "turnleft", "obrót w lewo – turnleft (%s)" % seen)
		await _frames(10)
		check(String(pb.current) != "turnleft", "po obrocie (0,05 s) – bezczynność (%s)" % pb.current)
		pb.set_shown(false)
		for i in 5:
			pl.rotate_y(-0.03)
			await process_frame
		check(not String(pb.current).begins_with("turn"), "pierwsza osoba – bez grup obrotu (%s)" % pb.current)

	# skala rasy NPC (Npc::adjustScale) i połowa wysokości renderowania
	var m := Node3D.new()
	m.set_meta("mw_race_scale", Vector3(1.25, 1.06, 1.25))
	m.set_meta("mw_half_extents", Vector3(0.42, 0.95, 0.41))
	var hz := MWActorVisual.apply_race_scale(m)
	check(m.scale.is_equal_approx(Vector3(1.25, 1.06, 1.25)), "skala modelu z wagi i wzrostu rasy")
	check(is_equal_approx(hz, 0.95 * 1.06), "połowa wysokości renderowania × wzrost (%f)" % hz)
	# kształt kolizji z Bounding Box (bez skali rasy), przed i po wejściu do drzewa
	m.set_meta("mw_box_center", Vector3(0, 0.95, 0))
	var act: CharacterBody3D = preload("res://scripts/mw/mw_actor.gd").new()
	check(MWActorVisual.apply_collision_box(act, m), "kształt z Bounding Box")
	root.add_child(act)
	var col := act.get_node_or_null("Capsule") as CollisionShape3D
	check(col != null and (col.shape as BoxShape3D).size.is_equal_approx(Vector3(0.84, 1.9, 0.82)) and col.position.is_equal_approx(Vector3(0, 0.95, 0)),
		"prostopadłościan 0,84 × 1,9 × 0,82 m, środek 0,95 m (%s)" % (str((col.shape as BoxShape3D).size) if col else "brak"))
	check(is_equal_approx(act.height, 1.9), "wysokość pływania z kształtu bez danych renderowania (%f)" % act.height)
	act.set_collision_box(Vector3(0.5, 1.0, 0.5), Vector3(0, 1.0, 0))
	check((col.shape as BoxShape3D).size.is_equal_approx(Vector3(1, 2, 1)), "zmiana kształtu po zbudowaniu (gracz)")
	act.queue_free()
	m.free()
	var npc_scaled := 0
	for n in main.ai.actor_nodes():
		var mdl := (n as Node).get_node_or_null("Model") as Node3D
		if n.get_meta("mw_actor", "") == "npc" and mdl != null and mdl.has_meta("mw_race_scale"):
			npc_scaled += 1
			check(mdl.scale.is_equal_approx(mdl.get_meta("mw_race_scale")), "NPC w świecie ze skalą rasy (%s)" % n.name)
	check(npc_scaled > 0, "NPC ze skalą rasy w świecie (%d)" % npc_scaled)
	print("RESULT ", JSON.stringify({"test": "swim_move", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
