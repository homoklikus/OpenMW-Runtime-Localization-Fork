extends SceneTree
## Ustawienia OpenMW 0.52 obsługiwane od końcowej stabilizacji: wartości liczbowe wzorów z apps/openmw i stan obiektów
## Godota po zmianie ustawienia (oraz powrót do wartości domyślnej).
## godot --headless --path godot -s res://tests/test_settings052.gd -- --data=WYNIKI(aktorzy) --scripts=0

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001 * maxf(1.0, absf(b))

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var pc: Dictionary = main.character.build(main.default_choice())
	pc["equipment"] = main.player_stats().get("equipment", {})
	main.state.player["character"] = pc
	var s: Dictionary = main.settings
	var U := MWCoords.UNITS_PER_METER
	# --- obraz ---
	s["screen_contrast"] = 1.2
	s["screen_gamma"] = 2.0
	main.apply_live_settings()
	var gl = main._gamma_layer
	check(gl != null and is_equal_approx(gl.get_child(0).material.get_shader_parameter("inv_gamma"), 0.5), "contrast/gamma: przebieg pełnoekranowy")
	s.erase("screen_contrast"); s.erase("screen_gamma")
	main.apply_live_settings()
	check(main._gamma_layer == null, "contrast/gamma domyślne: bez przebiegu")
	s["antialiasing"] = "smaa"
	main.apply_live_settings()
	check(main.get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, "antialiasing: SMAA")
	s.erase("antialiasing")
	main.apply_live_settings()
	check(main.get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "antialiasing domyślnie wyłączone")
	var e = main.envr
	s["use_distant_fog"] = true
	main.apply_live_settings()
	var f := float(e.wm.result.get("dl_fog_factor", 1.0))
	var o := float(e.wm.result.get("dl_fog_offset", 0.0))
	check(_near(e.env.fog_depth_begin, f * (16384.0 - o * 40960.0) / U) and _near(e.env.fog_depth_end, f * (1.0 - o) * 40960.0 / U),
		"distant fog: zakres terenu (%s–%s)" % [e.env.fog_depth_begin, e.env.fog_depth_end])
	check(e._distant_range("interior", 0.1).is_equal_approx(Vector2(16384.0 * 0.8, 16384.0) / U), "distant fog: wnętrze, gęstość co najmniej 0,2")
	s.erase("use_distant_fog")
	main.apply_live_settings()
	check(e.distant_fog.is_empty() and not _near(e.env.fog_depth_end, f * (1.0 - o) * 40960.0 / U), "distant fog wyłączona: zakres z odległości widzenia")
	s["stomp_mode"] = 1; s["stomp_intensity"] = 2
	main.apply_live_settings()
	check(e.stomp_mode == 1 and e.STOMP[e.stomp_intensity] == [150.0, 60.0], "stomp: tryb i siła")
	s.erase("stomp_mode"); s.erase("stomp_intensity")
	# --- sterowanie i dźwięk ---
	s["camera_y_multiplier"] = 2.0
	main.apply_live_settings()
	check(main.player.controller.camera_y_multiplier == 2.0 and main.gamepad.camera_y_multiplier == 2.0, "camera y multiplier: mysz i pad")
	s.erase("camera_y_multiplier")
	s["sound_device"] = "nieistniejące"
	main.apply_live_settings()
	check(AudioServer.output_device == "Default", "sound device: nieznane urządzenie → domyślne")
	s.erase("sound_device")
	main.apply_live_settings()
	# --- rozgrywka ---
	var trader := _ref(main, "synth_trader")
	check(trader != null, "kupiec w komórce")
	var tr = main.trade
	var soul := ""
	for id in main.dialogue.db.records("creature") if main.dialogue.get("db") != null and main.dialogue.db.has_method("records") else []:
		if int(tr.records.record("creature", id).get("soul", 0)) > 0:
			soul = id
	if soul.is_empty():
		for id in ["synth_rat", "synth_creature", "synth_wolf", "synth_beast"]:
			if int(tr.records.record("creature", id).get("soul", 0)) > 0:
				soul = id
	print("dusza: ", soul)
	if not soul.is_empty():
		var n := int(tr.records.record("creature", soul).soul)
		check(tr.soul_value("misc_soulgem_grand", 200, soul) == 200 * n, "klejnot duszy: wartość × dusza")
		s["rebalance_soul_gem_values"] = true
		check(tr.soul_value("misc_soulgem_grand", 200, soul) == int(0.0001 * pow(n, 3) + 2.0 * n), "rebalance soul gem values")
		s.erase("rebalance_soul_gem_values")
	var cb = main.combat
	var p: Dictionary = cb.player_fighter() if cb.has_method("player_fighter") else {"kind": "player", "sid": "player", "node": main.player}
	var d0 := float(cb.hand_damage(p, false, 1.0).damage)
	s["strength_influences_hand_to_hand"] = 1
	check(_near(cb.hand_damage(p, false, 1.0).damage, d0 * float(cb.attributes(p)[0]) / 40.0), "strength influences hand to hand")
	s.erase("strength_influences_hand_to_hand")
	var ench := {"id": "x", "rec": {"enchant": "e"}}
	check(not cb.is_normal_weapon(ench), "zaczarowana broń nie jest zwykła (domyślnie)")
	s["enchanted_weapons_magical"] = false
	check(cb.is_normal_weapon(ench), "enchanted weapons are magical = false")
	s.erase("enchanted_weapons_magical")
	# classic calm: domyślnie walka przerywana stale, wyłączone – tylko przy nałożeniu
	var ff: Dictionary = cb.fighter_of(trader)
	for classic in [true, false]:
		s["classic_calm"] = classic
		main.magic.apply_calm(ff, 0.0)
		main.ai.start_combat(trader, main.player)
		main.magic.apply_calm(ff, 10.0)
		check(not main.ai.in_combat(trader), "Uspokojenie przerywa walkę (classic=%s)" % classic)
		main.ai.start_combat(trader, main.player)
		main.magic.apply_calm(ff, 10.0)
		check(main.ai.in_combat(trader) != classic, "kolejna klatka Uspokojenia (classic=%s)" % classic)
		main.ai.clear_combat(trader)
	s.erase("classic_calm")
	# show owned: isAllowedToUse
	check(not main.crime.focus_owned(trader), "show owned: NPC na nogach – nie")
	var own := 0
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if main.interaction.base_of(n).get("type", "") in ["DOOR", "MISC", "CONT", "WEAP", "BOOK"]:
				var ow: bool = bool(main.crime.ownership(main.interaction.extra_of(n)).owned)
				var typ := String(main.interaction.base_of(n).type)
				if typ != "DOOR":
					check(main.crime.focus_owned(n) == ow, "show owned = własność (%s)" % n.name)
				own += int(ow)
	print("cudze rzeczy: ", own)
	# swim upward correction i camera listener: tylko poza pierwszą osobą / słuchacz w kamerze
	var cam = main.player_camera()
	s["swim_upward_correction"] = true
	s["swim_upward_coef"] = 0.3
	cam.set_mode("first", true)
	for i in 4:
		await process_frame
	check(main.player.swim_up_coef == 0.0, "swim upward correction: pierwsza osoba – bez korekty")
	cam.set_mode("third", true)
	for i in 4:
		await process_frame
	check(is_equal_approx(main.player.swim_up_coef, 0.3), "swim upward correction: trzecia osoba (%s, %s)" % [main.player.swim_up_coef, cam.mode])
	check(cam.listener.is_current(), "słuchacz przy postaci")
	s["camera_listener"] = true
	for i in 4:
		await process_frame
	check(not cam.listener.is_current(), "camera listener: słuchacz w kamerze")
	for k in ["swim_upward_correction", "swim_upward_coef", "camera_listener"]:
		s.erase(k)
	print("RESULT ", JSON.stringify({"test": "settings052", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
