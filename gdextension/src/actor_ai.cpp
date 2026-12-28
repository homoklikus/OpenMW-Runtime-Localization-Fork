#include "actor_ai.h"

#include <godot_cpp/classes/animation.hpp>
#include <godot_cpp/classes/box_shape3d.hpp>
#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/geometry_instance3d.hpp>
#include <godot_cpp/classes/light3d.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>

using namespace godot;
namespace mwgodot {

namespace {
constexpr double REACTION = 0.25; // AiReactionTimer (s)
constexpr double MIN_TOLERANCE = 1.0, DEFAULT_TOLERANCE = 32.0, DESTINATION_TOLERANCE = 64.0; // pathfinding.hpp, AiWander
constexpr double IDLE_CHECK = 1.5;
constexpr int COUNT_BEFORE_RESET = 10;
constexpr double SAME_SPOT_DIST = 0.5, SAME_SPOT_TIME = 1.5, EVADE_DURATION = 1.0; // obstacle.cpp
constexpr int FAR_EVERY = 8;
const Vector2 EVADE_DIRS[7] = { { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 }, { -1, 0 }, { -1, 1 } };

enum Pkg { P_NONE, P_WANDER, P_TRAVEL, P_ESCORT, P_FOLLOW, P_ACTIVATE, P_COMBAT, P_PURSUE, P_INTERNAL_TRAVEL, P_OTHER };

struct Names {
    StringName type = "type", packages = "packages", ai = "ai", dead = "dead", health = "health", knocked = "knocked_down", last = "last",
               done = "done", repeat = "repeat", start = "start", distance = "distance", duration = "duration", remaining = "remaining",
               pos = "pos", idle = "idle", hello = "hello", rec = "rec", kind = "kind", timer = "timer", roll = "roll", draw = "draw_state",
               attributes = "attributes", skills = "skills", magic_damage = "magic_damage", mod_adjust = "mod_adjust", werewolf = "werewolf",
               walks = "walks", flies = "flies", swims = "swims", bipedal = "bipedal";
    StringName sid = "mw_sid", base = "mw_base", actor = "mw_actor", stance_lua = "mw_stance_lua", hidden = "mw_range_hidden",
               hit_anim = "mw_hit_anim", move_groups = "mw_move_groups", speed = "mw_speed", acc = "mw_acc", weapon_anim = "mw_weapon_anim",
               base_group = "mw_base_group", alpha = "mw_alpha_state", tree_on = "mw_tree_on";
    NodePath model = "Model", player = "Model/MWAnimations", capsule = "Capsule";
    StringName active = "active_spells", store = "spell_store", drown = "drown_time", fatigue = "fatigue", hit = "hit_anim",
               recovery = "hit_recovery", block = "block", flags = "move_flags", spells = "spells", equip = "equip_override",
               effect_base = "effect_base";
    Variant fx_light = String("41"), fx_levitate = String("10"), fx_slowfall = String("11"), fx_waterwalk = String("2");
    Variant fx_para = String("45"), fx_invis = String("39"), fx_cham = String("40"); // String: sam literał trafiłby w Variant(bool)
};
const Names &N() {
    static const Names *n = memnew(Names); // nie zwalniane: StringName po zamknięciu Godota są już niedostępne
    return *n;
}

Pkg pkg_type(const Dictionary &p) {
    if (p.is_empty())
        return P_NONE;
    const String t = p.get(N().type, String());
    static const char *names[] = { "", "wander", "travel", "escort", "follow", "activate", "combat", "pursue", "internaltravel" };
    for (int i = 1; i <= P_INTERNAL_TRAVEL; ++i)
        if (t == names[i])
            return Pkg(i);
    return P_OTHER;
}
inline bool is_travel(Pkg p) { return p == P_TRAVEL || p == P_INTERNAL_TRAVEL; }
// TYPE_ID ≤ 4: wander 0, travel 1, escort 2, follow 3, activate 4
inline int type_id(Pkg p) { return p >= P_WANDER && p <= P_ACTIVATE ? int(p) - 1 : 9; }

inline double dist2d(const Vector3 &a, const Vector3 &b) { return Vector2(a.x - b.x, a.y - b.y).length(); }
inline double num(const Dictionary &d, const StringName &k, double def = 0.0) { return double(d.get(k, def)); }
inline Vector3 vec(const Variant &v) {
    if (v.get_type() != Variant::ARRAY)
        return Vector3();
    const Array a = v;
    return a.size() >= 3 ? Vector3(real_t(double(a[0])), real_t(double(a[1])), real_t(double(a[2]))) : Vector3();
}
// Misc::getVectorToLine (długość) – odległość punktu od odcinka
double dist_to_segment(const Vector3 &p, const Vector3 &a, const Vector3 &b) {
    const Vector3 ab = b - a;
    const double l2 = ab.length_squared();
    if (l2 <= 0.0001)
        return p.distance_to(a);
    return p.distance_to(a + ab * real_t(CLAMP((p - a).dot(ab) / l2, 0.0, 1.0)));
}
// getPathDistance: w poziomie, chyba że różnica wysokości przekracza wzrost aktora (wtedy 3D)
double path_distance(const Vector3 &a, const Vector3 &b, double height = 128.0) {
    return Math::abs(a.z - b.z) > height ? double(a.distance_to(b)) : dist2d(a, b);
}
}

void MWActorAI::_bind_methods() {
    ClassDB::bind_method(D_METHOD("setup", "ai", "cache"), &MWActorAI::setup);
    ClassDB::bind_method(D_METHOD("records_changed"), &MWActorAI::records_changed);
    ClassDB::bind_method(D_METHOD("tick", "nodes", "dt"), &MWActorAI::tick);
    ClassDB::bind_method(D_METHOD("update_magic", "refs", "dt"), &MWActorAI::update_magic);
    ClassDB::bind_method(D_METHOD("is_dormant", "n"), &MWActorAI::is_dormant);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("movement_flags", "n", "fx", "dead", "paralyzed", "weight"), &MWActorAI::movement_flags);
    ClassDB::bind_method(D_METHOD("update_actor", "n", "dt"), &MWActorAI::update_actor);
    ClassDB::bind_method(D_METHOD("update_actor_ai", "n", "dt"), &MWActorAI::update_actor_ai);
    ClassDB::bind_method(D_METHOD("update_awareness", "n", "dt"), &MWActorAI::update_awareness);
    ClassDB::bind_method(D_METHOD("stop", "n"), &MWActorAI::stop);
    ClassDB::bind_method(D_METHOD("turn_step", "n", "diff", "dt"), &MWActorAI::turn_step);
    ClassDB::bind_method(D_METHOD("turn_to", "n", "target", "dt", "eps"), &MWActorAI::turn_to);
    ClassDB::bind_method(D_METHOD("pitch_to", "n", "target", "dt"), &MWActorAI::pitch_to);
    ClassDB::bind_method(D_METHOD("path_to", "n", "dest", "dt", "tolerance", "run"), &MWActorAI::path_to);
    ClassDB::bind_method(D_METHOD("obstacle_update", "n", "r", "destination", "dt", "speed"), &MWActorAI::obstacle_update);
    ClassDB::bind_method(D_METHOD("update_movement_speed", "n", "r", "p"), &MWActorAI::update_movement_speed);
    ClassDB::bind_method(D_METHOD("wander", "n", "r", "st", "p", "dt"), &MWActorAI::wander);
    ClassDB::bind_method(D_METHOD("wander_state", "n", "r", "p", "dt", "react", "dist"), &MWActorAI::wander_state);
    ClassDB::bind_method(D_METHOD("animate", "n", "r"), &MWActorAI::animate);
    ClassDB::bind_method(D_METHOD("los", "a", "b"), &MWActorAI::los);
    ClassDB::bind_method(D_METHOD("rt_of", "n"), &MWActorAI::rt_of);
    ClassDB::bind_method(D_METHOD("ai_state", "n"), &MWActorAI::ai_state);
    ClassDB::bind_method(D_METHOD("in_combat", "n"), &MWActorAI::in_combat);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("eye_point", "a"), &MWActorAI::eye_point);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("live_nodes", "nodes"), &MWActorAI::live_nodes);
    ClassDB::bind_method(D_METHOD("roster", "nodes"), &MWActorAI::roster);
    ClassDB::bind_method(D_METHOD("stance", "n"), &MWActorAI::stance);
    ClassDB::bind_method(D_METHOD("lua_flags", "list"), &MWActorAI::lua_flags);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("emits_ripples", "feet_y", "height", "swim_scale", "water_y", "on_water"), &MWActorAI::emits_ripples);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("water_emitters", "nodes"), &MWActorAI::water_emitters);
    ClassDB::bind_method(D_METHOD("resume_animations", "nodes"), &MWActorAI::resume_animations);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("advance_unposed", "player", "dt"), &MWActorAI::advance_unposed);
    ClassDB::bind_method(D_METHOD("apply_alpha", "model", "alpha", "fade"), &MWActorAI::apply_alpha);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("alpha_of", "fx", "is_player"), &MWActorAI::alpha_of);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("movement_speed_coef", "distance"), &MWActorAI::movement_speed_coef);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("intended_speed", "n"), &MWActorAI::intended_speed);
    ClassDB::bind_static_method("MWActorAI", D_METHOD("move_dir", "mv"), &MWActorAI::move_dir);
    ClassDB::bind_method(D_METHOD("reaction_initial"), &MWActorAI::reaction_initial);
    ClassDB::bind_method(D_METHOD("reaction_update", "r", "dt"), &MWActorAI::reaction_update);
    ClassDB::bind_method(D_METHOD("set_skipped", "v"), &MWActorAI::set_skipped);
    ClassDB::bind_method(D_METHOD("get_skipped"), &MWActorAI::get_skipped);
    ADD_PROPERTY(PropertyInfo(Variant::INT, "skipped"), "set_skipped", "get_skipped");
}

