// OpenMWGodot – etap 11B: środowisko Lua zgodne z OpenMW 0.51.
// Rdzeń z OpenMW bez przepisywania: components/lua (LuaState z piaskownicą, ScriptsContainer, openmw.util,
// openmw.async, serializacja), sol3 i LuaJIT jak w OpenMW. Ta klasa jest cienką warstwą między Godotem a tym rdzeniem;
// powiązania silnika (openmw.core, openmw.world, openmw.types …) dochodzą kolejnymi krokami przez most do stanu gry.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <memory>

namespace mwlua
{
    struct Core;

    class MWLuaRuntime : public godot::RefCounted
    {
        GDCLASS(MWLuaRuntime, godot::RefCounted)

    public:
        MWLuaRuntime();
        ~MWLuaRuntime() override;

        // lua_libs: katalog z util.lua (components/lua/util.lua OpenMW – biblioteki wewnętrzne), data_dirs: katalogi
        // danych w kolejności VFS (późniejszy wygrywa), omwscripts: treści plików .omwscripts w kolejności ładowania.
        bool setup(const godot::String& lua_libs, const godot::PackedStringArray& data_dirs,
            const godot::PackedStringArray& omwscripts);
        int script_count() const;
        godot::String lua_version() const;
        // Skrypty GLOBAL z konfiguracji (jak LuaManager: mGlobalScripts.addAutoStartedScripts()).
        void start_global_scripts();
        // Klatka: timery (czas symulacji i gry), potem onUpdate(dt).
        void update(double dt, double simulation_time, double game_time);
        // Zdarzenie do skryptów globalnych (world.sendGlobalEvent / core.sendGlobalEvent); dane: Dictionary, Array,
        // liczby, tekst, bool – zamieniane na tablicę Lua i serializowane jak w OpenMW.
        void send_global_event(const godot::String& name, const godot::Variant& data);
        // Stan skryptów globalnych do zapisu gry (ScriptsContainer::save): [{script, data, timers: [...]}].
        godot::Array save_global() const;
        void load_global(const godot::Array& saved);
        // Wiersze dziennika (print skryptów, błędy) od ostatniego odczytu.
        godot::PackedStringArray take_log();

    protected:
        static void _bind_methods();

    private:
        std::unique_ptr<Core> mCore;
    };
}
