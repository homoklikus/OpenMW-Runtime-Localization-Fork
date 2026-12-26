extends RefCounted
## Wygląd aktorów (etap 2): składanie NPC z części ciała i animacje NPC/stworzeń – wg OpenMW
## (apps/openmw/mwrender/npcanimation.cpp, components/sceneutil/attach.cpp).
##
## NPC: szkielet base_anim(.nif) / base_anim_female / base_animkna (rasy zwierzęce) albo własny model NPC
##   → jeden Skeleton3D „Skeleton” (kości = węzły szkieletu; kształty szkieletu – „manekin” – pomijane);
##   części ciała rasy (BODY: typ skóra, grywalne, nie „1st”; dla kobiet męskie jako zastępcze) + głowa i włosy NPC;
##   część ze skinningiem: kształty pasujące do filtra (nazwa zaczyna się od kości lub „Tri <kość>”) przepięte na
##   kości szkieletu po nazwach; część sztywna: do kości (BoneAttachment3D), lewa strona odbita (skala X −1).
## Animacje: xbase_anim (+ żeńskie/zwierzęce grupy z pierwszeństwem); bezczynność „idle” w pętli.

const PART_BONES := {  # PRT_* → kość mocowania (sPartList w OpenMW)
	0: "Head", 1: "Head", 2: "Neck", 3: "Chest", 4: "Groin", 5: "Groin", 6: "Right Hand", 7: "Left Hand",
	8: "Right Wrist", 9: "Left Wrist", 10: "Shield Bone", 11: "Right Forearm", 12: "Left Forearm",
	13: "Right Upper Arm", 14: "Left Upper Arm", 15: "Right Foot", 16: "Left Foot", 17: "Right Ankle",
	18: "Left Ankle", 19: "Right Knee", 20: "Left Knee", 21: "Right Upper Leg", 22: "Left Upper Leg",
	23: "Right Clavicle", 24: "Left Clavicle", 25: "Weapon Bone", 26: "Tail"}
const MESH_TO_PARTS := {  # BODY MP_* → PRT_* (sBodyPartMap w OpenMW; głowa i włosy osobno – z rekordu NPC)
	2: [2], 3: [3], 4: [4], 5: [6, 7], 6: [8, 9], 7: [11, 12], 8: [13, 14], 9: [15, 16], 10: [17, 18],
	11: [19, 20], 12: [21, 22], 14: [26]}

var db
var models
var _records := {}          # plik → słownik rekordów
var _index = null
var _libs := {}             # klucz animacji → AnimationLibrary (wspólna dla aktorów o tej samej budowie)
var _race_parts := {}       # (rasa, kobieta) → {PRT: rekord BODY}
var stats := {"npcs": 0, "creatures": 0, "parts": 0, "skinned": 0, "rigid": 0, "missing_parts": 0, "equipped": 0}
var equipment = null        # MWEquipment (etap 2c)
var inventory = null        # MWInventory (etap 3) – zawartość z listami poziomowanymi i zmianami z gry
var torches := false
var fighting := {}           # sid → true: aktorzy w walce (main._update_torches, co 1 s) – tarcza zamiast pochodni
var first_person := false   # NpcAnimation::VM_FirstPerson – części .1st, tylko ręce (npc_parts)
var last_slots := {}         # sloty ostatnio złożonego NPC (diagnostyka, światło pochodni)        # pora/pogoda/wnętrze, w których NPC zapalają pochodnie (World::useTorches)

const Equipment := preload("res://scripts/mw/mw_equipment.gd")
const INTRO := "-intro"      # odcinek „start” → „loop start” grupy ruchu (grany raz przed pętlą)
const Glow := preload("res://scripts/mw/mw_glow.gd")
var last_glow := {}         # części z poświatą zaklęcia ostatnio złożonego NPC (PRT → kolor)
# NpcAnimation::updateParts: kolejność slotów i priorytet bazowy (szata 11, spódnica 3, reszta 0)
const SLOT_LIST := [[11, 11], [10, 3], [0, 0], [1, 0], [2, 0], [3, 0], [4, 0], [7, 0], [5, 0], [6, 0], [8, 0], [9, 0],
	[17, 0], [16, 0]]
const ROBE_RESERVED := [4, 5, 21, 22, 13, 14, 19, 20, 11, 12, 3]   # krocze, spódnica, nogi, ramiona, kolana, przedramiona, tułów
const SKIRT_RESERVED := [4, 21, 22]

func _init(world_db, model_cache) -> void:
	db = world_db
	models = model_cache

# --- rekordy (world/records z konwertera, etap 1) -------------------------------------------------

func records_index() -> Dictionary:
	if _index == null:
		var d = db._read_json(db.wpath("records/index.json"))
		_index = d if d is Dictionary else {}
	return _index

func available() -> bool:
	return not records_index().is_empty()

var dynamic: Dictionary = {}:   # etap 7d: rekordy utworzone w grze (GameState.created: plik → id → rekord)
	set(v):
		dynamic = v
		rev += 1                 # każda zmiana rekordów w grze kończy się przypisaniem „dynamic = created”
## Numer wersji rekordów (zmienione w grze) – ważność wyników zapamiętanych z rekordów (MWInventory).
var rev := 0

## Wczytanie dużych plików rekordów w tle (WorkerThreadPool) po starcie gry: skrypty (5,5 MB) i dialogi (24 MB)
## czytane przy pierwszym użyciu blokowały klatkę po wczytaniu komórek albo przy pierwszym powitaniu NPC (OpenMW ma
## wszystkie rekordy w pamięci od startu). record() czeka tylko na resztę odczytu, jeśli plik jest jeszcze w toku.
var _rec_tasks := {}           # plik → [id zadania, [wynik]]

func preload_records(files: Array) -> void:
	if db == null:
		return
	for f in files:
		if _records.has(f) or _rec_tasks.has(f):
			continue
		var path: String = db.wpath("records/%s.json" % f)
		var holder := [null]
		var tid := WorkerThreadPool.add_task(func(): holder[0] = MWWorldDB._read_json(path), false, "records " + String(f))
		_rec_tasks[f] = [tid, holder]

## Odbiór ukończonych wczytań w tle (co klatkę) – bez czekania.
func poll_records() -> void:
	for f in _rec_tasks.keys():
		if WorkerThreadPool.is_task_completed(int(_rec_tasks[f][0])):
			_take_records(f)

func _take_records(f: String) -> void:
	var t: Array = _rec_tasks[f]
	_rec_tasks.erase(f)
	WorkerThreadPool.wait_for_task_completion(int(t[0]))
	var d = t[1][0]
	if not _records.has(f):
		_records[f] = _fix_records(f, d if d is Dictionary else {})

const ATTRIBUTE_EFFECTS := [85, 22, 17, 79, 74]      # Absorb/Damage/Drain/Fortify/RestoreAttribute
const SKILL_EFFECTS := [89, 26, 21, 83, 78]          # Absorb/Damage/Drain/Fortify/RestoreSkill

## Ingredient::load (loadingr.cpp, „horrible hack to fix broken data”): umiejętność i atrybut efektu składnika tylko
## przy efektach, które w nie celują. Konwerter robi to sam; tu także dla danych przekonwertowanych wcześniej.
static func _fix_records(file: String, d: Dictionary) -> Dictionary:
	if file == "ingredient":
		for id in d:
			for e in d[id].get("effects", []):
				if not int(e.get("effect", -1)) in SKILL_EFFECTS:
					e["skill"] = -1
				if not int(e.get("effect", -1)) in ATTRIBUTE_EFFECTS:
					e["attribute"] = -1
	return d

func record(file: String, id: String) -> Dictionary:
	if not dynamic.is_empty() and dynamic.has(file):
		var dr = dynamic[file].get(id.to_lower())
		if dr is Dictionary:
			return dr
	if not _records.has(file) and _rec_tasks.has(file):
		_take_records(file)
	if not _records.has(file):
		var d = db._read_json(db.wpath("records/%s.json" % file))
		_records[file] = _fix_records(file, d if d is Dictionary else {})
	return _records[file].get(id.to_lower(), {})

# --- atrybuty i umiejętności (ESM::Attribute, ESM::Skill – OpenMW 0.52) --------------------------------------
const ATTRIBUTE_GMST := [["sAttributeStrength", "sStrDesc", "icons\\k\\attribute_strength.dds"],
	["sAttributeIntelligence", "sIntDesc", "icons\\k\\attribute_int.dds"],
	["sAttributeWillpower", "sWilDesc", "icons\\k\\attribute_wilpower.dds"],
	["sAttributeAgility", "sAgiDesc", "icons\\k\\attribute_agility.dds"],
	["sAttributeSpeed", "sSpdDesc", "icons\\k\\attribute_speed.dds"],
	["sAttributeEndurance", "sEndDesc", "icons\\k\\attribute_endurance.dds"],
	["sAttributePersonality", "sPerDesc", "icons\\k\\attribute_personality.dds"],
	["sAttributeLuck", "sLucDesc", "icons\\k\\attribute_luck.dds"]]
const SKILL_GMST := [["sSkillBlock", "icons\\k\\combat_block.dds", ""], ["sSkillArmorer", "icons\\k\\combat_armor.dds", ""],
	["sSkillMediumarmor", "icons\\k\\combat_mediumarmor.dds", ""], ["sSkillHeavyarmor", "icons\\k\\combat_heavyarmor.dds", ""],
	["sSkillBluntweapon", "icons\\k\\combat_blunt.dds", ""], ["sSkillLongblade", "icons\\k\\combat_longblade.dds", ""],
	["sSkillAxe", "icons\\k\\combat_axe.dds", ""], ["sSkillSpear", "icons\\k\\combat_spear.dds", ""],
	["sSkillAthletics", "icons\\k\\combat_athletics.dds", ""], ["sSkillEnchant", "icons\\k\\magic_enchant.dds", ""],
	["sSkillDestruction", "icons\\k\\magic_destruction.dds", "destruction"],
	["sSkillAlteration", "icons\\k\\magic_alteration.dds", "alteration"],
	["sSkillIllusion", "icons\\k\\magic_illusion.dds", "illusion"],
	["sSkillConjuration", "icons\\k\\magic_conjuration.dds", "conjuration"],
	["sSkillMysticism", "icons\\k\\magic_mysticism.dds", "mysticism"],
	["sSkillRestoration", "icons\\k\\magic_restoration.dds", "restoration"],
	["sSkillAlchemy", "icons\\k\\magic_alchemy.dds", ""], ["sSkillUnarmored", "icons\\k\\magic_unarmored.dds", ""],
	["sSkillSecurity", "icons\\k\\stealth_security.dds", ""], ["sSkillSneak", "icons\\k\\stealth_sneak.dds", ""],
	["sSkillAcrobatics", "icons\\k\\stealth_acrobatics.dds", ""], ["sSkillLightarmor", "icons\\k\\stealth_lightarmor.dds", ""],
	["sSkillShortblade", "icons\\k\\stealth_shortblade.dds", ""], ["sSkillMarksman", "icons\\k\\stealth_marksman.dds", ""],
	["sSkillMercantile", "icons\\k\\stealth_mercantile.dds", ""], ["sSkillSpeechcraft", "icons\\k\\stealth_speechcraft.dds", ""],
	["sSkillHandtohand", "icons\\k\\stealth_handtohand.dds", ""]]
