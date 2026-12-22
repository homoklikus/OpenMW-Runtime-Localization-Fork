extends SceneTree
## Etap 11B, blok C: nawigacja Lua (nearbybindings.cpp → DetourNavigator) na siatce portu.
##  * Actor.getPathfindingAgentBounds: w świecie domyślne granice ([Game] default actor pathfind half extents,
##    typ kształtu Aabb), we wnętrzu półwymiary fizyki aktora; tylko obiekty lokalne (LObject);
##  * agentBounds: w świecie tylko domyślne (inne → NavMeshNotFound), we wnętrzu granice aktorów sceny – osobna
##    siatka (wypiek na żądanie, w trakcie – StartPolygonNotFound), nieobecne granice → NavMeshNotFound;
##  * areaCosts: koszty przejścia obszarów (podłoże/woda/drzwi/siatka ścieżek) zmieniają wybraną drogę;
##  * UsePathgrid: krawędzie PGRD komórki jako jednokierunkowe połączenia poza siatką (NavigatorImpl::addPathgrid).
## godot --path godot -s res://tests/test_lua_nav.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua_nav --lua-scripts=<…>/mwgnav.omwscripts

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

func LS(code: String):
	return lh.runtime.run_local_snippet("player", code)

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func _ray(tag: String, a: Vector3, b: Vector3, ignore_self: bool) -> void:
	lh.runtime.send_local_event("player", "mwgnav_ray", {"tag": tag, "from": [a.x, a.y, a.z], "to": [b.x, b.y, b.z], "ignoreSelf": ignore_self})
	await _frames(3)

func _logged_all(tag: String) -> Array:
	var out := []
	for l in logbuf:
		var i := String(l).find(tag + " ")
		if i >= 0:
			out.append(String(l).substr(i + tag.length() + 1).strip_edges())
	return out

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

func _wait_nav() -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		if main.navmesh != null and main.navmesh.has_cell(lh._player_cell_key()):
			return true
		await _frames(1)
	return false

