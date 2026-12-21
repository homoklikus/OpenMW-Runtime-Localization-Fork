// Obejście błędu Godota 4.8 (Linux, sterownik Wayland): zawieszenie procesu przy zamykaniu.
//
// WaylandThread::destroy() (platform/linuxbsd/wayland/wayland_thread.cpp) ustawia thread_data.thread_done, wykonuje
// wl_display_roundtrip() i czeka (pthread_join) na wątek „Wayland Events”. Roundtrip w wątku głównym sam czyta
// odpowiedź z gniazda; jeśli wątek zdarzeń wchodzi do poll(fd, -1) dopiero po tym, nic już na gnieździe nie
// przychodzi i oba wątki czekają w nieskończoność (zdiagnozowane gdb na RTX 5090, odtworzone na pustym projekcie
// bez rozszerzeń – docs/GODOT-ZGLOSZENIE-WAYLAND-EXIT.md).
//
// Pętla wątku zdarzeń po każdym powrocie z poll() sprawdza thread_done. Obejście przerywa poll() sygnałem: przy
// deinicjalizacji poziomu SCENE (gra już zapisana, okno istnieje) wątek pomocniczy co 100 ms sprawdza w
// /proc/self/task, czy wątek „Wayland Events” czeka w poll/ppoll, i wysyła mu (tgkill) sygnał czasu rzeczywistego
// z pustą obsługą. poll() nie jest wznawiany po obsłudze sygnału (EINTR także przy SA_RESTART); pozostałe
// wywołania systemowe tego wątku są wznawiane (SA_RESTART), a libwayland ponawia sendmsg/recvmsg po EINTR.
// Przerwanie poll() przed ustawieniem thread_done jest nieszkodliwe: wl_display_read_events bez danych → EAGAIN → 0,
// pętla wraca do poll() – tak samo jak po każdym zdarzeniu.
//
// Zakres (wszystkie warunki naraz, inaczej nic nie jest instalowane):
//  * Linux; Godot 4.8.x (Engine::get_version_info) – inne wersje nie są objęte, bo nie zweryfikowano ich kodu;
//  * DisplayServer „Wayland” (X11, headless – bez zmian); nie w edytorze;
//  * MWGODOT_WAYLAND_EXIT_FIX różne od „0” (wyłącznik);
//  * biblioteka przypięta w pamięci (dlopen RTLD_NODELETE) – kod obsługi sygnału i wątku pomocniczego nie może
//    zniknąć przy wyładowaniu rozszerzeń w trakcie zamykania silnika;
//  * wolny sygnał RT (obsługa domyślna, nikt go nie używa) – inaczej obejście się nie włącza.
// Gdyby zamykanie mimo to trwało > 8 s, proces kończy się kodem 3 ze znacznikiem MWGODOT_EXIT_WATCHDOG – testy
// traktują to jako błąd, launcher widzi niezerowy kod.
#include "wayland_exit_fix.h"

#if defined(__linux__)
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <dlfcn.h>
#include <signal.h>
#include <sys/syscall.h>
#include <thread>
#include <unistd.h>

using namespace godot;

namespace mwplatform {
namespace {

int g_signal = 0;

void wake_handler(int) {}

bool is_poll_syscall(long nr)
{
#if defined(__x86_64__)
    return nr == 7 || nr == 271;          // poll, ppoll
#elif defined(__aarch64__)
    return nr == 73;                      // ppoll (aarch64 nie ma poll)
#else
    (void)nr;
    return true;                          // nieznana architektura: sygnał i tak nieszkodliwy
#endif
}

// Wątek „Wayland Events”: tid (0 – nie istnieje, czyli pthread_join w WaylandThread::destroy już się zakończył)
// i czy czeka w poll/ppoll.
struct WaylandThreadState {
    pid_t tid = 0;
    bool in_poll = false;
};

WaylandThreadState wayland_thread_state()
{
    WaylandThreadState st;
    DIR* d = opendir("/proc/self/task");
    if (d == nullptr)
        return st;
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
        st.tid = (pid_t)std::atol(e->d_name);
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/syscall", e->d_name);
        long nr = -1;
        f = std::fopen(path, "r");
        if (f != nullptr) {
            if (std::fscanf(f, "%ld", &nr) != 1)
                nr = -1;
            std::fclose(f);
        }
        st.in_poll = nr != -1 && is_poll_syscall(nr);
        break;
    }
    closedir(d);
    return st;
}

// Stan wątków procesu na stderr (diagnostyka przy zadziałaniu strażnika): tid, nazwa, numer wywołania systemowego.
void dump_threads()
{
    DIR* d = opendir("/proc/self/task");
    if (d == nullptr)
        return;
    while (dirent* e = readdir(d)) {
        if (e->d_name[0] < '0' || e->d_name[0] > '9')
            continue;
        char path[320], comm[32] = {0}, sc[64] = {0};
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/comm", e->d_name);
        if (FILE* f = std::fopen(path, "r")) {
            if (std::fgets(comm, sizeof(comm), f) == nullptr)
                comm[0] = 0;
            std::fclose(f);
        }
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/syscall", e->d_name);
        if (FILE* f = std::fopen(path, "r")) {
            if (std::fgets(sc, sizeof(sc), f) == nullptr)
                sc[0] = 0;
            std::fclose(f);
        }
        comm[std::strcspn(comm, "\n")] = 0;
        char* sp = std::strchr(sc, ' ');
        if (sp != nullptr)
            *sp = 0;
        std::fprintf(stderr, "MWGODOT_EXIT_THREAD %s %s syscall=%s\n", e->d_name, comm, sc);
    }
    closedir(d);
}

// Kod tej biblioteki pozostaje w pamięci do końca procesu (wątek pomocniczy i obsługa sygnału przeżywają
// deinicjalizację rozszerzeń; dlclose przy zamykaniu silnika byłby dla nich use-after-unmap).
bool pin_library()
{
    Dl_info info = {};
    if (dladdr(reinterpret_cast<void*>(&wake_handler), &info) == 0 || info.dli_fname == nullptr)
        return false;
    return dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD | RTLD_NODELETE) != nullptr;
}

