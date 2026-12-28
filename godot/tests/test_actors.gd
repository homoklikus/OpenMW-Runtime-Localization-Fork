extends SceneTree
## Etap 2: NPC złożeni z części ciała (szkielet, skinning, części sztywne, lustro lewej strony, zastępcze męskie
## części dla kobiet, pomijanie „1st”), animacja bezczynności NPC i stworzeń.
## godot --headless --path godot -s res://tests/test_actors.gd -- --data=WYNIKI

var failures: Array[String] = []
var checks := 0
var cell: Node3D
var builder
var frames := 0
var rest_arm: Quaternion

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return ""

func _all(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children():
		_all(c, out)

func _actor(kind: String, base: String) -> Node3D:
	for r in cell.get_node("Refs").get_children():
		if r.get_meta("mw_actor", "") == kind and String(r.get_meta("mw_base", "")) == base:
			return r
	return null

func _initialize() -> void:
	var data := arg("data")
	var db := MWWorldDB.new(data)
	var models := MWModelCache.new(data)
	builder = MWCellBuilder.new(db, models)
	builder.state = load("res://scripts/mw/mw_game_state.gd").new()
	builder.state.seed = 1234
	check(builder.actors.available(), "rekordy aktorów dostępne")
	cell = builder.build_cell("ext:0,0")
	root.add_child(cell)
	var m := _actor("npc", "synth_villager")
	var f := _actor("npc", "synth_villager_f")
	var c := _actor("creature", "synth_creature")
	check(m != null and f != null and c != null, "NPC (mężczyzna, kobieta) i stworzenie zbudowane")
	if m == null or f == null:
		return
	check(m is CharacterBody3D and m.kind == "npc" and m.record_id == "synth_villager" and m.sid != "",
			"NPC jako MWActor (rodzaj, rekord, sid)")
	check(c is CharacterBody3D and c.kind == "creature" and not m.is_physics_processing(), "stworzenie jako MWActor, bez AI")
	var sk := m.get_node_or_null("Model/Skeleton") as Skeleton3D
	check(sk != null and sk.find_bone("Bip01") >= 0 and sk.find_bone("Head") >= 0 and sk.find_bone("Left Forearm") >= 0,
			"szkielet: Skeleton3D z kośćmi Bip01 i węzłami mocowania")
	var nodes := []
	_all(m, nodes)
	var names := nodes.map(func(n): return String(n.name))
	check(not names.has("Tri Mannequin"), "manekin szkieletu pominięty")
	var skinned := nodes.filter(func(n): return n is MeshInstance3D and n.skin != null)
	check(skinned.map(func(n): return String(n.name)).filter(func(s): return s in ["Tri Chest", "Tri Left Hand 0", "Tri Right Hand 0"]).size() == 3,
			"części ze skinningiem przepięte (tułów, dłonie): %s" % [skinned.map(func(n): return n.name)])
	for mi in skinned:
		check(mi.get_node_or_null(mi.skeleton) == sk, "skóra %s wskazuje szkielet NPC" % mi.name)
		for i in mi.skin.get_bind_count():
			check(sk.find_bone(mi.skin.get_bind_name(i)) >= 0, "kość wiązania %s istnieje" % mi.skin.get_bind_name(i))
	var att := nodes.filter(func(n): return n is BoneAttachment3D)
	var by_bone := {}
	for a in att:
		by_bone[a.bone_name] = by_bone.get(a.bone_name, []) + [a]
	check(by_bone.get("Head", []).size() == 2, "głowa i włosy na kości Head (%s)" % [by_bone.keys()])
	check(by_bone.has("Left Forearm") and by_bone["Left Forearm"][0].get_child(0).scale.x < 0.0, "lewe przedramię odbite (skala X −1)")
	check(by_bone.has("Right Forearm") and by_bone["Right Forearm"][0].get_child(0).scale.x > 0.0, "prawe przedramię bez odbicia")
	check(not by_bone.has("Right Hand") and not by_bone.has("Left Hand"), "część „1st” pominięta w 3. osobie")
	# kobieta: żeński tułów (szerszy), dłonie i przedramiona – męskie zastępcze
	var fn := []
	_all(f, fn)
	var fchest = fn.filter(func(n): return n is MeshInstance3D and String(n.name) == "Tri Chest")
	check(fchest.size() == 1 and fchest[0].mesh.get_aabb().size.x > 0.45, "kobieta: żeński tułów")
	check(fn.filter(func(n): return n is MeshInstance3D and String(n.name) == "Tri Left Hand 0").size() == 1,
			"kobieta: męskie dłonie jako zastępcze")
	# etap 2c: ekwipunek (autoEquip + priorytety części jak w OpenMW)
	var g := _actor("npc", "synth_guard")
	check(g != null, "strażnik zbudowany")
	if g:
		var gn := []
		_all(g, gn)
		var meshes := gn.filter(func(n): return n is MeshInstance3D).map(func(n): return String(n.name))
		check("Tri A_Synth_Helm" in meshes and not "Tri B_N_Synth_M_Hair_01" in meshes, "hełm zamiast włosów: %s" % [meshes])
		check("Tri B_N_Synth_M_Head_01" in meshes, "głowa pod otwartym hełmem")
		check("Tri A_Synth_Cuirass" in meshes and not "Tri Chest" in meshes, "napierśnik zastępuje tułów")
		check(not "Tri C_Synth_Shirt_Fine" in meshes and not "Tri C_Synth_Shirt_Cheap" in meshes,
				"koszula pod napierśnikiem (zbroja ma wyższy priorytet)")
		check(not "Tri A_Synth_Greaves" in meshes, "nagolenniki gorsze niż brak zbroi – niezałożone")
		check("Tri A_Synth_Shield" in meshes, "tarcza (model przedmiotu) w lewej ręce")
		check(not "Tri W_Synth_Sword" in meshes, "broń schowana (bez pochwy w szkielecie – niewidoczna)")
		var shield_att := gn.filter(func(n): return n is BoneAttachment3D and n.bone_name == "Shield Bone")
		check(shield_att.size() == 1, "tarcza na kości Shield Bone")
		var eq: Dictionary = builder.actors.equipment.auto_equip(builder.actors.record("npc", "synth_guard"))
		var rings: Dictionary = builder.actors.equipment.auto_equip(builder.actors.record("npc", "synth_guard"), [{"id": "synth_plain_ring", "count": 2}])
		var one: Dictionary = builder.actors.equipment.auto_equip(builder.actors.record("npc", "synth_guard"), [{"id": "synth_plain_ring", "count": 1}])
		check(rings.size() == 2 and one.size() == 1, "dwa takie same pierścienie – na obu dłoniach (%s / %s)" % [rings.keys(), one.keys()])
		check(eq.has(8) and eq[8].id == "synth_shirt_fine", "najcenniejsza koszula w slocie (%s)" % [eq.get(8, {}).get("id", "")])
		check(eq.has(16) and eq[16].id == "synth_sword", "miecz w prawej ręce (slot)")
		# etap 3: hełm z listy poziomowanej (MWInventory), pochodnia po zmroku zamiast tarczy
		var inv = builder.actors.inventory
		check(inv != null, "MWInventory utworzony przy budowie NPC")
		var gitems: Array = inv.contents(String(g.get_meta("mw_sid")), builder.actors.record("npc", "synth_guard"))
		check(gitems.any(func(e): return e.id == "synth_helm") and not gitems.any(func(e): return e.id == "synth_cuirass" and e.count > 1),
				"lista poziomowana na poziomie 1: hełm (nie napierśnik z poz. 30): %s" % [gitems])
		builder.actors.torches = true
		var tm: Node3D = builder.actors.build_npc("synth_guard", 1, String(g.get_meta("mw_sid")))
		var tn := []
		_all(tm, tn)
		var tnames := tn.filter(func(n): return n is MeshInstance3D).map(func(n): return String(n.name))
		check("Tri L_Synth_Torch" in tnames and not "Tri A_Synth_Shield" in tnames and tn.any(func(n): return n is OmniLight3D),
				"po zmroku: pochodnia ze światłem zamiast tarczy (%s)" % [tnames])
		tm.free()
		builder.actors.torches = false
		_test_inventory(inv)
	var ap := m.get_node("Model/MWAnimations") as AnimationPlayer
	check(ap.is_playing() and ap.current_animation == "idle", "NPC: bezczynność w pętli (%s)" % ap.current_animation)
	var cap := c.get_node("Model").find_children("MWAnimations", "AnimationPlayer", true, false)
	check(cap.size() > 0 and (cap[0] as AnimationPlayer).is_playing() and (cap[0] as AnimationPlayer).current_animation == "idle",
			"stworzenie: animacja bezczynności")
	rest_arm = sk.get_bone_rest(sk.find_bone("Bip01 L UpperArm")).basis.get_rotation_quaternion()

## Etap 3: zawartość pojemnika (listy poziomowane jak OpenMW), determinizm, przenoszenie do GameState.
func _test_inventory(inv) -> void:
	var chest: Dictionary = builder.actors.record("container", "synth_chest")
	check(not chest.is_empty(), "rekord pojemnika")
	var a: Array = inv.base_contents(chest, "mwg_actors.esp#9005")
	var b: Array = inv.base_contents(chest, "mwg_actors.esp#9005")
	check(a == b, "losowanie list deterministyczne dla sid i ziarna")
	var by := {}
	for e in a:
		by[e.id] = e.count
	# 2 łyżki + „każdy”×3 z {łyżka, lista→koszula} (wszystkie poziomy); „nigdy” (100% brak); nieistniejący – pominięty
	var spoons := int(by.get("misc_synth_spoon", 0))
	var shirts := int(by.get("synth_shirt_fine", 0))
	check(spoons + shirts == 5 and spoons >= 2 and not by.has("synth_sword") and not by.has("no_such_item"),
			"zawartość skrzyni: %s" % [by])
	var st = builder.state
	var moved: int = inv.transfer("mwg_actors.esp#9005", chest, "player", {}, "misc_synth_spoon", 1)
	check(moved == 1 and st.has_inventory("player") and st.has_inventory("mwg_actors.esp#9005"),
			"przeniesienie: obie zawartości w GameState")
	check(inv.count_of("player", {}, "misc_synth_spoon") == 1 and inv.count_of("mwg_actors.esp#9005", chest, "misc_synth_spoon") == spoons - 1,
			"przeniesienie: liczby po obu stronach")
	var order: Array = inv.ordered([{"id": "synth_sword", "count": 1}, {"id": "misc_synth_spoon", "count": 2}, {"id": "synth_helm", "count": 1}])
	check(order.map(func(e): return e.kind) == ["armor", "misc", "weapon"], "kolejność typów jak w ContainerStore")
	var other: Array = load("res://scripts/mw/mw_inventory.gd").new(builder.actors, null).base_contents(chest, "mwg_actors.esp#9005")
	check(other.size() > 0, "inwentarz bez stanu gry (ziarno 0)")

func _process(_delta: float) -> bool:
	frames += 1
	if frames < 20:
		return false
	var m := _actor("npc", "synth_villager")
	if m:
		var sk := m.get_node("Model/Skeleton") as Skeleton3D
		var q := sk.get_bone_pose_rotation(sk.find_bone("Bip01 L UpperArm"))
		check(q.angle_to(rest_arm) > 0.5, "animacja zmienia pozę kości (ramię opuszczone z pozy T: %.2f rad)" % q.angle_to(rest_arm))
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "report": builder.actors.stats}))
	quit(1 if failures.size() > 0 else 0)
	return true
