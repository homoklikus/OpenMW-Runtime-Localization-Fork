extends RefCounted
## Interakcje gracza ze światem (etap 3): aktywacja drzwi, przedmiotów i pojemników, zamki z kluczami, pułapki,
## podnoszenie i odkładanie przedmiotów. Logika bez interfejsu (okna: mw_item_window.gd) – testowalna.
##
## Wzorce z OpenMW: apps/openmw/mwclass/{door,container,misc,…}.cpp (activate), mwworld/actiontake.cpp,
## mwworld/containerstore.cpp (złoto: gold_005 → 5 × gold_001), mwgui/inventorywindow.cpp (upuszczanie).
## Kradzież (przedmioty i pojemniki z właścicielem) – etap 8; efekty czarów pułapek – etap 7.

const ITEM_TYPES := ["WEAP", "ARMO", "CLOT", "BOOK", "MISC", "APPA", "LOCK", "PROB", "REPA", "ALCH", "INGR"]
const GOLD := {"gold_001": 1, "gold_005": 5, "gold_010": 10, "gold_025": 25, "gold_100": 100}
const PLAYER := "player"
const Loc := preload("res://scripts/mw/mw_localization.gd")

var db
var state
var records          # MWActorVisual (record(file, id))
var inventory        # MWInventory
var lua_host = null              # MWLuaHost: tożsamość podniesionego przedmiotu
var main_scripts = null          # MWScripts (etap 9: skrypty przedmiotów w ekwipunku)
var crime = null     # MWCrime (etap 8): kradzież przy podnoszeniu i wyjmowaniu z cudzych pojemników
var loc = null       # tłumaczenia nazw (opcjonalnie)
var _equipment = null

const WEAPON_SOUND := {0: "Item Weapon Shortblade", 1: "Item Weapon Longblade", 2: "Item Weapon Longblade",
	3: "Item Weapon Blunt", 4: "Item Weapon Blunt", 5: "Item Weapon Blunt", 6: "Item Weapon Spear", 7: "Item Weapon Blunt",
	8: "Item Weapon Blunt", 9: "Item Weapon Bow", 10: "Item Weapon Crossbow", 11: "Item Weapon Blunt", 12: "Item Ammo",
	13: "Item Ammo"}
const KIND_SOUND := {"apparatus": "Item Apparatus", "book": "Item Book", "ingredient": "Item Ingredient",
	"light": "Item Misc", "lockpick": "Item Lockpick", "probe": "Item Probe", "repair": "Item Repair",
	"potion": "Item Potion"}

## Dźwięk podniesienia/odłożenia przedmiotu (Class::getUpSoundId/getDownSoundId w OpenMW).
func item_sound(id: String, up: bool) -> String:
	var it: Dictionary = inventory.item(id)
	if it.is_empty():
		return ""
	var base := ""
	match String(it.kind):
		"misc":
			base = "Item Gold" if GOLD.has(String(it.id)) else "Item Misc"
		"clothing":
			base = "Item Ring" if int(it.rec.get("clothing_type", -1)) == 8 else "Item Clothes"
		"armor":
			if _equipment == null:
				_equipment = load("res://scripts/mw/mw_equipment.gd").new(records)
			var sk: int = _equipment.armor_skill(it.rec)
			base = {21: "Item Armor Light", 2: "Item Armor Medium", 3: "Item Armor Heavy"}.get(sk, "Item Armor Light")
		"weapon":
			base = String(WEAPON_SOUND.get(int(it.rec.get("weapon_type", 0)), "Item Weapon Blunt"))
		_:
			base = String(KIND_SOUND.get(String(it.kind), "Item Misc"))
	return base + (" Up" if up else " Down")

func _init(world_db, game_state, records_source, inv) -> void:
	db = world_db
	state = game_state
	records = records_source
	inventory = inv

static func extra_of(node: Node) -> Dictionary:
	return node.get_meta("mw_extra", {}) if node != null and node.has_meta("mw_extra") else {}

func base_of(node: Node) -> Dictionary:
	return db.get_object(String(node.get_meta("mw_base", ""))) if node != null else {}

func sid_of(node: Node) -> String:
	return String(node.get_meta("mw_sid", "")) if node != null else ""

## Rodzaj aktywacji: door | item | container | npc | creature | activator | "" (nic – brak podpowiedzi).
func kind_of(node: Node) -> String:
	if node == null or node.has_meta("mw_marker") or node.get_meta("mw_disabled", false):
		return ""
	var b := base_of(node)
	var t := String(b.get("type", ""))
	if t == "DOOR":
		return "door"
	if t in ITEM_TYPES:
		return "item"
	if t == "LIGH":
		var lr: Dictionary = records.record("light", String(b.get("id", node.get_meta("mw_base", ""))))
		return "item" if bool(lr.get("carry", false)) else ""
	if t == "CONT":
		return "container"
	return ""                     # NPC (dialog – etap 6), stworzenia, aktywatory (skrypty – etap 5)

