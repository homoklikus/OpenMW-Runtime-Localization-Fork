extends SceneTree
## Etap 11C: teren przygotowany w wątku (MWTerrain.preload_async) = teren budowany od razu: siatka, kolizja, warstwy;
## zmienione wysokości unieważniają przygotowany wynik.
## godot --headless --path godot -s res://tests/test_terrain_preload.gd -- --data=<katalog konwersji>

func _init() -> void:
	var fails := []
	var data := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--data="):
			data = a.trim_prefix("--data=")
	var n := 0
	for f in DirAccess.get_files_at(data.path_join("world/terrain")):
		if not f.ends_with(".json") or n >= 6:
			continue
		var t = JSON.parse_string(FileAccess.get_file_as_string(data.path_join("world/terrain").path_join(f)))
		if not t is Dictionary or t.get("heights_f32_b64") == null:
			continue
		n += 1
		MWTerrain._array_cache.clear()
		var a := MWTerrain.build(t, data)
		var tex_a = MWTerrain._array_cache.values()[0]
		MWTerrain._array_cache.clear()
		MWTerrain.preload_async(t, data)
		if MWTerrain._jobs.size() != 1:
			fails.append(f + ": brak zadania")
		var b := MWTerrain.build(t, data)
		if not MWTerrain._jobs.is_empty():
			fails.append(f + ": zadanie nieodebrane")
		var ma: ArrayMesh = a.get_node("Mesh").mesh
		var mb: ArrayMesh = b.get_node("Mesh").mesh
		if ma.surface_get_arrays(0) != mb.surface_get_arrays(0) or a.position != b.position:
			fails.append(f + ": siatka")
		var shape: ConcavePolygonShape3D = b.get_node("Collision").get_child(0).shape
		# create_trimesh_shape zaokrągla wierzchołki (TriangleMesh, do 0,0001 j.) – te same trójkąty w tej samej
		# kolejności z tolerancją 0,1 mm
		var fa := shape.get_faces()
		var fb := ma.create_trimesh_shape().get_faces()
		var same := fa.size() == fb.size()
		for i in mini(fa.size(), fb.size()):
			same = same and fa[i].distance_to(fb[i]) < 0.0001
		if not same:
			fails.append(f + ": kolizja inna niż create_trimesh_shape")
		var tex_b = MWTerrain._array_cache.values()[0]
		if tex_a.get_layers() != tex_b.get_layers():
			fails.append(f + ": warstwy")
		# zmiana wysokości po zleceniu
		MWTerrain.preload_async(t, data)
		var t2: Dictionary = t.duplicate()
		var h := Marshalls.base64_to_raw(t["heights_f32_b64"]).to_float32_array()
		h[0] += 5.0
		t2["heights_f32_b64"] = Marshalls.raw_to_base64(h.to_byte_array())
		var c := MWTerrain.build(t2, data)
		var v: PackedVector3Array = (c.get_node("Mesh").mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if not is_equal_approx(v[0].y, h[0]):
			fails.append(f + ": stary wynik po zmianie wysokości")
		for x in [a, b, c]:
			x.free()
	if n == 0:
		fails.append("brak plików terenu")
	MWTerrain.finish_jobs()
	MWTerrain._array_cache.clear()
	for f in fails:
		printerr("FAIL: ", f)
	print("RESULT ", JSON.stringify({"test": "terrain_preload", "cells": n, "failures": fails}))
	quit(1 if fails.size() > 0 else 0)
