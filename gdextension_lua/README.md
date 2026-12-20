# mw_lua – rdzeń Lua OpenMW 0.51 dla OpenMWGodot (etap 11B)

`components/lua` z OpenMW 0.51 (LuaState z piaskownicą, ScriptsContainer, `openmw.util`, `openmw.async`,
serializacja, storage) skompilowane bez zmian w GDExtension, z sol3 i LuaJIT jak w OpenMW. `src/` – klasa
`MWLuaRuntime` (most Godot ↔ rdzeń) i podkładki (`shim/`, `src/esm_stubs.cpp`, `src/osg_notify.cpp`) tam, gdzie
OpenMW sięga po resztę silnika.

    bash tools/build_mw_lua.sh --godot /ścieżka/do/godota
    # przypięte: OpenMW 0.51.0, LuaJIT, OpenSceneGraph, godot-cpp → gdextension_lua/third_party/ (poza Gitem);
    # wynik: godot/bin/libmw_lua.linux.template_debug.x86_64.so, zasoby Lua OpenMW → godot/lua/ (poza Gitem);
    # rejestracja: godot --headless --import (aktualizuje .godot/extension_list.cfg), potem test_lua_runtime.gd

Bez zbudowanego rozszerzenia gra działa normalnie, a mody wymagające Lua są w launcherze zablokowane.
