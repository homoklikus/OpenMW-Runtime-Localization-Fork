// Ruch z przesuwaniem na podstawie scene/3d/physics/character_body_3d.cpp (Godot 4.8, MIT,
// Copyright (c) 2014-present Godot Engine contributors, (c) 2007-2014 Juan Linietsky, Ariel Manzur) – docs/LICENCJE.md.
#include "actor_body.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/kinematic_collision3d.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>

using namespace godot;
namespace mwgodot {

Vector3 MWActorBody::s_storm;

MWActorBody::MWActorBody() {
    rest_n = uint32_t(UtilityFunctions::randi()) % REST_EVERY; // kroki kontrolne różnych aktorów w różnych klatkach
}

void MWActorBody::_bind_methods() {
#define MWP(type, name)                                                                   \
    ClassDB::bind_method(D_METHOD("set_" #name, "v"), &MWActorBody::set_##name);          \
    ClassDB::bind_method(D_METHOD("get_" #name), &MWActorBody::get_##name);               \
    ADD_PROPERTY(PropertyInfo(Variant::type, #name), "set_" #name, "get_" #name)
    MWP(FLOAT, walk_speed);
    MWP(FLOAT, run_speed);
    MWP(FLOAT, fly_speed);
    MWP(FLOAT, jump_velocity);
    MWP(FLOAT, fall_accel);
    MWP(FLOAT, max_fall_speed);
    MWP(FLOAT, air_factor);
    MWP(BOOL, fly);
    MWP(BOOL, collide);
    MWP(FLOAT, water_level);
    MWP(FLOAT, swim_height_scale);
    MWP(FLOAT, height);
    MWP(FLOAT, render_half_z);
    MWP(FLOAT, anim_move_factor);
    MWP(FLOAT, anim_owed);
    MWP(VECTOR3, anim_shift);
    MWP(BOOL, anim_root);
    MWP(FLOAT, move_scale);
    MWP(FLOAT, swim_speed);
    MWP(FLOAT, swim_up_coef);
    MWP(BOOL, swimming);
    MWP(BOOL, aquatic);
    MWP(FLOAT, fall_start);
    MWP(FLOAT, air_time);
    MWP(BOOL, levitate);
    MWP(FLOAT, levitate_speed);
    MWP(FLOAT, slow_fall);
    MWP(BOOL, water_walk);
    MWP(BOOL, on_water);
    MWP(FLOAT, capsule_radius);
    MWP(FLOAT, capsule_height);
    MWP(VECTOR3, capsule_center);
    MWP(VECTOR3, capsule_extents);
    MWP(BOOL, can_fly);
    MWP(BOOL, no_gravity);
    MWP(BOOL, anim_free);
    MWP(FLOAT, ai_pitch);
    MWP(BOOL, inert);
    MWP(FLOAT, terrain_height);
    MWP(BOOL, position_adjusted);
    MWP(VECTOR3, pre_adjust_mw);
    MWP(INT, adjust_frame);
    MWP(INT, adjust_wait);
    MWP(BOOL, offscreen);
    MWP(FLOAT, step_height);
    MWP(VECTOR2, move_input);
    MWP(BOOL, want_run);
    MWP(BOOL, want_jump);
    MWP(BOOL, want_sneak);
    MWP(BOOL, jumping);
    MWP(DICTIONARY, move_flags);
    MWP(VECTOR3, step_velocity);
    MWP(BOOL, controlled);
#undef MWP
    ClassDB::bind_method(D_METHOD("step", "delta"), &MWActorBody::step);
    ClassDB::bind_method(D_METHOD("move_mult"), &MWActorBody::move_mult);
    ClassDB::bind_method(D_METHOD("look_basis"), &MWActorBody::look_basis);
    ClassDB::bind_method(D_METHOD("can_move_by_z"), &MWActorBody::can_move_by_z);
    ClassDB::bind_method(D_METHOD("slide"), &MWActorBody::slide);
    ClassDB::bind_method(D_METHOD("on_ground"), &MWActorBody::on_ground);
    ClassDB::bind_method(D_METHOD("adjust_position"), &MWActorBody::adjust_position);
    ClassDB::bind_static_method("MWActorBody", D_METHOD("set_storm", "v"), &MWActorBody::set_storm);
    ClassDB::bind_static_method("MWActorBody", D_METHOD("get_storm"), &MWActorBody::get_storm);
    ADD_SIGNAL(MethodInfo("landed", PropertyInfo(Variant::FLOAT, "fall_height_mw")));
    ADD_SIGNAL(MethodInfo("jumped"));
}

void MWActorBody::_physics_process(double delta) {
    if (Engine::get_singleton()->is_editor_hint())
        return;
    if (controlled)
        call("_control", delta);
    const Vector3 before = get_global_position();
    step(delta);
    if (delta > 0.0)
        step_velocity = (get_global_position() - before) / real_t(delta);
}

// Actor::getCurrentSpeed: ruch w bok (|x| > 2|y|) × 0,75; ruch z animacji; Movement::mSpeedFactor = min(|ruch|, 1).
double MWActorBody::move_mult() const {
    if (anim_root)
        return 0.0;
    double m = anim_move_factor;
    if (Math::abs(move_input.x) > Math::abs(move_input.y) * 2.0)
        m *= 0.75;
    const double l = move_input.length();
    if (l > 0.0 && l < 1.0)
        m *= l;
    return m;
}

Basis MWActorBody::look_basis() const {
    static const NodePath cam_path("Camera3D");
    if (controlled) // kamera jest tylko dzieckiem gracza
        if (const Node3D *cam = Object::cast_to<Node3D>(get_node_or_null(cam_path)))
            return cam->get_global_transform().basis;
    const Basis b = get_global_transform().basis;
    return ai_pitch != 0.0 ? b * Basis(Vector3(1, 0, 0), real_t(ai_pitch)) : b;
}

Dictionary MWActorBody::ray(const Vector3 &from, const Vector3 &to, const TypedArray<RID> &exclude) const {
    Ref<PhysicsRayQueryParameters3D> q = PhysicsRayQueryParameters3D::create(from, to);
    q->set_collision_mask(MASK_WORLD);
    q->set_exclude(exclude);
    return get_world_3d()->get_direct_space_state()->intersect_ray(q);
}

// World::adjustPosition przy pierwszej aktualizacji aktora: z = max(z, teren) + 20 j., potem na podłoże (traceDown).
void MWActorBody::adjust_position() {
    position_adjusted = true;
    pre_adjust_mw = to_mw(get_global_position());
    adjust_frame = int(Engine::get_singleton()->get_process_frames());
    const double u = 1.0 / UNITS;
    Vector3 p = get_global_position();
    p.y = real_t(std::max(double(p.y), terrain_height) + 20.0 * u);
    set_global_position(p);
    const bool swims = p.y + height * swim_height_scale < water_level;
    if (no_gravity || swims)
        return;
    TypedArray<RID> ex;
    ex.append(get_rid());
    for (int i = 0; i < 8; ++i) { // tylko świat (inni aktorzy pomijani)
        const Dictionary hit = ray(p, p - Vector3(0, real_t(8192.0 * u), 0), ex);
        if (hit.is_empty())
            return;
        if (Object::cast_to<CharacterBody3D>(hit["collider"])) {
            ex.append(hit["rid"]);
            continue;
        }
        p.y = std::min(p.y, Vector3(hit["position"]).y);
        set_global_position(p);
        set_velocity(Vector3());
        return;
    }
}

void MWActorBody::step(double delta) {
    if (!std::isnan(anim_owed) && move_input != Vector2()) {
        // spłata drogi z animacji: najwyżej tyle, ile zostało (kilka kroków fizyki na klatkę obrazu)
        const double v = (levitate ? levitate_speed : (swimming ? swim_speed : (want_run ? run_speed : walk_speed)))
            * std::min(double(move_input.length()), 1.0) * (Math::abs(move_input.x) > Math::abs(move_input.y) * 2.0 ? 0.75 : 1.0);
        double way = v * anim_move_factor * delta;
        if (std::fabs(way) > std::fabs(anim_owed) && v * delta > 1e-6) {
            anim_move_factor = anim_owed / (v * delta);
            way = anim_owed;
        }
        anim_owed -= way;
    }
    do_step(delta);
}

// MovementSolver: podłożem jest tylko świat – na głowie innego aktora isOnGround = false.
bool MWActorBody::on_ground() {
    if (!is_on_floor())
        return false;
    bool actor = false;
    const int n = get_slide_collision_count();
    for (int i = 0; i < n; ++i) {
        const Ref<KinematicCollision3D> c = get_slide_collision(i);
        if (c->get_normal().y > 0.69) {
            if (!Object::cast_to<CharacterBody3D>(c->get_collider())) {
                on_actor = false;
                return true;
            }
            actor = true;
        }
    }
    on_actor = actor || (on_actor && n == 0); // przyciąganie do podłoża – bez wpisu zderzenia
    return !on_actor;
}

// MovementSolver::move: w burzy prędkość × (1 + fStromWalkMult × cos kąta do kierunku wiatru).
void MWActorBody::slide() {
    const Vector3 v = get_velocity();
    const double l = v.length();
    if (s_storm == Vector3() || l <= 0.0) {
        move_and_slide();
        return;
    }
    const real_t k = real_t(1.0 + s_storm.dot(v / real_t(l)));
    set_velocity(v * k);
    move_and_slide();
    set_velocity(get_velocity() / k);
}

void MWActorBody::land(double fall, bool sound, bool water) {
    if (!std::isnan(fall))
        emit_signal("landed", (fall - get_global_position().y) * UNITS);
    if (sound)
        call("_landing_sound", water);
}

void MWActorBody::do_step(double delta) {
    static const StringName s_actor("mw_actor"), s_dead("mw_dead");
    if (!position_adjusted && collide && has_meta(s_actor)) {
        --adjust_wait; // kolizje Jolt dostępne dla zapytań po kroku fizyki
        if (adjust_wait <= 0)
            adjust_position();
    }
    if (collide && has_meta(s_dead)) {
        corpse_step(delta);
        return;
    }
    // CreatureStats::getStance: postawa = klawisz/AI albo flaga wymuszenia; ForceJump – skok przy każdym kontakcie z podłożem,
    // ForceMoveJump – tylko w ruchu
    if (!move_flags.is_empty()) {
        if (bool(move_flags.get("force_sneak", false))) {
            want_sneak = true;
            want_run = false;
        }
        if (bool(move_flags.get("force_run", false)))
            want_run = true;
        if (bool(move_flags.get("force_jump", false)) || (bool(move_flags.get("force_move_jump", false)) && move_input.length() > 0.5))
            want_jump = true;
    }
    const Vector3 input3(move_input.x, 0, move_input.y);
    const Vector3 hscale(real_t(move_scale), 1, real_t(move_scale));
    if (fly) {
        jumping = false;
        const Vector3 v = look_basis().xform(input3) * real_t(fly_speed * (want_run ? 3.0 : 1.0));
        set_velocity(v);
        set_global_position(get_global_position() + v * real_t(delta));
        want_jump = false;
        return;
    }
    if (levitate) {
        // lot: kierunek wg patrzenia, bez skoku (character.cpp: vec.z = 0 w locie)
        jumping = swimming = on_water = false;
        fall_start = NaN;
        const Vector3 d = look_basis().xform(input3);
        set_velocity((d.length() > 0.01 ? d.normalized() * real_t(levitate_speed * move_mult()) : Vector3()) * hscale);
        want_jump = false;
        slide();
        return;
    }
    Vector3 pos = get_global_position();
    if (water_walk && water_level > -INF_ && pos.y < water_level) {
        // PhysicsTaskScheduler: chodzący po wodzie pod powierzchnią → na powierzchnię (canMoveToWaterSurface)
        if (!test_move(get_global_transform(), Vector3(0, real_t(water_level - pos.y), 0))) {
            pos.y = real_t(water_level);
            set_global_position(pos);
            Vector3 v = get_velocity();
            v.y = std::max(v.y, real_t(0));
            set_velocity(v);
        }
    }
    swimming = pos.y + height * swim_height_scale < water_level;
    if (swimming) {
        if (!std::isnan(fall_start)) // wpadnięcie do wody w locie: lądowanie (bez obrażeń w wodzie), plusk
            land(fall_start, jumping || air_time > 0.2, true);
        fall_start = NaN;
        air_time = 0.0;
        jumping = false;
        // kierunek ruchu wg patrzenia (także w górę/w dół), skok = w górę; nie wyżej niż powierzchnia
        Vector3 mv = input3;
        if (swim_up_coef != 0.0) // CharacterController: swim upward correction
            mv = Vector3(mv.x, real_t(Math::abs(mv.z) * swim_up_coef), real_t(mv.z * std::sqrt(1.0 - swim_up_coef * swim_up_coef)));
        Vector3 d = look_basis().xform(mv);
        if (want_jump)
            d += Vector3(0, 1, 0);
        if (inert)
            d = Vector3(); // MovementSolver: bezwładny pod wodą tylko wypływa
        // getSwimSpeedImpl: swim_speed już uwzględnia bieg
        Vector3 v = d.length() > 0.01 ? d.normalized() * real_t(swim_speed) * real_t(move_input != Vector2() ? move_mult() : 1.0) : Vector3();
        v *= hscale;
        if (inert)
            v = Vector3(0, real_t(25.0 / UNITS), 0);
        const double max_y = water_level - height * swim_height_scale - 0.01; // przy powierzchni nadal pływa
        // MovementSolver: latający może wynurzyć się z wody
        if (!no_gravity && pos.y + v.y * delta > max_y && v.y > 0.0)
            v.y = real_t(std::max(0.0, (max_y - pos.y) / std::max(delta, 1e-4)));
        want_jump = false;
        const double y0 = pos.y;
        const Vector3 hmove = Vector3(v.x, 0, v.z) * real_t(delta);
        set_velocity(v);
        slide();
        // „If not able to fly, don't allow to swim up into the air” – także po poślizgu po zboczu dna/brzegu
        Vector3 np = get_global_position();
        if (!no_gravity && np.y > std::max(y0, max_y)) {
            np.y = real_t(std::max(y0, max_y));
            set_global_position(np);
            v = get_velocity();
            v.y = std::min(v.y, real_t(0));
            set_velocity(v);
        }
        // zderzenie pod wodą też próbuje stopnia (Stepper::step) – tak pływak wychodzi na brzeg
        if (!no_gravity && hmove.length() > 1e-6)
            try_step(pos, hmove);
        return;
    }
    const double speed = (want_run ? run_speed : walk_speed) * move_mult();
    const Basis basis = get_transform().basis;
    Vector3 wish = basis.xform(input3).normalized() * real_t(speed) * real_t(move_scale);
    Vector3 vel = get_velocity();
    on_water = water_walk && water_level > -INF_ && pos.y <= water_level + 0.005 && vel.y <= 0.0;
    const bool grounded = on_ground() || on_water;
    if (!grounded)
        wish *= real_t(air_factor);
    if (anim_shift != Vector3()) {
        if (!jumping)
            wish += basis.orthonormalized().xform(anim_shift) / real_t(std::max(delta, 1e-4)) * real_t(move_scale);
        anim_shift = Vector3();
    }
    vel.x = wish.x;
    vel.z = wish.z;
    if (no_gravity) {
        // MovementSolver (mFlying): prędkość wg obrotu z pochyleniem, bez grawitacji i bez spowolnienia w powietrzu
        const Vector3 d = look_basis().xform(input3);
        vel = d.length() > 0.01 ? d.normalized() * real_t(speed) * hscale : Vector3();
        wish = Vector3(vel.x, 0, vel.z);
    } else if (!grounded) {
        vel.y = real_t(std::max(vel.y - fall_accel * delta, -max_fall_speed));
        if (vel.y < 0.0)
            vel.y = real_t(vel.y * slow_fall); // MovementSolver: mInertia.z *= mSlowFall
    } else if (on_water && !want_jump) {
        vel.y = 0;
    } else if (want_jump && jump_velocity > 0.0) {
        // skok w ruchu: wektor (kierunek, 1) × wysokość × 0,707 (character.cpp) – pionowo 0,707 prędkości skoku
        vel.y = real_t(jump_velocity * (move_input.length() > 0.01 ? 0.707 : 1.0));
        jumping = true;
        set_velocity(vel);
        emit_signal("jumped");
        vel = get_velocity();
    }
    // aktor stojący na podłożu: move_and_slide daje to samo położenie – pełny krok co REST_EVERY, od razu po każdej zmianie
    // położenia, prędkości albo zderzeń
    if (grounded && !no_gravity && !on_water && !controlled && wish == Vector3() && vel == rest_vel && pos == rest_pos && has_meta(s_actor)) {
        ++rest_n;
        if (rest_n % REST_EVERY != 0) {
            set_velocity(vel);
            want_jump = false;
            air_time = 0.0;
            return;
        }
    }
    want_jump = false;
    set_velocity(vel);
    slide();
    Vector3 np = get_global_position();
    rest_vel = get_velocity();
    if (grounded && wish == Vector3() && np.distance_squared_to(pos) < 1e-10)
        rest_pos = np;
    else
        rest_pos = Vector3(real_t(INFINITY), real_t(INFINITY), real_t(INFINITY));
    if (water_walk && water_level > -INF_ && np.y < water_level && get_velocity().y <= 0.0) {
        np.y = real_t(water_level); // powierzchnia wody jak podłoże (kolizja z wodą)
        set_global_position(np);
        Vector3 v = get_velocity();
        v.y = 0;
        set_velocity(v);
        on_water = true;
    }
    if (slow_fall < 1.0)
        fall_start = NaN; // PhysicsTaskScheduler: stats.land() przy mSlowFall < 1
    if (grounded && Vector2(wish.x, wish.z).length() > 0.01)
        try_step(pos, Vector3(wish.x, 0, wish.z) * real_t(delta));
    const bool now_ground = on_ground() || on_water;
    if (!now_ground) {
        air_time += delta;
        const double y = get_global_position().y;
        if (slow_fall >= 1.0 && (std::isnan(fall_start) || y > fall_start))
            fall_start = y;
    } else if (!grounded) {
        const bool was_jump = jumping;
        jumping = false;
        if (!std::isnan(fall_start))
            // is_on_floor Godota gubi podłoże na stokach i stopniach na pojedyncze klatki – dźwięk tylko po skoku albo locie
            // dłuższym niż 0,2 s (OpenMW: mInJump przy stabilnym onGround)
            land(fall_start, was_jump || air_time > 0.2, on_water || (water_level > -INF_ && get_global_position().y < water_level));
        fall_start = NaN;
        air_time = 0.0;
    } else
        air_time = 0.0;
}

// Ciało: pod wodą wypływa na poziom pływania (25 j./s), poza wodą spada do podłoża wyznaczonego promieniem w dół.
void MWActorBody::corpse_step(double delta) {
    Vector3 v = get_velocity();
    v.x = v.z = 0;
    Vector3 pos = get_global_position();
    const double max_y = water_level - height * swim_height_scale;
    if (pos.y < max_y) {
        v.y = 0;
        set_velocity(v);
        pos.y = real_t(std::min(max_y, pos.y + 25.0 / UNITS * delta));
        set_global_position(pos);
        return;
    }
    TypedArray<RID> ex;
    ex.append(get_rid());
    const Dictionary hit = ray(pos + Vector3(0, 0.5, 0), pos + Vector3(0, -1000, 0), ex);
    const double ground = hit.is_empty() ? -INF_ : double(Vector3(hit["position"]).y);
    if (pos.y <= ground + 0.01) {
        v.y = 0;
        set_velocity(v);
        return;
    }
    v.y = real_t(std::max(v.y - fall_accel * delta, -max_fall_speed));
    if (v.y < 0.0)
        v.y = real_t(v.y * slow_fall);
    double ny = pos.y + v.y * delta;
    if (water_level > -INF_)
        ny = std::max(ny, std::min(double(pos.y), max_y)); // wpada do wody – dalej wypływa
    if (ny <= ground) {
        ny = ground;
        v.y = 0;
    }
    set_velocity(v);
    pos.y = real_t(ny);
    set_global_position(pos);
}

// Stopień: gdy ruch poziomy zatrzymała ściana – w górę o step_height, do przodu, w dół na podłoże (Stepper::step, trzy próby
// jak z sDoExtraStairHacks). Krok przyjmowany, jeśli dalej sięga niż sam ruch z poślizgiem.
void MWActorBody::try_step(const Vector3 &start, const Vector3 &motion) {
    Vector3 slid = get_global_position() - start;
    slid.y = 0;
    if (slid.length() >= motion.length() * 0.9)
        return;
    bool blocked = false;
    const int n = get_slide_collision_count();
    for (int i = 0; i < n && !blocked; ++i) {
        const Ref<KinematicCollision3D> c = get_slide_collision(i);
        if (Object::cast_to<CharacterBody3D>(c->get_collider()))
            continue;
        blocked = c->get_position().y - start.y < step_height;
    }
    if (!blocked)
        return;
    // w górę o sStepSizeUp (minus margines), do przodu (próba 1: zwykły ruch; 2: sMinStep = 10; 3: sMinStep2 = 20 bez schodzenia
    // poniżej startu), w dół; zejście tylko na nachylenie ≤ sMaxSlope i nie na aktora
    const double u = 1.0 / UNITS, margin = 0.2 * u; // sCollisionMargin
    Ref<KinematicCollision3D> res;
    res.instantiate();
    const Basis basis = get_global_transform().basis;
    double up_d = step_height;
    if (test_move(Transform3D(basis, start), Vector3(0, real_t(step_height), 0), res)) {
        up_d = res->get_travel().y - margin;
        if (up_d <= 0.0)
            return;
    }
    const Vector3 tpos = start + Vector3(0, real_t(up_d), 0);
    Vector3 dir(motion.x, 0, motion.z);
    const double mdist = dir.length();
    if (mdist < 1e-6)
        return;
    dir /= real_t(mdist);
    const double max_slope_cos = std::cos(Math::deg_to_rad(46.0)); // sMaxSlope
    Vector3 newpos;
    bool ok = false;
    for (int attempt = 1; attempt <= 3; ++attempt) {
        double dist = attempt == 1 ? mdist : (attempt == 2 ? 10.0 * u : 20.0 * u);
        if (test_move(Transform3D(basis, tpos), dir * real_t(dist), res)) {
            const double moved = res->get_travel().length();
            if (moved <= margin)
                return;
            dist = moved - margin;
        }
        const Vector3 dest = tpos + dir * real_t(dist);
        const double down_size = attempt > 2 ? up_d : dist + up_d + 62.0 * u; // sStepSizeDown
        double down_len = down_size;
        if (test_move(Transform3D(basis, dest), Vector3(0, real_t(-down_size), 0), res)) {
            down_len = res->get_travel().length();
            if (res->get_normal().y > max_slope_cos && !Object::cast_to<CharacterBody3D>(res->get_collider())) {
                newpos = dest - Vector3(0, real_t(std::max(0.0, down_len - margin)), 0);
                ok = true;
                break;
            }
        }
        if (attempt == 2 && dist > up_d - down_len)
            return;
    }
    if (!ok || (newpos - start).length() < margin)
        return;
    Vector3 stepped = newpos - start;
    stepped.y = 0;
    if (stepped.length() <= slid.length())
        return;
    // stworzenie wodne nie wychodzi stopniem ponad wodę (mIsAquatic)
    if (aquatic && water_level > -INF_ && newpos.y + height > water_level)
        return;
    set_global_position(newpos);
    Vector3 v = get_velocity();
    v.y = 0;
    set_velocity(v);
    apply_floor_snap();
}
}
