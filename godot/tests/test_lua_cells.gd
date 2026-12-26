extends SceneTree
## Etap 11B, blok C: komórki zewnętrzne spoza danych i scripts/omw/cellhandlers.lua.
##  * onNewExterior (WorldModel::getOrCreateExterior → LuaManager::exteriorCreated): każda komórka siatki
##    (promień 1) bez rekordu CELL w ESM – raz na sesję, z obiektem komórki (gridX/Y, worldSpaceId sys::default);
##  * types.LevelledCreature: record/records, chanceNone 0–1, calculateFromAllLevels, creatures, getRandomId
##    (getLevelledItem: szansa „brak”, poziom, lista zagnieżdżona, nieistniejący rekord → "");
##  * cellhandlers.lua: ryby z h2o_all_lev-2 (world.createObject + teleport do utworzonej komórki), pod wodą;
##  * wczytanie gry: nowy WorldModel – komórki tworzone od nowa (onNewExterior ponownie), ryby z zapisu zostają.
## godot --path godot -s res://tests/test_lua_cells.gd -- --data=<cells_out> --project=… --saves=… --pos=2300,2400,900
##     --lua-builtin=1 --lua-data=<godot>/tests/data/lua_cells --lua-scripts=<…>/mwgcells.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
var logbuf := PackedStringArray()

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
		logbuf.append_array(lh.take_log())

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func GS(code: String):
	return lh.runtime.run_global_snippet(code)

