extends RefCounted
## AiCombat: wybór akcji i walka aktora sterowanego przez AI (OpenMW: mwmechanics/aicombat.cpp, aicombataction.cpp,
## spellpriority.cpp, weaponpriority.cpp). Akcja: {"kind": "melee"|"ranged"|"spell"|"enchant"|"potion"|"flee",
## "spell", "item", "weapon" (opis broni), "ranged" (isRanged – cofanie i celowanie z wyprzedzeniem), "range", "cooldown"}.
## Stan (AiCombatStorage) – w słowniku aktora ai._rt(n). Położenia i odległości w jednostkach Morrowinda.

const UNITS := MWCoords.UNITS_PER_METER
const RT_SELF := 0
const RT_TOUCH := 1
const RT_TARGET := 2
const REACTION := 0.25                       # AI_REACTION_TIME
const TORSO := 0.75                          # Constants::TorsoHeight
const FLEE_NONE := 0
const FLEE_IDLE := 1
const FLEE_BLIND := 2
const FLEE_DEST := 3
const SLOT_RIGHT := 16
const SLOT_LEFT := 17
const SLOT_AMMO := 18

var _ai: WeakRef                             # MWAi (właściciel) – słabo, bez cyklu odwołań
var ai:
	get: return _ai.get_ref()
var main
var hit_attempt := {}                        # sid ofiary → sid ostatniego atakującego (CreatureStats::mHitAttemptActor)

func _init(owner) -> void:
	_ai = weakref(owner)
	main = owner.main

func _g(id: String, def: float) -> float:
	return float(ai._gmst(id, def))

# --- pomocnicze --------------------------------------------------------------------------------------------

static func _has_inventory(f: Dictionary) -> bool:
	return f.kind != "creature" or bool(f.rec.get("weapon_and_shield", false))

func _fx(f: Dictionary, id: int) -> float:
	return float(main.combat.magic_effect(f, id))

func _helpless(f: Dictionary) -> bool:
	return _fx(f, 45) > 0.0 or main.combat.knocked_down(f)

## CreatureStats::getDrawState: 0 nic, 1 broń, 2 czar.
func _draw_state(f: Dictionary) -> int:
	if f.kind == "player":
		return 2 if bool(main.get("magic_ready")) else (1 if bool(main.get("weapon_drawn")) else 0)
	return ai.draw_state(f.node) if f.get("node") != null else 0

## World::isUnderwater(aktor, część wysokości).
static func _underwater(n, ratio: float) -> bool:
	if n == null or not "water_level" in n or float(n.water_level) == -INF:
		return false
	return float(n.global_position.y) + ratio * float(n.height) < float(n.water_level)

static func _swimming(n) -> bool:
	return _underwater(n, float(n.swim_height_scale)) if n != null and "swim_height_scale" in n else false

static func _half_height(n) -> float:
	return (float(n.height) if n != null and n.get("height") != null else 1.85) * 0.5 * UNITS

func _pos(n: Node3D) -> Vector3:
	return MWCoords.godot_to_mw(n.global_position)

## getDistanceMinusHalfExtents (minus_z: bez składowej pionowej) / getDistanceToBounds.
func _distance(a: Node3D, b: Node3D, minus_z := false) -> float:
	var pa := _pos(a)
	var pb := _pos(b)
	var d := pa.distance_to(pb)
	if minus_z:
		d -= absf(pa.z - pb.z)
	return d - ai.half_width(a) - ai.half_width(b)

static func range_types(effects: Array) -> int:
	var t := 0
	for e in effects:
		t |= 1 << clampi(int(e.get("range", 0)), 0, 2)
	return t

## suggestCombatRange: dotyk – fCombatDistance, inaczej 4 × fCombatDistance × max(2, fHandToHandReach).
func _suggest_range(types: int) -> float:
	var d := _g("fCombatDistance", 128.0)
	if types & (1 << RT_TOUCH):
		return d
	return d * maxf(2.0, _g("fHandToHandReach", 1.0)) * 4.0

func _items(f: Dictionary) -> Array:
	if f.kind == "player":
		return main.interaction.inventory.contents("player", {})
	return main.interaction.inventory.contents(String(f.sid), f.rec)

## Opis broni (jak MWCombat.weapon) dla wpisu ekwipunku; założona – ze stanem slotu.
func _weapon_entry(id: String, eq: Dictionary) -> Dictionary:
	for s in [SLOT_RIGHT, SLOT_AMMO]:
		if eq.has(s) and String(eq[s].id) == id:
			return eq[s]
	var it: Dictionary = main.interaction.inventory.item(id)
	return {"id": id, "kind": it.kind, "rec": it.rec, "health": float(main.interaction.inventory.charge_of(id))}

# --- ocena czarów i przedmiotów (spellpriority.cpp) ----------------------------------------------------------

## numEffectsToDispel: działające efekty czarów (bez mikstur i przedmiotów) dłuższe niż 3 s albo wskazany efekt.
func _to_dispel(f: Dictionary, filter := -1, negative := true) -> int:
	var n := 0
	for sp in main.magic.active(f):
		if filter < 0:
			var r: Dictionary = main.builder.actors.record("spell", String(sp.get("id", "")).to_lower())
			if r.is_empty() or int(r.get("spell_type", 0)) != 0:
				continue
		for e in sp.get("effects", []):
			var id := int(e.get("effect", -1))
			if (filter >= 0 and id != filter) or float(e.get("duration", 0.0)) <= 3.0:
				continue
			if negative == bool(main.magic.effect(id).get("harmful", false)):
				n += 1
	return n

func _spell_active(caster_sid: String, target: Dictionary, id: String) -> bool:
	for sp in main.magic.all_active(target):
		if String(sp.get("id", "")).to_lower() == id and String(sp.get("caster", "")) == caster_sid:
			return true
	return false

func _spell_duration(target: Dictionary, id: String) -> float:
	var d := 0.0
	for sp in main.magic.all_active(target):
		if String(sp.get("id", "")).to_lower() == id:
			for e in sp.get("effects", []):
				d = maxf(d, float(e.get("duration", 0.0)))
	return d

func _restore_magicka_priority(f: Dictionary) -> float:
	var cur: float = main.magic.magicka(f)
	var mx: float = main.magic.max_magicka(f)
	for sid in main.magic.actor_spells(f):
		var sp: Dictionary = main.builder.actors.record("spell", String(sid))
		if int(sp.get("spell_type", -1)) != 0:
			continue
		var cost: int = main.magic.spell_cost(sp)
		if cost > cur and cost < mx:
			return 2.0
	return 0.0

# efekty bez znaczenia w walce (rateEffect → 0)
const USELESS := {58: 1, 63: 1, 62: 1, 49: 1, 50: 1, 51: 1, 52: 1, 53: 1, 54: 1, 55: 1, 56: 1, 44: 1, 64: 1, 65: 1, 66: 1, 59: 1,
	60: 1, 61: 1, 9: 1, 0: 1, 1: 1, 2: 1, 11: 1, 41: 1, 12: 1, 13: 1, 101: 1, 32: 1, 33: 1, 34: 1, 69: 1, 70: 1, 71: 1, 95: 1, 94: 1,
	96: 1, 39: 1, 43: 1, 133: 1, 136: 1, 126: 1, 100: 1, 118: 1, 119: 1,
	74: 1, 78: 1, 90: 1, 91: 1, 93: 1, 98: 1, 99: 1, 97: 1, 92: 1, 67: 1, 68: 1,
	79: 1, 80: 1, 81: 1, 82: 1, 83: 1, 84: 1, 117: 1, 10: 1}
const ATTRIBUTE_PRIORITY := [1.0, 0.5, 0.6, 0.7, 0.5, 0.8, 0.7, 0.3]
const BOUND_WEAPONS := {120: 22, 121: 5, 122: 4, 123: 6, 124: 7, 125: 23}     # efekt → umiejętność
const BOUND_ARMOR := [126, 127, 128, 129, 130, 131]
const ARMOR_SLOTS := [17, 1, 2, 3, 5, 6, 0, 4, 7]

