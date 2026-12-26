extends RefCounted
## AI aktorów (etap 8) – OpenMW 0.51 apps/openmw/mwmechanics: AiSequence (kolejka pakietów z rekordu AI_W/T/E/F/A
## i ze skryptów, powtarzanie, „done”, GetCurrentAIPackage), AiWander (wybór bezczynności wg szans idle2…idle9 ×
## fIdleChanceMultiplier, dozwolone punkty siatki ścieżek w promieniu od miejsca startu i w tej samej składowej,
## spacer wokół startu bez siatki, czas trwania w godzinach gry), AiTravel (zasięg 7168, tolerancja końca),
## AiEscort (czekanie na podążającego: 450/250 + połowa aktora), AiFollow (dystans podążania, bieg > 450), AiActivate,
## AiPackage::pathTo (ścieżka po siatce PGRD, punkty pośrednie, wykrywanie utknięcia i omijanie – obstacle.cpp),
## powitanie (Actors::updateGreetingState: iGreetDistanceMultiplier × Hello, odwrócenie do gracza na
## iGreetDuration, reset po fGreetDistanceReset), prędkości chodu/biegu NPC i stworzeń (getWalkSpeed/getRunSpeed).
##
## Stan trwały (zapis gry): GameState.actors[sid]["ai"] = {"packages": [{"type", …, "remaining", "repeat"}],
## "done", "last", "start": [x, y, z] MW}; pozycja aktora przesuniętego przez AI – GameState.refs[sid].mw.

const MWActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")
const WeaponAnim := preload("res://scripts/mw/mw_weapon_anim.gd")
const AnimLayers := preload("res://scripts/mw/mw_anim_layers.gd")
const PathgridScript := preload("res://scripts/mw/mw_pathgrid.gd")
const NavmeshScript := preload("res://scripts/mw/mw_navmesh.gd")
const TYPE_ID := {"wander": 0, "travel": 1, "escort": 2, "follow": 3, "activate": 4, "combat": 5, "pursue": 6,
	"avoiddoor": 7, "face": 8, "breathe": 9, "internaltravel": 10, "cast": 11}
const REACTION := 0.25                  # AiReactionTimer (s)
const WANDER_REACTION_DEVIATION := 0.1   # AiReactionTimer::sDeviation
const DESTINATION_TOLERANCE := 64.0     # AiWander
const DEFAULT_TOLERANCE := 32.0         # pathfinding.hpp: domyślna odległość osiągnięcia celu (3D)
const MIN_TOLERANCE := 1.0
const MIN_WANDER := 128.0               # minimumWanderDistance
const TRAVEL_FINISH := 2.0
const MAX_TRAVEL := 7168.0
const IDLE_CHECK := 1.5
const COUNT_BEFORE_RESET := 10
const UNITS := MWCoords.UNITS_PER_METER

var main
var rng := RandomNumberGenerator.new()
var graphs := {}                        # klucz komórki → MWPathgrid
var rt := {}                            # sid → stan chwilowy (węzeł, ścieżka, liczniki)
var enabled := true

var combat_ai = null                      # AiCombat (mw_ai_combat.gd)

func _init(game_main) -> void:
	main = game_main
	combat_ai = preload("res://scripts/mw/mw_ai_combat.gd").new(self)

func _gmst(id: String, def) -> Variant:
	# GMST stałe w trakcie gry (OpenMW: ESMStore) – wartości zapamiętane, póki ten sam magazyn rekordów
	# (sprawdzany raz na klatkę w tick i przy pierwszym pytaniu w klatce)
	var fr := Engine.get_process_frames()
	if fr != _gm_frame:
		_gm_frame = fr
		_gm_validate()
	if _gm.has(id):
		return _gm[id]
	var g: Dictionary = main.builder.actors.record("gmst", id.to_lower())
	if g.is_empty() or not g.has("value"):
		return def
	_gm[id] = g.value
	return g.value

func _gm_validate() -> void:
	var recs = main.builder.actors
	var store = recs._records.get("gmst")
	var dyn = recs.dynamic.get("gmst")
	if not is_same(store, _gm_store) or not is_same(dyn, _gm_dyn) or not is_same(recs, _gm_src):
		_gm.clear()
		_gm_store = store
		_gm_dyn = dyn
		_gm_src = recs

var _gm_frame := -1
var _gm := {}
var _gm_store = null
var _gm_dyn = null
var _gm_src = null

# --- siatki ścieżek ----------------------------------------------------------------------------------------

var _doors := {}          # klucz komórki → [[sid, pozycja MW, obrót z]] drzwi (proximityToDoor)

func cell_key_at(mw: Vector3) -> String:
	if not main.interior.is_empty():
		return "int:" + main.interior.to_lower()
	return main.db.exterior_key(Vector2i(floori(mw.x / 8192.0), floori(mw.y / 8192.0)))

func graph(key: String):
	if not graphs.has(key):
		graphs[key] = PathgridScript.from_cell(main.db.get_cell(key))
	return graphs[key]

# --- aktorzy -----------------------------------------------------------------------------------------------

static func mw_pos(n: Node3D) -> Vector3:
	return MWCoords.godot_to_mw(n.global_position)

func actor_nodes() -> Array:
	# Przegląd wszystkich odniesień komórek (tysiące węzłów) tylko przy zmianie ich zestawu: podpis to klucze
	# wczytanych komórek i liczby dzieci Refs (dodanie, usunięcie, przeniesienie aktora go zmienia); kolejność
	# i wynik jak przy pełnym przeglądzie, wyłączenie (Disable) sprawdzane przy każdym wywołaniu.
	_refresh_actor_lists()
	var out := []
	for n in _an_all:
		if is_instance_valid(n) and not n.get_meta("mw_disabled", false):
			out.append(n)
	return out

var _an_sig := []
var _an_all := []                      # aktorzy (CharacterBody3D), także wyłączeni
var _an_refs := []                     # wszystkie odniesienia z mw_actor (kolejność komórek i dzieci)

## Węzeł aktora wymieniony w miejscu (main._on_ref_changed): lista do ponownego przeglądu – bez tego nowy węzeł zostawał
## bez AI do zmiany komórek.
func invalidate_actors() -> void:
	_an_sig = []

## Aktorzy (włączeni) z pakietem walki – jak in_combat, jednym przebiegiem.
func fighting_now() -> Array:
	if combat_ai != null and combat_ai._roster_frame == Engine.get_process_frames() and enabled:
		return combat_ai._fighting                    # przegląd z tej klatki już jest (strony walki)
	var out := []
	var acts: Dictionary = main.state.actors
	for n in actor_nodes():
		var a = acts.get(String(n.get_meta("mw_sid", "")))
		var st = a.get("ai") if a != null else null
		if st == null:
			st = ai_state(n)
		for p in st.packages:
			if String(p.get("type", "")) == "combat":
				out.append(n)
				break
	return out

func _refresh_actor_lists() -> void:
	var sig := []
	for key in main.loaded:
		var cell: Node = main.loaded[key]
		var refs: Node = cell.get_node_or_null("Refs") if is_instance_valid(cell) else null
		sig.append(key)
		sig.append(refs.get_instance_id() if refs != null else 0)
		sig.append(refs.get_child_count() if refs != null else -1)
	if sig == _an_sig:
		return
	_an_sig = sig
	_an_all.clear()
	_an_refs.clear()
	for key in main.loaded:
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if n.has_meta("mw_actor"):
				_an_refs.append(n)
				if n is CharacterBody3D:
					_an_all.append(n)

## Ciała aktorów (CharacterBody3D) we wczytanych komórkach, także wyłączonych – wykluczenia zapytań kamery.
func actor_bodies() -> Array:
	_refresh_actor_lists()
	return _an_all.duplicate()

## Wszystkie odniesienia aktorów we wczytanych komórkach (także wyłączone) – jak przegląd Refs z has_meta.
func actor_refs() -> Array:
	_refresh_actor_lists()
	var out := []
	for n in _an_refs:
		if is_instance_valid(n):
			out.append(n)
	return out

func _record(n: Node) -> Dictionary:
	var base := String(n.get_meta("mw_base", "")).to_lower()
	var r: Dictionary = main.builder.actors.record("npc", base)
	return r if not r.is_empty() else main.builder.actors.record("creature", base)

## Stan AI aktora w GameState (tworzony z rekordu przy pierwszym użyciu – AiSequence::fill).
func ai_state(n: Node) -> Dictionary:
	var sid := String(n.get_meta("mw_sid", ""))
	var known = main.state.actors.get(sid) if main.state.actors is Dictionary else null      # najczęściej: stan już jest
	if known != null:
		var s = known.get("ai")
		if s is Dictionary:
			return s
	var a: Dictionary = main.combat._actor_state({"sid": sid})
	if not a.get("ai") is Dictionary:
		var pk := []
		for p in (_record(n).get("ai", {}) as Dictionary).get("packages", []):
			pk.append(_package_from_record(p))
		a["ai"] = {"packages": pk, "done": false, "last": -1}
	return a.ai

func _package_from_record(p: Dictionary) -> Dictionary:
	var d: Dictionary = p.duplicate(true)
	match String(p.get("type", "")):
		"face":
			d["priority"] = 2
		"cast":
			d["priority"] = 3                    # AiCast: priorytet 3, bez anulowania innych pakietów
		"wander":
			d["remaining"] = float(p.get("duration", 0))
		"escort", "follow":
			d["remaining"] = float(p.get("duration", 0))
			d["max_dist"] = 450.0
	return d

func current_package(n: Node) -> Dictionary:
	var pk: Array = ai_state(n).packages
	return pk[0] if not pk.is_empty() else {}

## GetCurrentAIPackage (bez walki/pościgu – jak OpenMW dla skryptów): −1 brak.
func current_type(n: Node) -> int:
	return int(ai_state(n).get("last", -1))         # getLastRunTypeId: ostatni wykonywany (execute), nie nałożony

## AiSequence::stack z poziomu skryptu (AiWander, AiTravel, …): pakiety „właściwe” są zastępowane.
func stack(n: Node, pkg: Dictionary, cancel_other := true) -> void:
	var st := ai_state(n)
	var p := _package_from_record(pkg)
	# pakiet „właściwy” przerywa walkę; towarzyszenie – także walkę między obiema stronami
	if int(TYPE_ID.get(String(p.get("type", "")), 9)) <= 4:
		if String(p.get("type", "")) in ["follow", "escort"]:
			var tn := _target_node(String(p.get("target", "")))
			if tn != null and combat_ai != null:
				var news: Dictionary = combat_ai.siding(tn)
				var olds: Dictionary = combat_ai.siding(n as Node3D)
				for s in olds:
					if olds[s] != main.player:
						_stop_combat_with(olds[s], news.keys())
				for s in news:
					if news[s] != main.player:
						_stop_combat_with(news[s], olds.keys())
		clear_combat(n)
	if combat_ai != null:
		combat_ai._siding_frame = -1
	if String(p.get("type", "")) == "pursue":
		_stack_return(n, st)
	if cancel_other:
		st.packages = (st.packages as Array).filter(func(x): return int(TYPE_ID.get(String(x.get("type", "")), 9)) > 4)
	var pri := int(p.get("priority", 0))
	var inserted := false
	for i in (st.packages as Array).size():
		if int(st.packages[i].get("priority", 0)) <= pri:
			st.packages.insert(i, p)
			inserted = true
			break
	if not inserted:
		st.packages.append(p)
	if combat_ai != null:
		combat_ai._roster_frame = -1            # nowy pakiet walki/podążania – od razu w przeglądzie stron walki
	st.done = false
	var r := _rt(n)
	reset_path(r)
	if cancel_other:
		r.wstate = "choose"                 # mAiState.reset() tylko przy anulowaniu poprzednich
		r.wreact = _reaction_initial()      # nowy AiWanderStorage – nowy AiReactionTimer
	if String(p.get("type", "")) == "wander":
		ai_state(n).erase("start")

func _rt(n: Node) -> Dictionary:
	var sid := String(n.get_meta("mw_sid", ""))
	if not rt.has(sid) or rt[sid].node != n:
		rt[sid] = {"node": n, "path": [], "dest": Vector3.INF, "reaction": rng.randf() * REACTION, "wreact": _reaction_initial(), "wstate": "choose",
			"idle_t": 0.0, "idle_anim": "", "check_idle": 0.0, "allowed": null, "stuck_t": 0.0, "evade_t": 0.0,
			"stuck_count": 0, "last_pos": mw_pos(n), "moving": false, "greet": "none", "greet_timer": 0,
			"greet_t": 0.0, "follow_moving": false, "travel_t": TRAVEL_FINISH, "anim": "", "run": false}
	return rt[sid]

# --- ruch --------------------------------------------------------------------------------------------------

## Prędkość chodu/biegu (jedn. MW/s): Npc::getWalkSpeed (fMinWalkSpeed…fMaxWalkSpeed wg szybkości),
## bieg × (0,01 × atletyka × fAthleticsRunBonus + fBaseRunMultiplier); stworzenia – fMin/MaxWalkSpeedCreature.
func speeds(n: Node) -> Vector2:
	var f: Dictionary = main.combat.fighter_of(n)
	var at: Array = main.combat.attributes(f)
	var spd := float(at[4]) if at.size() > 4 else 50.0
	var creature: bool = f.get("kind", "") == "creature"
	var mn := float(_gmst("fMinWalkSpeedCreature" if creature else "fMinWalkSpeed", 5.0 if creature else 100.0))
	var mx := float(_gmst("fMaxWalkSpeedCreature" if creature else "fMaxWalkSpeed", 300.0 if creature else 200.0))
	var walk := mn + 0.01 * spd * (mx - mn)
	# Npc::getWalkSpeed: × (1 − fEncumberedMoveEffect × obciążenie) (Ciężar/Lekkość w obciążeniu); przeciążony
	# (> 1) stoi – Npc/Creature::getSpeed; stworzenie: bieg = chód
	var enc: float = main.magic.normalized_encumbrance(f) if main.magic != null else 0.0
	if not creature:
		walk = maxf(0.0, walk * (1.0 - float(_gmst("fEncumberedMoveEffect", 0.3)) * enc))
	var athl: float = float(main.combat.skill(f, 8))       # atletyka (raz – także do pływania)
	var run := walk if creature else walk * (0.01 * athl * float(_gmst("fAthleticsRunBonus", 1.0)) + float(_gmst("fBaseRunMultiplier", 1.75)))
	# Creature::getMaxSpeed: stworzenie latające (canFly) – prędkość lotu (fMin/fMaxFlySpeed), nie chodu
	if creature and bool(n.get("can_fly")) and main.magic != null:
		walk = main.magic.fly_speed(f, 0.0)
		run = walk
	if enc > 1.0:
		if "swim_speed" in n:
			n.swim_speed = 0.0
		return Vector2.ZERO
	# getSwimSpeedImpl: (bieg albo chód) × (1 + 0,01 × Szybkie pływanie) × (fSwimRunBase + 0,01 × atletyka ×
	# fSwimRunAthleticsMult) – prędkość pływania aktora (m/s)
	if creature and "aquatic" in n:
		n.aquatic = is_pure_water_creature(n)   # PhysicsActor::mIsAquatic (stopień nie wyprowadza z wody)
	if "swim_speed" in n and main.magic != null:
		var swift: float = main.magic.magnitude_of(f, main.magic.FX_SWIFT_SWIM)
		var base: float = run if bool(n.get("want_run")) else walk
		n.swim_speed = base * (1.0 + 0.01 * swift) * (float(_gmst("fSwimRunBase", 0.5)) + 0.01 * athl
			* float(_gmst("fSwimRunAthleticsMult", 0.1))) / UNITS
	if not creature and main.magic != null:
		var wm: float = main.magic.werewolf_run_mult(f, n)        # wilkołak biegnący bez broni
		run *= wm
		if "swim_speed" in n:
			n.swim_speed *= wm
	return Vector2(walk, run)

