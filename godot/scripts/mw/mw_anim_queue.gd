extends RefCounted
## Kolejka animacji obiektu jak CharacterController::mAnimQueue (apps/openmw/mwmechanics/character.cpp, OpenMW 0.51):
## playGroup (MWScript PlayGroup/LoopGroup: tryb 0 – po bieżącej, 1 – od razu, 2 – od „loop start”; liczba pętli,
## u aktorów o jedną mniej), playGroupLua (animation.playQueued: prędkość, klucze, pętle, forceLoop – zawsze
## skryptowa), updateAnimQueue (koniec pozycji → następna, nieskończona nie-pętla zostaje), clearAnimQueue
## (z animacjami skryptowymi albo bez), isScriptedAnimPlaying. Odtwarzanie na warstwach MWAnimLayers
## (MWRender::Animation): skryptowe – Priority_Scripted i setPlayScriptedOnly, pozostałe – Priority_Default
## z wyłączoną bezczynnością podstawy (CharState_SpecialIdle).

const Layers := preload("res://scripts/mw/mw_anim_layers.gd")
const UINT_MAX := 4294967295

var la                       # MWAnimLayers
var is_actor := true
var queue: Array = []        # [{group, loops, time, scripted, looping, speed, start, stop}]
var looping_check: Callable  # (grupa) → Animation::isLoopingAnimation

static var _all: Array = []

static func of(layers, actor := true):
	if layers == null:
		return null
	if layers.has_meta("mw_anim_queue"):
		return layers.get_meta("mw_anim_queue")
	var q = load("res://scripts/mw/mw_anim_queue.gd").new()
	q.la = layers
	q.is_actor = actor
	layers.set_meta("mw_anim_queue", q)
	return q

func _looping(group: String) -> bool:
	if looping_check.is_valid():
		return bool(looping_check.call(group))
	return la.key_time(group, "loop start") >= 0.0

func _has(group: String) -> bool:
	return la.ap != null and la.ap.has_animation(group)

func is_scripted_playing() -> bool:
	return not queue.is_empty() and bool(queue[0].scripted)

## CharacterController::playGroup (MWScript).
func play_group(group: String, mode: int, count: int, scripted: bool) -> bool:
	group = group.to_lower()
	if not _has(group):
		return false
	if is_scripted_playing() and not scripted:
		return true
	var looping := _looping(group)
	if not queue.is_empty() and String(queue[0].group) == group and looping and la.is_playing(group):
		var end_of_loop: float = la.key_time(group, "loop stop")
		if end_of_loop < 0.0:
			end_of_loop = la.key_time(group, "stop")
		if end_of_loop > 0.0 and la.current_time(group) < end_of_loop:
			queue.resize(1)
			return true
	if is_actor and count > 0:
		count -= 1
	var entry := {"group": group, "loops": count, "time": 0.0, "scripted": scripted and group != "idle",
		"looping": looping, "speed": 1.0, "start": "loop start" if mode == 2 else "start", "stop": "stop"}
	var immediately := false
	if mode != 0 or queue.is_empty() or not la.is_playing(String(queue[0].group)):
		clear(scripted)
		immediately = true
	else:
		queue.resize(1)
	queue.append(entry)
	_register()
	if immediately:
		_play_queue(mode == 2)
	return true

## CharacterController::playGroupLua (animation.playQueued).
func play_group_lua(group: String, speed: float, start_key: String, stop_key: String, loops: int, force_loop: bool) -> bool:
	group = group.to_lower()
	if not _has(group):
		return false
	var entry := {"group": group, "loops": loops, "time": 0.0, "scripted": true,
		"looping": _looping(group) or force_loop, "speed": speed, "start": start_key.to_lower(), "stop": stop_key.to_lower()}
	if queue.size() > 1:
		queue.resize(1)
	queue.append(entry)
	_register()
	if queue.size() == 1:
		_play_queue(false)
	return true

## CharacterController::playAnimQueue.
func _play_queue(loop_start := false) -> void:
	if queue.is_empty():
		_end_special_idle()
		return
	var e: Dictionary = queue[0]
	la.special_idle = true                                    # clearStateAnimation(mCurrentIdle), SpecialIdle
	var prio: int = Layers.PRIORITY_SCRIPTED if bool(e.scripted) else Layers.PRIORITY_DEFAULT
	la.play_scripted_only = false
	la.play(String(e.group), prio, Layers.MASK_ALL, false, float(e.speed), "loop start" if loop_start else String(e.start),
		String(e.stop), float(e.time), int(e.loops), bool(e.looping))
	la.play_scripted_only = bool(e.scripted)                  # setPlayScriptedOnly(mScripted)

func _end_special_idle() -> void:
	la.special_idle = false
	la._reset_active()

## CharacterController::updateAnimQueue (co klatkę przed krokiem warstw).
func update() -> void:
	if queue.is_empty():
		return
	var front: Dictionary = queue[0]
	if not la.is_playing(String(front.group)):
		var restart := queue.size() > 1
		if restart or not bool(front.scripted) or (int(front.loops) == 0 and bool(front.looping)):
			la.play_scripted_only = false
			la.disable(String(front.group))
			queue.pop_front()
			restart = true
		else:
			# nie-pętla skryptowa zostaje na zawsze – wznowienie tylko, gdy stan zniknął
			restart = not la.has_state(String(front.group)) and _has(String(front.group))
		if restart:
			_play_queue()
	else:
		var info: Dictionary = la.get_info(String(front.group))
		if not info.is_empty():
			front.loops = int(info.loops)
			front.time = float(info.complete)
	if not queue.is_empty():
		la.set_looping_enabled(String(queue[0].group), queue.size() <= 1)
	else:
		_end_special_idle()

## CharacterController::clearAnimQueue.
func clear(clear_scripted := false) -> void:
	if (not is_scripted_playing() or clear_scripted) and not queue.is_empty():
		la.disable(String(queue[0].group))
	if clear_scripted:
		la.play_scripted_only = false
		queue.clear()
		_end_special_idle()
		return
	queue = queue.filter(func(e): return bool(e.scripted))
	if queue.is_empty():
		_end_special_idle()

func _register() -> void:
	if not _all.has(self):
		_all.append(self)

## Co klatkę (main._process, przed AnimLayers.update_all): kolejki obiektów w scenie.
static func update_all() -> void:
	for q in _all.duplicate():
		if q.la == null or q.la.ap == null or not is_instance_valid(q.la.ap) or not q.la.ap.is_inside_tree():
			_all.erase(q)
			continue
		q.update()
		if q.queue.is_empty():
			_all.erase(q)
