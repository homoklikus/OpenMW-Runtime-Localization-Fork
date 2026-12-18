extends SceneTree
## Etap 11: [Game] use additional anim sources (Animation::loadAdditionalAnimations) – po „meshes/xbase_anim.kf”
## pliki .kf z „animations/xbase_anim/” (dane syntetyczne: synth_extra/idle20.kf – Idle z amplitudą kręgosłupa 20°
## zamiast 8°). Wyłączone (domyślnie, jak OpenMW) – bazowa bezczynność; włączone – grupa z dodatkowego źródła.
## godot --headless --path godot -s res://tests/test_additional_anims.gd -- --data=WYNIKI_AKTORÓW

const ActorVisual := preload("res://scripts/mw/mw_actor_visual.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return ""

## Kąt (°) obrotu kręgosłupa w pierwszym kluczu animacji „idle” męskiego NPC (oś X – kołysanie ±amp).
func _spine_amp(data: String, extra: bool) -> float:
	ActorVisual.use_additional_anim_sources = extra
	var db := MWWorldDB.new(data)
	var models := MWModelCache.new(data)
	var builder := MWCellBuilder.new(db, models)
	builder.state = load("res://scripts/mw/mw_game_state.gd").new()
	builder.state.seed = 1234
	builder.actors.anim_cache = false
	var cell := builder.build_cell("ext:0,0")
	root.add_child(cell)
	var out := NAN
	for r in cell.get_node("Refs").get_children():
		if r.get_meta("mw_actor", "") != "npc" or String(r.get_meta("mw_base", "")) != "synth_villager":
			continue
		var ap := r.find_child("MWAnimations", true, false) as AnimationPlayer
		if ap == null or not ap.has_animation("idle"):
			break
		var a := ap.get_animation("idle")
		for t in a.get_track_count():
			if String(a.track_get_path(t)).ends_with("Bip01 Spine") and a.track_get_type(t) == Animation.TYPE_ROTATION_3D \
					and a.track_get_key_count(t) > 0:
				var q: Quaternion = a.track_get_key_value(t, 0)
				out = rad_to_deg(q.get_angle())
				break
	cell.queue_free()
	return out

func _initialize() -> void:
	var data := arg("data")
	var idx = JSON.parse_string(FileAccess.get_file_as_string(MWWorldDB.world_path(data, "records/index.json")))
	var add: Dictionary = idx.get("additional_anims", {}) if idx is Dictionary else {}
	check(add.get("meshes/xbase_anim.anim.json", []) == ["animations/xbase_anim/synth_extra/idle20.anim.json"],
			"konwerter: indeks dodatkowych źródeł (%s)" % [add])
	check(FileAccess.file_exists(data.path_join("animations/xbase_anim/synth_extra/idle20.anim.json")),
			"konwerter: animations/…/idle20.kf skonwertowany")
	var off := _spine_amp(data, false)
	var on := _spine_amp(data, true)
	check(absf(off - 8.0) < 0.5, "wyłączone: bazowa bezczynność (kręgosłup %.2f°, oczekiwane 8°)" % off)
	check(absf(on - 20.0) < 0.5, "włączone: Idle z dodatkowego źródła (kręgosłup %.2f°, oczekiwane 20°)" % on)
	# profil z modami: katalog profilu bez zasobów (tylko świat) + katalog bazy – animacje i tekstury interfejsu z bazy
	var prof := arg("profile")
	if not prof.is_empty():
		MWModelCache.base_roots = PackedStringArray([data])
		var pon := _spine_amp(prof, true)
		check(absf(pon - 20.0) < 0.5, "profil bez zasobów: animacje (z dodatkowymi) z katalogu bazy (%.2f°)" % pon)
		var rel := ""
		for d in ["textures", "icons"]:
			var da := DirAccess.open(data.path_join(d))
			if da != null:
				for f in da.get_files():
					if f.ends_with(".png"):
						rel = d.path_join(f)
						break
			if not rel.is_empty():
				break
		check(not rel.is_empty() and not FileAccess.file_exists(prof.path_join(rel)), "tekstura tylko w bazie (%s)" % rel)
		var p: String = MWModelCache.resolve_root(prof, rel).path_join(rel)
		check(p == data.path_join(rel), "MWModelCache.resolve_root: tekstura z bazy (%s)" % p)
		MWModelCache.base_roots = PackedStringArray()
	ActorVisual.use_additional_anim_sources = false
	print("RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