func _stop(n: CharacterBody3D) -> void:
	n.move_input = Vector2.ZERO
	n.want_run = false
	_rt(n).moving = false

## steering.hpp getAngularVelocity: 15° na klatkę przy 60 kl./s × max(szybkość / 200, 1), rad/s; [Game] smooth movement –
## wolniej przy małym kącie.
func turn_step(n: Node3D, diff: float, dt: float) -> float:
	var step := deg_to_rad(15.0 * 60.0) * maxf(_max_speed(n) / 200.0, 1.0) * dt
	if main.get("settings") is Dictionary and bool(main.settings.get("smooth_movement", false)):
		step *= minf(absf(diff) / PI + 0.1, 0.5)
	return step

## smoothTurn w osi Z (zTurn): kąt MW (0 = +Y, zgodnie z ruchem wskazówek); w granicach eps – bez obrotu i true.
func _turn_to(n: Node3D, mw_target: Vector3, dt: float, eps := deg_to_rad(0.5)) -> bool:
	var here := mw_pos(n)
	var d := Vector2(mw_target.x - here.x, mw_target.y - here.y)
	if d.length() < 1.0:
		return true
	var want := -atan2(d.x, d.y)                       # Godot: obrót wokół +Y, przód = −Z = MW +Y
	var diff := wrapf(want - n.rotation.y, -PI, PI)
	if absf(diff) < eps:
		return true
	var step := turn_step(n, diff, dt)
	n.rotation.y = want if absf(diff) <= step else n.rotation.y + signf(diff) * step
	return false

## smoothTurn(actor, getXAngleToPoint(...), 0): pochylenie ruchu ku celowi (AiPackage::pathTo, AiCombat) – tylko
## gdy aktor może się poruszać w osi Z (canActorMoveByZAxis: pływa albo leci); inaczej pochylenie zerowane.
func _pitch_to(n: Node3D, mw_target: Vector3, dt: float) -> void:
	if not "ai_pitch" in n:
		return
	var want := 0.0
	if n.has_method("can_move_by_z") and n.can_move_by_z():
		var d := mw_target - mw_pos(n)
		if d.length() > 1.0:
			want = asin(clampf(d.z / d.length(), -1.0, 1.0))
	var diff := want - float(n.ai_pitch)
	var step := turn_step(n, diff, dt)
	n.ai_pitch = want if absf(diff) <= step else float(n.ai_pitch) + signf(diff) * step

## Class::isPureWaterCreature: canSwim i nie dwunożne, nie lata, nie chodzi (NPC – nigdy).
func is_pure_water_creature(n: Node) -> bool:
	var rec: Dictionary = main.builder.actors.record("creature", String(n.get_meta("mw_base", "")).to_lower())
	if rec.is_empty():
		return false
	return bool(rec.get("swims", false)) and not bool(rec.get("bipedal", false)) \
		and not bool(rec.get("flies", false)) and not bool(rec.get("walks", false))

## AiPackage::getNavigatorFlags → warstwy siatki (mw_navmesh): 1 – podłoże (Flag_walk), 2 – obszar wody
## (Flag_swim), 4 – połączenia przez drzwi (Flag_openDoor: aktor otwiera drzwi, pakiet inny niż AiWander). Pływanie: stworzenie tylko wodne albo pakiet inny niż AiWander i aktor umie pływać (NPC zawsze,
## stworzenie „swims”); chodzenie: NPC albo stworzenie chodzące / dwunożne. AiWander nie wchodzi do wody.
func nav_layers(n: Node, r: Dictionary) -> int:
	var p = r.get("pkg")
	var wander := p is Dictionary and String((p as Dictionary).get("type", "")) == "wander"
	var is_npc := String(main.db.get_object(String(n.get_meta("mw_base", ""))).get("type", "")) == "NPC_"
	var rec: Dictionary = {} if is_npc else main.builder.actors.record("creature", String(n.get_meta("mw_base", "")).to_lower())
	var can_swim := is_npc or bool(rec.get("swims", false)) or bool(rec.get("bipedal", false))
	var can_walk := is_npc or bool(rec.get("walks", false)) or bool(rec.get("bipedal", false))
	var layers := 0
	# mAllowActorsToFollowOverWaterSurface (domyślnie tak): AiFollow przez wodę także bez umiejętności pływania; hasWaterWalking
	var follow: bool = p is Dictionary and String((p as Dictionary).get("type", "")) == "follow" and bool(main.settings.get("follow_over_water", true))
	var ww: bool = not can_swim and not wander and not follow and main.magic != null and main.magic.main != null \
		and main.magic.magnitude_of(main.combat.fighter_of(n), main.magic.FX_WATER_WALKING) > 0.0
	if is_pure_water_creature(n) or (not wander and (can_swim or follow or ww)):
		layers |= NavmeshScript.LAYER_WATER
	if can_walk:
		layers |= NavmeshScript.LAYER_GROUND
	if not wander and can_open_doors(n):
		layers |= NavmeshScript.LAYER_DOOR        # Flag_openDoor: połączenia przez drzwi
	return layers if layers != 0 else NavmeshScript.LAYER_GROUND

## Class::isPureFlyingCreature: canFly i nie dwunożne, nie pływa, nie chodzi.
func is_pure_flying_creature(n: Node) -> bool:
	var rec: Dictionary = main.builder.actors.record("creature", String(n.get_meta("mw_base", "")).to_lower())
	if rec.is_empty():
		return false
	return bool(rec.get("flies", false)) and not bool(rec.get("bipedal", false)) \
		and not bool(rec.get("swims", false)) and not bool(rec.get("walks", false))

## AiPackage::pathTo: ścieżka po siatce (przebudowa, gdy cel się zmienił), punkty pośrednie, utknięcie
## i omijanie. → true, gdy cel osiągnięty (odległość ≤ tolerance).
## AiPackage::pathTo: idzie do celu po drodze z siatki ścieżek; → true po dojściu.
## * cel osiągnięty, gdy odległość 3D ≤ tolerancji (DEFAULT_TOLERANCE 32 j.),
## * drogę liczy co reakcję (AI_REACTION_TIME), gdy brak drogi, jej koniec odbiega od celu o > 10 j. (w poziomie)
##   albo zmieniła się komórka; koniec drogi dalej niż 100 j. od celu → cel dopisany,
## * skrótu prosto do celu nie ma dla chodzących (OpenMW: tylko latające/pływające – canActorMoveByZAxis),
## * PathFinder::update: punkty zdejmowane po odległości w poziomie < tolerancji punktu
##   (2 × prędkość × dt + 1,2 × połowa szerokości), ostatni – < DEFAULT_TOLERANCE; pusta droga = koniec.
## Kolejność źródeł drogi jak PathFinder::buildPath: siatka nawigacji (mw_navmesh) → siatka ścieżek → prosto.
## Co reakcję: openDoors (drzwi na drodze otwierane przez NPC/stworzenia dwunożne, poza AiWander).
func path_to(n: CharacterBody3D, dest: Vector3, dt: float, tolerance := DEFAULT_TOLERANCE, run := false) -> bool:
	var r := _rt(n)
	var here := mw_pos(n)
	if here.distance_to(dest) <= tolerance:
		r.path = []
		r.path_built = false
		_stop(n)
		return true
	var key := cell_key_at(here)
	var _pt := Time.get_ticks_usec() if _perf_ai else 0
	r.path_react = float(r.get("path_react", 0.0)) - dt
	if float(r.path_react) <= 0.0:
		r.path_react = REACTION
		if can_open_doors(n):
			open_doors(n, r)
		var p0: Array = r.path
		# AiPackage::shortcutPath: aktor poruszający się w osi Z (pływa/leci) przy wolnej drodze (World | Door)
		# płynie prosto do celu; po utracie skrótu droga budowana od nowa
		var was_short := bool(r.get("shortcut", false))
		r.shortcut = n.has_method("can_move_by_z") and n.can_move_by_z() and _world_clear(here, dest, true)
		if bool(r.shortcut):
			r.path = [dest]
			r.path_built = true
			r.path_nav = false
			r.path_cell = key
		elif was_short or p0.is_empty() or path_distance((p0.back() as Vector3), dest) > 10.0 \
				or String(r.get("path_cell", "")) != key or not bool(r.get("path_built", false)) \
				or (not bool(r.get("path_nav", false)) and main.navmesh != null and main.navmesh.has_cell(key)):
			_pt = _sec("path.react", _pt)
			build_path_for(r, here, dest, key, n)
			_pt = _sec("path.build", _pt)
	_pt = _sec("path.react", _pt)
	var sp := speeds(n)
	_pt = _sec("path.speeds", _pt)
	var speed: float = sp.y if run else sp.x
	var point_tol := maxf(MIN_TOLERANCE, 2.0 * speed * dt + 1.2 * half_width(n))
	while (r.path as Array).size() > 1 and _dist2d(r.path[0], here) < point_tol:
		r.path.pop_front()
	# UpdateFlag_RemoveLoops (co reakcję, droga z siatki nawigacji): pomija punkty, gdy aktor jest już przy
	# dalszym odcinku i ma do niego prostą drogę
	if bool(r.get("path_nav", false)) and float(r.path_react) == REACTION and (r.path as Array).size() > 1:
		var begin := 0
		for i in range(1, (r.path as Array).size()):
			var a2: Vector3 = r.path[i - 1]
			var b2: Vector3 = r.path[i]
			if _dist_to_segment(here, a2, b2) < point_tol and main.navmesh.valid_shortcut(key, here, b2):
				begin = i
		for i in begin:
			r.path.pop_front()
	# UpdateFlag_CanMoveByZ: ostatni punkt zdejmowany po odległości 3D (pływak pod celem nie „dochodzi” do niego)
	if (r.path as Array).size() == 1:
		var by_z: bool = n.has_method("can_move_by_z") and n.can_move_by_z()
		var dl: float = (r.path[0] as Vector3).distance_to(here) if by_z else _dist2d(r.path[0], here)
		if dl < DEFAULT_TOLERANCE:
			r.path.pop_front()
	_pt = _sec("path.prune", _pt)
	if (r.path as Array).is_empty() and bool(r.get("path_built", false)):
		r.path_built = false                         # checkPathCompleted
		_turn_to(n, dest, dt)
		_pitch_to(n, dest, dt)
		_stop(n)
		return true
	if (r.path as Array).is_empty():
		_stop(n)
		return false
	var wp: Vector3 = r.path[0]
	_turn_to(n, wp, dt)
	_pitch_to(n, wp, dt)
	n.walk_speed = sp.x / UNITS
	n.run_speed = sp.y / UNITS
	n.want_run = run
	r.moving = true
	n.move_input = Vector2(0.0, -1.0)
	_pt = _sec("path.steer", _pt)
	obstacle_update(n, r, wp, dt, speed)
	_pt = _sec("path.obstacle", _pt)
	if is_evading(n):                              # evadeObstacles: najpierw drzwi, potem unik
		var door := nearby_door(n, float(_gmst("iMaxActivateDist", 192)))
		if door != null and can_open_doors(n):
			open_doors(n, r)
		else:
			var d: Vector2 = EVADE_DIRS[int(r.ob_dir)]
			n.move_input = Vector2(d.x, -d.y)
	r.last_pos = here
	return false

## getPathDistance: w poziomie, chyba że różnica wysokości przekracza wzrost aktora (wtedy 3D).
static func path_distance(a: Vector3, b: Vector3, height := 128.0) -> float:
	return a.distance_to(b) if absf(a.z - b.z) > height else _dist2d(a, b)

## PathFinder::buildPath: siatka nawigacji (Success) → siatka ścieżek → (brak navmesh) prosto do celu;
## koniec drogi dalej niż 100 j. od celu → cel dopisany (AiPackage::pathTo).
func build_path_for(r: Dictionary, here: Vector3, dest: Vector3, key: String, n: Node = null) -> void:
	var np: Array = []
	var status := "not_found"
	var nav = main.get("navmesh")
	if nav != null:
		var res: Dictionary = nav.find_path(key, here, dest, nav_layers(n, r) if n != null else 0xFFFFFFFF)
		status = String(res.status)
		if status == "ok":
			np = res.path
	r.path_nav = not np.is_empty()
	if np.is_empty():
		np = graph(key).build_path(here, dest, _world_clear)
	if np.is_empty() and status == "not_found":
		np = [dest]
	if not np.is_empty() and (np.back() as Vector3).distance_to(dest) > 100.0:
		np.append(dest)
	r.path = np
	r.dest = dest
	r.path_start = here                        # ActorsPaths::update (debug: początek drogi)
	r.path_cell = key
	r.path_built = not np.is_empty()

## Misc::getVectorToLine (długość) – odległość punktu od odcinka.
static func _dist_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Nowa droga (PathFinder::clearPath, ObstacleCheck w stanie początkowym).
static func reset_path(r: Dictionary) -> void:
	r.path = []
	r.path_built = false
	r.path_react = 0.0
	r.path_cell = ""
	r.ob_state = "initial"
	r.evade_t = 0.0

static func _dist2d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.y - b.y).length()

## Połowa szerokości aktora (getHalfExtents x/y) w jednostkach MW – promień walca kolizji.
func half_width(n: Node) -> float:
	var r = n.get("capsule_radius")
	return float(r) * UNITS if r != null else 29.0

## Promień świata bez aktorów i drzwi (CollisionType_World) między punktami MW → true, gdy nic nie zasłania.
func _world_clear(from_mw: Vector3, to_mw: Vector3, doors_block := false) -> bool:
	if main.player == null:
		return true
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var from := MWCoords.mw_to_godot(from_mw)
	var to := MWCoords.mw_to_godot(to_mw)
	var ex: Array = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = MWCoords.MASK_WORLD
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return true
		var c = hit.collider
		var ref := MWTravel.ref_of(c)
		var skip: bool = c is CharacterBody3D or (ref != null and (ref.has_meta("mw_actor") or \
			not doors_block and String(main.db.get_object(String(ref.get_meta("mw_base", ""))).get("type", "")) == "DOOR"))
		if not skip:
			return false
		ex.append((c as CollisionObject3D).get_rid())
	return true

func is_evading(n: Node) -> bool:
	return String(_rt(n).get("ob_state", "")) == "evade"

## ObstacleCheck (obstacle.cpp): stan początkowy → normalny → sprawdzanie utknięcia (zbliżenie do punktu < 0,5 ×
## prędkość × dt przez 1,5 s) → omijanie przez 1 s w kolejnym z 7 kierunków (prawo-przód, prawo, prawo-tył, tył,
## lewo-tył, lewo, lewo-przód), potem znowu normalnie. destination – następny punkt drogi.
const EVADE_DIRS := [Vector2(1, 1), Vector2(1, 0), Vector2(1, -1), Vector2(0, -1), Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1)]
const SAME_SPOT_DIST := 0.5
const SAME_SPOT_TIME := 1.5
const EVADE_DURATION := 1.0

