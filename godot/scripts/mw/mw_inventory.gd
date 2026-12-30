extends RefCounted
## Inwentarze (etap 3): zawartość pojemników, NPC i gracza – jak OpenMW (apps/openmw/mwworld/containerstore.cpp:
## fill/addInitialItem, apps/openmw/mwmechanics/levelledlist.cpp: getLevelledItem).
##
## Zawartość bez zmian w grze = rekord (CONT/NPC_/CREA „inventory”) z rozlosowanymi listami poziomowanymi (LEVI);
## losowanie jest deterministyczne: ziarno rozgrywki (GameState.seed) + sid referencji – ten sam wynik przy każdym
## wczytaniu komórki, bez zapisywania. Po pierwszej zmianie (podniesienie, przełożenie) pełna zawartość trafia do
## GameState.inventories (zapis gry).

const ITEM_FILES := ["weapon", "armor", "clothing", "book", "misc", "apparatus", "lockpick", "probe", "repair", "light",
	"potion", "ingredient"]
# kolejność typów jak w ContainerStore (iteracja: mikstury, aparaty, zbroje, książki, ubrania, składniki, światła,
# wytrychy, różne, sondy, narzędzia, broń)
const TYPE_ORDER := ["potion", "apparatus", "armor", "book", "clothing", "ingredient", "light", "lockpick", "misc",
	"probe", "repair", "weapon"]
const ITEM_EACH := 1          # ESM::ItemLevList::Each
const ITEM_ALL_LEVELS := 2    # ESM::ItemLevList::AllLevels

var records          # obiekt z metodą record(file, id) (MWActorVisual)
var state            # MWGameState
var player_level := 1
var stats := {"resolved": 0, "leveled": 0, "missing": 0}

func _init(records_source, game_state) -> void:
	records = records_source
	state = game_state

## Stan przedmiotu (CellRef::charge OpenMW – wytrzymałość broni i pancerza, użycia wytrychów, sond i narzędzi
## naprawczych): egzemplarz niepełny to osobny stos „id#c:N” (OpenMW nie łączy w stos przedmiotów o różnym stanie);
## stos bez przyrostka – stan pełny. Jak kamień dusz z duszą („id@stworzenie”) – stan w identyfikatorze stosu.
static func base_id(id: String) -> String:
	return id.to_lower().get_slice("#", 0).get_slice("@", 0)

## Stan zapisany w identyfikatorze stosu albo −1 (pełny).
static func charge_of(id: String) -> float:
	var i := id.find("#c:")
	return float(id.substr(i + 3)) if i >= 0 else -1.0

## Identyfikator stosu dla stanu: pełny (charge < 0 albo ≥ max) – bez przyrostka.
static func charged_id(id: String, charge: float, max_charge: float) -> String:
	var b := id.to_lower().get_slice("#", 0)
	if charge < 0.0 or (max_charge > 0.0 and charge >= max_charge):
		return b
	return "%s#c:%d" % [b, int(charge)]

## Osobne stosy tego samego rekordu i stanu (założony przedmiot – InventoryStore::stacks, egzemplarze zużyte –
## ContainerStore::stacks): identyfikator stosu z przyrostkiem „#s:N” (na końcu). Klucz stanu – bez niego.
static func state_key(id: String) -> String:
	var k := id.to_lower()
	var i := k.find("#s:")
	return k.substr(0, i) if i >= 0 else k

## Trwała tożsamość stosu (RefNum w OpenMW – obiekt Lua zostaje ten sam po zużyciu, założeniu i podziale):
## „tok” wpisu, gdy różni się od bieżącego identyfikatora stosu.
static func token_of(e: Dictionary) -> String:
	return String(e.get("tok", e.id))

## Największy stan przedmiotu (getItemMaxHealth): wytrzymałość broni i pancerza, użycia wytrychów, sond, narzędzi.
static func max_charge(rec: Dictionary) -> float:
	return float(rec.get("health", rec.get("uses", 0)))

