extends RefCounted
## Warstwy animacji aktora jak MWRender::Animation (animation.cpp): stany grup z priorytetem na każdą z czterech
## grup kości (detectBlendMask: dolna część / korzeń, tułów od „Bip01 Spine1”, lewa ręka od „Bip01 L Clavicle”,
## prawa od „Bip01 R Clavicle”), maską (blendMask), czasem, odcinkiem start → stop z kluczy tekstowych grupy,
## pętlami „loop start” → „loop stop” (Animation::play, runAnimation, handleTextKey) i autowyłączaniem.
## W każdej grupie kości wygrywa stan o najwyższym priorytecie (resetActiveGroups).
##
## Podstawą jest AnimationPlayer aktora (ruch, bezczynność, śmierć – dotychczasowe wywołania play()) z priorytetem
## `base_priority` – na grupę kości, wg grupy podstawy (base_priority_for: bezczynność Priority_Default jak
## getIdlePriority, ruch Priority_Movement, skok Priority_Jump). Gdy żaden stan warstw nie wygrywa z podstawą, AnimationPlayer
## działa jak dotąd; gdy wygrywa w którejś grupie kości, AnimationTree (gałąź na grupę kości: animacja + TimeSeek,
## łączone Blend2 z filtrem ścieżek kości) składa pozę, a AnimationPlayer jest przesuwany ręcznie przed drzewem.

enum { LOWER, TORSO, LEFT_ARM, RIGHT_ARM }
const NUM_MASKS := 4
const MASK_ALL := 15
const ROOTS := ["", "Bip01 Spine1", "Bip01 L Clavicle", "Bip01 R Clavicle"]

## MWMechanics::Priority (character.hpp)
enum {
	PRIORITY_DEFAULT, PRIORITY_WEAPON_LOWER_BODY, PRIORITY_SNEAK_IDLE_LOWER_BODY, PRIORITY_SWIM_IDLE, PRIORITY_JUMP,
	PRIORITY_MOVEMENT, PRIORITY_HIT, PRIORITY_WEAPON, PRIORITY_BLOCK, PRIORITY_KNOCKDOWN, PRIORITY_TORCH,
	PRIORITY_STORM, PRIORITY_DEATH, PRIORITY_SCRIPTED,
}

var ap: AnimationPlayer
var skeleton: Skeleton3D
var tree: AnimationTree
var base_priority := [PRIORITY_MOVEMENT, PRIORITY_MOVEMENT, PRIORITY_MOVEMENT, PRIORITY_MOVEMENT]
var states := {}                 # grupa → stan (jak AnimState)
var bone_mask := {}              # nazwa kości → grupa kości (detectBlendMask)
var text_key_listener: Callable  # (grupa, klucz, czas) – jak TextKeyListener::handleTextKey
var active := ["", "", "", ""]   # aktywny stan w grupie kości („” – podstawa AnimationPlayera)
var _tree_on := false
var _sig := ["", "", "", ""]     # „grupa:klucz startu” aktywnego stanu w grupie kości (AnimBlendStateData)
var _blend: AnimBlend = null
var play_scripted_only := false  # Animation::mPlayScriptedOnly (kolejka animacji ze skryptu)
var special_idle := false        # CharState_SpecialIdle: bezczynność podstawy wyłączona (clearStateAnimation(mCurrentIdle))
var skip_frame := false          # MechanicsManager::skipAnimation (SkipAnim / skipAnimationThisFrame)
var lua_sid := ""                # aktor ze skryptami Lua – klucze tekstowe i koniec animacji → LuaManager
var lua_host = null

## [Game] smooth animation transitions (OpenMW; domyślnie wyłączone): płynne przejścia między animacjami wg reguł
## animations/animation-config.yaml (AnimBlendController). Ustawienie portu „smooth_animation_transitions”.
static var smooth_transitions := false
const AnimLayersScript := preload("res://scripts/mw/mw_anim_layers.gd")

## Domyślne reguły OpenMW 0.51 (files/data/animations/animation-config.yaml): od, do („grupa[:klucz]”, * na
## początku lub końcu), wygładzanie, czas (s). Szukane od końca (AnimBlendRules::findBlendingRule).
const BLEND_RULES := [
	["*", "*", "sineOut", 0.25],
	["*", "idlesneak*", "springOutWeak", 0.4],
	["*", "sneakforward*", "springOutWeak", 0.4],
	["*", "*:shoot*", "sineOut", 0.1],
	["*", "*:chop*", "sineOut", 0.1],
	["*", "*:thrust*", "sineOut", 0.1],
	["*", "*:slash*", "sineOut", 0.1],
	["*:*start", "*:*attack", "sineOut", 0.05],
	["*", "*:*follow start", "linear", 0.0],
	["jump:start", "*", "sineOut", 0.1],
	["*", "inventory*", "linear", 0.0],
	["inventory*", "*", "linear", 0.0],
	["", "*", "linear", 0.0],
]

