#include "mw_lua_runtime.h"
#include "mw_lua_objects.h"

#include <components/esm/defs.hpp>
#include <components/esm/luascripts.hpp>
#include <components/esm/refid.hpp>
#include <components/lua/asyncpackage.hpp>
#include <components/lua/configuration.hpp>
#include <components/lua/luastate.hpp>
#include <components/lua/scriptscontainer.hpp>
#include <components/lua/serialization.hpp>
#include <components/lua/utilpackage.hpp>
#include <components/vfs/filesystemarchive.hpp>
#include <components/vfs/manager.hpp>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <chrono>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <variant>

using namespace godot;

namespace mwlua
{
    // --- kontenery skryptów (apps/openmw/mwlua/globalscripts.hpp, localscripts.hpp, playerscripts.hpp) ----------

    class GlobalScripts : public LuaUtil::ScriptsContainer
    {
    public:
        explicit GlobalScripts(LuaUtil::LuaState* lua)
            : LuaUtil::ScriptsContainer(lua, "Global")
        {
            registerEngineHandlers({ &mObjectActiveHandlers, &mActorActiveHandlers, &mItemActiveHandlers,
                &mNewGameHandlers, &mPlayerAddedHandlers, &mOnActivateHandlers, &mOnUseItemHandlers,
                &mOnNewExteriorHandlers });
        }
        void newGameStarted() { callEngineHandlers(mNewGameHandlers); }
        void objectActive(const PortObj& o) { callEngineHandlers(mObjectActiveHandlers, o); }
        void actorActive(const PortObj& o) { callEngineHandlers(mActorActiveHandlers, o); }
        void itemActive(const PortObj& o) { callEngineHandlers(mItemActiveHandlers, o); }
        void playerAdded(const PortObj& o) { callEngineHandlers(mPlayerAddedHandlers, o); }
        void onActivate(const PortObj& o, const PortObj& actor) { callEngineHandlers(mOnActivateHandlers, o, actor); }

    private:
        EngineHandlerList mObjectActiveHandlers{ "onObjectActive" };
        EngineHandlerList mActorActiveHandlers{ "onActorActive" };
        EngineHandlerList mItemActiveHandlers{ "onItemActive" };
        EngineHandlerList mNewGameHandlers{ "onNewGame" };
        EngineHandlerList mPlayerAddedHandlers{ "onPlayerAdded" };
        EngineHandlerList mOnActivateHandlers{ "onActivate" };
        EngineHandlerList mOnUseItemHandlers{ "_onUseItem" };
        EngineHandlerList mOnNewExteriorHandlers{ "onNewExterior" };
    };

    class LocalScripts : public LuaUtil::ScriptsContainer
    {
    public:
        LocalScripts(LuaUtil::LuaState* lua, const std::string& id, bool player, sol::object self)
            : LuaUtil::ScriptsContainer(lua, "L" + id)
            , mId(id)
            , mPlayer(player)
        {
            addPackage("openmw.self", self);
            registerEngineHandlers({ &mOnActiveHandlers, &mOnInactiveHandlers, &mOnConsumeHandlers,
                &mOnActivatedHandlers, &mOnTeleportedHandlers, &mOnAnimationTextKeyHandlers,
                &mOnPlayAnimationHandlers, &mOnAnimationEndedHandlers, &mOnSkillUse, &mOnSkillLevelUp,
                &mOnJailTimeServed });
            if (player)
                registerEngineHandlers({ &mConsoleCommandHandlers, &mOnFrameHandlers, &mQuestUpdate, &mUiModeChanged });
        }
        void setActive(bool active, bool callHandlers = true)
        {
            mActive = active;
            if (callHandlers)
            {
                if (active)
                    callEngineHandlers(mOnActiveHandlers);
                else
                    callEngineHandlers(mOnInactiveHandlers);
            }
        }
        bool isActive() const override { return mActive; }
        void onActivated(const PortObj& actor) { callEngineHandlers(mOnActivatedHandlers, actor); }
        void onTeleported() { callEngineHandlers(mOnTeleportedHandlers); }
        void onConsume(const PortObj& item) { callEngineHandlers(mOnConsumeHandlers, item); }
        void onFrame(float dt) { callEngineHandlers(mOnFrameHandlers, dt); }
        void onQuestUpdate(std::string_view quest, int stage) { callEngineHandlers(mQuestUpdate, quest, stage); }

        const std::string mId;
        const bool mPlayer;

    private:
        bool mActive = false;
        EngineHandlerList mOnActiveHandlers{ "onActive" };
        EngineHandlerList mOnInactiveHandlers{ "onInactive" };
        EngineHandlerList mOnConsumeHandlers{ "onConsume" };
        EngineHandlerList mOnActivatedHandlers{ "onActivated" };
        EngineHandlerList mOnTeleportedHandlers{ "onTeleported" };
        EngineHandlerList mOnAnimationTextKeyHandlers{ "_onAnimationTextKey" };
        EngineHandlerList mOnPlayAnimationHandlers{ "_onPlayAnimation" };
        EngineHandlerList mOnAnimationEndedHandlers{ "_onAnimationEnded" };
        EngineHandlerList mOnSkillUse{ "_onSkillUse" };
        EngineHandlerList mOnSkillLevelUp{ "_onSkillLevelUp" };
        EngineHandlerList mOnJailTimeServed{ "_onJailTimeServed" };
        EngineHandlerList mConsoleCommandHandlers{ "onConsoleCommand" };
        EngineHandlerList mOnFrameHandlers{ "onFrame" };
        EngineHandlerList mQuestUpdate{ "onQuestUpdate" };
        EngineHandlerList mUiModeChanged{ "_onUiModeChanged" };
    };

    // --- zdarzenia silnika (apps/openmw/mwlua/engineevents.hpp) ------------------------------------------------
    struct EvActive
    {
        std::string id;
    };
    struct EvInactive
    {
        std::string id;
    };
    struct EvTeleported
    {
        std::string id;
    };
    struct EvActivate
    {
        std::string obj, actor;
    };
    struct EvConsume
    {
        std::string actor, item;
    };
    using EngineEvent = std::variant<EvActive, EvInactive, EvTeleported, EvActivate, EvConsume>;

    struct ObjInfo
    {
        std::string type; // nazwa typu openmw.types
        std::string recordId;
        bool actor = false;
        bool item = false;
    };

    struct Event
    {
        std::string dest; // pusty – globalne
        std::string name;
        std::string data;
    };

    struct DelayedAction
    {
        sol::main_protected_function fn;
        std::string name;
    };

