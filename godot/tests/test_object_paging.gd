extends SceneTree
## Etap 10 (roadmapa 2.5, część 2): obiekty na horyzoncie jak ObjectPaging OpenMW 0.51 – typy (Static, Activator,
## Door; Container tylko w kawałkach < 2 komórek), bez ukrytych znaczników i wyłączonych obiektów, odrzucanie małych
## obiektów (promień × skala < odległość × min size × merge factor), instancje modeli w MultiMesh, w dalekim terenie
## obiekty po terenie (osobno od zszywania). Dane – świat syntetyczny (aktorzy).
## godot --headless --path godot -s res://tests/test_object_paging.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const Paging := preload("res://scripts/mw/mw_object_paging.gd")
const DL := preload("res://scripts/mw/mw_distant_land.gd")

var failures: Array[String] = []
var checks := 0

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

## Oczekiwane referencje komórki: [glb → liczba] dla typów.
func _expected(main, x: int, y: int, types: Array) -> Dictionary:
	var out := {}
	var c = JSON.parse_string(FileAccess.get_file_as_string(main.db.data_root.path_join("world/cells/ext/%d_%d.json" % [x, y])))
	for r in c.refs:
		var o: Dictionary = main.db.get_object(String(r.base))
		if String(o.get("type", "")) in types and not MWCellBuilder.is_hidden_marker(String(r.base)) \
				and not String(o.get("glb", "")).is_empty() and o.get("glb_ok") != false and main.state.is_enabled(String(r.sid)):
			out[o.glb] = int(out.get(o.glb, 0)) + 1
	return out

