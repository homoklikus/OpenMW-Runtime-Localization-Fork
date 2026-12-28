// MWActorBody – ruch fizyczny aktora (gracz, NPC, stworzenie): stan, intencje i krok fizyki (etap 12, wcześniej
// godot/scripts/mw/mw_actor.gd). Skrypt mw_actor.gd dziedziczy po tej klasie i dokłada kształt kolizji, kontroler i dźwięk
// lądowania. Reguły: apps/openmw/mwphysics (movementsolver.cpp, stepper.cpp, mtphysics.cpp) – opisy przy funkcjach.
#pragma once
#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/physics_server3d.hpp>
#include <godot_cpp/classes/physics_test_motion_parameters3d.hpp>
#include <godot_cpp/classes/physics_test_motion_result3d.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <cmath>
#include <limits>
#include <vector>

namespace mwgodot {

constexpr double UNITS = 69.99125109; // MWCoords.UNITS_PER_METER
constexpr uint32_t LAYER_DOOR = 1u << 8; // MWCoords.LAYER_DOOR
constexpr uint32_t MASK_WORLD = 0xFFFFFFFFu & ~((1u << 9) | (1u << 10) | (1u << 11)); // MWCoords.MASK_WORLD

inline godot::Vector3 to_mw(const godot::Vector3 &p) { return godot::Vector3(p.x, -p.z, p.y) * real_t(UNITS); }
inline godot::Vector3 to_godot(const godot::Vector3 &p) { return godot::Vector3(p.x, p.z, -p.y) / real_t(UNITS); }

class MWActorBody : public godot::CharacterBody3D {
    GDCLASS(MWActorBody, godot::CharacterBody3D)
public:
    static constexpr double NaN = std::numeric_limits<double>::quiet_NaN();
    static constexpr double INF_ = std::numeric_limits<double>::infinity();

    // opis pól – mw_actor.gd (dokumentacja właściwości)
    double walk_speed = 3.2, run_speed = 6.5, fly_speed = 25.0, jump_velocity = 4.5;
    double fall_accel = 9.8 * 64.0 / UNITS, max_fall_speed = 4005.5 / UNITS, air_factor = 1.0;
    bool fly = false, collide = true;
    double water_level = -INF_, swim_height_scale = 0.9, height = 1.8, render_half_z = 0.0;
    double anim_move_factor = 1.0, anim_owed = NaN;
    godot::Vector3 anim_shift;
    bool anim_root = false;
    double move_scale = 1.0, swim_speed = 2.2, swim_up_coef = 0.0;
    bool swimming = false, aquatic = false;
    double fall_start = NaN, air_time = 0.0;
    bool levitate = false;
    double levitate_speed = 0.0, slow_fall = 1.0;
    bool water_walk = false, on_water = false;
    double capsule_radius = 0.35, capsule_height = 1.8;
    bool offscreen = false; // poza kadrem: pozy szkieletu nie są liczone (Skeleton::SemiActive) – MWActorAI::update_actor
    godot::Vector3 capsule_center{ real_t(NAN), real_t(NAN), real_t(NAN) }, capsule_extents;
    bool immobile = false; // Class::isMobile = false – poza symulacją fizyki
    bool can_fly = false, no_gravity = false, anim_free = false;
    double ai_pitch = 0.0;
    bool inert = false;
    double terrain_height = -INF_;
    bool position_adjusted = false;
    godot::Vector3 pre_adjust_mw{ real_t(INFINITY), real_t(INFINITY), real_t(INFINITY) };
    int adjust_frame = -1, adjust_wait = 2;
    double step_height = 34.0 / UNITS;
    godot::Vector2 move_input;
    bool want_run = false, want_jump = false, want_sneak = false, jumping = false;
    godot::Dictionary move_flags;
    godot::Vector3 step_velocity;
    bool rotating_box = false; // kształt obraca się z aktorem (niekwadratowa podstawa albo ustawienie); inaczej osie świata
    godot::Vector3 inertia; // MovementSolver mInertia (m/s): rozpęd skoku i spadanie
    bool controlled = false; // kontroler (gracz) – _control(delta) skryptu przed krokiem
    static godot::Vector3 s_storm; // kierunek wiatru × fStromWalkMult

