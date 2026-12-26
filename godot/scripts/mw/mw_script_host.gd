extends RefCounted
## Most między maszyną skryptów (mw_scripts.gd) a grą (main.gd): wyszukiwanie referencji we wczytanych komórkach,
## pozycje i obroty w jednostkach/stopniach Morrowinda, komunikaty, dźwięki, statystyki, umieszczanie obiektów.

var main
var _scripted := []          # referencje ze skryptem lokalnym we wczytanych komórkach
var _by_base := {}           # id obiektu → pierwsza referencja we wczytanych komórkach
var dirty := true

func _init(game_main) -> void:
	main = game_main

var player:
	get: return main.player
var envr:
	get: return main.envr
var interaction:
	get: return main.interaction

var scripted_ver := 0        # numer przebudowy listy (MWScripts trzyma do niej gotowe opisy skryptów)

func _rebuild() -> void:
	scripted_ver += 1
	_scripted.clear()
	_by_base.clear()
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if bool(main.state.refs.get(String(n.get_meta("mw_sid", "")), {}).get("deleted", false)):
				continue                         # SetDelete, podniesione: CellStore pomija usunięte referencje
			var b := String(n.get_meta("mw_base", "")).to_lower()
			if not _by_base.has(b):
				_by_base[b] = n
			if not String(main.db.get_object(b).get("script", "")).is_empty():
				_scripted.append(n)
	dirty = false

func scripted_refs() -> Array:
	if dirty:
		_rebuild()
	return _scripted

func find_ref_by_base(id: String) -> Node:
	if dirty:
		_rebuild()
	var n = _by_base.get(id.to_lower())
	return n if n != null and is_instance_valid(n) else null

## MenuMode = WindowManager::isGuiMode: tryb GUI na stosie (także film – GM_Video, menu główne – GM_MainMenu),
## okno z pytaniem; dodatkowo okna jeszcze otwierane poza stosem trybów.
func menu_mode() -> bool:
	if main.get("gui") != null and main.gui != null and main.gui.is_gui_mode():
		return true
	if main.get("video") != null and main.video != null and bool(main.video.playing):
		return true                    # GM_Video: skrypty działają, ale MenuMode = 1 (np. kwestie na początku gry)
	if main.get("main_menu") != null and main.main_menu != null and main.main_menu.is_open():
		return true
	for w in [main.item_window, main.chargen, main.pause_menu, main.msgbox, main.dialogue_window, main.journal_window, main.rest_window, main.trade_window, main.get("enchanting_window"), main.get("spellcreation_window"), main.get("recharge_window"), main.get("alchemy_window"), main.get("repair_window"), main.get("book_window"), main.get("map_window")]:
		if w != null and is_instance_valid(w) and w.visible:
			return true
	return false

func script_message_box(text: String, buttons: Array) -> void:
	main.show_message_box(text, buttons)

func activate_default(node: Node) -> void:
	main.activate(node, true)

# --- pozycje ---------------------------------------------------------------------------------------------

func _node(t: Dictionary) -> Node3D:
	var n = t.get("node")
	return n if n != null and is_instance_valid(n) else null

func _mw_pos(t: Dictionary) -> Variant:
	var n := _node(t)
	if n == null:
		var m := _ref_mw(String(t.get("sid", "")), String(t.get("cell", "")))
		return Vector3(m.pos[0], m.pos[1], m.pos[2]) if m.has("pos") else null
	return MWCoords.godot_to_mw(n.global_position)

## Kąty RefData (GetAngle): gracz – kamera i ciało; aktor – bieżący obrót węzła wokół Z (AI go zmienia), X/Y ze stanu;
## obiekt – stan gry albo dane.
func _mw_rot(t: Dictionary) -> Vector3:
	var n := _node(t)
	if n != null and n == main.player:
		var cam := n.get_node_or_null("Camera3D") as Node3D
		return Vector3(-cam.rotation.x if cam != null else 0.0, 0, -n.rotation.y)
	var m := _ref_mw(String(n.get_meta("mw_sid", "")) if n != null else String(t.get("sid", "")), String(t.get("cell", "")))
	var rot: Vector3 = Vector3(m.rot[0], m.rot[1], m.rot[2]) if m.has("rot") else Vector3.ZERO
	if n is CharacterBody3D and n.has_meta("mw_actor"):
		rot.z = -n.rotation.y
	return rot

var _far_refs := {}            # sid → referencja z niewczytanej komórki (World::searchPtr poza aktywnymi komórkami)

## Położenie referencji {"pos", "rot", "scale"}: stan gry, potem dane (także niewczytanej komórki cell).
func _ref_mw(sid: String, cell := "") -> Dictionary:
	if sid.is_empty() or sid == "player":
		return {}
	var ov: Dictionary = main.state.refs.get(sid, {})
	if ov.has("mw"):
		return ov.mw
	return _start_ref(sid, cell).get("mw", {})

## Referencja z danych albo z chwili utworzenia w grze (CellRef::getPosition – GetStartingPos/Angle, SetAtStart).
func _start_ref(sid: String, cell := "") -> Dictionary:
	var r: Dictionary = main.base_ref(sid)
	if not r.is_empty():
		return r
	var mr = main.state.refs.get(sid, {}).get("ref")
	if mr is Dictionary:                       # przeniesiona z niewczytanej komórki
		return mr
	if _far_refs.has(sid):
		return _far_refs[sid]
	if cell.is_empty():
		cell = String(refindex_entry(sid).get("cell", ""))
	var out := {}
	if not cell.is_empty() and not main.db.find_cell(cell).is_empty():
		for x in main.db.get_cell(cell).get("refs", []):
			if String(x.get("sid", "")) == sid:
				out = x
				break
	_far_refs[sid] = out
	return out

func script_get_transform(t: Dictionary, fname: String, axis: int) -> float:
	if fname.begins_with("getstarting"):
		var m: Dictionary = _start_ref(String(t.get("sid", "")), String(t.get("cell", ""))).get("mw", {})
		if m.has("pos"):
			return float(m.pos[axis]) if fname == "getstartingpos" else rad_to_deg(float(m.rot[axis]))
	if fname.ends_with("pos"):
		var p = _mw_pos(t)
		return float(p[axis]) if p != null else 0.0
	return rad_to_deg(_mw_rot(t)[axis])

