extends Node3D
## Daleki teren (roadmapa 2.5) – jak Terrain::QuadTreeWorld OpenMW 0.51 ([Terrain] distant terrain): drzewo
## czwórkowe nad wszystkimi komórkami z terenem; węzeł rysowany jako jeden kawałek, gdy jego natywny poziom LOD
## nie przekracza poziomu z odległości (DefaultLodCallback: log2(rozmiar / minSize) ≤ log2(odl. / (komórka ×
## minSize × lod factor))), węzły przecinające aktywną siatkę – głębiej, dalej niż odległość widzenia – pominięte.
## Kawałek ma zawsze 65 × 65 wierzchołków (getVertexLod: co 2^lod wierzchołek danych), krawędzie zszyte z mniej
## dokładnymi sąsiadami (BufferCache::createIndexBuffer, lodFlags), tekstury warstw jak teren komórek (wspólna
## paleta), woda nad kawałkami poniżej poziomu morza. Aktywna siatka (wczytane komórki) – zwykły teren komórek.
## Różnica: najmniejszy kawałek to komórka (OpenMW dzieli dalej tylko w aktywnej siatce, gdzie port ma pełny teren
## komórek); węzły stykające się z aktywną siatką – też głębiej (teren komórki bez zszywania).
## Dane: world/distant/land.json + land.bin (konwerter, distant.py).

const SHADER := preload("res://shaders/mw_terrain.gdshader")
const N := 65                                   # wierzchołków na bok komórki i kawałka
const MIN_SIZE := 0.125                         # QuadTreeWorld: mMinSize (ESM3: 1/8 komórki)
const DEFAULT_HEIGHT := -2048.0                 # ESM::Land::DEFAULT_HEIGHT (komórki bez terenu)
const NORTH := 0
const EAST := 1
const SOUTH := 2
const WEST := 3

var data_root := ""
var header := {}
var bin := PackedByteArray()
var lod_factor := 1.0                           # [Terrain] lod factor
var view_distance := 7168.0                     # [Camera] viewing distance (jednostki MW)
var water_level_m := -1.0 / MWCoords.UNITS_PER_METER
var water_enabled := true
var build_budget_ms := 8.0                      # budowa kawałków na klatkę (poza wymuszoną aktualizacją)
var layer_mask := 1 << 13                       # Mask_Terrain
var debug_color := Color(0, 0, 0, 0)
var paging = null                               # mw_object_paging.gd ([Terrain] object paging) albo null
var _obj_queue: Array = []
var _view_mw := Vector3.ZERO

var _bounds := Vector4i()                       # minx, miny, maxx, maxy (komórki)
var _root_size := 1
var _presence := PackedInt32Array()             # sumy prefiksowe obecności komórek
var _pw := 0
var _cells := {}                                # "x_y" → indeks bloku
var _cell_cache := {}                           # indeks → [h, n, c, tex]
var _node_h := {}                               # klucz węzła → Vector2(min, max) [m]
var _chunks := {}                               # klucz → Node3D (rysowane kawałki)
var _want := {}                                 # klucz → {"o": Vector2i, "s": int, "flags": int}
var _sel := {}                                  # wybór ostatniej aktualizacji: "x_y_s" → {"o", "s"}
var _queue: Array = []                          # klucze do zbudowania
var _layers: Texture2DArray = null
var _palette_size := 1
var _grid := Vector4i(0, 0, 0, 0)               # aktywna siatka (komórki) – x0, y0, x1, y1 (bez x1, y1)
var stats := {"chunks": 0, "built": 0, "visited": 0}