    MWActorBody();
    ~MWActorBody();
    void _physics_process(double delta) override;
    void step(double delta);
    double move_mult() const;
    godot::Basis look_basis() const;
    bool can_move_by_z() const { return swimming || no_gravity || levitate || fly; }
    void adjust_position(bool force = false);
    // isOnGround (świat, także stromy stok); on_floor – także na głowie innego aktora
    bool on_ground() const { return ground; }
    bool on_floor() const { return ground || on_actor; }
    bool on_slope() const { return slope; }
    void slide();
    // zderzenia ostatniego kroku: [obiekt, normalna, podłoże] – GetCollidingPC, GetStandingPC
    godot::Array get_contacts() const;
    static void set_storm(const godot::Vector3 &v) { s_storm = v; }
    static godot::Vector3 get_storm() { return s_storm; }

#define MWP(T, name)                         \
    void set_##name(T v) { name = v; }       \
    T get_##name() const { return name; }
    MWP(double, walk_speed) MWP(double, run_speed) MWP(double, fly_speed) MWP(double, jump_velocity) MWP(double, fall_accel)
    MWP(double, max_fall_speed) MWP(double, air_factor) MWP(bool, fly) MWP(bool, collide) MWP(double, water_level)
    MWP(double, swim_height_scale) MWP(double, height) MWP(double, render_half_z) MWP(double, anim_move_factor)
    MWP(double, anim_owed) MWP(godot::Vector3, anim_shift) MWP(bool, anim_root) MWP(double, move_scale) MWP(double, swim_speed)
    MWP(double, swim_up_coef) MWP(bool, swimming) MWP(bool, aquatic) MWP(double, fall_start) MWP(double, air_time) MWP(bool, levitate)
    MWP(double, levitate_speed) MWP(double, slow_fall) MWP(bool, water_walk) MWP(bool, on_water) MWP(double, capsule_radius)
    MWP(double, capsule_height) MWP(bool, offscreen) MWP(godot::Vector3, capsule_center) MWP(godot::Vector3, capsule_extents) MWP(bool, can_fly) MWP(bool, immobile)
    MWP(bool, no_gravity) MWP(bool, anim_free) MWP(double, ai_pitch) MWP(bool, inert) MWP(double, terrain_height)
    MWP(bool, position_adjusted) MWP(godot::Vector3, pre_adjust_mw) MWP(int, adjust_frame) MWP(int, adjust_wait) MWP(double, step_height)
    MWP(godot::Vector2, move_input) MWP(bool, want_run) MWP(bool, want_jump) MWP(bool, want_sneak) MWP(bool, jumping)
    MWP(godot::Dictionary, move_flags) MWP(godot::Vector3, step_velocity) MWP(bool, controlled) MWP(bool, rotating_box) MWP(godot::Vector3, inertia)
#undef MWP

protected:
    static void _bind_methods();

private:
    static constexpr int REST_EVERY = 8;
    struct Trace {
        double fraction = 1.0;
        godot::Vector3 end, normal{ 0, 1, 0 };
        double inside = 0.0; // jak głęboko kształt tkwił w przeszkodzie na starcie (m)
        double hit_y = 0.0; // najwyższy punkt styku (y)
        bool hit = false, actor = false, water = false, excluded = false; // excluded: pominięte ciała świata, w których aktor tkwił
        uint64_t collider = 0;
    };
    struct Contact {
        uint64_t collider;
        godot::Vector3 normal;
        bool standing;
    };
    bool ground = true, slope = false, on_actor = false;
    int stuck_frames = 0;
    godot::Vector3 last_stuck;
    std::vector<Contact> contacts;
    godot::Vector3 last_vel; // prędkość ustawiona przez krok; inna na wejściu – zmieniona z zewnątrz (teleport)
    godot::Vector3 last_end; // położenie po ostatnim kroku na lądzie
    godot::Vector3 rest_pos{ real_t(INFINITY), real_t(INFINITY), real_t(INFINITY) };
    uint32_t rest_n = 0;
    // jeden krok: kształt kolizji w osiach przemiatania
    godot::Basis sweep_basis;
    godot::Vector3 sweep_offset; // środek kształtu względem początku ciała po obrocie
    double half_z = 0.0; // połowa wysokości kształtu
    bool water_plane = false;
    godot::Ref<godot::PhysicsTestMotionParameters3D> motion;
    godot::Ref<godot::PhysicsTestMotionResult3D> result;

    void do_step(double delta);
    void corpse_step(double delta);
    void prepare_sweep();
    // aktorzy, których bryły zachodzą na bryłę tego aktora na początku kroku (ActorConvexCallback)
    struct Overlap {
        godot::RID rid;
        uint64_t id;
        godot::Vector3 normal; // poziomo od tamtego do tego aktora
    };
    std::vector<Overlap> overlaps;
    godot::TypedArray<godot::RID> overlap_rids;
    static std::vector<MWActorBody *> s_bodies;
    struct Spot {
        MWActorBody *body;
        float x, z;
    };
    static std::vector<Spot> s_spots; // położenia z początku klatki fizyki – wstępny przesiew par
    static uint64_t s_spots_frame;
    void box_of(godot::Vector3 &center, godot::Vector2 (&axis)[2], godot::Vector3 &half) const;
    void find_overlaps();
    Trace trace(const godot::Vector3 &from, const godot::Vector3 &to, bool no_actors = false);
    bool skip_overlapping(const godot::Vector3 &from, godot::TypedArray<godot::RID> &skip) const;
    godot::Vector3 trace_down(const godot::Vector3 &position, double max_height);
    void unstuck(const godot::Vector3 &movement);
    void solve(const godot::Vector3 &movement, bool flying, double time);
    bool stair_step(godot::Vector3 &position, godot::Vector3 &velocity, double &remaining, bool on_ground, bool first);
    void land(double fall, bool sound, bool water);
    godot::Dictionary ray(const godot::Vector3 &from, const godot::Vector3 &to, const godot::TypedArray<godot::RID> &exclude) const;
};
}
