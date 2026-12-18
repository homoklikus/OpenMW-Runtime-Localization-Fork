extends SceneTree
## Etap 10 (zgłoszenie: „animacja biegu jakby się resetowała”): grupy ruchu i bezczynności zapętlone jak
## Animation::play z nieskończoną liczbą pętli – w pętli tylko odcinek „loop start” → „loop stop”, nie cały klip
## „start” → „stop” (skok pozy co cykl); grupy bez pętli (śmierć) – cały klip; klawisze dźwięków z odcinka pętli.
## godot --headless --path godot -s res://tests/test_anim_loop.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	var AV := load("res://scripts/mw/mw_actor_visual.gd")
	var av = AV.new(null, null)
	var sk := Skeleton3D.new()
	sk.add_bone("Bip01")
	var doc := {"duration": 4.0,
		"clips": {"runforward": {"start": 0.0, "stop": 4.0, "loop_start": 1.0, "loop_stop": 3.0},
			"death1": {"start": 0.0, "stop": 4.0, "loop_start": 1.0, "loop_stop": 3.0},
			"idle": {"start": 0.0, "stop": 4.0, "loop_start": null, "loop_stop": null}},
		"text_keys": [[0.5, "SoundGen: Left"], [1.5, "SoundGen: Right"], [2.5, "SoundGen: Left"]],
		"tracks": [{"node": "Bip01", "translation": {"times": [0.0, 1.0, 3.0, 4.0],
			"values": [[0, 5, 0], [0, 0, 0], [0, 0, 10], [0, 7, 12]]}}]}
	var lib: AnimationLibrary = av.anim_library("test", [doc], sk)
	var run := lib.get_animation("runforward")
	check(is_equal_approx(run.length, 2.0), "runforward: pętla loop start → loop stop (2 s, jest %.2f)" % run.length)
	check(run.loop_mode == Animation.LOOP_LINEAR, "runforward zapętlony")
	check(is_equal_approx(float(run.get_meta("mw_speed", 0.0)), 5.0), "prędkość grupy z odcinka pętli (10 m / 2 s – %.2f)" % float(run.get_meta("mw_speed", 0.0)))
	var keys: Array = run.get_meta("mw_keys", [])
	check(keys.size() == 2 and is_equal_approx(float(keys[0][0]), 0.5), "klawisze dźwięków z odcinka pętli (%s)" % [keys])
	var death := lib.get_animation("death1")
	check(is_equal_approx(death.length, 4.0), "death1 bez skracania (%.2f)" % death.length)
	check(is_equal_approx(lib.get_animation("idle").length, 4.0), "idle bez pętli w klipie – cały klip")
	# pamięć podręczna bibliotek na dysku: druga sesja (nowy obiekt) wczytuje bibliotekę bez czytania dokumentów,
	# z tymi samymi animacjami, pętlami i metadanymi (klawisze dźwięków, prędkość, klawisze tekstowe)
	var dp := ProjectSettings.globalize_path("user://test_anim_cache/doc_%d.anim.json" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(dp.get_base_dir())
	var f := FileAccess.open(dp, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	var a1 = AV.new(null, null)
	var l1: AnimationLibrary = a1.cached_library("cache_test", [dp], func(): return a1.anim_library("cache_test", [a1._anim_doc(dp)], sk))
	var a2 = AV.new(null, null)
	var l2: AnimationLibrary = a2.cached_library("cache_test", [dp], func(): return a2.anim_library("cache_test", [a2._anim_doc(dp)], sk))
	check(a1.anim_cache_hits == 0 and a1.anim_doc_reads == 1, "pierwsza sesja buduje bibliotekę (%d, %d)" % [a1.anim_cache_hits, a1.anim_doc_reads])
	check(a2.anim_cache_hits == 1 and a2.anim_doc_reads == 0, "druga sesja z dysku bez odczytu dokumentu (%d, %d)" % [a2.anim_cache_hits, a2.anim_doc_reads])
	var same := l1 != null and l2 != null and l1.get_animation_list() == l2.get_animation_list()
	if same:
		for nm in l1.get_animation_list():
			var x := l1.get_animation(nm)
			var y := l2.get_animation(nm)
			if not is_equal_approx(x.length, y.length) or x.loop_mode != y.loop_mode or x.get_track_count() != y.get_track_count() \
					or str(x.get_meta("mw_keys", [])) != str(y.get_meta("mw_keys", [])) \
					or str(x.get_meta("mw_text_keys", [])) != str(y.get_meta("mw_text_keys", [])) \
					or not is_equal_approx(float(x.get_meta("mw_speed", 0.0)), float(y.get_meta("mw_speed", 0.0))):
				same = false
	check(same, "biblioteka z dysku zgodna ze zbudowaną")
	var a3 = AV.new(null, null)
	a3.cached_library("cache_test_other", [dp], func(): return a3.anim_library("cache_test_other", [a3._anim_doc(dp)], sk))
	check(a3.anim_cache_hits == 0, "inny klucz – osobna biblioteka")
	sk.free()
	print("RESULT ", JSON.stringify({"test": "anim_loop", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