func obstacle_update(n: Node, r: Dictionary, destination: Vector3, dt: float, speed: float) -> void:
	var pos := mw_pos(n)
	var st := String(r.get("ob_state", "initial"))
	if st == "initial":
		r.ob_state = "norm"
		r.ob_dur = 0.0
		r.ob_prev = pos
		r.ob_init = destination.distance_to(pos)
		r.ob_dest = destination
		r.evade_t = 0.0
		return
	if st != "evade":
		if (r.ob_dest as Vector3) != destination:
			r.ob_init = destination.distance_to(r.ob_prev)
			r.ob_dest = destination
		var same := SAME_SPOT_DIST * speed * dt
		var moved: float = destination.distance_to(r.ob_prev) - destination.distance_to(pos)
		var from_init: float = float(r.ob_init) - destination.distance_to(pos)
		r.ob_prev = pos
		if moved >= same and from_init >= same:
			r.ob_state = "norm"
			r.ob_dur = 0.0
			return
		if st == "norm":
			r.ob_state = "check"
			r.ob_dur = dt
			r.ob_init = destination.distance_to(pos)
			return
		r.ob_dur = float(r.ob_dur) + dt
		if float(r.ob_dur) < SAME_SPOT_TIME:
			return
		r.ob_state = "evade"
		r.ob_dur = 0.0
		r.ob_dir = (int(r.get("ob_dir", -1)) + 1) % EVADE_DIRS.size()
		r.evade_t = EVADE_DURATION
		return
	r.ob_dur = float(r.ob_dur) + dt
	r.evade_t = maxf(0.0, EVADE_DURATION - float(r.ob_dur))
	if float(r.ob_dur) >= EVADE_DURATION:
		r.ob_state = "norm"
		r.ob_dur = 0.0
		r.ob_prev = pos

# --- pętla -------------------------------------------------------------------------------------------------

## Co klatkę (main._process, poza pauzą): aktorzy we wczytanych komórkach.
func tick(dt: float) -> void:
	if not enabled or main.player == null:
		return
	var perf: bool = main.has_method("perf_enabled") and main.perf_enabled()
	_perf_ai = perf
	var t0 := Time.get_ticks_usec()
	var nodes := actor_nodes()
	if perf:
		main.perf_add("ai.actor_nodes(%d)" % nodes.size(), (Time.get_ticks_usec() - t0) / 1000.0)
	for n in nodes:
		update_actor(n, dt)
	if perf:
		main.perf_add("ai.update_actors", (Time.get_ticks_usec() - t0) / 1000.0)
		main.perf_add("ai.awareness", _aw_us / 1000.0)
		main.perf_add("ai.animate", _anim_us / 1000.0)
		for k in _sec_us:
			main.perf_add("ai." + k, _sec_us[k] / 1000.0)
		_sec_us.clear()
		_aw_us = 0
		_anim_us = 0
		t0 = Time.get_ticks_usec()
	avoid_collisions(nodes, dt)
	if perf:
		main.perf_add("ai.avoid_collisions", (Time.get_ticks_usec() - t0) / 1000.0)

# --- self.controls aktorów (Actors::updateLuaControls, isPlayer = false) --------------------------------------

var lua_ai_skipped := 0                # klatki aktorów z wyłączonym AI (self:enableAI(false)) – testy
var lua_controls_applied := 0          # zastosowane sterowania Lua aktorów – testy

func _lua_rt():
	var lh = main.get("lua_host") if main != null else null
	return lh.runtime if lh != null and lh.enabled and lh.runtime != null else null

## Przytomny aktor ze skryptami lokalnymi: stan ruchu → self.controls; zmienione przez skrypt sterowanie zastępuje
## ruch (kierunek × mSpeedFactor), bieg, skradanie, skok, obrót i atak (setAttackingOrSpell).
func _update_lua_controls(n: CharacterBody3D, sid: String, lrt) -> bool:
	if sid.is_empty():
		return false
	var f: Dictionary = main.combat.fighter_of(n)
	if f.is_empty() or main.combat.is_dead(f) or main.combat.knocked_down(f) \
			or (main.magic != null and main.magic.magnitude_of(f, main.magic.FX_PARALYZE) > 0.0):
		return false                         # isConscious
	var mi: Vector2 = n.move_input
	var r := _rt(n)
	var st := {"side": mi.x, "move": -mi.y, "jump": bool(n.want_jump), "rotX": 0.0, "rotZ": 0.0,
		"run": bool(n.want_run), "sneak": bool(n.want_sneak), "attacking": bool(r.get("attacking", false)) or bool(r.get("lua_attacking", false)),
		"speedFactor": 1.0}
	var res: Dictionary = lrt.update_lua_controls(main.lua_host._alias(sid), false, st)
	if res.is_empty() or not bool(res.get("changed", false)):
		return false
	lua_controls_applied += 1
	var mv := Vector2(float(res.side), float(res.move))
	var sf := float(res.speedFactor)
	if mv.length() > 0.0:
		mv = mv.normalized() * minf(sf, 1.0)  # CharacterController: kierunek mPosition × min(mSpeedFactor, 1)
	n.move_input = Vector2(mv.x, -mv.y)
	n.want_run = bool(res.run)
	n.want_sneak = bool(res.sneak)
	if bool(res.jump):
		n.want_jump = true
	if float(res.rotZ) != 0.0:
		n.rotate_y(-float(res.rotZ))
	if float(res.rotX) != 0.0:
		n.ai_pitch = clampf(float(n.ai_pitch) + float(res.rotX), -PI / 2.0, PI / 2.0)
	var att := bool(res.attacking)
	if att != bool(r.get("lua_attacking", false)):
		r.lua_attacking = att
		if main.has_method("npc_lua_use"):
			main.npc_lua_use(n, att, String(res.attackType))
	return true

## Ruch i animacja aktora sterowanego z Lua (CharacterController::update działa bez względu na AI): prędkość ze
## statystyk, grupa ruchu z wektora ruchu, a bez ruchu – bezczynność (pakiet AI jej wtedy nie wybiera).
func _lua_movement(n: CharacterBody3D) -> void:
	var f: Dictionary = main.combat.fighter_of(n)
	if f.is_empty() or main.combat.is_dead(f):
		return
	var r := _rt(n)
	var sp := speeds(n)
	n.walk_speed = sp.x / UNITS
	n.run_speed = sp.y / UNITS
	r.moving = (n.move_input as Vector2) != Vector2.ZERO
	if r.moving or main.lua_host.runtime.actor_ai_disabled(main.lua_host._alias(String(n.get_meta("mw_sid", "")))):
		r.idle_anim = ""
	_animate(n, r)

## Kąt Z w układzie MW (0 = +Y, zgodnie z ruchem wskazówek) z obrotu węzła Godota.
static func rot_z(n: Node3D) -> float:
	return -n.rotation.y

## Misc::rotateVec2f
static func rotate_vec(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))

## Zamierzony ruch aktora w układzie lokalnym MW (mPosition[0] = w prawo, [1] = do przodu) i prędkość maksymalna.
func _movement(n: Node3D) -> Vector2:
	if n == main.player:
		var v := MWCoords.godot_to_mw(main.player.global_position + main.player.velocity) - mw_pos(main.player)
		return rotate_vec(Vector2(v.x, v.y), rot_z(main.player))      # już z prędkością (j./s)
	var mi: Vector2 = n.get("move_input") if n.get("move_input") != null else Vector2.ZERO
	return Vector2(mi.x, -mi.y)

func _max_speed(n: Node3D) -> float:
	if n == main.player:
		return 1.0
	var w = n.get("run_speed") if bool(n.get("want_run")) else n.get("walk_speed")
	return float(w) * UNITS if w != null else speeds(n).x

## Actors::predictAndAvoidCollisions: idący NPC przewiduje zderzenie z innym aktorem (gracz też) w ciągu do 2 s
## (nie dalej niż do następnego punktu drogi), w promieniu 200 j. (100 j. stojąc) i z przodu, przy widoczności
## i świadomości – i koryguje kierunek w bok (nie do tyłu); stojący wędrujący ustępują drogi i odwracają się
## do nadchodzącego. Nie dotyczy gracza.
func avoid_collisions(nodes: Array, dt: float) -> void:
	const MIN_GAP := 10.0
	const PARTIAL := 200.0
	const STRICT := 100.0
	const MAX_T := 2.0
	# nieaktywni (poza zasięgiem przetwarzania) stoją i nie mają fizyki
	if not bool(main.settings.get("npcs_avoid_collisions", false)):     # [Game] NPCs avoid collisions – domyślnie wyłączone
		return
	nodes = nodes.filter(func(x): return x.process_mode != Node.PROCESS_MODE_DISABLED)
	var all: Array = nodes.duplicate()
	all.append(main.player)
	var cache := {}
	for a in all:
		var mv := _movement(a)
		var ms := _max_speed(a)
		cache[a] = {"mv": mv, "ms": ms, "pos": mw_pos(a), "rot": rot_z(a), "half": half_width(a),
			"hz": 64.0, "world": rotate_vec(mv * (1.0 if a == main.player else ms), -rot_z(a))}
	var pts := PackedVector2Array()
	for a in all:
		pts.append(Vector2(cache[a].pos.x, cache[a].pos.y))
	var grid := preload("res://scripts/mw/mw_near_grid.gd").new(pts, PARTIAL)
	for n in nodes:
		var c: Dictionary = cache[n]
		var max_speed: float = c.ms
		if max_speed <= 0.0:
			continue
		var orig: Vector2 = c.mv
		var moving := orig.length_squared() > 0.01
		if orig.y < 0.0:
			continue
		var avoid := moving
		var give_way := false
		var turn_to := not moving
		var target: Node = null
		var pk: Array = ai_state(n).packages
		var active: Dictionary = pk[0] if not pk.is_empty() else {}
		match String(active.get("type", "")):
			"follow":
				avoid = true
			"wander":
				if float(active.get("distance", 0)) > 0.0 and bool(main.settings.get("npcs_give_way", true)):
					give_way = true
			"combat", "pursue":
				target = _target_node(String(active.get("target", "")))
				avoid = moving
				turn_to = false
		if not avoid and not give_way:
			continue
		var base_speed: Vector2 = orig * max_speed
		var base_pos: Vector3 = c.pos
		var base_rot: float = c.rot
		var max_dist := PARTIAL if moving else STRICT
		var time_check := MAX_T
		if not give_way and not pk.is_empty():
			var r := _rt(n)
			var nxt: Vector3 = (r.path[0] if not (r.path as Array).is_empty() else r.get("dest", base_pos)) if r.get("dest") != null else base_pos
			if not (nxt as Vector3).is_finite():
				nxt = base_pos
			var tol := maxf(MIN_TOLERANCE, 2.0 * max_speed * dt + 1.2 * float(c.half))
			time_check = minf(time_check, (nxt.distance_to(base_pos) - tol) / max_speed)
		var t_col := time_check
		var corr := Vector2.ZERO
		var angle_to := 0.0
		for oi in grid.around(Vector2(base_pos.x, base_pos.y)):      # kolejność jak na liście aktorów
			var o: Node3D = all[oi]
			if o == n or o == target:
				continue
			var oc: Dictionary = cache[o]
			var dpos: Vector3 = (oc.pos as Vector3) - base_pos
			if dpos.length_squared() > max_dist * max_dist:      # najpierw tani test odległości
				continue
			var rel := rotate_vec(Vector2(dpos.x, dpos.y), base_rot)
			var dist := dpos.length()
			if dist > max_dist or rel.y < 0.0:
				continue
			if dpos.z > float(c.hz) * 2.0 or dpos.z < -float(oc.hz) * 2.0:
				continue
			var rel_speed := rotate_vec(oc.world, base_rot) - base_speed
			var col_dist := minf(MIN_GAP + float(c.half) + float(oc.half), rel.length())
			var vr := rel.dot(rel_speed)
			var v2 := rel_speed.length_squared()
			var dh := vr * vr - v2 * (rel.length_squared() - col_dist * col_dist)
			if dh <= 0.0 or v2 == 0.0:
				continue
			var t := (-vr - sqrt(dh)) / v2
			if t < 0.0 or t > t_col:
				continue
			if not _los(o, n) or not awareness(o, n):
				continue
			t_col = t
			angle_to = atan2(dpos.x, dpos.y)
			var at_t := rel + rel_speed * t
			var coef := at_t.dot(rel_speed) / (col_dist * col_dist * max_speed) * clampf((PARTIAL - dist) / (PARTIAL - STRICT), 0.0, 1.0)
			corr = at_t * coef
			var of: Dictionary = main.combat.fighter_of(o)
			if not of.is_empty() and main.combat.is_dead(of):
				corr.y *= 0.5
		if t_col < time_check:
			var nm := orig + corr
			nm.y = maxf(nm.y, 0.0)
			nm = nm.normalized()
			if moving:
				nm *= orig.length()
			n.move_input = Vector2(nm.x, -nm.y)
			if turn_to:
				n.rotation.y = -angle_to

func _alive(n: Node) -> bool:
	var f: Dictionary = main.combat.fighter_of(n)
	return not f.is_empty() and not main.combat.is_dead(f)

var _aw_us := 0
var _anim_us := 0
var _sec_us := {}

## Pomiar podetapu update_actor (--perf): dolicza czas od `since`, zwraca bieżący znacznik.
var _perf_ai := false

func _sec(name: String, since: int) -> int:
	if not _perf_ai:
		return 0
	var now := Time.get_ticks_usec()
	_sec_us[name] = int(_sec_us.get(name, 0)) + now - since
	return now

## [Game] actors processing range (j.): AI, animacja i ruch tylko w tej odległości od gracza (Actors::update).
func processing_range() -> float:
	return float(main.settings.get("actors_processing_range", 7168.0)) if main.get("settings") != null else 7168.0

var _pr := 0.0
var _pr_frame := -1

const FAR_EVERY := 8
## Pierwszy pakiet to podróż (alwaysActive) – taki aktor idzie także poza zasięgiem.
func _travels(sid: String) -> bool:
	var a = main.state.actors.get(sid)
	var pk = (a.get("ai", {}) as Dictionary).get("packages") if a is Dictionary else null
	return pk is Array and not pk.is_empty() and String(pk[0].get("type", "")) in ["travel", "internaltravel"]
var _far := {}                         # sid → czas (s) od ostatniego przetworzenia aktora poza zasięgiem
var _out_of_range := false             # bieżący aktor poza zasięgiem przetwarzania (AiSequence::execute outOfRange)

## Actors::update dla aktora: AI w zasięgu przetwarzania (poza nim – tylko pakiety alwaysActive, czyli AiTravel),
## potem część ruchu/animacji: aktywny w zasięgu albo z aktywnym AiTravel (przytomny, niesparaliżowany); poza
## zasięgiem niewidoczny (updateVisibility – maska węzła 0), nieaktywny – bez fizyki i animacji (setActorActive).
func update_actor(n: CharacterBody3D, dt: float) -> void:
	var fr := Engine.get_process_frames()
	if fr != _pr_frame or not enabled:
		_pr_frame = fr
		_pr = processing_range()
	var in_range := n.global_position.distance_to(main.player.global_position) * UNITS <= _pr
	var sid := String(n.get_meta("mw_sid", ""))
	var far = _far.get(sid)
	if far != null:
		# aktor poza zasięgiem, bez podróży (nieaktywny, niewidoczny): sprawdzany co FAR_EVERY klatek z sumą czasu –
		# w OpenMW też nic się z nim nie dzieje poza listą pakietów (AiSequence::execute outOfRange)
		if not in_range and (fr + n.get_index()) % FAR_EVERY != 0 and not _travels(sid):
			_far[sid] = float(far) + dt
			return
		dt += float(far)
		_far.erase(sid)
	_out_of_range = not in_range
	var lrt = _lua_rt()
	var al: String = main.lua_host._alias(sid) if lrt != null else ""
	if lrt != null and lrt.actor_ai_disabled(al):
		_update_awareness(n, dt)             # self:enableAI(false): bez AiSequence::execute
		lua_ai_skipped += 1
	else:
		_update_actor_ai(n, dt)
	_out_of_range = false
	if lrt != null and in_range:
		var ai_off: bool = lrt.actor_ai_disabled(al)
		if _update_lua_controls(n, sid, lrt) or ai_off:
			_lua_movement(n)
		_lua_stance_weapon(n)
	var active := in_range
	if not active:
		var pk: Array = ai_state(n).packages
		active = not pk.is_empty() and String((pk[0] as Dictionary).get("type", "")) == "travel" \
				and _alive(n) and not main.combat.knocked_down(main.combat.fighter_of(n)) \
				and not (main.magic != null and main.magic.magnitude_of(main.combat.fighter_of(n), main.magic.FX_PARALYZE) > 0.0)
	set_range_state(n, active, in_range)
	if not in_range and not active:
		_far[sid] = 0.0
	if in_range:
		# updateVisibility: od 90 % zasięgu aktor znika liniowo; CharacterController::setVisibility – Niewidzialność,
		# Kameleon (0.52: iloczyn obu)
		var pr := _pr
		var ratio := minf(1.0, 1.0 - maxf(0.0, (mw_pos(n).distance_to(mw_pos(main.player)) - pr * 0.9) / (pr * 0.1)))
		apply_alpha(n.get_node_or_null("Model"), actor_alpha(main.combat.fighter_of(n), false), ratio)

