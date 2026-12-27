#include "script_program.h"
#include "actor_body.h"

#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;
namespace mwgodot {

namespace {
constexpr int MAX_LOOP = 10000; // MWScripts.MAX_LOOP
struct Names {
    StringName stop = "stop", failed = "failed", key = "key", node = "node", call = "_callk", eval = "_eval", assign = "_assign",
               menu = "_menu_mode", interior = "_in_interior", weather = "_c_weather", rotate = "_c_rotate",
               play = "_c_play", get_global = "get_global", loop_limit = "_loop_limit";
};
const Names &N() {
    static const Names *n = memnew(Names); // nie zwalniane: StringName po zamknięciu Godota są już niedostępne
    return *n;
}
inline double to_num(const Variant &v) {
    switch (v.get_type()) {
        case Variant::FLOAT:
        case Variant::INT:
        case Variant::BOOL:
            return double(v);
        case Variant::STRING:
        case Variant::STRING_NAME:
            return String(v).to_float();
        default:
            return 0.0;
    }
}
}

void ScriptEnv::fetch(Object *s) {
    scripts = s;
    const Dictionary d = s->call("_script_env");
    locals = d["locals"];
    globals = d["globals"];
    journal = d["journal"];
    delta = d["delta"];
    cell_changed = d["cell_changed"];
    Object *p = d["player"];
    player = p != nullptr ? uint64_t(p->get_instance_id()) : 0;
    after_call();
}

// --- budowa -------------------------------------------------------------------------------------------------------

struct MWScriptProgram::Builder {
    MWScriptProgram &p;
    Object *scripts;
    Dictionary locals;

    int add(Item it) {
        p.items.push_back(it);
        return int(p.items.size()) - 1;
    }
    static String word(const Array &e, int i) { return e.size() > i ? String(e[i]) : String(); }
    static String text(const Variant &e) { // argument „id” albo "napis" – małe litery, inaczej pusty
        const Array a = e;
        const String t = word(a, 0);
        return t == "id" || t == "str" ? String(a[1]).to_lower() : String();
    }
    static bool is_text(const Variant &e) {
        if (e.get_type() != Variant::ARRAY)
            return false;
        const String t = word(e, 0);
        return t == "id" || t == "str";
    }
    // 1 – zmienna lokalna, 2 – globalna, 0 – żadna
    int kind(const String &name) const {
        const String k = name.to_lower();
        if (!String(locals.get(k, "")).is_empty())
            return 1;
        return Dictionary(scripts->call("_global_rec", k)).is_empty() ? 0 : 2;
    }
    // argument, który interpreter liczy tak samo jak tutaj (nieznana nazwa dałaby tam wartość domyślną)
    bool simple(const Variant &v) const {
        if (v.get_type() != Variant::ARRAY)
            return false;
        const Array e = v;
        const String t = word(e, 0);
        return t == "num" || t == "neg" || t == "bin" || (t == "id" && kind(e[1]) != 0);
    }
    int eval(const Array &e, Op op = EVAL) {
        Item it{ op };
        it.node = e;
        return add(it);
    }

    int number(const Array &e) {
        const String t = word(e, 0);
        if (t == "num") {
            Item it{ NUM };
            it.num = e[1];
            return add(it);
        }
        if (t == "id") {
            const String k = String(e[1]).to_lower();
            const int kd = kind(k);
            if (kd == 1) {
                p.uses_locals = true;
                Item it{ LOCAL };
                it.name = k;
                return add(it);
            }
            if (kd == 2) {
                // GameHour i DaysPassed to stan zegara gry (MWScripts.get_global); reszta – magazyn zmiennych, wartość początkowa z rekordu
                Item it{ k == "gamehour" || k == "dayspassed" ? GLOBAL_CALL : GLOBAL };
                it.name = k;
                it.num = to_num(Dictionary(scripts->call("_global_rec", k)).get("value", 0.0));
                return add(it);
            }
            return eval(e);
        }
        if (t == "call" && e.size() > 2 && e[1].get_type() == Variant::NIL) {
            const String f = e[2];
            const Array a = e.size() > 3 && e[3].get_type() == Variant::ARRAY ? Array(e[3]) : Array();
            if (f == "menumode")
                return add({ MENU });
            if (f == "getinterior")
                return add({ INTERIOR });
            if (f == "getsecondspassed")
                return add({ DELTA });
            if (f == "getcurrentweather")
                return add({ WEATHER });
            if (f == "cellchanged")
                return add({ CELL });
            if (f == "getdistance" && a.size() == 1 && is_text(a[0]) && text(a[0]) == "player")
                return eval(e, DIST);
            if (f == "random" && a.size() == 1 && simple(a[0])) {
                Item it{ RANDOM };
                it.a = number(a[0]);
                return add(it);
            }
            if (f == "getjournalindex" && a.size() == 1 && is_text(a[0])) {
                Item it{ JOURNAL };
                it.name = text(a[0]);
                return add(it);
            }
            return eval(e);
        }
        if (t == "neg") {
            Item it{ NEG };
            it.a = number(e[1]);
            return add(it);
        }
        if (t == "bin") {
            static const char *ops[] = { "+", "-", "*", "/", "==", "!=", "<", "<=", ">", ">=" };
            const String o = e[1];
            for (int i = 0; i < 10; ++i)
                if (o == ops[i]) {
                    Item it{ Op(ADD + i) };
                    it.a = number(e[2]);
                    it.b = number(e[3]);
                    return add(it);
                }
            return add({ NUM });
        }
        return eval(e);
    }
    // warunek (MWScripts._truthy): liczba ≠ 0, a wynik tekstowy – niepusty
    int condition(const Array &e) {
        const String t = word(e, 0);
        if (t == "num" || t == "neg" || t == "bin" || (t == "id" && kind(e[1]) != 0) || t == "member")
            return number(e);
        const size_t before = p.items.size();
        const int i = number(e);
        if (p.items[i].op != EVAL)
            return i;
        p.items.resize(before);
        return eval(e, TRUTHY);
    }