## Wczytanie danych; false, gdy brak world/distant (dane przed konwersją z dalekim terenem).
func setup(root: String) -> bool:
	data_root = root
	var hp := MWWorldDB.world_path(root, "distant/land.json")
	var bp := hp.get_base_dir().path_join("land.bin")          # para z land.json (ten sam katalog)
	if FileAccess.file_exists(hp) and FileAccess.file_exists(bp):
		var h = JSON.parse_string(FileAccess.get_file_as_string(hp))
		if not h is Dictionary or String(h.get("format", "")) != "mwgodot-distant":
			return false
		header = h
		bin = FileAccess.get_file_as_bytes(bp)
	elif not _from_terrain_json(root):
		return false
	_cells = header.get("cells", {})
	var b: Array = header.get("bounds", [0, 0, 0, 0])
	_bounds = Vector4i(int(b[0]), int(b[1]), int(b[2]), int(b[3]))
	var w := _bounds.z - _bounds.x + 1
	var hh := _bounds.w - _bounds.y + 1
	_root_size = 1
	while _root_size < maxi(w, hh):
		_root_size *= 2
	_pw = _root_size + 1
	_presence.resize(_pw * _pw)
	_presence.fill(0)
	for j in _root_size:
		for i in _root_size:
			var v := 1 if _cells.has("%d_%d" % [_bounds.x + i, _bounds.y + j]) else 0
			_presence[(j + 1) * _pw + i + 1] = v + _presence[j * _pw + i + 1] + _presence[(j + 1) * _pw + i] - _presence[j * _pw + i]
	return true

## Dane sprzed konwersji z dalekim terenem: te same bloki złożone w pamięci z world/terrain/<x>_<y>.json
## (jak distant.py konwertera; bez zapisu na dysk).
func _from_terrain_json(root: String) -> bool:
	var dir := root.path_join("world/terrain")
	if not DirAccess.dir_exists_absolute(dir):       # dane bez terenu (np. konwersja samych wnętrz)
		return false
	var files := DirAccess.get_files_at(dir)
	if files.is_empty():
		return false
	var palette := []
	var pidx := {}
	var cells := {}
	var hmin := {}
	var hmax := {}
	var bx := [INF, INF, -INF, -INF]
	var out := PackedByteArray()
	var block := N * N * 10 + 512
	var nn := N * N
	for f in files:
		if not f.ends_with(".json"):
			continue
		var t = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
		if not t is Dictionary or t.get("heights_f32_b64") == null:
			continue
		var g: Array = t.get("grid", [0, 0])
		var hb := Marshalls.base64_to_raw(String(t["heights_f32_b64"]))
		if hb.size() != nn * 4:
			continue
		var nb := Marshalls.base64_to_raw(String(t.get("normals_i8_b64", ""))) if t.get("normals_i8_b64") != null else PackedByteArray()
		if nb.size() != nn * 3:
			nb = PackedByteArray()
			nb.resize(nn * 3)
			for k in nn:
				nb[3 * k + 1] = 127
		var cb := Marshalls.base64_to_raw(String(t.get("colors_u8_b64", ""))) if t.get("colors_u8_b64") != null else PackedByteArray()
		if cb.size() != nn * 3:
			cb = PackedByteArray()
			cb.resize(nn * 3)
			cb.fill(255)
		var pal: Array = t.get("texture_palette", [""])
		if pal.is_empty():
			pal = [""]
		var remap := []
		for p in pal:
			if not pidx.has(p):
				pidx[p] = palette.size()
				palette.append(p)
			remap.append(pidx[p])
		var gr := Marshalls.base64_to_raw(String(t.get("texture_grid_u8_b64", ""))) if t.get("texture_grid_u8_b64") != null else PackedByteArray()
		var tex := PackedByteArray()
		tex.resize(512)
		for k in 256:
			var v := int(gr[k]) if gr.size() == 256 else 0
			tex.encode_u16(2 * k, int(remap[clampi(v, 0, remap.size() - 1)]))
		var key := "%d_%d" % [int(g[0]), int(g[1])]
		cells[key] = out.size() / block
		out.append_array(hb)
		out.append_array(nb)
		out.append_array(cb)
		out.append_array(tex)
		hmin[key] = float(t.get("height_min_m", 0.0))
		hmax[key] = float(t.get("height_max_m", 0.0))
		bx = [minf(bx[0], g[0]), minf(bx[1], g[1]), maxf(bx[2], g[0]), maxf(bx[3], g[1])]
	if cells.is_empty():
		return false
	bin = out
	header = {"format": "mwgodot-distant", "version": 1, "verts": N, "block_bytes": block,
		"layout": {"heights_f32": 0, "normals_i8": nn * 4, "colors_u8": nn * 7, "textures_u16": nn * 10},
		"bounds": [int(bx[0]), int(bx[1]), int(bx[2]), int(bx[3])], "palette": palette, "cells": cells,
		"height_min": hmin, "height_max": hmax, "from_terrain_json": true}
	return true