const NAV := "local n=require('openmw.nearby'); local s=require('openmw.self'); local u=require('openmw.util'); "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	check(await _wait_nav(), "siatka nawigacji komórki zewnętrznej")
	var nm = main.navmesh
	# --- świat zewnętrzny
	var ab := String(LS("local T=require('openmw.types'); local b=T.Actor.getPathfindingAgentBounds(require('openmw.self')); return b.shapeType .. ' ' .. string.format('%.2f %.2f %.2f', b.halfExtents.x, b.halfExtents.y, b.halfExtents.z)"))
	check(ab == "0 29.28 28.48 66.50", "getPathfindingAgentBounds w świecie – domyślne (%s)" % ab)
	var gerr = G("local T=require('openmw.types'); return T.Actor.getPathfindingAgentBounds(require('openmw.world').players[1])")
	check(gerr is Dictionary and String(gerr.get("__error", "")).contains("LObject"), "getPathfindingAgentBounds(GObject) – błąd (%s)" % [gerr])
	var dst := "u.vector3(s.position.x + 300, s.position.y + 200, s.position.z)"
	var st_def = LS(NAV + "local st, p = n.findPath(s.position, %s); return st" % dst)
	check(st_def == 0 or st_def == 1, "findPath domyślny (%s)" % [st_def])
	var st_b = LS(NAV + "local b=require('openmw.types').Actor.getPathfindingAgentBounds(s); local st = n.findPath(s.position, %s, {agentBounds=b}); return st" % dst)
	check(st_b == st_def, "findPath z domyślnymi agentBounds (%s)" % [st_b])
	check(LS(NAV + "return (n.findPath(s.position, %s, {agentBounds={shapeType=n.COLLISION_SHAPE_TYPE.Cylinder, halfExtents=u.vector3(100,100,100)}}))" % dst) == 2,
		"findPath: inne granice w świecie – NavMeshNotFound")
	check(LS(NAV + "return n.findNearestNavMeshPosition(s.position, {agentBounds={shapeType=0, halfExtents=u.vector3(100,100,100)}}) == nil") == true,
		"findNearestNavMeshPosition: inne granice – nil")
	check(LS(NAV + "return n.findRandomPointAroundCircle(s.position, 200, {agentBounds={shapeType=0, halfExtents=u.vector3(100,100,100)}}) == nil") == true,
		"findRandomPointAroundCircle: inne granice – nil")
	check(LS(NAV + "return n.castNavigationRay(s.position, %s, {agentBounds={shapeType=0, halfExtents=u.vector3(100,100,100)}}) == nil" % dst) == true,
		"castNavigationRay: inne granice – nil")
	# castNavigationRay (dtNavMeshQuery::raycast): krótki odcinek po siatce – koniec odcinka; daleki cel poza
	# siatką – punkt na siatce przed jej brzegiem (najwyżej 16 wielokątów), na prostej start→cel
	var nr1 := String(LS(NAV + "local e = u.vector3(s.position.x + 60, s.position.y + 40, s.position.z); local r = n.castNavigationRay(s.position, e); if not r then return 'nil' end; return string.format('%.1f', (u.vector2(r.x, r.y) - u.vector2(e.x, e.y)):length())"))
	check(nr1 != "nil" and float(nr1) < 3.0, "castNavigationRay: koniec odcinka na siatce (odległość %s)" % nr1)
	var nr2 := String(LS(NAV + "local e = u.vector3(s.position.x + 200000, s.position.y, s.position.z); local r = n.castNavigationRay(s.position, e); if not r then return 'nil' end; local q = n.findNearestNavMeshPosition(r); return string.format('%.1f %.1f %.1f', r.x - s.position.x, math.abs(r.y - s.position.y), q and (q - r):length() or -1)"))
	var r2p := nr2.split(" ")
	check(r2p.size() == 3 and float(r2p[0]) > 10.0 and float(r2p[0]) < 199000.0 and float(r2p[1]) < 400.0 and float(r2p[2]) >= 0.0 and float(r2p[2]) < 40.0,
		"castNavigationRay: daleki cel – punkt na siatce wzdłuż promienia (%s)" % nr2)
	# debug.toggleRenderMode: NavMesh (kolor obszaru / ciepło aktualizacji), RecastMesh, ActorsPaths
	var dr = main.debug_render
	var DBG := "local d=require('openmw.debug'); "
	LS(DBG + "d.toggleRenderMode(d.RENDER_MODE.NavMesh)")
	await _frames(2)
	var nmi = dr.get_node_or_null("NavMesh")
	var nv_tris: int = (nmi.mesh as ArrayMesh).surface_get_array_len(0) if nmi != null and nmi.mesh != null and nmi.mesh.get_surface_count() > 0 else 0
	check(dr.navmesh and nv_tris > 0, "toggleRenderMode(NavMesh): wielokąty siatki narysowane (%d wierzchołków)" % nv_tris)
	var c_area: Color = (nmi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR][0] if nv_tris > 0 else Color()
	check(c_area.is_equal_approx(Color8(252, 252, 252, 128)) or c_area.is_equal_approx(Color8(63, 63, 126, 128)), "AreaType: kolor obszaru Recast (%s)" % c_area)
	LS(DBG + "d.setNavMeshRenderMode(d.NAV_MESH_RENDER_MODE.UpdateFrequency)")
	await _frames(2)
	nmi = dr.get_node_or_null("NavMesh")
	var c_heat: Color = (nmi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR][0] if nmi != null else Color()
	check(dr.nav_mode == 1 and not c_heat.is_equal_approx(c_area), "setNavMeshRenderMode(UpdateFrequency): kolor ciepła (%s)" % c_heat)
	LS(DBG + "d.setNavMeshRenderMode(d.NAV_MESH_RENDER_MODE.AreaType); d.toggleRenderMode(d.RENDER_MODE.NavMesh); d.toggleRenderMode(d.RENDER_MODE.RecastMesh)")
	await _frames(2)
	var rmi = dr.get_node_or_null("RecastMesh")
	check(not dr.navmesh and dr.get_node_or_null("NavMesh") == null and rmi != null and rmi.mesh.get_surface_count() > 0,
		"toggleRenderMode(RecastMesh): geometria wejściowa siatki, NavMesh wyłączony")
	LS(DBG + "d.toggleRenderMode(d.RENDER_MODE.RecastMesh); d.toggleRenderMode(d.RENDER_MODE.ActorsPaths)")
	await _frames(2)
	check(dr.actors_paths and not dr.recast and dr.get_node_or_null("RecastMesh") == null, "toggleRenderMode(ActorsPaths) włączony, RecastMesh wyłączony")
	# droga AI: sztuczna droga aktora w stanie AI – linia i walce agenta w następnym odświeżeniu (0,25 s)
	var asid = null
	for k in main.ai.rt:
		if String(k) != "player":
			asid = k
			break
	if asid != null:
		# AI wstrzymane na czas sprawdzenia – sztuczna droga nie może przesunąć aktora (wpływ na dalsze promienie)
		var ai_was: bool = main.ai.enabled
		main.ai.enabled = false
		var rr: Dictionary = main.ai.rt[asid]
		var saved_rr := rr.duplicate()
		var p0 := MWCoords.godot_to_mw(main.player.global_position)
		rr["path"] = [p0 + Vector3(100, 0, 0), p0 + Vector3(200, 50, 0)]
		rr["path_built"] = true
		rr["path_start"] = p0
		rr["dest"] = p0 + Vector3(200, 50, 0)
		await _frames(20)
		var api = dr.get_node_or_null("ActorsPaths")
		check(api != null and api.mesh.get_surface_count() > 0 and (api.mesh as ArrayMesh).surface_get_array_len(0) >= 6,
			"ActorsPaths: droga i walce agenta narysowane")
		for k in saved_rr:
			rr[k] = saved_rr[k]
		for k in ["path_start"]:
			if not saved_rr.has(k):
				rr.erase(k)
		main.ai.enabled = ai_was
	else:
		check(false, "aktor z AI w pobliżu")
	LS(DBG + "d.toggleRenderMode(d.RENDER_MODE.ActorsPaths)")
	await _frames(1)
	# --- castRenderingRay (tylko podczas przetwarzania wejścia: onFrame gracza) i asyncCastRenderingRay
	var rerr = LS(NAV + "return n.castRenderingRay(s.position, s.position + u.vector3(0, 0, -500))")
	check(rerr is Dictionary and String(rerr.get("__error", "")).contains("castRenderingRay can be used only in player scripts during processing of input events"),
		"castRenderingRay poza przetwarzaniem wejścia – błąd (%s)" % [rerr])
	var pp := MWCoords.godot_to_mw(main.player.global_position)
	var top := Vector3(pp.x, pp.y, pp.z + 600.0)
	var low := Vector3(pp.x, pp.y, pp.z - 600.0)
	await _ray("down_ignore", top, low, true)
	for _w in 300:                                      # widok 1. osoby gotowy (pod obciążeniem później niż po 30 klatkach)
		if String(main.player_camera().mode) == "first" and main.player_body != null:
			break
		await _frames(1)
	await _ray("fp_self", top, low, false)              # pierwsza osoba: model 3. osoby nie jest rysowany
	LS("local c=require('openmw.camera'); c.setMode(c.MODE.ThirdPerson, true)")
	await _frames(20)
	await _ray("down_self", top, low, false)
	# najwyższy obiekt z referencją w pobliżu – promień z góry trafia jego siatkę
	var obj: Node3D = null
	var obj_top := -INF
	for k in main.loaded:
		if not String(k).begins_with("ext:"):
			continue
		for n in (main.loaded[k] as Node).find_children("*", "Node3D", true, false):
			if not n.has_meta("mw_sid") or n.has_meta("mw_actor") or n.find_child("*", true, false) == null:
				continue
			var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
			if mis.is_empty() or (n as Node3D).global_position.distance_to(main.player.global_position) > 40.0:
				continue
			var bb := AABB()
			var first := true
			for mi in mis:
				var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				bb = wb if first else bb.merge(wb)
				first = false
			if bb.end.y > obj_top and bb.size.x > 0.3 and bb.size.z > 0.3:
				obj_top = bb.end.y
				obj = n
	check(obj != null, "obiekt z referencją w pobliżu")
	var obj_sid := String(obj.get_meta("mw_sid")) if obj != null else ""
	if obj != null:
		var oc := MWCoords.godot_to_mw(obj.global_position)
		var omi := obj.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var ocen := MWCoords.godot_to_mw((omi.global_transform * omi.get_aabb()).get_center())
		await _ray("object", Vector3(ocen.x, ocen.y, obj_top * MWCoords.UNITS_PER_METER + 400.0), Vector3(ocen.x, ocen.y, oc.z - 400.0), true)
	# komórka utworzona w grze (-1,0): woda nie jest trafiana, dno – teren domyślny na −2048
	await _ray("water_only", Vector3(-4000, 4000, 200), Vector3(-4000, 4000, -1000), true)
	await _ray("seabed", Vector3(-4000, 4000, 200), Vector3(-4000, 4000, -2200), true)
	await _frames(2)
	lh.runtime.send_local_event("player", "mwgnav_async", {"tag": "async", "from": [top.x, top.y, top.z], "to": [low.x, low.y, low.z], "ignoreSelf": false})
	await _frames(8)
	var rays := {}
	for l in _logged_all("MWGRAY"):
		rays[String(l).get_slice(" ", 0)] = String(l).substr(String(l).find(" ") + 1)
	print("RAYS ", rays)
	var gz: float = pp.z
	var d1: String = rays.get("down_ignore", "")
	check(d1.begins_with("true ") and d1.ends_with(" nil") and absf(float(d1.get_slice(" ", 1).get_slice(",", 2)) - gz) < 200.0 and float(d1.get_slice(" ", 2)) > 0.5,
		"castRenderingRay w dół z ignore=self: teren/podłoże pod graczem (%s)" % d1)
	check(String(rays.get("down_self", "")).ends_with(" self"), "trzecia osoba: castRenderingRay bez ignore trafia gracza (%s)" % rays.get("down_self", ""))
	check(String(rays.get("fp_self", "")).ends_with(" nil"), "pierwsza osoba: model gracza 3. osoby nie jest trafiany (%s)" % rays.get("fp_self", ""))
	check(String(rays.get("object", "")).ends_with(" " + lh.lua_object_id(obj_sid)) and obj_sid != "", "castRenderingRay trafia siatkę obiektu %s (%s)" % [obj_sid, rays.get("object", "")])
	check(String(rays.get("water_only", "")).begins_with("false"), "woda nie jest trafiana (%s)" % rays.get("water_only", ""))
	var sb: String = rays.get("seabed", "")
	check(sb.begins_with("true ") and absf(float(sb.get_slice(" ", 1).get_slice(",", 2)) + 2048.0) < 2.0, "dno komórki utworzonej: −2048 (%s)" % sb)
	check(String(rays.get("async", "")).ends_with(" self"), "asyncCastRenderingRay – wynik w wywołaniu zwrotnym (%s)" % rays.get("async", ""))
	LS("local c=require('openmw.camera'); c.setMode(c.MODE.FirstPerson, true)")
	await _frames(5)
	# --- siatka ścieżek (PGRD komórki 0,0: połączenia jednokierunkowe)
	var key: String = lh._player_cell_key()
	var pg: Dictionary = main.db.get_cell(key).get("pathgrid", {})
	check((nm.pathgrid_links.get(key, []) as Array).size() == (pg.get("edges", []) as Array).size() and not (pg.get("edges", []) as Array).is_empty(),
		"połączenia siatki ścieżek = krawędzie PGRD (%d/%d)" % [(nm.pathgrid_links.get(key, []) as Array).size(), (pg.get("edges", []) as Array).size()])
	var links: Array = nm.pathgrid_links.get(key, [])
	check(not links.is_empty() and links.all(func(l): return not NavigationServer3D.link_is_bidirectional(l) \
		and NavigationServer3D.link_get_navigation_layers(l) == nm.LAYER_PATHGRID), "połączenia PGRD: jednokierunkowe, warstwa UsePathgrid")
	check((nm.door_links.get(key, []) as Array).all(func(l): return is_equal_approx(NavigationServer3D.link_get_travel_cost(l), 2.0)),
		"połączenia drzwi: koszt domyślny 2 (AreaCosts::mDoor)")
	var st_pg = LS(NAV + "return (n.findPath(s.position, %s, {includeFlags=n.NAVIGATOR_FLAGS.Walk + n.NAVIGATOR_FLAGS.UsePathgrid}))" % dst)
	check(st_pg == 0 or st_pg == 1, "findPath Walk + UsePathgrid (%s)" % [st_pg])
	# --- koszty obszarów: siatka testowa w przestrzeni świata – krótka droga przez wodę, długa po podłożu
	var base := MWCoords.godot_to_mw(main.player.global_position) + Vector3(0, 0, -3000.0)
	var gb := MWCoords.mw_to_godot(base)
	var tkey := "ext:mwgnavtest"
	_inject(nm, tkey, gb)
	var tm: RID = nm._map_for(tkey)
	var tw := 0
	while tw < 600 and NavigationServer3D.map_get_closest_point_owner(tm, gb + Vector3(1, 0, 6)) != nm.regions[tkey]:
		await _frames(1)
		tw += 1
	var a_mw := MWCoords.godot_to_mw(gb + Vector3(1, 0, 1))
	var b_mw := MWCoords.godot_to_mw(gb + Vector3(11, 0, 1))
	var far_mw := MWCoords.godot_to_mw(gb + Vector3(6, 0, 11))
	var fmt := "u.vector3(%f, %f, %f)"
	var A := fmt % [a_mw.x, a_mw.y, a_mw.z]
	var B := fmt % [b_mw.x, b_mw.y, b_mw.z]
	await _frames(5)
	var route := func(costs: String) -> String:
		return String(LS(NAV + "local st, p = n.findPath(%s, %s, {areaCosts=%s}); local far = %s; local m = 1e9; for _, q in ipairs(p) do local d = (q - far):length(); if d < m then m = d end end; return st .. ' ' .. #p .. ' ' .. string.format('%%.0f', m)" % [A, B, costs, fmt % [far_mw.x, far_mw.y, far_mw.z]]))
	var r1: String = route.call("{}")
	var r2: String = route.call("{water=10}")
	var r3: String = route.call("{water=10, ground=40}")
	print("ROUTES ", r1, " | ", r2, " | ", r3)
	check(r1.get_slice(" ", 0) == "0" and float(r1.get_slice(" ", 2)) > 600.0, "koszty domyślne: krótka droga przez wodę (%s)" % r1)
	check(r2.get_slice(" ", 0) == "0" and float(r2.get_slice(" ", 2)) < 400.0, "areaCosts.water = 10: droga po podłożu (%s)" % r2)
	check(r3.get_slice(" ", 0) == "0" and float(r3.get_slice(" ", 2)) > 600.0, "areaCosts ground = 40: znowu przez wodę (%s)" % r3)
	check(String(LS(NAV + "local st, p = n.findPath(%s, %s, {includeFlags=n.NAVIGATOR_FLAGS.Walk}); return st .. ' ' .. #p" % [A, B])).begins_with("0"),
		"bez Swim: droga po podłożu")
	_uninject(nm, tkey)
	# --- wnętrze: granice aktorów sceny
	G("local w=require('openmw.world'); local util=require('openmw.util'); w.players[1]:teleport('Synthville, Test House', util.vector3(0, 0, 50))")
	await _frames(40)
	check(String(main.interior).to_lower() == "synthville, test house", "teleport do wnętrza")
	check(await _wait_nav(), "siatka nawigacji wnętrza")
	var ib := String(LS("local T=require('openmw.types'); local b=T.Actor.getPathfindingAgentBounds(require('openmw.self')); return b.shapeType .. ' ' .. string.format('%.3f %.3f %.3f', b.halfExtents.x, b.halfExtents.y, b.halfExtents.z)"))
	var pb: Dictionary = nm.agent_bounds_of(main.player)
	check(ib == "%d %.3f %.3f %.3f" % [pb.shape, pb.half.x, pb.half.y, pb.half.z], "getPathfindingAgentBounds we wnętrzu – fizyka gracza (%s)" % ib)
	var idst := "u.vector3(s.position.x + 60, s.position.y + 40, s.position.z)"
	var big := "{agentBounds={shapeType=0, halfExtents=u.vector3(140, 140, 200)}}"
	check(LS(NAV + "return (n.findPath(s.position, %s, %s))" % [idst, big]) == 2, "wnętrze: granice bez aktora – NavMeshNotFound")
	var own := "{agentBounds=require('openmw.types').Actor.getPathfindingAgentBounds(s)}"
	var first = LS(NAV + "return (n.findPath(s.position, %s, %s))" % [idst, own])
	var isdef: bool = nm.is_default_bounds(int(pb.shape), pb.half)
	if not isdef:
		# siatki granic aktorów budowane po siatce komórki (_prebake_variants): w budowie albo gotowa
		check(first == 3 or first == 0 or first == 1, "wnętrze: siatka granic gracza w budowie albo gotowa (%s)" % [first])
		var t0 := Time.get_ticks_msec()
		var vk: String = lh._player_cell_key() + "|" + nm.bounds_key(int(pb.shape), pb.half)
		while Time.get_ticks_msec() - t0 < 30000 and not (nm._variants.has(vk) and String(nm._variants[vk].state) == "ok"):
			await _frames(1)
		check(nm._variants.has(vk) and String(nm._variants[vk].state) == "ok", "siatka dla granic gracza wypieczona")
		check(is_equal_approx(nm._variants[vk].nm.agent_radius, nm.agent_radius(int(pb.shape), pb.half) / MWCoords.UNITS_PER_METER),
			"promień agenta siatki = getAgentRadius(granice)")
	# start z najbliższego punktu siatki: we wnętrzu bez podłogi siatka jest na wodzie, dalej niż 4 × półwymiary agenta
	# (findSmoothPath: poza tym zasięgiem – StartPolygonNotFound, jak w OpenMW)
	var after = LS(NAV + "local b=%s; b.searchAreaHalfExtents=u.vector3(3000, 3000, 3000); local a = n.findNearestNavMeshPosition(s.position, b); if a == nil then return 'nonav' end; return (n.findPath(a, a + u.vector3(20, 10, 0), %s))" % [own, own])
	check(after == 0 or after == 1, "wnętrze: findPath z granicami gracza (%s)" % [after])
	var dflt = LS(NAV + "local a = n.findNearestNavMeshPosition(s.position, {searchAreaHalfExtents=u.vector3(3000, 3000, 3000)}); if a == nil then return 'nonav' end; local p2 = n.findRandomPointAroundCircle(a, 150); if p2 == nil then return 'nornd' end; return (n.findPath(a, p2))")
	check(str(dflt) == "0" or str(dflt) == "1", "wnętrze (dane syntetyczne bez podłogi – siatka na wodzie): findPath domyślny między punktami siatki (%s)" % [dflt])
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

