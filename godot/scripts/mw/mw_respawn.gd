extends RefCounted
## Odradzanie przy wczytaniu komórki – CellStore::respawn (OpenMW 0.51, Scene::loadCell z respawn = true: każde wejście
## do komórki poza wczytaniem zapisu i testowaniem komórek):
##  * pojemniki z flagą „Respawns”: gdy od ostatniego odnowienia komórki minęło więcej niż 24 × 30 × iMonthsToRespawn
##    godzin – zawartość ruszonych pojemników losowana od nowa (Container::respawn);
##  * zwłoki aktorów nietrwałych znikają po fCorpseClearDelay godzinach (clearCorpse → deleteObject);
##  * aktor z danych z flagą „Respawns”: po min(fCorpseRespawnDelay, fCorpseClearDelay) godzinach od śmierci (usunięty –
##    po fCorpseClearDelay) wraca na miejsce z danych z nowymi statystykami, ekwipunkiem i AI (Npc/Creature::respawn);
##  * listy stworzeń (CreatureLevList::respawn): stworzenie wylosowane przy pierwszym wczytaniu zostaje (także gdy gracz
##    awansuje), dopóki nie zginie i nie minie czas zwłok albo nie zostanie usunięte; lista, która nic nie wylosowała,
##    losuje przy każdym wejściu.
## Stan: state.respawn = {"cells": {komórka: godzina}, "lists": {sid: {"base", "n"}}, "gen": {sid: n}} (zapis gry).
## W porcie stworzenie z listy ma sid punktu pojawiania się (OpenMW: osobny obiekt utworzony w grze).

var main

func _now() -> float:
	return main.magic._now_hours() if main.magic != null else 0.0

func _st(section: String) -> Dictionary:
	var r: Dictionary = main.state.respawn
	if not r.get(section) is Dictionary:
		r[section] = {}
	return r[section]

func _gmst(id: String, def: float) -> float:
	return float(main.combat._gmst(id, def))

## Stan aktora, gdy śmierć zakończona (isDead && isDeathAnimationFinished); {} – żyje albo umiera.
func _corpse(sid: String) -> Dictionary:
	var a = main.state.actors.get(sid)
	if not a is Dictionary or not bool(a.get("dead", false)) or bool(a.get("death_pending", false)):
		return {}
	if not a.has("death_time"):
		a["death_time"] = _now()          # zapis sprzed tej funkcji: czas śmierci nieznany – liczony od teraz
	return a

func _deleted(sid: String) -> bool:
	return bool(main.state.refs.get(sid, {}).get("deleted", false))

func enter_cell(key: String) -> void:
	var state = main.state
	if state == null or main.combat == null or main.builder == null or main.builder.actors == null:
		return
	var c: Dictionary = main.db.get_cell(key)
	var now := _now()
	var clear := _gmst("fCorpseClearDelay", 72.0)
	var delay := minf(_gmst("fCorpseRespawnDelay", 72.0), clear)
	# pojemniki – raz na iMonthsToRespawn miesięcy (mLastRespawn początkowo 0)
	var cells := _st("cells")
	var boxes := now - float(cells.get(key, 0.0)) > 24.0 * 30.0 * _gmst("iMonthsToRespawn", 3.0)
	if boxes:
		cells[key] = now
	for r in c.get("refs", []):
		var sid := String(r.get("sid", ""))
		var base := String(r.get("base", "")).to_lower()
		match String(main.db.get_object(base).get("type", "")):
			"CONT":
				if boxes and state.has_inventory(sid) and bool(main.builder.actors.record("container", base).get("respawn", false)):
					_renew(sid)
			"NPC_", "CREA":
				if state.actors.has(sid) or _deleted(sid):
					var rec: Dictionary = main.builder.actors.record("npc" if String(main.db.get_object(base).type) == "NPC_" else "creature", base)
					_clear_corpse(sid, rec, now, clear)
					var a := _corpse(sid)
					if not a.is_empty() and bool(rec.get("respawn", false)) \
							and float(a.death_time) + (clear if _deleted(sid) else delay) <= now:
						_reset(sid, false)
			"LEVC":
				_respawn_list(sid, now, clear, delay)
	# aktorzy przybyli z innych komórek i utworzeni w grze – tylko usuwanie zwłok
	for sid in state.refs.keys():
		if String(state.refs[sid].get("cell", "")) == key and state.actors.has(sid) and state.refs[sid].get("ref") is Dictionary:
			_clear_corpse(sid, _actor_record(sid, String(state.refs[sid].ref.get("base", ""))), now, clear)
	for sid in state.dynamic.keys():
		if String(state.dynamic[sid].get("cell", "")) == key and state.actors.has(sid):
			_clear_corpse(sid, _actor_record(sid, String(state.dynamic[sid].get("base", ""))), now, clear)