    struct Core
    {
        std::unique_ptr<VFS::Manager> vfs;
        ESM::LuaScriptsCfg cfg;
        LuaUtil::ScriptsConfiguration conf;
        std::unique_ptr<LuaUtil::LuaState> lua;
        std::unique_ptr<GlobalScripts> globals;
        std::map<std::string, std::unique_ptr<LocalScripts>> locals; // sid → skrypty obiektu (też nieaktywne)
        std::set<std::string> active; // mActiveLocalScripts
        std::vector<std::string> queuedAutoStart; // mQueuedAutoStartedScripts
        std::map<std::string, ObjInfo> objects; // obiekty znane silnikowi (dodane do sceny)
        std::string player;
        bool newGameStarted = false;
        bool globalStarted = false;
        bool gameMode = false; // setup_game (z warstwą API portu)
        PortSerializer globalSerializer{ false };
        PortSerializer localSerializer{ true };
        std::vector<Event> newEvents, events; // mNew*EventBatch, m*EventBatch
        std::vector<EngineEvent> engineEvents;
        std::vector<DelayedAction> actions;
        bool applyingActions = false;
        Object* host = nullptr;
        sol::main_table api; // moduł mwport.api
        sol::main_table util; // openmw.util
        sol::main_protected_function objIndex, objNewIndex, objToString, listIndex, listPairs;
        double simTime = 0.0;
        double gameTime = 0.0;
        double frameDuration = 0.0;
        bool paused = false;
        int gcSteps = 0;
        std::vector<std::string> log;

        LocalScripts* local(const std::string& id)
        {
            auto it = locals.find(id);
            return it == locals.end() ? nullptr : it->second.get();
        }
    };

    namespace
    {
        // Dziennik OpenMW (Log, print skryptów) pisze do std::cout – na czas wywołania przechwytywany do bufora.
        struct Capture
        {
            Core& core;
            std::stringstream buf;
            std::streambuf* old;
            explicit Capture(Core& c)
                : core(c)
                , old(std::cout.rdbuf(buf.rdbuf()))
            {
            }
            ~Capture()
            {
                std::cout.rdbuf(old);
                std::string line;
                while (std::getline(buf, line))
                {
                    if (!line.empty())
                    {
                        core.log.push_back(line);
                        std::cout << "MWLUA " << line << "\n";
                    }
                }
                std::cout.flush();
            }
        };

        std::string utf8(const String& s)
        {
            CharString c = s.utf8();
            return std::string(c.get_data(), c.length());
        }

        String gstr(std::string_view s)
        {
            return String::utf8(s.data(), int(s.size()));
        }

        sol::object toLua(sol::state_view lua, const Variant& v)
        {
            switch (v.get_type())
            {
                case Variant::BOOL:
                    return sol::make_object(lua, bool(v));
                case Variant::INT:
                    return sol::make_object(lua, double(int64_t(v)));
                case Variant::FLOAT:
                    return sol::make_object(lua, double(v));
                case Variant::STRING:
                case Variant::STRING_NAME:
                    return sol::make_object(lua, utf8(String(v)));
                case Variant::DICTIONARY:
                {
                    sol::table t(lua, sol::create);
                    Dictionary d = v;
                    Array keys = d.keys();
                    for (int i = 0; i < keys.size(); ++i)
                    {
                        const Variant& k = keys[i];
                        if (k.get_type() == Variant::INT)
                            t[double(int64_t(k))] = toLua(lua, d[k]);
                        else
                            t[utf8(String(k))] = toLua(lua, d[k]);
                    }
                    return t;
                }
                case Variant::ARRAY:
                {
                    sol::table t(lua, sol::create);
                    Array a = v;
                    for (int i = 0; i < a.size(); ++i)
                        t[i + 1] = toLua(lua, a[i]);
                    return t;
                }
                case Variant::PACKED_STRING_ARRAY:
                {
                    sol::table t(lua, sol::create);
                    PackedStringArray a = v;
                    for (int i = 0; i < a.size(); ++i)
                        t[i + 1] = utf8(a[i]);
                    return t;
                }
                case Variant::PACKED_FLOAT32_ARRAY:
                case Variant::PACKED_FLOAT64_ARRAY:
                case Variant::PACKED_INT32_ARRAY:
                case Variant::PACKED_INT64_ARRAY:
                {
                    sol::table t(lua, sol::create);
                    Array a = v;
                    for (int i = 0; i < a.size(); ++i)
                        t[i + 1] = double(a[i]);
                    return t;
                }
                default:
                    return sol::make_object(lua, sol::lua_nil);
            }
        }

        // Tablica Lua → Array (klucze 1..n bez dziur) albo Dictionary; obiekty gry → sid; inne userdata → nil.
        Variant fromLua(const sol::object& o, int depth = 0)
        {
            if (depth > 32)
                return Variant();
            switch (o.get_type())
            {
                case sol::type::boolean:
                    return o.as<bool>();
                case sol::type::number:
                {
                    double d = o.as<double>();
                    if (d == double(int64_t(d)) && d > -9.0e15 && d < 9.0e15)
                        return int64_t(d);
                    return d;
                }
                case sol::type::string:
                    return gstr(o.as<std::string_view>());
                case sol::type::userdata:
                    if (o.is<PortObj>())
                        return gstr(o.as<const PortObj&>().mId);
                    if (o.is<PortList>())
                    {
                        Array a;
                        for (const std::string& id : *o.as<const PortList&>().mIds)
                            a.push_back(gstr(id));
                        return a;
                    }
                    return Variant();
                case sol::type::table:
                {
                    sol::table t = o;
                    size_t n = t.size();
                    size_t count = 0;
                    for (auto& kv : t)
                    {
                        (void)kv;
                        ++count;
                    }
                    if (n > 0 && n == count)
                    {
                        Array a;
                        for (size_t i = 1; i <= n; ++i)
                            a.push_back(fromLua(t[i], depth + 1));
                        return a;
                    }
                    Dictionary d;
                    for (auto& kv : t)
                    {
                        if (kv.first.get_type() == sol::type::number)
                            d[fromLua(kv.first, depth + 1)] = fromLua(kv.second, depth + 1);
                        else if (kv.first.get_type() == sol::type::string)
                            d[gstr(kv.first.as<std::string_view>())] = fromLua(kv.second, depth + 1);
                    }
                    return d;
                }
                default:
                    return Variant();
            }
        }

        PackedByteArray bytes(const std::string& s)
        {
            PackedByteArray b;
            b.resize(int64_t(s.size()));
            if (!s.empty())
                memcpy(b.ptrw(), s.data(), s.size());
            return b;
        }

        std::string fromBytes(const PackedByteArray& b)
        {
            return std::string(reinterpret_cast<const char*>(b.ptr()), size_t(b.size()));
        }

