extends SceneTree
## Etap 11B: aktywacja przez Lua jak OpenMW 0.51 – wbudowany scripts/omw/activationhandlers.lua (I.Activation)
## i world._runStandardActivationAction: aktywacja gracza trafia do onActivate (globalnie) i handlerów typu/obiektu,
## domyślna akcja (drzwi) wykonuje się dokładnie raz, po handlerach; handler zwracający false ją blokuje;
## MWScript Activate (force_default) – bez Lua. types.Actor.activeEffects (getEffect, set, modify, pairs,
## błąd nieznanego efektu), core.magic.EFFECT_TYPE.
## godot --path godot -s res://tests/test_lua_activation.gd -- --data=… --project=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua_act --lua-scripts=<godot>/tests/data/lua_act/mwgact.omwscripts

var failures: Array[String] = []
var checks := 0
var main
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
		logbuf.append_array(main.lua_host.take_log())

func _logged(what: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find("MWGACT\t" + what)
		if i >= 0:
			out.append(l.substr(i + ("MWGACT\t" + what).length()).strip_edges())
	return out

func _door() -> Node3D:
	var lh = main.lua_host
	lh._rebuild_nodes()
	var best: Node3D = null
	var bd := INF
	for sid in lh._nodes:
		if String(lh._type_of(sid)) == "Door":
			var n: Node3D = lh._nodes[sid]
			var snap: Dictionary = main.interaction.snapshot(n)
			if not (snap.get("dest", {}) as Dictionary).is_empty() or bool(snap.get("locked", false)):
				continue
			var d := n.global_position.distance_to(main.player.global_position)
			if d < bd:
				bd = d
				best = n
	return best

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var lh = main.lua_host
	check(lh != null and lh.enabled, "środowisko Lua")
	if lh == null or not lh.enabled:
		_finish()
		return
	check(lh.builtin_scripts.has("scripts/omw/activationhandlers.lua"), "włączony scripts/omw/activationhandlers.lua")
	check(main.lua_owns("activation"), "mechanika activation należy do Lua")
	var door := _door()
	check(door != null, "drzwi bez teleportu i zamka w komórce")
	if door == null:
		_finish()
		return
	var sid := String(door.get_meta("mw_sid", ""))
	var errs := []
	for l in logbuf:
		if l.contains("Lua error") or l.contains("Can't start"):
			errs.append(l)
	check(errs.is_empty(), "start skryptów bez błędów: %s" % [errs.slice(0, 4)])
	# --- aktywacja gracza: Lua → handlery → domyślna akcja raz
	main.mechanic_runs.clear()
	var st0: int = main.doors.state_of(sid)
	main.activate(door)
	check(main.doors.state_of(sid) == st0, "domyślna akcja nie wykonuje się przed Lua (Player::activate → objectActivated)")
	await _frames(4)
	check(_logged("onActivate").size() == 1, "onActivate globalny raz (%s)" % [_logged("onActivate")])
	check(_logged("typehandler").size() == 1, "handler typu Door raz (%s)" % [_logged("typehandler")])
	check(main.doors.state_of(sid) != st0, "drzwi ruszyły po _runStandardActivationAction (stan %d → %d)" % [st0, main.doors.state_of(sid)])
	check(int(main.mechanic_runs.get("activation:default", 0)) == 1 and int(main.mechanic_runs.get("activation:lua", 0)) == 1,
		"aktywacja: jedno przejście przez Lua i jedna domyślna akcja (%s)" % [main.mechanic_runs])
	# --- handler obiektu blokuje
	var tw := Time.get_ticks_msec()              # drzwi dojeżdżają (Idle) – czas zależy od FPS, nie od liczby klatek
	while main.doors.state_of(sid) != main.doors.IDLE and Time.get_ticks_msec() - tw < 10000:
		await _frames(1)
	check(main.doors.state_of(sid) == main.doors.IDLE, "drzwi dojechały (Idle) przed kolejną aktywacją")
	lh.runtime.send_global_event("mwgact_block", {"id": lh.lua_object_id(sid), "on": true})
	await _frames(3)
	check(_logged("block").back() == "true\ttrue" if not _logged("block").is_empty() else false, "handler obiektu zarejestrowany (%s)" % [_logged("block")])
	main.mechanic_runs.clear()
	var st1: int = main.doors.state_of(sid)
	main.activate(door)
	await _frames(4)
	check(_logged("blocked").size() == 1, "handler obiektu wywołany (%s)" % [_logged("blocked")])
	check(int(main.mechanic_runs.get("activation:default", 0)) == 0, "handler zwracający false blokuje domyślną akcję (%s)" % [main.mechanic_runs])
	check(main.doors.state_of(sid) == st1, "drzwi stoją przy zablokowanej aktywacji")
	# --- MWScript Activate: bez Lua
	lh.runtime.send_global_event("mwgact_block", {"id": lh.lua_object_id(sid), "on": false})
	await _frames(3)
	main.mechanic_runs.clear()
	var n_on := _logged("onActivate").size()
	main.activate(door, true)
	await _frames(3)
	check(_logged("onActivate").size() == n_on, "MWScript Activate nie wywołuje onActivate (InterpreterContext::executeActivation)")
	check(int(main.mechanic_runs.get("activation:default", 0)) == 1 and int(main.mechanic_runs.get("activation:lua", 0)) == 0,
		"MWScript Activate: domyślna akcja bez Lua (%s)" % [main.mechanic_runs])
	# --- użycie przedmiotu przeciągnięciem na postać (usehandlers.lua, I.ItemUsage)
	check(main.lua_owns("item_usage"), "mechanika item_usage należy do Lua")
	var shirt := ""
	for e in main.interaction.inventory.contents("player", {}):
		if String(main.interaction.inventory.item(String(e.id)).get("kind", "")) == "clothing":
			shirt = String(e.id)
	check(shirt != "", "odzież w ekwipunku gracza")
	if shirt != "":
		if main.equipped_slot_of(shirt) >= 0:
			main.unequip_slot(main.equipped_slot_of(shirt))
		main.mechanic_runs.clear()
		main.use_item_dragged(shirt)
		check(main.equipped_slot_of(shirt) < 0, "użycie nie wykonuje się przed Lua")
		await _frames(4)
		check(_logged("usehandler").size() == 1 and String(_logged("usehandler").back()).ends_with("player\tfalse"),
			"handler typu Clothing (obiekt, aktor, options.force) (%s)" % [_logged("usehandler")])
		check(main.equipped_slot_of(shirt) >= 0, "odzież założona przez _runStandardUseAction")
		check(int(main.mechanic_runs.get("item_usage:default", 0)) == 1 and int(main.mechanic_runs.get("item_usage:lua", 0)) == 1,
			"użycie: jedno przejście przez Lua i jedno domyślne (%s)" % [main.mechanic_runs])
		main.unequip_slot(main.equipped_slot_of(shirt))
		lh.runtime.send_global_event("mwgact_blockuse", {"on": true})
		await _frames(2)
		main.mechanic_runs.clear()
		main.use_item_dragged(shirt)
		await _frames(4)
		check(main.equipped_slot_of(shirt) < 0 and int(main.mechanic_runs.get("item_usage:default", 0)) == 0,
			"handler zwracający false blokuje użycie (%s)" % [main.mechanic_runs])
	# --- activeEffects
	lh.runtime.send_local_event("player", "mwgact_fx", {})
	await _frames(3)
	var fx := _logged("fx")
	check(not fx.is_empty(), "activeEffects: wynik (%s)" % [fx])
	if not fx.is_empty():
		var p := String(fx.back()).split("\t")
		check(p.size() == 11, "activeEffects: pola (%s)" % [p])
		if p.size() == 11:
			check(float(p[1]) == float(p[0]) + 7.0 or float(p[1]) == 7.0, "set(7) → magnitude 7 (%s)" % p[1])
			check(p[3] == "strength" and p[4] == "nil" and p[5] == "fortifyattribute", "affectedAttribute/affectedSkill/id (%s)" % [p.slice(3, 6)])
			check(p[6] == "1", "pairs zwraca fortifyattribute:strength (%s)" % p[6])
			check(float(p[7]) == float(p[0]), "modify(-7) przywraca wartość (%s → %s)" % [p[0], p[7]])
			check(p[8] == "invisibility" and p[9] == "fortifyattribute", "core.magic.EFFECT_TYPE (%s, %s)" % [p[8], p[9]])
			check(p[10] == "true", "getEffect nieznanego efektu – błąd")
	# zdolność + ten sam efekt: jeden wpis z pełną wielkością (część ze zdolności trzymana osobno nie jest efektem)
	main.magic.records._records["spell"]["t_fort"] = {"id": "t_fort", "spell_type": 1,
		"effects": [{"effect": 79, "attribute": 0, "skill": -1, "range": 0, "min": 20, "max": 20, "duration": 0}]}
	main.magic.add_spell({"kind": "player", "sid": "player"}, "t_fort")
	var fl: Array = lh.ext._magic_op("magic.effects", ["player"])
	var str_fx := fl.filter(func(e): return e[0] == 79 and e[1] == "strength")
	check(str_fx.size() == 1 and float(str_fx[0][2]) >= 20.0, "pairs(activeEffects): zdolność bez powtórzeń (%s)" % [fl])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_activation", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
