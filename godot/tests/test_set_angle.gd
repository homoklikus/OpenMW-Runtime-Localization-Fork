extends SceneTree
## Etap 10 (3.2): SetAngle w osiach X/Y (OpSetAngle → World::rotateObject). Osie x/y/z – odwrócona kolejność
## obrotu węzła (makeInversedOrderObjectOsgQuat), u/v/w – zwykła (makeOsgQuat); kolejność zostaje na węźle do
## ponownego wczytania (addObject: zwykła); aktor: X ±90°, Y/Z normalizowane, węzeł tylko wokół Z; gracz: X –
## pochylenie kamery. GetAngle zwraca zapisane kąty.
## godot --headless --path godot -s res://tests/test_set_angle.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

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

static func _basis_eq(a: Basis, b: Basis) -> bool:
	return a.x.is_equal_approx(b.x) and a.y.is_equal_approx(b.y) and a.z.is_equal_approx(b.z)

func _rot(main, sid: String) -> Vector3:
	var m: Dictionary = main.state.refs[sid].mw
	return Vector3(m.rot[0], m.rot[1], m.rot[2])

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var vm = main.scripts
	var con = main.console
	var ex := func(cmd: String) -> void:
		con.execute(cmd)
	var get_angle := func(id: String, ax: String) -> float:
		return float(main.script_host.script_get_transform(vm.resolve(id), "getangle", {"x": 0, "y": 1, "z": 2}[ax]))

	# --- obiekt (skrzynia)
	var t: Dictionary = vm.resolve("synth_chest")
	check(t.get("node") != null, "skrzynia wczytana")
	if t.get("node") == null:
		_finish()
		return
	var sid := String(t.sid)
	ex.call("synth_chest->SetAngle w 90")
	var n: Node3D = vm.resolve("synth_chest").node
	check(is_equal_approx(get_angle.call("synth_chest", "z"), 90.0), "GetAngle z po SetAngle w 90 (%.2f)" % get_angle.call("synth_chest", "z"))
	check(_basis_eq(n.basis.orthonormalized(), MWCoords.mw_rot_to_basis(_rot(main, sid))), "w: zwykła kolejność (ZYX)")
	check(not n.has_meta("mw_rot_inverse"), "w: bez znacznika odwróconej kolejności")
	ex.call("synth_chest->SetAngle x 30")
	n = vm.resolve("synth_chest").node
	var r := _rot(main, sid)
	check(is_equal_approx(get_angle.call("synth_chest", "x"), 30.0) and is_equal_approx(get_angle.call("synth_chest", "z"), 90.0),
		"GetAngle x 30, z bez zmian (%.2f, %.2f)" % [get_angle.call("synth_chest", "x"), get_angle.call("synth_chest", "z")])
	check(_basis_eq(n.basis.orthonormalized(), MWCoords.mw_rot_to_basis_inverse(r)), "x: odwrócona kolejność obrotu węzła")
	check(not _basis_eq(MWCoords.mw_rot_to_basis_inverse(r), MWCoords.mw_rot_to_basis(r)), "kolejności dają różne obroty (x 30, z 90)")
	ex.call("synth_chest->SetAngle y -20")
	n = vm.resolve("synth_chest").node
	r = _rot(main, sid)
	check(is_equal_approx(get_angle.call("synth_chest", "y"), -20.0), "GetAngle y −20 (%.2f)" % get_angle.call("synth_chest", "y"))
	check(_basis_eq(n.basis.orthonormalized(), MWCoords.mw_rot_to_basis_inverse(r)), "y: odwrócona kolejność")
	# inna zmiana stanu (SetPos) przebudowuje węzeł – obrót w tej kolejności zostaje
	ex.call("synth_chest->SetPos z %f" % (MWCoords.godot_to_mw(n.global_position).z + 10.0))
	n = vm.resolve("synth_chest").node
	check(_basis_eq(n.basis.orthonormalized(), MWCoords.mw_rot_to_basis_inverse(r)), "po SetPos nadal odwrócona kolejność")
	# ponowne wczytanie (addObject) – zwykła kolejność z zapisanych kątów
	var fresh: Node3D = null
	for key in main.loaded:
		for rr in main.db.get_cell(key).get("refs", []):
			if String(rr.get("sid", "")) == sid:
				fresh = main.builder.build_ref(main.state.apply_to_ref(rr))
	check(fresh != null and _basis_eq(fresh.basis.orthonormalized(), MWCoords.mw_rot_to_basis(r)), "nowy węzeł (wczytanie): zwykła kolejność")
	if fresh != null:
		fresh.free()
	ex.call("synth_chest->SetAngle u 30")
	n = vm.resolve("synth_chest").node
	r = _rot(main, sid)
	check(_basis_eq(n.basis.orthonormalized(), MWCoords.mw_rot_to_basis(r)) and not n.has_meta("mw_rot_inverse"), "u: zwykła kolejność")
	var before := _rot(main, sid)
	ex.call("synth_chest->SetAngle q 45")
	check(_rot(main, sid).is_equal_approx(before), "nieznana oś – bez zmian")

	# --- NPC
	var v: Dictionary = vm.resolve("synth_villager")
	check(v.get("node") != null, "NPC wczytany")
	if v.get("node") != null:
		ex.call("synth_villager->SetAngle x 45")
		var nv: Node3D = vm.resolve("synth_villager").node
		check(is_equal_approx(get_angle.call("synth_villager", "x"), 45.0), "NPC: GetAngle x 45 (%.2f)" % get_angle.call("synth_villager", "x"))
		check(nv.basis.orthonormalized().y.is_equal_approx(Vector3.UP), "NPC: węzeł obrócony tylko wokół Z (pion zachowany)")
		ex.call("synth_villager->SetAngle x 120")
		check(is_equal_approx(get_angle.call("synth_villager", "x"), 90.0), "NPC: X ograniczone do 90 (%.2f)" % get_angle.call("synth_villager", "x"))
		ex.call("synth_villager->SetAngle z 270")
		nv = vm.resolve("synth_villager").node
		check(is_equal_approx(get_angle.call("synth_villager", "z"), -90.0), "NPC: Z znormalizowane 270 → −90 (%.2f)" % get_angle.call("synth_villager", "z"))
		check(is_equal_approx(nv.rotation.y, deg_to_rad(90.0)), "NPC: obrót węzła z kąta Z (%.3f)" % nv.rotation.y)

	# --- gracz
	ex.call("player->SetAngle x 20")
	var cam := main.player.get_node("Camera3D") as Node3D
	check(is_equal_approx(cam.rotation.x, -deg_to_rad(20.0)), "gracz: X – pochylenie kamery (%.3f)" % cam.rotation.x)
	check(is_equal_approx(get_angle.call("player", "x"), 20.0), "gracz: GetAngle x 20 (%.2f)" % get_angle.call("player", "x"))
	ex.call("player->SetAngle x -150")
	check(is_equal_approx(get_angle.call("player", "x"), -90.0), "gracz: X ograniczone do −90 (%.2f)" % get_angle.call("player", "x"))
	ex.call("player->SetAngle z 45")
	check(is_equal_approx(main.player.rotation.y, -deg_to_rad(45.0)) and is_equal_approx(get_angle.call("player", "z"), 45.0),
		"gracz: Z – obrót (%.3f)" % main.player.rotation.y)
	check(vm.report().get("unsupported", {}).get("setangle x/y", 0) == 0 if vm.report().get("unsupported") is Dictionary else true,
		"SetAngle x/y nie jest już zgłaszane jako nieobsługiwane")
	_finish()

func _finish() -> void:
	print("test_set_angle: %d sprawdzeń, %d błędów" % [checks, failures.size()])
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "set_angle"}))         # run_tests.sh
	quit(1 if failures.size() > 0 else 0)
