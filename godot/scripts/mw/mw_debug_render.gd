extends Node3D
## Tryby renderowania debugowego OpenMW (RenderingManager::toggleRenderMode, ToggleBorders) w porcie:
##  * Render_Pathgrid (TogglePathGrid, tpg) – SceneUtil::createPathgridGeometry: romby 32 × 80 j. w punktach siatki
##    ścieżek (kolory DiamondColors), krawędzie między łącznikami rombów (DiamondEdgeColor);
##  * Render_CollisionDebug (ToggleCollisionBoxes / ToggleCollisionGrid, tcb / tcg) – kształty kolizji wczytanych
##    komórek i aktorów (MWPhysics DebugDrawer – siatki kształtów fizyki);
##  * ToggleBorders (tb) – Terrain::CellBorder: linia łamana 2 × 40 odcinków wzdłuż południowej i wschodniej krawędzi
##    każdej wczytanej komórki zewnętrznej, 10 j. nad terenem, na zmianę czarna i żółta.
##  * Render_NavMesh – SceneUtil::createNavMeshTileGroup: wielokąty siatki nawigacji (kolor obszaru Recast
##    areaToCol albo „ciepło” aktualizacji kafla – NavMeshRenderMode), brzegi wielokątów, połączenia drzwi
##    i siatki ścieżek (przyciemniony kolor obszaru);
##  * Render_ActorsPaths – SceneUtil::createAgentPathGroup: droga AI aktora (linia na wysokości wspinaczki)
##    i walce agenta w punkcie startu i celu;
##  * Render_RecastMesh – SceneUtil::createRecastMeshGroup: geometria wejściowa siatki (duDebugDrawTriMeshSlope:
##    szarość wg normalnej, zbyt strome – pomarańczowe; bez tekstury kratki).
## Przebudowa przy zmianie wczytanych komórek (addCell/removeCell).

const DIAMOND_HALF_HEIGHT := 40.0
const DIAMOND_HALF_WIDTH := 16.0
const DIAMOND_POINTS := [Vector3(0, 0, 80), Vector3(-16, -16, 40), Vector3(-16, 16, 40), Vector3(16, -16, 40),
	Vector3(16, 16, 40), Vector3(0, 0, 0)]
const DIAMOND_INDICES := [0, 2, 1, 0, 1, 3, 0, 3, 4, 0, 4, 2, 5, 1, 2, 5, 3, 1, 5, 4, 3, 5, 2, 4]
const DIAMOND_COLORS := [Color(0, 0, 1), Color(0, .05, .95), Color(0, .1, .95), Color(0, .15, .95), Color(0, .2, .95),
	Color(0, .25, 1)]
const EDGE_COLOR := Color(0.5, 1, 1)
const CONNECTORS := [1, 2, 3, 4]

var main
var pathgrid := false
var collision := false
var borders := false
var navmesh := false
var actors_paths := false
var recast := false
var nav_mode := 0                    # Settings::NavMeshRenderMode: 0 AreaType, 1 UpdateFrequency
var _cells_sig := ""
var _nav_gen := -1
var _paths_t := 0.0
var _shapes: Array = []              # [MeshInstance3D, CollisionShape3D] – ruchome kształty (aktorzy) co klatkę

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func toggle(kind: String) -> bool:
	match kind:
		"pathgrid":
			pathgrid = not pathgrid
		"collision":
			collision = not collision
		"borders":
			borders = not borders
		"navmesh":
			navmesh = not navmesh
		"actors_paths":
			actors_paths = not actors_paths
		"recast":
			recast = not recast
	rebuild()
	return bool(get(kind))

func set_nav_mode(mode: int) -> void:
	nav_mode = mode
	if navmesh:
		rebuild()

func any_enabled() -> bool:
	return pathgrid or collision or borders or navmesh or actors_paths or recast

func _process(_dt: float) -> void:
	if not any_enabled() or main == null:
		return
	var sig := ",".join((main.loaded as Dictionary).keys())
	var nv = main.get("navmesh")
	if sig != _cells_sig or (navmesh and nv != null and int(nv.generation) != _nav_gen):
		rebuild()
	if actors_paths:
		_paths_t -= _dt
		if _paths_t <= 0.0:
			_paths_t = 0.25
			_add_paths()
	for pair in _shapes:
		if is_instance_valid(pair[1]) and is_instance_valid(pair[0]):
			(pair[0] as Node3D).global_transform = (pair[1] as Node3D).global_transform