func _init(player: AnimationPlayer, sk: Skeleton3D) -> void:
	ap = player
	skeleton = sk
	if sk != null:
		for i in sk.get_bone_count():
			bone_mask[sk.get_bone_name(i)] = _detect_mask(i)
	if player != null and player.has_meta("mw_base_priority"):
		base_priority = (player.get_meta("mw_base_priority") as Array).duplicate()
	if smooth_transitions and sk != null:
		_ensure_blend()                      # poza poprzedniej klatki zapamiętywana od początku (przejścia podstawy)

func _ensure_blend() -> void:
	if _blend != null and is_instance_valid(_blend):
		return
	_blend = AnimBlend.new()
	_blend.name = "MWAnimBlend"
	_blend.layers = self
	skeleton.add_child(_blend)
	skeleton.move_child(_blend, 0)          # przed obrotem szyi 1. osoby (RotateController po animacji)

## Przejście podstawy (AnimationPlayer: ruch, bezczynność) wg reguły animation-config.yaml – ta sama krzywa
## (AnimBlendController: wygładzenie od pozy z chwili zmiany, obrót sferycznie, przesunięcie liniowo) w grupach
## kości, w których podstawa jest aktywna. → czy przejście rozpoczęto (jest poza poprzedniej klatki).
func blend_base(easing: String, dur: float) -> bool:
	if skeleton == null or dur <= 0.0:
		return false
	_ensure_blend()
	var started := false
	for m in NUM_MASKS:
		if active[m] == "" and _blend.start(m, easing, dur):
			started = true
	return started

## Priorytet podstawy (AnimationPlayer) wg grupy: refreshIdleAnims – getIdlePriority (bezczynność Priority_Default,
## idlesneak: dół Priority_SneakIdleLowerBody, idleswim: Priority_SwimIdle), refreshMovementAnims – Priority_Movement,
## skok – Priority_Jump. Wcześniej podstawa zawsze z Priority_Movement: stan z dołem WeaponLowerBody (blok „shield”,
## trafienie) nie ruszał nóg i korzenia stojącej postaci – w pierwszej osobie kamera (węzeł „Camera”) przy bloku
## opadała o ~1 j. zamiast ~17 j. jak w OpenMW (rekord fpcmp 2026-12-18 06:51).
static func base_priority_for(group: String) -> Array:
	var g := group.to_lower()
	if g.begins_with("idleswim"):
		return priority_all(PRIORITY_SWIM_IDLE)
	if g.begins_with("idlesneak"):
		return [PRIORITY_SNEAK_IDLE_LOWER_BODY, PRIORITY_DEFAULT, PRIORITY_DEFAULT, PRIORITY_DEFAULT]
	if g.begins_with("idle"):
		return priority_all(PRIORITY_DEFAULT)
	if g.begins_with("jump"):
		return priority_all(PRIORITY_JUMP)
	return priority_all(PRIORITY_MOVEMENT)

## Podstawa grała nową grupę: priorytet zapamiętany w AnimationPlayerze (warstwy tworzone później go przejmują).
static func set_base_group(player: AnimationPlayer, group: String) -> void:
	if player == null:
		return
	var p := base_priority_for(group)
	player.set_meta("mw_base_priority", p)
	if player.has_meta("mw_layers"):
		var la = player.get_meta("mw_layers")
		if la.base_priority != p:
			la.base_priority = p.duplicate()
			la._reset_active()

## detectBlendMask: pierwszy przodek (z kością włącznie) będący korzeniem grupy; inaczej dolna część.
func _detect_mask(bone: int) -> int:
	var b := bone
	while b >= 0:
		var nm := skeleton.get_bone_name(b)
		for i in range(1, NUM_MASKS):
			if nm == ROOTS[i]:
				return i
		b = skeleton.get_bone_parent(b)
	return LOWER

static func priority_all(p: int) -> Array:
	return [p, p, p, p]

## Animation::play. priority: int (wszystkie grupy) albo tablica 4 wartości; blend_mask – bity grup kości.
## CharacterController::updateIdleStormState: przy burzy (WeatherManager::isInStorm) aktor zwrócony twarzą do wiatru
## (kierunek burzy · kierunek postaci < −0,5) zasłania się – „idlestorm” na tułowiu i prawej ręce (Priority_Storm,
## pętla bez końca); poza tym pętla wyłączona (animacja kończy się sama). Zajęta górna część ciała albo woda – stop.
## forward_mw – kierunek postaci (+Y węzła) w układzie MW.
static func update_idle_storm(layers, ap: AnimationPlayer, forward_mw: Vector3, inwater: bool, upper_busy: bool,
		in_storm: bool, storm_dir_mw: Vector3) -> void:
	if layers == null or not is_instance_valid(ap) or not ap.has_animation("idlestorm"):
		return
	var playing: bool = layers.is_playing("idlestorm")
	if upper_busy or inwater:
		if playing:
			layers.disable("idlestorm")
		return
	if in_storm and storm_dir_mw.normalized().dot(forward_mw.normalized()) < -0.5:
		if not playing:
			layers.play("idlestorm", PRIORITY_STORM, (1 << TORSO) | (1 << RIGHT_ARM), true, 1.0, "start", "stop", 0.0,
				0x7fffffff, true)
		else:
			layers.set_looping_enabled("idlestorm", true)
		return
	if playing:
		layers.set_looping_enabled("idlestorm", false)