## rateEffect: przydatność efektu dla aktora f wobec wroga ef ({} – brak wroga, mikstury).
func rate_effect(e: Dictionary, f: Dictionary, ef: Dictionary) -> float:
	var id := int(e.get("effect", -1))
	if USELESS.has(id):
		return 0.0
	var rating := 1.0
	var no_enemy := ef.is_empty()
	var magn := (float(e.get("min", 0)) + float(e.get("max", 0))) / 2.0
	var self_range := int(e.get("range", 0)) == RT_SELF
	match id:
		47:
			if no_enemy or _helpless(ef) or _draw_state(ef) != 1:
				return 0.0
		48:
			if no_enemy or _fx(ef, 46) > 0.0 or _helpless(ef) or _draw_state(ef) != 2:
				return 0.0
		46:
			if no_enemy or _helpless(ef) or _draw_state(ef) != 2:
				return 0.0
		7:
			if no_enemy or not _has_inventory(ef):
				return 0.0
			var over := _over_capacity(ef)
			if over > 0.0 or magn <= -over:
				return 0.0
			rating *= 3.0
		8:
			if not _has_inventory(f):
				return 0.0
			var over2 := _over_capacity(f)
			if over2 <= 0.0 or magn < over2:
				return 0.0
			rating *= 3.0
		128, 129:
			if f.kind == "creature" or bool(main.builder.actors.record("race", String(f.rec.get("race", ""))).get("beast", false)):
				return 0.0
		130:
			if not _has_inventory(f):
				return 0.0
			if f.kind == "creature":
				var one := false
				for it in _items(f):
					var r: Dictionary = main.interaction.inventory.item(String(it.id))
					if r.get("kind", "") == "weapon" and main.combat.item_health(_weapon_entry(String(it.id), {})) > 0.0 \
							and not int(r.rec.get("weapon_type", 0)) in [2, 4, 5, 6, 8, 9, 10]:
						one = true
						break
				if not one:
					return 0.0
		127, 131:
			if f.kind == "creature":
				return 0.0
		40:
			rating *= _g("fCombatInvisoMult", 0.2)     # 0.52: Kameleon ma wartość, Niewidzialność – nadal żadnej
		87:
			if not no_enemy and main.magic.magicka(ef) <= 0.0:
				rating = 0.5 * _restore_magicka_priority(f)
		75, 76, 77:
			if self_range:
				rating = _rate_restore(id, f, magn * maxf(1.0, float(e.get("duration", 0))))
		57:
			var diff := 0
			if self_range:
				diff = _to_dispel(f) - _to_dispel(f, -1, false)
			else:
				if no_enemy:
					return 0.0
				diff = _to_dispel(ef, -1, false) - _to_dispel(ef)
				rating = -1.0
			if diff <= 0:
				return 0.0
			rating *= diff / 5.0
		73:
			return 1001.0 * _to_dispel(f, 45)
		72:
			return 1001.0 * _to_dispel(f, 27)
		38:
			if no_enemy or not _has_inventory(ef) or not _wears_armor(ef):
				return 0.0
		37:
			if no_enemy or not _has_inventory(ef) or main.combat.weapon(ef).is_empty():
				return 0.0
		85, 22, 17:
			var a := int(e.get("attribute", -1))
			if a >= 0 and a < main.character.n_attrs():
				if not no_enemy and float(main.combat.attributes(ef)[a]) <= 0.0:
					return 0.0
				rating *= float(ATTRIBUTE_PRIORITY[a])
		89, 26, 21:
			if no_enemy or ef.kind == "creature" or float(main.combat.skill(ef, int(e.get("skill", 0)))) <= 0.0:
				return 0.0
	if main.magic.SUMMONS.has(id):
		if not (main.magic.holder(f).get("summons", {}) as Dictionary).is_empty():
			return 0.0
		rating = 3.0
	elif BOUND_WEAPONS.has(id):
		rating = 2.0
		for b in BOUND_WEAPONS:
			if _fx(f, b) > 0.0 and (b != 125 or id == b or float(rate_ammo(f, ef, 12)[0]) <= 0.0):
				return 0.0
		if id == 125 and float(rate_ammo(f, ef, 12)[0]) <= 0.0:
			return 0.0
		rating *= (50.0 + float(main.combat.skill(f, int(BOUND_WEAPONS[id])))) / 100.0
	elif id in BOUND_ARMOR:
		rating = 2.0
		if _fx(f, id) > 0.0:
			return 0.0
	if int(e.get("range", 0)) == RT_TARGET and (no_enemy or _underwater(f.get("node"), 0.75) or _underwater(ef.get("node"), 0.75)):
		return 0.0
	var mg: Dictionary = main.magic.effect(id)
	if bool(mg.get("harmful", false)):
		if no_enemy:
			return 0.0
		rating *= -1.0
		rating *= 1.0 - minf(main.magic.resistance_attribute(id, main.magic.effects(ef)), 100.0) / 100.0
	if bool(mg.get("no_magnitude", false)) and _fx(ef if bool(mg.get("harmful", false)) else f, id) > 0.0:
		return 0.0
	rating *= float(main.magic.effect_cost(e))
	return rating if self_range else -rating

## Odnowienie zdrowia/magii/kondycji na sobie: ubytek, nadmiar leczenia i ważność cechy.
func _rate_restore(id: int, f: Dictionary, to_heal: float) -> float:
	var cur := 0.0
	var mx := 1.0
	var priority := 0.0
	match id:
		75:
			cur = main.combat.health(f)
			mx = main.combat.max_health(f)
			priority = 4.0
		76:
			cur = main.magic.magicka(f)
			mx = main.magic.max_magicka(f)
			priority = _restore_magicka_priority(f)
		77:
			cur = main.combat.fatigue(f)
			mx = main.combat.max_fatigue(f)
			priority = 2.0
	if mx <= 0.0:
		return 0.0
	var damage := maxf(mx - cur, 0.0)
	var over := 0.0
	var heal := to_heal
	if damage < to_heal and cur > mx * 0.5:
		over = to_heal - damage
		heal = damage
	return (priority - 1.0) / 2.0 * pow(damage / mx + 0.6, priority * 2.0) + priority * (heal - 2.0 * over) / mx - 0.5

func _over_capacity(f: Dictionary) -> float:
	var cap := float(main.combat.attributes(f)[0]) * (5.0 if f.kind == "creature" else _g("fEncumbranceStrMult", 5.0))
	return float(main.magic.encumbrance(f)) - cap

func _wears_armor(f: Dictionary) -> bool:
	var eq: Dictionary = main.combat.equipment(f)
	for s in ARMOR_SLOTS:
		if eq.has(s) and String(eq[s].kind) == "armor":
			return true
	return false

func rate_effects(list: Array, f: Dictionary, ef: Dictionary, use_mult := true) -> float:
	var r := 0.0
	for e in list:
		var x := rate_effect(e, f, ef)
		if use_mult and x != 0.0:
			x *= _g("fAIRangeMagicSpellMult", 5.0) if int(e.get("range", 0)) == RT_TARGET else _g("fAIMagicSpellMult", 3.0)
		r += x
	return r

func rate_spell(id: String, f: Dictionary, ef: Dictionary) -> float:
	var sp: Dictionary = main.builder.actors.record("spell", id)
	if int(sp.get("spell_type", -1)) != 0:
		return 0.0
	var chance: float = main.magic.spell_chance(sp, f, true, true)
	if chance == 0.0:
		return 0.0
	if f.kind == "npc":
		for p in main.builder.actors.record("race", String(f.rec.get("race", ""))).get("powers", []):
			if String(p).to_lower() == id:
				return 0.0                       # czary rasowe pomijane jak w Morrowindzie
	var effs: Array = sp.get("effects", [])
	var t := range_types(effs)
	if (t & (1 << RT_SELF)) and _spell_active(String(f.sid), f, id):
		return 0.0
	if (t & ((1 << RT_TOUCH) | (1 << RT_TARGET))) and not ef.is_empty() and _spell_active(String(f.sid), ef, id):
		return 0.0
	return rate_effects(effs, f, ef) * chance / 100.0

func rate_magic_item(id: String, en: Dictionary, f: Dictionary, ef: Dictionary, eq: Dictionary) -> float:
	var typ := int(en.get("type", -1))
	if typ != 0 and typ != 2:
		return 0.0
	var effs: Array = en.get("effects", [])
	var t := range_types(effs)
	var base: String = main.interaction.inventory.base_id(id)
	if (t & (1 << RT_SELF)) and _spell_duration(f, base) != 0.0:
		return 0.0
	if (t & ((1 << RT_TOUCH) | (1 << RT_TARGET))) and _spell_duration(ef, base) > 3.0:
		return 0.0
	if typ == 0:
		return rate_effects(effs, f, ef)
	if f.kind == "npc":
		var worn := false
		for s in eq:
			worn = worn or String(eq[s].id) == id
		if not worn:
			return 0.0
	if float(main.magic.item_charge(f, id, en)) < float(main.magic.effective_cast_cost(en, f)):
		return 0.0
	return rate_effects(effs, f, ef) * 1.25

# --- ocena broni (weaponpriority.cpp) ------------------------------------------------------------------------