const WEREWOLF_GMST := {"attribute": ["fWerewolfStrength", "fWerewolfIntellegence", "fWerewolfWillpower", "fWerewolfAgility",
	"fWerewolfSpeed", "fWerewolfEndurance", "fWerewolfPersonality", "fWerewolfLuck"],
	"skill": ["fWerewolfBlock", "fWerewolfArmorer", "fWerewolfMediumarmor", "fWerewolfHeavyarmor",
	"fWerewolfBluntweapon", "fWerewolfLongblade", "fWerewolfAxe", "fWerewolfSpear", "fWerewolfAthletics",
	"fWerewolfEnchant", "fWerewolfDestruction", "fWerewolfAlteration", "fWerewolfIllusion", "fWerewolfConjuration",
	"fWerewolfMysticism", "fWerewolfRestoration", "fWerewolfAlchemy", "fWerewolfUnarmored", "fWerewolfSecurity",
	"fWerewolfSneak", "fWerewolfAcrobatics", "fWerewolfLightarmor", "fWerewolfShortblade", "fWerewolfMarksman",
	"fWerewolfMerchantile", "fWerewolfSpeechcraft", "fWerewolfHandtohand"]}

## Rekord atrybutu/umiejętności: pola ustawione przez skrypty LOAD (openmw.content – robi to m.in. esmfallbacks.lua),
## a brakujące z GMST, jak wypełnia je esmfallbacks.lua. {} – nieznany identyfikator.
## Nowy atrybut/umiejętność z openmw.content (skrypt LOAD): kolejny indeks; ponowne dodanie zostawia indeks.
func add_stat_id(kind: String, id: String) -> int:
	var ix := records_index()
	var key := "attributes" if kind == "attribute" else "skills"
	if not ix.get(key) is Array:
		ix[key] = []
	var l: Array = ix[key]
	if l.find(id) < 0:
		l.append(id)
		rev += 1
	return l.find(id)

## Usunięcie z openmw.content: tylko ostatni dodany (indeksy następnych byłyby nieważne) → false, gdy nie można.
func remove_stat_id(kind: String, id: String) -> bool:
	var l: Array = records_index().get("attributes" if kind == "attribute" else "skills", [])
	var i := l.find(id)
	if i < (8 if kind == "attribute" else 27) or i != l.size() - 1:
		return false
	l.remove_at(i)
	rev += 1
	return true

func stat_record(kind: String, id: String) -> Dictionary:
	var i: int = (records_index().get("attributes" if kind == "attribute" else "skills", []) as Array).find(id)
	if i < 0:
		return {}
	var r := record(kind, id) if kind == "skill" else ((_records.get("attribute", {}) as Dictionary).get(id, {}) as Dictionary)
	var g: Array = ["", "", ""]
	var base := i < (8 if kind == "attribute" else 27)
	if base:
		g = ATTRIBUTE_GMST[i] if kind == "attribute" else SKILL_GMST[i]
	var out := {"id": id, "shown": String(r.get("id", id)), "name": r.get("name", _gmst_name(g[0]) if base else ""), "icon": r.get("icon", g[2] if kind == "attribute" else g[1]),
		"description": r.get("description", _gmst_name(g[1]) if kind == "attribute" and base else ""),
		"werewolf_value": float(r.get("werewolf_value", record("gmst", WEREWOLF_GMST[kind][i]).get("value", 0.0) if base else 0.0))}
	if kind == "skill":
		out["attribute"] = int(r.get("attribute", -1))
		out["specialization"] = int(r.get("specialization", 0))
		out["use_values"] = r.get("use_values", [0.0, 0.0, 0.0, 0.0])
		var sc := String(g[2])
		if r.has("school"):
			out["school"] = r.school
		elif not sc.is_empty():
			var l := sc.to_lower()
			out["school"] = {"name": _gmst_name("sSchool" + sc), "areaSound": l + " area", "boltSound": l + " bolt",
				"castSound": l + " cast", "hitSound": l + " hit", "failureSound": "spell failure " + l,
				"autoCalcMax": int(record("gmst", "iAutoSpell%sMax" % sc).get("value", 0))}
	return out

## esmfallbacks.lua getString: pusta albo brakująca wartość → nazwa GMST.
func _gmst_name(id: String) -> String:
	var v := String(record("gmst", id).get("value", ""))
	return v if not v.is_empty() else id

## Nazwa/opis z rekordu zmienionego skryptem dla okien gry, które pytają o GMST (sSkillBlock, sAttributeLuck…); "" – bez zmiany.
func stat_text_override(gmst: String) -> String:
	if _stat_text.is_empty():
		for i in ATTRIBUTE_GMST.size():
			_stat_text[String(ATTRIBUTE_GMST[i][0]).to_lower()] = ["attribute", i, "name"]
			_stat_text[String(ATTRIBUTE_GMST[i][1]).to_lower()] = ["attribute", i, "description"]
		for i in SKILL_GMST.size():
			_stat_text[String(SKILL_GMST[i][0]).to_lower()] = ["skill", i, "name"]
	var e = _stat_text.get(gmst.to_lower())
	if e == null:
		return ""
	var l: Array = records_index().get("attributes" if e[0] == "attribute" else "skills", [])
	if int(e[1]) >= l.size():
		return ""
	var v := String((_records.get(e[0], {}) as Dictionary).get(String(l[e[1]]), {}).get(e[2], ""))
	return "" if v == _gmst_name(gmst) else v         # wartość z esmfallbacks.lua = GMST (tłumaczenie gry zostaje)
var _stat_text := {}

func _all(file: String) -> Dictionary:
	if file == "attribute":              # bez pliku konwersji – tylko zmiany skryptów LOAD (stat_record)
		if not _records.has(file):
			_records[file] = {}
		return _records[file]
	record(file, "")
	return _records[file]

# --- wybór części ciała (getBodyParts, 3. osoba) ---------------------------------------------------

func race_parts(race: String, female: bool) -> Dictionary:
	var key := race.to_lower() + ("|f" if female else "|m")
	if _race_parts.has(key):
		return _race_parts[key]
	var parts := {}
	var bodies := _all("bodypart")
	var ids := bodies.keys()
	ids.sort()
	for id in ids:
		var bp: Dictionary = bodies[id]
		if not bp.get("playable", true) or int(bp.get("mesh_type", 0)) != 0:
			continue
		if String(bp.get("race", "")).to_lower() != race.to_lower():
			continue
		if String(id).ends_with("1st"):
			continue
		var slots: Array = MESH_TO_PARTS.get(int(bp.get("part", -1)), [])
		var part_female := bool(bp.get("female", false))
		for prt in slots:
			if female and not part_female:
				if not parts.has(prt):           # męska część zastępcza dla kobiety
					parts[prt] = bp
			elif part_female == female:
				parts[prt] = bp
	_race_parts[key] = parts
	return parts

# --- szkielet ---------------------------------------------------------------------------------------

## Drzewo węzłów szkieletu (także z Skeleton3D/BoneAttachment3D z importu glTF) → [nazwa, rodzic, Transform3D lokalny].
static func flatten_skeleton(root: Node) -> Array:
	var start := _find_named(root, "Bip01")
	if start == null:
		start = root
	var out := []
	var acc := Transform3D.IDENTITY
	var p := start.get_parent()
	while p != null and p != root.get_parent() and p is Node3D:
		acc = (p as Node3D).transform * acc
		if p == root:
			break
		p = p.get_parent()
	_flat(start, "", acc, out)
	return out

static func _flat(n: Node, parent: String, acc: Transform3D, out: Array) -> void:
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		for b in sk.get_bone_count():
			var bp := sk.get_bone_parent(b)
			var local := sk.get_bone_rest(b)
			if bp < 0:
				out.append([sk.get_bone_name(b), parent, acc * sk.transform * local])
			else:
				out.append([sk.get_bone_name(b), sk.get_bone_name(bp), local])
		for c in n.get_children():
			if c is BoneAttachment3D:
				for cc in c.get_children():
					_flat(cc, (c as BoneAttachment3D).bone_name, Transform3D.IDENTITY, out)
		return
	if n is MeshInstance3D or n is ImporterMeshInstance3D or n is AnimationPlayer:
		return
	if not n is Node3D:
		return
	out.append([String(n.name), parent, acc * (n as Node3D).transform])
	for c in n.get_children():
		_flat(c, String(n.name), Transform3D.IDENTITY, out)

static func _find_named(n: Node, name: String) -> Node:
	if String(n.name) == name:
		return n
	for c in n.get_children():
		var r := _find_named(c, name)
		if r != null:
			return r
	return null

static func build_skeleton(bones: Array) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for b in bones:
		if sk.find_bone(b[0]) >= 0:
			continue
		var i := sk.get_bone_count()
		sk.add_bone(b[0])
		var pi := sk.find_bone(b[1]) if String(b[1]) != "" else -1
		if pi >= 0:
			sk.set_bone_parent(i, pi)
		sk.set_bone_rest(i, b[2])
		sk.set_bone_pose_position(i, b[2].origin)
		sk.set_bone_pose_rotation(i, b[2].basis.get_rotation_quaternion())
		sk.set_bone_pose_scale(i, b[2].basis.get_scale())
	return sk

# --- części ciała -----------------------------------------------------------------------------------

static func filter_matches(name: String, filter: String) -> bool:
	var n := name.to_lower()
	var f := filter.to_lower()
	return n.begins_with(f) or (n.begins_with("tri ") and n.substr(4).begins_with(f))

static func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

## Kość o tej nazwie bez względu na wielkość liter (OpenMW: mapa kości z nazwami małymi literami – np. części
## Tamriel Data z „Bip01 L Upperarm”); brak – nazwa bez zmian.
static func bone_ci(sk: Skeleton3D, bname: String) -> String:
	var want := bname.to_lower()
	for b in sk.get_bone_count():
		if sk.get_bone_name(b).to_lower() == want:
			return sk.get_bone_name(b)
	return bname

## Część ze skinningiem: kształty pasujące do filtra przepięte na kości szkieletu (po nazwach). Zwraca liczbę.
static func attach_skinned(sk: Skeleton3D, inst: Node, filter: String) -> int:
	var meshes := []
	_meshes(inst, meshes)
	var n := 0
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.skin == null:
			continue
		var ok := filter_matches(String(m.name), filter)
		var p := m.get_parent()
		while not ok and p != null and p != inst:          # rodzice o pasującej nazwie (CopyRigVisitor)
			ok = filter_matches(String(p.name), filter)
			p = p.get_parent()
		if not ok:
			continue
		var src_sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		var skin := Skin.new()
		for i in m.skin.get_bind_count():
			var bname := String(m.skin.get_bind_name(i))
			if bname.is_empty() and src_sk:
				bname = src_sk.get_bone_name(m.skin.get_bind_bone(i))
			if sk.find_bone(bname) < 0:
				bname = bone_ci(sk, bname)
			skin.add_named_bind(bname, m.skin.get_bind_pose(i))
		var copy := MeshInstance3D.new()
		copy.name = String(m.name)
		copy.mesh = m.mesh
		for s in m.get_surface_override_material_count():
			if m.get_surface_override_material(s) != null:
				copy.set_surface_override_material(s, m.get_surface_override_material(s))
		copy.skin = skin
		sk.add_child(copy)
		copy.skeleton = NodePath("..")
		n += 1
	return n

## Część sztywna: do kości; lewa strona odbita (jak attach.cpp w OpenMW: skala X −1 dla kości z „Left”).
static func attach_rigid(sk: Skeleton3D, inst: Node3D, bone: String) -> bool:
	if sk.find_bone(bone) < 0:
		return false
	var ba := BoneAttachment3D.new()
	ba.name = "Part_" + bone.replace(" ", "_")
	ba.bone_name = bone
	sk.add_child(ba)
	if bone.contains("Left"):
		inst.scale = Vector3(-1, 1, 1)
	ba.add_child(inst)
	return true

func _part_glb(bp: Dictionary) -> String:
	var g := String(bp.get("glb", ""))
	if g.is_empty() and bp.has("model"):
		g = "meshes/" + String(bp["model"]).replace("\\", "/").to_lower().get_basename() + ".glb"
	return g