func play(group: String, priority, blend_mask := MASK_ALL, autodisable := true, speed := 1.0,
		start_key := "start", stop_key := "stop", start_point := 0.0, loops := 0, loop_fallback := false) -> bool:
	group = group.to_lower()
	var prio: Array = priority if priority is Array else priority_all(int(priority))
	if play_scripted_only and int(prio[0]) != PRIORITY_SCRIPTED:
		return false                                       # Animation::play: tylko animacje skryptowe
	if states.has(group):
		states[group].priority = prio
	for g in states.keys():
		if g != group and states[g].priority == prio:
			states.erase(g)                                 # ten sam priorytet – poprzedni stan kończy się
	if states.has(group):
		_reset_active()
		return true
	if not is_instance_valid(ap) or not ap.has_animation(group):
		return false
	var keys: Array = ap.get_animation(group).get_meta("mw_text_keys", [])
	var st := _reset_state(group, keys, start_key, stop_key, start_point, loop_fallback)
	if st.is_empty():
		return false
	st.speed = speed
	st.start_key = start_key.to_lower()
	st.loops = loops
	st.priority = prio
	st.mask = blend_mask
	st.autodisable = autodisable
	st.playing = st.time < st.stop
	states[group] = st
	_register()
	if st.playing:
		for k in keys:
			if float(k[0]) >= st.time - 1e-5 and float(k[0]) <= st.time + 1e-5:
				_text_key(st, group, k)
	if st.time >= st.loop_stop and st.loops > 0:
		st.loops -= 1
		st.time = st.loop_start
		st.playing = true
	_reset_active()
	return true

## Animation::reset: odcinek start → stop z kluczy (wstecz – ostatnie wystąpienie), „loop start” bez klucza →
## „start”; pętla domyślnie od startu do nieskończoności (loopfallback – do stopu).
func _reset_state(group: String, keys: Array, start_key: String, stop_key: String, start_point: float, loop_fallback: bool) -> Dictionary:
	var length := ap.get_animation(group).length
	var t_start := -1.0
	var t_stop := -1.0
	for i in range(keys.size() - 1, -1, -1):
		if t_start < 0.0 and String(keys[i][1]) == start_key:
			t_start = float(keys[i][0])
		if t_stop < 0.0 and String(keys[i][1]).begins_with(stop_key):
			t_stop = float(keys[i][0])
	if t_start < 0.0 and start_key == "loop start":
		for i in range(keys.size() - 1, -1, -1):
			if String(keys[i][1]) == "start":
				t_start = float(keys[i][0])
				break
	if keys.is_empty():                                      # klip bez kluczy (dane syntetyczne) – cała długość
		t_start = 0.0 if start_key in ["start", "loop start"] else -1.0
		t_stop = length if stop_key == "stop" else -1.0
	if t_start < 0.0 or t_stop < 0.0 or t_start > t_stop:
		return {}
	var st := {"group": group, "start": t_start, "stop": t_stop, "loop_start": t_start,
		"loop_stop": t_stop if loop_fallback else INF, "time": t_start + (t_stop - t_start) * start_point}
	# znaczniki pętli przed punktem startu (reset: ustawiane od razu)
	for k in keys:
		var kt := float(k[0])
		if kt > st.time + 1e-5:
			break
		if String(k[1]) == "loop start":
			st.loop_start = kt
		elif String(k[1]) == "loop stop":
			st.loop_stop = kt
	return st

func _text_key(st: Dictionary, group: String, k: Array) -> void:
	var key := String(k[1])
	if key == "loop start":
		st.loop_start = float(k[0])
	elif key == "loop stop":
		st.loop_stop = float(k[0])
	if text_key_listener.is_valid():
		text_key_listener.call(group, key, float(k[0]))
	if lua_host != null and not lua_sid.is_empty():
		lua_host.runtime.animation_text_key(lua_sid, group + ": " + key)    # LuaManager::animationTextKey

## Przejęcie stanu grupy z warstw poprzedniego modelu tej samej postaci (przebudowa części – ten sam zestaw
## animacji, więc czasy kluczy zgodne); bez ponownego wywołania kluczy tekstowych. Zwraca, czy przejęto.
func adopt(other, group: String) -> bool:
	group = group.to_lower()
	var st = other.states.get(group) if other != null else null
	if st == null or not is_instance_valid(ap) or not ap.has_animation(group):
		return false
	for g in states.keys():
		if g != group and states[g].priority == st.priority:
			states.erase(g)
	states[group] = (st as Dictionary).duplicate(true)
	_register()
	_reset_active()
	return true

func disable(group: String) -> void:
	if states.erase(group.to_lower()):
		_reset_active()