void MWActorAI::setup(Object *p_ai, const Ref<MWEffectCache> &p_cache) {
    ai = p_ai;
    ai_id = p_ai->get_instance_id();
    cache = p_cache;
}

// Dane wspólne klatki: raz na klatkę w tick, a przy wywołaniu pojedynczej funkcji (testy, walka) – przy pierwszej w klatce.
void MWActorAI::begin(bool force) {
    const uint64_t fr = Engine::get_singleton()->get_process_frames();
    if (!force && env.frame == fr)
        return;
    env.frame = fr;
    const Dictionary d = ai->call("_env");
    env.player = Object::cast_to<Node3D>(d["player"]);
    env.player_pos = env.player != nullptr ? to_mw(env.player->get_global_position()) : Vector3();
    env.range = d["range"];
    env.lua = d["lua"];
    env.main = d["main"];
    env.magic = d["magic"];
    env.alias = d["alias"];
    env.actors = d["actors"];
    env.inventories = d["inventories"];
    env.rt = d["rt"];
    env.aw = d["aw"];
    env.hits = d["hits"];
    env.smooth = d["smooth"];
    env.storm = d["storm"];
    env.voices = d["voices"];
    env.cull = false;
    env.frustum.clear();
    if (Camera3D *cam = Object::cast_to<Camera3D>(d["camera"])) {
        env.cull = true;
        env.cull_near = d["cull_near"];
        const TypedArray<Plane> f = cam->get_frustum();
        for (int64_t i = 0; i < f.size(); ++i)
            env.frustum.push_back(f[i]);
    }
    env.idle_odds = d["idle_odds"];
    env.greet_mult = d["greet_mult"];
    env.greet_reset = d["greet_reset"];
    env.greet_duration = int(double(d["greet_duration"]) / REACTION);
    env.activate_dist = d["activate_dist"];
    env.idle_chance = d["idle_chance"];
    env.hours = d["hours"];
    env.rng = d["rng"];
}

Ref<MWActorRt> MWActorAI::rt_of(MWActorBody *n) {
    ERR_FAIL_NULL_V(n, Ref<MWActorRt>());
    begin();
    const String sid = n->get_meta(N().sid, String());
    const Variant v = env.rt.get(sid, Variant());
    if (v.get_type() == Variant::OBJECT) {
        Ref<MWActorRt> r = v;
        if (r.is_valid() && r->node_id == uint64_t(n->get_instance_id()))
            return r;
    }
    Ref<MWActorRt> r;
    r.instantiate();
    r->node_id = n->get_instance_id();
    r->reaction = env.rng->randf() * REACTION;
    r->wreact = reaction_initial();
    r->last_pos = to_mw(n->get_global_position());
    env.rt[sid] = r;
    return r;
}

// Rekord aktora i to, co się w nim nie zmienia – od nowa po zmianie rekordów w grze.
void MWActorAI::describe(Node *n, const Ref<MWActorRt> &r) {
    const Variant base = n->get_meta(N().base, String());
    if (r->rec_gen == rec_gen && r->kind_base == base)
        return;
    r->rec_gen = rec_gen;
    r->kind_base = base;
    const Dictionary f = ai->call("_describe", n);
    const String kind = f.get(N().kind, String());
    r->kind = kind == "npc" ? 1 : (kind == "creature" ? 2 : 0);
    r->rec = f.get(N().rec, Dictionary());
    r->f = f;
    r->race_weight = r->kind != 0 ? double(ai->call("_race_weight", f)) : 1.0;
    r->hello = num(Dictionary(Dictionary(ai->call("_record", n)).get(N().ai, Dictionary())), N().hello);
    // Creature::isMobile: stworzenie bez chodzenia, latania i pływania (dwunożne chodzą) nie rusza się z miejsca
    r->mobile = r->kind != 2 || bool(r->rec.get(N().walks, false)) || bool(r->rec.get(N().flies, false))
        || bool(r->rec.get(N().swims, false)) || bool(r->rec.get(N().bipedal, false));
    if (MWActorBody *body = Object::cast_to<MWActorBody>(n))
        body->immobile = !r->mobile;
    r->sp_ok = false;
}

const Ref<MWActorRt> &MWActorAI::desc_of(Node *n) {
    if (descs.size() > 4096)
        descs.clear();
    Ref<MWActorRt> &r = descs[n->get_instance_id()];
    if (r.is_null()) {
        r.instantiate();
        r->node_id = n->get_instance_id();
    }
    describe(n, r);
    return r;
}

// Stan AI aktora w GameState (tworzony z rekordu przy pierwszym użyciu – AiSequence::fill).
Dictionary MWActorAI::ai_state(Object *n) {
    ERR_FAIL_NULL_V(n, Dictionary());
    begin();
    const Variant known = env.actors.get(n->get_meta(N().sid, String()), Variant());
    if (known.get_type() == Variant::DICTIONARY) {
        const Variant s = Dictionary(known).get(N().ai, Variant());
        if (s.get_type() == Variant::DICTIONARY)
            return s;
    }
    return ai->call("_new_ai_state", n);
}

bool MWActorAI::in_combat(Object *n) {
    ERR_FAIL_NULL_V(n, false);
    const Array pk = ai_state(n)[N().packages];
    for (int64_t i = 0; i < pk.size(); ++i)
        if (pkg_type(pk[i]) == P_COMBAT)
            return true;
    return false;
}

void MWActorAI::tick(const Array &nodes, double dt) {
    begin(true);
    if (env.player == nullptr)
        return;
    for (int64_t i = 0; i < nodes.size(); ++i) {
        // walka albo skrypt mogą usunąć aktora w trakcie pętli
        Object *o = nodes[i].get_validated_object();
        if (MWActorBody *n = Object::cast_to<MWActorBody>(o))
            update_actor(n, dt);
    }
}

// Actors::update dla aktora: AI w zasięgu przetwarzania (poza nim – tylko pakiety alwaysActive, czyli AiTravel), potem część
// ruchu i animacji; poza zasięgiem niewidoczny (updateVisibility), nieaktywny – bez fizyki i animacji (setActorActive).
void MWActorAI::update_actor(MWActorBody *n, double dt) {
    ERR_FAIL_NULL(n);
    begin();
    if (env.player == nullptr)
        return;
    const Ref<MWActorRt> r = rt_of(n);
    const double dist = n->get_global_position().distance_to(env.player->get_global_position()) * UNITS;
    const bool in_range = dist <= env.range;
    const String sid = n->get_meta(N().sid, String());
    if (!std::isnan(r->far_t)) {
        // aktor poza zasięgiem, bez podróży: sprawdzany co FAR_EVERY klatek z sumą czasu – w OpenMW też nic się z nim nie dzieje
        // poza listą pakietów (AiSequence::execute outOfRange)
        if (!in_range && (env.frame + uint64_t(n->get_index())) % FAR_EVERY != 0) {
            bool travels = false;
            const Variant a = env.actors.get(sid, Variant());
            if (a.get_type() == Variant::DICTIONARY) {
                const Variant s = Dictionary(a).get(N().ai, Variant());
                if (s.get_type() == Variant::DICTIONARY) {
                    const Array pk = Dictionary(s).get(N().packages, Array());
                    travels = !pk.is_empty() && is_travel(pkg_type(pk[0]));
                }
            }
            if (!travels) {
                r->far_t += dt;
                return;
            }
        }
        dt += r->far_t;
        r->far_t = MWActorBody::NaN;
    }
    describe(n, r);
    out_of_range = !in_range;
    const String al = env.lua != nullptr ? String(env.alias.get(sid, sid)) : String();
    const bool ai_off = env.lua != nullptr && bool(env.lua->call("actor_ai_disabled", al));
    if (ai_off) { // self:enableAI(false): bez AiSequence::execute
        update_awareness(n, dt);
        ++skipped;
    } else
        update_actor_ai(n, dt);
    out_of_range = false;
    Dictionary a = env.actors.get(sid, Dictionary());
    Dictionary fx;
    bool have_fx = false;
    auto conscious = [&] { // żywy, przytomny, niesparaliżowany (isConscious)
        if (r->kind == 0 || bool(a.get(N().dead, false)) || bool(a.get(N().knocked, false)))
            return false;
        if (!have_fx) {
            fx = fx_of(r);
            have_fx = true;
        }
        return double(fx.get(N().fx_para, 0.0)) <= 0.0;
    };
    if (env.lua != nullptr && in_range) {
        // Actors::updateLuaControls: stan ruchu → self.controls; sterowanie zmienione przez skrypt zastępuje ruch
        bool applied = false;
        if (!sid.is_empty() && conscious()) {
            const Vector2 mi = n->move_input;
            if (int(env.lua->call("sync_lua_controls", al, mi.x, -mi.y, n->want_jump, n->want_run, n->want_sneak, r->attacking || r->lua_attacking)) == 1)
                applied = ai->call("_apply_lua_controls", n, sid);
        }
        if (applied || ai_off)
            ai->call("_lua_movement", n);
        if (n->has_meta(N().stance_lua))
            ai->call("_lua_stance_weapon", n);
    }
    bool active = in_range;
    if (!active) {
        const Array pk = ai_state(n)[N().packages];
        active = !pk.is_empty() && pkg_type(pk[0]) == P_TRAVEL && conscious();
    }
    set_range_state(n, active, in_range);
    if (!in_range && !active)
        r->far_t = 0.0;
    if (in_range) {
        if (r->kind != 0 && !have_fx) {
            fx = fx_of(r);
            have_fx = true;
        }
        fade(n, r, fx);
        offscreen_animation(n, r);
    }
}

