# mw_lua – rdzeń Lua OpenMW 0.51 dla OpenMWGodot (etap 11B)

`components/lua` z OpenMW 0.51 (LuaState z piaskownicą, ScriptsContainer, `openmw.util`, `openmw.async`,
serializacja, storage) skompilowane bez zmian w GDExtension, z sol3 i LuaJIT jak w OpenMW. `src/` – klasa
`MWLuaRuntime` (most Godot ↔ rdzeń) i podkładki (`shim/`, `src/esm_stubs.cpp`, `src/osg_notify.cpp`) tam, gdzie
OpenMW sięga po resztę silnika.

    bash gdextension_lua/fetch_deps.sh          # OpenMW 0.51.0, LuaJIT, OSG → gdextension_lua/third_party/ (poza Gitem)
    scons -C gdextension_lua platform=linux target=template_debug GODOT_CPP=/ścieżka/godot-cpp -j4
    # wynik: godot/bin/libmw_lua.linux.template_debug.x86_64.so; util.lua → godot/lua/lua_libs/
    godot --headless --path godot -s res://tests/test_lua_runtime.gd

Bez zbudowanego rozszerzenia gra działa normalnie, a mody wymagające Lua są w launcherze zablokowane.
