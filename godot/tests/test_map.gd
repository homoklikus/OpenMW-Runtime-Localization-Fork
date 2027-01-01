extends SceneTree
## Etap 10 – mapa: segmenty mapy lokalnej (komórka zewnętrzna = segment, wnętrze obrócone wg NorthMarker),
## mgła wojny (odkrywanie wokół gracza jak LocalMap::updatePlayer, zapis i odczyt), okno mapy (lokalna/świat,
## pauza, tryb menu), mapa świata z konwertera (world/map), odwiedzone nazwane komórki i ShowMap.
## godot --headless --path godot -s res://tests/test_map.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const UI := preload("res://scripts/mw/mw_ui.gd")
var failures: Array[String] = []
var checks := 0
var report := {}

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

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	var lm = main.local_map
	check(lm != null and lm.area == "ext", "mapa lokalna – obszar zewnętrzny")
	var pp: Vector3 = main.player.global_position
	var L: Dictionary = lm.locate(pp)
	var g := MWCoords.cell_of(pp)
	check(L.seg.x == g.x and L.seg.y == -(g.y + 1), "segment = komórka (oś y w dół) %s / %s" % [L.seg, g])
	var mw := MWCoords.godot_to_mw(pp)
	var exp_uv := Vector2(fposmod(mw.x, 8192.0) / 8192.0, 1.0 - fposmod(mw.y, 8192.0) / 8192.0)
	check(L.uv.distance_to(exp_uv) < 0.01, "położenie w segmencie (%s ≈ %s)" % [L.uv, exp_uv])
	# mgła (odkrywanie co 0,2 s w _process – w teście wywołanie bezpośrednie, niezależne od tempa klatek)
	lm.update_player(pp)
	check(lm.explored(L.seg, L.uv), "mgła odkryta pod graczem")
	var far_uv := Vector2(fmod(L.uv.x + 0.5, 1.0), fmod(L.uv.y + 0.5, 1.0))
	check(not lm.explored(L.seg, far_uv), "pół segmentu dalej – nadal mgła")
	check((main.state.player.get("map_fog", {}) as Dictionary).has(lm.seg_key(L.seg)), "mgła w stanie gry (zapis)")
	var saved_fog: PackedByteArray = lm.fog(L.seg).duplicate()
	lm.reset_fog()
	check(lm.fog(L.seg) == saved_fog, "mgła odtworzona ze stanu gry")
	# wnętrze obrócone wg NorthMarker: kierunek „na północ” znacznika = góra mapy
	var fake := Node3D.new()
	root.add_child(fake)
	var nm := Node3D.new()
	nm.set_meta("mw_base", "NorthMarker")
	fake.add_child(nm)
	nm.rotation.y = deg_to_rad(90.0)
	var other := Node3D.new()
	other.position = Vector3(30, 0, -10)
	fake.add_child(other)
	for h in [nm, other]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.02, 0.02)
		mi.mesh = bm
		h.add_child(mi)
	var lamp := OmniLight3D.new()                       # zasięg światła nie powiększa mapy
	lamp.omni_range = 200.0
	other.add_child(lamp)
	await _frames(1)
	lm.set_area("int:test", fake)
	var north: Vector3 = nm.global_transform.basis * Vector3(0, 0, -1)
	var q: Vector2 = lm.to_q(north)
	check(q.distance_to(Vector2(0, -1)) < 0.01, "wnętrze: północ znacznika = góra mapy (%s)" % q)
	check(lm.seg_max.x >= 0 and lm.seg_max.y >= 0, "wnętrze: zakres segmentów")
	# siatka od południowego zachodu (requestInteriorMap), pusty segment z każdej strony (getInteriorGrid)
	var pad: float = lm.INTERIOR_PADDING / MWCoords.UNITS_PER_METER
	var south := -INF
	for n in [nm, other]:
		south = maxf(south, lm.to_q((n as Node3D).global_position).y)
	check(absf(lm.origin.y + (lm.seg_max.y + 1) * lm.seg_m - south - pad) < 0.5, "wnętrze: dolny brzeg siatki = południowa granica + 500 jedn. (%s)" % lm.origin)
	check(lm.grid(Vector3.ZERO) == [lm.seg_min - Vector2i.ONE, lm.seg_max + Vector2i.ONE], "wnętrze: po jednym pustym segmencie z każdej strony")
	# granice w zapisie: przesunięty obiekt nie przesuwa siatki
	var o0: Vector2 = lm.origin
	lm.update_player(other.global_position)
	other.position = Vector3(12, 0, -4)
	await _frames(1)
	lm.set_area("ext")
	lm.set_area("int:test", fake)
	check(lm.origin.is_equal_approx(o0) and lm.explored(lm.locate(Vector3(30, 0, -10)).seg, lm.locate(Vector3(30, 0, -10)).uv), "wnętrze: ta sama siatka i mgła po zmianie zawartości")
	# starszy zapis (kotwica północna, bez granic): mgła przeliczona na nową siatkę
	(main.state.player["map_bounds"] as Dictionary).erase("int:test")
	lm._drop_fog()
	other.position = Vector3(30, 0, -10)
	await _frames(1)
	lm.set_area("ext")
	lm.area = "int:test"
	lm.angle = nm.global_rotation.y
	other.remove_child(lamp)
	lamp.free()
	var tl: Vector2 = lm.to_q(nm.global_position).min(lm.to_q(other.global_position)) - Vector2(pad + 0.01, pad + 0.01)
	lm.origin = tl
	lm.seg_min = Vector2i.ZERO
	lm.seg_max = Vector2i.ZERO
	lm.update_player(other.global_position)
	lm.set_area("int:test", fake)
	var Lo: Dictionary = lm.locate(other.global_position)
	check(not lm.origin.is_equal_approx(tl) and lm.explored(Lo.seg, Lo.uv), "starszy zapis: odkryte miejsce zostaje odkryte (%s → %s)" % [tl, lm.origin])
	var Lf: Dictionary = lm.locate(other.global_position + Vector3(0, 0, 60))
	check(not lm.explored(Lf.seg, Lf.uv), "starszy zapis: nieodkryte zostaje pod mgłą")
	lm._drop_fog()
	(main.state.player["map_bounds"] as Dictionary).erase("int:test")
	lm.set_area("ext")
	fake.queue_free()
	# odwiedzone miejsca
	var visited: Dictionary = main.state.player.get("map_visited", {})
	check(visited.has("%d,%d" % [g.x, g.y]), "odwiedzona nazwana komórka (%s)" % str(visited))
	# okno mapy
	var mwin = main.map_window
	mwin.open()
	await _frames(3)
	check(mwin.visible and get_root().get_tree().paused and main.script_host.menu_mode(), "okno mapy: widoczne, pauza, tryb menu")
	check(not mwin.world_mode, "domyślnie mapa lokalna")
	# mapa świata: tytuł – nazwa miejsca, kółko nie przewija, wybór World/Local zapamiętany
	mwin.toggle_world()
	await _frames(3)
	check(mwin._title.text == main.display_location(), "mapa świata: w tytule nazwa miejsca („%s”)" % mwin._title.text)
	check(bool(main.window_store("ui_map").get("global", false)), "wybór mapy świata w ustawieniach")
	if mwin._world_rect != null:
		var vs1: Vector2 = mwin._vsize
		mwin._vsize = Vector2(40, 40)
		mwin.set_world(true)
		await _frames(3)
		mwin.shift_map(Vector2(5, 5))
		var sc0 := Vector2(mwin._world_at.x, mwin._world_at.y)
		for b in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_UP]:
			var we := InputEventMouseButton.new()
			we.button_index = b
			we.pressed = true
			we.factor = 1.0
			we.position = mwin._pane.get_global_rect().get_center()
			we.global_position = we.position
			root.push_input(we, true)
			await _frames(1)
			check(Vector2(mwin._world_at.x, mwin._world_at.y) == sc0, "kółko bez przybliżania nie przewija mapy świata")
		# zmiana rozmiaru okna (onChangeScrollWindowCoord, updateScrollPosition) – kroki zmierzone w OpenMW 0.52
		var C: Vector2 = mwin._world_size
		mwin._vsize = C + Vector2(200, 100)
		mwin.set_world(true)
		check(mwin._world_at == Vector2(100, 50), "większe okno: mapa świata na środku")
		mwin._resize_view(C - Vector2(6, 8))
		check(mwin._world_at == Vector2.ZERO, "po zmniejszeniu okna: początek mapy (%s)" % mwin._world_at)
		mwin._world_offset(Vector2(-3, -4))
		check(mwin._world_at == Vector2(-3, -4), "przesunięcie w zakresie")
		mwin._resize_view(C - Vector2(10, 12))
		check(mwin._world_at == Vector2(-5, -6), "zmiana rozmiaru: środek widoku zostaje (%s)" % mwin._world_at)
		mwin._vsize = vs1
		mwin.set_world(true)
	mwin.toggle_world()
	await _frames(2)
	check(lm.rendered >= 0, "segmenty zlecone do narysowania")
	check(is_equal_approx(mwin._seg_px, 512.0 * UI.ui_scale()), "okno mapy: segment 512 px ([Map] local map widget size, zoom 1) – %s" % mwin._seg_px)
	if main.mw_hud != null:
		main.mw_hud.update_minimap()
		var fogs: Array = main.mw_hud.minimap_tiles.find_children("Fog", "TextureRect", true, false)
		check(fogs.size() > 0 and fogs.all(func(f): return f.texture == null), "minimapa HUD bez mgły (local map hud fog of war = false)")
	# znaczniki drzwi: wszystkie drzwi z celem (także pod mgłą), podpowiedź tylko w odkrytej części
	var doors := 0
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs != null:
			for n in refs.get_children():
				if not MWTravel.door_destination(n).is_empty():
					doors += 1
	var dms: Array = mwin.find_children("DoorMarker*", "", true, false)
	check(doors > 0 and dms.size() == doors and mwin.door_markers.size() == doors, "znaczniki wszystkich drzwi z celem (%d / %d)" % [dms.size(), doors])
	# LocalMapWidgetDepth: mapa, drzwi, mgła, kompas, notatki; MarkerButton: część 8 × 8 obrazu 16 × 16
	var fog_l: Node = mwin._view.find_child("Doors", false, false)
	check(fog_l != null and dms.all(func(d): return d.get_parent() == fog_l) and fog_l.get_index() == 1
		and (mwin._view.get_child(3) as Control).name.begins_with("Compass"), "znaczniki drzwi między mapą a mgłą, kompas nad mgłą")
	UI._tex["textures/synth_marker.png"] = ImageTexture.create_from_image(Image.create(16, 16, false, Image.FORMAT_RGBA8))
	var mt: Texture2D = UI.marker_texture("textures/synth_marker")
	check(mt is AtlasTexture and (mt as AtlasTexture).region == Rect2(0, 0, 8, 8), "znacznik z obrazu 16 × 16: część 8 × 8 (skórka MarkerButton)")
	# ScrollView: mapa mniejsza od widoku na środku, większa nie wyjeżdża poza brzeg
	var vs0: Vector2 = mwin._vsize
	var cv: Vector2 = mwin._canvas
	mwin.shift_map(Vector2(100000, 0))
	check(is_equal_approx(mwin._canvas_at.x, 0.0), "przeciąganie kończy się na brzegu mapy (%s)" % mwin._canvas_at)
	mwin.shift_map(Vector2(-200000, 0))
	check(is_equal_approx(mwin._canvas_at.x, vs0.x - cv.x), "przeciąganie – drugi brzeg (%s)" % mwin._canvas_at)
	mwin.center_view()
	mwin._vsize = cv + Vector2(300, 100)
	mwin.set_world(false)
	check(mwin._canvas_at.is_equal_approx(Vector2(150, 50)), "widok większy od mapy okolicy: mapa na środku (%s)" % mwin._canvas_at)
	mwin.set_world(true)
	await _frames(3)
	if mwin._world_tex != null:
		mwin._vsize = mwin._world_rect.size + Vector2(200, 80)
		mwin.set_world(true)
		await _frames(3)
		check((mwin._world_rect.position - Vector2(100, 40)).length() < 1.5, "widok większy od mapy świata: mapa na środku (%s)" % mwin._world_rect.position)
	mwin._vsize = vs0
	mwin.local_offset = Vector2.ZERO
	mwin.set_world(false)
	await _frames(2)
	dms = mwin.find_children("DoorMarker*", "", true, false)
	var tips_ok := true
	for dm in dms:
		var dl: Dictionary = lm.locate(mwin.view_to_world(dm.position + dm.size / 2.0))
		if dm.has_meta("mw_tip") != lm.explored(dl.seg, dl.uv):
			tips_ok = false
	check(tips_ok, "podpowiedź znacznika drzwi tylko w odkrytej części mapy")
	# przeciąganie mapy okolicy (onMouseDrag / shiftMap), środek przy ruchu gracza (setPlayerPos → centerView)
	var pm0: Vector2 = mwin.player_marker_pos
	var dm0: Vector2 = dms[0].global_position
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(40, -25)
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mwin._view_input(mv)
	check(mwin.local_offset == Vector2(40, -25) and mwin.player_marker_pos == pm0 + Vector2(40, -25)
		and (dms[0] as Control).global_position.is_equal_approx(dm0 + Vector2(40, -25)), "przeciąganie lewym przyciskiem przesuwa mapę okolicy")
	mwin.set_world(false)
	await _frames(1)
	check(mwin.local_offset == Vector2(40, -25) and mwin.player_marker_pos.distance_to(pm0 + Vector2(40, -25)) < 0.5, "przesunięcie zostaje po odświeżeniu (gracz stoi)")
	mwin.center_view()
	check(mwin.local_offset == Vector2.ZERO and mwin.player_marker_pos.distance_to(pm0) < 0.5, "centerView – z powrotem na graczu")
	mwin.shift_map(Vector2(0, 100))
	main.player.global_position += Vector3(0.5, 0, 0)
	mwin.set_world(false)
	await _frames(1)
	check(mwin.local_offset == Vector2.ZERO, "ruch gracza – widok znów na graczu")
	main.player.global_position -= Vector3(0.5, 0, 0)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	mwin._view_input(wheel)
	check(is_equal_approx(mwin.local_zoom, 1.0), "bez [Map] allow zooming kółko nie przybliża")
	main.settings["allow_zooming"] = true
	mwin.zoom_map(true, mwin._view.custom_minimum_size / 2.0)
	await _frames(1)
	check(is_equal_approx(mwin.local_zoom, 1.08) and is_equal_approx(mwin._seg_px, 512.0 * 1.08 * UI.ui_scale()), "allow zooming: kółko ×1,08 (%s)" % mwin.local_zoom)
	for i in 60:
		if mwin.world_mode:
			break
		mwin.zoom_map(false, mwin._view.custom_minimum_size / 2.0)
	await _frames(2)
	check(not mwin.world_mode and mwin.local_zoom < 1.0, "oddalanie do minimum – zostaje mapa okolicy (0.52), %s" % mwin.local_zoom)
	mwin._zoom = 1.0
	main.settings["allow_zooming"] = false
	mwin.local_zoom = 1.0
	mwin.set_world(true)
	await _frames(2)
	check(mwin._world_tex != null and int(mwin._world_info.get("cell_px", 0)) == 18, "mapa świata z konwertera (18 px na komórkę)")
	var names: Array = mwin.place_markers.map(func(e): return e[0])
	check("Synthville" in names, "znacznik odwiedzonego miejsca (%s)" % str(names))
	# MapWindow::getMarkerSize: przybliżenie ≥ 1 – 12 px na komórkę; < 1 – jeden na miejscowość, × √liczby komórek
	var pms: Array = mwin.find_children("PlaceMarker*", "", true, false)
	check(pms.size() == names.size() and pms[0].size == Vector2(12, 12) * UI.ui_scale(), "znacznik 12 px (door_icon)")
	check(mwin.find_children("Compass", "TextureRect", true, false).any(func(c): return c.size == Vector2(32, 32) * UI.ui_scale()), "gracz: kompas 32 px na mapie świata")
	var pl := [[0, 0, "Aaa, Port"], [2, 0, "Aaa, Zamek"], [5, 5, "Bbb"]]
	check(mwin.world_markers(pl, 1.0).size() == 3, "przybliżenie 1 – trzy komórki osobno")
	var ag: Array = mwin.world_markers(pl, 0.9)
	check(ag.size() == 2 and ag[0].name == "Aaa" and ag[0].pos == Vector2(1, 0) and is_equal_approx(ag[0].size, 12.0 * 0.9 * sqrt(2.0)), "poniżej 1 – znacznik zbiorczy w środku ciężkości (%s)" % str(ag))
	# GlobalMap::exploreCell: obraz odwiedzonej komórki na mapie świata, woda zostaje z mapy podstawowej
	var cp: int = lm.OVERLAY_PX
	var red := PackedByteArray()
	for i in cp * cp:
		red.append_array([200, 100, 50])
	lm._small["ext|0|-1"] = red                             # segment (0, −1) = komórka (0, 0)
	lm._store_overlay("ext|0|-1")
	check(lm.overlay_cell("0,0") == red, "obraz komórki w zapisie")
	var oi: Image = mwin._overlay_texture().get_image()
	var bi: Image = mwin._world_tex.get_image()
	var ox: int = -int(mwin._world_info.min[0]) * cp
	var oy: int = int(mwin._world_info.max[1]) * cp
	var ok_ov := true
	for y in cp:
		for x in cp:
			var bc := bi.get_pixel(ox + x, oy + y)
			ok_ov = ok_ov and oi.get_pixel(ox + x, oy + y).a8 == (0 if bc.b > bc.r else 255)
	check(ok_ov and oi.get_used_rect().size.x <= cp, "nakładka tylko na lądzie odwiedzonej komórki")
	var px: Vector2 = mwin._world_px(Vector3(0.5 * 8192, 0.5 * 8192, 0))
	var mx: Array = mwin._world_info.max
	check(px.distance_to(Vector2((0.5 - float(mwin._world_info.min[0])) * 18, (float(mx[1]) + 0.5) * 18)) < 0.01, "współrzędne mapy świata (północ u góry)")
	check(mwin._world_rect.size.distance_to(Vector2(mwin._world_tex.get_width(), mwin._world_tex.get_height()) * UI.ui_scale()) < 0.01,
		"mapa świata w skali 1 (resizeGlobalMap, mGlobalMapZoom 1) – nie dopasowana do okna")
	mwin.close()
	await _frames(2)
	check(not mwin.visible and not get_root().get_tree().paused, "zamknięcie mapy")
	# ShowMap: znacznik po prefiksie nazwy
	main.state.player["map_visited"] = {}
	main.dialogue._ds()["map_markers"] = ["Synth"]
	check(mwin.known_places().size() >= 1, "ShowMap „Synth” – miejsca o tej nazwie znane")
	main.dialogue._ds()["map_markers"] = []
	check(mwin.known_places().is_empty(), "bez odwiedzin i ShowMap – brak znaczników")
	report["fog_bytes"] = String((main.state.player.get("map_fog", {}) as Dictionary).values()[0]).length()
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "report": report}))
	quit(1 if failures.size() > 0 else 0)
