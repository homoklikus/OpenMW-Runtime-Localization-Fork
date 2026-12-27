extends RefCounted
## Etap 11B, blok D: MWRender::PostProcessor portu – wczytywanie technik .omwfx z VFS Lua, łańcuch włączonych
## technik i parametry klatki dla openmw.postprocessing (postprocessingbindings.cpp). Renderowanie –
## MWPostFX (CompositorEffect na kompozytorze środowiska, po obiektach przezroczystych i odblasku słońca).
##
## [Post Processing] enabled (ustawienie „post_processing”, domyślnie wyłączone jak w OpenMW): bez niego łańcuch
## działa (enable, isEnabled, getChain, uniformy), ale techniki nie są wykonywane – jak PostProcessor::enableTechnique,
## które ustawienia nie sprawdza.

const PostFX := preload("res://scripts/mw/mw_postfx.gd")

var main
var fx = null                   # MWPostFX (null – brak RenderingDevice, np. tryb bez okna)
var techniques := {}            # id → Technique (wczytane – Fx::Technique współdzielone przez nazwę)
var by_name := {}               # nazwa małymi literami → id
var chain: Array = []           # PostProcessor::mTechniques (bez wewnętrznych) – niezależnie od renderera
var _next := 1
var _prev_view := []
var paths := {}                 # id → plik techniki (Fx::Technique::getFileName w VFS)
var mtimes := {}                # id → czas modyfikacji pliku przy ostatniej kompilacji
var live_reload := false        # PostProcessor::mEnableLiveReload (debug.setShaderHotReloadEnabled)
var trigger_reload := false     # PostProcessor::mTriggerShaderReload (debug.triggerShaderReload – jednorazowo)

func _init(game_main) -> void:
	main = game_main

func _dirs() -> PackedStringArray:
	return main.vfs_dirs if main.get("vfs_dirs") != null else PackedStringArray()

# --- panel F2 (mwgui/postprocessorhud.cpp) i pamięć ustawień ------------------------------------------------------------
# window_settings["post_processing"]: "chain" – nazwy technik ([Post Processing] chain), "uniforms" – wartości uniformów
# (shaders.yaml OpenMW, Settings::ShaderManager): technika → {uniform: wartość}

var debug_mode := false         # ShaderManager::Mode::Debug
var _parsed := {}               # nazwa → Technique sparsowana na potrzeby listy (bez kompilacji)

func _saved() -> Dictionary:
	return main.window_store("post_processing") if main.has_method("window_store") else {}

func save_settings() -> void:
	if main.has_method("save_window_settings"):
		main.save_window_settings()

## Zapamiętane wartości uniformów techniki (Technique::parseUniform: ShaderManager::getValue).
func _apply_saved(t) -> void:
	var vals = (_saved().get("uniforms", {}) as Dictionary).get(t.name)
	if not vals is Dictionary:
		return
	for n in vals:
		if t.uniforms.has(n) and int(t.uniforms[n].size) == 0:
			var u: Dictionary = t.uniforms[n]
			var v = vals[n]
			match String(u.type):
				"bool": u.value = bool(v)
				"int": u.value = int(v)
				"float": u.value = float(v)
				_:
					if v is Array and v.size() == (u.default as Array).size():
						u.value = v.map(func(x): return float(x))

## Wartość zmieniona w panelu (UniformBase::setValue): od razu w bloku uniformów i zapamiętana.
func edit_uniform(t, name: String, value) -> void:
	t.uniforms[name].value = value
	t.ubo_dirty = true
	var st := _saved()
	if not st.get("uniforms") is Dictionary:
		st["uniforms"] = {}
	if not st.uniforms.has(t.name):
		st.uniforms[t.name] = {}
	st.uniforms[t.name][name] = value

## Nazwy technik z VFS (PostProcessor::getTechniqueFiles), alfabetycznie.
func technique_names() -> Array:
	var names := {}
	for dir in _dirs():
		var d := DirAccess.open(String(dir).path_join("shaders"))
		if d != null:
			for f in d.get_files():
				if String(f).to_lower().ends_with(".omwfx"):
					names[String(f).to_lower().get_basename()] = true
	var out := names.keys()
	out.sort()
	return out