const FX_CHAMELEON := 40

## CharacterController::setVisibility: Niewidzialność (modyfikator) – 0,05 (gracz 0,25), Kameleon × clamp(1 − k/100,
## 0,25, 0,75).
func actor_alpha(f: Dictionary, is_player: bool) -> float:
	var a := 1.0
	if main.magic == null or f.is_empty():
		return a
	var fx: Dictionary = main.magic.effects(f)
	if fx.is_empty():
		return a
	if float(fx.get(str(main.magic.FX_INVISIBILITY), 0.0)) > 0.0:
		a = 0.25 if is_player else 0.05
	var ch := float(fx.get(str(FX_CHAMELEON), 0.0))
	if ch != 0.0:
		a *= clampf(1.0 - ch / 100.0, 0.25, 0.75)
	return a

## Animation::setAlpha(actorFade, alpha) (0.52): przezroczystość modelu = zanik z odległości × Niewidzialność/Kameleon;
## efekty zaklęć na aktorze (alpha = 1 w addEffect) i światło niesione przez aktora – tylko zanik z odległości
## (do 0.51 Kameleon przygaszał też efekty rzucania i pochodnię).
static func apply_alpha(model: Node, alpha: float, fade := 1.0) -> void:
	if model == null:
		return
	var st := Vector2(alpha, fade)
	if st.is_equal_approx(model.get_meta("mw_alpha_state", Vector2.ONE)):
		return
	model.set_meta("mw_alpha_state", st)
	model.set_meta("mw_alpha", alpha * fade)
	var vfx := []
	for v in model.find_children("*", "Node3D", true, false):
		if v.is_in_group("mw_vfx"):
			vfx.append(v)
	for g in model.find_children("*", "GeometryInstance3D", true, false):
		var on_vfx := vfx.any(func(v): return v == g or v.is_ancestor_of(g))
		(g as GeometryInstance3D).transparency = 1.0 - fade * (1.0 if on_vfx else alpha)
	for l in model.find_children("*", "Light3D", true, false):
		if l.has_meta("mw_base_energy"):              # MWCellBuilder.configure_light: zanikanie tylko z kontrolerem
			l.set_meta("mw_fade", fade)
			MWCellBuilder.apply_light_energy(l)
			continue
		if not l.has_meta("mw_fade_energy"):
			l.set_meta("mw_fade_energy", (l as Light3D).light_energy)
		(l as Light3D).light_energy = float(l.get_meta("mw_fade_energy")) * fade

