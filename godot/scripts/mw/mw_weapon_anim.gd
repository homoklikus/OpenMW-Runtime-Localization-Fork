extends RefCounted
## Animacje broni aktora jak CharacterController::updateWeaponState (character.cpp, OpenMW 0.51) na warstwach
## MWAnimLayers: dobycie (equip start → equip stop, „equip attach”), schowanie (unequip start → unequip stop,
## „unequip detach”), atak: zamach „<typ> start” → „<typ> max attack” (trzymanie), puszczenie – prepareHit (siła =
## calculateWindUp), odcinek „<typ> max attack” → „<typ> hit” / „shoot follow stop” z pominięciem części wg siły,
## klucz trafienia (handleTextKey: „chop/slash/thrust hit”, „hit”) → trafienie, potem „<siła> follow start → stop”
## (small < 0,33 ≤ medium < 0,66 ≤ large; strzał – bez przerwy do „shoot follow stop”, 0.52). Priorytet broni: Priority_Weapon w tułowiu
## i rękach, Priority_WeaponLowerBody w dolnej części (dwunożni). Grupy i krótkie nazwy z weapontype.cpp,
## brakujące grupy – zastępcze getWeaponAnimation (dwuręczne białe → weapontwohand, inne → weapononehand).

const Layers := preload("res://scripts/mw/mw_anim_layers.gd")

enum { NONE, EQUIPPING, EQUIPPED, WINDUP, RELEASE, ATTACK_END, UNEQUIPPING, CASTING }

const W_NONE := -1
const W_SPELL := -2
const W_HAND_TO_HAND := -3
## ESM::Weapon::Type → [krótka grupa, długa grupa, klasa (0 biała, 1 dystansowa, 2 rzucana), dwuręczna]
const TYPES := {
	-3: ["hh", "handtohand", 0, false], -2: ["spell", "spellcast", 0, true],
	0: ["1s", "shortbladeonehand", 0, false], 1: ["1h", "weapononehand", 0, false],
	2: ["2c", "weapontwohand", 0, true], 3: ["1b", "bluntonehand", 0, false], 4: ["2b", "blunttwohand", 0, true],
	5: ["2w", "weapontwowide", 0, true], 6: ["2w", "weapontwowide", 0, true], 7: ["1b", "bluntonehand", 0, false],
	8: ["2b", "blunttwohand", 0, true], 9: ["bow", "bowandarrow", 1, true], 10: ["crossbow", "crossbow", 1, true],
	11: ["1t", "throwweapon", 2, false],
}

var la                                   # MWAnimLayers
var state := NONE
var weapon_type := W_NONE
var group := ""
var attack_type := ""
var strength := -1.0
var ready_to_hit := false
var weapons_shown := false               # showWeapons (model broni w dłoni)
var priority := [Layers.PRIORITY_WEAPON_LOWER_BODY, Layers.PRIORITY_WEAPON, Layers.PRIORITY_WEAPON, Layers.PRIORITY_WEAPON]
## Wywołania zwrotne (puste – pomijane): show_weapons(bool), prepare_hit(siła), hit(siła, typ 0/1/2/-1),
## release(siła) – strzał, choose_attack() → "chop"/"slash"/"thrust".
var on_show_weapons: Callable
var on_prepare_hit: Callable
var on_hit: Callable
var on_release: Callable
var on_arrow: Callable                   # (bool) – attachArrow / detachArrow: amunicja na cięciwie (łuk, kusza)
var on_cast: Callable                    # () – klucz „<self|touch|target> release” grupy spellcast (World::castSpell)
var on_show_carried_left: Callable       # (bool) – showCarriedLeft: tarcza/pochodnia w lewej ręce
var _carried_init := false
var can_cast := false
var choose_attack: Callable

var biped := true

func _init(layers, bipedal := true) -> void:
	la = layers
	biped = bipedal
	if not bipedal:
		priority = Layers.priority_all(Layers.PRIORITY_DEFAULT)
	la.text_key_listener = _text_key

