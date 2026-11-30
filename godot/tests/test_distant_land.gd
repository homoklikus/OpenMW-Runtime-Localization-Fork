extends SceneTree
## Etap 10 (roadmapa 2.5): daleki teren jak Terrain::QuadTreeWorld OpenMW 0.51 – wybór kawałków (DefaultLodCallback,
## aktywna siatka, odległość widzenia), zszywanie krawędzi (BufferCache::createIndexBuffer, lodFlags), próbkowanie
## wierzchołków co 2^lod, indeksy wspólnej palety, woda nad terenem poniżej morza. Dane – syntetyczny plik
## world/distant (17 × 17 komórek z dziurą) zapisany przez test.
## godot --headless --path godot -s res://tests/test_distant_land.gd -- --out=/tmp/katalog

const N := 65
const DL := preload("res://scripts/mw/mw_distant_land.gd")
var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return def

## Wysokość syntetyczna [m] w wierzchołku danych (globalnie, 64 na komórkę).
static func hgt(vx: int, vy: int) -> float:
	return 20.0 * sin(vx * 0.013) + 15.0 * cos(vy * 0.017) + 0.01 * vx

static func has_cell(x: int, y: int) -> bool:
	return not (x == 5 and y == -3) and not (x == -6 and y == 6)       # dwie dziury bez terenu

func _write_pack(root: String) -> void:
	DirAccess.make_dir_recursive_absolute(root.path_join("world/distant"))
	var cells := {}
	var hmin := {}
	var hmax := {}
	var f := FileAccess.open(root.path_join("world/distant/land.bin"), FileAccess.WRITE)
	var i := 0
	for y in range(-8, 9):
		for x in range(-8, 9):
			if not has_cell(x, y):
				continue
			var h := PackedFloat32Array()
			h.resize(N * N)
			var mn := INF
			var mx := -INF
			for ly in N:
				for lx in N:
					var v := hgt(x * 64 + lx, y * 64 + ly)
					h[ly * N + lx] = v
					mn = minf(mn, v)
					mx = maxf(mx, v)
			f.store_buffer(h.to_byte_array())
			var nrm := PackedByteArray()
			nrm.resize(N * N * 3)
			var col := PackedByteArray()
			col.resize(N * N * 3)
			var sp := 128.0 / MWCoords.UNITS_PER_METER
			for ly in N:
				for lx in N:
					var k := ly * N + lx
					var gx := x * 64 + lx
					var gy := y * 64 + ly
					# normalna z różnic wysokości (Godot: x, y w górę, z = −północ)
					var nv := Vector3(hgt(gx - 1, gy) - hgt(gx + 1, gy), 2.0 * sp, -(hgt(gx, gy - 1) - hgt(gx, gy + 1))).normalized()
					nrm.encode_s8(3 * k, int(nv.x * 127))
					nrm.encode_s8(3 * k + 1, int(nv.y * 127))
					nrm.encode_s8(3 * k + 2, int(nv.z * 127))
					var even := posmod(x + y, 2) == 0
					col[3 * k] = 255 if even else 170
					col[3 * k + 1] = 170 if even else 255
					col[3 * k + 2] = 200
			f.store_buffer(nrm)
			f.store_buffer(col)
			var tex := PackedByteArray()
			tex.resize(512)
			for k in 256:
				tex.encode_u16(2 * k, posmod(x + y, 3) + (1 if k == 0 else 0))
			f.store_buffer(tex)
			cells["%d_%d" % [x, y]] = i
			hmin["%d_%d" % [x, y]] = mn
			hmax["%d_%d" % [x, y]] = mx
			i += 1
	f.close()
	var hdr := {"format": "mwgodot-distant", "version": 1, "verts": N, "block_bytes": N * N * 10 + 512,
		"layout": {"heights_f32": 0, "normals_i8": N * N * 4, "colors_u8": N * N * 7, "textures_u16": N * N * 10},
		"bounds": [-8, -8, 8, 8], "palette": ["", "", "", ""], "cells": cells, "height_min": hmin, "height_max": hmax}
	var fh := FileAccess.open(root.path_join("world/distant/land.json"), FileAccess.WRITE)
	fh.store_string(JSON.stringify(hdr))
	fh.close()

