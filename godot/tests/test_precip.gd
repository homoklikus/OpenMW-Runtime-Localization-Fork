extends SceneTree
## Etap 10 (roadmapa 1.8): opady jak SkyManager – deszcz przy Using_Precip (Rain, Thunderstorm) z tempem
## Max_Raindrops / Rain_Entrance_Speed × 20, życiem 1 s, w prostopadłościanie wokół kamery, prędkością z
## Weather_Precip_Gravity i wiatru; alfa opadów przy przejściu (Rain_Threshold); efekt cząsteczkowy (Ashstorm…);
## zamrożenie pod wodą; wnętrza bez opadów.
## godot --headless --path godot -s res://tests/test_precip.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const W := preload("res://scripts/mw/mw_weather.gd")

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
	var w = W.new()
	w.load("")
	w.force(4)
	var r: Dictionary = w.compute(12.0)
	check(bool(r.rain) and int(r.rain_max_raindrops) == 450 and is_equal_approx(float(r.rain_speed), 575.0), "Rain: Using_Precip, Max_Raindrops 450, Precip_Gravity 575")
	w.force(0)
	check(not bool(w.compute(12.0).rain), "Clear: bez deszczu")
	w.force(6)
	check(String(w.compute(12.0).particle_effect_path) == "meshes/ashcloud.nif", "Ashstorm: efekt cząsteczkowy")
	# przejście Clear → Rain: do progu 0,6 brak deszczu (obecna), potem deszcz z narastającą alfą
	w.force(0)
	w.add_transition(4)
	w.transition = 1.0 - 0.3
	r = w.compute(12.0)
	check(not bool(r.rain) and absf(float(r.precip_alpha) - 0.5) < 1e-3, "przejście 30 %: jeszcze pogoda obecna, alfa 1 − 0,3/0,6")
	w.transition = 1.0 - 0.8
	r = w.compute(12.0)
	check(bool(r.rain) and absf(float(r.precip_alpha) - 0.5) < 1e-3, "przejście 80 %: deszcz, alfa (0,8 − 0,6)/0,4")
	# w grze
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var env = main.envr
	env.time_running = false
	env.forced_weather = "rain"
	env.pick_weather()
	env.wm.force(4)
	env.apply()
	var pr = env.precip
	check(pr != null and pr.rain, "deszcz w świecie")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	var n: int = pr.pos.size()
	var expect := 450.0 / 7.0 * 20.0
	check(n > 100 and n <= int(expect * 1.3), "liczba kropel ok. tempo × życie 1 s (%d, tempo %.0f/s)" % [n, expect])
	var inside := true
	for p in pr.pos:
		inside = inside and absf(p.x) <= 300.01 and absf(p.y) <= 300.01 and absf(p.z) <= 225.01
	check(inside, "krople w prostopadłościanie 600 × 600 × 450 wokół kamery (WrapAround)")
	check(pr._mm.multimesh.visible_instance_count == mini(n, pr.MAX_DROPS) or absf(pr._mm.multimesh.visible_instance_count - n) < 200, "krople rysowane (%d)" % pr._mm.multimesh.visible_instance_count)
	check(pr.velocity.z < -500.0, "spadanie z Weather_Precip_Gravity (%.0f)" % pr.velocity.z)
	env.underwater = true                              # kamera pod wodą (main ustawia co klatkę z kamery widoku)
	env._apply_precip(env.wm.result)
	check(pr.frozen, "pod wodą: deszcz zamrożony (switchUnderwaterRain)")
	var before: Array = Array(pr.pos).slice(0, 5)
	pr._process(0.1)                                   # klatka z zamrożeniem – bez symulacji
	check(Array(pr.pos).slice(0, 5) == before, "zamrożony deszcz – krople stoją")
	env.underwater = false
	env._apply_precip(env.wm.result)
	env.forced_weather = "ashstorm"
	env.pick_weather()
	env.wm.force(6)
	env.apply()
	await _frames(2)
	check(not pr.rain and pr.effect_path == "meshes/ashcloud.nif", "burza popiołu: bez deszczu, efekt ashcloud")
	env.set_interior({"interior": true, "ambient": {}})
	await _frames(2)
	check(not pr.rain and pr.effect_path == "", "wnętrze: bez opadów")
	# cząsteczki pogody: światło sceny (jak deszcz) + emissive materiału NIF, alfa opadów
	var fx := Node3D.new()
	var cp := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.material = StandardMaterial3D.new()
	cp.mesh = qm
	cp.set_meta("mw_material", {"ambient": [1.0, 1.0, 1.0], "emissive": [0.3, 0.3, 0.3]})
	var cp2 := CPUParticles3D.new()
	var qm2 := QuadMesh.new()
	qm2.material = StandardMaterial3D.new()
	cp2.mesh = qm2
	fx.add_child(cp)
	fx.add_child(cp2)
	var old_fx = pr.effect_node
	pr.effect_node = fx
	# NifOsg::ParticleSystem: stała normalna (1, 1, 1)/√3 w układzie węzła – światło 0,2 + 0,3 · N·L, zależne od obrotu
	pr.ambient_color = Color(0.2, 0.1, 0.0)
	pr.sun_color = Color(0.3, 0.3, 0.3)
	pr.sun_dir_mw = Vector3(1, 1, 1).normalized()
	root.add_child(fx)
	pr._light_effect(0.7)
	var c1: Color = (qm.material as StandardMaterial3D).albedo_color
	var c2: Color = (qm2.material as StandardMaterial3D).albedo_color
	check(c1.is_equal_approx(Color(0.8, 0.7, 0.6, 0.7)) and c2.is_equal_approx(Color(0.5, 0.4, 0.3, 0.7)),
		"cząsteczki pogody: światło × kolor + emissive materiału NIF, alfa opadów (%s, %s)" % [c1, c2])
	fx.basis = Basis(Vector3.UP, PI)                    # burza z przeciwnej strony: N·L = −1/3 → tylko otoczenie
	pr._light_effect(0.7)
	c2 = (qm2.material as StandardMaterial3D).albedo_color
	check(c2.is_equal_approx(Color(0.2, 0.1, 0.0, 0.7)), "cząsteczki pogody: N·L po obrocie efektu (%s)" % c2)
	pr.effect_node = old_fx
	fx.free()
	# śnieg: WrapAroundOperator – ruch kamery odejmowany, położenia zawijane do 1024 × 1024 × 800 j. wokół kamery
	var WP := preload("res://scripts/mw/mw_wrap_particles.gd")
	var src := CPUParticles3D.new()
	src.amount = 200
	src.lifetime = 30.0
	src.set_meta("mw_initial", {"count": 120})
	var w0 := WP.new()
	w0.setup(src, Vector3.ZERO, Basis.IDENTITY)
	var waiting := func(): return Array(w0.delay).filter(func(d): return d > 0.0).size()
	var at0: int = waiting.call()
	for i in 60:
		w0.step(0.1, Vector3.ZERO)
	check(at0 == 80 and absi(waiting.call() - 40) <= 1, "śnieg: 120 z 200 na starcie, potem 200 / 30 s na sekundę (%d → %d)" % [at0, waiting.call()])
	w0.free()
	src.remove_meta("mw_initial")
	src.direction = Vector3.DOWN
	src.initial_velocity_min = 0.8
	src.initial_velocity_max = 0.9
	src.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	src.emission_box_extents = Vector3(7, 0, 7)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.2, 0.2)
	sq.material = StandardMaterial3D.new()
	src.mesh = sq
	var wp = WP.new()
	wp.setup(src, Vector3(0, 14.6, 0), Basis.IDENTITY)
	var h: Vector3 = wp.half
	check(h.is_equal_approx(Vector3(512, 400, 512) / MWCoords.UNITS_PER_METER), "zakres zawijania 1024 × 800 × 1024 j. (%s)" % h)
	var p0: Vector3 = wp.pos[0]
	wp.age[0] = 0.0
	wp.step(0.1, Vector3(1.0, 0, 0))
	var p1: Vector3 = wp.pos[0]
	var wexp: Vector3 = wp._wrap(p0 + wp.vel[0] * 0.1 - Vector3(1.0, 0, 0))
	check(p1.is_equal_approx(wexp), "cząsteczka stoi w świecie: przesunięcie o −ruch kamery (%s / %s)" % [p1, wexp])
	for k in 50:
		wp.step(0.5, Vector3(3.0, -2.0, 1.5))
	var wrapped_ok := true
	for q in wp.pos:
		if absf(q.x) > h.x + 1e-3 or absf(q.y) > h.y + 1e-3 or absf(q.z) > h.z + 1e-3:
			wrapped_ok = false
	check(wrapped_ok, "wszystkie cząsteczki w zakresie zawijania wokół kamery")
	wp.free()
	src.free()
	print("RESULT ", JSON.stringify({"test": "precip", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
