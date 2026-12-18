extends SceneTree
## Broń i czary w pierwszej osobie (etap 10, MCP fpcmp.py; odpowiednik lua/scripts/rlf_fp): te same scenariusze
## co w OpenMW – dobycie broni (stance), zamach do „<typ> max attack”, puszczenie (klucz „hit”/„release”),
## schowanie; czar: gotowość, rzut (klucz „<zasięg> release”), lot pocisku. Zrzut okna na kluczu tekstowym z listy
## sc.shots ({id, key, delay}) przy zatrzymanym czasie (Engine.time_scale = 0, jak setSimulationTimeScale(0)
## w OpenMW). Wiersze MWGODOT_FP KEY/STATE: grupa, czas animacji, położenie dłoni względem kamery, broń widoczna.
## Uruchamiane z oknem (render), bez fokusu:
## godot --path godot -s res://tools/fp_compare.gd -- --data=DANE --settings=S.json --request=fp_request.json
##     --out=KATALOG --no-focus=1

var main
var R: Dictionary
var sc: Dictionary = {}
var step := ""
var t := 0.0
var step_t := 0.0
var taken := {}
var pending := []
var shot_queue := []
var log_rows := []
var keys := []
var _wrapped = null
var _log_acc := 0.0
var _last_sig := ""

func _init() -> void:
	_run.call_deferred()

func _arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
	return d

func _p(kind: String, row: Dictionary) -> void:
	print("MWGODOT_FP ", kind, " ", JSON.stringify(row))
	if kind == "KEY":
		keys.append(row)
	else:
		log_rows.append(row)

func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await process_frame