static func _weapon_class(wt: int) -> String:
	if wt in [12, 13]:
		return "ammo"
	if wt == 11:
		return "thrown"
	return "ranged" if wt in [9, 10] else "melee"

func rate_weapon(w: Dictionary, f: Dictionary, ef: Dictionary, type := -1, arrow := 0.0, bolt := 0.0) -> float:
	if ef.is_empty() or String(w.get("kind", "")) != "weapon":
		return 0.0
	var rec: Dictionary = w.rec
	var wt := int(rec.get("weapon_type", 0))
	var cls := _weapon_class(wt)
	if main.interaction.inventory.has_item_health("weapon", rec) and float(main.combat.item_health(w)) == 0.0:
		return 0.0
	if (type != -1 and wt != type) or (type == -1 and cls == "ammo"):
		return 0.0
	var mult := _g("fAIMeleeWeaponMult", 2.0)
	if cls != "melee":
		if _underwater(f.get("node"), 0.75) or _underwater(ef.get("node"), 0.75):
			return 0.0
		if f.get("node") != null and ef.get("node") != null and _distance(f.node, ef.node) >= max_attack_distance(ef):
			mult = _g("fAIRangeMeleeWeaponMult", 5.0)
	var avg := func(k: String) -> float:
		var a: Array = rec.get(k, [0, 0])
		return (float(a[0]) + float(a[1])) / 2.0
	var chop: float = avg.call("chop")
	var rating := chop
	if cls == "thrown":
		rating = chop * 2.0
	elif cls == "melee":
		var slash: float = avg.call("slash")
		var thrust: float = avg.call("thrust")
		var sum := slash + thrust + chop
		rating = (slash * slash + thrust * thrust + chop * chop) / sum if sum != 0.0 else 0.0
	rating = main.combat.adjust_weapon_damage(rating, f, w)
	if cls != "ranged":
		rating = main.combat.resist_normal(ef, w, rating)
		rating = main.combat.werewolf_damage_mult(ef, w, rating)
	else:
		var ar := arrow if wt == 9 else bolt
		rating = rating + ar if ar > 0.0 else 0.0
	var en: Dictionary = main.magic.item_enchantment(w)
	if not en.is_empty() and int(en.get("type", -1)) == 1:
		if cls in ["thrown", "ammo"] or float(main.magic.item_charge(f, String(w.id), en)) >= float(main.magic.effective_cast_cost(en, f)):
			rating += rate_effects(en.get("effects", []), f, ef, false)
	var value := int(main.combat.skill(f, main.combat.weapon_skill(w)))
	if value <= 0:
		return 0.0
	if f.kind == "creature":
		value = int(f.rec.get("combat", 0))
	rating *= clampf(float(main.combat.hit_chance(f, ef, float(value))) / 100.0, 0.01, 1.0)
	if cls != "ammo":
		rating *= float(rec.get("speed", 1.0))
	return rating * mult

## rateAmmo → [ocena, opis najlepszej amunicji typu type (12 strzały, 13 bełty)].
func rate_ammo(f: Dictionary, ef: Dictionary, type: int, items = null, eq = null) -> Array:
	var best := [0.0, {}]
	if not _has_inventory(f) or ef.is_empty():
		return best
	if eq == null:
		eq = main.combat.equipment(f)
	for it in (items if items != null else _items(f)):
		var i: Dictionary = main.interaction.inventory.item(String(it.id))
		if i.get("kind", "") != "weapon" or int(i.rec.get("weapon_type", 0)) != type:
			continue
		var w := _weapon_entry(String(it.id), eq)
		var r := rate_weapon(w, f, ef, type)
		if r > float(best[0]):
			best = [r, w]
	return best

func _vanilla_rate_weapon(w: Dictionary, ammo: Dictionary, f: Dictionary, en: Node3D) -> float:
	if w.is_empty():
		return 0.0
	var sk := float(main.combat.skill(f, main.combat.weapon_skill(w))) * 0.01
	var mm := _g("fAIMeleeWeaponMult", 2.0)
	var cm := mm
	var bonus := 0.0
	if _weapon_class(int(w.rec.get("weapon_type", 0))) != "melee":
		cm = 0.0
		if not ammo.is_empty() and not _swimming(en):
			bonus = float((ammo.rec.get("chop", [0, 0]) as Array)[1])
			cm = _g("fAIRangeMeleeWeaponMult", 5.0)
	var mx := func(k: String) -> float: return float((w.rec.get(k, [0, 0]) as Array)[1])
	return float(main.combat.armor_rating(f)) * _g("fAIMeleeArmorMult", 1.0) \
		+ maxf(maxf((mx.call("chop") + bonus) * sk * cm, mx.call("slash") * sk * mm), mx.call("thrust") * sk * mm)

func _vanilla_rate_spell(sp: Dictionary, f: Dictionary, en: Node3D) -> float:
	var mult := _g("fAIMagicSpellMult", 3.0)
	for e in sp.get("effects", []):
		if int(e.get("range", 0)) == RT_TARGET:
			mult = _g("fAIRangeMagicSpellMult", 5.0) if not _swimming(en) else 0.0
			break
	return float(main.magic.spell_chance(sp, f)) * mult

# --- wybór akcji (aicombataction.cpp) --------------------------------------------------------------------------

## prepareNextAction (bez prepare – patrz _prepare).
func choose(n: Node3D, target: Node3D) -> Dictionary:
	var cb = main.combat
	var f: Dictionary = cb.fighter_of(n)
	var ef: Dictionary = cb.fighter_of(target)
	var best := {"kind": "melee", "weapon": {}, "ammo": {}}
	if f.kind == "npc" and bool(main.state.actors.get(String(f.sid), {}).get("werewolf", false)):
		return _finish(best, f)
	var rating := 0.0
	var anti := 0.0
	var inv = main.interaction.inventory
	var items := _items(f)
	var eq: Dictionary = cb.equipment(f)
	for it in items:
		var i: Dictionary = inv.item(String(it.id))
		if i.is_empty():
			continue
		var r := 0.0
		if i.kind == "potion":
			r = rate_effects(i.rec.get("effects", []), f, {})
			if r > rating:
				best = {"kind": "potion", "item": String(it.id)}
		else:
			var en: Dictionary = main.magic.item_enchantment(i)
			if en.is_empty():
				continue
			r = rate_magic_item(String(it.id), en, f, ef, eq)
			if r > rating:
				best = {"kind": "enchant", "item": String(it.id), "effects": en.get("effects", [])}
		if r > rating:
			rating = r
			anti = INF
	if _has_inventory(f):
		var arrows := rate_ammo(f, ef, 12, items, eq)
		var bolts := rate_ammo(f, ef, 13, items, eq)
		for it in items:
			if String(inv.item(String(it.id)).get("kind", "")) != "weapon":
				continue
			var w := _weapon_entry(String(it.id), eq)
			var r2 := rate_weapon(w, f, ef, -1, arrows[0], bolts[0])
			if r2 > rating:
				var wt := int(w.rec.get("weapon_type", 0))
				var ammo: Dictionary = arrows[1] if wt == 9 else (bolts[1] if wt == 10 else {})
				rating = r2
				best = {"kind": "melee" if _weapon_class(wt) == "melee" else "ranged", "weapon": w, "ammo": ammo}
				anti = _vanilla_rate_weapon(w, ammo, f, target)
	for s in main.magic.actor_spells(f):
		var r3 := rate_spell(String(s).to_lower(), f, ef)
		if r3 > rating:
			rating = r3
			best = {"kind": "spell", "spell": String(s).to_lower()}
			anti = _vanilla_rate_spell(main.builder.actors.record("spell", String(s).to_lower()), f, target)
	if _flee_decision(n, target, f, ef, anti):
		best = {"kind": "flee"}
	best["rating"] = rating
	return _finish(best, f)

## Zasięg akcji (getCombatRange), rodzaj („ranged” – isRanged) i odstęp (getActionCooldown).
func _finish(a: Dictionary, _f: Dictionary) -> Dictionary:
	a["cooldown"] = 0.0
	a["ranged"] = false
	match String(a.kind):
		"flee":
			a["range"] = 0.0
			a["cooldown"] = 3.0
		"potion":
			a["range"] = 600.0
			a["cooldown"] = 0.75
		"spell", "enchant":
			var effs: Array = a.get("effects", main.builder.actors.record("spell", String(a.get("spell", ""))).get("effects", []))
			var t := range_types(effs)
			a["ranged"] = (t & ((1 << RT_TARGET) | (1 << RT_SELF))) != 0
			a["range"] = _suggest_range(t)
			if a.kind == "enchant":
				a["cooldown"] = 0.75
		"ranged":
			a["ranged"] = true
			a["range"] = _g("fProjectileMaxSpeed", 3000.0)
		_:
			var w: Dictionary = a.get("weapon", {})
			a["range"] = _g("fCombatDistance", 128.0) * (float(w.rec.get("reach", 1.0)) if not w.is_empty() else _g("fHandToHandReach", 1.0))
	return a