## World::moveObject / rotateObject: nowe położenie w tej samej komórce bez przebudowy węzła (RefData i węzeł sceny).
## snap – Class::adjustPosition (aktor stawiany na podłożu; przedmioty – bez zmian).
func _place_node(t: Dictionary, pos: Vector3, rot: Vector3, snap := false, turn := true) -> void:
	var sid := String(t.get("sid", ""))
	var n := _node(t)
	var actor := n is CharacterBody3D and n.has_meta("mw_actor")
	if n == null or n.get_meta("mw_disabled", false):
		main.state.set_ref_mw(sid, pos, rot, ref_scale(t))
		return
	n.global_position = MWCoords.mw_to_godot(pos)
	if actor:
		var sc := n.basis.get_scale().x
		n.basis = Basis(Vector3.UP, -rot.z).scaled(Vector3(sc, sc, sc))
		n.velocity = Vector3.ZERO
		if "position_adjusted" in n:
			n.position_adjusted = not snap
	elif turn:
		_node_rot(n, rot, ref_scale(t))
	main.state.store_ref_mw(sid, pos, rot)

func _node_rot(n: Node3D, rot: Vector3, scale: float, inverse := false) -> void:
	if inverse:
		n.set_meta("mw_rot_inverse", true)
	else:
		n.remove_meta("mw_rot_inverse")
	n.basis = (MWCoords.mw_rot_to_basis_inverse(rot) if inverse else MWCoords.mw_rot_to_basis(rot)).scaled(Vector3(scale, scale, scale))

## OpPosition/OpPositionCell/OpSetPos: rot_z_deg – stopnie (NAN – bez zmiany); snap – adjustPosition.
func _move(t: Dictionary, pos: Vector3, rot_z_deg: float, cell := "", snap := false) -> void:
	var n := _node(t)
	if String(t.get("sid", "")) == "player" or n == main.player:
		# Position: gracz trafia do komórki zewnętrznej pod tym położeniem (także z wnętrza); PositionCell – do komórki
		var key: String = "int:" + cell.to_lower() if not cell.is_empty() and not main.db.find_cell("int:" + cell.to_lower()).is_empty() \
				else String(main.db.exterior_key(MWCoords.cell_of(MWCoords.mw_to_godot(pos))))
		var here: bool = main.loaded.has(key) or is_nan(rot_z_deg) or main.loaded.is_empty()
		if not here:
			main.travel_to_cell(cell if key.begins_with("int:") else "", pos, rot_z_deg, snap)
			return
		main.player.global_position = MWCoords.mw_to_godot(pos)
		if not is_nan(rot_z_deg):
			main.player.rotation.y = -deg_to_rad(rot_z_deg)
			if main.get("look_diag") != null:
				main.look_diag.mark("script")
		main.player.velocity = Vector3.ZERO
		main.player.set("_fall_start", NAN)       # teleport: wysokość upadku liczona od nowa (bez obrażeń)
		if snap:
			_snap_player()
		return
	var sid := String(t.get("sid", ""))
	if sid.is_empty():
		return
	var rot := _mw_rot(t)
	if not is_nan(rot_z_deg):
		rot.z = deg_to_rad(rot_z_deg)
	# PositionCell / Position: obiekt w innej komórce (albo innej komórce zewnętrznej) – World::moveObject
	var dest := ""
	if not cell.is_empty() and not main.db.find_cell("int:" + cell.to_lower()).is_empty():
		dest = "int:" + cell.to_lower()
	var cur := _cell_key_of(n)
	if cur.is_empty():                        # obiekt w niewczytanej komórce
		cur = String(main.state.moved_cell(sid))
		if cur.is_empty():
			cur = String(main.base_ref_cell(sid))
		if cur.is_empty():
			cur = String(t.get("cell", refindex_entry(sid).get("cell", "")))
	if dest == "" and (cur.begins_with("ext:") or not cell.is_empty()):
		dest = "ext:%d,%d" % [int(floor(pos.x / 8192.0)), int(floor(pos.y / 8192.0))]
	if dest != "" and cur != "" and dest != cur:
		main.move_ref_to_cell(sid, dest, pos, rot, ref_scale(t))
		return
	_place_node(t, pos, rot, snap, not is_nan(rot_z_deg))

## World::adjustPosition(gracz, force): 20 j. nad miejscem (albo terenem) i w dół na podłoże.
## Promień w świat z pominięciem aktorów (wspólna z nimi warstwa kolizji).
static func ray_world(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	for i in 16:
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not hit.collider is CharacterBody3D:
			return hit
		q.exclude = q.exclude + [hit.rid]
	return {}

func _snap_player() -> void:
	var p: CharacterBody3D = main.player
	if not p.is_inside_tree():
		return
	var up := 20.0 / MWCoords.UNITS_PER_METER
	var from := p.global_position
	var th: float = main.terrain_height_at(from) if main.has_method("terrain_height_at") else -INF
	from.y = maxf(from.y, th) + up
	var xf := Transform3D(p.global_transform.basis, from)
	var res := KinematicCollision3D.new()
	var down := Vector3(0, -MWCoords.CELL_SIZE / MWCoords.UNITS_PER_METER, 0)
	# ActorTracer::findGround pomija innych aktorów – gracz przeniesiony tam, gdzie ktoś stoi, nie ląduje mu na głowie
	var hit_ground := p.test_move(xf, down, res)
	var skipped := []
	while hit_ground and res.get_collider() is CharacterBody3D and skipped.size() < 16:
		skipped.append(res.get_collider())
		p.add_collision_exception_with(res.get_collider())
		hit_ground = p.test_move(xf, down, res)
	for a in skipped:
		p.remove_collision_exception_with(a)
	if hit_ground and res.get_travel().y < -0.02:
		from += res.get_travel()
	else:
		# cel wbity w ścianę albo obiekt: przesunięcie kształtu zatrzymuje się od razu albo nie znajduje podłoża (Bullet
		# pomija kolizję, w której kształt zaczyna) – podłoże z promienia ze środka postaci, inaczej gracz spadał
		var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * p.height * 0.5, from + down, MWCoords.MASK_WORLD, [p.get_rid()])
		var hit := ray_world(p.get_world_3d().direct_space_state, q)
		if hit.is_empty():
			return
		from.y = float(hit.position.y) + 0.02
	if from.y < p.global_position.y or p.global_position.y < th:
		p.global_position = from

