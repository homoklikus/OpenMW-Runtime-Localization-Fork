extends SceneTree
## Etap 11C, wydajność: wyniki zapamiętane i przegląd ograniczony do sąsiadów muszą dawać to samo co pełne liczenie –
## zawartość ekwipunku z rekordu, przedmioty, siatka „kto jest blisko” (MWNearGrid), stan aktorów dla skryptów Lua.
## godot --path godot -s res://tests/test_perf_caches.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     [--lua-builtin=1 --lua-data=… --lua-scripts=…]

var failures: Array[String] = []
var checks := 0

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

func _run() -> void:
	_grid()
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(15)
	_inventory(main)
	if main.lua_host != null:
		await _actor_flags(main)
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures, "lua": main.lua_host != null, "test": "perf_caches"}))
	quit(1 if failures.size() > 0 else 0)

func _grid() -> void:
	var Grid := load("res://scripts/mw/mw_near_grid.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	for t in 60:
		var p := PackedVector2Array()
		for i in 50:
			p.append(Vector2(rng.randf_range(-900, 900), rng.randf_range(-900, 900)))
		var g = Grid.new(p, 200.0)
		for q in p:
			var full := []
			for i in p.size():
				if p[i].distance_to(q) <= 200.0:
					full.append(i)
			var near := []
			for i in g.around(q):
				if p[i].distance_to(q) <= 200.0:
					near.append(i)
			ok = ok and full == near
	check(ok, "siatka: ci sami sąsiedzi w tej samej kolejności co przegląd wszystkich")

func _inventory(main) -> void:
	var inv = main.interaction.inventory
	var av = main.builder.actors
	av.record("npc", "")
	var rec := {}
	for id in av._records["npc"]:
		if not (av._records["npc"][id].get("inventory", []) as Array).is_empty():
			rec = av._records["npc"][id]
			break
	check(not rec.is_empty(), "NPC z ekwipunkiem w danych")
	var a: Array = inv.base_contents(rec, "t#1")
	check(a == inv._base_contents_impl(rec, "t#1") and a == inv.base_contents(rec, "t#1"), "zawartość z rekordu jak liczona od nowa")
	a.append({"id": "obcy", "count": 1})
	check(inv.base_contents(rec, "t#1") != a, "zmiana zwróconej tablicy nie psuje zapamiętanej")
	# zmiana rekordu w grze (AddItem na rekordzie, AddToLev…: „dynamic = created”) – liczone od nowa
	var item := String((rec.inventory[0] as Dictionary).get("item", "")).to_lower()
	var changed := rec.duplicate(true)
	changed["inventory"] = [{"item": item, "count": 3}]
	check(inv.base_contents(changed, "t#1") == inv._base_contents_impl(changed, "t#1"), "inny rekord tego samego aktora")
	var rev: int = av.rev
	inv.item(item)
	av.dynamic = av.dynamic
	check(av.rev == rev + 1, "przypisanie rekordów z gry podnosi numer wersji")
	inv.item(item)
	check(inv._base_memo.is_empty() and inv._item_memo.size() <= 1, "nowa wersja rekordów czyści zapamiętane")
	var lvl: int = inv.player_level
	inv.base_contents(rec, "t#1")
	inv.player_level = lvl + 20
	check(inv.base_contents(rec, "t#1") == inv._base_contents_impl(rec, "t#1"), "inny poziom gracza (listy poziomowane)")
	inv.player_level = lvl
	var it: Dictionary = inv.item(item)
	it["kind"] = "zepsute"
	check(String(inv.item(item).get("kind", "")) != "zepsute", "zwrócony przedmiot jest kopią")

func _actor_flags(main) -> void:
	var h = main.lua_host
	await _frames(5)
	h._rebuild_nodes()
	var fl: Dictionary = h._actor_flags()
	var n := 0
	for sid in h._active:
		if not h._active[sid] in ["NPC", "Creature"] or not h._nodes.get(sid) is CharacterBody3D:
			continue
		n += 1
		var al: String = h._alias(sid)
		check(fl.has(al), "aktor %s w stanie zbiorczym" % sid)
		var b := int(fl.get(al, 0))
		check(bool(b & 1) == bool(h.lua_call("actor.inProcessingRange", [sid])), "zasięg %s" % sid)
		check(bool(b & 2) == bool(h.lua_call("actor.isDeathFinished", [sid])), "koniec śmierci %s" % sid)
		check(bool(b & 4) == bool(h.lua_call("ai.isFleeing", [sid])), "ucieczka %s" % sid)
		check(bool(b & 32) or b >> 3 == int(h.lua_call("actor.stance", [sid])), "postawa %s" % sid)
	check(n > 0, "aktorzy w scenie")
	# czary aktora usuniętego ze świata (skrypt trzyma jego activeSpells): pusta lista, nie błąd – oraz lista bez zmian
	var code := "local t=require('openmw.types') local w=require('openmw.world') local a=nil for _,x in pairs(w.activeActors) do if x.type==t.NPC then a=x end end %s"
	var rt = h.runtime
	var same = rt.run_global_snippet(code % "local s=t.Actor.activeSpells(a) local n,m=0,0 for id in pairs(s) do n=n+1 end for id in pairs(s) do m=m+1 end return n==m")
	check(same is bool and same, "activeSpells: drugi przegląd jak pierwszy (%s)" % same)
	var r = h.lua_call("active.list", ["nie-ma-takiego#1", -1])
	check(r is Dictionary and r.get("list") is Array and (r.list as Array).is_empty(), "activeSpells aktora spoza świata: pusta lista (%s)" % r)
	var dead = rt.run_global_snippet("local t=require('openmw.types') local w=require('openmw.world') local n=0 local s={} for _,x in pairs(w.activeActors) do if x.type==t.NPC then s[#s+1]=t.Actor.activeSpells(x) x:remove() end end for _,a in ipairs(s) do for _ in pairs(a) do n=n+1 end end return #s")
	check(dead is float or dead is int, "przegląd czarów w klatce usunięcia (%s)" % dead)