## Action::prepare: dobycie broni albo czaru, założenie wybranej broni i amunicji, wypicie mikstury.
func _prepare(n: Node3D, f: Dictionary, a: Dictionary) -> void:
	match String(a.kind):
		"spell", "enchant":
			# ActionSpell/ActionEnchantedItem::prepare: wybrany czar albo przedmiot (Lua getSelectedSpell…)
			var st: Dictionary = main.combat._actor_state(f)
			if String(a.kind) == "spell":
				st["selected_spell"] = String(a.spell).to_lower()
				st.erase("selected_item")
			else:
				st.erase("selected_spell")
				st["selected_item"] = String(a.get("item", ""))
			ai.set_draw_state(n, 2)
		"potion":
			main.magic.drink(f, String(a.item))
		"melee", "ranged":
			if _has_inventory(f) and not bool(main.state.actors.get(String(f.sid), {}).get("werewolf", false)):
				_equip(n, f, String((a.weapon as Dictionary).get("id", "")), String((a.get("ammo", {}) as Dictionary).get("id", "")))
			ai.set_draw_state(n, 1)

func _equip(n: Node3D, f: Dictionary, weapon_id: String, ammo_id: String) -> void:
	var eq: Dictionary = main.combat.equipment(f)
	var want := {SLOT_RIGHT: weapon_id}
	if not ammo_id.is_empty():
		want[SLOT_AMMO] = ammo_id
	if not weapon_id.is_empty() and int(main.interaction.inventory.item(weapon_id).rec.get("weapon_type", 0)) in [2, 4, 5, 6, 8, 9, 10] \
			and eq.has(SLOT_LEFT) and String(eq[SLOT_LEFT].kind) == "armor":
		want[SLOT_LEFT] = ""                     # broń dwuręczna – tarcza zdjęta (Weapon::canBeEquipped)
	var changed := false
	for s in want:
		if String((eq.get(s, {}) as Dictionary).get("id", "")) != String(want[s]):
			changed = true
	if not changed:
		return
	var st: Dictionary = main.combat._actor_state(f)
	if not st.get("equip_override") is Dictionary:
		st["equip_override"] = {}
	for s in want:
		st.equip_override[str(s)] = want[s]
	main.magic.invalidate_effects(String(f.sid))
	if main.has_method("refresh_actor_equipment"):
		main.refresh_actor_equipment(n)

func _flee_decision(n: Node3D, target: Node3D, f: Dictionary, ef: Dictionary, anti: float) -> bool:
	var r := _flee_rating(n, target, f, ef)
	if r < 100.0:
		r = 0.0
	if r > anti:
		return true
	return anti == 0.0 and not (main.magic.holder(f).get("summons", {}) as Dictionary).is_empty()

## vanillaRateFlee.
func _flee_rating(n: Node3D, target: Node3D, f: Dictionary, ef: Dictionary) -> float:
	var flee: float = float(main.dialogue.ai_setting(main.dialogue.make_actor(n), "flee")) if main.dialogue != null else 30.0
	if flee >= 100.0:
		return flee
	var hr := clampf(float(main.combat.health(f)) / maxf(1.0, float(main.combat.max_health(f))), 0.0, 1.0)
	var r := (1.0 - hr) * _g("fAIFleeHealthMult", 7.0) + flee * _g("fAIFleeFleeMult", 0.3)
	if f.kind == "npc" and ef.kind != "creature":
		var ww: bool = bool(main.player_stats().get("werewolf", false)) if ef.kind == "player" \
				else bool(main.state.actors.get(String(ef.sid), {}).get("werewolf", false))
		if ww and int(f.rec.get("level", 1)) < int(_g("iWereWolfLevelToAttack", 20)):
			r = _g("iWereWolfFleeMod", 100)
	if r != 0.0:
		r += fight_distance_bias(n, target)
	return r

## getFightDistanceBias: iFightDistanceBase − fFightDistanceMultiplier × odległość (bez wysokości dla pływających
## i latających).
func fight_distance_bias(n: Node3D, target: Node3D) -> float:
	var a := _pos(n)
	var b := _pos(target)
	var d := Vector2(a.x - b.x, a.y - b.y).length() if n.has_method("can_move_by_z") and n.can_move_by_z() else a.distance_to(b)
	return _g("iFightDistanceBase", 20.0) - _g("fFightDistanceMultiplier", 0.005) * d

## getMaxAttackDistance: zasięg wybranego czaru, przedmiotu albo broni aktora.
func max_attack_distance(f: Dictionary) -> float:
	var w: Dictionary = main.combat.weapon(f) if _has_inventory(f) else {}
	var spell := ""
	var item := ""
	if f.kind == "player":
		var sel: Dictionary = main.selected_magic() if main.has_method("selected_magic") else {}
		if String(sel.get("kind", "")) == "spell":
			spell = String(sel.id).to_lower()
		elif not sel.is_empty():
			item = String(sel.get("id", ""))
	elif f.get("node") != null and ai.rt.has(String(f.sid)):
		var act = ai.rt[String(f.sid)].get("action")
		if act is Dictionary:
			spell = String(act.get("spell", ""))
			item = String(act.get("item", "")) if String(act.get("kind", "")) == "enchant" else ""
	var dist := 1.0
	if _draw_state(f) == 2:
		var effs: Array = []
		if not spell.is_empty():
			effs = main.builder.actors.record("spell", spell).get("effects", [])
		elif not item.is_empty():
			effs = main.magic.item_enchantment(main.interaction.inventory.item(item)).get("effects", [])
		for e in effs:
			if int(e.get("range", 0)) == RT_TARGET:
				dist = float(main.magic.effect(int(e.effect)).get("speed", 1.0))
				break
		dist *= maxf(1000.0, _g("fTargetSpellMaxSpeed", 1000.0))
	elif not w.is_empty():
		if _weapon_class(int(w.rec.get("weapon_type", 0))) != "melee":
			dist = _g("fProjectileMaxSpeed", 3000.0)
			var ammo: Dictionary = main.combat.equipment(f).get(SLOT_AMMO, {})
			if not ammo.is_empty():
				dist *= float(ammo.rec.get("speed", 1.0))
		elif float(w.rec.get("reach", 1.0)) > 1.0:
			dist = float(w.rec.reach)
	if dist <= 0.0:
		dist = 1.0
	var cd := _g("fCombatDistance", 128.0)
	if f.kind != "creature":
		var ww: bool = bool(main.player_stats().get("werewolf", false)) if f.kind == "player" \
				else bool(main.state.actors.get(String(f.sid), {}).get("werewolf", false))
		if ww:
			cd *= _g("fCombatDistanceWerewolfMod", 0.3) + 1.0
	return dist * cd if dist < cd else dist

## canFight: czy walka ma sens (ukryty cel, wróg w wodzie albo w powietrzu poza zasięgiem).
func can_fight(n: Node3D, target: Node3D, f: Dictionary, ef: Dictionary) -> bool:
	if (_fx(ef, 39) > 0.0 or _fx(ef, 40) >= 75.0) and not ai.awareness(target, n, -1, false):
		return false
	if ai.is_pure_water_creature(n) and not _underwater(target, 0.25):
		return false
	var a := _pos(n)
	var b := _pos(target)
	var at := max_attack_distance(f)
	if at > _distance(n, target) and at > absf(a.z - b.z) and ai._los(n, target):
		return true
	var c: bool = f.kind == "creature"
	var biped: bool = not c or bool(f.rec.get("bipedal", false))
	var walks: bool = biped or bool(f.rec.get("walks", false))      # Creature::canWalk/canSwim: Walks|Bipedal, Swims|Bipedal
	var flies: bool = c and bool(f.rec.get("flies", false))
	var swims: bool = biped or bool(f.rec.get("swims", false))
	var pure_land: bool = walks and not biped and not flies and not swims
	if pure_land and target.get("on_water") == true:
		return false
	if (pure_land or (flies and not biped and not swims and not walks)) and _swimming(target):
		return false
	if (biped or not flies) and _fx(ef, 10) > 0.0 and at + a.z < b.z and main.interior.is_empty():
		if at < b.z - float(target.get("terrain_height") if target.get("terrain_height") != null else 0.0) * UNITS:
			return false
	if (not walks and not biped) or _fx(f, 10) > 0.0 or _swimming(n):
		return true
	return _distance(n, target, true) > 0.0

