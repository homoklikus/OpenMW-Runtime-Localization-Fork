extends SceneTree
## Actors::updateEquippedLight: pochodnia i tarcza w lewej ręce według pory dnia, walki i zawartości ekwipunku.
class Eq extends "res://scripts/mw/mw_equipment.gd":
	var shield := false
	var torch := false
	func _init(): super(null)
	func auto_equip(_npc: Dictionary, _items = null, torches := false) -> Dictionary:
		if torches and torch:
			return {SLOT_CARRIED_LEFT: {"id": "torch", "kind": "light", "rec": {}}}
		return {SLOT_CARRIED_LEFT: {"id": "shield", "kind": "armor", "rec": {}}} if shield else {}

func _init() -> void:
	var fails := []
	var n := 0
	# [tarcza, pochodnia, w ręce, po zmroku, walka, wynik]
	for c in [
		[true, true, "shield", true, false, "torch"],      # poza walką pochodnia zastępuje tarczę
		[true, true, "torch", true, true, "shield"],       # w walce tarcza
		[true, true, "shield", true, true, "shield"],
		[false, true, "", true, true, "torch"],            # bez tarczy pochodnia także w walce
		[false, true, "", true, false, "torch"],
		[true, false, "shield", true, false, "shield"],    # bez pochodni – bez zmian
		[true, true, "torch", false, false, "shield"],     # w dzień światło znika
		[false, true, "torch", false, false, ""],
		[false, false, "", false, false, ""],
	]:
		var e = Eq.new()
		e.shield = c[0]
		e.torch = c[1]
		var s := {}
		if c[2] != "":
			s[e.SLOT_CARRIED_LEFT] = {"id": c[2], "kind": "light" if c[2] == "torch" else "armor", "rec": {}}
		var r: Dictionary = e.with_light(s, {}, [], c[3], c[4])
		var got := String((r.get(e.SLOT_CARRIED_LEFT, {}) as Dictionary).get("id", ""))
		n += 1
		if got != c[5]:
			fails.append("%s → %s" % [c, got])
			print("FAIL: ", fails[-1])
	print("RESULT ", JSON.stringify({"checks": n, "failures": fails}))
	quit(1 if not fails.is_empty() else 0)
