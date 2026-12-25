extends SceneTree
## Audyt 2026-12 (2): stworzenie utworzone z Lua (world.createObject) sterowane przez self.controls z wyłączonym AI –
## chód, bieg, ruch po teleporcie; prędkość jak animacja (getWalkSpeed).
## godot --headless --path godot -s res://tests/test_lua_creature_controls.gd -- --data=…/lua_out --lua-data=… --lua-scripts=…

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

func _phys(n: int) -> void:
	for i in n:
		await physics_frame

func G(code: String):
	return main.lua_host.runtime.run_global_snippet(code)

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var sid := String(G("local w=require('openmw.world'); local p=w.players[1]; C=w.createObject('synth_creature',1); C:addScript('scripts/mwgtest/custom.lua'); C:teleport(p.cell, p.position + require('openmw.util').vector3(0,300,0), {onGround=true}); return C.id"))
	await _phys(60)
	var node: Node3D = null
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower() == "synth_creature" and String(n.get_meta("mw_sid")).begins_with("dyn#"):
			node = n
	check(node != null, "stworzenie w świecie (%s)" % sid)
	if node == null:
		return _finish()
	sid = String(main.lua_host._alias(String(node.get_meta("mw_sid"))))
	var L := func(code: String): return main.lua_host.runtime.run_local_snippet(sid, "local s=require('openmw.self'); " + code)
	for mode in ["walk", "run"]:
		var p0 := node.global_position
		L.call("s:enableAI(false); s.controls.movement=1; s.controls.run=%s" % (mode == "run"))
		await _phys(120)
		var d := (node.global_position - p0) * Vector3(1, 0, 1)
		var g = L.call("local a=require('openmw.animation'); return a.getActiveGroup(s, a.BONE_GROUP.LowerBody)")
		print("MOVE ", mode, " d=", d.length(), " y=", node.global_position.y - p0.y, " grupa=", g, " walk=", L.call("return require('openmw.types').Actor.getWalkSpeed(s)"))
		check(d.length() > 0.2, "%s: stworzenie idzie (%.3f m)" % [mode, d.length()])
	# klip ruchu w bibliotece: prędkość ze statystyk i grupa z kierunku, choć AI nie działa; brak grupy (cofanie) – stoi
	var ap: AnimationPlayer = main.ai._player_of(node)
	for g in ["walkforward", "runforward"]:
		var a := Animation.new()
		a.length = 1.0
		a.loop_mode = Animation.LOOP_LINEAR
		a.set_meta("mw_speed", 1.0 if g == "walkforward" else 3.0)
		ap.get_animation_library(ap.get_animation_library_list()[0]).add_animation(g, a)
	ap.remove_meta("mw_move_groups")
	for t in [["walk", 1, false, "walkforward", true], ["run", 1, true, "runforward", true], ["back", -1, false, "idle", false]]:
		L.call("s.controls.movement=%d; s.controls.run=%s" % [t[1], t[2]])
		await _phys(30)
		var p1 := node.global_position
		await _phys(60)
		var d1 := ((node.global_position - p1) * Vector3(1, 0, 1)).length()
		var g1 := String(ap.current_animation)
		print("MOVE2 ", t[0], " d=", d1, " grupa=", g1, " ws=", node.walk_speed)
		check(g1.get_file() == t[3], "%s: grupa %s" % [t[0], g1])
		check((d1 > 0.3) == t[4], "%s: droga %.3f m" % [t[0], d1])
	# teleport (nowy węzeł referencji): sterowanie działa dalej
	G("local w=require('openmw.world'); local p=w.players[1]; local C; for _,a in ipairs(w.activeActors) do if a.recordId=='synth_creature' and a.contentFile==nil then C=a end end; C:teleport(p.cell, p.position + require('openmw.util').vector3(0,300,0), {onGround=true}); return 1")
	await _phys(30)
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower() == "synth_creature" and String(n.get_meta("mw_sid")).begins_with("dyn#"):
			node = n
	print("MOVE3 sid=", main.lua_host._alias(String(node.get_meta("mw_sid"))), " ", node.get_meta("mw_sid"), " ai_off=", main.lua_host.runtime.actor_ai_disabled(sid))
	for k in 3:
		L.call("s:enableAI(false); s.controls.sideMovement=0; s.controls.movement=1; s.controls.run=true")
		await _phys(20)
	var p2 := node.global_position
	for k in 3:
		L.call("s:enableAI(false); s.controls.sideMovement=0; s.controls.movement=1; s.controls.run=true")
		await _phys(20)
	var d2 := ((node.global_position - p2) * Vector3(1, 0, 1)).length()
	print("MOVE3 d=", d2, " mi=", node.move_input, " proc=", node.process_mode, " ws=", node.walk_speed, " floor=", node.is_on_floor(), " ctl=", L.call("return tostring(s.controls.movement)..' '..tostring(s:isActive())"))
	check(d2 > 0.3, "ruch po teleporcie %.3f m" % d2)
	# przebudowa węzła w miejscu (zmiana stanu referencji) – nowy węzeł nadal na liście aktorów AI
	var dsid := String(node.get_meta("mw_sid"))
	main.state.ref_changed.emit(dsid)
	check(not is_instance_valid(node) or node.is_queued_for_deletion(), "węzeł wymieniony")
	check(main.ai.actor_nodes().any(func(n): return String(n.get_meta("mw_sid", "")) == dsid), "przebudowany aktor zachowuje AI")
	_finish()

func _finish() -> void:
	print("RESULT %d checks, %d failures" % [checks, failures.size()])
	quit(1 if failures.size() else 0)