## Klucz komórki, w której stoi węzeł referencji („” – brak węzła).
func _cell_key_of(n: Node) -> String:
	if n == null or main.get("loaded") == null:
		return ""
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs != null and n.get_parent() == refs:
			return String(key)
	return ""

func script_set_transform(t: Dictionary, fname: String, args: Array, c, vm) -> void:
	if t.is_empty():
		return
	var p = _mw_pos(t)
	var pos: Vector3 = p if p != null else Vector3.ZERO
	var n := _node(t)
	var player: bool = String(t.get("sid", "")) == "player"
	# obrót Z w Position/PositionCell: gracz – stopnie; inne obiekty – stopnie zamienione na radiany dwa razy (błąd
	# Morrowind.exe odtworzony w OpenMW 0.52, wcześniej 1/60 stopnia)
	var rot_mul := 1.0 if player else PI / 180.0
	match fname:
		"setpos":
			var ax := int(vm.AXES.get(vm._str(args, 0).to_lower(), -1))
			if ax < 0:
				return
			pos[ax] = vm._num(args, 1, c)
			if ax == 2 and (player or (n != null and n.has_meta("mw_actor"))) and main.interior.is_empty() \
					and main.has_method("terrain_height_at"):      # aktor nie trafia pod teren
				pos.z = maxf(pos.z, float(main.terrain_height_at(MWCoords.mw_to_godot(p if p != null else pos))) * MWCoords.UNITS_PER_METER)
			_move(t, pos, NAN)
		"setangle":
			set_angle(t, vm._str(args, 0).to_lower(), vm._num(args, 1, c))
		"position":
			_move(t, Vector3(vm._num(args, 0, c), vm._num(args, 1, c), vm._num(args, 2, c)), vm._num(args, 3, c) * rot_mul, "", true)
		"positioncell":
			var cell: String = vm._str(args, 4)
			if not _known_cell(cell):
				# nieznana komórka: gracz trafia do świata zewnętrznego, inne obiekty zostają
				vm._err("%s: PositionCell – unknown interior cell (%s)%s" % [c.scr, cell, ", moving to exterior instead" if player else ""])
				if not player:
					return
			_move(t, Vector3(vm._num(args, 0, c), vm._num(args, 1, c), vm._num(args, 2, c)), vm._num(args, 3, c) * rot_mul,
					cell, true)
		"setatstart":
			var m: Dictionary = _start_ref(String(t.get("sid", "")), String(t.get("cell", ""))).get("mw", {})
			if m.has("pos"):
				_move(t, Vector3(m.pos[0], m.pos[1], m.pos[2]), rad_to_deg(float(m.rot[2])))
				var t2 := t.duplicate()
				t2["node"] = main.ref_node(String(t.sid))
				if _node(t2) != null and not _node(t2).has_meta("mw_actor"):
					_place_node(t2, Vector3(m.pos[0], m.pos[1], m.pos[2]), Vector3(m.rot[0], m.rot[1], m.rot[2]))

## WorldModel::findCell(nazwa): wnętrze albo nazwana komórka zewnętrzna / region.
func _known_cell(name: String) -> bool:
	if not main.db.find_cell("int:" + name.to_lower()).is_empty():
		return true
	return main.db.has_method("find_exterior_by_name") and not String(main.db.find_exterior_by_name(name)).is_empty()

## SetAngle (OpSetAngle → World::rotateObject): kąt osi w stopniach. Osie x/y/z – odwrócona kolejność obrotu
## węzła jak SetAngle oryginału (RotationFlag_inverseOrder), u/v/w – zwykła (ZYX jak TESCS i reszta gry); inna oś
## – nic. Aktor: X ograniczone do ±90°, Y i Z normalizowane, węzeł obracany tylko wokół Z (makeActorOsgQuat);
## gracz: X to pochylenie kamery. Kolejność dotyczy tylko bieżącego węzła – po ponownym wczytaniu komórki obrót
## zwykły z zapisanych kątów (addObject: makeDirectNodeRotation).
func set_angle(t: Dictionary, axis: String, deg: float) -> void:
	if t.is_empty():
		return
	var idx := {"x": 0, "y": 1, "z": 2, "u": 0, "v": 1, "w": 2}
	if not idx.has(axis):
		return
	var inverse := axis in ["x", "y", "z"]
	var n := _node(t)
	var player: bool = String(t.get("sid", "")) == "player" or (n != null and n == main.player)
	var rot := _mw_rot(t)
	rot[int(idx[axis])] = deg_to_rad(deg)
	if player or (n != null and n.has_meta("mw_actor")):
		rot.x = clampf(rot.x, -PI / 2.0, PI / 2.0)
		rot.y = _normalize_angle(rot.y)
		rot.z = _normalize_angle(rot.z)
	if player:
		main.player.rotation.y = -rot.z
		var cam := main.player.get_node_or_null("Camera3D") as Node3D
		if cam != null:
			cam.rotation.x = -rot.x
		if main.get("look_diag") != null:
			main.look_diag.mark("script")
		return
	var sid := String(t.get("sid", ""))
	if sid.is_empty():
		return
	var p = _mw_pos(t)
	if p == null:
		return
	if n == null or n.get_meta("mw_disabled", false) or n.has_meta("mw_actor"):
		_place_node(t, p, rot)
		if n is CharacterBody3D and "position_adjusted" in n and not n.position_adjusted:
			n.position_adjusted = false
		return
	_node_rot(n, rot, ref_scale(t), inverse)
	main.state.store_ref_mw(sid, p, rot)

## Misc::normalizeAngle: kąt w (−π, π].
static func _normalize_angle(a: float) -> float:
	var r := fmod(a, TAU)
	if r > PI:
		r -= TAU
	elif r <= -PI:
		r += TAU
	return r

func _state_pos(sid: String) -> Vector3:
	var m := _ref_mw(sid)
	return Vector3(m.pos[0], m.pos[1], m.pos[2]) if m.has("pos") else Vector3.ZERO

