extends SceneTree
## mw_shader_pin.gd: jeden wzorzec na układ flag materiału; barwy i tekstury nie tworzą nowych, flagi – tak.
## godot --headless --path godot -s res://tests/test_shader_pin.gd

const Pin := preload("res://scripts/mw/mw_shader_pin.gd")

func _init() -> void:
	var failures := []
	for i in 5:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(i / 5.0, 0, 0)
		m.roughness = i / 5.0
		Pin.pin(m)
	if Pin.count() != 1:
		failures.append("barwa i chropowatość nie zmieniają wzorca (%d)" % Pin.count())
	for f in ["transparency", "cull_mode", "billboard_mode", "shading_mode", "vertex_color_use_as_albedo", "proximity_fade_enabled"]:
		var m := StandardMaterial3D.new()
		m.set(f, 1 if m.get(f) is int and m.get(f) != 1 else 0 if m.get(f) is int else true)
		var n := Pin.count()
		Pin.pin(m)
		if Pin.count() != n + 1:
			failures.append("flaga %s bez osobnego wzorca" % f)
		var c: BaseMaterial3D = Pin._pins.values()[-1]
		if c.get(f) != m.get(f):
			failures.append("wzorzec ma inną flagę %s" % f)
	for f in failures:
		printerr("FAIL: ", f)
	print("RESULT ", JSON.stringify({"test": "shader_pin", "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