## Technika do pokazania w panelu: wczytana albo tylko sparsowana (kompilacja dopiero przy włączeniu).
func technique_for_view(name: String):
	var k := name.to_lower()
	if by_name.has(k):
		return techniques[by_name[k]]
	if not _parsed.has(k):
		var path := _find(name)
		if path.is_empty():
			return null
		var t = PostFX.parse(name, "shaders/%s.omwfx" % name, FileAccess.get_file_as_string(path))
		_apply_saved(t)
		_parsed[k] = t
	return _parsed[k]

## PostProcessorHud::toggleTechnique / moveShader: włączenie (pos – pozycja w łańcuchu) i wyłączenie techniki.
func toggle(name: String, on: bool, pos = null) -> bool:
	var id = load_technique(name)
	if id == null:
		return false
	var ok := enable(int(id), pos) if on else disable(int(id))
	if ok:
		save_chain()
	return ok

## PostProcessor::saveChain: bez technik sterowanych przez Lua (dynamic).
func save_chain() -> void:
	_saved()["chain"] = chain.filter(func(t): return not t.dynamic).map(func(t): return t.name)
	save_settings()

## PostProcessor::loadChain (start gry z włączonym post-processingiem).
func load_chain() -> void:
	for n in _saved().get("chain", []):
		var id = load_technique(String(n))
		if id != null:
			enable(int(id), null)

## PostProcessor::toggleMode: w trybie Debug wszystkie uniformy są w bloku – techniki kompilowane od nowa.
func set_debug_mode(on: bool) -> void:
	if debug_mode == on:
		return
	debug_mode = on
	for id in techniques:
		var t = techniques[id]
		if not t.valid:
			continue
		if fx != null:
			fx.free_technique(t)
		t.debug = on
		t.ubo_dirty = true
		if fx != null:
			fx.compile_technique(t)
	if fx != null:
		fx.set_chain(fx.chain)                         # setDirtyAttachments

func enabled() -> bool:
	return main.get("settings") is Dictionary and bool(main.settings.get("post_processing", false))

## Zwolnienie zasobów RenderingDevice (techniki i efekt kompozytora) przed zamknięciem serwerów renderowania.
func shutdown() -> void:
	chain = []
	if fx == null:
		return
	fx.set_chain([])
	# jak kompilacja (compile_technique) – synchronicznie, zanim serwery renderowania zostaną zamknięte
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
	var dirs := _dirs()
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
	var t = _compile_file(name, path)
	var id := _next
	_next += 1
	techniques[id] = t
	by_name[k] = id
	paths[id] = path
	mtimes[id] = FileAccess.get_modified_time(path)
	return id if t.valid else null

## Fx::Technique::compile: parsowanie pliku, tekstury, kompilacja przebiegów.
func _compile_file(name: String, path: String):
	var t = PostFX.parse(name, "shaders/%s.omwfx" % name, FileAccess.get_file_as_string(path))
	t.debug = debug_mode
	_apply_saved(t)
	if t.valid:
		for sn in t.samplers:
			var src := String(t.samplers[sn].source)
			var vpath := _vfs_path(src)
			if vpath.is_empty():
				t.error = "Failed loading texture '%s'" % src
				t.valid = false
				break
			if int(t.samplers[sn].dims) == 3:
				var vol := dds_volume(FileAccess.get_file_as_bytes(vpath))
				if vol.is_empty():
					t.error = "Failed loading 3D texture '%s' (uncompressed DDS volume expected)" % src
					t.valid = false
					break
				t.samplers[sn]["volume"] = vol
				continue
			var img := _load_image(vpath)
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
	return t

