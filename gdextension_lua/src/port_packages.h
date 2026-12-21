// OpenMWGodot – etap 11B: pakiety Lua z oryginalnych źródeł OpenMW 0.51 (openmw.vfs, openmw.markup)
#pragma once

#include <sol/sol.hpp>

namespace VFS
{
    class Manager;
}

namespace MWLua
{
    // apps/openmw/mwlua/vfsbindings.cpp (kopia w third_party/patched – VFS przekazywany jawnie)
    sol::table initVFSPackage(sol::state_view luaState, const VFS::Manager* vfs);
}

namespace mwlua
{
    // apps/openmw/mwlua/markupbindings.cpp – to samo z VFS przekazywanym jawnie
    sol::table initMarkupPackage(sol::state_view lua, const VFS::Manager* vfs);
}
