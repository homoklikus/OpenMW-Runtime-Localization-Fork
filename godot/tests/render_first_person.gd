extends SceneTree
## Etap 10 (roadmapa 1.6): obraz – model pierwszej osoby (Z_CLIP_SCALE 0,01 + fov_override jak mw_first_person)
## rysowany przed ścianą bliższą od niego (DepthClearCallback OpenMW) i z własnym polem widzenia
## (OverrideFieldOfViewCallback); zwykły obiekt za ścianą zasłonięty. Wymaga renderera (Xvfb + Vulkan/lavapipe).
## xvfb-run godot --path godot -s res://tests/render_first_person.gd
const FirstPerson := preload("res://scripts/mw/mw_first_person.gd")
var failures: Array[String] = []
var n := 0
var green: MeshInstance3D
func _box(col: Color, z: float, sz: float, fp: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(sz, sz, 0.05); mi.mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m; mi.position = Vector3(0, 0, z); root.add_child(mi)
	if fp:
		FirstPerson.apply(mi, 30.0)
	return mi
func _initialize():
	var c := Camera3D.new(); c.fov = 60; c.near = 0.05; root.add_child(c)
	_box(Color.RED, -0.5, 2.0, false)
	green = _box(Color.GREEN, -1.0, 0.2, true)
	_box(Color.BLUE, -1.0, 0.2, false).position.x = 0.4
func _process(_d):
	n += 1
	if n == 10:
		var img := root.get_texture().get_image()
		var w := img.get_width(); var h := img.get_height()
		var c := img.get_pixel(w / 2, h / 2)
		if not (c.g > 0.8 and c.r < 0.2):
			failures.append("model 1st przed ścianą (%s)" % str(c))
		var bp := img.get_pixel(int(w / 2 + 0.4 / tan(deg_to_rad(30)) * h / 2), h / 2)
		if not (bp.r > 0.8 and bp.b < 0.2):
			failures.append("zwykły obiekt za ścianą zasłonięty (%s)" % str(bp))
		# FOV 30°: połowa szerokości zielonego (0,1 m na 1 m) = 0,1 / tan(15°) × h/2 px (przy 60° – o połowę mniej)
		var x := w / 2
		while x < w and img.get_pixel(x, h / 2).g > 0.5:
			x += 1
		var expect := 0.1 / tan(deg_to_rad(15)) * h / 2.0
		if absf(float(x - w / 2) - expect) > expect * 0.1:
			failures.append("pole widzenia 1st (%d px, oczekiwane %.0f)" % [x - w / 2, expect])
		print("RESULT ", JSON.stringify({"test": "render_first_person", "checks": 3, "failures": failures}))
		quit(0 if failures.is_empty() else 1)
	return false