# --- przebieg walki (AiCombat::execute) --------------------------------------------------------------------------

## Klatka pakietu walki; → true, gdy pakiet się kończy.
func execute(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float, react: bool) -> bool:
	var cb = main.combat
	var target: Node3D = ai._target_of(p)
	if target == null or target == n or not is_instance_valid(target) or not target.is_inside_tree():
		return true
	var tf: Dictionary = cb.fighter_of(target)
	if tf.is_empty() or cb.is_dead(tf):
		return true
	var f: Dictionary = cb.fighter_of(n)
	_draw(n, f, r)
	if not _mobile(f):
		r.flee_state = FLEE_IDLE                 # Class::isMobile – stworzenia nieruchome nic nie robią
		r.flee = false
		return false
	r.busy = maxf(0.0, float(r.get("busy", 0.0)) - dt)
	if cb.knocked_down(f):                       # czas powalenia – main._update_knockdown
		ai._stop(n)
		return false
	var act: Dictionary = r.get("action", {}) if r.get("action") is Dictionary else {}
	if int(r.get("flee_state", FLEE_NONE)) == FLEE_NONE:
		var rotating := false
		var yaw := n.rotation.y
		if not act.is_empty():
			_update_los(n, target, r, dt)
			if ai.path_to(n, r.custom_dest if r.get("custom_dest") is Vector3 else _pos(target), dt,
					float(r.get("range", 0.0)) if bool(r.get("los", false)) and not r.get("custom_dest") is Vector3 else 0.0, true):
				r.ready = true
			_approach(n, target, r, act)
		_update_combat_move(r, dt)
		if bool(r.get("ready", false)) and not act.is_empty():
			# rotateActorOnAxis zeruje mRotation ustawione przez pathTo: w gotowości liczy się tylko obrót bojowy.
			# Oba naraz ciągnęły aktora w dwie strony (ścieżka i cel) – strażnik stał przy wrogu i nie atakował
			n.rotation.y = yaw
			r.aim = _aim(n, target, act)
			rotating = _movement(n, r, dt, act)
		if rotating:
			return false
	else:
		_update_fleeing(n, target, r, dt)
	r.cooldown = float(r.get("cooldown", 0.0)) - dt
	if not react:
		return false
	return _attack(n, target, f, tf, r)

## Broń albo czar w ręku przez całą walkę (CharacterController: DrawState).
func _draw(n: Node, f: Dictionary, r: Dictionary) -> void:
	if not main.has_method("npc_weapon_anim"):
		return
	var act: Dictionary = r.get("action", {}) if r.get("action") is Dictionary else {}
	if String(act.get("kind", "")) in ["spell", "enchant"] or (n.has_meta("mw_weapon_anim") and int(n.get_meta("mw_weapon_anim").state) == 7):
		main.npc_weapon_anim(n, -2)
	else:
		var w: Dictionary = main.combat.weapon(f)
		main.npc_weapon_anim(n, int(w.rec.get("weapon_type", -3)) if not w.is_empty() else -3)

func _update_los(n: Node3D, target: Node3D, r: Dictionary, dt: float) -> void:
	if float(r.get("los_t", 0.0)) <= 0.0:
		r.los = ai._los(n, target)
		r.los_t = 0.5
	else:
		r.los_t = float(r.los_t) - dt

func _update_combat_move(r: Dictionary, dt: float) -> void:
	if bool(r.get("cmove", false)):
		r.cmove_t = float(r.cmove_t) - dt
		if float(r.cmove_t) <= 0.0:
			r.cmove = false
			r.mv = Vector2(0.0, float((r.get("mv", Vector2.ZERO) as Vector2).y))

## updateActorsMovement: ruch bojowy (krok w bok, cofanie) względem kierunku celowania i obrót; → mRotateMove. OpenMW
## obraca oś Z, potem X, a drugie wywołanie rotateActorOnAxis nadpisuje mRotateMove – atak czeka więc tylko na
## pochylenie (oś X), nie na dokładne ustawienie się przodem do celu.
func _movement(n: CharacterBody3D, r: Dictionary, dt: float, act: Dictionary) -> bool:
	var aim: Vector3 = r.get("aim", Vector3.ZERO)
	var mv: Vector2 = r.get("mv", Vector2.ZERO)
	if aim == Vector3.ZERO:
		return false
	var want := atan2(aim.x, aim.y)
	var v: Vector2 = ai.rotate_vec(mv, -(want - ai.rot_z(n)))
	n.move_input = Vector2(v.x, -v.y)
	n.want_run = true
	r.moving = v != Vector2.ZERO
	if r.moving:
		var sp: Vector2 = ai.speeds(n)
		n.walk_speed = sp.x / UNITS
		n.run_speed = sp.y / UNITS
	var at := _pos(n) + aim
	var eps := deg_to_rad(0.5 if bool(act.get("ranged", false)) else 3.0)
	ai._pitch_to(n, at, dt)
	ai._turn_to(n, at, dt, eps)
	var diff := asin(clampf(aim.normalized().z, -1.0, 1.0)) - float(r.get("aim_pitch", 0.0))
	if absf(diff) < eps:
		return false
	r.aim_pitch = float(r.get("aim_pitch", 0.0)) + clampf(diff, -ai.turn_step(n, diff, dt), ai.turn_step(n, diff, dt))
	return true

func _ready_to_prepare(n: Node, r: Dictionary) -> bool:
	if bool(main.combat._actor_state({"sid": String(n.get_meta("mw_sid", ""))}).get("hit_recovery", false)) or float(r.get("busy", 0.0)) > 0.0:
		return false
	if n.has_meta("mw_weapon_anim") and (int(n.get_meta("mw_weapon_anim").state) > 2 or bool(n.get_meta("mw_attack", false))):
		return false                             # ≤ EQUIPPED
	if n.has_meta("mw_creature_attack") and main.has_method("creature_attacking"):
		return not main.creature_attacking(n)
	return true

func _attack(n: CharacterBody3D, target: Node3D, f: Dictionary, tf: Dictionary, r: Dictionary) -> bool:
	if _helpless(f):
		return false
	var force_flee := false
	if not can_fight(n, target, f, tf):
		if main.get("combat_diag") == true:
			main._cdiag({"ev": "cannot_fight", "actor": String(n.get_meta("mw_base", "")), "pos": str(_pos(n)), "target": str(_pos(target)),
				"los": ai._los(n, target), "dist": snappedf(_distance(n, target), 0.1), "reach": max_attack_distance(f)})
		_stop_attack(n, r)
		r.cooldown = 0.0
		var ts := "player" if target == main.player else String(target.get_meta("mw_sid", ""))
		if (target == main.player or ai.sides_with_player(target)) \
				and (String(hit_attempt.get(String(f.sid), "-")) == ts or String(hit_attempt.get(ts, "-")) == String(f.sid)):
			force_flee = true
		else:
			return true
	n.want_run = true
	if force_flee:
		r.action = {"kind": "flee", "range": 0.0, "cooldown": 3.0, "ranged": false}
		r.cooldown = 3.0
	else:
		if float(r.get("cooldown", 0.0)) > 0.0:
			return false
		if _ready_to_prepare(n, r):
			r.action = choose(n, target)
			_prepare(n, f, r.action)
			r.cooldown = float(r.action.cooldown)
	var act: Dictionary = r.get("action", {}) if r.get("action") is Dictionary else {}
	if act.is_empty():
		return false
	var fleeing: bool = act.kind == "flee"
	if (int(r.get("flee_state", FLEE_NONE)) != FLEE_NONE) != fleeing:
		r.mv = Vector2.ZERO
		r.flee_state = FLEE_IDLE if fleeing else FLEE_NONE
		r.flee = fleeing
		if fleeing:
			ai.reset_path(r)
			if main.dialogue != null:
				main.dialogue.say_voice(n, "flee")
			return false
	r.range = float(act.range)
	var dist := _distance(n, target)
	r.ready = not fleeing and act.kind != "potion" and dist <= float(act.range) and bool(r.get("los", false))
	r.aim = _aim(n, target, act)
	if bool(r.ready):
		_start_combat_move(n, target, f, tf, r, act, dist)
		_start_attack(n, target, f, tf, r, act)
	else:
		r.approach = true
	if act.kind in ["spell", "enchant", "melee", "ranged"]:
		_check_path(n, target, r, act)
	return false