## Stan aktora wg zasięgu: nieaktywny – PROCESS_MODE_DISABLED (CollisionObject3D poza symulacją, animacje stoją),
## poza zasięgiem – model ukryty.
func set_range_state(n: Node, active: bool, visible_in_range: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if n.process_mode != mode:
		n.process_mode = mode
	var hidden := not visible_in_range
	if bool(n.get_meta("mw_range_hidden", false)) != hidden:
		n.set_meta("mw_range_hidden", hidden)
		var m := n.get_node_or_null("Model") as Node3D
		if m != null:
			m.visible = not hidden

func _update_actor_ai(n: CharacterBody3D, dt: float) -> void:
	var ta := Time.get_ticks_usec()
	_update_awareness(n, dt)
	_aw_us += Time.get_ticks_usec() - ta
	ta = _sec("awareness_total", ta)
	var f: Dictionary = main.combat.fighter_of(n)       # jeden opis na klatkę (żywy, paraliż)
	if f.is_empty() or main.combat.is_dead(f):
		_stop(n)
		return
	var r := _rt(n)
	var st := ai_state(n)
	ta = _sec("alive", ta)
	if main.combat.knocked_down(f) or (main.magic != null and main.magic.magnitude_of(f, main.magic.FX_PARALYZE) > 0.0):
		_stop(n)                               # isConscious – AiSequence::execute tylko dla przytomnych
		return
	ta = _sec("paralyze", ta)
	var pk: Array = st.packages
	if pk.is_empty():
		st.last = -1
	var p: Dictionary = pk[0] if not pk.is_empty() else {}
	if _out_of_range and (p.is_empty() or not String(p.get("type", "")) in ["travel", "internaltravel"]):
		_stop(n)                               # AiSequence::execute(outOfRange): tylko pakiet alwaysActive
		return
	r.reaction = float(r.reaction) - dt
	var react: bool = float(r.reaction) <= 0.0
	if react:
		r.reaction = REACTION
	if (_out_of_range or not combat_ai.hit_attempt.is_empty()) and (_out_of_range or not in_combat(n)):
		combat_ai.forget_hits(n)
	# Actor::updateEngageCombatTimer: DeviatingPeriodicTimer – pierwszy raz do 0,25 s, potem co 1 ± 0,25 s
	var engage_t := float(r.get("engage_t", rng.randf_range(-0.25, 0.25)))
	r.engage_t = engage_t - dt if engage_t > 0.0 else 1.0 + rng.randf_range(-0.25, 0.25)
	if engage_t <= 0.0 and not _out_of_range:
		combat_ai.engage(n)
	# AiSequence::execute wybiera cel co klatkę; tu co reakcję AI i od razu po zmianie listy przeciwników
	var foes_n := 0
	for q in st.packages:
		if String(q.get("type", "")) != "combat":
			break
		foes_n += 1
	if (react or foes_n != int(r.get("foes_n", 0))) and not _out_of_range:
		r.foes_n = foes_n
		pk = st.packages
		if not pk.is_empty() and String(pk[0].get("type", "")) == "combat":
			combat_ai.pick_target(n, pk)
		p = pk[0] if not pk.is_empty() else {}
	ta = _sec("engage", ta)
	if not _out_of_range:
		_update_greeting(n, r, p, dt, react)
		ta = _sec("greeting", ta)
		_idle_voice(n, dt)
		ta = _sec("idle_voice", ta)
	if p.is_empty():
		st.last = -1
		_stop(n)
		_animate(n, r)
		return
	var t := String(p.get("type", ""))
	if TYPE_ID.get(t, 9) <= 4:
		st.last = TYPE_ID[t]
	# każdy pakiet ma własny PathFinder i ObstacleCheck (OpenMW): zmiana aktywnego pakietu = nowa droga
	if not is_same(r.get("pkg"), p):
		r.pkg = p
		reset_path(r)

	var finished := false
	ta = _sec("pkg_prep", ta)
	if r.greet == "progress" and t in ["wander", "travel"]:
		_stop(n)
	else:
		# CreatureStats::setDrawState(Nothing) w execute pakietów wander/travel/escort/follow/pursue/activate
		if t in ["wander", "travel", "escort", "follow", "pursue", "activate"]:
			set_draw_state(n, 0)
		match t:
			"wander": finished = _wander(n, r, st, p, dt, react)
			"travel", "internaltravel": finished = _travel(n, r, p, dt)
			"escort": finished = _escort(n, r, p, dt)
			"follow": finished = _follow(n, r, p, dt, react)
			"activate": finished = _activate(n, r, p, dt)
			"combat": finished = _combat(n, r, p, dt, react)
			"avoiddoor": finished = _avoid_door(n, r, p, dt)
			"cast": finished = _cast(n, r, p, dt)
			"breathe": finished = _breathe(n, r, dt)
			"face":
				# AiFace (Face x y): obrót do punktu, koniec przy różnicy < 3° (zTurn); priorytet 2, bez anulowania
				_stop(n)
				finished = _turn_to(n, Vector3(float(p.x), float(p.y), 0.0), dt, deg_to_rad(3.0))
			_:
				if main.has_method("ai_package") :
					finished = main.ai_package(n, p, dt)
	ta = _sec("pkg." + t, ta)
	if finished:
		pk.erase(p)
		if bool(p.get("repeat", false)) and TYPE_ID.get(t, 9) <= 4:
			var again := _package_from_record(p)
			again.erase("allowed")
			pk.append(again)
		st.done = TYPE_ID.get(t, 9) <= 4
		reset_path(r)
		r.pkg = null
		r.wstate = "choose"
		_stop(n)
	elif TYPE_ID.get(t, 9) <= 4:
		st.done = false
	if not finished and not _out_of_range:
		update_movement_speed(n, r, p)
	_animate(n, r)

## Actors::updateMovementSpeed (po AiSequence::execute, bez [Game] smooth movement): pakiety o zmiennej prędkości
## (AiTravel, AiEscort, AiFollow, AiWander – mUseVariableSpeed) zwalniają w ostatnich 512 j. przed celem
## getDestination(): ruch × max(0,7, 0,2 + 0,8 · odległość / 512).
func update_movement_speed(n: CharacterBody3D, r: Dictionary, p: Dictionary) -> void:
	if main.get("settings") != null and bool(main.settings.get("smooth_movement", false)):
		return
	var dest = package_destination(n, r, p)
	if dest == null:
		return
	var mi: Vector2 = n.move_input
	if mi == Vector2.ZERO:
		return
	n.move_input = mi * movement_speed_coef(mw_pos(n).distance_to(dest))

static func movement_speed_coef(distance: float) -> float:
	const DECELERATE_DIST := 512.0
	if distance >= DECELERATE_DIST:
		return 1.0
	return maxf(0.7, 0.2 + 0.8 * distance / DECELERATE_DIST)

## AiPackage::getDestination() dla pakietów z mUseVariableSpeed; null – pakiet bez zmiennej prędkości.
## Brak celu (AiWander bez mHasDestination, AiFollow bez celu) – (0, 0, 0) jak w OpenMW.
func package_destination(_n: Node, r: Dictionary, p: Dictionary):
	match String(p.get("type", "")):
		"travel", "escort":
			return _vec(p.get("pos"))
		"follow":
			var t := _target_node(String(p.get("target", "")))
			return mw_pos(t) if t != null else Vector3.ZERO
		"wander":
			if String(r.get("wstate", "")) == "walk" and (r.get("dest", Vector3.INF) as Vector3).is_finite():
				return r.dest
			return Vector3.ZERO
	return null

# --- powitanie ---------------------------------------------------------------------------------------------

func _update_greeting(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float, react: bool) -> void:
	var t := String(p.get("type", "none")) if not p.is_empty() else "none"
	if in_combat(n):
		t = "combat"
	if t not in ["wander", "travel", "none"] or n.swimming:
		r.greet = "none"
		r.greet_timer = 0
		return
	var pp := mw_pos(main.player)
	var here := mw_pos(n)
	if r.greet == "progress":
		_turn_to(n, pp, dt, 0.087)
	if not react:
		return
	var hello := float((_record(n).get("ai", {}) as Dictionary).get("hello", 0))
	var dist := here.distance_to(pp)
	if r.greet == "none":
		var hd := hello * float(_gmst("iGreetDistanceMultiplier", 6))
		if hello > 0.0 and dist <= hd and main.combat.health(main.combat.player_fighter()) > 0.0 \
				and _los(n, main.player) and awareness(main.player, n):
			r.greet_timer = int(r.greet_timer) + 1
		if int(r.greet_timer) >= 2:
			r.greet = "progress"
			r.greet_timer = 0
			if main.dialogue != null and not main.dialogue.say_voice(n, "hello"):
				r.greet = "done"             # bez kwestii „Hello” – bez odwracania się (updateGreetingState)
	elif r.greet == "progress":
		r.greet_timer = int(r.greet_timer) + 1
		if int(r.greet_timer) > int(float(_gmst("iGreetDuration", 4)) / REACTION):
			r.greet = "done"
			r.greet_timer = 0
	if r.greet != "none" and dist >= float(_gmst("fGreetDistanceReset", 512.0)):
		r.greet = "none"
		r.greet_timer = 0


## playIdleDialogue: kwestia „Idle” – gdy Hello > 0, poza walką/eskortą/podążaniem, bliżej niż 3000 jedn.,
## nie pływa; szansa los × 10000 < fVoiceIdleOdds × (czas klatki × 6) i linia wzroku z graczem.
func _idle_voice(n: CharacterBody3D, dt: float) -> void:
	if main.dialogue == null or main.audio == null or main.player == null or n.swimming \
			or mw_pos(n).distance_to(mw_pos(main.player)) >= 3000.0:      # najtańszy warunek pierwszy
		return
	var a: Dictionary = main.dialogue.make_actor(n)
	if a.rec.is_empty() or main.audio.say_active(a.sid):
		return
	if float((a.rec.get("ai", {}) as Dictionary).get("hello", 0)) <= 0.0:
		return
	for p in ai_state(n).packages:
		if String(p.get("type", "")) in ["combat", "follow", "escort"]:
			return
	if rng.randf() * 10000.0 < float(_gmst("fVoiceIdleOdds", 0.0)) * dt * 6.0 and _los(main.player, n):
		main.dialogue.say_voice(n, "idle")

## PhysicsTaskScheduler::hasLineOfSight: promień na wysokości oczu z maską World | HeightMap | Door – aktorzy
## (także gracz i inni NPC między nimi) i pociski nie zasłaniają. Godot nie ma tu osobnych warstw, więc trafienia
## w aktorów są pomijane i promień jest powtarzany.
## Punkt oczu aktora (PhysicsTaskScheduler::hasLineOfSight): środek kształtu kolizji
## (getCollisionObjectPosition) + 0,9 × połowa wysokości (halfExtents.z).
static func eye_point(a: Node3D) -> Vector3:
	var col := a.get_node_or_null("Capsule") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var half := (col.shape as BoxShape3D).size.y * 0.5 * col.global_basis.get_scale().y
		return col.global_position + Vector3(0, half * 0.9, 0)
	return a.global_position + Vector3(0, 1.5, 0)

## getLineOfSight: promień między oczami aktorów, tylko świat, teren i drzwi (bez aktorów i wody).
func _los(a: Node3D, b: Node3D) -> bool:
	if a == b:
		return true
	var from := eye_point(a)
	var to := eye_point(b)
	if from.is_equal_approx(to):
		return true
	var ex: Array = []
	for x in [a, b]:
		if x is CollisionObject3D:
			ex.append((x as CollisionObject3D).get_rid())
	var space := a.get_world_3d().direct_space_state
	for i in 16:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = MWCoords.MASK_WORLD
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		var c = hit.get("collider")
		if c is CharacterBody3D or (c is Node and (c as Node).has_meta("mw_actor")):
			ex.append(hit.rid)
			continue
		return false
	return false

# --- AiWander ----------------------------------------------------------------------------------------------

## AiReactionTimer (aitimer.hpp): początkowo Misc::Rng::deviate(0, 0,1) – ujemny/zerowy czas mija w pierwszej
## aktualizacji; potem okres deviate(AI_REACTION_TIME, 0,1).
func _reaction_initial() -> float:
	return rng.randf_range(-WANDER_REACTION_DEVIATION, WANDER_REACTION_DEVIATION)

## DeviatingPeriodicTimer::update: dopóki zostało > 0 – odejmuje i czeka; inaczej losuje nowy okres i „mija”.
func _reaction_update(r: Dictionary, key: String, dt: float) -> bool:
	var left := float(r.get(key, 0.0))
	if left > 0.0:
		r[key] = left - dt
		return false
	r[key] = rng.randf_range(REACTION - WANDER_REACTION_DEVIATION, REACTION + WANDER_REACTION_DEVIATION)
	return true

func _wander(n: CharacterBody3D, r: Dictionary, st: Dictionary, p: Dictionary, dt: float, _react: bool) -> bool:
	if not combat_ai._mobile(main.combat.fighter_of(n)):
		_stop(n)
		return false                             # 0.52: nieruchome stworzenia nie wędrują
	var dist := float(p.get("distance", 0))
	var duration := float(p.get("duration", 0))
	p.remaining = float(p.get("remaining", duration)) - _game_hours(dt)
	# AiWander::execute: reakcje z własnego AiReactionTimer magazynu (AiWanderStorage::mReaction), a pozycja
	# startowa (mInitialActorPosition) zapamiętywana dopiero w pierwszym reactionTimeActions – przed nim tylko
	# działania co klatkę. AI działa w Actors::update przed adjustPosition, więc start sprzed czy po postawieniu
	# na podłożu zależy od losowego opóźnienia pierwszej reakcji.
	# W porcie AI działa w _process po krokach fizyki, a adjustPosition czeka na kolizje Jolt – aktor jeszcze
	# niepostawiony nie był w OpenMW aktualizowany; pierwsza aktualizacja to klatka adjustPosition, a reakcja
	# w niej widzi pozycję sprzed postawienia.
	if not st.has("start") and "position_adjusted" in n and not bool(n.position_adjusted) and bool(n.collide):
		_wander_state(n, r, p, dt, false, dist)
		return false
	var react := _reaction_update(r, "wreact", dt)
	if not st.has("start"):
		if not react:
			_wander_state(n, r, p, dt, false, dist)
			return false
		var hp := mw_pos(n)
		if "adjust_frame" in n and int(n.adjust_frame) == Engine.get_process_frames():
			hp = n.pre_adjust_mw
		st["start"] = [hp.x, hp.y, hp.z]
	var start := Vector3(float(st.start[0]), float(st.start[1]), float(st.start[2]))
	if react and duration > 0.0 and float(p.remaining) <= 0.0:
		p.remaining = duration
		return true
	if r.allowed == null:
		r.allowed = _allowed_positions(n, start, dist)
	# reactionTimeActions: bez punktów siatki w promieniu – co reakcję 4% szans na spacer w pobliżu startu
	# (wanderNearStart), inaczej bezczynność; spacer kończy się u celu albo na przeszkodzie (completeManualWalking)
	# canActorMoveByZAxis (pływa/leci): co reakcję 8% szans na wanderNearStart (nie po siatce ścieżek –
	# mCanWanderAlongPathGrid = false), gdy nie idzie
	var by_z: bool = dist > 0.0 and n.has_method("can_move_by_z") and n.can_move_by_z()
	if react and by_z:
		if rng.randi() % 100 >= 92 and String(r.wstate) != "walk":
			_wander_near_start(n, r, start, dist)
		elif String(r.wstate) == "move":
			r.wstate = "idle"
			r.idle_t = 0.0 if String(r.idle_anim).is_empty() else float(r.idle_t)
	elif react and dist > 0.0 and (r.allowed as Array).is_empty() and not bool(r.get("manual", false)):
		if rng.randi() % 100 >= 96:
			_wander_near_start(n, r, start, dist)
		elif String(r.wstate) in ["choose", "move"]:
			r.wstate = "idle"
			r.idle_t = 0.0 if String(r.idle_anim).is_empty() else float(r.idle_t)
	var _w0 := Time.get_ticks_usec()
	var _ws := String(r.wstate)
	_wander_state(n, r, p, dt, react, dist)
	_sec("wander." + _ws, _w0)
	return false

func _wander_state(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float, react: bool, dist: float) -> bool:
	match String(r.wstate):
		"choose":
			if n.velocity.length() > 0.01 and r.moving:
				return false
			var idle := _random_idle(p)
			if idle.is_empty() and dist > 0.0:
				r.wstate = "move"
			else:
				r.idle_anim = idle
				r.idle_t = _anim_length(n, idle) if not idle.is_empty() else 0.0
				r.wstate = "idle"
		"idle":
			_stop(n)
			r.idle_t = float(r.idle_t) - dt
			r.check_idle = float(r.check_idle) + dt
			if float(r.check_idle) >= IDLE_CHECK and dist > 0.0:
				r.check_idle = 0.0
				var near := float(_gmst("iMaxActivateDist", 192)) * 1.6
				if _near_door(n, near) or not _near_allowed(n, r, near):
					r.wstate = "move"
					return false
			if float(r.idle_t) <= 0.0:
				r.idle_anim = ""
				r.wstate = "choose" if (r.path as Array).is_empty() else "walk"
		"move":
			if not react:
				return false
			var allowed: Array = r.allowed
			if not allowed.is_empty():
				var i := rng.randi() % allowed.size()
				var dest: Vector3 = allowed[i]
				allowed.remove_at(i)
				if r.has("current"):
					allowed.append(r.current)
				r.current = dest
				build_path_for(r, mw_pos(n), dest, cell_key_at(mw_pos(n)), n)
				if (r.path as Array).is_empty():
					r.path = [dest]
					r.path_built = true
				r.wstate = "walk"
				r.stuck_count = 0
			else:
				r.wstate = "idle"
				r.idle_t = 1.0
		"walk":
			if float(r.evade_t) > 0.0:
				r.stuck_count = int(r.stuck_count) + 1      # evadeObstacles: mStuckCount++ w każdej klatce omijania
			if (r.path as Array).is_empty() or path_to(n, r.dest, dt, DESTINATION_TOLERANCE):
				reset_path(r)
				_stop(n)
				r.wstate = "idle" if bool(r.get("manual", false)) else "choose"
				r.idle_t = 0.0
				r.manual = false
			elif int(r.stuck_count) >= COUNT_BEFORE_RESET or (bool(r.get("manual", false)) and float(r.evade_t) > 0.0):
				reset_path(r)
				_stop(n)
				r.wstate = "idle" if bool(r.get("manual", false)) else "choose"
				r.idle_t = 0.0
				r.manual = false
				r.stuck_count = 0
	return false

## fillAllowedPositions: punkty siatki w promieniu wędrówki od startu, osiągalne z punktu najbliższego startowi;
## jeden punkt – plus start i punkty na krawędziach (addNonPathGridAllowedPoints).
func _allowed_positions(n: Node, start: Vector3, dist: float) -> Array:
	var out := []
	if dist <= 0.0:
		return out
	var g = graph(cell_key_at(start))
	if g.size() < 2:
		return out
	var c: int = g.closest(start)
	var last := -1
	for i in g.size():
		if (g.points[i] as Vector3).distance_squared_to(start) <= dist * dist and g.connected(c, i):
			out.append(g.points[i])
			last = i
	if out.size() == 1:
		out.append(start)
		for e in g.edges[last]:
			var a: Vector3 = g.points[last]
			var b: Vector3 = g.points[int(e[0])]
			var dd := minf(maxf(dist / 2.0, MIN_WANDER), a.distance_to(b))
			out.append(a + (b - a).normalized() * dd)
	if not out.is_empty():                     # setCurrentPositionToClosestAllowedPosition
		var bi := 0
		for i in out.size():
			if (out[i] as Vector3).distance_squared_to(start) < (out[bi] as Vector3).distance_squared_to(start):
				bi = i
		_rt(n).current = out[bi]
		out.remove_at(bi)
	return out

## isNearAllowedPosition: tylko punkty dozwolone – bieżący cel jest z nich usunięty (setPathToAnAllowedPosition),
## więc po dojściu do punktu bez innego w pobliżu NPC po chwili bezczynności rusza dalej.
func _near_allowed(n: Node, r: Dictionary, d: float) -> bool:
	var here := mw_pos(n)
	for v in (r.allowed as Array):
		if (v as Vector3).distance_to(here) < d:
			return true
	return false

## proximityToDoor (obstacle.cpp): zamknięte drzwi komórki aktora w odległości d (w poziomie) i w stożku ±60°
## przed nim – bezczynny NPC odchodzi spod drzwi.
func _near_door(n: Node3D, d: float) -> bool:
	return nearby_door(n, d) != null

## getNearbyDoor (GetNearbyDoorVisitor): włączone drzwi komórki aktora, nieruchome i zamknięte (obrót jak w
## danych), w odległości ≤ d w poziomie i w stożku ±60° od kierunku patrzenia.
func nearby_door(n: Node3D, d: float) -> Node3D:
	var key := cell_key_at(mw_pos(n))
	if not _doors.has(key):
		var lst := []
		for r in main.db.get_cell(key).get("refs", []):
			if String(main.db.get_object(String(r.get("base", ""))).get("type", "")) == "DOOR":
				var mw: Dictionary = r.get("mw", {})
				lst.append([String(r.get("sid", "")), _vec(mw.get("pos")), float((mw.get("rot", [0, 0, 0]) as Array)[2])])
		_doors[key] = lst
	var here := mw_pos(n)
	var fwd := Vector2(-sin(n.rotation.y), cos(n.rotation.y))
	for e in _doors[key]:
		var sid := String(e[0])
		if main.state != null and not main.state.is_enabled(sid):
			continue
		if main.doors != null and (main.doors.state_of(sid) != main.doors.IDLE or main.doors.is_open(sid)):
			continue
		var to := Vector2(e[1].x - here.x, e[1].y - here.y)
		if to.length() > d or to.length() < 0.001:
			continue
		if absf(fwd.angle_to(to.normalized())) <= PI / 3.0:
			return main.doors.node_of(sid) if main.doors != null else null
	return null

## canOpenDoors: dwunożni albo z ekwipunkiem (NPC; stworzenia z bronią).
func can_open_doors(n: Node) -> bool:
	var o: Dictionary = main.db.get_object(String(n.get_meta("mw_base", "")))
	if String(o.get("type", "")) == "NPC_":
		return true
	var c: Dictionary = _record(n)
	return bool(c.get("bipedal", false)) or bool(c.get("weapon_and_shield", false))

## AiPackage::openDoors: drzwi (bez teleportu, nieruchome) na odcinku do następnego punktu drogi – NPC je
## aktywuje, gdy nie są zamknięte na zamek ani zabezpieczone pułapką (albo gdy ma klucz). AiWander nie otwiera.
func open_doors(n: Node3D, r: Dictionary) -> void:
	var p = r.get("pkg")
	if p is Dictionary and String((p as Dictionary).get("type", "")) == "wander":
		return
	if (r.path as Array).is_empty() or main.doors == null:
		return
	var door := nearby_door(n, float(_gmst("iMaxActivateDist", 192)))
	if door == null:
		return
	var snap: Dictionary = main.interaction.snapshot(door)
	if not (snap.get("dest", {}) as Dictionary).is_empty():
		return
	var half_z := (float(n.capsule_height) * UNITS * 0.5) if n.get("capsule_height") != null else 64.0
	if not main.doors.on_the_way(door, mw_pos(n) + Vector3(0, 0, half_z), (r.path[0] as Vector3) + Vector3(0, 0, half_z)):
		return
	var locked := bool(snap.get("locked", int(snap.get("lock", 0)) > 0))
	var trap := String(snap.get("trap", ""))
	if trap.is_empty() and not locked:
		_npc_activate(n, door)
		return
	var key := String((snap.get("extra", {}) as Dictionary).get("key", "")).to_lower()
	if key.is_empty():
		return
	if main.interaction.inventory.count_of(String(n.get_meta("mw_sid", "")), main.combat.fighter_of(n).get("rec", {}), key) > 0:
		_npc_activate(n, door)

## AiPackage::openDoors → LuaManager::objectActivated(door, actor): z activationhandlers.lua aktywacja idzie przez
## Lua (domyślna akcja – world._runStandardActivationAction → door_activated_by); bez Lua – od razu.
func _npc_activate(n: Node3D, door: Node3D) -> void:
	if _main_lua_owns("activation"):
		_main_ran("activation", "lua")
		main.lua_host.on_activated(String(door.get_meta("mw_sid", "")), String(n.get_meta("mw_sid", "")))
		return
	door_activated_by(n, door)

## Door::activate dla aktora innego niż gracz: zamknięte drzwi z kluczem – zamek otwarty i pułapka rozbrojona;
## pułapka bez zamka – ActionTrap na aktorze (pułapka znika, drzwi zostają zamknięte); potem World::activateDoor.
func door_activated_by(n: Node3D, door: Node3D) -> void:
	_main_ran("activation", "default")
	var snap: Dictionary = main.interaction.snapshot(door)
	var locked := bool(snap.get("locked", int(snap.get("lock", 0)) > 0))
	var trap := String(snap.get("trap", ""))
	if not locked and trap.is_empty():
		main.doors.activate(door)
		return
	var key := String((snap.get("extra", {}) as Dictionary).get("key", "")).to_lower()
	if key.is_empty() or main.interaction.inventory.count_of(String(n.get_meta("mw_sid", "")), main.combat.fighter_of(n).get("rec", {}), key) <= 0:
		return                                     # FailedAction (zamknięte, bez klucza)
	var dsid := String(door.get_meta("mw_sid", ""))
	var at := door.global_position
	if locked:
		main.interaction.unlock_sid(dsid, snap.get("extra", {}))
		if not trap.is_empty():
			main.state.set_trap(dsid, "")
			if main.get("audio") != null and main.audio != null:
				main.audio.play("Disarm Trap", at)
	elif not trap.is_empty():
		main.state.set_trap(dsid, "")
		if main.has_method("_trap_spell"):
			main._trap_spell(trap, main.combat.fighter_of(n))
		return
	var d2 = main.doors.node_of(dsid)              # zmiana zamka/pułapki przebudowuje węzeł (main._on_ref_changed)
	if d2 != null:
		main.doors.activate(d2)

## World::rotateDoor → AiAvoidDoor: aktor, w którego stronę obracają się drzwi, usuwa się z drogi
## (tylko gdy już tego nie robi).
func avoid_door(n: Node3D, door_sid: String) -> void:
	var st := ai_state(n)
	if not (st.packages as Array).is_empty() and String(st.packages[0].get("type", "")) == "avoiddoor":
		return
	stack(n, {"type": "avoiddoor", "door": door_sid, "priority": 2, "duration": 1.0, "first": true}, false)

## AiAvoidDoor::execute: odwrót od drzwi biegiem (kierunek co sekundę zmieniany losowo spośród 4, gdy utknął),
## koniec po sekundzie bez utknięcia albo gdy drzwi stanęły; sąsiedzi w promieniu 100 też ustępują.
func _avoid_door(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float) -> bool:
	var pos := mw_pos(n)
	if bool(p.get("first", false)) or float(p.duration) == 1.0:
		p.last_pos = pos
		p.first = false
	p.duration = float(p.duration) - dt
	if float(p.duration) < 0.0:
		var lp: Vector3 = p.get("last_pos", pos)
		if lp.distance_squared_to(pos) < 100.0:
			p.dir = rng.randi_range(1, 4) - 1           # rollDice(MAX_DIRECTIONS)
			p.duration = 1.0
		else:
			return true
	var sid := String(p.get("door", ""))
	if main.doors == null or main.doors.state_of(sid) == main.doors.IDLE:
		return true
	var door: Node3D = main.doors.node_of(sid)
	if door == null:
		return true
	var tp := MWCoords.godot_to_mw(door.global_position)
	var ang := atan2(pos.x - tp.x, pos.y - tp.y) + TAU / 4.0 * float(p.get("dir", 0))
	var sp := speeds(n)
	n.walk_speed = sp.x / UNITS
	n.run_speed = sp.y / UNITS
	n.want_run = true
	if _turn_to(n, pos + Vector3(sin(ang), cos(ang), 0.0) * 100.0, dt, deg_to_rad(5.0)):
		n.move_input = Vector2(0.0, -1.0)
		r.moving = true
	else:
		n.move_input = Vector2.ZERO
	for o in actor_nodes():
		if o == n or o == main.player or mw_pos(o).distance_to(pos) > 100.0:
			continue
		avoid_door(o, sid)
	return false

## AiWander::wanderNearStart: do 10 prób losowego punktu w promieniu (0,2–1) × dystans od startu; odrzuca punkt nad
## wodą dla stworzeń niewodnych (destinationIsAtWater), punkt zasłonięty (isDestinationHidden) i zajęty przez
## innego aktora (isAreaOccupiedByOtherActor); droga prosta (buildStraightPath – także dla wodnych/latających).
func _wander_near_start(n: CharacterBody3D, r: Dictionary, start: Vector3, dist: float) -> void:
	var water := is_pure_water_creature(n)
	var flying := is_pure_flying_creature(n)
	for attempt in 10:
		var dest := _random_point_around(start, (0.2 + rng.randf() * 0.8) * dist)
		if not water and _destination_at_water(n, dest):
			continue
		if _destination_hidden(n, dest, water or flying):
			continue
		if _area_occupied(n, dest):
			continue
		r.dest = dest
		r.path = [dest]                              # buildStraightPath
		r.path_built = true
		r.path_cell = cell_key_at(mw_pos(n))
		r.manual = true
		r.wstate = "walk"
		r.stuck_count = 0
		return

## destinationIsAtWater: promień w dół (1000 j.) do podłoża albo powierzchni wody; punkt 1 j. pod trafieniem pod wodą.
func _destination_at_water(n: CharacterBody3D, dest: Vector3) -> bool:
	var wl := float(n.get("water_level")) if n.get("water_level") != null else -INF
	if wl == -INF:
		return false
	var wl_mw := wl * UNITS
	var hit_z := dest.z - 1000.0
	if dest.z >= wl_mw:
		hit_z = maxf(hit_z, wl_mw)                   # getDistToNearestRayHit(…, includeWater = true)
	var space := n.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(MWCoords.mw_to_godot(dest), MWCoords.mw_to_godot(dest - Vector3(0, 0, 1000)))
	q.collision_mask = MWCoords.MASK_WORLD
	q.exclude = [n.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		hit_z = maxf(hit_z, MWCoords.godot_to_mw(hit.position).z)
	return hit_z - 1.0 < wl_mw

## isDestinationHidden: promień od pozycji aktora do celu (lądowi: + połowa wysokości) przedłużonego o największą
## połowę wymiaru – świat, teren, drzwi i aktorzy (bez samego aktora).
func _destination_hidden(n: CharacterBody3D, dest: Vector3, water_or_flying: bool) -> bool:
	var here := mw_pos(n)
	var dir := (dest - here).normalized()
	var hz := float(n.get("capsule_height")) * UNITS * 0.5 if n.get("capsule_height") != null else 64.0
	var ext := maxf(half_width(n), hz)
	var vis := (dest if water_or_flying else dest + Vector3(0, 0, hz)) + dir * ext
	var q := PhysicsRayQueryParameters3D.create(MWCoords.mw_to_godot(here), MWCoords.mw_to_godot(vis))
	q.collision_mask = MWCoords.MASK_WORLD
	q.exclude = [n.get_rid()]
	return not n.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## World::isAreaOccupiedByOtherActor: inny aktor w kuli o promieniu połowy szerokości wokół celu.
func _area_occupied(n: CharacterBody3D, dest: Vector3) -> bool:
	var refs := n.get_parent()
	if refs == null:
		return false
	var hw := half_width(n)
	for o in refs.get_children():
		if o == n or not (o is CharacterBody3D) or not o.has_meta("mw_actor"):
			continue
		if mw_pos(o).distance_to(dest) < hw + half_width(o):
			return true
	return false

func _random_point_around(c: Vector3, d: float) -> Vector3:
	var a := rng.randf() * TAU
	return c + Vector3(cos(a) * d, sin(a) * d, 0.0)

## getRandomIdle: rzut > fIdleChanceMultiplier → brak; inaczej największy rzut ≤ szansa grupy (idle2…idle9).
func _random_idle(p: Dictionary) -> String:
	if rng.randf() > float(_gmst("fIdleChanceMultiplier", 0.75)):
		return ""
	var idle: Array = p.get("idle", [])
	var best := ""
	var max_roll := 0.0
	for i in mini(idle.size(), 8):
		var roll := rng.randf() * 100.0
		if roll <= float(idle[i]) and roll > max_roll:
			best = "idle%d" % (i + 2)
			max_roll = roll
	return best

# --- AiTravel, AiEscort, AiFollow, AiActivate -------------------------------------------------------------

static func _vec(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else Vector3.ZERO

func _travel(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float) -> bool:
	var dest := _vec(p.get("pos"))
	var here := mw_pos(n)
	if here.distance_squared_to(dest) > MAX_TRAVEL * MAX_TRAVEL:
		_stop(n)
		return false
	if path_to(n, dest, dt):
		return true
	var end_tol := maxf(64.0, speeds(n).x * dt)
	if Vector2(here.x - dest.x, here.y - dest.y).length() - 64.0 > end_tol:
		r.travel_t = TRAVEL_FINISH
		return false
	r.travel_t = float(r.travel_t) - dt
	return float(r.travel_t) <= 0.0

func _target_node(id: String) -> Node3D:
	if id.to_lower() == "player":
		return main.player
	return main.script_host.find_ref_by_base(id) if main.script_host != null else null

## Upływ czasu gry (getGameTimeScale: TIMESCALE godzin gry na godzinę rzeczywistą).
func _game_hours(dt: float) -> float:
	return dt * (float(main.envr.TIMESCALE) if main.envr != null else 30.0) / 3600.0

func _escort(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float) -> bool:
	if float(p.get("duration", 0)) > 0.0:
		p.remaining = float(p.get("remaining", 0)) - _game_hours(dt)
		if float(p.remaining) <= 0.0:
			p.remaining = float(p.duration)
			return true
	var t := _target_node(String(p.get("target", "")))
	var half := 64.0
	if t != null and mw_pos(t).distance_to(mw_pos(n)) <= float(p.get("max_dist", 450.0)):
		var dest := _vec(p.get("pos"))
		if path_to(n, dest, dt, half):
			return true
		p.max_dist = half + 450.0
	else:
		_stop(n)
		if t != null:
			_turn_to(n, mw_pos(t), dt)
		p.max_dist = half + 250.0
	return false

func _follow(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float, react: bool) -> bool:
	var t := _target_node(String(p.get("target", "")))
	if t == null:
		_stop(n)
		return false
	var here := mw_pos(n)
	var tp := mw_pos(t)
	var follow_dist := 29.0 + 64.0 + 29.0 * 2.0
	# AiFollow::execute: pierwsza aktywacja – cel bliżej niż followDistance + 384 i widoczny, sprawdzane co 0,5 s
	if not bool(p.get("active", false)):
		p["act_timer"] = float(p.get("act_timer", 0.0)) - dt
		if float(p.act_timer) < 0.0:
			p.act_timer = 0.5
			if here.distance_to(tp) < follow_dist + 384.0 and _los(n, t):
				p["active"] = true
		if not bool(p.get("active", false)):
			_stop(n)
			return false
	var pos := _vec(p.get("pos"))
	var always := float(p.get("duration", 0)) <= 0.0 and pos == Vector3.ZERO
	if not always:
		if float(p.get("duration", 0)) > 0.0:
			p.remaining = float(p.get("remaining", 0)) - _game_hours(dt)
			if float(p.remaining) <= 0.0:
				p.remaining = float(p.duration)
				return true
		if pos != Vector3.ZERO and here.distance_to(pos) < follow_dist and String(p.get("cell", "")).is_empty():
			return true
	if bool(r.get("follow_turn", false)):                  # AiFollow: odchylenie ponad 45° – najpierw obrót aż do celu
		_stop(n)
		r.follow_turn = not _turn_to(n, tp, dt)
		return false
	var fd := follow_dist - 30.0 if bool(r.follow_moving) else follow_dist + 30.0
	if here.distance_to(tp) <= fd:
		_stop(n)
		r.follow_moving = false
		r.follow_turn = not _turn_to(n, tp, dt, deg_to_rad(45.0))
		return false
	var d := here.distance_to(tp)
	if d > 450.0:
		r.run = true
	elif d < 325.0:
		r.run = false
	r.follow_moving = not path_to(n, tp, dt, follow_dist, bool(r.run))
	return false

func _activate(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float) -> bool:
	var t := _target_node(String(p.get("target", "")))
	if t == null:
		return true                       # cel nie istnieje – pakiet kończy się (AiActivate)
	var reach := float(_gmst("iMaxActivateDist", 192))
	if path_to(n, mw_pos(t), dt, reach):
		# AiActivate::execute → LuaManager::objectActivated(target, actor); bez Lua – RefData::activate (flaga
		# OnActivate skryptu celu)
		if _main_lua_owns("activation"):
			_main_ran("activation", "lua")
			main.lua_host.on_activated(String(t.get_meta("mw_sid", "")), String(n.get_meta("mw_sid", "")))
		elif main.scripts != null:
			_main_ran("activation", "default")
			main.scripts.activated[String(t.get_meta("mw_sid", ""))] = true
		return true
	return false

# --- animacje ----------------------------------------------------------------------------------------------

func _player_of(n: Node) -> AnimationPlayer:
	var ap := n.get_node_or_null("Model/MWAnimations") as AnimationPlayer
	if ap == null:
		var found := n.find_children("MWAnimations", "AnimationPlayer", true, false)
		ap = found[0] if not found.is_empty() else null
	return ap

func _anim_length(n: Node, group: String) -> float:
	var ap := _player_of(n)
	if ap == null or not ap.has_animation(group):
		return 2.0
	return ap.get_animation(group).length

## Chód/bieg – grupy walkforward/runforward z prędkością odtwarzania wg prędkości ruchu; bezczynność – idleN
## albo idle (OpenMW CharacterController; ruch korzenia usunięty w bibliotece animacji).
func _animate(n: CharacterBody3D, r: Dictionary) -> void:
	var ta := Time.get_ticks_usec()
	_animate_impl(n, r)
	_anim_us += Time.get_ticks_usec() - ta

## Czy model ma jakiekolwiek grupy ruchu (dane syntetyczne testów mają samo Idle – tam ruch bez animacji jak dotąd).
static func _has_movement_groups(ap: AnimationPlayer) -> bool:
	if not ap.has_meta("mw_move_groups"):
		var any := false
		for g in ap.get_animation_list():
			any = any or g.contains("walk") or g.contains("run")
		ap.set_meta("mw_move_groups", any)
	return bool(ap.get_meta("mw_move_groups"))

func _animate_impl(n: CharacterBody3D, r: Dictionary) -> void:
	var ap := _player_of(n)
	if ap == null or n.has_meta("mw_hit_anim"):            # powalenie (main._update_knockdown) ma pierwszeństwo
		return
	var want := "idle"
	var speed := 1.0
	var swim_now := bool(n.get("swimming")) if n.get("swimming") != null else false
	var hv := n.velocity.length() if swim_now else Vector2(n.velocity.x, n.velocity.z).length()
	if n.get("anim_move_factor") != null:
		if r.moving and n.move_input != Vector2.ZERO:
			hv = _intended_speed(n)                        # getCurrentSpeed – nie chwilowa z rytmu kroku
		else:
			hv /= maxf(float(n.anim_move_factor), 0.2)     # prędkość zamierzona (bez rytmu ruchu z animacji)
	var swim := bool(n.get("swimming")) if n.get("swimming") != null else false
	var moving := bool(r.moving) and (hv > 0.05 or float(n.get("anim_move_factor") if n.get("anim_move_factor") != null else 1.0) <= 0.0)
	var no_group := false
	if moving:
		# CharacterController: w wodzie swimwalk/swimrun (bez grupy – nazwa bez „swim”), bieg → chód bez grupy
		var flies: bool = bool(n.get("can_fly")) or bool(n.get("no_gravity"))
		var runs: bool = n.want_run and not (flies and not swim)      # CharacterController: w locie bez biegu (isrunning && !flying)
		want = ("swimrun" if n.want_run else "swimwalk") if swim else ("run" if runs else "walk")
		want += move_dir(n.move_input)
		for alt in [want.replace("swim", ""), want.replace("swim", "").replace("run", "walk")]:
			if ap.has_animation(want):
				break
			want = alt
		if not ap.has_animation(want) and _has_movement_groups(ap):
			# refreshMovementAnims: brak grupy – resetCurrentMovementState; ruch przejmuje animacja bezczynności
			# (isMovementAnimationControlled), więc aktor stoi (większość stworzeń nie umie cofać się ani chodzić bokiem)
			moving = false
			no_group = true
	# niedwunożne stworzenie w trakcie ataku, czaru albo dobywania nie ma ani stanu ruchu, ani bezczynności, więc
	# isMovementAnimationControlled = false: porusza się wprost z zamierzoną prędkością (np. cofanie bez „walkback”)
	if "anim_free" in n:
		n.anim_free = no_group and n.has_meta("mw_actor") and AnimLayers.of(ap).upper_busy_creature(n)
	if moving:
		r.idle_anim = ""                                  # ruch kasuje kolejkę animacji (clearAnimQueue) – potem zwykłe „idle”
		var a := ap.get_animation(want) if ap.has_animation(want) else null
		var anim_speed := float(a.get_meta("mw_speed", 0.0)) if a != null else 0.0
		if anim_speed > 0.01:
			speed = clampf(hv / anim_speed, 0.05, 10.0)    # CharacterController::update: najwyżej 10×
	elif swim and ap.has_animation("idleswim"):
		want = "idleswim"                                 # CharState_IdleSwim zastępuje bezczynność w wodzie
	elif not String(r.idle_anim).is_empty():
		want = String(r.idle_anim)
	if not ap.has_animation(want):
		want = "idle" if ap.has_animation("idle") else ""
	if want.is_empty():
		return
	if n.has_meta("mw_weapon_anim"):                     # dobyta broń: idle1h, walkforward1h… (fallbackShortWeaponGroup)
		var wa = n.get_meta("mw_weapon_anim")
		if int(wa.weapon_type) != -1:
			want = WeaponAnim.movement_group(ap, want, int(wa.weapon_type))
	MWActorVisual.play_movement(ap, want, 0.2)
	ap.speed_scale = speed
	r.anim = want
	_idle_storm(n, ap, swim)
	if n.get("anim_move_factor") != null:                # ruch z animacji (movementFromAnimation)
		var playing := String(ap.current_animation)
		n.anim_move_factor = MWActorVisual.root_motion_factor(ap.get_animation(playing), ap.current_animation_position, -12.0) \
				if moving and ap.has_animation(playing) else (0.0 if no_group and not n.anim_free else 1.0)
		if moving and String(n.get_meta("mw_actor", "")) == "creature" and not bool(n.get("can_fly")):
			_creature_motion(n, ap, want, swim, move_dir(n.move_input))
		if moving:
			_root_travel(n, ap, r, playing)
		else:
			r.mv_anim = ""
			n.anim_owed = NAN
		if not moving:                                   # bezczynność z przesunięciem korzenia (wilki) – aktor idzie za nią
			var pos := ap.current_animation_position if not playing.is_empty() else 0.0
			if playing == String(r.get("acc_anim", "")) and ap.has_animation(playing) and AnimLayers.of(ap).active[0] == "" \
					and not (n.has_meta("mw_actor") and AnimLayers.of(ap).upper_busy_creature(n)):   # bez stanu bezczynności
				n.anim_shift += AnimLayers.root_shift(ap.get_animation(playing), float(r.get("acc_pos", 0.0)), pos)
			r.acc_anim = playing
			r.acc_pos = pos
		else:
			r.acc_anim = ""

## refreshMovementAnims dla stworzeń nielatających: tempo animacji liczone z grupy CHODU, także w biegu – bieg jest
## więc szybszy od wzoru getWalkSpeed o stosunek prędkości obu animacji (szczur 7,6×, skamp 11,8×). Bez grupy chodu
## w tym stanie (w wodzie: brak swimwalkforward) – animacja z tempem 1 i ruch wprost z niej, niezależnie od szybkości.
## CharacterController::update: krok w bok, gdy |x| / 2 > |y|, inaczej przód albo tył (move_input: y do tyłu).
func _intended_speed(n: Node) -> float:
	var v := float(n.levitate_speed) if bool(n.get("levitate")) else (float(n.swim_speed) if bool(n.get("swimming")) \
			else float(n.run_speed if n.want_run else n.walk_speed))
	return v * minf(n.move_input.length(), 1.0) * (0.75 if absf(n.move_input.x) > absf(n.move_input.y) * 2.0 else 1.0)

## Droga aktora = droga korzenia w animacji (movementFromAnimation), niezależnie od liczby klatek: przesunięcie korzenia od
## poprzedniej klatki trafia do długu anim_owed, a kroki fizyki go spłacają (MWActor._step). Samo próbkowanie prędkości
## przy skokowym rytmie kroku (kwama_worker, nix_hound) dawało przy małej liczbie klatek błąd do 5 %.
func _root_travel(n: CharacterBody3D, ap: AnimationPlayer, r: Dictionary, playing: String) -> void:
	var a := ap.get_animation(playing) if ap.has_animation(playing) else null
	var pos := ap.current_animation_position
	if a != null and a.has_meta("mw_root_t") and String(r.get("mv_anim", "")) == playing:
		var base := _intended_speed(n)
		# postęp animacji od poprzedniej klatki; skok położenia (grupa zaczęta od nowa) to nie droga pętli
		var expect := ap.speed_scale * n.get_process_delta_time()
		var adv := pos - float(r.mv_pos)
		if adv < 0.0:
			adv += ap.current_animation_length
		if absf(adv - expect) > expect * 0.5 + 0.03:
			adv = expect
		var d := MWActorVisual.root_travel(a, pos - adv, pos)
		if is_nan(n.anim_owed):
			n.anim_owed = 0.0
		n.anim_owed += d
		if absf(n.anim_owed) > 10.0:                          # przerwa w krokach fizyki (wczytywanie) – bez skoku
			n.anim_owed = d
		var span := maxf(n.get_process_delta_time(), n.get_physics_process_delta_time())
		if base > 0.01:
			n.anim_move_factor = n.anim_owed / span / base
	else:
		n.anim_owed = NAN                                    # początek grupy – tempo chwilowe (root_motion_factor)
	r.mv_anim = playing
	r.mv_pos = pos

static func move_dir(mv: Vector2) -> String:
	if absf(mv.x) * 0.5 > absf(mv.y):
		return "right" if mv.x > 0.0 else "left"
	return "back" if mv.y > 0.0 else "forward"

func _creature_motion(n: CharacterBody3D, ap: AnimationPlayer, want: String, swim: bool, dir := "forward") -> void:
	var pv := float(ap.get_animation(want).get_meta("mw_speed", 0.0)) if ap.has_animation(want) else 0.0
	if pv <= 0.01:
		return
	var sp := float(n.swim_speed) if swim else float(n.run_speed if n.want_run else n.walk_speed)
	if dir in ["left", "right"]:
		sp *= 0.75                               # Actor::getCurrentSpeed – krok w bok
	var wg := ("swimwalk" if swim else "walk") + dir
	var wv := float(ap.get_animation(wg).get_meta("mw_speed", 0.0)) if ap.has_animation(wg) else 0.0
	if wv * UNITS <= 1.0:
		ap.speed_scale = 1.0
		n.anim_move_factor *= pv / maxf(sp, 0.01)
	else:
		ap.speed_scale = minf(sp / wv, 10.0)
		n.anim_move_factor *= pv / wv

## updateIdleStormState dla NPC/stworzenia (po refreshCurrentAnims).
func _idle_storm(n: CharacterBody3D, ap: AnimationPlayer, inwater: bool) -> void:
	var envr = main.get("envr")
	if envr == null or not ap.has_animation("idlestorm"):
		return
	var g := -n.global_basis.z                               # +Y MW węzła = −Z Godota
	var wa = n.get_meta("mw_weapon_anim") if n.has_meta("mw_weapon_anim") else null
	var busy: bool = wa != null and int(wa.state) != 0
	AnimLayers.update_idle_storm(AnimLayers.of(ap), ap, Vector3(g.x, -g.z, g.y), inwater, busy, envr.is_in_storm(), envr.storm_dir)

# --- zapis -------------------------------------------------------------------------------------------------

## Actors::fastForwardAi (odpoczynek, czekanie, world.advanceTime): aktorzy przytomni i niesparaliżowani (bez gracza)
## – AiSequence::fastForward pierwszego pakietu: wędrówka do losowego dozwolonego punktu (wolne miejsce w promieniu
## 60, inaczej przesunięcie 5–15% w stronę sąsiedniego węzła), podróż od razu do celu (w zasięgu 7168),
## eskorta/podążanie – licznik czasu trwania. Upływ czasu odlicza wędrówce godzinę (mRemainingDuration--).
func fast_forward_ai() -> void:
	if not enabled or main.combat == null:
		return
	for n in actor_nodes():
		if n == main.player or not is_instance_valid(n):
			continue
		var f: Dictionary = main.combat.fighter_of(n)
		if f.is_empty() or main.combat.is_dead(f) or float(main.combat.fatigue(f)) < 0.0:
			continue                                   # isConscious
		if main.magic != null and main.magic.magnitude_of(f, main.magic.FX_PARALYZE) > 0.0:
			continue
		var st := ai_state(n)
		var pk: Array = st.packages
		if pk.is_empty():
			continue
		var p: Dictionary = pk[0]
		match String(p.get("type", "")):
			"wander": _fast_forward_wander(n, st, p)
			"travel":
				var dest := _vec(p.get("pos"))
				if mw_pos(n).distance_squared_to(dest) <= MAX_TRAVEL * MAX_TRAVEL:
					_ff_move(n, dest)
					_rt(n).travel_t = TRAVEL_FINISH
			"escort", "follow":
				if float(p.get("duration", 0)) > 0.0:
					p.remaining = float(p.get("remaining", p.duration)) - 1.0

func _fast_forward_wander(n: CharacterBody3D, st: Dictionary, p: Dictionary) -> void:
	p.remaining = float(p.get("remaining", float(p.get("duration", 0)))) - 1.0
	var dist := float(p.get("distance", 0))
	if dist <= 0.0:
		return
	var r := _rt(n)
	var start := _vec(st.start) if st.has("start") else mw_pos(n)
	if r.allowed == null:
		r.allowed = _allowed_positions(n, start, dist)
	var allowed: Array = r.allowed
	if allowed.is_empty():
		return
	var dest: Vector3 = allowed[rng.randi() % allowed.size()]
	if _any_actor_in_range(dest, 60.0, n):
		var g = graph(cell_key_at(dest))
		if g == null or g.size() < 1:
			return
		var c: int = g.closest(dest)
		var nbrs: Array = (g.edges[c] as Array).map(func(e): return int(e[0])) if c >= 0 else []
		var occupied := true
		while not nbrs.is_empty():
			var ri := rng.randi() % nbrs.size()
			var conn: Vector3 = g.points[int(nbrs[ri])]
			var dir := conn - dest
			var length := dir.length()
			dir = dir.normalized()
			var base := dest
			for j in range(1, 4):
				base = base + dir * (j * 5.0 * length / 100.0)    # 5–15% w stronę sąsiedniego węzła
				occupied = _any_actor_in_range(base, 60.0, n)
				if not occupied:
					break
			if not occupied:
				dest = base
				break
			nbrs.remove_at(ri)
		if occupied:
			return
	dest.z += 60.0                                       # nad punktem siatki (schody) – adjustPosition stawia na podłożu
	r.allowed = null                                     # state.reset(): AiWanderStorage od nowa
	r.wstate = "choose"
	_ff_move(n, dest)

## World::moveObject + adjustPosition: węzeł w nowym miejscu, położenie w stanie gry, postawienie na podłożu.
func _ff_move(n: CharacterBody3D, dest: Vector3) -> void:
	_stop(n)
	n.global_position = MWCoords.mw_to_godot(dest)
	n.velocity = Vector3.ZERO
	if "position_adjusted" in n:
		n.position_adjusted = false
	var sid := String(n.get_meta("mw_sid", ""))
	if sid != "":
		var rot: Vector3 = Vector3(0, 0, -n.rotation.y)
		main.state.store_ref_mw(sid, dest, rot)

## MechanicsManager::isAnyActorInRange (bez danego aktora).
func _any_actor_in_range(pos: Vector3, radius: float, except: Node) -> bool:
	for a in actor_nodes():
		if a != except and is_instance_valid(a) and mw_pos(a).distance_to(pos) <= radius:
			return true
	if main.player != null and mw_pos(main.player).distance_to(pos) <= radius:
		return true
	return false

## Pozycje aktorów przesuniętych przez AI do GameState (bez przebudowy węzłów) – przed zapisem i wyładowaniem.
func store_positions(only_key := "") -> void:
	for key in main.loaded:
		if not only_key.is_empty() and key != only_key:
			continue
		var refs: Node = main.loaded[key].get_node_or_null("Refs")
		if refs == null:
			continue
		for n in refs.get_children():
			if not n.has_meta("mw_actor") or not n is CharacterBody3D:
				continue
			var sid := String(n.get_meta("mw_sid", ""))
			if not rt.has(sid) and not main.state.refs.has(sid):
				continue
			var mw := mw_pos(n)
			main.state.store_ref_mw(sid, mw, Vector3(0, 0, -(n as Node3D).rotation.y))

# --- wykrywanie (MechanicsManager::awarenessCheck) --------------------------------------------------------

var test_roll := -1                     # testy: stały rzut 0..99

func _roll100() -> int:
	return test_roll if test_roll >= 0 else rng.randi() % 100

## CreatureStats::getAwarenessRoll/updateAwareness: rzut spostrzegawczości obserwatora losowany raz i trzymany,
## dopóki licznik (co klatkę aktora) nie dojdzie do 5 s – wiele sprawdzeń w tym czasie daje ten sam wynik.
var _aw := {}

func _update_awareness(n: Node, dt: float) -> void:
	var sid := String(n.get_meta("mw_sid", ""))
	var a: Dictionary = _aw.get(sid, {})
	if a.is_empty():
		return
	a.timer = float(a.get("timer", 0.0)) + dt
	if float(a.timer) >= 5.0:
		a.timer = 0.0
		a.roll = -1

func awareness_roll(observer: Node) -> int:
	var sid := String(observer.get_meta("mw_sid", ""))
	if not _aw.has(sid):
		_aw[sid] = {"timer": 0.0, "roll": -1}
	var a: Dictionary = _aw[sid]
	if int(a.roll) < 0:
		a.roll = _roll100()
	return int(a.roll)

## Czy obserwator zauważa aktora (ptr): skradanie (fSneakSkillMult × skradanie + 0,2 zręczność + 0,1 szczęście +
## waga butów × fSneakBootMult) × (fSneakDistanceBase + fSneakDistanceMultiplier × odległość) × zmęczenie
## + kameleon (+100 niewidzialność) wobec (skradanie + 0,2 zręczność + 0,1 szczęście − ślepota obserwatora) ×
## zmęczenie × fSneakViewMult (przodem) / fSneakNoViewMult (tyłem); rzut 0..99 ≥ różnica.
func awareness(ptr: Node3D, observer: Node3D, roll := -1, use_cache := true) -> bool:
	var cb = main.combat
	var of: Dictionary = cb.fighter_of(observer)
	var pf: Dictionary = cb.fighter_of(ptr)
	if of.is_empty() or pf.is_empty() or cb.is_dead(of):
		return false
	var sneak_term := 0.0
	if ptr == main.player and main.player_sneaking():
		var at: Array = cb.attributes(pf)
		var boots := 0.0
		var b: Dictionary = cb.equipment(pf).get(cb.EQ.SLOT_BOOTS, {})
		if not b.is_empty():
			boots = float(b.rec.get("weight", 0.0))
		sneak_term = float(_gmst("fSneakSkillMult", 1.0)) * float(cb.skill(pf, 19)) + 0.2 * float(at[3]) + 0.1 * float(at[7]) \
			+ boots * float(_gmst("fSneakBootMult", -1.0))
	var p1 := mw_pos(ptr)
	var p2 := mw_pos(observer)
	var dist_term := float(_gmst("fSneakDistanceBase", 0.5)) + float(_gmst("fSneakDistanceMultiplier", 0.002)) * p1.distance_to(p2)
	var x := sneak_term * dist_term * float(cb.fatigue_term(pf)) + float(cb.magic_effect(pf, 40))
	if float(cb.magic_effect(pf, 39)) > 0.0:
		x += 100.0
	var oat: Array = cb.attributes(of)
	var obs := float(cb.skill(of, 19)) + 0.2 * float(oat[3]) + 0.1 * float(oat[7]) - float(cb.magic_effect(of, 47))
	var odir := Vector2(-sin(observer.rotation.y), cos(observer.rotation.y))
	var v := Vector2(p1.x - p2.x, p1.y - p2.y)
	var behind := v.length() > 0.001 and odir.dot(v.normalized()) < 0.0      # kąt > 90° od kierunku patrzenia
	var y := obs * float(cb.fatigue_term(of)) * float(_gmst("fSneakNoViewMult" if behind else "fSneakViewMult", 0.5 if behind else 1.5))
	if roll < 0:
		roll = awareness_roll(observer) if use_cache else _roll100()
	return float(roll) >= x - y

# --- walka (Actors::engageCombat, AiCombat, aicombataction) ------------------------------------------------

func in_combat(n: Node) -> bool:
	for p in ai_state(n).packages:
		if String(p.get("type", "")) == "combat":
			return true
	return false

## AiSequence::isFleeing: bieżąca akcja walki – ucieczka.
func is_fleeing(n: Node) -> bool:
	var r = rt.get(String(n.get_meta("mw_sid", "")), {})
	return r is Dictionary and bool(r.get("flee", false))

## AiSequence::isInCombat(target): pakiet walki z tym celem (sid albo "player").
func in_combat_with(n: Node, target_sid: String) -> bool:
	for p in ai_state(n).packages:
		if String(p.get("type", "")) == "combat" and String(p.get("target", "")) == target_sid:
			return true
	return false

## Cel walki (AiSequence::getCombatTarget): sid pierwszego pakietu walki albo "".
func combat_target(n: Node) -> String:
	for p in ai_state(n).packages:
		if String(p.get("type", "")) == "combat":
			return String(p.get("target", ""))
	return ""

## Po stronie gracza (getActorsSidingWith(player)): towarzysz z pakietem AiFollow/AiEscort na gracza.
func sides_with_player(n: Node) -> bool:
	for p in ai_state(n).packages:
		if String(p.get("type", "")) in ["follow", "escort"] and String(p.get("target", "")) == "player":
			return true
	return false

## MechanicsManager::startCombat: kolejny pakiet walki (po jednym na wroga) przed pozostałymi (priorytet 1); okrzyk,
## gdy aktor nie walczył jeszcze z wrogiem ani jego stroną. target_allies – strona celu {sid: węzeł} albo null.
func start_combat(n: Node, target: Node, target_allies = null) -> void:
	if not _alive(n):
		return
	var tid := "player" if target == main.player else String(target.get_meta("mw_sid", ""))
	if in_combat_with(n, tid):
		return
	if target == n:
		if main.dialogue != null:
			main.dialogue.say_voice(n, "attack")
		return
	var shout := true
	var fighting := in_combat(n)
	if fighting:
		for s in (target_allies if target_allies is Dictionary else combat_ai.siding(target)):
			if in_combat_with(n, String(s)):
				shout = false
				break
	add_combat(n, tid)
	if target == main.player and combat_ai._is_guard(n):
		# strażnicy ścigający gracza też przechodzą do walki
		combat_ai.hit_attempt[combat_ai.sid_of(n)] = "player"
		for g in actor_nodes():
			if g != n and is_instance_valid(g) and combat_ai._is_guard(g) and String(current_package(g).get("type", "")) == "pursue":
				var gs := ai_state(g)
				gs.packages = (gs.packages as Array).filter(func(x): return String(x.get("type", "")) != "pursue")
				add_combat(g, "player")
				combat_ai.hit_attempt[combat_ai.sid_of(g)] = "player"
	if main.has_method("on_combat_started"):
		main.on_combat_started(n, target)
	if shout and main.dialogue != null:
		main.dialogue.say_voice(n, "attack")

## AiSequence::stack(AiCombat): przed walką aktora bez pakietów albo wędrującego – powrót na miejsce po walce
## (AiInternalTravel).
func add_combat(n: Node, tid: String) -> void:
	var st := ai_state(n)
	var fighting := in_combat(n)
	_stack_return(n, st)
	stack(n, {"type": "combat", "target": tid, "priority": 1}, false)
	if not fighting:
		_reset_combat(_rt(n))
	combat_ai._siding_frame = -1

func _stack_return(n: Node, st: Dictionary) -> void:
	var pk: Array = st.packages
	if not pk.is_empty() and String(pk[0].get("type", "")) != "wander":
		return
	for x in pk:
		if String(x.get("type", "")) == "internaltravel":
			return
	var dest := mw_pos(n as Node3D)
	if not pk.is_empty():
		var r := _rt(n)
		if String(r.get("wstate", "")) == "walk" and (r.get("dest", Vector3.INF) as Vector3).is_finite():
			dest = r.dest
	stack(n, {"type": "internaltravel", "pos": [dest.x, dest.y, dest.z]}, false)

## Aktor zaatakowany przez aktora (MechanicsManager::actorAttacked): odpowiada walką razem ze swoją stroną, jeśli
## napastnik z nim walczy (gracz – zawsze). Ścigający strażnik nie przerywa pościgu.
func actor_attacked(n: Node3D, attacker: Node3D, was_calm := false) -> void:
	var a: String = combat_ai.sid_of(attacker)
	if (in_combat_with(n, a) and not was_calm) or (attacker != main.player and not in_combat_with(attacker, combat_ai.sid_of(n))):
		return
	for p in ai_state(n).packages:
		if String(p.get("type", "")) == "pursue":
			return
	var foes: Dictionary = combat_ai.siding(attacker)
	var mine: Dictionary = combat_ai.siding(n)
	start_combat(n, attacker, foes)
	for s in mine:
		if mine[s] != attacker and mine[s] != main.player and mine[s] != n:
			start_combat(mine[s], attacker, foes)

## Actors::stopCombat: koniec walki aktora i jego strony z jego wrogami – po obu stronach.
func stop_combat(n: Node) -> void:
	var targets: Array = combat_ai._combat_targets(n)
	if targets.is_empty():
		return
	var allies: Dictionary = combat_ai.siding(n as Node3D)
	for s in allies:
		if allies[s] != main.player:
			_stop_combat_with(allies[s], targets)
	for t in targets:
		var tn := _target_of({"target": t})
		if tn != null and tn != main.player:
			_stop_combat_with(tn, allies.keys())

func _stop_combat_with(n: Node, targets: Array) -> void:
	var st := ai_state(n)
	var was := in_combat(n)
	st.packages = (st.packages as Array).filter(func(x): return String(x.get("type", "")) != "combat" or not targets.has(String(x.get("target", ""))))
	combat_ai._siding_frame = -1
	if was and not in_combat(n):
		_reset_combat(_rt(n))
		_stop(n)

## AiSequence::stopCombat(): tylko pakiety tego aktora.
func clear_combat(n: Node) -> void:
	var st := ai_state(n)
	if in_combat(n):
		st.packages = (st.packages as Array).filter(func(x): return String(x.get("type", "")) != "combat")
		combat_ai._siding_frame = -1
		_reset_combat(_rt(n))
		_stop(n)

## Nowy pakiet AiCombat (AiCombatStorage): bez akcji, ruchu, odstępów i ucieczki.
static func _reset_combat(r: Dictionary) -> void:
	r.action = {}
	r.cooldown = 0.0
	r.atk_cd = 0.0
	r.busy = 0.0
	r.flee = false
	r.flee_state = 0
	r.ready = false
	r.los = false
	r.los_t = 0.0
	r.mv = Vector2.ZERO
	r.cmove = false
	r.erase("aim")
	r.erase("custom_dest")
	r.approach = true

## getFightTerm: walka + część całkowita (iFightDistanceBase − fFightDistanceMultiplier × odległość) + (50 − postawa) ×
## fFightDispMult (stworzenia: postawa 50). getAggroDistance: bez wysokości tylko dla poruszających się w osi Z.
func fight_term(n: Node3D, target: Node3D) -> int:
	var fight := float(main.dialogue.ai_setting(main.dialogue.make_actor(n), "fight")) if main.dialogue != null else 30.0
	var disp := 50.0
	var a: Dictionary = main.dialogue.make_actor(n) if main.dialogue != null else {}
	if not a.is_empty() and a.npc:
		disp = float(int(main.dialogue.derived_disposition(a)))
	return int(fight) + int(combat_ai.fight_distance_bias(n, target) + (50.0 - disp) * float(_gmst("fFightDispMult", 0.2)))

## isAggressive: NPC wobec wilkołaka (albo gracza znanego jako wilkołak – PCKnownWerewolf) + iWerewolfFightMod.
func werewolf_fight_mod(n: Node3D, target: Node3D) -> int:
	if String(n.get_meta("mw_actor", "")) != "npc" or String(target.get_meta("mw_actor", "npc" if target == main.player else "")) != "npc":
		return 0
	var ww := false
	if target == main.player:
		ww = bool(main.player_stats().get("werewolf", false)) or (main.scripts != null and main.scripts.get_global("pcknownwerewolf") != 0.0)
	else:
		ww = bool(main.state.actors.get(String(target.get_meta("mw_sid", "")), {}).get("werewolf", false))
	return int(_gmst("iWerewolfFightMod", 100)) if ww else 0

## prepareNextAction – patrz mw_ai_combat.gd.
func _choose_action(n: Node3D, target: Node3D) -> Dictionary:
	return combat_ai.choose(n, target)

func _target_of(p: Dictionary) -> Node3D:
	var tid := String(p.get("target", "player"))
	if tid == "player":
		return main.player
	for x in actor_nodes():
		if String(x.get_meta("mw_sid", "")) == tid:
			return x
	return null

## AiBreathe::execute: bieg w przód z pochyleniem w górę, dopóki powietrza jest mniej niż połowa.
func _breathe(n: CharacterBody3D, r: Dictionary, dt: float) -> bool:
	var h: Dictionary = _actor(n)
	var hold := float(_gmst("fHoldBreathTime", 20.0))
	if float(h.get("drown_time", hold)) >= hold / 2.0:
		return true
	var sp := speeds(n)
	n.walk_speed = sp.x / UNITS
	n.run_speed = sp.y / UNITS
	n.want_run = true
	n.move_input = Vector2(0.0, -1.0)
	r.moving = true
	if "ai_pitch" in n:
		n.ai_pitch = move_toward(float(n.ai_pitch), PI / 2.0, turn_step(n, PI / 2.0 - float(n.ai_pitch), dt))      # smoothTurn(−π/2, X): w górę
	return false

## Actors::updateDrowning: AiBreathe (priorytet 2) nakładany raz, gdy zostało mniej niż pół zapasu powietrza.
func stack_breathe(n: Node) -> void:
	var pk: Array = ai_state(n).packages
	if pk.is_empty() or String(pk[0].get("type", "")) != "breathe":
		stack(n, {"type": "breathe", "priority": 2}, false)

## AiCast::execute (Cast/ExplodeSpell ze skryptu): obrót do celu (Z i X, 3°; cel = sam rzucający – bez obrotu),
## czekanie na koniec innego czaru, castSpell(scripted): przygotowanie czaru i animacja spellcast, rzut na kluczu
## „<zasięg> release” (main._npc_cast – zawsze udany, bez magii); koniec pakietu po animacji. Bez animacji – od razu.
func _cast(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float) -> bool:
	var tid := String(p.get("target", ""))
	var target: Node3D = n if tid.is_empty() or tid == String(n.get_meta("mw_sid", "")) else _target_of(p)
	if target == null or not is_instance_valid(target):
		return true
	_stop(n)
	var spell := String(p.get("spell", "")).to_lower()
	var sp: Dictionary = main.builder.actors.record("spell", spell)
	if sp.is_empty():
		return true
	if target != n:
		var tp := mw_pos(target)
		_pitch_to(n, tp + Vector3(0, 0, float(target.get("capsule_height") if target.get("capsule_height") != null else 1.8) * UNITS * 0.5), dt)
		if not _turn_to(n, tp, dt, deg_to_rad(3.0)):
			return false
	var swa = main.npc_weapon_anim(n, -2) if main.has_method("npc_weapon_anim") else null
	if swa == null:
		if main.has_method("creature_attack") and main.creature_attack(n, target, true) == 2:
			return false                                     # poprzedni atak albo czar w toku
		main.scripted_cast(n, target, spell)
		return true
	if not bool(p.get("casting", false)):
		if swa.state == swa.CASTING:
			return false                                     # isCastingSpell – inny czar w toku
		if swa.state != swa.EQUIPPED or swa.weapon_type != -2:
			return false                                     # przygotowanie czaru (ActionSpell::prepare)
		var effs: Array = sp.get("effects", [])
		var rng0 := int((effs[0] as Dictionary).get("range", 0)) if not effs.is_empty() else 0
		n.set_meta("mw_cast_action", {"spell": spell, "ranged": rng0 == 2, "target": target, "scripted": true})
		if not swa.cast(rng0, true):
			n.remove_meta("mw_cast_action")
			main.scripted_cast(n, target, spell)
			return true
		if main.get("spell_vfx") != null:
			main.spell_vfx.play_casting(n, effs, true)       # mCastingScriptedSpell – bez startSpellCast
		p["casting"] = true
		return false
	return swa.state != swa.CASTING

func _combat(n: CharacterBody3D, r: Dictionary, p: Dictionary, dt: float, react: bool) -> bool:
	return combat_ai.execute(n, r, p, dt, react)

func _actor(n: Node) -> Dictionary:
	return main.combat._actor_state({"sid": String(n.get_meta("mw_sid", ""))})

## AiCombat chooseBestAttack: rodzaj ataku bronią białą losowany z wagą średnich obrażeń (cięcie, pchnięcie,
## rąbanie – im większe obrażenia, tym częściej); bez broni – losowo. → 0 rąbanie, 1 cięcie, 2 pchnięcie.
func choose_best_attack(w: Dictionary) -> int:
	if w.is_empty():
		return rng.randi() % 3
	var avg := func(k: String) -> int:
		var a: Array = w.rec.get(k, [0, 0])
		return int((int(a[0]) + int(a[1])) / 2) if a.size() >= 2 else 0
	var slash: int = avg.call("slash")
	var chop: int = avg.call("chop")
	var thrust: int = avg.call("thrust")
	var roll := rng.randf() * float(slash + chop + thrust)
	if roll <= slash:
		return 1
	if roll <= slash + thrust:
		return 2
	return 0



## CreatureStats::get/setDrawState aktora (0 Nothing, 1 Weapon, 2 Spell) – types.Actor.getStance, scripts/omw/music/
## actor.lua; warstwa animacji broni (MWWeaponAnim) ma pierwszeństwo, gdy aktor ją ma.
func set_draw_state(n: Node, v: int) -> void:
	var sid := String(n.get_meta("mw_sid", ""))
	if sid.is_empty():
		return
	main.combat._actor_state({"sid": sid})["draw_state"] = v
	n.remove_meta("mw_stance_lua")            # postawę ustawia teraz AI (pakiet), nie Actor.setStance

## Actor.setStance z Lua (CreatureStats::setDrawState): postawa trwa, dopóki nie zmieni jej skrypt albo pakiet AI;
## CharacterController dobywa broń/czar według niej co klatkę (_lua_stance_weapon).
func set_draw_state_lua(n: Node, v: int) -> void:
	set_draw_state(n, v)
	if v != 0:
		n.set_meta("mw_stance_lua", v)

func _lua_stance_weapon(n: Node) -> void:
	if not n.has_meta("mw_stance_lua") or not main.has_method("npc_weapon_anim"):
		return
	if Engine.get_process_frames() == int(n.get_meta("mw_want_frame", -1)):
		return                               # AI zgłosiło broń w tej klatce
	var v := int(n.get_meta("mw_stance_lua"))
	if v == 2:
		main.npc_weapon_anim(n, -2)
	else:
		var w: Dictionary = main.combat.weapon(main.combat.fighter_of(n))
		main.npc_weapon_anim(n, int(w.rec.get("weapon_type", -3)) if not w.is_empty() else -3)

## CreatureStats::getSpells().getSelectedSpell() NPC/stworzenia: czar wybrany przez AiCombat (ActionSpell::prepare)
## albo przedmiot z zaklęciem (ActionEnchantedItem) – pusty poza walką czarami.
func selected_spell(n: Node) -> String:
	var sid := String(n.get_meta("mw_sid", ""))
	if sid.is_empty() or not rt.has(sid):
		return ""
	var act = rt[sid].get("action")
	if act is Dictionary and String((act as Dictionary).get("kind", "")) in ["spell", "enchant"]:
		return String((act as Dictionary).get("spell", (act as Dictionary).get("item", "")))
	return ""

func draw_state(n: Node) -> int:
	var sid := String(n.get_meta("mw_sid", ""))
	return int(main.combat._actor_state({"sid": sid}).get("draw_state", 0)) if not sid.is_empty() else 0

## Podział mechanik (main.lua_owns/mechanic_ran) – testy z uproszczonym „main” bez tych metod: GDScript.
func _main_lua_owns(m: String) -> bool:
	return main != null and main.has_method("lua_owns") and main.lua_owns(m)

func _main_ran(m: String, side: String) -> void:
	if main != null and main.has_method("mechanic_ran"):
		main.mechanic_ran(m, side)
