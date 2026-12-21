// OpenMWGodot – etap 11B: obiekty gry widziane z Lua (odpowiednik MWLua::Object/GObject/LObject/SelfObject
// i ObjectList z apps/openmw/mwlua/object.hpp, objectlists.hpp). Port nie ma MWWorld::Ptr ani ESM::RefNum –
// obiekt identyfikuje stabilny „sid” portu (plik#refnum, dyn#N, inv|właściciel|przedmiot …). Zachowanie (pola,
// metody) definiuje warstwa API w Lua (godot/mwlua/mwport/*.lua) – tu tylko typ danych, tożsamość (==),
// serializacja zapisu/zdarzeń jak MWLua::Serializer (globalny → GObject, lokalny → LObject).
#pragma once

#include <components/lua/serialization.hpp>

#include <sol/sol.hpp>

#include <memory>
#include <string>
#include <vector>

namespace mwlua
{
    enum class ObjKind : uint8_t
    {
        Global = 0, // GObject – skrypty globalne (pełny dostęp)
        Local = 1, // LObject – skrypty lokalne i gracza (tylko odczyt cudzych obiektów)
        Self = 2, // SelfObject – openmw.self
    };

    struct PortObj
    {
        std::string mId;
        ObjKind mKind = ObjKind::Global;
    };

    struct PortList
    {
        std::shared_ptr<std::vector<std::string>> mIds;
        ObjKind mKind = ObjKind::Global;
    };

    // Magazyn rekordów / tablica tylko do odczytu jako userdata (w OpenMW: usertype MWWorld::Store itp.) – LuaJIT
    // (semantyka Lua 5.1) nie wywołuje __len ani __pairs dla zwykłych tablic, więc `#records` i iteracja wymagają
    // userdata. Zachowanie (index, len, pairs, tostring, newindex) – funkcje warstwy API w `impl`.
    struct PortProxy
    {
        sol::main_table impl;
    };

    // MWLua::Serializer: obiekty i listy obiektów w danych zdarzeń, onSave, storage. localSerializer – po odczycie
    // obiekty lokalne (LObject), inaczej globalne (GObject), jak w OpenMW.
    class PortSerializer final : public LuaUtil::UserdataSerializer
    {
    public:
        explicit PortSerializer(bool local)
            : mLocal(local)
        {
        }
        bool serialize(LuaUtil::BinaryData& out, const sol::userdata& data) const override;
        bool deserialize(std::string_view typeName, std::string_view binaryData, lua_State* lua) const override;

    private:
        bool mLocal;
    };
}
