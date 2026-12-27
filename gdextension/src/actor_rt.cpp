#include "actor_ai.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;
namespace mwgodot {

namespace {
const char *WSTATE[] = { "choose", "idle", "move", "walk" };
const char *GREET[] = { "none", "progress", "done" };
const char *OBST[] = { "initial", "norm", "check", "evade" };
template <int N>
int index_of(const char *(&t)[N], const String &s) {
    for (int i = 0; i < N; ++i)
        if (s == t[i])
            return i;
    ERR_PRINT("MWActorRt: unknown state " + s);
    return 0;
}
}

void MWActorRt::set_wstate(const String &s) { wstate = WState(index_of(WSTATE, s)); }
String MWActorRt::get_wstate() const { return WSTATE[wstate]; }
void MWActorRt::set_greet(const String &s) { greet = Greet(index_of(GREET, s)); }
String MWActorRt::get_greet() const { return GREET[greet]; }
void MWActorRt::set_ob_state(const String &s) { ob_state = Obstacle(index_of(OBST, s)); }
String MWActorRt::get_ob_state() const { return OBST[ob_state]; }

// Nowa droga (PathFinder::clearPath, ObstacleCheck w stanie początkowym).
void MWActorRt::reset_path() {
    path = Array();
    path_built = false;
    path_react = 0.0;
    path_cell = String();
    ob_state = OB_INITIAL;
    evade_t = 0.0;
}

void MWActorRt::_bind_methods() {
#define MWR(type, name)                                                               \
    ClassDB::bind_method(D_METHOD("set_" #name, "v"), &MWActorRt::set_##name);        \
    ClassDB::bind_method(D_METHOD("get_" #name), &MWActorRt::get_##name);             \
    ADD_PROPERTY(PropertyInfo(Variant::type, #name), "set_" #name, "get_" #name)
#define MWV(name)                                                                     \
    ClassDB::bind_method(D_METHOD("set_" #name, "v"), &MWActorRt::set_##name);        \
    ClassDB::bind_method(D_METHOD("get_" #name), &MWActorRt::get_##name);             \
    ADD_PROPERTY(PropertyInfo(Variant::NIL, #name, PROPERTY_HINT_NONE, "", PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_NIL_IS_VARIANT), "set_" #name, "get_" #name)
    MWR(OBJECT, node);
    MWR(ARRAY, path);
    MWR(VECTOR3, dest);
    MWR(VECTOR3, path_start);
    MWR(VECTOR3, last_pos);
    MWR(BOOL, path_built);
    MWR(BOOL, path_nav);
    MWR(BOOL, shortcut);
    MWR(FLOAT, path_react);
    MWR(STRING, path_cell);
    MWR(STRING, ob_state);
    MWR(FLOAT, ob_dur);
    MWR(FLOAT, ob_init);
    MWR(FLOAT, evade_t);
    MWR(VECTOR3, ob_prev);
    MWR(VECTOR3, ob_dest);
    MWR(INT, ob_dir);
    MWR(INT, stuck_count);
    MWR(BOOL, moving);
    MWR(FLOAT, reaction);
    MWR(FLOAT, wreact);
    MWR(FLOAT, engage_t);
    MWR(INT, foes_n);
    MWV(pkg);
    MWV(allowed);
    MWV(current);
    MWR(STRING, wstate);
    MWR(FLOAT, idle_t);
    MWR(FLOAT, check_idle);
    MWR(STRING, idle_anim);
    MWR(BOOL, manual);
    MWR(BOOL, follow_moving);
    MWR(BOOL, follow_turn);
    MWR(BOOL, run);
    MWR(FLOAT, travel_t);
    MWR(STRING, greet);
    MWR(INT, greet_timer);
    MWR(STRING, anim);
    MWR(STRING, acc_anim);
    MWR(STRING, mv_anim);
    MWR(FLOAT, acc_pos);
    MWR(FLOAT, mv_pos);
    MWR(BOOL, attacking);
    MWR(BOOL, lua_attacking);
    MWV(action);
    MWV(aim);
    MWV(custom_dest);
    MWV(flee_dest);
    MWR(FLOAT, cooldown);
    MWR(FLOAT, atk_cd);
    MWR(FLOAT, busy);
    MWR(FLOAT, los_t);
    MWR(FLOAT, cmove_t);
    MWR(FLOAT, flee_t);
    MWR(FLOAT, aim_pitch);
    MWR(FLOAT, range);
    MWR(BOOL, flee);
    MWR(BOOL, ready);
    MWR(BOOL, los);
    MWR(BOOL, cmove);
    MWR(BOOL, approach);
    MWR(BOOL, lived);
    MWR(INT, flee_state);
    MWR(VECTOR2, mv);
#undef MWR
#undef MWV
    ClassDB::bind_method(D_METHOD("reset_path"), &MWActorRt::reset_path);
}

// --- MWEffectCache -----------------------------------------------------------------------------------------------

void MWEffectCache::_bind_methods() {
    ClassDB::bind_method(D_METHOD("setup", "magic"), &MWEffectCache::setup);
    ClassDB::bind_method(D_METHOD("effects", "f", "actors", "inventories"), &MWEffectCache::effects);
    ClassDB::bind_method(D_METHOD("invalidate", "sid"), &MWEffectCache::invalidate);
    ClassDB::bind_method(D_METHOD("flag", "sid", "which"), &MWEffectCache::flag);
    ClassDB::bind_method(D_METHOD("set_flag", "sid", "which", "v"), &MWEffectCache::set_flag);
}

std::string MWEffectCache::key_of(const String &sid) {
    // skrót jednoznaczny: znaki UTF-32 napisu (sid jest prawie zawsze ASCII)
    const char32_t *c = sid.ptr();
    const int64_t n = sid.length();
    std::string s;
    s.reserve(size_t(n));
    for (int64_t i = 0; i < n; ++i) {
        const char32_t x = c[i];
        if (x < 128)
            s.push_back(char(x));
        else
            for (int b = 0; b < 4; ++b)
                s.push_back(char((x >> (8 * b)) | 0x80));
    }
    return s;
}

Dictionary MWEffectCache::effects(const Dictionary &f, const Dictionary &actors, const Dictionary &inventories) {
    static const StringName s_sid("sid"), s_kind("kind"), s_base("base"), s_rec("rec"), s_spells("spells"), s_active("active_spells");
    static const Variant names[PARTS] = { StringName("spells"), StringName("spell_store"), s_active, StringName("effect_base"),
        StringName("effect_left"), StringName("equip_override"), StringName("werewolf"), StringName("dead"), StringName("skills"),
        StringName("item_fx") };
    const String sid = f.get(s_sid, String());
    const std::string k = key_of(sid);
    const Variant st = actors.get(sid, Variant());
    const bool has = st.get_type() == Variant::DICTIONARY;
    const Dictionary sd = has ? Dictionary(st) : Dictionary();
    const Variant inv = inventories.get(sid, Variant());
    const uint64_t frame = Engine::get_singleton()->get_process_frames();
    auto it = memo.find(k);
    if (it != memo.end()) {
        Memo &m = it->second;
        // w tej samej klatce wpis jest ważny, póki działające czary i ekwipunek (zmieniane w miejscu) są te same
        if (m.frame == frame && (has ? sd.get(s_active, Variant()) : Variant()) == m.part[2] && inv == m.inv)
            return m.fx;
        bool same = m.has_state == has && inv == m.inv && Variant(f.get(s_kind, Variant())) == m.kind && Variant(f.get(s_base, Variant())) == m.base;
        for (int i = 0; same && has && i < PARTS; ++i)
            same = sd.get(names[i], Variant()) == m.part[i];
        if (same && has)
            same = Dictionary(f.get(s_rec, Dictionary())).get(s_spells, Variant()) == m.own;
        if (same) {
            m.frame = frame;
            return m.fx;
        }
    }
    Object *magic = ObjectDB::get_instance(magic_id);
    ERR_FAIL_NULL_V(magic, Dictionary());
    const Dictionary fx = magic->call("_effects_impl", f);
    if (sid.is_empty())
        return fx;
    if (memo.size() > 2048)
        memo.clear();
    // klucz sprzed przeliczenia zapamiętany w kopii (dane zmieniane w miejscu)
    auto copy = [](const Variant &v) -> Variant {
        if (v.get_type() == Variant::DICTIONARY)
            return Dictionary(v).duplicate(true);
        if (v.get_type() == Variant::ARRAY)
            return Array(v).duplicate(true);
        return v;
    };
    Memo &m = memo[k];
    m.kind = f.get(s_kind, Variant());
    m.base = f.get(s_base, Variant());
    m.has_state = has;
    m.inv = copy(inv);
    for (int i = 0; i < PARTS; ++i)
        m.part[i] = has ? copy(sd.get(names[i], Variant())) : Variant();
    m.own = has ? copy(Dictionary(f.get(s_rec, Dictionary())).get(s_spells, Variant())) : Variant();
    m.fx = fx;
    m.flags[0] = m.flags[1] = -1;
    m.frame = frame;
    return fx;
}

void MWEffectCache::invalidate(const String &sid) {
    if (sid.is_empty())
        memo.clear();
    else
        memo.erase(key_of(sid));
}

int MWEffectCache::flag(const String &sid, int which) const {
    auto it = memo.find(key_of(sid));
    return it == memo.end() ? -1 : it->second.flags[which & 1];
}

void MWEffectCache::set_flag(const String &sid, int which, bool v) {
    auto it = memo.find(key_of(sid));
    if (it != memo.end())
        it->second.flags[which & 1] = v ? 1 : 0;
}
}