func _state(ev: String) -> Dictionary:
	var wa = main.weapon_anim
	var row := {"ev": ev, "sc": String(sc.get("id", "")), "t": snappedf(t, 0.001), "step": step,
		"drawn": main.weapon_drawn, "magic": main.magic_ready}
	if wa != null:
		row.merge({"state": wa.state, "group": wa.group, "attack": wa.attack_type,
			"time": snappedf(wa.la.current_time(wa.group), 0.001) if wa.group != "" else -1.0})
	var b = main.player_body
	if b != null:
		row["rebuilds"] = b.rebuilds
		row["want"] = main.player_weapon_type()
		row["wtype"] = wa.weapon_type if wa != null else -99
		row["ap_ok"] = wa != null and wa.la.ap == b.active_player()
		row["ammo"] = b.active_model().find_children("MWAmmo", "Node3D", true, false).size() if b.active_model() != null else -1                  # przebudowy postaci (np. zmiana ekwipunku) – przerywają animacje
	if b != null and b.fp_model != null:
		var am = b.active_model()
		row["view"] = "fp" if am == b.fp_model else "3rd"
		var wf = am.find_child("MWWeapon", true, false) if am != null else null
		row["weapon"] = "none" if wf == null else ("shown" if wf.is_visible_in_tree() else "hidden")
		var cam1 := main.player.get_node_or_null("Camera3D") as Camera3D
		if cam1 != null:                                   # diagnostyka efektów rzucania (Animation::addEffect – mInsert)
			var rel := MWCoords.godot_to_mw(cam1.global_position) - MWCoords.godot_to_mw(main.player.global_position)
			row["cam_rel"] = [snappedf(rel.x, 0.01), snappedf(rel.y, 0.01), snappedf(rel.z, 0.01)]   # jak RLF_FP cam_rel
			row["fov"] = snappedf(deg_to_rad(cam1.fov), 0.0001)
			# nachylenie: kamera, szyja 1st (RotateController) i współczynnik celowania (mAimingFactor)
			row["cam_rx"] = snappedf(cam1.rotation.x, 0.0001)
			var pw := MWCoords.godot_to_mw(main.player.global_position)
			row["pos"] = [snappedf(pw.x, 0.1), snappedf(pw.y, 0.1), snappedf(pw.z, 0.1)]
			var pbd = main.player_body
			if pbd != null and pbd.get("_neck") != null:
				row["neck"] = snappedf(float(pbd._neck.pitch), 0.0001)
				row["aim"] = snappedf(float(pbd._aim), 0.01)
				# materiały modelu 1. osoby: ściśnięcie głębi i FOV (DepthClear OpenMW) – [siatka, fp_clip, fp_fov, przebieg]
				if pbd.get("fp_model") != null and is_instance_valid(pbd.fp_model):
					var fm := []
					for g in (pbd.fp_model as Node).find_children("*", "GeometryInstance3D", true, false):
						if not (g as GeometryInstance3D).visible or fm.size() >= 12:
							continue
						var mm: Material = (g as GeometryInstance3D).material_override
						if mm == null and g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
							mm = (g as MeshInstance3D).get_active_material(0)
						var clip = null
						var fv = null
						if mm is ShaderMaterial:
							clip = (mm as ShaderMaterial).get_shader_parameter("fp_clip")
							fv = (mm as ShaderMaterial).get_shader_parameter("fp_fov")
						elif mm is BaseMaterial3D:
							clip = (mm as BaseMaterial3D).z_clip_scale if (mm as BaseMaterial3D).use_z_clip_scale else 1.0
							fv = (mm as BaseMaterial3D).fov_override if (mm as BaseMaterial3D).use_fov_override else 0.0
						fm.append([String(g.name).left(24), clip, fv, String(mm.get_meta("mw_lit_alpha", "")) if mm != null else "-"])
					row["fp_mats"] = fm
			var inv := cam1.global_transform.affine_inverse()
			var o: Vector3 = inv * main.player.global_position * MWCoords.UNITS_PER_METER
			row["origin_cam"] = [snappedf(o.x, 0.1), snappedf(o.y, 0.1), snappedf(o.z, 0.1)]
			var fxl := []
			for fx in main.player.find_children("MWVfx*", "Node3D", true, false):
				var fp: Vector3 = inv * (fx as Node3D).global_position * MWCoords.UNITS_PER_METER
				var parts := []
				for cp in (fx as Node).find_children("*", "CPUParticles3D", true, false):
					var c3 := cp as CPUParticles3D
					var pp: Vector3 = inv * c3.global_position * MWCoords.UNITS_PER_METER
					var qm = (c3.mesh as PrimitiveMesh).material if c3.mesh is PrimitiveMesh else null
					var tx = (qm as BaseMaterial3D).albedo_texture if qm is BaseMaterial3D else null
					parts.append([String(c3.name), snappedf(pp.x, 1), snappedf(pp.y, 1), snappedf(pp.z, 1), c3.local_coords, c3.emitting,
						(tx.resource_path if tx.resource_path != "" else ("img%dx%d" % [tx.get_width(), tx.get_height()])) if tx != null else "",
						c3.has_meta("mw_override_fx")])
				var meshes := []
				for mi in (fx as Node).find_children("*", "MeshInstance3D", true, false):
					var m3 := mi as MeshInstance3D
					var mp: Vector3 = inv * m3.global_position * MWCoords.UNITS_PER_METER
					meshes.append([String(m3.name), snappedf(m3.global_basis.get_scale().x, 0.01), m3.is_visible_in_tree(),
						snappedf(mp.x, 1), snappedf(mp.y, 1), snappedf(mp.z, 1)])
				fxl.append({"parent": String((fx as Node).get_parent().name), "cam": [snappedf(fp.x, 0.1), snappedf(fp.y, 0.1), snappedf(fp.z, 0.1)],
					"time": snappedf(float((fx as Node).get("time")), 0.001), "parts": parts.slice(0, 4), "meshes": meshes.slice(0, 8)})
			if not fxl.is_empty():
				row["vfx"] = fxl.slice(0, 4)
		var amn = am.find_children("MWAmmo", "Node3D", true, false) if am != null else []
		var cam0 := main.player.get_node_or_null("Camera3D") as Camera3D
		if not amn.is_empty() and cam0 != null:            # diagnostyka amunicji na cięciwie (attachArrow)
			var an := amn[0] as Node3D
			var meshes := an.find_children("*", "GeometryInstance3D", true, false)
			var lp := cam0.global_transform.affine_inverse() * an.global_position * MWCoords.UNITS_PER_METER
			row["ammo_info"] = {"parent": String(an.get_parent().name), "vis": an.is_visible_in_tree(),
				"meshes": meshes.size(), "cam_local": [snappedf(lp.x, 0.1), snappedf(lp.y, 0.1), snappedf(lp.z, 0.1)],
				"scale": snappedf(an.global_basis.get_scale().x, 0.001),
				"layers": (meshes[0] as GeometryInstance3D).layers if not meshes.is_empty() else -1,
				"aabb": str((meshes[0] as VisualInstance3D).get_aabb().size * MWCoords.UNITS_PER_METER) if not meshes.is_empty() else ""}
		var sk := b.fp_model.get_node_or_null("Skeleton") as Skeleton3D
		var cam := main.player.get_node_or_null("Camera3D") as Camera3D
		if sk != null and cam != null:
			for bn in ["Bip01 R Hand", "Bip01 L Hand"]:
				var bi := sk.find_bone(bn)
				if bi >= 0:
					var hc: Vector3 = cam.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(bi).origin)
					row[bn.substr(6).replace(" ", "_")] = [snappedf(hc.x * MWCoords.UNITS_PER_METER, 0.1),
						snappedf(hc.y * MWCoords.UNITS_PER_METER, 0.1), snappedf(hc.z * MWCoords.UNITS_PER_METER, 0.1)]
					# po obrocie szyi (modyfikator szkieletu – poza nim Godot przywraca pozę z animacji)
					var nk = b.get("_neck")
					if nk != null and (nk.tracked as Dictionary).has(bn):
						var hm: Vector3 = cam.global_transform.affine_inverse() * (sk.global_transform * (nk.tracked[bn] as Vector3))
						row[bn.substr(6).replace(" ", "_") + "_neck"] = [snappedf(hm.x * MWCoords.UNITS_PER_METER, 0.1),
							snappedf(hm.y * MWCoords.UNITS_PER_METER, 0.1), snappedf(hm.z * MWCoords.UNITS_PER_METER, 0.1)]
	return row

