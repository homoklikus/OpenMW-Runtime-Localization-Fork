extends Node
## Diagnostyka kamery trzeciej osoby na sprzęcie użytkownika (--camera-diag): po wczytaniu sekwencja jak gracz –
## TogglePOV krótko (trzecia osoba), oddalenie kółkiem, podgląd z obrotem, ruch do przodu, powrót do pierwszej osoby;
## z --diag-death na końcu śmierć gracza (kamera śmierci, grupa animacji, czas do askLoadRecent). Wiersze
## `MWGODOT_CAMDIAG` – tylko tryby, liczby i nazwy grup animacji (bez tekstów i zasobów gry). --diag-seconds=N – koniec.

var main
var death := false
var water := false                       # --water-diag: wysokości terenu wokół gracza względem poziomu wody
var flicker := false                     # --water-flicker: gdzie woda przechodzi test głębokości (woda jednolita)
var weapon := false                      # --weapon-diag: dobycie, zamach, puszczenie, trafienie, schowanie (animacje broni)
var weapon_equip := ""                   # --diag-equip=ID: przed dobyciem „player->Equip ID” (konsola)
var weapon_fp := false                   # --diag-fp: animacje broni w pierwszej osobie (ręce 1st)
var spell := ""                          # --spell-diag=ID: gotowa magia, rzut czaru (efekty rzucania, pocisk, wybuch)
var _s_shot := false
var _w_hits := []
var _busy := false
var _cam_log := []
var seconds := 0.0
var _t := 0.0
var _start := -1.0
var _step := 0
var _tick := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log({"ev": "start", "death": death})

func _log(row: Dictionary) -> void:
	row["t"] = snappedf(_t, 0.01)
	print("MWGODOT_CAMDIAG ", JSON.stringify(row))

func _state(ev: String) -> Dictionary:
	var pc = main.player_camera()
	var b = main.player_body
	var ap: AnimationPlayer = b.player() if b != null else null
	var groups := {"death": 0, "walk": 0, "run": 0, "sneak": 0, "swim": 0, "jump": 0, "total": 0}
	if ap != null:
		for n in ap.get_animation_list():
			var s := String(n)
			groups.total += 1
			for k in ["death", "walk", "run", "sneak", "swim", "jump"]:
				if s.begins_with(k):
					groups[k] += 1
	return {"ev": ev, "mode": pc.mode, "primary": pc.primary, "queued": pc.queued, "base": pc.base_distance,
		"dist": snappedf(pc.camera_distance, 0.1), "view_current": pc.view.current, "eye_current": pc.eye.current,
		"body": b != null and b.model != null, "shown": b != null and b.shown, "anim": b.current if b != null else "", "rebuilds": b.rebuilds if b != null else 0,
		"changes": b.changes if b != null else 0, "last": b.last_changes if b != null else [],
		"pos": ap.current_animation_position if ap != null else 0.0, "speed": ap.speed_scale if ap != null else 0.0,
		"floor": main.player.is_on_floor(),
		"groups": groups, "crosshair": main.mw_hud.crosshair.visible if main.mw_hud != null else null,
		"listener": pc.listener.is_current(), "fps": Engine.get_frames_per_second(), "state": main.game_state}

