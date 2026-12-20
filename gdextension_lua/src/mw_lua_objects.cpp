#include "mw_lua_objects.h"

namespace mwlua
{
    namespace
    {
        constexpr std::string_view sObjType = "mwgo"; // jeden sid
        constexpr std::string_view sListType = "mwgl"; // sidy oddzielone znakiem \0
    }

    bool PortSerializer::serialize(LuaUtil::BinaryData& out, const sol::userdata& data) const
    {
        if (data.is<PortObj>())
        {
            const PortObj& o = data.as<const PortObj&>();
            append(out, sObjType, o.mId.data(), o.mId.size());
            return true;
        }
        if (data.is<PortList>())
        {
            const PortList& l = data.as<const PortList&>();
            std::string buf;
            for (const std::string& id : *l.mIds)
            {
                buf += id;
                buf.push_back('\0');
            }
            append(out, sListType, buf.data(), buf.size());
            return true;
        }
        return false;
    }

    bool PortSerializer::deserialize(std::string_view typeName, std::string_view binaryData, lua_State* lua) const
    {
        const ObjKind kind = mLocal ? ObjKind::Local : ObjKind::Global;
        if (typeName == sObjType)
        {
            sol::stack::push<PortObj>(lua, PortObj{ std::string(binaryData), kind });
            return true;
        }
        if (typeName == sListType)
        {
            auto ids = std::make_shared<std::vector<std::string>>();
            size_t start = 0;
            for (size_t i = 0; i < binaryData.size(); ++i)
            {
                if (binaryData[i] == '\0')
                {
                    ids->emplace_back(binaryData.substr(start, i - start));
                    start = i + 1;
                }
            }
            sol::stack::push<PortList>(lua, PortList{ std::move(ids), kind });
            return true;
        }
        return false;
    }
}