func _set_step(s: String) -> void:
	step = s
	step_t = 0.0
	_p("STATE", _state("step"))

func _shoot(id: String) -> void:
	if taken.get(id, false) == true:
		return
	taken[id] = true
	Engine.time_scale = 0.0                       # klatka klucza: animacje i pociski stoją do zrzutu
	_p("STATE", _state("shot:" + id))
	if bool(R.get("markers", false)):
		_markers()
	shot_queue.append(String(sc.id) + "-" + id)

## Diagnostyka (request „markers”: true): znaczniki bez testu głębi – zielony w punkcie przypięcia efektu
## (BoneAttachment Vfx_*), czerwony w emiterze cząsteczek – położenie efektu względem dłoni na zrzucie.
func _markers() -> void:
	for m in root.find_children("MWFpMarker*", "", true, false):
		m.queue_free()
	for fx in main.player.find_children("MWVfx*", "Node3D", true, false):
		var par := (fx as Node).get_parent() as Node3D
		if par == null or not String(par.name).begins_with("Vfx_"):
			continue
		_marker(par.global_position, Color(0, 1, 0))
		for cp in (fx as Node).find_children("*", "CPUParticles3D", true, false):
			_marker((cp as Node3D).global_position, Color(1, 0, 0))

func _marker(at: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "MWFpMarker"
	var sm := SphereMesh.new()
	sm.radius = 0.008
	sm.height = 0.016
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.albedo_color = c
	m.render_priority = 127
	sm.material = m
	mi.mesh = sm
	root.add_child(mi)
	mi.global_position = at

func _on_key(g: String, key: String, tm: float) -> void:
	if sc.is_empty():
		return
	var k := key.to_lower()
	_p("KEY", {"sc": sc.id, "t": snappedf(t, 0.001), "group": g, "key": k, "time": snappedf(tm, 0.001)})
	for s in sc.get("shots", []):
		if not taken.has(s.id) and k == String(s.key).to_lower():
			if float(s.get("delay", 0.0)) > 0.0:
				pending.append({"id": s.id, "at": t + float(s.delay)})
				taken[s.id] = "pending"
			else:
				_shoot(s.id)
	if step == "draw" and k == "equip stop":
		_set_step("ready")
	elif step == "windup" and k.ends_with("max attack"):
		_set_step("hold")
	elif step == "windup" and sc.get("kind") == "spell" and k.ends_with("release"):
		_set_step("after")
	elif step == "holster" and k == "unequip stop":
		_set_step("end")

func _hook_keys() -> void:
	var wa = main.weapon_anim
	if wa == null:
		return
	if _wrapped != null and wa.la.text_key_listener == _wrapped:
		return
	var orig: Callable = wa.la.text_key_listener
	_wrapped = func(g: String, key: String, tm: float):
		orig.call(g, key, tm)
		_on_key(g, key, tm)
	wa.la.text_key_listener = _wrapped

func _begin(s: Dictionary) -> void:
	sc = s
	t = 0.0
	taken = {}
	pending = []
	main.weapon_drawn = false
	main.magic_ready = false
	main._attack_hold = -1.0
	if main.player_camera() != null and not main.player_camera().is_first_person():
		main.player_camera().toggle_view_mode()
	if s.get("kind") == "spell":
		var st: Dictionary = main.player_stats()
		var known: Array = st.get("spells", [])
		if not String(s.spell).to_lower() in known:
			known.append(String(s.spell).to_lower())
			st["spells"] = known
		main.select_magic("spell", String(s.spell))
	else:
		# sc.shield: tarcza w lewej ręce (scenariusz bloku)
		for id in [s.get("weapon", ""), s.get("ammo", ""), s.get("shield", "")]:
			if String(id) != "":
				main.console.execute('player->additem "%s" %d' % [id, int(s.get("ammo_count", 50)) if id == s.get("ammo", "") else 1])
				main.console.execute('player->equip "%s"' % id)
	_set_step("equip")

func _tick(dt: float) -> void:
	_hook_keys()
	if main.player_camera() != null:
		main.player_camera().note_input()
	var cam := main.player.get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		cam.rotation.x = -float(R.get("pitch", 0.0))
	# sc.move: ruch do przodu od gotowości (jak controls.movement = 1 w skrypcie OpenMW) – A_AutoMove gracza
	if main.player.get("controller") != null:
		main.player.controller.auto_move = bool(sc.get("move", false)) and step not in ["equip", "draw"]
	var me: Dictionary = main.combat.player_fighter()
	if sc.get("kind") == "spell":
		main.magic.set_magicka(me, main.magic.max_magicka(me))
	t += dt
	step_t += dt
	if main.player_body != null:
		var sig: String = main.player_body.signature()
		if sig != _last_sig:
			_p("STATE", {"ev": "signature", "sc": sc.get("id", ""), "t": snappedf(t, 0.001), "sig": sig})
			_last_sig = sig
	for i in range(pending.size() - 1, -1, -1):
		if t >= float(pending[i].at):
			var id: String = pending[i].id
			pending.remove_at(i)
			taken.erase(id)
			_shoot(id)
			return
	_log_acc += dt
	if _log_acc >= 0.1:
		_log_acc = 0.0
		_p("STATE", _state("s"))
	var spell: bool = sc.get("kind") == "spell"
	match step:
		"equip":
			if step_t > 0.5:
				if spell:
					main.magic_ready = true
				else:
					main.weapon_drawn = true
				_set_step("draw")
		"draw":
			if step_t > 6.0:
				_p("STATE", _state("warn:brak equip stop"))
				_set_step("ready")
		"ready":
			if step_t > 0.6:
				if sc.get("attack", true) == false:
					_set_step("wait")
				elif spell:
					main.weapon_anim.on_cast = func(): main.player_cast(0, true)    # rzut bez porażki, jak 100 % w OpenMW
					if not main._player_cast_animated():
						main.player_cast()
					_set_step("windup")
				else:
					main._attack_hold = 0.0
					_set_step("windup")
		"windup":
			if step_t > 8.0:
				_p("STATE", _state("warn:brak max attack / release"))
				main._attack_hold = -1.0
				_set_step("after")
		"hold":
			if step_t > float(sc.get("hold", 0.3)):
				main._attack_hold = -1.0
				_set_step("after")
		"after", "wait":
			# sc.block: udany blok po 0,2 s gotowości (CreatureStats::setBlock → refreshHitRecoilAnims – grupa
			# „shield” od „block start” do „block stop”), jak skrypt OpenMW (playBlended z tymi samymi priorytetami)
			if step == "wait" and bool(sc.get("block", false)) and not bool(sc.get("_blocked", false)) and step_t > 0.2:
				sc["_blocked"] = true
				main.player_stats()["block"] = true
			if step_t > (float(sc.get("after", 2.5)) if step == "after" else (2.5 if bool(sc.get("block", false)) else 1.5)):
				main.weapon_drawn = false
				main.magic_ready = false
				_set_step("holster")
		"holster":
			if step_t > 6.0:
				_p("STATE", _state("warn:brak unequip stop"))
				_set_step("end")
		"end":
			if step_t > 0.5 and pending.is_empty():
				sc = {}

func _capture(dir: String, id: String) -> void:
	# rozmiar okna jak żądany (menedżer okien potrafi go zmienić w trakcie): przywrócenie i do 30 klatek oczekiwania
	# przy zatrzymanym czasie gry
	var want: Vector2i = main.get("_want_window") if main.get("_want_window") != null else Vector2i.ZERO
	var tries := 0
	while want != Vector2i.ZERO and Vector2i(root.get_viewport().get_visible_rect().size) != want and tries < 30:
		if tries % 5 == 0:
			main._window_checks = maxi(int(main._window_checks), 1)
			main._check_window_size()
		tries += 1
		await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("shot-%s.png" % id))
	print("MWGODOT_FP READY ", id)
	# klatka po zrzucie jeszcze przy zatrzymanym czasie: jej delta obejmuje czas odczytu obrazu i zapisu PNG
	# (inaczej animacje skoczyłyby o ten czas do przodu – pomiar fazy po zrzucie byłby zawyżony)
	await process_frame
	await process_frame
	Engine.time_scale = 1.0