## Wszystkie stany usunięte (śmierć – animacja śmierci na AnimationPlayerze).
func clear() -> void:
	states.clear()
	_reset_active()
	_compose(0.0)

func is_playing(group: String) -> bool:
	var st = states.get(group.to_lower())
	return st != null and bool(st.playing)

func has_state(group: String) -> bool:
	return states.has(group.to_lower())

## Animation::getInfo: ukończenie (0–1), pozostałe pętle.
func get_info(group: String) -> Dictionary:
	var st = states.get(group.to_lower())
	if st == null:
		return {}
	var span := float(st.stop) - float(st.start)
	return {"complete": 1.0 if span <= 0.0 else clampf((float(st.time) - float(st.start)) / span, 0.0, 1.0),
		"loops": int(st.loops), "time": float(st.time)}

## Animation::getTextKeyTime: czas klucza „grupa: klucz” (−1 – brak); getCurrentTime: czas stanu (−1 – brak).
func key_time(group: String, key: String) -> float:
	group = group.to_lower()
	if not is_instance_valid(ap) or not ap.has_animation(group):
		return -1.0
	for k in ap.get_animation(group).get_meta("mw_text_keys", []):
		if String(k[1]) == key:
			return float(k[0])
	return -1.0

## Animation::getTextKeyTime: czas klucza „grupa: klucz” w pliku KF (klipy bez metadanych – względem klipu).
func key_time_abs(group: String, key: String) -> float:
	group = group.to_lower()
	if not is_instance_valid(ap) or not ap.has_animation(group):
		return -1.0
	var a := ap.get_animation(group)
	if a.has_meta("mw_text_keys_abs"):
		for k in a.get_meta("mw_text_keys_abs"):
			if String(k[1]) == key:
				return float(k[0])
		return -1.0
	return key_time(group, key)

## Animation::getCurrentTime: czas stanu grupy w pliku KF (początek wycinka + czas w klipie).
func current_time_abs(group: String) -> float:
	var st = states.get(group.to_lower())
	if st == null:
		return -1.0
	var off := 0.0
	if is_instance_valid(ap) and ap.has_animation(group.to_lower()):
		off = float(ap.get_animation(group.to_lower()).get_meta("mw_clip_start", 0.0))
	return off + float(st.time)

## Czas klipu grupy przeliczony na czas w pliku KF (podstawa grana przez AnimationPlayer).
func clip_time_abs(group: String, t: float) -> float:
	return t + (float(ap.get_animation(group).get_meta("mw_clip_start", 0.0)) if is_instance_valid(ap) and ap.has_animation(group) else 0.0)

func current_time(group: String) -> float:
	var st = states.get(group.to_lower())
	return float(st.time) if st != null else -1.0

func get_active_group(mask: int) -> String:
	return active[mask]

## Animation::setLoopingEnabled: wyłączenie pętli – pozostałe powtórzenia 0.
func set_looping_enabled(group: String, enabled: bool) -> void:
	var st = states.get(group.to_lower())
	if st != null and not enabled:
		st.loops = 0

## resetActiveGroups: w każdej grupie kości stan o najwyższym priorytecie; podstawa (AnimationPlayer) ma
## base_priority we wszystkich grupach.
func _reset_active() -> void:
	for m in NUM_MASKS:
		var best := ""
		var best_p := int(base_priority[m])
		if special_idle and best_p == PRIORITY_DEFAULT:
			best_p = -1                     # bezczynność podstawy wyłączona – stan Priority_Default wygrywa
		for g in states:
			var st: Dictionary = states[g]
			if int(st.mask) & (1 << m) and int(st.priority[m]) > best_p:
				best = g
				best_p = int(st.priority[m])
		active[m] = best
	_check_transitions()

## AnimBlendController::setKeyframeTrack: zmiana aktywnego stanu (grupa lub klucz startu) w grupie kości –
## przejście od ostatniej pozy kości do nowej animacji wg reguły. Przejścia samej podstawy (ruch ↔ bezczynność)
## wygładza AnimationPlayer (przenikanie przy play()).
func _check_transitions() -> void:
	for m in NUM_MASKS:
		var g: String = active[m]
		var sig := ""
		if g != "":
			sig = g + ":" + String(states[g].get("start_key", "start"))
		var old: String = _sig[m]
		_sig[m] = sig
		if old == sig or not smooth_transitions or skeleton == null or (old == "" and sig == ""):
			continue
		var base_name := String(ap.current_animation) if ap != null else ""
		var from := old if old != "" else (base_name + ":start")
		var to := sig if sig != "" else (base_name + ":start")
		var rule = find_blend_rule(from, to)
		if rule == null or float(rule[3]) <= 0.0:
			continue
		_ensure_blend()
		_blend.start(m, String(rule[2]), float(rule[3]))

static func _fits(v: String, r: String) -> bool:
	return r == "*" or v == r or (r.begins_with("*") and v.ends_with(r.substr(1))) \
		or (r.ends_with("*") and v.begins_with(r.substr(0, r.length() - 1)))