## Koniec AiCombat::attack: bez drogi do celu – próba dojścia do punktu na odcinku do celu (rzut po siatce), z którego
## cel jest w zasięgu; gdy i tam nie ma drogi – ucieczka.
func _check_path(n: Node3D, target: Node3D, r: Dictionary, act: Dictionary) -> void:
	var goal := _pos(target)
	var custom = r.get("custom_dest")
	if not ((not bool(r.ready) and not bool(r.get("path_built", false)) and not bool(r.get("shortcut", false)))
			or (custom is Vector3 and (custom as Vector3).distance_to(goal) > float(act.range))):
		return
	var here := _pos(n)
	var key: String = ai.cell_key_at(here)
	ai.build_path_for(r, here, goal, key, n)
	if bool(r.path_built):
		r.erase("custom_dest")
		return
	var nm = main.get("navmesh")
	if nm != null:
		var b: Dictionary = nm.agent_bounds_of(null)
		var q: Dictionary = nm.query_map(key, b.shape, b.half, {})
		if String(q.get("state", "")) == "ok":
			var hit = nm.raycast(q.get("regions", []), MWCoords.mw_to_godot(here), MWCoords.mw_to_godot(goal), ai.nav_layers(n, r),
					Vector3(b.half.x, b.half.z, b.half.y) / UNITS)
			if hit != null and MWCoords.godot_to_mw(hit).distance_to(goal) <= float(act.range):
				ai.build_path_for(r, here, MWCoords.godot_to_mw(hit), key, n)
				if bool(r.path_built):
					r.custom_dest = MWCoords.godot_to_mw(hit)
					return
	r.erase("custom_dest")
	_stop_attack(n, r)
	r.action = {"kind": "flee", "range": 0.0, "cooldown": 3.0, "ranged": false}
	r.cooldown = 3.0
	r.flee_state = FLEE_IDLE
	r.flee = true
	ai.reset_path(r)
	if main.dialogue != null:
		main.dialogue.say_voice(n, "flee")

func _stop_attack(n: Node, r: Dictionary) -> void:
	r.mv = Vector2.ZERO
	r.ready = false
	n.set_meta("mw_attack", false)

## World::aimToTarget (OpenMW 0.52: co klatkę, bez wyprzedzenia ruchu celu – to robi dopiero pocisk czaru): pochylenie
## z punktu broni (wręcz – środek aktora, na odległość – tułów) do środka celu, obrót Z – z pozycji do pozycji celu.
func _aim(n: Node3D, target: Node3D, act: Dictionary) -> Vector3:
	var a := _pos(n)
	var b := _pos(target)
	var h := _half_height(n) * (2.0 * TORSO if bool(act.get("ranged", false)) else 1.0)
	return Vector3(b.x - a.x, b.y - a.y, b.z + _half_height(target) - a.z - h)

## getDistanceToBounds: odległość 3D bez półwymiarów obu aktorów.
const APPROACH_DIST := 64.0

## AiCombat 0.52 (mShouldApproach): w zasięgu broni białej, ale dalej niż 64 j. od celu – aktor idzie dalej do przodu,
## bez kroków w bok; wróg wychodzi z zasięgu – podejście od nowa (_attack).
func _approach(n: Node3D, target: Node3D, r: Dictionary, act: Dictionary) -> void:
	if bool(act.get("ranged", false)) or not bool(r.get("approach", true)) or not bool(r.get("ready", false)):
		return
	if _distance(n, target) > APPROACH_DIST:
		r.cmove = false
		r.cmove_t = 0.0
		r.mv = Vector2(0.0, 1.0)
	else:
		r.approach = false
		r.mv = Vector2((r.get("mv", Vector2.ZERO) as Vector2).x, 0.0)

## startCombatMove: unik w bok (dwunożni, walka wręcz) i cofanie się przed wrogiem w walce na odległość.
func _start_combat_move(n: CharacterBody3D, target: Node3D, f: Dictionary, tf: Dictionary, r: Dictionary, act: Dictionary, dist: float) -> void:
	var tw: Dictionary = main.combat.weapon(tf) if _has_inventory(tf) and _draw_state(tf) == 1 else {}
	var t_ranged := false
	var t_range := _g("fHandToHandReach", 1.0) * _g("fCombatDistance", 128.0)
	if not tw.is_empty():
		t_ranged = _weapon_class(int(tw.rec.get("weapon_type", 0))) != "melee"
		t_range = _g("fProjectileMaxSpeed", 3000.0) if t_ranged else float(tw.rec.get("reach", 1.0)) * _g("fCombatDistance", 128.0)
	var mv: Vector2 = r.get("mv", Vector2.ZERO)
	var distant := bool(act.get("ranged", false))
	if mv.x != 0.0:
		r.cmove_t = 0.1 + 0.1 * ai.rng.randf()
		r.cmove = true
	elif not distant and (f.kind == "npc" or bool(f.rec.get("bipedal", false))):
		var aim: Vector3 = r.aim
		var ang := absf(wrapf(atan2(aim.x, aim.y) - ai.rot_z(n), -PI, PI))
		var dur := 0.0
		if ang > PI / 4.0:
			dur = 0.2
		elif dist <= t_range and ai.rng.randf() < 0.25:
			dur = 0.1 + 0.1 * ai.rng.randf()
		if dur > 0.0:
			mv.x = 1.0 if ai.rng.randf() < 0.5 else -1.0
			r.cmove_t = dur
			r.cmove = true
	mv.y = 0.0
	if distant and not t_ranged and dist <= t_range * 1.5 and not _underwater(n, 0.5) and _free_behind(n):
		mv.y = -1.0
	r.mv = mv

## Miejsce za aktorem: brak przeszkody na 35% wysokości i podłoże 1,5 jarda dalej (urwisko).
func _free_behind(n: Node3D) -> bool:
	var hz := _half_height(n)
	var hy: float = ai.half_width(n)
	var a := _pos(n)
	var z: float = ai.rot_z(n)
	var back := -Vector3(sin(z), cos(z), 0.0)
	var src := a + Vector3(0, 0, 0.75 * hz)
	if not ai._world_clear(src, src + back * (hy + 16.0), true):
		return false
	var s2 := src + back * (hy + 96.0)
	return not ai._world_clear(s2, s2 - Vector3(0, 0, 0.75 * hz + 96.0), true)

func _shout(n: Node3D) -> void:
	if ai.rng.randi() % 100 < int(_g("iVoiceAttackOdds", 10)) and main.dialogue != null:
		main.dialogue.say_voice(n, "attack")

## startAttackIfReady: atak, gdy broń albo czar w gotowości i minął odstęp (fCombatDelayNPC/Creature + 0,01 × los).
func _start_attack(n: CharacterBody3D, target: Node3D, f: Dictionary, tf: Dictionary, r: Dictionary, act: Dictionary) -> void:
	if not _ready_to_prepare(n, r):
		return
	var wa = null
	var kind := String(act.kind)
	var w: Dictionary = main.combat.weapon(f)
	if main.has_method("npc_weapon_anim"):
		wa = main.npc_weapon_anim(n, -2 if kind in ["spell", "enchant"] else (int(w.rec.get("weapon_type", -3)) if not w.is_empty() else -3))
	if wa != null and (wa.state != wa.EQUIPPED or (kind in ["spell", "enchant"]) != (wa.weapon_type == -2)):
		return                                   # readyToStartAttack: UpperBodyState::WeaponEquipped
	if wa == null and n.has_meta("mw_weapon_anim") and int(n.get_meta("mw_weapon_anim").state) != 0:
		return                                   # stworzenie kończy postawę czaru
	if float(r.get("atk_cd", 0.0)) > 0.0:
		r.atk_cd = float(r.atk_cd) - REACTION
		return
	var strength: float = ai.rng.randf()
	n.set_meta("mw_attack_strength", strength)
	var delay := _g("fCombatDelayCreature" if f.kind == "creature" else "fCombatDelayNPC", 0.1)
	var shout := true
	match kind:
		"spell":
			var effs: Array = main.builder.actors.record("spell", String(act.spell)).get("effects", [])
			shout = not effs.is_empty() and int(effs[0].get("range", 0)) == RT_TARGET
			_start_cast(n, target, f, tf, r, act, effs, wa)
		"enchant":
			_use_item(n, target, f, tf, r, act)
		"ranged":
			n.set_meta("mw_attack_target", target)
			n.set_meta("mw_attack_type", "chop")
			if wa != null:
				n.set_meta("mw_attack", true)
			elif main.has_method("npc_shoot"):
				main.npc_shoot(n, target, f, strength)
				r.busy = 1.0 / maxf(0.25, float(w.rec.get("speed", 1.0)) if not w.is_empty() else 1.0)
		_:
			n.set_meta("mw_attack_target", target)
			var at: int = ai.choose_best_attack(w)
			n.set_meta("mw_attack_type", ["chop", "slash", "thrust"][at])
			if wa != null:
				n.set_meta("mw_attack", true)
			else:
				# stworzenie z grupami attack1…N – trafienie na kluczu animacji; bez animacji – cios od razu
				var cst: int = main.creature_attack(n, target) if f.kind == "creature" and main.has_method("creature_attack") else 0
				if cst == 2:
					return
				if cst == 0:
					main.combat.melee(f, tf, at, minf(1.0, 0.1 + ai.rng.randf()) if w.is_empty() else strength)
					r.busy = 1.0 / maxf(0.25, float(w.rec.get("speed", 1.0)) if not w.is_empty() else 1.0)
	if shout:
		_shout(n)
	r.atk_cd = minf(delay + 0.01 * float(ai.rng.randi() % 100), delay + 0.9)