        // nazwa typu openmw.types → flaga autostartu .omwscripts (ESM::LuaScriptCfg) i rekord ESM
        uint32_t esmTypeOf(const std::string& t)
        {
            static const std::map<std::string, uint32_t> m = { { "Activator", ESM::REC_ACTI },
                { "Armor", ESM::REC_ARMO }, { "Book", ESM::REC_BOOK }, { "Clothing", ESM::REC_CLOT },
                { "Container", ESM::REC_CONT }, { "Creature", ESM::REC_CREA }, { "Door", ESM::REC_DOOR },
                { "Ingredient", ESM::REC_INGR }, { "Light", ESM::REC_LIGH }, { "Miscellaneous", ESM::REC_MISC },
                { "NPC", ESM::REC_NPC_ }, { "Player", ESM::REC_NPC_ }, { "Potion", ESM::REC_ALCH },
                { "Weapon", ESM::REC_WEAP }, { "Apparatus", ESM::REC_APPA }, { "Lockpick", ESM::REC_LOCK },
                { "Probe", ESM::REC_PROB }, { "Repair", ESM::REC_REPA }, { "Static", ESM::REC_STAT } };
            auto it = m.find(t);
            return it == m.end() ? 0 : it->second;
        }

        bool isActorType(const std::string& t)
        {
            return t == "NPC" || t == "Creature" || t == "Player";
        }
        bool isItemType(const std::string& t)
        {
            static const std::set<std::string> s = { "Armor", "Book", "Clothing", "Ingredient", "Light",
                "Miscellaneous", "Potion", "Weapon", "Apparatus", "Lockpick", "Probe", "Repair" };
            return s.count(t) > 0;
        }

        ESM::LuaScripts toLuaScripts(const Core& c, const Array& saved)
        {
            ESM::LuaScripts scripts;
            for (int i = 0; i < saved.size(); ++i)
            {
                Dictionary d = saved[i];
                std::string path = utf8(String(d.get("script", "")));
                std::optional<int> id = c.conf.findId(VFS::Path::Normalized(path));
                if (!id)
                {
                    std::cout << "Ignoring " << path << ": script is no longer registered\n";
                    continue;
                }
                ESM::LuaScript s;
                s.mScriptId = *id;
                s.mData = fromBytes(d.get("data", PackedByteArray()));
                Array timers = d.get("timers", Array());
                for (int k = 0; k < timers.size(); ++k)
                {
                    Dictionary td = timers[k];
                    ESM::LuaTimer t;
                    t.mType = bool(td.get("game_time", false)) ? ESM::LuaTimer::Type::GAME_TIME
                                                               : ESM::LuaTimer::Type::SIMULATION_TIME;
                    t.mTime = double(td.get("time", 0.0));
                    t.mCallbackName = utf8(String(td.get("callback", "")));
                    t.mCallbackArgument = fromBytes(td.get("argument", PackedByteArray()));
                    s.mTimers.push_back(std::move(t));
                }
                scripts.mScripts.push_back(std::move(s));
            }
            return scripts;
        }

        Array fromLuaScripts(const Core& c, const ESM::LuaScripts& saved)
        {
            Array out;
            for (const ESM::LuaScript& s : saved.mScripts)
            {
                Dictionary d;
                d["script"] = gstr(c.conf[s.mScriptId].mScriptPath.value());
                d["data"] = bytes(s.mData);
                Array timers;
                for (const ESM::LuaTimer& t : s.mTimers)
                {
                    Dictionary td;
                    td["game_time"] = t.mType == ESM::LuaTimer::Type::GAME_TIME;
                    td["time"] = t.mTime;
                    td["callback"] = gstr(t.mCallbackName);
                    td["argument"] = bytes(t.mCallbackArgument);
                    timers.push_back(td);
                }
                d["timers"] = timers;
                out.push_back(d);
            }
            return out;
        }
    }

    // --- MWLuaRuntime ----------------------------------------------------------------------------------------

    MWLuaRuntime::MWLuaRuntime()
        : mCore(std::make_unique<Core>())
    {
    }

    MWLuaRuntime::~MWLuaRuntime()
    {
        if (mCore)
        {
            mCore->actions.clear();
            mCore->api = sol::main_table();
            mCore->util = sol::main_table();
            mCore->objIndex = mCore->objNewIndex = mCore->objToString = sol::main_protected_function();
            mCore->listIndex = mCore->listPairs = sol::main_protected_function();
            mCore->locals.clear();
            mCore->globals.reset();
            mCore->lua.reset();
        }
    }

    static void registerObjectTypes(Core& c, sol::state_view s)
    {
        // Pola i metody obiektów oraz list definiuje warstwa API (mwport.api, native.setObjectMeta): metafunkcje
        // typu przekazują wywołanie do jej funkcji. Tożsamość (==) po sid – jak MWLua::Object (RefNum).
        Core* cp = &c;
        auto fwd = [](const sol::main_protected_function& f, auto&&... args) -> sol::object {
            if (!f.valid())
                throw std::runtime_error("MWGodot: object API not initialised");
            sol::protected_function_result r = f(std::forward<decltype(args)>(args)...);
            if (!r.valid())
            {
                sol::error err = r;
                throw std::runtime_error(err.what());
            }
            return r.get<sol::object>();
        };
        s.new_usertype<PortObj>("MWGodotObject", sol::no_constructor, sol::meta_function::equal_to,
            [](const PortObj& a, const PortObj& b) { return a.mId == b.mId; }, sol::meta_function::index,
            [cp, fwd](const PortObj& o, sol::stack_object key) { return fwd(cp->objIndex, o, key); },
            sol::meta_function::new_index,
            [cp, fwd](const PortObj& o, sol::stack_object key, sol::stack_object v) { fwd(cp->objNewIndex, o, key, v); },
            sol::meta_function::to_string, [cp, fwd](const PortObj& o) { return fwd(cp->objToString, o); });
        s.new_usertype<PortList>("MWGodotObjectList", sol::no_constructor, sol::meta_function::index,
            [cp, fwd](const PortList& l, sol::stack_object key) { return fwd(cp->listIndex, l, key); },
            sol::meta_function::length, [](const PortList& l) { return l.mIds->size(); },
            // ipairsForArray: (iterator, lista, 0) – iterator z warstwy API
            sol::meta_function::pairs,
            [cp](const PortList& l) { return std::make_tuple(sol::main_object(cp->listPairs), l, 0); },
            sol::meta_function::ipairs,
            [cp](const PortList& l) { return std::make_tuple(sol::main_object(cp->listPairs), l, 0); },
            sol::meta_function::to_string, [](const PortList& l) {
                return "{" + std::to_string(l.mIds->size()) + " objects}"; });
    }

    static LocalScripts* createLocal(Core& c, const std::string& id, bool player);

