extends RefCounted
## Ruch ust podczas mówienia i mruganie – OpenMW 0.51 HeadAnimationTime (apps/openmw/mwrender/npcanimation.cpp).
## Głowa (PRT_Head) ma morfy z osią czasu i kluczami „Talk: Start/Stop”, „Blink: Start/Stop”:
##  - mówi (SoundManager::sayActive): czas = Talk Start + (Stop − Start) × min(1, 2 × głośność nagrania w tej chwili)
##    – RMS w oknach 1/20 s (Sound_Loudness, sLoudnessFPS), niezależnie od ustawionej głośności;
##  - milczy: co 2–7 s przebieg Blink Start → Stop, poza tym Blink Stop;
##  - martwy – bez zmian (enableHeadAnimation); zatrzymana gra (okna, także rozmowa) – bez zmian (dt = 0).

const LOUDNESS_FPS := 20.0
const KEYS := {"talk: start": 0, "talk: stop": 1, "blink: start": 2, "blink: stop": 3}

static var _heads := {}              # glb → {"keys": [talk0, talk1, blink0, blink1], "tracks": [[Animation, ścieżka, morf]]} albo null
static var _loud := {}               # strumień (id) → PackedFloat32Array RMS (pusta – jeszcze liczona)
static var _mutex := Mutex.new()

var main
var rng := RandomNumberGenerator.new()
var _st := {}                        # id głowy → {"t": licznik mrugania, "v": ostatni czas}
var talking := {}                    # sid → ostatni czas głowy przy mówieniu (testy, diagnostyka)

## Klucze tekstowe i ścieżki morfów głowy; sceny glTF nie niosą extras animacji, więc klucze z nagłówka GLB.
static func head_info(glb_path: String, inst: Node):
	if _heads.has(glb_path):
		return _heads[glb_path]
	var out = null
	var keys := [0.0, 0.0, 0.0, 0.0]
	var f := FileAccess.open(glb_path, FileAccess.READ)
	if f != null and f.get_length() > 20:
		f.seek(12)
		var n := f.get_32()
		f.get_32()
		var j = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
		if j is Dictionary:
			var ex: Dictionary = ((j.get("scenes", [{}]) as Array)[0] as Dictionary).get("extras", {})
			var found := 0
			for k in ex.get("mw_text_keys", []):
				var nm := String(k[1]).strip_edges().to_lower()
				if KEYS.has(nm):
					keys[KEYS[nm]] = float(k[0])
					found += 1
			if found > 0:
				var tracks := []
				for ap in inst.find_children("*", "AnimationPlayer", true, false):
					for an in (ap as AnimationPlayer).get_animation_list():
						var a: Animation = (ap as AnimationPlayer).get_animation(an)
						for ti in a.get_track_count():
							if a.track_get_type(ti) == Animation.TYPE_BLEND_SHAPE:
								var p := a.track_get_path(ti)
								tracks.append([a, ti, String(p.get_subname(p.get_subname_count() - 1))])
				if not tracks.is_empty():
					out = {"keys": keys, "tracks": tracks}
	_heads[glb_path] = out
	return out

## Wywoływane przy zakładaniu głowy: siatka z morfami dostaje opis; jej własny odtwarzacz stoi.
static func register(sk: Node, inst: Node, glb_path: String) -> void:
	var info = head_info(glb_path, inst)
	if info == null:
		return
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		(ap as AnimationPlayer).stop(true)
		(ap as AnimationPlayer).active = false
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.get_blend_shape_count() > 0:
			sk.set_meta("mw_head_mesh", mi)
			mi.set_meta("mw_head_info", info)
			_apply(mi, info, float(info.keys[3]))

static func _apply(mi: MeshInstance3D, info: Dictionary, t: float) -> void:
	for tr in info.tracks:
		var i := mi.find_blend_shape_by_name(tr[2])
		if i >= 0:
			mi.set_blend_shape_value(i, (tr[0] as Animation).blend_shape_track_interpolate(int(tr[1]), t))

# --- głośność nagrania ------------------------------------------------------------------------------------