## Class::hasItemHealth: broń z wytrzymałością (bez amunicji i broni miotanej – WeaponType bez HasHealth), pancerz,
## wytrychy, sondy, narzędzia naprawcze (liczba użyć).
static func has_item_health(kind: String, rec: Dictionary) -> bool:
	return kind in ["armor", "lockpick", "probe", "repair"] or (kind == "weapon" and int(rec.get("weapon_type", 0)) < 11)

## Identyfikator stosu przedmiotu z referencji w świecie: dusza kamienia (XSOL) i stan (INTV – CellRef::getCharge)
## przechodzą do stosu jak w OpenMW (ContainerStore::stacks – różny stan albo dusza: osobne stosy).
func ref_stack_id(base: String, extra: Dictionary) -> String:
	var k := base.to_lower()
	var soul := String(extra.get("soul", "")).to_lower()
	if not soul.is_empty() and k.begins_with("misc_soulgem"):
		k = k + "@" + soul
	var it := item(k)
	if not it.is_empty() and extra.has("health") and has_item_health(String(it.kind), it.rec):
		k = charged_id(k, float(extra.health), max_charge(it.rec))
	return k

## {"kind": plik rekordu, "rec": rekord} albo {} – przedmiot, który może leżeć w inwentarzu.
## Kamień dusz z duszą: „id@stworzenie” (OpenMW: dusza w CellRef; tu – w id, osobny stos jak w OpenMW).
func item(id: String) -> Dictionary:
	_check_rev()
	var hit = _item_memo.get(id)
	if hit != null:
		return (hit as Dictionary).duplicate()       # płytka kopia – jak dotąd nowy słownik dla wołającego
	var out := _item_impl(id)
	if not out.is_empty():                           # brak rekordu nie jest pamiętany (rekord może dopiero powstać)
		if _item_memo.size() > 8192:
			_item_memo.clear()
		_item_memo[id] = out
		return out.duplicate()
	return out

## Wyniki zależne tylko od rekordów: przedmiot wg identyfikatora i zawartość z rekordu (z losowaniem list – to samo
## ziarno daje to samo). Ekwipunek aktora jest odczytywany wiele razy na klatkę (efekty, czary dla Lua, walka), a
## każde rozwiązanie list i 9 magazynów rekordów na przedmiot kosztowało ~0,2 ms na aktora.
var _item_memo := {}
var _base_memo := {}                # sid → [rekord, ziarno, odrodzenie, poziom gracza, zawartość]
var _memo_rev := -1

func _check_rev() -> void:
	var r = records.get("rev") if records != null else 0
	if r == null:
		r = Engine.get_process_frames()       # źródło bez numeru wersji (testy) – ważne w obrębie klatki
	if r != _memo_rev:
		_memo_rev = r
		_item_memo.clear()
		_base_memo.clear()

func _item_impl(id: String) -> Dictionary:
	var k := id.to_lower()
	var base := base_id(k)
	for f in ITEM_FILES:
		var r: Dictionary = records.record(f, base)
		if not r.is_empty():
			var out := {"kind": f, "id": k, "rec": r}
			if k.get_slice("#", 0).contains("@"):
				out["soul"] = k.get_slice("#", 0).get_slice("@", 1)
			if k.contains("#c:"):
				out["charge"] = charge_of(k)
			return out
	return {}

## Bieżący stan egzemplarza (stos „id#c:N” albo pełny wg rekordu).
func item_charge(id: String) -> float:
	var c := charge_of(id)
	if c >= 0.0:
		return c
	var it := item(id)
	return max_charge(it.rec) if not it.is_empty() else 0.0

func is_item(id: String) -> bool:
	return not item(id).is_empty()

## Losowanie OpenMW: rollDice(n) = całkowita z [0, n), roll0to99 = rollDice(100).
static func _dice(rng: RandomNumberGenerator, n: int) -> int:
	return rng.randi_range(0, n - 1) if n > 0 else 0