## AnimBlendRules::findBlendingRule: „grupa:klucz” poprzedniego i nowego stanu → [od, do, wygładzanie, czas] lub null.
static func find_blend_rule(from: String, to: String):
	var fg := from.get_slice(":", 0).to_lower()
	var fk := from.substr(fg.length() + 1).to_lower() if from.contains(":") else ""
	var tg := to.get_slice(":", 0).to_lower()
	var tk := to.substr(tg.length() + 1).to_lower() if to.contains(":") else ""
	for i in range(BLEND_RULES.size() - 1, -1, -1):
		var r: Array = BLEND_RULES[i]
		var rf := String(r[0])
		var rt := String(r[1])
		var rfg := rf.get_slice(":", 0)
		var rfk := rf.substr(rfg.length() + 1) if rf.contains(":") else ""
		var rtg := rt.get_slice(":", 0)
		var rtk := rt.substr(rtg.length() + 1) if rt.contains(":") else ""
		var fm := _fits(fg, rfg) and (rfk == "" or _fits(fk, rfk))
		var tm := (_fits(tg, rtg) or (rtg == "$" and tg == fg)) and (rtk == "" or _fits(tk, rtk))
		if fm and tm:
			return r
	return null

const EASINGS := ["linear", "sineOut", "sineIn", "sineInOut", "cubicOut", "cubicIn", "cubicInOut", "quartOut",
	"quartIn", "quartInOut", "springOutWeak", "springOutMed", "springOutStrong", "springOutTooMuch"]

## Wygładzenia (animblendcontroller.cpp, Easings).
static func ease(name: String, x: float) -> float:
	match name:
		"linear": return x
		"sineOut": return sin(x * PI / 2.0)
		"sineIn": return 1.0 - cos(x * PI / 2.0)
		"sineInOut": return -(cos(PI * x) - 1.0) / 2.0
		"cubicOut": return 1.0 - pow(1.0 - x, 3.0)
		"cubicIn": return x * x * x
		"cubicInOut": return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0
		"quartOut": return 1.0 - pow(1.0 - x, 4.0)
		"quartIn": return pow(x, 4.0)
		"quartInOut": return 8.0 * pow(x, 4.0) if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 4.0) / 2.0
		"springOutWeak": return 1.0 - exp(-4.0 * x) * cos(1.5 * PI * x)
		"springOutMed": return 1.0 - exp(-3.0 * x) * cos(1.5 * PI * x)
		"springOutStrong": return 1.0 - exp(-2.0 * x) * cos(1.5 * PI * x)
		"springOutTooMuch": return 1.0 - exp(-1.0 * x) * cos(1.5 * PI * x)
	return sin(x * PI / 2.0)

## Przejście w grupach kości (BoneAnimBlendController/NifAnimBlendController jako modyfikator szkieletu po
## animacji): od pozy kości z chwili zmiany stanu do pozy nowej animacji, obrót sferycznie, przesunięcie liniowo,
## skala bez przejścia. Ostatnia poza zapamiętywana co klatkę (przed obrotem szyi 1. osoby).
class AnimBlend extends SkeletonModifier3D:
	var layers = null
	var last_pos := PackedVector3Array()
	var last_rot: Array[Quaternion] = []
	var blends := {}                 # grupa kości → {t, dur, ease, pos, rot}
	func start(mask: int, easing: String, dur: float) -> bool:
		# AnimBlendController::setKeyframeTrack: nieznana krzywa – ostrzeżenie i brak przejścia (czas 0)
		if not easing in AnimLayersScript.EASINGS:
			push_warning("Warning: animation blending rule contains invalid easing type: " + easing)
			return false
		var sk := get_skeleton()
		if sk == null or last_rot.size() != sk.get_bone_count():
			return false                  # brak pozy poprzedniej klatki – bez przejścia (jak „” → *)
		blends[mask] = {"t": 0.0, "dur": dur, "ease": easing, "pos": last_pos.duplicate(), "rot": last_rot.duplicate()}
		return true
	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		var n := sk.get_bone_count()
		if last_rot.size() != n:
			last_pos.resize(n)
			last_rot.resize(n)
			for i in n:
				last_pos[i] = sk.get_bone_pose_position(i)
				last_rot[i] = sk.get_bone_pose_rotation(i)
		var masks: Dictionary = layers.bone_mask if layers != null else {}
		for m in blends.keys():
			var b: Dictionary = blends[m]
			var f := minf(float(b.t) / float(b.dur), 1.0) if float(b.dur) > 0.0 else 1.0
			if f >= 1.0:
				blends.erase(m)
				continue
			var w: float = AnimLayersScript.ease(String(b.ease), f)
			var sp: PackedVector3Array = b.pos
			var sr: Array = b.rot
			for i in n:
				if int(masks.get(sk.get_bone_name(i), 0)) != int(m):
					continue
				sk.set_bone_pose_rotation(i, (sr[i] as Quaternion).slerp(sk.get_bone_pose_rotation(i), w))
				sk.set_bone_pose_position(i, sp[i].lerp(sk.get_bone_pose_position(i), w))
			b.t = float(b.t) + delta
		for i in n:
			last_pos[i] = sk.get_bone_pose_position(i)
			last_rot[i] = sk.get_bone_pose_rotation(i)

