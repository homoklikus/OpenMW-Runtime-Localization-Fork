extends SceneTree
## Etap 11B, blok B: animacje i walka z wbudowanych skryptów OpenMW 0.51:
##  * właściciele: combat_hit (combat/local.lua + interface.lua), animation (animationcontroller.lua),
##    actor_events (actorcontroller.lua, globalcontroller.lua) – Lua; pancerz/trudność GDScript nie działają;
##  * trafienie wręcz gracza w NPC i NPC w gracza: zdarzenie „Hit” (LuaManager::onHit) → I.Combat (pancerz zgodny
##    z MWCombat.armor_rating, trudność) → Actor._onHit → Class::onHit (MWCombat.apply_hit) – obrażenia raz;
##    chybienie, pocisk (sourceType ranged, ammo), handler I.Combat.addOnHitHandler, krew (SpawnVfx → world.vfx);
##  * animacje: playQueued / clearAnimationQueue (kolejka CharacterController), skipAnimationThisFrame,
##    addVfx/removeVfx/removeAllVfx, _onPlayAnimation (I.AnimationController – handler może pominąć animację),
##    klucze tekstowe, MWScript PlayGroup/LoopGroup na tej samej kolejce (skryptowa nie przerywana przez Lua);
##  * zdarzenia actorcontroller/globalcontroller: ModifyStat, Unequip, ModifyItemCondition, Lock/Unlock.
## godot --path godot -s res://tests/test_lua_combat.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua_combat --lua-scripts=<…>/mwgcombat.omwscripts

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

func LS(sid: String, code: String):
	return lh.runtime.run_local_snippet(sid, code)

## Liczba z wyniku fragmentu Lua (błąd – NAN, z wypisaniem).
func num(v) -> float:
	if v is float or v is int:
		return float(v)
	printerr("SNIPPET: ", v)
	return NAN

func _logged(tag: String) -> Array:
	var out := []
	for l in logbuf:
		var i := l.find(tag + " ")
		if i >= 0:
			out.append(l.substr(i + tag.length() + 1).strip_edges())
	return out

