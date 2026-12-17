extends SceneTree
## Etap 10 (roadmapa 1.7): poświata zaklętych przedmiotów jak OpenMW 0.51 (addEnchantedGlow, GlowUpdater):
## 32 tekstury caust (16 klatek/s), kolor pierwszego efektu zaklęcia, drugi przebieg addytywny z mapą sferyczną,
## przezroczystość materiału bazowego, bez nakładania drugi raz, poświata czasowa (addSpellCastGlow 1,5 s),
## części zaklętego ekwipunku NPC i zaklęte przedmioty w świecie. Tekstury caust tworzone w teście (dane testowe
## ich nie mają).
## godot --headless --path godot -s res://tests/test_glow.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const Glow := preload("res://scripts/mw/mw_glow.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _mesh(mode: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	m.transparency = mode
	m.alpha_scissor_threshold = 0.3
	bm.material = m
	mi.mesh = bm
	return mi

func _glow_of(mi: MeshInstance3D) -> ShaderMaterial:
	var mat := mi.get_surface_override_material(0)
	while mat != null:
		if mat.has_meta("mw_glow"):
			return mat
		mat = mat.next_pass
	return null

func _run() -> void:
	var tmp := OS.get_temp_dir().path_join("mwglow_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(tmp.path_join("textures/magicitem"))
	for i in 32:
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(i / 31.0, 0.5, 0.25))
		img.save_png(tmp.path_join("textures/magicitem/caust%02d.png" % i))
	MWModelCache.base_roots.append(tmp)
	var arr := Glow.textures("/nonexistent")
	check(arr != null and arr.get_layers() == 32, "32 tekstury caust (glowTextureNames)")
	# kolor zaklęcia
	var recs := {"enchantment": {"e1": {"effects": [{"effect": 14}, {"effect": 15}]}, "e0": {"effects": []}},
		"magiceffect": {"14": {"color": [255, 128, 0]}}}
	var fn := func(file: String, id: String) -> Dictionary: return recs.get(file, {}).get(id, {})
	check(Glow.enchantment_color({}, fn) == null, "bez zaklęcia – bez poświaty")
	check((Glow.enchantment_color({"enchant": "E1"}, fn) as Color).is_equal_approx(Color8(255, 128, 0)), "kolor pierwszego efektu zaklęcia")
	check((Glow.enchantment_color({"enchant": "e0"}, fn) as Color).is_equal_approx(Color(1, 1, 1)), "zaklęcie bez efektów – biel")
	# materiał
	var holder := Node3D.new()
	root.add_child(holder)
	var a := _mesh(BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	var b := _mesh(BaseMaterial3D.TRANSPARENCY_ALPHA)
	var c := _mesh(BaseMaterial3D.TRANSPARENCY_DISABLED)
	holder.add_child(a)
	holder.add_child(b)
	holder.add_child(c)
	check(Glow.apply(holder, Color(1, 0, 0), "/nonexistent") == 3, "poświata na każdej powierzchni")
	var ga := _glow_of(a)
	check(ga != null and ga.shader.code.contains("blend_add") and ga.shader.code.contains("unshaded"), "drugi przebieg addytywny, bez oświetlenia")
	check(ga.shader.code.contains("TIME * 16.0") and ga.shader.code.contains("r.z + 1.0"), "16 klatek/s, mapa sferyczna (objects.vert)")
	check(int(ga.get_shader_parameter("alpha_mode")) == 1 and is_equal_approx(float(ga.get_shader_parameter("scissor")), 0.3), "test alfa materiału bazowego")
	check(int(_glow_of(b).get_shader_parameter("alpha_mode")) == 2 and int(_glow_of(c).get_shader_parameter("alpha_mode")) == 0, "mieszanie alfa / nieprzezroczysty")
	check((ga.get_shader_parameter("glow_color") as Color).is_equal_approx(Color(1, 0, 0)), "kolor poświaty")
	check(a.get_surface_override_material(0) != a.mesh.surface_get_material(0), "materiał bazowy nie jest zmieniany (kopia)")
	Glow.apply(holder, Color(0, 1, 0), "/nonexistent")
	check(Glow.count(holder) == 3 and (_glow_of(a).get_shader_parameter("glow_color") as Color).is_equal_approx(Color(0, 1, 0)), "ponowna poświata zastępuje, nie dokłada")
	Glow.remove(holder)
	check(Glow.count(holder) == 0, "removeTexture")
	# materiał bazowy MWLit (etap 2 oświetlenia – postacie i ekwipunek): tekstura, test alfa, strona, pierwsza osoba
	var MWLit := preload("res://scripts/mw/mw_lit.gd")
	var lm := _mesh(BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	var lbm := lm.mesh.surface_get_material(0) as StandardMaterial3D
	lbm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lsm := MWLit.from_material(lbm, {}, false, false)
	lsm.set_shader_parameter("fp_clip", 0.5)
	lsm.set_shader_parameter("fp_fov", 55.0)
	lsm.set_meta("mw_fp", [55.0, 0.5])
	(lm.mesh as BoxMesh).material = lsm
	holder.add_child(lm)
	check(MWLit.albedo_texture(lsm) == lbm.albedo_texture, "MWLit: tekstura bazowa (albedo_texture)")
	Glow.apply(lm, Color(1, 0, 0), "/nonexistent")
	var gl := _glow_of(lm)
	check(gl != null and gl.get_shader_parameter("base_tex") == lbm.albedo_texture and int(gl.get_shader_parameter("alpha_mode")) == 1
		and is_equal_approx(float(gl.get_shader_parameter("scissor")), 0.3), "poświata na MWLit: tekstura i test alfa materiału")
	check(gl != null and gl.shader.code.contains("cull_disabled") and is_equal_approx(float(gl.get_shader_parameter("fp_fov")), 55.0),
		"poświata na MWLit: obie strony, FOV pierwszej osoby")
	Glow.remove(holder)
	lm.free()
	# MWLit obejmuje wszystkie modele poza efektami i niebem (EXCLUDED)
	var old_mode: String = MWLit.mode
	var old_only: PackedStringArray = MWLit.only_models
	MWLit.mode = "openmw"
	MWLit.only_models = PackedStringArray()
	check(MWLit.enabled_for("meshes/b/b_n_dark elf_m_head_01.glb") and MWLit.enabled_for("meshes/r/mudcrab.glb")
		and MWLit.enabled_for("meshes/a/a_iron_cuirass.glb") and MWLit.enabled_for("meshes/w/w_dagger_iron.glb"),
		"MWLit: postacie, stworzenia, pancerze, broń")
	check(not MWLit.enabled_for("meshes/e/magic_cast_dst.glb") and not MWLit.enabled_for("meshes/sky_night_02.glb"),
		"MWLit: bez efektów zaklęć i modeli nieba")
	MWLit.mode = old_mode
	MWLit.only_models = old_only
	Glow.apply(holder, Color(0, 0, 1), "/nonexistent", 0.2)
	check(Glow.count(holder) == 3, "poświata czasowa nałożona")
	await create_timer(0.4).timeout
	check(Glow.count(holder) == 0, "poświata czasowa znika po czasie")
	# gra: ekwipunek NPC i przedmiot w świecie
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var av = main.builder.actors
	var npc: Dictionary = av.record("npc", "synth_guard")
	var cuir: Dictionary = av.record("armor", "synth_cuirass").duplicate(true)
	cuir["enchant"] = "synth_ench_dagger"
	var model: Node3D = av.build_npc_rec(npc, "synth_guard", 0, "", {1: {"kind": "armor", "rec": cuir}})
	var g3 = av.last_glow.get(3)
	check(model != null and av.last_glow.has(3), "zaklęty napierśnik: część z kolorem poświaty (%s)" % str(av.last_glow))
	check(model != null and Glow.count(model) > 0, "poświata na części zaklętego ekwipunku")
	var plain: Node3D = av.build_npc_rec(npc, "synth_guard", 0, "", {1: {"kind": "armor", "rec": av.record("armor", "synth_cuirass")}})
	check(plain != null and Glow.count(plain) == 0, "niezaklęty ekwipunek bez poświaty")
	var ench: Dictionary = av.record("enchantment", "synth_ench_dagger")
	var mg: Dictionary = av.record("magiceffect", str(int(ench.effects[0].effect)))
	var col: Array = mg.get("color", [255, 255, 255])
	check(g3 is Color and (g3 as Color).is_equal_approx(Color8(int(col[0]), int(col[1]), int(col[2]))), "kolor efektu zaklęcia (%s)" % str(g3))
	model.free()
	plain.free()
	# lot pocisku broni: oś modelu wzdłuż prędkości bez przechyłu (lookAt)
	var pn := Node3D.new()
	main.add_child(pn)
	main._orient_projectile(pn, Vector3(3, 0, 0))
	check((-pn.global_basis.z).is_equal_approx(Vector3(1, 0, 0)) and pn.global_basis.y.is_equal_approx(Vector3.UP), "pocisk: przód wzdłuż prędkości, góra pionowo")
	main._orient_projectile(pn, Vector3(0, 2, 0))
	check((-pn.global_basis.z).is_equal_approx(Vector3.UP) and pn.global_basis.y.is_equal_approx(Vector3(0, 0, 1)), "pocisk pionowo w górę (right = X)")
	main._orient_projectile(pn, Vector3(0, -2, 0))
	check((-pn.global_basis.z).is_equal_approx(Vector3.DOWN) and pn.global_basis.y.is_equal_approx(Vector3(0, 0, -1)), "pocisk pionowo w dół")
	pn.free()
	print("RESULT ", JSON.stringify({"test": "glow", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