func rebuild() -> void:
	for c in get_children():
		c.free()
	_shapes.clear()
	_cells_sig = ",".join((main.loaded as Dictionary).keys()) if main != null else ""
	if main == null:
		return
	for key in main.loaded:
		var cell: Dictionary = main.db.get_cell(key)
		if pathgrid:
			_add_pathgrid(cell)
		if borders and not String(key).begins_with("int:") and cell.get("terrain") != null:
			_add_border(cell)
	if collision:
		_add_collision()
	if navmesh:
		_add_navmesh()
	if recast:
		for key in main.loaded:
			_add_recast(String(key))
	if actors_paths:
		_add_paths()

func _mw(v: Vector3) -> Vector3:
	return MWCoords.mw_to_godot(v)

func _add_pathgrid(cell: Dictionary) -> void:
	var pg: Dictionary = cell.get("pathgrid", {})
	var pts: Array = pg.get("points", [])
	if pts.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		var base := Vector3(float(p[0]), float(p[1]), float(p[2]))
		for i in DIAMOND_INDICES:
			st.set_color(DIAMOND_COLORS[i])
			st.add_vertex(_mw(base + DIAMOND_POINTS[i]))
	var mi := MeshInstance3D.new()
	mi.name = "Pathgrid"
	mi.mesh = st.commit()
	mi.material_override = _material()
	add_child(mi)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	var n := 0
	for e in pg.get("edges", []):
		var a := int(e[0])
		var b := int(e[1])
		if a == b or a < 0 or b < 0 or a >= pts.size() or b >= pts.size():
			continue
		var pa := Vector3(float(pts[a][0]), float(pts[a][1]), float(pts[a][2]))
		var pb := Vector3(float(pts[b][0]), float(pts[b][1]), float(pts[b][2]))
		var d := (pb - pa).normalized()
		d = Vector3(d.y, -d.x, d.z)                     # osg::Quat(−π/2, Z) * dir
		var di := 0
		if d.y >= 0 and d.x > 0:
			di = 3
		elif d.x <= 0 and d.y > 0:
			di = 1
		elif d.y <= 0 and d.x < 0:
			di = 0
		elif d.x >= 0 and d.y < 0:
			di = 2
		var off: Vector3 = DIAMOND_POINTS[CONNECTORS[di]]
		lines.set_color(EDGE_COLOR)
		lines.add_vertex(_mw(pa + off))
		lines.set_color(EDGE_COLOR)
		lines.add_vertex(_mw(pb + off))
		n += 1
	if n > 0:
		var li := MeshInstance3D.new()
		li.name = "PathgridEdges"
		li.mesh = lines.commit()
		li.material_override = _material()
		add_child(li)

