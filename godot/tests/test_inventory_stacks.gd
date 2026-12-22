extends SceneTree
## Etap 11C: stosy ekwipunku jak ContainerStore/InventoryStore – założona sztuka to osobny stos (unstack), zdjęta wraca
## do pasującego (restack), do założonego stosu amunicji nic się nie dokłada, egzemplarze zużyte się nie łączą,
## tożsamość stosu (tok) przetrwa zmianę stanu, przełożenie i zapis.
var fails := []
var checks := 0
var main: Node

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails.append(what)
		print("FAIL: ", what)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var inv = main.interaction.inventory
	var st = main.state
	var show := func(): return st.inventory("player").map(func(e): return "%s x%d%s" % [e.id, int(e.count), " worn" if e.get("worn", false) else ""])
	var cnt := func(id): return st.inventory("player").filter(func(e): return inv.base_id(String(e.id)) == id).map(func(e): return int(e.count))
	st.set_inventory("player", [])
	main._equipment().clear()
	# trzy miecze: założenie wydziela sztukę, zdjęcie łączy
	inv.add("player", {}, "synth_sword", 3)
	check(cnt.call("synth_sword") == [3], "jeden stos: %s" % [show.call()])
	check(main.equip_item("synth_sword") == "", "założenie")
	var c: Array = cnt.call("synth_sword"); c.sort()
	check(c == [1, 2], "założona sztuka osobno: %s" % [show.call()])
	var worn_id := String(main._equipment()[str(main.EQ.SLOT_CARRIED_RIGHT)].id)
	check(inv.count_of("player", {}, worn_id) == 1, "miejsce ekwipunku wskazuje jedną sztukę (%s)" % worn_id)
	inv.add("player", {}, "synth_sword", 1)
	c = cnt.call("synth_sword"); c.sort()
	check(c == [1, 3], "dołożenie do niezałożonego stosu: %s" % [show.call()])
	main.unequip_slot(main.EQ.SLOT_CARRIED_RIGHT)
	check(cnt.call("synth_sword") == [4], "zdjęty wraca do stosu: %s" % [show.call()])
	# zużycie założonego: tożsamość zostaje, dwa zużyte egzemplarze o tym samym stanie to dwa stosy
	main.equip_item("synth_sword")
	worn_id = String(main._equipment()[str(main.EQ.SLOT_CARRIED_RIGHT)].id)
	var tok := ""
	for e in st.inventory("player"):
		if e.id == worn_id:
			tok = inv.token_of(e)
	var mx: float = inv.max_charge(inv.item("synth_sword").rec)
	main.combat._set_item_health(main.combat.player_fighter(), main.EQ.SLOT_CARRIED_RIGHT, mx - 5.0)
	worn_id = String(main._equipment()[str(main.EQ.SLOT_CARRIED_RIGHT)].id)
	check(inv.charge_of(worn_id) == mx - 5.0, "stan założonego: %s" % worn_id)
	check(st.inventory("player").any(func(e): return e.id == worn_id and inv.token_of(e) == tok), "tożsamość po zużyciu (%s)" % tok)
	inv.change_state("player", {}, "synth_sword", inv.charged_id("synth_sword", mx - 5.0, mx))
	c = cnt.call("synth_sword"); c.sort()
	check(c == [1, 1, 2], "zużyte egzemplarze osobno: %s" % [show.call()])
	main.combat._set_item_health(main.combat.player_fighter(), main.EQ.SLOT_CARRIED_RIGHT, mx)
	main.unequip_slot(main.EQ.SLOT_CARRIED_RIGHT)
	c = cnt.call("synth_sword"); c.sort()
	check(c == [1, 3], "naprawiony i zdjęty łączy się z pełnymi: %s" % [show.call()])
	# amunicja: cały stos założony, nowa osobno, po zdjęciu razem
	inv.add("player", {}, "synth_arrow", 20)
	main.equip_item("synth_arrow")
	check(cnt.call("synth_arrow") == [20], "amunicja zostaje w stosie: %s" % [show.call()])
	inv.add("player", {}, "synth_arrow", 5)
	check(cnt.call("synth_arrow") == [20, 5], "nowe strzały osobno od założonych: %s" % [show.call()])
	var ammo_id := String(main._equipment()[str(main.EQ.SLOT_AMMUNITION)].id)
	inv.remove("player", {}, ammo_id, 20)
	check(not main._equipment().has(str(main.EQ.SLOT_AMMUNITION)), "zużyty stos znika z miejsca amunicji: %s %s" % [main._equipment(), show.call()])
	check(cnt.call("synth_arrow") == [5] and inv.count_of("player", {}, "synth_arrow") == 5, "zostaje zapas: %s" % [show.call()])
	main.equip_item("synth_arrow")
	inv.add("player", {}, "synth_arrow", 7)
	main.unequip_slot(main.EQ.SLOT_AMMUNITION)
	check(cnt.call("synth_arrow") == [12], "zdjęta amunicja łączy się: %s" % [show.call()])
	# przełożenie do skrzyni i z powrotem: liczby się zgadzają, nic nie ginie
	main.equip_item("synth_sword")
	var total := 0
	for e in st.inventory("player"):
		total += int(e.count)
	for e in st.inventory("player").duplicate(true):
		inv.transfer("player", {}, "test_box", {}, String(e.id), int(e.count))
	check(st.inventory("player").is_empty() and main._equipment().is_empty(), "wszystko przełożone: %s" % [show.call()])
	for e in st.inventory("test_box").duplicate(true):
		inv.transfer("test_box", {}, "player", {}, String(e.id), int(e.count))
	var total2 := 0
	for e in st.inventory("player"):
		total2 += int(e.count)
	check(total == total2, "liczba sztuk po przełożeniu: %d = %d (%s)" % [total, total2, show.call()])
	var ids := {}
	for e in st.inventory("player"):
		ids[e.id] = true
	check(ids.size() == st.inventory("player").size(), "identyfikatory stosów jednoznaczne: %s" % [show.call()])
	print("RESULT ", JSON.stringify({"test": "inventory_stacks", "checks": checks, "failures": fails}))
	if main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if fails.is_empty() else 1)