## PostProcessor::updateLiveReload (+ reloadIfRequired): przy włączonym przeładowaniu na żywo albo po
## triggerShaderReload – techniki, których plik zmienił się od ostatniej kompilacji, są kompilowane od nowa
## (nowa technika zastępuje starą w łańcuchu, gdy jest poprawna).
func update_live_reload() -> void:
	if not live_reload and not trigger_reload:
		return
	trigger_reload = false
	for id in techniques.keys():
		var path := String(paths.get(id, ""))
		if path.is_empty() or not FileAccess.file_exists(path):
			continue
		var mt := FileAccess.get_modified_time(path)
		if mt == int(mtimes.get(id, 0)):
			continue
		mtimes[id] = mt
		var old = techniques[id]
		var t = _compile_file(String(old.name), path)
		if not t.valid:
			continue
		print("Reloaded technique : ", old.file)
		techniques[id] = t
		if fx != null:
			fx.free_technique(old)
		chain = chain.map(func(x): return t if x == old else x)
		_sync_chain()

## Plik w VFS Lua (katalogi danych – późniejszy zasłania wcześniejszy, bez rozróżniania wielkości liter).
func _vfs_path(src: String) -> String:
	var rel := src.replace("\\", "/").to_lower()
	var dirs := _dirs()
	for i in range(dirs.size() - 1, -1, -1):
		var cur := String(dirs[i])
		var ok := true
		for part in rel.split("/", false):
			var d := DirAccess.open(cur)
			if d == null:
				ok = false
				break
			var found := ""
			for f in d.get_files() + d.get_directories():
				if String(f).to_lower() == part:
					found = f
					break
			if found.is_empty():
				ok = false
				break
			cur = cur.path_join(found)
		if ok and FileAccess.file_exists(cur):
			return cur
	return ""

## Wolumen DDS (osgDB dds z opcją dds_flip: warstwy odwrócone w pionie) – nieskompresowany 24/32-bitowy RGB(A)
## → {w, h, d, data RGBA8}; inny format – pusty słownik.
static func dds_volume(b: PackedByteArray) -> Dictionary:
	if b.size() < 128 or b.slice(0, 4).get_string_from_ascii() != "DDS ":
		return {}
	var h := b.decode_u32(12)
	var w := b.decode_u32(16)
	var d := maxi(1, b.decode_u32(24))
	var pf_flags := b.decode_u32(80)
	var bits := b.decode_u32(88)
	var masks := [b.decode_u32(92), b.decode_u32(96), b.decode_u32(100), b.decode_u32(104)]
	if (pf_flags & 0x4) != 0 or not bits in [24, 32]:       # DDPF_FOURCC – skompresowany
		return {}
	var bpp := bits / 8
	var need := int(w * h * d * bpp)
	if b.size() < 128 + need:
		return {}
	var shift := func(m: int) -> int:
		var sh := 0
		if m == 0:
			return -1
		while (m >> sh) & 1 == 0:
			sh += 1
		return sh
	var shifts := masks.map(func(m): return shift.call(m))
	var out := PackedByteArray()
	out.resize(int(w * h * d * 4))
	var o := 0
	for z in d:
		for y in h:
			var sy := h - 1 - y                          # dds_flip
			for x in w:
				var i := 128 + int(((z * h + sy) * w + x) * bpp)
				var px := b.decode_u32(i) if bpp == 4 else (b[i] | (b[i + 1] << 8) | (b[i + 2] << 16))
				for c in 4:
					var sh2: int = shifts[c]
					out[o + c] = ((px >> sh2) & 0xFF) if sh2 >= 0 else 255
				o += 4
	return {"w": w, "h": h, "d": d, "data": out}

func _load_image(p: String) -> Image:
	return preload("res://scripts/mw/mw_ui.gd").load_image(p)

func info(id: int) -> Dictionary:
	var t = techniques.get(id)
	if t == null:
		return {}
	return {"name": t.name, "description": t.description, "author": t.author, "version": t.version, "file": t.file}

## Łańcuch renderera: tylko poprawne techniki i tylko przy włączonym post-processingu.
func _sync_chain() -> void:
	var act: Array = chain.filter(func(t): return t.valid) if enabled() else []
	if act.is_empty() and fx == null:
		return
	if fx == null and not _ensure_fx():
		return
	if fx.chain == act:
		return
	fx.set_chain(act)                                  # reloadTechniques → setDirtyAttachments