func _attach_part(sk: Skeleton3D, prt: int, glb: String, glow = null) -> void:
	var inst: Node3D = models.instantiate(glb) if not glb.is_empty() else null
	if inst == null:
		stats.missing_parts += 1
		return
	MWCellBuilder._strip_collision(inst)   # części z modeli przedmiotów (tarcza, hełm) mają własną kolizję
	if glow is Color:                       # insertBoundedPart(enchantedGlow): poświata zaklętej części
		Glow.apply(inst, glow, models.data_root)
	var bone: String = PART_BONES[prt]
	var filter := "Hair" if prt == 1 else bone
	var has_skin := false
	var meshes := []
	_meshes(inst, meshes)
	for m in meshes:
		if (m as MeshInstance3D).skin != null:
			has_skin = true
			break
	if has_skin:
		var n := attach_skinned(sk, inst, filter)
		stats.skinned += n
		# pozostałe siatki (np. druga dłoń rękawic): Godot przy zwalnianiu instancji najpierw odświeża zmienione, a ich
		# własne materiały (poświata) są już zwolnione – „Parameter "material" is null”; bez materiałów – bez błędu
		for m in meshes:
			var mi := m as MeshInstance3D
			for s in mi.get_surface_override_material_count():
				mi.set_surface_override_material(s, null)
		inst.free()
		if n > 0:
			stats.parts += 1
	elif attach_rigid(sk, inst, bone):
		stats.rigid += 1
		stats.parts += 1
		if prt == 0:                         # PRT_Head: HeadAnimationTime
			preload("res://scripts/mw/mw_head_anim.gd").register(sk, inst, MWModelCache.resolve_root(db.data_root, glb).path_join(glb))
	else:
		inst.free()

# --- animacje ---------------------------------------------------------------------------------------

const Prof := preload("res://scripts/mw/mw_load_prof.gd")
func _prof(label: String, t: int) -> int:
	var now := Time.get_ticks_usec()
	Prof.add(label, now - t)
	return now

var anim_doc_reads := 0       # odczyty .anim.json (diagnostyka: biblioteki wspólne nie czytają dokumentów ponownie)

func _anim_doc(path: String) -> Dictionary:
	if path.is_empty():
		return {}
	anim_doc_reads += 1
	# etap 11: profil z modami – animacje bazy (np. xbase_anim) leżą w katalogu bazy (MWModelCache.base_roots)
	return MWControllers.load_anim_json(MWModelCache.resolve_root(db.data_root, path).path_join(path)) if not path.begins_with("/") else MWControllers.load_anim_json(path)

## [Game] use additional anim sources (OpenMW, domyślnie wyłączone; ustawienie portu „use_additional_anim_sources”):
## Animation::loadAdditionalAnimations – po każdym źródle „meshes/X.kf” pliki .kf z „animations/X/” (konwerter:
## records/index.json „additional_anims”, ścieżki .anim.json w kolejności VFS); późniejsze źródła wygrywają grupy.
static var use_additional_anim_sources := false

func with_additional(paths: Array) -> Array:
	if not use_additional_anim_sources:
		return paths
	var add: Dictionary = records_index().get("additional_anims", {})
	if add.is_empty():
		return paths
	var out := []
	for p in paths:
		out.append(p)
		if add.get(String(p)) is Array:
			for e in add[String(p)]:
				out.append(String(e))
	return out

## Biblioteka animacji dla szkieletu „Skeleton” pod korzeniem wyglądu (ścieżki „Skeleton:<kość>”).
## Pamięć podręczna bibliotek animacji na dysku (user://anim_cache): budowa biblioteki z .anim.json (xbase_anim
## ~6 MB, kilkaset klipów) trwała 1–3 s przy pierwszej postaci danej budowy w sesji (profil wczytywania § 20).
## Klucz pliku: klucz biblioteki, ścieżki i czasy modyfikacji plików źródłowych (animacje, szkielet) oraz źródło
## kodu budującego bibliotekę (zmiana kodu ⇒ nowa biblioteka). static anim_cache = false wyłącza (--anim-cache=0).
const ANIM_CACHE_DIR := "user://anim_cache"
const ANIM_CACHE_VERSION := 1
static var anim_cache := true
static var _code_stamp := ""
var anim_cache_hits := 0

static func _anim_code_stamp() -> String:
	if _code_stamp.is_empty():
		var src := ""
		for sp in ["res://scripts/mw/mw_actor_visual.gd", "res://scripts/mw/mw_controllers.gd"]:
			var sc = load(sp)
			src += (sc as GDScript).source_code if sc is GDScript else ""
		_code_stamp = "%d|%s" % [ANIM_CACHE_VERSION, src.md5_text()]
	return _code_stamp

func _anim_cache_path(key: String, files: Array) -> String:
	var stamp := _anim_code_stamp() + "|" + key
	for f in files:
		var fp := String(f)
		if fp.is_empty():
			continue
		var full := fp if fp.begins_with("/") or fp.contains("://") else MWModelCache.resolve_root(db.data_root, fp).path_join(fp)
		stamp += "|%s:%d" % [full, FileAccess.get_modified_time(full)]
	return ANIM_CACHE_DIR.path_join(stamp.md5_text() + ".res")

## Biblioteka z pamięci (sesja), z dysku albo zbudowana przez build (Callable → AnimationLibrary) i zapisana.
func cached_library(key: String, files: Array, build: Callable) -> AnimationLibrary:
	if _warm.has(key):
		_take_warm(key)
	if _libs.has(key):
		return _libs[key]
	var path := _anim_cache_path(key, files) if anim_cache else ""
	if not path.is_empty() and FileAccess.file_exists(path):
		var l = ResourceLoader.load(path, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE)
		if l is AnimationLibrary:
			anim_cache_hits += 1
			_libs[key] = l
			return l
	var lib: AnimationLibrary = build.call()
	if not path.is_empty() and lib != null:
		DirAccess.make_dir_recursive_absolute(ANIM_CACHE_DIR)
		var tmp := path.get_basename() + ".tmp.res"               # zapis atomowy: plik tymczasowy → nazwa docelowa
		if ResourceSaver.save(lib, tmp) == OK:
			DirAccess.rename_absolute(tmp, path)
	return lib

## Biblioteki animacji NPC (męska, żeńska, zwierzęca) przygotowane w tle po starcie gry, po jednej na klatkę zlecenia:
## odczyt z dysku ok. 85 ms, a pierwsza budowa (nowa konwersja lub wersja portu) 1–3 s zatrzymywały grę przy pierwszej
## postaci danej budowy, np. po przejściu do komórki z Khajiitem. cached_library czeka tylko na resztę pracy.
var _warm := {}                # klucz biblioteki → [id zadania budowy, [wynik], szkielet] albo [plik z user://anim_cache, null, null]
var _warm_todo = null          # null – jeszcze nie ustalone; dalej lista budów do zlecenia