func _run() -> void:
	R = JSON.parse_string(FileAccess.get_file_as_string(_arg("request")))
	var out_dir := _arg("out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	# [Game] smooth animation transitions jak profil odniesienia OpenMW: z ustawień portu wyliczonych z profilu
	# (fpcmp.py → profiles.port_render_settings); starszy serwer MCP bez tego klucza – wartość profilu
	# openmw-ref (true); żądanie może to zmienić jawnie
	var ps_smooth = main.settings.get("smooth_animation_transitions") if main.get("settings") is Dictionary else null
	var smooth := bool(R.get("smooth_animation_transitions", ps_smooth if ps_smooth != null else true))
	if main.get("settings") is Dictionary:
		main.settings["smooth_animation_transitions"] = smooth
	preload("res://scripts/mw/mw_anim_layers.gd").smooth_transitions = smooth
	for i in 1500:
		await process_frame
		if main.game_state == "running" and main.loaded.size() > 0 and i > 90:
			break
	main.travel_to_cell(String(R.get("cell", "")), Vector3(R.pos[0], R.pos[1], R.pos[2]), rad_to_deg(float(R.get("yaw", 0.0))))
	for i in 600:
		await process_frame
		if main.game_state == "running" and main._place_on_ground_frames <= 0 and i > 20:
			break
	main.envr.time_running = false
	main.envr.game_hour = float(R.get("hour", 12.0))
	main.envr.apply()
	if R.has("weather"):
		main.envr.forced_weather = main.envr.wm.canon(String(R.weather).to_lower())
		main.envr.pick_weather()
	if main.hud:
		main.hud.visible = false
	if main.mw_hud != null:
		main.mw_hud.set_hud_visible(false)
	var cam := main.player.get_node_or_null("Camera3D") as Camera3D
	if cam != null and R.has("fov"):
		cam.fov = float(R.fov)
	await _wait(float(R.get("settle", 3.0)))
	for s in R.scenarios:
		_p("STATE", {"ev": "scenario", "sc": s.id})
		_begin(s)
		var t0 := Time.get_ticks_msec()
		var last := Time.get_ticks_usec()
		while not sc.is_empty():
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1e6 * Engine.time_scale
			last = now
			if not shot_queue.is_empty():
				await _capture(out_dir, shot_queue.pop_front())
				last = Time.get_ticks_usec()
				continue
			_tick(dt)
			if Time.get_ticks_msec() - t0 > int(float(s.get("timeout", 40.0)) * 1000.0):
				_p("STATE", _state("warn:timeout"))
				main._attack_hold = -1.0
				main.weapon_drawn = false
				main.magic_ready = false
				sc = {}
		_p("STATE", {"ev": "end", "sc": s.id})
		await _wait(1.5)
	var f := FileAccess.open(out_dir.path_join("fp_godot.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"keys": keys, "states": log_rows}, " "))
	f.close()
	quit(0)