## Pole (rzut na XZ, ze znakiem) trójkątów indeksów – suma = (verts−1)² przy pokryciu bez dziur i nakładek.
static func index_area(idx: PackedInt32Array, verts: int) -> Vector2:
	var tot := 0.0
	var wrong := 0
	for t in idx.size() / 3:
		var p := []
		for e in 3:
			var v := idx[3 * t + e]
			p.append(Vector2(v / verts, -(v % verts)))      # (kolumna = x, wiersz = y → −Z Godota)
		var a := ((p[1] - p[0]) as Vector2).cross(p[2] - p[0]) * 0.5
		# orientacja jak MWTerrain (teren komórek): w układzie (x, z) pole dodatnie
		if a < 0.0:
			wrong += 1
		tot += absf(a)
	return Vector2(tot, wrong)

func _run() -> void:
	var out := _arg("out", "/tmp/mwg_distant_test")
	_write_pack(out)
	var dl := DL.new()
	root.add_child(dl)
	check(dl.setup(out), "wczytanie world/distant")
	check(dl.land_count(-8, -8, 17) == 17 * 17 - 2, "sumy prefiksowe: komórki z terenem (%d)" % dl.land_count(-8, -8, 17))
	check(dl.land_count(5, -3, 1) == 0 and dl.land_count(4, -3, 2) == 3, "dziury bez terenu")
	# --- wybór kawałków ---
	dl.view_distance = 6.0 * MWCoords.CELL_SIZE
	var p := Vector3(0.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 0.0)
	var grid := Vector4i(-1, -1, 2, 2)                     # komórka (0,0) ± 1
	var sel := dl.select(p, grid)
	var cover := {}
	var bad_lod := 0
	for k in sel:
		var e: Dictionary = sel[k]
		var s: int = e.s
		for j in s:
			for i in s:
				var c := Vector2i(e.o.x + i, e.o.y + j)
				if has_cell(c.x, c.y) and c.x >= -8 and c.y >= -8 and c.x <= 8 and c.y <= 8:
					cover[c] = int(cover.get(c, 0)) + 1
		var dist := dl.node_distance(e.o.x, e.o.y, s, p)
		if s > 1 and DL.log2u(s / DL.MIN_SIZE) > DL.log2u(dist / (MWCoords.CELL_SIZE * DL.MIN_SIZE)):
			bad_lod += 1
	var in_grid := 0
	var twice := 0
	for c in cover:
		if c.x >= grid.x and c.y >= grid.y and c.x < grid.z and c.y < grid.w:
			in_grid += 1
		if int(cover[c]) > 1:
			twice += 1
	check(in_grid == 0, "żaden kawałek nie zachodzi na aktywną siatkę")
	check(twice == 0, "komórki pokryte co najwyżej raz")
	var missing := 0
	for y in range(-8, 9):
		for x in range(-8, 9):
			if not has_cell(x, y) or (x >= grid.x and y >= grid.y and x < grid.z and y < grid.w):
				continue
			var d := Vector2(maxf(maxf(x * MWCoords.CELL_SIZE - p.x, 0.0), p.x - (x + 1) * MWCoords.CELL_SIZE),
				maxf(maxf(y * MWCoords.CELL_SIZE - p.y, 0.0), p.y - (y + 1) * MWCoords.CELL_SIZE)).length()
			if d < dl.view_distance * 0.5 and not cover.has(Vector2i(x, y)):
				missing += 1
	check(missing == 0, "bliższe komórki poza siatką pokryte (%d brakuje)" % missing)
	check(bad_lod == 0, "rozmiar kawałka zgodny z DefaultLodCallback")
	var sizes := {}
	var ring_ok := true
	for k in sel:
		var e: Dictionary = sel[k]
		sizes[int(e.s)] = true
		if dl._intersects_grid(e.o.x, e.o.y, int(e.s), 1) and int(e.s) != 1:
			ring_ok = false
	check(sizes.has(1) and sizes.size() >= 2, "kawałki różnych rozmiarów (%s)" % str(sizes.keys()))
	check(ring_ok, "przy aktywnej siatce tylko kawałki jednej komórki (pełna dokładność)")
	dl.view_distance = 2.0 * MWCoords.CELL_SIZE
	var near := dl.select(p, grid)
	check(near.size() < sel.size(), "mniejsza odległość widzenia – mniej kawałków (%d < %d)" % [near.size(), sel.size()])
	dl.view_distance = 6.0 * MWCoords.CELL_SIZE
	# --- zszywanie ---
	var stitched := 0
	for k in sel:
		var f := dl.lod_flags(sel, k)
		if f & 0xffff != 0:
			stitched += 1
		var e: Dictionary = sel[k]
		check(f >> 16 == DL.vertex_lod(int(e.s)), "lodFlags: własny LOD w bitach 16+")
	check(stitched > 0, "kawałki z mniej dokładnymi sąsiadami mają lodFlags (%d)" % stitched)
	for flags in [0, 0x1, 0x10, 0x100, 0x1000, 0x2121, 0x3333]:
		var ar := index_area(DL.index_buffer(flags, N), N)
		check(is_equal_approx(ar.x, float((N - 1) * (N - 1))) and ar.y == 0.0,
			"indeksy 0x%x: pokrycie bez dziur, jedna orientacja (%s)" % [flags, str(ar)])
	# krawędź południowa zszyta o 1 poziom: na wierszu 0 tylko co drugi wierzchołek
	var odd := 0
	var sidx := DL.index_buffer(0x100, N)
	for v in sidx:
		if v % N == 0 and (v / N) % 2 == 1:
			odd += 1
	check(odd == 0, "zszycie z południem: krawędź bez nieparzystych wierzchołków")
	# --- budowa kawałka ---
	var ch := dl.build_chunk(Vector2i(2, -6), 4, DL.vertex_lod(4) << 16)
	var mi := ch.get_node("Mesh") as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	check(vs.size() == N * N, "kawałek: 65 × 65 wierzchołków")
	var err := 0.0
	for col in [0, 7, 33, 64]:
		for row in [0, 12, 40]:
			var want := hgt(2 * 64 + col * 4, -6 * 64 + row * 4)
			err = maxf(err, absf(vs[col * N + row].y - want))
	check(err < 0.001, "wysokości z co 4. wierzchołka danych (błąd %.4f)" % err)
	var last := vs[64 * N + 64]
	check(is_equal_approx(last.x, 4 * 64 * 128.0 / MWCoords.UNITS_PER_METER) and is_equal_approx(last.z, -4 * 64 * 128.0 / MWCoords.UNITS_PER_METER),
		"róg kawałka w odległości 4 komórek")
	var orig := MWCoords.mw_to_godot(Vector3(2 * MWCoords.CELL_SIZE, -6 * MWCoords.CELL_SIZE, 0))
	check(ch.position.is_equal_approx(orig), "położenie kawałka – lewy dolny róg")
	var mat := mi.mesh.surface_get_material(0) as ShaderMaterial
	var im: Image = (mat.get_shader_parameter("index_map") as Texture2D).get_image()
	check(im.get_width() == 64, "indeksy palety: 16 kafli na komórkę")
	check(int(round(im.get_pixel(0, 0).r * 255.0)) == posmod(2 - 6, 3) + 1 and int(round(im.get_pixel(1, 0).r * 255.0)) == posmod(2 - 6, 3),
		"indeksy wspólnej palety z komórek")
	check(int(round(im.get_pixel(16, 16).r * 255.0)) == posmod(3 - 5, 3) + 1, "kafel komórki (3,−5)")
	check(is_equal_approx(float(mat.get_shader_parameter("tiles")), 64.0), "kafli na kawałek = 16 × rozmiar")
	ch.free()
	# woda: kawałek z terenem poniżej poziomu morza
	var has_low := false
	var wl := dl.water_level_m
	dl.water_level_m = 1000.0
	var cw := dl.build_chunk(Vector2i(-8, -8), 1, 0)
	for c in cw.get_children():
		if c.has_meta("mw_water"):
			has_low = true
	cw.free()
	dl.water_level_m = -1000.0
	var cd := dl.build_chunk(Vector2i(-8, -8), 1, 0)
	var dry := true
	for c in cd.get_children():
		if c.has_meta("mw_water"):
			dry = false
	cd.free()
	dl.water_level_m = wl
	check(has_low and dry, "woda tylko nad kawałkami z terenem poniżej poziomu morza")
	# brak komórki: krawędź wspólna z sąsiadem, wnętrze – domyślna wysokość
	var hole := dl.build_chunk(Vector2i(4, -4), 2, 1 << 16)      # zawiera dziurę (5,−3)
	var hv: PackedVector3Array = (hole.get_node("Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var mid := hv[48 * N + 48]                                    # środek dziury
	check(is_equal_approx(mid.y, DL.DEFAULT_HEIGHT / MWCoords.UNITS_PER_METER), "dziura: domyślna wysokość terenu")
	# granica komórek (4,−3)|(5,−3): wierzchołek z komórki na zachód (4,−3), lokalnie 64 (sampleCellGrid)
	check(absf(hv[32 * N + 48].y - hgt(4 * 64 + 64, -4 * 64 + 96)) < 0.001, "granica dziury: wierzchołek z komórki na zachód")
	check(is_equal_approx(hv[64 * N + 64].y, DL.DEFAULT_HEIGHT / MWCoords.UNITS_PER_METER), "róg w dziurze: wysokość domyślna (z komórki bez terenu)")
	hole.free()
	# --- aktualizacja i budowa w budżecie ---
	dl.update_view(MWCoords.mw_to_godot(p), grid, true)
	check(dl.pending() == 0 and dl.chunk_keys().size() == sel.size(), "wymuszona aktualizacja – wszystkie kawałki (%d)" % dl.chunk_keys().size())
	var before: Array = dl.chunk_keys()
	var p2 := Vector3(3.5 * MWCoords.CELL_SIZE, 0.5 * MWCoords.CELL_SIZE, 0.0)
	dl.update_view(MWCoords.mw_to_godot(p2), Vector4i(2, -1, 5, 2), false)
	check(dl.pending() > 0, "zmiana siatki – kawałki w kolejce")
	for i in 400:
		await process_frame
		if dl.pending() == 0:
			break
	check(dl.pending() == 0, "kolejka zbudowana w kolejnych klatkach")
	var after: Array = dl.chunk_keys()
	var kept := 0
	for k in after:
		if k in before:
			kept += 1
	check(kept > 0 and after != before, "kawałki bez zmian zachowane, reszta wymieniona (%d zachowanych)" % kept)
	# dane konwertera (--data): world/distant z distant.py = złożenie w pamięci z world/terrain (dane starsze)
	var data := _arg("data")
	if not data.is_empty() and FileAccess.file_exists(data.path_join("world/distant/land.json")):
		var conv := DL.new()
		check(conv.setup(data), "world/distant z konwertera")
		var tmp := out.path_join("old_data")
		DirAccess.make_dir_recursive_absolute(tmp.path_join("world/terrain"))
		for f in DirAccess.get_files_at(data.path_join("world/terrain")):
			DirAccess.copy_absolute(data.path_join("world/terrain").path_join(f), tmp.path_join("world/terrain").path_join(f))
		var old := DL.new()
		check(old.setup(tmp) and bool(old.header.get("from_terrain_json", false)), "dane bez world/distant: bloki z world/terrain")
		var same: bool = old.header.cells.size() == conv.header.cells.size() and old.header.palette == conv.header.palette
		for k in conv.header.cells:
			var a: Array = conv._cell(int(k.split("_")[0]), int(k.split("_")[1]))
			var b: Array = old._cell(int(k.split("_")[0]), int(k.split("_")[1]))
			if b.is_empty() or a[0] != b[0] or a[1] != b[1] or a[2] != b[2] or a[3] != b[3]:
				same = false
		check(same, "te same bloki, paleta i komórki co konwerter")
		conv.free()
		old.free()
	print("RESULT ", JSON.stringify({"test": "distant_land", "checks": checks, "failures": failures,
		"report": {"chunks": sel.size(), "visited": dl.stats.visited, "sizes": sizes.keys()}}))
	quit(1 if not failures.is_empty() else 0)
