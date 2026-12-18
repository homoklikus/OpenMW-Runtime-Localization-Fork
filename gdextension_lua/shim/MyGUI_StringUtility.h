// Shim (OpenMWGodot mw_lua): jedyna funkcja MyGUI używana w components/lua/utilpackage.cpp.
#pragma once
#include <sstream>
#include <string>
namespace MyGUI::utility
{
    inline int parseInt(const std::string& value)
    {
        std::istringstream s(value);
        int r = 0;
        s >> r;
        return r;
    }
}
