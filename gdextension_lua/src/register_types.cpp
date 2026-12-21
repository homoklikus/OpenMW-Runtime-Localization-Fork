#include "mw_lua_runtime.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/classes/engine.hpp>

#include <chrono>
#include <cstdio>
#include <thread>
#include <unistd.h>

using namespace godot;

void initialize_mw_lua(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
    GDREGISTER_CLASS(mwlua::MWLuaRuntime);
}

// Godot 4.8, sterownik Wayland: WaylandThread::destroy ustawia thread_done i wykonuje wl_display_roundtrip, po czym
// czeka na wątek „Wayland Events”. Jeśli ten wątek wejdzie do poll() dopiero po roundtripie (nie było jeszcze
// w poll), nic go już nie budzi i proces wisi w pthread_join po zakończeniu gry (zdiagnozowane gdb na RTX 5090:
// wątek główny czeka na tid wątku „Wayland Events”, a ten w poll(fd, -1)). Błędu silnika nie da się naprawić
// z rozszerzenia; po rozpoczęciu zamykania (deinicjalizacja poziomu SCENE – stan gry jest już zapisany) wątek
// strażnika kończy proces z kodem 3, jeśli zamykanie trwa dłużej niż 8 s, i wypisuje znacznik
// MWGODOT_EXIT_WATCHDOG (testy traktują go jako błąd). Tylko przy sterowniku Wayland.
void uninitialize_mw_lua(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
    // DisplayServer spoza profilu klas godot-cpp – przez singleton silnika
    Object* ds = Engine::get_singleton() != nullptr ? Engine::get_singleton()->get_singleton("DisplayServer") : nullptr;
    if (ds == nullptr || String(ds->call("get_name")) != String("Wayland"))
        return;
    // kod wyjścia gry nie jest dostępny przez godot-cpp; wymuszone zakończenie zawsze z kodem 3 (nie 0 – testy
    // i launcher widzą, że zamknięcie nie było czyste)
    const int code = 3;
    std::thread([code]() {
        std::this_thread::sleep_for(std::chrono::seconds(8));
        std::fprintf(stderr,
            "MWGODOT_EXIT_WATCHDOG zamykanie silnika trwa > 8 s (Godot 4.8 Wayland: wątek \"Wayland Events\" "
            "w poll po wl_display_roundtrip) - wymuszone zakończenie z kodem %d\n", code);
        std::fflush(stderr);
        std::fflush(stdout);
        _exit(code);
    }).detach();
}

extern "C" GDExtensionBool GDE_EXPORT mw_lua_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
    const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization* r_initialization)
{
    GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
    init_obj.register_initializer(initialize_mw_lua);
    init_obj.register_terminator(uninitialize_mw_lua);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init_obj.init();
}