    static sol::table makeNative(Core& c, sol::state_view s)
    {
        Core* cp = &c;
        sol::table n(s, sol::create);
        n["newObject"] = [](std::string id, int kind) { return PortObj{ std::move(id), ObjKind(kind) }; };
        n["objectId"] = [](const PortObj& o) -> const std::string& { return o.mId; };
        n["objectKind"] = [](const PortObj& o) { return int(o.mKind); };
        n["isObject"] = [](const sol::object& o) { return o.is<PortObj>(); };
        n["isList"] = [](const sol::object& o) { return o.is<PortList>(); };
        n["newList"] = [](sol::table ids, int kind) {
            auto v = std::make_shared<std::vector<std::string>>();
            for (size_t i = 1; i <= ids.size(); ++i)
                v->push_back(ids.get<std::string>(i));
            return PortList{ std::move(v), ObjKind(kind) };
        };
        n["listSize"] = [](const PortList& l) { return l.mIds->size(); };
        n["listId"] = [](const PortList& l, size_t i) -> sol::optional<std::string> {
            if (i < 1 || i > l.mIds->size())
                return sol::nullopt;
            return (*l.mIds)[i - 1];
        };
        n["listKind"] = [](const PortList& l) { return int(l.mKind); };
        // Funkcje warstwy API dla metafunkcji obiektów i list (ustawiane raz przy ładowaniu mwport.api)
        n["setObjectMeta"] = [cp](sol::table m) {
            cp->objIndex = sol::main_protected_function(m.get<sol::protected_function>("__index"));
            cp->objNewIndex = sol::main_protected_function(m.get<sol::protected_function>("__newindex"));
            cp->objToString = sol::main_protected_function(m.get<sol::protected_function>("__tostring"));
        };
        n["setListMeta"] = [cp](sol::table m) {
            cp->listIndex = sol::main_protected_function(m.get<sol::protected_function>("__index"));
            cp->listPairs = sol::main_protected_function(m.get<sol::protected_function>("__next"));
        };
        n["host"] = [cp](std::string op, sol::variadic_args va, sol::this_state ts) -> sol::object {
            sol::state_view lua(ts);
            if (cp->host == nullptr)
                throw std::runtime_error("MWGodot: no game host for " + op);
            Array args;
            for (auto v : va)
                args.push_back(fromLua(v));
            Variant r = cp->host->call("lua_call", gstr(op), args);
            if (r.get_type() == Variant::DICTIONARY)
            {
                Dictionary d = r;
                if (d.has("__error"))
                    throw std::runtime_error(utf8(String(d["__error"])));
            }
            return toLua(lua, r);
        };
        n["serializeGlobal"] = [cp](const sol::object& o) { return LuaUtil::serialize(o, &cp->globalSerializer); };
        n["serializeLocal"] = [cp](const sol::object& o) { return LuaUtil::serialize(o, &cp->localSerializer); };
        n["sendGlobalEvent"] = [cp](std::string name, const sol::object& data) {
            cp->newEvents.push_back({ "", std::move(name), LuaUtil::serialize(data, &cp->globalSerializer) });
        };
        n["sendLocalEvent"] = [cp](std::string dest, std::string name, const sol::object& data, bool fromLocal) {
            cp->newEvents.push_back({ std::move(dest), std::move(name),
                LuaUtil::serialize(data, fromLocal ? &cp->localSerializer : &cp->globalSerializer) });
        };
        n["addAction"] = [cp](sol::protected_function fn, sol::optional<std::string> name) {
            cp->actions.push_back({ sol::main_protected_function(fn), name.value_or("") });
        };
        n["simulationTime"] = [cp] { return cp->simTime; };
        n["gameTime"] = [cp] { return cp->gameTime; };
        n["isPaused"] = [cp] { return cp->paused; };
        n["frameDuration"] = [cp] { return cp->frameDuration; };
        n["realTime"] = [] {
            return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
        };
        n["playerId"] = [cp] { return cp->player; };
        n["isActive"] = [cp](const std::string& id) { return cp->active.count(id) > 0 || id == cp->player; };
        n["hasLocalScripts"] = [cp](const std::string& id) { return cp->locals.count(id) > 0; };
        n["util"] = c.util; // ten sam pakiet co openmw.util skryptów (jedna rejestracja typów wektorów)
        n["newSandboxEnv"] = [cp] { return sol::table(cp->lua->newInternalLibEnvironment()); };
        n["runInEnv"] = [](std::string_view code, sol::table env, sol::this_state ts) -> sol::object {
            sol::state_view lua(ts);
            sol::load_result f = lua.load(code, "=snippet", sol::load_mode::text);
            if (!f.valid())
            {
                sol::error err = f;
                throw std::runtime_error(err.what());
            }
            sol::protected_function fn = f;
            fn.push(); // setfenv (Lua 5.1/LuaJIT)
            env.push();
            lua_setfenv(lua.lua_state(), -2);
            lua_pop(lua.lua_state(), 1);
            sol::protected_function_result r = fn();
            if (!r.valid())
            {
                sol::error err = r;
                throw std::runtime_error(err.what());
            }
            return r.get<sol::object>();
        };
        n["makeReadOnly"] = [](sol::table t) { return LuaUtil::makeReadOnly(t); };
        n["makeStrictReadOnly"] = [](sol::table t) { return LuaUtil::makeStrictReadOnly(t); };
        n["debugTraceback"] = [cp] { return cp->lua->debugTraceback(); };
        n["memoryUsage"] = [](sol::this_state ts) { return lua_gc(ts, LUA_GCCOUNT, 0) * 1024 + lua_gc(ts, LUA_GCCOUNTB, 0); };
        // Skrypty dołączane w grze (GameObject:addScript / hasScript / removeScript – ScriptsConfiguration, CUSTOM)
        n["findScriptId"] = [cp](std::string_view path) -> sol::optional<int> {
            std::optional<int> id = cp->conf.findId(VFS::Path::Normalized(path));
            if (!id)
                return sol::nullopt;
            return *id;
        };
        n["isCustomScript"] = [cp](int id) { return (cp->conf[id].mFlags & ESM::LuaScriptCfg::sCustom) != 0; };
        n["scriptPath"] = [cp](int id) { return std::string(cp->conf[id].mScriptPath.value()); };
        // LuaManager::addCustomLocalScript: kontener tworzony w razie potrzeby (autostart), aktywny gdy obiekt jest
        // w aktywnej komórce
        n["addCustomScript"] = [cp](const std::string& id, int scriptId, std::string_view initData) {
            LocalScripts* ls = cp->local(id);
            if (!ls)
            {
                ls = createLocal(*cp, id, id == cp->player);
                ls->addAutoStartedScripts();
                if (cp->objects.count(id))
                {
                    ls->setActive(true, false);
                    cp->active.insert(id);
                }
            }
            ls->addCustomScript(scriptId, initData);
        };
        n["hasScript"] = [cp](const std::string& id, int scriptId) {
            LocalScripts* ls = cp->local(id);
            return ls != nullptr && ls->hasScript(scriptId);
        };
        n["removeScript"] = [cp](const std::string& id, int scriptId) {
            if (LocalScripts* ls = cp->local(id))
                ls->removeScript(scriptId);
        };
        return n;
    }

