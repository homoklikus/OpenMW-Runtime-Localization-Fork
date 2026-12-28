class_name MWCellBuilder
extends RefCounted
## Buduje węzeł Godota dla komórki: teren + referencje (modele GLB, światła) + metadane.
## Każda referencja to Node3D "MWRef" z meta: mw_sid, mw_base, mw_source – używane przez grę i CS 2.0.

var db: MWWorldDB
var models: MWModelCache
var editor_mode := false        # CS 2.0: bez kolizji terenu, modele jako dzieci bez właściciela
var with_lights := true
var with_water := true
var show_markers := false
var state = null                # mw_game_state.gd – różnice stanu gry (gra; w CS 2.0 brak)
var actors = null               # mw_actor_visual.gd – wygląd NPC i animacje stworzeń (etap 2)
var flora = null                # mw_flora.gd – roślinność komórek zewnętrznych (gra; w CS 2.0 wyłączona)       # znaczniki edytora widoczne także poza CS 2.0 (diagnostyka)
var stats := {"cells": 0, "refs": 0, "missing_model": 0, "no_model": 0, "markers": 0, "build_ms": 0.0}

## Obiekty-znaczniki Morrowinda: punkty docelowe zaklęć i skryptów (Interwencja Almsivi/Boska,
## więzienie, północ mapy) oraz pomocnicze znaczniki drzwi i podróży z Construction Set.
## Gra ich nie rysuje (tak samo OpenMW) – zostają w danych, bez modelu i kolizji. W CS 2.0 widoczne.
const HIDDEN_MARKERS := ["templemarker", "divinemarker", "prisonmarker", "northmarker",
		"doormarker", "travelmarker"]

static func is_hidden_marker(base_id: String) -> bool:
	return base_id.to_lower() in HIDDEN_MARKERS

const InventoryScript := preload("res://scripts/mw/mw_inventory.gd")
const ActorScript := preload("res://scripts/mw/mw_actor.gd")
const ActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")

## Poziom wody komórki (m): wnętrze – z rekordu (water_height_m); świat zewnętrzny – −1 j. jak MWWorld::Cell
## (mWaterHeight = −1 dla komórek zewnętrznych), nie 0 – teren na wysokości 0 leży nad wodą (bez „kałuż”).
static func water_height_m(c: Dictionary) -> float:
	if not c.get("interior", false):
		return -1.0 / MWCoords.UNITS_PER_METER
	return float(c.get("water_height_m", 0.0))

func _init(world_db: MWWorldDB, model_cache: MWModelCache) -> void:
	actors = ActorVisual.new(world_db, model_cache)
	db = world_db
	models = model_cache

const Prof := preload("res://scripts/mw/mw_load_prof.gd")

func build_cell(key: String) -> Node3D:
	var job := begin_cell(key)
	if job.is_empty():
		return null
	step_cell(job, -1)
	return job.root

## Budowa komórki w częściach (mw_cell_ahead.gd): begin_cell przygotowuje opis, step_cell pracuje najwyżej budget_us
## mikrosekund (< 0 – do końca) i zwraca true, gdy korzeń jest gotowy. Kolejność i wynik jak budowa naraz.
func begin_cell(key: String) -> Dictionary:
	var c := db.get_cell(key)
	if c.is_empty():
		return {}
	var root := Node3D.new()
	root.name = "Cell_" + key.replace(":", "_").replace(",", "_").replace(" ", "_")
	root.set_meta("mw_cell_key", key)
	root.set_meta("mw_cell_name", c.get("name", ""))
	return {"key": key, "c": c, "root": root, "refs": null, "i": 0, "stage": 0, "us": 0, "done": false}

