extends SceneTree
## [Camera] small feature culling: próg odległości z promienia sfery (osg::CullStack::pixelSize), oznaczanie siatek
## statycznych odniesień komórek (bez aktorów), przeliczenie przy zmianie mnożnika, wyłączenie ustawieniem.
## godot --headless --path godot -s res://tests/test_small_feature_cull.gd -- --data=WYNIKI(aktorzy) --project=KATALOG

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var S = load("res://scripts/mw/mw_small_feature_cull.gd")
	# 1920×1080, fovy 60°, 2 px: D = r · 540 / (2 · tan 30°), na rogu ÷ cos kąta rogu
	var ty := tan(deg_to_rad(30.0))
	var tx := ty * 1920.0 / 1080.0
	var expect := 540.0 / (2.0 * ty) * sqrt(1.0 + tx * tx + ty * ty)
	var f: float = S.factor(true, 2.0, 1080.0, 1920.0, 60.0)
	check(absf(f - expect) < 0.01, "mnożnik progu (%f, oczekiwano %f)" % [f, expect])
	check(S.factor(false, 2.0, 1080.0, 1920.0, 60.0) == 0.0 and S.factor(true, 0.0, 1080.0, 1920.0, 60.0) == 0.0,
			"wyłączone albo próg 0 – bez odrzucania")
	check(S.factor(true, 2.0, 2160.0, 3840.0, 60.0) > f * 1.99, "większa rozdzielczość – dalszy próg")
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var tagged := 0
	var actor_tagged := 0
	var ok_range := true
	var fm: float = main._sfc_factor()
	for key in main.loaded:
		for mi in main.loaded[key].find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta(S.META):
				continue
			tagged += 1
			if S._in_actor(mi) or mi.skin != null:
				actor_tagged += 1
			var want: float = float(mi.get_meta(S.META)) * fm
			if absf(mi.visibility_range_end - want) > 1e-3:
				ok_range = false
	var total := 0
	for key in main.loaded:
		total += main.loaded[key].find_children("*", "MeshInstance3D", true, false).size()
	check(tagged > 0, "siatki statyczne oznaczone (%d z %d, komórki %d, mnożnik %f)" % [tagged, total, main.loaded.size(), fm])
	check(actor_tagged == 0, "aktorzy i siatki ze szkieletem bez odrzucania")
	check(ok_range, "zasięg widoczności = promień × mnożnik")
	main.settings["small_feature_culling"] = false
	await process_frame
	await process_frame
	var cleared := true
	for key in main.loaded:
		for mi in main.loaded[key].find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta(S.META) and mi.visibility_range_end != 0.0:
				cleared = false
	check(cleared, "wyłączenie w ustawieniach zdejmuje odrzucanie")
	print("RESULT ", JSON.stringify({"test": "small_feature_cull", "checks": checks, "failures": failures, "tagged": tagged}))
	quit(0 if failures.is_empty() else 1)
