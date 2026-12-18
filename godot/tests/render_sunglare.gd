extends SceneTree
## Roadmapa 2.1, obraz: błysk słońca rysowany bez testu głębi (nad ścianą przy częściowej widoczności) i odblask
## addytywny na całym ekranie (Sun::createSunFlash, createSunGlare). Xvfb + Vulkan/lavapipe.
## xvfb-run godot --path godot -s res://tests/render_sunglare.gd

const SG := preload("res://scripts/mw/mw_sunglare.gd")
var failures: Array[String] = []
var n := 0
var sg
var cam: Camera3D

func _initialize():
	# --gamma: bufor sceny w wartościach gamma (MWGamma – tryb gry); bez – bufor liniowy (tryb „godot”)
	preload("res://scripts/mw/mw_gamma.gd").set_active("--gamma" in OS.get_cmdline_user_args())
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 500
	root.add_child(cam)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4, 4, 0.1)
	wall.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.1, 0.1, 0.1)
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall.material_override = wm
	wall.position = Vector3(0, 0, -5)
	root.add_child(wall)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	sg = SG.new()
	root.add_child(sg)
	sg.setup(null, ImageTexture.create_from_image(img))

func _process(_d):
	n += 1
	var to_sun := Vector3(0, 0, -1)
	if n < 8:
		sg.ratio = 1.0
		sg.update(cam, to_sun, 1.0, 1.0, true, 0.0)      # dt 0 – widoczność bez zmian (bez fizyki w tej scenie)
		sg.ratio = 1.0
		sg._flash_mat.set_shader_parameter("opacity", 1.0)
	if n == 10:
		var im := root.get_texture().get_image()
		var c := im.get_pixel(im.get_width() / 2, im.get_height() / 2)
		if c.r < 0.9:
			failures.append("błysk nad ścianą (%s)" % str(c))
		var e := im.get_pixel(5, 5)
		if not (e.r > 0.4 and e.r > e.b):
			failures.append("odblask addytywny w rogu ekranu (%s)" % str(e))
		print("RESULT ", JSON.stringify({"test": "render_sunglare", "checks": 2, "failures": failures}))
		quit(0 if failures.is_empty() else 1)
	return false
