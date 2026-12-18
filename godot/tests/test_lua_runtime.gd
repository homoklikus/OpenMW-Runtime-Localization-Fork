extends SceneTree
## Etap 11B: rdzeń Lua OpenMW 0.51 w GDExtension mw_lua (components/lua z OpenMW: LuaState z piaskownicą,
## ScriptsContainer, openmw.util, openmw.async). Sprawdzane: skrypt GLOBAL z .omwscripts z katalogu danych (VFS –
## późniejszy katalog zastępuje plik), wektory util, timer async (czas symulacji), onUpdate, zdarzenie z danymi
## (tablica z Dictionary), piaskownica (brak io/os), onSave/onLoad i timer przez zapis do nowego środowiska.
## Bez zbudowanego rozszerzenia (godot/bin/libmw_lua*) – pominięty (kod 0, „SKIP”).
## godot --headless --path godot -s res://tests/test_lua_runtime.gd

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

const SCRIPT := """local util = require('openmw.util')
local async = require('openmw.async')
local ticks, got, fired = 0, nil, 0
local v = util.vector3(1, 2, 3) + util.vector3(1, 1, 1)
print('vector', v, string.format('%.4f', v:length()))
print('sandbox', io == nil, os ~= nil and os.execute == nil and os.exit == nil, type(require))
local cb = async:registerTimerCallback('ping', function(arg) fired = fired + 1; print('timer', arg.n, ticks) end)
return {
    engineHandlers = {
        onInit = function() async:newSimulationTimer(1.0, cb, { n = 7 }) end,
        onUpdate = function(dt) ticks = ticks + 1 end,
        onSave = function() return { ticks = ticks, got = got, fired = fired } end,
        onLoad = function(d) ticks, got, fired = d.ticks, d.got, d.fired; print('loaded', ticks, got, fired) end,
    },
    eventHandlers = { TestEvent = function(e) got = e.name .. ':' .. tostring(e.list[2]); print('event', got) end },
}
"""

func _initialize() -> void:
	if not ClassDB.class_exists("MWLuaRuntime"):
		print("RESULT ", JSON.stringify({"test": "lua_runtime", "skip": "brak GDExtension mw_lua"}))
		quit(0)
		return
	var root := ProjectSettings.globalize_path("user://test_lua")
	var d1 := root.path_join("data1")
	var d2 := root.path_join("data2")
	_write(d1.path_join("test.omwscripts"), "GLOBAL: scripts/t/global.lua\n")
	_write(d1.path_join("scripts/t/global.lua"), "return {}  -- zastąpiony przez data2 (VFS)\n")
	_write(d2.path_join("scripts/t/global.lua"), SCRIPT)
	var libs := ProjectSettings.globalize_path("res://lua/lua_libs")
	var rt = ClassDB.instantiate("MWLuaRuntime")
	var cfg := PackedStringArray([FileAccess.get_file_as_string(d1.path_join("test.omwscripts"))])
	check(rt.setup(libs, PackedStringArray([d1, d2]), cfg), "setup")
	check(rt.script_count() == 1, "konfiguracja: 1 skrypt (%d)" % rt.script_count())
	check(String(rt.lua_version()).contains("Lua"), "wersja Lua: %s" % rt.lua_version())
	rt.start_global_scripts()
	var t := 0.0
	for i in 15:
		t += 0.1
		rt.update(0.1, t, t * 30.0)
	rt.send_global_event("TestEvent", {"name": "abc", "list": [1, 2, 3]})
	var log: PackedStringArray = rt.take_log()
	var text := "\n".join(log)
	check(text.contains("vector\t(2, 3, 4)\t5.3852"), "openmw.util: wektor (%s)" % text)
	check(text.contains("sandbox\ttrue\ttrue\tfunction"), "piaskownica: brak io, os bez execute/exit (jak OpenMW), require")
	check(text.contains("timer\t7\t9") or text.contains("timer\t7\t10"), "timer async po 1 s czasu symulacji")
	check(text.contains("event\tabc:2"), "zdarzenie z danymi")
	var saved: Array = rt.save_global()
	check(saved.size() == 1 and String(saved[0].script) == "scripts/t/global.lua" and (saved[0].data as PackedByteArray).size() > 0,
			"zapis stanu skryptu (%s)" % [saved])
	# nowe środowisko (jak po wczytaniu gry), timer zapisany – brak (już wykonany); stan z onSave → onLoad
	var rt2 = ClassDB.instantiate("MWLuaRuntime")
	rt2.setup(libs, PackedStringArray([d1, d2]), cfg)
	rt2.load_global(saved)
	rt2.update(0.1, 1.6, 48.0)
	var t2 := "\n".join(rt2.take_log())
	check(t2.contains("loaded\t15\tabc:2\t1"), "onLoad ze stanem z zapisu (%s)" % t2)
	# timer zapisany przed wykonaniem przechodzi przez zapis
	var rt3 = ClassDB.instantiate("MWLuaRuntime")
	rt3.setup(libs, PackedStringArray([d1, d2]), cfg)
	rt3.start_global_scripts()
	rt3.update(0.1, 0.1, 3.0)
	var s3: Array = rt3.save_global()
	check((s3[0].timers as Array).size() == 1 and String(s3[0].timers[0].callback) == "ping", "timer w zapisie (%s)" % [s3])
	var rt4 = ClassDB.instantiate("MWLuaRuntime")
	rt4.setup(libs, PackedStringArray([d1, d2]), cfg)
	rt4.load_global(s3)
	rt4.update(0.1, 1.2, 36.0)
	check("\n".join(rt4.take_log()).contains("timer\t7"), "timer po wczytaniu wykonany")
	print("RESULT ", JSON.stringify({"test": "lua_runtime", "checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
