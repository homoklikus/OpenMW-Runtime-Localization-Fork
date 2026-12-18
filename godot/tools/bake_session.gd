extends Node
## Wypiekanie wybranych modeli uruchamiane przez MCP Godota (godot_run_start ze sceną res://tools/bake_session.tscn,
## bez argumentów wiersza poleceń). Konfiguracja: res://tools/bake_config.json (lokalna, poza repozytorium):
## {"data": katalog danych z konwertera, "files": [ścieżki GLB względem data] lub "list": plik z listą,
##  "compress": "s3tc"}. Wynik: wiersz BAKE z liczbą modeli i tekstur, kod wyjścia 0 bez błędów.

func _ready() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/bake_config.json"))
	if not cfg is Dictionary:
		push_error("MWGODOT_BAKE brak res://tools/bake_config.json")
		get_tree().quit(2)
		return
	var data := str(cfg.get("data", ""))
	var files: Array[String] = []
	for f in cfg.get("files", []):
		files.append(str(f))
	if cfg.has("list"):
		for line in FileAccess.get_file_as_string(str(cfg.list)).split("\n"):
			if line.strip_edges() != "":
				files.append(line.strip_edges())
	if files.is_empty():
		push_error("MWGODOT_BAKE pusta lista modeli")
		get_tree().quit(2)
		return
	var stats := preload("res://scripts/mw/mw_baker.gd").new().bake(data, data.path_join("baked"), str(cfg.get("compress", "s3tc")), files.duplicate())
	print("BAKE ", JSON.stringify(stats))
	var bad := 0
	if bool(cfg.get("verify", true)):
		bad = _verify(data, files)
	get_tree().quit(0 if stats.failed == 0 and bad == 0 else 1)

## Zgodność sceny wypieczonej z modelem z GLB po wczytaniu przez grę (MWModelCache, w tym odświeżenie cząsteczek
## scen wypieczonych): drzewo węzłów, transformacje, siatki, materiały (bez tekstur – w scenie skompresowane),
## parametry systemów cząsteczek. Wiersz MWGODOT_BAKE_VERIFY na model z różnicami, na końcu podsumowanie.
func _verify(data: String, files: Array[String]) -> int:
	var glb := MWModelCache.new(data)
	glb.use_baked = false
	var scn := MWModelCache.new(data)
	scn.use_baked = true
	var bad := 0
	for rel in files:
		var a: Node = glb.instantiate(rel)
		var b: Node = scn.instantiate(rel)
		if a == null or b == null:
			print("MWGODOT_BAKE_VERIFY ", JSON.stringify({"model": rel, "error": "nie wczytano"}))
			bad += 1
			continue
		var da := _describe(a)
		var db := _describe(b)
		var diff := []
		for k in da.keys():
			if not db.has(k):
				diff.append("brak w scenie: " + k)
			elif str(da[k]) != str(db[k]):
				diff.append(k + ": " + str(da[k]).left(120) + " ≠ " + str(db[k]).left(120))
		for k in db.keys():
			if not da.has(k):
				diff.append("nadmiarowy w scenie: " + k)
		if not diff.is_empty():
			bad += 1
			print("MWGODOT_BAKE_VERIFY ", JSON.stringify({"model": rel, "diff": diff.slice(0, 8), "n": diff.size()}))
		a.free()
		b.free()
	print("MWGODOT_BAKE_VERIFY_END ", JSON.stringify({"models": files.size(), "different": bad}))
	return bad

func _describe(root: Node) -> Dictionary:
	var d := {}
	for n in [root] + root.find_children("*", "", true, false):
		var path := String(root.get_path_to(n))
		# nazwy węzłów tworzonych przy wczytaniu (CPUParticles3D bez nazwy) różnią się numerem – klasa i rodzic
		if String(n.name).begins_with("@"):
			path = String(root.get_path_to(n.get_parent())) + "/@" + n.get_class()
		var e := {"class": n.get_class()}
		if n is Node3D:
			var t: Transform3D = (n as Node3D).transform
			e["xf"] = [snappedf(t.origin.x, 0.0001), snappedf(t.origin.y, 0.0001), snappedf(t.origin.z, 0.0001),
				snappedf(t.basis.x.x, 0.0001), snappedf(t.basis.y.y, 0.0001), snappedf(t.basis.z.z, 0.0001)]
			e["vis"] = (n as Node3D).visible
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var m := (n as MeshInstance3D).mesh
			e["surf"] = m.get_surface_count()
			e["aabb"] = str(m.get_aabb().size.snappedf(0.001))
			var mats := []
			for i in m.get_surface_count():
				mats.append(_mat(m.surface_get_material(i)))
				mats.append(_mat((n as MeshInstance3D).get_surface_override_material(i)))
			e["mat"] = mats
		if n is CPUParticles3D:
			var c := n as CPUParticles3D
			e["cp"] = [c.amount, snappedf(c.lifetime, 0.0001), snappedf(c.preprocess, 0.0001), c.local_coords,
				snappedf(c.initial_velocity_min, 0.0001), snappedf(c.initial_velocity_max, 0.0001), snappedf(c.spread, 0.01),
				str(c.gravity.snappedf(0.0001)), snappedf(c.scale_amount_min, 0.0001), c.emitting,
				str(c.emission_box_extents.snappedf(0.0001))]
			if c.mesh != null:
				e["cpmat"] = _mat(c.mesh.surface_get_material(0))
		for k in ["mw_particles", "mw_override_fx"]:
			if n.has_meta(k):
				e[k] = str(n.get_meta(k)).length()
		d[path] = e
	return d

func _mat(m: Material) -> String:
	if m == null:
		return "-"
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return "%s|%s|%s|%d|%d|%s|%s" % [b.get_class(), b.albedo_color, b.emission, b.transparency, b.blend_mode,
			b.cull_mode, b.albedo_texture != null]
	if m is ShaderMaterial:
		return "shader|" + str((m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader else "")
	return m.get_class()
