#include "mw_lua_runtime.h"

#include <components/esm/luascripts.hpp>
#include <components/lua/asyncpackage.hpp>
#include <components/lua/configuration.hpp>
#include <components/lua/luastate.hpp>
#include <components/lua/scriptscontainer.hpp>
#include <components/lua/serialization.hpp>
#include <components/lua/utilpackage.hpp>
#include <components/vfs/filesystemarchive.hpp>
#include <components/vfs/manager.hpp>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include <iostream>
#include <sstream>

using namespace godot;

namespace mwlua
{
    struct Core
    {
        std::unique_ptr<VFS::Manager> vfs;
        ESM::LuaScriptsCfg cfg;
        LuaUtil::ScriptsConfiguration conf;
        std::unique_ptr<LuaUtil::LuaState> lua;
        std::unique_ptr<LuaUtil::ScriptsContainer> globals;
        double simTime = 0.0;
        double gameTime = 0.0;
        std::vector<std::string> log;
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
                        t[utf8(String(keys[i]))] = toLua(lua, d[keys[i]]);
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
                default:
                    return sol::make_object(lua, sol::lua_nil);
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
    }

    MWLuaRuntime::MWLuaRuntime()
        : mCore(std::make_unique<Core>())
    {
    }

    MWLuaRuntime::~MWLuaRuntime()
    {
        if (mCore)
        {
            mCore->globals.reset();
            mCore->lua.reset();
        }
    }

    bool MWLuaRuntime::setup(const String& lua_libs, const PackedStringArray& data_dirs, const PackedStringArray& omwscripts)
    {
        Core& c = *mCore;
        Capture cap(c);
        try
        {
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
            LuaUtil::LuaState::disableProfiler();
            c.lua = std::make_unique<LuaUtil::LuaState>(c.vfs.get(), &c.conf, LuaUtil::LuaStateSettings{});
            c.lua->addInternalLibSearchPath(std::filesystem::path(utf8(lua_libs)));
            Core* cp = &c;
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                sol::state_view s = c.lua->unsafeState();
                c.lua->addCommonPackage("openmw.util", LuaUtil::initUtilPackage(s));
                c.lua->addCommonPackage("openmw.async",
                    LuaUtil::getAsyncPackageInitializer(
                        s, [cp] { return cp->simTime; }, [cp] { return cp->gameTime; }));
            });
            c.globals = std::make_unique<LuaUtil::ScriptsContainer>(c.lua.get(), "Global");
            c.globals->setAutoStartConf(c.conf.getGlobalConf());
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
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR start: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::update(double dt, double simulation_time, double game_time)
    {
        Core& c = *mCore;
        if (!c.globals)
            return;
        Capture cap(c);
        try
        {
            c.simTime = simulation_time;
            c.gameTime = game_time;
            c.globals->processTimers(simulation_time, game_time);
            c.globals->update(float(dt));
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR update: " << e.what() << "\n";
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
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                bin = LuaUtil::serialize(toLua(c.lua->unsafeState(), data));
            });
            c.globals->receiveEvent(utf8(name), bin);
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR event: " << e.what() << "\n";
        }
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
            for (const ESM::LuaScript& s : saved.mScripts)
            {
                Dictionary d;
                d["script"] = String(std::string(c.conf[s.mScriptId].mScriptPath.value()).c_str());
                d["data"] = bytes(s.mData);
                Array timers;
                for (const ESM::LuaTimer& t : s.mTimers)
                {
                    Dictionary td;
                    td["game_time"] = t.mType == ESM::LuaTimer::Type::GAME_TIME;
                    td["time"] = t.mTime;
                    td["callback"] = String(t.mCallbackName.c_str());
                    td["argument"] = bytes(t.mCallbackArgument);
                    timers.push_back(td);
                }
                d["timers"] = timers;
                out.push_back(d);
            }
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
            c.globals->load(scripts);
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
            out.push_back(String::utf8(l.c_str(), int(l.size())));
        mCore->log.clear();
        return out;
    }

    void MWLuaRuntime::_bind_methods()
    {
        ClassDB::bind_method(D_METHOD("setup", "lua_libs", "data_dirs", "omwscripts"), &MWLuaRuntime::setup);
        ClassDB::bind_method(D_METHOD("script_count"), &MWLuaRuntime::script_count);
        ClassDB::bind_method(D_METHOD("lua_version"), &MWLuaRuntime::lua_version);
        ClassDB::bind_method(D_METHOD("start_global_scripts"), &MWLuaRuntime::start_global_scripts);
        ClassDB::bind_method(D_METHOD("update", "dt", "simulation_time", "game_time"), &MWLuaRuntime::update);
        ClassDB::bind_method(D_METHOD("send_global_event", "name", "data"), &MWLuaRuntime::send_global_event);
        ClassDB::bind_method(D_METHOD("save_global"), &MWLuaRuntime::save_global);
        ClassDB::bind_method(D_METHOD("load_global", "saved"), &MWLuaRuntime::load_global);
        ClassDB::bind_method(D_METHOD("take_log"), &MWLuaRuntime::take_log);
    }
}
