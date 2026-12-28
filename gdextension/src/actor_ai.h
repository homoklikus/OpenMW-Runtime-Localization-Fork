// AI aktorów – część wykonywana co klatkę (etap 12; wcześniej godot/scripts/mw/mw_ai.gd). Reguły: apps/openmw/mwmechanics
// (actors.cpp, aisequence.cpp, aiwander.cpp, aipackage.cpp, obstacle.cpp, character.cpp) – opisy przy funkcjach.
//
//  * MWActorRt     – stan chwilowy aktora (AiState / AiTemporaryBase, PathFinder, ObstacleCheck); nie trafia do zapisu.
//  * MWEffectCache – mapa efektów NPC i stworzeń z pełnym kluczem wejść (MWMagic.effects).
//  * MWActorAI     – pętla aktorów: zasięg przetwarzania, powitania, AiWander, chodzenie po drodze, wybór animacji ruchu.
//    Rzadkie zdarzenia (rozmowa, walka, drzwi, budowa drogi, pozostałe pakiety) wykonuje mw_ai.gd, wołany przez `ai`.
#pragma once
#include "actor_body.h"

#include <godot_cpp/classes/animation_player.hpp>
#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/plane.hpp>
#include <godot_cpp/variant/string.hpp>

#include <string>
#include <unordered_map>
#include <vector>

namespace mwgodot {

class MWActorRt : public godot::RefCounted {
    GDCLASS(MWActorRt, godot::RefCounted)
public:
    enum WState { CHOOSE, IDLE, MOVE, WALK };
    enum Greet { G_NONE, G_PROGRESS, G_DONE };
    enum Obstacle { OB_INITIAL, OB_NORM, OB_CHECK, OB_EVADE };
    static godot::Vector3 inf() { return godot::Vector3(real_t(INFINITY), real_t(INFINITY), real_t(INFINITY)); }

    uint64_t node_id = 0;
    // droga (PathFinder) i omijanie (ObstacleCheck)
    godot::Array path;
    godot::Vector3 dest = inf(), path_start, last_pos;
    bool path_built = false, path_nav = false, shortcut = false;
    double path_react = 0;
    godot::String path_cell;
    Obstacle ob_state = OB_INITIAL;
    double ob_dur = 0, ob_init = 0, evade_t = 0;
    godot::Vector3 ob_prev, ob_dest;
    int ob_dir = -1, stuck_count = 0;
    bool moving = false;
    // AiSequence, AiWander
    double reaction = 0, wreact = 0, engage_t = MWActorBody::NaN;
    int foes_n = 0;
    godot::Variant pkg, allowed, current;
    WState wstate = CHOOSE;
    double idle_t = 0, check_idle = 0;
    godot::String idle_anim;
    bool manual = false;
    // pozostałe pakiety
    bool follow_moving = false, follow_turn = false, run = false;
    double travel_t = 2.0;
    // powitanie (Actors::updateGreetingState)
    Greet greet = G_NONE;
    int greet_timer = 0;
    bool greeting = false; // AiWanderStorage::mGreeting: wędrówka przerwana powitaniem
    // animacja ruchu
    godot::String anim, acc_anim, mv_anim;
    double acc_pos = 0, mv_pos = 0;
    bool attacking = false, lua_attacking = false;
    // walka (AiCombatStorage – mw_ai_combat.gd)
    godot::Variant action, aim, custom_dest, flee_dest;
    double cooldown = 0, atk_cd = 0, busy = -1, los_t = 0, cmove_t = 0, flee_t = 0, aim_pitch = 0, range = 0;
    bool flee = false, ready = false, los = false, cmove = false, approach = true;
    int flee_state = 0;
    godot::Vector2 mv;

    // tylko część natywna
    godot::Variant kind_base; // rekord bazowy, dla którego wyznaczono kind i rec
    int kind = 0; // 0 – nie aktor, 1 – NPC, 2 – stworzenie
    godot::Dictionary rec;
    uint64_t rec_gen = 0;
    double hello = 0;
    bool mobile = true;
    double far_t = MWActorBody::NaN; // czas od ostatniego przetworzenia aktora poza zasięgiem
    uint64_t alpha_model = 0, held_player = 0; // held_player – AnimationPlayer przesuwany bez liczenia pozy
    godot::Vector2 alpha_state{ 1, 1 };
    bool storm = false;
    godot::Dictionary sp_fx; // prędkości (speeds) zapamiętane z wejściami
    godot::Array sp_key;
    godot::Vector2 sp_value;
    double sp_swim = 0;
    bool sp_run = false, sp_sneak = false, sp_ok = false;
    bool lived = false; // żył w tej sesji (położenie do zapisu: MWAi.store_positions)
    godot::Dictionary f; // opis walczącego (MWCombat.fighter_of)
    double race_weight = 1.0;
    // magia i stany (update_magic)
    double idle_t_magic = MWActorBody::NaN; // aktor poza zasięgiem: czas od ostatniego przetworzenia
    int64_t magic_key = 0;
    bool every_frame = false, was_special = true, had_flags = false;