func _process(dt: float) -> void:
	_t += dt
	if seconds > 0.0 and _t >= seconds:
		_log({"ev": "quit"})
		get_tree().quit()
		return
	if main.player == null or main.game_state != "running" and _step < 9 or main.is_revealing() \
			or (main.loading != null and main.loading.visible):
		return
	if _start < 0.0:
		_start = _t
		_log(_state("loaded"))
		if water:
			_water_report()
	if weapon:
		_weapon_step(dt)
		return
	if not spell.is_empty():
		_spell_step(dt)
		return
	if flicker:
		main.player_camera().note_input()   # bez trybu vanity podczas pomiaru
		if not _busy and _t - _start > 4.0:
			_busy = true
			_flicker_run()
		return
	var e := _t - _start
	_tick += dt
	if _tick >= (0.2 if _step == 7 else 1.0):
		_tick = 0.0
		_log(_state("tick"))
	var pc = main.player_camera()
	match _step:
		0:
			if e > 2.0:
				Input.action_press("toggle_pov")
				_step = 1
		1:
			if e > 2.1:
				Input.action_release("toggle_pov")
				_step = 2
		2:
			if e > 3.0:
				_log(_state("after_tap"))
				for i in 5:
					pc.add_zoom(-1.0)
				_step = 3
		3:
			if e > 4.0:
				_log(_state("after_zoom_out"))
				Input.action_press("toggle_pov")
				_step = 4
		4:
			if e > 4.5:
				main.player.controller.look(0.8, 0.0)
				_log(_state("preview"))
				_step = 5
		5:
			if e > 5.0:
				Input.action_release("toggle_pov")
				_step = 6
		6:
			if e > 6.5:
				_log(_state("after_preview"))
				Input.action_press("move_forward")
				Input.action_press("run")
				_step = 7
		7:
			if e > 10.0:
				_log(_state("walking"))
				Input.action_release("move_forward")
				Input.action_release("run")
				_step = 8
		8:
			if e > 11.0:
				if death:
					main._player_died()
					var b = main.player_body
					var ap: AnimationPlayer = b.player()
					_log({"ev": "death", "group": b.death_group, "len": ap.get_animation(b.death_group).length if ap != null and ap.has_animation(b.death_group) else 0.0, "mode": pc.mode})
				else:
					pc.zoom(-10.0)
					for i in 100:
						pc.zoom(10.0)
					_log(_state("zoomed_to_first"))
				_step = 9
		9:
			if e > 14.0:
				_log(_state("end"))
				_step = 10

## Teren wokół gracza (promień 50 m, co 0,5 m – promienie w dół) względem poziomu wody komórki: ile punktów leży
## blisko płaszczyzny wody (ryzyko migotania głębi), ile bez terenu (dziury – widać płaszczyznę wody).
func _water_report() -> void:
	var pl: CharacterBody3D = main.player
	var wl := float(pl.get("water_level"))
	var space := pl.get_world_3d().direct_space_state
	var c := pl.global_position
	var hist := {"lt_1cm": 0, "lt_5cm": 0, "lt_20cm": 0, "below": 0, "above": 0, "miss": 0, "n": 0}
	var mn := INF
	var mx := -INF
	var near_pts := []
	var x := -50.0
	while x <= 50.0:
		var z := -50.0
		while z <= 50.0:
			var from := c + Vector3(x, 60.0, z)
			var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 200.0, 0))
			q.exclude = [pl.get_rid()]
			var hit := space.intersect_ray(q)
			hist.n += 1
			if hit.is_empty():
				hist.miss += 1
			else:
				var col: Object = hit.collider
				var is_terrain: bool = col is Node and String((col as Node).get_parent().name).begins_with("Terrain")
				if not is_terrain:
					# pod obiektem – drugi promień tylko po teren nie jest potrzebny do statystyki: pomiń
					pass
				else:
					var h: float = (hit.position as Vector3).y
					mn = minf(mn, h)
					mx = maxf(mx, h)
					var d := absf(h - wl)
					if d < 0.01:
						hist.lt_1cm += 1
					if d < 0.05:
						hist.lt_5cm += 1
						if near_pts.size() < 12:
							near_pts.append([snappedf(x, 0.5), snappedf(z, 0.5), snappedf(h - wl, 0.001)])
					if d < 0.2:
						hist.lt_20cm += 1
					if h < wl:
						hist.below += 1
					else:
						hist.above += 1
			z += 0.5
		x += 0.5
	var cam: Camera3D = main.view_camera()
	_log({"ev": "water", "water_level": wl, "player_y": snappedf(c.y, 0.01), "terrain_min": snappedf(mn, 0.01),
		"terrain_max": snappedf(mx, 0.01), "hist": hist, "near_pts": near_pts, "near": cam.near, "far": cam.far,
		"interior": main.get("interior"), "waters": _water_planes()})

func _water_planes() -> Array:
	var out := []
	for w in main.get_tree().root.find_children("Water", "MeshInstance3D", true, false):
		if w.has_meta("mw_water") and (w as Node3D).is_visible_in_tree():
			var mi := w as MeshInstance3D
			out.append([snappedf(mi.global_position.x, 0.1), snappedf(mi.global_position.y, 0.001), snappedf(mi.global_position.z, 0.1),
				(mi.mesh as PlaneMesh).size.x if mi.mesh is PlaneMesh else 0.0])
	return out