// Skeleton (components/sceneutil/skeleton.cpp): aktorzy są SemiActive – pozy szkieletu liczone tylko, gdy ostatnio byli rysowani. Tu
// aktor poza stożkiem widzenia (i dalej niż zasięg cieni) ma AnimationPlayer w trybie ręcznym: czas animacji płynie, a poza zostaje
// bez zmian. Koniec grupy bez pętli (kolejka, sygnały) przechodzi zwykłym krokiem.
void MWActorAI::offscreen_animation(MWActorBody *n, const Ref<MWActorRt> &r) {
    bool off = env.cull;
    if (off) {
        const double h = MAX(n->capsule_height, n->capsule_radius * 2.0);
        const Vector3 c = n->get_global_position() + Vector3(0, real_t(n->capsule_height * 0.5), 0);
        const double radius = h + 1.0; // ręce, broń, wypady poza kształt kolizji
        off = c.distance_to(env.player->get_global_position()) > env.cull_near + radius;
        if (off) {
            off = false;
            for (const Plane &p : env.frustum)
                if (p.distance_to(c) > radius) {
                    off = true;
                    break;
                }
        }
    }
    n->offscreen = off;
    if (!off && r->held_player == 0)
        return;
    AnimationPlayer *ap = Object::cast_to<AnimationPlayer>(n->get_node_or_null(N().player));
    if (ap == nullptr) {
        r->held_player = 0;
        return;
    }
    if (ap->has_meta(N().tree_on)) { // pozę składa drzewo warstw (mw_anim_layers._compose) i samo przesuwa podstawę
        r->held_player = 0;
        return;
    }
    const uint64_t id = ap->get_instance_id();
    if (!off) {
        if (r->held_player == id)
            ap->set_callback_mode_process(AnimationMixer::ANIMATION_CALLBACK_MODE_PROCESS_IDLE);
        r->held_player = 0;
        return;
    }
    if (r->held_player != id) {
        r->held_player = id;
        ap->set_callback_mode_process(AnimationMixer::ANIMATION_CALLBACK_MODE_PROCESS_MANUAL);
    }
    advance_unposed(ap, n->get_process_delta_time());
}

void MWActorAI::advance_unposed(AnimationPlayer *ap, double dt) {
    ERR_FAIL_NULL(ap);
    if (!ap->is_playing())
        return;
    const double step = dt * ap->get_playing_speed(), len = ap->get_current_animation_length();
    double pos = ap->get_current_animation_position() + step;
    if (pos >= len || pos < 0.0) {
        const Ref<Animation> a = ap->get_animation(ap->get_current_animation());
        if (a.is_null() || a->get_loop_mode() != Animation::LOOP_LINEAR || len <= 0.0) {
            ap->advance(dt);
            return;
        }
        pos = std::fmod(pos, len);
        if (pos < 0.0)
            pos += len;
    }
    ap->seek(pos, false);
}

void MWActorAI::resume_animations(const Array &nodes) {
    for (int64_t i = 0; i < nodes.size(); ++i) {
        MWActorBody *n = Object::cast_to<MWActorBody>(nodes[i].get_validated_object());
        if (n == nullptr)
            continue;
        n->offscreen = false;
        const Ref<MWActorRt> r = env.rt.get(n->get_meta(N().sid, String()), Variant());
        if (r.is_null() || r->held_player == 0)
            continue;
        if (AnimationPlayer *ap = Object::cast_to<AnimationPlayer>(ObjectDB::get_instance(r->held_player)))
            if (!ap->has_meta(N().tree_on))
                ap->set_callback_mode_process(AnimationMixer::ANIMATION_CALLBACK_MODE_PROCESS_IDLE);
        r->held_player = 0;
    }
}

Array MWActorAI::live_nodes(const Array &nodes) {
    Array out;
    for (int64_t i = 0; i < nodes.size(); ++i)
        if (nodes[i].get_validated_object() != nullptr)
            out.append(nodes[i]);
    return out;
}

Array MWActorAI::roster(const Array &nodes) {
    begin();
    Array fighting, leading;
    for (int64_t i = 0; i < nodes.size(); ++i) {
        Object *n = nodes[i].get_validated_object();
        if (n == nullptr)
            continue;
        const Array pk = ai_state(n)[N().packages];
        bool fights = false, leads = false;
        for (int64_t j = 0; j < pk.size(); ++j) {
            const Pkg t = pkg_type(pk[j]);
            fights = fights || t == P_COMBAT;
            leads = leads || t == P_FOLLOW || t == P_ESCORT;
        }
        if (fights)
            fighting.append(nodes[i]);
        if (leads)
            leading.append(nodes[i]);
    }
    return Array::make(fighting, leading);
}

// CreatureStats::getDrawState NPC i stworzeń: 0 Nothing, 1 Weapon, 2 Spell. Warstwa broni (MWWeaponAnim – CharacterController) ma
// pierwszeństwo, gdy broń jest dobyta: stan nie NONE (0) ani UNEQUIPPING (6).
int MWActorAI::stance(Node *n) {
    ERR_FAIL_NULL_V(n, 0);
    begin();
    static const StringName s_type("weapon_type"), s_state("state");
    if (n->has_meta(N().weapon_anim))
        if (Object *wa = n->get_meta(N().weapon_anim).get_validated_object()) {
            const int type = wa->get(s_type), state = wa->get(s_state);
            if (type != -1 && state != 0 && state != 6)
                return type == -2 ? 2 : 1;
        }
    const Variant a = env.actors.get(n->get_meta(N().sid, String()), Variant());
    return a.get_type() == Variant::DICTIONARY ? int(Dictionary(a).get(N().draw, 0)) : 0;
}

// Stan aktorów sceny dla skryptów Lua (api.lua flagsOf). Bity: 1 – w zasięgu przetwarzania, 2 – śmierć zakończona, 4 – ucieka;
// postawa (getDrawState) × 8 tylko w zasięgu, poza nim 32 – niepodana, Lua pyta osobno.
Dictionary MWActorAI::lua_flags(const Array &list) {
    begin();
    Dictionary out;
    if (env.player == nullptr)
        return out;
    static const StringName s_pending("death_pending");
    const Vector3 pp = env.player->get_global_position();
    const double r2 = env.range * env.range / (UNITS * UNITS);
    for (int64_t i = 0; i < list.size(); ++i) {
        const Array e = list[i];
        Node3D *n = Object::cast_to<Node3D>(e[1].get_validated_object());
        if (n == nullptr)
            continue;
        const Variant av = env.actors.get(e[0], Variant());
        const bool has = av.get_type() == Variant::DICTIONARY;
        const Dictionary a = has ? Dictionary(av) : Dictionary();
        int b = 32;
        if (n->get_global_position().distance_squared_to(pp) <= r2) {
            b = 1 | (stance(n) << 3);
        }
        if (has && bool(a.get(N().dead, false)) && !bool(a.get(s_pending, false)))
            b |= 2;
        const Variant rv = env.rt.get(e[0], Variant());
        if (rv.get_type() == Variant::OBJECT) {
            const Ref<MWActorRt> r = rv;
            if (r.is_valid() && r->flee)
                b |= 4;
        }
        out[e[2]] = b;
    }
    return out;
}

bool MWActorAI::emits_ripples(double feet_y, double height, double swim_scale, double water_y, bool on_water) {
    // World::isUnderwater (stopy) i nie isSubmerged (1 / fSwimHeightScale wzrostu)
    return on_water || (water_y > -1e20 && feet_y < water_y && feet_y + height / MAX(swim_scale, 0.01) >= water_y);
}

Array MWActorAI::water_emitters(const Array &nodes) {
    Array out;
    for (int64_t i = 0; i < nodes.size(); ++i) {
        MWActorBody *n = Object::cast_to<MWActorBody>(nodes[i].get_validated_object());
        if (n != nullptr && emits_ripples(n->get_global_position().y, n->height, n->swim_height_scale, n->water_level, n->on_water))
            out.append(nodes[i]);
    }
    return out;
}

// Animation::setAlpha(actorFade, alpha) (0.52): przezroczystość modelu = zanik z odległości × Niewidzialność/Kameleon; efekty zaklęć na
// aktorze (alpha = 1 w addEffect) i światło niesione przez aktora – tylko zanik z odległości.
void MWActorAI::alpha_nodes(Node *n, bool vfx, double alpha, double fade) {
    vfx = vfx || n->is_in_group("mw_vfx");
    if (GeometryInstance3D *g = Object::cast_to<GeometryInstance3D>(n))
        g->set_transparency(float(1.0 - fade * (vfx ? 1.0 : alpha)));
    else if (Light3D *l = Object::cast_to<Light3D>(n)) {
        if (l->has_meta("mw_base_energy")) // światło z kontrolerem: jasność liczy MWCellBuilder.apply_light_energy
        {
            l->set_meta("mw_fade", fade);
            ai->call("_light_energy", l);
        } else {
            if (!l->has_meta("mw_fade_energy"))
                l->set_meta("mw_fade_energy", l->get_param(Light3D::PARAM_ENERGY));
            l->set_param(Light3D::PARAM_ENERGY, float(double(l->get_meta("mw_fade_energy")) * fade));
        }
    }
    for (int i = 0; i < n->get_child_count(); ++i)
        alpha_nodes(n->get_child(i), vfx, alpha, fade);
}

void MWActorAI::apply_alpha(Node *model, double alpha, double fade) {
    if (model == nullptr)
        return;
    const Vector2 st{ real_t(alpha), real_t(fade) };
    if (st.is_equal_approx(model->get_meta(N().alpha, Vector2(1, 1))))
        return;
    model->set_meta(N().alpha, st);
    model->set_meta("mw_alpha", alpha * fade);
    for (int i = 0; i < model->get_child_count(); ++i)
        alpha_nodes(model->get_child(i), false, alpha, fade);
}

