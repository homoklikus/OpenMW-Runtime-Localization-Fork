extends "res://tools/mod_tour.gd"
## Pomiar wydajności w wybranych miejscach (porównanie z oryginalnym OpenMW – tools/perf_openmw): po wczytaniu komórki
## odczekanie i pomiar długości klatek oraz czasu procesora (wątek główny i cały proces, /proc/self – niezależny od
## czekania na procesor zajęty przez inne programy).
## godot --path godot -s res://tools/city_perf.gd -- --data=… --tour-file=lista.txt [--settle=12] [--measure=20]
##   lista: „ext:x,y” albo „pos:x,y,z,kąt°” (jednostki Morrowinda, kąt Z jak w grze)
## Wynik: MWGODOT_CITY {json} na miejsce.

func _cpu(path: String) -> float:                 # ms
	var f := FileAccess.open(path, FileAccess.READ)
	return float(f.get_line().split(" ")[0]) / 1e6 if f != null else 0.0

func _cpu_all() -> float:
	var s := 0.0
	for t in DirAccess.get_directories_at("/proc/self/task"):
		s += _cpu("/proc/self/task/%s/schedstat" % t)
	return s

func _visit(line: String, _secs: float) -> Dictionary:
	var key := line.get_slice(" ", 1) if line.contains(" pos:") else line       # „nazwa pos:…” albo samo miejsce
	var where := key
	var pos := PackedStringArray()
	if key.begins_with("pos:"):
		pos = key.substr(4).split(",")
		where = "ext:%d,%d" % [floori(float(pos[0]) / 8192.0), floori(float(pos[1]) / 8192.0)]
	var r: Dictionary = await super(where, float(main.arg("settle", "12")))
	if pos.size() >= 4:
		main.envr.game_hour = 12.0                       # południe i czyste niebo – jak w tools/perf_openmw
		main.console.execute('ChangeWeather "%s" 0' % main.current_region)
		await process_frame
		main.player.global_position = MWCoords.mw_to_godot(Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
		main.player.rotation.y = -deg_to_rad(float(pos[3]))
		main.player.velocity = Vector3.ZERO
		var tw := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tw < 4000:
			await process_frame
	var pid := OS.get_process_id()
	var mainp := "/proc/self/task/%d/schedstat" % pid
	var fr := []
	var t0 := Time.get_ticks_usec()
	var c0 := _cpu(mainp)
	var a0 := _cpu_all()
	var last := t0
	# --gpu=1: czas karty i wątku rysującego (pomiar widoku Godota)
	var gpu: bool = str(main.arg("gpu", "0")) != "0"
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, gpu)
	var gsum := [0.0, 0.0, 0.0]
	var secs := float(main.arg("measure", "20"))
	while last - t0 < secs * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		fr.append((now - last) / 1000.0)
		last = now
		if gpu:
			gsum[0] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			gsum[1] += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			gsum[2] += RenderingServer.get_frame_setup_time_cpu()
	var n := fr.size()
	var c1 := _cpu(mainp)
	var a1 := _cpu_all()
	fr.sort()
	var out := {"cell": line.get_slice(" ", 0) if line.contains(" pos:") else line, "actors": r.get("actors", 0), "frames": n, "fps": snappedf(n * 1e6 / (last - t0), 0.1),
		"p25": snappedf(fr[n / 4], 0.01), "p50": snappedf(fr[n / 2], 0.01), "p95": snappedf(fr[int(n * 0.95)], 0.01), "p99": snappedf(fr[int(n * 0.99)], 0.01),
		"main_cpu_ms": snappedf((c1 - c0) / n, 0.01), "all_cpu_ms": snappedf((a1 - a0) / n, 0.01),
		"draws": r.get("draws", 0), "mem_mb": r.get("mem_mb", 0), "vram_mb": r.get("vram_mb", 0)}
	if gpu:
		out["gpu_ms"] = snappedf(gsum[0] / n, 0.01)
		out["render_cpu_ms"] = snappedf(gsum[1] / n, 0.01)
		out["setup_cpu_ms"] = snappedf(gsum[2] / n, 0.01)
		RenderingServer.viewport_set_measure_render_time(vp, false)
	print("MWGODOT_CITY ", JSON.stringify(out))
	return r
