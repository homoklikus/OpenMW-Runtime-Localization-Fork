#include "mw_lua_runtime.h"
#include <components/lua/util.hpp>
#include <cmath>
#include <iomanip>
#include "mw_lua_objects.h"
#include "port_input.h"
#include "port_packages.h"

#include <cmath>
#include <components/esm/defs.hpp>
#include <components/esm/luascripts.hpp>
#include <components/esm/refid.hpp>
#include <components/lua/asyncpackage.hpp>
#include <components/l10n/manager.hpp>
#include <components/lua/configuration.hpp>
#include <components/lua/inputactions.hpp>
#include <components/lua/l10n.hpp>
#include <components/lua/luastate.hpp>
#include <components/lua/scriptscontainer.hpp>
#include <components/lua/serialization.hpp>
#include <components/lua/storage.hpp>
#include <components/lua/utilpackage.hpp>
#include <components/vfs/filesystemarchive.hpp>
#include <components/vfs/manager.hpp>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <luajit.h>

// LuaJIT (tools/build_mw_lua.sh, poprawka lj_record.c): kod skompilowany sprawdza tę flagę na początku śladu i przy ustawionej
// wraca do interpretera. Hak licznika z LuaState (profiler OpenMW, stale włączony) sam ruchu ze śladów nie wypycha.
extern "C" volatile unsigned char lj_mwgodot_stop;

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <filesystem>
#include <iostream>
#include <map>
#include <unordered_map>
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
                &mOnNewExteriorHandlers, &mOnDroppedHandlers, &mOnPlacedHandlers, &mOnProjectileHit });
        }
        void onDropped(const PortObj& o, const PortObj& actor, const osg::Vec3f& pos, const LuaUtil::TransformQ& rot)
        {
            callEngineHandlers(mOnDroppedHandlers, o, actor, pos, rot);
        }
        void onPlaced(const PortObj& o, const PortObj& actor, const osg::Vec3f& pos, const LuaUtil::TransformQ& rot)
        {
            callEngineHandlers(mOnPlacedHandlers, o, actor, pos, rot);
        }
        void onProjectileHit(const sol::table& projectile, const sol::table& hitResult)
        {
            callEngineHandlers(mOnProjectileHit, projectile, hitResult);
        }
        void newGameStarted() { callEngineHandlers(mNewGameHandlers); }
        void objectActive(const PortObj& o) { callEngineHandlers(mObjectActiveHandlers, o); }
        void actorActive(const PortObj& o) { callEngineHandlers(mActorActiveHandlers, o); }
        void itemActive(const PortObj& o) { callEngineHandlers(mItemActiveHandlers, o); }
        void playerAdded(const PortObj& o) { callEngineHandlers(mPlayerAddedHandlers, o); }
        void onActivate(const PortObj& o, const PortObj& actor) { callEngineHandlers(mOnActivateHandlers, o, actor); }
        void onNewExterior(const sol::object& cell) { callEngineHandlers(mOnNewExteriorHandlers, cell); }
        void onUseItem(const PortObj& o, const PortObj& actor, bool force)
        {
            callEngineHandlers(mOnUseItemHandlers, o, actor, force);
        }

    private:
        EngineHandlerList mObjectActiveHandlers{ "onObjectActive" };
        EngineHandlerList mActorActiveHandlers{ "onActorActive" };
        EngineHandlerList mItemActiveHandlers{ "onItemActive" };
        EngineHandlerList mNewGameHandlers{ "onNewGame" };
        EngineHandlerList mPlayerAddedHandlers{ "onPlayerAdded" };
        EngineHandlerList mOnActivateHandlers{ "onActivate" };
        EngineHandlerList mOnUseItemHandlers{ "_onUseItem" };
        EngineHandlerList mOnNewExteriorHandlers{ "onNewExterior" };
        EngineHandlerList mOnDroppedHandlers{ "onDropped" };
        EngineHandlerList mOnPlacedHandlers{ "onPlaced" };
        EngineHandlerList mOnProjectileHit{ "_onProjectileHit" };
    };

    // MWBase::LuaManager::ActorControls (apps/openmw/mwbase/luamanager.hpp) – self.controls skryptów lokalnych;
    // mUse – MWMechanics::AttackType (NoAttack, Any, Chop, Slash, Thrust)
    struct ActorControls
    {
        bool mDisableAI = false;
        bool mChanged = false;
        bool mJump = false;
        bool mRun = false;
        bool mSneak = false;
        float mMovement = 0;
        float mSideMovement = 0;
        float mPitchChange = 0;
        float mYawChange = 0;
        int mUse = 0;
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
            {
                // PlayerScripts: InputProcessor rejestruje handlery wejścia przed pozostałymi (jak w OpenMW)
                mInput = std::make_unique<InputProcessor<LocalScripts>>(this);
                registerEngineHandlers({ &mConsoleCommandHandlers, &mOnFrameHandlers, &mQuestUpdate,
                    &mViewportResizedHandlers, &mUiModeChanged });
            }
        }
        void processInputEvent(const PortInputEvent& event)
        {
            if (mInput)
                mInput->processInputEvent(event);
        }
        void onSkillUse(std::string_view skillId, int useType, float scale)
        {
            callEngineHandlers(mOnSkillUse, skillId, useType, scale);
        }
        void onSkillLevelUp(std::string_view skillId, std::string_view source)
        {
            callEngineHandlers(mOnSkillLevelUp, skillId, source);
        }
        void onViewportResized(int w, int h) { callEngineHandlers(mViewportResizedHandlers, w, h); }
        void onJailTimeServed(int days) { callEngineHandlers(mOnJailTimeServed, days); }
        // LocalScripts::onAnimationTextKey / onPlayAnimation / onAnimationEnded (localscripts.hpp)
        void onAnimationTextKey(std::string_view group, std::string_view key)
        {
            callEngineHandlers(mOnAnimationTextKeyHandlers, group, key);
        }
        bool onPlayAnimation(std::string_view group, const sol::table& options)
        {
            callEngineHandlers(mOnPlayAnimationHandlers, group, options);
            return !mOnPlayAnimationHandlers.mList.empty();
        }
        void onAnimationEnded(std::string_view group, std::string_view startKey, std::string_view stopKey, float time,
            float completion)
        {
            callEngineHandlers(mOnAnimationEndedHandlers, group, startKey, stopKey, time, completion);
        }
        bool hasPlayAnimationHandlers() const { return !mOnPlayAnimationHandlers.mList.empty(); }
        // ScriptsContainer::callInterface (jak LocalScripts::callPlayerInterface w OpenMW) – dla fragmentów testowych
        sol::object interfaceCall(std::string_view iface, std::string_view fn, sol::object a, sol::object b)
        {
            std::optional<sol::object> r = callInterface<sol::object>(iface, fn, a, b);
            return r ? *r : sol::object(sol::lua_nil);
        }
        // PlayerScripts::uiModeChanged: arg – obiekt z pushGuiMode albo brak
        void uiModeChanged(const std::string& arg, bool byLuaAction)
        {
            if (arg.empty())
                callEngineHandlers(mUiModeChanged, byLuaAction);
            else
                callEngineHandlers(mUiModeChanged, byLuaAction, PortObj{ arg, ObjKind::Local });
        }
        bool consoleCommand(const std::string& mode, const std::string& command, const sol::object& selected)
        {
            callEngineHandlers(mConsoleCommandHandlers, mode, command, selected);
            return !mConsoleCommandHandlers.mList.empty();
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
        // LocalScripts::SelfObject::mControls – współdzielone z wartością Lua (self.controls)
        std::shared_ptr<ActorControls> mControls = std::make_shared<ActorControls>();

    private:
        friend class InputProcessor<LocalScripts>;
        std::unique_ptr<InputProcessor<LocalScripts>> mInput;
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
        EngineHandlerList mViewportResizedHandlers{ "onViewportResized" };
        EngineHandlerList mUiModeChanged{ "_onUiModeChanged" };
    };

    // apps/openmw/mwlua/menuscripts.hpp
    class MenuScripts : public LuaUtil::ScriptsContainer
    {
    public:
        MenuScripts(LuaUtil::LuaState* lua)
            : LuaUtil::ScriptsContainer(lua, "Menu")
            , mInputProcessor(this)
        {
            registerEngineHandlers({ &mOnFrameHandlers, &mStateChanged, &mConsoleCommandHandlers,
                &mViewportResizedHandlers, &mUiModeChanged });
        }

        void processInputEvent(const PortInputEvent& event) { mInputProcessor.processInputEvent(event); }

        void onFrame(float dt) { callEngineHandlers(mOnFrameHandlers, dt); }

        void stateChanged() { callEngineHandlers(mStateChanged); }

        void onViewportResized(int w, int h) { callEngineHandlers(mViewportResizedHandlers, w, h); }

        bool consoleCommand(const std::string& consoleMode, const std::string& command)
        {
            callEngineHandlers(mConsoleCommandHandlers, consoleMode, command);
            return !mConsoleCommandHandlers.mList.empty();
        }

        void uiModeChanged() { callEngineHandlers(mUiModeChanged); }

    private:
        friend class InputProcessor<MenuScripts>;
        InputProcessor<MenuScripts> mInputProcessor;
        EngineHandlerList mOnFrameHandlers{ "onFrame" };
        EngineHandlerList mStateChanged{ "onStateChanged" };
        EngineHandlerList mViewportResizedHandlers{ "onViewportResized" };
        EngineHandlerList mConsoleCommandHandlers{ "onConsoleCommand" };
        EngineHandlerList mUiModeChanged{ "_onUiModeChanged" };
    };

    // apps/openmw/mwlua/loadscripts.hpp: skrypty LOAD (onContentFilesLoaded) – openmw.content przy starcie
    class LoadScripts : public LuaUtil::ScriptsContainer
    {
    public:
        LoadScripts(LuaUtil::LuaState* lua)
            : LuaUtil::ScriptsContainer(lua, "Load")
        {
            registerEngineHandlers({ &mContentFilesLoadedHandlers });
        }

        void contentFilesLoaded() { callEngineHandlers(mContentFilesLoadedHandlers); }

    private:
        EngineHandlerList mContentFilesLoadedHandlers{ "onContentFilesLoaded" };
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
    struct EvSkillUse
    {
        std::string actor, skill;
        int useType;
        float scale;
    };
    struct EvSkillLevelUp
    {
        std::string actor, skill, source;
    };
    struct EvUseItem // EngineEvents::OnUseItem (LuaManager::useItem)
    {
        std::string obj, actor;
        bool force;
    };
    struct EvJailTimeServed
    {
        std::string actor;
        int days;
    };
    struct EvAnimTextKey // EngineEvents::OnAnimationTextKey
    {
        std::string actor, group, key;
    };
    struct EvAnimEnded // EngineEvents::OnAnimationEnded
    {
        std::string actor, group, startKey, stopKey;
        float time, completion;
    };
    struct EvNewExterior // EngineEvents::OnNewExterior (WorldModel: komórka zewnętrzna spoza danych)
    {
        std::string cell;
    };
    struct EvDropped // EngineEvents::OnDropped / OnPlaced (0.52)
    {
        std::string obj, actor;
        osg::Vec3f pos;
        float yaw;
        bool placed;
    };
    using EngineEvent = std::variant<EvActive, EvInactive, EvTeleported, EvActivate, EvConsume, EvSkillUse,
        EvSkillLevelUp, EvJailTimeServed, EvUseItem, EvAnimTextKey, EvAnimEnded, EvNewExterior,
        EvDropped>;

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

    // Strażnik zawieszonych skryptów: hak licznika (limit instrukcji na wywołanie, LuaState::countHook) działa tylko w
    // interpreterze, więc pętla skompilowana przez JIT trwałaby bez końca (tak jest w OpenMW). Gdy wejście do Lua trwa
    // dłużej niż LIMIT_MS, ślady wracają do interpretera i liczy się zwykły limit instrukcji. Nic nie jest przerywane wprost.
    class HangGuard
    {
    public:
        static constexpr int64_t LIMIT_MS = 2000;
        static int64_t now()
        {
            return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
        }
        void enter()
        {
            if (mDepth++ == 0)
            {
                if (!mThread.joinable())
                    mThread = std::thread([this] { run(); });
                mStart.store(now(), std::memory_order_relaxed);
            }
        }
        void leave()
        {
            if (--mDepth == 0)
            {
                mStart.store(0, std::memory_order_relaxed);
                lj_mwgodot_stop = 0;
            }
        }
        ~HangGuard()
        {
            {
                std::lock_guard<std::mutex> l(mMutex);
                mQuit = true;
            }
            mCond.notify_all();
            if (mThread.joinable())
                mThread.join();
        }

    private:
        void run()
        {
            std::unique_lock<std::mutex> l(mMutex);
            while (!mCond.wait_for(l, std::chrono::milliseconds(250), [this] { return mQuit; }))
            {
                const int64_t t = mStart.load(std::memory_order_relaxed);
                if (t != 0 && now() - t > LIMIT_MS)
                    lj_mwgodot_stop = 1;
            }
        }
        int mDepth = 0; // tylko wątek gry
        std::atomic<int64_t> mStart{ 0 };
        std::thread mThread;
        std::mutex mMutex;
        std::condition_variable mCond;
        bool mQuit = false;
    };

    struct Core
    {
        HangGuard hang;
        std::unique_ptr<VFS::Manager> vfs;
        ESM::LuaScriptsCfg cfg;
        uint64_t smallAlloc = 1024; // [Lua] small alloc max size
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
        double lapMs[8] = {}; // --perf: czas części update_frame (take_perf)
        std::vector<std::string> log;
        // etap 11B: skrypty MENU, magazyn (openmw.storage), l10n, rejestry wejścia (LuaManager)
        std::unique_ptr<MenuScripts> menu;
        // magazyny trzymają wartości i callbacki Lua – niszczone przed LuaState (inaczej odwołania do zwolnionego stanu)
        std::unique_ptr<LuaUtil::LuaStorage> globalStoragePtr, playerStoragePtr;
        std::string storageDir; // katalog global_storage.bin / player_storage.bin (userConfigPath OpenMW)
        std::unique_ptr<L10n::Manager> l10n;
        std::map<std::string, std::string, std::less<>> gmstStrings; // GMST dla l10n (trwałe wskaźniki)
        std::unordered_map<std::string, String> opNames; // nazwy operacji gospodarza jako String Godota
        const StringName luaCall = "lua_call";
        LuaUtil::InputAction::Registry inputActions;
        LuaUtil::InputTrigger::Registry inputTriggers;
        InputContext inputCtx;
        std::vector<PortInputEvent> inputEvents, menuInputEvents;
        std::vector<Event> menuEvents;
        bool mainMenu = false;
        bool processingInput = false; // LuaManager::mProcessingInputEvents (castRenderingRay)
        // LuaManager::mQueuedCallbacks (queueCallback: wynik asyncCastRenderingRay) – wywoływane na początku update
        std::vector<std::pair<LuaUtil::Callback, sol::main_object>> queuedCallbacks;
        bool runningSync = false; // LuaManager::mRunningSynchronizedUpdates // GM_MainMenu w stosie trybów GUI – zdarzenia wejścia tylko do MENU
        std::optional<std::string> delayedUiModeArg;
        std::vector<std::pair<std::string, std::string>> uiMessages;
        std::vector<std::pair<std::string, Array>> consoleMessages;

        LocalScripts* local(const std::string& id)
        {
            auto it = locals.find(id);
            return it == locals.end() ? nullptr : it->second.get();
        }

        // Aktywne kontenery w kolejności `active` (klucze to długie napisy ze wspólnym początkiem – wyszukiwanie co klatkę kilka razy
        // na aktora było droższe od samych skryptów). Zbudowane od nowa po zmianie zbioru albo kontenerów (rev).
        struct ActiveLocal
        {
            std::string id;
            LocalScripts* scripts;
        };
        std::vector<ActiveLocal> activeList;
        uint64_t rev = 1, listRev = 0;
        // fn(LocalScripts&) dla każdego aktywnego; skrypt może w trakcie zmienić zbiór – dalej wtedy zwykłe wyszukiwanie
        template <class F>
        void forActive(F&& fn)
        {
            if (listRev != rev)
            {
                activeList.clear();
                for (auto it = active.begin(); it != active.end();)
                {
                    if (LocalScripts* ls = local(*it))
                    {
                        activeList.push_back({ *it, ls });
                        ++it;
                    }
                    else
                        it = active.erase(it);
                }
                listRev = rev;
            }
            const uint64_t at = rev;
            std::vector<ActiveLocal> list;
            list.swap(activeList); // na czas przebiegu poza polem (zagnieżdżone wywołanie zbuduje własną)
            listRev = 0;
            for (const ActiveLocal& a : list)
                if (LocalScripts* ls = rev == at ? a.scripts : local(a.id))
                    fn(*ls);
            if (rev == at)
            {
                activeList.swap(list);
                listRev = at;
            }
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
                core.hang.enter();
            }
            ~Capture()
            {
                core.hang.leave();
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
            { mCore->locals.clear(); ++mCore->rev; }
            mCore->globals.reset();
            mCore->menu.reset();
            mCore->inputActions.clear(true);
            mCore->inputTriggers.clear(true);
            mCore->globalStoragePtr.reset();
            mCore->playerStoragePtr.reset();
            mCore->lua.reset();
        }
    }

    static void registerObjectTypes(Core& c, sol::state_view s)
    {
        // Pola i metody obiektów oraz list definiuje warstwa API (mwport.api, native.setObjectMeta): metafunkcje
        // typu przekazują wywołanie do jej funkcji. Tożsamość (==) po sid – jak MWLua::Object (RefNum).
        Core* cp = &c;
        // Wywołanie na stanie skryptu (this_state), nie na głównym: gdy skrypt działa w korutynie, główny stan jest
        // w trakcie coroutine.resume i LuaJIT zwracałby z niego nil (OpenMW liczy metafunkcje w C++ na stanie wołającego)
        auto fwd = [](lua_State* L, const sol::main_protected_function& f, auto&&... args) -> sol::object {
            if (!f.valid())
                throw std::runtime_error("MWGodot: object API not initialised");
            sol::protected_function fn(L, f);
            sol::protected_function_result r = fn(std::forward<decltype(args)>(args)...);
            if (!r.valid())
            {
                sol::error err = r;
                throw std::runtime_error(err.what());
            }
            return r.get<sol::object>();
        };
        s.new_usertype<PortObj>("MWGodotObject", sol::no_constructor, sol::meta_function::equal_to,
            // MWLua::Object (RefNum); SelfObject ma osobny usertype (__eq Lua 5.1 – różne metametody → false):
            // self == self.object daje false, jak w OpenMW
            [](const PortObj& a, const PortObj& b) {
                return a.mId == b.mId && ((a.mKind == ObjKind::Self) == (b.mKind == ObjKind::Self));
            },
            sol::meta_function::index,
            [cp, fwd](const PortObj& o, sol::stack_object key, sol::this_state ts) { return fwd(ts, cp->objIndex, o, key); },
            sol::meta_function::new_index,
            [cp, fwd](const PortObj& o, sol::stack_object key, sol::stack_object v, sol::this_state ts) {
                fwd(ts, cp->objNewIndex, o, key, v);
            },
            sol::meta_function::to_string, [cp, fwd](const PortObj& o, sol::this_state ts) { return fwd(ts, cp->objToString, o); });
        s.new_usertype<PortList>("MWGodotObjectList", sol::no_constructor, sol::meta_function::index,
            [cp, fwd](const PortList& l, sol::stack_object key, sol::this_state ts) { return fwd(ts, cp->listIndex, l, key); },
            sol::meta_function::length, [](const PortList& l) { return l.mIds->size(); },
            // ipairsForArray: (iterator, lista, 0) – iterator z warstwy API
            // (ta sama lista, nie kopia – warstwa API pamięta obiekty list sceny)
            sol::meta_function::pairs,
            [cp](const sol::stack_object& l) { return std::make_tuple(sol::main_object(cp->listPairs), sol::main_object(l), 0); },
            sol::meta_function::ipairs,
            [cp](const sol::stack_object& l) { return std::make_tuple(sol::main_object(cp->listPairs), sol::main_object(l), 0); },
            sol::meta_function::to_string, [](const PortList& l) {
                return "{" + std::to_string(l.mIds->size()) + " objects}"; });
        // localscripts.cpp initializeSelfPackage: usertype ActorControls – każdy zapis ustawia mChanged
        {
            using AC = ActorControls;
            sol::usertype<AC> controls = s.new_usertype<AC>("ActorControls", sol::no_constructor);
#define MWG_CONTROL(TYPE, FIELD)                                                                                     \
    sol::property([](const AC& c) { return c.FIELD; },                                                                 \
        [](AC& c, const TYPE& v) {                                                                                     \
            c.FIELD = v;                                                                                               \
            c.mChanged = true;                                                                                         \
        })
            controls["movement"] = MWG_CONTROL(float, mMovement);
            controls["sideMovement"] = MWG_CONTROL(float, mSideMovement);
            controls["pitchChange"] = MWG_CONTROL(float, mPitchChange);
            controls["yawChange"] = MWG_CONTROL(float, mYawChange);
            controls["run"] = MWG_CONTROL(bool, mRun);
            controls["sneak"] = MWG_CONTROL(bool, mSneak);
            controls["jump"] = MWG_CONTROL(bool, mJump);
            // MWMechanics::AttackType bez sprawdzania zakresu (sol2 rzutuje liczbę na enum – jak OpenMW)
            controls["use"] = MWG_CONTROL(int, mUse);
#undef MWG_CONTROL
        }
        auto call = [](lua_State* L, const sol::main_table& impl, const char* name, auto&&... args) -> sol::object {
            sol::object f = sol::table(L, impl)[name];
            if (f.get_type() != sol::type::function)
                return sol::lua_nil;
            sol::protected_function_result r = f.as<sol::protected_function>()(std::forward<decltype(args)>(args)...);
            if (!r.valid())
            {
                sol::error err = r;
                throw std::runtime_error(err.what());
            }
            return r.get<sol::object>();
        };
        s.new_usertype<PortProxy>("MWGodotProxy", sol::no_constructor, sol::meta_function::index,
            [call](const PortProxy& p, sol::stack_object key, sol::this_state ts) { return call(ts, p.impl, "index", key); },
            sol::meta_function::new_index,
            [](const PortProxy& p, sol::stack_object key, sol::stack_object v, sol::this_state ts) {
                sol::object f = sol::table(ts, p.impl)["newindex"];
                if (f.get_type() != sol::type::function)
                    throw std::runtime_error("Attempt to modify read-only table");
                sol::protected_function_result r = f.as<sol::protected_function>()(key, v);
                if (!r.valid())
                {
                    sol::error err = r;
                    throw std::runtime_error(err.what());
                }
            },
            sol::meta_function::length, [call](const PortProxy& p, sol::this_state ts) { return call(ts, p.impl, "len"); },
            sol::meta_function::pairs,
            [](const PortProxy& p, sol::this_state ts) {
                sol::protected_function_result r = sol::table(ts, p.impl).get<sol::protected_function>("pairs")();
                if (!r.valid())
                {
                    sol::error err = r;
                    throw std::runtime_error(err.what());
                }
                return std::make_tuple(r.get<sol::object>(0), r.get<sol::object>(1), r.get<sol::object>(2));
            },
            sol::meta_function::ipairs,
            [](const PortProxy& p, sol::this_state ts) {
                sol::protected_function_result r = sol::table(ts, p.impl).get<sol::protected_function>("pairs")();
                if (!r.valid())
                {
                    sol::error err = r;
                    throw std::runtime_error(err.what());
                }
                return std::make_tuple(r.get<sol::object>(0), r.get<sol::object>(1), r.get<sol::object>(2));
            },
            sol::meta_function::to_string, [call](const PortProxy& p, sol::this_state ts) {
                sol::object r = call(ts, p.impl, "tostring");
                return r.is<std::string>() ? r.as<std::string>() : std::string("userdata");
            });
    }

    static LocalScripts* createLocal(Core& c, const std::string& id, bool player);

    // [typ, recordId] obiektu – aktywnego (lista runtime) albo spoza aktywnych komórek (host „obj.info”)
    static std::pair<std::string, std::string> objectTypeOf(Core& c, const std::string& id)
    {
        if (auto it = c.objects.find(id); it != c.objects.end())
            return { it->second.type, it->second.recordId };
        if (c.host != nullptr)
        {
            Array args;
            args.push_back(gstr(id));
            Variant r = c.host->call("lua_call", gstr(std::string("obj.info")), args);
            if (r.get_type() == Variant::DICTIONARY)
            {
                Dictionary d = r;
                if (!d.has("__error"))
                    return { utf8(String(d.get("type", ""))), utf8(String(d.get("recordId", ""))) };
            }
        }
        return {};
    }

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
        n["fillList"] = [](const PortList& l, sol::table ids) {       // lista sceny: ta sama tożsamość, nowa zawartość
            l.mIds->clear();
            for (size_t i = 1; i <= ids.size(); ++i)
                l.mIds->push_back(ids.get<std::string>(i));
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
            // odczyt pola obiektu wprost funkcją warstwy API (bez przejścia Lua → C++ → Lua) – skrypty modów czytają
            // pola setek aktorów co klatkę
            sol::state_view lua(m.lua_state());
            sol::object mt = lua.registry()[sol::usertype_traits<PortObj>::metatable()];
            if (mt.is<sol::table>())
                mt.as<sol::table>().raw_set("__index", m.get<sol::object>("__index"));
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
            // nazwa metody i operacji utworzone raz (każde pytanie do gospodarza tworzyło je od nowa)
            auto it = cp->opNames.find(op);
            if (it == cp->opNames.end())
                it = cp->opNames.emplace(op, gstr(op)).first;
            Variant r = cp->host->call(cp->luaCall, it->second, args);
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
        // Player.sendMenuEvent / core.sendGlobalEvent z MENU: LuaEvents::addMenuEvent (dostarczane w
        // synchronized_update następnej klatki)
        n["sendMenuEvent"] = [cp](std::string name, const sol::object& data) {
            cp->menuEvents.push_back({ "menu", std::move(name), LuaUtil::serialize(data, &cp->globalSerializer) });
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
        n["float32"] = [](double v) { return double(float(v)); };
        n["realTime"] = [] {
            return LuaUtil::getRealTime(); // jeden zegar z timerami czasu rzeczywistego (0.52)
        };
        n["playerId"] = [cp] { return cp->player; };
        n["isSynchronizedUpdateRunning"] = [cp] { return cp->runningSync; };
        n["isProcessingInputEvents"] = [cp] { return cp->processingInput; };
        n["formIdText"] = [](unsigned int index, int contentFile) {
            return ESM::RefId(ESM::FormId{ index, contentFile }).serializeText();
        };
        n["queueCallback"] = [cp](const sol::table& callback, const sol::object& arg) {
            cp->queuedCallbacks.emplace_back(LuaUtil::Callback::fromLua(callback), sol::main_object(arg));
        };
        n["isActive"] = [cp](const std::string& id) { return cp->active.count(id) > 0 || id == cp->player; };
        n["hasLocalScripts"] = [cp](const std::string& id) { return cp->locals.count(id) > 0; };
        // SelfObject: controls (readonly_property → &mControls), enableAI (mControls.mDisableAI = !v)
        n["controls"] = [cp](const std::string& id) -> std::shared_ptr<ActorControls> {
            LocalScripts* ls = cp->local(id);
            if (ls == nullptr)
                throw std::runtime_error("MWGodot: no local scripts for " + id);
            return ls->mControls;
        };
        n["enableAI"] = [cp](const std::string& id, bool v) {
            LocalScripts* ls = cp->local(id);
            if (ls == nullptr)
                throw std::runtime_error("MWGodot: no local scripts for " + id);
            ls->mControls->mDisableAI = !v;
        };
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
        // biblioteka wewnętrzna portu (godot/mwlua/mwport/*.lua) w środowisku bibliotek wewnętrznych
        n["loadInternal"] = [cp](std::string_view name) {
            sol::function f = cp->lua->loadInternalLib(name);
            sol::set_environment(cp->lua->newInternalLibEnvironment(), f);
            return f;
        };
        // LuaUi::isValidContent: tabela z ui.content (metatablica z __Content; content.lua ukrywa ją przez __metatable)
        n["isUiContent"] = [](const sol::object& o) {
            if (o.get_type() != sol::type::table)
                return false;
            sol::table t = o;
            return t.traverse_get<sol::optional<bool>>(sol::metatable_key, "__Content").value_or(false);
        };
        n["callInterface"] = [cp](const std::string& id, std::string_view iface, std::string_view fn,
                                  sol::object a, sol::object b) -> sol::object {
            LocalScripts* ls = cp->local(id);
            if (!ls)
                return sol::lua_nil;
            return ls->interfaceCall(iface, fn, a, b);
        };
        n["newProxy"] = [](sol::table impl) { return PortProxy{ sol::main_table(impl) }; };
        // types.cpp addType: makeReadOnly z __tostring = nazwa typu – odczyt pól prosto z tabeli (bez wywołania z C++)
        n["makeTypeTable"] = [](sol::table t, std::string name) {
            sol::table ro = LuaUtil::makeReadOnly(t);
            sol::table meta = ro[sol::metatable_key];
            meta[sol::meta_function::to_string] = [name]() { return name; };
            return ro;
        };
        n["isCallback"] = [](const sol::object& o) { return LuaUtil::Callback::isLuaCallback(o); };
        // KeyEvent (SDL_Keysym) dla zdarzeń klawiatury widżetów UI
        n["makeKeyEvent"] = [](int sym, int scancode, int mod) {
            SDL_Keysym k{};
            k.sym = SDL_Keycode(sym);
            k.scancode = SDL_Scancode(scancode);
            k.mod = uint16_t(mod);
            return k;
        };
        // LuaManager::addUIMessage / addInGameConsoleMessage – wyświetlane w synchronized_update
        n["addUIMessage"] = [cp](std::string msg, std::string mode) { cp->uiMessages.push_back({ std::move(msg), std::move(mode) }); };
        n["addConsoleMessage"] = [cp](std::string msg, sol::table color) {
            Array c;
            for (int i = 1; i <= 3; ++i)
                c.push_back(color.get_or(i, 1.0));
            cp->consoleMessages.push_back({ std::move(msg), c });
        };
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
                // createLocalScripts: lista skryptów wbudowanych i autostartu wg typu i rekordu – także dla obiektu,
                // którego jeszcze nie ma w aktywnej komórce (createObject → addScript → teleport)
                auto [type, rec] = objectTypeOf(*cp, id);
                uint32_t esmType = esmTypeOf(type);
                if (id == cp->player)
                    ls->setAutoStartConf(cp->conf.getPlayerConf());
                else if (esmType != 0 && esmType != ESM::REC_STAT)
                    ls->setAutoStartConf(cp->conf.getLocalConf(esmType, ESM::RefId::stringRefId(rec), ESM::RefNum{}));
                ls->addAutoStartedScripts();
                if (cp->objects.count(id))
                {
                    ls->setActive(true, false);
                    { cp->active.insert(id); ++cp->rev; }
                }
            }
            ls->addCustomScript(scriptId, initData);
        };
        n["hasScript"] = [cp](const std::string& id, int scriptId) {
            LocalScripts* ls = cp->local(id);
            return ls != nullptr && ls->hasScript(scriptId);
        };
        n["isAutoStartedScript"] = [cp](const std::string& id, int scriptId) {
            LocalScripts* ls = cp->local(id);
            return ls != nullptr && ls->getAutoStartConf().count(scriptId) > 0;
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
            { c.locals[id] = std::move(ls); ++c.rev; }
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
        { c.locals.clear(); ++c.rev; }
        { c.active.clear(); ++c.rev; }
        c.objects.clear();
        c.globals.reset();
        c.menu.reset();
        c.inputActions.clear(true);
        c.inputTriggers.clear(true);
        c.globalStoragePtr.reset();
        c.playerStoragePtr.reset();
        c.lua.reset();
        c.globalStoragePtr = std::make_unique<LuaUtil::LuaStorage>();
        c.playerStoragePtr = std::make_unique<LuaUtil::LuaStorage>();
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
            // initCommonPackages: openmw.markup, openmw.vfs (oryginalne powiązania z jawnym VFS)
            c.lua->addCommonPackage("openmw.markup", mwlua::initMarkupPackage(s, c.vfs.get()));
            c.lua->addCommonPackage("openmw.vfs", MWLua::initVFSPackage(s, c.vfs.get()));
            registerObjectTypes(c, s);
        });
        c.globals = std::make_unique<GlobalScripts>(c.lua.get());
        c.globals->setSerializer(&c.globalSerializer);
        c.globals->setSavedDataDeserializer(&c.globalSerializer);
        c.globals->setAutoStartConf(c.conf.getGlobalConf());
        c.menu = std::make_unique<MenuScripts>(c.lua.get());
        c.menu->setSerializer(&c.globalSerializer);
        c.menu->setAutoStartConf(c.conf.getMenuConf());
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
            c.smallAlloc = st.mSmallAllocMaxSize;
            c.gcSteps = int(settings.get("gc steps per frame", 100));
            c.gameMode = true;
            c.host = host;
            setupCommon(c, lua_libs, port_libs, data_dirs, omwscripts, st, bool(settings.get("lua profiler", true)));
            // OMW::Engine::prepareEngine: L10n::Manager z [General] preferred locales, gmst overrides l10n;
            // GMST (typ string) z rekordów gry przez gospodarza
            c.l10n = std::make_unique<L10n::Manager>(c.vfs.get());
            std::vector<std::string> locales;
            {
                PackedStringArray pl = String(settings.get("preferred locales", "en")).split(",", false);
                for (int i = 0; i < pl.size(); ++i)
                    locales.push_back(utf8(pl[i].strip_edges()));
            }
            c.l10n->setPreferredLocales(locales, bool(settings.get("gmst overrides l10n", true)));
            Core* cp = &c;
            c.l10n->setGmstLoader([cp](std::string_view name) -> const std::string* {
                auto it = cp->gmstStrings.find(name);
                if (it != cp->gmstStrings.end())
                    return &it->second;
                if (cp->host == nullptr)
                    return nullptr;
                Array args;
                args.push_back(gstr(name));
                Variant r = cp->host->call("lua_call", "core.gmstString", args);
                if (r.get_type() != Variant::STRING)
                {
                    std::cout << "[E] GMST " << name << " not found\n";
                    return nullptr;
                }
                return &cp->gmstStrings.emplace(std::string(name), utf8(String(r))).first->second;
            });
            c.storageDir = utf8(String(settings.get("storage dir", "")));
            c.inputCtx.actions = &c.inputActions;
            c.inputCtx.triggers = &c.inputTriggers;
            c.inputCtx.host = [cp](const char* op, sol::object arg) -> sol::object {
                Array args;
                if (arg.valid() && arg != sol::lua_nil)
                    args.push_back(fromLua(arg));
                Variant r = cp->host->call("lua_call", String(op), args);
                return toLua(cp->lua->unsafeState(), r);
            };
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                sol::state_view s = c.lua->unsafeState();
                registerInputTypes(s);
                LuaUtil::LuaStorage::initLuaBindings(view);
                sol::table n = makeNative(c, s);
                sol::table storage(s, sol::create);
                storage["global"] = LuaUtil::LuaStorage::initGlobalPackage(view, c.globalStoragePtr.get());
                storage["menu"] = LuaUtil::LuaStorage::initMenuPackage(view, c.globalStoragePtr.get(), c.playerStoragePtr.get());
                storage["local"] = LuaUtil::LuaStorage::initLocalPackage(view, c.globalStoragePtr.get());
                storage["player"] = LuaUtil::LuaStorage::initPlayerPackage(view, c.globalStoragePtr.get(), c.playerStoragePtr.get());
                n["storage"] = storage;
                n["l10n"] = LuaUtil::initL10nLoader(s, c.l10n.get());
                sol::table input(s, sol::create);
                input["player"] = initInputPackage(s, c.inputCtx, false);
                input["menu"] = initInputPackage(s, c.inputCtx, true);
                n["input"] = input;
                n["scancodeName"] = [](int code) { return std::string(scancodeName(code)); };
                sol::function loader = c.lua->loadInternalLib("mwport.api");
                sol::environment env = c.lua->newInternalLibEnvironment();
                sol::set_environment(env, loader);
                sol::table api = LuaUtil::call(loader, n).get<sol::table>();
                c.api = sol::main_table(api);
                sol::table pkgs = c.api["globalPackages"]();
                for (auto& kv : pkgs)
                    c.globals->addPackage(kv.first.as<std::string>(), kv.second);
                sol::table mpkgs = c.api["menuPackages"]();
                for (auto& kv : mpkgs)
                    c.menu->addPackage(kv.first.as<std::string>(), kv.second);
                // LuaManager::initPostLoad / loadPermanentStorage
                c.playerStoragePtr->setActive(true);
                c.globalStoragePtr->setActive(true);
                if (!c.storageDir.empty())
                {
                    std::filesystem::path dir(c.storageDir);
                    if (std::filesystem::exists(dir / "global_storage.bin"))
                        c.globalStoragePtr->load(view.sol(), dir / "global_storage.bin");
                    if (std::filesystem::exists(dir / "player_storage.bin"))
                        c.playerStoragePtr->load(view.sol(), dir / "player_storage.bin");
                }
                c.globalStoragePtr->setActive(false);
                // LuaManager::initPreLoad + contentFilesLoaded (Engine::prepareEngine – przed skryptami MENU):
                // skrypty LOAD z pakietami openmw.core, openmw.content i openmw.storage (initLoadPackage), potem usunięte
                {
                    LoadScripts load(c.lua.get());
                    sol::table lpkgs = c.api["loadPackages"]();
                    for (auto& kv : lpkgs)
                        load.addPackage(kv.first.as<std::string>(), kv.second);
                    load.addPackage("openmw.storage", LuaUtil::LuaStorage::initLoadPackage(view, c.playerStoragePtr.get()));
                    load.setAutoStartConf(c.conf.getLoadConf());
                    load.addAutoStartedScripts();
                    load.contentFilesLoaded();
                    load.removeAllScripts();
                    c.gmstStrings.clear();
                    c.api["contentLoaded"]();
                }
                // LuaManager::reloadAllScriptsImpl („reload” – debug.reloadLua w trakcie gry): magazyn globalny gry
                // pozostaje aktywny, skrypty MENU startują w stanie gry
                if (bool(settings.get("reload", false)))
                    c.globalStoragePtr->setActive(true);
                c.menu->addAutoStartedScripts();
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
            // LuaManager::newGameStarted, potem StateManager::newGame → gameLoaded (onStateChanged w MENU)
            c.globalStoragePtr->setActive(true);
            c.inputEvents.clear();
            c.globals->addAutoStartedScripts();
            c.globalStarted = true;
            c.newGameStarted = true;
            c.lua->protectedCall([&](LuaUtil::LuaView&) { c.menu->stateChanged(); });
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
            c.globalStoragePtr->setActive(true);
            if (!c.globalStarted)
                c.globals->addAutoStartedScripts();
            c.globalStarted = true;
            c.lua->protectedCall([&](LuaUtil::LuaView&) { c.menu->stateChanged(); });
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
            { c.active.insert(id); ++c.rev; }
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
                { c.active.insert(id); ++c.rev; }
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
            { c.active.erase(id); ++c.rev; }
            c.engineEvents.push_back(EvInactive{ id });
        }
    }

    void MWLuaRuntime::object_deleted(const String& sid)
    {
        Core& c = *mCore;
        std::string id = utf8(sid);
        { c.active.erase(id); ++c.rev; }
        c.objects.erase(id);
        Capture cap(c);
        if (c.lua)
            c.lua->protectedCall([&](LuaUtil::LuaView&) { c.locals.erase(id); ++c.rev; });
    }

    void MWLuaRuntime::object_activated(const String& sid, const String& actor)
    {
        mCore->engineEvents.push_back(EvActivate{ utf8(sid), utf8(actor) });
    }

    void MWLuaRuntime::use_item(const String& sid, const String& actor, bool force)
    {
        mCore->engineEvents.push_back(EvUseItem{ utf8(sid), utf8(actor), force });
    }

    // Actors::updateLuaControls (apps/openmw/mwmechanics/actors.cpp) – stan ruchu aktora (Movement, flagi
    // CreatureStats) ↔ self.controls. state: side, move, jump, rotX, rotZ, run, sneak, attacking, speedFactor.
    // Wynik: changed (czy zastosowano sterowanie Lua) i nowy stan (te same klucze + attackType); {} – aktor bez
    // skryptów lokalnych (getActorControls == nullptr).
    Dictionary MWLuaRuntime::update_lua_controls(const String& sid, bool is_player, const Dictionary& state)
    {
        Dictionary out;
        Core& c = *mCore;
        LocalScripts* ls = c.lua ? c.local(utf8(sid)) : nullptr;
        if (ls == nullptr)
            return out;
        ActorControls& controls = *ls->mControls;
        const float speedFactor = is_player ? 1.f : float(double(state.get("speedFactor", 1.0)));
        float side = float(double(state.get("side", 0.0)));
        float move = float(double(state.get("move", 0.0)));
        bool jumpState = bool(state.get("jump", false));
        float rotX = float(double(state.get("rotX", 0.0)));
        float rotZ = float(double(state.get("rotZ", 0.0)));
        bool run = bool(state.get("run", false));
        bool sneak = bool(state.get("sneak", false));
        bool attacking = bool(state.get("attacking", false));
        const float movementX = side * speedFactor;
        const float movementY = move * speedFactor;
        const float rotationX = rotX;
        const float rotationZ = rotZ;
        const bool jump = jumpState;
        const bool runFlag = run;
        const bool sneakFlag = sneak;
        const bool attackingOrSpell = attacking;
        float outSpeedFactor = float(double(state.get("speedFactor", 1.0)));
        static const char* attackNames[] = { "", "any", "chop", "slash", "thrust" };
        String attackType;
        bool changed = controls.mChanged;
        if (controls.mChanged)
        {
            side = controls.mSideMovement;
            move = controls.mMovement;
            if (controls.mJump)
                jumpState = true;
            rotX = controls.mPitchChange;
            rotZ = controls.mYawChange;
            outSpeedFactor = std::sqrt(controls.mMovement * controls.mMovement
                + controls.mSideMovement * controls.mSideMovement);
            run = controls.mRun;
            sneak = controls.mSneak;
            attacking = controls.mUse != 0;
            attackType = (controls.mUse >= 0 && controls.mUse <= 4) ? attackNames[controls.mUse] : "";
            controls.mChanged = false;
        }
        if (!is_player)
        {
            controls.mSideMovement = movementX;
            controls.mMovement = movementY;
            controls.mJump = jump;
            controls.mRun = runFlag;
            controls.mSneak = sneakFlag;
            if (!attackingOrSpell)
                controls.mUse = 0;
            else if (controls.mUse == 0)
                controls.mUse = 1;
        }
        controls.mPitchChange = rotationX;
        controls.mYawChange = rotationZ;
        out["changed"] = changed;
        out["side"] = side;
        out["move"] = move;
        out["jump"] = jumpState;
        out["rotX"] = rotX;
        out["rotZ"] = rotZ;
        out["run"] = run;
        out["sneak"] = sneak;
        out["attacking"] = attacking;
        out["attackType"] = attackType;
        out["speedFactor"] = outSpeedFactor;
        out["disableAI"] = controls.mDisableAI;
        return out;
    }

    // Actors::updateLuaControls (isPlayer = false) dla sterowania niezmienionego przez skrypt: stan ruchu → self.controls.
    // −1 – aktor bez skryptów, 0 – zapisane, 1 – skrypt zmienił sterowanie (dalej update_lua_controls)
    int MWLuaRuntime::sync_lua_controls(const String& sid, double side, double move, bool jump, bool run, bool sneak, bool attacking)
    {
        LocalScripts* ls = mCore->lua ? mCore->local(utf8(sid)) : nullptr;
        if (ls == nullptr)
            return -1;
        ActorControls& controls = *ls->mControls;
        if (controls.mChanged)
            return 1;
        controls.mSideMovement = float(side);
        controls.mMovement = float(move);
        controls.mJump = jump;
        controls.mRun = run;
        controls.mSneak = sneak;
        if (!attacking)
            controls.mUse = 0;
        else if (controls.mUse == 0)
            controls.mUse = 1;
        controls.mPitchChange = 0.f;
        controls.mYawChange = 0.f;
        return 0;
    }

    // Actors::update (gracz): luaControls->mJump = false, gdy ruch nie zawiera już skoku
    void MWLuaRuntime::reset_lua_jump(const String& sid)
    {
        Core& c = *mCore;
        if (LocalScripts* ls = c.lua ? c.local(utf8(sid)) : nullptr)
            ls->mControls->mJump = false;
    }

    bool MWLuaRuntime::has_local_scripts(const String& sid) const
    {
        return mCore->locals.count(utf8(sid)) > 0;
    }

    // self:enableAI(false) → CharacterController: aiInactive (mDisableAI)
    bool MWLuaRuntime::actor_ai_disabled(const String& sid) const
    {
        const Core& c = *mCore;
        auto it = c.locals.find(utf8(sid));
        return it != c.locals.end() && it->second->mControls->mDisableAI;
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
                    else if constexpr (std::is_same_v<T, EvUseItem>)
                    {
                        c.globals->onUseItem(PortObj{ e.obj, ObjKind::Global }, PortObj{ e.actor, ObjKind::Global }, e.force);
                    }
                    else if constexpr (std::is_same_v<T, EvConsume>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onConsume(PortObj{ e.item, ObjKind::Local });
                    }
                    else if constexpr (std::is_same_v<T, EvSkillUse>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onSkillUse(e.skill, e.useType, e.scale);
                    }
                    else if constexpr (std::is_same_v<T, EvSkillLevelUp>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onSkillLevelUp(e.skill, e.source);
                    }
                    else if constexpr (std::is_same_v<T, EvJailTimeServed>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onJailTimeServed(e.days);
                    }
                    else if constexpr (std::is_same_v<T, EvDropped>)
                    {
                        // Misc::Convert::makeOsgQuat((0, 0, z))
                        const LuaUtil::TransformQ rot = LuaUtil::asTransform(osg::Quat(e.yaw, osg::Vec3f(0, 0, -1)));
                        const PortObj o{ e.obj, ObjKind::Global }, a{ e.actor, ObjKind::Global };
                        if (e.placed)
                            c.globals->onPlaced(o, a, e.pos, rot);
                        else
                            c.globals->onDropped(o, a, e.pos, rot);
                    }
                    else if constexpr (std::is_same_v<T, EvNewExterior>)
                    {
                        sol::object cell = c.api["cellObject"](e.cell);
                        c.globals->onNewExterior(cell);
                    }
                    else if constexpr (std::is_same_v<T, EvAnimTextKey>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onAnimationTextKey(e.group, e.key);
                    }
                    else if constexpr (std::is_same_v<T, EvAnimEnded>)
                    {
                        if (LocalScripts* ls = c.local(e.actor))
                            ls->onAnimationEnded(e.group, e.startKey, e.stopKey, e.time, e.completion);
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
            auto tPrev = std::chrono::steady_clock::now();
            auto lap = [&](int slot) {
                const auto now = std::chrono::steady_clock::now();
                c.lapMs[slot] += std::chrono::duration<double, std::milli>(now - tPrev).count();
                tPrev = now;
            };
            if (c.gcSteps > 0)
                lua_gc(c.lua->unsafeState(), LUA_GCSTEP, c.gcSteps);
            lap(0);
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
            lap(1);
            c.globals->statsNextFrame();
            c.forActive([](LocalScripts& ls) { ls.statsNextFrame(); });
            lap(5);

            // LuaEvents::finalizeEventBatch – zdarzenia z poprzedniej klatki
            c.events.swap(c.newEvents);
            c.newEvents.clear();
            // 0.52: zegary czasu rzeczywistego działają też w pauzie
            {
                const double real_time = LuaUtil::getRealTime();
                c.menu->processTimers(simulation_time, game_time, real_time, paused);
                c.globals->processTimers(simulation_time, game_time, real_time, paused);
                c.forActive([&](LocalScripts& ls) { ls.processTimers(simulation_time, game_time, real_time, paused); });
            }
            lap(6);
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
                {
                    auto cbs = std::move(c.queuedCallbacks);
                    c.queuedCallbacks.clear();
                    for (auto& [cb, arg] : cbs)
                        cb.tryCall(arg);
                }
                lap(2);
                callEngineEvents(c, view);
                lap(7);
                float frame = paused ? 0.f : float(dt);
                c.forActive([frame](LocalScripts& ls) { ls.update(frame); });
                lap(3);
                c.globals->update(frame);
                lap(4);
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR update: " << e.what() << "\n";
        }
    }

    Dictionary MWLuaRuntime::take_perf()
    {
        static const char* names[8] = { "gc", "start", "events", "local", "global", "stats", "timers", "engine_events" };
        Dictionary out;
        for (int i = 0; i < 8; ++i)
        {
            out[names[i]] = mCore->lapMs[i];
            mCore->lapMs[i] = 0;
        }
        return out;
    }

    // Próbkowanie kodu Lua (LuaJIT profiler): diagnostyka --lua-sample=1; poza nią nic nie kosztuje.
    namespace
    {
        std::map<std::string, int> sProfile;
        void profileCallback(void*, lua_State* L, int samples, int vmstate)
        {
            std::string key(1, char(vmstate));
            lua_Debug ar;
            for (int i = 0; i < 4 && lua_getstack(L, i, &ar); ++i)
            {
                lua_getinfo(L, "Sl", &ar);
                const std::string src = ar.source != nullptr ? ar.source : "?";
                key += " < " + src.substr(src.size() > 46 ? src.size() - 46 : 0) + ":" + std::to_string(ar.currentline);
            }
            sProfile[key] += samples;
        }
    }

    void MWLuaRuntime::profile_start(int interval_ms)
    {
        sProfile.clear();
        // zdarzenia kompilatora śladów (start, stop, abort z powodem, flush) – jit.attach
        luaL_dostring(mCore->lua->unsafeState(),
            "mwg_jit = {} ; local v, t = nil, mwg_jit "
            "require('jit').attach(function(what, tr, func, pc, ec, ei) "
            "  local k = what "
            "  if what == 'abort' then k = 'abort:' .. tostring(ec) "
            "    local i = require('jit.util').funcinfo(func, pc) "
            "    local w = 'at ' .. tostring(i.source):sub(-40) .. ':' .. tostring(i.currentline) .. ' err ' .. tostring(ec) .. ' ' .. tostring(ei) "
            "    t[w] = (t[w] or 0) + 1 end "
            "  t[k] = (t[k] or 0) + 1 end, 'trace')");
        luaJIT_profile_start(mCore->lua->unsafeState(), ("li" + std::to_string(interval_ms)).c_str(), profileCallback, nullptr);
    }

    Dictionary MWLuaRuntime::profile_stop()
    {
        luaJIT_profile_stop(mCore->lua->unsafeState());
        Dictionary out;
        for (const auto& [k, v] : sProfile)
            out[gstr(k)] = v;
        lua_State* L = mCore->lua->unsafeState();
        lua_getglobal(L, "mwg_jit");
        if (lua_istable(L, -1))
            for (lua_pushnil(L); lua_next(L, -2) != 0; lua_pop(L, 1))
                if (lua_type(L, -2) == LUA_TSTRING)
                    out[gstr("JIT " + std::string(lua_tostring(L, -2)))] = int(lua_tointeger(L, -1));
        lua_pop(L, 1);
        return out;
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
                struct SyncGuard
                {
                    bool& v;
                    SyncGuard(bool& b)
                        : v(b)
                    {
                        v = true;
                    }
                    ~SyncGuard() { v = false; }
                } syncGuard(c.runningSync);
                // Zdarzenia wejścia w synchronizedUpdate (mniejsze opóźnienie): MENU zawsze, gracz poza menu głównym
                LocalScripts* player = c.local(c.player);
                {
                    SyncGuard inputGuard(c.processingInput); // BoolScopeGuard processingGuard(mProcessingInputEvents)
                    std::vector<PortInputEvent> mev;
                    mev.swap(c.menuInputEvents);
                    for (const PortInputEvent& e : mev)
                        c.menu->processInputEvent(e);
                    std::vector<PortInputEvent> pev;
                    pev.swap(c.inputEvents);
                    if (player && !c.mainMenu)
                        for (const PortInputEvent& e : pev)
                            player->processInputEvent(e);
                    // LuaEvents::callMenuEventHandlers
                    std::vector<Event> mevs;
                    mevs.swap(c.menuEvents);
                    for (const Event& e : mevs)
                        c.menu->receiveEvent(e.name, e.data);
                    float frameDuration = c.paused ? 0.f : float(c.frameDuration);
                    c.inputActions.update(frameDuration);
                    c.menu->onFrame(frameDuration);
                    if (player)
                        player->onFrame(frameDuration);
                }
                if (c.host && (!c.uiMessages.empty() || !c.consoleMessages.empty()))
                {
                    auto msgs = std::move(c.uiMessages);
                    c.uiMessages.clear();
                    for (auto& [m, mode] : msgs)
                    {
                        Array a;
                        a.push_back(gstr(m));
                        a.push_back(gstr(mode));
                        c.host->call("lua_call", "ui.messageBox", a);
                    }
                    auto cmsgs = std::move(c.consoleMessages);
                    c.consoleMessages.clear();
                    for (auto& [m, col] : cmsgs)
                    {
                        Array a;
                        a.push_back(gstr(m));
                        a.push_back(col);
                        c.host->call("lua_call", "ui.printToConsole", a);
                    }
                }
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
                if (c.delayedUiModeArg)
                {
                    if (LocalScripts* ls = c.local(c.player))
                        ls->uiModeChanged(*c.delayedUiModeArg, true);
                    c.delayedUiModeArg.reset();
                }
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
                if (auto [type, rec] = objectTypeOf(c, id); !type.empty())
                {
                    Array t;
                    t.push_back(gstr(type));
                    t.push_back(gstr(rec));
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
                // LuaManager::readRecord: skrypty gracza wczytywane przed setupPlayer (gracz portu – sid „player”)
                bool isPlayer = id == c.player || (c.player.empty() && id == "player");
                if (!ls)
                {
                    ls = createLocal(c, id, isPlayer);
                    if (isPlayer)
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
            // LuaManager::clear nie czyści kolejki akcji (mActionQueue) – np. „Create UI” skryptów MENU sprzed
            // nowej gry/wczytania wykonuje się w następnej synchronizacji
            { c.locals.clear(); ++c.rev; }
            { c.active.clear(); ++c.rev; }
            c.objects.clear();
            c.queuedAutoStart.clear();
            c.events.clear();
            c.newEvents.clear();
            c.engineEvents.clear();
            c.globals->removeAllScripts();
            c.globalStarted = false;
            c.newGameStarted = false;
            c.player.clear();
            c.delayedUiModeArg.reset();
            // LuaManager::clear: magazyn (sekcje tymczasowe, callbacki), rejestry wejścia
            c.globalStoragePtr->setActive(true);
            c.globalStoragePtr->clearTemporaryAndRemoveCallbacks();
            c.globalStoragePtr->setActive(false);
            c.playerStoragePtr->clearTemporaryAndRemoveCallbacks();
            c.inputActions.clear();
            c.inputTriggers.clear();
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

    // LuaManager::formatResourceUsageStats (okno F10, karta „Lua Profiler”). selected – sid obiektu wybranego w konsoli.
    String MWLuaRuntime::resource_usage(const String& selected, const String& selected_name) const
    {
        Core& c = *mCore;
        if (!c.lua || !c.globals)
            return "Lua is disabled";
        if (!LuaUtil::LuaState::isProfilerEnabled())
            return "Lua profiler is disabled";
        std::stringstream out;
        constexpr unsigned nameW = 50;
        constexpr int valueW = 12;
        auto outMemSize = [&](size_t bytes) {
            constexpr size_t limit = 10000;
            out << std::right << std::setw(valueW - 3);
            if (bytes < limit)
                out << bytes << " B ";
            else if (bytes < limit * 1024)
                out << (bytes / 1024) << " KB";
            else if (bytes < limit * 1024 * 1024)
                out << (bytes / (1024 * 1024)) << " MB";
            else
                out << (bytes / (1024 * 1024 * 1024)) << " GB";
        };
        const uint64_t smallAllocSize = c.smallAlloc;
        out << "Total memory usage:";
        outMemSize(c.lua->getTotalMemoryUsage());
        out << "\nLuaUtil::ScriptsContainer count: " << LuaUtil::ScriptsContainer::getInstanceCount() << "\n\n";
        out << "small alloc max size = " << smallAllocSize << " (section [Lua] in settings.cfg)\n";
        out << "Smaller values give more information for the profiler, but increase performance overhead.\n";
        out << "  Memory allocations <= " << smallAllocSize << " bytes:";
        outMemSize(c.lua->getSmallAllocMemoryUsage());
        out << " (not tracked)\n  Memory allocations >  " << smallAllocSize << " bytes:";
        outMemSize(c.lua->getTotalMemoryUsage() - c.lua->getSmallAllocMemoryUsage());
        out << " (see the table below)\n\n";

        using Stats = LuaUtil::ScriptsContainer::ScriptStats;
        std::vector<Stats> activeStats, selectedStats;
        c.globals->collectStats(activeStats);
        for (const std::string& id : c.active)
            if (LocalScripts* ls = c.local(id))
                ls->collectStats(activeStats);
        LocalScripts* selectedScripts = selected.is_empty() ? nullptr : c.local(utf8(selected));
        if (!selected.is_empty())
        {
            if (selectedScripts)
                selectedScripts->collectStats(selectedStats);
            out << "Profiled object (selected in the in-game console): " << utf8(selected_name) << "\n\n";
        }
        else
            out << "No selected object. Use the in-game console to select an object for detailed profile.\n\n";
        out << "Legend\n  ops:        Averaged number of Lua instruction per frame;\n";
        out << "  memory:     Aggregated size of Lua allocations > " << smallAllocSize << " bytes;\n";
        out << "  [all]:      Sum over all instances of each script;\n";
        out << "  [active]:   Sum over all active (i.e. currently in scene) instances of each script;\n";
        out << "  [inactive]: Sum over all inactive instances of each script;\n";
        out << "  [for selected object]: Only for the object that is selected in the console;\n\n";
        out << std::left << " " << std::setw(nameW + 2) << "*** Resource usage per script" << std::right;
        for (const char* h : { "ops", "memory", "memory", "ops", "memory" })
            out << std::setw(valueW) << h;
        out << "\n" << std::left << " " << std::setw(nameW + 2) << "[name]" << std::right << std::setw(valueW) << "[all]"
            << std::setw(valueW) << "[active]" << std::setw(valueW) << "[inactive]" << std::setw(valueW * 2)
            << "[for selected object]" << "\n";
        for (size_t i = 0; i < c.conf.size(); ++i)
        {
            const bool isGlobal = c.conf[i].mFlags & ESM::LuaScriptCfg::sGlobal;
            const bool isMenu = c.conf[i].mFlags & ESM::LuaScriptCfg::sMenu;
            const Stats st = i < activeStats.size() ? activeStats[i] : Stats{};
            const std::string_view path = c.conf[i].mScriptPath.value();
            out << std::left << " " << std::setw(nameW) << path;
            if (path.size() > nameW)
                out << "\n " << std::setw(nameW) << "";
            out << std::right << std::setw(valueW) << static_cast<int64_t>(st.mAvgInstructionCount);
            outMemSize(static_cast<size_t>(st.mMemoryUsage));
            outMemSize(c.lua->getMemoryUsageByScriptIndex(static_cast<unsigned>(i)) - static_cast<uint64_t>(st.mMemoryUsage));
            const bool has = selectedScripts && selectedScripts->hasScript(static_cast<int>(i));
            if (isGlobal)
                out << std::setw(valueW * 2) << "NA (global script)";
            else if (isMenu && !has)
                out << std::setw(valueW * 2) << "NA (menu script)";
            else if (selected.is_empty())
                out << std::setw(valueW * 2) << "NA (not selected) ";
            else if (!has)
                out << std::setw(valueW * 2) << "NA";
            else
            {
                out << std::setw(valueW) << static_cast<int64_t>(selectedStats[i].mAvgInstructionCount);
                outMemSize(static_cast<size_t>(selectedStats[i].mMemoryUsage));
            }
            out << "\n";
        }
        return gstr(out.str());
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

    // --- etap 11B ---------------------------------------------------------------------------------------------

    void MWLuaRuntime::input_event(int type, const Variant& value, bool to_player)
    {
        Core& c = *mCore;
        if (!c.lua || type < 0 || type > PortInputEvent::MouseWheel)
            return;
        PortInputEvent e;
        e.mType = decltype(e.mType)(type);
        if (type == PortInputEvent::KeyPressed || type == PortInputEvent::KeyReleased)
        {
            Dictionary d = value;
            SDL_Keysym k{};
            k.sym = SDL_Keycode(int64_t(d.get("sym", 0)));
            k.scancode = SDL_Scancode(int64_t(d.get("scancode", 0)));
            k.mod = uint16_t(int64_t(d.get("mod", 0)));
            e.mValue = k;
        }
        else if (type == PortInputEvent::MouseWheel)
        {
            Dictionary d = value;
            e.mValue = PortInputEvent::WheelChange{ int(d.get("x", 0)), int(d.get("y", 0)) };
        }
        else if (type == PortInputEvent::TouchPressed || type == PortInputEvent::TouchReleased
            || type == PortInputEvent::TouchMoved)
        {
            Dictionary d = value;
            e.mValue = PortInputEvent::TouchEvent{ int(d.get("device", 0)), int(d.get("finger", 0)),
                float(double(d.get("x", 0.0))), float(double(d.get("y", 0.0))), float(double(d.get("pressure", 0.0))) };
        }
        else
            e.mValue = int(int64_t(value));
        if (to_player)
            c.inputEvents.push_back(e);
        c.menuInputEvents.push_back(e);
    }

    void MWLuaRuntime::set_main_menu(bool main_menu)
    {
        mCore->mainMenu = main_menu;
    }

    void MWLuaRuntime::ui_mode_changed(const String& arg)
    {
        Core& c = *mCore;
        if (c.player.empty())
            return;
        std::string a = utf8(arg);
        if (c.applyingActions)
        {
            c.delayedUiModeArg = a;
            return;
        }
        Capture cap(c);
        if (LocalScripts* ls = c.local(c.player))
            c.lua->protectedCall([&](LuaUtil::LuaView&) { ls->uiModeChanged(a, false); });
    }

    void MWLuaRuntime::skill_used(const String& actor, const String& skill, int use_type, double scale)
    {
        mCore->engineEvents.push_back(EvSkillUse{ utf8(actor), utf8(skill), use_type, float(scale) });
    }

    void MWLuaRuntime::skill_level_up(const String& actor, const String& skill, const String& source)
    {
        mCore->engineEvents.push_back(EvSkillLevelUp{ utf8(actor), utf8(skill), utf8(source) });
    }

    void MWLuaRuntime::jail_time_served(const String& actor, int days)
    {
        mCore->engineEvents.push_back(EvJailTimeServed{ utf8(actor), days });
    }

    // LuaManager::onHit: zdarzenie lokalne „Hit” ofiary (combat/local.lua – I.Combat) z tabelą jak OpenMW:
    // attacker, weapon (obiekty), ammo (id rekordu), type, strength, damage {health|fatigue}, hitPos, successful,
    // sourceType (unspecified/melee/ranged/magic)
    void MWLuaRuntime::actor_hit(const String& victim, const Dictionary& d)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            std::string bin;
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                sol::state_view lua = view.sol();
                sol::table dmg(lua, sol::create);
                dmg[bool(d.get("isHealth", true)) ? "health" : "fatigue"] = double(d.get("damage", 0.0));
                sol::table data(lua, sol::create);
                String att = d.get("attacker", "");
                if (!att.is_empty())
                    data["attacker"] = PortObj{ utf8(att), ObjKind::Local };
                String wpn = d.get("weapon", "");
                if (!wpn.is_empty())
                    data["weapon"] = PortObj{ utf8(wpn), ObjKind::Local };
                String ammo = d.get("ammo", "");
                if (!ammo.is_empty())
                    data["ammo"] = utf8(ammo);
                data["type"] = int64_t(d.get("type", -1));
                data["strength"] = double(d.get("strength", 0.0));
                data["windUp"] = double(d.get("windUp", 1.0));
                data["damage"] = dmg;
                Vector3 hp = d.get("hitPos", Vector3());
                data["hitPos"] = osg::Vec3f(hp.x, hp.y, hp.z);
                data["successful"] = bool(d.get("successful", false));
                data["sourceType"] = utf8(String(d.get("sourceType", "unspecified")));
                bin = LuaUtil::serialize(data, &c.localSerializer);
            });
            c.newEvents.push_back({ utf8(victim), "Hit", bin });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR hit event: " << e.what() << "\n";
        }
    }

    // LuaManager::applyMagicEffects: zdarzenie „ApplyMagicEffects” celu (indeksy efektów, wielkości, czas)
    void MWLuaRuntime::apply_magic_effects(const String& target, const Dictionary& d)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            std::string bin;
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                sol::state_view lua = view.sol();
                sol::table effects(lua, sol::create);
                Array list = d.get("effects", Array());
                for (int64_t i = 0; i < list.size(); ++i)
                {
                    Dictionary e = list[i];
                    effects.add(lua.create_table_with("index", int64_t(e.get("index", 0)), "magnitudeMin",
                        int64_t(e.get("min", 0)), "magnitudeMax", int64_t(e.get("max", 0)), "duration",
                        int64_t(e.get("duration", 0))));
                }
                sol::table data(lua, sol::create);
                String caster = d.get("caster", "");
                if (!caster.is_empty())
                    data["caster"] = PortObj{ utf8(caster), ObjKind::Local };
                String item = d.get("item", "");
                if (!item.is_empty())
                    data["item"] = PortObj{ utf8(item), ObjKind::Local };
                data["id"] = utf8(String(d.get("id", "")));
                data["target"] = PortObj{ utf8(target), ObjKind::Local };
                data["effects"] = effects;
                data["ignoreReflect"] = bool(d.get("ignoreReflect", false));
                data["ignoreSpellAbsorption"] = bool(d.get("ignoreSpellAbsorption", false));
                data["stackable"] = bool(d.get("stackable", false));
                data["isReflect"] = bool(d.get("isReflect", false));
                bin = LuaUtil::serialize(data, &c.localSerializer);
            });
            c.newEvents.push_back({ utf8(target), "ApplyMagicEffects", bin });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR magic event: " << e.what() << "\n";
        }
    }

    // LuaManager::magicProjectileHit: _onProjectileHit skryptów globalnych (od razu, jak w OpenMW)
    void MWLuaRuntime::magic_projectile_hit(const Dictionary& d)
    {
        Core& c = *mCore;
        if (!c.lua || !c.globals)
            return;
        Capture cap(c);
        try
        {
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                sol::state_view lua = view.sol();
                sol::table projectile(lua, sol::create), hit(lua, sol::create), cast(lua, sol::create);
                const Vector3 pos = d.get("pos", Vector3()), n = d.get("normal", Vector3());
                hit["hit"] = true;
                hit["hitPos"] = osg::Vec3f(pos.x, pos.y, pos.z);
                hit["hitNormal"] = osg::Vec3f(n.x, n.y, n.z);
                String victim = d.get("victim", ""), caster = d.get("caster", ""), item = d.get("item", "");
                if (!victim.is_empty())
                    hit["hitObject"] = PortObj{ utf8(victim), ObjKind::Global };
                cast["id"] = utf8(String(d.get("id", "")));
                if (!caster.is_empty())
                    cast["caster"] = PortObj{ utf8(caster), ObjKind::Global };
                if (!item.is_empty())
                    cast["item"] = PortObj{ utf8(item), ObjKind::Global };
                projectile["type"] = "Magic";
                projectile["userData"] = cast;
                c.globals->onProjectileHit(projectile, hit);
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR projectile hit: " << e.what() << "\n";
        }
    }

    // LuaManager::objectDropped / objectPlaced (pozycja MW, obrót wokół osi Z)
    void MWLuaRuntime::object_dropped(
        const String& obj, const String& actor, const Vector3& pos, double yaw, bool placed)
    {
        mCore->engineEvents.push_back(
            EvDropped{ utf8(obj), utf8(actor), osg::Vec3f(pos.x, pos.y, pos.z), float(yaw), placed });
    }

    // LuaManager::viewportResized
    void MWLuaRuntime::viewport_resized(int width, int height)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        try
        {
            c.lua->protectedCall([&](LuaUtil::LuaView&) {
                if (LocalScripts* ls = c.local(c.player))
                    ls->onViewportResized(width, height);
                if (c.menu)
                    c.menu->onViewportResized(width, height);
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR viewport: " << e.what() << "\n";
        }
    }

    void MWLuaRuntime::new_exterior(const String& cell_id)
    {
        mCore->engineEvents.push_back(EvNewExterior{ utf8(cell_id) });
    }

    // LuaManager::animationTextKey: „grupa: klucz” → zdarzenie silnika (tylko z dwukropkiem)
    void MWLuaRuntime::animation_text_key(const String& actor, const String& text_key)
    {
        std::string key = utf8(text_key);
        auto pos = key.find(": ");
        if (pos != std::string::npos && mCore->locals.count(utf8(actor)))
            mCore->engineEvents.push_back(EvAnimTextKey{ utf8(actor), key.substr(0, pos), key.substr(pos + 2) });
    }

    // LuaManager::animationEnded (Animation::animationEnded – stan grupy zakończony)
    void MWLuaRuntime::animation_ended(const String& actor, const String& group, double time, double completion,
        const String& start_key, const String& stop_key)
    {
        if (mCore->locals.count(utf8(actor)))
            mCore->engineEvents.push_back(EvAnimEnded{ utf8(actor), utf8(group), utf8(start_key), utf8(stop_key),
                float(time), float(completion) });
    }

    // LuaManager::playAnimation: natychmiast (bez kolejki) – _onPlayAnimation skryptów aktora z tabelą opcji
    // (priorytet liczbą albo tabelą BoneGroup → Priority). Zwraca, czy aktor ma handlery (animationcontroller.lua).
    bool MWLuaRuntime::play_animation(const String& actor, const String& group, const Dictionary& options)
    {
        Core& c = *mCore;
        LocalScripts* ls = c.lua ? c.local(utf8(actor)) : nullptr;
        if (ls == nullptr || !ls->hasPlayAnimationHandlers())
            return false;
        bool handled = false;
        Capture cap(c);
        c.lua->protectedCall([&](LuaUtil::LuaView& view) {
            sol::state_view lua = view.sol();
            sol::table o(lua, sol::create);
            o["blendMask"] = int(int64_t(options.get("blendMask", 15)));
            o["autoDisable"] = bool(options.get("autoDisable", true));
            o["speed"] = double(options.get("speed", 1.0));
            o["startKey"] = utf8(String(options.get("startKey", "start")));
            o["stopKey"] = utf8(String(options.get("stopKey", "stop")));
            o["startPoint"] = double(options.get("startPoint", 0.0));
            o["loops"] = int64_t(options.get("loops", 0));
            o["forceLoop"] = bool(options.get("forceLoop", false));
            Variant pr = options.get("priority", 0);
            if (pr.get_type() == Variant::ARRAY)
            {
                Array a = pr;
                bool same = true;
                for (int i = 1; i < a.size(); ++i)
                    same = same && int64_t(a[i]) == int64_t(a[0]);
                if (same && a.size() > 0)
                    o["priority"] = int64_t(a[0]);
                else
                {
                    sol::table pt(lua, sol::create);
                    for (int i = 0; i < a.size(); ++i)
                        pt[i] = int64_t(a[i]);
                    o["priority"] = pt;
                }
            }
            else
                o["priority"] = int64_t(pr);
            handled = ls->onPlayAnimation(utf8(group), o);
        });
        return handled;
    }

    void MWLuaRuntime::dialogue_response(
        const String& actor, const String& type, const String& record, const String& info)
    {
        Core& c = *mCore;
        if (!c.lua || !c.local(c.player))
            return;
        std::string bin;
        c.lua->protectedCall([&](LuaUtil::LuaView& view) {
            sol::table data = view.newTable();
            data["actor"] = PortObj{ utf8(actor), ObjKind::Local };
            data["type"] = utf8(type);
            data["infoId"] = utf8(info);
            data["recordId"] = utf8(record);
            bin = LuaUtil::serialize(data, &c.localSerializer);
        });
        c.newEvents.push_back({ c.player, "DialogueResponse", bin });
    }

    void MWLuaRuntime::actor_died(const String& actor)
    {
        Core& c = *mCore;
        if (!c.lua || actor.is_empty())
            return;
        c.newEvents.push_back({ utf8(actor), "Died", std::string() }); // LuaEvents::Local, dane puste
    }

    void MWLuaRuntime::game_ended()
    {
        Core& c = *mCore;
        if (!c.menu)
            return;
        Capture cap(c);
        c.lua->protectedCall([&](LuaUtil::LuaView&) { c.menu->stateChanged(); });
    }

    void MWLuaRuntime::no_game()
    {
        Core& c = *mCore;
        if (!c.menu)
            return;
        clear();
        Capture cap(c);
        c.lua->protectedCall([&](LuaUtil::LuaView&) { c.menu->stateChanged(); });
    }

    bool MWLuaRuntime::console_command(const String& mode, const String& command, const String& selected)
    {
        // LuaManager::handleConsoleCommand: najpierw MENU, potem gracz (z zaznaczonym obiektem)
        Core& c = *mCore;
        if (!c.lua)
            return false;
        Capture cap(c);
        bool processed = false;
        c.lua->protectedCall([&](LuaUtil::LuaView& view) {
            if (c.menu)
                processed = c.menu->consoleCommand(utf8(mode), utf8(command));
            if (LocalScripts* ls = c.local(c.player))
            {
                sol::object sel = selected.is_empty()
                    ? sol::object(sol::lua_nil)
                    : sol::make_object(view.sol(), PortObj{ utf8(selected), ObjKind::Local });
                if (ls->consoleCommand(utf8(mode), utf8(command), sel))
                    processed = true;
            }
        });
        return processed;
    }

    bool MWLuaRuntime::ui_event(const String& node, const String& name, const Variant& arg)
    {
        Core& c = *mCore;
        if (!c.gameMode)
            return true;
        Capture cap(c);
        bool propagate = true;
        try
        {
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                sol::object r = c.api["uiDispatch"](utf8(node), utf8(name), toLua(view.sol(), arg));
                propagate = r.is<bool>() && r.as<bool>();
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "[W] " << utf8(name) << " event propagation has failed: " << e.what() << "\n";
            propagate = false;
        }
        return propagate;
    }

    void MWLuaRuntime::send_menu_event(const String& name, const Variant& data)
    {
        Core& c = *mCore;
        if (!c.lua)
            return;
        Capture cap(c);
        c.lua->protectedCall([&](LuaUtil::LuaView&) {
            c.menuEvents.push_back(
                { "menu", utf8(name), LuaUtil::serialize(toLua(c.lua->unsafeState(), data)) });
        });
    }

    void MWLuaRuntime::save_permanent_storage()
    {
        Core& c = *mCore;
        if (!c.lua || c.storageDir.empty())
            return;
        Capture cap(c);
        try
        {
            std::filesystem::path dir(c.storageDir);
            std::filesystem::create_directories(dir);
            c.lua->protectedCall([&](LuaUtil::LuaView& view) {
                if (c.globalStarted)
                    c.globalStoragePtr->save(view.sol(), dir / "global_storage.bin");
                c.playerStoragePtr->save(view.sol(), dir / "player_storage.bin");
            });
        }
        catch (const std::exception& e)
        {
            std::cout << "ERROR storage: " << e.what() << "\n";
        }
    }

    Variant MWLuaRuntime::run_menu_snippet(const String& code)
    {
        return runSnippet(*mCore, utf8(code), "\x01menu");
    }

    Dictionary MWLuaRuntime::input_action_values()
    {
        Core& c = *mCore;
        Dictionary d;
        if (!c.lua)
            return d;
        c.lua->protectedCall([&](LuaUtil::LuaView&) {
            for (std::optional<std::string> k = c.inputActions.firstKey(); k; k = c.inputActions.nextKey(*k))
            {
                auto info = c.inputActions[*k];
                if (info)
                    d[gstr(*k)] = fromLua(c.inputActions.valueOfType(*k, info->mType));
            }
        });
        return d;
    }

    void MWLuaRuntime::_bind_methods()
    {
        ClassDB::bind_method(D_METHOD("profile_start", "interval_ms"), &MWLuaRuntime::profile_start);
        ClassDB::bind_method(D_METHOD("profile_stop"), &MWLuaRuntime::profile_stop);
        ClassDB::bind_method(D_METHOD("input_event", "type", "value", "to_player"), &MWLuaRuntime::input_event);
        ClassDB::bind_method(D_METHOD("set_main_menu", "main_menu"), &MWLuaRuntime::set_main_menu);
        ClassDB::bind_method(D_METHOD("ui_mode_changed", "arg"), &MWLuaRuntime::ui_mode_changed);
        ClassDB::bind_method(
            D_METHOD("skill_used", "actor", "skill", "use_type", "scale"), &MWLuaRuntime::skill_used);
        ClassDB::bind_method(
            D_METHOD("skill_level_up", "actor", "skill", "source"), &MWLuaRuntime::skill_level_up);
        ClassDB::bind_method(D_METHOD("jail_time_served", "actor", "days"), &MWLuaRuntime::jail_time_served);
        ClassDB::bind_method(
            D_METHOD("dialogue_response", "actor", "type", "record", "info"), &MWLuaRuntime::dialogue_response);
        ClassDB::bind_method(D_METHOD("actor_died", "actor"), &MWLuaRuntime::actor_died);
        ClassDB::bind_method(D_METHOD("game_ended"), &MWLuaRuntime::game_ended);
        ClassDB::bind_method(D_METHOD("no_game"), &MWLuaRuntime::no_game);
        ClassDB::bind_method(
            D_METHOD("console_command", "mode", "command", "selected"), &MWLuaRuntime::console_command);
        ClassDB::bind_method(D_METHOD("send_menu_event", "name", "data"), &MWLuaRuntime::send_menu_event);
        ClassDB::bind_method(D_METHOD("ui_event", "node", "name", "arg"), &MWLuaRuntime::ui_event);
        ClassDB::bind_method(D_METHOD("save_permanent_storage"), &MWLuaRuntime::save_permanent_storage);
        ClassDB::bind_method(D_METHOD("run_menu_snippet", "code"), &MWLuaRuntime::run_menu_snippet);
        ClassDB::bind_method(D_METHOD("input_action_values"), &MWLuaRuntime::input_action_values);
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
        ClassDB::bind_method(D_METHOD("use_item", "sid", "actor", "force"), &MWLuaRuntime::use_item);
        ClassDB::bind_method(D_METHOD("resource_usage", "selected", "selected_name"), &MWLuaRuntime::resource_usage);
        ClassDB::bind_method(D_METHOD("sync_lua_controls", "sid", "side", "move", "jump", "run", "sneak", "attacking"),
            &MWLuaRuntime::sync_lua_controls);
        ClassDB::bind_method(
            D_METHOD("update_lua_controls", "sid", "is_player", "state"), &MWLuaRuntime::update_lua_controls);
        ClassDB::bind_method(D_METHOD("reset_lua_jump", "sid"), &MWLuaRuntime::reset_lua_jump);
        ClassDB::bind_method(D_METHOD("animation_text_key", "actor", "text_key"), &MWLuaRuntime::animation_text_key);
        ClassDB::bind_method(D_METHOD("animation_ended", "actor", "group", "time", "completion", "start_key", "stop_key"),
            &MWLuaRuntime::animation_ended);
        ClassDB::bind_method(D_METHOD("play_animation", "actor", "group", "options"), &MWLuaRuntime::play_animation);
        ClassDB::bind_method(D_METHOD("actor_hit", "victim", "data"), &MWLuaRuntime::actor_hit);
        ClassDB::bind_method(D_METHOD("apply_magic_effects", "target", "data"), &MWLuaRuntime::apply_magic_effects);
        ClassDB::bind_method(D_METHOD("magic_projectile_hit", "data"), &MWLuaRuntime::magic_projectile_hit);
        ClassDB::bind_method(
            D_METHOD("object_dropped", "obj", "actor", "pos", "yaw", "placed"), &MWLuaRuntime::object_dropped);
        ClassDB::bind_method(D_METHOD("viewport_resized", "width", "height"), &MWLuaRuntime::viewport_resized);
        ClassDB::bind_method(D_METHOD("new_exterior", "cell_id"), &MWLuaRuntime::new_exterior);
        ClassDB::bind_method(D_METHOD("actor_ai_disabled", "sid"), &MWLuaRuntime::actor_ai_disabled);
        ClassDB::bind_method(D_METHOD("has_local_scripts", "sid"), &MWLuaRuntime::has_local_scripts);
        ClassDB::bind_method(D_METHOD("quest_updated", "quest", "stage"), &MWLuaRuntime::quest_updated);
        ClassDB::bind_method(D_METHOD("update", "dt", "simulation_time", "game_time"), &MWLuaRuntime::update);
        ClassDB::bind_method(D_METHOD("update_frame", "dt", "paused", "simulation_time", "game_time"),
            &MWLuaRuntime::update_frame);
        ClassDB::bind_method(D_METHOD("synchronized_update"), &MWLuaRuntime::synchronized_update);
        ClassDB::bind_method(D_METHOD("take_perf"), &MWLuaRuntime::take_perf);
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