    static LocalScripts* createLocal(Core& c, const std::string& id, bool player)
    {
        LocalScripts* res = nullptr;
        c.lua->protectedCall([&](LuaUtil::LuaView& view) {
            sol::object self = sol::make_object(view.sol(), PortObj{ id, ObjKind::Self });
            auto ls = std::make_unique<LocalScripts>(c.lua.get(), id, player, self);
            ls->setSerializer(&c.localSerializer);
            ls->setSavedDataDeserializer(&c.localSerializer);
            if (c.gameMode)
            {
                sol::table pkgs = c.api["localPackages"](id, player);
                for (auto& kv : pkgs)
                    ls->addPackage(kv.first.as<std::string>(), kv.second);
            }
            res = ls.get();
            c.locals[id] = std::move(ls);
        });
        return res;
    }

    static bool setupCommon(Core& c, const String& lua_libs, const String& port_libs, const PackedStringArray& data_dirs,
        const PackedStringArray& omwscripts, const LuaUtil::LuaStateSettings& settings, bool profiler)
    {
        c.actions.clear();
        c.api = sol::main_table();
        c.util = sol::main_table();
        c.objIndex = c.objNewIndex = c.objToString = sol::main_protected_function();
        c.listIndex = c.listPairs = sol::main_protected_function();
        c.locals.clear();
        c.active.clear();
        c.objects.clear();
        c.globals.reset();
        c.lua.reset();
        c.vfs = std::make_unique<VFS::Manager>();
        for (int i = 0; i < data_dirs.size(); ++i)
            c.vfs->addArchive(std::make_unique<VFS::FileSystemArchive>(std::filesystem::path(utf8(data_dirs[i]))));
        c.vfs->buildIndex();
        c.cfg = ESM::LuaScriptsCfg();
        for (int i = 0; i < omwscripts.size(); ++i)
            LuaUtil::parseOMWScripts(c.cfg, utf8(omwscripts[i]));
        c.conf = LuaUtil::ScriptsConfiguration();
        c.conf.init(c.cfg, false);
        // [Lua] lua profiler (domyślnie true jak w OpenMW): liczniki instrukcji i pamięci per skrypt, limity.
        // Wyłączenie jest nieodwracalne w procesie (LuaState::disableProfiler, jak w OpenMW przy starcie).
        if (!profiler)
            LuaUtil::LuaState::disableProfiler();
        c.lua = std::make_unique<LuaUtil::LuaState>(c.vfs.get(), &c.conf, settings);
        c.lua->addInternalLibSearchPath(std::filesystem::path(utf8(lua_libs)));
        if (!port_libs.is_empty())
            c.lua->addInternalLibSearchPath(std::filesystem::path(utf8(port_libs)));
        Core* cp = &c;
        c.lua->protectedCall([&](LuaUtil::LuaView&) {
            sol::state_view s = c.lua->unsafeState();
            c.util = sol::main_table(LuaUtil::initUtilPackage(s));
            c.lua->addCommonPackage("openmw.util", c.util);
            c.lua->addCommonPackage("openmw.async",
                LuaUtil::getAsyncPackageInitializer(
                    s, [cp] { return cp->simTime; }, [cp] { return cp->gameTime; }));
            registerObjectTypes(c, s);
        });
        c.globals = std::make_unique<GlobalScripts>(c.lua.get());
        c.globals->setSerializer(&c.globalSerializer);
        c.globals->setSavedDataDeserializer(&c.globalSerializer);
        c.globals->setAutoStartConf(c.conf.getGlobalConf());
        return true;
    }

    bool MWLuaRuntime::setup(const String& lua_libs, const PackedStringArray& data_dirs, const PackedStringArray& omwscripts)
    {
        Core& c = *mCore;
        Capture cap(c);
        try
        {
            c.gameMode = false;
            c.host = nullptr;
            return setupCommon(c, lua_libs, String(), data_dirs, omwscripts, LuaUtil::LuaStateSettings{}, true);
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR setup: " << e.what() << "\n";
            return false;
        }
    }