func _lua_errors() -> Array:
	var out := []
	for l in logbuf:
		if l.contains("Lua error") or l.contains("[E]"):
			out.append(l)
	return out

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(40)
	for sc in ["scripts/omw/combat/interface_local.lua", "scripts/omw/combat/interface_global.lua", "scripts/omw/combat/local.lua", "scripts/omw/combat/global.lua",
			"scripts/omw/combat/settingspage.lua", "scripts/omw/mechanics/animationcontroller.lua",
			"scripts/omw/mechanics/actorcontroller.lua", "scripts/omw/mechanics/globalcontroller.lua"]:
		check(lh.builtin_scripts.has(sc), "wbudowany skrypt włączony: " + sc)
	check(main.lua_owns("combat_hit") and main.lua_owns("animation") and main.lua_owns("actor_events"), "combat_hit, animation, actor_events należą do Lua")
	check(_lua_errors().is_empty(), "start bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	var cb = main.combat
	var pf: Dictionary = cb.player_fighter()
	var npc: Node3D = null
	for n in main.ai.actor_nodes():
		var nf: Dictionary = cb.fighter_of(n)
		if String(n.get_meta("mw_actor", "")) == "npc" and not nf.is_empty() and not cb.is_dead(nf) \
				and lh.runtime.has_local_scripts(String(n.get_meta("mw_sid"))) \
				and (cb.equipment(nf).values() as Array).any(func(e): return inv_has_health(e)):
			npc = n
			break
	if npc == null:
		for n in main.ai.actor_nodes():
			var f0: Dictionary = cb.fighter_of(n)
			print("CAND ", n.get_meta("mw_sid", ""), " ", n.get_meta("mw_actor", ""), " ap=", n.find_child("AnimationPlayer", true, false) != null,
				" eq=", (cb.equipment(f0).values() as Array).map(func(e): return [e.get("kind"), e.get("id")]) if not f0.is_empty() else [])
	check(npc != null, "NPC ze skryptami")
	if npc == null:
		_finish()
		return
	var nsid := String(npc.get_meta("mw_sid"))
	var nf: Dictionary = cb.fighter_of(npc)
	cb.set_health(nf, 1000.0)
	await _frames(2)

	# --- pancerz: I.Combat.getArmorRating = MWCombat.armor_rating
	var ar_lua := num(LS(nsid, "return require('openmw.interfaces').Combat.getArmorRating()"))
	var ar_gd: float = cb.armor_rating(nf)
	check(absf(ar_lua - ar_gd) < 0.01, "pancerz NPC: Lua %.3f = GDScript %.3f" % [ar_lua, ar_gd])

	# --- trafienie wręcz gracza (rzut 0 – trafienie; ręce – kondycja, bez pancerza), Class::onHit raz
	var fa0: float = cb.fatigue(nf)
	var t_hit := Time.get_ticks_msec()
	var hits0: int = cb.lua_hits
	var app0: int = cb.lua_hit_applied
	main.mechanic_runs.clear()
	var res: Dictionary = cb.melee(pf, nf, 0, 1.0, 0)
	await _frames(4)
	check(bool(res.get("lua", false)) and cb.lua_hits == hits0 + 1, "trafienie → zdarzenie Hit do Lua (%s)" % [res])
	check(cb.lua_hit_applied == app0 + 1, "Actor._onHit → Class::onHit raz (%d)" % (cb.lua_hit_applied - app0))
	var pw: bool = not cb.weapon(pf).is_empty()
	if bool(res.get("health", true)):
		check(cb.health(nf) < 1000.0, "obrażenia zdrowia gracza przez Lua")
	else:
		# kondycja odnawia się w czasie klatek oczekiwania (do ~12/s) – tolerancja rośnie z czasem, który upłynął
		var regen_tol := 0.4 + 12.0 * (Time.get_ticks_msec() - t_hit) / 1000.0
		check(absf((fa0 - cb.fatigue(nf)) - float(res.get("damage", 0.0))) < regen_tol, "ręce: kondycja −%.3f bez pancerza (%.3f, tolerancja %.2f)" % [float(res.get("damage", 0.0)), fa0 - cb.fatigue(nf), regen_tol])
	check(int(main.mechanic_runs.get("combat_hit:gdscript", 0)) == 0, "pancerz GDScript nie działa obok Lua (%s)" % [main.mechanic_runs])
	var hl := _logged("MWGHIT")
	check(not hl.is_empty() and String(hl.back()).begins_with("true melee player %s nil 1.00 0" % str(pw).to_lower()), "I.Combat.addOnHitHandler: dane trafienia (%s)" % [hl])

	# --- chybienie (rzut 99): bez obrażeń, Class::onHit z successful = false
	var h1: float = cb.health(nf)
	var f1: float = cb.fatigue(nf)
	var t_miss := Time.get_ticks_usec()
	cb.melee(pf, nf, 1, 0.5, 99)
	await _frames(4)
	# NPC w walce biegnie – kondycja może spaść najwyżej o koszt biegu (CharacterController::update)
	var miss_run: float = (Time.get_ticks_usec() - t_miss) / 1e6 * main.character.movement_loss(main.magic.normalized_encumbrance(nf), true, false, false)
	check(is_equal_approx(cb.health(nf), h1) and cb.fatigue(nf) >= f1 - miss_run - 0.001, "chybienie bez obrażeń")
	hl = _logged("MWGHIT")
	check(not hl.is_empty() and String(hl.back()).begins_with("false melee"), "chybienie: successful = false (%s)" % [hl.back() if not hl.is_empty() else ""])

	# --- pocisk: sourceType ranged, ammo
	var ammo := {"id": "synth_arrow", "rec": {"chop": [5, 5]}, "kind": "weapon"}
	var pr: Dictionary = cb.projectile_hit(pf, nf, {}, ammo, 1.0, 0)
	await _frames(4)
	hl = _logged("MWGHIT")
	check(not hl.is_empty() and String(hl.back()).begins_with("%s ranged player false synth_arrow" % str(bool(pr.get("success", false))).to_lower()),
		"pocisk: ranged + ammo (%s)" % [hl.back() if not hl.is_empty() else ""])

	# --- NPC z bronią trafia gracza: pancerz gracza w Lua (I.Combat), obrażenia zdrowia po pancerzu
	var att: Node3D = null
	for n in main.ai.actor_nodes():
		var af0: Dictionary = cb.fighter_of(n)
		if n != npc and not af0.is_empty() and not cb.is_dead(af0) and not cb.weapon(af0).is_empty():
			att = n
			break
	check(att != null, "NPC z bronią")
	if att != null:
		var af: Dictionary = cb.fighter_of(att)
		LS("player", "local h=require('openmw.types').Actor.stats.dynamic.health(require('openmw.self')); h.base = 1000; h.current = 1000")
		await _frames(3)
		var ph0: float = cb.health(pf)
		check(ph0 > 900.0, "zdrowie gracza ze skryptu self (%.0f)" % ph0)
		var r2: Dictionary = cb.melee(af, pf, 1, 1.0, 0)
		await _frames(4)
		var praw := float(r2.get("damage", 0.0))
		var par: float = cb.armor_rating(pf)
		var pexp := maxf(praw * maxf(praw / (praw + par), 0.25), 1.0) if praw > 0.0 else 0.0
		var diff := float(cb.difficulty) * 0.01
		if diff != 0.0 and praw > 0.0:
			pexp *= 1.0 + (diff * 5.0 if diff > 0.0 else diff / 5.0)
		check(bool(r2.get("success", false)) and absf((ph0 - cb.health(pf)) - pexp) < 0.01, "NPC → gracz: %.3f (oczekiwane %.3f z %.3f)" % [ph0 - cb.health(pf), pexp, praw])
		var ar_p := num(LS("player", "return require('openmw.interfaces').Combat.getArmorRating()"))
		check(absf(ar_p - par) < 0.01, "pancerz gracza: Lua %.3f = GDScript %.3f" % [ar_p, par])
		# NPC z bronią trafia NPC: zdrowie po pancerzu, krew (SpawnVfx → world.vfx.spawn). Ofiara z tarczą może losowo
		# zablokować cios (blockMeleeAttack: obrażenia 0, bez krwi) – ciosy do pierwszego niezablokowanego
		var r3 := {}
		var spawned := func(): return lh.ext.vfx_log.filter(func(e): return e[0] == "spawn")
		for k in 60:
			cb.set_health(nf, 1000.0)
			var sp0: int = spawned.call().size()
			var nh0: float = cb.health(nf)
			r3 = cb.melee(af, nf, 1, 1.0, 0)
			await _frames(5)
			var nraw := float(r3.get("damage", 0.0))
			var ar_now: float = cb.armor_rating(nf)          # zużycie pancerza i tarczy zmienia ocenę
			if bool(r3.get("blocked", false)):
				await _frames(20)
				check(nraw == 0.0 and is_equal_approx(cb.health(nf), nh0) and spawned.call().size() == sp0, "cios zablokowany tarczą: bez obrażeń i krwi (%s)" % [r3])
				continue
			var nexp := maxf(nraw * maxf(nraw / (nraw + ar_now), 0.25), 1.0)
			check(bool(r3.get("success", false)) and nraw > 0.0 and absf((nh0 - cb.health(nf)) - nexp) < 0.01, "NPC → NPC: %.3f (oczekiwane %.3f z %.3f)" % [nh0 - cb.health(nf), nexp, nraw])
			break
		check(not r3.is_empty() and not bool(r3.get("blocked", false)), "NPC → NPC: cios niezablokowany w 60 próbach")
		# zdarzenie lokalne → globalne SpawnVfx: kilka klatek; na szybkim sprzęcie – czekanie do 2 s
		var vl: Array = spawned.call()
		var t_vfx := Time.get_ticks_msec() + 2000
		while vl.is_empty() and Time.get_ticks_msec() < t_vfx:
			await _frames(1)
			vl = spawned.call()
		check(not vl.is_empty() and String(vl.back()[1]).ends_with("hard_particles.glb") and bool(vl.back()[3]), "krew trafienia: world.vfx.spawn (%s)" % [vl.back() if not vl.is_empty() else null])

	# --- actorcontroller: ModifyStat, globalcontroller: ModifyItemCondition, Lock/Unlock
	var fh: float = cb.fatigue(nf)
	var ft0 := Time.get_ticks_usec()
	lh.runtime.send_local_event(nsid, "ModifyStat", {"stat": "fatigue", "amount": -5.0})
	await _frames(3)
	# w tych klatkach zmęczenie się odnawia ((fFatigueReturnBase + fFatigueReturnMult) × fEndFatigueMult × wytrzymałość, < 12/s) – przy
	# wolnych klatkach (obciążony komputer) więcej niż stała tolerancja; spadek = 5 − odnowa
	var fdrop: float = fh - cb.fatigue(nf)
	var fregen := (Time.get_ticks_usec() - ft0) / 1e6 * 12.0
	# w walce NPC biegnie, a bieg męczy (CharacterController::update: fFatigueRunBase + fFatigueRunMult × obciążenie)
	var frun: float = (Time.get_ticks_usec() - ft0) / 1e6 * main.character.movement_loss(main.magic.normalized_encumbrance(nf), true, false, false)
	check(fdrop <= 5.05 + frun and fdrop >= 5.0 - fregen - 0.2, "ModifyStat (actorcontroller.lua): %.3f → %.3f (odnowa ≤ %.3f)" % [fh, cb.fatigue(nf), fregen])
	var eq: Dictionary = cb.equipment(nf)
	var slot := -1
	for s in eq:
		if inv_has_health(eq[s]):
			slot = int(s)
			break
	if slot >= 0:
		var c0: float = cb.item_health(eq[slot])
		var inv_sid := "inv|%s|%s" % [nsid, String(eq[slot].id)]
		lh.runtime.run_global_snippet("local w=require('openmw.world'); local a; for _,x in ipairs(w.activeActors) do if x.id == '%s' then a = x end end; local T=require('openmw.types'); local it=T.Actor.getEquipment(a, %d); require('openmw.core').sendGlobalEvent('ModifyItemCondition', {actor=a, item=it, amount=-3})" % [lh.lua_object_id(nsid), slot])
		await _frames(4)
		var c1: float = cb.item_health(cb.equipment(nf).get(slot, {}))
		check(absf(c1 - (c0 - 3.0)) < 0.01, "ModifyItemCondition → itemData.condition (%.0f → %.0f)" % [c0, c1])
		check(absf(num(LS(nsid, "return require('openmw.types').Item.itemData(require('openmw.types').Actor.getEquipment(require('openmw.self'), %d)).condition" % slot)) - c1) < 0.01, "itemData.condition odczyt")
		var e_local = LS(nsid, "require('openmw.types').Item.itemData(require('openmw.types').Actor.getEquipment(require('openmw.self'), %d)).condition = 1" % slot)
		check(e_local is Dictionary and String(e_local.get("__error", "")).contains("Only global or self"), "itemData przedmiotu z ekwipunku: zapis z lokalnego – błąd jak OpenMW (LObject)")
		var e_other = LS("player", "local a; for _,x in ipairs(require('openmw.nearby').actors) do if x.id == '%s' then a = x end end; require('openmw.types').Item.itemData(require('openmw.types').Actor.getEquipment(a, %d)).condition = 1" % [lh.lua_object_id(nsid), slot])
		check(e_other is Dictionary and String(e_other.get("__error", "")).contains("Only global or self"), "itemData: zapis z cudzego skryptu lokalnego – błąd")
	else:
		check(false, "NPC z przedmiotem o wytrzymałości w ekwipunku")

	# --- animacje: kolejka (playQueued, clearAnimationQueue), skip, VFX, _onPlayAnimation – aktor z animacjami
	# aktor NPC/stworzenie ze skryptami lokalnymi i grupami animacji z kluczem „start”
	var HX = preload("res://scripts/mw/mw_lua_host_ext.gd")
	var keyed := func(a: AnimationPlayer) -> bool:
		if a == null:
			return false
		for g in a.get_animation_list():
			if HX.has_group_start(a, String(g)):
				return true
		return false
	var ap: AnimationPlayer = null
	npc = null
	for n in main.ai.actor_nodes():
		var a2: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		if keyed.call(a2) and lh.runtime.has_local_scripts(String(n.get_meta("mw_sid", ""))) \
				and not cb.is_dead(cb.fighter_of(n)):
			npc = n
			ap = a2
			break
	if npc == null and main.player_body != null and keyed.call(main.player_body.active_player()):
		npc = main.player                       # dane syntetyczne: NPC bez animacji – NpcAnimation gracza (skrypt PLAYER)
		ap = main.player_body.active_player()
		nsid = "player"
	check(npc != null, "aktor ze skryptami i animacjami z kluczami tekstowymi")
	if nsid != "player":
		nsid = String(npc.get_meta("mw_sid")) if npc != null else ""
	var group := ""
	if ap != null:
		for g in ap.get_animation_list():
			if not String(g).begins_with("death") and HX.has_group_start(ap, String(g)) and (group == "" or group == "idle"):
				group = String(g)
	check(group != "", "grupa animacji NPC")
	if group != "":
		LS(nsid, "local a=require('openmw.animation'); a.playQueued(require('openmw.self'), '%s', {loops = 2})" % group)
		await _frames(3)
		var la = preload("res://scripts/mw/mw_anim_layers.gd").of(ap)
		var q = preload("res://scripts/mw/mw_anim_queue.gd").of(la)
		check(q.queue.size() == 1 and q.is_scripted_playing() and la.has_state(group), "playQueued: kolejka, stan na warstwach (%s)" % [q.queue])
		check(LS(nsid, "return require('openmw.animation').isPlaying(require('openmw.self'), '%s')" % group) == true, "isPlaying z kolejki")
		check(la.play_scripted_only, "kolejka skryptowa: setPlayScriptedOnly")
		check(not la.play("idle", 0), "animacja nieskryptowa nie przerywa skryptowej (mPlayScriptedOnly)")
		LS(nsid, "require('openmw.animation').skipAnimationThisFrame(require('openmw.self'))")
		var t0: float = la.current_time(group)
		await _frames(1)
		check(is_equal_approx(la.current_time(group), t0), "skipAnimationThisFrame zatrzymuje krok w klatce")
		var moved := false                        # pętla (loops = 2) może w tym czasie wrócić na początek – liczy się każdy krok
		for i in 30:
			await process_frame
			moved = moved or absf(la.current_time(group) - t0) > 1e-5
		check(moved or not la.is_playing(group), "animacja płynie dalej po pominiętej klatce (%.4f → %.4f)" % [t0, la.current_time(group)])
		LS(nsid, "require('openmw.animation').clearAnimationQueue(require('openmw.self'), true)")
		await _frames(2)
		check(q.queue.is_empty() and not la.has_state(group) and not la.play_scripted_only, "clearAnimationQueue(true)")
		# MWScript PlayGroup → ta sama kolejka (skryptowa), LoopGroup z liczbą pętli
		main.script_host.play_group({"node": npc}, group, 1, false, 4294967295)
		await _frames(2)
		var scripted_expected := group != "idle"          # „PlayGroup idle” – wpis nieskryptowy (czyści animacje skryptowe)
		check(q.queue.size() == 1 and q.is_scripted_playing() == scripted_expected and la.has_state(group), "MWScript PlayGroup na kolejce animacji (%s)" % [q.queue])
		LS(nsid, "require('openmw.animation').clearAnimationQueue(require('openmw.self'), false)")
		await _frames(2)
		check(q.queue.size() == (1 if scripted_expected else 0), "clearAnimationQueue(false) usuwa tylko nieskryptowe")
		if ap.has_animation("idle") and group != "idle":
			main.script_host.play_group({"node": npc}, "idle", 1, false, 4294967295)
			await _frames(3)
			check(q.queue.is_empty() or not q.is_scripted_playing(), "PlayGroup idle kończy animację skryptową")
		elif not ap.has_animation("idle"):
			check(not q.play_group("idle", 1, 0, true), "PlayGroup bez grupy idle – brak zmiany (hasAnimation)")
		LS(nsid, "require('openmw.animation').clearAnimationQueue(require('openmw.self'), true)")
		# _onPlayAnimation: handler pomija grupę (options.skip), animacja nie startuje
		await _frames(2)
		var ok_lua: bool = main.char_play(nsid, la, group, 7, 15, true, 1.0, "start", "stop", 0.0, 0, false)
		await _frames(2)
		check(ok_lua and la.has_state(group), "char_play przez _onPlayAnimation odtwarza animację")
		check(_logged("MWGPLAY").any(func(l): return String(l).begins_with(group + " 7 start")), "handler _onPlayAnimation dostaje opcje (%s)" % [_logged("MWGPLAY")])
		la.disable(group)
		# klucze tekstowe → _onAnimationTextKey (I.AnimationController.addTextKeyHandler)
		la.play(group, 7, 15, true, 1.0, "start", "stop", 0.0, 0)
		await _frames(int(ap.get_animation(group).length * 70.0) + 10)
		check(not _logged("MWGKEY").is_empty() or (ap.get_animation(group).get_meta("mw_text_keys", []) as Array).is_empty(),
			"klucze tekstowe do Lua (%d)" % _logged("MWGKEY").size())
	# baza bez sekcji [Blood]: wartości domyślne OpenMW – nil przerywał obsługę Hit przed odjęciem zdrowia
	check(main.lua_host.runtime.run_global_snippet("return require('openmw.core').getGMST('Blood_Texture_Name_1')") == "Skeleton (White)" and String(main.fallback("Blood_Model_2")) != "",
		"Blood_* bez danych gracza – domyślne OpenMW")
	# grupa broni jak w danych gry: klucze „chop start”, bez samego „start” – zamach przez _onPlayAnimation musi ruszyć
	var wan := Animation.new()
	wan.length = 2.0
	wan.set_meta("mw_text_keys", [[0.0, "chop start"], [0.2, "chop min attack"], [0.8, "chop max attack"], [1.2, "chop hit"]])
	ap.get_animation_library(ap.get_animation_library_list()[0]).add_animation("mwgsword", wan)
	var wla = preload("res://scripts/mw/mw_anim_layers.gd").of(ap)
	check(main.lua_host.ext.lua_anim_actors.has(nsid), "animacje aktora prowadzi Lua (animationcontroller.lua)")
	check(main.char_play(nsid, wla, "mwgsword", 10, 15, false, 1.0, "chop start", "chop max attack", 0.0, 0, false) and wla.has_state("mwgsword"),
		"grupa broni bez klucza „start” gra przez Lua")
	wla.disable("mwgsword")
	# VFX na aktorze
	LS(nsid, "require('openmw.animation').addVfx(require('openmw.self'), 'meshes/synth/hard_particles.nif', {vfxId = 'mwgfx', loop = true})")
	await _frames(3)
	check(preload("res://scripts/mw/mw_vfx.gd").find(npc, "mwgfx").size() == 1, "addVfx: efekt przypięty do aktora")
	LS(nsid, "require('openmw.animation').removeVfx(require('openmw.self'), 'mwgfx')")
	await _frames(3)
	check(preload("res://scripts/mw/mw_vfx.gd").find(npc, "mwgfx").is_empty(), "removeVfx")
	LS(nsid, "local a=require('openmw.animation'); a.addVfx(require('openmw.self'), 'meshes/synth/hard_particles.nif', {vfxId='x1', loop=true}); a.addVfx(require('openmw.self'), 'meshes/synth/hard_particles.nif', {vfxId='x2', loop=true})")
	await _frames(3)
	LS(nsid, "require('openmw.animation').removeAllVfx(require('openmw.self'))")
	await _frames(3)
	check(preload("res://scripts/mw/mw_vfx.gd").find(npc, "x1").is_empty() and preload("res://scripts/mw/mw_vfx.gd").find(npc, "x2").is_empty(), "removeAllVfx")
	await _frames(5)
	check(_lua_errors().is_empty(), "bez błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func inv_has_health(e: Dictionary) -> bool:
	return preload("res://scripts/mw/mw_inventory.gd").has_item_health(String(e.get("kind", "")), e.get("rec", {}))

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_combat", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(1 if failures.size() > 0 else 0)
