extends SceneTree
## Etap 11B: Dynamic Morag Tong Armor (MIT, skrypty Lua bez zmian) na świecie syntetycznym z mwg_lua.esp.
## Oczekiwania z kodu OpenMW 0.51 (apps/openmw/mwlua: onActorActive, kolejka zdarzeń lokalnych dostarczanych
## w następnej klatce, opóźnione akcje moveInto/remove/enabled/setEquipment) – i z porównania z OpenMW przez MCP
## (tools/lua_compare – ten sam mod i te same dane w oryginalnym OpenMW):
##   ranga 1 (lua) – armorSetsByRank[1] = nil → błąd w onActorActive, bez zmian ekwipunku, aktor nieoznaczony,
##   ranga 3 – kirys, nagolenniki, buty, rękawiczki moda; stary kirys usunięty z inwentarza (remove(1) zeruje liczbę
##             od razu, więc wcześniejsze „enabled = false” trafia w obiekt usunięty – bez błędu),
##   ranga 7 – zestaw z hełmem i spódnicą, ranga 9 – z szatą, NPC spoza frakcji – bez zmian,
##   zapis → wczytanie: onSave/onLoad (processedNPCs) – bez ponownego dodania przedmiotów.
## godot --path godot -s res://tests/test_lua_mta.gd -- --data=… --project=… --saves=… --pos=… --lua-data=MOD
##     --lua-scripts=MOD/dynamic_morag_tong_armor.omwscripts

var failures: Array[String] = []
var checks := 0
const SLOT := {"Helmet": 0, "Cuirass": 1, "Greaves": 2, "LeftPauldron": 3, "RightPauldron": 4, "LeftGauntlet": 5,
	"RightGauntlet": 6, "Boots": 7, "Shirt": 8, "Pants": 9, "Skirt": 10, "Robe": 11}

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _equip(main, sid: String) -> Dictionary:
	var f: Dictionary = main.fighter_by_sid(sid)
	var out := {}
	if f.is_empty():
		return out
	var eq: Dictionary = main.combat.equipment(f)
	for s in eq:
		out[int(s)] = String(eq[s].id)
	return out

func _inv(main, sid: String) -> Dictionary:
	var f: Dictionary = main.fighter_by_sid(sid)
	var out := {}
	for e in main.interaction.inventory.contents(sid, f.rec):
		out[String(e.id)] = int(e.count)
	return out

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	check(main.lua_host != null and main.lua_host.enabled, "środowisko Lua uruchomione")
	if main.lua_host == null:
		print("RESULT ", JSON.stringify({"test": "lua_mta", "checks": checks, "failures": failures}))
		quit(1)
		return
	await _frames(20)
	var log: PackedStringArray = main.lua_host.take_log()
	var log_text := "\n".join(log)
	var r1 := "mwg_lua.esp#1"
	var r3 := "mwg_lua.esp#2"
	var r7 := "mwg_lua.esp#3"
	var r9 := "mwg_lua.esp#4"
	var none := "mwg_lua.esp#5"
	for s in [r1, r3, r7, r9, none]:
		check(not main.fighter_by_sid(s).is_empty(), "NPC %s w scenie" % s)
	# ranga 1: błąd skryptu moda (jak w OpenMW), ekwipunek startowy
	check(log_text.contains("onActorActive failed"), "ranga 1: błąd onActorActive w dzienniku (%s)" % log_text.left(600))
	var e1 := _equip(main, r1)
	check(String(e1.get(SLOT.Cuirass, "")) == "synth_cuirass", "ranga 1: kirys startowy (%s)" % [e1])
	# ranga 3
	var e3 := _equip(main, r3)
	check(String(e3.get(SLOT.Cuirass, "")) == "nx9_tong_cuirass" and String(e3.get(SLOT.Greaves, "")) == "nx9_tong_greaves"
		and String(e3.get(SLOT.Boots, "")) == "nx9_tong_boots"
		and String(e3.get(SLOT.LeftGauntlet, "")) == "common_glove_l_moragtong"
		and String(e3.get(SLOT.RightGauntlet, "")) == "common_glove_r_moragtong", "ranga 3: zestaw moda (%s)" % [e3])
	check(not e3.has(SLOT.Helmet) and not e3.has(SLOT.Robe) and not e3.has(SLOT.Skirt), "ranga 3: bez hełmu, szaty, spódnicy (%s)" % [e3])
	var i3 := _inv(main, r3)
	check(not i3.has("synth_cuirass"), "ranga 3: stary kirys usunięty (remove(1)) (%s)" % [i3])
	# OpenMW: remove(1) zeruje liczbę od razu, więc akcja „enabled = false” widzi obiekt usunięty i nic nie robi
	# (bez błędu „Objects in containers can't be disabled”) – potwierdzone porównaniem z OpenMW 0.51 (lua_compare)
	check(not log_text.contains("Objects in containers can't be disabled") and not log_text.contains("DelayedAction"),
		"ranga 3: akcja enabled=false na usuniętym przedmiocie bez błędu (jak OpenMW)")
	# ranga 7
	var e7 := _equip(main, r7)
	check(String(e7.get(SLOT.Helmet, "")) == "morag_tong_helm" and String(e7.get(SLOT.Skirt, "")) == "ros_mtar_skirt"
		and String(e7.get(SLOT.LeftPauldron, "")) == "nx9_tong_pauldron_l"
		and String(e7.get(SLOT.LeftGauntlet, "")) == "nx9_tong_gauntlet_l", "ranga 7: zestaw z hełmem (%s)" % [e7])
	# ranga 9
	var e9 := _equip(main, r9)
	check(String(e9.get(SLOT.Robe, "")) == "common_robe_03_b" and not e9.has(SLOT.Helmet) and not e9.has(SLOT.Skirt),
		"ranga 9: szata, bez hełmu i spódnicy (%s)" % [e9])
	# spoza frakcji
	var en := _equip(main, none)
	check(String(en.get(SLOT.Cuirass, "")) == "synth_cuirass", "spoza frakcji: bez zmian (%s)" % [en])
	var inv3_before := _inv(main, r3)
	# zapis i wczytanie: processedNPCs z onSave/onLoad – bez ponownego przetwarzania
	var saves := arg("saves")
	DirAccess.make_dir_recursive_absolute(saves)
	var path := saves.path_join("lua_mta.mwsave")
	check(main.save_game(path) == "", "zapis gry")
	var saved = preload("res://scripts/mw/mw_game_state.gd").read_file(path)
	check(saved is Dictionary and (saved as Dictionary).has("lua"), "stan Lua w zapisie")
	main.load_game(path)
	await _frames(30)
	var log2 := "\n".join(main.lua_host.take_log())
	var inv3_after := _inv(main, r3)
	check(inv3_after == inv3_before, "po wczytaniu: inwentarz rangi 3 bez zmian (%s / %s)" % [inv3_after, inv3_before])
	check(_equip(main, r3) == e3, "po wczytaniu: ekwipunek rangi 3 zachowany (%s)" % [_equip(main, r3)])
	# ranga 1 nie była oznaczona – po aktywacji znów błąd (jak w OpenMW)
	check(log2.contains("onActorActive failed"), "po wczytaniu: ranga 1 przetwarzana ponownie (błąd skryptu)")
	print("MTA_LOG ", JSON.stringify(log2.left(2000)))
	print("RESULT ", JSON.stringify({"test": "lua_mta", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