## Węzeł przebudowany po zmianie stanu (main._on_ref_changed): obrót w odwróconej kolejności zostaje na węźle
## (World::rotateObject obraca istniejący węzeł; inne zmiany stanu go nie odtwarzają).
func keep_rotation_order(old: Node, nn: Node3D, sid: String) -> void:
	if not old.has_meta("mw_rot_inverse"):
		return
	nn.set_meta("mw_rot_inverse", true)
	var m: Dictionary = (main.state.refs.get(sid, {}) as Dictionary).get("mw", {})
	if m.is_empty():
		return
	var s := float(m.get("scale", 1.0))
	nn.basis = MWCoords.mw_rot_to_basis_inverse(Vector3(m.rot[0], m.rot[1], m.rot[2])).scaled(Vector3(s, s, s))

## Skala referencji (CellRef::getScale): nadpisanie stanu gry, potem dane komórki; gracz – 1.
func ref_scale(t: Dictionary) -> float:
	var sid := String(t.get("sid", ""))
	if sid.is_empty() or sid == "player":
		return float(main.state.player.get("scale", 1.0)) if sid == "player" else 1.0
	var ov: Dictionary = main.state.refs.get(sid, {})
	if ov.has("mw"):
		return float((ov.mw as Dictionary).get("scale", 1.0))
	return float((_start_ref(sid, String(t.get("cell", ""))).get("mw", {}) as Dictionary).get("scale", 1.0))

## SetScale/ModScale (World::scaleObject): nowa skala referencji (bez zmiany przy tej samej wartości), węzeł
## przebudowany z nową skalą (model, kolizja). Obiekt spoza wczytanych komórek: tylko stan (skala po wczytaniu).
## Gracz: skala zapamiętana i nałożona na węzeł gracza.
func script_set_scale(t: Dictionary, scale: float) -> void:
	var sid := String(t.get("sid", ""))
	if sid.is_empty() or is_equal_approx(scale, ref_scale(t)):
		return
	if sid == "player":
		main.state.player["scale"] = scale
		if main.player != null:
			main.player.scale = Vector3.ONE * scale
		return
	var p = _mw_pos(t)
	if p != null:
		main.state.set_ref_mw(sid, p, _mw_rot(t), scale)

func refindex_entry(sid: String) -> Dictionary:
	for k in main.scripts.refindex():
		var e: Dictionary = main.scripts.refindex()[k]
		if String(e.get("sid", "")) == sid:
			return e
	return {}

## Move (osie obiektu) / MoveWorld (osie świata): przesunięcie o prędkość × czas klatki (jednostki MW), razem
## z aktorami stojącymi na obiekcie (moveStandingActors – windy). Tylko obiekty z węzłem (włączone, we
## wczytanej komórce). Bez przebudowy węzła; stan zapisany (store_ref_mw).
func script_move(t: Dictionary, axis: String, units: float, local: bool) -> void:
	var n := _node(t)
	if String(t.get("sid", "")) == "player":
		n = main.player
	if n == null or n.get_meta("mw_disabled", false):
		return
	var v := Vector3.ZERO
	match axis:
		"x": v = Vector3(units, 0, 0)
		"y": v = Vector3(0, units, 0)
		"z": v = Vector3(0, 0, units)
		_: return
	var g := MWCoords.mw_to_godot(v)          # wektor przesunięcia w osiach Godota (liniowe przeliczenie)
	if local:
		g = n.global_transform.basis.orthonormalized() * g
	var riders: Array = actors_standing_on(n)
	n.global_position += g
	if n != main.player and n.has_meta("mw_sid"):
		main.state.store_ref_mw(String(n.get_meta("mw_sid")), MWCoords.godot_to_mw(n.global_position), _mw_rot(t))
	for a in riders:
		(a as Node3D).global_position += g

## Aktorzy stojący na obiekcie (PhysicsSystem::getActorsStandingOn): kontakt z podłożem, którym jest ten obiekt.
func actors_standing_on(obj: Node) -> Array:
	var out := []
	var cands: Array = [main.player] if main.player != null else []
	if main.ai != null:
		cands.append_array(main.ai.actor_nodes())
	for a in cands:
		if a != obj and a is CharacterBody3D and _touching(a, obj, true):
			out.append(a)
	return out

## Kontakt aktora z obiektem w ostatnim ruchu: standing – podłoże (normalna w górę), inaczej każde zderzenie
## (MovementSolver: Object::addCollision – GetCollidingPC/GetCollidingActor).
func _touching(a: CharacterBody3D, obj: Node, standing: bool) -> bool:
	if standing and (not a.is_on_floor() or _flying(a)):
		return false
	for i in a.get_slide_collision_count():
		var k := a.get_slide_collision(i)
		if standing and k.get_normal().y < 0.7:
			continue
		var col := k.get_collider() as Node
		while col != null:
			if col == obj:
				return true
			col = col.get_parent()
	return false

## MovementSolver (0.52): aktor w locie (Lewitacja, latające stworzenia, TCL) nie „stoi” na obiekcie, nawet gdy go dotyka
## – np. lawa nie rani lewitującego.
static func _flying(a: Node) -> bool:
	return bool(a.get("levitate")) or bool(a.get("fly")) or bool(a.get("no_gravity"))

## GetCollidingPC/GetCollidingActor: gracz / któryś inny aktor zderzył się z obiektem w ostatnim ruchu.
func colliding(t: Dictionary, player_only: bool) -> bool:
	var n := _node(t)
	if n == null:
		return false
	if player_only:
		return main.player != null and _touching(main.player, n, false)
	if main.ai == null:
		return false
	for a in main.ai.actor_nodes():
		if a != n and a is CharacterBody3D and _touching(a, n, false):
			return true
	return false

func actors_colliding_with(n: Node) -> Array:
	var out := []
	var cands: Array = [main.player] if main.player != null else []
	if main.ai != null:
		cands.append_array(main.ai.actor_nodes())
	for a in cands:
		if a != n and a is CharacterBody3D and _touching(a, n, false):
			out.append(a)
	return out

var nonsolid := {}       # sid → true (markAsNonSolid: nie można na nim odpoczywać; do wczytania gry)