func available() -> bool:
	return not header.is_empty()

## Komórek z terenem w prostokącie [x0, x0 + s) × [y0, y0 + s) (współrzędne komórek świata).
func land_count(x0: int, y0: int, s: int) -> int:
	var i0 := clampi(x0 - _bounds.x, 0, _root_size)
	var j0 := clampi(y0 - _bounds.y, 0, _root_size)
	var i1 := clampi(x0 - _bounds.x + s, 0, _root_size)
	var j1 := clampi(y0 - _bounds.y + s, 0, _root_size)
	if i1 <= i0 or j1 <= j0:
		return 0
	return _presence[j1 * _pw + i1] - _presence[j0 * _pw + i1] - _presence[j1 * _pw + i0] + _presence[j0 * _pw + i0]

# --- dane komórek ------------------------------------------------------------------------------------------

func _cell(x: int, y: int) -> Array:
	var idx = _cells.get("%d_%d" % [x, y])
	if idx == null:
		return []
	var i := int(idx)
	if _cell_cache.has(i):
		return _cell_cache[i]
	var lay: Dictionary = header.get("layout", {})
	var base := i * int(header.get("block_bytes", 0))
	var h := bin.slice(base + int(lay.get("heights_f32", 0)), base + int(lay.get("heights_f32", 0)) + N * N * 4).to_float32_array()
	var nrm := bin.slice(base + int(lay.get("normals_i8", 0)), base + int(lay.get("normals_i8", 0)) + N * N * 3)
	var col := bin.slice(base + int(lay.get("colors_u8", 0)), base + int(lay.get("colors_u8", 0)) + N * N * 3)
	var tex := bin.slice(base + int(lay.get("textures_u16", 0)), base + int(lay.get("textures_u16", 0)) + 512)
	var e := [h, nrm, col, tex]
	_cell_cache[i] = e
	return e

## Wysokość wierzchołka danych (vx, vy – globalnie, 64 na komórkę) [m] jak w kawałku zaczynającym się na zachód
## i na południe od niego: granica komórek – z komórki na zachód/południe (lokalnie 64).
func vertex_height(vx: int, vy: int) -> float:
	var cx := floori((vx - 1) / 64.0)
	var cy := floori((vy - 1) / 64.0)
	var c := _cell(cx, cy)
	if c.is_empty():
		return DEFAULT_HEIGHT / MWCoords.UNITS_PER_METER
	return (c[0] as PackedFloat32Array)[(vy - cy * 64) * N + (vx - cx * 64)]

## Indeks palety tekstury w kafli (tx, ty – globalnie, 16 na komórkę); 0 – domyślna.
func tile(tx: int, ty: int) -> int:
	var cx := floori(tx / 16.0)
	var cy := floori(ty / 16.0)
	var c := _cell(cx, cy)
	if c.is_empty():
		return 0
	var k := (ty - cy * 16) * 16 + (tx - cx * 16)
	return (c[3] as PackedByteArray).decode_u16(2 * k)

## Wysokość najmniejsza i największa w węźle [m] (granice węzła – QuadTreeNode::getBoundingBox).
func node_heights(ox: int, oy: int, s: int) -> Vector2:
	var key := "%d_%d_%d" % [ox, oy, s]
	if _node_h.has(key):
		return _node_h[key]
	var r := Vector2(INF, -INF)
	if s == 1:
		var k := "%d_%d" % [ox, oy]
		var mn: Dictionary = header.get("height_min", {})
		var mx: Dictionary = header.get("height_max", {})
		if mn.has(k):
			r = Vector2(float(mn[k]), float(mx[k]))
		else:
			r = Vector2(DEFAULT_HEIGHT, DEFAULT_HEIGHT) / MWCoords.UNITS_PER_METER
	else:
		var hs := s / 2
		for d in [Vector2i(0, 0), Vector2i(hs, 0), Vector2i(0, hs), Vector2i(hs, hs)]:
			if land_count(ox + d.x, oy + d.y, hs) == 0:
				continue
			var c := node_heights(ox + d.x, oy + d.y, hs)
			r = Vector2(minf(r.x, c.x), maxf(r.y, c.y))
	_node_h[key] = r
	return r

# --- drzewo czwórkowe ----------------------------------------------------------------------------------------