func _actor_record(sid: String, base: String) -> Dictionary:
	var b := String(_st("lists").get(sid, {}).get("base", base)).to_lower()
	var r: Dictionary = main.builder.actors.record("npc", b)
	return r if not r.is_empty() else main.builder.actors.record("creature", b)

## clearCorpse: World::deleteObject.
func _clear_corpse(sid: String, rec: Dictionary, now: float, clear: float) -> void:
	var a := _corpse(sid)
	if a.is_empty() or _deleted(sid) or rec.is_empty() or bool(rec.get("persistent", false)) or float(a.death_time) + clear > now:
		return
	if main.state.dynamic.has(sid):
		main.state.remove_dynamic(sid)
		main.state.actors.erase(sid)
		main.state.inventories.erase(sid)
	else:
		main.state.delete_ref(sid)            # stan aktora zostaje: czas śmierci decyduje o powrocie

func _respawn_list(sid: String, now: float, clear: float, delay: float) -> void:
	var lists := _st("lists")
	if not lists.has(sid):
		return                                       # jeszcze nic nie wylosowano – losuje budowa komórki
	var e: Dictionary = lists[sid]
	if String(e.get("base", "")).is_empty():
		e.erase("base")                              # poprzednie losowanie puste – następne
		return
	_clear_corpse(sid, main.builder.actors.record("creature", String(e.base)), now, clear)
	var a := _corpse(sid)
	if _deleted(sid) or not a.is_empty() and float(a.death_time) + delay <= now:
		e.erase("base")
		_reset(sid, true)

## Aktor od nowa (setCustomData(nullptr), moveObject do położenia z danych); all – nowy obiekt (stworzenie z listy):
## także zmienne skryptu i wszystkie zmiany referencji.
func _reset(sid: String, all: bool) -> void:
	var state = main.state
	var moved: String = state.moved_cell(sid)
	if moved != "" and main.loaded.has(moved):       # zwłoki leżą w sąsiedniej, wczytanej komórce
		var refs: Node = main.loaded[moved].get_node_or_null("Refs")
		if refs != null:
			for n in refs.get_children():
				if String(n.get_meta("mw_sid", "")) == sid:
					n.free()
		if main.script_host != null:
			main.script_host.dirty = true
	if all:
		state.refs.erase(sid)
		if state.scripts.get("locals") is Dictionary:
			state.scripts.locals.erase(sid)
	elif state.refs.has(sid):
		for k in ["deleted", "count", "mw", "cell", "from", "ref"]:
			state.refs[sid].erase(k)
		state._compact(sid)
	state.actors.erase(sid)
	if main.dialogue != null:
		(main.dialogue._ds().npcs as Dictionary).erase(sid)
	if main.ai != null:
		main.ai.rt.erase(sid)
	_renew(sid)

## Zawartość od nowa: następne losowanie z innym ziarnem (nowy ContainerStore).
func _renew(sid: String) -> void:
	if main.get("cell_ahead") != null:
		main.cell_ahead.ref_changed(sid)          # komórka zbudowana wcześniej ma jeszcze stary stan
	main.state.inventories.erase(sid)
	var g := _st("gen")
	g[sid] = int(g.get(sid, 0)) + 1