## getLevelledItem: id przedmiotu albo "" (szansa „brak”, brak kandydatów na tym poziomie, nieistniejący przedmiot).
func leveled_item(list: Dictionary, rng: RandomNumberGenerator, level: int, depth := 0) -> String:
	if depth > 16:
		return ""
	if _dice(rng, 100) < int(list.get("chance_none", 0)):
		return ""
	var items: Array = list.get("items", [])
	var highest := 0
	for it in items:
		var lv := int(it.get("level", 0))
		if lv > highest and lv <= level:
			highest = lv
	var all_levels := (int(list.get("flags", 0)) & ITEM_ALL_LEVELS) != 0
	var cand := []
	for it in items:
		var lv := int(it.get("level", 0))
		if level >= lv and (all_levels or lv == highest):
			cand.append(String(it.get("id", "")).to_lower())
	if cand.is_empty():
		return ""
	var pick: String = cand[_dice(rng, cand.size())]
	var nested: Dictionary = records.record("leveleditem", pick)
	if not nested.is_empty():
		return leveled_item(nested, rng, level, depth + 1)
	if not is_item(pick):
		stats.missing += 1
		return ""
	return pick

func _rng_for(sid: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%s" % [int(state.seed) if state != null else 0, sid])
	var gen := int((state.respawn.get("gen", {}) as Dictionary).get(sid, 0)) if state != null and state.get("respawn") is Dictionary else 0
	if gen > 0:                                    # odrodzony aktor albo pojemnik (mw_respawn.gd) – nowe losowanie
		rng.seed = hash("%d|%s|%d" % [int(state.seed), sid, gen])
	return rng

## ContainerStore::stacks: przedmioty ze skryptem nigdy nie łączą się w stos – każda dodana porcja (wpis NPCO
## rekordu, podniesiona referencja, przełożona część) to osobny stos. Wpis inwentarza trzyma wtedy „parts”: liczby
## sztuk kolejnych stosów (suma = count).
func is_scripted(id: String) -> bool:
	var it := item(id)
	return not it.is_empty() and not String(it.rec.get("script", "")).is_empty()

## ContainerStore::addImp: dołożenie do pasującego stosu (nie do założonego – worn, nie do zużytego) albo nowy stos.
## tok – tożsamość przenoszonego obiektu (nowy stos ją zachowuje). → wpis
func _put(out: Array, id: String, count: int, worn := {}, tok := "") -> Dictionary:
	var k := state_key(id)
	if count > 0 and is_scripted(k):
		for e in out:
			if e.id == k:
				var parts := stacks_of(e)
				e.count += count
				parts.append(count)
				e["parts"] = parts
				return e
		var ne := _new_entry(out, k, count, tok)
		ne["parts"] = [count]
		return ne
	if charge_of(k) < 0.0:
		for e in out:
			if state_key(String(e.id)) == k and not worn.has(String(e.id)):
				e.count += count
				if e.has("parts"):
					e["parts"] = stacks_of(e)
				return e
	return _new_entry(out, k, count, tok)

static func _new_entry(out: Array, k: String, count: int, tok := "") -> Dictionary:
	var ids := {}
	var toks := {}
	for e in out:
		ids[String(e.id)] = true
		toks[token_of(e)] = true
	var id := _free_name(k, ids)
	var t := tok if not tok.is_empty() and not toks.has(tok) else _free_name(id, toks)
	var ne := {"id": id, "count": count}
	if t != id:
		ne["tok"] = t
	out.append(ne)
	return ne

static func _free_name(k: String, used: Dictionary) -> String:
	if not used.has(k):
		return k
	var b := state_key(k)
	var n := 1
	while used.has("%s#s:%d" % [b, n]):
		n += 1
	return "%s#s:%d" % [b, n]

static func _rename(e: Dictionary, id: String) -> void:
	var t := token_of(e)
	e["id"] = id
	if t == id:
		e.erase("tok")
	else:
		e["tok"] = t

## Ekwipunek aktora ustawiony jawnie: słownik slot → identyfikator (gracz: character.equipment[slot].id, NPC:
## equip_set). NPC z doborem automatycznym – pusty (ekwipunek liczony z zawartości).
func _worn_slots(sid: String) -> Dictionary:
	if state == null:
		return {}
	if sid == "player":
		var eq = (state.get("player").get("character", {}) as Dictionary).get("equipment") if state.get("player") is Dictionary else null
		return eq if eq is Dictionary else {}
	if state.get("actors") is Dictionary and state.actors.has(sid):
		var es = (state.actors[sid] as Dictionary).get("equip_set")
		return es if es is Dictionary else {}
	return {}

func _worn_ids(sid: String) -> Dictionary:
	var out := {}
	var ws := _worn_slots(sid)
	for sl in ws:
		out[String(ws[sl].get("id", "")) if ws[sl] is Dictionary else String(ws[sl])] = sl
	return out

func _set_worn(sid: String, slot, id: String) -> void:
	var ws := _worn_slots(sid)
	if ws[slot] is Dictionary:
		ws[slot]["id"] = id
	else:
		ws[slot] = id

## Class::getEquipmentSlots(…).second: amunicja i broń miotana zostają w stosie po założeniu.
func _stays_stacked(id: String) -> bool:
	var it := item(id)
	return not it.is_empty() and String(it.kind) == "weapon" and int(it.rec.get("weapon_type", 0)) >= 11

## Wpis stosu: dokładny identyfikator, a gdy stos zmienił nazwę (założenie, zdjęcie) – niezałożony stos tego stanu,
## potem dowolny; "" – brak.
func resolve_id(sid: String, items: Array, id: String) -> String:
	var k := id.to_lower()
	for e in items:
		if e.id == k and int(e.count) > 0:
			return k
	var st := state_key(k)
	var worn := _worn_ids(sid)
	var any := ""
	for e in items:
		if state_key(String(e.id)) == st and int(e.count) > 0:
			if not worn.has(String(e.id)):
				return String(e.id)
			if any.is_empty():
				any = String(e.id)
	return any

## Sloty, w których setEquipment (po recordId albo tym samym obiekcie) powtórzył sztukę z wcześniejszego slotu: w OpenMW
## findInInventory zwraca wtedy już założony obiekt i oba sloty wskazują jedną sztukę.
func same_slots(sid: String) -> Array:
	var ws := _worn_slots(sid)
	var marked := []
	if sid == "player":
		for s in ws:
			if ws[s] is Dictionary and bool((ws[s] as Dictionary).get("same", false)):
				marked.append(str(s))
	elif state != null and state.get("actors") is Dictionary and state.actors.get(sid) is Dictionary:
		for s in (state.actors[sid] as Dictionary).get("equip_same", []):
			if ws.has(str(s)):
				marked.append(str(s))
	if marked.is_empty():
		return marked
	var main_ids := {}                          # pierwszy slot zdjęty – drugi trzyma już zwykłą sztukę
	for s in ws:
		if not str(s) in marked:
			main_ids[_worn_id(ws[s])] = true
	return marked.filter(func(s): return main_ids.has(_worn_id(ws[s])))

static func _worn_id(v) -> String:
	return String(v.get("id", "")) if v is Dictionary else String(v)

## Stosy po zmianie ekwipunku albo zawartości: InventoryStore::equip (unstack – założona sztuka osobno, reszta
## w nowym stosie) i unequipSlot (restack – zdjęty przedmiot wraca do pasującego stosu, jego obiekt znika).
func sync_stacks(sid: String) -> void:
	if state == null or not state.has_inventory(sid):
		return
	var items := (state.inventory(sid) as Array).duplicate(true)
	var changed := false
	var ws := _worn_slots(sid)
	var same := same_slots(sid)
	for sl in ws.keys():
		if str(sl) in same:
			continue
		var wid := String(ws[sl].get("id", "")) if ws[sl] is Dictionary else String(ws[sl])
		for e in items:
			if e.id == wid and int(e.count) > 1 and not is_scripted(wid) and not _stays_stacked(wid):
				var rest := int(e.count) - 1
				e["count"] = 1
				var ids := {}
				for x in items:
					ids[String(x.id)] = true
				var nid := _free_name(wid, ids)
				_rename(e, nid)
				_move_charge(sid, wid, nid)
				_set_worn(sid, sl, nid)
				for sl2 in same:                    # drugi slot z tą samą sztuką
					if ws.has(sl2) and _worn_id(ws[sl2]) == wid:
						_set_worn(sid, sl2, nid)
				var ne := _new_entry(items, wid, rest)
				if bool(e.get("restock", false)):
					ne["restock"] = true
					e.erase("restock")
				changed = true
				break
	var worn := _worn_ids(sid)
	var first := {}
	for e in items:
		var is_worn: bool = worn.has(String(e.id))
		var k := state_key(String(e.id))
		if not is_worn and charge_of(k) < 0.0 and int(e.count) > 0 and not _charge_used(sid, String(e.id)):
			if first.has(k):
				if is_scripted(k):
					continue
				var keep: Dictionary = first[k]
				var gone: Dictionary = e
				if bool(keep.get("worn", false)) and not bool(e.get("worn", false)):
					keep = e
					gone = first[k]
					first[k] = e
				keep["count"] = int(keep.count) + int(gone.count)
				if bool(gone.get("restock", false)):
					keep["restock"] = true
				gone["count"] = 0
				changed = true
			else:
				first[k] = e
	for e in items:
		var w: bool = worn.has(String(e.id))
		if bool(e.get("worn", false)) != w:
			changed = true
			if w:
				e["worn"] = true
			else:
				e.erase("worn")
	items = items.filter(func(e): return int(e.count) != 0)
	# jedyny stos danego stanu nosi identyfikator bez przyrostka
	var num := {}
	for e in items:
		var k2 := state_key(String(e.id))
		num[k2] = int(num.get(k2, 0)) + 1
	for e in items:
		var old := String(e.id)
		var k3 := state_key(old)
		if old != k3 and int(num[k3]) == 1:
			_rename(e, k3)
			_move_charge(sid, old, k3)
			for sl in ws.keys():
				if (String(ws[sl].get("id", "")) if ws[sl] is Dictionary else String(ws[sl])) == old:
					_set_worn(sid, sl, k3)
			changed = true
	if changed:
		state.set_inventory(sid, items)

func _charges(sid: String) -> Dictionary:
	var st = (state.get("player").get("character", {}) if state.get("player") is Dictionary else {}) if sid == "player" \
		else (state.actors.get(sid, {}) if state.get("actors") is Dictionary else {})
	var c = st.get("item_charge") if st is Dictionary else null
	return c if c is Dictionary else {}

func _charge_used(sid: String, id: String) -> bool:
	return _charges(sid).has(id)

func _move_charge(sid: String, from_id: String, to_id: String) -> void:
	var c := _charges(sid)
	if c.has(from_id):
		c[to_id] = c[from_id]
		c.erase(from_id)

## Zmiana stanu jednej sztuki stosu (CellRef::setCharge, setSoul): ten sam obiekt – tożsamość i miejsce ekwipunku
## zostają; ze stosu > 1 wydzielana jest jedna sztuka. → identyfikator zmienionego stosu
func change_state(sid: String, rec: Dictionary, id: String, new_state: String) -> String:
	var items := contents(sid, rec)
	var k := resolve_id(sid, items, id)
	if k.is_empty() or state_key(k) == state_key(new_state):
		return k
	var worn := _worn_ids(sid)
	for e in items:
		if e.id != k:
			continue
		var changed := e as Dictionary
		if int(e.count) > 1:
			_take(e, 1)
			changed = _new_entry(items, state_key(new_state), 1)
		else:
			var ids := {}
			for x in items:
				if x != e:
					ids[String(x.id)] = true
			_rename(e, _free_name(state_key(new_state), ids))
			_move_charge(sid, k, String(e.id))
		if worn.has(k):
			_set_worn(sid, worn[k], String(changed.id))
		var tok := token_of(changed)
		state.set_inventory(sid, items)
		sync_stacks(sid)
		for x in state.inventory(sid):
			if token_of(x) == tok:
				return String(x.id)
		return resolve_id(sid, state.inventory(sid), new_state)
	return k

## Odjęcie n sztuk z wpisu; stosy (parts) ubywają od ostatniego (najnowszego).
static func _take(e: Dictionary, n: int) -> void:
	var parts := stacks_of(e) if e.has("parts") else []
	e.count -= n
	if e.has("parts"):
		var left := n
		while left > 0 and not parts.is_empty():
			var last := int(parts[-1])
			if last <= left:
				left -= last
				parts.pop_back()
			else:
				parts[-1] = last - left
				left = 0
		e["parts"] = parts

## Liczby sztuk stosów wpisu (parts uzgodnione z count; bez parts – jeden stos).
static func stacks_of(e: Dictionary) -> Array:
	var c := int(e.get("count", 0))
	if not e.has("parts"):
		return [c] if c > 0 else []
	var out := []
	var sum := 0
	for p in e.parts:
		var n := mini(int(p), c - sum)
		if n > 0:
			out.append(n)
			sum += n
	if sum < c:
		out.append(c - sum)
	return out

## addInitialItem: listy z flagą „każdy” i liczbą > 1 losowane osobno dla każdej sztuki (znak liczby zostaje);
## zagnieżdżone listy rozwiązywane do przedmiotu. Liczba ujemna – stos uzupełniany (restocking, CellRef::getCount(false)
## < 0): wpis z „restock” (ContainerStore::addItems/subtractItems zachowują znak przy łączeniu stosów).
func _add_initial(out: Array, id: String, count: int, rng: RandomNumberGenerator, top := true) -> void:
	if count == 0:
		return
	var k := id.to_lower()
	var lev: Dictionary = records.record("leveleditem", k)
	if not lev.is_empty():
		stats.leveled += 1
		if top and absi(count) > 1 and (int(lev.get("flags", 0)) & ITEM_EACH) != 0:
			for i in absi(count):
				_add_initial(out, k, 1 if count > 0 else -1, rng, true)
			return
		var pick := leveled_item(lev, rng, player_level)
		if not pick.is_empty():
			_add_initial(out, pick, count, rng, false)
		return
	if not is_item(k):
		stats.missing += 1
		return
	if is_scripted(k):
		for i in absi(count):                     # po jednej sztuce, żeby nie powstał stos rzeczy ze skryptem
			_put(out, k, 1)
	else:
		_put(out, k, absi(count))
	if count < 0:
		for e in out:
			if e.id == k:
				e["restock"] = true

## Stos uzupełniany u kupca (Item.isRestocking: CellRef::getCount(false) < 0).
static func is_restocking(e: Dictionary) -> bool:
	return bool(e.get("restock", false))

## Zawartość z rekordu (bez zmian z gry) – deterministyczna dla danego sid i ziarna.
func base_contents(rec: Dictionary, sid: String) -> Array:
	return _base_ro(rec, sid).duplicate(true)

## Zawartość z rekordu bez kopii – tylko do odczytu.
func _base_ro(rec: Dictionary, sid: String) -> Array:
	_check_rev()
	var seed_ := int(state.seed) if state != null else 0
	var gen := int((state.respawn.get("gen", {}) as Dictionary).get(sid, 0)) if state != null and state.get("respawn") is Dictionary else 0
	var m = _base_memo.get(sid)
	if m != null and is_same(m[0], rec) and m[1] == seed_ and m[2] == gen and m[3] == player_level:
		return m[4]
	var out := _base_contents_impl(rec, sid)
	if _base_memo.size() > 4096:
		_base_memo.clear()
	_base_memo[sid] = [rec, seed_, gen, player_level, out]
	return out

func _base_contents_impl(rec: Dictionary, sid: String) -> Array:
	var out := []
	var rng := _rng_for(sid)
	for e in rec.get("inventory", []):
		_add_initial(out, String(e.get("item", "")), int(e.get("count", 1)), rng)
	stats.resolved += 1
	return out

## ContainerStore::fillNonRandom: pojemnik nierozwiązany (nieotwierany) – tylko przedmioty stałe, bez list poziomowanych.
func unresolved_contents(rec: Dictionary) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	for e in rec.get("inventory", []):
		if records.record("leveleditem", String(e.get("item", "")).to_lower()).is_empty():
			_add_initial(out, String(e.get("item", "")), int(e.get("count", 1)), rng)
	return out

## Bieżąca zawartość: stan gry albo rekord.
func contents(sid: String, rec: Dictionary) -> Array:
	if state != null and state.has_inventory(sid):
		return (state.inventory(sid) as Array).duplicate(true)
	return base_contents(rec, sid)

## Bieżąca zawartość bez kopii – tylko do odczytu (ekwipunek liczony wiele razy na klatkę).
func contents_ro(sid: String, rec: Dictionary) -> Array:
	if state != null and state.has_inventory(sid):
		return state.inventory(sid)
	return _base_ro(rec, sid)

## Class::showsInInventory: światła bez flagi Carry i szata wilkołaka nie są przedmiotami ekwipunku.
func shows_in_inventory(id: String) -> bool:
	var it := item(id)
	if it.is_empty() or String(it.id) == "werewolfrobe":
		return false
	return String(it.kind) != "light" or bool((it.rec as Dictionary).get("carry", false))

## ContainerStore::hasVisibleItems
func has_visible_items(sid: String, rec: Dictionary) -> bool:
	return contents(sid, rec).any(func(e): return int(e.count) > 0 and shows_in_inventory(String(e.id)))

## Przedmioty posortowane jak w ContainerStore (wg typu, w obrębie typu – kolejność w inwentarzu).
func ordered(items: Array) -> Array:
	var out := []
	for t in TYPE_ORDER:
		for e in items:
			var it := item(String(e.id))
			if not it.is_empty() and it.kind == t:
				out.append({"kind": t, "id": it.id, "rec": it.rec, "count": int(e.count)})
	return out

## Przenosi count sztuk id z jednego inwentarza do drugiego (oba trafiają do GameState). Zwraca przeniesioną liczbę.
## trading: handel (ContainerItemModel::removeItem z mTrading) – stos uzupełniany kupca nie ubywa.
func transfer(from_sid: String, from_rec: Dictionary, to_sid: String, to_rec: Dictionary, id: String, count: int, trading := false) -> int:
	var src := contents(from_sid, from_rec)
	var dst := contents(to_sid, to_rec)
	var k := resolve_id(from_sid, src, id)
	var moved := 0
	var tok := ""
	for e in src:
		if e.id == k:
			moved = mini(count, int(e.count))
			if not (trading and is_restocking(e)):
				if moved == int(e.count) and e.has("tok"):
					tok = token_of(e)                # cały stos: ten sam obiekt w nowym miejscu
				_take(e, moved)
			break
	if moved <= 0:
		return 0
	_put(dst, k, moved, _worn_ids(to_sid), tok)
	state.set_inventory(from_sid, src)
	state.set_inventory(to_sid, dst)
	sync_stacks(from_sid)
	sync_stacks(to_sid)
	return moved

## Ekwipunek aktora ustawiony w grze zamiast doboru automatycznego: equip_set (Lua setEquipment albo zmiana
## inwentarza bez autoEquip – InventoryStore::mSlots trwa, dopóki autoEquip nie przeliczy go od nowa) i equip_override
## (Equip ze skryptu, broń wybrana przez AI; pusty identyfikator – slot zdjęty). Tylko przedmioty, które aktor ma.
func equip_state(sid: String, slots: Dictionary, items: Array) -> Dictionary:
	var st = state.actors.get(sid) if state != null and state.get("actors") is Dictionary else null
	if not st is Dictionary or not (st.has("equip_set") or st.has("equip_override")):
		return slots
	var have := {}
	for e in items:
		have[String(e.id).to_lower()] = int(e.count)
	var out := slots
	var eset = st.get("equip_set")
	if eset is Dictionary:
		out = {}
		for sk in eset:
			_put_slot(out, int(sk), String(eset[sk]), have)
	var ov = st.get("equip_override")
	if ov is Dictionary:
		out = out.duplicate()
		for sk in ov:
			if String(ov[sk]).is_empty():
				out.erase(int(sk))
			else:
				_put_slot(out, int(sk), String(ov[sk]), have)
	return out

func _put_slot(out: Dictionary, slot: int, id: String, have: Dictionary) -> void:
	if int(have.get(id, 0)) <= 0:
		return
	var it := item(id)
	if not it.is_empty():
		out[slot] = {"id": id, "kind": it.kind, "rec": it.rec}

## auto_equip: InventoryStore::add(…, allowAutoEquip) – dodanie zbroi/ubrania NPC przelicza ekwipunek od nowa
## (autoEquip), więc jawnie ustawiony ekwipunek (state.actors[sid].equip_set) przestaje obowiązywać.
## Lua (moveInto) dodaje bez autoEquip.
## tok – tożsamość dodawanego obiektu; → czy powstał z nią nowy stos (dołożenie do istniejącego – obiekt znika).
func add(sid: String, rec: Dictionary, id: String, count: int, auto_equip := true, tok := "") -> bool:
	if id.to_lower().get_slice("#", 0) == "gold_001":
		tok = ""                                         # addImp: złoto to zawsze nowy obiekt gold_001 (ManualRef)
	var items := contents(sid, rec)
	var e := _put(items, id, count, _worn_ids(sid), tok)
	var kept := not tok.is_empty() and token_of(e) == tok
	state.set_inventory(sid, items)
	if auto_equip and sid != "player" and state.get("actors") is Dictionary and state.actors.has(sid) \
			and String(item(id).get("kind", "")) in ["armor", "clothing"]:
		(state.actors[sid] as Dictionary).erase("equip_set")
	sync_stacks(sid)
	return kept

## Usuwa do count sztuk; zwraca usuniętą liczbę.
func remove(sid: String, rec: Dictionary, id: String, count: int) -> int:
	var items := contents(sid, rec)
	var k := resolve_id(sid, items, id)
	for e in items:
		if e.id == k:
			var n := mini(count, int(e.count))
			_take(e, n)
			state.set_inventory(sid, items)
			return n
	return 0

## Jak remove, ale z porcji index przedmiotu ze skryptem (osobny stos w OpenMW).
func remove_part(sid: String, rec: Dictionary, id: String, count: int, index: int) -> int:
	var items := contents(sid, rec)
	var k := resolve_id(sid, items, id)
	for e in items:
		if e.id == k:
			var parts := stacks_of(e)
			if index < 0 or index >= parts.size():
				return 0
			var n := mini(count, int(parts[index]))
			parts[index] = int(parts[index]) - n
			e["count"] = int(e.count) - n
			if index == 0 and int(parts[0]) <= 0:
				e.erase("tok")                       # tożsamość wpisu należała do zabranej porcji
			e["parts"] = parts.filter(func(p): return int(p) > 0)
			state.set_inventory(sid, items)
			return n
	return 0

func count_of(sid: String, rec: Dictionary, id: String) -> int:
	var items := contents(sid, rec)
	var k := resolve_id(sid, items, id)
	for e in items:
		if e.id == k:
			return int(e.count)
	return 0

## ContainerStore::count(RefId): suma wszystkich stosów rekordu – także zużytych, założonych i kamieni z duszą.
func count_record(sid: String, rec: Dictionary, id: String) -> int:
	var b := id.to_lower()
	if b.contains("@") or b.contains("#"):
		return count_of(sid, rec, id)
	var n := 0
	for e in contents_ro(sid, rec):
		if int(e.count) > 0 and base_id(String(e.id)) == b:
			n += int(e.count)
	return n

func total_weight(items: Array) -> float:
	var w := 0.0
	for e in items:
		var it := item(String(e.id))
		if not it.is_empty():
			w += float(it.rec.get("weight", 0.0)) * int(e.count)
	return w
