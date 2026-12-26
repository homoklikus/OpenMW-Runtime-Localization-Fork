extends SceneTree
## Etap 10 (3.6): reguły wilkołaka i wampira poza wyglądem – odmowy aktywacji (Npc/Creature/Container/Book/
## Activator::activate, Class::defaultItemActivate: sWerewolfRefusal z dźwiękami Wolf*; także przeszukanie zwłok),
## Npc::getName (sWerewolfPopup, przy pełnej pomocy „(imię)”), Npc::getEncumbrance (0), Npc::getMaxSpeed
## (fWereWolfRunMult przy biegu bez broni), brak kroków biegnącego wilkołaka, ShowRestMenu z łóżkiem
## (MechanicsManager::sleepInBed, WaitDialog::setPtr), NpcAnimation::setVampire (przebudowa przy zmianie wampiryzmu).
## godot --headless --path godot -s res://tests/test_werewolf_rules.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,300 --scripts=0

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
	await _frames(20)
	var _pc0: Dictionary = main.player_stats(); var _pc: Dictionary = main.character.build(main.default_choice()); _pc["equipment"] = _pc0.get("equipment", {}); main.state.player["character"] = _pc
	var it = main.interaction
	var inv = it.inventory
	var spoon := _ref(main, "misc_synth_spoon")
	var chest := _ref(main, "synth_chest")
	var npc := _ref(main, "synth_villager")
	check(spoon != null and chest != null and npc != null, "łyżka, skrzynia i NPC w komórce")
	var refusal: String = main.dialogue.gmst_text("sWerewolfRefusal", "You cannot do this as a werewolf.")
	# --- odmowy aktywacji
	inv.add("player", {}, "misc_synth_spoon", 2)
	var w0: float = main.player_weight()
	main.scripts.set_werewolf(main.combat.player_fighter(), true)
	await _frames(2)
	check(bool(main.player_stats().get("werewolf", false)), "gracz jest wilkołakiem")
	check(main.player_weight() == 0.0 and w0 > 0.0, "Npc::getEncumbrance: wilkołak – 0 (wcześniej %s)" % w0)
	var have0: int = inv.count_of("player", {}, "misc_synth_spoon")
	check(main.activate(spoon) and inv.count_of("player", {}, "misc_synth_spoon") == have0 and is_instance_valid(spoon) and spoon.is_inside_tree(),
		"przedmiot: odmowa, nie podniesiony")
	check(_last_toast(main) == refusal, "komunikat sWerewolfRefusal (%s)" % _last_toast(main))
	check(main.activate(chest) and not main.menu_mode.visible, "skrzynia: odmowa, okno pojemnika zamknięte")
	check(main.activate(npc) and not main.dialogue_window.visible, "NPC: odmowa rozmowy")
	var nf: Dictionary = main.combat.fighter_of(npc)
	main.combat._actor_state(nf)["dead"] = true
	check(main.combat.is_dead(main.combat.fighter_of(npc)), "NPC martwy (stan testowy)")
	check(main.activate(npc) and not main.menu_mode.visible, "zwłoki: wilkołak nie przeszukuje (odmowa przed isDead)")
	main.combat._actor_state(nf)["dead"] = false
	check(main.sleep_in_bed(chest) and _last_toast(main) == refusal, "sleepInBed: wilkołak – odmowa")
	# --- prędkość biegu
	main.player.want_run = true
	main.player.want_sneak = false
	main.weapon_drawn = false
	main.magic_ready = false
	main._update_player_rpg(0.0)
	var run_w: float = main.player.run_speed
	main.weapon_drawn = true
	main._update_player_rpg(0.0)
	var run_d: float = main.player.run_speed
	var mult := float(main.combat._gmst("fWereWolfRunMult", 1.3))
	check(absf(run_w / maxf(run_d, 0.0001) - mult) < 0.001, "fWereWolfRunMult tylko bez dobytej broni (%s / %s, ×%s)" % [run_w, run_d, mult])
	main.weapon_drawn = false
	# 0.52: kroki milkną tylko wtedy, gdy gra pętla „WolfRun”
	check(main.anim_sounds == null or main.audio == null or main.audio.is_playing_on("player", "WolfRun") \
			== (main.anim_sounds.footstep(main.player, true, false, false, true) == ""), "biegnący wilkołak bez broni – kroki tylko bez „WolfRun”")
	main.player.want_run = false
	check(main.anim_sounds == null or main.anim_sounds.footstep(main.player, true, false, false, true) != "", "idący wilkołak – kroki")
	main.scripts.set_werewolf(main.combat.player_fighter(), false)
	await _frames(2)
	check(main.player_weight() > 0.0, "po przemianie – ciężar wraca")
	check(main.activate(spoon) and inv.count_of("player", {}, "misc_synth_spoon") == have0 + 1, "po przemianie – przedmiot podniesiony")

	# --- NPC-wilkołak: nazwa
	var real: String = main.dialogue.actor_name(main.dialogue.make_actor(npc))
	main.scripts.set_werewolf(main.combat.fighter_of(npc), true)
	await _frames(2)
	var popup: String = main.dialogue.gmst_text("sWerewolfPopup", "Werewolf")
	check(main.dialogue.actor_name(main.dialogue.make_actor(npc)) == popup and main.dialogue.actor_name(main.dialogue.make_actor(npc), true) == real,
		"Npc::getName: sWerewolfPopup (%s), imię zachowane (%s)" % [popup, real])
	main.full_help = false
	check(String(main.tooltips.focus_info(npc).get("caption", "")) == popup, "podpowiedź NPC-wilkołaka: sWerewolfPopup")
	main.full_help = true
	check(String(main.tooltips.focus_info(npc).get("caption", "")) == "%s (%s)" % [popup, real], "pełna pomoc: „sWerewolfPopup (imię)” (%s)" % main.tooltips.focus_info(npc).get("caption", ""))
	main.full_help = false
	check(main.magic.encumbrance(main.combat.fighter_of(npc)) == 0.0, "NPC-wilkołak: obciążenie 0")
	main.scripts.set_werewolf(main.combat.fighter_of(npc), false)
	await _frames(2)

	# --- łóżko
	var nb := Node3D.new()
	nb.set_meta("mw_base", "synth_no_such_bed")
	main.add_child(nb)
	check(not main.sleep_in_bed(nb), "sleepInBed: obiekt bez własności – okno odpoczynku")
	main.player.fly = true
	main.player.swimming = false                  # stan z poprzedniej klatki (pod obciążeniem gracz mógł opaść do wody)
	check(not bool(main.rest_window.rest_state().get("ok", false)) and bool(main.rest_window.rest_state(nb).get("ok", false))
		and bool(main.rest_window.rest_state(nb).get("sleep", false)), "WaitDialog::setPtr: z łóżkiem odpoczynek w powietrzu i zawsze sen")
	main.player.fly = false
	nb.queue_free()

	# --- wampir: przebudowa wyglądu NPC
	var av = main.builder.actors
	av.record("spell", "")
	av._records["spell"]["t_vamp_ability"] = {"id": "t_vamp_ability", "spell_type": 1, "effects": [{"effect": 133, "min": 1, "max": 1}]}
	var model0 := npc.get_node_or_null("Model")
	check(not bool(npc.get_meta("mw_vampire", true)), "NPC złożony jako zwykły")
	main.magic.add_spell(main.combat.fighter_of(npc), "t_vamp_ability")      # jak AddSpell w skrypcie
	main.update_vampire_visual(main.combat.fighter_of(npc))
	await _frames(2)
	check(bool(npc.get_meta("mw_vampire", false)) and npc.get_node_or_null("Model") != model0, "AddSpell z Wampiryzmem – przebudowa (setVampire)")
	_finish()

func _last_toast(main) -> String:
	if main.message_boxes == null:
		return ""
	var t: Array = main.message_boxes.texts()
	return String(t.back()) if not t.is_empty() else ""

func _finish() -> void:
	print("test_werewolf_rules: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "werewolf_rules"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
