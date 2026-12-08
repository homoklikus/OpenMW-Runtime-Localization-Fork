extends SceneTree
## Etap 10: dołączenie modelu broni jak NpcAnimation::updateParts (OpenMW 0.51) – kość wg typu broni, a bez niej
## „Weapon Bone” (łuk w base_anim.1st – porównanie broni w pierwszej osobie, fpcmp: łuk niewidoczny w porcie).
## Podpis wyglądu gracza (mw_player_body.equipment_key) bez stanu egzemplarza.
## godot --headless --path godot -s res://tests/test_weapon_attach.gd

const AV := preload("res://scripts/mw/mw_actor_visual.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _skel(bones: Array) -> Skeleton3D:
	var sk := Skeleton3D.new()
	for b in bones:
		sk.add_bone(b)
	return sk

func _init() -> void:
	# szkielet bez „Weapon Bone Left” (jak base_anim.1st.nif): łuk na „Weapon Bone”, bez odbicia lustrzanego
	var sk := _skel(["Bip01", "Weapon Bone"])
	var bow := Node3D.new()
	check(AV.attach_weapon_node(sk, bow, "Weapon Bone Left"), "łuk dołączony mimo braku kości lewej ręki")
	var ba := bow.get_parent() as BoneAttachment3D
	check(ba != null and ba.bone_name == "Weapon Bone" and bow.scale == Vector3.ONE, "zapas: Weapon Bone, skala 1")
	# szkielet z „Weapon Bone Left”: łuk na niej (odbicie jak dotąd)
	var sk2 := _skel(["Bip01", "Weapon Bone", "Weapon Bone Left"])
	var bow2 := Node3D.new()
	check(AV.attach_weapon_node(sk2, bow2, "Weapon Bone Left") and (bow2.get_parent() as BoneAttachment3D).bone_name == "Weapon Bone Left",
		"łuk na Weapon Bone Left, gdy kość istnieje")
	# bez żadnej kości broni – brak dołączenia
	var sk3 := _skel(["Bip01"])
	var sw := Node3D.new()
	check(not AV.attach_weapon_node(sk3, sw, "Weapon Bone"), "brak kości broni – model nie dołączony")
	sw.free()
	# podpis wyglądu gracza: zużycie broni (egzemplarz „#c:…”) nie przebudowuje postaci
	var PB := preload("res://scripts/mw/mw_player_body.gd")
	check(PB.equipment_key({16: {"id": "steel crossbow"}, 18: {"id": "iron bolt"}}) ==
		PB.equipment_key({18: {"id": "iron bolt"}, 16: {"id": "steel crossbow#c:549"}}), "wytrzymałość broni bez przebudowy postaci")
	check(PB.equipment_key({16: {"id": "steel crossbow"}}) != PB.equipment_key({16: {"id": "long bow"}}), "inna broń – przebudowa")
	for s in [sk, sk2, sk3]:
		s.free()
	print("RESULT ", JSON.stringify({"test": "weapon_attach", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