## Woda jednolita (debug_solid): liczba pikseli wody i pikseli zmieniających stan przy przesunięciach kamery o 1 cm –
## migotanie z testu głębokości / sortowania, niezależne od przezroczystości fresnela.
func _solid_mask() -> PackedByteArray:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	var m := PackedByteArray()
	m.resize(480 * 270)
	for y in 270:
		for x in 480:
			var c := img.get_pixel(x, y)
			m[y * 480 + x] = 1 if c.r > 0.8 and c.g < 0.25 and c.b > 0.8 else 0
	return m

func _flicker_dir(yaw: float, pitch: float, near: float, step := 0.01) -> Dictionary:
	var pl: CharacterBody3D = main.player
	var p0 := pl.global_position
	pl.rotation.y = yaw
	var eye := pl.get_node("Camera3D") as Camera3D
	eye.rotation.x = pitch
	var n0 := eye.near
	eye.near = near
	var masks := []
	_cam_log = []
	for j in 4:
		pl.global_position = p0 + Vector3(step * j, 0, step * 0.7 * j)
		pl.velocity = Vector3.ZERO
		for f in 8:                       # stan ustalony po przesunięciu (bez stanów przejściowych)
			await get_tree().process_frame
		masks.append(await _solid_mask())
		_cam_log.append([snappedf(main.view_camera().global_position.y, 0.0001), snappedf(pl.global_position.y, 0.0001)])
	pl.global_position = p0
	eye.near = n0
	var area := 0
	var tog := 0
	var bb := Rect2i()
	for k in masks[0].size():
		area += int(masks[0][k])
		for j in 3:
			if masks[j][k] != masks[j + 1][k]:
				tog += 1
				var pt := Vector2i(k % 480, k / 480)
				bb = Rect2i(pt, Vector2i.ONE) if bb.size == Vector2i.ZERO else bb.expand(pt)
				break
	var counts := []
	for mm in masks:
		var c := 0
		for v in mm:
			c += int(v)
		counts.append(c)
	return {"ev": "flicker", "yaw": snappedf(yaw, 0.01), "pitch": pitch, "near": near, "water_px": area, "toggling_px": tog,
		"counts": counts, "cam_y": _cam_log,
		"bbox": [bb.position.x, bb.position.y, bb.size.x, bb.size.y]}

func _gc_visible(on: bool) -> int:
	var gc := get_tree().root.find_children("*", "MultiMeshInstance3D", true, false)
	for g in gc:
		g.visible = on
	return gc.size()

func _shot() -> Image:
	for f in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	return img

func _flicker_run() -> void:
	# głębokość wody w kałuży wg shadera (bufor głębokości) i współczynnik „chwiejnego brzegu” – liczby, bez obrazów
	var Env = load("res://scripts/mw/mw_environment.gd")
	var mat: ShaderMaterial = Env._water_material()
	var pl: CharacterBody3D = main.player
	pl.set("fly", true)
	var eye := pl.get_node("Camera3D") as Camera3D
	_gc_visible(false)
	for view in [[2.24, -0.15], [1.71, -0.15], [1.71, -0.45], [3.81, -0.3]]:
		pl.rotation.y = float(view[0])
		eye.rotation.x = float(view[1])
		mat.set_shader_parameter("debug_depth", true)
		for f in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(480, 270, Image.INTERPOLATE_NEAREST)
		mat.set_shader_parameter("debug_depth", false)
		var n := 0
		var depths := []
		var shore_on := 0
		for y in range(0, 270, 2):
			for x in range(0, 480, 2):
				var c := img.get_pixel(x, y)
				if c.b > 0.97 and c.r < 0.999:      # piksel wody (B = 1); niebo/ląd mają inne kolory
					var lin := Color(c.r, c.g, c.b).srgb_to_linear()
					depths.append(lin.r * 64.0)
					if lin.g > 0.5:
						shore_on += 1
					n += 1
		depths.sort()
		var med: float = depths[depths.size() / 2] if not depths.is_empty() else -1.0
		var p10: float = depths[depths.size() / 10] if not depths.is_empty() else -1.0
		var p90: float = depths[depths.size() * 9 / 10] if not depths.is_empty() else -1.0
		_log({"ev": "water_depth", "yaw": view[0], "pitch": view[1], "px": n, "depth_units_p10": snappedf(p10, 0.01),
			"median": snappedf(med, 0.01), "p90": snappedf(p90, 0.01), "water_shown_frac": snappedf(float(shore_on) / maxf(n, 1), 0.001)})
	_gc_visible(true)
	_log({"ev": "flicker_done"})
	get_tree().quit()