## HurtStandingActor/HurtCollidingActor (World::hurtStandingActors/…): poza trybem menu każdy żywy aktor na/
## przy obiekcie traci (−leczy) zdrowie × czas klatki; obiekt przestaje być „stałym podłożem”; dźwięk obrażeń.
func hurt_actors(t: Dictionary, per_second: float, standing: bool, dt: float) -> void:
	var n := _node(t)
	if n == null or menu_mode():
		return
	var list: Array = actors_standing_on(n) if standing else actors_colliding_with(n)
	for a in list:
		var f: Dictionary = main.combat.player_fighter() if a == main.player else main.combat.fighter_of(a)
		if f.is_empty() or main.combat.is_dead(f):
			continue
		if n.has_meta("mw_sid"):
			nonsolid[String(n.get_meta("mw_sid"))] = true
		var S = main.scripts.stats()
		S._set_current(f, 0, S.dyn_current(f, 0) - per_second * dt, false, false)
		if per_second > 0.0 and a == main.player:
			main.hit_overlay(false)
		if per_second > 0.0 and main.audio != null:
			main.audio.play("health damage", (a as Node3D).global_position)

func script_distance(a: Dictionary, b: Dictionary) -> float:
	if main.interior.is_empty():
		var na := _node(a)
		var nb := _node(b)
		if na != null and nb != null:                  # oba węzły na scenie zewnętrznej – ta sama przestrzeń
			return na.global_position.distance_to(nb.global_position) * MWCoords.UNITS_PER_METER
	var pa = _mw_pos(a)
	var pb = _mw_pos(b)
	if pa == null or pb == null or _space(a) != _space(b):
		return FLT_MAX      # inny świat (wnętrze i zewnętrze) albo brak obiektu
	return (pa as Vector3).distance_to(pb)

const FLT_MAX := 3.4028234663852886e38

## Przestrzeń świata obiektu: „ext” (komórki zewnętrzne) albo klucz wnętrza.
func _space(t: Dictionary) -> String:
	var sid := String(t.get("sid", ""))
	var key := ""
	if sid == "player":
		key = "" if main.interior.is_empty() else "int:" + String(main.interior).to_lower()
	else:
		key = _cell_key_of(_node(t))
		if key.is_empty():
			key = String(main.state.moved_cell(sid))
		if key.is_empty():
			key = String(main.base_ref_cell(sid))
		if key.is_empty():
			key = String(t.get("cell", refindex_entry(sid).get("cell", "")))
	return key if key.begins_with("int:") else "ext"

func player_cell_name() -> String:
	if not main.interior.is_empty():
		return main.interior
	var c: Dictionary = main.db.get_cell(main.db.exterior_key(MWCoords.cell_of(main.player.global_position)))
	var n := String(c.get("name", ""))
	return n if not n.is_empty() else String(c.get("region", ""))

## Dźwięk ze skryptu: t – obiekt (PlaySound3D…; pusty = PlaySound bez pozycji), owner – obiekt, do którego
## dźwięk należy (GetSoundPlaying/StopSound), vol/pitch z wariantów VP, loop z PlayLoopSound3D….
func script_sound(id: String, t: Dictionary, owner := {}, vol := 1.0, pitch := 1.0, loop := false) -> void:
	if main.audio == null:
		return
	var n := _node(t)
	var at = n.global_position if n != null and n != main.player else null
	if loop and at is Vector3 and (at as Vector3).distance_to(main.audio.listener(main)) > main.audio.CULL_DISTANCE:
		return                                       # PlayMode::RemoveAtDistance (rodzina PlayLoopSound3D)
	var p: Node = main.audio.play_on(_sound_owner(owner if not owner.is_empty() else t), id, at, vol, pitch, loop)
	if p != null and loop and at is Vector3:
		p.set_meta("mw_cull", true)

func sound_playing(t: Dictionary, id: String) -> bool:
	return main.audio != null and main.audio.is_playing_on(_sound_owner(t), id)

func stop_sound(t: Dictionary, id: String) -> void:
	if main.audio != null:
		main.audio.stop_on(_sound_owner(t), id)

func _sound_owner(t: Dictionary) -> String:
	var sid := String(t.get("sid", ""))
	return sid if not sid.is_empty() else "player"

# --- statystyki ------------------------------------------------------------------------------------------

func character_stat_names() -> Array:
	return main.builder.actors.records_index().get("attributes", []).map(func(s): return String(s).to_lower()) \
			+ main.builder.actors.records_index().get("skills", []).map(func(s): return String(s).to_lower())

func script_stat(t: Dictionary, fname: String) -> float:
	var name := fname.substr(3)
	if String(t.get("sid", "")) == "player" or t.is_empty():
		var st: Dictionary = main.player_stats()
		if st.is_empty():
			return 0.0
		var d: Dictionary = main.character.derived(st)
		match name:
			"level": return float(st.get("level", 1))
			"health": return float(st.get("health", 0))
			"magicka": return float(st.get("magicka", 0))
			"fatigue": return float(st.get("fatigue", 0))
		var attrs: Array = main.builder.actors.records_index().get("attributes", []).map(func(s): return String(s).to_lower())
		var skills: Array = main.builder.actors.records_index().get("skills", []).map(func(s): return String(s).to_lower())
		if name in attrs:
			return float(d.attributes[attrs.find(name)])
		if name in skills:
			return float(d.skills[skills.find(name)])
		return 0.0
	var base := String(t.get("base", ""))
	var rec: Dictionary = main.builder.actors.record("npc", base)
	if rec.is_empty():
		var cr: Dictionary = main.builder.actors.record("creature", base)
		match name:
			"level": return float(cr.get("level", 1))
			"health": return float(main.state.actors.get(String(t.get("sid", "")), {}).get("health", cr.get("health", 0)))
		return 0.0
	match name:
		"level": return float(rec.get("level", 1))
		"health": return float(main.state.actors.get(String(t.get("sid", "")), {}).get("health", npc_health(rec)))
	return 0.0

## Zdrowie NPC: z rekordu albo autoobliczone jak OpenMW (npc.cpp autoCalculateAttributes).
func npc_health(rec: Dictionary) -> float:
	if not bool(rec.get("autocalc", false)) and rec.has("health"):
		return float(rec["health"])
	return float(npc_autocalc(rec).health)

## Pojedyncza precyzja jak float w autoCalculateAttributes: na granicy połówki 15 × (1 + 0,5 + 3 × 0,2) + 30 = 61,5 daje
## w OpenMW 62, a w podwójnej 61 (Khajiitka niewolnica 16. poziomu z Tamriel Rebuilt).
static func _f32(v: float) -> float:
	return PackedFloat32Array([v])[0]