## runAnimation: czas stanów, klucze tekstowe, pętle, autowyłączanie; potem złożenie pozy.
func update(dt: float) -> void:
	if skip_frame:
		skip_frame = false                  # CharacterController::update: mSkipAnim – bez kroku animacji
		_compose(0.0)
		return
	var root_group: String = active[0]      # runAnimation: ruch daje stan aktywny w grupie kości korzenia
	var shift := Vector3.ZERO
	var erased := false
	for g in states.keys():
		var st: Dictionary = states[g]
		var keys: Array = ap.get_animation(g).get_meta("mw_text_keys", []) if ap.has_animation(g) else []
		var passed := dt * float(st.speed)
		var guard := 0
		while bool(st.playing) and guard < 64:
			guard += 1
			if not _should_loop(st):
				var target := float(st.time) + passed
				var nk := _next_key(keys, float(st.time))
				var t := minf(target, float(st.stop)) if nk < 0 or float(keys[nk][0]) > target else float(keys[nk][0])
				var prev := float(st.time)
				st.time = t
				if g == root_group:
					shift += root_shift(ap.get_animation(g), prev, t)
				st.playing = float(st.time) < float(st.stop)
				passed = target - float(st.time)
				for k in keys:
					var kt := float(k[0])
					if kt > prev + 1e-6 and kt <= float(st.time) + 1e-6:
						_text_key(st, g, k)
			if _should_loop(st):
				st.loops -= 1
				st.time = st.loop_start
				st.playing = true
				if float(st.time) >= float(st.loop_stop):
					break
			if passed <= 0.0:
				break
		if not bool(st.playing) and not bool(st.get("ended", false)):
			st["ended"] = true
			_animation_ended(g, st)
		if not bool(st.playing) and bool(st.autodisable):
			states.erase(g)
			erased = true
	if erased:
		_reset_active()                  # runAnimation: resetActiveGroups tylko po wyłączeniu stanu
	_move_actor(root_group, shift)
	_compose(dt)

## Przesunięcie korzenia akumulacji (m, w poziomie, układ aktora) między chwilami t0 i t1 grupy (runAnimation →
## movementFromAnimation); t1 < t0 – przejście przez koniec pętli.
static func root_shift(a: Animation, t0: float, t1: float) -> Vector3:
	if a == null or not a.has_meta("mw_acc"):
		return Vector3.ZERO
	var tt: PackedFloat32Array = a.get_meta("mw_acc_t")
	var pp: PackedVector2Array = a.get_meta("mw_acc")
	var d := _acc_at(tt, pp, t1) - _acc_at(tt, pp, t0)
	if t1 < t0:
		d += pp[pp.size() - 1]
	return Vector3(d.x, 0.0, d.y)

static func _acc_at(tt: PackedFloat32Array, pp: PackedVector2Array, t: float) -> Vector2:
	if t <= tt[0]:
		return pp[0]
	if t >= tt[tt.size() - 1]:
		return pp[pp.size() - 1]
	var i := clampi(tt.bsearch(t, true) - 1, 0, tt.size() - 2)
	return pp[i].lerp(pp[i + 1], clampf((t - tt[i]) / maxf(tt[i + 1] - tt[i], 1e-6), 0.0, 1.0))

## CharacterController::update: przesunięcie korzenia animacji całego ciała przesuwa aktora i zastępuje zamierzony
## ruch. Gracz – tylko powalenie i trafienie (jego kamerę i ręce prowadzi mw_player_body).
var _actor = null
func _move_actor(group: String, shift: Vector3) -> void:
	if _actor == null or not is_instance_valid(_actor):
		var p: Node = ap
		while p != null and not (p is CharacterBody3D):
			p = p.get_parent()
		if p == null or not ("anim_shift" in p):
			return
		_actor = p
	var hit := group.trim_prefix("swim").begins_with("knock") or group.trim_prefix("swim").begins_with("hit")
	var own: bool = active[0] != "" and (hit or _actor.has_meta("mw_actor"))
	# anim_free: niedwunożne bez grupy ruchu w tę stronę (np. cofanie w trakcie czaru) – ruch zamierzony, nie z animacji ataku
	_actor.anim_root = own and _actor.get("anim_free") != true and ap.has_animation(group) and int(states.get(group, {}).get("mask", 0)) & 1 != 0
	if group != "" and (hit or _actor.has_meta("mw_actor")) and (hit or not _attack_without_idle(group)):
		_actor.anim_shift += shift

## refreshIdleAnims: stworzenie, które nie jest dwunożne, w trakcie ataku, czaru i dobywania broni nie ma stanu
## bezczynności, więc isMovementAnimationControlled = false i stojący aktor zostaje w miejscu – wypad widać tylko
## w pozie. (W ruchu o tempie decyduje animacja, jak dotąd; dwunożne i NPC zachowują bezczynność).
func _attack_without_idle(group: String) -> bool:
	if (_actor.move_input as Vector2) != Vector2.ZERO and _actor.get("anim_free") != true:
		return false
	return upper_busy_creature(_actor, group)

