extends SceneTree
## Roadmapa 2.2: kręgi na wodzie i plusk jak OpenMW 0.51 – emitery aktorów (RippleSimulation::update: w wodzie
## i nie całkiem zanurzony albo chodzi po wodzie), krok symulacji ≤ 1 na klatkę przy ≥ 1/60 s, przesunięcie
## mapy za graczem (2,5 j. na teksel), kręgi deszczu w shaderze wody (rain_ripples.glsl, rainIntensity =
## przezroczystość opadów przy Weather_Rain_Ripples), dźwięk lądowania DefaultLand / DefaultLandWater.
## godot --headless --path godot -s res://tests/test_ripples.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const RP := preload("res://scripts/mw/mw_ripples.gd")
const MWActor := preload("res://scripts/mw/mw_actor.gd")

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

func _run() -> void:
	# emitery: stopy pod wodą, głowa nad – tak; całkiem zanurzony – nie; na lądzie – nie; chodzący po wodzie – tak
	check(MWActorAI.emits_ripples(-1.0, 1.9, 0.9, 0.0, false), "w wodzie, głowa nad – kręgi")
	check(not MWActorAI.emits_ripples(-3.0, 1.9, 0.9, 0.0, false), "całkiem zanurzony – bez kręgów")
	check(not MWActorAI.emits_ripples(0.5, 1.9, 0.9, 0.0, false), "na lądzie – bez")
	check(MWActorAI.emits_ripples(0.0, 1.9, 0.9, 0.0, true), "chodzenie po wodzie – kręgi")
	check(not MWActorAI.emits_ripples(-1.0, 1.9, 0.9, -INF, false), "bez wody – bez")
	var r = RP.new()
	root.add_child(r)
	await _frames(2)
	r.emit(Vector2(100, 200))
	check(not r.step(0.005, Vector2(0, 0), 0.0), "< 1/60 s – bez kroku")
	await process_frame
	check(r.step(0.02, Vector2(0, 0), 0.0), "≥ 1/60 s – krok")
	check(not r.step(0.02, Vector2(0, 0), 0.0), "najwyżej jeden krok na klatkę")
	await process_frame
	r.step(0.02, Vector2(10, -6), 0.1)
	check(r.center_mw.is_equal_approx(Vector2(10, -7.5)), "środek mapy = floor(gracz / 2,5) × 2,5 (%s)" % str(r.center_mw))
	for i in 120:
		r.emit(Vector2(0, 0))
	check(r._positions.size() == 100, "bufor 100 punktów na krok")
	r.paused = true
	await process_frame
	check(not r.step(1.0, Vector2.ZERO, 0.0) and r._positions.is_empty(), "pauza – bez kroku, emitery odrzucone")
	r.queue_free()

	# woda bez shadera: cząsteczki RippleSimulation
	var RPP := load("res://scripts/mw/mw_ripple_particles.gd")
	var pp = RPP.new()
	root.add_child(pp)
	var ftex: Array = []
	for i in 4:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, float(i + 1) / 4.0))
		ftex.append(ImageTexture.create_from_image(img))
	pp.setup(ftex, 3.0, 0.5, 2)
	pp.water_y = 1.0
	check(is_equal_approx(pp.frame_time, 0.075), "klatka kręgu co 0,3 / 4 s")
	check(not pp.emit(Vector3(0, 1.0 + 25.0 / MWCoords.UNITS_PER_METER, 0)), "krąg tylko do 20 j. od wody")
	check(pp.emit(Vector3(0, 1.0, 0)) and pp.alive() == 1, "krąg na wodzie")
	pp.tick(1.5)
	var mi: MeshInstance3D = pp.parts[0].node
	var sz: float = mi.transform.basis.x.length() * MWCoords.UNITS_PER_METER
	check(absf(sz - 97.5) < 0.1 and absf(float(mi.get_instance_shader_parameter("alpha")) - 0.35) < 0.001,
		"po połowie życia: 97,5 j., alfa 0,35 (%s, %s)" % [sz, mi.get_instance_shader_parameter("alpha")])
	check(absf(float(mi.global_position.y) - 1.01) < 0.001, "na wysokości wody")
	check(pp._mat.get_shader_parameter("tex") == ftex[int(1.5 / 0.075) % 4], "FlipController: klatka z czasu")
	pp.emit(Vector3(1, 1, 0))
	pp.emit(Vector3(2, 1, 0))
	pp.emit(Vector3(3, 1, 0))
	check(pp.alive() == 3, "ponad Water_MaxNumberRipples – najstarszy użyty ponownie (%d)" % pp.alive())
	pp.paused = true
	var age0: float = pp.parts[0].age
	pp.tick(10.0)
	check(is_equal_approx(float(pp.parts[0].age), age0), "pauza – kręgi stoją")
	pp.paused = false
	pp.tick(3.1)
	check(pp.alive() == 0, "po Water_RippleLifetime znika")
	pp.queue_free()

	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var env = main.envr
	check(env != null, "środowisko")
	if env == null:
		_end()
		return
	var code: String = env.WATER_SHADER
	check(code.contains("rain_combined(") and code.contains("ripple_map") and code.contains("rain_spec"), "shader wody: kręgi deszczu, mapa kręgów, połysk deszczu")
	# intensywność: przezroczystość opadów przy włączonych kręgach
	env.time_running = false
	env.weather = "rain"
	env.wm.current = env.wm.idx("rain")
	env.wm.next_w = -1
	env.apply()
	var m: ShaderMaterial = env._water_material()
	if env.water_mode == "shader":
		check(is_equal_approx(float(m.get_shader_parameter("rain")), 1.0), "deszcz – rainIntensity 1 (%s)" % str(m.get_shader_parameter("rain")))
		check(int(m.get_shader_parameter("rain_detail")) == 1, "rain ripple detail domyślnie 1")
		env.weather = "clear"
		env.wm.current = env.wm.idx("clear")
		env.apply()
		check(is_zero_approx(float(m.get_shader_parameter("rain"))), "czyste niebo – bez kręgów deszczu")
		check(env.ripples != null, "symulacja kręgów aktorów przy wodzie z shaderem")
	env.set_water_mode("simple")
	env.apply()
	await _frames(2)
	check(env.ripple_particles != null, "woda bez shadera – kręgi z cząsteczek")
	if env.ripple_particles != null and not env.ripple_particles.frames.is_empty():
		var wl := float(env.ripple_particles.water_y)
		env.emit_water_ripple(Vector3(main.player.global_position.x, wl, main.player.global_position.z))
		check(env.ripple_particles.alive() >= 1, "pocisk w wodzie (Water::emitRipple) – krąg z cząsteczek")
	env.set_water_mode("shader")
	env.apply()
	var pr: Dictionary = env.wm._precip(env.wm.idx("rain"))
	check(bool(pr.get("ripples", false)), "Weather_Rain_Ripples przy opadach")
	check(not bool(env.wm._precip(env.wm.idx("clear")).get("ripples", true)), "bez opadów – bez kręgów")
	# plusk: wpadnięcie do wody w locie
	var heard: Array = []
	MWActor.land_sound = func(a, w): heard.append(w)
	var pl: CharacterBody3D = MWActor.new()
	main.add_child(pl)
	pl.global_position = Vector3(0, 500, 0)
	pl.water_level = 499.0
	pl.fall_start = 503.0
	pl.air_time = 0.5
	pl.global_position.y = 497.0
	for i in 4:
		await physics_frame
	check(heard.has(true), "wpadnięcie do wody – DefaultLandWater (%s)" % str(heard))
	pl.queue_free()
	MWActor.land_sound = Callable()          # statyczna lambda testu – bez odwołań po zakończeniu
	_end()

func _end() -> void:
	print("RESULT ", JSON.stringify({"test": "ripples", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