func _waters() -> Array:
	return get_tree().root.find_children("Water", "MeshInstance3D", true, false).filter(func(w): return w.has_meta("mw_water"))


# --- animacje broni (--weapon-diag) ---------------------------------------------------------------------------

func _w_state(ev: String) -> Dictionary:
	var wa = main.weapon_anim
	var row := {"ev": ev, "drawn": main.weapon_drawn, "hold": snappedf(main._attack_hold, 0.01),
		"anim": main.player_body.current if main.player_body != null else "", "hits": _w_hits}
	if wa != null:
		row.merge({"state": wa.state, "type": wa.weapon_type, "group": wa.group, "attack": wa.attack_type,
			"windup": snappedf(wa.wind_up_strength(), 0.01), "strength": snappedf(wa.strength, 0.01),
			"time": snappedf(wa.la.current_time(wa.group), 0.01) if wa.group != "" else -1.0,
			"active": wa.la.active, "tree": wa.la._tree_on, "supported": main.weapon_anim_active()})
	var m = main.player_body.model if main.player_body != null else null
	var wn = m.find_child("MWWeapon", true, false) if m != null else null
	row["weapon_model"] = "none" if wn == null else ("shown" if wn.visible else "hidden")
	row["weapon_glow"] = preload("res://scripts/mw/mw_glow.gd").count(wn) if wn != null else 0
	var b = main.player_body
	if b != null and b.fp_model != null:
		var am = b.active_model()
		var wf = am.find_child("MWWeapon", true, false) if am != null else null
		row["active"] = "fp" if am == b.fp_model else "3rd"
		row["fp_weapon"] = "none" if wf == null else ("shown" if wf.visible and b.fp_model.visible else "hidden")
		row["fp_visible"] = b.fp_model.visible
		var sk := b.fp_model.get_node_or_null("Skeleton") as Skeleton3D
		var cam := main.player.get_node_or_null("Camera3D") as Camera3D
		if sk != null and cam != null:
			for bn in ["Bip01 R Hand", "Bip01 L Hand"]:
				var bi := sk.find_bone(bn)
				if bi >= 0:
					var loc: Vector3 = b._neck.tracked.get(bn, sk.get_bone_global_pose(bi).origin) if b._neck != null else sk.get_bone_global_pose(bi).origin
					var hw: Vector3 = sk.global_transform * loc
					var hc: Vector3 = cam.global_transform.affine_inverse() * hw
					row[bn.substr(6, 6).strip_edges()] = [snappedf(hc.x, 0.01), snappedf(hc.y, 0.01), snappedf(hc.z, 0.01)]
			row["pitch"] = snappedf(cam.rotation.x, 0.01)
			row["camera_bone"] = sk.find_bone("Camera") >= 0
	return row

func _weapon_step(dt: float) -> void:
	var e := _t - _start
	main.player_camera().note_input()
	_tick += dt
	if _tick >= 0.1:
		_tick = 0.0
		_log(_w_state("w"))
	match _step:
		0:
			if e > 1.0 and not weapon_equip.is_empty() and main.console != null:
				main.console.execute('player->equip "%s"' % weapon_equip)
				weapon_equip = ""
			if e > 2.0:
				if main.player_camera().is_first_person() and not weapon_fp:
					main.player_camera().toggle_view_mode()
				main.weapon_drawn = true
				_step = 1
		1:
			if main.weapon_anim != null and main.weapon_anim.state == 2:
				var orig: Callable = main.weapon_anim.on_hit
				main.weapon_anim.on_hit = func(st, t):
					_w_hits.append([snappedf(st, 0.01), t, snappedf(_t, 0.01)])
					orig.call(st, t)
				_log(_w_state("equipped"))
				if weapon_fp:
					_step = 10                                  # pomiar nachylenia (coroutine) – bez ponownego wejścia
					var cam := main.player.get_node_or_null("Camera3D") as Camera3D
					for pt in [0.6, -0.6, 0.0]:
						cam.rotation.x = pt
						await get_tree().process_frame
						await get_tree().process_frame
						_log(_w_state("pitch"))
				main._attack_hold = 0.0
				_step = 2
			elif e > 12.0:
				_log(_w_state("no_equip"))
				_step = 4
		2:
			if main.weapon_anim.wind_up_strength() >= 0.99 or e > 16.0:
				_log(_w_state("release"))
				main._attack_hold = -1.0
				_step = 3
		3:
			if main.weapon_anim.state == 2 and not _w_hits.is_empty() or e > 24.0:
				_log(_w_state("attack_done"))
				main.weapon_drawn = false
				_step = 4
		4:
			if main.weapon_anim == null or main.weapon_anim.state == 0 or e > 32.0:
				_log(_w_state("holstered"))
				_step = 5