static func log2u(v: float) -> int:
	var n := int(v) if v > 0.0 else 0
	var l := 0
	while n > 1:
		n >>= 1
		l += 1
	return l

## Odległość punktu (jednostki MW, z w górę) od granic węzła (Terrain::distance: 0 wewnątrz).
func node_distance(ox: int, oy: int, s: int, p: Vector3) -> float:
	var hz := node_heights(ox, oy, s) * MWCoords.UNITS_PER_METER
	var mn := Vector3(ox * MWCoords.CELL_SIZE, oy * MWCoords.CELL_SIZE, hz.x)
	var mx := Vector3((ox + s) * MWCoords.CELL_SIZE, (oy + s) * MWCoords.CELL_SIZE, hz.y)
	var d := Vector3(maxf(maxf(mn.x - p.x, 0.0), p.x - mx.x), maxf(maxf(mn.y - p.y, 0.0), p.y - mx.y),
		maxf(maxf(mn.z - p.z, 0.0), p.z - mx.z))
	return d.length()

func _in_grid_center(ox: int, oy: int, s: int) -> bool:
	var c := Vector2(ox + s / 2.0, oy + s / 2.0)
	return c.x > _grid.x and c.y > _grid.y and c.x < _grid.z and c.y < _grid.w

func _intersects_grid(ox: int, oy: int, s: int, margin: int) -> bool:
	return maxi(ox, _grid.x - margin) < mini(ox + s, _grid.z + margin) \
		and maxi(oy, _grid.y - margin) < mini(oy + s, _grid.w + margin)

## Wybór kawałków (traverseNodes + DefaultLodCallback) dla punktu widzenia p (jednostki MW) i aktywnej siatki
## grid (x0, y0, x1, y1 – komórki, x1/y1 wyłącznie). → klucz → {"o", "s"}
func select(p: Vector3, grid: Vector4i) -> Dictionary:
	_grid = grid
	var out := {}
	stats.visited = 0
	_traverse(_bounds.x, _bounds.y, _root_size, p, out)
	return out

func _traverse(ox: int, oy: int, s: int, p: Vector3, out: Dictionary) -> void:
	if land_count(ox, oy, s) == 0:
		return                                         # hasValidBounds
	stats.visited += 1
	var active := _in_grid_center(ox, oy, s)
	if s == 1 and active:
		return                                         # komórka aktywnej siatki – zwykły teren komórki
	var deeper := false
	if s > 1 and _intersects_grid(ox, oy, s, 1):
		deeper = true                                  # przecina albo dotyka aktywnej siatki
	else:
		var dist := node_distance(ox, oy, s, p)
		if dist > view_distance and not active:
			return                                     # StopTraversal
		var native := log2u(s / MIN_SIZE)
		var from_dist := log2u(dist / (MWCoords.CELL_SIZE * MIN_SIZE * lod_factor))
		deeper = native > from_dist and s > 1
	if deeper:
		var hs := s / 2
		_traverse(ox, oy, hs, p, out)
		_traverse(ox + hs, oy, hs, p, out)
		_traverse(ox, oy + hs, hs, p, out)
		_traverse(ox + hs, oy + hs, hs, p, out)
	else:
		out["%d_%d_%d" % [ox, oy, s]] = {"o": Vector2i(ox, oy), "s": s}

## lodFlags (QuadTreeWorld::getLodFlags): różnice LOD mniej dokładnych sąsiadów (4 bity na kierunek N, E, S, W).
## Sąsiad: ten sam rozmiar albo jego przodek, który jest rysowany; aktywna siatka – pełna dokładność.
static func vertex_lod(s: int) -> int:
	return log2u(s)

func lod_flags(sel: Dictionary, key: String) -> int:
	var e: Dictionary = sel[key]
	var o: Vector2i = e.o
	var s: int = e.s
	var our := vertex_lod(s)
	var flags := 0
	var dirs := [Vector2i(0, s), Vector2i(s, 0), Vector2i(0, -s), Vector2i(-s, 0)]
	for d in 4:
		var n: Vector2i = o + dirs[d]
		var lod := 0
		var sz := s
		while sz <= _root_size:
			var ax := _bounds.x + floori(float(n.x - _bounds.x) / sz) * sz
			var ay := _bounds.y + floori(float(n.y - _bounds.y) / sz) * sz
			if sel.has("%d_%d_%d" % [ax, ay, sz]):
				lod = vertex_lod(sz)
				break
			sz *= 2
		if lod > our:
			flags |= (lod - our) << (4 * d)
	return flags | (our << 16)

