extends SceneTree
## Etap 10 (roadmapa 1.4): blok tarczą jak OpenMW 0.51 (blockMeleeAttack, isReadyToBlock, refreshHitRecoilAnims):
## także NPC, kąt do atakującego fCombatBlockLeftAngle…fCombatBlockRightAngle, bez bloku przy broni dwuręcznej,
## powaleniu i paraliżu, setBlock → animacja „shield” (block start – block stop).
## godot --headless --path godot -s res://tests/test_block.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var cb = main.combat
	var inv = main.interaction.inventory
	var me: Dictionary = cb.player_fighter()
	var g := _ref(main, "synth_guard")
	if g == null:
		check(false, "brak NPC synth_guard")
		_finish()
		return
	g.set_physics_process(false)
	var gf: Dictionary = cb.fighter_of(g)
	# gracz z tarczą, strażnik przed graczem
	inv.add("player", {}, "synth_shield", 1)
	main.equip_item("synth_shield")
	check(not cb.equipment(me).get(cb.EQ.SLOT_CARRIED_LEFT, {}).is_empty(), "tarcza w lewej ręce gracza")
	main.player.global_position = g.global_position + Vector3(0, 0, 2.0)
	main.player.rotation.y = 0.0                      # patrzy w −Z – na strażnika
	main.weapon_drawn = false
	await physics_frame
	main.player.global_position = g.global_position + Vector3(0, 0, 2.0)
	check(absf(cb.block_angle(gf, me)) < 1.0, "kąt do atakującego przed sobą ≈ 0° (%.1f)" % cb.block_angle(gf, me))
	check(cb.ready_to_block(me), "gotowy do bloku bez dobytej broni (typ broni None)")
	main.player_stats().erase("block")
	check(cb.block(gf, me, {}, 10.0, 1.0, 0), "blok gracza (rzut 0)")
	check(bool(main.player_stats().get("block", false)), "setBlock gracza")
	main.player.rotation.y = PI                       # plecami do strażnika
	check(absf(absf(cb.block_angle(gf, me)) - 180.0) < 1.0, "atakujący z tyłu: 180°")
	check(not cb.block(gf, me, {}, 10.0, 1.0, 0), "z tyłu bez bloku")
	main.player.rotation.y = deg_to_rad(60.0)         # obrót w lewo: atakujący po prawej (kąt ujemny)
	var a60: float = cb.block_angle(gf, me)
	check(absf(absf(a60) - 60.0) < 1.0, "obrót o 60° (%.1f)" % a60)
	var left := float(cb._gmst("fCombatBlockLeftAngle", -90.0))
	var right := float(cb._gmst("fCombatBlockRightAngle", 30.0))
	check(a60 > right, "atakujący po prawej: kąt dodatni (%.1f)" % a60)
	check(cb.block(gf, me, {}, 10.0, 1.0, 0) == (a60 >= left and a60 <= right), "zakres kątów bloku %.0f…%.0f (kąt %.1f)" % [left, right, a60])
	main.player.rotation.y = 0.0
	# NPC: tarcza w ekwipunku, gracz przed strażnikiem
	inv.add(gf.sid, gf.rec, "synth_shield", 1)
	var gsh: Dictionary = cb.equipment(gf).get(cb.EQ.SLOT_CARRIED_LEFT, {})
	check(not gsh.is_empty() and String(gsh.get("id", "")) == "synth_shield", "NPC zakłada tarczę (%s)" % str(gsh.get("id", "")))
	g.global_basis = Basis.IDENTITY
	main.player.global_position = g.global_position + Vector3(0, 0, -2.0)
	check(absf(cb.block_angle(me, gf)) < 1.0, "NPC: gracz przed nim")
	cb._actor_state(gf).erase("block")
	check(cb.block(me, gf, {}, 10.0, 1.0, 0), "blok NPC (OpenMW – każdy aktor z ekwipunkiem)")
	check(bool(cb._actor_state(gf).get("block", false)), "setBlock NPC")
	# broń dwuręczna – bez bloku (updateCarriedLeftVisible)
	g.set_meta("mw_weapon_anim", {"weapon_type": 2})
	check(not cb.ready_to_block(gf), "broń dwuręczna: bez bloku")
	g.set_meta("mw_weapon_anim", {"weapon_type": 1})
	check(cb.ready_to_block(gf), "broń jednoręczna: blok")
	g.remove_meta("mw_weapon_anim")
	# powalenie
	cb._actor_state(gf)["knocked_down"] = true
	check(not cb.block(me, gf, {}, 10.0, 1.0, 0), "powalony bez bloku")
	cb._actor_state(gf).erase("knocked_down")
	# animacja „shield” po bloku
	var ap: AnimationPlayer = main._death_player(g)
	cb._actor_state(gf)["block"] = true
	main._update_block(cb._actor_state(gf), ap)
	check(not bool(cb._actor_state(gf).get("block", false)), "setBlock zużyty w refreshHitRecoilAnims")
	if ap != null and ap.has_animation("shield"):
		check(preload("res://scripts/mw/mw_anim_layers.gd").of(ap).is_playing("shield"), "animacja shield")
	# odrzut po trafieniu (setHitRecovery): bez powalenia – flaga, animacja hitN, bez bloku w trakcie
	cb._actor_state(gf).erase("hit_recovery")
	cb.test_roll = 0                                 # rzut 0 < szansa powalenia (≥ iKnockDownOddsBase) – bez powalenia
	cb.on_hit(gf, me, {"health": 1.0}, true)
	cb.test_roll = -1
	check(bool(cb._actor_state(gf).get("hit_recovery", false)) and not bool(cb._actor_state(gf).get("knocked_down", false)), "trafienie: setHitRecovery")
	check(not cb.block(me, gf, {}, 10.0, 1.0, 0), "w odrzucie bez bloku")
	cb.on_hit(gf, {}, {"health": 1.0}, true)
	main._update_hit(cb._actor_state(gf), ap, g)
	if ap != null and not main._random_group(ap, "hit").is_empty():
		var hg := String(cb._actor_state(gf).get("hit_anim", ""))
		check(hg.begins_with("hit") and preload("res://scripts/mw/mw_anim_layers.gd").of(ap).is_playing(hg), "animacja odrzutu %s" % hg)
	else:
		main._update_hit(cb._actor_state(gf), ap, g)
	cb._actor_state(gf).erase("hit_recovery")
	cb._actor_state(gf).erase("hit_anim")
	cb.on_hit(gf, {}, {"health": 1.0}, true)
	check(not bool(cb._actor_state(gf).get("hit_recovery", false)), "bez atakującego – bez odrzutu")
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "block", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