    bool MWLuaRuntime::setup_game(const String& lua_libs, const String& port_libs, const PackedStringArray& data_dirs,
        const PackedStringArray& omwscripts, Object* host, const Dictionary& settings)
    {
        Core& c = *mCore;
        Capture cap(c);
        try
        {
            // [Lua] z settings-default.cfg OpenMW 0.51 (lua profiler = true)
            LuaUtil::LuaStateSettings st;
            st.mInstructionLimit = uint64_t(int64_t(settings.get("instruction limit per call", int64_t(100000000))));
            st.mMemoryLimit = uint64_t(int64_t(settings.get("memory limit", int64_t(2147483648LL))));
            st.mSmallAllocMaxSize = uint64_t(int64_t(settings.get("small alloc max size", int64_t(1024))));
            st.mLogMemoryUsage = bool(settings.get("log memory usage", false));
            c.gcSteps = int(settings.get("gc steps per frame", 100));
            c.gameMode = true;
            c.host = host;
            setupCommon(c, lua_libs, port_libs, data_dirs, omwscripts, st, bool(settings.get("lua profiler", true)));
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                sol::state_view s = c.lua->unsafeState();
                sol::function loader = c.lua->loadInternalLib("mwport.api");
                sol::environment env = c.lua->newInternalLibEnvironment();
                sol::set_environment(env, loader);
                sol::table api = LuaUtil::call(loader, makeNative(c, s)).get<sol::table>();
                c.api = sol::main_table(api);
                sol::table pkgs = c.api["globalPackages"]();
                for (auto& kv : pkgs)
                    c.globals->addPackage(kv.first.as<std::string>(), kv.second);
            });
            return true;
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR setup: " << e.what() << "\n";
            return false;
        }
    }

    int MWLuaRuntime::script_count() const
    {
        return int(mCore->conf.size());
    }

    String MWLuaRuntime::lua_version() const
    {
        return String(LuaUtil::getLuaVersion().c_str());
    }

    void MWLuaRuntime::start_global_scripts()
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            c.globals->addAutoStartedScripts();
            c.globalStarted = true;
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR start: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::new_game()
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            c.globals->addAutoStartedScripts();
            c.globalStarted = true;
            c.newGameStarted = true;
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR new_game: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::game_loaded()
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            // LuaManager::gameLoaded: skrypty globalne bez zapisu (nowe mody) – onInit
            if (!c.globalStarted)
                c.globals->addAutoStartedScripts();
            c.globalStarted = true;
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR game_loaded: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::set_player(const String& sid, const String& record_id)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            std::string id = utf8(sid);
            if (!c.player.empty() && c.player != id)
                throw std::logic_error("Player is initialized twice");
            c.player = id;
            c.objects[id] = ObjInfo{ "Player", utf8(record_id), true, false };
            LocalScripts* ls = c.local(id);
            if (!ls)
            {
                ls = createLocal(c, id, true);
                ls->setAutoStartConf(c.conf.getPlayerConf());
                c.queuedAutoStart.push_back(id);
            }
            c.active.insert(id);
            c.engineEvents.push_back(EvActive{ id });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR set_player: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::object_added(const String& sid, const String& type, const String& record_id)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            std::string id = utf8(sid);
            std::string t = utf8(type);
            std::string rec = utf8(record_id);
            c.objects[id] = ObjInfo{ t, rec, isActorType(t), isItemType(t) };
            c.engineEvents.push_back(EvActive{ id });
            LocalScripts* ls = c.local(id);
            if (!ls)
            {
                uint32_t esmType = esmTypeOf(t);
                if (esmType == ESM::REC_STAT)
                    esmType = 0; // Lua scripts on static objects are not allowed
                LuaUtil::ScriptIdsWithInitializationData autoStart
                    = esmType ? c.conf.getLocalConf(esmType, ESM::RefId::stringRefId(rec), ESM::RefNum{})
                              : LuaUtil::ScriptIdsWithInitializationData{};
                if (!autoStart.empty())
                {
                    ls = createLocal(c, id, false);
                    ls->setAutoStartConf(std::move(autoStart));
                    c.queuedAutoStart.push_back(id);
                }
            }
            if (ls)
                c.active.insert(id);
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR object_added: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::object_removed(const String& sid)
    {
        Core& c = *mCore;
        std::string id = utf8(sid);
        if (c.local(id))
        {
            c.active.erase(id);
            c.engineEvents.push_back(EvInactive{ id });
        }
    }

    void MWLuaRuntime::object_deleted(const String& sid)
    {
        Core& c = *mCore;
        std::string id = utf8(sid);
        c.active.erase(id);
        c.objects.erase(id);
        Capture cap(c);
        if (c.lua)
            c.lua->protectedCall([&](LuaUtil::LuaView&) { c.locals.erase(id); });
    }

    void MWLuaRuntime::object_activated(const String& sid, const String& actor)
    {
        mCore->engineEvents.push_back(EvActivate{ utf8(sid), utf8(actor) });
    }

    void MWLuaRuntime::object_teleported(const String& sid)
    {
        Core& c = *mCore;
        std::string id = utf8(sid);
        if (id == c.player)
        {
            // LuaManager::objectTeleported: gracz od razu (kamera po teleporcie)
            Capture cap(c);
            if (LocalScripts* ls = c.local(id))
                c.lua->protectedCall([&](LuaUtil::LuaView&) { ls->onTeleported(); });
        }
        else
            c.engineEvents.push_back(EvTeleported{ id });
    }

    void MWLuaRuntime::actor_consumed(const String& actor, const String& item)
    {
        mCore->engineEvents.push_back(EvConsume{ utf8(actor), utf8(item) });
    }

    void MWLuaRuntime::quest_updated(const String& quest, int stage)
    {
        Core& c = *mCore;
        Capture cap(c);
        if (LocalScripts* ls = c.local(c.player))
            c.lua->protectedCall([&](LuaUtil::LuaView&) { ls->onQuestUpdate(utf8(quest), stage); });
    }

    void MWLuaRuntime::update(double dt, double simulation_time, double game_time)
    {
        update_frame(dt, false, simulation_time, game_time);
    }

    static void callEngineEvents(Core& c, LuaUtil::LuaView& view)
    {
        std::vector<EngineEvent> evs;
        evs.swap(c.engineEvents);
        for (const EngineEvent& ev : evs)
        {
            std::visit(
                [&](const auto& e) {
                    using T = std::decay_t<decltype(e)>;
                    if constexpr (std::is_same_v<T, EvActive>)
                    {
                        auto it = c.objects.find(e.id);
                        if (it == c.objects.end())
                            return;
                        if (e.id == c.player)
                            c.globals->playerAdded(PortObj{ e.id, ObjKind::Global });
                        else
                        {
                            c.globals->objectActive(PortObj{ e.id, ObjKind::Global });
                            if (it->second.actor)
                                c.globals->actorActive(PortObj{ e.id, ObjKind::Global });
                            if (it->second.item)
                                c.globals->itemActive(PortObj{ e.id, ObjKind::Global });
                        }
                        if (LocalScripts* ls = c.local(e.id))
                            ls->setActive(true);
                    }
                    else if constexpr (std::is_same_v<T, EvInactive>)
                    {
                        if (LocalScripts* ls = c.local(e.id))
                            ls->setActive(false);
                    }
                    else if constexpr (std::is_same_v<T, EvTeleported>)
                    {
                        if (LocalScripts* ls = c.local(e.id))
                            ls->onTeleported();
                    }
                    else if constexpr (std::is_same_v<T, EvActivate>)
                    {
                        c.globals->onActivate(PortObj{ e.obj, ObjKind::Global }, PortObj{ e.actor, ObjKind::Global });
                        if (LocalScripts* ls = c.local(e.obj))
                            ls->onActivated(PortObj{ e.actor, ObjKind::Local });
                    }
                    else if constexpr (std::is_same_v<T, EvConsume>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onConsume(PortObj{ e.item, ObjKind::Local });
                    }
                },
                ev);
        }
        (void)view;
    }

    void MWLuaRuntime::update_frame(double dt, bool paused, double simulation_time, double game_time)
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            if (c.gcSteps > 0)
                lua_gc(c.lua->unsafeState(), LUA_GCSTEP, c.gcSteps);
            c.simTime = simulation_time;
            c.gameTime = game_time;
            c.paused = paused;
            c.frameDuration = dt;
            if (c.gameMode && c.player.empty())
                return; // gra jeszcze nie wystartowała (LuaManager::update)
            if (c.gameMode)
                c.lua->protectedCall([&](LuaUtil::LuaView&) { c.api["invalidate"](); });

            for (const std::string& id : c.queuedAutoStart)
                if (LocalScripts* ls = c.local(id))
                    ls->addAutoStartedScripts();
            c.queuedAutoStart.clear();
            for (auto it = c.active.begin(); it != c.active.end();)
            {
                if (!c.local(*it))
                    it = c.active.erase(it);
                else
                    ++it;
            }
            c.globals->statsNextFrame();
            for (const std::string& id : c.active)
                c.local(id)->statsNextFrame();

            // LuaEvents::finalizeEventBatch – zdarzenia z poprzedniej klatki
            c.events.swap(c.newEvents);
            c.newEvents.clear();
            if (!paused)
            {
                c.globals->processTimers(simulation_time, game_time);
                std::vector<std::string> act(c.active.begin(), c.active.end());
                for (const std::string& id : act)
                    if (LocalScripts* ls = c.local(id))
                        ls->processTimers(simulation_time, game_time);
            }
            // LuaEvents::callEventHandlers
            std::vector<Event> evs;
            evs.swap(c.events);
            for (const Event& e : evs)
            {
                if (e.dest.empty())
                    c.globals->receiveEvent(e.name, e.data);
                else if (LocalScripts* ls = c.local(e.dest))
                    ls->receiveEvent(e.name, e.data);
                else
                    std::cout << "Ignored event " << e.name << " to L" << e.dest
                              << ". Object not found or has no attached scripts\n";
            }
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                callEngineEvents(c, view);
                float frame = paused ? 0.f : float(dt);
                std::vector<std::string> act(c.active.begin(), c.active.end());
                for (const std::string& id : act)
                    if (LocalScripts* ls = c.local(id))
                        ls->update(frame);
                c.globals->update(frame);
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR update: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::synchronized_update()
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                if (c.gameMode)
                    c.api["invalidate"]();
                if (c.newGameStarted)
                {
                    c.newGameStarted = false;
                    c.globals->newGameStarted();
                }
                if (LocalScripts* ls = c.local(c.player))
                    ls->onFrame(c.paused ? 0.f : float(c.frameDuration));
                // LuaManager::applyDelayedActions
                c.applyingActions = true;
                std::vector<DelayedAction> acts;
                acts.swap(c.actions);
                for (DelayedAction& a : acts)
                {
                    sol::protected_function_result r = a.fn();
                    if (!r.valid())
                    {
                        sol::error err = r;
                        std::cout << "[E] Error in DelayedAction " << a.name << ": " << err.what() << "\n";
                    }
                }
                c.applyingActions = false;
                if (c.gameMode)
                    c.api["invalidate"]();
            });
        }
        catch (const std::exception& e)
        {
            c.applyingActions = false;
            std::cout << "ERROR synchronized_update: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::send_global_event(const String& name, const Variant& data)
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            std::string bin;
            c.lua->protectedCall(
                [&](LuaUtil::LuaView&) { bin = LuaUtil::serialize(toLua(c.lua->unsafeState(), data)); });
            if (c.gameMode)
                c.newEvents.push_back({ "", utf8(name), bin });
            else
                c.globals->receiveEvent(utf8(name), bin); // tryb rdzenia (krok 1): od razu
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR event: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::send_local_event(const String& sid, const String& name, const Variant& data)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            std::string bin;
            c.lua->protectedCall(
                [&](LuaUtil::LuaView&) { bin = LuaUtil::serialize(toLua(c.lua->unsafeState(), data)); });
            c.newEvents.push_back({ utf8(sid), utf8(name), bin });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR event: " << e.what() << "\n";
        }
    }

    Dictionary MWLuaRuntime::save() const
    {
        Core& c = *mCore;
        Dictionary out;
        if (!c.globals)
            return out;
        Capture cap(c);
        try
        {
            ESM::LuaScripts g;
            c.globals->save(g);
            out["global"] = fromLuaScripts(c, g);
            Dictionary locals;
            Dictionary types; // sid → [typ, recordId]: przy odczycie kontener dostaje konfigurację autostartu typu
            for (auto& [id, ls] : c.locals)
            {
                ESM::LuaScripts s;
                ls->save(s);
                if (s.mScripts.empty())
                    continue;
                locals[gstr(id)] = fromLuaScripts(c, s);
                auto it = c.objects.find(id);
                if (it != c.objects.end())
                {
                    Array t;
                    t.push_back(gstr(it->second.type));
                    t.push_back(gstr(it->second.recordId));
                    types[gstr(id)] = t;
                }
            }
            out["locals"] = locals;
            out["local_types"] = types;
            Array events; // LuaEvents::save – oczekujące zdarzenia (obie kolejki)
            for (const std::vector<Event>* q : { &c.events, &c.newEvents })
                for (const Event& e : *q)
                {
                    Dictionary d;
                    d["dest"] = gstr(e.dest);
                    d["name"] = gstr(e.name);
                    d["data"] = bytes(e.data);
                    events.push_back(d);
                }
            out["events"] = events;
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR save: " << e.what() << "\n";
        }
        return out;
    }

    void MWLuaRuntime::load(const Dictionary& saved)
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            // LuaManager::readRecord: skrypty globalne z zapisu (onLoad), lokalne – kontener odtwarzany z zapisu;
            // obiekt bez skryptów w zapisie dostaje autostart przy dodaniu do sceny.
            c.globals->load(toLuaScripts(c, saved.get("global", Array())));
            c.globalStarted = true;
            // LuaManager::readRecord → createLocalScripts(ptr): konfiguracja autostartu z typu i rekordu obiektu
            // (ScriptsContainer::load pomija skrypty spoza niej, chyba że CUSTOM), potem load (onLoad)
            Dictionary locals = saved.get("locals", Dictionary());
            Dictionary types = saved.get("local_types", Dictionary());
            Array keys = locals.keys();
            for (int i = 0; i < keys.size(); ++i)
            {
                std::string id = utf8(String(keys[i]));
                LocalScripts* ls = c.local(id);
                if (!ls)
                {
                    ls = createLocal(c, id, id == c.player);
                    if (id == c.player)
                        ls->setAutoStartConf(c.conf.getPlayerConf());
                    else if (types.has(keys[i]))
                    {
                        Array t = types[keys[i]];
                        std::string type = utf8(String(t[0]));
                        std::string rec = utf8(String(t[1]));
                        c.objects[id] = ObjInfo{ type, rec, isActorType(type), isItemType(type) };
                        uint32_t esmType = esmTypeOf(type);
                        if (esmType && esmType != ESM::REC_STAT)
                            ls->setAutoStartConf(
                                c.conf.getLocalConf(esmType, ESM::RefId::stringRefId(rec), ESM::RefNum{}));
                    }
                }
                ls->load(toLuaScripts(c, locals[keys[i]]));
            }
            Array events = saved.get("events", Array());
            for (int i = 0; i < events.size(); ++i)
            {
                Dictionary d = events[i];
                c.newEvents.push_back({ utf8(String(d.get("dest", ""))), utf8(String(d.get("name", ""))),
                    fromBytes(d.get("data", PackedByteArray())) });
            }
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR load: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::clear()
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        c.lua->protectedCall([&](LuaUtil::LuaView&) {
            c.actions.clear();
            c.locals.clear();
            c.active.clear();
            c.objects.clear();
            c.queuedAutoStart.clear();
            c.events.clear();
            c.newEvents.clear();
            c.engineEvents.clear();
            c.globals->removeAllScripts();
            c.globalStarted = false;
            c.newGameStarted = false;
            c.player.clear();
            if (c.gameMode)
                c.api["clear"]();
        });
        for (int i = 0; i < 5; ++i)
            lua_gc(c.lua->unsafeState(), LUA_GCCOLLECT, 0);
    }

    Array MWLuaRuntime::save_global() const
    {
        Core& c = *mCore;
        Array out;
        if (!c.globals)
            return out;
        Capture cap(c);
        try
        {
            ESM::LuaScripts saved;
            c.globals->save(saved);
            out = fromLuaScripts(c, saved);
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR save: " << e.what() << "\n";
        }
        return out;
    }

    void MWLuaRuntime::load_global(const Array& saved)
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            c.globals->load(toLuaScripts(c, saved));
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR load: " << e.what() << "\n";
        }
    }

    PackedStringArray MWLuaRuntime::take_log()
    {
        PackedStringArray out;
        for (const std::string& l : mCore->log)
            out.push_back(gstr(l));
        mCore->log.clear();
        return out;
    }

    Dictionary MWLuaRuntime::stats() const
    {
        Core& c = *mCore;
        Dictionary d;
        if (!c.lua)
            return d;
        lua_State* L = c.lua->unsafeState();
        d["memory_bytes"] = int64_t(lua_gc(L, LUA_GCCOUNT, 0)) * 1024 + lua_gc(L, LUA_GCCOUNTB, 0);
        d["local_containers"] = int64_t(c.locals.size());
        d["active_local"] = int64_t(c.active.size());
        d["pending_events"] = int64_t(c.newEvents.size() + c.events.size());
        d["pending_actions"] = int64_t(c.actions.size());
        d["containers_total"] = int64_t(LuaUtil::ScriptsContainer::getInstanceCount());
        std::vector<LuaUtil::ScriptsContainer::ScriptStats> gs;
        c.globals->collectStats(gs);
        double instr = 0;
        for (const auto& s : gs)
            instr += s.mAvgInstructionCount;
        for (const std::string& id : c.active)
        {
            std::vector<LuaUtil::ScriptsContainer::ScriptStats> ls;
            c.local(id)->collectStats(ls);
            for (const auto& s : ls)
                instr += s.mAvgInstructionCount;
        }
        d["avg_instructions_per_frame"] = instr;
        return d;
    }

    static Variant runSnippet(Core& c, const std::string& code, const std::string& selfId)
    {
        Variant out;
        if (!c.gameMode)
            return out;
        Capture cap(c);
        try
        {
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                sol::object r = c.api["runSnippet"](code, selfId);
                out = fromLua(r);
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR snippet: " << e.what() << "\n";
            Dictionary d;
            d["__error"] = String::utf8(e.what());
            out = d;
        }
        return out;
    }

    Variant MWLuaRuntime::run_global_snippet(const String& code)
    {
        return runSnippet(*mCore, utf8(code), "");
    }

    Variant MWLuaRuntime::run_local_snippet(const String& sid, const String& code)
    {
        return runSnippet(*mCore, utf8(code), utf8(sid));
    }

    void MWLuaRuntime::_bind_methods()
    {
        ClassDB::bind_method(D_METHOD("setup", "lua_libs", "data_dirs", "omwscripts"), &MWLuaRuntime::setup);
        ClassDB::bind_method(
            D_METHOD("setup_game", "lua_libs", "port_libs", "data_dirs", "omwscripts", "host", "settings"),
            &MWLuaRuntime::setup_game);
        ClassDB::bind_method(D_METHOD("script_count"), &MWLuaRuntime::script_count);
        ClassDB::bind_method(D_METHOD("lua_version"), &MWLuaRuntime::lua_version);
        ClassDB::bind_method(D_METHOD("start_global_scripts"), &MWLuaRuntime::start_global_scripts);
        ClassDB::bind_method(D_METHOD("new_game"), &MWLuaRuntime::new_game);
        ClassDB::bind_method(D_METHOD("game_loaded"), &MWLuaRuntime::game_loaded);
        ClassDB::bind_method(D_METHOD("set_player", "sid", "record_id"), &MWLuaRuntime::set_player);
        ClassDB::bind_method(D_METHOD("object_added", "sid", "type", "record_id"), &MWLuaRuntime::object_added);
        ClassDB::bind_method(D_METHOD("object_removed", "sid"), &MWLuaRuntime::object_removed);
        ClassDB::bind_method(D_METHOD("object_deleted", "sid"), &MWLuaRuntime::object_deleted);
        ClassDB::bind_method(D_METHOD("object_activated", "sid", "actor"), &MWLuaRuntime::object_activated);
        ClassDB::bind_method(D_METHOD("object_teleported", "sid"), &MWLuaRuntime::object_teleported);
        ClassDB::bind_method(D_METHOD("actor_consumed", "actor", "item"), &MWLuaRuntime::actor_consumed);
        ClassDB::bind_method(D_METHOD("quest_updated", "quest", "stage"), &MWLuaRuntime::quest_updated);
        ClassDB::bind_method(D_METHOD("update", "dt", "simulation_time", "game_time"), &MWLuaRuntime::update);
        ClassDB::bind_method(D_METHOD("update_frame", "dt", "paused", "simulation_time", "game_time"),
            &MWLuaRuntime::update_frame);
        ClassDB::bind_method(D_METHOD("synchronized_update"), &MWLuaRuntime::synchronized_update);
        ClassDB::bind_method(D_METHOD("send_global_event", "name", "data"), &MWLuaRuntime::send_global_event);
        ClassDB::bind_method(D_METHOD("send_local_event", "sid", "name", "data"), &MWLuaRuntime::send_local_event);
        ClassDB::bind_method(D_METHOD("save"), &MWLuaRuntime::save);
        ClassDB::bind_method(D_METHOD("load", "saved"), &MWLuaRuntime::load);
        ClassDB::bind_method(D_METHOD("clear"), &MWLuaRuntime::clear);
        ClassDB::bind_method(D_METHOD("save_global"), &MWLuaRuntime::save_global);
        ClassDB::bind_method(D_METHOD("load_global", "saved"), &MWLuaRuntime::load_global);
        ClassDB::bind_method(D_METHOD("take_log"), &MWLuaRuntime::take_log);
        ClassDB::bind_method(D_METHOD("stats"), &MWLuaRuntime::stats);
        ClassDB::bind_method(D_METHOD("run_global_snippet", "code"), &MWLuaRuntime::run_global_snippet);
        ClassDB::bind_method(D_METHOD("run_local_snippet", "sid", "code"), &MWLuaRuntime::run_local_snippet);
    }
}
