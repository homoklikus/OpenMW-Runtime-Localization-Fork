// Zderzenia i poślizg: przeniesiony MovementSolver i Stepper OpenMW 0.52 (apps/openmw/mwphysics, GPL-3.0) na zapytania
// body_test_motion Godota – docs/LICENCJE.md.
#include "actor_body.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/physics_shape_query_parameters3d.hpp>
#include <godot_cpp/classes/shape3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>

using namespace godot;
namespace mwgodot {

Vector3 MWActorBody::s_storm;

MWActorBody::MWActorBody() {
    rest_n = uint32_t(UtilityFunctions::randi()) % REST_EVERY; // kroki kontrolne różnych aktorów w różnych klatkach
    s_bodies.push_back(this);
    s_spots_frame = ~0ull;
}

std::vector<MWActorBody *> MWActorBody::s_bodies;
std::vector<MWActorBody::Spot> MWActorBody::s_spots;
uint64_t MWActorBody::s_spots_frame = ~0ull;

MWActorBody::~MWActorBody() {
    const auto it = std::find(s_bodies.begin(), s_bodies.end(), this);
    if (it != s_bodies.end()) {
        *it = s_bodies.back();
        s_bodies.pop_back();
        s_spots_frame = ~0ull;
    }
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
    MWP(BOOL, immobile);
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
    MWP(BOOL, rotating_box);
    MWP(VECTOR3, inertia);
#undef MWP
    ClassDB::bind_method(D_METHOD("step", "delta"), &MWActorBody::step);
    ClassDB::bind_method(D_METHOD("move_mult"), &MWActorBody::move_mult);
    ClassDB::bind_method(D_METHOD("look_basis"), &MWActorBody::look_basis);
    ClassDB::bind_method(D_METHOD("can_move_by_z"), &MWActorBody::can_move_by_z);
    ClassDB::bind_method(D_METHOD("slide"), &MWActorBody::slide);
    ClassDB::bind_method(D_METHOD("on_ground"), &MWActorBody::on_ground);
    ClassDB::bind_method(D_METHOD("on_floor"), &MWActorBody::on_floor);
    ClassDB::bind_method(D_METHOD("on_slope"), &MWActorBody::on_slope);
    ClassDB::bind_method(D_METHOD("get_contacts"), &MWActorBody::get_contacts);
    ClassDB::bind_method(D_METHOD("adjust_position", "force"), &MWActorBody::adjust_position, DEFVAL(false));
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
void MWActorBody::adjust_position(bool force) {
    position_adjusted = true;
    pre_adjust_mw = to_mw(get_global_position());
    adjust_frame = int(Engine::get_singleton()->get_process_frames());
    const double u = 1.0 / UNITS;
    Vector3 p = get_global_position();
    p.y = real_t(std::max(double(p.y), terrain_height) + 20.0 * u);
    set_global_position(p);
    const bool swims = p.y + height * swim_height_scale < water_level;
    if (!force && (no_gravity || swims)) // gracz po przeniesieniu: zawsze na podłoże (Class::adjustPosition(…, true))
        return;
    p.y = std::min(p.y, trace_down(p, 8192.0 * u).y);
    set_global_position(p);
    set_velocity(last_vel = Vector3());
    inertia = Vector3();
}

// MovementSolver::traceDown: podłoże pod kształtem aktora (inni aktorzy pomijani); gdy kształt zaczepia o coś obok – pod
// środkiem („broken door destinations in Morrowind.esm, where the spawn point intersects with other geometry”).
Vector3 MWActorBody::trace_down(const Vector3 &position, double max_height) {
    prepare_sweep();
    find_overlaps();
    water_plane = false;
    const Vector3 down(0, real_t(-max_height), 0), up(0, real_t(1.0 / UNITS), 0);
    const Trace t = trace(position + sweep_offset, position + sweep_offset + down, true);
    ground = t.hit;
    slope = false;
    if (!t.hit && !t.excluded)
        return position;
    const Vector3 feet = t.end - sweep_offset;
    TypedArray<RID> ex;
    ex.append(get_rid());
    for (int i = 0; i < 16; ++i) {
        const Dictionary hit = ray(position, position + down, ex);
        if (hit.is_empty())
            break;
        const CollisionObject3D *co = Object::cast_to<CollisionObject3D>(hit["collider"]);
        if (Object::cast_to<CharacterBody3D>(hit["collider"]) || (co && (co->get_collision_layer() & LAYER_DOOR))) {
            ex.append(hit["rid"]);
            continue;
        }
        const Vector3 point = hit["position"];
        if (!t.hit || point.distance_to(feet) > 35.0 / UNITS || t.normal.y <= std::cos(Math::deg_to_rad(46.0))) {
            ground = true;
            slope = Vector3(hit["normal"]).y <= std::cos(Math::deg_to_rad(46.0));
            return point + up;
        }
        break;
    }
    if (!t.hit)
        return position;
    slope = t.normal.y <= std::cos(Math::deg_to_rad(46.0));
    return feet + up;
}

void MWActorBody::step(double delta) {
    if (!std::isnan(anim_owed) && move_input != Vector2()) {
        // spłata drogi z animacji: najwyżej tyle, ile zostało (kilka kroków fizyki na klatkę obrazu)
        const double v = (levitate ? levitate_speed : (swimming ? swim_speed : (want_run && !want_sneak ? run_speed : walk_speed)))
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

Array MWActorBody::get_contacts() const {
    Array out;
    for (const Contact &c : contacts)
        if (Object *o = ObjectDB::get_instance(c.collider))
            out.append(Array::make(o, c.normal, c.standing));
    return out;
}

// Ruch z prędkością ustawioną z zewnątrz, jeden krok fizyki, bez grawitacji.
void MWActorBody::slide() {
    const Vector3 v = get_velocity();
    solve(v, true, get_physics_process_delta_time());
    set_velocity(v);
}

// --- MovementSolver (OpenMW 0.52) ---------------------------------------------------------------------------------------
// Stałe w metrach (mwphysics/constants.hpp, components/misc/constants.hpp).
static constexpr double U = 1.0 / UNITS;
static constexpr double STEP_DOWN = 62.0 * U, MIN_STEP = 10.0 * U, MIN_STEP2 = 20.0 * U, GROUND_OFFSET = 1.0 * U, MARGIN = 0.2 * U;
static constexpr int MAX_ITERATIONS = 8;

static inline bool walkable(const Vector3 &n) {
    static const double cos_max = std::cos(Math::deg_to_rad(46.0)); // sMaxSlope
    return n.y > cos_max;
}
static inline Vector3 project(const Vector3 &u, const Vector3 &v) { return v * u.dot(v); }
static inline Vector3 reject(const Vector3 &d, const Vector3 &n) { return d - project(d, n); }

void MWActorBody::prepare_sweep() {
    if (motion.is_null()) {
        motion.instantiate();
        motion->set_margin(0.0001f);
        motion->set_max_collisions(4);
        result.instantiate();
    }
    // Actor (0.52): prostopadłościan w osiach świata (CollisionShapeType::Aabb), obracany tylko przy niekwadratowej podstawie
    const Basis g = get_global_transform().basis;
    const Vector3 s = g.get_scale();
    sweep_basis = rotating_box ? g : Basis().scaled(s);
    const bool sized = capsule_extents != Vector3();
    const double h = sized ? capsule_extents.y * 2.0 : std::max(capsule_height, capsule_radius * 2.0);
    half_z = h * 0.5 * s.y;
    sweep_offset = sweep_basis.xform(std::isnan(capsule_center.x) ? Vector3(0, real_t(h * 0.5), 0) : capsule_center);
}

void MWActorBody::box_of(Vector3 &center, Vector2 (&axis)[2], Vector3 &half) const {
    const Transform3D g = get_global_transform();
    const Vector3 s = g.basis.get_scale();
    const bool sized = capsule_extents != Vector3();
    const double h = sized ? capsule_extents.y * 2.0 : std::max(capsule_height, capsule_radius * 2.0);
    half = (sized ? capsule_extents : Vector3(real_t(capsule_radius), real_t(h * 0.5), real_t(capsule_radius))) * s;
    const Basis b = rotating_box ? g.basis : Basis().scaled(s);
    center = g.origin + b.xform(std::isnan(capsule_center.x) ? Vector3(0, real_t(h * 0.5), 0) : capsule_center);
    axis[0] = Vector2(b.get_column(0).x, b.get_column(0).z).normalized();
    axis[1] = Vector2(b.get_column(2).x, b.get_column(2).z).normalized();
}

// ActorConvexCallback: aktorzy, którzy już się przenikają, zderzają się jak walce – tylko przy ruchu poziomym w swoją stronę (normalna
// między środkami, zatrzymanie w miejscu). W pionie się nie widzą: nie wypychają się w podłogę ani nie stoją na sobie.
void MWActorBody::find_overlaps() {
    overlaps.clear();
    overlap_rids.clear();
    if (!collide)
        return;
    Vector3 c, h;
    Vector2 ax[2];
    box_of(c, ax, h);
    const double reach = h.length();
    const Ref<World3D> world = get_world_3d();
    const uint64_t frame = Engine::get_singleton()->get_physics_frames();
    if (frame != s_spots_frame) {
        s_spots_frame = frame;
        s_spots.clear();
        for (MWActorBody *b : s_bodies)
            if (b->collide && b->is_inside_tree()) {
                const Vector3 p = b->get_global_position();
                s_spots.push_back({ b, float(p.x), float(p.z) });
            }
    }
    const float limit = float(reach) + 8.f; // największe stworzenie ma ok. 6 m, reszta to zapas na ruch od początku klatki
    for (const Spot &spot : s_spots) {
        if (std::abs(spot.x - float(c.x)) > limit || std::abs(spot.z - float(c.z)) > limit)
            continue;
        MWActorBody *o = spot.body;
        if (o == this || !o->is_inside_tree() || (o->get_collision_layer() & get_collision_mask()) == 0)
            continue;
        Vector3 c2, h2;
        Vector2 ax2[2];
        o->box_of(c2, ax2, h2);
        const Vector3 d = c - c2;
        constexpr double EPS = 1e-4;
        if (std::abs(d.y) > h.y + h2.y - EPS)
            continue;
        const Vector2 dd(d.x, d.z);
        bool apart = false;
        for (int i = 0; i < 4 && !apart; ++i) {
            const Vector2 a = i < 2 ? ax[i] : ax2[i - 2];
            const double r = std::abs(a.dot(ax[0])) * h.x + std::abs(a.dot(ax[1])) * h.z + std::abs(a.dot(ax2[0])) * h2.x
                + std::abs(a.dot(ax2[1])) * h2.z;
            apart = std::abs(a.dot(dd)) > r - EPS;
        }
        if (apart || o->get_world_3d() != world)
            continue;
        const CollisionShape3D *cap = Object::cast_to<CollisionShape3D>(o->get_node_or_null(NodePath("Capsule")));
        if (cap == nullptr || cap->is_disabled()) // ciało
            continue;
        overlaps.push_back({ o->get_rid(), uint64_t(o->get_instance_id()), Vector3(d.x, 0, d.z).normalized() });
        overlap_rids.append(o->get_rid());
    }
}

// ActorTracer::doTrace: przesunięcie środka kształtu z from do to.
bool MWActorBody::skip_overlapping(const Vector3 &from, TypedArray<RID> &skip) const {
    CollisionShape3D *col = Object::cast_to<CollisionShape3D>(get_node_or_null(NodePath("Capsule")));
    if (col == nullptr || col->get_shape().is_null())
        return false;
    Ref<PhysicsShapeQueryParameters3D> q;
    q.instantiate();
    q->set_shape(col->get_shape());
    q->set_transform(Transform3D(sweep_basis, from - sweep_offset) * col->get_transform());
    q->set_collision_mask(MASK_WORLD);
    TypedArray<RID> ex = skip.duplicate();
    ex.append(get_rid());
    q->set_exclude(ex);
    const TypedArray<Dictionary> hits = get_world_3d()->get_direct_space_state()->intersect_shape(q);
    for (int i = 0; i < hits.size(); ++i)
        skip.append(Dictionary(hits[i])["rid"]);
    return !hits.is_empty();
}

MWActorBody::Trace MWActorBody::trace(const Vector3 &from, const Vector3 &to, bool no_actors) {
    Trace t;
    t.end = to;
    const Vector3 d = to - from;
    motion->set_from(Transform3D(sweep_basis, from - sweep_offset));
    motion->set_motion(d);
    if (!no_actors)
        for (const Overlap &o : overlaps)
            if (o.normal.dot(d) < 0.0) {
                t.hit = t.actor = true;
                t.fraction = 0.0;
                t.normal = o.normal;
                t.collider = o.id;
                t.hit_y = from.y;
                t.end = from;
                return t;
            }
    TypedArray<RID> skip = overlap_rids.duplicate();
    motion->set_exclude_bodies(skip);
    Vector3 shift;
    // ActorConvexCallback: zderzenie liczy się tylko wtedy, gdy ruch idzie w stronę przeszkody. Ciało, którego aktor dotyka bokiem
    // (ściana, drugi aktor stojący za blisko), nie zatrzymuje: przemiatanie powtórzone.
    for (int attempt = 0; attempt < 16; ++attempt) {
        if (!PhysicsServer3D::get_singleton()->body_test_motion(get_rid(), motion, result)) {
            // traceDown: start głęboko w belce pod sufitem (cel drzwi na przechylonym wraku). Bullet pomija ściany, od których
            // ruch się oddala; Jolt zatrzymuje ruch na takiej belce bez zgłoszenia zderzenia – belka pomijana
            if (no_actors && !t.excluded && skip_overlapping(from, skip)) {
                t.excluded = true;
                motion->set_exclude_bodies(skip);
                continue;
            }
            break;
        }
        const double min_dot = -1e-3 * d.length();
        const int n = result->get_collision_count();
        int best = -1;
        double best_dot = min_dot;
        for (int i = 0; i < n; ++i) {
            const double k = d.dot(result->get_collision_normal(i));
            if (k < best_dot && !(no_actors && Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(result->get_collider_id(i))))) {
                best_dot = k;
                best = i;
            }
        }
        if (best >= 0) {
            t.hit = true;
            t.fraction = result->get_collision_safe_fraction();
            t.normal = result->get_collision_normal(best);
            if (t.fraction < 1e-4) // wypchnięcie przez body_test_motion i to, co po nim zostało
                t.inside = (result->get_travel() - d * real_t(t.fraction)).length() + result->get_collision_depth(best);
            t.collider = result->get_collider_id(best);
            // Bullet podaje jeden punkt; przy płaskim styku to wierzchołek podporowy prostopadłościanu – najwyższy punkt styku.
            // Najniższy sprawiał, że ściana sięgająca podłogi uchodziła za stopień (i np. kasował skok pod ścianą).
            t.hit_y = result->get_collision_point(best).y;
            for (int i = 0; i < n; ++i)
                if (result->get_collision_normal(i).dot(t.normal) > 0.999)
                    t.hit_y = std::max(t.hit_y, double(result->get_collision_point(i).y));
            t.actor = Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(t.collider)) != nullptr;
            t.end = from + d * real_t(t.fraction);
            break;
        }
        Vector3 nudge;
        const int before = skip.size();
        for (int i = 0; i < n; ++i) {
            if (Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(result->get_collider_id(i))))
                skip.append(result->get_collider_rid(i));
            else
                nudge += result->get_collision_normal(i);
        }
        if (skip.size() > before)
            motion->set_exclude_bodies(skip);
        // geometria świata: to samo ciało może dalej zagrodzić drogę – start odsunięty w bok o zagłębienie i ułamek marginesu
        Vector3 out = result->get_travel() - d * result->get_collision_safe_fraction(); // tyle wypchnęło samo body_test_motion
        double depth = 0.0;
        for (int i = 0; i < n; ++i)
            depth = std::max(depth, double(result->get_collision_depth(i)));
        out += nudge.normalized() * real_t(depth + 0.05 * U);
        shift += out - d * (out.dot(d) / d.length_squared());
        motion->set_from(Transform3D(sweep_basis, from + shift - sweep_offset));
        if (attempt == 14 && d.y != 0.0 && Vector2(d.x, d.z).length() < Math::abs(d.y)) {
            // zaklinowany między ścianami (cel drzwi w futrynie): podłoga i sufit pod węższym kształtem
            motion->set_from(Transform3D(sweep_basis.scaled(Vector3(0.4f, 1.0f, 0.4f)), from - sweep_offset));
        }
    }
    if (water_plane && d.y < 0.0) { // powierzchnia wody jako podłoże (CollisionType_Water)
        const double bottom = from.y - half_z - water_level;
        if (bottom >= -1e-4) {
            const double f = std::max(0.0, bottom / -double(d.y));
            if (f < t.fraction || (!t.hit && f <= 1.0)) {
                t.hit = t.water = true;
                t.actor = false;
                t.fraction = f;
                t.normal = Vector3(0, 1, 0);
                t.collider = 0;
                t.hit_y = water_level;
                t.end = from + d * real_t(f);
            }
        }
    }
    return t;
}

// MovementSolver::unstuck: aktor wewnątrz geometrii jest wypychany; po 10 próbach w tym samym miejscu – nie.
void MWActorBody::unstuck(const Vector3 &movement) {
    if (movement == Vector3())
        return;
    const Vector3 pos = get_global_position();
    if (stuck_frames >= 10) {
        if (last_stuck.distance_to(pos) < 10.0 * U)
            return;
        stuck_frames = 0;
    }
    const CollisionShape3D *cs = Object::cast_to<CollisionShape3D>(get_node_or_null(NodePath("Capsule")));
    if (cs == nullptr || cs->get_shape().is_null())
        return;
    Vector3 velocity = movement;
    if (!ground || slope)
        velocity += inertia;
    Ref<PhysicsShapeQueryParameters3D> q;
    q.instantiate();
    q->set_shape(cs->get_shape());
    q->set_collision_mask(get_collision_mask());
    TypedArray<RID> ex = overlap_rids.duplicate();
    ex.append(get_rid());
    q->set_exclude(ex);
    PhysicsDirectSpaceState3D *space = get_world_3d()->get_direct_space_state();
    const Vector3 ref = pos + Vector3(0, real_t(half_z), 0);
    struct Sum {
        double distance = 0.0;
        Vector3 sum, mx;
        Vector3 good;
    };
    auto gather = [&](const Vector3 &offset) {
        Sum s;
        s.good = ref + (offset.length_squared() > 0.0 ? offset + offset.normalized() * real_t(MARGIN) : offset);
        q->set_transform(Transform3D(sweep_basis, s.good));
        const TypedArray<Vector3> p = space->collide_shape(q, 8);
        for (int i = 0; i + 1 < p.size(); i += 2) {
            Vector3 delta = Vector3(p[i + 1]) - Vector3(p[i]); // od punktu na aktorze do punktu na przeszkodzie
            const double depth = delta.length();
            // płaska podłoga: wypchnięcie z Jolt ma szum poziomy rzędu 1e-3, który przy marszu dawał przypadkowy znak iloczynu
            if (Vector2(delta.x, delta.z).length() < 2e-3 * depth)
                delta = Vector3(0, delta.y, 0);
            if (depth < 1e-5 || delta.dot(velocity) > 0.0)
                continue;
            s.sum += delta;
            s.mx = s.mx.max(delta.abs());
            s.distance = std::min(s.distance, -depth);
        }
        return s;
    };
    Sum a = gather(Vector3());
    if (a.distance < -MARGIN) { // ContactCollectionCallback: inni aktorzy nie wypychają
        q->set_transform(Transform3D(sweep_basis, ref));
        const TypedArray<Dictionary> hits = space->intersect_shape(q, 16);
        const int n = ex.size();
        for (int i = 0; i < hits.size(); ++i) {
            const Dictionary h = hits[i];
            if (Object::cast_to<CharacterBody3D>(h["collider"]))
                ex.append(h["rid"]);
        }
        if (ex.size() > n) {
            q->set_exclude(ex);
            a = gather(Vector3());
        }
    }
    if (a.distance >= -MARGIN) { // dotyk w granicach marginesu
        stuck_frames = 0;
        return;
    }
    ++stuck_frames;
    last_stuck = pos;
    Vector3 d = a.sum;
    for (int i = 0; i < 3; ++i)
        if (std::abs(d[i]) > a.mx[i])
            d *= a.mx[i] / std::abs(d[i]);
    const Vector3 up(0, 1, 0);
    for (const Vector3 &offset : { d, up * std::abs(d.y), up * real_t(10.0 * U) }) {
        const Sum b = gather(offset);
        if (b.distance > a.distance) {
            set_global_position(b.good - Vector3(0, real_t(half_z), 0));
            return;
        }
    }
}

// Stepper::step
bool MWActorBody::stair_step(Vector3 &position, Vector3 &velocity, double &remaining, bool on_ground, bool first) {
    if (velocity.x == 0.0 && velocity.z == 0.0)
        return false;
    const Vector3 up(0, 1, 0);
    double up_distance = step_height;
    const Trace ut = trace(position, position + up * real_t(step_height));
    if (ut.hit) {
        if (ut.fraction * step_height <= MARGIN)
            return false;
        up_distance = ut.fraction * step_height - MARGIN;
    }
    const Vector3 to_move = velocity * real_t(remaining);
    const Vector3 tpos = position + up * real_t(up_distance);
    const Vector3 normal_move = to_move.normalized();
    double distance = to_move.length(), down_size = 0.0;
    Vector3 dest;
    Trace fwd, down;
    for (int attempt = 1;; ++attempt) {
        if (attempt > 1)
            distance = attempt == 2 ? MIN_STEP : MIN_STEP2;
        dest = tpos + (attempt == 1 ? to_move : normal_move * real_t(distance));
        fwd = trace(tpos, dest);
        if (fwd.hit) {
            distance *= fwd.fraction;
            if (distance <= MARGIN)
                return false;
            distance -= MARGIN;
            dest = tpos + normal_move * real_t(distance);
            const Trace off = trace(dest, dest + fwd.normal * real_t(MARGIN * 2.0));
            if (off.fraction > 0.5)
                dest += fwd.normal * real_t(MARGIN * (off.fraction * 2.0 - 1.0));
        }
        down_size = attempt > 2 ? up_distance : distance + up_distance + STEP_DOWN;
        down = trace(dest, dest - up * real_t(down_size));
        if (down.hit && walkable(down.normal) && !down.actor)
            break;
        if (attempt == 2 && distance > up_distance - down.fraction * down_size)
            return false;
        if (!first || attempt == 3)
            return false;
    }
    double down_distance = 0.0;
    if (down.fraction * down_size > MARGIN)
        down_distance = down.fraction * down_size - MARGIN;
    if (down_distance - MARGIN - GROUND_OFFSET > up_distance && !on_ground)
        return false;
    const Vector3 np = dest - up * real_t(down_distance);
    if (position.distance_squared_to(np) < MARGIN * MARGIN)
        return false;
    if (fwd.hit) {
        Vector3 n = fwd.normal;
        if (on_ground && !walkable(n) && n.y != 0.0) {
            n.y = 0;
            n.normalize();
        }
        velocity = reject(velocity, n);
    }
    velocity = reject(velocity, down.normal);
    position = np;
    remaining *= 1.0 - fwd.fraction;
    return true;
}

// MovementSolver::move. movement – zamierzona prędkość (y – skok), flying – lot, lewitacja i pływanie bez grawitacji.
void MWActorBody::solve(const Vector3 &movement, bool flying, double time) {
    prepare_sweep();
    contacts.clear();
    find_overlaps();
    unstuck(movement);
    const Vector3 half(0, real_t(half_z), 0);
    const Vector3 start = get_global_position() + half;
    const double swim_level = water_level - height * swim_height_scale + half_z;
    Vector3 velocity = movement;
    if (!flying && start.y >= swim_level) {
        if ((movement.y > 0.0 && ground && !slope) || (movement.y > 0.0 && movement.y + inertia.y <= -movement.y && slope))
            inertia = velocity;
        else if (!ground || slope)
            velocity += inertia;
    }
    const double len = velocity.length();
    if (s_storm != Vector3() && len > 0.0)
        velocity *= real_t(1.0 + s_storm.dot(velocity / real_t(len)));
    const Vector3 orig_velocity = velocity;
    Vector3 pos = start;
    double remaining = time;
    int slid = 0;
    Vector3 last(0, 1, 0), last_fallback(0, 1, 0);
    bool force_ground_test = false;
    for (int it = 0; it < MAX_ITERATIONS && remaining > 0.0001; ++it) {
        const Vector3 next = pos + velocity * real_t(remaining);
        const bool underwater = pos.y < swim_level;
        // „If not able to fly, don't allow to swim up into the air”
        if (!flying && next.y > swim_level && underwater) {
            velocity = reject(velocity, Vector3(0, -1, 0));
            continue;
        }
        if (pos.distance_squared_to(next) <= 0.0001 * U * U)
            break;
        Trace t = trace(pos, next);
        if (!t.hit) {
            pos = t.end;
            break;
        }
        const bool seen_ground = !flying && !underwater && ((ground && !slope) || walkable(t.normal));
        const double hit_height = t.hit_y - t.end.y + half_z;
        const Vector3 old = pos;
        bool stepped = false;
        contacts.push_back({ t.collider, t.normal, false });
        if (!t.actor && hit_height < step_height)
            stepped = stair_step(pos, velocity, remaining, seen_ground, it == 0);
        if (stepped) {
            if (aquatic && pos.y + half_z > water_level)
                pos = old;
            else if (!flying && start.y >= swim_level)
                force_ground_test = true;
            continue;
        }
        remaining *= 1.0 - t.fraction;
        Vector3 n = t.normal;
        const Vector3 orig_n = n;
        if (seen_ground && !walkable(n) && n.y != 0.0) {
            n.y = 0;
            n.normalize();
        }
        if (pos.distance_squared_to(t.end) > MARGIN * MARGIN)
            pos = t.end - velocity.normalized() * real_t(MARGIN);
        Vector3 nv = velocity.dot(n) <= 0.0 ? reject(velocity, n) : velocity;
        bool seam = false;
        if (slid > 0) {
            const double a = last.dot(orig_n), b = slid <= 1 ? 1.0 : double(last_fallback.dot(orig_n));
            if (a <= 0.0 || b <= 0.0) {
                Vector3 best = last;
                if (b < a) {
                    best = last_fallback;
                    last = last_fallback;
                }
                const Vector3 c = best.cross(orig_n);
                if (c.length_squared() > 0.0) {
                    nv = project(velocity, c.normalized());
                    const Trace o = trace(pos, pos + (best + orig_n).normalized() * real_t(MARGIN * 2.0));
                    pos = (pos + o.end) / 2.0;
                    seam = true;
                }
            }
        }
        if (!seam) {
            const Trace o = trace(pos, pos + n * real_t(MARGIN * 2.0));
            pos = (pos + o.end) / 2.0;
        }
        if (seen_ground && nv.dot(orig_velocity) <= 0.0) {
            const Vector3 p = nv.cross(orig_velocity);
            if (p.length_squared() > 0.0 && std::abs(p.normalized().y) > 0.7071)
                break;
        }
        if (pos.y >= swim_level && !flying && !walkable(n) && !seam)
            nv.y = std::min(nv.y, velocity.y);
        ++slid;
        last_fallback = last;
        last = orig_n;
        velocity = nv;
    }
    bool now_ground = false, now_slope = false;
    on_actor = on_water = false;
    if (force_ground_test || (inertia.y <= 0.0 && pos.y >= swim_level)) {
        const double drop = 2.0 * GROUND_OFFSET + (ground ? STEP_DOWN : 0.0);
        const Trace t = trace(pos, pos - Vector3(0, real_t(drop), 0));
        if (t.hit) {
            if (!t.actor) {
                now_ground = true;
                now_slope = !walkable(t.normal);
                on_water = t.water;
                if (t.collider != 0)
                    contacts.push_back({ t.collider, t.normal, true });
                // Start głęboko w pochyłości (cel drzwi na skośnej belce): styk z Bulleta nie podnosi stojącego aktora, wypycha go dopiero
                // ruch (unstuck). W płaskiej podłodze i jej łagodnych brzegach – podnosi po jednostce na krok, aż stanie na wierzchu
                if (!flying && !now_slope && (t.inside < 2.0 * U || t.normal.y > 0.87)) {
                    if (t.fraction * drop > GROUND_OFFSET)
                        pos.y = real_t(t.end.y + GROUND_OFFSET);
                    else {
                        pos.y = t.end.y;
                        const Trace o = trace(pos, pos + Vector3(0, real_t(2.0 * GROUND_OFFSET), 0));
                        pos = (pos + o.end) / 2.0;
                    }
                }
            } else {
                // „Vanilla allows actors to float on top of other actors. Do not push them off.”
                on_actor = true;
                contacts.push_back({ t.collider, t.normal, true });
                if (!flying && walkable(t.normal) && t.end.y + GROUND_OFFSET <= pos.y)
                    pos.y = real_t(t.end.y + GROUND_OFFSET);
            }
        }
        if (stuck_frames > 0) {
            now_ground = true;
            now_slope = false;
        }
    }
    if ((now_ground && !now_slope) || pos.y < swim_level || flying)
        inertia = Vector3();
    else {
        inertia.y = real_t(inertia.y - time * fall_accel);
        if (inertia.y < 0.0)
            inertia.y = real_t(inertia.y * slow_fall);
        inertia.y = real_t(std::max(double(inertia.y), -max_fall_speed));
        if (slow_fall < 1.0) {
            inertia.x = real_t(inertia.x * slow_fall);
            inertia.z = real_t(inertia.z * slow_fall);
        }
    }
    ground = now_ground;
    slope = now_slope;
    set_global_position(pos - half);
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
    if (immobile) { // PhysicsSystem::prepareSimulation: stworzenie bez chodzenia, latania i pływania stoi (np. królowa kwama)
        set_velocity(Vector3());
        return;
    }
    if (collide && has_meta(s_dead)) {
        corpse_step(delta);
        return;
    }
    // CreatureStats::getStance: postawa = klawisz/AI albo flaga wymuszenia; ForceJump – skok przy każdym kontakcie z podłożem,
    // ForceMoveJump – tylko w ruchu
    if (!move_flags.is_empty()) {
        if (bool(move_flags.get("force_sneak", false)))
            want_sneak = true;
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
        const Vector3 v = (d.length() > 0.01 ? d.normalized() * real_t(levitate_speed * move_mult()) : Vector3()) * hscale;
        want_jump = false;
        water_plane = false;
        solve(v, true, delta);
        set_velocity(last_vel = v);
        return;
    }
    Vector3 pos = get_global_position();
    // przeniesiony między krokami (skrypt, drzwi): wysokość upadku liczona od nowego miejsca
    if (!std::isnan(fall_start) && pos.distance_to(last_end) > 0.5)
        fall_start = pos.y;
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
        // kierunek ruchu wg patrzenia (także w górę/w dół), nie wyżej niż powierzchnia; klawisz skoku w wodzie nic nie robi
        Vector3 mv = input3;
        if (swim_up_coef != 0.0) // CharacterController: swim upward correction
            mv = Vector3(mv.x, real_t(Math::abs(mv.z) * swim_up_coef), real_t(mv.z * std::sqrt(1.0 - swim_up_coef * swim_up_coef)));
        Vector3 d = look_basis().xform(mv);
        if (inert)
            d = Vector3(); // MovementSolver: bezwładny pod wodą tylko wypływa
        // getSwimSpeedImpl: swim_speed już uwzględnia bieg
        Vector3 v = d.length() > 0.01 ? d.normalized() * real_t(swim_speed) * real_t(move_input != Vector2() ? move_mult() : 1.0) : Vector3();
        v *= hscale;
        if (inert)
            v = Vector3(0, real_t(25.0 / UNITS), 0);
        want_jump = false;
        water_plane = false;
        inertia = Vector3();
        solve(v, no_gravity, delta); // mFlying: latający może wynurzyć się z wody
        set_velocity(last_vel = v);
        return;
    }
    const double speed = (want_run && !want_sneak ? run_speed : walk_speed) * move_mult();
    const Basis basis = get_transform().basis;
    Vector3 wish = basis.xform(input3).normalized() * real_t(speed) * real_t(move_scale);
    if (get_velocity() != last_vel) // teleport, skrypt: rozpęd od nowa
        inertia = Vector3(0, get_velocity().y, 0);
    water_plane = water_walk && water_level > -INF_ && pos.y >= water_level - 0.005;
    const bool grounded = ground;
    if (!grounded)
        wish *= real_t(air_factor);
    if (anim_shift != Vector3()) {
        if (!jumping)
            wish += basis.orthonormalized().xform(anim_shift) / real_t(std::max(delta, 1e-4)) * real_t(move_scale);
        anim_shift = Vector3();
    }
    Vector3 movement = wish;
    if (no_gravity) {
        // mFlying: prędkość wg obrotu z pochyleniem, bez grawitacji i bez spowolnienia w powietrzu
        const Vector3 d = look_basis().xform(input3);
        movement = d.length() > 0.01 ? d.normalized() * real_t(speed) * hscale : Vector3();
        wish = Vector3(movement.x, 0, movement.z);
    } else if (grounded && want_jump && !want_sneak && jump_velocity > 0.0) { // skradający się nie skacze (character.cpp)
        // character.cpp: skok w ruchu – wektor (kierunek, 1) × wysokość × 0,707; rozpęd poziomy zostaje w locie (mInertia)
        const Vector3 lat = basis.xform(input3).normalized();
        movement = move_input.length() > 0.01 ? (lat + Vector3(0, 1, 0)) * real_t(jump_velocity * 0.707) : Vector3(0, real_t(jump_velocity), 0);
        jumping = true;
        emit_signal("jumped");
    }
    // aktor stojący na podłożu: krok daje to samo położenie – pełny co REST_EVERY, od razu po każdej zmianie położenia
    if (grounded && !slope && !no_gravity && !water_plane && !controlled && movement == Vector3() && inertia == Vector3() && pos == rest_pos && has_meta(s_actor)) {
        ++rest_n;
        if (rest_n % REST_EVERY != 0) {
            want_jump = false;
            air_time = 0.0;
            return;
        }
    }
    want_jump = false;
    solve(movement, no_gravity, delta);
    const Vector3 np = get_global_position();
    last_end = np;
    // krok wybicia: rozpęd to sam skok, bez dodawania go drugi raz
    const bool launch = movement.y > 0.0;
    set_velocity(last_vel = no_gravity ? movement : (launch ? inertia : Vector3(movement.x + inertia.x, inertia.y, movement.z + inertia.z)));
    if (grounded && ground && movement == Vector3() && np.distance_squared_to(pos) < 1e-10)
        rest_pos = np;
    else
        rest_pos = Vector3(real_t(INFINITY), real_t(INFINITY), real_t(INFINITY));
    if (slow_fall < 1.0)
        fall_start = NaN; // PhysicsTaskScheduler: stats.land() przy mSlowFall < 1
    const bool now_ground = ground;
    if (!now_ground) {
        air_time += delta;
        const double y = get_global_position().y;
        if (slow_fall >= 1.0 && (std::isnan(fall_start) || y > fall_start))
            fall_start = y;
    } else if (!grounded) {
        const bool was_jump = jumping;
        jumping = false;
        if (!std::isnan(fall_start))
            // dźwięk po skoku albo locie dłuższym niż 0,2 s (zejście ze stopnia w pełnym biegu to też chwila bez podłoża)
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

}
