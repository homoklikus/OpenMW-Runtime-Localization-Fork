extends Node
## Skrypty w trybie menu (Engine::frame): OpenMW wykonuje skrypty lokalne i globalne co klatkę także przy
## otwartym oknie (MenuMode = 1) – pomija je tylko przy menu głównym w pauzie. Główny węzeł gry stoi w pauzie
## drzewa, więc w tym czasie skrypty pompuje ten węzeł (PROCESS_MODE_ALWAYS).
var main

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## MWGODOT_STALL_DUMP (porównania z OpenMW): pauza trwająca 10 s – co ją trzyma (stan gry, stos okien, komunikat).
var _diag := not OS.get_environment("MWGODOT_STALL_DUMP").is_empty()
var _paused_for := 0.0

var _last_health := -1.0
## MWGODOT_TRACE="id,id" (rekordy): co 0,5 s stan aktorów – położenie, prędkość, podłoże, pakiety i walka.
var _trace := OS.get_environment("MWGODOT_TRACE").to_lower().split(",", false)
var _trace_at := 0.0

func _trace_actors(dt: float) -> void:
	_trace_at -= dt
	if _trace_at > 0.0 or main.ai == null:
		return
	_trace_at = 0.5
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_base", "")).to_lower() in _trace:
			var a: Dictionary = main.ai.ai_state(n)
			var info := {}
			for k in a:
				if k != "node" and not (a[k] is Object):
					info[k] = str(a[k]).left(700)
			var hits := []
			if n is CharacterBody3D:
				for i in n.get_slide_collision_count():
					var k: KinematicCollision3D = n.get_slide_collision(i)
					var o := k.get_collider() as Node3D
					hits.append("%s@%s n=%s" % [o.get_path() if o != null else "-", MWCoords.godot_to_mw(k.get_position()).round(), k.get_normal().snappedf(0.01)])
			info["zderzenia"] = hits
			print("MWTRACE %s %s v=%s podłoże=%s wejście=%s %s" % [n.get_meta("mw_base"), main.ai.mw_pos(n), n.get("velocity"),
				n.is_on_floor() if n is CharacterBody3D else "-", n.get("move_input"), info])

func _diagnose(dt: float) -> void:
	var hp := float(main.player_stats().get("health", 0.0))
	if hp < _last_health - 0.01:
		var foes := []
		if main.ai != null:
			for n in main.ai.actor_nodes():
				if main.ai.in_combat_with(n, "player"):
					foes.append("%s %d" % [n.get_meta("mw_base", ""), int(main.ai.mw_pos(n).distance_to(main.ai.mw_pos(main.player)))])
		print("MWHEALTH %.1f → %.1f poz=%s prędkość=%s podłoże=%s pływa=%s walczą=%s" % [_last_health, hp, MWCoords.godot_to_mw(main.player.global_position),
			main.player.velocity, main.player.is_on_floor(), main.player.swimming, foes])
	_last_health = hp
	if not get_tree().paused:
		_paused_for = 0.0
		return
	var was := _paused_for
	_paused_for += dt
	if was < 10.0 and _paused_for >= 10.0:
		var txt := []
		if main.msgbox != null and is_instance_valid(main.msgbox):
			txt = main.msgbox.find_children("*", "Label", true, false).map(func(l): return l.text)
		var who: String = str(main.dialogue_window.get("actor")).left(200) if main.dialogue_window != null and main.dialogue_window.visible else ""
		print("MWPAUSE stan=%s gui=%s komunikat=%s rozmowa=%s zdrowie=%s" % [main.game_state, main.gui.stack if "stack" in main.gui else "?",
			txt, who, main.player_stats().get("health")])

func _process(dt: float) -> void:
	if _diag and main != null and main.player != null:
		_diagnose(dt)
	if not _trace.is_empty() and main != null and main.player != null:
		_trace_actors(dt)
	if main == null or not get_tree().paused or main.game_state == "nogame":
		return
	# LuaManager w pauzie (okna gry, world.pause, menu): synchronizedUpdate i update z dt = 0 – zdarzenia, onUpdate,
	# opóźnione akcje; czas symulacji i timery stoją (Engine::frame wywołuje Lua w każdej klatce)
	if main.get("lua_host") != null and main.lua_host != null and main.player != null:
		main.lua_host.frame_begin()
		main.lua_host.frame_end(dt, true)
	if main.scripts == null or main.player == null or main.arg("scripts", "1") == "0":
		return
	for m in [main.pause_menu, main.main_menu]:
		if m != null and is_instance_valid(m) and m.visible:
			return
	main.scripts.tick(dt, main.script_host.scripted_refs())