void MWActorAI::set_range_state(MWActorBody *n, bool active, bool in_range) {
    const Node::ProcessMode mode = active ? Node::PROCESS_MODE_INHERIT : Node::PROCESS_MODE_DISABLED;
    if (n->get_process_mode() != mode)
        n->set_process_mode(mode);
    if (bool(n->get_meta(N().hidden, false)) == in_range) {
        n->set_meta(N().hidden, !in_range);
        if (Node3D *m = Object::cast_to<Node3D>(n->get_node_or_null(N().model)))
            m->set_visible(in_range);
    }
}

// CharacterController::setVisibility: Niewidzialność (modyfikator) – 0,05 (gracz 0,25), Kameleon × clamp(1 − k/100, 0,25, 0,75).
double MWActorAI::alpha_of(const Dictionary &fx, bool is_player) {
    if (fx.is_empty())
        return 1.0;
    double alpha = double(fx.get(N().fx_invis, 0.0)) > 0.0 ? (is_player ? 0.25 : 0.05) : 1.0;
    const double ch = fx.get(N().fx_cham, 0.0);
    if (ch != 0.0)
        alpha *= CLAMP(1.0 - ch / 100.0, 0.25, 0.75);
    return alpha;
}

// updateVisibility: od 90 % zasięgu aktor znika liniowo. Zmiana przezroczystości węzłów modelu – mw_ai.gd::apply_alpha.
void MWActorAI::fade(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &fx) {
    const double alpha = alpha_of(fx, false);
    const double d = to_mw(n->get_global_position()).distance_to(env.player_pos);
    const Vector2 st(real_t(alpha), real_t(MIN(1.0, 1.0 - MAX(0.0, (d - env.range * 0.9) / (env.range * 0.1)))));
    Node *m = n->get_node_or_null(N().model);
    if (m == nullptr)
        return;
    const uint64_t id = m->get_instance_id();
    if (r->alpha_model != id) { // nowy model (przebudowa wyglądu)
        r->alpha_model = id;
        r->alpha_state = m->get_meta(N().alpha, Vector2(1, 1));
    }
    if (st.is_equal_approx(r->alpha_state))
        return;
    r->alpha_state = st;
    apply_alpha(m, alpha, st.y);
}

void MWActorAI::stop(MWActorBody *n) {
    ERR_FAIL_NULL(n);
    n->move_input = Vector2();
    n->want_run = false;
    rt_of(n)->moving = false;
}

// steering.hpp getAngularVelocity: 15° na klatkę przy 60 kl./s × max(szybkość / 200, 1), rad/s; [Game] smooth movement – wolniej
// przy małym kącie.
double MWActorAI::turn_step(MWActorBody *n, double diff, double dt) {
    ERR_FAIL_NULL_V(n, 0.0);
    begin();
    double s = Math::deg_to_rad(15.0 * 60.0) * MAX(max_speed(n) / 200.0, 1.0) * dt;
    if (env.smooth)
        s *= MIN(std::fabs(diff) / Math_PI + 0.1, 0.5);
    return s;
}

// smoothTurn w osi Z (zTurn): w granicach eps – bez obrotu i true.
bool MWActorAI::turn_to(MWActorBody *n, const Vector3 &target, double dt, double eps) {
    ERR_FAIL_NULL_V(n, true);
    const Vector3 here = to_mw(n->get_global_position());
    const Vector2 d(target.x - here.x, target.y - here.y);
    if (d.length() < 1.0)
        return true;
    const double want = -std::atan2(d.x, d.y); // Godot: obrót wokół +Y, przód = −Z = MW +Y
    Vector3 rot = n->get_rotation();
    const double diff = UtilityFunctions::wrapf(want - rot.y, -Math_PI, Math_PI);
    if (std::fabs(diff) < eps)
        return true;
    const double st = turn_step(n, diff, dt);
    rot.y = real_t(std::fabs(diff) <= st ? want : rot.y + (diff > 0 ? st : -st));
    n->set_rotation(rot);
    return false;
}

// smoothTurn(actor, getXAngleToPoint(...), 0): pochylenie ruchu ku celowi, tylko gdy aktor może się poruszać w osi Z; inaczej zerowane.
void MWActorAI::pitch_to(MWActorBody *n, const Vector3 &target, double dt) {
    ERR_FAIL_NULL(n);
    double want = 0.0;
    if (n->can_move_by_z()) {
        const Vector3 d = target - to_mw(n->get_global_position());
        if (d.length() > 1.0)
            want = std::asin(CLAMP(double(d.z / d.length()), -1.0, 1.0));
    }
    const double diff = want - n->ai_pitch;
    if (diff == 0.0)
        return;
    const double st = turn_step(n, diff, dt);
    n->ai_pitch = std::fabs(diff) <= st ? want : n->ai_pitch + (diff > 0 ? st : -st);
}

// ObstacleCheck (obstacle.cpp): początkowy → normalny → sprawdzanie utknięcia (zbliżenie do punktu < 0,5 × prędkość × dt przez 1,5 s) →
// omijanie przez 1 s w lewo do przodu, potem znowu normalnie. destination – następny punkt drogi.
void MWActorAI::obstacle_update(MWActorBody *n, const Ref<MWActorRt> &r, const Vector3 &destination, double dt, double speed) {
    const Vector3 pos = to_mw(n->get_global_position());
    if (r->ob_state == MWActorRt::OB_INITIAL) {
        r->ob_state = MWActorRt::OB_NORM;
        r->ob_dur = 0.0;
        r->ob_prev = pos;
        r->ob_init = destination.distance_to(pos);
        r->ob_dest = destination;
        r->evade_t = 0.0;
        return;
    }
    if (r->ob_state != MWActorRt::OB_EVADE) {
        if (r->ob_dest != destination) {
            r->ob_init = destination.distance_to(r->ob_prev);
            r->ob_dest = destination;
        }
        const double same = SAME_SPOT_DIST * speed * dt;
        const double now = destination.distance_to(pos);
        const double moved = destination.distance_to(r->ob_prev) - now;
        const double from_init = r->ob_init - now;
        r->ob_prev = pos;
        if (moved >= same && from_init >= same) {
            r->ob_state = MWActorRt::OB_NORM;
            r->ob_dur = 0.0;
            return;
        }
        if (r->ob_state == MWActorRt::OB_NORM) {
            r->ob_state = MWActorRt::OB_CHECK;
            r->ob_dur = dt;
            r->ob_init = now;
            return;
        }
        r->ob_dur += dt;
        if (r->ob_dur < SAME_SPOT_TIME)
            return;
        r->ob_state = MWActorRt::OB_EVADE;
        r->ob_dur = 0.0;
        // 0.52: ObstacleCheck::update liczy następny kierunek, ale nie zapisuje go w mEvadeDirectionIndex – unik zawsze w lewo do przodu
        r->ob_dir = 6;
        r->evade_t = EVADE_DURATION;
        return;
    }
    r->ob_dur += dt;
    r->evade_t = MAX(0.0, EVADE_DURATION - r->ob_dur);
    if (r->ob_dur >= EVADE_DURATION) {
        r->ob_state = MWActorRt::OB_NORM;
        r->ob_dur = 0.0;
        r->ob_prev = pos;
    }
}

// Prędkość chodu i biegu – mw_ai.gd::speeds, zapamiętana, póki nie zmienią się wejścia: mapa efektów (obejmuje ekwipunek, czary
// i umiejętności), atrybuty, umiejętności i ich ubytki oraz bieg. Wilkołak (zależność od dobytej broni) – liczony co klatkę.
Vector2 MWActorAI::speeds(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &a, const Dictionary &fx) {
    const Variant *part[4];
    Variant v[4] = { a.get(N().attributes, Variant()), a.get(N().skills, Variant()), a.get(N().magic_damage, Variant()), a.get(N().mod_adjust, Variant()) };
    for (int i = 0; i < 4; ++i)
        part[i] = &v[i];
    const bool wolf = bool(a.get(N().werewolf, false));
    if (r->sp_ok && !wolf && r->sp_run == n->want_run && r->sp_sneak == n->want_sneak && UtilityFunctions::is_same(r->sp_fx, fx)) {
        bool same = true;
        for (int i = 0; same && i < 4; ++i)
            same = *part[i] == r->sp_key[i];
        if (same) {
            n->swim_speed = r->sp_swim;
            return r->sp_value;
        }
    }
    r->sp_run = n->want_run;
    r->sp_sneak = n->want_sneak;
    r->sp_value = ai->call("speeds", n);
    r->sp_swim = n->swim_speed;
    r->sp_fx = fx;
    r->sp_key = Array();
    for (const Variant &x : v)
        r->sp_key.append(x.get_type() == Variant::DICTIONARY ? Variant(Dictionary(x).duplicate(true)) : (x.get_type() == Variant::ARRAY ? Variant(Array(x).duplicate(true)) : x));
    r->sp_ok = true;
    return r->sp_value;
}