## Nowy szkielet postaci (przebudowa po zmianie wyglądu/ekwipunku): warstwy nowego AnimationPlayera, stan
## broni zostaje. NpcAnimation::updateParts wymienia tylko części modelu – animacja broni w toku trwa dalej
## (np. „shoot follow” po rzucie ostatnim nożem, zanim broń zostanie zdjęta), więc jej stan przechodzi do
## nowych warstw; gdy się nie da (inny szkielet bez grupy) – broń w gotowości, schowana – bez zmian.
func rebind(layers) -> void:
	var old = la
	la = layers
	la.text_key_listener = _text_key
	if old != null and old != layers and not group.is_empty() and state != NONE and state != EQUIPPED \
			and la.has_method("adopt") and la.adopt(old, group):
		_carried_init = false
		_show(weapons_shown)                                   # widoczność broni na nowym modelu jak przed przebudową
		return
	if state == UNEQUIPPING:
		state = NONE
		weapon_type = W_NONE
	elif state != NONE:
		state = EQUIPPED
	ready_to_hit = false
	can_cast = false
	_carried_init = false                                      # nowy model: lewa ręka wg bieżącej broni

static func is_real_weapon(t: int) -> bool:
	return t >= 0

static func weapon_class(t: int) -> int:
	return int(TYPES[t][2]) if TYPES.has(t) else 0

## getWeaponAnimation: długa grupa albo zastępcza (prawdziwa broń bez własnej grupy).
func long_group(t: int) -> String:
	if not TYPES.has(t):
		return ""
	var g: String = TYPES[t][1]
	if is_real_weapon(t) and not la.ap.has_animation(g):
		g = "weapontwohand" if bool(TYPES[t][3]) and weapon_class(t) == 0 else "weapononehand"
	return g

static func short_group(t: int) -> String:
	return String(TYPES[t][0]) if TYPES.has(t) else ""

## fallbackShortWeaponGroup: grupa ruchu/bezczynności z krótką nazwą broni (walkforward1h, idlehh …).
static func movement_group(ap: AnimationPlayer, base: String, t: int) -> String:
	var sg := short_group(t)
	if sg.is_empty() or t == W_SPELL and not ap.has_animation(base + sg):
		return base
	if ap.has_animation(base + sg):
		return base + sg
	if is_real_weapon(t):
		var fb := base + ("2c" if bool(TYPES[t][3]) and weapon_class(t) == 0 else "1h")
		if ap.has_animation(fb):
			return fb
	return base

## Łuk albo kusza (WeaponType::Ranged z amunicją) – strzała/bełt na broni.
static func is_ranged_launcher(t: int) -> bool:
	return t == 9 or t == 10

## Czy szkielet ma grupę broni z kluczami (dane po konwerterze kf2anim-0.2.0).
func supported(t: int) -> bool:
	if la == null or not is_instance_valid(la.ap):
		return false
	var g := long_group(t)
	return not g.is_empty() and la.ap.has_animation(g) and (t == W_SPELL or la.key_time(g, "equip start") >= 0.0)

var play_hook: Callable                   # (grupa, priorytet, maska, autodisable, prędkość, start, stop, punkt, pętle) → bool – main.char_play

func _play(start: String, stop: String, speed := 1.0, start_point := 0.0) -> bool:
	if play_hook.is_valid():               # CharacterController::playBlendedAnimation (Lua: _onPlayAnimation)
		return bool(play_hook.call(group, priority, Layers.MASK_ALL, false, speed, start, stop, start_point, 0))
	return la.play(group, priority, Layers.MASK_ALL, false, speed, start, stop, start_point, 0)

## WeaponAnimation::WeaponAnimationTime::getValue – czas kontrolerów modelu broni (np. cięciwa i „ArrowBone” łuku):
## broń dystansowa (useRelativeDuration) – czas od początku grupy broni, pozostałe – czas bezwzględny w pliku
## animacji (początek klipu grupy + czas w klipie); brak grupy lub stanu – 0.
func controller_time() -> float:
	if group.is_empty() or la == null:
		return 0.0
	var cur: float = la.current_time(group)
	if cur < 0.0:
		return 0.0
	if weapon_class(weapon_type) == 1:
		return cur
	var a: Animation = la.ap.get_animation(group) if la.ap != null and la.ap.has_animation(group) else null
	return cur + (float(a.get_meta("mw_clip_start", 0.0)) if a != null else 0.0)

## updateCarriedLeftVisible: lewa ręka (tarcza, pochodnia) widoczna, gdy typ broni nie ma flagi dwuręcznej.
static func carried_left_visible(t: int) -> bool:
	return not bool((TYPES.get(t, ["", "", 0, false]) as Array)[3])

func _carried_left(t: int) -> void:
	if on_show_carried_left.is_valid():
		on_show_carried_left.call(carried_left_visible(t))