func _add_border(cell: Dictionary) -> void:
	var t: Dictionary = main.db.get_terrain(cell["terrain"])
	if t.is_empty():
		return
	var g: Array = cell.get("grid", [0, 0])
	var o: Array = t["origin_godot"]
	var origin := Vector3(o[0], o[1], o[2])
	var size := float(MWCoords.CELL_SIZE)
	var corner := Vector3(float(g[0]) * size, float(g[1]) * size, 0.0)
	var segs := 40
	var step := size / float(segs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(0, 2 * segs + 1):
		var p := Vector3(i * step, 0, 0) if i < segs else Vector3(size, (i - segs) * step, 0)
		var gp := _mw(corner + p)
		gp.y = MWTerrain.height_at(t, gp - origin) + 10.0 / MWCoords.UNITS_PER_METER
		st.set_color(Color(0, 0, 0) if i % 2 == 0 else Color(1, 1, 0))
		st.add_vertex(gp)
	var mi := MeshInstance3D.new()
	mi.name = "CellBorder"
	mi.mesh = st.commit()
	mi.material_override = _material()
	add_child(mi)

func _add_collision() -> void:
	var mat := _material()
	mat.albedo_color = Color(1, 1, 1)
	for cs in main.get_tree().root.find_children("*", "CollisionShape3D", true, false):
		var c := cs as CollisionShape3D
		if c.shape == null or c.disabled:
			continue
		var mesh := c.shape.get_debug_mesh()
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Collision"
		mi.mesh = mesh
		mi.material_override = mat
		add_child(mi)
		mi.global_transform = c.global_transform
		_shapes.append([mi, c])


# --- siatka nawigacji, drogi aktorów, geometria wejściowa (DetourDebugDraw) -----------------------------------

## duIntToCol / areaToCol (Recast DebugUtils): obszar 0 – jasnoniebieski, inne – kolor z bitów numeru.
static func area_color(area: int, alpha: int) -> Color:
	if area == 0:
		return Color8(0, 192, 255, alpha)
	var bit := func(a: int, b: int) -> int: return (a >> b) & 1
	var r: int = bit.call(area, 1) + bit.call(area, 3) * 2 + 1
	var g: int = bit.call(area, 2) + bit.call(area, 4) * 2 + 1
	var b2: int = bit.call(area, 0) + bit.call(area, 5) * 2 + 1
	return Color8(r * 63, g * 63, b2 * 63, alpha)

## heatToColor (sceneutil/navmesh.cpp).
static func heat_color(heat: float, alpha: int) -> Color:
	var lo := 100
	var hi := 200
	var c := func(v: float) -> int: return int(round(v * (hi - lo)))
	if heat < 0.25:
		return Color8(lo, lo + c.call(4.0 * heat), hi, alpha)
	if heat < 0.5:
		return Color8(lo, hi, lo + c.call(1.0 - 4.0 * (heat - 0.5)), alpha)
	if heat < 0.75:
		return Color8(lo + c.call(4.0 * (heat - 0.5)), hi, lo, alpha)
	return Color8(hi, lo + c.call(1.0 - 4.0 * (heat - 0.75)), lo, alpha)

const AREA_GROUND := 63               # RC_WALKABLE_AREA (AreaType_ground)
const AREA_WATER := 1
const AREA_DOOR := 2
const AREA_PATHGRID := 3

func _transparent() -> StandardMaterial3D:
	var m := _material()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _add_navmesh() -> void:
	var nv = main.get("navmesh")
	if nv == null:
		return
	_nav_gen = int(nv.generation)
	var counts: Dictionary = nv.bake_count
	var lo := 1 << 30
	var hi := 0
	for k in counts:
		lo = mini(lo, int(counts[k]))
		hi = maxi(hi, int(counts[k]))
	var tris := SurfaceTool.new()
	tris.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	var lift := Vector3(0, 0.02, 0)
	for rid in nv._region_info:
		var ri: Array = nv._region_info[rid]
		var nmesh: NavigationMesh = ri[0]
		var area := AREA_WATER if int(ri[1]) & nv.LAYER_WATER else AREA_GROUND
		var col: Color
		if nav_mode == 1:
			var cnt := int(counts.get(String(ri[3]), 0))
			var heat := 0.5 if hi <= lo else clampf(float(cnt - lo) / float(hi - lo), 0.0, 1.0)
			col = heat_color(heat, 128)
		else:
			col = area_color(area, 128)
		var verts := nmesh.get_vertices()
		# krawędzie wspólne dwóch wielokątów – wewnętrzne (0,48,64,32), pozostałe – zewnętrzne (0,48,64,220)
		var edge_use := {}
		for pi in nmesh.get_polygon_count():
			var ids := nmesh.get_polygon(pi)
			for j in ids.size():
				var a := ids[j]
				var b := ids[(j + 1) % ids.size()]
				var ek := Vector2i(mini(a, b), maxi(a, b))
				edge_use[ek] = int(edge_use.get(ek, 0)) + 1
			for j in range(1, ids.size() - 1):
				for vi in [ids[0], ids[j], ids[j + 1]]:
					tris.set_color(col)
					tris.add_vertex(verts[vi] + lift)
		for ek in edge_use:
			var c := Color8(0, 48, 64, 32) if int(edge_use[ek]) > 1 else Color8(0, 48, 64, 220)
			lines.set_color(c)
			lines.add_vertex(verts[ek.x] + lift * 2.0)
			lines.set_color(c)
			lines.add_vertex(verts[ek.y] + lift * 2.0)
	for lid in nv._link_info:
		var li: Array = nv._link_info[lid]
		var area2 := AREA_DOOR if int(li[3]) & nv.LAYER_DOOR else AREA_PATHGRID
		var c2 := area_color(area2, 220)
		c2 = Color(c2.r * 0.5, c2.g * 0.5, c2.b * 0.5, c2.a)       # duDarkenCol
		lines.set_color(c2)
		lines.add_vertex(li[0] + lift * 2.0)
		lines.set_color(c2)
		lines.add_vertex(li[1] + lift * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "NavMesh"
	mi.mesh = tris.commit()
	mi.material_override = _transparent()
	add_child(mi)
	var ml := MeshInstance3D.new()
	ml.name = "NavMeshEdges"
	ml.mesh = lines.commit()
	ml.material_override = _transparent()
	add_child(ml)

func _add_recast(key: String) -> void:
	var nv = main.get("navmesh")
	if nv == null:
		return
	var tri: PackedVector3Array = nv.source_triangles(key)
	if tri.is_empty():
		return
	var thr := cos(deg_to_rad(float(nv.MAX_SLOPE)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size() - 2, 3):
		var n := (tri[i + 1] - tri[i]).cross(tri[i + 2] - tri[i]).normalized()
		if n.y < 0.0:
			n = -n
		var a := int(220.0 * (2.0 + n.x + n.y) / 4.0)
		var col := Color8(a, a, a, 255)
		if n.y < thr:
			col = Color8(a, a, a, 255).lerp(Color8(192, 128, 0, 255), 64.0 / 255.0)
		for k in 3:
			st.set_color(col)
			st.add_vertex(tri[i + k])
	var mi := MeshInstance3D.new()
	mi.name = "RecastMesh"
	mi.mesh = st.commit()
	mi.material_override = _material()
	add_child(mi)

func _cylinder_wire(st: SurfaceTool, base: Vector3, radius: float, height: float, col: Color) -> void:
	var seg := 16
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := base + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := base + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		for pr in [[p0, p1], [p0 + Vector3(0, height, 0), p1 + Vector3(0, height, 0)]]:
			st.set_color(col)
			st.add_vertex(pr[0])
			st.set_color(col)
			st.add_vertex(pr[1])
		if i % 4 == 0:
			st.set_color(col)
			st.add_vertex(p0)
			st.set_color(col)
			st.add_vertex(p0 + Vector3(0, height, 0))

func _add_paths() -> void:
	var old := get_node_or_null("ActorsPaths")
	if old != null:
		old.free()
	var ai = main.get("ai")
	if ai == null:
		return
	var nv = main.get("navmesh")
	var radius := float(nv.AGENT_RADIUS) if nv != null else 0.6
	var height := float(nv.AGENT_HEIGHT) if nv != null else 1.9
	var climb := Vector3(0, 34.0 / MWCoords.UNITS_PER_METER, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var n := 0
	for sid in ai.rt:
		var r: Dictionary = ai.rt[sid]
		if not bool(r.get("path_built", false)) or (r.get("path", []) as Array).is_empty():
			continue
		var start := _mw(r.get("path_start", r.path[0]))
		var end := _mw(r.dest) if r.dest is Vector3 and r.dest != Vector3.INF else _mw(r.path.back())
		_cylinder_wire(st, start, radius, height, Color8(128, 25, 0, 192))
		_cylinder_wire(st, end, radius, height, Color8(51, 102, 0, 129))
		var pts: Array = [start]
		for p in r.path:
			pts.append(_mw(p))
		pts.append(end)
		for i in pts.size() - 1:
			st.set_color(Color8(0, 0, 0, 220))
			st.add_vertex(pts[i] + climb)
			st.set_color(Color8(0, 0, 0, 220))
			st.add_vertex(pts[i + 1] + climb)
		n += 1
	if n == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "ActorsPaths"
	mi.mesh = st.commit()
	mi.material_override = _transparent()
	add_child(mi)
