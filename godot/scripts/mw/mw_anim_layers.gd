extends RefCounted
## Warstwy animacji aktora jak MWRender::Animation (animation.cpp): stany grup z priorytetem na każdą z czterech
## grup kości (detectBlendMask: dolna część / korzeń, tułów od „Bip01 Spine1”, lewa ręka od „Bip01 L Clavicle”,
## prawa od „Bip01 R Clavicle”), maską (blendMask), czasem, odcinkiem start → stop z kluczy tekstowych grupy,
## pętlami „loop start” → „loop stop” (Animation::play, runAnimation, handleTextKey) i autowyłączaniem.
## W każdej grupie kości wygrywa stan o najwyższym priorytecie (resetActiveGroups).
##
## Podstawą jest AnimationPlayer aktora (ruch, bezczynność, śmierć – dotychczasowe wywołania play()) z priorytetem
## `base_priority` (domyślnie Priority_Movement). Gdy żaden stan warstw nie wygrywa z podstawą, AnimationPlayer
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
var base_priority := PRIORITY_MOVEMENT
var states := {}                 # grupa → stan (jak AnimState)
var bone_mask := {}              # nazwa kości → grupa kości (detectBlendMask)
var text_key_listener: Callable  # (grupa, klucz, czas) – jak TextKeyListener::handleTextKey
var active := ["", "", "", ""]   # aktywny stan w grupie kości („” – podstawa AnimationPlayera)
var _tree_on := false

func _init(player: AnimationPlayer, sk: Skeleton3D) -> void:
	ap = player
	skeleton = sk
	if sk != null:
		for i in sk.get_bone_count():
			bone_mask[sk.get_bone_name(i)] = _detect_mask(i)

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
func play(group: String, priority, blend_mask := MASK_ALL, autodisable := true, speed := 1.0,
		start_key := "start", stop_key := "stop", start_point := 0.0, loops := 0, loop_fallback := false) -> bool:
	group = group.to_lower()
	var prio: Array = priority if priority is Array else priority_all(int(priority))
	if states.has(group):
		states[group].priority = prio
	for g in states.keys():
		if g != group and states[g].priority == prio:
			states.erase(g)                                 # ten sam priorytet – poprzedni stan kończy się
	if states.has(group):
		_reset_active()
		return true
	if ap == null or not ap.has_animation(group):
		return false
	var keys: Array = ap.get_animation(group).get_meta("mw_text_keys", [])
	var st := _reset_state(group, keys, start_key, stop_key, start_point, loop_fallback)
	if st.is_empty():
		return false
	st.speed = speed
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

## Przejęcie stanu grupy z warstw poprzedniego modelu tej samej postaci (przebudowa części – ten sam zestaw
## animacji, więc czasy kluczy zgodne); bez ponownego wywołania kluczy tekstowych. Zwraca, czy przejęto.
func adopt(other, group: String) -> bool:
	group = group.to_lower()
	var st = other.states.get(group) if other != null else null
	if st == null or ap == null or not ap.has_animation(group):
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
	if ap == null or not ap.has_animation(group):
		return -1.0
	for k in ap.get_animation(group).get_meta("mw_text_keys", []):
		if String(k[1]) == key:
			return float(k[0])
	return -1.0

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
		var best_p := base_priority
		for g in states:
			var st: Dictionary = states[g]
			if int(st.mask) & (1 << m) and int(st.priority[m]) > best_p:
				best = g
				best_p = int(st.priority[m])
		active[m] = best

## runAnimation: czas stanów, klucze tekstowe, pętle, autowyłączanie; potem złożenie pozy.
func update(dt: float) -> void:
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
		if not bool(st.playing) and bool(st.autodisable):
			states.erase(g)
	_reset_active()
	_compose(dt)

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
			tree.active = false
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			_tree_on = false
		return
	if tree == null:
		_build_tree()
	if not _tree_on:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		tree.active = true
		_tree_on = true
	else:
		ap.advance(dt)                    # podstawa dalej płynie (ruch, bezczynność)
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

func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "MWAnimLayers"
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for lib_name in ap.get_animation_library_list():
		tree.add_animation_library(lib_name, ap.get_animation_library(lib_name))
	ap.add_sibling(tree)
	tree.root_node = tree.get_path_to(ap.get_node(ap.root_node))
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
	return la

## Co klatkę (main._process): warstwy ze stanami; usuwa warstwy usuniętych aktorów.
static func update_all(dt: float) -> void:
	for la in _all.duplicate():
		if la.ap == null or not is_instance_valid(la.ap) or not la.ap.is_inside_tree():
			_all.erase(la)
			continue
		la.update(dt)
		if la.states.is_empty() and not la._tree_on:
			_all.erase(la)

func _register() -> void:
	if not _all.has(self):
		_all.append(self)
