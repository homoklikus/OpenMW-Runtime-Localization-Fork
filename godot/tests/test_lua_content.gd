extends SceneTree
## Etap 11B, blok C: skrypty LOAD i openmw.content (contentbindings.cpp OpenMW 0.51) oraz esmfallbacks.lua.
##  * skrypt LOAD moda (onContentFilesLoaded) przed skryptami MENU: nowe rekordy (statyka, przedmiot z szablonem,
##    czar z efektami), zmiany pól (światło – flagi, książka), usunięcie (mikstura), kopia rekordu, GMST (typ wg
##    wartości i prefiksu „f”), zmienne globalne, listy efektów modyfikowalne, błędy jak w OpenMW;
##  * zmiany widoczne w grze: types.*.record, core.magic.spells, core.getGMST, obiekty świata (world.createObject);
##  * esmfallbacks.lua: domyślne GMST, statyki znaczników, nazwy efektów z GMST – mechanika esm_fallbacks po stronie
##    Lua (warstwy GMST GDScript nie działają).
## godot --path godot -s res://tests/test_lua_content.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-builtin=1 --lua-data=<godot>/tests/data/lua_content --lua-scripts=<…>/mwgcontent.omwscripts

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

func _logged(tag: String) -> Array:
	var out := []
	for l in logbuf:
		var i := String(l).find(tag + " ")
		if i >= 0:
			out.append(String(l).substr(i + tag.length() + 1).strip_edges())
	return out

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	logbuf.append_array(lh.take_log())
	await _frames(20)
	check(lh.builtin_scripts.has("scripts/omw/esmfallbacks.lua"), "esmfallbacks.lua włączony")
	check(main.lua_owns("esm_fallbacks"), "esm_fallbacks należy do Lua")
	var ld := _logged("MWGLOAD")
	check(ld.size() == 1, "skrypt LOAD wykonany raz (%d)" % ld.size())
	var l0: String = ld[0] if ld.size() > 0 else ""
	print("LOADOUT ", l0)
	check(l0.contains("empty=") and l0.contains("ID cannot be empty"), "pusty identyfikator – błąd")
	check(l0.contains("badfield=") and l0.contains("no defined new_index operation on usertype"), "nieznane pole – błąd")
	check(l0.contains("EffectParams require a valid magic effect id"), "nieznany efekt – błąd")
	check(l0.contains("invalid range type"), "zły zasięg efektu – błąd")
	check(l0.contains("gmst=2.5,3,hello"), "GMST: float, int, tekst")
	check(l0.contains("spelleff=2,7,strength"), "lista efektów: dopisanie, magnitudeMax ≥ magnitudeMin, zmiana pola")
	check(l0.contains("core=function"), "openmw.core w kontekście LOAD")
	check(int(lh.ext.content.loads) == 1, "content.loaded po skryptach LOAD")
	# --- w grze
	check(G("return require('openmw.types').Static.record('mwg_new_static').model") == "meshes/synth/test_crate.nif", "nowa statyka")
	check(G("return require('openmw.types').Static.record('mwg_copy_static').model") == "meshes/synth/test_crate.nif", "kopia rekordu")
	var misc = G("local r=require('openmw.types').Miscellaneous.record('mwg_new_misc'); local t=require('openmw.types').Miscellaneous.record('misc_synth_spoon'); return r.name .. '|' .. r.value .. '|' .. tostring(r.model == t.model) .. '|' .. tostring(r.weight == t.weight)")
	check(misc == "New Spoon|77|true|true", "przedmiot z szablonem (%s)" % [misc])
	check(main.db.get_object("mwg_new_misc").get("type", "") == "MISC" and String(main.db.get_object("mwg_new_misc").get("name", "")) == "New Spoon", "obiekt świata nowego przedmiotu")
	check(is_equal_approx(float(G("return require('openmw.core').getGMST('fMwgTest')")), 2.5), "core.getGMST float")
	check(G("return require('openmw.core').getGMST('iMwgInt')") == 3, "core.getGMST int")
	check(G("return require('openmw.core').getGMST('sMwgText')") == "hello", "core.getGMST tekst")
	var sp = G("local s=require('openmw.core').magic.spells.records['mwg_spell']; local e=s.effects; return s.name .. '|' .. s.type .. '|' .. s.cost .. '|' .. tostring(s.alwaysSucceedFlag) .. '|' .. #e .. '|' .. e[1].id .. '|' .. e[1].affectedAttribute .. '|' .. e[1].magnitudeMax .. '|' .. e[2].range .. '|' .. tostring(e[2].effect.id) .. '|' .. tostring(s)")
	check(sp == 'Mwg Spell|0|5|true|2|fortifyattribute|strength|20|1|restorehealth|ESM3_Spell["mwg_spell"]', "core.magic.spells: nowy czar (%s)" % [sp])
	var lamp = G("local r=require('openmw.types').Light.record('synth_lamp'); return r.radius .. '|' .. tostring(r.isFire) .. '|' .. tostring(r.isFlicker)")
	check(lamp == "1000|true|true", "światło: promień i flagi (%s)" % [lamp])
	check(G("return require('openmw.types').Book.record('synth_book').text") == "Changed text", "książka: tekst")
	check(G("return require('openmw.types').Potion.record('synth_potion') == nil") == true, "mikstura usunięta")
	check(G("return require('openmw.types').Potion.records['synth_potion'] == nil") == true, "mikstura usunięta (records)")
	# esmfallbacks.lua
	check(G("return require('openmw.core').getGMST('sCompanionShare')") == "Companion Share", "esmfallbacks: domyślny GMST")
	check(G("return require('openmw.types').Static.record('divinemarker').model") == "meshes/marker_divine.nif", "esmfallbacks: statyka znacznika")
	check(G("return require('openmw.types').Door.record('prisonmarker') ~= nil") == true, "esmfallbacks: drzwi znacznika więzienia")
	check(String(main.db.get_object("prisonmarker").get("type", "")) == "STAT", "obiekt świata innego typu bez zmian (osobne magazyny typów)")
	var en = G("local e=require('openmw.core').magic.effects.records['open']; local g=require('openmw.core').getGMST('sEffectOpen'); return tostring(e.name) .. '|' .. tostring(g)")
	var ep := String(en).split("|")
	check(ep.size() == 2 and (ep[0] == ep[1] or (ep[1] == "nil" and ep[0] == "sEffectOpen")), "esmfallbacks: nazwa efektu z GMST (%s)" % [en])
	check(G("local e=require('openmw.core').magic.effects.records[14]; return e and e.id") != null, "core.magic.effects.records[i]")
	check(String(G("return tostring(require('openmw.core').magic.enchantments.records[1])")).begins_with("ESM3_Enchantment"), "core.magic.enchantments.records")
	# GMST w mechanikach GDScript (magazyn rekordów) i brak warstw GDScript
	main.mechanic_runs.clear()
	var v = lh.ext.gmst_value("sCompanionShare")
	check(v == "Companion Share" and int(main.mechanic_runs.get("esm_fallbacks:gdscript", 0)) == 0, "gmst_value: magazyn rekordów, bez warstw GDScript (%s)" % [v])
	check(String(main.builder.actors.record("gmst", "fmwgtest").get("type", "")) == "float", "rekord GMST w magazynie portu")
	# world.createObject z nowego rekordu
	var oid = G("local w=require('openmw.world'); local o=w.createObject('mwg_new_misc'); o:teleport(w.players[1].cell, w.players[1].position); return o.recordId")
	check(oid == "mwg_new_misc", "world.createObject nowego rekordu (%s)" % [oid])
	# createRecordDraft + world.createRecord (ESMStore::insert, RefId::generated)
	var dr = G("local t=require('openmw.types'); local d=t.Miscellaneous.createRecordDraft({template=t.Miscellaneous.record('mwg_new_misc'), name='Gen Spoon', value=5}); return tostring(d)..'|'..d.name..'|'..d.value..'|'..tostring(d.model == t.Miscellaneous.record('misc_synth_spoon').model)..'|'..tostring(d.weight == t.Miscellaneous.record('misc_synth_spoon').weight)")
	check(dr == 'ESM3_Miscellaneous["mwg_new_misc"]|Gen Spoon|5|true|true', "createRecordDraft z szablonem (%s)" % [dr])
	var gen = G("local t=require('openmw.types'); local w=require('openmw.world'); local r=w.createRecord(t.Miscellaneous.createRecordDraft({template=t.Miscellaneous.record('mwg_new_misc'), name='Gen Spoon', value=5})); local r2=t.Miscellaneous.record(r.id); local o=w.createObject(r.id); o:teleport(w.players[1].cell, w.players[1].position); return r.id..'|'..tostring(r)..'|'..r2.name..'|'..o.recordId..'|'..t.Miscellaneous.record(o).value")
	var gs := String(gen).split("|")
	check(gs.size() == 5 and gs[0].begins_with("Generated:0x") and gs[1] == 'ESM3_Miscellaneous[%s]' % gs[0] and gs[2] == "Gen Spoon" and gs[3] == gs[0] and gs[4] == "5", "world.createRecord: identyfikator generowany, rekord i obiekt (%s)" % [gen])
	check(main.state.created.get("misc", {}).has(gs[0].to_lower()) if gs.size() > 0 else false, "rekord w GameState.created (zapisywany z grą)")
	var gsp = G("local c=require('openmw.core'); local w=require('openmw.world'); local d=c.magic.spells.createRecordDraft({name='Gen Spell', type=c.magic.SPELL_TYPE.Spell, cost=3, effects={{id='RestoreHealth', range=0, magnitudeMin=4, magnitudeMax=9, duration=2}}}); local r=w.createRecord(d); local r2=c.magic.spells.record(r.id); return r2.name..'|'..r2.cost..'|'..r2.effects[1].id..'|'..r2.effects[1].magnitudeMax")
	check(gsp == "Gen Spell|3|restorehealth|9", "czar utworzony przez world.createRecord (%s)" % [gsp])
	var bad = G("local ok, e = pcall(require('openmw.world').createRecord, {}); return tostring(ok)..'|'..tostring(e)")
	check(String(bad).begins_with("false|") and String(bad).contains("record expected"), "createRecord: nie-rekord – błąd (%s)" % [bad])
	await _frames(5)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_content", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
