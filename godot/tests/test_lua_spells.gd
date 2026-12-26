extends SceneTree
## Etap 11B, blok D: types.Actor.spells / activeSpells / zaznaczona magia (magicbindings.cpp OpenMW 0.51):
##  * ActorSpells: #, [i], [id], ipairs, add/remove/clear (akcje opóźnione), canUsePower, błąd dla skryptu
##    lokalnego innego aktora;
##  * ActorActiveSpells: add({id, effects = indeksy źródła}) – mikstura i czar, pairs (id → ActiveSpellParams),
##    pola ActiveSpellEffect, activeSpellId (Generated:0x…), isSpellActive, remove;
##  * getSelectedSpell/setSelectedSpell (SelfObject, akcja), zdolność nie do rzucenia – błąd, clearSelectedCastable.
## godot --path godot -s res://tests/test_lua_spells.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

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

func G(code: String):
	return lh.runtime.run_global_snippet(code)

func P(code: String):
	return lh.runtime.run_local_snippet("player", code)

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

const H := "local T=require('openmw.types'); local w=require('openmw.world'); local p=w.players[1]; "

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	# --- ActorSpells
	var n0 = G(H + "return #T.Actor.spells(p)")
	G(H + "T.Actor.spells(p):add('synth_strength'); T.Actor.spells(p):add(require('openmw.core').magic.spells.record('synth_power'))")
	await _frames(2)
	var s1 = G(H + "local s=T.Actor.spells(p); local ids={} for i, r in ipairs(s) do ids[#ids+1]=r.id end; table.sort(ids); return #s .. '|' .. tostring(s['synth_strength'] ~= nil) .. '|' .. tostring(s['synth_heal'] == nil) .. '|' .. table.concat(ids, ',') .. '|' .. tostring(s)")
	check(String(s1).begins_with("%d|true|true|" % (int(n0) + 2)) and String(s1).contains("synth_power") and String(s1).contains("ActorSpells["), "ActorSpells: add, #, [id], ipairs (%s)" % [s1])
	check(G(H + "return T.Actor.spells(p):canUsePower('synth_power')") == true, "canUsePower – moc nieużyta")
	G(H + "T.Actor.spells(p):remove('synth_strength')")
	await _frames(2)
	check(G(H + "return T.Actor.spells(p)['synth_strength'] == nil") == true, "ActorSpells:remove")
	var npc_err = G(H + "for _, a in ipairs(w.activeActors) do if T.NPC.objectIsInstance(a) and a ~= p then local ok, e = pcall(function() T.Actor.spells(a):add('synth_heal') end); return tostring(ok) end end")
	check(npc_err == "true", "skrypt globalny zmienia zaklęcia NPC (%s)" % [npc_err])
	var lerr = P("local T=require('openmw.types'); local n=require('openmw.nearby'); for _, a in ipairs(n.actors) do if a ~= require('openmw.self').object then local ok, e = pcall(function() T.Actor.spells(a):add('synth_heal') end); return tostring(ok) .. '|' .. tostring(e) end end")
	check(String(lerr).begins_with("false|") and String(lerr).contains("Local scripts can modify only spells"), "skrypt lokalny – zaklęcia innego aktora: błąd (%s)" % [lerr])
	# --- ActorActiveSpells
	G(H + "T.Actor.activeSpells(p):add({id='synth_potion', effects={0, 1}, stackable=true})")
	await _frames(3)
	var a1 = G(H + "local out={} for id, sp in pairs(T.Actor.activeSpells(p)) do if id == 'synth_potion' then local e=sp.effects; out[#out+1]=sp.name .. '|' .. tostring(sp.temporary) .. '|' .. tostring(sp.stackable) .. '|' .. sp.activeSpellId .. '|' .. #e .. '|' .. e[1].id .. ':' .. e[1].index .. ':' .. tostring(e[1].durationLeft ~= nil) .. '|' .. e[2].id .. ':' .. tostring(e[2].affectedAttribute) end end return table.concat(out, ';')")
	var a1s := String(a1).split("|")
	check(a1s.size() == 7 and a1s[0] == "Mikstura testowa" and a1s[1] == "true" and a1s[2] == "true" and a1s[3].begins_with("Generated:0x") \
		and a1s[4] == "2" and a1s[5].begins_with("restorehealth:0:true") and a1s[6] == "fortifyattribute:strength", "activeSpells:add mikstury i pairs (%s)" % [a1])
	check(G(H + "return T.Actor.activeSpells(p):isSpellActive('synth_potion')") == true, "isSpellActive(id)")
	check(G(H + "return T.Actor.activeSpells(p):isSpellActive(require('openmw.core').magic.spells.record('synth_heal'))") == false, "isSpellActive(rekord) – nieaktywny")
	if a1s.size() > 3:
		G(H + "T.Actor.activeSpells(p):remove('%s')" % a1s[3])
		await _frames(4)
		check(G(H + "return T.Actor.activeSpells(p):isSpellActive('synth_potion')") == false, "activeSpells:remove(activeSpellId)")
	var bad = G(H + "local ok, e = pcall(function() T.Actor.activeSpells(p):add({id='synth_heal', effects={}}) end); return tostring(ok) .. '|' .. tostring(e)")
	check(String(bad).begins_with("false|") and String(bad).contains("cannot be an empty"), "activeSpells:add bez efektów – błąd (%s)" % [bad])
	# składnik: tylko tabele { index, wielkości, czas } (0.52); brak efektu – błąd
	var pst: Dictionary = main.player_stats()
	var alch0 = pst.skills[16]
	pst.skills[16] = 300.0                       # x > 100: rzut zawsze się udaje
	var roll0: int = main.magic.test_roll
	main.magic.test_roll = 50                    # stały rzut: przy 0–1 czas działania to 0 s i efekt znika przed odczytem
	G(H + "T.Actor.activeSpells(p):add({id='synth_ing_a', effects={{index=0, magnitudeMin=2, magnitudeMax=2, duration=9}, {index=1, magnitudeMin=3, magnitudeMax=3, duration=9}}})")
	await _frames(3)
	var ing = G(H + "for id, sp in pairs(T.Actor.activeSpells(p)) do if id == 'synth_ing_a' then local e=sp.effects; return #e .. '|' .. e[1].id .. '|' .. e[2].id .. '|' .. tostring(e[1].magnitudeThisFrame >= 1) end end return 'none'")
	check(str(ing).begins_with("2|restorehealth|fortifyattribute|"), "activeSpells:add składnika – efekty z podanymi wielkościami (%s)" % [ing])
	var ixe = G(H + "local ok, e = pcall(function() T.Actor.activeSpells(p):add({id='synth_ing_a', effects={{index=4}}}) end); return tostring(ok) .. '|' .. tostring(e)")
	check(String(ixe).contains("Ingredient has no effect at index 4"), "składnik: indeks ≥ 4 – błąd (%s)" % [ixe])
	pst.skills[16] = alch0
	main.magic.test_roll = roll0
	# ignoreSpellAbsorption: cel z Pochłonięciem czarów 100 – czar NPC pochłonięty, z flagą – działa
	var pf: Dictionary = main.combat.fighter_of(main.player)
	main.magic.active(pf).append({"id": "mwg_test_absorb", "name": "absorb", "kind": "spell", "caster": "",
		"effects": [{"effect": 67, "magnitude": 100.0, "applied": true, "min": 100.0, "max": 100.0, "duration": 600.0,
		"time_left": 600.0, "index": 0, "skill": -1, "attribute": -1}]})
	var NPCQ := "local nn; for _, a in ipairs(w.activeActors) do if T.NPC.objectIsInstance(a) and a ~= p then nn = a end end; "
	G(H + NPCQ + "T.Actor.activeSpells(p):add({id='synth_heal', effects={0}, caster=nn})")
	await _frames(3)
	check(G(H + "return T.Actor.activeSpells(p):isSpellActive('synth_heal')") == false, "Pochłonięcie czarów – czar od NPC pochłonięty")
	G(H + NPCQ + "T.Actor.activeSpells(p):add({id='synth_heal', effects={0}, caster=nn, ignoreSpellAbsorption=true})")
	await _frames(3)
	check(G(H + "return T.Actor.activeSpells(p):isSpellActive('synth_heal')") == true, "ignoreSpellAbsorption – czar działa")
	var act: Array = main.magic.active(pf)
	for i in range(act.size() - 1, -1, -1):
		if String(act[i].get("id", "")) in ["mwg_test_absorb", "synth_heal"]:
			act.remove_at(i)
	# --- zaznaczona magia
	G(H + "T.Actor.spells(p):add('synth_heal')")
	await _frames(2)
	P("require('openmw.types').Actor.setSelectedSpell(require('openmw.self'), 'synth_heal')")
	await _frames(2)
	check(G(H + "local s=T.Actor.getSelectedSpell(p); return s and s.id") == "synth_heal", "setSelectedSpell / getSelectedSpell")
	check(String(main.selected_magic().get("id", "")) == "synth_heal", "wybór widoczny w grze (okno magii)")
	var ab = P("local ok, e = pcall(require('openmw.types').Actor.setSelectedSpell, require('openmw.self'), 'synth_ability'); return tostring(ok) .. '|' .. tostring(e)")
	check(String(ab).begins_with("false|") and String(ab).contains("can not be casted"), "zdolność nie do rzucenia – błąd (%s)" % [ab])
	P("require('openmw.types').Actor.clearSelectedCastable(require('openmw.self'))")
	await _frames(2)
	check(G(H + "return T.Actor.getSelectedSpell(p) == nil") == true and main.selected_magic().is_empty(), "clearSelectedCastable")
	await _frames(3)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_spells", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