    godot::Object *get_node_obj() const { return godot::ObjectDB::get_instance(node_id); }
    void reset_path();

protected:
    static void _bind_methods();

public: // nazwy stanów dla skryptów (jak dotąd napisy)
#define MWR(T, name)                    \
    void set_##name(T v) { name = v; }  \
    T get_##name() const { return name; }
    MWR(godot::Array, path) MWR(godot::Vector3, dest) MWR(godot::Vector3, path_start) MWR(godot::Vector3, last_pos) MWR(bool, path_built)
    MWR(bool, path_nav) MWR(bool, shortcut) MWR(double, path_react) MWR(godot::String, path_cell) MWR(double, ob_dur) MWR(double, ob_init)
    MWR(double, evade_t) MWR(godot::Vector3, ob_prev) MWR(godot::Vector3, ob_dest) MWR(int, ob_dir) MWR(int, stuck_count)
    MWR(bool, moving) MWR(double, reaction) MWR(double, wreact) MWR(double, engage_t) MWR(int, foes_n) MWR(godot::Variant, pkg)
    MWR(godot::Variant, allowed) MWR(godot::Variant, current) MWR(double, idle_t) MWR(double, check_idle) MWR(godot::String, idle_anim)
    MWR(bool, manual) MWR(bool, follow_moving) MWR(bool, follow_turn) MWR(bool, run) MWR(double, travel_t) MWR(int, greet_timer)
    MWR(godot::String, anim) MWR(godot::String, acc_anim) MWR(godot::String, mv_anim) MWR(double, acc_pos) MWR(double, mv_pos)
    MWR(bool, attacking) MWR(bool, lua_attacking) MWR(godot::Variant, action) MWR(godot::Variant, aim) MWR(godot::Variant, custom_dest)
    MWR(godot::Variant, flee_dest) MWR(double, cooldown) MWR(double, atk_cd) MWR(double, busy) MWR(double, los_t) MWR(double, cmove_t)
    MWR(double, flee_t) MWR(double, aim_pitch) MWR(double, range) MWR(bool, flee) MWR(bool, ready) MWR(bool, los) MWR(bool, cmove)
    MWR(bool, lived) MWR(bool, approach) MWR(int, flee_state) MWR(godot::Vector2, mv)
#undef MWR
    void set_node(godot::Object *o) { node_id = o != nullptr ? uint64_t(o->get_instance_id()) : 0; }
    godot::Object *get_node() const { return get_node_obj(); }
    void set_wstate(const godot::String &s);
    godot::String get_wstate() const;
    void set_greet(const godot::String &s);
    godot::String get_greet() const;
    void set_ob_state(const godot::String &s);
    godot::String get_ob_state() const;
};

class MWEffectCache : public godot::RefCounted {
    GDCLASS(MWEffectCache, godot::RefCounted)
public:
    void setup(godot::Object *magic) { magic_id = magic->get_instance_id(); }
    // MWMagic.effects(f) dla NPC i stworzeń; actors, inventories – GameState
    godot::Dictionary effects(const godot::Dictionary &f, const godot::Dictionary &actors, const godot::Dictionary &inventories);
    void invalidate(const godot::String &sid);
    // wartości zapamiętane przy mapie efektów: 0 – stałe źródło efektu co klatkę, 1 – magazyn czarów; −1 – jeszcze nieznane
    int flag(const godot::String &sid, int which) const;
    void set_flag(const godot::String &sid, int which, bool v);

protected:
    static void _bind_methods();

private:
    static constexpr int PARTS = 10;
    struct Memo {
        godot::Variant kind, base;
        bool has_state = false;
        godot::Variant inv, part[PARTS], own;
        godot::Dictionary fx;
        int flags[2] = { -1, -1 };
        uint64_t frame = 0;
    };
    uint64_t magic_id = 0;
    std::unordered_map<std::string, Memo> memo;
    static std::string key_of(const godot::String &sid);
};

class MWActorAI : public godot::RefCounted {
    GDCLASS(MWActorAI, godot::RefCounted)
public:
    void setup(godot::Object *ai, const godot::Ref<MWEffectCache> &cache);
    void records_changed() { ++rec_gen; }

    // Część Actors::update po AI (main._update_magic): działające czary, efekty ruchu, tonięcie, kondycja, powalenie i ciosy
    void update_magic(const godot::Array &refs, double dt);
    bool is_dormant(godot::Node *n);
    // MWMagic.apply_movement – znaczniki ruchu z mapy efektów wspólne dla gracza i aktorów
    static void movement_flags(MWActorBody *n, const godot::Dictionary &fx, bool dead, bool paralyzed, double weight);