// AiPackage::pathTo: idzie do celu po drodze z siatki; → true po dojściu.
//  * cel osiągnięty, gdy odległość 3D ≤ tolerancji (DEFAULT_TOLERANCE 32 j.),
//  * drogę liczy co reakcję (AI_REACTION_TIME), gdy brak drogi, jej koniec odbiega od celu o > 10 j. albo zmieniła się komórka,
//  * skrót prosto do celu tylko dla latających i pływających (canActorMoveByZAxis),
//  * PathFinder::update: punkty zdejmowane po odległości w poziomie < tolerancji punktu (2 × prędkość × dt + 1,2 × połowa szerokości),
//    ostatni – < DEFAULT_TOLERANCE; pusta droga = koniec.
// Budowa drogi (siatka nawigacji → siatka ścieżek → prosto) i drzwi – mw_ai.gd::_path_react.
bool MWActorAI::path_to(MWActorBody *n, const Vector3 &dest, double dt, double tolerance, bool run) {
    ERR_FAIL_NULL_V(n, true);
    const Ref<MWActorRt> r = rt_of(n);
    describe(n, r);
    const Vector3 here = to_mw(n->get_global_position());
    if (here.distance_to(dest) <= tolerance) {
        r->path = Array();
        r->path_built = false;
        stop(n);
        return true;
    }
    r->path_react -= dt;
    const bool reacts = r->path_react <= 0.0;
    if (reacts) {
        r->path_react = REACTION;
        ai->call("_path_react", n, r, here, dest);
    }
    const String sid = n->get_meta(N().sid, String());
    const Vector2 sp = speeds(n, r, env.actors.get(sid, Dictionary()), fx_of(r));
    const double speed = run ? sp.y : sp.x;
    const double point_tol = MAX(MIN_TOLERANCE, 2.0 * speed * dt + 1.2 * n->capsule_radius * UNITS);
    Array &path = r->path;
    while (path.size() > 1 && dist2d(path[0], here) < point_tol)
        path.pop_front();
    // UpdateFlag_RemoveLoops (co reakcję, droga z siatki nawigacji): pomija punkty, gdy aktor jest już przy dalszym odcinku i ma do
    // niego prostą drogę
    if (reacts && r->path_nav && path.size() > 1) {
        int64_t from = 0;
        for (int64_t i = 1; i < path.size(); ++i)
            if (dist_to_segment(here, path[i - 1], path[i]) < point_tol && bool(ai->call("_valid_shortcut", here, path[i])))
                from = i;
        for (int64_t i = 0; i < from; ++i)
            path.pop_front();
    }
    // UpdateFlag_CanMoveByZ: ostatni punkt zdejmowany po odległości 3D (pływak pod celem nie „dochodzi” do niego)
    if (path.size() == 1) {
        const Vector3 l = path[0];
        if ((n->can_move_by_z() ? double(l.distance_to(here)) : dist2d(l, here)) < DEFAULT_TOLERANCE)
            path.pop_front();
    }
    if (path.is_empty()) {
        const bool built = r->path_built;
        r->path_built = false; // checkPathCompleted
        if (built) {
            turn_to(n, dest, dt, Math::deg_to_rad(0.5));
            pitch_to(n, dest, dt);
        }
        stop(n);
        return built;
    }
    const Vector3 wp = path[0];
    turn_to(n, wp, dt, Math::deg_to_rad(0.5));
    pitch_to(n, wp, dt);
    n->walk_speed = sp.x / UNITS;
    n->run_speed = sp.y / UNITS;
    n->want_run = run;
    r->moving = true;
    n->move_input = Vector2(0, -1);
    obstacle_update(n, r, wp, dt, speed);
    if (r->ob_state == MWActorRt::OB_EVADE && !bool(ai->call("_evade_door", n, r))) { // evadeObstacles: najpierw drzwi, potem unik
        const Vector2 d = EVADE_DIRS[r->ob_dir];
        n->move_input = Vector2(d.x, -d.y);
    }
    r->last_pos = here;
    return false;
}

// Actors::updateMovementSpeed (bez [Game] smooth movement): pakiety o zmiennej prędkości (AiTravel, AiEscort, AiFollow, AiWander) zwalniają
// w ostatnich 512 j. przed celem getDestination(): ruch × max(0,7, 0,2 + 0,8 · odległość / 512). Brak celu – (0, 0, 0) jak w OpenMW.
void MWActorAI::update_movement_speed(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &p) {
    begin();
    if (env.smooth || n->move_input == Vector2())
        return;
    Vector3 dest;
    switch (pkg_type(p)) {
        case P_TRAVEL:
        case P_ESCORT:
            dest = vec(p.get(N().pos, Variant()));
            break;
        case P_FOLLOW: {
            const Variant d = ai->call("_follow_destination", p);
            dest = d;
            break;
        }
        case P_WANDER:
            if (r->wstate == MWActorRt::WALK && r->dest.is_finite())
                dest = r->dest;
            break;
        default:
            return;
    }
    n->move_input = n->move_input * real_t(movement_speed_coef(to_mw(n->get_global_position()).distance_to(dest)));
}

double MWActorAI::movement_speed_coef(double distance) { return distance >= 512.0 ? 1.0 : MAX(0.7, 0.2 + 0.8 * distance / 512.0); }

// Punkt oczu aktora (PhysicsTaskScheduler::hasLineOfSight): środek kształtu kolizji + 0,9 × połowa wysokości.
Vector3 MWActorAI::eye_point(Node3D *a) {
    ERR_FAIL_NULL_V(a, Vector3());
    if (const CollisionShape3D *col = Object::cast_to<CollisionShape3D>(a->get_node_or_null(N().capsule))) {
        const Ref<BoxShape3D> box = col->get_shape();
        if (box.is_valid()) {
            const Transform3D t = col->get_global_transform();
            return t.origin + Vector3(0, real_t(box->get_size().y * 0.5 * t.basis.get_scale().y * 0.9), 0);
        }
    }
    return a->get_global_position() + Vector3(0, 1.5, 0);
}

// getLineOfSight: promień między oczami aktorów, tylko świat, teren i drzwi (aktorzy i pociski nie zasłaniają; Godot nie ma tu osobnych
// warstw, więc trafienia w aktorów są pomijane i promień jest powtarzany).
bool MWActorAI::los(Node3D *a, Node3D *b) {
    ERR_FAIL_NULL_V(a, false);
    ERR_FAIL_NULL_V(b, false);
    if (a == b)
        return true;
    const Vector3 from = eye_point(a), to = eye_point(b);
    if (from.is_equal_approx(to))
        return true;
    TypedArray<RID> ex;
    for (Node3D *x : { a, b })
        if (const CollisionObject3D *c = Object::cast_to<CollisionObject3D>(x))
            ex.append(c->get_rid());
    PhysicsDirectSpaceState3D *space = a->get_world_3d()->get_direct_space_state();
    Ref<PhysicsRayQueryParameters3D> q = PhysicsRayQueryParameters3D::create(from, to);
    q->set_collision_mask(MASK_WORLD);
    for (int i = 0; i < 16; ++i) {
        q->set_exclude(ex);
        const Dictionary hit = space->intersect_ray(q);
        if (hit.is_empty())
            return true;
        const Object *c = hit.get("collider", Variant());
        const Node *cn = Object::cast_to<Node>(c);
        if (cn == nullptr || !(Object::cast_to<CharacterBody3D>(c) || cn->has_meta(N().actor)))
            return false;
        ex.append(hit["rid"]);
    }
    return false;
}

void MWActorAI::set_draw_state(MWActorBody *n, const String &sid, Dictionary a) {
    // CreatureStats::setDrawState(Nothing) w execute pakietów wander/travel/escort/follow/pursue/activate
    if (sid.is_empty())
        return;
    if (int(a.get(N().draw, -1)) != 0)
        a[N().draw] = 0;
    if (n->has_meta(N().stance_lua))
        n->remove_meta(N().stance_lua); // postawę ustawia teraz AI (pakiet), nie Actor.setStance
}

// CreatureStats::updateAwareness: rzut spostrzegawczości (mw_ai.gd::awareness_roll) trzymany przez 5 s.
void MWActorAI::update_awareness(MWActorBody *n, double dt) {
    ERR_FAIL_NULL(n);
    begin();
    if (env.aw.is_empty())
        return;
    const Variant av = env.aw.get(n->get_meta(N().sid, String()), Variant());
    if (av.get_type() != Variant::DICTIONARY)
        return;
    Dictionary aw = av;
    const double t = num(aw, N().timer) + dt;
    aw[N().timer] = t >= 5.0 ? 0.0 : t;
    if (t >= 5.0)
        aw[N().roll] = -1;
}