## Zaokrąglenie jak round_ieee_754 w OpenMW (npc.cpp): połówki do parzystej.
static func round_even(f: float) -> float:
	var i := floorf(f)
	var r := f - i
	if r < 0.5:
		return i
	if r > 0.5:
		return i + 1.0
	return i if fmod(i, 2.0) == 0.0 else i + 1.0

## Atrybuty, umiejętności i zdrowie NPC (rekord z NPDT 52 B – wartości z rekordu; autoobliczanie jak OpenMW:
## autoCalculateAttributes – rasa + 10 ulubionym klasy + (poziom − 1) × suma mnożników umiejętności atrybutu
## (główne 1, drugorzędne 0,5, pozostałe 0,2); autoCalculateSkills – 5 + premia rasy + 5 specjalizacji
## (+10 drugorzędne, +25 główne) + (poziom − 1) × (1 główne/drugorzędne, 0,1 pozostałe; +0,5 specjalizacji);
## zdrowie = ⌊(siła + wytrzymałość) / 2⌋ + mnożnik × (poziom − 1), mnożnik 3 (+2 walka, +1 skradanie,
## +1 gdy wytrzymałość jest ulubionym atrybutem).
## Wynik zależy tylko od rekordu (rasa, klasa, poziom, płeć) – zapamiętany: walka, ruch i AI pytają o statystyki
## NPC wiele razy na klatkę (wcześniej ~0,6 ms za każdym razem).
var _autocalc_cache := {}

func npc_autocalc(rec: Dictionary) -> Dictionary:
	var key := str(rec.get("id", "")) + "|" + str(rec.get("race", "")) + "|" + str(rec.get("class", "")) + "|" \
		+ str(rec.get("level", 1)) + "|" + str(rec.get("female", false)) + "|" + str(rec.get("autocalc", false))
	if not _autocalc_cache.has(key):
		_autocalc_cache[key] = _npc_autocalc_impl(rec)
	return _autocalc_cache[key]

func _npc_autocalc_impl(rec: Dictionary) -> Dictionary:
	if not bool(rec.get("autocalc", false)) and rec.has("attributes"):
		return {"attributes": rec.attributes, "skills": rec.get("skills", []), "health": float(rec.get("health", 0))}
	var av = main.builder.actors
	var race: Dictionary = av.record("race", String(rec.get("race", "")))
	var cls: Dictionary = av.record("class", String(rec.get("class", "")))
	var female := bool(rec.get("female", false))
	var level := int(rec.get("level", 1))
	var ra: Array = (race.get("attributes", {}) as Dictionary).get("female" if female else "male", [])
	var attrs := []
	for i in maxi(8, (av.records_index().get("attributes", []) as Array).size()):
		attrs.append(float(ra[i]) if i < ra.size() else 0.0)
	var fav: Array = cls.get("attributes", []).map(func(x): return int(x))
	for a in fav:
		if a >= 0 and a < attrs.size():
			attrs[a] += 10.0
	var major: Array = cls.get("major_skills", []).map(func(x): return int(x))
	var minor: Array = cls.get("minor_skills", []).map(func(x): return int(x))
	var names: Array = av.records_index().get("skills", [])
	var spec := int(cls.get("specialization", -1))
	for ai in attrs.size():
		var mod := 0.0
		for si in names.size():
			var sk: Dictionary = av.record("skill", String(names[si]))
			if int(sk.get("attribute", -1)) != ai:
				continue
			mod = _f32(mod + (1.0 if si in major else (0.5 if si in minor else _f32(0.2))))
		attrs[ai] = minf(round_even(_f32(attrs[ai] + _f32((level - 1) * mod))), 100.0)
	var skills := []
	for si in names.size():
		var base := 0.0
		if si in minor:
			base += 10.0
		if si in major:
			base += 25.0
		var bonus := 0
		for b in race.get("skill_bonuses", []):
			if int(b.get("skill", -1)) == si:
				bonus = int(b.get("bonus", 0))
		var sk2: Dictionary = av.record("skill", String(names[si]))
		var mm := 1.0 if (si in major or si in minor) else _f32(0.1)
		var sm := 0.0
		var sb := 0
		if int(sk2.get("specialization", -2)) == spec:
			sm = 0.5
			sb = 5
		skills.append(minf(round_even(_f32(base + 5 + bonus + sb + _f32((level - 1) * _f32(mm + sm)))), 100.0))
	var mult := 3
	match spec:
		0: mult += 2
		2: mult += 1
	if 5 in fav:
		mult += 1
	return {"attributes": attrs, "skills": skills, "health": floorf(0.5 * (attrs[0] + attrs[5])) + mult * (level - 1)}

# --- umieszczanie obiektów -------------------------------------------------------------------------------

func script_place(fname: String, id: String, count: int, t: Dictionary, args: Array, c, vm) -> void:
	var key: String = ("int:" + String(main.interior).to_lower()) if not String(main.interior).is_empty() \
			else String(main.db.exterior_key(MWCoords.cell_of(main.player.global_position)))
	var pos: Vector3 = MWCoords.godot_to_mw(main.player.global_position)
	var rot_z: float = -float(main.player.rotation.y)
	var scale := 1.0
	match fname:
		"placeatpc", "placeatme":
			# OpPlaceAt: komórka, obrót (NPC i stworzenia – tylko Z) i skala obiektu odniesienia
			var rot := Vector3(0, 0, rot_z)
			if fname == "placeatme" and String(t.get("sid", "")) != "player":
				var p = _mw_pos(t)
				if p != null:
					pos = p
				rot = _mw_rot(t)
				rot_z = rot.z
				var nn := _node(t)
				if nn != null and nn.has_meta("mw_actor"):
					rot = Vector3(0, 0, rot_z)
				var ck: String = _cell_key_of(nn) if nn != null else String(t.get("cell", ""))
				if not ck.is_empty():
					key = ck
			else:
				rot = Vector3(0, 0, rot_z)
			scale = ref_scale(t if fname == "placeatme" else {"sid": "player"})
			var dist: float = vm._num(args, 2, c, 0.0)
			var dir: int = int(vm._num(args, 3, c, 0.0))             # 0 przód, 1 tył, 2 lewo, 3 prawo
			if dir < 0 or dir > 3:
				vm._fail(c, "%s: %s – invalid direction" % [c.scr, fname])
				return
			if count < 0:
				vm._fail(c, "%s: %s – count must be non-negative" % [c.scr, fname])
				return
			var place := _safe_place(id, pos, rot_z, dir, dist)
			if key.begins_with("ext:"):
				key = String(main.db.exterior_key(MWCoords.cell_of(MWCoords.mw_to_godot(place))))
			for i in count:
				main.state.add_dynamic(id, key, place, rot, 1, scale)
			dirty = true
			return
		"placeitem":
			pos = Vector3(vm._num(args, 1, c), vm._num(args, 2, c), vm._num(args, 3, c))
			rot_z = deg_to_rad(vm._num(args, 4, c))
			if key.begins_with("ext:"):
				key = String(main.db.exterior_key(MWCoords.cell_of(MWCoords.mw_to_godot(pos))))
	main.state.add_dynamic(id, key, pos, Vector3(0, 0, rot_z), 1)
	dirty = true