func step_cell(job: Dictionary, budget_us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while not job.done:
		_step_cell(job, t0, budget_us)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	job.us += Time.get_ticks_usec() - t0
	if job.done:
		stats.cells += 1
		stats.build_ms += job.us / 1000.0
	return job.done

func _step_cell(job: Dictionary, t0: int, budget_us: int) -> void:
	var key: String = job.key
	var c: Dictionary = job.c
	var root: Node3D = job.root
	var tp := Time.get_ticks_usec()
	match int(job.stage):
		0:
			if not c.get("interior", false) and (c.get("terrain") != null or c.get("grid") is Array):
				var t := db.get_terrain(c["terrain"]) if c.get("terrain") != null \
					else db.default_terrain(Vector2i(int(c.grid[0]), int(c.grid[1])))
				var tn := MWTerrain.build(t, db.data_root, not editor_mode)
				if tn:
					preload("res://scripts/mw/mw_water_reflection.gd").set_layers(tn, 1 << 13)     # Mask_Terrain
					root.add_child(tn)
			var wov = (state.player.get("cell_water", {}) as Dictionary).get(key) if state != null and state.player.get("cell_water") is Dictionary else null
			if with_water and c.get("has_water", false):
				if c.get("interior", false):
					root.add_child(MWEnvironment.water_plane(600.0, float(wov) / MWCoords.UNITS_PER_METER if wov != null else float(c.get("water_height_m", 0.0))))
				elif c.has("origin_godot"):
					var o: Array = c["origin_godot"]
					var size := MWCoords.CELL_SIZE / MWCoords.UNITS_PER_METER
					var w := MWEnvironment.water_plane(size, water_height_m(c))
					w.position = Vector3(o[0] + size / 2.0, w.position.y, o[2] - size / 2.0)
					root.add_child(w)
			var refs_node := Node3D.new()
			refs_node.name = "Refs"
			root.add_child(refs_node)
			job.refs = refs_node
			job.stage = 1
			Prof.add("cell.terrain_water", Time.get_ticks_usec() - tp)
		1:
			var list: Array = c.get("refs", [])
			var i: int = job.i
			while i < list.size():
				var r: Dictionary = list[i]
				i += 1
				if state != null:
					var mc: String = state.moved_cell(String(r.get("sid", "")))
					if mc != "" and mc != key:
						continue                                   # przeniesiona do innej komórki (World::moveObject)
				var n := build_ref(state.apply_to_ref(r) if state != null else r)
				if n:
					job.refs.add_child(n)
				if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
					break
			job.i = i
			if i >= list.size():
				job.stage = 2
			Prof.add("cell.refs", Time.get_ticks_usec() - tp)
		2:
			if state != null and state.has_method("dynamic_refs"):     # przedmioty położone w grze (dyn#N)
				for r in state.dynamic_refs(key):
					var dn := build_ref(r)
					if dn:
						job.refs.add_child(dn)
				for r in state.moved_refs(key):                    # referencje przeniesione z innych komórek
					var mn := build_ref(r)
					if mn:
						job.refs.add_child(mn)
			Prof.add("cell.refs", Time.get_ticks_usec() - tp)
			tp = Time.get_ticks_usec()
			# poziom wody komórki dla aktorów (pływanie NPC i stworzeń jak gracza; bez tego toną i chodzą po dnie)
			var wl := actor_water_level(key, c)
			# World::getTerrainHeightAt pod każdym aktorem (adjustPosition przy pierwszej aktualizacji aktora)
			var tdat: Dictionary = {}
			if not c.get("interior", false):
				tdat = db.get_terrain(c["terrain"]) if c.get("terrain") != null \
					else (db.default_terrain(Vector2i(int(c.grid[0]), int(c.grid[1]))) if c.get("grid") is Array else {})
			for n in (job.refs as Node).get_children():
				if n.has_meta("mw_actor") and "water_level" in n:
					n.water_level = wl
					if "terrain_height" in n and not tdat.is_empty():
						var o: Array = tdat["origin_godot"]
						n.terrain_height = MWTerrain.height_at(tdat, (n as Node3D).position - Vector3(o[0], o[1], o[2]))
			Prof.add("cell.actor_levels", Time.get_ticks_usec() - tp)
			job.stage = 3
		3:
			if flora != null and not editor_mode and not c.get("interior", false):
				var fl: Node3D = flora.build_cell(key)
				if fl:
					root.add_child(fl)
			Prof.add("cell.flora", Time.get_ticks_usec() - tp)
			job.done = true

## Lista stworzeń może wskazywać też NPC (np. db_assassins z Tribunala – zabójcy na dziedzińcu Moril Manor).
const ACTOR_TYPES := ["CREA", "NPC_"]

## Punkt pojawiania się stworzenia (CreatureLevList w komórce, OpenMW: CreatureLevList::insertObjectRendering →
## getLevelledItem po poziomie gracza): wylosowane stworzenie zastępuje bazę referencji (ten sam sid – stan gry,
## AI i zapis odnoszą się do niego). Losowanie deterministyczne wg ziarna zapisu i sid (jak inwentarze).
func _spawn_leveled(r: Dictionary) -> Dictionary:
	var list: Dictionary = actors.record("leveledcreature", String(r.get("base", "")).to_lower())
	var sid := String(r.get("sid", ""))
	# CreatureLevListCustomData: wylosowane stworzenie zostaje do odrodzenia (mw_respawn.gd), także po awansie gracza
	var e := {}
	if state != null and state.get("respawn") is Dictionary:
		if not state.respawn.get("lists") is Dictionary:
			state.respawn["lists"] = {}
		if not state.respawn.lists.has(sid):
			state.respawn.lists[sid] = {"n": 0}
		e = state.respawn.lists[sid]
	var pick := String(e.get("base", ""))
	if not e.has("base"):
		var rng := RandomNumberGenerator.new()
		var n := int(e.get("n", 0))
		rng.seed = hash("%d|%s|levc" % [int(state.seed) if state != null else 0, sid]) if n == 0 \
			else hash("%d|%s|levc|%d" % [int(state.seed), sid, n])
		pick = _leveled_creature(list, rng, int((state.player as Dictionary).get("level", 1)) if state != null else 1, 0)
		e["base"] = pick
		e["n"] = n + 1
	if pick.is_empty():
		return {}
	var out := r.duplicate()
	out["base"] = pick
	out["leveled_from"] = String(r.get("base", ""))
	return out

## Stworzenia, które lista może wylosować na danym poziomie (wczytywanie z wyprzedzeniem).
func leveled_candidates(id: String, level: int, depth := 0) -> Array:
	var list: Dictionary = actors.record("leveledcreature", id.to_lower())
	if list.is_empty():
		return [id.to_lower()] if String(db.get_object(id).get("type", "")) in ACTOR_TYPES else []
	var highest := 0
	for it in list.get("items", []):
		if int(it.get("level", 0)) <= level:
			highest = maxi(highest, int(it.get("level", 0)))
	var out := []
	for it in list.get("items", []):
		var lv := int(it.get("level", 0))
		if depth <= 16 and lv <= level and ((int(list.get("flags", 0)) & 1) != 0 or lv == highest):
			for c in leveled_candidates(String(it.get("id", "")), level, depth + 1):
				if not out.has(c):
					out.append(c)
	return out

func _leveled_creature(list: Dictionary, rng: RandomNumberGenerator, level: int, depth: int) -> String:
	if list.is_empty() or depth > 16 or rng.randi_range(0, 99) < int(list.get("chance_none", 0)):
		return ""
	var items: Array = list.get("items", [])
	var highest := 0
	for it in items:
		var lv := int(it.get("level", 0))
		if lv > highest and lv <= level:
			highest = lv
	var all_levels := (int(list.get("flags", 0)) & 1) != 0        # CreatureLevList::AllLevels
	var cand := []
	for it in items:
		var lv := int(it.get("level", 0))
		if level >= lv and (all_levels or lv == highest):
			cand.append(String(it.get("id", "")).to_lower())
	if cand.is_empty():
		return ""
	var pick: String = cand[rng.randi_range(0, cand.size() - 1)]
	var nested: Dictionary = actors.record("leveledcreature", pick)
	if not nested.is_empty():
		return _leveled_creature(nested, rng, level, depth + 1)
	return pick if String(db.get_object(pick).get("type", "")) in ACTOR_TYPES else ""

const Glow := preload("res://scripts/mw/mw_glow.gd")
const SwitchNodes := preload("res://scripts/mw/mw_switch_nodes.gd")
## Klasy bez Class::insertObject w OpenMW (bez ciała fizycznego); część ciała (BODY) może stać w komórce jako referencja.
const NON_SOLID := ["WEAP", "ARMO", "CLOT", "BOOK", "MISC", "APPA", "LOCK", "PROB", "REPA", "ALCH", "INGR", "BODY"]
const GLOW_FILES := {"WEAP": "weapon", "ARMO": "armor", "CLOT": "clothing", "BOOK": "book"}

## Poziom wody komórki (y w Godocie) dla aktorów – SetWaterLevel albo dane; −INF – bez wody.
func actor_water_level(key: String, c: Dictionary) -> float:
	if not c.get("has_water", false):
		return -INF
	var wov = (state.player.get("cell_water", {}) as Dictionary).get(key) if state != null and state.player.get("cell_water") is Dictionary else null
	return float(wov) / MWCoords.UNITS_PER_METER if wov != null else water_height_m(c)

func build_ref(r: Dictionary) -> Node3D:
	if not Prof.on:
		return _build_ref(r)
	var t0 := Time.get_ticks_usec()
	var n := _build_ref(r)
	var ty := String(db.get_object(r.get("base", "")).get("type", "?"))
	Prof.add("ref." + (ty if ty in ["NPC_", "CREA", "LIGH", "STAT", "CONT", "DOOR", "ACTI", "LEVC"] else "other"),
		Time.get_ticks_usec() - t0)
	return n

func _build_ref(r: Dictionary) -> Node3D:
	var base := db.get_object(r.get("base", ""))
	var atype := String(base.get("type", ""))
	if atype == "LEVC" and not editor_mode and actors != null and not r.get("disabled", false):
		var sp := _spawn_leveled(r)
		if not sp.is_empty():
			r = sp
			base = db.get_object(String(r.base))
			atype = String(base.get("type", ""))
	# NPC i stworzenia jako MWActor (etap 2: bez AI – stoją w miejscu; ruch i kontrolery AI w etapie 8)
	var is_actor := (atype == "NPC_" or atype == "CREA") and not editor_mode
	var n: Node3D = ActorScript.new() if is_actor else Node3D.new()
	if is_actor:
		n.kind = "npc" if atype == "NPC_" else "creature"
		n.record_id = String(r.get("base", "")).to_lower()
		n.sid = String(r.get("sid", ""))
		n.collide = true
	n.name = _safe_name(r.get("base", "ref") + "_" + String(r.get("sid", "")).get_slice("#", 1))
	n.transform = MWCoords.ref_transform(r)
	if is_actor and r.has("mw"):
		# makeActorOsgQuat: węzeł aktora obrócony tylko wokół Z (kąty X/Y zostają w danych – GetAngle, kamera)
		var sc := n.basis.get_scale().x
		n.basis = Basis(Vector3.UP, -float(r.mw.rot[2])).scaled(Vector3(sc, sc, sc))
	n.set_meta("mw_sid", r.get("sid", ""))
	n.set_meta("mw_base", r.get("base", ""))
	n.set_meta("mw_source", r.get("source", ""))
	if r.has("extra"):
		n.set_meta("mw_extra", r["extra"])
	stats.refs += 1
	if r.get("disabled", false):     # wyłączona w GameState (Disable, usunięta, podniesiona…) – węzeł bez modelu
		n.set_meta("mw_disabled", true)
		n.visible = false
		if is_actor:                    # wyłączony albo usunięty aktor zostawiał niewidzialną kolizję i spadał
			n.collide = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
		return n
	if is_hidden_marker(String(r.get("base", ""))):
		n.set_meta("mw_marker", true)
		stats.markers += 1
		if not (editor_mode or show_markers):
			return n
	if base.is_empty():
		n.set_meta("mw_missing_base", true)
		return n
	var btype := String(base.get("type", ""))
	if btype == "NPC_" and actors != null and actors.available():
		if actors.inventory == null and state != null:
			actors.inventory = InventoryScript.new(actors, state)
		if _npc_model(n, String(r.get("base", "")), String(r.get("sid", ""))):
			return n
	var glb: String = base.get("glb", "")
	if not glb.is_empty():
		var m := models.instantiate(glb)
		if m:
			m.name = "Model"
			n.add_child(m)
			if btype == "CREA" and actors != null:
				var crec: Dictionary = actors.record("creature", String(r.get("base", "")).to_lower())
				actors.animate_creature(m, String(r.get("sid", "")).hash(), String(base.get("anim", "")), crec, glb)
				if bool(crec.get("weapon_and_shield", false)) and not editor_mode:
					if actors.inventory == null and state != null:
						actors.inventory = InventoryScript.new(actors, state)
					actors.attach_creature_items(m, crec, String(r.get("sid", "")))
				n.set_meta("mw_actor", "creature")
			if is_actor:
				_strip_collision(m)
				preload("res://scripts/mw/mw_water_reflection.gd").set_layers(m, 1 << 11)      # Mask_Actor
				_fit_capsule(n, m, actors.record("creature", String(r.get("base", ""))) if actors != null else {})
			elif GLOW_FILES.has(btype) and actors != null:
				# ObjectAnimation: zaklęty przedmiot w świecie – poświata (addEnchantedGlow)
				var irec: Dictionary = actors.record(GLOW_FILES[btype], String(r.get("base", "")).to_lower())
				var gc = Glow.enchantment_color(irec, actors.record)
				if gc is Color:
					Glow.apply(m, gc, models.data_root)
					n.set_meta("mw_glow", true)
			if btype in NON_SOLID or (btype == "LIGH" and (int((base.get("light", {}) as Dictionary).get("flags", 0)) & 2) != 0):
				for b in m.find_children("*", "StaticBody3D", true, false):
					(b as StaticBody3D).collision_layer = MWCoords.LAYER_ITEM
			elif btype == "DOOR":
				for b in m.find_children("*", "StaticBody3D", true, false):
					if (b as StaticBody3D).collision_layer & 1:      # nie model „NC” (bez kolizji ze światem)
						(b as StaticBody3D).collision_layer |= MWCoords.LAYER_DOOR
			if not is_actor and not editor_mode:
				var sk: Array = SwitchNodes.kinds(models.get_scene(glb))
				if sk[0] or sk[1]:
					_setup_switches(n, m, sk, btype, r)
		else:
			stats.missing_model += 1
			n.add_child(_placeholder())
	else:
		stats.no_model += 1
	# światła ujemne (np. „dark_128”) pomijane jak w OpenMW przy oświetleniu shaderami (lightmanager.cpp:
	# „Ignore negative lights”) – w Godocie dawały czarne plamy, których OpenMW nie rysuje
	# OffDefault (Light::insertObjectRendering → insertModel(allowLight = false)): bez światła i bez cząsteczek
	# modelu (Animation: RemoveParticlesVisitor – płomień zgaszonej świecy)
	var off_default := base.has("light") and bool((base["light"] as Dictionary).get("off_default", false))
	if off_default:
		for cp in n.find_children("*", "CPUParticles3D", true, false):
			cp.get_parent().remove_child(cp)
			cp.free()
	if with_lights and base.has("light") and not off_default and not bool((base["light"] as Dictionary).get("negative", false)):
		var L: Dictionary = base["light"]
		var ol := OmniLight3D.new()
		ol.name = "Light"
		var col: Array = L.get("color", [255, 255, 255])
		configure_light(ol, float(L.get("radius", 256)), Color8(int(col[0]), int(col[1]), int(col[2])), int(L.get("flags", 0)))
		n.add_child(ol)
	return n

## ObjectAnimation: przełączniki NightDaySwitch / HerbalismSwitch. Roślina zebrana wcześniej (zawartość ustalona
## i bez widocznych przedmiotów) od razu pokazuje stan po zebraniu.
func _setup_switches(n: Node3D, m: Node, sk: Array, btype: String, r: Dictionary) -> void:
	var organic := false
	var harvested := false
	if btype == "CONT" and actors != null:
		var rec: Dictionary = actors.record("container", String(r.get("base", "")).to_lower())
		organic = bool(rec.get("organic", false))
		var sid := String(r.get("sid", ""))
		if organic and state != null and state.has_inventory(sid):
			if actors.inventory == null:
				actors.inventory = InventoryScript.new(actors, state)
			harvested = not actors.inventory.has_visible_items(sid, rec)
	SwitchNodes.setup(n, m, sk, organic, harvested)

## Wygląd NPC pod węzłem aktora (NpcAnimation): składanie z części, warstwa Mask_Actor, kolizja i skala rasy.
func _npc_model(n: Node3D, base_id: String, sid: String) -> bool:
	var tp := Time.get_ticks_usec()
	var am: Node3D = actors.build_npc(base_id, sid.hash(), sid)
	Prof.add("npc.build_npc", Time.get_ticks_usec() - tp)
	if am == null:
		return false
	_strip_collision(am)            # części ciała i ekwipunek nie kolidują z kapsułą aktora (dryf – etap 8)
	preload("res://scripts/mw/mw_water_reflection.gd").set_layers(am, 1 << 11)     # Mask_Actor
	n.add_child(am)
	n.set_meta("mw_actor", "npc")
	n.set_meta("mw_left_shown", String((actors.last_slots.get(17, {}) as Dictionary).get("id", "")))      # Slot_CarriedLeft
	n.set_meta("mw_vampire", actors.is_vampire(actors.record("npc", base_id.to_lower()), sid))    # NpcType przy złożeniu
	actors.apply_collision_box(n, am)                   # kształt kolizji z Bounding Box szkieletu
	var hz: float = actors.apply_race_scale(am)          # Npc::adjustScale – wzrost i waga rasy
	if hz > 0.0 and n.get("render_half_z") != null:
		n.set("render_half_z", hz)
	return true

## NpcAnimation::updateParts przy zmianie typu postaci (wilkołak ↔ zwykły): rebuild – nowy wygląd w miejsce
## starego (animacje od bezczynności; stan aktora bez zmian).
func rebuild_npc(n: Node3D) -> bool:
	if n == null or actors == null or not actors.available():
		return false
	var old := n.get_node_or_null("Model")
	if old != null:
		n.remove_child(old)
		old.queue_free()
	return _npc_model(n, String(n.get_meta("mw_base", "")), String(n.get_meta("mw_sid", "")))

## Światło jak OpenMW 0.51 (lightutil.cpp configureLight, lib/light/util.glsl calcAttenuation) z domyślnymi
## wartościami Morrowind.ini (LightAttenuation: tylko liniowe, LinearValue 3, LinearMethod 1, LinearRadiusMult 1):
## natężenie I = 1 / (3·d / r) = r / (3·d); promień co najmniej 16 jedn.; zasięg R = r × „light radius multiplier”
## (1,75), wygaszanie od 0,75 R do R.
## OpenMW liczy oświetlenie w przestrzeni gamma (wartości z tekstur i rekordów bez linearyzacji), a Godot liniowo
## z kodowaniem sRGB na końcu. Ten sam udział na ekranie daje w Godocie natężenie I^2,2 – stąd zanik
## d^-2,2 (omni_attenuation 2,2) i energia (r/3)^2,2 [m]; okno zanikania Godota przy zasięgu R.
static var light_radius_mult := 1.75       # [Shaders] light radius multiplier
const CONTROLLED_LIGHTS := "mw_controlled_lights"
const GAMMA := 2.2

## [Shaders] maximum light distance (8192 j., 0 – bez wygaszania) i light fade start (0,85): LightManager – światło
## gaśnie liniowo między start × odległość a odległością od kamery (u Godota: distance fade świateł).
static var light_fade_end := 8192.0
static var light_fade_start := 0.85

static func apply_light_fade(ol: Light3D) -> void:
	ol.distance_fade_enabled = light_fade_end > 0.0
	if light_fade_end > 0.0:
		var b := light_fade_end * light_fade_start / MWCoords.UNITS_PER_METER
		ol.distance_fade_begin = b
		ol.distance_fade_length = maxf(light_fade_end / MWCoords.UNITS_PER_METER - b, 0.001)
		ol.distance_fade_shadow = ol.distance_fade_begin + ol.distance_fade_length

## Typ kontrolera światła (lightutil.cpp createLightSource – ustawiane kolejno, wygrywa ostatni): flagi LIGH
## Flicker 0x08, FlickerSlow 0x40, Pulse 0x80, PulseSlow 0x100.
enum LightType { NORMAL, FLICKER, FLICKER_SLOW, PULSE, PULSE_SLOW }

static func light_type(flags: int) -> int:
	if flags & 0x100:
		return LightType.PULSE_SLOW
	if flags & 0x80:
		return LightType.PULSE
	if flags & 0x40:
		return LightType.FLICKER_SLOW
	if flags & 0x8:
		return LightType.FLICKER
	return LightType.NORMAL

## Mnożnik koloru światła (gamma): LightController – światło zwykłe (LT_Normal) w pełnym kolorze, migoczące
## i pulsujące: jasność kontrolera (mw_flicker) × zanikanie aktora (mw_fade, Animation::setAlpha → setActorFade;
## zanikanie działa tylko w tej gałęzi kontrolera).
static func light_mult(ol: Light3D) -> float:
	if not ol.has_meta("mw_ctrl"):
		return 1.0
	return float(ol.get_meta("mw_flicker", 1.0)) * float(ol.get_meta("mw_fade", 1.0))

## Energia światła Godota z mnożnika (wartość gamma → energia × m^2,2, jak energia (r/3)^2,2 w configure_light).
## Materiały MWLit biorą mnożnik wprost (MWLitLights).
static func apply_light_energy(ol: Light3D) -> void:
	var base := float(ol.get_meta("mw_base_energy", ol.light_energy))
	ol.light_energy = base * pow(light_mult(ol), GAMMA)

## LightController::operator() (components/sceneutil/lightcontroller.cpp): migotanie i pulsowanie co klatkę wg
## czasu symulacji – jasność dąży do fazy o (ticki × prędkość), ticki = 15 Hz, wygładzone 0,25/0,75; po dojściu
## do fazy: migotanie – nowa faza 0,25 + los × 0,75, pulsowanie – przełączenie 1 ↔ 0,25. Prędkość 0,1 (Flicker,
## Pulse) albo 0,05 (wolne). Stan w meta światła „mw_ctrl”.
static func update_light_controller(ol: Light3D, time: float) -> void:
	var st: Dictionary = ol.get_meta("mw_ctrl", {})
	if st.is_empty():
		return
	var typ := int(st.type)
	if typ == LightType.NORMAL:
		return
	if float(st.start) < 0.0:
		st.start = time
	var t := time - float(st.start)
	st.ticks = (t - float(st.last)) * 15.0 * 0.25 + float(st.ticks) * 0.75
	st.last = t
	var speed := 0.1 if typ in [LightType.FLICKER, LightType.PULSE] else 0.05
	var b := float(st.brightness)
	var ph := float(st.phase)
	if b >= ph:
		b -= float(st.ticks) * speed
	else:
		b += float(st.ticks) * speed
	if absf(b - ph) < speed:
		if typ in [LightType.FLICKER, LightType.FLICKER_SLOW]:
			ph = 0.25 + randf() * 0.75
		else:
			ph = 1.0 if ph <= 0.5 else 0.25
	st.brightness = b
	st.phase = ph
	ol.set_meta("mw_flicker", b)
	apply_light_energy(ol)

## LightManager::processChangedSettings: nowy mnożnik promienia istniejących świateł.
static func set_radius_mult(tree: SceneTree, k: float) -> void:
	if is_equal_approx(k, light_radius_mult):
		return
	light_radius_mult = k
	for l in tree.get_nodes_in_group("mw_point_lights"):
		if l is OmniLight3D and l.has_meta("mw_radius"):
			var ru := float(l.get_meta("mw_radius"))
			(l as OmniLight3D).omni_range = k * ru / MWCoords.UNITS_PER_METER
			l.set_meta("mw_radius_lit", ru * k)

static func configure_light(ol: OmniLight3D, radius_units: float, color: Color, flags := 0) -> void:
	apply_light_fade(ol)
	var r := maxf(radius_units, 16.0) / MWCoords.UNITS_PER_METER
	ol.light_color = color
	# w edytorze (wtyczka mw_cs2) zmienne statyczne skryptu bez @tool nie są inicjowane
	var rm: float = 1.75 if att_fallback.is_empty() else light_radius_mult
	ol.omni_range = rm * r
	ol.omni_attenuation = GAMMA
	ol.light_energy = pow(r / 3.0, GAMMA)
	ol.light_specular = 0.0
	ol.shadow_enabled = false
	# dane dla materiałów MWLit (oświetlenie jak OpenMW w przestrzeni gamma, MWLitLights): kolor, promień
	# z mnożnikiem, tłumienie configureLight (stałe, liniowe, kwadratowe – na jednostkę MW)
	var ru := maxf(radius_units, 16.0)
	ol.set_meta("mw_color", color)
	ol.set_meta("mw_radius", ru)
	ol.set_meta("mw_radius_lit", ru * rm)
	ol.set_meta("mw_attenuation", attenuation(ru))
	ol.set_meta("mw_base_energy", ol.light_energy)
	ol.add_to_group("mw_point_lights")
	var typ := light_type(flags)
	if typ != LightType.NORMAL:
		# LightController: faza 0,25 + los × 0,75, jasność początkowa 0,675 (od pierwszej klatki – nie 1)
		ol.set_meta("mw_ctrl", {"type": typ, "phase": 0.25 + randf() * 0.75, "brightness": 0.675,
			"start": -1.0, "last": 0.0, "ticks": 0.0})
		ol.set_meta("mw_flicker", 0.675)
		apply_light_energy(ol)
		ol.add_to_group(CONTROLLED_LIGHTS)

## lightutil.cpp configureLight z wartościami LightAttenuation (Morrowind.ini: UseConstant 0, UseLinear 1,
## LinearMethod 1, LinearValue 3, LinearRadiusMult 1, UseQuadratic 0): (stałe, liniowe, kwadratowe).
const ATT_DEFAULT := {"use_constant": false, "constant": 0.0, "use_linear": true, "linear": 3.0,
	"linear_method": 1, "linear_radius_mult": 1.0, "use_quadratic": false, "quadratic": 0.0,
	"quadratic_method": 2, "quadratic_radius_mult": 1.0, "out_quad_in_lin": false}
static var att_fallback := ATT_DEFAULT.duplicate()

static func attenuation(radius_units: float, exterior := true) -> Vector3:
	# w edytorze (wtyczka mw_cs2) zmienne statyczne skryptu bez @tool nie są inicjowane
	var f: Dictionary = att_fallback if not att_fallback.is_empty() else ATT_DEFAULT
	var c := float(f.constant) if bool(f.use_constant) else 0.0
	var l := 0.0
	var q := 0.0
	if bool(f.use_linear):
		var lm := int(f.linear_method)
		l = float(f.linear) if lm == 0 else 0.01
		var rl := radius_units * float(f.linear_radius_mult)
		if rl > 0.0 and (lm == 1 or lm == 2):
			l = float(f.linear) / pow(rl, float(lm))
	if bool(f.use_quadratic) and (not bool(f.out_quad_in_lin) or exterior):
		var qm := int(f.quadratic_method)
		q = float(f.quadratic) if qm == 0 else 0.01
		var rq := radius_units * float(f.quadratic_radius_mult)
		if rq > 0.0 and (qm == 1 or qm == 2):
			q = float(f.quadratic) / pow(rq, float(qm))
	if c == 0.0 and l == 0.0 and q == 0.0:
		c = 1.0
	return Vector3(c, l, q)

## Kolizje modelu aktora (siatki bez szkieletu dostają StaticBody3D w MWModelCache) – usuwane: kapsuła aktora
## stała w nich i była wypychana (NPC „dryfowały”).
static func _strip_collision(m: Node) -> void:
	for b in m.find_children("*", "CollisionObject3D", true, false):
		b.get_parent().remove_child(b)
		b.free()

## Kapsuła stworzenia z wymiarów modelu (OpenMW: kształt kolizji z granic modelu) i lot bez grawitacji tylko dla
## stworzeń z flagą Flies (World::isFlying) – pływające podlegają grawitacji poza wodą.
static func _fit_capsule(n: Node3D, m: Node3D, rec: Dictionary) -> void:
	# Actor (mwphysics): prostopadłościan z węzła „Bounding Box” modelu (BulletNifLoader::findBoundingBox – pierwszy
	# węzeł o tej nazwie), środek przesunięty o mMeshTranslation; bez niego – granice siatki
	var bb = _bounding_box(m)
	if bb is Dictionary:
		var e: Array = bb["extents"]
		var c: Array = bb["center"]
		n.capsule_radius = clampf(maxf(float(e[0]), float(e[2])), 0.05, 4.0)
		n.capsule_height = clampf(float(e[1]) * 2.0, 0.1, 12.0)
		n.capsule_center = Vector3(float(c[0]), float(c[1]), float(c[2]))
		n.capsule_extents = Vector3(clampf(float(e[0]), 0.05, 4.0), clampf(float(e[1]), 0.05, 6.0), clampf(float(e[2]), 0.05, 4.0))
		n.can_fly = bool(rec.get("flies", false))
		n.no_gravity = n.can_fly
		return
	var aabb := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		var p := (mi as Node3D).get_parent()
		while p != null and p != m:
			if p is Node3D:
				b = (p as Node3D).transform * b
			p = p.get_parent()
		aabb = b if first else aabb.merge(b)
		first = false
	if not first:
		n.capsule_radius = clampf(maxf(aabb.size.x, aabb.size.z) * 0.5, 0.15, 2.0)
		n.capsule_height = clampf(aabb.size.y, 0.3, 6.0)
	# Class::canFly (flaga Flies) → World::isFlying (bez grawitacji, gdy żywe i niesparaliżowane – apply_movement);
	# canSwim nie zwalnia z grawitacji (MovementSolver)
	n.can_fly = bool(rec.get("flies", false))
	n.no_gravity = n.can_fly

## Pierwszy węzeł „Bounding Box” (przeszukiwanie w głąb jak findBoundingBox): jego prostopadłościan albo null.
static func _bounding_box(root: Node) -> Variant:
	var ex := MWModelCache.extras_of(root)
	if String(ex.get("mw_name", "")).to_lower() == "bounding box":
		return ex.get("mw_bounding_box") if ex.get("mw_bounding_box") is Dictionary else false
	for ch in root.get_children():
		var r = _bounding_box(ch)
		if r != null:
			return r
	return null

func _placeholder() -> Node3D:
	var mi := MeshInstance3D.new()
	mi.name = "Placeholder"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.5)
	mi.mesh = bm
	return mi

static func _safe_name(s: String) -> String:
	for ch in [".", ":", "@", "/", "\"", "%", "#", " "]:
		s = s.replace(ch, "_")
	return s
