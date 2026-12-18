extends SceneTree
## Etap 10 (roadmapa 1.6): model pierwszej osoby jak NpcAnimation OpenMW 0.51 – własne pole widzenia
## ([Camera] first person field of view, OverrideFieldOfViewCallback) i głębia ściśnięta przed resztą sceny
## (DepthClearCallback) na wszystkich materiałach rąk, broni, poświaty i efektów dodanych później; model trzeciej
## osoby bez zmian.
## godot --headless --path godot -s res://tests/test_first_person.gd -- --data=WYNIKI(aktorzy) --pos=2300,2400,900 --scripts=0

const FirstPerson := preload("res://scripts/mw/mw_first_person.gd")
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

## [liczba powierzchni, z parametrami 1st, z FOV fov]
func _stats(node: Node, fov: float) -> Array:
	var tot := 0
	var ok := 0
	var with_fov := 0
	for g in node.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m == null:
				continue
			tot += 1
			var want_clip: float = FirstPerson.Z_CLIP_EFFECT if FirstPerson.is_effect(mi, node) else FirstPerson.Z_CLIP
			if m is BaseMaterial3D and (m as BaseMaterial3D).use_z_clip_scale and is_equal_approx((m as BaseMaterial3D).z_clip_scale, want_clip):
				ok += 1
				if (m as BaseMaterial3D).use_fov_override and is_equal_approx((m as BaseMaterial3D).fov_override, fov):
					with_fov += 1
	return [tot, ok, with_fov]

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var pb = main.player_body
	check(pb != null, "postać gracza")
	if pb == null:
		_end()
		return
	if pb.fp_model == null:
		# dane testowe bez szkieletu xbase_anim.1st – zastępczy model 1st (ręce z dwoma powierzchniami)
		var fm := Node3D.new()
		fm.name = "FirstPerson"
		var hands := MeshInstance3D.new()
		var am := ArrayMesh.new()
		for i in 2:
			var bm0 := BoxMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bm0.get_mesh_arrays())
			am.surface_set_material(i, StandardMaterial3D.new())
		hands.mesh = am
		fm.add_child(hands)
		pb.actor.add_child(fm)
		pb.fp_model = fm
		pb._fp_dirty = true
	await _frames(2)
	var st := _stats(pb.fp_model, 60.0)
	check(int(st[0]) > 0 and st[0] == st[1] and st[1] == st[2], "ręce 1st: FOV 60 i ściśnięta głębia na wszystkich powierzchniach (%s)" % str(st))
	check(FirstPerson.is_applied(pb.fp_model.find_children("*", "MeshInstance3D", true, false)[0].get_active_material(0), 60.0), "znacznik mw_fp")
	if pb.model != null:
		var st3 := _stats(pb.model, 60.0)
		check(int(st3[0]) > 0 and int(st3[1]) == 0, "model trzeciej osoby bez zmian (%s)" % str(st3))
	# materiał współdzielony – oryginał nietknięty
	var shared := StandardMaterial3D.new()
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.surface_set_material(0, shared)
	box.name = "LateItem"
	pb.fp_model.add_child(box)                   # węzeł dodany później (np. strzała, efekt czaru)
	await _frames(2)
	var bm := box.get_active_material(0) as BaseMaterial3D
	check(bm != shared and bm.use_z_clip_scale and bm.use_fov_override, "węzeł dodany później dostaje parametry 1st")
	check(not shared.use_z_clip_scale and not shared.use_fov_override, "współdzielony materiał bez zmian")
	# efekt na kości modelu 1st (przyczep „Vfx_…”) i cząsteczki: słabsze ściśnięcie głębi – za dłońmi, przed światem
	# (RenderBin_FirstPerson OpenMW: ręce przykrywają efekty w całości)
	var vfx_ba := Node3D.new()
	vfx_ba.name = "Vfx_Bip01_L_Hand"
	pb.fp_model.add_child(vfx_ba)
	var fxm := MeshInstance3D.new()
	fxm.mesh = BoxMesh.new()
	fxm.mesh.surface_set_material(0, StandardMaterial3D.new())
	vfx_ba.add_child(fxm)
	var cpp := CPUParticles3D.new()
	var cq := QuadMesh.new()
	cq.material = StandardMaterial3D.new()
	cpp.mesh = cq
	pb.fp_model.add_child(cpp)
	await _frames(2)
	var fxmat := fxm.get_active_material(0) as BaseMaterial3D
	var cpm := cpp.material_override as BaseMaterial3D
	check(fxmat != null and is_equal_approx(fxmat.z_clip_scale, FirstPerson.Z_CLIP_EFFECT)
		and cpm != null and is_equal_approx(cpm.z_clip_scale, FirstPerson.Z_CLIP_EFFECT)
		and FirstPerson.Z_CLIP_EFFECT > FirstPerson.Z_CLIP,
		"efekty 1st za dłońmi: z_clip %s / %s (ręce %s)" % [fxmat.z_clip_scale if fxmat else -1.0, cpm.z_clip_scale if cpm else -1.0, FirstPerson.Z_CLIP])
	check(is_equal_approx(bm.z_clip_scale, FirstPerson.Z_CLIP), "zwykły węzeł 1st z pełnym ściśnięciem")
	# następne przejście (poświata zaklęcia) – parametry w shaderze
	var arr := Texture2DArray.new()
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	arr.create_from_images([img])
	Glow._array = arr
	Glow._array_root = "<test>"
	var bare := StandardMaterial3D.new()
	var plain := MeshInstance3D.new()
	plain.mesh = BoxMesh.new()
	plain.mesh.surface_set_material(0, bare)
	Glow.apply(plain, Color(1, 0, 0), "<test>")             # poświata przed dodaniem do modelu 1st
	pb.fp_model.add_child(plain)
	var after := MeshInstance3D.new()
	after.mesh = BoxMesh.new()
	after.mesh.surface_set_material(0, StandardMaterial3D.new())
	pb.fp_model.add_child(after)
	await _frames(2)
	Glow.apply(after, Color(0, 1, 0), "<test>")             # poświata na materiale już ustawionym
	for mi in [plain, after]:
		var m := (mi as MeshInstance3D).get_active_material(0)
		var g: Material = m.next_pass
		check(g is ShaderMaterial and g.has_meta("mw_glow"), "poświata (%s)" % mi.name)
		if g is ShaderMaterial:
			check(is_equal_approx(float((g as ShaderMaterial).get_shader_parameter("fp_clip")), FirstPerson.Z_CLIP)
				and is_equal_approx(float((g as ShaderMaterial).get_shader_parameter("fp_fov")), 60.0),
				"poświata z FOV 1st i ściśniętą głębią (%s)" % mi.name)
	var code: String = Glow._shader(false).code
	check(code.contains("Z_CLIP_SCALE = fp_clip") and code.contains("fp_fov * PI / 360.0"), "shader poświaty z Z_CLIP_SCALE i FOV")
	# ustawienie first_person_fov
	main.settings["first_person_fov"] = 75
	pb.apply_first_person()
	await _frames(1)
	var st2 := _stats(pb.fp_model, 75.0)
	check(int(st2[0]) > 0 and st2[0] == st2[2], "first_person_fov = 75 (%s)" % str(st2))
	main.settings["first_person_fov"] = 500
	check(is_equal_approx(pb.first_person_fov(), 179.0), "FOV przycięte do 179 jak makeClampSanitizerFloat")
	main.settings.erase("first_person_fov")
	check(is_equal_approx(pb.first_person_fov(), 60.0), "domyślnie 60")
	_end()

func _end() -> void:
	print("RESULT ", JSON.stringify({"test": "first_person", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
