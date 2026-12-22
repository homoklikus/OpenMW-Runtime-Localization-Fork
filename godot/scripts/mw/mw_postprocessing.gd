extends RefCounted
## Etap 11B, blok D: MWRender::PostProcessor portu – wczytywanie technik .omwfx z VFS Lua, łańcuch włączonych
## technik i parametry klatki dla openmw.postprocessing (postprocessingbindings.cpp). Renderowanie –
## MWPostFX (CompositorEffect na kompozytorze środowiska, po obiektach przezroczystych i odblasku słońca).
##
## [Post Processing] enabled (ustawienie „post_processing”, domyślnie wyłączone jak w OpenMW): bez niego
## enableTechnique zwraca błąd (Lua: „Failed enabling shader”), techniki można jednak wczytać.

const PostFX := preload("res://scripts/mw/mw_postfx.gd")

var main
var host
var fx = null                   # MWPostFX (null – brak RenderingDevice, np. tryb bez okna)
var techniques := {}            # id → Technique (wczytane – Fx::Technique współdzielone przez nazwę)
var by_name := {}               # nazwa małymi literami → id
var _next := 1
var _prev_view := []

func _init(h) -> void:
	host = h
	main = h.main

func enabled() -> bool:
	return main.get("settings") is Dictionary and bool(main.settings.get("post_processing", false))

## Zwolnienie zasobów RenderingDevice (techniki i efekt kompozytora) przed zamknięciem serwerów renderowania.
func shutdown() -> void:
	if fx == null:
		return
	fx.chain = []
	# jak kompilacja (compile_technique) – synchronicznie w wątku głównym, zanim serwery renderowania zostaną zamknięte
	for id in techniques:
		fx.free_technique(techniques[id])
	fx.free_global()
	var envr = main.get("envr")
	if envr != null and envr.get("world_env") != null and envr.world_env != null and envr.world_env.compositor != null:
		var comp: Compositor = envr.world_env.compositor
		var effects: Array = comp.compositor_effects
		effects.erase(fx)
		comp.compositor_effects = effects
	fx = null

func _ensure_fx() -> bool:
	if fx != null:
		return true
	if not PostFX.available():
		return false
	var envr = main.get("envr")
	if envr == null or envr.get("world_env") == null or envr.world_env == null:
		return false
	var comp: Compositor = envr.world_env.compositor
	if comp == null:
		comp = Compositor.new()
		envr.world_env.compositor = comp
	fx = PostFX.new()
	var effects: Array = comp.compositor_effects
	effects.append(fx)
	comp.compositor_effects = effects
	return true

## Plik shaders/<nazwa>.omwfx w VFS Lua (katalogi danych w kolejności OpenMW – późniejszy zasłania wcześniejszy).
func _find(name: String) -> String:
	var dirs: PackedStringArray = host.ui_renderer.data_dirs if host.get("ui_renderer") != null and host.ui_renderer != null else PackedStringArray()
	var rel := "shaders/%s.omwfx" % name
	for i in range(dirs.size() - 1, -1, -1):
		var p := String(dirs[i]).path_join(rel)
		if FileAccess.file_exists(p):
			return p
		# VFS bez rozróżniania wielkości liter
		var d := DirAccess.open(String(dirs[i]).path_join("shaders"))
		if d != null:
			for f in d.get_files():
				if String(f).to_lower() == (name + ".omwfx").to_lower():
					return String(dirs[i]).path_join("shaders").path_join(f)
	return ""

## PostProcessor::loadTechnique(name, false): technika z pliku (raz na nazwę); błąd → null.
func load_technique(name: String) -> Variant:
	var k := name.to_lower()
	if by_name.has(k):
		var t0 = techniques[by_name[k]]
		return by_name[k] if t0.valid else null
	var path := _find(name)
	if path.is_empty():
		push_warning("Failed to find technique file '%s'" % name)
		return null
	var t = PostFX.parse(name, "shaders/%s.omwfx" % name, FileAccess.get_file_as_string(path))
	if t.valid:
		for sn in t.samplers:
			var src := String(t.samplers[sn].source)
			var img := _load_image(path.get_base_dir().get_base_dir(), src)
			if img == null:
				t.error = "Failed loading texture '%s'" % src
				t.valid = false
				break
			t.samplers[sn]["image"] = img
	if t.valid and _ensure_fx():
		fx.compile_technique(t)
	elif t.valid:
		t.error = "No rendering device"
		t.valid = false
	if not t.valid:
		push_warning("Failed loading technique '%s': %s" % [name, t.error])
	var id := _next
	_next += 1
	techniques[id] = t
	by_name[k] = id
	return id if t.valid else null

func _load_image(root: String, src: String) -> Image:
	var p := root.path_join(src.replace("\\", "/"))
	if not FileAccess.file_exists(p):
		return null
	var buf := FileAccess.get_file_as_bytes(p)
	var img := Image.new()
	var e := ERR_FILE_UNRECOGNIZED
	match p.get_extension().to_lower():
		"png": e = img.load_png_from_buffer(buf)
		"dds": e = img.load_dds_from_buffer(buf)
		"tga": e = img.load_tga_from_buffer(buf)
		"jpg", "jpeg": e = img.load_jpg_from_buffer(buf)
		"bmp": e = img.load_bmp_from_buffer(buf)
	return img if e == OK else null

func info(id: int) -> Dictionary:
	var t = techniques.get(id)
	if t == null:
		return {}
	return {"name": t.name, "description": t.description, "author": t.author, "version": t.version, "file": t.file}