## Dwa regiony (Godot, płaszczyzna y bazy): podłoże w kształcie litery U (długa droga) i woda łącząca jego dolne końce.
func _inject(nm, key: String, o: Vector3) -> void:
	var m: RID = nm._map_for(key)
	var g := _mesh([[0, 0, 2, 2], [0, 2, 2, 10], [0, 10, 2, 12], [2, 10, 10, 12], [10, 10, 12, 12], [10, 2, 12, 10], [10, 0, 12, 2]], o)
	var w := _mesh([[2, 0, 10, 2]], o)
	nm.regions[key] = nm._region(m, nm.LAYER_GROUND, g, false, key)
	nm.water_regions[key] = nm._region(m, nm.LAYER_WATER, w, false, key)
	nm.generation += 1

func _uninject(nm, key: String) -> void:
	nm.clear_cell(key)

func _mesh(rects: Array, o: Vector3) -> NavigationMesh:
	var nmesh := NavigationMesh.new()
	var verts := PackedVector3Array()
	var polys := []
	for r in rects:
		var idx := PackedInt32Array()
		for v in [Vector3(r[0], 0, r[1]), Vector3(r[2], 0, r[1]), Vector3(r[2], 0, r[3]), Vector3(r[0], 0, r[3])]:
			var p: Vector3 = o + v
			var i := verts.find(p)
			if i < 0:
				verts.append(p)
				i = verts.size() - 1
			idx.append(i)
		polys.append(idx)
	nmesh.vertices = verts
	for p in polys:
		nmesh.add_polygon(p)
	return nmesh

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_nav", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