func display_name(node: Node) -> String:
	var b := base_of(node)
	var fb := String(b.get("name", node.get_meta("mw_base", "")))
	return loc.object_name(b, fb) if loc != null and loc.has_method("object_name") else fb

const KIND_TYPES := {"weapon": "WEAP", "armor": "ARMO", "clothing": "CLOT", "book": "BOOK", "misc": "MISC",
	"apparatus": "APPA", "lockpick": "LOCK", "probe": "PROB", "repair": "REPA", "light": "LIGH", "potion": "ALCH",
	"ingredient": "INGR"}

## Nazwa przedmiotu z inwentarza (z tłumaczeniem, jeśli jest).
func item_name(kind: String, id: String, rec: Dictionary) -> String:
	var fb := String(rec.get("name", id))
	var base := id.get_slice("#", 0).get_slice("@", 0)
	var n := fb
	if loc != null and loc.has_method("plain") and loc.is_active() and not base.begins_with("mwg_generated_"):
		n = loc.plain(loc.key(String(KIND_TYPES.get(kind, "")), base, "FNAM"), fb)
	if id.get_slice("#", 0).contains("@"):   # kamień dusz z duszą (nazwa stworzenia)
		var cr: Dictionary = inventory.records.record("creature", id.get_slice("@", 1))
		n += " (%s)" % String(cr.get("name", id.get_slice("@", 1)))
	return n

func lock_level(node: Node) -> int:
	return state.lock_of(sid_of(node), int(extra_of(node).get("lock_level", 0)))

## CellRef::isLocked
func is_locked(node: Node) -> bool:
	return state.is_locked(sid_of(node), extra_of(node))

## CellRef::unlock (klucz, wytrych, czar Otwarcie, Unlock)
func unlock_sid(sid: String, extra: Dictionary) -> void:
	state.unlock(sid, int(extra.get("lock_level", 0)))

func trap(node: Node) -> String:
	return state.trap_of(sid_of(node), String(extra_of(node).get("trap", "")))

func count_of_ref(node: Node) -> int:
	return maxi(1, int(extra_of(node).get("count", 1)))

## Tekst GMST (z tłumaczeniem, gdy aktywne) – zapas tylko przy braku ustawienia w danych.
func _gmst_s(id: String, def: String) -> String:
	var g: Dictionary = records.record("gmst", id.to_lower()) if records != null else {}
	var v := String(g.get("value", def)) if not g.is_empty() else def
	return loc.plain(Loc.key("GMST", id, "STRV"), v) if loc != null and loc.has_method("plain") else v

## Podpowiedź pod celownikiem (nazwa, liczba, zamek) – tylko dla tego, co aktywacja faktycznie obsługuje.
const SwitchNodes := preload("res://scripts/mw/mw_switch_nodes.gd")

## Container::hasToolTip → fałsz: roślina z HerbalismSwitch już zebrana (zawartość ustalona, brak widocznych
## przedmiotów) – bez podpowiedzi i bez okna pojemnika.
func harvested(node: Node) -> bool:
	var sid := sid_of(node)
	return SwitchNodes.can_harvest(node) and state.has_inventory(sid) \
			and not inventory.has_visible_items(sid, container_record(String(node.get_meta("mw_base", ""))))

## ActionHarvest::executeImp: wszystkie widoczne przedmioty do gracza (z kontrolą kradzieży), komunikaty
## sNotifyMessage60/61 według nazw (najwyżej 9 i „...”), model po zebraniu. Zwraca tekst komunikatu.
func harvest(node: Node) -> String:
	var sid := sid_of(node)
	var rec := container_record(String(node.get_meta("mw_base", "")))
	var taken := {}
	for e in inventory.contents(sid, rec):
		var id := String(e.id)
		if int(e.count) <= 0 or not inventory.shows_in_inventory(id):
			continue
		var it: Dictionary = inventory.item(id)
		var n := move(sid, rec, PLAYER, {}, id, int(e.count))
		if n > 0:
			var nm := item_name(String(it.kind), id, it.rec)
			taken[nm] = int(taken.get(nm, 0)) + n
	if not state.has_inventory(sid):
		state.set_inventory(sid, inventory.contents(sid, rec))       # store.resolve()
	SwitchNodes.harvest(node)
	var names := taken.keys()
	names.sort()
	var lines := []
	for nm in names:
		if lines.size() == 9:
			lines.append("...")
			break
		lines.append(_gmst_s("sNotifyMessage60", "%s has been added to your inventory.").replace("%s", nm) if int(taken[nm]) == 1 else
				_gmst_s("sNotifyMessage61", "%d %s have been added to your inventory.").replace("%d", str(taken[nm])).replace("%s", nm))
	return "\n".join(lines)

