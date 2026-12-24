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
	for f in fails:
		print("FAIL: ", f)
	print("RESULT ", JSON.stringify({"checks": n, "failures": fails}))
	quit(1 if not fails.is_empty() else 0)