    void tick(const godot::Array &nodes, double dt);
    void update_actor(MWActorBody *n, double dt);
    void update_actor_ai(MWActorBody *n, double dt);
    void update_awareness(MWActorBody *n, double dt);
    void stop(MWActorBody *n);
    double turn_step(MWActorBody *n, double diff, double dt);
    bool turn_to(MWActorBody *n, const godot::Vector3 &target, double dt, double eps);
    void pitch_to(MWActorBody *n, const godot::Vector3 &target, double dt);
    bool path_to(MWActorBody *n, const godot::Vector3 &dest, double dt, double tolerance, bool run);
    void obstacle_update(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Vector3 &destination, double dt, double speed);
    void update_movement_speed(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &p);
    bool wander(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &st, const godot::Dictionary &p, double dt);
    bool wander_state(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &p, double dt, bool react, double dist);
    void animate(MWActorBody *n, const godot::Ref<MWActorRt> &r);
    bool los(godot::Node3D *a, godot::Node3D *b);
    godot::Ref<MWActorRt> rt_of(MWActorBody *n);
    godot::Dictionary ai_state(godot::Object *n);
    bool in_combat(godot::Object *n);
    static godot::Vector3 eye_point(godot::Node3D *a);
    // przeglądy listy aktorów wykonywane co klatkę
    static godot::Array live_nodes(const godot::Array &nodes);
    godot::Array roster(const godot::Array &nodes); // [walczący, towarzysze (follow/escort)]
    // Aktor emituje kręgi (RippleSimulation::update): w wodzie i nie całkiem zanurzony albo chodzi po wodzie
    static bool emits_ripples(double feet_y, double height, double swim_scale, double water_y, bool on_water);
    // MWLuaHost._actor_flags: [[sid, węzeł, identyfikator Lua]] → {identyfikator: bity}
    int stance(godot::Node *n);
    godot::Dictionary lua_flags(const godot::Array &list);
    static godot::Array water_emitters(const godot::Array &nodes);
    // animacje wstrzymane poza kadrem wracają do zwykłego odtwarzania (AI wyłączone, porównania)
    static void advance_unposed(godot::AnimationPlayer *ap, double dt);
    void resume_animations(const godot::Array &nodes);
    void apply_alpha(godot::Node *model, double alpha, double fade);
    void alpha_nodes(godot::Node *n, bool vfx, double alpha, double fade);
    static double alpha_of(const godot::Dictionary &fx, bool is_player);
    static double movement_speed_coef(double distance);
    static double intended_speed(MWActorBody *n);
    static godot::String move_dir(const godot::Vector2 &mv);
    double reaction_initial();
    bool reaction_update(const godot::Ref<MWActorRt> &r, double dt);
    int get_skipped() const { return skipped; }
    void set_skipped(int v) { skipped = v; }

protected:
    static void _bind_methods();

private:
    // środowisko klatki (mw_ai.gd::_env)
    struct Env {
        uint64_t frame = UINT64_MAX;
        godot::Node3D *player = nullptr;
        godot::Vector3 player_pos; // MW
        double range = 7168;
        godot::Object *lua = nullptr; // MWLuaRuntime
        godot::Object *main = nullptr, *magic = nullptr;
        godot::Dictionary alias, actors, inventories, rt, aw, hits;
        bool smooth = false, storm = false, voices = false;
        double idle_odds = 0, greet_mult = 6, greet_reset = 512, activate_dist = 192, idle_chance = 0.75, hours = 30.0 / 3600.0;
        int greet_duration = 4;
        godot::Ref<godot::RandomNumberGenerator> rng;
        bool cull = false; // pozy aktorów poza kadrem pomijane
        double cull_near = 0; // m: bliżej zawsze liczone (cienie)
        std::vector<godot::Plane> frustum;
    } env;
    uint64_t ai_id = 0;
    godot::Object *ai = nullptr;
    godot::Ref<MWEffectCache> cache;
    uint64_t rec_gen = 1;
    int skipped = 0;
    bool out_of_range = false;

    void begin(bool force = false);
    void describe(godot::Node *n, const godot::Ref<MWActorRt> &r);
    // opis aktora bez zakładania mu stanu AI (martwi od początku, wyłączeni)
    const godot::Ref<MWActorRt> &desc_of(godot::Node *n);
    std::unordered_map<uint64_t, godot::Ref<MWActorRt>> descs;
    int64_t magic_inputs(const godot::String &sid, const godot::Dictionary &a, bool has) const;
    godot::Vector2 speeds(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &a, const godot::Dictionary &fx);
    double max_speed(MWActorBody *n) const { return n == env.player ? 1.0 : (n->want_run ? n->run_speed : n->walk_speed) * UNITS; }
    void greeting(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &p, const godot::Array &pk, double dt, bool react);
    void idle_voice(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Array &pk, double dt);
    void choose_idle(const godot::Ref<MWActorRt> &r, const godot::Dictionary &p, MWActorBody *n, double dist);
    void set_draw_state(MWActorBody *n, const godot::String &sid, godot::Dictionary a);
    void offscreen_animation(MWActorBody *n, const godot::Ref<MWActorRt> &r);
    void set_range_state(MWActorBody *n, bool active, bool in_range);
    void fade(MWActorBody *n, const godot::Ref<MWActorRt> &r, const godot::Dictionary &fx);
    godot::Dictionary fx_of(const godot::Ref<MWActorRt> &r) { return cache->effects(r->f, env.actors, env.inventories); }
};
}