## Kierunek, w który celuje aktor w walce na odległość (układ Godota) albo zero poza taką akcją.
func aim_dir(n: Node) -> Vector3:
	var r = ai.rt.get(String(n.get_meta("mw_sid", "")))
	if not r is Dictionary or not r.get("aim") is Vector3 or not r.get("action") is Dictionary \
			or not String(r.action.get("kind", "")) in ["spell", "enchant", "ranged"] or r.aim == Vector3.ZERO:
		return Vector3.ZERO
	return _godot_dir(r.aim)

static func _godot_dir(mw: Vector3) -> Vector3:
	return Vector3(mw.x, mw.z, -mw.y).normalized()

## Czar (CharacterController → World::startSpellCast, castSpell na kluczu „<zasięg> release”).
func _start_cast(n: Node3D, target: Node3D, f: Dictionary, tf: Dictionary, r: Dictionary, act: Dictionary, effs: Array, wa) -> void:
	var cst: int = main.spell_cast_state(f, String(act.spell)) if main.has_method("spell_cast_state") else 0
	if cst == 2:
		return                                   # moc już użyta – bez animacji
	var bolt := false
	for e in effs:
		bolt = bolt or int(e.get("range", 0)) == RT_TARGET
	if wa != null:
		n.set_meta("mw_cast_action", {"spell": String(act.spell), "ranged": bolt, "target": target})
		if wa.cast(int(effs[0].get("range", 0)) if not effs.is_empty() else 0, cst == 0):
			if main.get("spell_vfx") != null:
				main.spell_vfx.play_casting(n, effs, cst == 0)
			if cst == 0:
				main.magic.pay_spell(f, String(act.spell))
			return
		n.remove_meta("mw_cast_action")
	if main.get("spell_vfx") != null:
		main.spell_vfx.play_casting(n, effs, cst == 0)
	var res: Dictionary = main.magic.cast_spell(f, String(act.spell), _touched(n, target, tf, effs))
	if bool(res.get("success", false)) and not (res.get("bolt", []) as Array).is_empty() and main.has_method("launch_bolt_from"):
		main.launch_bolt_from(n, target, f, res.bolt, res.source, res.get("spell", {}))
	if f.kind != "creature" or not main.has_method("creature_attack") or main.creature_attack(n, target, true) == 0:
		r.busy = 1.0

## Cel czaru dotykowego w zasięgu (World::castSpell: getHitContact z fCombatDistance).
func _touched(n: Node3D, target: Node3D, tf: Dictionary, effs: Array) -> Dictionary:
	for e in effs:
		if int(e.get("range", 0)) == RT_TOUCH:
			return tf if _distance(n, target) < _g("fCombatDistance", 128.0) else {}
	return {}

func _use_item(n: Node3D, target: Node3D, f: Dictionary, tf: Dictionary, r: Dictionary, act: Dictionary) -> void:
	var res: Dictionary = main.magic.use_item(f, String(act.item), _touched(n, target, tf, act.get("effects", [])))
	if bool(res.get("success", false)) and not (res.get("bolt", []) as Array).is_empty() and main.has_method("launch_bolt_from"):
		main.launch_bolt_from(n, target, f, res.bolt, res.source, {})

## updateFleeing: bieg do losowego połączonego punktu siatki ścieżek, bez siatki – 1 s prosto od wroga.
func _update_fleeing(n: CharacterBody3D, target: Node3D, r: Dictionary, dt: float) -> void:
	_update_los(n, target, r, dt)
	match int(r.get("flee_state", FLEE_NONE)):
		FLEE_IDLE:
			ai._stop(n)
			var trigger := max_attack_distance(main.combat.fighter_of(target))
			if bool(r.get("los", false)) and (trigger >= 1000.0 or _distance(n, target) <= trigger):
				r.flee_state = FLEE_BLIND
				r.flee_t = 0.0
				if not ai.is_pure_water_creature(n):
					var g = ai.graph(ai.cell_key_at(_pos(n)))
					var pts := []
					if g != null and g.size() > 0:
						var c: int = g.closest(_pos(n))
						for i in g.size():
							if i != c and g.connected(c, i):
								pts.append(i)
					if not pts.is_empty():
						r.flee_dest = g.points[pts[ai.rng.randi() % pts.size()]]
						r.flee_state = FLEE_DEST
						ai.reset_path(r)
		FLEE_BLIND:
			if float(r.get("flee_t", 0.0)) < 1.0:
				r.flee_t = float(r.get("flee_t", 0.0)) + dt
				var away := _pos(n) - _pos(target)
				r.aim = Vector3(away.x, away.y, 0.0)
				r.mv = Vector2(0.0, 1.0)
				_movement(n, r, dt, {})
			else:
				r.mv = Vector2.ZERO
				r.flee_state = FLEE_IDLE
		FLEE_DEST:
			if (_pos(n).distance_to(_pos(target)) > _g("fFleeDistance", 3000.0) and not bool(r.get("los", false))) \
					or ai.path_to(n, r.flee_dest, dt, ai.DEFAULT_TOLERANCE, true):
				r.flee_state = FLEE_IDLE

# --- strony konfliktu i rozpoczynanie walki (Actors::engageCombat, SidingCache, MechanicsManager::startCombat) -----------

var _siding := {}                            # "sid|wykluczanie" → {sid: węzeł}, w obrębie klatki
var _siding_frame := -1

static func sid_of(n: Node) -> String:
	return String(n.get_meta("mw_sid", "")) if n != null and n.has_meta("mw_sid") else "player"

## Cel pakietu (AiPackage::getTarget): walka – sid, Follow/Escort – identyfikator bazowy.
func _package_target(p: Dictionary) -> Node3D:
	if String(p.get("type", "")) == "combat":
		return ai._target_of(p)
	var id := String(p.get("target", ""))
	return ai._target_node(id) if not id.is_empty() else null

func _combat_targets(n: Node) -> Array:
	if n == main.player:
		return []
	var out := []
	for p in ai.ai_state(n).packages:
		if String(p.get("type", "")) == "combat":
			out.append(String(p.get("target", "")))
	return out

## Aktorzy bieżącej klatki z pakietem Follow/Escort i aktorzy walczący – tylko oni wpływają na strony walki. Przegląd
## wszystkich raz na klatkę zamiast przy każdym aktorze (miasto Tamriel Rebuilt: 200 aktorów, 9–13 ms na klatkę).
var _escorts: Array = []
var _fighting: Array = []
var _roster_frame := -1

func _update_roster() -> void:
	var fr := Engine.get_process_frames()
	if fr == _roster_frame:
		return
	_roster_frame = fr
	_escorts.clear()
	_fighting.clear()
	for a in ai.actor_nodes():
		if not is_instance_valid(a):
			continue
		var fights := false
		var leads := false
		for p in ai.ai_state(a).packages:
			match String(p.get("type", "")):
				"combat":
					fights = true
				"follow", "escort":
					leads = true
		if fights:
			_fighting.append(a)
		if leads:
			_escorts.append(a)

## getActorsSidingWith(aktor): on sam, towarzysze (Follow/Escort jako bieżący pakiet albo tylko po Wander) i ten,
## komu sam towarzyszy; exclude – bez walczących ze sobą.
func _direct_siding(n: Node3D, exclude: bool) -> Array:
	var me := sid_of(n)
	var out := [n]
	_update_roster()
	for a in _escorts:
		if not is_instance_valid(a):
			continue
		var pk: Array = ai.ai_state(a).packages
		if pk.is_empty() or main.combat.is_dead(main.combat.fighter_of(a)):
			continue
		var same: bool = a == n
		for p in pk:
			var t := String(p.get("type", ""))
			if exclude and not same and t == "combat" and String(p.get("target", "")) == me:
				break
			if t in ["follow", "escort"]:
				var target := _package_target(p)
				if target == null:
					break
				if same:
					if exclude and (_combat_targets(target).has(me) or _combat_targets(n).has(sid_of(target))):
						break
					out.append(target)
				elif target == n:
					out.append(a)
				break
			if t in ["travel", "activate"]:
				break
	return out