## PostProcessor::enableTechnique: post-processing wyłączony, technika niepoprawna albo ujemna pozycja → błąd.
func enable(id: int, pos) -> bool:
	var t = techniques.get(id)
	if t == null or not t.valid or not enabled() or (pos != null and int(pos) < 0):
		return false
	if not _ensure_fx():
		return false
	fx.chain.erase(t)
	var p: int = fx.chain.size() if pos == null else mini(int(pos), fx.chain.size())
	fx.chain.insert(p, t)
	return true

func disable(id: int) -> bool:
	var t = techniques.get(id)
	if t == null or fx == null:
		return false
	fx.chain.erase(t)
	return true

func is_enabled(id: int) -> bool:
	var t = techniques.get(id)
	return t != null and fx != null and fx.chain.has(t) and t.valid

func chain_ids() -> Array:
	var out := []
	if fx == null:
		return out
	for t in fx.chain:
		if t.hidden:
			continue
		for id in techniques:
			if techniques[id] == t:
				out.append(id)
	return out

## PostProcessor::setUniform: tylko niestatyczne uniformy zgodnego typu; tablice – rozmiar z definicji.
func set_uniform(id: int, name: String, type: String, value) -> Variant:
	var t = techniques.get(id)
	if t == null or not t.uniforms.has(name):
		push_warning("Failed setting uniform '%s'" % name)
		return null
	var u: Dictionary = t.uniforms[name]
	if bool(u.static):
		push_warning("Uniform '%s' is static and cannot be changed" % name)
		return null
	if String(u.type) != type:
		push_warning("Mismatching uniform type for '%s'" % name)
		return null
	u.value = value
	t.ubo_dirty = true
	return null

func uniform_size(id: int, name: String) -> Variant:
	var t = techniques.get(id)
	if t == null or not t.uniforms.has(name) or int(t.uniforms[name].size) <= 0:
		return null
	return int(t.uniforms[name].size)

## Parametry klatki (blok `omw`): kamera, mgła, słońce, woda, czas, pogoda.
func update_frame(dt: float) -> void:
	if fx == null or fx.chain.is_empty():
		return
	var f := {}
	var cam: Camera3D = main.get_viewport().get_camera_3d() if main.is_inside_tree() else null
	if cam != null:
		var view := cam.get_camera_transform().affine_inverse()
		f["viewMatrix"] = _xf_array(view)
		f["invViewMatrix"] = _xf_array(view.affine_inverse())
		f["prevViewMatrix"] = _prev_view if not _prev_view.is_empty() else f["viewMatrix"]
		_prev_view = f["viewMatrix"]
		f["near"] = cam.near * MWCoords.UNITS_PER_METER
		f["far"] = cam.far * MWCoords.UNITS_PER_METER
		f["fov"] = cam.fov
		var ep := MWCoords.godot_to_mw(cam.global_position)
		f["eyePos"] = [ep.x, ep.y, ep.z, 1.0]
		var fw := -cam.global_transform.basis.z
		f["eyeVec"] = [fw.x, -fw.z, fw.y, 0.0]
	var envr = main.get("envr")
	if envr != null:
		var fc: Color = envr.fog_fx.fog_color if envr.get("fog_fx") != null and envr.fog_fx != null else Color(0, 0, 0)
		f["fogColor"] = [fc.r, fc.g, fc.b, 1.0]
		if envr.get("fog_fx") != null and envr.fog_fx != null:
			f["fogNear"] = float(envr.fog_fx.fog_start) * MWCoords.UNITS_PER_METER
			f["fogFar"] = float(envr.fog_fx.fog_end) * MWCoords.UNITS_PER_METER
		if envr.get("sun") != null and envr.sun != null:
			var sc: Color = envr.sun.light_color
			f["sunColor"] = [sc.r, sc.g, sc.b, 1.0]
			var sd: Vector3 = envr.sun.global_transform.basis.z
			f["sunPos"] = [sd.x, -sd.z, sd.y, 0.0]
			f["sunVis"] = 1.0 if envr.sun.visible else 0.0
		f["gameHour"] = float(envr.get("game_hour")) if envr.get("game_hour") != null else 0.0
	f["isInterior"] = String(main.get("interior")) != ""
	f["isUnderwater"] = main.player != null and bool(main.player.get("underwater")) if main.player != null and main.player.get("underwater") != null else false
	f["waterHeight"] = float(main.player.water_level) * MWCoords.UNITS_PER_METER if main.player != null and main.player.get("water_level") != null and float(main.player.water_level) > -1e20 else 0.0
	f["simulationTime"] = float(host.runtime.get_simulation_time()) if host.runtime != null and host.runtime.has_method("get_simulation_time") else Time.get_ticks_msec() / 1000.0
	f["deltaSimulationTime"] = dt
	f["frameNumber"] = float(Engine.get_frames_drawn())
	fx.frame.merge(f, true)

static func _xf_array(t: Transform3D) -> Array:
	var p := Projection(t)
	var a := []
	for c in 4:
		var col: Vector4 = p[c]
		a.append_array([col.x, col.y, col.z, col.w])
	return a

func call_op(op: String, args: Array) -> Variant:
	match op:
		"pp.load":
			var id = load_technique(String(args[0]))
			if id == null:
				return null
			var d := info(int(id))
			d["id"] = id
			return d
		"pp.enable": return enable(int(args[0]), args[1] if args.size() > 1 else null)
		"pp.disable": return disable(int(args[0]))
		"pp.isEnabled": return is_enabled(int(args[0]))
		"pp.chain":
			var out := []
			for id in chain_ids():
				var d := info(int(id))
				d["id"] = id
				out.append(d)
			return out
		"pp.setUniform": return set_uniform(int(args[0]), String(args[1]), String(args[2]), args[3])
		"pp.uniformSize": return uniform_size(int(args[0]), String(args[1]))
	return {"__nope": true}