## Jedna klatka updateWeaponState (przed MWAnimLayers.update): want – żądany typ broni (W_NONE – schowana),
## attacking – przycisk ataku / decyzja AI, speed – szybkość broni.
func update(want: int, attacking: bool, speed := 1.0) -> void:
	if not _carried_init:
		_carried_init = true                                   # CharacterController(): showCarriedLeft(updateCarriedLeftVisible)
		_carried_left(weapon_type)
	var still := is_real_weapon(weapon_type) and is_real_weapon(want)
	if still and want != weapon_type and state > EQUIPPED:
		la.disable(group)                                     # zmiana broni w trakcie ataku
		state = EQUIPPED
		_show(true)
	if want != weapon_type and state <= WINDUP and state != UNEQUIPPING and not still and weapon_type != W_NONE:
		la.disable(group)
		state = UNEQUIPPING
		if biped or weapon_type != W_SPELL:                    # stworzenia niedwunożne: postawa czaru bez dobywania i chowania
			_play("unequip start", "unequip stop")
		if on_arrow.is_valid():
			on_arrow.call(false)                           # detachArrow przy chowaniu broni
		if la.key_time(group, "unequip detach") < 0.0:
			_show(false)
	var info: Dictionary = la.get_info(group) if not group.is_empty() else {}
	var playing: bool = not info.is_empty() and la.is_playing(group)
	var complete := float(info.get("complete", 1.0))
	if not playing or complete >= 1.0:
		if want != weapon_type and state <= EQUIPPED:
			_carried_left(want)                                # useShieldAnimations = false
			if still:
				weapon_type = want
				group = long_group(want)
			else:
				if not group.is_empty():
					la.disable(group)
				weapon_type = want
				group = long_group(want)
				if want != W_NONE:
					_show(false)
					state = EQUIPPING
					if biped or want != W_SPELL:
						_play("equip start", "equip stop")
					if want != W_SPELL and la.key_time(group, "equip attach") < 0.0:
						_show(true)
				else:
					state = NONE
	# początek ataku
	if attacking and state == EQUIPPED and weapon_type != W_NONE and weapon_type != W_SPELL:
		var wc := weapon_class(weapon_type)
		attack_type = "shoot" if wc != 0 else (String(choose_attack.call()) if choose_attack.is_valid() else "chop")
		state = WINDUP
		ready_to_hit = false
		strength = -1.0
		la.disable(group)
		_play(attack_type + " start", attack_type + " max attack", speed)
	if state == WINDUP and not attacking:
		state = RELEASE
		_prepare_hit()
	if state == RELEASE:
		var cur: float = la.current_time(group)
		var tmin: float = la.key_time(group, attack_type + " min attack")
		var tmax: float = la.key_time(group, attack_type + " max attack")
		# 0.52: strzał i jego zakończenie („follow stop”) to jeden ciągły odcinek; broń biała – do „hit”, potem „<siła> follow”
		var shoot := attack_type == "shoot"
		var stop_key := attack_type + (" follow stop" if shoot else " hit")
		if tmin <= cur and cur <= tmax:
			var sp := 0.0
			if tmin != -1.0 and tmin < tmax:
				sp = 1.0 - strength
				var tminhit: float = la.key_time(group, attack_type + " min hit")
				var tstop: float = la.key_time(group, stop_key)
				if tmax <= tminhit and tminhit < tstop:
					sp *= (tminhit - tmax) / (tstop - tmax)
			la.disable(group)
			_play(attack_type + " max attack", stop_key, speed, sp)
			if shoot:
				state = ATTACK_END
		info = la.get_info(group)
		playing = not info.is_empty() and la.is_playing(group)
		complete = float(info.get("complete", 1.0))
		if not shoot and (not playing or (cur >= tmax and complete >= 1.0)):
			var size := "small " if strength < 0.33 else ("medium " if strength < 0.66 else "large ")
			ready_to_hit = false
			la.disable(group)
			_play(attack_type + " " + size + "follow start", attack_type + " " + size + "follow stop", speed)
			state = ATTACK_END
			info = la.get_info(group)
			playing = not info.is_empty() and la.is_playing(group)
			complete = float(info.get("complete", 1.0))
	if not playing and not group.is_empty():
		info = la.get_info(group)
		playing = not info.is_empty() and la.is_playing(group)
		complete = float(info.get("complete", 1.0))
	if not playing or complete >= 1.0:
		if state == EQUIPPING or state == ATTACK_END or state == CASTING:
			# kusza: bełt nakładany po dobyciu i po ataku (updateWeaponState – attachArrow przy amunicji)
			if weapon_type == 10 and on_arrow.is_valid():
				on_arrow.call(true)
			la.disable(group)
			# „Skip Thrown->H2H idle transition” (np. po ostatnim nożu): koniec ataku bronią rzucaną, a docelowo
			# walka wręcz – od razu walka wręcz, bez animacji chowania noża i dobywania pięści
			if state == ATTACK_END and weapon_class(weapon_type) == 2 and want == W_HAND_TO_HAND:
				weapon_type = want
				group = long_group(want)
				_show(false)
			state = EQUIPPED
		elif state == UNEQUIPPING:
			la.disable(group)
			state = NONE
			weapon_type = W_NONE

