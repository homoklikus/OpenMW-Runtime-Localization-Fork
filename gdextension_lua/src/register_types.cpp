#include "mw_lua_runtime.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/classes/engine.hpp>

#include <chrono>
#include <cstdio>
#include <thread>
#include <unistd.h>

#if defined(__linux__)
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <signal.h>
#include <sys/syscall.h>
#endif

using namespace godot;

void initialize_mw_lua(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
    GDREGISTER_CLASS(mwlua::MWLuaRuntime);
}

#if defined(__linux__)
// Godot 4.8, sterownik Wayland: WaylandThread::destroy ustawia thread_done i wykonuje wl_display_roundtrip, po czym
// czeka na wątek „Wayland Events”. Jeśli ten wątek wejdzie do poll(fd, -1) dopiero po roundtripie, nic go już nie
// budzi i proces wisi w pthread_join (zdiagnozowane gdb na RTX 5090: wątek główny czeka na tid wątku
// „Wayland Events”, a ten w poll). Pętla wątku po każdym powrocie z poll sprawdza thread_done, więc wystarczy
// przerwać poll sygnałem (poll nie jest wznawiany po obsłudze sygnału – EINTR, także z SA_RESTART). Po rozpoczęciu
// zamykania (deinicjalizacja poziomu SCENE) wątek pomocniczy co 100 ms wysyła sygnał z pustą obsługą do wątku
// „Wayland Events”, gdy ten czeka w poll. Przerwanie poll przed ustawieniem thread_done jest nieszkodliwe: pętla
// czyta zdarzenia (EAGAIN → 0) i wraca do poll – jak przy każdym zdarzeniu. Gdyby mimo to zamykanie trwało
// > 8 s, strażnik kończy proces kodem 3 ze znacznikiem MWGODOT_EXIT_WATCHDOG (testy traktują go jako błąd).
namespace {

void mw_wake_handler(int) {}

int mw_wake_signal() { return SIGRTMIN + 7; }

// tid wątku „Wayland Events” czekającego w poll/ppoll (0 – brak)
pid_t mw_wayland_thread_in_poll()
{
    DIR* d = opendir("/proc/self/task");
    if (d == nullptr)
        return 0;
    pid_t found = 0;
    while (dirent* e = readdir(d)) {
        if (e->d_name[0] < '0' || e->d_name[0] > '9')
            continue;
        char path[320];
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/comm", e->d_name);
        char comm[32] = {0};
        FILE* f = std::fopen(path, "r");
        if (f == nullptr)
            continue;
        const bool ok = std::fgets(comm, sizeof(comm), f) != nullptr;
        std::fclose(f);
        if (!ok || std::strncmp(comm, "Wayland Events", 14) != 0)
            continue;
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/syscall", e->d_name);
        long nr = -1;
        f = std::fopen(path, "r");
        if (f != nullptr) {
            if (std::fscanf(f, "%ld", &nr) != 1)
                nr = -1;
            std::fclose(f);
        }
        // x86_64: poll = 7, ppoll = 271; inne architektury / brak dostępu do syscall – sygnał i tak bezpieczny
#if defined(__x86_64__)
        if (nr != -1 && nr != 7 && nr != 271)
            continue;
#endif
        found = (pid_t)std::atol(e->d_name);
        break;
    }
    closedir(d);
    return found;
}

} // namespace
#endif

void uninitialize_mw_lua(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
#if defined(__linux__)
    // DisplayServer spoza profilu klas godot-cpp – przez singleton silnika
    Object* ds = Engine::get_singleton() != nullptr ? Engine::get_singleton()->get_singleton("DisplayServer") : nullptr;
    if (ds == nullptr || String(ds->call("get_name")) != String("Wayland"))
        return;
    // obsługa sygnału budzącego tylko gdy nikt inny go nie używa (domyślna akcja sygnałów RT kończy proces)
    struct sigaction old = {};
    if (sigaction(mw_wake_signal(), nullptr, &old) != 0 || old.sa_handler != SIG_DFL || (old.sa_flags & SA_SIGINFO))
        return;
    struct sigaction sa = {};
    sa.sa_handler = mw_wake_handler;
    sigemptyset(&sa.sa_mask);
    if (sigaction(mw_wake_signal(), &sa, nullptr) != 0)
        return;
    const pid_t pid = getpid();
    std::thread([pid]() {
        int wakes = 0;
        for (int i = 0; i < 80; i++) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            const pid_t tid = mw_wayland_thread_in_poll();
            if (tid != 0 && syscall(SYS_tgkill, pid, tid, mw_wake_signal()) == 0) {
                if (++wakes <= 3) {
                    std::fprintf(stderr, "MWGODOT_WAYLAND_WAKE %d (%d ms po deinicjalizacji)\n", wakes, (i + 1) * 100);
                    std::fflush(stderr);
                }
            }
        }
        // kod wyjścia gry nie jest dostępny przez godot-cpp; wymuszone zakończenie zawsze z kodem 3
        std::fprintf(stderr,
            "MWGODOT_EXIT_WATCHDOG zamykanie silnika trwa > 8 s (Godot 4.8 Wayland, wybudzenia watku "
            "\"Wayland Events\": %d) - wymuszone zakonczenie z kodem 3\n", wakes);
        std::fflush(stderr);
        std::fflush(stdout);
        _exit(3);
    }).detach();
#endif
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