func hint(node: Node) -> String:
	var k := kind_of(node)
	if k == "" or (k == "container" and harvested(node)):
		return ""
	if k == "door" and MWTravel.door_destination(node).is_empty() and not is_locked(node):
		return ""                 # drzwi bez celu i bez zamka – nic do zrobienia (animacja otwierania – etap 10)
	var name := display_name(node)
	var n := count_of_ref(node)
	var s := name + (" (%d)" % n if n > 1 else "")
	if is_locked(node):
		s += "\n%s: %d" % [_gmst_s("sLockLevel", "Lock Level"), lock_level(node)]     # ToolTips: #{sLockLevel}
	elif lock_level(node) != 0:
		s += "\n" + _gmst_s("sUnlocked", "Unlocked")              # zamek otwarty (CellRef::unlock)
	if trap(node) != "":
		s += "\n" + _gmst_s("sTrapped", "Trapped")
	return s

func _player_items() -> Array:
	return inventory.contents(PLAYER, {})

## ContainerStore::addImp: złoto każdego nominału to w ekwipunku gold_001, bez przeliczania – liczba monet leży w referencji
## (NAM9), a rekord wybiera tylko wygląd stosu.
static func normalize_gold(id: String, count: int) -> Array:
	var k := id.to_lower()
	if GOLD.has(k):
		return ["gold_001", count]
	return [k, count]

## Miscellaneous::getValue × liczba dla złota: pojedyncza sztuka nominału ma wartość z rekordu, stos – jeden za monetę.
static func gold_amount(id: String, count: int) -> int:
	return int(GOLD[id.to_lower()]) if count == 1 else count

## Miscellaneous::copyToCell → createGold: złoto kładzione w świecie dostaje rekord według liczby monet.
static func gold_pile(amount: int) -> String:
	for v in [100, 25, 10, 5]:
		if amount >= v:
			return "gold_%03d" % v
	return "gold_001"

## Migawka referencji przed zmianą stanu (zmiana w GameState przebudowuje węzeł – stary zostaje zwolniony).
func snapshot(node: Node) -> Dictionary:
	return {"sid": sid_of(node), "base": String(node.get_meta("mw_base", "")), "extra": extra_of(node),
			"name": display_name(node), "kind": kind_of(node), "count": count_of_ref(node),
			"lock": lock_level(node), "locked": is_locked(node), "trap": trap(node), "dest": MWTravel.door_destination(node)}

## Zamek: klucz w inwentarzu gracza otwiera (OpenMW: „sKeyUsed”); bez klucza – „zamknięte” (wytrychy – etap 7).
## Zwraca {"ok": bool, "message": String}.
func try_unlock(c: Dictionary) -> Dictionary:
	if not bool(c.locked):
		return {"ok": true, "message": ""}
	var key: String = state.key_of(String(c.sid), String(c.extra.get("key", ""))).to_lower()
	if not key.is_empty() and inventory.count_of(PLAYER, {}, key) > 0:
		unlock_sid(String(c.sid), c.extra)
		var kr: Dictionary = inventory.item(key).get("rec", {})
		return {"ok": true, "message": String(kr.get("name", key)) + " " + _gmst_s("sKeyUsed", "used")}
	return {"ok": false, "message": ""}          # Door/Container::activate: zamknięte – FailedAction bez komunikatu, tylko dźwięk

## Pułapka uruchamia się przy aktywacji obiektu i znika (efekt czaru – etap 7).
func trigger_trap(c: Dictionary) -> String:
	if String(c.trap).is_empty():
		return ""
	state.set_trap(c.sid, "")
	return ""                             # OpenMW: pułapka działa jako czar, bez komunikatu

