// OpenMWGodot – etap 11B: środowisko Lua zgodne z OpenMW 0.51.
// Rdzeń z OpenMW bez przepisywania: components/lua (LuaState z piaskownicą i limitami, ScriptsContainer, openmw.util,
// openmw.async, serializacja), sol3 i LuaJIT jak w OpenMW. Ta klasa odpowiada MWLua::LuaManager
// (apps/openmw/mwlua/luamanagerimp.cpp): skrypty globalne, lokalne (per obiekt) i gracza, kolejki zdarzeń
// (dostarczane w następnej klatce – LuaEvents), zdarzenia silnika (EngineEvents), opóźnione akcje (DelayedAction –
// zmiany świata po aktualizacji Lua), zapis i odczyt. Powiązania openmw.core/world/types/self/nearby … definiuje
// warstwa w Lua portu (godot/mwlua/mwport), która pyta o stan gry obiekt-gospodarza w GDScripcie
// (mw_lua_host.gd, metoda lua_call(op, args)).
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
        // Tryb samego rdzenia (bez gospodarza): tylko openmw.util/openmw.async, skrypty GLOBAL.
        bool setup(const godot::String& lua_libs, const godot::PackedStringArray& data_dirs,
            const godot::PackedStringArray& omwscripts);
        // Pełny tryb: dodatkowo katalog warstwy API portu (godot/mwlua), gospodarz (Object z lua_call(op, args)),
        // ustawienia [Lua] (instruction limit per call, memory limit, small alloc max size, gc steps per frame).
        bool setup_game(const godot::String& lua_libs, const godot::String& port_libs,
            const godot::PackedStringArray& data_dirs, const godot::PackedStringArray& omwscripts, godot::Object* host,
            const godot::Dictionary& settings);
        int script_count() const;
        godot::String lua_version() const;

        // --- cykl gry (LuaManager) ---
        void start_global_scripts(); // addAutoStartedScripts skryptów GLOBAL (nowa gra lub przed load)
        void new_game(); // LuaManager::newGameStarted – onNewGame w synchronized_update
        void game_loaded(); // LuaManager::gameLoaded – po load(); skrypty bez zapisu dostają onInit
        // setupPlayer: skrypty PLAYER, aktywny, onActive i onPlayerAdded (zdarzenie silnika).
        void set_player(const godot::String& sid, const godot::String& record_id);
        // objectAddedToScene: type – nazwa typu jak w openmw.types („NPC”, „Creature”, „Weapon” …).
        void object_added(const godot::String& sid, const godot::String& type, const godot::String& record_id);
        void object_removed(const godot::String& sid); // objectRemovedFromScene
        void object_deleted(const godot::String& sid); // obiekt usunięty ze świata – skrypty lokalne znikają
        void object_activated(const godot::String& sid, const godot::String& actor); // EngineEvents::OnActivate
        void object_teleported(const godot::String& sid); // OnTeleported
        void actor_consumed(const godot::String& actor, const godot::String& item); // OnConsume
        void quest_updated(const godot::String& quest, int stage); // PlayerScripts::onQuestUpdate
        // Klatka: update (zdarzenia, timery, handlery silnika, onUpdate), synchronized_update (onNewGame, onFrame
        // gracza, opóźnione akcje) – kolejność jak w OpenMW (update w wątku Lua, potem synchronizedUpdate).
        void update(double dt, double simulation_time, double game_time);
        void update_frame(double dt, bool paused, double simulation_time, double game_time);
        void synchronized_update();
        // Zdarzenie do skryptów globalnych z GDScriptu (np. testy, MWScript) – w kolejce jak core.sendGlobalEvent.
        void send_global_event(const godot::String& name, const godot::Variant& data);
        void send_local_event(const godot::String& sid, const godot::String& name, const godot::Variant& data);
        // Zapis gry: {"global": [...], "locals": {sid: [...]}, "events": [...]} – ScriptsContainer::save i kolejki
        godot::Dictionary save() const;
        void load(const godot::Dictionary& saved);
        void clear(); // LuaManager::clear – przed nową grą / wczytaniem
        // Zgodność z krokiem 1 (tylko skrypty globalne).
        godot::Array save_global() const;
        void load_global(const godot::Array& saved);
        // Wiersze dziennika (print skryptów, błędy) od ostatniego odczytu.
        godot::PackedStringArray take_log();
        // Pomiary: pamięć Lua, liczba kontenerów, aktywne, kolejki.
        godot::Dictionary stats() const;
        // Uruchomienie fragmentu Lua w kontekście globalnym portu (testy regresji i porównania MCP; kod widzi tylko
        // pakiety skryptu globalnego, wynik – serializowalna wartość zamieniona na Variant).
        godot::Variant run_global_snippet(const godot::String& code);
        godot::Variant run_local_snippet(const godot::String& sid, const godot::String& code);

    protected:
        static void _bind_methods();

    private:
        std::unique_ptr<Core> mCore;
    };
}
