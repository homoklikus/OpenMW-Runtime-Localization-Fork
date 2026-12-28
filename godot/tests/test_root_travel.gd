extends SceneTree
## Ruch z animacji: droga aktora = droga korzenia niezależnie od liczby klatek obrazu i kroków fizyki (MWAi._root_travel,
## MWActor.step), pętla, ponowne rozpoczęcie grupy. Bez danych gry.
const AV := preload("res://scripts/mw/mw_actor_visual.gd")

func _init() -> void:
	var fails := []
	var n := 0
	var a := Animation.new()
	a.length = 1.0
	# skokowy rytm: 0–0,2 s 1 m, potem cofnięcie 0,2 m, reszta do 2 m
	a.set_meta("mw_root_t", PackedFloat32Array([0.0, 0.2, 0.4, 1.0]))
	a.set_meta("mw_root_d", PackedFloat32Array([0.0, 1.0, 0.8, 2.0]))
	for c in [[0.0, 0.2, 1.0], [0.2, 0.4, -0.2], [-0.1, 0.1, 0.7], [0.9, 0.99, 0.18], [-1.0, 0.0, 2.0]]:
		var d: float = AV.root_travel(a, c[0], c[1])
		n += 1
		if absf(d - c[2]) > 0.01:
			fails.append("%s → %.3f" % [c, d])
	# różne liczby klatek: suma drogi po 7,3 obiegach taka sama
	for fps in [16.0, 60.0, 144.0]:
		var pos := 0.0
		var sum := 0.0
		var t := 0.0
		while t < 7.3 - 1e-6:
			var dt := minf(1.0 / fps, 7.3 - t)
			t += dt
			pos = fmod(pos + dt, 1.0)
			sum += AV.root_travel(a, pos - dt, pos)
		n += 1
		var want := 7.0 * 2.0 + 0.9
		if absf(sum - want) > 0.03:
			fails.append("fps %d: %.3f zamiast %.3f" % [fps, sum, want])
	# atak w miejscu: stworzenie niedwunożne nie przesuwa się (brak stanu bezczynności), dwunożne i trafione – tak
	const AL := preload("res://scripts/mw/mw_anim_layers.gd")
	for c in [["creature", false, "attack1", Vector2.ZERO, false], ["creature", true, "attack1", Vector2.ZERO, true],
			["creature", false, "hit1", Vector2.ZERO, true], ["creature", false, "idle3", Vector2.ZERO, true],
			["creature", false, "attack1", Vector2(0, -1), true], ["npc", false, "attack1", Vector2.ZERO, true]]:
		var body = load("res://scripts/mw/mw_actor.gd").new()
		body.set_meta("mw_actor", c[0])
		body.set_meta("mw_creature_attack", {"group": "attack1"})
		body.move_input = c[3]
		var model := Node3D.new()
		model.name = "Model"
		if c[1]:
			model.set_meta("mw_bipedal", true)
		body.add_child(model)
		var ap := AnimationPlayer.new()
		model.add_child(ap)
		var sk := Skeleton3D.new()
		model.add_child(sk)
		var la = AL.new(ap, sk)
		la._move_actor(c[2], Vector3(0, 0, -1))
		n += 1
		if (body.anim_shift != Vector3.ZERO) != c[4]:
			fails.append("przesunięcie w grupie %s" % str(c))
		# cofanie w trakcie ataku/czaru: bez grupy ruchu – prędkość zamierzona, z grupą – ruch z animacji ataku
		if c[2] == "attack1" and c[0] == "creature" and not c[1]:
			var lib := AnimationLibrary.new()
			lib.add_animation("attack1", Animation.new())
			ap.add_animation_library("", lib)
			la.active[0] = "attack1"
			la.states["attack1"] = {"mask": 15}
			for free in [true, false]:
				body.anim_free = free
				body.move_input = Vector2(0, 1)
				la._move_actor("attack1", Vector3.ZERO)
				n += 1
				if (body.move_mult() > 0.0) != free:
					fails.append("cofanie w trakcie ataku, anim_free = %s: %s" % [free, body.move_mult()])
		body.free()
	for f in fails:
		print("FAIL: ", f)
	print("RESULT ", JSON.stringify({"checks": n, "failures": fails}))
	quit(1 if not fails.is_empty() else 0)
