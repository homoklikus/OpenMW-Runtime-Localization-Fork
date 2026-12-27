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
	_finish()

func _finish() -> void:
	print("test_wander_start: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "wander_start"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
