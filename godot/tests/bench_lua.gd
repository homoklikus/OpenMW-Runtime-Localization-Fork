extends SceneTree
## Etap 11B: wydajność i pamięć przy wielu aktywnych skryptach Lua (MWLuaRuntime + warstwa API portu).
## Gospodarz pomiarowy odpowiada na zapytania warstwy API o obiekty „bench#i” (bez świata gry) – mierzony jest koszt
## środowiska Lua, kontenerów, zdarzeń i mostu Lua ↔ GDScript, nie świata.
## godot --headless --path godot -s res://tests/bench_lua.gd -- [--counts=100,500,1000,2000] [--frames=120]

class BenchHost extends RefCounted:
	var calls := 0
	func lua_call(op: String, args: Array) -> Variant:
		calls += 1
		match op:
			"obj.info":
				return {"type": "NPC", "recordId": "bench_npc_" + String(args[0]).get_slice("#", 1), "enabled": true,
					"count": 1, "scale": 1.0, "position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0], "actor": true}
			"content.list":
				return ["bench.esm"]
		return null

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	var root := ProjectSettings.globalize_path("res://")
	var frames := int(arg("frames", "120"))
	var results := []
	for n in arg("counts", "100,500,1000,2000").split(","):
		var count := int(n)
		var host := BenchHost.new()
		var rt = ClassDB.instantiate("MWLuaRuntime")
		var ok: bool = rt.setup_game(root.path_join("lua/lua_libs"), root.path_join("mwlua"),
			PackedStringArray([root.path_join("tests/data/lua_bench")]),
			PackedStringArray([FileAccess.get_file_as_string(root.path_join("tests/data/lua_bench/bench.omwscripts"))]),
			host, {})
		rt.new_game()
		rt.set_player("player", "player")
		var mem0: int = int(rt.stats().memory_bytes)
		var t0 := Time.get_ticks_usec()
		for i in count:
			rt.object_added("bench#%d" % i, "NPC", "bench_npc_%d" % i)
		var t_add := Time.get_ticks_usec() - t0
		var sim := 0.0
		var worst := 0
		host.calls = 0
		var t1 := Time.get_ticks_usec()
		for f in frames:
			var tf := Time.get_ticks_usec()
			rt.synchronized_update()
			sim += 1.0 / 60.0
			rt.update_frame(1.0 / 60.0, false, sim, sim * 30.0)
			worst = maxi(worst, Time.get_ticks_usec() - tf)
		var per_frame := float(Time.get_ticks_usec() - t1) / frames
		var st: Dictionary = rt.stats()
		var ts := Time.get_ticks_usec()
		var saved: Dictionary = rt.save()
		var t_save := Time.get_ticks_usec() - ts
		var log: PackedStringArray = rt.take_log()
		var errors := 0
		for l in log:
			if l.contains("failed") or l.contains("ERROR"):
				errors += 1
		results.append({"scripts": count, "frame_ms": snappedf(per_frame / 1000.0, 0.001),
			"worst_frame_ms": snappedf(worst / 1000.0, 0.001), "add_ms": snappedf(t_add / 1000.0, 0.01),
			"save_ms": snappedf(t_save / 1000.0, 0.01), "memory_mb": snappedf(float(st.memory_bytes) / 1048576.0, 0.01),
			"memory_per_script_kb": snappedf(float(int(st.memory_bytes) - mem0) / 1024.0 / count, 0.01),
			"host_calls_per_frame": host.calls / frames, "active": st.active_local, "errors": errors,
			"saved_locals": (saved.get("locals", {}) as Dictionary).size()})
		print("BENCH ", JSON.stringify(results[-1]))
		rt.clear()
	print("RESULT ", JSON.stringify({"test": "bench_lua", "results": results}))
	quit(0)