## World::safePlaceObject: punkt w odległości dist od obiektu (0 przód, 1 tył, 2 lewo, 3 prawo); dla aktorów punkt
## 30 j. wyżej i zmiana kierunku, gdy między nim a obiektem jest ściana albo drzwi.
func _safe_place(id: String, pos: Vector3, rot_z: float, direction: int, dist: float) -> Vector3:
	var actor := String(main.db.get_object(id).get("type", "")) in ["NPC_", "CREA"]
	var spawn := pos
	for i in 4:
		var d: int = [direction, (direction + 3) % 4, (direction + 2) % 4, (direction + 1) % 4][i]
		var ang: float = rot_z + [0.0, PI, -PI / 2.0, PI / 2.0][d]
		spawn = pos + Vector3(sin(ang), cos(ang), 0.0) * dist
		if not actor:
			break
		spawn.z += 30.0
		var q := PhysicsRayQueryParameters3D.create(MWCoords.mw_to_godot(spawn), MWCoords.mw_to_godot(pos + Vector3(0, 0, 20)))
		q.collision_mask = MWCoords.MASK_WORLD
		var ex: Array[RID] = []
		var free := false
		for j in 16:
			q.exclude = ex
			var hit: Dictionary = main.player.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				free = true
				break
			var col = hit.collider
			# CollisionType_World | CollisionType_Door – bez terenu (HeightMap) i aktorów
			if not (col is CharacterBody3D or (col is Node and ((col as Node).has_meta("mw_actor") or
					(col as Node).get_parent() is Node and String((col as Node).get_parent().name).begins_with("Terrain_")))):
				break
			ex.append(hit.rid)
		if free:
			break
	return spawn

# --- etap 9: tworzenie postaci przez skrypty, sterowanie, menu, pogoda, głosy ------------------------------

## Blokady sterowania gracza (Disable/EnablePlayerControls, …Fighting, …Jumping, …Magic, …ViewSwitch,
## VanityMode, …Looking) – w stanie gracza (zapis), brak wpisu = dozwolone.
func set_control(kind: String, on: bool) -> void:
	var c: Dictionary = main.state.player.get("controls", {})
	c[kind] = on
	main.state.player["controls"] = c

func control_enabled(kind: String) -> bool:
	return bool((main.state.player.get("controls", {}) as Dictionary).get(kind, true))

## Menu tworzenia postaci wywoływane skryptem (EnableNameMenu, …Race…, …Class…, …Birth…, …StatReview…).
func chargen_menu(step: String) -> void:
	main.open_chargen_step(step)

## Dostęp do okien (nowa gra w Morrowindzie: okna zablokowane, odblokowują je skrypty CharGen).
func enable_menu(kind: String) -> void:
	var m: Dictionary = main.state.player.get("menus", {})
	m[kind] = true
	main.state.player["menus"] = m
	if kind == "inventory" and main.book_window != null:
		main.book_window.set_inventory_allowed(true)

func disable_menu(kind: String) -> void:
	var m: Dictionary = main.state.player.get("menus", {})
	m[kind] = false
	main.state.player["menus"] = m

## ShowRestMenu: z łóżkiem (obiekt skryptu albo jawne odwołanie) najpierw MechanicsManager::sleepInBed – gdy
## odmówi (wilkołak, wrogowie, cudze łóżko na oczach świadków), okno się nie otwiera; z łóżkiem zawsze sen.
func show_rest_menu(bed := {}) -> void:
	if main.rest_window == null or main.rest_window.visible:
		return
	var node = bed.get("node")
	if node is Node3D and is_instance_valid(node):
		if main.sleep_in_bed(node):
			return
		main.rest_window.open(node)
	else:
		main.rest_window.open()

const WEATHER_NAMES := ["clear", "cloudy", "foggy", "overcast", "rain", "thunder", "ash", "blight", "snow", "blizzard"]

## ChangeWeather region typ – natychmiast, gdy gracz jest w tym regionie (WeatherManager::changeWeather).
func change_weather(region: String, idx: int) -> void:
	if idx < 0 or idx >= WEATHER_NAMES.size() or main.envr == null:
		return
	var over: Dictionary = main.state.player.get("weather_override", {})
	over[region.to_lower()] = WEATHER_NAMES[idx]
	main.state.player["weather_override"] = over
	if String(main.envr.region).to_lower() == region.to_lower():
		main.envr.weather = WEATHER_NAMES[idx]
		main.envr.apply()

## GetStandingPC: gracz stoi na tym obiekcie (kolizja podłoża po ruchu).
func player_standing_on(t: Dictionary) -> bool:
	var n := _node(t)
	var p: CharacterBody3D = main.player
	if n == null or p == null or not p.is_on_floor() or _flying(p):
		return false
	for i in p.get_slide_collision_count():
		var col := p.get_slide_collision(i).get_collider() as Node
		while col != null:
			if col == n:
				return true
			col = col.get_parent()
	return false

var _say_until := {}         # sid → czas gry (MWScripts.clock) końca kwestii

