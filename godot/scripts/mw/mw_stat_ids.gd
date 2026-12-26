extends RefCounted
## Atrybuty i umiejętności dodane przez openmw.content (0.52) w zapisie gry.
##
## Stan gry trzyma statystyki w tablicach według kolejności magazynu, a ta kolejność zależy od modów. OpenMW 0.52 (format
## zapisu 40+) zapisuje je z identyfikatorami, więc zapis portu niesie listę dodanych: „stat_ids”. Po wczytaniu z innym
## zestawem modów wartości trafiają na miejsca nowych indeksów. Statystyki, których teraz nie ma, zostają w „lost_stats”
## i wracają, gdy mod znów jest włączony – nic nie znika po cichu.

const BASE := {"attributes": 8, "skills": 27}
const ARRAYS := {"attributes": [["attributes"], ["magic_damage", "attributes"], ["mod_adjust", "attributes"], ["werewolf_saved", "attributes"], ["skill_increases"]],
	"skills": [["skills"], ["magic_damage", "skills"], ["mod_adjust", "skills"], ["werewolf_saved", "skills"], ["skill_progress"]]}
const EFFECT_KEY := {"attributes": "attribute", "skills": "skill"}

## Dodane identyfikatory z bieżących danych: {"attributes": […], "skills": […]}; {} – gra bez dodanych statystyk.
static func current(index: Dictionary) -> Dictionary:
	var out := {}
	for k in BASE:
		var l: Array = index.get(k, [])
		if l.size() > int(BASE[k]):
			out[k] = l.slice(int(BASE[k]))
	return out

## Przekłada stan wczytany z zapisu (saved = „stat_ids”) na bieżące indeksy. Zwraca nazwy brakujących statystyk.
static func remap(state, saved: Dictionary, index: Dictionary) -> Array:
	var now := current(index)
	var lost := []
	var holders := []
	if state.player.get("character") is Dictionary:
		holders.append(state.player.character)
	for sid in state.actors:
		if state.actors[sid] is Dictionary:
			holders.append(state.actors[sid])
	var any_lost := holders.any(func(h): return (h as Dictionary).has("lost_stats"))
	if saved == now and not any_lost:
		return lost
	var maps := {}
	for k in BASE:
		var m := {}
		var n0: int = BASE[k]
		var ids: Array = saved.get(k, [])
		for i in ids.size():
			var j := (now.get(k, []) as Array).find(ids[i])
			m[n0 + i] = n0 + j if j >= 0 else -1
			if j < 0:
				lost.append(String(ids[i]))
		maps[k] = m
	for h in holders:
		_remap_holder(h, maps, saved, now)
	_remap_effects(state.created, maps, saved, now)
	return lost

static func _remap_holder(h: Dictionary, maps: Dictionary, saved: Dictionary, now: Dictionary) -> void:
	var keep: Dictionary = h.get("lost_stats", {})
	for k in BASE:
		var n0: int = BASE[k]
		var ids: Array = saved.get(k, [])
		var nowl: Array = now.get(k, [])
		for path in ARRAYS[k]:
			var d: Dictionary = h
			if path.size() == 2:
				if not h.get(path[0]) is Dictionary:
					continue
				d = h[path[0]]
			var key: String = path[path.size() - 1]
			if not d.get(key) is Array:
				continue
			var a: Array = d[key]
			var out := a.slice(0, n0)
			var pk := "/".join(path)
			if a.size() > n0 or not nowl.is_empty():
				while out.size() < n0:
					out.append(0.0)
				for id in nowl:
					# wartość z zapisu, wartość zachowana po wyłączeniu moda albo nowa statystyka (0)
					var si := ids.find(id)
					var v = a[n0 + si] if si >= 0 and n0 + si < a.size() else (keep.get(id, {}) as Dictionary).get(pk, 0.0)
					out.append(v)
			for i in ids.size():
				if int(maps[k][n0 + i]) < 0 and n0 + i < a.size():
					if not keep.has(ids[i]):
						keep[ids[i]] = {}
					keep[ids[i]][pk] = a[n0 + i]
			d[key] = out
		for id in nowl:
			keep.erase(id)
	if keep.is_empty():
		h.erase("lost_stats")
	else:
		h["lost_stats"] = keep
	_remap_effects(h.get("active_spells", []), maps, saved, now)
	_remap_effects(h.get("spell_store", {}), maps, saved, now)

## Efekty (czary działające, rekordy utworzone w grze) i listy umiejętności własnej klasy.
static func _remap_effects(v, maps: Dictionary, saved: Dictionary, now: Dictionary) -> void:
	if v is Array:
		for x in v:
			_remap_effects(x, maps, saved, now)
	elif v is Dictionary:
		for k in EFFECT_KEY:
			var ek: String = EFFECT_KEY[k]
			var lk := "lost_" + ek
			if (v as Dictionary).has("effect") and v.has(ek):
				var i := int(v[ek])
				if maps[k].has(i):
					v[ek] = maps[k][i]
					if int(v[ek]) < 0:
						v[lk] = saved[k][i - int(BASE[k])]
				elif v.has(lk):
					var j := (now.get(k, []) as Array).find(v[lk])
					if j >= 0:
						v[ek] = int(BASE[k]) + j
						v.erase(lk)
		for k in v:
			if v[k] is Array and k in ["major_skills", "minor_skills"]:
				v[k] = (v[k] as Array).map(func(i): return maps.skills.get(int(i), int(i)))
			elif v[k] is Array and k == "attributes" and (v[k] as Array).size() == 2:
				v[k] = (v[k] as Array).map(func(i): return maps.attributes.get(int(i), int(i)))
			elif v[k] is Array or v[k] is Dictionary:
				_remap_effects(v[k], maps, saved, now)
