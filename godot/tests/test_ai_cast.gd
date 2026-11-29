extends SceneTree
## Etap 10 (roadmapa 1.5): Cast/ExplodeSpell ze skryptu dla aktora jak AiCast (OpenMW 0.51): pakiet priorytetu 3
## bez anulowania innych, przygotowanie czaru i animacja spellcast, rzut na kluczu „<zasięg> release” – zawsze
## udany i bez magii (mCastingScriptedSpell), koniec pakietu po animacji; drugi Cast w trakcie rzucania pominięty;
## bez grupy spellcast – rzut od razu.
## godot --headless --path godot -s res://tests/test_ai_cast.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

func _wait(cond: Callable, ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms and not cond.call():
		await process_frame

func _add(ap: AnimationPlayer, name: String, length: float, keys: Array) -> void:
	var lib: AnimationLibrary = ap.get_animation_library(ap.get_animation_library_list()[0])
	var a := Animation.new()
	a.length = length
	a.set_meta("mw_text_keys", keys)
	if lib.has_animation(name):
		lib.remove_animation(name)
	lib.add_animation(name, a)

func _has_spell(main, f: Dictionary, id: String) -> bool:
	for sp in main.magic.active(f):
		if String(sp.get("id", "")) == id:
			return true
	return false

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var npc: Node3D = null
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_actor", "")) == "npc" and n.get_node_or_null("Model/MWAnimations") != null:
				npc = n
				break
		if npc != null:
			break
	check(npc != null, "NPC z animacjami")
	if npc == null:
		_finish()
		return
	var f: Dictionary = main.combat.fighter_of(npc)
	var ap := npc.get_node("Model/MWAnimations") as AnimationPlayer
	# bez grupy spellcast: rzut od razu
	main.ai.stack(npc, {"type": "cast", "target": "", "spell": "synth_heal"}, false)
	check(String(main.ai.current_package(npc).get("type", "")) == "cast" and int(main.ai.current_package(npc).get("priority", 0)) == 3, "pakiet AiCast, priorytet 3")
	await _wait(func(): return main.ai.current_package(npc).get("type", "") != "cast", 5000)
	check(_has_spell(main, f, "synth_heal"), "bez animacji: czar na siebie od razu")
	main.magic.active(f).clear()
	_add(ap, "spellcast", 2.0, [[0.0, "equip start"], [0.3, "equip stop"], [0.4, "self start"], [0.7, "self release"],
		[0.9, "self stop"], [1.0, "touch start"], [1.2, "touch release"], [1.3, "touch stop"], [1.4, "target start"],
		[1.6, "target release"], [1.7, "target stop"], [1.8, "unequip start"], [2.0, "unequip stop"]])
	var mag0: float = main.magic.magicka(f)
	main.ai.stack(npc, {"type": "cast", "target": "", "spell": "synth_heal"}, false)
	await _wait(func(): return npc.has_meta("mw_cast_action"), 10000)
	var act: Dictionary = npc.get_meta("mw_cast_action", {})
	check(bool(act.get("scripted", false)) and String(act.get("spell", "")) == "synth_heal", "animacja rzucania (castSpell scripted)")
	check(not _has_spell(main, f, "synth_heal"), "przed kluczem „self release” – bez efektu")
	var wa = npc.get_meta("mw_weapon_anim")
	check(wa != null and int(wa.state) == int(wa.CASTING), "stan Casting")
	await _wait(func(): return _has_spell(main, f, "synth_heal"), 10000)
	check(_has_spell(main, f, "synth_heal"), "czar na kluczu „self release”")
	check(is_equal_approx(main.magic.magicka(f), mag0), "rzut skryptowy bez kosztu magii (%.1f → %.1f)" % [mag0, main.magic.magicka(f)])
	await _wait(func(): return main.ai.current_package(npc).get("type", "") != "cast", 10000)
	check(String(main.ai.current_package(npc).get("type", "")) != "cast", "koniec pakietu po animacji")
	# ExplodeSpell/Cast w trakcie rzucania – pominięty (isCastingSpell)
	main.magic.active(f).clear()
	main.ai.stack(npc, {"type": "cast", "target": "", "spell": "synth_heal"}, false)
	await _wait(func(): return npc.has_meta("mw_weapon_anim") and int(npc.get_meta("mw_weapon_anim").state) == 7, 10000)
	var before: int = (main.ai.ai_state(npc).packages as Array).size()
	var base := String(npc.get_meta("mw_base", ""))
	main.console.execute('"%s"->cast "synth_heal" "%s"' % [base, base])
	await _frames(2)
	check((main.ai.ai_state(npc).packages as Array).size() == before, "Cast w trakcie rzucania – bez nowego pakietu")
	# Cast ze skryptu (konsola), gdy aktor nie rzuca: pakiet AiCast
	await _wait(func(): return main.ai.current_package(npc).get("type", "") != "cast", 10000)
	await _wait(func(): return int(npc.get_meta("mw_weapon_anim").state) != 7, 10000)
	main.console.execute('"%s"->cast "synth_heal" "%s"' % [base, base])
	await _frames(2)
	check(String(main.ai.current_package(npc).get("type", "")) == "cast", "Cast ze skryptu → pakiet AiCast (%s)" % str(main.ai.current_package(npc)))
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "ai_cast", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