int pick_free_rt_signal()
{
    for (int s = SIGRTMIN + 4; s <= SIGRTMAX - 4; s++) {
        struct sigaction old = {};
        if (sigaction(s, nullptr, &old) != 0)
            continue;
        if (!(old.sa_flags & SA_SIGINFO) && old.sa_handler == SIG_DFL)
            return s;
    }
    return 0;
}

} // namespace

const char* wayland_exit_fix_skip_reason()
{
    const char* env = std::getenv("MWGODOT_WAYLAND_EXIT_FIX");
    if (env != nullptr && std::strcmp(env, "0") == 0)
        return "wyłączone (MWGODOT_WAYLAND_EXIT_FIX=0)";
    Engine* eng = Engine::get_singleton();
    if (eng == nullptr)
        return "brak Engine";
    if (eng->is_editor_hint())
        return "edytor";
    const Dictionary v = eng->get_version_info();
    if (int(v.get("major", 0)) != 4 || int(v.get("minor", 0)) != 8)
        return "inna wersja Godota niż 4.8";
    Object* ds = eng->get_singleton("DisplayServer");
    if (ds == nullptr || String(ds->call("get_name")) != String("Wayland"))
        return "sterownik inny niż Wayland";
    return nullptr;
}

bool wayland_exit_fix_arm()
{
    if (g_signal != 0 || wayland_exit_fix_skip_reason() != nullptr)
        return false;
    if (!pin_library())
        return false;
    const int sig = pick_free_rt_signal();
    if (sig == 0)
        return false;
    struct sigaction sa = {};
    sa.sa_handler = wake_handler;
    sa.sa_flags = SA_RESTART;
    sigemptyset(&sa.sa_mask);
    if (sigaction(sig, &sa, nullptr) != 0)
        return false;
    g_signal = sig;
    const pid_t pid = getpid();
    std::thread([pid, sig]() {
        int wakes = 0;
        for (int i = 0; i < 80; i++) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            const WaylandThreadState st = wayland_thread_state();
            // wątek zdarzeń zakończony – pthread_join w WaylandThread::destroy wrócił, błąd nie wystąpi; dalsze
            // zamykanie silnika (np. oczekiwanie na zadania puli wątków) nie jest sprawą tego obejścia
            if (st.tid == 0)
                return;
            if (st.in_poll && syscall(SYS_tgkill, pid, st.tid, sig) == 0 && ++wakes <= 3) {
                std::fprintf(stderr, "MWGODOT_WAYLAND_WAKE %d (%d ms po deinicjalizacji)\n", wakes, (i + 1) * 100);
                std::fflush(stderr);
            }
        }
        // > 8 s, a wątek „Wayland Events” nadal istnieje (mimo wybudzeń) – zawieszenie, którego obejście nie usunęło
        std::fprintf(stderr,
            "MWGODOT_EXIT_WATCHDOG zamykanie silnika trwa > 8 s, watek \"Wayland Events\" nadal dziala (wybudzenia: %d)"
            " - wymuszone zakonczenie z kodem 3\n", wakes);
        dump_threads();
        std::fflush(stderr);
        std::fflush(stdout);
        _exit(3);
    }).detach();
    return true;
}

} // namespace mwplatform

#else

namespace mwplatform {
const char* wayland_exit_fix_skip_reason() { return "nie Linux"; }
bool wayland_exit_fix_arm() { return false; }
} // namespace mwplatform

#endif