## Say: głos z pliku (sound/vo…) z głowy aktora i napis jak w OpenMW przy włączonych napisach; SayDone, gdy
## nagranie się skończy (sayActive). Bez pliku – czas kwestii z długości tekstu.
func say(t: Dictionary, file: String, text: String) -> void:
	var key := String(t.get("sid", ""))
	var n := _node(t)
	var secs := -1.0
	if main.audio != null:
		secs = main.audio.say(key if not key.is_empty() else "player", file, n if n != main.player else null,
				float(n.get("height")) * 0.9 if n != null and n.get("height") != null else 1.6)
	if secs < 0.0:
		secs = 1.0 + 0.06 * text.length()
	_say_until[key] = float(main.scripts.clock) + secs
	if not text.is_empty():
		main.subtitle(text, secs)

func say_done(t: Dictionary) -> bool:
	var key := String(t.get("sid", ""))
	if main.audio != null and main.audio.say_active(key if not key.is_empty() else "player"):
		return false
	return float(main.scripts.clock) >= float(_say_until.get(key, 0.0))

## StreamMusic (MusicType::MWScript).
func stream_music(file: String) -> void:
	if main.music != null:
		main.music.stream_script(file)

## Przedmioty ze skryptem w ekwipunku gracza: [[id, skrypt, liczba]].
func player_scripted_items() -> Array:
	var out := []
	if main.interaction == null:
		return out
	for e in main.interaction.inventory.contents("player", {}):
		var it: Dictionary = main.interaction.inventory.item(String(e.id))
		var s := String((it.get("rec", {}) as Dictionary).get("script", "")) if not it.is_empty() else ""
		if s.is_empty():
			s = String(main.db.get_object(String(e.id).to_lower()).get("script", ""))
		if not s.is_empty():
			out.append([String(e.id).to_lower(), s.to_lower(), int(e.count)])
	return out

## Rotate/RotateWorld oś stopnie·s⁻¹ (× czas klatki): obrót wizualny obiektu (latarnie, statek kołyszą się).
func script_rotate(t: Dictionary, axis: String, deg: float, world := false) -> void:
	var n := _node(t)
	var player: bool = String(t.get("sid", "")) == "player"
	var actor: bool = player or (n != null and n.has_meta("mw_actor"))
	var a := deg_to_rad(deg)
	if world:
		# OpRotateWorld: obrót węzła wokół osi świata (kąty RefData bez zmian); aktorzy tylko wokół Z
		if n == null or n.get_meta("mw_disabled", false) or not axis in ["x", "y", "z"] or (actor and axis != "z"):
			return
		var ax: Vector3 = {"x": Vector3(-1, 0, 0), "y": Vector3(0, -1, 0), "z": Vector3(0, 0, -1)}[axis]
		n.global_rotate(MWCoords.mw_to_godot(ax).normalized(), a)
		return
	# OpRotate: kąt RefData + przyrost, węzeł w zwykłej kolejności obrotów; gracz – zawsze wokół Z
	if player:
		main.player.rotation.y -= a
		if main.get("look_diag") != null:
			main.look_diag.mark("script")
		return
	# zwykły obiekt, już obracany (szyldy co klatkę): ten sam wynik bez wielokrotnego szukania stanu
	if n != null and not actor:
		var ov = main.state.refs.get(String(t.sid))
		var m = ov.get("mw") if ov is Dictionary else null
		if m is Dictionary and not n.get_meta("mw_disabled", false) and axis in ["x", "y", "z"]:
			var r := Vector3(m.rot[0], m.rot[1], m.rot[2])
			r["xyz".find(axis)] += a
			var sc0 := float(m.get("scale", 1.0))
			_node_rot(n, r, sc0)
			var pp := MWCoords.godot_to_mw(n.global_position)
			ov["mw"] = {"pos": [pp.x, pp.y, pp.z], "rot": [r.x, r.y, r.z], "scale": sc0}
			return
	var p = _mw_pos(t)
	if p == null:
		return
	var rot := _mw_rot(t)
	match axis:
		"x": rot.x += a
		"y": rot.y += a
		"z": rot.z += a
	if actor:
		rot = Vector3(clampf(rot.x, -PI / 2.0, PI / 2.0), _normalize_angle(rot.y), _normalize_angle(rot.z))
	if n == null or n.get_meta("mw_disabled", false):
		main.state.store_ref_mw(String(t.sid), p, rot)
		return
	if actor:
		var sc := n.basis.get_scale().x
		n.basis = Basis(Vector3.UP, -rot.z).scaled(Vector3(sc, sc, sc))
	else:
		_node_rot(n, rot, ref_scale(t))
	main.state.store_ref_mw(String(t.sid), p, rot)

## PlayGroup/LoopGroup → MechanicsManager::playAnimationGroup (scripted): kolejka animacji obiektu
## (CharacterController::playGroup – mw_anim_queue.gd) na warstwach jego AnimationPlayera; tryb 0–2, liczba pętli.
func play_group(t: Dictionary, group: String, mode: int, _loop: bool, count: int) -> void:
	var n := _node(t)
	if n == null or mode < 0 or mode > 2:
		return
	# odtwarzacze obiektu zapamiętane (szyldy i chorągwie wołają PlayGroup co chwilę); wymieniony model – od nowa
	var aps = n.get_meta("mw_aps") if n.has_meta("mw_aps") else null
	if aps == null or not aps.all(func(x): return is_instance_valid(x) and n.is_ancestor_of(x)) or (aps as Array).is_empty():
		aps = n.find_children("*", "AnimationPlayer", true, false)
		n.set_meta("mw_aps", aps)
	for ap in aps:
		var a := ap as AnimationPlayer
		if a.has_animation(group):
			var la = preload("res://scripts/mw/mw_anim_layers.gd").of(a)
			var q = preload("res://scripts/mw/mw_anim_queue.gd").of(la, n == main.player or n.has_meta("mw_actor"))
			q.play_group(group, mode, count, true)
			return

## PlayBink: film „video\<nazwa>” (WindowManager::playVideo; świat stoi do końca filmu).
func play_bink(name: String, allow_skipping: bool) -> void:
	if main.video != null:
		main.video.play(name, allow_skipping)

## FadeIn/FadeOut/FadeTo (clearQueue = false): czas w s, FadeTo – alpha w procentach.
func fade(kind: String, time: float, alpha := 0.0) -> void:
	if main.fader == null:
		return
	match kind:
		"in": main.fader.fade_screen_in(time, false)
		"out": main.fader.fade_screen_out(time, false)
		"to": main.fader.fade_screen_to(int(alpha), time, false)
