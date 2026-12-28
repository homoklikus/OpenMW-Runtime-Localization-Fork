extends SceneTree
## Etap 10 (3.4): zakładka Scripts i ustawienia skryptów OpenMW w GDScript – strona Camera (omw/camera:
## third_person, head_bobbing, move360, first_person_auto_switch, camera.lua) i Controls (alwaysRun, toggleSneak,
## smoothControllerMovement), magazyn player_storage, kolizje obiektów NC (ignoreNC).
## godot --headless --path godot -s res://tests/test_script_settings.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const SS := preload("res://scripts/mw/mw_script_settings.gd")
const ModelCache := preload("res://scripts/mw/mw_model_cache.gd")
const PC := preload("res://scripts/mw/mw_player_controller.gd")
const TP := "SettingsOMWCameraThirdPerson"
const HB := "SettingsOMWCameraHeadBobbing"
const CT := "SettingsOMWControls"
const DT := 1.0 / 60.0

var failures: Array[String] = []
var checks := 0
var pcref = null

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		if pcref != null:
			pcref.frame(DT)

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var ss = main.script_settings
	check(ss != null, "magazyn ustawień skryptów")
	# --- magazyn: domyślne, przycinanie, argumenty rendererów, zapis/odczyt
	check(float(ss.get_value(TP, "maxDistance")) == 800.0 and not bool(ss.get_value(TP, "viewOverShoulder"))
		and bool(ss.get_value(CT, "smoothControllerMovement")) and float(ss.get_value(HB, "step")) == 90.0, "wartości domyślne jak settings.lua")
	ss.set_value(TP, "maxDistance", 5000)
	check(float(ss.get_value(TP, "maxDistance")) == 2400.0, "maxDistance przycięte do 2400 (updateRendererArgument)")
	ss.set_value(HB, "roll", -3)
	check(float(ss.get_value(HB, "roll")) == 0.0, "roll ≥ 0")
	check(bool(ss.argument(TP, "shoulderOffsetX").get("disabled")) and bool(ss.argument(HB, "step").get("disabled")),
		"opcje zależne wyłączone (viewOverShoulder, headBobbing enabled = No)")
	ss.set_value(TP, "viewOverShoulder", true)
	check(not bool(ss.argument(TP, "shoulderOffsetX").get("disabled")), "zza ramienia: przesunięcia dostępne")
	var tmp := OS.get_user_data_dir().path_join("test_player_storage.json")
	ss.path = tmp
	ss.save()
	var ss2 = SS.new()
	ss2.setup(main, tmp)
	check(bool(ss2.get_value(TP, "viewOverShoulder")) and float(ss2.get_value(TP, "maxDistance")) == 2400.0, "player_storage: zapis i odczyt")
	DirAccess.remove_absolute(tmp)
	ss.path = ""
	ss.reset_group(TP)
	ss.reset_group(HB)
	check(not bool(ss.get_value(TP, "viewOverShoulder")) and float(ss.get_value(TP, "maxDistance")) == 800.0, "Reset grupy – domyślne")
	ss.set_value(CT, "alwaysRun", true)
	check(bool(main.settings.get("always_run")) and main.player.controller.always_run, "alwaysRun = ustawienie always_run gracza")
	ss.set_value(CT, "alwaysRun", false)

	# --- zakładka Scripts
	main.open_settings()
	await process_frame
	var w = main.settings_window
	w.show_page(4)
	check(w.script_list != null and w.script_list.visible and w.script_list.item_count == 2, "Scripts: lista dwóch stron (%d)" % (w.script_list.item_count if w.script_list else -1))
	var names := []
	for i in w.script_list.item_count:
		names.append(w.script_list.get_item_text(i))
	check(names.has("OpenMW Camera") and names.has("OpenMW Controls"), "Scripts: nazwy stron z l10n (%s)" % [names])
	w.script_filter.text = "bobbing"
	w.render_script_settings()
	check(w.script_list.item_count == 1 and w.script_list.get_item_text(0) == "OpenMW Camera", "filtr „bobbing” – tylko strona Camera")
	w.script_filter.text = ""
	w.render_script_settings()
	var cam_i := names.find("OpenMW Camera")
	w.script_list.select(cam_i)
	w._on_script_list_selection(cam_i)
	await process_frame
	var b: Button = w._script_rows.get(TP + "/viewOverShoulder")
	var ox: LineEdit = w._script_rows.get(TP + "/shoulderOffsetX")
	check(b != null and b.text == "No" and ox != null and not ox.editable, "checkbox No; przesunięcie wyłączone")
	b.pressed.emit()
	await process_frame
	check(bool(ss.get_value(TP, "viewOverShoulder")) and (w._script_rows[TP + "/viewOverShoulder"] as Button).text == "Yes"
		and (w._script_rows[TP + "/shoulderOffsetX"] as LineEdit).editable, "klik: Yes, przesunięcie dostępne")
	var md: LineEdit = w._script_rows[TP + "/maxDistance"]
	md.text = "1200"
	md.text_submitted.emit("1200")
	await process_frame
	check(float(ss.get_value(TP, "maxDistance")) == 1200.0, "number: wartość po zatwierdzeniu (%s)" % ss.get_value(TP, "maxDistance"))
	(w.win.find_child("Reset_" + TP, true, false) as Button).pressed.emit()
	await process_frame
	check(not bool(ss.get_value(TP, "viewOverShoulder")) and float(ss.get_value(TP, "maxDistance")) == 800.0, "przycisk Reset grupy")
	w.close()
	await process_frame

	# --- kamera
	var pl: CharacterBody3D = main.player
	pl.fly = true
	pl.velocity = Vector3.ZERO
	var pc = main.player_camera()
	pl.controller.set_process(false)
	pcref = pc
	# maxDistance: oddalenie do ustawienia
	ss.set_value(TP, "maxDistance", 300)
	pc.set_mode("third")
	pc.primary = "third"
	await _frames(2)
	for i in 50:
		pc.zoom(-10.0)
	check(is_equal_approx(pc.base_distance, 300.0), "zoom: najwyżej maxDistance (%.0f)" % pc.base_distance)
	ss.set_value(TP, "maxDistance", 800)
	pc.base_distance = 192.0
	# widok zza ramienia: ogniskowa (30, −10), przejście, celownik
	ss.set_value(TP, "viewOverShoulder", true)
	pc._no_tpp_last_frame = true
	await _frames(2)
	check(pc.focal_target.is_equal_approx(Vector2(30, -10)) and pc.focal_current.is_equal_approx(Vector2(30, -10)), "zza ramienia: ogniskowa (30, −10) od razu po wejściu (%s)" % pc.focal_current)
	check(pc.show_crosshair and main.mw_hud.camera_crosshair, "zza ramienia: celownik w trzeciej osobie")
	var right := Basis(Vector3.UP, pc.yaw) * Vector3.RIGHT
	var fo: Vector3 = pc.focal_point_offset()
	check(absf(fo.dot(right) * 69.99125 - 30.0) < 0.5 and absf(fo.y * 69.99125 + 10.0) < 0.5, "przesunięcie ogniskowej w prawo i w dół")
	main.weapon_drawn = true
	await _frames(1)
	check(pc.tp_state == 2 and pc.focal_target.is_equal_approx(Vector2(0, 15)) and is_equal_approx(pc.focal_speed_coef, 5.0), "broń w gotowości: ogniskowa walki (0, 15), szybkie przejście")
	var c0: Vector2 = pc.focal_current
	await _frames(1)
	check(pc.focal_current.distance_to(Vector2(0, 15)) < c0.distance_to(Vector2(0, 15)) and not pc.focal_current.is_equal_approx(Vector2(0, 15)), "przejście ogniskowej stopniowe")
	main.weapon_drawn = false
	await _frames(60)
	check(pc.tp_state == 0 and pc.focal_current.distance_to(Vector2(30, -10)) < 1.0, "po schowaniu broni – z powrotem prawe ramię (%s)" % pc.focal_current)
	ss.set_value(TP, "shoulderOffsetX", -40)
	pc._no_tpp_last_frame = true
	await _frames(2)
	check(pc.focal_target.is_equal_approx(Vector2(-40, -10)), "ujemne X – lewe ramię")
	ss.reset_group(TP)
	pc._no_tpp_last_frame = true
	await _frames(2)
	check(pc.focal_current == Vector2.ZERO and not pc.show_crosshair, "bez widoku zza ramienia: ogniskowa 0, bez celownika")
	# podgląd w bezruchu
	ss.set_value(TP, "previewIfStandStill", true)
	await _frames(2)
	check(pc.mode == "preview" and pc.standing_preview, "podgląd w bezruchu (%s)" % pc.mode)
	pl.velocity = Vector3(1, 0, 0)
	pc.frame(DT)
	check(pc.mode == "third" and not pc.standing_preview, "ruch – koniec podglądu (%s)" % pc.mode)
	pl.velocity = Vector3.ZERO
	ss.set_value(TP, "previewIfStandStill", false)
	await _frames(1)
	# obrót odroczony i ignoreNC
	ss.set_value(TP, "deferredPreviewRotation", true)
	ss.set_value(TP, "ignoreNC", true)
	await _frames(1)
	check(pc.deferred_allowed and (pc.collision_mask & MWCoords.LAYER_VISUAL_ONLY) != 0, "deferredPreviewRotation i ignoreNC w kamerze")
	ss.reset_group(TP)
	await _frames(1)
	check(not pc.deferred_allowed and (pc.collision_mask & MWCoords.LAYER_VISUAL_ONLY) == 0 and (pc.collision_mask & MWCoords.LAYER_CAMERA_ONLY) != 0,
		"domyślnie: bez obiektów NC, z obiektami tylko dla kamery")
	# move360: trzecia osoba → podgląd; ruch względem kamery, postać obraca się ku ruchowi
	ss.set_value(TP, "move360", true)
	await _frames(1)
	check(pc.move360_active and pc.mode == "preview", "move360: podgląd przy schowanej broni (%s)" % pc.mode)
	pl.rotation.y = 0.0
	pc.yaw = -PI / 2.0                              # kamera obrócona o 90° (Lua yaw +90° – w prawo)
	pc.pitch = 0.0
	pl.move_input = Vector2(0, -1)                  # do przodu względem kamery
	var y0 := pl.rotation.y
	pc.move360_controls(pl, DT)
	check(pl.move_input.distance_to(Vector2(1, 0)) < 1e-4, "move360: przód kamery = prawo postaci (%s)" % pl.move_input)
	check(pl.rotation.y < y0, "move360: postać obraca się w prawo ku ruchowi")
	ss.set_value(TP, "move360", false)
	await _frames(1)
	check(not pc.move360_active and pc.mode == "third", "move360 wyłączone – trzecia osoba")
	# płynna zmiana widoku
	ss.set_value(TP, "slowViewChange", true)
	pc.set_mode("first")
	await _frames(1)
	pc.set_mode("third")
	await _frames(1)
	var d1: float = pc._pref_camera_distance
	await _frames(5)
	check(d1 < pc.base_distance and pc._pref_camera_distance > d1, "slowViewChange: odległość rośnie stopniowo (%.1f → %.1f)" % [d1, pc._pref_camera_distance])
	ss.reset_group(TP)
	# automatyczna pierwsza osoba: ściana tuż za graczem
	ss.set_value(TP, "povAutoSwitch", true)
	pc.base_distance = 30.0
	pc.set_mode("third")
	pl.rotation.y = 0.0
	await _frames(3)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4, 4, 0.2)
	cs.shape = bx
	wall.add_child(cs)
	main.add_child(wall)
	wall.global_position = pc.tracked_position() + Vector3(0, 0, 30.0 / 69.99125)
	await process_frame
	await _frames(3)
	check(pc.mode == "first" and pc._forced_first, "przeszkoda za graczem – pierwsza osoba (%s, odl. %.1f)" % [pc.mode, pc.camera_distance])
	wall.queue_free()
	await process_frame
	await _frames(3)
	check(pc.mode == "third" and not pc._forced_first, "bez przeszkody – powrót do trzeciej osoby (%s)" % pc.mode)
	ss.reset_group(TP)
	# kołysanie głowy
	pc.set_mode("first", true)
	await _frames(1)
	ss.set_value(HB, "enabled", true)
	pl.fly = false
	for i in 30:
		pl.velocity = Vector3(0, 0, -3.0)
		pc.smoothed_speed = 300.0
		pc._bob_weight = 1.0
		pc.frame(DT)
		if absf(pc.fp_offset.z) > 0.2 and absf(pc.extra_roll) > 0.0:
			break
	check(absf(pc.fp_offset.z) > 0.0 and pc.fp_offset.z <= 1.5 + 1e-3 and absf(pc.extra_roll) <= deg_to_rad(0.2) + 1e-6,
		"kołysanie: przesunięcie ≤ wysokość/2, przechył ≤ roll (%.2f, %.4f)" % [pc.fp_offset.z, pc.extra_roll])
	ss.reset_group(HB)
	pc.frame(DT)
	check(pc.fp_offset == Vector3.ZERO and pc.extra_roll == 0.0, "kołysanie wyłączone – brak przesunięcia")
	pl.fly = true
	pl.velocity = Vector3.ZERO
	pcref = null

	# --- sterowanie
	var r: Dictionary = PC.remap_walk_run(Vector2(0, -0.3), false, 0.5)
	check(not bool(r.run) and (r.move as Vector2).is_equal_approx(Vector2(0, -0.6)), "płynny ruch: wychylenie < 0,5 – chód ×2")
	r = PC.remap_walk_run(Vector2(0, -0.75), false, 0.5)
	check(bool(r.run) and is_equal_approx((r.move as Vector2).length(), 0.75), "płynny ruch: 0,75 – bieg z prędkością 0,75")
	r = PC.remap_walk_run(Vector2(0, -0.3), true, 0.5)
	check(bool(r.run) and (r.move as Vector2).is_equal_approx(Vector2(0, -0.3)), "płynny ruch: skradanie/woda/powietrze – zawsze bieg")
	pl.move_input = Vector2(0, -0.5)
	var full: float = pl.anim_move_factor
	check(is_equal_approx(pl.move_mult(), 0.5 * full), "mSpeedFactor: połowa wychylenia – połowa prędkości")
	ss.set_value(CT, "toggleSneak", true)
	pl.want_sneak = false
	Input.action_press("sneak")
	pl.controller.control(pl, DT)
	check(pl.want_sneak, "toggleSneak: wciśnięcie włącza skradanie")
	pl.controller.control(pl, DT)
	Input.action_release("sneak")
	pl.controller.control(pl, DT)
	check(pl.want_sneak, "toggleSneak: puszczenie – nadal skradanie")
	Input.action_press("sneak")
	pl.controller.control(pl, DT)
	Input.action_release("sneak")
	pl.controller.control(pl, DT)
	check(not pl.want_sneak, "toggleSneak: ponowne wciśnięcie wyłącza")
	ss.reset_group(CT)

	# --- kolizje NC
	var cases := {"": 1, "NCO": MWCoords.LAYER_VISUAL_ONLY, "nc": MWCoords.LAYER_VISUAL_ONLY, "NCC": MWCoords.LAYER_CAMERA_ONLY, "NCc": MWCoords.LAYER_VISUAL_ONLY}
	for tag in cases:
		var m := _model(tag, false)
		ModelCache.postprocess(m)
		var body := m.find_child("Collision", true, false) as StaticBody3D
		check(body != null and body.collision_layer == int(cases[tag]), "NC „%s” → warstwa %d (%s)" % [tag, cases[tag], body.collision_layer if body else null])
		m.free()
	# scena wypieczona przed obsługą NC: kolizja na zwykłej warstwie – poprawiana przy wczytaniu
	for tag in cases:
		var old := _model(tag, false)
		ModelCache.postprocess(old)
		(old.find_child("Collision", true, false) as StaticBody3D).collision_layer = 1
		ModelCache._own(old, old)
		var ops := PackedScene.new()
		ops.pack(old)
		old.free()
		var fixed: Node = ModelCache._refresh_baked_collision(ops).instantiate()
		check((fixed.find_child("Collision", true, false) as StaticBody3D).collision_layer == int(cases[tag]), "stary wypiek, NC „%s”" % tag)
		fixed.free()
	# AvoidNode (lawa): scena wypieczona ze zwykłą bryłą traci ją przy wczytaniu
	var hot := _model("", false)
	hot.get_child(0).set_meta("extras", {"mw_type": "AvoidNode"})
	var hot_mi := hot.get_child(0).get_child(0) as MeshInstance3D
	ModelCache._add_static_collision(hot_mi, 1)
	ModelCache._own(hot, hot)
	var hps := PackedScene.new()
	hps.pack(hot)
	hot.free()
	var cold: Node = ModelCache._refresh_baked_collision(hps).instantiate()
	check(cold.find_children("*", "StaticBody3D", true, false).is_empty() and cold.get_child(0).get_child(0).is_in_group("mw_avoid"),
			"stary wypiek z AvoidNode – bez bryły, z grupą dla nawigacji")
	cold.free()
	var m2 := _model("", true)
	ModelCache.postprocess(m2)
	var b2 := m2.find_child("Collision", true, false) as StaticBody3D
	check(b2 != null and b2.collision_layer == MWCoords.LAYER_CAMERA_ONLY, "pusty RootCollisionNode – kolizja tylko kamery z widocznej geometrii")
	m2.free()
	# promień świata pomija obiekt NC, kamera z ignoreNC go widzi
	var nm := _model("NCO", false)
	ModelCache.postprocess(nm)
	main.add_child(nm)
	nm.global_position = main.player.global_position + Vector3(0, 10, -3)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var from: Vector3 = nm.global_position + Vector3(0, 0, 3)
	var to: Vector3 = nm.global_position + Vector3(0, 0, -3)
	var q := PhysicsRayQueryParameters3D.create(from, to, MWCoords.MASK_WORLD)
	check(space.intersect_ray(q).is_empty(), "promień świata pomija obiekt NC")
	q = PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF)
	check(not space.intersect_ray(q).is_empty(), "kamera z ignoreNC trafia obiekt NC")
	nm.queue_free()
	_finish()

## Model jak po imporcie glTF: korzeń z extras.mw_strings, siatka (pudełko); opcjonalnie pusty RootCollisionNode.
func _model(tag: String, empty_rcn: bool) -> Node3D:
	var r := Node3D.new()
	var nif := Node3D.new()
	nif.name = "Root"
	if not tag.is_empty():
		nif.set_meta("extras", {"mw_strings": [tag]})
	r.add_child(nif)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	mi.mesh = bm
	nif.add_child(mi)
	if empty_rcn:
		var rcn := Node3D.new()
		rcn.name = "RootCollisionNode"
		rcn.set_meta("extras", {"mw_collision": true})
		nif.add_child(rcn)
	return r

func _finish() -> void:
	print("test_script_settings: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "script_settings"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