# --- aktualizacja --------------------------------------------------------------------------------------------

## Punkt widzenia (Godot) i aktywna siatka; force – zbudowanie wszystkich brakujących kawałków od razu (ekran
## wczytywania), inaczej w budżecie czasu na klatkę.
func update_view(view_godot: Vector3, grid: Vector4i, force := false) -> void:
	if not available():
		return
	var p := MWCoords.godot_to_mw(view_godot)
	_view_mw = p
	var sel := select(p, grid)
	var want := {}
	for k in sel:
		var f := lod_flags(sel, k)
		want["%s_%d" % [k, f]] = {"o": sel[k].o, "s": sel[k].s, "flags": f}
	_want = want
	for k in _chunks.keys():
		if not want.has(k):
			(_chunks[k] as Node).queue_free()
			_chunks.erase(k)
	_queue = []
	for k in want:
		if not _chunks.has(k):
			_queue.append(k)
	# najpierw bliskie (mniejsze) kawałki
	_queue.sort_custom(func(a, b): return int(want[a].s) < int(want[b].s))
	# ObjectPaging::getChunk: obiekty kawałka zapamiętane dla (środek, rozmiar) – niezależnie od zszywania terenu
	_obj_queue = []
	if paging != null:
		if paging.batch_root == null:
			paging.batch_root = Node3D.new()
			paging.batch_root.name = "PagedObjects"
			add_child(paging.batch_root)
		for k in paging.chunk_keys():
			if not sel.has(k):
				paging.remove_chunk(k)
		for k in sel:
			if not paging.has_chunk(k):
				_obj_queue.append(k)
		_obj_queue.sort_custom(func(a, b): return int(sel[a].s) < int(sel[b].s))
	_sel = sel
	if force:
		_build_queue(INF, false)                       # teren od razu, obiekty w kolejnych klatkach
	stats.chunks = _chunks.size()

var last_frame_ms := 0.0                          # czas budowy w ostatniej klatce (profil wczytywania)

func _process(_d: float) -> void:
	var t0 := Time.get_ticks_usec()
	if not _queue.is_empty() or not _obj_queue.is_empty():
		_build_queue(build_budget_ms)
	elif paging != null:
		paging.flush()
	last_frame_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _build_queue(budget_ms: float, objects := true) -> void:
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty():
		var k: String = _queue.pop_front()
		if not _want.has(k) or _chunks.has(k):
			continue
		var e: Dictionary = _want[k]
		var tc := Time.get_ticks_usec()
		var n := build_chunk(e.o, e.s, e.flags)
		preload("res://scripts/mw/mw_load_prof.gd").add("distant.terrain_chunk", Time.get_ticks_usec() - tc)
		if n != null:
			add_child(n)
			_chunks[k] = n
			stats.built += 1
		if (Time.get_ticks_usec() - t0) / 1000.0 > budget_ms:
			break
	# obiekty po terenie (teren najpierw – bez dziur w krajobrazie)
	while objects and _queue.is_empty() and not _obj_queue.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 <= budget_ms:
		var ko: String = _obj_queue.front()
		if not _sel.has(ko) or paging.has_chunk(ko):
			_obj_queue.pop_front()
			continue
		# dane komórek i modele kawałka wczytywane z limitem czasu klatki (dokończenie w kolejnych klatkach)
		if not paging.prepare_step(_sel[ko].o, int(_sel[ko].s), t0 + int(budget_ms * 1000.0)):
			break
		_obj_queue.pop_front()
		var tc := Time.get_ticks_usec()
		paging.add_chunk(ko, _sel[ko].o, int(_sel[ko].s), _view_mw)
		preload("res://scripts/mw/mw_load_prof.gd").add("distant.object_chunk", Time.get_ticks_usec() - tc)
	if paging != null and objects and (_obj_queue.is_empty() or _queue.is_empty()):
		var tf := Time.get_ticks_usec()
		paging.flush()                                 # MultiMesh po zmianach (raz na klatkę)
		preload("res://scripts/mw/mw_load_prof.gd").add("distant.flush", Time.get_ticks_usec() - tf)
	stats.chunks = _chunks.size()

