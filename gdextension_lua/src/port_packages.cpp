// OpenMWGodot – etap 11B: openmw.markup (apps/openmw/mwlua/markupbindings.cpp, OpenMW 0.51, GPL-3.0) z VFS
// przekazywanym jawnie (w OpenMW: MWBase::Environment::getResourceSystem()->getVFS()).
#include "port_packages.h"

#include <components/lua/luastate.hpp>
#include <components/lua/yamlloader.hpp>
#include <components/vfs/manager.hpp>
#include <components/vfs/pathutil.hpp>

namespace mwlua
{
    sol::table initMarkupPackage(sol::state_view lua, const VFS::Manager* vfs)
    {
        sol::table api(lua, sol::create);

        api["loadYaml"] = [lua, vfs](std::string_view fileName) {
            Files::IStreamPtr file = vfs->get(VFS::Path::Normalized(fileName));
            return LuaUtil::loadYaml(*file, lua);
        };
        api["decodeYaml"]
            = [lua](std::string_view inputData) { return LuaUtil::loadYaml(std::string(inputData), lua); };

        return LuaUtil::makeReadOnly(api);
    }
}