## Rzucanie czaru (updateWeaponState, Weapon::Spell): przy gotowości – grupa spellcast „<zasięg> start” →
## „<zasięg> stop” wg zasięgu pierwszego efektu (0 na siebie, 1 dotyk, 2 cel); czar na kluczu „<zasięg> release”,
## gdy startSpellCast się powiódł (can). Zwraca, czy animacja ruszyła.
func cast(range_type: int, can: bool) -> bool:
	if state != EQUIPPED or weapon_type != W_SPELL:
		return false
	attack_type = ["self", "touch", "target"][clampi(range_type, 0, 2)]
	la.disable(group)
	if not _play(attack_type + " start", attack_type + " stop"):
		return false
	can_cast = can
	state = CASTING
	return true

## refreshHitRecoilAnims (powalenie, nokaut): animacja broni przerwana, dobyta broń w gotowości i widoczna (0.52 – także
## przerwane dobywanie i chowanie).
func cancel() -> void:
	if not group.is_empty():
		la.disable(group)
	if state != NONE:
		state = EQUIPPED
		if weapon_type != W_NONE:
			_show(true)
	ready_to_hit = false
	can_cast = false

## prepareHit: siła z zamachu (calculateWindUp), bez odcinka – min(1, 0,1 + los).
func _prepare_hit() -> void:
	if ready_to_hit:
		return
	strength = _wind_up()
	if strength < 0.0:
		strength = minf(1.0, 0.1 + randf())
	ready_to_hit = true
	if on_prepare_hit.is_valid():
		on_prepare_hit.call(strength)

func _wind_up() -> float:
	var tmin: float = la.key_time(group, attack_type + " min attack")
	var tmax: float = la.key_time(group, attack_type + " max attack")
	if tmin == -1.0 or tmin >= tmax:
		return -1.0
	return clampf((la.current_time(group) - tmin) / (tmax - tmin), 0.0, 1.0)

## Siła bieżącego zamachu (pasek HUD, ATTACK_WINDUP): 0, gdy brak zamachu.
func wind_up_strength() -> float:
	return maxf(_wind_up(), 0.0) if state == WINDUP else 0.0

func _show(on: bool) -> void:
	if on and weapon_type == W_SPELL:
		on = false                                    # showWeapons przy czarze – bez broni w dłoni
	weapons_shown = on
	if on_show_weapons.is_valid():
		on_show_weapons.call(on)

## CharacterController::handleTextKey (część broni).
func _text_key(g: String, key: String, _t: float) -> void:
	if g != group:
		return
	match key:
		"equip attach":
			if state == EQUIPPING:
				_show(true)
		"unequip detach":
			if state == UNEQUIPPING:
				_show(false)
		"chop hit", "slash hit", "thrust hit", "hit":
			var at: int = {"chop hit": 0, "slash hit": 1, "thrust hit": 2}.get(key, -1)
			if ready_to_hit:
				ready_to_hit = false
				if on_hit.is_valid():
					on_hit.call(strength, at)
		"shoot attach", "shoot follow attach":
			# CharacterController::handleTextKey: attachArrow (broń rzucana – tylko pokazanie broni)
			if is_ranged_launcher(weapon_type) and on_arrow.is_valid():
				on_arrow.call(true)
		"shoot release":
			if not ready_to_hit:
				return                                         # jak przy ciosie: jeden strzał na atak
			ready_to_hit = false
			if on_release.is_valid():
				on_release.call(strength)
			if is_ranged_launcher(weapon_type) and on_arrow.is_valid():
				on_arrow.call(false)                       # releaseArrow: wystrzelona strzała odłączona
		_:
			if g == "spellcast" and state == CASTING and key == attack_type + " release":
				if can_cast and on_cast.is_valid():
					on_cast.call()
				can_cast = false
