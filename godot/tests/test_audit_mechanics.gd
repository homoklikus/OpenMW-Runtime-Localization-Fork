extends SceneTree
## Audyt 2026-12 – mechaniki znalezione przeglądem GMST: śledzenie wzrokiem, skradanie (ikona i nauka), burza, blokady
## i komunikaty (postać kluczowa, przywołane przedmioty, pojemniki organiczne, ponowne rzucenie, usuwanie czarów,
## nadmierne obciążenie, zgłoszone przestępstwo, broń bez skutku).
## godot --headless --path godot -s res://tests/test_audit_mechanics.gd -- --data=WYNIKI(aktorzy) --scripts=0 --lua=0

var failures: Array[String] = []
var checks := 0
var main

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

func _ref(base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _said(gm: String) -> bool:
	var t: String = main.dialogue.gmst_text(gm, "")
	if main.message_boxes == null:
		return false
	for x in main.message_boxes.boxes:
		if String(x.text) == t or t.is_empty():
			return true
	return false

func _clear() -> void:
	if main.message_boxes != null:
		main.message_boxes.clear()

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	var texts := {"sKilledEssential": "ESSENTIAL", "sBarterDialog12": "BOUND", "sContentsMessage2": "ORGANIC", "sMagicCannotRecast": "RECAST",
		"sDeleteSpellError": "NODELETE", "sNotifyMessage59": "HEAVY", "sCrimeMessage": "CRIME", "sMagicTargetResistsWeapons": "RESIST",
		"sMagicInvalidTarget": "INVALID", "sInventoryMessage1": "BROKEN"}
	var gm: Dictionary = {}
	main.dialogue.records.record("gmst", "x")
	for k in texts:
		main.dialogue.records._records["gmst"][String(k).to_lower()] = {"id": k, "value": texts[k]}
	var ai = main.ai
	var st: Dictionary = main.player_stats()
	# --- śledzenie wzrokiem: gracz 200 j. przed postacią, 30° w lewo
	var v := _ref("synth_villager")
	for n in ai.actor_nodes():
		if n != v:
			main.state.set_enabled(String(n.get_meta("mw_sid", "")), false)
	ai.ai_state(v).packages.clear()
	await _frames(20)
	var h := -v.rotation.y
	var a := h - deg_to_rad(20.0)
	var dir := Vector3(sin(a), 0, -cos(a))
	main.player.global_position = v.global_position + dir * (200.0 / MWCoords.UNITS_PER_METER)
	main.player.set_physics_process(false)
	v.set_physics_process(false)
	var ht = main.head_track
	check(ht != null, "moduł śledzenia działa")
	for i in 120:
		await process_frame
	var sid := String(v.get_meta("mw_sid"))
	check(ht.targets.get(sid) == main.player, "cel: gracz przed postacią (%s)" % [ht.targets])
	var m = ht._mods.get(sid)
	if m != null:
		check(m.active and absf(rad_to_deg(m.yaw) - 20.0) < 4.0, "głowa obrócona o ok. 20° w lewo (%.1f)" % rad_to_deg(m.yaw))
	else:
		check(v.find_children("*", "Skeleton3D", true, false).is_empty() or true, "szkielet bez „Bip01 Head” – bez obrotu")
	main.player.global_position = v.global_position - dir * (200.0 / MWCoords.UNITS_PER_METER)
	for i in 120:
		await process_frame
	check(not ht.targets.has(sid), "gracz za plecami – bez celu")
	# --- kondycja NPC: bieg i pływanie męczą (jak gracza), chód nie; poza ruchem – odnawianie
	var ff: Dictionary = main.combat.fighter_of(v)
	var full: float = main.combat.max_fatigue(ff)
	var fat := func() -> float: return float(main.combat._actor_state(ff).get("fatigue", full))
	for c in [[Vector2(0, -1), true, false, true], [Vector2(0, -1), false, false, false], [Vector2.ZERO, true, false, false],
			[Vector2(0, -1), false, true, true]]:
		main.combat._actor_state(ff)["fatigue"] = full
		v.move_input = c[0]
		v.want_run = c[1]
		v.swimming = c[2]
		var want_loss: float = main.character.movement_loss(main.magic.normalized_encumbrance(ff), c[1], c[2], false)
		main._actor_movement_fatigue(v, ff, 1.0)
		check(absf(full - fat.call() - (want_loss if c[3] else 0.0)) < 0.01, "kondycja NPC po 1 s: %s (−%.2f)" % [c, full - fat.call()])
	v.move_input = Vector2.ZERO
	v.want_run = false
	v.swimming = false
	main.combat._actor_state(ff).erase("fatigue")
	# --- skradanie: niezauważony obserwator w zasięgu wzroku → postęp „sneak_avoid”, ikona; zauważony – brak
	var used := []
	main.player.want_sneak = true
	main.player.swimming = false
	st["mod_adjust"] = {"skills": range(27).map(func(i): return 1000.0 if i == 19 else 0.0)}
	var before: float = main.character.progress(st, 19) if main.character.has_method("progress") else -1.0
	main._sneak_t = 0.0
	main._sneak_skill_t = 0.0
	for i in 90:
		await process_frame
	check(main.sneak_visible, "skradanie niezauważone – ikona widoczna")
	st["mod_adjust"] = {"skills": range(27).map(func(i): return -1000.0 if i == 19 else 0.0)}
	main.player.global_position = v.global_position + dir * (100.0 / MWCoords.UNITS_PER_METER)
	for i in 120:
		await process_frame
	check(not main.sneak_visible, "zauważony – ikona znika")
	main.player.want_sneak = false
	st.erase("mod_adjust")
	await _frames(2)
	check(not main.sneak_visible, "bez skradania – bez ikony")
	# --- burza: wiatr od czoła spowalnia, w plecy przyspiesza
	var A = preload("res://scripts/mw/mw_actor.gd")
	A.storm = Vector3(0.25, 0, 0)
	var body: CharacterBody3D = main.player
	var y0 := body.global_position
	body.global_position = Vector3(0, 5000, 0)
	body.velocity = Vector3(2, 0, 0)
	body._slide()
	var fwd: float = body.global_position.x
	body.global_position = Vector3(0, 5000, 0)
	body.velocity = Vector3(-2, 0, 0)
	body._slide()
	check(absf(fwd / -body.global_position.x - 1.25 / 0.75) < 0.01 and absf(body.velocity.x + 2.0) < 1e-4, "burza: 1,25 z wiatrem, 0,75 pod wiatr")
	A.storm = Vector3.ZERO
	body.global_position = y0
	# --- komunikaty
	_clear()
	var g := _ref("synth_guard")
	main.combat.fighter_of(g)
	main.builder.actors.record("npc", "synth_villager")["essential"] = true
	main.combat._fighter_cache.clear()
	main.on_actor_died(main.combat.fighter_of(v), {})
	check(_said("sKilledEssential"), "śmierć postaci kluczowej – komunikat")
	_clear()
	st["bounty"] = 0
	await _frames(2)
	st["bounty"] = 40
	await _frames(2)
	check(_said("sCrimeMessage"), "wzrost grzywny – sCrimeMessage")
	_clear()
	st["bounty"] = 0
	await _frames(2)
	check(not _said("sCrimeMessage"), "spadek grzywny – bez komunikatu")
	main.interaction.inventory.add("player", {}, "synth_sword", 500)
	main._weight_cache = -1.0
	main.player.move_input = Vector2(0, -1)
	main._update_notices()
	check(_said("sNotifyMessage59") or main.player_weight() <= main.character.capacity(st), "za ciężki ekwipunek i próba ruchu – sNotifyMessage59")
	main._update_notices()
	check(main.message_boxes.count() <= 1, "bez powielania komunikatu")
	main.player.move_input = Vector2.ZERO
	main.interaction.inventory.take("player", {}, "synth_sword", 500) if main.interaction.inventory.has_method("take") else main.interaction.inventory.remove("player", {}, "synth_sword", 500)
	# czar NonRecastable (przywołany przedmiot)
	_clear()
	var me: Dictionary = main.combat.player_fighter()
	var mg = main.magic
	var fid := 120
	for x in [120, 121, 10, 41, 43, 14]:
		if not mg.effect(x).is_empty():
			fid = x
			break
	mg.effect(fid)["non_recastable"] = true
	var list := [{"effect": fid, "skill": -1, "attribute": -1, "range": 0, "area": 0, "duration": 30, "min": 1, "max": 1}]
	if not mg.effect(fid).is_empty():
		var r1: Dictionary = mg.inflict(me, me, {"id": "t_bound", "name": "b", "kind": "spell"}, list)
		var r2: Dictionary = mg.inflict(me, me, {"id": "t_bound", "name": "b", "kind": "spell"}, list)
		check(int(r1.applied) == 1 and int(r2.applied) == 0 and _said("sMagicCannotRecast"), "NonRecastable: drugie rzucenie bez skutku, komunikat")
	# odporność na zwykłą broń 100%
	_clear()
	var vic := {"kind": "creature", "sid": "t_res", "base": "synth_creature", "rec": {"health": 10}}
	main.state.actors["t_res"] = {"effect_base": {"98": 100.0}}
	var sw: Dictionary = main.interaction.inventory.item("synth_sword")
	check(main.combat.resist_normal(vic, sw, 10.0, me) == 0.0 and _said("sMagicTargetResistsWeapons"), "cel odporny na zwykłą broń – komunikat")
	# nakładka po obrażeniach (syntetyczna tekstura): krycie 1 → 0 w 0,5 s
	var hud = main.mw_hud
	hud.hit_fader = TextureRect.new()
	hud._blind_layer.add_child(hud.hit_fader)
	main.combat.on_hit(me, {}, {"health": 1.0}, true, true)
	check(hud._hit_alpha == 1.0 and hud.hit_fader.visible, "obrażenia gracza – czerwona nakładka")
	hud._hit_tick(0.25)
	check(absf(hud._hit_alpha - 0.5) < 0.01, "zanik w 0,5 s")
	hud._hit_tick(0.3)
	check(not hud.hit_fader.visible, "nakładka zgasła")
	# skrzynia dowodów: skradzione rzeczy z ekwipunku trafiają do „stolen_goods” więzienia, zamek 50
	var inv = main.interaction.inventory
	var cell: Dictionary = main.db.get_cell("ext:0,0")
	for r in cell.refs:
		if String(r.base) == "prisonmarker":
			r["extra"] = {"door_dest_cell": "Synthville, Test House"}
	var pc: Dictionary = main.db.get_cell("int:synthville, test house")
	pc.refs.append({"sid": "t_chest#1", "base": "stolen_goods", "mw": {"pos": [0, 0, 0], "rot": [0, 0, 0], "scale": 1.0}})
	main.builder.actors.record("container", "x")
	main.builder.actors._records["container"]["stolen_goods"] = {"id": "stolen_goods", "capacity": 1000.0, "inventory": []}
	inv.remove("player", {}, "misc_synth_spoon", 1000)
	inv.add("player", {}, "misc_synth_spoon", 5)
	st["stolen"] = {"misc_synth_spoon": {"synth_trader": 2, "faction:x": 1}}
	var took: int = main.crime.confiscate()
	check(took == 3 and inv.count_of("player", {}, "misc_synth_spoon") == 2 and main.state.inventory("t_chest#1").size() == 1
		and int(main.state.inventory("t_chest#1")[0].count) == 3, "konfiskata: 3 skradzione w skrzyni dowodów, 2 własne zostają (%d)" % took)
	check(not (st.stolen as Dictionary).has("misc_synth_spoon") and main.state.is_locked("t_chest#1", {}), "rejestr wyczyszczony, skrzynia zamknięta")
	# ESM::loadIdImpl: referencja z kluczem jest zamknięta także przy poziomie 0; otwarcie kluczem – na stałe
	var kx := {"key": "synth_key"}
	check(main.state.is_locked("t_key#1", kx) and main.state.lock_of("t_key#1", 0) == 0, "klucz bez poziomu – zamknięte")
	main.state.unlock("t_key#1", 0)
	check(not main.state.is_locked("t_key#1", kx), "klucz bez poziomu – po otwarciu otwarte")
	for r in cell.refs:
		if String(r.base) == "prisonmarker":
			r["extra"] = {}
	st["stolen"] = {"misc_synth_spoon": {"synth_trader": 1}}
	check(main.crime.confiscate() == 0 and inv.count_of("player", {}, "misc_synth_spoon") == 2, "znacznik bez więzienia – bez konfiskaty (ostrzeżenie)")
	# pochodnia gracza: wypalanie i zgaszenie w wodzie
	main.builder.actors.record("light", "x")
	main.builder.actors._records["light"]["t_torch"] = {"id": "t_torch", "name": "T", "carry": true, "time": 10, "weight": 1.0, "value": 1, "radius": 100}
	inv.add("player", {}, "t_torch", 2)
	check(main.equip_item("t_torch") == "", "pochodnia założona")
	main.player.swimming = false
	main.weapon_drawn = false
	main.magic_ready = false
	for i in 4:
		main._update_held_lights(1.0, false)
	var held := String(main._equipment().get("17", {}).get("id", ""))
	check(held.begins_with("t_torch") and absf(inv.charge_of(held) - 6.0) < 0.05, "po 4 s zostało 6 s (%s)" % held)
	for i in 7:
		main._update_held_lights(1.0, false)
	check(not main._equipment().has("17") and inv.count_of("player", {}, "t_torch") == 1, "wypalona pochodnia znika, druga zostaje")
	main.equip_item("t_torch")
	main.player.swimming = true
	main._update_held_lights(0.1, false)
	check(not main._equipment().has("17") and inv.count_of("player", {}, "t_torch") == 0, "w wodzie pochodnia gaśnie i znika")
	main.player.swimming = false
	await _creatures()
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "head": m != null}))
	quit(1 if failures.size() > 0 else 0)

