extends SceneTree
## Źródła animacji NPC jak NpcAnimation::updateNpcBase (OpenMW 0.52): własny model NPC wnosi swoje .kf (tancerki: idle9),
## Argonianie – xargonian_swimkna (pływanie), tylko w 3. osobie; późniejsze źródło zastępuje całą grupę.
## godot --headless --path godot -s res://tests/test_npc_anim_sources.gd -- --data=WYNIKI(aktorzy) --scripts=0
## Na danych gry (jest meshes/xargonian_swimkna.anim.json) sprawdza też długości grup w gotowych bibliotekach.

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _len(node: Node, g: String) -> float:
	var ap: AnimationPlayer = node.find_children("MWAnimations", "AnimationPlayer", true, false)[0] if node != null else null
	return ap.get_animation(g).length if ap != null and ap.has_animation(g) else -1.0

## Skrót kluczy animacji (ścieżka, liczba kluczy, pierwszy i środkowy klucz).
func _hash_anim(an: Animation) -> int:
	var out := []
	for t in an.get_track_count():
		var n := an.track_get_key_count(t)
		if n > 0 and an.track_get_type(t) != Animation.TYPE_METHOD:
			out.append([str(an.track_get_path(t)), n, str(an.track_get_key_value(t, 0)), str(an.track_get_key_value(t, n / 2))])
	out.sort()
	return hash(out)

func _sig(node: Node, g: String) -> int:
	var ap: AnimationPlayer = node.find_children("MWAnimations", "AnimationPlayer", true, false)[0]
	return _hash_anim(ap.get_animation(g)) if ap.has_animation(g) else 0

func _sig_file(av, node: Node, path: String, g: String) -> int:
	var sk: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
	var lib: AnimationLibrary = av.anim_library("test|" + path, [av._anim_doc(path)], sk)
	return _hash_anim(lib.get_animation(g))

func _clip(av, path: String, g: String) -> float:
	var c: Dictionary = av._anim_doc(path).get("clips", {}).get(g, {})
	return float(c.stop) - float(c.start) if not c.is_empty() else -1.0

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var av = main.builder.actors
	check(av.npc_library_setup("beast", "s.glb", {"base": "a", "beast": "b"}, false, ["c"])[1] == ["a", "b", "c"], "kolejność źródeł: baza, budowa, własne")
	check(av.npc_library_setup("beast", "s.glb", {"base": "a", "beast": "b"}, false)[0] != av.npc_library_setup("beast", "s.glb", {"base": "a", "beast": "b"}, false, ["c"])[0], "osobna biblioteka")
	check(av.npc_extra_anims("Synth Elf", false, "meshes/brak.glb") == [], "brak pliku – bez źródła")
	check("meshes/base_animkna.nif".trim_prefix("meshes/") in av.DEFAULT_SKELETONS, "szkielet domyślny nie jest własnym modelem")
	if av._has_file(av.ARGONIAN_SWIM):
		check(av.npc_extra_anims("Argonian", true, "") == [av.ARGONIAN_SWIM] and av.npc_extra_anims("Khajiit", true, "") == [], "pływanie: tylko Argonianie")
		var arg := ""
		var kha := ""
		for id in av._records.get("npc", {}):
			var r: Dictionary = av.record("npc", id)
			var ra := String(r.get("race", "")).to_lower()
			if ra == "argonian" and arg.is_empty(): arg = id
			if ra == "khajiit" and kha.is_empty(): kha = id
		var a: Node3D = av.build_npc(arg)
		var k: Node3D = av.build_npc(kha)
		check(_sig(a, "swimrunforward") != _sig(k, "swimrunforward") and _sig(a, "swimwalkforward") != _sig(k, "swimwalkforward"), "Argonianin pływa inaczej niż Khajiit")
		check(_sig(a, "swimrunforward") == _sig_file(av, a, av.ARGONIAN_SWIM, "swimrunforward"), "klucze z xargonian_swimkna")
		check(_sig(a, "walkforward") == _sig(k, "walkforward") and _sig(a, "walkforward") != 0, "pozostałe grupy wspólne")
		var d: Node3D = av.build_npc("redguard dancer girl")
		check(absf(_len(d, "idle9") - _clip(av, "meshes/xanim_dancinggirl.anim.json", "idle9")) < 0.05 and _len(d, "idle9") > 14.0, "tancerka: idle9 z własnego modelu (%.2f s)" % _len(d, "idle9"))
		for n in [a, k, d]:
			n.free()
	print("RESULT ", JSON.stringify({"test": "npc_anim_sources", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