    int body(const Array &list) {
        std::vector<int> out;
        for (int64_t i = 0; i < list.size(); ++i) {
            const Array st = list[i];
            const String t = word(st, 0);
            if (t == "set") {
                const Array target = st[1];
                const String k = String(target[1]).to_lower();
                const String type = word(target, 0) == "id" ? String(locals.get(k, "")) : String();
                Item it{ type.is_empty() ? ASSIGN : (type == "float" ? SET_LOCAL : SET_LOCAL_INT) };
                it.a = number(st[2]);
                if (type.is_empty())
                    it.node = target;
                else {
                    it.name = k;
                    p.uses_locals = true;
                }
                out.push_back(add(it));
            } else if (t == "if") {
                std::vector<Branch> br;
                const Array bs = st[1];
                for (int64_t j = 0; j < bs.size(); ++j) {
                    const Array b = bs[j];
                    const int c = condition(b[0]);
                    br.push_back({ c, body(b[1]) });
                }
                if (st.size() > 2 && st[2].get_type() == Variant::ARRAY && !Array(st[2]).is_empty())
                    br.push_back({ -1, body(st[2]) });
                Item it{ IF };
                p.branches.push_back(br);
                it.a = int(p.branches.size()) - 1;
                out.push_back(add(it));
            } else if (t == "while") {
                Item it{ WHILE };
                it.a = condition(st[1]);
                it.b = body(st[2]);
                out.push_back(add(it));
            } else if (t == "return") {
                out.push_back(add({ RETURN }));
                break;
            } else if (t == "call") {
                const Array a = st.size() > 3 && st[3].get_type() == Variant::ARRAY ? Array(st[3]) : Array();
                const String f = word(st, 2);
                const bool own = st[1].get_type() == Variant::NIL;
                if (own && f == "dontsaveobject")
                    continue;
                Item it{ CALL };
                it.node = st;
                if (own && f == "rotate" && a.size() == 2 && is_text(a[0]) && simple(a[1])) {
                    it.op = ROTATE;
                    it.name = text(a[0]);
                    it.a = number(a[1]);
                } else if (own && f == "playgroup" && (a.size() == 1 || a.size() == 2) && is_text(a[0]) && (a.size() == 1 || simple(a[1]))) {
                    it.op = PLAY;
                    it.name = text(a[0]);
                    it.a = a.size() == 2 ? number(a[1]) : -1;
                }
                out.push_back(add(it));
            }
        }
        p.blocks.push_back(out);
        return int(p.blocks.size()) - 1;
    }
};

Ref<MWScriptProgram> MWScriptProgram::build(Object *scripts, const String &id, const Dictionary &rec) {
    ERR_FAIL_NULL_V(scripts, Ref<MWScriptProgram>());
    Ref<MWScriptProgram> p;
    p.instantiate();
    p->id = id;
    p->scripts_id = scripts->get_instance_id();
    const Variant b = rec.get("body", Variant());
    Builder w{ **p, scripts, rec.get("locals", Dictionary()) };
    p->main_block = w.body(b.get_type() == Variant::ARRAY ? Array(b) : Array());
    return p;
}

// --- wykonanie ----------------------------------------------------------------------------------------------------

// Po wywołaniu funkcji gry: mogła przerwać skrypt (błąd, StopScript) i zmienić stan gry.
void MWScriptProgram::called(Run &r) {
    r.env.after_call();
    r.stop = r.by_call = bool(r.c->get(N().stop));
}

double MWScriptProgram::value(int i, Run &r) {
    const Item &e = items[i];
    ScriptEnv &env = r.env;
    switch (e.op) {
        case NUM:
            return e.num;
        case LOCAL:
            return to_num(r.locals.get(e.name, 0.0));
        case GLOBAL:
            return to_num(env.globals.get(e.name, e.num));
        case GLOBAL_CALL:
            return to_num(env.scripts->call(N().get_global, e.name));
        case MENU:
            if (env.menu < 0)
                env.menu = bool(env.scripts->call(N().menu)) ? 1 : 0;
            return env.menu;
        case INTERIOR:
            if (env.interior < 0)
                env.interior = bool(env.scripts->call(N().interior)) ? 1 : 0;
            return env.interior;
        case DELTA:
            return env.delta;
        case WEATHER:
            if (std::isnan(env.weather))
                env.weather = to_num(env.scripts->call(N().weather));
            return env.weather;
        case DIST: { // GetDistance player na scenie zewnętrznej; pozostałe przypadki – interpreter
            if (env.interior < 0)
                env.interior = bool(env.scripts->call(N().interior)) ? 1 : 0;
            const Node3D *n = Object::cast_to<Node3D>(ObjectDB::get_instance(r.node));
            const Node3D *pl = Object::cast_to<Node3D>(ObjectDB::get_instance(env.player));
            if (env.interior == 0 && n != nullptr && pl != nullptr)
                return n->get_global_position().distance_to(pl->get_global_position()) * UNITS;
            const Variant v = env.scripts->call(N().eval, e.node, r.c);
            called(r);
            return to_num(v);
        }
        case CELL:
            return env.cell_changed ? 1.0 : 0.0;
        case RANDOM:
            return double(int64_t(UtilityFunctions::randi()) % MAX(int64_t(1), int64_t(value(e.a, r))));
        case JOURNAL:
            return double(int64_t(to_num(env.journal.get(e.name, 0))));
        case NEG:
            return -value(e.a, r);
        case EVAL: {
            const Variant v = env.scripts->call(N().eval, e.node, r.c);
            called(r);
            return to_num(v);
        }
        case TRUTHY: {
            const Variant v = env.scripts->call(N().eval, e.node, r.c);
            called(r);
            if (v.get_type() == Variant::FLOAT || v.get_type() == Variant::INT)
                return double(v) != 0.0 ? 1.0 : 0.0;
            return v.get_type() != Variant::NIL && !v.stringify().is_empty() ? 1.0 : 0.0;
        }
        default:
            break;
    }
    const double a = value(e.a, r), b = value(e.b, r);
    switch (e.op) {
        case ADD: return a + b;
        case SUB: return a - b;
        case MUL: return a * b;
        case DIV: return b != 0.0 ? a / b : 0.0;
        case EQ: return a == b ? 1.0 : 0.0;
        case NE: return a != b ? 1.0 : 0.0;
        case LT: return a < b ? 1.0 : 0.0;
        case LE: return a <= b ? 1.0 : 0.0;
        case GT: return a > b ? 1.0 : 0.0;
        case GE: return a >= b ? 1.0 : 0.0;
        default: return 0.0;
    }
}

void MWScriptProgram::block(int i, Run &r) {
    for (int s : blocks[i]) {
        if (r.stop)
            return;
        statement(items[s], r);
    }
}

void MWScriptProgram::statement(const Item &s, Run &r) {
    switch (s.op) {
        case SET_LOCAL:
            r.locals[s.name] = value(s.a, r);
            break;
        case SET_LOCAL_INT:
            r.locals[s.name] = double(int64_t(value(s.a, r)));
            break;
        case ASSIGN: {
            const double v = value(s.a, r);
            r.env.scripts->call(N().assign, s.node, v, r.c);
            called(r);
            break;
        }
        case IF:
            for (const Branch &b : branches[s.a])
                if (b.cond < 0 || value(b.cond, r) != 0.0) {
                    block(b.block, r);
                    break;
                }
            break;
        case WHILE:
            for (int n = 0; !r.stop && value(s.a, r) != 0.0;) {
                block(s.b, r);
                if (++n >= MAX_LOOP) {
                    r.env.scripts->call(N().loop_limit, r.c);
                    break;
                }
            }
            break;
        case RETURN:
            r.stop = true;
            break;
        case CALL:
            r.env.scripts->call(N().call, s.node, r.c);
            called(r);
            break;
        case ROTATE:
            r.env.scripts->call(N().rotate, s.node, s.name, value(s.a, r), r.c);
            r.stop = r.by_call = bool(r.c->get(N().stop)); // nie zmienia trybu menu, wnętrza ani pogody
            break;
        case PLAY:
            r.env.scripts->call(N().play, s.node, s.name, s.a < 0 ? 0.0 : value(s.a, r), r.c);
            r.stop = r.by_call = bool(r.c->get(N().stop)); // nie zmienia trybu menu, wnętrza ani pogody
            break;
        default:
            break;
    }
}

int MWScriptProgram::execute(ScriptEnv &env, Object *c, const String &key, uint64_t node) {
    Run r{ env, c, node };
    bool fresh = false;
    if (uses_locals) { // MWScripts._locals
        const Variant v = env.locals.get(key, Variant());
        if (v.get_type() == Variant::DICTIONARY)
            r.locals = v;
        else {
            env.locals[key] = r.locals;
            fresh = true;
        }
    }
    block(main_block, r);
    if (fresh && r.locals.is_empty())
        env.locals.erase(key); // sam odczyt nie zostawia pustego wpisu w stanie gry
    return r.by_call ? 1 : (r.stop ? 2 : 0);
}

void MWScriptProgram::run(Object *c) {
    ERR_FAIL_NULL(c);
    Object *s = ObjectDB::get_instance(scripts_id);
    ERR_FAIL_NULL(s);
    ScriptEnv env;
    env.fetch(s);
    const Object *n = c->get(N().node);
    if (execute(env, c, c->get(N().key), n != nullptr ? uint64_t(n->get_instance_id()) : 0) == 2)
        c->set(N().stop, true);
}

void MWScriptProgram::_bind_methods() {
    ClassDB::bind_static_method("MWScriptProgram", D_METHOD("build", "scripts", "id", "rec"), &MWScriptProgram::build);
    ClassDB::bind_method(D_METHOD("run", "c"), &MWScriptProgram::run);
}

// --- skrypty lokalne ------------------------------------------------------------------------------------------------

void MWScriptRunner::_bind_methods() {
    ClassDB::bind_method(D_METHOD("setup", "scripts"), &MWScriptRunner::setup);
    ClassDB::bind_method(D_METHOD("set_entries", "list"), &MWScriptRunner::set_entries);
    ClassDB::bind_method(D_METHOD("size"), &MWScriptRunner::size);
    ClassDB::bind_method(D_METHOD("run", "inactive", "timed"), &MWScriptRunner::run);
    ClassDB::bind_method(D_METHOD("take_times"), &MWScriptRunner::take_times);
}

void MWScriptRunner::set_entries(const Array &list) {
    entries.clear();
    entries.reserve(size_t(list.size()));
    for (int64_t i = 0; i < list.size(); ++i) {
        const Array a = list[i];
        Entry e;
        e.ctx = a[0];
        e.inactive_key = a[1];
        e.script = a[2];
        e.sid = a[3];
        const Object *n = a[4];
        e.node = n != nullptr ? uint64_t(n->get_instance_id()) : 0;
        entries.push_back(e);
    }
}

void MWScriptRunner::run(const Dictionary &inactive, bool timed) {
    Object *s = ObjectDB::get_instance(scripts_id);
    ERR_FAIL_NULL(s);
    ScriptEnv env;
    env.fetch(s);
    Time *clock = Time::get_singleton();
    for (size_t i = 0; i < entries.size(); ++i) {
        if (ObjectDB::get_instance(entries[i].node) == nullptr)
            continue;
        if (!inactive.is_empty() && inactive.has(entries[i].inactive_key))
            continue;
        const uint64_t t0 = timed ? clock->get_ticks_usec() : 0;
        Entry e = entries[i]; // skrypt może zmienić listę wpisów
        Object *c = e.ctx;
        bool check = true;
        if (e.program.is_valid())
            check = e.program->execute(env, c, e.sid, e.node) == 1;
        else {
            const Variant p = s->call("_run_first", c); // sprawdzenie skryptu, budowa programu i pierwsze wykonanie
            if (i < entries.size() && entries[i].node == e.node)
                entries[i].program = p;
            env.after_call();
        }
        if (check) { // przerwany przez funkcję gry (błąd albo StopScript)
            if (bool(c->get(N().failed)))
                s->call("_entry_failed", c, e.inactive_key);
            c->set(N().stop, false);
        }
        if (timed)
            times[e.script] = int64_t(times.get(e.script, 0)) + int64_t(clock->get_ticks_usec() - t0);
    }
}

Dictionary MWScriptRunner::take_times() {
    const Dictionary t = times;
    times = Dictionary();
    return t;
}
}
