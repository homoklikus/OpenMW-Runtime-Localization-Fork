extends SceneTree
## Przedmioty i części ciała ustawione w świecie nie mają ciała fizycznego (Class::insertObject – tylko drzwi, aktywatory,
## pojemniki, światła nienoszone i statyki); celownik i kursor je trafiają (promień renderera), tak samo rośliny NC.
## godot --headless --path godot -s res://tests/test_item_solidity.gd -- --data=WYNIKI(aktorzy) --scripts=0

const MWCoords := preload("res://scripts/mw/mw_coords.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var at := Vector3(0, 500, 0)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(at + Vector3(0, 0.2, 2.5), at + Vector3(0, 0.2, 0))
	var glb := String(main.db.get_object("synth_crate").get("glb", ""))
	check(not glb.is_empty(), "model skrzyni testowej")
	main.db._objects["t_body_ref"] = {"type": "BODY", "id": "T_Body_Ref", "glb": glb}
	main.db._objects["t_carry"] = {"type": "LIGH", "id": "T_Carry", "glb": glb, "light": {"radius": 64, "flags": 2, "color": [255, 255, 255]}}
	main.db._objects["t_lamp"] = {"type": "LIGH", "id": "T_Lamp", "glb": glb, "light": {"radius": 64, "flags": 0, "color": [255, 255, 255]}}
	main.db._objects["t_static"] = {"type": "STAT", "id": "T_Static", "glb": glb}
	var solid := {"synth_crate": false, "t_body_ref": false, "t_carry": false, "t_lamp": true, "t_static": true}
	var k := 0
	for base in solid:
		k += 1
		var n: Node3D = main.builder.build_ref({"base": base, "sid": "test#%d" % k,
			"mw": {"pos": [0, 0, 0], "rot": [0, 0, 0], "scale": 1.0},
			"godot": {"origin": [0, 0, 0], "quat": [0, 0, 0, 1], "scale": 1.0}})
		root.add_child(n)
		n.global_position = at
		await physics_frame
		await physics_frame
		var space := cam.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, at - Vector3(0, -0.2, 2.0), MWCoords.MASK_WORLD)
		check(space.intersect_ray(q).is_empty() != bool(solid[base]), "%s: promień świata %s" % [base, "trafia" if solid[base] else "przechodzi"])
		check(MWTravel.pick(cam) == n, "%s: celownik trafia obiekt" % base)
		var body := CharacterBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = SphereShape3D.new()
		(cs.shape as SphereShape3D).radius = 0.1
		body.add_child(cs)
		root.add_child(body)
		body.global_position = cam.global_position
		check((body.move_and_collide(Vector3(0, 0, -2.4), true) != null) == bool(solid[base]), "%s: ruch postaci" % base)
		body.free()
		n.free()
	# roślina-pojemnik z flagą NC (np. trama, grzyby): bez kolizji, ale do zebrania celownikiem
	var plant := Node3D.new()
	plant.set_meta("mw_sid", "test#nc")
	var sb := StaticBody3D.new()
	sb.collision_layer = MWCoords.LAYER_VISUAL_ONLY
	var c2 := CollisionShape3D.new()
	c2.shape = BoxShape3D.new()
	sb.add_child(c2)
	plant.add_child(sb)
	root.add_child(plant)
	plant.global_position = at
	await physics_frame
	await physics_frame
	check(MWTravel.pick(cam) == plant, "roślina NC: celownik trafia")
	# część ciała jako referencja: obiekt świata bez typu Lua (types[...] == nil), bez podpowiedzi
	var bp: Node3D = main.builder.build_ref({"base": "t_body_ref", "sid": "test#b",
		"mw": {"pos": [0, 0, 0], "rot": [0, 0, 0], "scale": 1.0},
		"godot": {"origin": [0, 0, 0], "quat": [0, 0, 0, 1], "scale": 1.0}})
	check(main.interaction.kind_of(bp) == "", "część ciała: bez aktywacji")
	bp.free()
	plant.free()
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() else 0)