void MWActorAI::update_actor_ai(MWActorBody *n, double dt) {
    ERR_FAIL_NULL(n);
    begin();
    const Ref<MWActorRt> r = rt_of(n);
    describe(n, r);
    const String sid = n->get_meta(N().sid, String());
    update_awareness(n, dt);
    Dictionary st = ai_state(n);
    Dictionary a = env.actors.get(sid, Dictionary());
    const bool dead = bool(a.get(N().dead, false));
    // isConscious – AiSequence::execute tylko dla przytomnych
    if (r->kind == 0 || dead || bool(a.get(N().knocked, false)) || double(fx_of(r).get(N().fx_para, 0.0)) > 0.0) {
        stop(n);
        return;
    }
    r->lived = true;
    Array pk = st[N().packages];
    if (pk.is_empty())
        st[N().last] = -1;
    Dictionary p = pk.is_empty() ? Dictionary() : Dictionary(pk[0]);
    Pkg t = pkg_type(p);
    if (out_of_range && !is_travel(t)) { // AiSequence::execute(outOfRange): tylko pakiet alwaysActive
        stop(n);
        return;
    }
    r->reaction -= dt;
    const bool react = r->reaction <= 0.0;
    if (react)
        r->reaction = REACTION;
    if (out_of_range || (!env.hits.is_empty() && !in_combat(n)))
        ai->call("_forget_hits", n);
    // Actor::updateEngageCombatTimer: DeviatingPeriodicTimer – pierwszy raz do 0,25 s, potem co 1 ± 0,25 s
    if (std::isnan(r->engage_t))
        r->engage_t = env.rng->randf_range(-0.25, 0.25);
    if (r->engage_t > 0.0)
        r->engage_t -= dt;
    else {
        r->engage_t = 1.0 + env.rng->randf_range(-0.25, 0.25);
        if (!out_of_range)
            ai->call("_engage", n);
    }
    // AiSequence::execute wybiera cel co klatkę; tu co reakcję AI i od razu po zmianie listy przeciwników
    pk = st[N().packages];
    int foes = 0;
    while (foes < pk.size() && pkg_type(pk[foes]) == P_COMBAT)
        ++foes;
    if ((react || foes != r->foes_n) && !out_of_range) {
        r->foes_n = foes;
        if (foes > 0)
            ai->call("_pick_target", n, pk);
        p = pk.is_empty() ? Dictionary() : Dictionary(pk[0]);
        t = pkg_type(p);
    }
    if (!out_of_range) {
        greeting(n, r, p, pk, dt, react);
        idle_voice(n, r, pk, dt);
    }
    if (p.is_empty()) {
        st[N().last] = -1;
        stop(n);
        animate(n, r);
        return;
    }
    const int tid = type_id(t);
    if (tid <= 4)
        st[N().last] = tid;
    // każdy pakiet ma własny PathFinder i ObstacleCheck (OpenMW): zmiana aktywnego pakietu = nowa droga
    if (r->pkg.get_type() != Variant::DICTIONARY || !UtilityFunctions::is_same(r->pkg, p)) {
        r->pkg = p;
        r->reset_path();
    }
    bool finished = false;
    // AiTravel: w trakcie powitania stoi (nie przy wymuszonym skoku albo skradaniu); AiWander – wander()
    const bool greets = r->greet == MWActorRt::G_PROGRESS && !bool(n->move_flags.get("force_jump", false)) && !bool(n->move_flags.get("force_sneak", false));
    if (greets && t == P_TRAVEL)
        stop(n);
    else {
        if ((t >= P_WANDER && t <= P_ACTIVATE) || t == P_PURSUE)
            set_draw_state(n, sid, a);
        if (t == P_WANDER)
            finished = wander(n, r, st, p, dt);
        else
            finished = ai->call("_run_package", n, r, p, dt, react);
    }
    if (finished) {
        pk = st[N().packages];
        ai->call("_package_done", n, r, st, p, tid);
        stop(n);
    } else if (tid <= 4)
        st[N().done] = false;
    if (!finished && !out_of_range)
        update_movement_speed(n, r, p);
    animate(n, r);
}

// Actors::updateGreetingState: zasięg Hello × iGreetDistanceMultiplier, obrót do gracza przez iGreetDuration, reset po fGreetDistanceReset.
void MWActorAI::greeting(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &p, const Array &pk, double dt, bool react) {
    const Pkg t = pkg_type(p);
    bool can = (t == P_NONE || t == P_WANDER || t == P_TRAVEL) && !n->swimming;
    for (int64_t i = 0; can && i < pk.size(); ++i)
        can = pkg_type(pk[i]) != P_COMBAT;
    if (t != P_WANDER && r->idle_anim == String("idle2")) { // poza wędrówką „idle2” powitania liczone tutaj
        r->idle_t -= dt;
        if (r->idle_t <= 0.0 && !(can && r->greet == MWActorRt::G_PROGRESS))
            r->idle_anim = String();
    }
    if (!can) {
        r->greet = MWActorRt::G_NONE;
        r->greet_timer = 0;
        return;
    }
    if (r->greet == MWActorRt::G_PROGRESS) {
        // „Morrowind plays idle2 non-stop when the actor is greeting the player”: w kółko, po powitaniu dogrywa do końca
        if (r->idle_anim.is_empty() || r->idle_t <= 0.0) {
            const AnimationPlayer *ap = Object::cast_to<AnimationPlayer>(ai->call("_player_of", n));
            if (ap != nullptr && ap->has_animation("idle2")) {
                r->idle_anim = "idle2";
                r->idle_t = ai->call("_anim_length", n, r->idle_anim);
            }
        }
        turn_to(n, env.player_pos, dt, 0.087);
    }
    if (!react)
        return;
    const double dist = to_mw(n->get_global_position()).distance_to(env.player_pos);
    if (r->greet == MWActorRt::G_NONE) {
        if (r->hello > 0.0 && dist <= r->hello * env.greet_mult && bool(ai->call("_can_greet", n)))
            ++r->greet_timer;
        if (r->greet_timer >= 2) {
            r->greet = MWActorRt::G_PROGRESS;
            r->greet_timer = 0;
            if (!bool(ai->call("_say_hello", n)))
                r->greet = MWActorRt::G_DONE; // bez kwestii „Hello” – bez odwracania się
        }
    } else if (r->greet == MWActorRt::G_PROGRESS) {
        if (++r->greet_timer > env.greet_duration) {
            r->greet = MWActorRt::G_DONE;
            r->greet_timer = 0;
        }
    }
    if (r->greet != MWActorRt::G_NONE && dist >= env.greet_reset) {
        r->greet = MWActorRt::G_NONE;
        r->greet_timer = 0;
    }
}

// playIdleDialogue: kwestia „Idle” – gdy Hello > 0, poza walką/eskortą/podążaniem, bliżej niż 3000 jedn., nie pływa; szansa
// los × 10000 < fVoiceIdleOdds × (czas klatki × 6) i linia wzroku z graczem. Los przed droższymi warunkami.
void MWActorAI::idle_voice(MWActorBody *n, const Ref<MWActorRt> &r, const Array &pk, double dt) {
    if (!env.voices || n->swimming || r->hello <= 0.0)
        return;
    if (env.rng->randf() * 10000.0 >= env.idle_odds * dt * 6.0)
        return;
    if (to_mw(n->get_global_position()).distance_to(env.player_pos) >= 3000.0)
        return;
    for (int64_t i = 0; i < pk.size(); ++i) {
        const Pkg t = pkg_type(pk[i]);
        if (t == P_COMBAT || t == P_FOLLOW || t == P_ESCORT)
            return;
    }
    ai->call("_say_idle", n);
}

// AiReactionTimer (aitimer.hpp): początkowo Misc::Rng::deviate(0, 0,1) – ujemny/zerowy czas mija w pierwszej aktualizacji; potem okres
// deviate(AI_REACTION_TIME, 0,1).
double MWActorAI::reaction_initial() {
    begin();
    return env.rng->randf_range(-0.1, 0.1);
}

// DeviatingPeriodicTimer::update: dopóki zostało > 0 – odejmuje i czeka; inaczej losuje nowy okres i „mija”.
bool MWActorAI::reaction_update(const Ref<MWActorRt> &r, double dt) {
    begin();
    if (r->wreact > 0.0) {
        r->wreact -= dt;
        return false;
    }
    r->wreact = env.rng->randf_range(0.15, 0.35);
    return true;
}

// --- magia i stany (Actors::updateActor po AI) -----------------------------------------------------------------------

// Skrót danych, od których zależą działające efekty – zmiana (AddSpell, Equip, Set… ze skryptu) od razu budzi dalekiego aktora.
int64_t MWActorAI::magic_inputs(const String &sid, const Dictionary &a, bool has) const {
    const Variant inv = env.inventories.get(sid, Variant());
    int64_t r = inv.get_type() == Variant::ARRAY ? Array(inv).size() + 1 : 0;
    if (!has)
        return r;
    auto size_of = [&](const StringName &k) -> int64_t {
        const Variant v = a.get(k, Variant());
        return v.get_type() == Variant::ARRAY ? Array(v).size() + 1 : (v.get_type() == Variant::DICTIONARY ? Dictionary(v).size() + 1 : 0);
    };
    r = r * 64 + a.size();
    r = r * 1021 + size_of(N().spells);
    r = r * 61 + size_of(N().equip);
    r = r * 251 + size_of(N().active);
    const Variant eb = a.get(N().effect_base, Variant());
    r = r * 31 + (eb.get_type() == Variant::NIL ? 0 : int64_t(eb.hash()));
    return r * 2 + (bool(a.get(N().werewolf, false)) ? 1 : 0);
}

// Aktor poza zasięgiem bez działających czarów, którego dane nie zmieniły się od ostatniego przetworzenia (lista czarów Lua bez zmian).
bool MWActorAI::is_dormant(Node *n) {
    ERR_FAIL_NULL_V(n, false);
    begin();
    const auto it = descs.find(n->get_instance_id());
    if (it == descs.end() || std::isnan(it->second->idle_t_magic) || it->second->every_frame || n->get_process_mode() != Node::PROCESS_MODE_DISABLED)
        return false;
    const String sid = n->get_meta(N().sid, String());
    const Variant a = env.actors.get(sid, Variant());
    const bool has = a.get_type() == Variant::DICTIONARY;
    return it->second->magic_key == magic_inputs(sid, has ? Dictionary(a) : Dictionary(), has);
}

void MWActorAI::movement_flags(MWActorBody *n, const Dictionary &fx, bool dead, bool paralyzed, double weight) {
    ERR_FAIL_NULL(n);
    n->no_gravity = n->can_fly && !paralyzed && !dead; // World::isFlying: martwy albo sparaliżowany spada
    n->inert = dead || paralyzed;
    n->move_scale = weight * n->get_basis().get_scale().x;
    n->slow_fall = 1.0 - CLAMP(double(fx.get(N().fx_slowfall, 0.0)) * 0.005, 0.0, 1.0);
    n->water_walk = n->collide && double(fx.get(N().fx_waterwalk, 0.0)) > 0.0;
}