## mUpperBodyState poza None i WeaponEquipped u stworzenia, które nie jest dwunożne (group – tylko ta grupa ataku).
func upper_busy_creature(actor: Node, group := "") -> bool:
	if String(actor.get_meta("mw_actor", "")) != "creature":
		return false
	var m: Node = actor.get_node_or_null("Model")
	if m != null and m.has_meta("mw_bipedal"):
		return false
	var attack := String((actor.get_meta("mw_creature_attack", {}) as Dictionary).get("group", ""))
	return (group == attack if group != "" else not attack.is_empty() and has_state(attack)) \
			or (actor.has_meta("mw_weapon_anim") and not int(actor.get_meta("mw_weapon_anim").state) in [0, 2])

## Animation::animationEnded → LuaManager::animationEnded (grupa, czas, ukończenie, klucze start/stop).
func _animation_ended(g: String, st: Dictionary) -> void:
	if lua_host == null or lua_sid.is_empty():
		return
	var span := float(st.stop) - float(st.start)
	var comp := 1.0 if span <= 0.0 else clampf((float(st.time) - float(st.start)) / span, 0.0, 1.0)
	lua_host.runtime.animation_ended(lua_sid, g, float(st.time), comp, String(st.get("start_key", "start")), "stop")

static func _should_loop(st: Dictionary) -> bool:
	return float(st.time) >= float(st.loop_stop) and int(st.loops) > 0

static func _next_key(keys: Array, t: float) -> int:
	for i in keys.size():
		if float(keys[i][0]) > t + 1e-6:
			return i
	return -1

func _overrides() -> bool:
	for m in NUM_MASKS:
		if active[m] != "":
			return true
	return false

## Złożenie pozy: bez nadpisań – AnimationPlayer jak dotąd; z nadpisaniami – drzewo w trybie ręcznym.
func _compose(dt: float) -> void:
	if ap == null:
		return
	if not _overrides():
		if _tree_on:
			for tr in [tree, _solo]:
				if tr != null:
					tr.active = false
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			ap.remove_meta("mw_tree_on")
			_tree_on = false
		return
	# jeden stan we wszystkich grupach kości (bezczynność idle2–9, PlayGroup – w mieście prawie wszyscy NPC): ta sama
	# poza z jednej animacji zamiast czterech składanych filtrami; zwykłe drzewo powstaje dopiero, gdy jest potrzebne
	var solo: bool = active[0] != "" and active[1] == active[0] and active[2] == active[0] and active[3] == active[0]
	if not solo and tree == null:
		_build_tree()
	if solo and _solo == null:
		_build_solo()
	if not _tree_on:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.set_meta("mw_tree_on", true)
		_tree_on = true
	elif ap.is_playing():
		# podstawa dalej płynie (ruch, bezczynność); aktor poza kadrem – bez liczenia pozy (MWActorAI::offscreen_animation)
		if _actor != null and is_instance_valid(_actor) and _actor.offscreen:
			MWActorAI.advance_unposed(ap, dt)
			return
		ap.advance(dt)
	var now := _solo if solo else tree
	if not now.active:
		var other := tree if solo else _solo
		if other != null:
			other.active = false
		now.active = true
	if solo:
		if _solo_anim.animation != StringName(active[0]):
			_solo_anim.animation = StringName(active[0])
		_solo.set("parameters/seek/seek_request", float(states[active[0]].time))
		_solo.advance(0.0)
		return
	var root := tree.tree_root as AnimationNodeBlendTree
	var base_anim := String(ap.current_animation if ap.current_animation != "" else ap.assigned_animation)
	for m in NUM_MASKS:
		var g: String = active[m]
		var anim_name := g if g != "" else base_anim
		var t := float(states[g].time) if g != "" else ap.current_animation_position
		var an := root.get_node("anim%d" % m) as AnimationNodeAnimation
		if an.animation != StringName(anim_name):
			an.animation = StringName(anim_name)
		tree.set("parameters/seek%d/seek_request" % m, t)
	tree.advance(0.0)

var _solo: AnimationTree = null
var _solo_anim: AnimationNodeAnimation = null

func _new_tree(name: String) -> AnimationTree:
	var t := AnimationTree.new()
	t.name = name
	t.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for lib_name in ap.get_animation_library_list():
		t.add_animation_library(lib_name, ap.get_animation_library(lib_name))
	ap.add_sibling(t)
	t.root_node = t.get_path_to(ap.get_node(ap.root_node))
	t.active = false
	return t

func _build_solo() -> void:
	_solo = _new_tree("MWAnimSolo")
	var bt := AnimationNodeBlendTree.new()
	_solo_anim = AnimationNodeAnimation.new()
	_solo_anim.animation = StringName(active[0])
	bt.add_node("anim", _solo_anim)
	bt.add_node("seek", AnimationNodeTimeSeek.new())
	bt.connect_node("seek", 0, "anim")
	bt.connect_node("output", 0, "seek")
	_solo.tree_root = bt

