extends SceneTree
## Audyt 2026-12 (2): usta podczas mówienia i mruganie (HeadAnimationTime) – klucze Talk/Blink z modelu głowy, morf żuchwy
## według głośności nagrania, powieki przy mruganiu, cisza i śmierć.
## godot --headless --path godot -s res://tests/test_head_anim.gd -- --data=WYNIKI(aktorzy) --scripts=0

const HeadAnim := preload("res://scripts/mw/mw_head_anim.gd")
var failures: Array[String] = []
var checks := 0
var main

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.ai.enabled = false
	main.audio.enabled = true
	# głośność: ton o amplitudzie narastającej – okna 1/20 s, RMS
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var b := PackedByteArray()
	b.resize(22050 * 2)
	for i in 22050:
		var a := 0.0 if i < 11025 else 0.8
		b.encode_s16(i * 2, int(sin(i * 0.2) * a * 32767.0))
	w.data = b
	var l := HeadAnim.loudness(w)
	check(l.size() in [20, 21], "20 wartości na sekundę (%d)" % l.size())
	check(l.size() > 17 and l[4] < 0.01 and absf(l[16] - 0.8 / sqrt(2.0)) < 0.05, "RMS: cisza %.3f, ton %.3f" % [l[4], l[16]])
	var npc: Node3D = null
	for n in main.ai.actor_nodes():
		if String(n.get_meta("mw_sid", "")) == "mwg_actors.esp#9001":
			npc = n
	check(npc != null, "NPC w komórce")
	if npc == null:
		return _finish()
	var ha = main.head_anim
	var mi: MeshInstance3D = ha._head_of(npc.get_node("Model")) if ha != null else null
	check(mi != null and mi.get_blend_shape_count() == 2, "głowa z morfami")
	if mi == null:
		return _finish()
	var info: Dictionary = mi.get_meta("mw_head_info")
	check(absf(float(info.keys[1]) - 1.3333) < 0.001 and is_equal_approx(float(info.keys[2]), 1.4), "klucze Talk/Blink %s" % [info.keys])
	check(mi.get_blend_shape_value(0) < 0.01 and mi.get_blend_shape_value(1) < 0.01, "spoczynek: usta zamknięte, oczy otwarte")
	# mówienie
	main.audio._files["sound/vo/test_loud.wav"] = w
	main.audio.say("mwg_actors.esp#9001", "vo/test_loud.wav", npc)
	for i in 100:
		if not (HeadAnim._loud.get(w.get_instance_id(), PackedFloat32Array()) as PackedFloat32Array).is_empty():
			break
		await process_frame
	var p = main.audio.say_player("mwg_actors.esp#9001")
	check(p != null, "kwestia trwa")
	HeadAnim._loud[w.get_instance_id()] = PackedFloat32Array([0.3])
	ha._actor(npc.get_node("Model"), "mwg_actors.esp#9001", npc, 0.01)
	check(absf(mi.get_blend_shape_value(0) - 0.6) < 0.02, "głośność 0,3 → usta otwarte w 60%% (%.3f)" % mi.get_blend_shape_value(0))
	HeadAnim._loud[w.get_instance_id()] = PackedFloat32Array([0.9])
	ha._actor(npc.get_node("Model"), "mwg_actors.esp#9001", npc, 0.01)
	check(absf(mi.get_blend_shape_value(0) - 1.0) < 0.02, "głośność 0,9 → pełne otwarcie (%.3f)" % mi.get_blend_shape_value(0))
	main.audio.stop_say("mwg_actors.esp#9001")
	ha._st[mi.get_instance_id()].t = -0.005
	ha._actor(npc.get_node("Model"), "mwg_actors.esp#9001", npc, 0.305)
	check(mi.get_blend_shape_value(0) < 0.01 and mi.get_blend_shape_value(1) > 0.9, "po kwestii usta zamknięte, mrugnięcie (%.2f, %.2f)" % [mi.get_blend_shape_value(0), mi.get_blend_shape_value(1)])
	ha._actor(npc.get_node("Model"), "mwg_actors.esp#9001", npc, 0.5)
	check(mi.get_blend_shape_value(1) < 0.01 and float(ha._st[mi.get_instance_id()].t) <= -2.0, "koniec mrugnięcia, następne za 2–7 s")
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() else 0)