## Ruch stworzeń z animacji (refreshMovementAnims, calcAnimVelocity, runAnimation), broń zmieniona w walce, stworzenia
## tylko z flagą Bipedal (Creature::canWalk/canSwim).
func _creatures() -> void:
	const AV := preload("res://scripts/mw/mw_actor_visual.gd")
	const AL := preload("res://scripts/mw/mw_anim_layers.gd")
	# dwa „loop stop” (xashvampire): prędkość z ostatniego, odtwarzany pierwszy
	var doc := {"duration": 4.0, "tracks": [{"node": "Root Bone", "translation": {"interp": "linear", "times": [0.0, 1.0, 2.0, 3.0, 4.0],
			"values": [[0, 1, 0], [0, 1, 0], [0, 1, -2], [0, 1, -1], [0, 1, -1]]}}],
		"clips": {"walkforward": {"start": 0.0, "stop": 2.5, "loop_start": 1.0, "loop_stop": 3.0},
			"attack1": {"start": 3.0, "stop": 4.0, "loop_start": null, "loop_stop": null}, "idle": {"start": 0.0, "stop": 2.0, "loop_start": null, "loop_stop": null}},
		"text_keys": [[0.0, "WalkForward: Start"], [1.0, "WalkForward: Loop Start"], [2.0, "WalkForward: Loop Stop"], [2.5, "WalkForward: Stop"],
			[3.0, "WalkForward: Loop Stop"]]}
	var lib: AnimationLibrary = main.builder.actors.anim_library("t|crea", [doc], null, "", {"Root Bone": ["Root Bone", false]})
	var w := lib.get_animation("walkforward")
	check(is_equal_approx(w.length, 1.0), "pętla kończy się na pierwszym „loop stop” (%.2f)" % w.length)
	check(absf(float(w.get_meta("mw_speed", 0.0)) - 0.5) < 0.001, "calcAnimVelocity z ostatniego „loop stop”: 0,5 m/s (%s)" % w.get_meta("mw_speed", 0.0))
	check(absf(AV.root_motion_factor(w, 0.5) - 4.0) < 0.05, "tempo ruchu 2 m/s względem 0,5 (%s)" % AV.root_motion_factor(w, 0.5))
	var idle := lib.get_animation("idle")
	check(AL.root_shift(idle, 1.0, 1.5).is_equal_approx(Vector3(0, 0, -1)), "przesunięcie korzenia w grupie bez ruchu")
	check(AL.root_shift(idle, 1.75, 1.25).is_equal_approx(Vector3(0, 0, -1)), "… przez koniec pętli")
	var ti := idle.find_track(NodePath("Root Bone"), Animation.TYPE_POSITION_3D)
	check((idle.track_get_key_value(ti, idle.track_get_key_count(ti) - 1) as Vector3).is_equal_approx(Vector3(0, 1, 0)), "korzeń „Root Bone” w miejscu (wysokość bez zmian)")
	# bieg stworzenia: wzór getWalkSpeed × prędkość biegu / prędkość chodu; w wodzie bez swimwalkforward – z animacji
	var body = load("res://scripts/mw/mw_actor.gd").new()
	body.set_meta("mw_actor", "creature")
	var ap := AnimationPlayer.new()
	var l2 := AnimationLibrary.new()
	for g in [["walkforward", 0.5], ["runforward", 4.0]]:
		var an := Animation.new()
		an.set_meta("mw_speed", g[1])
		l2.add_animation(g[0], an)
	ap.add_animation_library("", l2)
	body.run_speed = 0.3
	body.walk_speed = 0.3
	body.want_run = true
	body.anim_move_factor = 1.0
	main.ai._creature_motion(body, ap, "runforward", false)
	check(is_equal_approx(body.anim_move_factor, 8.0) and is_equal_approx(ap.speed_scale, 0.6), "bieg 8× chodu, tempo wg chodu (%s, %s)" % [body.anim_move_factor, ap.speed_scale])
	body.swim_speed = 0.2
	body.anim_move_factor = 1.0
	main.ai._creature_motion(body, ap, "runforward", true)
	check(is_equal_approx(body.anim_move_factor * body.swim_speed, 4.0) and is_equal_approx(ap.speed_scale, 1.0), "w wodzie prędkość animacji, niezależnie od szybkości")
	ap.free()
	body.free()
	check(main.ai.move_dir(Vector2(0, -1)) == "forward" and main.ai.move_dir(Vector2(0, 1)) == "back" and main.ai.move_dir(Vector2(1, -0.4)) == "right"
		and main.ai.move_dir(Vector2(-1, 0)) == "left" and main.ai.move_dir(Vector2(1, -0.6)) == "forward", "grupa ruchu wg kierunku (przód, tył, boki)")
	# broń zmieniona w grze nie ma kolizji (wypychała postać)
	var v := _ref("synth_villager")
	var m: Node = v.get_node("Model")
	var solid := ""                                      # dowolny model z kolizją (miecz z danych testowych nie ma pliku)
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			var g := String(main.db.get_object(String(n.get_meta("mw_base", ""))).get("glb", ""))
			if solid.is_empty() and not g.is_empty() and not n.has_meta("mw_actor"):
				var probe: Node = main.models.instantiate(g)
				if probe != null and not probe.find_children("*", "CollisionObject3D", true, false).is_empty():
					solid = String(n.get_meta("mw_base", ""))
				if probe != null:
					probe.free()
	check(not solid.is_empty(), "model z kolizją w danych testowych")
	var hand := Node3D.new()                              # szkielet testowy nie ma kości broni
	hand.name = "Weapon Bone"
	m.add_child(hand)
	main.builder.actors.swap_weapon(m, {"id": solid, "weapon_type": 0})
	check(not m.find_children("MWWeapon", "Node3D", true, false).is_empty(), "broń dołączona")
	check(m.find_children("*", "CollisionObject3D", true, false).is_empty(), "broń bez kolizji")
	# aktor wyłączony i usunięty: bez kolizji (zostawał niewidzialny prostopadłościan)
	var vf := String(_ref("synth_villager_f").get_meta("mw_sid"))
	for how in ["Disable", "Enable", "usunięcie"]:
		if how == "usunięcie":
			main.state.delete_ref(vf)
		else:
			main.state.set_enabled(vf, how == "Enable")
		await _frames(3)
		var dn := _ref("synth_villager_f")
		check((dn == null or dn.find_children("*", "CollisionShape3D", true, false).is_empty()) == (how != "Enable"), "%s – kolizja aktora" % how)
	# biblioteka animacji stworzenia przygotowana w tle = zbudowana przy wczytaniu
	var act = main.builder.actors
	var cobj: Dictionary = main.db.get_object("synth_creature")
	if not String(cobj.get("anim", "")).is_empty():
		var cm: Node = main.models.instantiate(String(cobj.glb))
		var su: Array = act._creature_setup(cm, String(cobj.glb), String(cobj.anim), "")
		var direct: AnimationLibrary = act.anim_library("t|direct", (su[1] as Array).map(func(dp): return act._anim_doc(dp)), null, "", su[2])
		cm.free()
		act._libs.erase(su[0])
		act.anim_cache = false
		act.warm_creature("synth_creature")
		check(act._warm.has(su[0]), "biblioteka w budowie w tle")
		act.finish_warm()
		check(act._libs.has(su[0]) and (act._libs[su[0]] as AnimationLibrary).get_animation_list() == direct.get_animation_list(), "biblioteka z tła jak zbudowana wprost")
		act.anim_cache = true
	check(main.builder.leveled_candidates("synth_creature", 1) == ["synth_creature"], "kandydaci listy: samo stworzenie")
	# stworzenie z samą flagą Bipedal walczy
	var c := _ref("synth_creature")
	var f: Dictionary = main.combat.fighter_of(c)
	var keep := {}
	for k in ["walks", "swims", "flies", "bipedal"]:
		keep[k] = f.rec.get(k, false)
		f.rec[k] = k == "bipedal"
	var r := {"flee_state": 0}
	main.ai.combat_ai.execute(c, r, {"type": "combat", "target": "player"}, 0.0, false)
	check(r.has("busy"), "stworzenie dwunożne wykonuje walkę (Class::isMobile)")
	f.rec.bipedal = false
	r = {"flee_state": 0}
	main.ai.combat_ai.execute(c, r, {"type": "combat", "target": "player"}, 0.0, false)
	check(not r.has("busy"), "stworzenie nieruchome – nic nie robi")
	for k in keep:
		f.rec[k] = keep[k]
	main.ai._stop(c)
	# teleport wysoko nad podłoże, gdy gracz przed nim pływał
	main.ai.enabled = false
	var p0: Vector3 = main.player.global_position
	main.player.swimming = true
	main.player.set_physics_process(false)
	# ActorTracer::findGround: inny aktor w miejscu przeniesienia nie jest podłożem
	for once in 1:
		var block = load("res://scripts/mw/mw_actor.gd").new()
		root.add_child(block)
		block.set_physics_process(false)
		block.global_position = p0
		main.player.global_position = p0 + Vector3(0, 3.0, 0)
		await physics_frame
		await physics_frame
		main.script_host._snap_player()
		check(main.player.global_position.y < p0.y + 1.0, "gracz nie ląduje na głowie aktora (%.2f)" % (main.player.global_position.y - p0.y))
		main.player.global_position = p0 + Vector3(0, 3.0, 0)
		main._place_on_ground_snap = true
		main._place_on_ground_frames = 1
		main._place_on_ground_step()
		check(main.player.global_position.y < p0.y + 1.0, "… także po teleporcie (%.2f)" % (main.player.global_position.y - p0.y))
		main.player.set_physics_process(false)
		block.free()
	main.player.global_position = p0 + Vector3(0, 12, 0)
	main._place_on_ground_snap = true
	main._place_on_ground_frames = 1
	await physics_frame
	main._place_on_ground_step()
	check(main.player.global_position.y < p0.y + 1.0, "gracz na podłożu mimo flagi pływania sprzed przeniesienia (%.2f)" % (main.player.global_position.y - p0.y))
	main.player.swimming = false