# --- efekty czarów (--spell-diag=ID) ------------------------------------------------------------------------

func _s_state(ev: String) -> Dictionary:
	var row := {"ev": ev, "state": main.weapon_anim.state if main.weapon_anim != null else -1,
		"group": main.weapon_anim.group if main.weapon_anim != null else "", "ready": main.magic_ready}
	var fx := []
	for n in get_tree().get_nodes_in_group("mw_vfx"):
		if bool(n.get("finished")):
			continue
		var emit := 0
		var parts := 0
		for c in n.find_children("*", "CPUParticles3D", true, false):
			parts += 1
			if (c as CPUParticles3D).emitting:
				emit += 1
		var on := "world"
		if main.player.is_ancestor_of(n):
			on = "player"
		fx.append({"id": n.effect_id, "bone": n.bone_name, "loop": n.loop, "t": snappedf(n.time, 0.01),
			"len": snappedf(n.max_length, 0.01), "ctl": n._players.size(), "emit": emit, "parts": parts, "on": on,
			"vis": n.is_visible_in_tree()})
	row["fx"] = fx
	var bolts := []
	for p in main.projectiles:
		if p.has("bolt") and is_instance_valid(p.node):
			var nd: Node3D = p.node
			bolts.append({"model": nd.find_child("MagicBoltModel", true, false) != null,
				"light": nd.find_child("BoltLight", true, false) != null,
				"sounds": nd.find_children("*", "AudioStreamPlayer3D", true, false).size(),
				"d": snappedf(nd.global_position.distance_to(main.player.global_position), 0.1)})
	row["bolts"] = bolts
	return row

func _spell_step(dt: float) -> void:
	var e := _t - _start
	main.player_camera().note_input()
	_tick += dt
	if _tick >= 0.1:
		_tick = 0.0
		_log(_s_state("s"))
	match _step:
		0:
			if e > 2.0:
				var st: Dictionary = main.player_stats()
				var known: Array = st.get("spells", [])
				if not spell.to_lower() in known:
					known.append(spell.to_lower())
					st["spells"] = known
				main.select_magic("spell", spell)
				var me: Dictionary = main.combat.player_fighter()
				main.magic.set_magicka(me, main.magic.max_magicka(me))
				if main.player_camera().is_first_person() and not weapon_fp:
					main.player_camera().toggle_view_mode()
				main.magic_ready = true
				_step = 1
		1:
			if main.weapon_anim != null and main.weapon_anim.state == 2 and main.weapon_anim.weapon_type == -2 or e > 10.0:
				_log(_s_state("ready"))
				main.weapon_anim.on_cast = func(): main.player_cast(0, true)    # rzut bez porażki (k100 = 0)
				var ok: bool = main._player_cast_animated()
				if not ok:
					main.player_cast()
				_log(_s_state("cast"))
				_step = 2
		2:
			if not _s_shot and e > 3.0:
				for n in get_tree().get_nodes_in_group("mw_vfx"):
					if String(n.get("bone_name")) != "" and n.time > 0.3:
						_s_shot = true
						var img := get_viewport().get_texture().get_image()
						var dir := ProjectSettings.globalize_path("res://").path_join("../.mwgodot-diag")
						DirAccess.make_dir_recursive_absolute(dir)
						img.save_png(dir.path_join("spell_cast.png"))
						_log({"ev": "shot", "file": "spell_cast.png"})
						break
			if e > 20.0:
				_log(_s_state("end"))
				_step = 3