func _build_tree() -> void:
	tree = _new_tree("MWAnimLayers")
	var bt := AnimationNodeBlendTree.new()
	var prev := ""
	for m in NUM_MASKS:
		var an := AnimationNodeAnimation.new()
		bt.add_node("anim%d" % m, an)
		var ts := AnimationNodeTimeSeek.new()
		bt.add_node("seek%d" % m, ts)
		bt.connect_node("seek%d" % m, 0, "anim%d" % m)
		if m == 0:
			prev = "seek0"
			continue
		var b := AnimationNodeBlend2.new()
		b.filter_enabled = true
		var skp := "Skeleton"
		if skeleton != null and ap.get_node_or_null(ap.root_node) != null:
			skp = String(ap.get_node(ap.root_node).get_path_to(skeleton))
		for bone in bone_mask:
			if int(bone_mask[bone]) == m:
				b.set_filter_path(NodePath(skp + ":" + String(bone)), true)
		# węzły (nie kości) w grupie: dzieci kości korzeni grup – ścieżki ścieżek ścieżek animacji z biblioteki
		for path in _node_paths(m):
			b.set_filter_path(path, true)
		bt.add_node("blend%d" % m, b)
		bt.connect_node("blend%d" % m, 0, prev)
		bt.connect_node("blend%d" % m, 1, "seek%d" % m)
		prev = "blend%d" % m
	bt.connect_node("output", 0, prev)
	tree.tree_root = bt
	for m in range(1, NUM_MASKS):
		tree.set("parameters/blend%d/blend_amount" % m, 1.0)

## Ścieżki ścieżek animacji do węzłów (bez kości szkieletu) należących do grupy m: nazwa węzła lub przodka
## w ścieżce jest korzeniem grupy (detectBlendMask po węzłach – model stworzenia z kośćmi jako węzłami).
func _node_paths(m: int) -> Array:
	var out := {}
	for lib_name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(lib_name)
		for an in lib.get_animation_list():
			var a := lib.get_animation(an)
			for ti in a.get_track_count():
				var p := a.track_get_path(ti)
				if p.get_subname_count() > 0 or out.has(p):
					continue
				var names := String(p).split("/")
				var grp := 0
				for i in range(names.size() - 1, -1, -1):
					var nm := names[i]
					var hit := -1
					for k in range(1, NUM_MASKS):
						if ROOTS[k] == nm:
							hit = k
					if hit < 0 and skeleton != null and skeleton.find_bone(nm) >= 0:
						hit = int(bone_mask.get(nm, 0))
						if hit == 0:
							continue
					if hit >= 0:
						grp = hit
						break
				out[p] = grp
	var res := []
	for p in out:
		if int(out[p]) == m:
			res.append(p)
	return res

# --- rejestr warstw aktorów ----------------------------------------------------------------------------------

static var _all: Array = []      # aktywne warstwy (z co najmniej jednym stanem albo włączonym drzewem)

## Warstwy AnimationPlayera aktora (tworzone przy pierwszym użyciu, w meta „mw_layers”).
## Warstwy i kolejka animacji trzymają się nawzajem (kolejka w metadanych warstw, warstwy w polu kolejki), więc po
## zwolnieniu modelu zostawały w pamięci na zawsze. Strażnik ginie razem z AnimationPlayerem i rozłącza parę.
class Guard extends RefCounted:
	var la
	func _init(layers) -> void:
		la = layers
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and la != null:
			if la.has_meta("mw_anim_queue"):
				la.remove_meta("mw_anim_queue")
			la.text_key_listener = Callable()

static func of(player: AnimationPlayer) -> RefCounted:
	if player == null:
		return null
	if player.has_meta("mw_layers"):
		return player.get_meta("mw_layers")
	var root := player.get_node_or_null(player.root_node)
	var sk: Skeleton3D = root.get_node_or_null("Skeleton") as Skeleton3D if root != null else null
	if sk == null and root != null:
		var found := root.find_children("*", "Skeleton3D", true, false)
		sk = found[0] if not found.is_empty() else null
	var la: RefCounted = load("res://scripts/mw/mw_anim_layers.gd").new(player, sk)
	player.set_meta("mw_layers", la)
	player.set_meta("mw_layers_guard", Guard.new(la))
	return la

## Co klatkę (main._process): warstwy ze stanami; usuwa warstwy usuniętych aktorów.
static func update_all(dt: float) -> void:
	for la in _all.duplicate():
		if la.ap == null or not is_instance_valid(la.ap) or not la.ap.is_inside_tree():
			_all.erase(la)
			continue
		if not la.ap.can_process():
			continue                         # aktor poza zasięgiem przetwarzania: bez CharacterController::update
		la.update(dt)
		if la.states.is_empty() and not la._tree_on:
			_all.erase(la)

func _register() -> void:
	if not _all.has(self):
		_all.append(self)