## getActorsSidingWith z towarzyszami towarzyszy → {sid: węzeł}.
func siding(n: Node3D, exclude := false) -> Dictionary:
	var fr := Engine.get_process_frames()
	if fr != _siding_frame:
		_siding.clear()
		_siding_frame = fr
	var key := "%s|%s" % [sid_of(n), exclude]
	if _siding.has(key):
		return _siding[key]
	var out := {}
	var todo := [n]
	while not todo.is_empty():
		var x: Node3D = todo.pop_back()
		for f in _direct_siding(x, exclude):
			if not out.has(sid_of(f)):
				out[sid_of(f)] = f
				if f != n:
					todo.append(f)
	_siding[key] = out
	return out

func _is_guard(n: Node) -> bool:
	return main.get("crime") != null and main.crime != null and main.crime._is_guard(n)

## MechanicsManager::isAggressive: walczy już z celem albo (bez Uspokojenia) suma walki, odległości i postawy ≥ 100.
func is_aggressive(n: Node3D, target: Node3D) -> bool:
	if ai.in_combat_with(n, sid_of(target)):
		return true
	if not aggression_capable(main.combat.fighter_of(n)):
		return false
	return ai.fight_term(n, target) + ai.werewolf_fight_mod(n, target) >= 100

## isAggressionCapable (0.52): nieruchomy (Class::isMobile) albo uspokojony aktor nigdy sam nie zaczyna.
func aggression_capable(f: Dictionary) -> bool:
	return _mobile(f) and not _calmed(f)

func _calmed(f: Dictionary) -> bool:
	return _fx(f, 50 if f.kind == "creature" else 49) > 0.0

## Creature::isMobile / Npc: stworzenie bez chodzenia, latania i pływania (dwunożne chodzą) nie rusza się z miejsca.
static func _mobile(f: Dictionary) -> bool:
	if f.kind != "creature":
		return true
	var c: Dictionary = f.rec
	return bool(c.get("walks", false)) or bool(c.get("flies", false)) or bool(c.get("swims", false)) or bool(c.get("bipedal", false))

## engageCombat dla aktora n wobec wszystkich, którzy mogą go obchodzić: atakujący jego stronę, wrogowie towarzyszy,
## gracz i jego towarzysze, dla strażników walczące stworzenia i wilkołaki.
func engage(n: CharacterBody3D) -> void:
	var f: Dictionary = main.combat.fighter_of(n)
	if f.is_empty() or main.combat.is_dead(f):
		return
	var me := sid_of(n)
	var allies := siding(n, true)
	var pallies := siding(main.player, true)
	var mine: Array = _combat_targets(n)
	var follower: bool = pallies.has(me)
	var cands := {}
	for s in (allies if not _calmed(f) else {}):     # 0.52: uspokojony aktor nie pomaga swojej stronie
		if mine.has(s) or main.combat.is_dead(main.combat.fighter_of(allies[s])):
			continue
		var h := String(hit_attempt.get(s, ""))
		if not h.is_empty() and h != me and not mine.has(h) and not cands.has(h):
			cands[h] = "hit"
		if s != me and allies[s] != main.player:
			for t in _combat_targets(allies[s]):
				if t != me and not mine.has(t) and not cands.has(t):
					cands[t] = "ally"
	if not follower:
		if not mine.has("player") and not cands.has("player"):
			cands["player"] = "player"
		for s in pallies:
			if s != "player" and not mine.has(s) and not cands.has(s):
				cands[s] = "player"
	_update_roster()
	for a in _fighting:
		if a == n or not is_instance_valid(a) or not ai.in_combat(a):
			continue
		var s := sid_of(a)
		if mine.has(s) or cands.has(s):
			continue
		if not follower and ai.in_combat_with(a, me):
			cands[s] = "attacked"
		elif _is_guard(n):
			cands[s] = "guard"
	for s in cands:
		_engage_with(n, f, String(s), String(cands[s]), allies, pallies, follower)

func _engage_with(n: CharacterBody3D, f: Dictionary, s: String, why: String, allies: Dictionary, pallies: Dictionary, follower: bool) -> void:
	var t: Node3D = ai._target_of({"target": s})
	if t == null or not is_instance_valid(t):
		return
	var tf: Dictionary = main.combat.fighter_of(t)
	if tf.is_empty() or main.combat.is_dead(tf):
		return
	var d := _pos(n).distance_to(_pos(t))
	if d > ai.processing_range():
		return
	if why == "hit":
		ai.start_combat(n, t, siding(t, true))
		hit_attempt[sid_of(n)] = s
		return
	var aggressive := why == "ally"
	if not aggressive and not follower and ai.in_combat_with(t, sid_of(n)) if t != main.player else false:
		var foes := siding(t, true)
		for x in foes:
			if x != s and foes[x] != main.player and ai.in_combat_with(foes[x], sid_of(n)) \
					and not main.combat.is_dead(main.combat.fighter_of(foes[x])):
				ai.start_combat(n, t, foes)
				for y in allies:
					if allies[y] != main.player and allies[y] != n:
						ai.start_combat(allies[y], t, foes)
				return
	if _fx(tf, 39) > 0.0 or _fx(tf, 40) >= 75.0:
		return
	if not aggressive and not follower and (s == "player" or pallies.has(s)):
		aggressive = is_aggressive(n, t)         # przed canFight – tańsze, wynik ten sam
	if not aggressive and t != main.player and _is_guard(n) and ai.in_combat(t) and d <= _g("fAlarmRadius", 2000.0):
		var creature: bool = tf.kind == "creature"
		# 0.52: strażnik nieuspokojony; cel zdolny do agresji – stworzenie wrogie graczowi (getFightTerm ≥ 100) albo wilkołak
		if not _calmed(f) and aggression_capable(tf) \
				and (ai.fight_term(t, main.player) >= 100 if creature else bool(main.state.actors.get(s, {}).get("werewolf", false))):
			var led := false
			if creature:
				for p in ai.ai_state(t).packages:
					if String(p.get("type", "")) in ["follow", "escort"]:
						led = true
						break
					elif String(p.get("type", "")) != "combat":
						break
			aggressive = not led
	if not aggressive and follower and bool(main.settings.get("followers_attack_on_sight", false)) and t != main.player:
		# [Game] followers attack on sight: wróg walczący z towarzyszem albo z kimś z jego strony
		aggressive = ai.in_combat_with(t, sid_of(n)) or allies.keys().any(func(x): return x != sid_of(n) and ai.in_combat_with(t, String(x)))
	if not aggressive or not can_fight(n, t, f, tf):
		return
	if ai._los(n, t) and ai.awareness(t, n):
		ai.start_combat(n, t, siding(t, true))

## Aktor zaatakował aktora (Npc/Creature::onHit): obaj zapamiętują się nawzajem, jeśli nie mają jeszcze nikogo.
func note_hit(vic: Dictionary, att: Dictionary) -> void:
	var v := "player" if vic.kind == "player" else String(vic.sid)
	var a := "player" if att.kind == "player" else String(att.sid)
	if not hit_attempt.has(v):
		hit_attempt[v] = a
	if not hit_attempt.has(a):
		hit_attempt[a] = v

## Actors::update: martwy, niewalczący albo poza zasięgiem – nie pamięta atakujących (także gracz jego).
func forget_hits(n: Node) -> void:
	var s := sid_of(n)
	hit_attempt.erase(s)
	if String(hit_attempt.get("player", "")) == s:
		hit_attempt.erase("player")

## AiSequence::execute przy walce (0.52): na przód pakiet z najbliższym celem, z którym da się walczyć; gdy z żadnym –
## z najbliższym. Bieżący cel ma przewagę 2500 (kwadrat odległości).
func pick_target(n: CharacterBody3D, packages: Array) -> void:
	if packages.size() < 2 or String(packages[1].get("type", "")) != "combat":
		return
	var f: Dictionary = main.combat.fighter_of(n)
	var best := -1
	var fightable := false
	var best_d := INF
	var i := 0
	while i < packages.size() and String(packages[i].get("type", "")) == "combat":
		var t: Node3D = ai._target_of(packages[i])
		if t == null:
			packages.remove_at(i)
			continue
		var tf: Dictionary = main.combat.fighter_of(t)
		var can := can_fight(n, t, f, tf)
		var d := _pos(t).distance_squared_to(_pos(n))
		if i == 0:
			d = maxf(0.0, d - 2500.0)
		if (can and not fightable) or (can == fightable and d < best_d):
			best = i
			best_d = d
			fightable = can
		i += 1
	if best > 0:
		packages.insert(0, packages.pop_at(best))
