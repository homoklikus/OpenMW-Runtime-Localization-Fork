extends SceneTree
## Węzły NIF liczone co klatkę (MWNifNode, OpenMW 0.52): NiLODNode, NiLookAtController, NiRollController.
## godot --headless --path godot -s res://tests/test_nif_nodes.gd -- --data=KATALOG (dane syntetyczne)

const NifNode := preload("res://scripts/mw/mw_nif_node.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func by_mw(n: Node, name: String) -> Node:
	if String(MWModelCache.extras_of(n).get("mw_name", "")) == name:
		return n
	for c in n.get_children():
		var r := by_mw(c, name)
		if r != null:
			return r
	return null

func _run() -> void:
	var data := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--data="):
			data = a.substr(7)
	# zakresy: wygrywa ostatnie dziecko z pasującym zakresem (nakładanie jak NiLODNode, nie osg::LOD)
	var lv := [[0.0, 20.0], [10.0, 50.0]]
	check(MWNative.lod_child(lv, 5.0) == 0 and MWNative.lod_child(lv, 15.0) == 1 and MWNative.lod_child(lv, 60.0) == -1, "LOD: ostatni pasujący zakres")
	# LookAt: bez znaczników oś x od celu; odwrócenie – ku celowi; oś y MW = −Z Godota
	var d := Vector3(3, 0, 0)
	check((NifNode.look_basis(d, 0) as Basis).x.distance_to(Vector3(-1, 0, 0)) < 1e-5, "LookAt: oś x od celu")
	check((NifNode.look_basis(d, 1) as Basis).x.distance_to(Vector3(1, 0, 0)) < 1e-5, "LookAt: odwrócenie – ku celowi")
	var by: Basis = NifNode.look_basis(d, 3)
	check((-by.z).distance_to(Vector3(1, 0, 0)) < 1e-5 and by.y.distance_to(Vector3.UP) < 1e-5 and absf(by.determinant() - 1.0) < 1e-5, "LookAt: oś y ku celowi, góra – pion (%s)" % by)
	check(NifNode.look_basis(Vector3.UP, 0) == null, "LookAt: kierunek pionowy – bez zmiany")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var cache := MWModelCache.new(data)
	var m := cache.instantiate("meshes/synth/hard_nodes.glb")
	check(m != null, "hard_nodes.glb wczytany")
	if m != null:
		root.add_child(m)
		var lod := by_mw(m, "LOD") as Node3D
		var c0 := by_mw(m, "tri lod0") as Node3D
		var c1 := by_mw(m, "tri lod1") as Node3D
		var u := 1.0 / MWCoords.UNITS_PER_METER
		for t in [[500.0, true, false], [2000.0, false, true], [9000.0, false, false]]:
			cam.global_position = lod.global_position + Vector3(0, 0, float(t[0]) * u)
			await process_frame
			await process_frame
			check(c0.visible == t[1] and c1.visible == t[2], "NiLODNode w odległości %s j.: %s %s" % [t[0], c0.visible, c1.visible])
	var h := cache.instantiate("meshes/synth/hard_controllers.glb")
	if h != null:
		root.add_child(h)
		var look := by_mw(h, "LookNode") as Node3D
		var pn := by_mw(h, "PathNode") as Node3D
		var rn := by_mw(h, "RollNode") as Node3D
		look.global_position = pn.global_position + Vector3(1, 0, 2)
		await process_frame
		await process_frame
		var dir := (pn.global_position - look.global_position).normalized()
		var x := look.global_basis.x.normalized()
		check(x.distance_to(-dir) < 0.05, "NiLookAtController: oś x od celu (%s / %s)" % [x, -dir])
		var q0 := rn.quaternion
		await create_timer(0.3).timeout
		check(rn.quaternion.angle_to(q0) > 0.01 and absf(rn.basis.y.normalized().y - 1.0) < 1e-3, "NiRollController: obrót wokół osi z węzła")
	else:
		check(false, "hard_controllers.glb wczytany")
	print("RESULT ", JSON.stringify({"test": "nif_nodes", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