func _logged(tag: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find(tag + " ")
		if i >= 0:
			out.append(l.substr(i + tag.length() + 1).strip_edges())
	return out

func _lua_errors() -> Array:
	var out := []
	for l in logbuf:
		if l.contains("Lua error") or l.contains("[E]"):
			out.append(l)
	return out

const EXPECTED := ["-1,-1", "-1,0", "-1,1", "0,-1", "1,-1"]   # siatka 3×3 wokół (0,0) minus komórki Synthville

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(40)
	check(lh.builtin_scripts.has("scripts/omw/cellhandlers.lua"), "cellhandlers.lua włączony")
	# --- onNewExterior
	var news := _logged("MWGNEWEXT")
	var grids := news.map(func(l): var p: PackedStringArray = String(l).split(" "); return "%s,%s" % [p[1], p[2]])
	grids.sort()
	check(grids == EXPECTED, "onNewExterior dla komórek spoza danych: %s" % [grids])
	check(news.all(func(l): return String(l).ends_with("true sys::default true") and String(l).begins_with("Esm3ExteriorCell:")),
		"obiekt komórki: isExterior, worldSpaceId, hasWater (%s)" % [news.slice(0, 2)])
	for g in EXPECTED:
		var p: PackedStringArray = g.split(",")
		check(main.loaded.has("ext:%s,%s" % [p[0], p[1]]), "utworzona komórka wczytana: " + g)
	check(int(main.mechanic_runs.get("cell_handlers:lua", 0)) == EXPECTED.size() and not main.mechanic_runs.has("cell_handlers:gdscript"),
		"mechanika cell_handlers: Lua, raz na komórkę (%s)" % [main.mechanic_runs.get("cell_handlers:lua", 0)])
	# --- types.LevelledCreature
	check(GS("local T=require('openmw.types'); local r=T.LevelledCreature.record('H2O_All_Lev-2'); return r.id .. '|' .. r.chanceNone .. '|' .. tostring(r.calculateFromAllLevels) .. '|' .. #r.creatures .. '|' .. r.creatures[1].id .. '|' .. r.creatures[1].level") \
		== "h2o_all_lev-2|0|false|1|synth_creature|1", "LevelledCreature.record: pola")
	check(GS("local T=require('openmw.types'); return tostring(T.LevelledCreature.record('mwg_lev_nested')) .. '|' .. tostring(T.LevelledCreature.record('mwg_lev_nested').creatures[2])") \
		== 'ESM3_CreatureLevelledList["mwg_lev_nested"]|ESM3_LevelledListItem["synth_creature", 5]', "tostring rekordu i pozycji")
	check(GS("local T=require('openmw.types'); local r=T.LevelledCreature.record('mwg_lev_nested'); return tostring(r.calculateFromAllLevels)") == "true", "calculateFromAllLevels (AllLevels)")
	check(GS("local T=require('openmw.types'); return T.LevelledCreature.record('mwg_lev_none').chanceNone") == 1.0, "chanceNone 0–1")
	check(GS("local T=require('openmw.types'); return T.LevelledCreature.record('nope') == nil") == true, "record nieistniejącej listy → nil")
	var n_recs = GS("local T=require('openmw.types'); local n=0; for _, r in ipairs(T.LevelledCreature.records) do n = n + 1 end; return #T.LevelledCreature.records .. '|' .. n .. '|' .. tostring(T.LevelledCreature.records['mwg_lev_high'] ~= nil)")
	check(str(n_recs).ends_with("|true") and str(n_recs).get_slice("|", 0) == str(n_recs).get_slice("|", 1) and int(str(n_recs).get_slice("|", 0)) >= 5,
		"records: #, ipairs, [id] (%s)" % [n_recs])
	check(GS("local T=require('openmw.types'); local r=T.LevelledCreature.record('mwg_lev_nested'); local s={}; for i=1,40 do s[r:getRandomId(10)]=true end; return tostring(s['synth_creature']) .. '|' .. tostring(s[''])") \
		== "true|nil", "getRandomId: lista zagnieżdżona rozwijana, AllLevels")
	check(GS("local T=require('openmw.types'); return T.LevelledCreature.record('h2o_all_lev-2'):getRandomId(0) == nil") == true, "getRandomId: poziom poniżej listy → nil (0.52)")
	check(GS("local T=require('openmw.types'); local r=T.LevelledCreature.record('mwg_lev_none'); for i=1,20 do if r:getRandomId(10) ~= nil then return false end end; return true") == true,
		"getRandomId: chanceNone 100 → nil")
	check(GS("local T=require('openmw.types'); local r=T.LevelledCreature.record('mwg_lev_high'); for i=1,20 do if r:getRandomId(5) ~= nil then return false end end; return true") == true,
		"getRandomId: nieistniejący rekord na najwyższym poziomie → nil")
	check(GS("local T=require('openmw.types'); return T.LevelledCreature.record('mwg_lev_high'):getRandomId(2)") == "synth_creature", "getRandomId: najwyższy poziom ≤ poziomu")
	var gerr = GS("local T=require('openmw.types'); return T.LevelledCreature.record('mwg_lev_high').getRandomId(nil, 2)")
	check(gerr is Dictionary and String(gerr.get("__error", "")).contains("ESM3_CreatureLevelledList expected"), "getRandomId(nil) – błąd (%s)" % [gerr])

	check(GS("local T=require('openmw.types'); local w=require('openmw.world'); return T.LevelledCreature.objectIsInstance(w.players[1])") == false, "objectIsInstance(gracz) = false")
	# --- core.Cell.pathGrid, core.land, getBoundingBox, getFormId, displayName (blok C)
	var pgs = G("local w=require('openmw.world'); local c=w.getExteriorCell(0, 0); local g=c.pathGrid; local pts=g:getPoints(); local n=0; for _, p in ipairs(pts) do n = n + #p.connections end; return #pts .. '|' .. n .. '|' .. string.format('%.0f,%.0f,%.0f', pts[1].relativePosition.x, pts[1].relativePosition.y, pts[1].relativePosition.z) .. '|' .. tostring(pts[1].autoGenerated) .. '|' .. tostring(w.getExteriorCell(-1, 0).pathGrid) .. '|' .. tostring(g)")
	var pgd: Dictionary = main.db.get_cell("ext:0,0").get("pathgrid", {})
	var p0: Array = (pgd.get("points", [[0, 0, 0]]) as Array)[0]
	check(pgs == "%d|%d|%d,%d,%d|false|nil|ESM3_PathGrid[\"Esm3ExteriorCell:0:0\"]" % [(pgd.points as Array).size(), 2 * (pgd.edges as Array).size(), p0[0], p0[1], p0[2]],
		"Cell.pathGrid:getPoints – punkty, połączenia w obie strony, położenie względne (%s)" % [pgs])
	var h = G("local c=require('openmw.core'); local w=require('openmw.world'); return c.land.getHeightAt(require('openmw.util').vector3(2300, 2400, 0), w.getExteriorCell(0, 0))")
	var hz := MWTerrain.height_at(main.db.get_terrain(main.db.get_cell("ext:0,0").terrain), MWCoords.mw_to_godot(Vector3(2300, 2400, 0)) - Vector3(0, 0, 0)) * MWCoords.UNITS_PER_METER
	check(h is float and absf(float(h) - hz) < 0.5, "core.land.getHeightAt – teren komórki (%s ≈ %s)" % [h, hz])
	check(G("local c=require('openmw.core'); local w=require('openmw.world'); return c.land.getHeightAt(require('openmw.util').vector3(-4000, 4000, 0), w.getExteriorCell(-1, 0))") == -2048.0,
		"core.land.getHeightAt – komórka bez LAND: −2048")
	var tx = G("local c=require('openmw.core'); local w=require('openmw.world'); local t, p = c.land.getTextureAt(require('openmw.util').vector3(1000, 200, 0), w.getExteriorCell(0, 0)); return tostring(t) .. '|' .. tostring(p)")
	check(String(tx).begins_with("tx_synth_") and String(tx).ends_with("|mwg_synthtown.esm"), "core.land.getTextureAt – LTEX i plugin (%s)" % [tx])
	var ie = G("local c=require('openmw.core'); return c.land.getHeightAt(require('openmw.util').vector3(0, 0, 0), 'Synthville, Test House')")
	check(ie is Dictionary and String(ie.get("__error", "")).contains("Cell cannot be interior"), "core.land: komórka wnętrza – błąd")
	var bb = G("local w=require('openmw.world'); local T=require('openmw.types'); for _, a in ipairs(w.activeActors) do if T.NPC.objectIsInstance(a) and a ~= w.players[1] then local b=a:getBoundingBox(); return string.format('%.0f|%.0f', b.halfSize.z * 2, (b.center - a.position):length()) end end")
	check(bb is String and float(String(bb).get_slice("|", 0)) > 50.0 and float(String(bb).get_slice("|", 1)) < 150.0, "GameObject:getBoundingBox NPC (wysokość|odległość środka: %s)" % [bb])
	check(String(G("return require('openmw.core').getFormId('mwg_actors.esp', 16)")).begins_with("FormId:0x"), "core.getFormId")
	check(G("return require('openmw.world').getExteriorCell(0, 0).displayName") == String(G("return require('openmw.world').getExteriorCell(0, 0).name")), "Cell.displayName")
	# --- cellhandlers.lua: ryby w utworzonych komórkach. Ławica jest rozstawiana do 100 j. wokół punktu pod wodą,
	# więc część ryb może startować nad wodą i opada (grawitacja) – stan po 3 s czasu symulacji, niezależnie od FPS
	# Ławica tuż pod powierzchnią (wymuszona, bo losowanie trafia w nią rzadko): w zasięgu przetwarzania aktorów opada
	# pod wodę, poza nim stoi tam, gdzie ją rozstawiono (Actors::update – setActorActive(false), bez fizyki)
	for c in [["-1, 0", "-2500, 2400"], ["1, -1", "12192, -4192"]]:
		GS("local w=require('openmw.world'); local u=require('openmw.util'); for i=1,6 do local v=u.vector3(i*150, 0, 60); w.createObject('synth_creature'):teleport(w.getExteriorCell(%s), u.vector3(%s, 0)+v) end" % c)
	for i in 180:
		await physics_frame
	var prange: float = main.ai.processing_range()
	var fish := []
	var bad := []
	for sid in lh.loose.keys():
		if String(lh.loose[sid].get("base", "")) != "synth_creature":
			continue
		fish.append(sid)
	var cells_info = GS("local w=require('openmw.world'); local out={}; for _, a in ipairs(w.activeActors) do if a.recordId == 'synth_creature' and a.cell and a.cell.gridX ~= nil then out[#out+1] = a.cell.gridX .. ',' .. a.cell.gridY .. ',' .. string.format('%.0f', a.position.z) end end; return table.concat(out, ';')")
	var placed := String(cells_info).split(";", false) as Array
	var fish_created := placed.filter(func(s): var p: PackedStringArray = String(s).split(","); return EXPECTED.has(p[0] + "," + p[1]))
	print("FISH ", fish.size(), " ", placed)
	check(fish.size() > 0, "cellhandlers: ryby utworzone (world.createObject) – %d" % fish.size())
	check(fish_created.size() == fish.size(), "ryby tylko w komórkach utworzonych w grze (%d/%d)" % [fish_created.size(), fish.size()])
	var ppos := MWCoords.godot_to_mw(main.player.global_position)
	var z_in := []
	var z_out := []
	lh._rebuild_nodes()
	for sid in lh._nodes:
		var fn = lh._nodes[sid]
		if is_instance_valid(fn) and fn is CharacterBody3D and String(sid).begins_with("dyn#") and lh._base_of(sid) == "synth_creature":
			var fp := MWCoords.godot_to_mw(fn.global_position)
			(z_in if fp.distance_to(ppos) <= prange else z_out).append(snappedf(fp.z, 1.0))
	check(z_in.size() >= 6 and z_in.all(func(z): return z <= 0.0), "ryby w zasięgu przetwarzania pod poziomem wody (z ≤ 0): %s" % [z_in])
	check(z_out.count(60.0) >= 6 and z_out.all(func(z): return z <= 100.0), "ryby poza zasięgiem bez fizyki, w miejscu rozstawienia: %s" % [z_out])
	# dno komórki bez LAND: płaski teren ESM::Land::DEFAULT_HEIGHT (−2048) z kolizją – nic nie spada w nieskończoność
	check(fish_created.all(func(s): return float(String(s).split(",")[2]) >= -2048.0 - 60.0), "ryby nad dnem −2048 (teren domyślny)")
	var cn: Node = main.loaded.get("ext:-1,0")
	check(cn != null and cn.find_child("Terrain_-1_0", true, false) != null, "teren domyślny w utworzonej komórce")
	var per_cell := {}
	for s in fish_created:
		var p: PackedStringArray = String(s).split(",")
		per_cell[p[0] + "," + p[1]] = int(per_cell.get(p[0] + "," + p[1], 0)) + 1
	for k in ["-1,0", "1,-1"]:
		per_cell[k] = int(per_cell.get(k, 0)) - 6             # wymuszona ławica
	check(per_cell.values().all(func(v): return v >= 0 and v <= 10), "do 10 ryb na komórkę (%s)" % [per_cell])
	# --- ponowne wejście w siatkę w tej sesji: bez ponownego onNewExterior
	var before := _logged("MWGNEWEXT").size()
	GS("local w=require('openmw.world'); local u=require('openmw.util'); w.players[1]:teleport(w.getExteriorCell(1, 1), u.vector3(2300 + 8192, 2400 + 8192, 900))")
	await _frames(30)
	check(main.loaded.has("ext:2,2"), "teleport z Lua do (1,1): siatka przesunięta")
	GS("local w=require('openmw.world'); local u=require('openmw.util'); w.players[1]:teleport(w.getExteriorCell(0, 0), u.vector3(2300, 2400, 900))")
	await _frames(30)
	var after_news := _logged("MWGNEWEXT").slice(before)
	var new_far := after_news.map(func(l): var p: PackedStringArray = String(l).split(" "); return p[1] + "," + p[2])
	new_far.sort()
	check(new_far == ["0,2", "1,2", "2,0", "2,1", "2,2"], "nowe komórki przy (1,1): %s" % [new_far])
	var again := after_news.filter(func(l): var p: PackedStringArray = String(l).split(" "); return EXPECTED.has(p[1] + "," + p[2]))
	check(again.is_empty(), "onNewExterior raz na sesję dla komórki (%s)" % [again])
	# --- zapis i wczytanie: ryby z zapisu zostają, nowy WorldModel – onNewExterior ponownie dla komórek siatki
	var nfish: int = lh.loose.keys().filter(func(k): return String(lh.loose[k].get("base", "")) == "synth_creature").size()
	var path: String = main.saves_dir().path_join("cells_test.mwsave")
	DirAccess.make_dir_recursive_absolute(main.saves_dir())
	check(main.save_game(path) == "", "zapis gry")
	var mark := _logged("MWGNEWEXT").size()
	main.load_game(path)
	await _frames(30)
	var reload := _logged("MWGNEWEXT").slice(mark).map(func(l): var p: PackedStringArray = String(l).split(" "); return p[1] + "," + p[2])
	reload.sort()
	check(reload == EXPECTED, "po wczytaniu: onNewExterior dla siatki (%s)" % [reload])
	var nfish2: int = lh.loose.keys().filter(func(k): return String(lh.loose[k].get("base", "")) == "synth_creature").size()
	check(nfish2 >= nfish and nfish2 <= nfish + 50, "ryby z zapisu zachowane (%d → %d)" % [nfish, nfish2])
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_cells", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