func pending() -> int:
	return _queue.size() + _obj_queue.size()

func object_keys() -> Array:
	return paging.chunk_keys() if paging != null else []

func chunk_keys() -> Array:
	return _chunks.keys()

func clear() -> void:
	for k in _chunks:
		(_chunks[k] as Node).queue_free()
	_chunks.clear()
	_queue.clear()
	_want.clear()
	if paging != null:
		paging.clear_batches()
	_obj_queue.clear()

# --- budowa kawałka -------------------------------------------------------------------------------------------

## Indeksy trójkątów (BufferCache::createIndexBuffer, wierzchołki „verts × kolumna + wiersz”, kolumna – x,
## wiersz – y) z odwróconą kolejnością (Godot: przednie ściany zgodnie z ruchem wskazówek zegara).
static func index_buffer(flags: int, verts: int) -> PackedInt32Array:
	var deltas := [(flags >> 0) & 0xf, (flags >> 4) & 0xf, (flags >> 8) & 0xf, (flags >> 12) & 0xf]
	var any: bool = deltas[0] != 0 or deltas[1] != 0 or deltas[2] != 0 or deltas[3] != 0
	var inc := 1
	var out := PackedInt32Array()
	var tri := func(a: int, b: int, c: int) -> void:
		out.append(a)
		out.append(c)
		out.append(b)
	var rs := 0
	var cs := 0
	var re := verts - 1
	var ce := verts - 1
	if any:
		cs += inc
		ce -= inc
		re -= inc
		rs += inc
	var row := rs
	while row < re:
		var col := cs
		while col < ce:
			if (row + col % 2) % 2 == 1:
				tri.call(verts * (col + inc) + row, verts * (col + inc) + row + inc, verts * col + row + inc)
				tri.call(verts * col + row, verts * (col + inc) + row, verts * col + row + inc)
			else:
				tri.call(verts * col + row, verts * (col + inc) + row + inc, verts * col + row + inc)
				tri.call(verts * col + row, verts * (col + inc) + row, verts * (col + inc) + row + inc)
			col += inc
		row += inc
	if not any:
		return out
	var inner := inc
	# południe
	row = 0
	var outer: int = 1 << deltas[SOUTH]
	var col := 0
	while col < verts - 1:
		var third := verts * (col + outer - inner) + row + inner if col + outer == verts - 1 else verts * (col + outer) + row + inner
		tri.call(verts * col + row, verts * (col + outer) + row, third)
		var i := 0
		while i < outer:
			if not (col + i == 0 or col + i == verts - 1 - inner):
				tri.call(verts * col + row, verts * (col + i + inner) + row + inner, verts * (col + i) + row + inner)
			i += inner
		col += outer
	# północ
	row = verts - 1
	outer = 1 << deltas[NORTH]
	col = 0
	while col < verts - 1:
		var third2 := verts * (col + inner) + row - inner if col == 0 else verts * col + row - inner
		tri.call(verts * (col + outer) + row, verts * col + row, third2)
		var i := 0
		while i < outer:
			if not (col + i == 0 or col + i == verts - 1 - inner):
				tri.call(verts * (col + i) + row - inner, verts * (col + i + inner) + row - inner, verts * (col + outer) + row)
			i += inner
		col += outer
	# zachód
	col = 0
	outer = 1 << deltas[WEST]
	row = 0
	while row < verts - 1:
		var third3 := verts * (col + inner) + row + outer - inner if row + outer == verts - 1 else verts * (col + inner) + row + outer
		tri.call(verts * col + row + outer, verts * col + row, third3)
		var i := 0
		while i < outer:
			if not (row + i == 0 or row + i == verts - 1 - inner):
				tri.call(verts * (col + inner) + row + i, verts * (col + inner) + row + i + inner, verts * col + row)
			i += inner
		row += outer
	# wschód
	col = verts - 1
	outer = 1 << deltas[EAST]
	row = 0
	while row < verts - 1:
		var third4 := verts * (col - inner) + row + inner if row == 0 else verts * (col - inner) + row
		tri.call(verts * col + row, verts * col + row + outer, third4)
		var i := 0
		while i < outer:
			if not (row + i == 0 or row + i == verts - 1 - inner):
				tri.call(verts * col + row + outer, verts * (col - inner) + row + i + inner, verts * (col - inner) + row + i)
			i += inner
		row += outer
	return out