func warm_libraries() -> void:
	for k in _warm.keys():
		var t: Array = _warm[k]
		if (WorkerThreadPool.is_task_completed(int(t[0])) if t[0] is int
				else ResourceLoader.load_threaded_get_status(String(t[0])) != ResourceLoader.THREAD_LOAD_IN_PROGRESS):
			_take_warm(k)
	if _warm_todo == null:
		_warm_todo = ["male", "female", "beast", "argonian"] if available() else []
	if (_warm_todo as Array).is_empty():
		return
	var kind: String = _warm_todo.pop_front()
	var extra := npc_extra_anims(kind, kind == "argonian", "")
	if kind == "argonian":
		kind = "beast"
		if extra.is_empty():
			return
	var actor: Dictionary = records_index().get("actor", {})
	var skels: Dictionary = actor.get("skeletons", {})
	var glb := String(skels.get(kind, skels.get("male", "")))
	var setup := npc_library_setup(kind, glb, actor.get("anims", {}), false, extra)
	var key: String = setup[0]
	if glb.is_empty() or _libs.has(key) or _warm.has(key):
		return
	var files: Array = setup[1] + [glb]
	var cpath := _anim_cache_path(key, files) if anim_cache else ""
	if not cpath.is_empty() and FileAccess.file_exists(cpath):
		# ResourceLoader.load z zadania WorkerThreadPool zostawia znacznik wczytania (wyciek przy wyjściu)
		if ResourceLoader.load_threaded_request(cpath, "AnimationLibrary", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
			_warm[key] = [cpath, null, null]
		return
	var src: Node3D = models.instantiate(glb)
	if src == null:
		return
	var sk := build_skeleton(flatten_skeleton(src))
	src.free()
	var w = get_script().new(db, models)          # osobny obiekt: bez współdzielenia słowników z wątkiem głównym
	var holder := [null]
	var paths: Array = setup[1]
	var tid := WorkerThreadPool.add_task(func():
		holder[0] = w.cached_library(key, files, func():
			return w.anim_library(key, paths.map(func(dp): return w._anim_doc(dp)), sk)), false, "npc anim " + kind)
	_warm[key] = [tid, holder, sk]

func _take_warm(key: String) -> void:
	var t: Array = _warm[key]
	_warm.erase(key)
	var lib = null
	if t[0] is String:
		lib = ResourceLoader.load_threaded_get(t[0])
		if lib is AnimationLibrary:
			anim_cache_hits += 1
	else:
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
		if t[2] != null:
			(t[2] as Node).free()
		lib = t[1][0]
	if lib is AnimationLibrary and not _libs.has(key):
		_libs[key] = lib

## Biblioteka animacji stworzenia przygotowana w tle (komórki wczytywane z wyprzedzeniem): odczyt z dysku ok. 15 ms na
## rodzaj, pierwsza budowa 40–170 ms (dwunożne ok. 2 s). Model musi być już wczytany (MWModelCache.prefetch).
func warm_creature(id: String) -> void:
	var o: Dictionary = db.get_object(id)
	var glb := String(o.get("glb", ""))
	var anim_json := String(o.get("anim", ""))
	var biped := bool(record("creature", id.to_lower()).get("bipedal", false))
	var base := String((records_index().get("actor", {}) as Dictionary).get("anims", {}).get("base", "")) if biped else ""
	if glb.is_empty() or (anim_json.is_empty() and base.is_empty()) or (not biped and _libs.has("crea_add|" + glb)):
		return
	var inst: Node3D = models.instantiate(glb)
	if inst == null:
		return
	var setup := _creature_setup(inst, glb, anim_json, base)
	var key: String = setup[0]
	var paths: Array = setup[1]
	var targets: Dictionary = setup[2]
	inst.free()
	if key.is_empty() or _libs.has(key) or _warm.has(key):
		return
	var files: Array = paths + [glb]
	var cpath := _anim_cache_path(key, files) if anim_cache else ""
	if not cpath.is_empty() and FileAccess.file_exists(cpath):
		if ResourceLoader.load_threaded_request(cpath, "AnimationLibrary", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
			_warm[key] = [cpath, null, null]
		return
	var w = get_script().new(db, models)
	var holder := [null]
	var tid := WorkerThreadPool.add_task(func():
		holder[0] = w.cached_library(key, files, func():
			return w.anim_library(key, paths.map(func(dp): return w._anim_doc(dp)), null, "", targets)), false, "creature anim")
	_warm[key] = [tid, holder, null]

## [klucz biblioteki, dokumenty .anim.json, cele ścieżek] stworzenia; base – xbase_anim dla flagi Bipedal.
func _creature_setup(model: Node, glb: String, anim_json: String, base: String) -> Array:
	var ap := model.get_node_or_null("MWAnimations") as AnimationPlayer
	var root: Node = ap.get_node_or_null(ap.root_node) if ap != null else null
	if root == null:
		root = model
	if base.is_empty():
		return ["crea_add|" + glb, with_additional([anim_json]), MWControllers._anim_targets(root)]
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return ["", [], {}]
	var paths := [base] + ([anim_json] if not anim_json.is_empty() else [])
	var all_paths := with_additional(paths)
	return ["crea|" + glb + "|" + String(root.get_path_to(sks[0])) + ("|add" if all_paths.size() != paths.size() else ""),
		all_paths, MWControllers._anim_targets(root)]

func finish_warm() -> void:
	_warm_todo = []
	for k in _warm.keys():
		_take_warm(k)

## [klucz biblioteki, dokumenty .anim.json]: baza + (żeńskie | zwierzęce) z pierwszeństwem.
## extra – źródła NpcAnimation po szkielecie domyślnym (npc_extra_anims).
func npc_library_setup(kind: String, skel_glb: String, anims: Dictionary, fp: bool, extra: Array = []) -> Array:
	var lib_key := kind + "|" + skel_glb + ("|1st" if fp else "")
	var doc_paths := [String(anims.get("base", ""))]
	if kind != "male" and anims.has(kind) and not (fp and kind == "female"):
		doc_paths.append(String(anims[kind]))
	for e in extra:
		doc_paths.append(e)
		lib_key += "|" + String(e).get_file()
	var n_docs := doc_paths.size()
	doc_paths = with_additional(doc_paths)
	if doc_paths.size() != n_docs:
		lib_key += "|add"
	return [lib_key, doc_paths]

## isDefaultActorSkeleton
const DEFAULT_SKELETONS := ["base_anim.nif", "base_anim_female.nif", "base_animkna.nif"]
const ARGONIAN_SWIM := "meshes/xargonian_swimkna.anim.json"

## NpcAnimation::updateNpcBase, tylko 3. osoba: animacje własnego modelu NPC (isCustomModel – np. taniec idle9
## z anim_dancinggirl) i pływanie Argonian ([Models] xargonianswimkna), każde z pierwszeństwem przed wcześniejszymi.
func npc_extra_anims(race_id: String, beast: bool, custom_glb: String) -> Array:
	var out := []
	if not custom_glb.is_empty():
		var own := custom_glb.get_base_dir().path_join("x" + custom_glb.get_file().get_basename() + ".anim.json")
		if _has_file(own):
			out.append(own)
	if beast and race_id.to_lower().contains("argonian") and _has_file(ARGONIAN_SWIM):
		out.append(ARGONIAN_SWIM)
	return out

func _has_file(rel: String) -> bool:
	return FileAccess.file_exists(MWModelCache.resolve_root(db.data_root, rel).path_join(rel))

## Modele NPC (szkielet i części ciała z ekwipunkiem z rekordu) do wczytania w tle przed wejściem do komórki. Bez
## identyfikatora obiektu: nie tworzy inwentarza w stanie gry; zmieniony ekwipunek doczytuje się jak dotąd.
func npc_model_list(npc_id: String) -> Array:
	var npc := record("npc", npc_id)
	if npc.is_empty() or not available():
		return []
	var race := record("race", String(npc.get("race", "")))
	var female := bool(npc.get("female", false))
	var kind := "beast" if bool(race.get("beast", false)) else ("female" if female else "male")
	var skels: Dictionary = (records_index().get("actor", {}) as Dictionary).get("skeletons", {})
	var keep := [last_slots, last_glow, stats.equipped]
	var out := [String(skels.get(kind, skels.get("male", "")))]
	var parts := npc_parts(npc, female)
	for prt in parts:
		out.append(String(parts[prt]))
	if last_slots.has(16) and String(last_slots[16].kind) == "weapon" and db != null:
		var wo: Dictionary = db.get_object(String(last_slots[16].rec.get("id", "")))
		if bool(wo.get("glb_ok", true)):
			out.append(String(wo.get("glb", "")))
	last_slots = keep[0]
	last_glow = keep[1]
	stats.equipped = keep[2]
	return out.filter(func(g): return not String(g).is_empty())

func anim_library(key: String, docs: Array, sk: Skeleton3D, prefix := "Skeleton", targets := {}) -> AnimationLibrary:
	if _libs.has(key):
		return _libs[key]
	var lib := AnimationLibrary.new()
	var accum := ""                        # ścieżka korzenia akumulacji ruchu (mAccumRoot) – z pierwszego źródła
	for doc in docs:                       # późniejszy dokument nadpisuje grupy (np. żeńskie nad bazowymi)
		if doc.is_empty():
			continue
		if accum.is_empty():
			accum = _accum_root(doc, sk, prefix, targets)
		var full := MWControllers.doc_full_animation(doc, targets) if not targets.is_empty() else _doc_animation(doc, sk, prefix)
		var clips: Dictionary = doc.get("clips", {})
		for name in clips:
			var c: Dictionary = clips[name]
			var nm := String(name).to_lower()
			var t0 := float(c["start"])
			var t1 := float(c["stop"])
			# ruch i bezczynność zapętlone jak Animation::play z nieskończoną liczbą pętli: po odcinku „start” →
			# „loop start” powtarza się tylko „loop start” → „loop stop” (cały klip w pętli dawał skok pozy co cykl)
			var movement := nm.begins_with("walk") or nm.begins_with("run") or nm.begins_with("swim") \
					or nm.begins_with("sneak") or nm.begins_with("idle") or nm.begins_with("turn")
			var intro: Animation = null
			if movement and c.get("loop_start") != null and c.get("loop_stop") != null \
					and float(c["loop_stop"]) > float(c["loop_start"]):
				t0 = float(c["loop_start"])
				t1 = float(c["loop_stop"])
				if t1 > float(c["stop"]) + 1e-4:         # drugi „loop stop” za „stop” (xashvampire): odtwarzany pierwszy
					for k in MWControllers.group_text_keys(doc, nm, t0, float(c["stop"]), true):
						if String(k[1]) == "loop stop":
							t1 = float(k[0])
							break
				# Animation::play od klucza „start”: odcinek „start” → „loop start” raz przed pętlą (np. pierwsze
				# pół sekundy pływania – powolne wyjście z bezczynności); tylko grupy ruchu (bezczynność – play_idle)
				var ts := float(c["start"])
				if not nm.begins_with("idle") and t0 - ts > 0.02:
					intro = MWControllers.slice(full, ts, t0)
					intro.set_meta("mw_keys", MWControllers.sound_keys(doc, ts, t0))
					intro.set_meta("mw_text_keys", MWControllers.group_text_keys(doc, nm, ts, t0))
					intro.set_meta("mw_clip_start", ts)
					intro.loop_mode = Animation.LOOP_NONE
			var a := MWControllers.slice(full, t0, t1)
			a.set_meta("mw_keys", MWControllers.sound_keys(doc, t0, t1))
			a.set_meta("mw_text_keys", MWControllers.group_text_keys(doc, nm, t0, t1))   # warstwy (MWAnimLayers)
			# czas w pliku KF (Lua getCurrentTime/getTextKeyTime): początek wycinka i klucze całej grupy
			a.set_meta("mw_clip_start", t0)
			a.set_meta("mw_text_keys_abs", MWControllers.group_text_keys(doc, nm, float(c["start"]), float(c["stop"]), true))
			if c.get("loop_start") != null or nm.begins_with("idle"):
				a.loop_mode = Animation.LOOP_LINEAR
			if nm.begins_with("walk") or nm.begins_with("run") or nm.begins_with("swim") or nm.begins_with("sneak"):
				strip_root_motion(a, accum)
				var vel := anim_velocity(doc, full, accum, nm)
				if vel > 0.0 and a.has_meta("mw_speed"):
					a.set_meta("mw_speed", vel)
				a.loop_mode = Animation.LOOP_LINEAR
				if intro != null:
					strip_root_motion(intro, accum)
					# tempo ruchu z animacji względem prędkości pętli (calcAnimVelocity: loop start → loop stop)
					if a.has_meta("mw_speed"):
						intro.set_meta("mw_speed", a.get_meta("mw_speed"))
			# ResetAccumRootCallback (OpenMW: akumulacja ruchu aktorów (1, 1, 0)): położenie poziome korzenia Bip01
			# zerowane we wszystkich grupach – także w bezczynności i rzucaniu (inaczej oko 1. osoby i model przesunięte
			# o poziome położenie Bip01 z animacji: kamera 3,1 j. przed korzeniem zamiast 1,3 j. jak w OpenMW)
			# śmierć: przesunięcie korzenia zostaje w animacji (OpenMW przenosi je na położenie aktora – ciało przesuwa
			# się; port aktora wtedy nie przesuwa, więc widoczny wynik ten sam); pozostałe grupy (atak, trafienie,
			# powalenie, bezczynność): przebieg przesunięcia w meta „mw_acc” – o tyle przesuwa się aktor (root_shift)
			if not (nm.begins_with("death") or nm.begins_with("swimdeath")):
				reset_accum_root(a, accum)
				if intro != null:
					reset_accum_root(intro, accum)
			if intro != null:
				if lib.has_animation(nm + INTRO):
					lib.remove_animation(nm + INTRO)
				lib.add_animation(nm + INTRO, intro)
			# powalenie i nokaut: czas i pętle prowadzi MWAnimLayers (klucze tekstowe), nie pętla AnimationPlayera
			if nm.begins_with("knock") or nm.begins_with("swimknock"):
				a.loop_mode = Animation.LOOP_NONE
			if lib.has_animation(nm):
				lib.remove_animation(nm)
			lib.add_animation(nm, a)
	_libs[key] = lib
	return lib

## Ruch korzenia (kość Bip01) w grupach chodu/biegu: przesunięcie poziome usunięte (aktor porusza się sam –
## jak akumulacja ruchu w OpenMW), prędkość grupy (m/s) w meta „mw_speed” – do dopasowania tempa animacji.
static func strip_root_motion(a: Animation, accum := "") -> void:
	for ti in a.get_track_count():
		if not _is_accum(a, ti, accum):
			continue
		var n := a.track_get_key_count(ti)
		if n < 2:
			return
		var p0: Vector3 = a.track_get_key_value(ti, 0)
		var p1: Vector3 = a.track_get_key_value(ti, n - 1)
		var dt := a.track_get_key_time(ti, n - 1) - a.track_get_key_time(ti, 0)
		var d := p1 - p0
		var ax := 0                      # oś przesunięcia (przód) – największa zmiana; układ kości bywa Z-w-górę
		for i in 3:
			if absf(d[i]) > absf(d[ax]):
				ax = i
		if dt > 0.0:
			a.set_meta("mw_speed", absf(d[ax]) / dt)
			# przebieg przesunięcia korzenia (movementFromAnimation) – chwilowe tempo ruchu aktora
			var tt := PackedFloat32Array()
			var dd := PackedFloat32Array()
			var sgn := 1.0 if d[ax] >= 0.0 else -1.0
			for k in n:
				tt.append(a.track_get_key_time(ti, k))
				dd.append(((a.track_get_key_value(ti, k) as Vector3)[ax] - p0[ax]) * sgn)
			a.set_meta("mw_root_t", tt)
			a.set_meta("mw_root_d", dd)
		for k in n:
			var v: Vector3 = a.track_get_key_value(ti, k)
			v[ax] = p0[ax]
			a.track_set_key_value(ti, k, v)
		return

## ResetAccumRootCallback: składowe poziome położenia kości Bip01 (osie inne niż pionowa – największa składowa
## położenia, wysokość miednicy) = 0 we wszystkich kluczach; pionowa zostaje (akumulacja (1, 1, 0)).
static func reset_accum_root(a: Animation, accum := "") -> void:
	for ti in a.get_track_count():
		if not _is_accum(a, ti, accum):
			continue
		var n := a.track_get_key_count(ti)
		if n == 0:
			continue
		var v0: Vector3 = a.track_get_key_value(ti, 0)
		var up := 1
		if accum.is_empty():                # bez pliku animacji (układ kości nieznany): oś wysokości miednicy
			for i in 3:
				if absf(v0[i]) > absf(v0[up]):
					up = i
		if up == 1 and n > 1 and not a.has_meta("mw_root_t"):
			var tt := PackedFloat32Array()
			var pp := PackedVector2Array()
			var far := 0.0
			for k in n:
				var v: Vector3 = a.track_get_key_value(ti, k)
				tt.append(a.track_get_key_time(ti, k))
				pp.append(Vector2(v.x - v0.x, v.z - v0.z))
				far = maxf(far, pp[k].length())
			if far > 0.01:
				a.set_meta("mw_acc_t", tt)
				a.set_meta("mw_acc", pp)
		for k in n:
			var v: Vector3 = a.track_get_key_value(ti, k)
			var r := Vector3.ZERO
			r[up] = v[up]
			a.track_set_key_value(ti, k, r)

## Grupa ruchu bez przyrostka wstępu (odcinek „start” → „loop start”).
static func movement_group_of(anim: String) -> String:
	return anim.trim_suffix(INTRO)

## CharacterController::refreshMovementAnims → playBlendedAnimation(grupa, „start”, „stop”): nowa grupa od klucza
## „start” (wstęp raz, potem pętla), ta sama grupa – dalej bez przerwy („start it from the point it ended”).
## [Game] smooth animation transitions (etap 11B): reguły z animation-config.yaml (mw_anim_blend_rules.gd) –
## przejście jak AnimBlendController OpenMW: krzywa „easing” reguły (sineOut, cubicInOut, springOut… – nie liniowe
## przenikanie Godota) od pozy z chwili zmiany do nowej animacji, przez modyfikator szkieletu warstw (MWAnimLayers).
static var blend_rules = null
static var smooth_transitions := false

static func find_transition_rule(ap: AnimationPlayer, to_group: String, to_key: String):
	if not smooth_transitions or blend_rules == null:
		return null
	var rules: Array = blend_rules.rules_for(String(ap.get_meta("mw_kf", "meshes/xbase_anim.kf")), true)
	var from := movement_group_of(String(ap.current_animation))
	return blend_rules.find_rule(rules, from, "loop stop", to_group, to_key)

## Czas przejścia z reguły (zgodność wywołań); bez reguły – domyślny.
static func rule_blend(ap: AnimationPlayer, to_group: String, to_key: String, default_blend: float) -> float:
	var r = find_transition_rule(ap, to_group, to_key)
	return float(r.duration) if r != null else default_blend

static func play_movement(ap: AnimationPlayer, group: String, blend := 0.2) -> bool:
	var AL := preload("res://scripts/mw/mw_anim_layers.gd")
	AL.set_base_group(ap, group)
	if movement_group_of(String(ap.current_animation)) == group and ap.is_playing():
		return false
	var r = find_transition_rule(ap, group, "start")
	if r != null:
		# reguła: cięcie w AnimationPlayerze, wygładzenie krzywą reguły w modyfikatorze szkieletu
		var la = AL.of(ap)
		blend = 0.0 if la != null and la.blend_base(String(r.easing), float(r.duration)) else float(r.duration)
	var intro := group + INTRO
	ap.clear_queue()
	if ap.has_animation(intro):
		ap.play(intro, blend)
		ap.queue(group)
	else:
		ap.play(group, blend)
	return true

## Pierwszy węzeł „Bounding Box” (findBoundingBox) – {extents, center} w metrach albo null.
static func _find_bounding_box(n: Node) -> Variant:
	var ex := MWModelCache.extras_of(n)
	if String(ex.get("mw_name", n.name)).to_lower() == "bounding box":
		return ex.get("mw_bounding_box") if ex.get("mw_bounding_box") is Dictionary else null
	for ch in n.get_children():
		var r = _find_bounding_box(ch)
		if r != null:
			return r
	return null

## Skala renderowania NPC z rasy (Npc::adjustScale) i połowa wysokości renderowania aktora (Bounding Box ×
## wzrost rasy) – 0, gdy model nie ma Bounding Box.
static func apply_race_scale(model: Node3D, ref_scale := 1.0) -> float:
	if model == null or not model.has_meta("mw_race_scale"):
		return 0.0
	var rs: Vector3 = model.get_meta("mw_race_scale")
	model.scale = rs
	if not model.has_meta("mw_half_extents"):
		return 0.0
	return float((model.get_meta("mw_half_extents") as Vector3).y) * rs.y * ref_scale

## Kształt kolizji NPC z „Bounding Box” szkieletu (bez skali rasy – Npc::adjustScale nie skaluje kolizji).
static func apply_collision_box(actor: Node, model: Node3D) -> bool:
	if actor == null or model == null or not model.has_meta("mw_half_extents") or not actor.has_method("set_collision_box"):
		return false
	var he: Vector3 = model.get_meta("mw_half_extents")
	var c: Vector3 = model.get_meta("mw_box_center", Vector3(0, he.y, 0))
	actor.set_collision_box(he, c)
	return true

## Animation::addSingleAnimSource: korzeń akumulacji – „bip01”, a gdy go nie ma, „root bone” (kontroler i węzeł).
static func _accum_root(doc: Dictionary, sk: Skeleton3D, prefix: String, targets: Dictionary) -> String:
	for want in ["bip01", "root bone"]:
		for tr in doc.get("tracks", []):
			var nd := String(tr["node"])
			if nd.to_lower() != want or not tr.has("translation"):
				continue
			if targets.has(nd):
				return String(targets[nd][0])
			if targets.is_empty() and sk != null and sk.find_bone(nd) >= 0:
				return prefix + ":" + nd
	return ""

static func _is_accum(a: Animation, ti: int, accum: String) -> bool:
	if a.track_get_type(ti) != Animation.TYPE_POSITION_3D:
		return false
	var tp := String(a.track_get_path(ti))
	return tp == accum if not accum.is_empty() else (tp.ends_with(":Bip01") or tp.ends_with("/Bip01") or tp == "Bip01")

## calcAnimVelocity (m/s): od ostatniego „loop start” (albo „start”) do ostatniego „loop stop” (albo „stop”) w całym
## pliku – także gdy klucze są błędne (xashvampire: drugi „loop stop”; prędkość z niego jest częścią zachowania gry).
static func anim_velocity(doc: Dictionary, full: Animation, accum: String, group: String) -> float:
	var ti := -1
	for i in full.get_track_count():
		if _is_accum(full, i, accum):
			ti = i
			break
	if ti < 0 or full.track_get_key_count(ti) < 2:
		return 0.0
	var keys: Array = MWControllers.group_text_keys(doc, group, -INF, INF, true)
	var t0 := INF
	var t1 := 0.0
	for i in range(keys.size() - 1, -1, -1):
		if String(keys[i][1]) in ["start", "loop start"]:
			t0 = float(keys[i][0])
			break
	for i in range(keys.size() - 1, -1, -1):
		if String(keys[i][1]) == "stop":
			t1 = float(keys[i][0])
		elif String(keys[i][1]) == "loop stop":
			t1 = float(keys[i][0])
			break
	if t1 <= t0:
		return 0.0
	var d := full.position_track_interpolate(ti, t1) - full.position_track_interpolate(ti, t0)
	d.y = 0.0
	return d.length() / (t1 - t0)

## Chwilowe tempo przesunięcia korzenia w chwili `pos` grupy względem średniego (mw_speed): 1 – bez danych.
## CharacterController bierze ruch z animacji (movementFromAnimation), więc aktor przyspiesza i zwalnia z rytmem
## kroku albo wyrzutu rąk; port porusza fizyką ze stałą prędkością × ten mnożnik.
static func root_motion_factor(a: Animation, pos: float, lo := 0.2) -> float:
	if a == null or not a.has_meta("mw_root_t"):
		return 1.0
	var sp := float(a.get_meta("mw_speed", 0.0))
	var tt: PackedFloat32Array = a.get_meta("mw_root_t")
	var dd: PackedFloat32Array = a.get_meta("mw_root_d")
	if sp <= 0.01 or tt.size() < 2:
		return 1.0
	var h := 1.0 / 30.0
	var r := (_root_at(tt, dd, pos + h) - _root_at(tt, dd, pos - h)) / (2.0 * h)
	return clampf(r / sp, lo, 12.0)

## Droga korzenia między chwilami p0 → p1 grupy (p0 < 0 – koniec poprzedniego obiegu pętli).
static func root_travel(a: Animation, p0: float, p1: float) -> float:
	var tt: PackedFloat32Array = a.get_meta("mw_root_t")
	var dd: PackedFloat32Array = a.get_meta("mw_root_d")
	if tt.size() < 2:
		return 0.0
	return _root_at(tt, dd, minf(p1, tt[tt.size() - 1] - 1e-5)) - _root_at(tt, dd, minf(p0, tt[tt.size() - 1] - 1e-5))

## Przesunięcie korzenia w chwili t (pętla: poza zakresem – kolejny cykl z przesunięciem o całość).
static func _root_at(tt: PackedFloat32Array, dd: PackedFloat32Array, t: float) -> float:
	var t0 := tt[0]
	var t1 := tt[tt.size() - 1]
	var span := t1 - t0
	var total := dd[dd.size() - 1] - dd[0]
	var cyc := 0.0
	if span > 0.0:
		cyc = floorf((t - t0) / span)
		t -= cyc * span
	var i := tt.bsearch(t, true) - 1
	i = clampi(i, 0, tt.size() - 2)
	var f := clampf((t - tt[i]) / maxf(tt[i + 1] - tt[i], 1e-6), 0.0, 1.0)
	return lerpf(dd[i], dd[i + 1], f) + cyc * total

static func _doc_animation(doc: Dictionary, sk: Skeleton3D, prefix := "Skeleton") -> Animation:
	var full := Animation.new()
	full.length = maxf(float(doc.get("duration", 0.0)), 0.001)
	for tr in doc.get("tracks", []):
		var bone := String(tr["node"])
		if sk.find_bone(bone) < 0:
			continue
		for kind in ["translation", "rotation", "scale"]:
			if not tr.has(kind):
				continue
			var ttype := Animation.TYPE_POSITION_3D if kind == "translation" else \
				(Animation.TYPE_ROTATION_3D if kind == "rotation" else Animation.TYPE_SCALE_3D)
			var ti := full.add_track(ttype)
			full.track_set_path(ti, NodePath(prefix + ":" + bone))
			if tr[kind].get("interp", "linear") == "step":
				full.track_set_interpolation_type(ti, Animation.INTERPOLATION_NEAREST)
			var times: Array = tr[kind]["times"]
			var vals: Array = tr[kind]["values"]
			for i in times.size():
				var v: Array = vals[i]
				if kind == "translation":
					full.position_track_insert_key(ti, times[i], Vector3(v[0], v[1], v[2]))
				elif kind == "rotation":
					full.rotation_track_insert_key(ti, times[i], Quaternion(v[0], v[1], v[2], v[3]).normalized())
				else:
					full.scale_track_insert_key(ti, times[i], Vector3(v[0], v[1], v[2]))
	return full

static func play_idle(ap: AnimationPlayer, seed: int = 0) -> bool:
	for nm in ["idle", "Idle"]:
		if ap.has_animation(nm):
			var a := ap.get_animation(nm)
			a.loop_mode = Animation.LOOP_LINEAR
			ap.play(nm)
			if a.length > 0.0:
				ap.seek(fmod(float(abs(seed) % 1000) * 0.137, a.length), true)   # różne fazy u sąsiadów
			return true
	return false

# --- składanie --------------------------------------------------------------------------------------

## Wygląd NPC jako węzeł „Model” (albo null, gdy brak danych). npc_id – rekord NPC_.
func build_npc(npc_id: String, seed: int = 0, sid := "") -> Node3D:
	var npc := record("npc", npc_id)
	if npc.is_empty():
		return null
	return build_npc_rec(npc, npc_id, seed, sid)

## Postać z rekordu NPC (także zmienionego – wygląd gracza: rasa, płeć, głowa, włosy z kreatora); items – lista
## {"id","count"} zamiast inwentarza albo słownik gotowych miejsc {slot: {"kind","rec"}} (założone rzeczy gracza).
## head_only – NpcAnimation::VM_HeadOnly (podgląd rasy w tworzeniu postaci): tylko głowa i włosy.
## first_person – NpcAnimation::VM_FirstPerson (getActorSkeleton(1st)): szkielet xbase_anim.1st / base_anim_female.1st /
## base_animkna.1st, animacje xbase_anim.1st (+ xbase_animkna.1st), części .1st, tylko ręce, broń i lewa ręka.
func build_npc_rec(npc: Dictionary, npc_id: String, seed: int = 0, sid := "", items = null, head_only := false, fp := false) -> Node3D:
	var race := record("race", String(npc.get("race", "")))
	var female := bool(npc.get("female", false))
	var beast := bool(race.get("beast", false))
	var actor: Dictionary = records_index().get("actor", {})
	var skels: Dictionary = actor.get("skeletons", {})
	var anims: Dictionary = actor.get("anims", {})
	var kind := "beast" if beast else ("female" if female else "male")
	var skel_glb := String(skels.get(kind, skels.get("male", "")))
	var obj: Dictionary = db.get_object(npc_id)
	# NpcAnimation::getNpcType – wilkołak: szkielet i skóra wilkołaka (getActorSkeleton: [Models] wolfskin /
	# wolfskin1st, correctActorModelPath – wariant „x”), bez xbase_anim, animacje z tej skóry, głowa i włosy
	# z części „WerewolfHead”/„WerewolfHair”, bez części ciała rasy
	var wolf := not head_only and is_werewolf(npc, sid)
	if wolf:
		return _build_werewolf(npc, sid, seed, fp, race, female)
	var custom := ""
	if fp:
		skel_glb = {"beast": "meshes/base_animkna.1st.glb", "female": "meshes/base_anim_female.1st.glb"}.get(kind, "meshes/xbase_anim.1st.glb")
		anims = {"base": "meshes/xbase_anim.1st.anim.json", "beast": "meshes/xbase_animkna.1st.anim.json"}
	elif String(obj.get("glb", "")) != "":
		skel_glb = String(obj["glb"])                                   # model z rekordu NPC jako szkielet
		if not String(obj.get("model", "")).to_lower().replace("\\", "/").trim_prefix("meshes/") in DEFAULT_SKELETONS:
			custom = skel_glb                                           # isCustomModel
	var tp := Time.get_ticks_usec()
	var src: Node3D = models.instantiate(skel_glb) if not skel_glb.is_empty() else null
	if src == null:
		return null
	var root := Node3D.new()
	root.name = "Model"
	# Actor (mwphysics): wymiary z węzła „Bounding Box” szkieletu; Npc::adjustScale (renderowanie): x, y × waga
	# rasy, z × wzrost rasy (płeć z rekordu) – dla wyglądu i getRenderingHalfExtents (poziom pływania)
	var bb = _find_bounding_box(src)
	if bb is Dictionary:
		var e: Array = bb.get("extents", [])
		var cc: Array = bb.get("center", [])
		if e.size() == 3:
			root.set_meta("mw_half_extents", Vector3(float(e[0]), float(e[1]), float(e[2])))
			if cc.size() == 3:
				root.set_meta("mw_box_center", Vector3(float(cc[0]), float(cc[1]), float(cc[2])))
	var sex := "female" if female else "male"
	var rh := float((race.get("height", {}) as Dictionary).get(sex, 1.0)) if race.get("height") is Dictionary else 1.0
	var rw := float((race.get("weight", {}) as Dictionary).get(sex, 1.0)) if race.get("weight") is Dictionary else 1.0
	root.set_meta("mw_race_scale", Vector3(rw if rw > 0.0 else 1.0, rh if rh > 0.0 else 1.0, rw if rw > 0.0 else 1.0))
	var sk := build_skeleton(flatten_skeleton(src))
	src.free()
	root.add_child(sk)
	tp = _prof("npc.skeleton", tp)
	# części: ekwipunek (priorytety), głowa i włosy z NPC, rasa (szyja…ogon) tam, gdzie nic nie zajęło miejsca
	first_person = fp
	var parts := npc_parts(npc, female, sid, items)
	first_person = false
	if head_only:
		for prt in parts.keys():
			if int(prt) != 0 and int(prt) != 1:
				parts.erase(prt)
	tp = _prof("npc.parts_select", tp)
	var keys := parts.keys()
	keys.sort()
	var glows := last_glow.duplicate()
	for prt in keys:
		_attach_part(sk, int(prt), String(parts[prt]), glows.get(prt))
	root.set_meta("mw_parts", parts)                    # ori: części NPC z modelami (0.52, reportTextures)
	if last_slots.has(17) and last_slots[17].kind == "light":
		_add_held_light(sk, last_slots[17].rec)
	if last_slots.has(16) and String(last_slots[16].kind) == "weapon":
		_attach_weapon(sk, last_slots[16].rec)
	tp = _prof("npc.parts_attach", tp)
	# animacje: baza + (żeńskie | zwierzęce) z pierwszeństwem
	# dokumenty .anim.json (xbase_anim ~6 MB) czytane tylko przy budowie biblioteki – wcześniej przy każdym NPC
	# (~0,5 s na postać przy pierwszym wczytaniu komórki, profil wczytywania § 20)
	var setup := npc_library_setup(kind, skel_glb, anims, fp, [] if fp else npc_extra_anims(String(npc.get("race", "")), beast, custom))
	var lib_key: String = setup[0]
	var doc_paths: Array = setup[1]
	var lib := cached_library(lib_key, doc_paths + [skel_glb], func():
		return anim_library(lib_key, doc_paths.map(func(dp): return _anim_doc(dp)), sk))
	var ap := AnimationPlayer.new()
	ap.name = "MWAnimations"
	root.add_child(ap)
	ap.add_animation_library("", lib)
	tp = _prof("npc.anim_library", tp)
	play_idle(ap, seed)
	_prof("npc.play_idle", tp)
	root.set_meta("mw_actor", "npc")
	stats.npcs += 1
	return root

const WOLF_SKIN := ["meshes/wolf/xskin.glb", "meshes/wolf/skin.glb"]
const WOLF_SKIN_1ST := ["meshes/wolf/xskin.1st.glb", "meshes/wolf/skin.1st.glb"]

## NpcStats::isWerewolf: flaga w rekordzie podanym do złożenia (gracz – player_doll) albo w stanie aktora.
func is_werewolf(npc: Dictionary, sid := "") -> bool:
	if bool(npc.get("werewolf", false)):
		return true
	var st = inventory.state if inventory != null else null
	if st != null and not sid.is_empty() and st.get("actors") is Dictionary:
		var a = st.actors.get(sid)
		return a is Dictionary and bool(a.get("werewolf", false))
	return false

## Wilkołak (NpcAnimation::updateNpcBase z Type_Werewolf): korzeń obiektu – cała skóra wilkołaka (kości i jej
## kształty, ze skinningiem i sztywne), animacje z pliku .kf tej skóry; części: głowa i włosy wilkołaka
## (tylko 3. osoba), sloty ekwipunku jak zwykle (szata wilkołaka bez części ciała).
func _build_werewolf(npc: Dictionary, sid: String, seed: int, fp: bool, race: Dictionary, female: bool) -> Node3D:
	var src: Node3D = null
	var glb := ""
	for g in (WOLF_SKIN_1ST if fp else WOLF_SKIN):
		src = models.instantiate(g)
		if src != null:
			glb = g
			break
	if src == null:
		return null
	var root := Node3D.new()
	root.name = "Model"
	# kolizja aktora z modelu klasy (Npc::getModel: base_anim / base_animkna – także w postaci wilkołaka)
	var skels: Dictionary = (records_index().get("actor", {}) as Dictionary).get("skeletons", {})
	var kind := "beast" if bool(race.get("beast", false)) else ("female" if female else "male")
	var base_src: Node3D = models.instantiate(String(skels.get(kind, skels.get("male", ""))))
	var bb = _find_bounding_box(base_src if base_src != null else src)
	if base_src != null:
		base_src.free()
	if bb is Dictionary:
		var e: Array = bb.get("extents", [])
		var cc: Array = bb.get("center", [])
		if e.size() == 3:
			root.set_meta("mw_half_extents", Vector3(float(e[0]), float(e[1]), float(e[2])))
			if cc.size() == 3:
				root.set_meta("mw_box_center", Vector3(float(cc[0]), float(cc[1]), float(cc[2])))
	var sex := "female" if female else "male"
	var rh := float((race.get("height", {}) as Dictionary).get(sex, 1.0)) if race.get("height") is Dictionary else 1.0
	var rw := float((race.get("weight", {}) as Dictionary).get(sex, 1.0)) if race.get("weight") is Dictionary else 1.0
	root.set_meta("mw_race_scale", Vector3(rw if rw > 0.0 else 1.0, rh if rh > 0.0 else 1.0, rw if rw > 0.0 else 1.0))
	var sk := build_skeleton(flatten_skeleton(src))
	root.add_child(sk)
	stats.skinned += attach_skinned(sk, src, "")
	stats.rigid += attach_model_rigid(sk, src)
	src.free()
	# ekwipunek (NpcAnimation::updateParts – sloty jak zwykle) i głowa/włosy wilkołaka
	first_person = fp
	var parts := npc_parts(npc, female, sid, null)
	first_person = false
	for prt in parts.keys():
		if int(prt) <= 1 or (int(prt) >= 2 and int(prt) <= 26 and _is_race_part(String(parts[prt]), String(npc.get("race", "")), female)):
			parts.erase(prt)
	if not fp:
		for pair in [[0, "werewolfhead"], [1, "werewolfhair"]]:
			var bp := record("bodypart", String(pair[1]))
			if not bp.is_empty() and not _part_glb(bp).is_empty():
				parts[pair[0]] = _part_glb(bp)
	var keys := parts.keys()
	keys.sort()
	for prt in keys:
		_attach_part(sk, int(prt), String(parts[prt]), last_glow.get(prt))
	var anim := glb.get_basename() + ".anim.json"            # addAnimSource(defaultSkeleton): <skóra>.kf
	var wdocs := with_additional([anim])
	var wkey := "werewolf|" + glb + ("|add" if wdocs.size() > 1 else "")
	var lib := cached_library(wkey, wdocs + [glb], func():
		return anim_library(wkey, wdocs.map(func(dp): return _anim_doc(dp)), sk))
	var ap := AnimationPlayer.new()
	ap.name = "MWAnimations"
	root.add_child(ap)
	ap.add_animation_library("", lib)
	play_idle(ap, seed)
	root.set_meta("mw_actor", "npc")
	root.set_meta("mw_werewolf", true)
	stats.npcs += 1
	return root

## Część ciała rasy (wilkołak: getBodyParts zwraca pustą listę – bez szyi, dłoni, stóp…).
func _is_race_part(glb: String, race_id: String, female: bool) -> bool:
	var body := race_parts_1st(race_id, female) if first_person else race_parts(race_id, female)
	for prt in body:
		if _part_glb(body[prt]) == glb:
			return true
	return false

## Sztywne kształty modelu (bez skinningu) przypięte do najbliższej kości przodka (setObjectRoot: cały model
## szkieletu z jego geometrią). Zwraca liczbę kształtów.
static func attach_model_rigid(sk: Skeleton3D, inst: Node) -> int:
	var meshes := []
	_meshes(inst, meshes)
	var n := 0
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.skin != null or not m.visible:
			continue
		var xf := m.transform
		var bone := ""
		var p := m.get_parent()
		while p != null and p != inst:
			if p is BoneAttachment3D:
				bone = String((p as BoneAttachment3D).bone_name)
				break
			if sk.find_bone(String(p.name)) >= 0:
				bone = String(p.name)
				break
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		if bone.is_empty() or sk.find_bone(bone) < 0:
			continue
		var copy := MeshInstance3D.new()
		copy.name = String(m.name)
		copy.mesh = m.mesh
		for si in m.get_surface_override_material_count():
			copy.set_surface_override_material(si, m.get_surface_override_material(si))
		copy.material_override = m.material_override
		copy.transform = xf
		var ba := BoneAttachment3D.new()
		ba.name = "Rigid_" + bone.replace(" ", "_")
		ba.bone_name = bone
		sk.add_child(ba)
		ba.add_child(copy)
		n += 1
	return n

## Część ciała przedmiotu (PartReference): dla kobiety część żeńska, gdy podana i istnieje; inaczej męska.
func _item_part(ref: Dictionary, female: bool) -> Dictionary:
	if female and not String(ref.get("female", "")).is_empty():
		var bp := record("bodypart", String(ref["female"]))
		if not bp.is_empty():
			return bp
	if not String(ref.get("male", "")).is_empty():
		return record("bodypart", String(ref["male"]))
	return {}

static func _model_glb(model: String) -> String:
	return "" if model.is_empty() else "meshes/" + model.replace("\\", "/").to_lower().get_basename() + ".glb"

## PRT → GLB do założenia (NpcAnimation::updateParts, 3. osoba, broń schowana).
## Wampiryzm NPC/gracza (NpcAnimation::getNpcType: wielkość efektu Wampiryzmu > 0): stałe zaklęcia (zdolność,
## choroba, zaraza, klątwa) z efektem 133 – lista zaklęć ze stanu aktora (AddSpell) albo z rekordu.
func is_vampire(npc: Dictionary, sid := "") -> bool:
	var list: Array = npc.get("spells", [])
	var st = inventory.state if inventory != null else null
	if st != null and not sid.is_empty() and st.get("actors") is Dictionary:
		var a = st.actors.get(sid)
		if a is Dictionary and a.get("spells") is Array:
			list = a.spells
	for spid in list:
		var sp := record("spell", String(spid).to_lower())
		if int(sp.get("spell_type", 0)) in [1, 2, 3, 4]:
			for e in sp.get("effects", []):
				if int(e.get("effect", -1)) == 133:
					return true
	return false

var _vampire_heads := {}

## getVampireHead: ostatnia część ciała z flagą wampira, typu skóra, miejsca głowa, tej płci i rasy; {} gdy brak.
func vampire_head(race_id: String, female: bool) -> Dictionary:
	var key := "%s|%s" % [race_id.to_lower(), female]
	if not _vampire_heads.has(key):
		var found := {}
		var all := _all("bodypart")
		for k in all:
			var b: Dictionary = all[k]
			if bool(b.get("vampire", false)) and int(b.get("mesh_type", -1)) == 0 and int(b.get("part", -1)) == 0 \
					and bool(b.get("female", false)) == female and String(b.get("race", "")).to_lower() == race_id.to_lower():
				found = b
		_vampire_heads[key] = found
	return _vampire_heads[key]

func npc_parts(npc: Dictionary, female: bool, sid := "", items_override = null) -> Dictionary:
	if equipment == null:
		equipment = Equipment.new(self)
	var slots: Dictionary
	if items_override is Dictionary:
		slots = items_override                  # gotowe miejsca {slot: {"kind","rec"}} (założone rzeczy gracza)
	else:
		var items = items_override if items_override != null else (inventory.contents(sid, npc) if inventory != null and not sid.is_empty() else null)
		slots = equipment.auto_equip(npc, items)
		if inventory != null and items is Array:
			slots = inventory.equip_state(sid, slots, items)
		slots = equipment.with_light(slots, npc, items, torches, bool(fighting.get(sid, false)))
	last_slots = slots
	var prio := {}
	var chosen := {}
	var glow := {}
	last_glow = glow
	var add := func(prt: int, p: int, glb: String, gc = null) -> bool:
		if p <= int(prio.get(prt, 0)):
			return false
		prio[prt] = p
		chosen[prt] = glb
		if gc is Color:
			glow[prt] = gc
		else:
			glow.erase(prt)
		return true
	var reserve := func(prt: int, p: int) -> void:
		if p > int(prio.get(prt, 0)):
			prio[prt] = p
			chosen.erase(prt)
			glow.erase(prt)
	for sl in SLOT_LIST:
		var slot: int = sl[0]
		if not slots.has(slot):
			continue
		var it: Dictionary = slots[slot]
		if slot == 0:                                   # hełm zdejmuje włosy
			prio.erase(1)
			chosen.erase(1)
		var p := 0
		if it.kind == "clothing" or it.kind == "armor":
			p = ((int(sl[1]) + 1) << 1) + (1 if it.kind == "armor" else 0)
			stats.equipped += 1
			var gc = Glow.enchantment_color(it.rec, record)
			for ref in it.rec.get("parts", []):
				var bp := _item_part_1st(ref, female) if first_person else _item_part(ref, female)
				var prt := int(ref.get("part", -1))
				if not bp.is_empty() and not _part_glb(bp).is_empty():
					add.call(prt, p, _part_glb(bp), gc)
				else:
					reserve.call(prt, p)
		if slot == 11:
			for prt in ROBE_RESERVED:
				reserve.call(prt, p)
		elif slot == 10:
			for prt in SKIRT_RESERVED:
				reserve.call(prt, p)
	if int(prio.get(0, 0)) < 1 and not first_person:
		var head := record("bodypart", String(npc.get("head", "")))
		# NpcAnimation: wampir (efekt Wampiryzmu > 0, nie wilkołak) – głowa wampira rasy i płci (getVampireHead)
		if is_vampire(npc, sid):
			var vh := vampire_head(String(npc.get("race", "")), female)
			if not vh.is_empty():
				head = vh
		if not head.is_empty():
			add.call(0, 1, _part_glb(head))
	if int(prio.get(1, 0)) < 1 and int(prio.get(0, 0)) <= 1 and not first_person:
		var hair := record("bodypart", String(npc.get("hair", "")))
		if not hair.is_empty():
			add.call(1, 1, _part_glb(hair))
	# światło w lewej ręce (pochodnia) – model światła na kości tarczy
	if slots.has(17) and slots[17].kind == "light" and int(prio.get(10, 0)) < 1:
		var lg := _model_glb(String(slots[17].rec.get("model", "")))
		if not lg.is_empty():
			add.call(10, 1, lg)
	# tarcza w lewej ręce (showCarriedLeft): bez części ciała – model przedmiotu
	if slots.has(17) and slots[17].kind == "armor" and int(prio.get(10, 0)) < 1:
		var shield_glb := ""
		for ref in slots[17].rec.get("parts", []):
			if int(ref.get("part", -1)) == 10:
				shield_glb = _part_glb(_item_part(ref, female))
		if shield_glb.is_empty():
			shield_glb = _model_glb(String(slots[17].rec.get("model", "")))
		if not shield_glb.is_empty():
			add.call(10, 1, shield_glb, Glow.enchantment_color(slots[17].rec, record))
	var body := race_parts_1st(String(npc.get("race", "")), female) if first_person else race_parts(String(npc.get("race", "")), female)
	for prt in range(2, 27):
		if int(prio.get(prt, 0)) < 1 and body.has(prt):
			add.call(prt, 1, _part_glb(body[prt]))
	if first_person:                                    # widok pierwszej osoby: ręce, tarcza/pochodnia
		for prt in chosen.keys():
			if not int(prt) in FP_PARTS:
				chosen.erase(prt)
	return chosen

const FP_PARTS := [6, 7, 8, 9, 10, 11, 12, 13, 14]      # dłonie, nadgarstki, tarcza, przedramiona, ramiona
const ARM_MESH_PARTS := [5, 6, 7, 8]                    # MP_Hand, MP_Wrist, MP_Forearm, MP_Upperarm

## addPartGroup (VM_FirstPerson): część „<id>.1st”; bez niej – część 3. osoby tylko dla dłoni, nadgarstka,
## przedramienia i ramienia.
func _item_part_1st(ref: Dictionary, female: bool) -> Dictionary:
	for key in (["female", "male"] if female else ["male"]):
		var id := String(ref.get(key, ""))
		if id.is_empty():
			continue
		var bp := record("bodypart", id + ".1st")
		if bp.is_empty():
			bp = record("bodypart", id)
			if not bp.is_empty() and not int(bp.get("part", -1)) in ARM_MESH_PARTS:
				bp = {}
		if not bp.is_empty():
			return bp
	return {}

## getBodyParts(firstPerson): części rasy „…1st”; ręce bez części 1st – część 3. osoby (zastępcza dla ramion).
func race_parts_1st(race: String, female: bool) -> Dictionary:
	var key := race.to_lower() + ("|f" if female else "|m") + "|1st"
	if _race_parts.has(key):
		return _race_parts[key]
	var parts := {}
	var bodies := _all("bodypart")
	var ids := bodies.keys()
	ids.sort()
	for id in ids:
		var bp: Dictionary = bodies[id]
		if not String(id).ends_with("1st") or int(bp.get("mesh_type", 0)) != 0:
			continue
		if String(bp.get("race", "")).to_lower() != race.to_lower():
			continue
		var part_female := bool(bp.get("female", false))
		for prt in MESH_TO_PARTS.get(int(bp.get("part", -1)), []):
			if female and not part_female:
				if not parts.has(prt):
					parts[prt] = bp
			elif part_female == female:
				parts[prt] = bp
	var third := race_parts(race, female)
	for prt in third:
		if not parts.has(prt) and int(third[prt].get("part", -1)) in ARM_MESH_PARTS:
			parts[prt] = third[prt]
	_race_parts[key] = parts
	return parts

## Światło trzymanej pochodni (Actors::updateEquippedLight → addExtraLight): promień i barwa z rekordu LIGH.
func _add_held_light(sk: Skeleton3D, rec: Dictionary) -> void:
	var att: BoneAttachment3D = null
	for c in sk.get_children():
		if c is BoneAttachment3D and (c as BoneAttachment3D).bone_name == "Shield Bone":
			att = c
	if att == null:                                     # pochodnia bez modelu – samo światło
		if sk.find_bone("Shield Bone") < 0:
			return
		att = BoneAttachment3D.new()
		att.bone_name = "Shield Bone"
		sk.add_child(att)
	var l := OmniLight3D.new()
	l.name = "HeldLight"
	var col: Array = rec.get("color", [255, 200, 120, 0])
	MWCellBuilder.configure_light(l, float(rec.get("radius", 128)), Color8(int(col[0]), int(col[1]), int(col[2])), int(rec.get("flags", 0)))
	att.add_child(l)
	stats["held_lights"] = int(stats.get("held_lights", 0)) + 1

## Broń w prawej ręce (NpcAnimation::updateParts – CarriedRight): model broni na kości z weapontype.cpp
## („Weapon Bone”, łuk – „Weapon Bone Left”), ukryty do dobycia (showWeapons; [Game] weapon sheathing wyłączone
## jak domyślnie w OpenMW – schowana broń niewidoczna). Węzeł „MWWeapon”.
func _attach_weapon(sk: Skeleton3D, rec: Dictionary, model: Node = null) -> void:
	var obj: Dictionary = db.get_object(String(rec.get("id", ""))) if db != null else {}
	var glb := String(obj.get("glb", ""))
	if glb.is_empty() or not bool(obj.get("glb_ok", true)):
		return
	var bone := "Weapon Bone Left" if int(rec.get("weapon_type", 0)) == 9 else "Weapon Bone"
	var inst: Node3D = models.instantiate(glb)
	if inst == null:
		return
	inst.name = "MWWeapon"
	inst.visible = false
	MWCellBuilder._strip_collision(inst)   # broń zmieniona w grze: jej kolizja wypychała postać (NPC wylatywał z areny)
	var gc = Glow.enchantment_color(rec, record)
	if gc is Color:                         # ActorAnimation::updateHolsteredWeapon / showWeapon: zaklęta broń
		Glow.apply(inst, gc, models.data_root)
	if not attach_weapon_node(sk, inst, bone, model):
		inst.free()
		return
	stats["weapons"] = int(stats.get("weapons", 0)) + 1

## Zmiana broni postaci w grze (AI, Equip): stary model „MWWeapon” usunięty, nowy na kości; rec pusty – bez broni.
func swap_weapon(model: Node, rec: Dictionary) -> void:
	for old in model.find_children("MWWeapon", "Node3D", true, false):
		old.name = "MWWeapon_old"
		old.queue_free()
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if not rec.is_empty() and not sks.is_empty():
		_attach_weapon(sks[0] as Skeleton3D, rec, model)

## WeaponAnimation::attachArrow (NpcAnimation::getArrowBone): model amunicji na kości z typu amunicji
## (strzała – „Bip01 Arrow”, bełt – „ArrowBone”) w szkielecie postaci, inaczej na węźle „ArrowBone” modelu broni.
## ammo_id pusty – detachArrow. Węzeł „MWAmmo”. Zwraca, czy amunicja jest dołączona.
func set_ammo(model: Node, ammo_id: String) -> bool:
	if model == null:
		return false
	for old in model.find_children("MWAmmo", "Node3D", true, false):
		old.queue_free()
		old.name = "MWAmmo_old"
	if ammo_id.is_empty() or db == null or models == null:
		return false
	var obj: Dictionary = db.get_object(ammo_id)
	var glb := String(obj.get("glb", ""))
	if glb.is_empty():
		return false
	var rec: Dictionary = record("weapon", ammo_id)
	var bone := "Bip01 Arrow" if int(rec.get("weapon_type", 12)) == 12 else "ArrowBone"
	var inst: Node3D = models.instantiate(glb)
	if inst == null:
		return false
	inst.name = "MWAmmo"
	MWCellBuilder._strip_collision(inst)   # model amunicji bez kolizji (inaczej pcha postać gracza)
	var gc = Glow.enchantment_color(rec, record)
	if gc is Color:                         # NpcAnimation::attachArrow: poświata zaklętej amunicji
		Glow.apply(inst, gc, models.data_root)
	var sk := model.find_child("Skeleton", true, false) as Skeleton3D
	if sk != null and sk.find_bone(bone) >= 0:
		attach_rigid(sk, inst, bone)
		return true
	var w := model.find_child("MWWeapon", true, false)
	var ab := find_mw_node(w, "ArrowBone") if w != null else null
	if ab == null:
		inst.free()
		return false
	ab.add_child(inst)
	return true

## Dołączenie modelu broni: kość wg typu broni (weapontype.cpp mAttachBone, łuk – „Weapon Bone Left”), a gdy
## szkielet jej nie ma – „Weapon Bone” (NpcAnimation::updateParts: sPartList[PRT_Weapon] jako zapas;
## CreatureWeaponAnimation::updatePart). Etap 10: zapas także dla modelu pierwszej osoby i postaci bez `model`
## (wcześniej łuk w base_anim / base_anim.1st – bez „Weapon Bone Left” – nie był dołączany wcale).
static func attach_weapon_node(sk: Skeleton3D, inst: Node3D, bone: String, model: Node = null) -> bool:
	if attach_rigid(sk, inst, bone) or (model != null and attach_to_node(model, inst, bone)):
		return true
	if bone == "Weapon Bone":
		return false
	return attach_rigid(sk, inst, "Weapon Bone") or (model != null and attach_to_node(model, inst, "Weapon Bone"))

## Węzeł modelu o nazwie NIF (extras.mw_name albo nazwa węzła) – kości stworzeń bywają zwykłymi węzłami.
static func find_mw_node(model: Node, name: String) -> Node3D:
	var lname := name.to_lower()
	for n in model.find_children("*", "Node3D", true, false):
		var nm := String(MWModelCache.extras_of(n).get("mw_name", n.name))
		if nm.to_lower() == lname:
			return n
	return null

## Mocowanie do węzła modelu (kość jako węzeł); lewa strona odbita jak w attach_rigid.
static func attach_to_node(model: Node, inst: Node3D, bone: String) -> bool:
	var n := find_mw_node(model, bone)
	if n == null:
		return false
	if bone.contains("Left"):
		inst.scale = Vector3(-1, 1, 1)
	n.add_child(inst)
	return true

## showCarriedLeft: widoczność lewej ręki – tarcza (część na „Shield Bone”, MWShield stworzeń) i trzymane światło.
static func set_carried_left_visible(model: Node, on: bool) -> void:
	if model == null:
		return
	for ba in model.find_children("*", "BoneAttachment3D", true, false):
		if (ba as BoneAttachment3D).bone_name == "Shield Bone":
			(ba as Node3D).visible = on
	for n in model.find_children("MWShield", "Node3D", true, false):
		(n as Node3D).visible = on

## showWeapons: widoczność modelu broni postaci.
static func set_weapon_visible(model: Node, on: bool) -> void:
	if model == null:
		return
	var w := model.find_child("MWWeapon", true, false) as Node3D
	if w != null:
		w.visible = on

## NpcAnimation::addControllers (PRT_Weapon – źródło WeaponAnimationTime): animacje własne modelu broni (glTF
## „default” z kontrolerów NIF – cięciwa, ArrowBone łuku i kuszy) ustawiane na czas `t` grupy broni, nie
## odtwarzane samodzielnie. Zwraca liczbę prowadzonych odtwarzaczy.
static func drive_weapon_controllers(model: Node, t: float) -> int:
	if model == null:
		return 0
	var w := model.find_child("MWWeapon", true, false)
	if w == null:
		return 0
	var n := 0
	for c in w.find_children("*", "AnimationPlayer", true, false):
		var ap := c as AnimationPlayer
		if String(ap.name).begins_with("MWCtl_"):
			continue                                     # kontrolery widoczności/UV – własny czas
		var lst := Array(ap.get_animation_list()).filter(func(x): return String(x) != "RESET")
		if lst.is_empty():
			continue
		var an: String = "default" if ap.has_animation("default") else String(lst[0])
		if ap.assigned_animation != an:
			ap.play(an)
		ap.pause()
		var length := ap.get_animation(an).length
		ap.seek(clampf(t, 0.0, length), true)            # ControllerFunction (klamra – bez zapętlenia)
		n += 1
	return n

## Stworzenie: model z biblioteką animacji z xname.kf (dołączoną przez MWModelCache) – bezczynność w pętli.
func animate_creature(model: Node, seed: int = 0, anim_json := "", rec := {}, glb := "") -> bool:
	var ap := model.get_node_or_null("MWAnimations") as AnimationPlayer
	if ap == null:
		for c in model.get_children():
			if c is AnimationPlayer:
				ap = c
				break
	if bool(rec.get("bipedal", false)):
		ap = _bipedal_anims(model, ap, anim_json, glb)
	elif ap != null and not anim_json.is_empty():
		_additional_creature_anims(model, ap, anim_json, glb)
	if ap == null:
		return false
	_ensure_text_keys(ap, anim_json)
	stats.creatures += 1
	return play_idle(ap, seed)

## Klucze tekstowe grup (mw_text_keys) dla animacji z wypieczonych scen sprzed ich dodania: z pliku .anim.json
## stworzenia (raz na zasób – animacje sceny są współdzielone).
var _keys_done := {}
func _ensure_text_keys(ap: AnimationPlayer, anim_json: String) -> void:
	if anim_json.is_empty() or _keys_done.has(anim_json):
		return
	_keys_done[anim_json] = true
	var missing := false
	for nm in ap.get_animation_list():
		if not ap.get_animation(nm).has_meta("mw_text_keys_abs"):
			missing = true
			break
	if not missing:
		return
	var path := MWModelCache.resolve_root(models.data_root, anim_json).path_join(anim_json)
	var doc := MWControllers.load_anim_json(path)
	var clips: Dictionary = doc.get("clips", {})
	for nm in ap.get_animation_list():
		var a := ap.get_animation(nm)
		if a.has_meta("mw_text_keys_abs") or not clips.has(String(nm)):
			continue
		var c: Dictionary = clips[String(nm)]
		if not a.has_meta("mw_text_keys"):
			a.set_meta("mw_text_keys", MWControllers.group_text_keys(doc, String(nm), float(c["start"]), float(c["stop"])))
		a.set_meta("mw_text_keys_abs", MWControllers.group_text_keys(doc, String(nm), float(c["start"]), float(c["stop"]), true))
		if not a.has_meta("mw_clip_start"):
			a.set_meta("mw_clip_start", float(c["start"]))

## Stworzenie bez flagi Bipedal: biblioteka z własnego .kf i animations/<kf>/ zamiast wypieczonej w modelu – tamta ma
## surowe klipy (korzeń z przesunięciem: model odjeżdżał i wracał co cykl, pętla od „start” do „stop”).
func _additional_creature_anims(model: Node, ap: AnimationPlayer, anim_json: String, glb: String) -> void:
	var root: Node = ap.get_node(ap.root_node) if ap.get_parent() != null else model
	if root == null:
		root = model
	var paths := with_additional([anim_json])
	var key := "crea_add|" + glb
	var lib := cached_library(key, paths + [glb], func():
		return anim_library(key, paths.map(func(dp): return _anim_doc(dp)), null, "", MWControllers._anim_targets(root)))
	if ap.has_animation_library(""):
		ap.remove_animation_library("")
	ap.add_animation_library("", lib)

## CreatureAnimation (flaga Bipedal): najpierw animacje xbase_anim (addAnimSource(xbaseanim)), potem własne
## stworzenia z pierwszeństwem – na kościach szkieletu modelu (Bip01 …). Biblioteka wspólna dla modelu.
func _bipedal_anims(model: Node, ap: AnimationPlayer, anim_json: String, glb: String) -> AnimationPlayer:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return ap
	var sk := sks[0] as Skeleton3D
	var base := String((records_index().get("actor", {}) as Dictionary).get("anims", {}).get("base", ""))
	if base.is_empty():
		return ap
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "MWAnimations"
		model.add_child(ap)
	var root: Node = ap.get_node(ap.root_node) if ap.is_inside_tree() or ap.get_parent() != null else model
	if root == null:
		root = model
	var prefix := String(root.get_path_to(sk))
	# kości i węzły modelu (nogi szkieletu to zwykłe węzły, nie kości Skeleton3D – ścieżki węzłów)
	var paths := [base] + ([anim_json] if not anim_json.is_empty() else [])
	var all_paths := with_additional(paths)
	var ckey := "crea|" + glb + "|" + prefix + ("|add" if all_paths.size() != paths.size() else "")
	var lib := cached_library(ckey, all_paths + [glb], func():
		return anim_library(ckey, all_paths.map(func(dp): return _anim_doc(dp)), sk, prefix, MWControllers._anim_targets(root)))
	if ap.has_animation_library(""):
		ap.remove_animation_library("")
	ap.add_animation_library("", lib)
	model.set_meta("mw_bipedal", true)
	return ap

## CreatureWeaponAnimation::updateParts: broń w prawej ręce (kość wg typu broni, ukryta do showWeapons) i tarcza
## na „Shield Bone” u stworzeń z flagą „Weapon & Shield” (ekwipunek jak u NPC – autoEquip).
func attach_creature_items(model: Node, rec: Dictionary, sid: String) -> void:
	if not bool(rec.get("weapon_and_shield", false)):
		return
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	if equipment == null:
		equipment = Equipment.new(self)
	var items = inventory.contents(sid, rec) if inventory != null and not sid.is_empty() else null
	var slots: Dictionary = equipment.auto_equip(rec, items, false)
	if inventory != null and items is Array:
		slots = inventory.equip_state(sid, slots, items)
	if slots.has(16) and String(slots[16].kind) == "weapon":
		_attach_weapon(sk, slots[16].rec, model)
	if slots.has(17) and String(slots[17].kind) == "armor":
		var g := _model_glb(String(slots[17].rec.get("model", "")))
		var inst: Node3D = models.instantiate(g) if not g.is_empty() else null
		if inst != null:
			inst.name = "MWShield"
			MWCellBuilder._strip_collision(inst)
			var gc = Glow.enchantment_color(slots[17].rec, record)
			if gc is Color:
				Glow.apply(inst, gc, models.data_root)
			if not attach_rigid(sk, inst, "Shield Bone") and not attach_to_node(model, inst, "Shield Bone"):
				inst.free()
