extends SceneTree
## Wypieczone sceny vs GLB: ta sama struktura, tekstury skompresowane, czas wczytania.
## godot --headless --path godot -s res://tests/test_bake.gd -- --data=WYNIKI   (po tools/bake_models.gd)

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func count(n: Node, cls: String) -> int:
	return n.find_children("*", cls, true, false).size()

func _init() -> void:
	var data := arg("data")
	var fails := []
	var rep := {}
	var models := ["meshes/synth/test_hut.glb", "meshes/synth/test_windmill.glb", "meshes/synth/test_skinned.glb",
		"meshes/synth/hard_controllers.glb", "meshes/synth/hard_particles.glb", "meshes/synth/hard_nodes.glb"]
	# limit wczytań w tle: przy prefetch_concurrency = 1 najwyżej jedno żądanie w toku, reszta czeka w kolejce
	# (przed pierwszym wczytaniem – sceny jeszcze nie w pamięci ResourceLoadera)
	var cq := MWModelCache.new(data)
	cq.prefetch_concurrency = 1
	var nq := 0
	for m in models:
		if cq.prefetch(m):
			nq += 1
	var inflight := 0
	for g in cq._pending:
		if ResourceLoader.load_threaded_get_status(String(cq._pending[g])) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			inflight += 1
	if nq < 2 or inflight > 1 or cq.pending_count() != nq:
		fails.append("limit wczytań w tle: zlecone %d, w toku %d, oczekujące %d" % [nq, inflight, cq.pending_count()])
	for m in models:
		if cq.get_scene(m) == null:
			fails.append("prefetch z kolejką: brak sceny %s" % m)
	if cq.pending_count() != 0:
		fails.append("prefetch z kolejką: oczekujące po odbiorze %d" % cq.pending_count())
	rep["prefetch_queue"] = {"requested": nq, "received_from_thread": cq.stats.get("prefetched", 0)}
	var times := {"glb": 0.0, "baked": 0.0}
	for pass_name in ["glb", "baked"]:
		var c := MWModelCache.new(data)
		c.use_baked = pass_name == "baked"
		var t0 := Time.get_ticks_usec()
		for m in models:
			c.get_scene(m)
		times[pass_name] = (Time.get_ticks_usec() - t0) / 1000.0
		rep[pass_name + "_stats"] = c.stats
	for m in models:
		var a := MWModelCache.new(data)
		a.use_baked = false
		var b := MWModelCache.new(data)
		var na := a.instantiate(m)
		var nb := b.instantiate(m)
		for cls in ["MeshInstance3D", "AnimationPlayer", "CPUParticles3D", "StaticBody3D", "Skeleton3D"]:
			if count(na, cls) != count(nb, cls):
				fails.append("%s: różna liczba %s (%d vs %d)" % [m, cls, count(na, cls), count(nb, cls)])
		na.free()
		nb.free()
	var hut := MWModelCache.new(data).instantiate("meshes/synth/test_hut.glb")
	root.add_child(hut)
	var compressed := 0
	for mi in hut.find_children("*", "MeshInstance3D", true, false):
		var mat = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if mat is BaseMaterial3D and mat.albedo_texture is PortableCompressedTexture2D:
			compressed += 1
	if compressed < 3:
		fails.append("tekstury wypieczone nieskompresowane (%d)" % compressed)
	if rep["baked_stats"].get("baked", 0) != models.size():
		fails.append("nie wszystkie modele z baked/ (%s)" % str(rep["baked_stats"]))
	# sceny wypieczone nie zgłaszają błędów „brak pliku” (wcześniej każda wczytana z baked/)
	var cb := MWModelCache.new(data)
	for m in models:
		cb.get_scene(m)
	if not cb.errors.is_empty():
		fails.append("błędy przy scenach wypieczonych: %s" % str(cb.errors))
	# wczytywanie w tle (prefetch, [Cells] preload): żądanie w wątkach, odbiór przez get_scene – ta sama scena
	var cp := MWModelCache.new(data)
	var req := 0
	for m in models:
		if cp.prefetch(m):
			req += 1
	var same := true
	for m in models:
		var ps := cp.get_scene(m)
		var ref := cb.get_scene(m)
		if ps == null or ref == null:
			same = false
			continue
		var na := ps.instantiate()
		var nb := ref.instantiate()
		for cls in ["MeshInstance3D", "AnimationPlayer", "CPUParticles3D", "StaticBody3D", "Skeleton3D"]:
			if count(na, cls) != count(nb, cls):
				same = false
		na.free()
		nb.free()
	if cp.pending_count() != 0 or not same or not cp.errors.is_empty():
		fails.append("prefetch: oczekujące %d, zgodność %s, błędy %s" % [cp.pending_count(), same, str(cp.errors)])
	if req < 1 or int(cp.stats.get("prefetched", 0)) != req:
		fails.append("prefetch: żądania %d, odebrane %d" % [req, int(cp.stats.get("prefetched", 0))])
	if cp.prefetch(models[0]):
		fails.append("prefetch modelu już w pamięci podręcznej")
	rep["prefetch_requested"] = req
	rep["prefetched"] = cp.stats.get("prefetched", 0)
	rep["load_ms"] = times
	rep["compressed_textures_hut"] = compressed
	print("RESULT ", JSON.stringify({"failures": fails, "report": rep}))
	quit(0 if fails.is_empty() else 1)
