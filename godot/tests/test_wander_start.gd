extends SceneTree
## Etap 10 (3.1): pozycja startowa AiWander względem World::adjustPosition. AiWander::execute reaguje według
## własnego AiReactionTimer (AiWanderStorage::mReaction: początkowo deviate(0, 0,1), potem deviate(0,25, 0,1)),
## a mInitialActorPosition zapamiętuje dopiero w pierwszym reactionTimeActions. AI działa w Actors::update przed
## adjustPosition – start sprzed postawienia na podłożu tylko, gdy pierwsza reakcja wypada w pierwszej klatce.
## godot --headless --path godot -s res://tests/test_wander_start.gd -- --data=WYNIKI(aktorzy) --scripts=0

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
		await physics_frame

func _ref(main, base: String) -> Node3D:
	for key in main.loaded:
		for n in main.loaded[key].get_node("Refs").get_children():
			if String(n.get_meta("mw_base", "")).to_lower() == base:
				return n
	return null

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await _frames(10)
	var ai = main.ai
	# DeviatingPeriodicTimer::update: czeka, dopóki zostało > 0; mija w aktualizacji po zejściu do ≤ 0
	var r := MWActorRt.new()
	r.wreact = 0.05
	var seq := []
	for i in 4:
		seq.append(ai.native.reaction_update(r, 0.03))
	check(seq == [false, false, true, false], "timer: 0,05 s – czekanie, czekanie, reakcja, nowy okres (%s)" % [seq])
	var periods := []
	for i in 200:
		r.wreact = 0.0
		ai.native.reaction_update(r, 0.0)
		periods.append(float(r.wreact))
	check(periods.min() >= 0.15 and periods.max() <= 0.35, "okres deviate(0,25, 0,1): %.3f…%.3f" % [periods.min(), periods.max()])
	var neg := 0
	var lo := 1.0
	var hi := -1.0
	for i in 400:
		var v: float = ai.native.reaction_initial()
		lo = minf(lo, v)
		hi = maxf(hi, v)
		if v <= 0.0:
			neg += 1
	check(lo >= -0.1 and hi <= 0.1 and neg > 120 and neg < 280, "opóźnienie początkowe deviate(0, 0,1): %.3f…%.3f, ≤0: %d/400" % [lo, hi, neg])
	check(absf(ai._rt(_ref(main, "synth_walker")).wreact) <= 0.35, "magazyn wędrówki ma własny timer reakcji")

	# wędrowiec podniesiony o 200 j. i „świeży” (bez adjustPosition, bez startu)
	var w := _ref(main, "synth_walker")
	check(w != null, "wędrowiec")
	if w == null:
		_finish()
		return
	var ground: Vector3 = ai.mw_pos(w)
	for case in [[-0.01, "przed"], [0.5, "po"]]:
		main.player.global_position = w.global_position + Vector3(3000.0 / MWCoords.UNITS_PER_METER, 0, 0)
		var st: Dictionary = ai.ai_state(w)
		var rt: MWActorRt = ai._rt(w)
		w.global_position = MWCoords.mw_to_godot(ground + Vector3(0, 0, 200))
		w.velocity = Vector3.ZERO
		w.position_adjusted = false
		w.adjust_wait = 1
		st.erase("start")
		rt.wreact = float(case[0])
		var raised: Vector3 = ai.mw_pos(w)
		# przed adjustPosition (czekanie na kolizje) AI wędrówki nie reaguje – aktor jeszcze „nieaktualizowany”
		ai.native.wander(w, rt, st, ai.ai_state(w).packages[0], 0.2)
		check(not st.has("start") and is_equal_approx(float(rt.wreact), float(case[0])), "%s: bez reakcji przed postawieniem" % case[1])
		for i in 30:
			await physics_frame
			if w.position_adjusted:
				break
		for i in 2:
			await process_frame
		var adj: bool = w.position_adjusted
		var after: Vector3 = ai.mw_pos(w)
		if float(case[0]) <= 0.0:
			check(st.has("start") and absf(float(st.start[2]) - raised.z) < 1.0,
				"reakcja w 1. klatce: start sprzed adjustPosition (z %.1f, podniesiony %.1f)" % [float(st.get("start", [0, 0, 0])[2]), raised.z])
		else:
			check(not st.has("start"), "pierwsza reakcja później: start jeszcze niezapisany")
			for i in 240:
				await process_frame
				if st.has("start"):
					break
			check(st.has("start") and float(st.start[2]) < raised.z - 150.0,
				"reakcja po adjustPosition: start na podłożu (z %.1f, podniesiony %.1f)" % [float(st.get("start", [0, 0, 0])[2]), raised.z])
		check(adj and after.z < raised.z - 150.0, "%s: adjustPosition postawił aktora na podłożu (%.1f → %.1f)" % [case[1], raised.z, after.z])
	# powitanie (AiWanderStorage::mGreeting): idący staje, a rusza dopiero, gdy po powitaniu dograła się animacja „idle2”
	var g: MWActorRt = ai._rt(w)
	var gs: Dictionary = ai.ai_state(w)
	ai.enabled = false
	gs.packages[0]["idle"] = [0, 0, 0, 0, 0, 0, 0, 0]
	g.wstate = "walk"
	g.path = [ground + Vector3(400, 0, 0)]
	g.dest = ground + Vector3(400, 0, 0)
	g.wreact = 100.0
	g.greet = "progress"
	ai.native.wander(w, g, gs, gs.packages[0], 0.1)
	check(g.wstate == "idle", "powitanie zatrzymuje wędrówkę (%s)" % g.wstate)
	g.idle_anim = "idle2"
	g.idle_t = 1.0
	g.greet = "done"
	for i in 5:
		ai.native.wander(w, g, gs, gs.packages[0], 0.1)
	check(g.wstate == "idle", "po powitaniu czeka na koniec idle2 (%s)" % g.wstate)
	for i in 7:
		ai.native.wander(w, g, gs, gs.packages[0], 0.1)
	check(g.wstate == "walk", "… i idzie dalej tą samą drogą (%s)" % g.wstate)
	# nowy pakiet wędrówki (AiWander ze skryptu, startPackage) – punkty z nowego zasięgu, nie z poprzedniego pakietu
	g.allowed = [ground]
	ai.stack(w, {"type": "wander", "distance": 4000, "duration": 0, "idle": [0, 0, 0, 0, 0, 0, 0, 0]})
	check(ai._rt(w).allowed == null, "nowa wędrówka – punkty od nowa (%s)" % [ai._rt(w).allowed])
	# bez punktów siatki ścieżek: spacer w pobliżu startu po siatce nawigacji, nie prosto do przypadkowego punktu
	var g2 = ai._rt(w)
	var old_nav = main.navmesh
	var fake := FakeNav.new()
	main.navmesh = fake
	g2.reset_path()
	for i in 20:
		if g2.path.is_empty():
			ai._wander_near_start(w, g2, ground, 200.0)
	check(g2.path.size() == 3 and (g2.path.back() as Vector3).distance_to(ground) <= 200.0 and g2.path_nav,
		"spacer w pobliżu startu – droga po siatce (%s)" % [g2.path])
	fake.status = "partial"
	g2.reset_path()
	ai._wander_near_start(w, g2, ground, 200.0)
	check(g2.path.is_empty(), "nieosiągalny punkt – bez spaceru")
	# stworzenie tylko wodne: bez siatki nawigacji – prosto do celu, także gdy siatka nie ma tam wielokąta
	var crec: Dictionary = main.builder.actors.record("creature", "synth_creature")
	var fish := CharacterBody3D.new()
	fish.set_meta("mw_base", "synth_creature")
	for swims in [true, false]:
		var old := [crec.get("swims"), crec.get("walks"), crec.get("flies"), crec.get("bipedal")]
		crec.merge({"swims": swims, "walks": not swims, "flies": false, "bipedal": false}, true)
		var fr := MWActorRt.new()
		fake.status = "no_polygon"
		ai.build_path_for(fr, Vector3.ZERO, Vector3(50, 0, -50), "int:brak", fish)
		check(fr.path == ([Vector3(50, 0, -50)] if swims else []), "droga stworzenia %s bez wielokąta siatki: %s" % ["wodnego" if swims else "lądowego", fr.path])
		crec.merge({"swims": old[0], "walks": old[1], "flies": old[2], "bipedal": old[3]}, true)
	fish.free()
	main.navmesh = old_nav
	# ObstacleCheck 0.52: każdy kolejny unik w tę samą stronę (w lewo do przodu)
	var dirs := []
	g2.reset_path()
	for i in 60:
		ai.native.obstacle_update(w, g2, ground + Vector3(500, 0, 0), 0.25, 100.0)
		if g2.ob_state == "evade" and (dirs.is_empty() or i % 4 == 0):
			dirs.append(g2.ob_dir)
	check(dirs.size() > 2 and dirs.all(func(x): return x == 6), "uniki zawsze w lewo do przodu (%s)" % [dirs])
	ai.enabled = true
	_finish()

class FakeNav extends RefCounted:
	var enabled := true
	var status := "ok"
	func has_cell(_k: String) -> bool:
		return true
	func agent_bounds_of(_n: Node) -> Dictionary:
		return {"half": Vector3(30, 30, 66)}
	func find_path(_k: String, a: Vector3, b: Vector3, _l := 0, _h := Vector3.ZERO, _t := 0.0, _p := false) -> Dictionary:
		return {"status": status, "path": [a, a.lerp(b, 0.5), b] if status == "ok" else []}

func _finish() -> void:
	print("test_wander_start: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "wander_start"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