func _counts(node: Node) -> Dictionary:
	var out := {}
	for mmi in node.get_children():
		if mmi is MultiMeshInstance3D:
			var mm := (mmi as MultiMeshInstance3D).multimesh
			out[mm.mesh.resource_path + "#" + str(mm.mesh.get_instance_id())] = mm.instance_count
	return out

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var pg = Paging.new()
	pg.db = main.db
	pg.state = main.state
	pg.models = main.models
	# przygotowanie kawałka z limitem czasu: termin w przeszłości – przerwa po pierwszej nowej komórce,
	# powtarzane wywołania kończą przygotowanie, potem natychmiast true (wszystko w pamięci podręcznej)
	var pp = Paging.new()
	pp.db = main.db
	pp.state = main.state
	pp.models = main.models
	var steps := 0
	while not pp.prepare_step(Vector2i(0, 0), 2, Time.get_ticks_usec() - 1) and steps < 100:
		steps += 1
	check(steps >= 1 and steps < 100 and pp.prepare_step(Vector2i(0, 0), 2, Time.get_ticks_usec() - 1),
		"przygotowanie kawałka po kawałku (%d przerw)" % steps)
	var near := Vector3(0.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 0)
	# komórka (0,1): statyki, aktywatory, drzwi, światło (nie stronicowane)
	var refs: Array = pg.cell_refs(0, 1)
	var exp01 := _expected(main, 0, 1, Paging.TYPES_NEAR)
	var n_exp := 0
	for k in exp01:
		n_exp += int(exp01[k])
	check(refs.size() == n_exp and n_exp > 0, "referencje do stronicowania: Static, Activator, Door, Container (%d/%d)" % [refs.size(), n_exp])
	var types := {}
	for r in refs:
		types[r[1]] = true
	check(not types.has("LIGH") and not types.has("NPC_") and not types.has("MISC"), "bez świateł, aktorów i przedmiotów")
	var node: Node3D = pg.build(Vector2i(0, 1), 1, near)
	var paged := int(node.get_meta("mw_paged_instances", 0))
	check(paged == n_exp, "z bliska wszystkie obiekty (%d/%d)" % [paged, n_exp])
	var mm_count := 0
	var models_ok := true
	for c in node.get_children():
		if c is MultiMeshInstance3D:
			mm_count += 1
			if (c as MultiMeshInstance3D).multimesh.instance_count < 1:
				models_ok = false
			if (c as MultiMeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				models_ok = false
	check(mm_count > 0 and models_ok, "instancje modeli w MultiMesh (%d)" % mm_count)
	check(node.find_children("*", "CollisionObject3D", true, false).is_empty() and node.find_children("*", "Light3D", true, false).is_empty(),
		"bez kolizji i świateł")
	# położenie instancji = przekształcenie referencji × część modelu
	var r0: Array = refs[0]
	var info: Dictionary = pg.model_info(r0[0])
	var found := false
	for xf in pg.last_groups.get(r0[0], []):
		if (xf as Transform3D).origin.is_equal_approx((r0[2] as Transform3D).origin):
			found = true
	var mesh_ok := false
	for c in node.get_children():
		if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh.mesh == info.parts[0][0] \
				and (c as MultiMeshInstance3D).multimesh.instance_count == (pg.last_groups.get(r0[0], []) as Array).size():
			mesh_ok = true
	check(mesh_ok, "MultiMesh części modelu z liczbą instancji modelu")
	check(found, "instancja w miejscu referencji")
	check(float(info.radius) > 0.0, "promień kuli granicznej modelu (%.2f m)" % float(info.radius))
	node.free()
	# pojemniki: tylko w kawałkach < 2 komórek
	var c00 := _expected(main, 0, 0, ["CONT"])
	if not c00.is_empty():
		var n1: Node3D = pg.build(Vector2i(0, 0), 1, near)
		var n2: Node3D = pg.build(Vector2i(0, 0), 2, near)
		var e1 := _expected(main, 0, 0, Paging.TYPES_NEAR)
		var e2 := 0
		for cell in [[0, 0], [1, 0], [0, 1], [1, 1]]:
			var e := _expected(main, cell[0], cell[1], Paging.TYPES_FAR)
			for k in e:
				e2 += int(e[k])
		var s1 := 0
		for k in e1:
			s1 += int(e1[k])
		check(int(n1.get_meta("mw_paged_instances")) == s1, "kawałek 1 komórki: z pojemnikami (%d/%d)" % [int(n1.get_meta("mw_paged_instances")), s1])
		check(int(n2.get_meta("mw_paged_instances")) == e2, "kawałek 2×2: bez pojemników (typeFilter far) (%d/%d)" % [int(n2.get_meta("mw_paged_instances")), e2])
		n1.free()
		n2.free()
	# odrzucanie małych obiektów z daleka
	var far := Vector3(0.5 * MWCoords.CELL_SIZE, 300.0 * MWCoords.CELL_SIZE, 0)
	var nf: Node3D = pg.build(Vector2i(0, 1), 1, far)
	var paged_far := int(nf.get_meta("mw_paged_instances", 0))
	check(paged_far < n_exp, "z daleka małe obiekty odrzucone (%d < %d)" % [paged_far, n_exp])
	var ms: float = pg.min_size * pg.min_size_merge_factor
	var kept_ok := true
	for r in refs:
		var rad: float = float(pg.model_info(r[0]).radius) * MWCoords.UNITS_PER_METER * (r[2] as Transform3D).basis.get_scale().x
		var d := MWCoords.godot_to_mw((r[2] as Transform3D).origin).distance_to(far)
		if rad >= d * ms:
			kept_ok = false                          # na tej odległości żaden obiekt syntetyczny nie jest dość duży
	check(kept_ok == (paged_far == 0), "próg: promień × skala ≥ odległość × min size × merge factor")
	nf.free()
	# wyłączony obiekt (Disable) – pominięty
	var sid := String(refs[0][3])
	main.state.set_enabled(sid, false)
	var nd: Node3D = pg.build(Vector2i(0, 1), 1, near)
	check(int(nd.get_meta("mw_paged_instances")) == n_exp - 1, "wyłączony obiekt pominięty (%d)" % int(nd.get_meta("mw_paged_instances")))
	nd.free()
	if main.state.has_method("set_enabled"):
		main.state.set_enabled(sid, true)
	# w dalekim terenie: obiekty po terenie, osobno od zszywania
	var dl = DL.new()
	main.add_child(dl)
	if dl.setup(main.db.data_root):
		dl.paging = pg
		dl.view_distance = 4.0 * MWCoords.CELL_SIZE
		dl.update_view(MWCoords.mw_to_godot(Vector3(-3.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 0)), Vector4i(-5, -1, -2, 2), true)
		check(dl.object_keys().is_empty() and dl.pending() > 0, "wymuszona aktualizacja: teren od razu, obiekty w kolejce")
		for i in 200:
			await process_frame
			if dl.pending() == 0:
				break
		check(dl.object_keys().size() == dl.chunk_keys().size(), "obiekty dla każdego kawałka (%d/%d)" % [dl.object_keys().size(), dl.chunk_keys().size()])
		var sum := 0
		for k in dl.object_keys():
			for g in pg._chunk_groups[k]:
				sum += (pg._chunk_groups[k][g] as Array).size()
		check(pg.batch_instances() == sum and pg.batch_root.get_child_count() > 0,
			"wspólne MultiMesh: jedna instancja na obiekt ze wszystkich kawałków (%d/%d)" % [pg.batch_instances(), sum])
		var models_n := {}
		for k in dl.object_keys():
			for g in pg._chunk_groups[k]:
				models_n[g] = true
		var parts_n := 0
		for g in models_n:
			parts_n += (pg.model_info(g).parts as Array).size()
		check(pg.batch_root.get_child_count() == parts_n, "MultiMesh na część modelu, nie na kawałek (%d/%d)" % [pg.batch_root.get_child_count(), parts_n])
		# zmiana punktu widzenia poza dane: kawałki i ich obiekty usunięte
		dl.update_view(MWCoords.mw_to_godot(Vector3(-40.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 0)), Vector4i(-42, -1, -39, 2), true)
		await _frames(3)
		check(dl.object_keys().is_empty() and pg.batch_instances() == 0, "kawałki poza widokiem – obiekty usunięte")
		dl.queue_free()
	print("RESULT ", JSON.stringify({"test": "object_paging", "checks": checks, "failures": failures,
		"report": {"stats": pg.stats}}))
	quit(1 if not failures.is_empty() else 0)
