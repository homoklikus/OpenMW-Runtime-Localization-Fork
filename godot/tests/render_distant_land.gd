extends SceneTree
## Ujęcie dalekiego terenu z danych syntetycznych test_distant_land (Xvfb): pęknięcia między kawałkami
## różnych LOD, położenie, woda. godot --path godot -s res://tests/render_distant_land.gd -- --out=KATALOG --png=PLIK
const DL := preload("res://scripts/mw/mw_distant_land.gd")

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return def

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var w := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 0, 1)                 # tło – dziury widać jako magentę
	env.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment = env
	root.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var dl := DL.new()
	root.add_child(dl)
	dl.setup(_arg("out", "/tmp/mwg_distant_test"))
	dl.view_distance = 12.0 * MWCoords.CELL_SIZE
	dl.water_enabled = false
	var eye := MWCoords.mw_to_godot(Vector3(0.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 9000))
	dl.update_view(eye, Vector4i(-1, -1, 2, 2), true)
	var cam := Camera3D.new()
	cam.far = 4000
	cam.fov = 70
	root.add_child(cam)
	cam.global_position = eye
	cam.look_at(MWCoords.mw_to_godot(Vector3(4 * MWCoords.CELL_SIZE, 6 * MWCoords.CELL_SIZE, 0)))
	for i in 10:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_arg("png", "/tmp/distant.png"))
	print("chunks ", dl.chunk_keys().size())
	quit(0)
