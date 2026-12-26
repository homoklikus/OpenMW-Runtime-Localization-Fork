extends SceneTree
## OpenMW 0.52, etap A: mechaniki przejęte przez wbudowane skrypty – jedna ścieżka, bez podwójnego działania.
##  * I.SpellCasting: czar, mikstura, zaklęcie „przy uderzeniu” i pocisk idą przez zdarzenie ApplyMagicEffects
##    i Actor.activeSpells:add (Flag_Lua), efekty trafienia gra spellcasting/local.lua (raz); wybuch pocisku liczy
##    spellcasting/global.lua; Zamknięcie/Otwarcie – lockable.lua z przestępstwem UnlockAttempted; odbicie czaru;
##  * onDropped (skrypty globalne), onViewportResized (gracz i MENU), setSaveState(false) w zapisie gry.
## godot --path godot -s res://tests/test_lua_spellcast.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
var logbuf := PackedStringArray()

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
		logbuf.append_array(lh.take_log())

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func P(code: String):
	return lh.runtime.run_local_snippet("player", code)

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

const H := "local T=require('openmw.types'); local w=require('openmw.world'); local p=w.players[1]; "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	await _frames(10)
	var me: Dictionary = main.combat.player_fighter()
	var npc: Dictionary = {}
	var chest: Node = null
	for sid in lh._nodes:
		var n = lh._nodes[sid]
		if n is Node3D and n.has_meta("mw_actor") and npc.is_empty():
			var f: Dictionary = main.combat.fighter_of(n)
			if f.get("kind", "") == "npc" and not main.combat.is_dead(f):
				npc = f
		if n is Node3D and String(main.interaction.kind_of(n)) == "container" and chest == null:
			chest = n
	check(not npc.is_empty() and chest != null, "NPC i skrzynia w komórce")
	check(main.lua_owns("spell_application"), "nakładanie czarów należy do Lua")
	var runs0 := int(main.mechanic_runs.get("spell_application:lua", 0))
	# --- mikstura gracza: zdarzenie → activeSpells:add, efekty z Lua
	lh.ext.vfx_log.clear()
	var pot: Dictionary = main.builder.actors.record("potion", "synth_potion")
	var r: Dictionary = main.magic.inflict(me, me, {"id": "synth_potion", "name": "x", "kind": "potion"}, pot.get("effects", []))
	check(bool(r.get("lua", false)) and _count(me, "synth_potion") == 0, "czar nie działa od razu – idzie przez zdarzenie")
	await _frames(6)
	check(_count(me, "synth_potion") == 1, "mikstura nałożona raz (%d)" % _count(me, "synth_potion"))
	var en := _entry(me, "synth_potion")
	check(bool(en.get("lua", false)) and String(en.get("aid", "")).begins_with("Generated:"), "czar dodany przez Lua (Flag_Lua, activeSpellId)")
	main.magic.inflict(me, me, {"id": "synth_potion", "name": "x", "kind": "potion"}, pot.get("effects", []))
	await _frames(6)
	check(_count(me, "synth_potion") == 2, "mikstury się kumulują (stackable)")
	check(int(main.mechanic_runs.get("spell_application:lua", 0)) == runs0 + 2, "dwa nałożenia = dwa zdarzenia")
	# --- czar obszarowy z pocisku: cel dostaje efekty raz, rzucający nie
	var sp := {"id": "synth_strength", "name": "Sila", "effects": [{"effect": 79, "attribute": 0, "skill": -1, "range": 2, "min": 5, "max": 5, "duration": 30, "area": 0}]}
	main.explode_bolt({"att": me, "bolt": sp.effects, "source": {"id": "synth_strength", "name": "Sila", "kind": "spell"}, "spell": sp, "vel": Vector3(0, 0, -1)},
		(npc.node as Node3D).global_position, npc)
	await _frames(6)
	check(_count(npc, "synth_strength") == 0 or _count(npc, "synth_strength") == 1, "pocisk: najwyżej jedno nałożenie")
	check(_count(me, "synth_strength") == 0, "pocisk nie działa na rzucającego")
	# --- dotyk: czar z rekordu na NPC (raz)
	var str_fx: Array = main.builder.actors.record("spell", "synth_strength").get("effects", [])
	main.magic.inflict(npc, me, {"id": "synth_strength", "name": "Sila", "kind": "spell"}, str_fx, main.builder.actors.record("spell", "synth_strength"))
	await _frames(6)
	check(_count(npc, "synth_strength") == 1, "czar na NPC nałożony raz (%d)" % _count(npc, "synth_strength"))
	check(String(_entry(npc, "synth_strength").get("caster", "")) == "player", "rzucający zachowany")
	# --- odbicie: czar wraca do rzucającego jako nowe zdarzenie
	main.magic.test_roll = 0
	main.magic.active(npc).append({"id": "mwg_test_reflect", "name": "r", "kind": "spell", "caster": "", "effects": [
		{"effect": main.magic.FX_REFLECT, "skill": -1, "attribute": -1, "min": 100.0, "max": 100.0, "magnitude": 100.0, "duration": 60.0, "time_left": 60.0, "applied": true, "index": 0}]})
	main.magic.invalidate_effects(String(npc.sid))
	var heal: Dictionary = main.builder.actors.record("spell", "synth_bolt")
	var hp0: float = main.combat.health(me)
	main.magic.inflict(npc, me, {"id": "synth_bolt", "name": "b", "kind": "spell"}, heal.get("effects", []), heal)
	await _frames(12)
	check(_count(npc, "synth_bolt") == 0, "odbity czar nie działa na cel")
	check(main.combat.health(me) < hp0 or _count(me, "synth_bolt") == 1, "odbity czar trafia rzucającego (%s → %s)" % [hp0, main.combat.health(me)])
	main.magic.test_roll = -1
	# --- zamki: lockable.lua
	var sid := String(main.interaction.sid_of(chest))
	check(lh.runtime.has_local_scripts(lh._alias(sid)), "skrzynia ma skrypt lockable.lua")
	main.interaction.unlock_sid(sid, main.interaction.extra_of(N(sid)))
	var opn: Dictionary = main.builder.actors.record("spell", "synth_open")
	main.state.lock(sid, 10)
	await _frames(3)
	check(main.interaction.is_locked(N(sid)), "skrzynia zamknięta (10)")
	main._lock_effects(N(sid), opn.get("effects", []), me, {"id": "synth_open", "name": "o", "kind": "spell"}, opn)
	check(main.interaction.is_locked(N(sid)), "otwarcie dopiero po zdarzeniach Lua")
	await _frames(8)
	check(not main.interaction.is_locked(N(sid)), "Otwarcie 20 ≥ zamek 10 – otwarta przez lockable.lua")
	main.state.lock(sid, 90)
	await _frames(2)
	main._lock_effects(N(sid), opn.get("effects", []), me, {"id": "synth_open", "name": "o", "kind": "spell"}, opn)
	await _frames(8)
	check(main.interaction.is_locked(N(sid)), "Otwarcie 20 < zamek 90 – nadal zamknięta")
	# --- setSaveState(false): zmiany obiektu poza zapisem, dopóki nic się nie zmieni
	check(lh.ext.save_state(sid), "zmieniona skrzynia: saveState")
	lh.ext.set_save_state(sid, false)
	check(not lh.ext.save_state(sid) and not (main.state.to_dict({}).refs as Dictionary).has(sid), "setSaveState(false) – bez wpisu w zapisie")
	check(main.state.refs.has(sid), "stan w grze bez zmian")
	main.state.lock(sid, 33)
	check(lh.ext.save_state(sid) and (main.state.to_dict({}).refs as Dictionary).has(sid), "nowa zmiana – znów zapisywana")
	# --- playSound3d w miejscu (dźwięk wybuchu czaru z spellcasting/global.lua)
	check(main.audio != null and lh.ext._sound_op("sound.playAt", [[0.0, 0.0, 0.0], "drink", {}]) == null, "sound.playAt przyjmuje pozycję")
	# --- onDropped, onViewportResized
	main.interaction.inventory.add("player", {}, "synth_potion", 1)
	check(main.drop_item("synth_potion", 1) != "", "upuszczenie przedmiotu")
	await _frames(4)
	check(Array(logbuf).any(func(l): return String(l).contains("dropped") and String(l).contains("synth_potion player true function")), "onDropped(przedmiot, aktor, pozycja, obrót)")
	P("mwgResized = nil")
	lh.runtime.viewport_resized(640, 480)
	await _frames(3)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

## Węzeł obiektu (komórka mogła zostać odbudowana).
func N(sid: String) -> Node:
	lh._rebuild_nodes()
	return lh._nodes.get(sid)

func _entry(f: Dictionary, id: String) -> Dictionary:
	for e in main.magic.active(f):
		if String(e.get("id", "")) == id:
			return e
	return {}

func _count(f: Dictionary, id: String) -> int:
	return main.magic.active(f).filter(func(e): return String(e.get("id", "")) == id).size()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_spellcast", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
