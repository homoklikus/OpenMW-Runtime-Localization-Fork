// MWScript wykonywany co klatkę (etap 12; wcześniej tłumaczony na GDScript – mw_script_compile.gd). Drzewo składni z konwertera jest raz
// zamieniane na zwarty zapis i liczone tutaj; funkcje gry, zmienne innych obiektów i nietypowe wyrażenia wykonuje nadal interpreter
// (MWScripts._call, _eval, _assign) na tych samych węzłach. Kolejność obliczeń, obcinanie zmiennych short/long i przerwanie po błędzie
// (c.stop) jak w interpreterze – porównanie: tests/test_script_compile.gd, tests/test_script_live.gd.
#pragma once
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include <vector>

namespace mwgodot {

// Dane jednego przebiegu skryptów (MWScripts._script_env); odświeżane po wywołaniu funkcji gry, która mogła je zmienić.
struct ScriptEnv {
    uint64_t scripts_id = 0;
    godot::Object *scripts = nullptr;
    godot::Dictionary locals, globals, journal;
    double delta = 0;
    bool cell_changed = false;
    uint64_t player = 0;
    int menu = -1, interior = -1;
    double weather = NAN;
    void fetch(godot::Object *s);
    void after_call() {
        menu = interior = -1;
        weather = NAN;
    }
};

class MWScriptProgram : public godot::RefCounted {
    GDCLASS(MWScriptProgram, godot::RefCounted)
public:
    static godot::Ref<MWScriptProgram> build(godot::Object *scripts, const godot::String &id, const godot::Dictionary &rec);
    void run(godot::Object *c); // pojedynczo (testy, skrypty globalne i przedmiotów)
    // → bit 1: c.stop ustawione przez funkcję gry, bit 2: „return”
    int execute(ScriptEnv &env, godot::Object *c, const godot::String &key, uint64_t node);

protected:
    static void _bind_methods();

private:
    enum Op : uint8_t {
        // wyrażenia (float)
        NUM, LOCAL, GLOBAL, GLOBAL_CALL, MENU, INTERIOR, DELTA, WEATHER, DIST, CELL, RANDOM, JOURNAL, NEG,
        ADD, SUB, MUL, DIV, EQ, NE, LT, LE, GT, GE, EVAL, TRUTHY,
        // instrukcje
        SET_LOCAL, SET_LOCAL_INT, ASSIGN, IF, WHILE, RETURN, CALL, ROTATE, PLAY
    };
    struct Item {
        Op op;
        int a = -1, b = -1; // podwyrażenia; dla bloków: indeks w blocks
        double num = 0;
        godot::Variant name, node; // klucz zmiennej; węzeł składni dla interpretera
    };
    struct Branch {
        int cond;
        int block;
    };
    std::vector<Item> items;
    std::vector<std::vector<int>> blocks;
    std::vector<std::vector<Branch>> branches;
    int main_block = -1;
    bool uses_locals = false;
    godot::String id;
    uint64_t scripts_id = 0;

    // budowa
    struct Builder;
    // wykonanie
    struct Run {
        ScriptEnv &env;
        godot::Object *c;
        uint64_t node;
        godot::Dictionary locals;
        bool stop = false, by_call = false;
    };
    double value(int i, Run &r);
    void block(int i, Run &r);
    void statement(const Item &s, Run &r);
    static void called(Run &r);
};

// Skrypty lokalne obiektów (Engine::frame: LocalScripts) – pętla po wszystkich wpisach jednego przebiegu.
class MWScriptRunner : public godot::RefCounted {
    GDCLASS(MWScriptRunner, godot::RefCounted)
public:
    void setup(godot::Object *scripts) { scripts_id = scripts->get_instance_id(); }
    // wpisy: [Ctx, klucz „skrypt|sid” (nieaktywne), id skryptu, sid, węzeł]
    void set_entries(const godot::Array &list);
    int size() const { return int(entries.size()); }
    void run(const godot::Dictionary &inactive, bool timed);
    godot::Dictionary take_times();

protected:
    static void _bind_methods();

private:
    struct Entry {
        godot::Variant ctx, inactive_key;
        godot::String script, sid;
        uint64_t node = 0;
        godot::Ref<MWScriptProgram> program;
    };
    std::vector<Entry> entries;
    uint64_t scripts_id = 0;
    godot::Dictionary times;
};
}
