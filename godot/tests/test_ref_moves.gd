extends SceneTree
## Audyt 2026-12: obiekty utworzone w grze (PlaceItem/PlaceAt) i ruch referencji (transformationextensions.cpp):
## SetPos/SetAngle/Rotate/SetScale/Disable/SetDelete na obiekcie dynamicznym, GetStartingPos/Angle i SetAtStart, stan
## po ponownej budowie komórki, Position/PositionCell NPC (stopnie → radiany dwa razy, OpenMW 0.52), aktor przechodzący między komórkami
## (World::moveObject), towarzysze przez drzwi (ActionTeleport::getFollowers), ruch × waga rasy, czary obszarowe
## „dotyk”/„na siebie”, tryb boga.
## godot --headless --path godot -s res://tests/test_ref_moves.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

var failures: Array[String] = []
var checks := 0
var main
var vm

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

func ex(cmd: String) -> void:
	main.console.execute(cmd)

func q(id: String, fname: String, ax: String) -> float:
	return float(main.script_host.script_get_transform(vm.resolve(id), fname, {"x": 0, "y": 1, "z": 2}[ax]))

static func near(a: float, b: float, e := 0.05) -> bool:
	return absf(a - b) <= e

func _cell_of(n: Node) -> String:
	return String(main.script_host._cell_key_of(n))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	vm = main.scripts
	const IT := "synth_helm"

	# --- obiekt utworzony w grze
	ex("PlaceItem %s 2400 2500 900 45" % IT)
	var t: Dictionary = vm.resolve(IT)
	check(t.get("node") != null and String(t.get("sid", "")).begins_with("dyn#"), "PlaceItem: węzeł obiektu (%s)" % t.get("sid", ""))
	if t.get("node") == null:
		_finish()
		return
	var sid := String(t.sid)
	check(near(q(IT, "getangle", "z"), 45.0), "PlaceItem: GetAngle z 45 (%.2f)" % q(IT, "getangle", "z"))
	ex("%s->SetPos x 2410" % IT)
	ex("%s->SetPos z 950" % IT)
	check(near(q(IT, "getpos", "x"), 2410) and near(q(IT, "getpos", "z"), 950), "SetPos obiektu z gry (%.1f, %.1f)" % [q(IT, "getpos", "x"), q(IT, "getpos", "z")])
	ex("%s->SetAngle z 100" % IT)
	check(near(q(IT, "getangle", "z"), 100.0) and near(q(IT, "getstartingangle", "z"), 45.0), "SetAngle 100, GetStartingAngle 45 (%.1f)" % q(IT, "getstartingangle", "z"))
	check(near(q(IT, "getstartingpos", "x"), 2400), "GetStartingPos – miejsce utworzenia (%.1f)" % q(IT, "getstartingpos", "x"))
	vm.delta = 0.5
	vm._call(IT, "rotate", [["str", "x"], ["num", 40.0]], _ctx())
	check(near(q(IT, "getangle", "x"), 20.0) and near(q(IT, "getangle", "z"), 100.0), "Rotate x 40 × 0,5 s – kąt zapisany (%.2f)" % q(IT, "getangle", "x"))
	var n: Node3D = vm.resolve(IT).node
	check(n.basis.orthonormalized().is_equal_approx(MWCoords.mw_rot_to_basis(Vector3(deg_to_rad(20), 0, deg_to_rad(100)))), "Rotate: węzeł w zwykłej kolejności obrotów")
	var before := n.global_basis
	vm._call(IT, "rotateworld", [["str", "z"], ["num", 60.0]], _ctx())
	n = vm.resolve(IT).node
	check(not n.global_basis.is_equal_approx(before) and near(q(IT, "getangle", "z"), 100.0), "RotateWorld: tylko węzeł, kąty bez zmian")
	ex("%s->SetScale 2" % IT)
	n = vm.resolve(IT).node
	check(near(n.basis.get_scale().x, 2.0) and near(float(vm._call(IT, "getscale", [], _ctx())), 2.0), "SetScale: skala węzła (%.2f)" % n.basis.get_scale().x)
	check(near(MWCoords.godot_to_mw(n.global_position).x, 2410), "po SetScale położenie zostaje")
	# ponowna budowa komórki (wyładowanie i wczytanie): stan gry obiektu
	var key := _cell_of(n)
	var node_at := func() -> Node3D:
		for r in main.state.dynamic_refs(key):
			if String(r.sid) == sid:
				return main.builder.build_ref(r)
		return null
	var fresh: Node3D = node_at.call()
	check(fresh != null and near(MWCoords.godot_to_mw(fresh.position).x, 2410) and near(fresh.basis.get_scale().x, 2.0), "po wczytaniu komórki: położenie i skala ze stanu gry")
	fresh.free()
	ex("%s->SetAtStart" % IT)
	check(near(q(IT, "getpos", "x"), 2400) and near(q(IT, "getangle", "z"), 45.0) and near(q(IT, "getangle", "x"), 0.0), "SetAtStart: położenie i obrót z utworzenia (%.1f, %.1f)" % [q(IT, "getpos", "x"), q(IT, "getangle", "z")])
	ex("%s->Disable" % IT)
	check(bool(vm.resolve(IT).node.get_meta("mw_disabled", false)), "Disable obiektu z gry: węzeł bez modelu")
	ex("%s->Enable" % IT)
	check(not bool(vm.resolve(IT).node.get_meta("mw_disabled", false)), "Enable obiektu z gry")
	ex("%s->SetDelete 1" % IT)
	check(String(vm.resolve(IT).get("sid", "")) != sid, "SetDelete: obiekt nie jest już znajdowany")

	# --- Position NPC: obrót 5400 → rad(5400) = 94,25° (Morrowind.exe, OpenMW 0.52; wcześniej minuty); SetPos bez zmiany obrotu i pod terenem – na teren
	var vil: CharacterBody3D = vm.resolve("synth_villager").node
	var vsid := String(vil.get_meta("mw_sid"))
	ex("synth_villager->Position 2500 2600 900 5400")
	vil = vm.resolve("synth_villager").node
	check(near(q("synth_villager", "getangle", "z"), 94.2478, 0.05), "Position NPC: 5400 → 94,25° (%.2f)" % q("synth_villager", "getangle", "z"))
	check(near(q("synth_villager", "getpos", "x"), 2500, 1.0), "Position NPC: x (%.1f)" % q("synth_villager", "getpos", "x"))
	ex("synth_villager->SetPos z -5000")
	check(q("synth_villager", "getpos", "z") > -1000.0, "SetPos z aktora: nie niżej niż teren (%.1f)" % q("synth_villager", "getpos", "z"))

	# --- aktor przechodzi do sąsiedniej komórki
	vil = vm.resolve("synth_villager").node
	var from := _cell_of(vil)
	vil.global_position = MWCoords.mw_to_godot(Vector3(2500, 8192 + 300, 900))
	main.migrate_actors()
	vil = main.ref_node(vsid)
	check(from == "ext:0,0" and vil != null and _cell_of(vil) == "ext:0,1", "aktor w nowej komórce (%s → %s)" % [from, _cell_of(vil)])
	check(main.state.moved_cell(vsid) == "ext:0,1", "stan gry: komórka aktora")
	var dup := 0
	for r in main.state.moved_refs("ext:0,1"):
		dup += 1 if String(r.sid) == vsid else 0
	check(dup == 1, "aktor wczytuje się z nową komórką")
	vil.global_position = MWCoords.mw_to_godot(Vector3(2500, 2600, 900))
	main.migrate_actors()
	vil = main.ref_node(vsid)
	check(vil != null and _cell_of(vil) == "ext:0,0" and main.state.moved_cell(vsid) == "", "powrót do komórki z danych (bez podwójnej referencji)")

	# --- towarzysze przez drzwi
	main.player.global_position = MWCoords.mw_to_godot(Vector3(2400, 2500, 900))
	var fol0: Array = main.followers(true)
	check(fol0.is_empty(), "bez AiFollow nikt nie idzie (%s)" % [fol0])
	ex("synth_villager->AIFollow player 0 0 0 0")
	check(vsid in main.followers(true), "AiFollow: towarzysz idzie przez drzwi")
	vm.set_local_value(vsid, "stayoutside", 1.0)
	check(not vsid in main.followers(false) and vsid in main.followers(true), "StayOutside: nie wchodzi do wnętrza")
	vm.set_local_value(vsid, "stayoutside", 0.0)
	main.teleport_followers([vsid], "int:synthville, test house", Vector3(0, 0, 0))
	check(main.state.moved_cell(vsid) == "int:synthville, test house" and main.ref_node(vsid) == null, "towarzysz przeniesiony do wnętrza")
	main.move_ref_to_cell(vsid, "ext:0,0", Vector3(2500, 2600, 900), Vector3.ZERO)
	await _frames(2)
	vil = main.ref_node(vsid)
	check(vil != null and main.state.moved_cell(vsid) == "", "i z powrotem")

	# --- waga rasy: ruch poziomy
	var vf: Dictionary = main.combat.fighter_of(vil)
	var w: float = main.magic.race_weight(vf)
	main.magic.apply_movement(vf, vil)
	check(near(vil.move_scale, w * vil.basis.get_scale().x), "mnożnik ruchu NPC = waga rasy × skala (%.2f)" % vil.move_scale)

	# --- czar „dotyk” z obszarem: cel i aktor obok (nie rzucający)
	var pf: Dictionary = main.combat.player_fighter()
	main.player.global_position = vil.global_position + Vector3(1.0, 0, 0)
	var list := [{"effect": 14, "skill": -1, "attribute": -1, "range": 1, "area": 10, "duration": 1, "min": 5, "max": 5}]
	var spells0: int = main.magic.active(vf).size()
	var pl0: int = main.magic.active(pf).size()
	main.magic.explode(list, 1, vil.global_position, {}, {}, {"id": "test_area", "name": "t", "kind": "spell"})
	check(main.magic.active(vf).size() == spells0 + 1 and main.magic.active(pf).size() == pl0 + 1, "obszar: wszyscy aktorzy w promieniu")
	main.magic.explode(list, 1, vil.global_position, pf, {}, {"id": "test_area2", "name": "t", "kind": "spell"})
	check(main.magic.active(vf).size() == spells0 + 2 and main.magic.active(pf).size() == pl0 + 1, "obszar: bez rzucającego")
	main.magic.explode(list, 0, vil.global_position, pf, {}, {"id": "test_area3", "name": "t", "kind": "spell"})
	check(main.magic.active(vf).size() == spells0 + 2, "obszar: tylko efekty danego zasięgu")

	# --- tryb boga: paraliż i obciążenie
	main.god_mode = true
	check(main.magic.god(pf) and not main.magic.god(vf), "tryb boga dotyczy gracza")
	main.god_mode = false
	_finish()

func _ctx():
	var c = vm.Ctx.new()
	c.scr = "console"
	return c

func _finish() -> void:
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "test": "ref_moves"}))
	quit(1 if failures.size() > 0 else 0)
