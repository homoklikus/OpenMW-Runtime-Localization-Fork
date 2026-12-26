extends "res://tools/mod_tour.gd"
## Wycieki pamięci w długiej sesji: ta sama trasa po komórkach w pętli, a po każdym obiegu – w tym samym miejscu, po ustaleniu – pomiar
## pamięci RAM (proces, sterta Godota), pamięci karty, liczby obiektów, zasobów i węzłów oraz przypięć shaderów (MWShaderPin).
## Wynik: wiersz LEAK {json} na obieg i LEAK_SUM – przyrost na obieg (regresja liniowa bez pierwszych obiegów, gdy pamięci podręczne się wypełniają).
## godot --path godot -s res://tools/leak_check.gd -- --data=… --tour-file=trasa.txt [--loops=20] [--stay=4] [--settle=8] [--skip=4] [--shader-pin=0]

const PIN := preload("res://scripts/mw/mw_shader_pin.gd")
const KEYS := ["rss_mb", "static_mb", "vram_mb", "tex_mb", "buf_mb", "objects", "resources", "nodes", "orphans", "pins"]

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.get("game_state") != "running" and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	var places := FileAccess.get_file_as_string(String(main.arg("tour-file", ""))).split("\n", false)
	var rows := []
	var loops := int(main.arg("loops", "20"))
	for i in loops:
		for p in places:
			await _visit(p.strip_edges(), float(main.arg("stay", "4")))
		await _visit(places[0].strip_edges(), float(main.arg("settle", "8")))
		var r := _sample()
		r["loop"] = i + 1
		r["min"] = snappedf((Time.get_ticks_msec() - t0) / 60000.0, 0.1)
		rows.append(r)
		print("LEAK ", JSON.stringify(r))
	var skip := mini(int(main.arg("skip", "4")), maxi(0, loops - 3))
	var out := {"loops": loops, "skip": skip, "pin": PIN.enabled}
	for k in KEYS:
		out[k] = snappedf(_slope(rows.slice(skip), k), 0.001)
	print("LEAK_SUM ", JSON.stringify(out))
	quit(0)

func _sample() -> Dictionary:
	var f := FileAccess.open("/proc/self/statm", FileAccess.READ)
	var rss := float(f.get_line().split(" ")[1]) * 4096.0 / 1048576.0 if f != null else 0.0
	return {"rss_mb": snappedf(rss, 0.1), "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
		"tex_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01),
		"buf_mb": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, 0.01),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"pins": PIN.count()}

static func _slope(rows: Array, k: String) -> float:
	var n := float(rows.size())
	if n < 2.0:
		return 0.0
	var sx := 0.0
	var sy := 0.0
	var sxy := 0.0
	var sxx := 0.0
	for i in rows.size():
		var y := float(rows[i][k])
		sx += i
		sy += y
		sxy += i * y
		sxx += i * i
	return (n * sxy - sx * sy) / (n * sxx - sx * sx)