// Poza zasięgiem przetwarzania (nieaktywny – set_range_state) działają tylko efekty czarów; bez tonięcia, ruchu, ciosów i broni.
// Aktor z działającymi czarami, chorobą albo stałym zaklęciem liczącym się w czasie – co klatkę. Bez nich nie dzieje się nic poza
// odnową kondycji (liniowa – suma czasu daje to samo), więc wystarczy co FAR_EVERY klatek, a zmiana danych działa od razu.
// Rzadkie stany (działające czary, lewitacja, światło, powalenie, cios, dobyta broń…) obsługuje GDScript.
void MWActorAI::update_magic(const Array &refs, double fdt) {
    begin(true);
    if (env.magic == nullptr)
        return;
    for (int64_t i = 0; i < refs.size(); ++i) {
        Object *o = refs[i].get_validated_object(); // przywołane stworzenie mogło zniknąć w tej pętli
        Node3D *nd = Object::cast_to<Node3D>(o);
        if (nd == nullptr)
            continue;
        const uint64_t id = nd->get_instance_id();
        MWActorBody *n = Object::cast_to<MWActorBody>(nd);
        const Ref<MWActorRt> r = desc_of(nd);
        if (r->kind == 0)
            continue;
        const String sid = nd->get_meta(N().sid, String());
        const Variant av = env.actors.get(sid, Variant());
        const bool has = av.get_type() == Variant::DICTIONARY;
        Dictionary a = has ? Dictionary(av) : Dictionary();
        const bool far = nd->get_process_mode() == Node::PROCESS_MODE_DISABLED;
        double dt = fdt;
        const int64_t key = far ? magic_inputs(sid, a, has) : 0;
        if (!std::isnan(r->idle_t_magic)) {
            dt += r->idle_t_magic;
            if (far && !r->every_frame && r->magic_key == key && (env.frame + uint64_t(nd->get_index())) % FAR_EVERY != 0) {
                r->idle_t_magic = dt;
                continue;
            }
            r->idle_t_magic = MWActorBody::NaN;
        }
        Dictionary fx = fx_of(r);
        auto not_empty = [&](const StringName &k) {
            const Variant v = has ? a.get(k, Variant()) : Variant();
            return v.get_type() == Variant::ARRAY ? !Array(v).is_empty() : (v.get_type() == Variant::DICTIONARY && !Dictionary(v).is_empty());
        };
        bool ticks = not_empty(N().active) || not_empty(N().store);
        if (!ticks) {
            const int tick = cache->flag(sid, 0), store = cache->flag(sid, 1);
            ticks = tick < 0 || store < 0 ? bool(env.magic->call("needs_tick", r->f)) : tick == 1 || store == 1;
        }
        if (far) {
            r->idle_t_magic = 0.0;
            r->magic_key = key;
            r->every_frame = ticks;
        }
        if (ticks) {
            env.magic->call("tick", r->f, dt);
            if (ObjectDB::get_instance(id) == nullptr)
                continue;
            const Variant now = env.actors.get(sid, Variant());
            a = now.get_type() == Variant::DICTIONARY ? Dictionary(now) : Dictionary();
            fx = fx_of(r);
        }
        const bool dead = bool(a.get(N().dead, false));
        if (n != nullptr) {
            const bool special = double(fx.get(N().fx_levitate, 0.0)) > 0.0 || double(fx.get(N().fx_light, 0.0)) > 0.0;
            if (special || r->was_special)
                env.magic->call("apply_movement", r->f, n);
            else
                movement_flags(n, fx, dead, double(fx.get(N().fx_para, 0.0)) > 0.0, r->race_weight);
            r->was_special = special;
            // Actors::update: updateDrowning tylko dla NPC (isNpc); nad wodą, bez licznika oddechu, nie na wodzie nic nie zmienia
            if (!far && r->kind == 1 && (a.has(N().drown) || n->get_global_position().y < n->water_level || n->on_water))
                env.magic->call("update_drowning", r->f, n, dt);
        }
        if (!dead && a.has(N().fatigue))
            env.main->call("_restore_actor_fatigue", r->f, a, dt);
        if (!far && n != nullptr && n->move_input != Vector2() && (n->swimming || n->want_run || n->want_sneak))
            env.main->call("_actor_movement_fatigue", n, r->f, dt); // chód nie męczy
        if (!far && !dead) {
            if (bool(a.get(N().knocked, false)) || (a.has(N().fatigue) && double(a[N().fatigue]) < 0.0))
                env.main->call("_update_knockdown", a, dt, nd);
            if (a.has(N().hit) || bool(a.get(N().recovery, false)))
                env.main->call("_update_hit", a, env.main->call("_death_player", nd), nd);
            if (bool(a.get(N().block, false)))
                env.main->call("_update_block", a, env.main->call("_death_player", nd));
            if (nd->has_meta(N().weapon_anim) && !bool(a.get(N().knocked, false)))
                env.main->call("_update_npc_weapon", nd);
        }
        if (n != nullptr && ObjectDB::get_instance(id) != nullptr) {
            const Variant fl = a.get(N().flags, Variant());
            const bool flags = fl.get_type() == Variant::DICTIONARY && !Dictionary(fl).is_empty();
            if (flags || r->had_flags)
                n->move_flags = flags ? Dictionary(fl) : Dictionary();
            r->had_flags = flags;
        }
    }
}

// --- AiWander ----------------------------------------------------------------------------------------------------

bool MWActorAI::wander(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &p_st, const Dictionary &p_p, double dt) {
    begin();
    describe(n, r);
    Dictionary st = p_st, p = p_p;
    if (!r->mobile) {
        stop(n);
        return false; // 0.52: nieruchome stworzenia nie wędrują
    }
    const double dist = num(p, N().distance), duration = num(p, N().duration);
    const double remaining = num(p, N().remaining, duration) - dt * env.hours;
    p[N().remaining] = remaining;
    // powitanie przerywa wędrówkę, aż skończy się ono i jego animacja „idle2”
    if (r->wstate == MWActorRt::CHOOSE) // nowy magazyn (AiState::reset)
        r->greeting = false;
    if (!r->greeting && r->greet == MWActorRt::G_PROGRESS && !bool(n->move_flags.get("force_jump", false)) && !bool(n->move_flags.get("force_sneak", false))) {
        r->greeting = true;
        if (r->wstate == MWActorRt::WALK) {
            stop(n);
            r->ob_state = MWActorRt::OB_INITIAL;
            r->evade_t = 0.0;
        }
        r->wstate = MWActorRt::IDLE;
    }
    // AiWander::execute: reakcje z własnego AiReactionTimer magazynu (AiWanderStorage::mReaction), a pozycja startowa
    // (mInitialActorPosition) zapamiętywana dopiero w pierwszym reactionTimeActions – przed nim tylko działania co klatkę. AI działa w
    // Actors::update przed adjustPosition, więc start sprzed czy po postawieniu na podłożu zależy od losowego opóźnienia pierwszej reakcji.
    // W porcie AI działa w _process po krokach fizyki, a adjustPosition czeka na kolizje Jolt – aktor jeszcze niepostawiony nie był w
    // OpenMW aktualizowany; pierwsza aktualizacja to klatka adjustPosition, a reakcja w niej widzi pozycję sprzed postawienia.
    const bool started = st.has(N().start);
    if (!started && !n->position_adjusted && n->collide) {
        wander_state(n, r, p, dt, false, dist);
        return false;
    }
    const bool react = reaction_update(r, dt);
    if (!started) {
        if (!react) {
            wander_state(n, r, p, dt, false, dist);
            return false;
        }
        const Vector3 hp = uint64_t(n->adjust_frame) == Engine::get_singleton()->get_process_frames() ? n->pre_adjust_mw : to_mw(n->get_global_position());
        st[N().start] = Array::make(hp.x, hp.y, hp.z);
    }
    if (react && duration > 0.0 && remaining <= 0.0) {
        p[N().remaining] = duration;
        return true;
    }
    if (r->allowed.get_type() == Variant::NIL)
        r->allowed = ai->call("_allowed_positions", n, vec(st[N().start]), dist);
    // reactionTimeActions: bez punktów siatki w promieniu – co reakcję 4 % szans na spacer w pobliżu startu (wanderNearStart), inaczej
    // bezczynność; canActorMoveByZAxis (pływa/leci): 8 % szans, nie po siatce ścieżek (mCanWanderAlongPathGrid = false), gdy nie idzie
    const bool by_z = dist > 0.0 && n->can_move_by_z();
    auto near_start = [&] { ai->call("_wander_near_start", n, r, vec(st[N().start]), dist); };
    auto to_idle = [&] {
        r->wstate = MWActorRt::IDLE;
        if (r->idle_anim.is_empty())
            r->idle_t = 0.0;
    };
    if (react && by_z) {
        if (env.rng->randi() % 100 >= 92 && r->wstate != MWActorRt::WALK)
            near_start();
        else if (r->wstate == MWActorRt::MOVE)
            to_idle();
    } else if (react && dist > 0.0 && Array(r->allowed).is_empty() && !r->manual) {
        if (env.rng->randi() % 100 >= 96)
            near_start();
        else if (r->wstate == MWActorRt::CHOOSE || r->wstate == MWActorRt::MOVE)
            to_idle();
    }
    wander_state(n, r, p, dt, react, dist);
    return false;
}

// getRandomIdle: rzut > fIdleChanceMultiplier → brak; inaczej największy rzut ≤ szansa grupy (idle2…idle9).
void MWActorAI::choose_idle(const Ref<MWActorRt> &r, const Dictionary &p, MWActorBody *n, double dist) {
    int best = -1;
    if (env.rng->randf() <= env.idle_chance) {
        const Array idle = p.get(N().idle, Array());
        double max_roll = 0.0;
        for (int64_t i = 0; i < MIN(idle.size(), int64_t(8)); ++i) {
            const double roll = env.rng->randf() * 100.0;
            if (roll <= double(idle[i]) && roll > max_roll) {
                best = int(i);
                max_roll = roll;
            }
        }
    }
    if (best < 0 && dist > 0.0) {
        r->wstate = MWActorRt::MOVE;
        return;
    }
    r->idle_anim = best < 0 ? String() : "idle" + String::num_int64(best + 2);
    r->idle_t = best < 0 ? 0.0 : double(ai->call("_anim_length", n, r->idle_anim));
    r->wstate = MWActorRt::IDLE;
}