## Kawałek (o – lewy dolny róg w komórkach, s – rozmiar w komórkach): siatka 65 × 65 z co s-tego wierzchołka
## danych, materiał terenu z wspólną paletą, woda (gdy teren schodzi pod poziom morza).
func build_chunk(o: Vector2i, s: int, flags: int) -> Node3D:
	var step := s                                       # (64 × s) / 64 wierzchołków danych na krok
	var sp := 128.0 * s / MWCoords.UNITS_PER_METER      # odstęp wierzchołków [m]
	var cells := []                                     # [cy][cx] – dane komórek kawałka (albo [])
	for cy in s:
		var r := []
		for cx in s:
			r.append(_cell(o.x + cx, o.y + cy))
		cells.append(r)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(N * N)
	norms.resize(N * N)
	cols.resize(N * N)
	uvs.resize(N * N)
	var below := false
	var dh := DEFAULT_HEIGHT / MWCoords.UNITS_PER_METER
	# Storage::fillVertexBuffers + sampleCellGrid: wierzchołek na granicy komórek z komórki na zachód/południe
	# (lokalnie 64), pierwszy rząd kawałka – z pierwszej komórki (lokalnie 0); brak terenu – wysokość domyślna;
	# normalne i kolory na krawędzi 64 z sąsiada (fixNormal, fixColour), w narożnikach – średnia (averageNormal)
	for col in N:                                       # kolumna = x
		var gx := col * step
		var cx := 0 if gx == 0 else (gx - 1) / 64
		var lx := gx - cx * 64
		for row in N:                                   # wiersz = y (północ MW)
			var gy := row * step
			var cy := 0 if gy == 0 else (gy - 1) / 64
			var ly := gy - cy * 64
			var c: Array = cells[cy][cx]
			var k := col * N + row
			var wx := o.x + cx
			var wy := o.y + cy
			var h := dh
			var nrm := Vector3.UP
			var colr := Color.WHITE
			if not c.is_empty():
				var q := ly * N + lx
				h = (c[0] as PackedFloat32Array)[q]
				nrm = _normal_at(c, lx, ly)
				var cb: PackedByteArray = c[2]
				colr = Color8(cb[3 * q], cb[3 * q + 1], cb[3 * q + 2])
			if lx == 64 or ly == 64:
				nrm = _fix_normal(wx, wy, lx, ly)
			if (lx == 0 or lx == 64) and (ly == 0 or ly == 64):
				var avg := _fix_normal(wx, wy, lx + 1, ly) + _fix_normal(wx, wy, lx - 1, ly) \
					+ _fix_normal(wx, wy, lx, ly + 1) + _fix_normal(wx, wy, lx, ly - 1)
				nrm = avg.normalized() if avg.length_squared() > 0.0001 else Vector3.UP
			if lx == 64 or ly == 64:
				var fc := _cell(wx + (1 if lx == 64 else 0), wy + (1 if ly == 64 else 0))
				if fc.is_empty():
					colr = Color.WHITE
				else:
					var q2 := (0 if ly == 64 else ly) * N + (0 if lx == 64 else lx)
					var fb: PackedByteArray = fc[2]
					colr = Color8(fb[3 * q2], fb[3 * q2 + 1], fb[3 * q2 + 2])
			verts[k] = Vector3(col * sp, h, -row * sp)
			norms[k] = nrm
			cols[k] = colr
			if h < water_level_m:
				below = true
			uvs[k] = Vector2(float(col) / (N - 1), float(row) / (N - 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index_buffer(flags, N)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if debug_color.a > 0.0:                             # diagnostyka (--distant=mask): jednolity kolor bez cieniowania
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = debug_color
		dm.disable_fog = true
		mesh.surface_set_material(0, dm)
	else:
		mesh.surface_set_material(0, _material(cells, s))
	var root := Node3D.new()
	root.name = "Distant_%d_%d_%d" % [o.x, o.y, s]
	root.position = MWCoords.mw_to_godot(Vector3(o.x * MWCoords.CELL_SIZE, o.y * MWCoords.CELL_SIZE, 0.0))
	root.set_meta("mw_distant", Vector3i(o.x, o.y, s))
	root.set_meta("mw_lod_flags", flags)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if water_enabled and below:
		var size := s * MWCoords.CELL_SIZE / MWCoords.UNITS_PER_METER
		var w := MWEnvironment.water_plane(size, water_level_m)
		w.position = Vector3(size / 2.0, w.position.y, -size / 2.0)
		root.add_child(w)
	return root

func _normal_at(c: Array, lx: int, ly: int) -> Vector3:
	var nb: PackedByteArray = c[1]
	var q := ly * N + lx
	var nv := Vector3(nb.decode_s8(3 * q), nb.decode_s8(3 * q + 1), nb.decode_s8(3 * q + 2))
	return nv.normalized() if nv.length_squared() > 0.0 else Vector3.UP

## Storage::fixNormal: normalna wierzchołka (lx, ly) liczonego od komórki (wx, wy) z przejściem do sąsiedniej
## komórki poza zakresem 0–63; komórka bez terenu – w górę.
func _fix_normal(wx: int, wy: int, lx: int, ly: int) -> Vector3:
	while lx >= 64:
		wx += 1
		lx -= 64
	while ly >= 64:
		wy += 1
		ly -= 64
	while lx < 0:
		wx -= 1
		lx += 64
	while ly < 0:
		wy -= 1
		ly += 64
	var c := _cell(wx, wy)
	return Vector3.UP if c.is_empty() else _normal_at(c, lx, ly)

## Materiał terenu kawałka: indeksy wspólnej palety w siatce 16·s × 16·s kafli (R8; paleta ponad 255 – R16F).
func _material(cells: Array, s: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/mw/mw_fog_effect.gd").terrain_shader(preload("res://scripts/mw/mw_lit.gd").terrain_base(SHADER))
	var t := 16 * s
	var lay := layers()
	var img: Image
	if _palette_size <= 255:
		var data := PackedByteArray()
		data.resize(t * t)
		for cy in s:
			for cx in s:
				var c: Array = cells[cy][cx]
				if c.is_empty():
					continue
				var tex: PackedByteArray = c[3]
				for ty in 16:
					var base := (cy * 16 + ty) * t + cx * 16
					for tx in 16:
						data[base + tx] = tex.decode_u16(2 * (ty * 16 + tx))
		img = Image.create_from_data(t, t, false, Image.FORMAT_R8, data)
		m.set_shader_parameter("index_scale", 255.0)
	else:
		img = Image.create(t, t, false, Image.FORMAT_RH)
		for cy in s:
			for cx in s:
				var c: Array = cells[cy][cx]
				if c.is_empty():
					continue
				var tex: PackedByteArray = c[3]
				for ty in 16:
					for tx in 16:
						img.set_pixel(cx * 16 + tx, cy * 16 + ty, Color(float(tex.decode_u16(2 * (ty * 16 + tx))), 0, 0))
		m.set_shader_parameter("index_scale", 1.0)
	m.set_shader_parameter("index_map", ImageTexture.create_from_image(img))
	m.set_shader_parameter("tiles", float(t))
	m.set_shader_parameter("uv_repeat", float(t))
	m.set_shader_parameter("layers", lay)
	m.set_shader_parameter("layer_count", float(_palette_size))
	return m

## Wspólna tablica tekstur warstw (paleta z land.json, jak MWTerrain: 256 × 256, mipmapy).
func layers() -> Texture2DArray:
	if _layers != null:
		return _layers
	var pal: Array = header.get("palette", [""])
	if pal.is_empty():
		pal = [""]
	var imgs: Array[Image] = []
	for p in pal:
		var img: Image = null
		if not String(p).is_empty():
			var path := MWModelCache.resolve_root(data_root, p).path_join(p)
			if FileAccess.file_exists(path):
				img = Image.load_from_file(path)
		if img == null:
			img = Image.create(MWTerrain.LAYER_SIZE, MWTerrain.LAYER_SIZE, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.5, 0.5, 0.45))
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() != MWTerrain.LAYER_SIZE or img.get_height() != MWTerrain.LAYER_SIZE:
			img.resize(MWTerrain.LAYER_SIZE, MWTerrain.LAYER_SIZE, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		imgs.append(img)
	_layers = Texture2DArray.new()
	_layers.create_from_images(imgs)
	_palette_size = imgs.size()
	return _layers