## PostProcessor::enableTechnique: ujemna pozycja → Status_Error.
func enable(id: int, pos) -> bool:
	var t = techniques.get(id)
	if t == null or (pos != null and int(pos) < 0):
		return false
	chain.erase(t)
	var p: int = chain.size() if pos == null else mini(int(pos), chain.size())
	chain.insert(p, t)
	_sync_chain()
	return true

func disable(id: int) -> bool:
	var t = techniques.get(id)
	if t == null:
		return false
	chain.erase(t)
	_sync_chain()
	return true

func is_enabled(id: int) -> bool:
	var t = techniques.get(id)
	return t != null and chain.has(t) and t.valid

func chain_ids() -> Array:
	var out := []
	for t in chain:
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
	update_live_reload()
	if not chain.is_empty() or fx != null:
		_sync_chain()                                  # ustawienie „enabled” zmienione w grze
	if fx == null or fx.chain.is_empty():
		return
	fx.frame.merge(frame_values(dt), true)
	if fx.chain.any(func(t): return t.lights):
		var lb := lights_buffer(main.get_viewport().get_camera_3d() if main.is_inside_tree() else null)
		fx.lights_data = lb[0]
		fx.lights_count = int(lb[1])
	else:
		fx.lights_count = 0
	fx.commit()

func frame_values(dt: float) -> Dictionary:
	var f := {}
	var cam: Camera3D = main.get_viewport().get_camera_3d() if main.is_inside_tree() else null
	if cam != null:
		# widok OpenMW: świat MW (jednostki) → przestrzeń kamery w jednostkach (oś −Z do przodu, Y w górę)
		var view := omw_view(cam.get_camera_transform())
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
		var hour := float(envr.get("game_hour")) if envr.get("game_hour") != null else 0.0
		f["gameHour"] = hour
		if envr.get("wm") != null and envr.wm != null:
			var wm = envr.wm
			var wr: Dictionary = wm.result
			# RenderingManager::configureAmbient/updateAmbient (z Night Eye) i SkyManager::getSkyColor
			var ac: Color = envr.env.ambient_light_color if envr.get("env") != null and envr.env != null else Color.BLACK
			f["ambientColor"] = [ac.r, ac.g, ac.b, 1.0]
			var skc: Color = wr.get("sky", Color.BLACK)
			f["skyColor"] = [skc.r, skc.g, skc.b, skc.a]
			if bool(envr.get("interior")):
				# configureAmbient: „total nonsense but it's what Morrowind uses” – (−1, 45°, 45°), bez nocy
				var ip := Vector3(-1.0, deg_to_rad(45.0), deg_to_rad(45.0)).normalized()
				f["sunPos"] = [ip.x, ip.y, ip.z, 0.0]
				f["sunVec"] = [-ip.x, -ip.y, -ip.z, 0.0]
				f["sunVis"] = 1.0                             # setSunColour(diffuse, diffuse, 1)
			else:
				# setSunDirection: sunPos = położenie tarczy (z = 400 − |x|), w nocy z × −1; sunVec = −położenie światła
				var pos: Vector3 = wm.sun_disc_direction_mw(hour)
				if wm.is_night(hour):
					pos.z = -pos.z
				f["sunPos"] = [pos.x, pos.y, pos.z, 0.0]
				var light: Vector3 = wm.sun_disc_direction_mw(hour) if bool(envr.get("match_sunlight_to_sun")) else wm.sun_direction_mw(hour)
				f["sunVec"] = [-light.x, -light.y, -light.z, 0.0]
				f["sunVis"] = wm.sun_visibility(float(wr.get("glare", 0.0)), hour)   # mGlareView × glareFade
			# configureFog: getCurrentWeatherScriptId / getNextWeatherScriptId / getWeatherTransition / getWindSpeed
			f["weatherID"] = int(wm.current)
			f["nextWeatherID"] = int(wm.next_w) if wm.next_w >= 0 else -1
			f["weatherTransition"] = 1.0 - float(wm.transition) if float(wm.transition) > 0.0 else 0.0
			f["windSpeed"] = float(wm.wind_speed)
	# setSkyEnabled → setIsInterior(!enabled): wnętrze „behave like exterior” ma niebo (isInterior = false)
	var envr2 = main.get("envr")
	f["isInterior"] = bool(envr2.interior) if envr2 != null else String(main.get("interior")) != ""
	f["isUnderwater"] = main.player != null and bool(main.player.get("underwater")) if main.player != null and main.player.get("underwater") != null else false
	f["waterHeight"] = float(main.player.water_level) * MWCoords.UNITS_PER_METER if main.player != null and main.player.get("water_level") != null and float(main.player.water_level) > -1e20 else 0.0
	var lrt = main.lua_host.runtime if main.get("lua_host") != null else null
	f["simulationTime"] = float(lrt.get_simulation_time()) if lrt != null and lrt.has_method("get_simulation_time") else Time.get_ticks_msec() / 1000.0
	f["deltaSimulationTime"] = dt
	f["frameNumber"] = Engine.get_frames_drawn()
	# RenderingManager::setWaterEnabled: komórka z wodą
	f["isWaterEnabled"] = main.player != null and main.player.get("water_level") != null and float(main.player.water_level) > -1e20
	return f