bool MWActorAI::wander_state(MWActorBody *n, const Ref<MWActorRt> &r, const Dictionary &p, double dt, bool react, double dist) {
    begin();
    auto arrive = [&] {
        r->reset_path();
        stop(n);
        r->wstate = r->manual ? MWActorRt::IDLE : MWActorRt::CHOOSE;
        r->idle_t = 0.0;
        r->manual = false;
    };
    switch (r->wstate) {
        case MWActorRt::CHOOSE:
            if (!(n->get_velocity().length() > 0.01 && r->moving))
                choose_idle(r, p, n, dist);
            break;
        case MWActorRt::IDLE: {
            stop(n);
            r->idle_t -= dt;
            if (r->greeting) {
                if (r->greet == MWActorRt::G_PROGRESS || (r->idle_anim == String("idle2") && r->idle_t > 0.0))
                    break;
                r->greeting = false;
            }
            r->check_idle += dt;
            if (r->check_idle >= IDLE_CHECK && dist > 0.0) {
                r->check_idle = 0.0;
                const double near = env.activate_dist * 1.6;
                // isNearAllowedPosition: bieżący cel jest z listy usunięty, więc po dojściu do punktu bez innego w pobliżu NPC rusza dalej
                bool ok = !bool(ai->call("_near_door", n, near));
                if (ok) {
                    ok = false;
                    const Vector3 here = to_mw(n->get_global_position());
                    if (r->allowed.get_type() == Variant::ARRAY) {
                        const Array al = r->allowed;
                        for (int64_t i = 0; !ok && i < al.size(); ++i)
                            ok = Vector3(al[i]).distance_to(here) < near;
                    }
                }
                if (!ok) {
                    r->wstate = MWActorRt::MOVE;
                    break;
                }
            }
            if (r->idle_t <= 0.0) {
                r->idle_anim = String();
                r->wstate = r->path.is_empty() ? MWActorRt::CHOOSE : MWActorRt::WALK;
            }
            break;
        }
        case MWActorRt::MOVE: {
            if (!react)
                break;
            Array allowed = r->allowed;
            if (allowed.is_empty()) {
                r->wstate = MWActorRt::IDLE;
                r->idle_t = 1.0;
                break;
            }
            const int64_t i = int64_t(env.rng->randi()) % allowed.size();
            const Variant dest = allowed[i];
            allowed.remove_at(i);
            if (r->current.get_type() != Variant::NIL)
                allowed.append(r->current);
            r->current = dest;
            ai->call("_wander_path", n, r, dest);
            r->wstate = MWActorRt::WALK;
            r->stuck_count = 0;
            break;
        }
        case MWActorRt::WALK:
            if (r->evade_t > 0.0)
                ++r->stuck_count; // evadeObstacles: mStuckCount++ w każdej klatce omijania
            if (r->path.is_empty() || path_to(n, r->dest, dt, DESTINATION_TOLERANCE, false))
                arrive();
            else if (r->stuck_count >= COUNT_BEFORE_RESET || (r->manual && r->evade_t > 0.0)) {
                arrive();
                r->stuck_count = 0;
            }
            break;
    }
    return false;
}

// --- animacja ruchu i bezczynności ---------------------------------------------------------------------------------

// CharacterController::update: krok w bok, gdy |x| / 2 > |y|, inaczej przód albo tył (move_input: y do tyłu).
String MWActorAI::move_dir(const Vector2 &mv) {
    if (Math::abs(mv.x) * 0.5 > Math::abs(mv.y))
        return mv.x > 0 ? "right" : "left";
    return mv.y > 0 ? "back" : "forward";
}

// Actor::getCurrentSpeed (m/s): prędkość wybranego sposobu ruchu × długość wektora, krok w bok × 0,75.
double MWActorAI::intended_speed(MWActorBody *n) {
    ERR_FAIL_NULL_V(n, 0.0);
    const Vector2 mi = n->move_input;
    return (n->levitate ? n->levitate_speed : (n->swimming ? n->swim_speed : (n->want_run && !n->want_sneak ? n->run_speed : n->walk_speed)))
        * MIN(double(mi.length()), 1.0) * (Math::abs(mi.x) > Math::abs(mi.y) * 2.0 ? 0.75 : 1.0);
}

// Grupa ruchu (walkforward/runforward… z tempem wg prędkości) albo bezczynności (idleN, idle) – CharacterController::refreshCurrentAnims.
// Odtwarzanie grupy (MWActorVisual.play_movement), dobyta broń i ruch wprost z animacji – mw_ai.gd.
void MWActorAI::animate(MWActorBody *n, const Ref<MWActorRt> &r) {
    AnimationPlayer *ap = Object::cast_to<AnimationPlayer>(n->get_node_or_null(N().player));
    if (ap == nullptr)
        ap = Object::cast_to<AnimationPlayer>(ai->call("_player_of", n));
    if (ap == nullptr || n->has_meta(N().hit_anim)) // powalenie (main._update_knockdown) ma pierwszeństwo
        return;
    begin();
    const bool swim = n->swimming;
    const Vector2 mi = n->move_input;
    bool moving = r->moving, no_group = false;
    double hv = 0.0, speed = 1.0;
    if (moving) {
        if (mi != Vector2()) // getCurrentSpeed – nie chwilowa z rytmu kroku
            hv = intended_speed(n);
        else {
            const Vector3 v = n->get_velocity(); // prędkość zamierzona (bez rytmu ruchu z animacji)
            hv = (swim ? v.length() : Vector2(v.x, v.z).length()) / MAX(n->anim_move_factor, 0.2);
        }
        moving = hv > 0.05 || n->anim_move_factor <= 0.0;
    }
    String want = "idle";
    if (moving) {
        // CharacterController: w wodzie swimwalk/swimrun (bez grupy – nazwa bez „swim”), bieg → chód bez grupy; w locie bez biegu
        const bool flies = n->can_fly || n->no_gravity;
        const bool sneaks = n->want_sneak && !flies && !swim;
        const bool runs = n->want_run && !sneaks && !(flies && !swim);
        const String dir = move_dir(mi);
        const String cand[3] = { String(swim ? (n->want_run ? "swimrun" : "swimwalk") : (sneaks ? "sneak" : (runs ? "run" : "walk"))) + dir,
            String(swim ? (n->want_run ? "run" : "walk") : (runs ? "run" : "walk")) + dir, String("walk") + dir };
        int k = 0;
        while (k < 2 && !ap->has_animation(cand[k]))
            ++k;
        want = cand[k];
        if (!ap->has_animation(want) && bool(ai->call("_has_movement_groups", ap))) {
            // refreshMovementAnims: brak grupy – ruch przejmuje animacja bezczynności (isMovementAnimationControlled), więc aktor stoi
            moving = false;
            no_group = true;
        }
    }
    // niedwunożne stworzenie w trakcie ataku, czaru albo dobywania porusza się wprost z zamierzoną prędkością
    n->anim_free = no_group && n->has_meta(N().actor) && bool(ai->call("_upper_busy", ap, n));
    if (moving) {
        r->idle_anim = String(); // ruch kasuje kolejkę animacji (clearAnimQueue) – potem zwykłe „idle”
        const Ref<Animation> a = ap->has_animation(want) ? ap->get_animation(want) : Ref<Animation>();
        const double as = a.is_valid() ? double(a->get_meta(N().speed, 0.0)) : 0.0;
        if (as > 0.01)
            speed = CLAMP(hv / as, 0.05, 10.0); // CharacterController::update: najwyżej 10×
    } else if (swim && ap->has_animation("idleswim"))
        want = "idleswim"; // CharState_IdleSwim zastępuje bezczynność w wodzie
    else if (n->want_sneak && !swim && !n->no_gravity && ap->has_animation("idlesneak"))
        want = "idlesneak";
    else if (!r->idle_anim.is_empty())
        want = r->idle_anim;
    else
        want = "idle";
    if (!ap->has_animation(want)) {
        if (!ap->has_animation("idle"))
            return;
        want = "idle";
    }
    if (n->has_meta(N().weapon_anim)) // dobyta broń: idle1h, walkforward1h… (fallbackShortWeaponGroup)
        want = ai->call("_weapon_group", n, ap, want);
    // ta sama grupa dalej bez przerwy („start it from the point it ended”)
    const String cur = ap->get_current_animation();
    if (cur.trim_suffix("-intro") != want || !ap->is_playing() || String(ap->get_meta(N().base_group, String())) != want)
        ai->call("_play_movement", ap, want);
    if (ap->get_speed_scale() != float(speed))
        ap->set_speed_scale(float(speed));
    r->anim = want;
    // updateIdleStormState: w burzy i dopóki trwa zasłanianie się
    if (env.storm || r->storm)
        r->storm = ai->call("_idle_storm", n, ap, swim);
    const String playing = ap->get_current_animation();
    if (moving) {
        ai->call("_move_from_animation", n, ap, r, want, playing, swim); // ruch z animacji (movementFromAnimation)
        r->acc_anim = String();
        return;
    }
    n->anim_move_factor = no_group && !n->anim_free ? 0.0 : 1.0;
    r->mv_anim = String();
    n->anim_owed = MWActorBody::NaN;
    // bezczynność z przesunięciem korzenia (wilki) – aktor idzie za nią
    const double pos = playing.is_empty() ? 0.0 : ap->get_current_animation_position();
    if (!playing.is_empty() && playing == r->acc_anim && ap->get_animation(playing)->has_meta(N().acc))
        ai->call("_idle_shift", n, ap, playing, r->acc_pos, pos);
    r->acc_anim = playing;
    r->acc_pos = pos;
}
}
