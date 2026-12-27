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
        void use_item(const godot::String& sid, const godot::String& actor, bool force); // OnUseItem
        godot::String resource_usage(const godot::String& selected, const godot::String& selected_name) const;
        int sync_lua_controls(const godot::String& sid, double side, double move, bool jump, bool run, bool sneak, bool attacking);
        godot::Dictionary update_lua_controls(
            const godot::String& sid, bool is_player, const godot::Dictionary& state); // Actors::updateLuaControls
        void reset_lua_jump(const godot::String& sid);
        void animation_text_key(const godot::String& actor, const godot::String& text_key);
        void animation_ended(const godot::String& actor, const godot::String& group, double time, double completion,
            const godot::String& start_key, const godot::String& stop_key);
        void new_exterior(const godot::String& cell_id); // LuaManager::exteriorCreated
        void apply_magic_effects(const godot::String& target, const godot::Dictionary& data);
        void magic_projectile_hit(const godot::Dictionary& data);
        void object_dropped(const godot::String& obj, const godot::String& actor, const godot::Vector3& pos, double yaw, bool placed);
        void viewport_resized(int width, int height);
        void actor_hit(const godot::String& victim, const godot::Dictionary& data); // LuaManager::onHit
        bool play_animation(const godot::String& actor, const godot::String& group, const godot::Dictionary& options);
        bool actor_ai_disabled(const godot::String& sid) const;
        bool has_local_scripts(const godot::String& sid) const;
        void quest_updated(const godot::String& quest, int stage); // PlayerScripts::onQuestUpdate
        // Klatka: update (zdarzenia, timery, handlery silnika, onUpdate), synchronized_update (onNewGame, onFrame
        // gracza, opóźnione akcje) – kolejność jak w OpenMW (update w wątku Lua, potem synchronizedUpdate).
        void update(double dt, double simulation_time, double game_time);
        void update_frame(double dt, bool paused, double simulation_time, double game_time);
        void synchronized_update();
        void profile_start(int interval_ms);
        godot::Dictionary profile_stop();
        godot::Dictionary take_perf(); // czas części update_frame od ostatniego pytania (ms)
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

        // --- etap 11B: MENU, wejście, magazyn, zdarzenia mechaniki ---
        // LuaManager::inputEvent: type – MWBase::LuaManager::InputEvent (0 KeyPressed … 10 MouseWheel), value:
        // klawisz {"sym","scancode","mod"} (SDL), liczba (przycisk/akcja) albo {"x","y"} (kółko). to_player=false
        // gdy okno modalne/konsola (wtedy tylko MENU).
        void input_event(int type, const godot::Variant& value, bool to_player);
        void set_main_menu(bool main_menu); // GM_MainMenu w stosie GUI
        void ui_mode_changed(const godot::String& arg); // LuaManager::uiModeChanged
        void skill_used(const godot::String& actor, const godot::String& skill, int use_type, double scale);
        void skill_level_up(const godot::String& actor, const godot::String& skill, const godot::String& source);
        void jail_time_served(const godot::String& actor, int days);
        // LuaManager::onDialogueResponse: zdarzenie lokalne gracza „DialogueResponse”
        void dialogue_response(const godot::String& actor, const godot::String& type, const godot::String& record,
            const godot::String& info);
        void actor_died(const godot::String& actor); // zdarzenie lokalne „Died”
        void game_ended(); // LuaManager::gameEnded – onStateChanged w MENU
        void no_game(); // LuaManager::noGame – clear + onStateChanged
        bool console_command(const godot::String& mode, const godot::String& command, const godot::String& selected);
        void send_menu_event(const godot::String& name, const godot::Variant& data);
        // Zdarzenie widżetu openmw.ui (gospodarz → callback z layoutu: mouseClick, textChanged, …)
        bool ui_event(const godot::String& node, const godot::String& name, const godot::Variant& arg);
        // LuaManager::savePermanentStorage (OpenMW: przy wyjściu z gry)
        void save_permanent_storage();
        godot::Variant run_menu_snippet(const godot::String& code);
        godot::Dictionary input_action_values(); // stan rejestru akcji (testy)

    protected:
        static void _bind_methods();

    private:
        std::unique_ptr<Core> mCore;
    };
}