## Macierz widoku OpenMW z transformacji kamery Godota: S(jednostki) · widok Godota · (MW → Godot).
static func omw_view(cam_xf: Transform3D) -> Transform3D:
	var u := MWCoords.UNITS_PER_METER
	var mw2g := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)).scaled(Vector3.ONE / u), Vector3.ZERO)
	var s := Transform3D(Basis().scaled(Vector3.ONE * u), Vector3.ZERO)
	return s * cam_xf.affine_inverse() * mw2g

## SceneUtil::PPLightBuffer (pass_lights): światła punktowe sceny posortowane jak LightManager (odległość środka
## minus promień), bez ujemnych i poza bryłą widzenia (promień × 2), najwyżej 39 – pozycja w świecie MW, kolor,
## tłumienie (stałe, liniowe, kwadratowe) i promień.
func lights_buffer(cam: Camera3D) -> Array:
	var data := PackedFloat32Array()
	var list := []
	if cam == null or not main.is_inside_tree():
		return [data, 0]
	var cp := cam.global_position
	var planes := cam.get_frustum()
	for ol in main.get_tree().get_nodes_in_group("mw_point_lights"):
		if not (ol is OmniLight3D) or not (ol as OmniLight3D).is_visible_in_tree():
			continue
		var col: Color = ol.get_meta("mw_color", (ol as OmniLight3D).light_color)
		var fl := float(ol.get_meta("mw_flicker", 1.0))
		if col.r * fl < 0.0:
			continue
		var r_u := float(ol.get_meta("mw_radius_lit", (ol as OmniLight3D).omni_range * MWCoords.UNITS_PER_METER))
		var r_m := r_u / MWCoords.UNITS_PER_METER
		var gp: Vector3 = (ol as Node3D).global_position
		var culled := false
		for pl in planes:
			if (pl as Plane).distance_to(gp) > r_m * 2.0:
				culled = true
				break
		if culled:
			continue
		list.append([gp.distance_squared_to(cp) - r_m * r_m, ol, col * fl, r_u])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0
	for e in list:
		if n >= MAX_LIGHTS - 1:
			break
		var mp := MWCoords.godot_to_mw((e[1] as Node3D).global_position)
		var att: Vector3 = (e[1] as Node).get_meta("mw_attenuation", Vector3(1, 0, 0))
		var c: Color = e[2]
		data.append_array([mp.x, mp.y, mp.z, 1.0, c.r, c.g, c.b, 1.0, att.x, att.y, att.z, float(e[3])])
		n += 1
	return [data, n]

const MAX_LIGHTS := 40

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