## RMS co 1/20 s całego nagrania; liczone w wątku roboczym (dekodowanie kwestii mp3 trwa kilka–kilkanaście ms).
static func prepare_loudness(s: AudioStream) -> void:
	var id := s.get_instance_id()
	_mutex.lock()
	var has := _loud.has(id)
	if not has:
		_loud[id] = PackedFloat32Array()
	_mutex.unlock()
	if not has:
		WorkerThreadPool.add_task(_analyze.bind(s, id), false, "mw voice loudness")

static func _analyze(s: AudioStream, id: int) -> void:
	var out := loudness(s)
	_mutex.lock()
	_loud[id] = out
	_mutex.unlock()

static func loudness(s: AudioStream) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var pb := s.instantiate_playback()
	if pb == null:
		return out
	var rate := AudioServer.get_mix_rate()
	var seg := int(rate / LOUDNESS_FPS)
	pb.start(0.0)
	for k in int(ceil(s.get_length() * LOUDNESS_FPS)):
		var fr: PackedVector2Array = pb.mix_audio(1.0, seg)
		if fr.is_empty():
			break
		var sum := 0.0
		var n := 0
		for i in range(0, fr.size(), 4):         # co czwarta próbka wystarcza do RMS w oknie 50 ms
			sum += fr[i].x * fr[i].x
			n += 1
		out.append(sqrt(sum / maxi(n, 1)))
	pb.stop()
	return out

static func loudness_at(s: AudioStream, t: float) -> float:
	_mutex.lock()
	var a: PackedFloat32Array = _loud.get(s.get_instance_id(), PackedFloat32Array())
	_mutex.unlock()
	if a.is_empty() or t < 0.0:
		return 0.0
	return a[mini(int(t * LOUDNESS_FPS), a.size() - 1)]

# --- klatka -----------------------------------------------------------------------------------------------

func _head_of(body: Node) -> MeshInstance3D:
	if body == null:
		return null
	var sk = body.get_meta("mw_head_sk") if body.has_meta("mw_head_sk") else null
	if sk == null or not is_instance_valid(sk):
		sk = body.get_node_or_null("Skeleton")
		if sk == null:
			var l := body.find_children("*", "Skeleton3D", true, false)
			sk = l[0] if not l.is_empty() else null
		if sk == null:
			return null
		body.set_meta("mw_head_sk", sk)
	var m = sk.get_meta("mw_head_mesh") if sk.has_meta("mw_head_mesh") else null
	return m if m != null and is_instance_valid(m) else null

func tick(dt: float) -> void:
	if dt <= 0.0 or main.ai == null or main.player == null:
		return
	for n in main.ai.actor_nodes():
		if not is_instance_valid(n) or n.process_mode == Node.PROCESS_MODE_DISABLED or n.offscreen or String(n.get_meta("mw_actor", "npc")) == "creature":
			continue
		_actor(n.get_node_or_null("Model"), String(n.get_meta("mw_sid", "")), n, dt)
	if main.player_body != null:
		_actor(main.player_body.model, "player", null, dt)

func _actor(body: Node, sid: String, node, dt: float) -> void:
	var mi := _head_of(body)
	if mi == null:
		return
	if node != null and main.combat != null and main.combat.is_dead(main.combat.fighter_of(node)):
		return
	var info: Dictionary = mi.get_meta("mw_head_info")
	var k: Array = info.keys
	var id := mi.get_instance_id()
	var st = _st.get(id)
	if st == null:
		if _st.size() > 512:
			_st.clear()
		st = {"t": _blink_wait(), "v": float(k[3])}
		_st[id] = st
	var v := float(k[3])
	var p = main.audio.say_player(sid) if main.audio != null else null
	if p != null:
		v = float(k[0]) + (float(k[1]) - float(k[0])) * minf(1.0, loudness_at(p.stream, p.get_playback_position()) * 2.0)
		talking[sid] = v
	else:
		talking.erase(sid)
		st.t += dt
		var dur := float(k[3]) - float(k[2])
		if st.t >= 0.0 and st.t <= dur:
			v = float(k[2]) + st.t
		if st.t > dur:
			st.t = _blink_wait()
	if v != st.v:
		st.v = v
		_apply(mi, info, v)

func _blink_wait() -> float:
	return -(2.0 + float(rng.randi_range(0, 5)))