## Aktywacja: {"action": "travel"|"take"|"open_container"|"locked"|"none", "message", …}.
func activate(node: Node) -> Dictionary:
	var c := snapshot(node)
	match String(c.kind):
		"door", "container":
			# Door/Container::activate: zamknięte bez klucza – tylko dźwięk (pułapka się nie uruchamia); klucz
			# otwiera zamek i rozbraja pułapkę („Disarm Trap”); pułapka bez zamka – ActionTrap (czar, pułapka znika,
			# obiekt się nie otwiera; dźwięk „Disarm Trap Fail”)
			var door := String(c.kind) == "door"
			var trapped := not String(c.trap).is_empty()
			var key_msg := ""
			var disarmed := false
			if bool(c.locked):
				var u := try_unlock(c)
				if not u.ok:
					return {"action": "locked", "sound": "LockedDoor" if door else "LockedChest", "message": ""}
				key_msg = u.message
				if trapped:
					state.set_trap(c.sid, "")
					trapped = false
					disarmed = true
			if trapped:
				trigger_trap(c)
				return {"action": "trap", "trap": c.trap, "sound": "Disarm Trap Fail", "message": key_msg}
			if not door and SwitchNodes.can_harvest(node):
				# Container::activate → ActionHarvest; zebrana – FailedAction bez komunikatu
				if harvested(node):
					return {"action": "failed", "message": key_msg, "disarmed": disarmed}
				return {"action": "harvest", "sound": "Item Ingredient Up", "message": key_msg, "disarmed": disarmed}
			if not door:
				return {"action": "open_container", "sid": c.sid, "base": c.base, "name": c.name,
						"message": key_msg, "disarmed": disarmed}
			if (c.dest as Dictionary).is_empty():
				return {"action": "door", "message": key_msg, "disarmed": disarmed}     # ActionDoor (drzwi obrotowe)
			var dr: Dictionary = records.record("door", String(c.base))
			return {"action": "travel", "dest": c.dest, "sound": String(dr.get("open_sound", "")),
					"message": key_msg, "disarmed": disarmed}
		"item":
			return take_ref(c)
	return {"action": "none", "message": ""}

static func _join(parts: Array) -> String:
	return "\n".join(parts.filter(func(p): return not String(p).is_empty()))

## Podniesienie przedmiotu ze świata do inwentarza gracza (ActionTake).
func take_ref(c: Dictionary) -> Dictionary:
	var n := int(c.count)
	if GOLD.has(String(c.base).to_lower()):
		n = gold_amount(String(c.base), n)               # ActionTake: liczba × getValue (pojedyncze gold_005 – 5 monet)
	var g := normalize_gold(String(c.base), n)
	if String(g[0]) == String(c.base).to_lower():
		# dusza (XSOL, „id@stworzenie”) i stan (INTV, „id#c:N”) – z danych albo zmienione w grze (Lua: setSoul,
		# itemData.condition – nadpisania referencji w GameState)
		var ex: Dictionary = (c.extra as Dictionary).duplicate()
		var ov: Dictionary = state.refs.get(String(c.sid), {})
		if ov.has("soul"):
			ex["soul"] = ov.soul
		if ov.has("health"):
			ex["health"] = ov.health
		g[0] = inventory.ref_stack_id(g[0], ex)
	var tok: String = lua_host._alias(String(c.sid)) if lua_host != null and lua_host.enabled else ""
	if inventory.add(PLAYER, {}, g[0], g[1], true, tok) and tok != "":
		lua_host.item_picked_up(tok, PLAYER)
	if main_scripts != null:
		main_scripts.item_to_player(String(c.sid), g[0])     # zmienne skryptu przedmiotu idą z nim
	if crime != null:
		crime.item_taken(c.extra, g[0], int(g[1]))
	if String(c.sid).begins_with("dyn#"):
		state.remove_dynamic(c.sid)
	else:
		state.delete_ref(c.sid)
	return {"action": "take", "item": g[0], "count": g[1], "sound": item_sound(g[0], true), "message": ""}          # ActionTake: bez komunikatu (OpenMW pokazuje tylko dźwięk podniesienia)

## Rekord pojemnika (CONT) referencji.
func container_record(base: String) -> Dictionary:
	return records.record("container", base)

## Przeniesienie między pojemnikiem a graczem (w obie strony). Złoto zawsze jako gold_001.
func move(from_sid: String, from_rec: Dictionary, to_sid: String, to_rec: Dictionary, id: String, count: int) -> int:
	var n: int = inventory.transfer(from_sid, from_rec, to_sid, to_rec, id, count)
	if n > 0 and to_sid == PLAYER and from_sid != PLAYER and crime != null:
		crime.container_taken(from_sid, id, n)
	return n

func take_all(sid: String, rec: Dictionary) -> int:
	var total := 0
	for e in inventory.contents(sid, rec):
		total += move(sid, rec, PLAYER, {}, String(e.id), int(e.count))
	return total

## Odłożenie przedmiotu z inwentarza gracza na ziemię przed graczem (komórka wg pozycji): nowa referencja dyn#N.
func drop(id: String, count: int, cell_key: String, mw_pos: Vector3, mw_rot_z := 0.0) -> String:
	var n: int = inventory.remove(PLAYER, {}, id, count)
	if n <= 0:
		return ""
	return state.add_dynamic(id, cell_key, mw_pos, Vector3(0, 0, mw_rot_z), n)
