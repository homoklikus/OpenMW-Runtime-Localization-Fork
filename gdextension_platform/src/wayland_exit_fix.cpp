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
// Drugi wariant (wątek zdarzeń zakończony, wątek główny w poll roundtripu) – patrz send_display_sync niżej.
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

// Drugi wariant zawieszenia (etap 11B, RTX 5090: 1 na ~15 zamknięć po wybudzeniu): wątek zdarzeń przed wyjściem
// rozdzielił odpowiedź wl_display.sync z wl_display_roundtrip wątku głównego (ustawił jego „done”), a wątek główny
// czeka już w poll() na gnieździe, na którym nic więcej nie przyjdzie (wl_display_poll ponawia poll po EINTR, więc
// sygnał nie pomaga). Obejście: gdy wątek zdarzeń już nie istnieje, a wątek główny od ≥ 1 s czeka w poll i gniazdo
// wyświetlacza jest nadal otwarte (ten sam i-węzeł co przy uzbrojeniu – wl_display_disconnect jeszcze nie nastąpił),
// wątek pomocniczy wysyła drugie wl_display.sync: odpowiedź budzi poll wątku głównego, roundtrip kończy się
// (jego „done” jest już ustawione), a zdarzenie wywołania zwrotnego bez obsługi libwayland pomija.
void* g_display = nullptr;
int g_display_fd = -1;
unsigned long long g_display_ino = 0;

unsigned long long fd_inode(int fd)
{
    if (fd < 0)
        return 0;
    char path[64], link[128] = {0};
    std::snprintf(path, sizeof(path), "/proc/self/fd/%d", fd);
    const ssize_t n = readlink(path, link, sizeof(link) - 1);
    if (n <= 0)
        return 0;
    unsigned long long ino = 0;
    if (std::sscanf(link, "socket:[%llu]", &ino) != 1)
        return 0;
    return ino;
}

long task_syscall(pid_t tid)
{
    char path[64];
    std::snprintf(path, sizeof(path), "/proc/self/task/%d/syscall", (int)tid);
    long nr = -1;
    if (FILE* f = std::fopen(path, "r")) {
        if (std::fscanf(f, "%ld", &nr) != 1)
            nr = -1;
        std::fclose(f);
    }
    return nr;
}

// wl_display.sync (opcode 0) i wl_display_flush przez symbole załadowanej już libwayland-client (Godot ładuje ją
// dynamicznie); false – brak symboli.
bool send_display_sync()
{
    void* lib = dlopen("libwayland-client.so.0", RTLD_NOW | RTLD_NOLOAD);
    if (lib == nullptr || g_display == nullptr)
        return false;
    using marshal_ctor_t = void* (*)(void*, uint32_t, const void*, ...);
    using flush_t = int (*)(void*);
    auto ctor = reinterpret_cast<marshal_ctor_t>(dlsym(lib, "wl_proxy_marshal_constructor"));
    auto flush = reinterpret_cast<flush_t>(dlsym(lib, "wl_display_flush"));
    const void* cb_iface = dlsym(lib, "wl_callback_interface");
    if (ctor == nullptr || flush == nullptr || cb_iface == nullptr)
        return false;
    ctor(g_display, 0u, cb_iface, nullptr);
    flush(g_display);
    return true;
}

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
        char wchan[64] = {0};
        std::snprintf(path, sizeof(path), "/proc/self/task/%s/wchan", e->d_name);
        if (FILE* f = std::fopen(path, "r")) {
            if (std::fgets(wchan, sizeof(wchan), f) == nullptr)
                wchan[0] = 0;
            std::fclose(f);
        }
        std::fprintf(stderr, "MWGODOT_EXIT_THREAD %s %s syscall=%s wchan=%s\n", e->d_name, comm, sc, wchan);
    }
    closedir(d);
}

// Kod tej biblioteki pozostaje w pamięci do końca procesu (wątek pomocniczy i obsługa sygnału przeżywają
// deinicjalizację rozszerzeń; dlclose przy zamykaniu silnika byłby dla nich use-after-unmap).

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

// Kod obsługi musi przetrwać wyładowanie rozszerzeń (wspólne dla obu obejść).
bool pin_library()
{
    Dl_info info = {};
    if (dladdr(reinterpret_cast<void*>(&wake_handler), &info) == 0 || info.dli_fname == nullptr)
        return false;
    return dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD | RTLD_NODELETE) != nullptr;
}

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
    // wl_display* (DisplayServer::window_get_native_handle(DISPLAY_HANDLE)) i i-węzeł jego gniazda
    if (Object* ds = Engine::get_singleton()->get_singleton("DisplayServer")) {
        g_display = reinterpret_cast<void*>((intptr_t)(int64_t)ds->call("window_get_native_handle", 0, 0));
        if (g_display != nullptr) {
            void* lib = dlopen("libwayland-client.so.0", RTLD_NOW | RTLD_NOLOAD);
            using get_fd_t = int (*)(void*);
            auto get_fd = lib != nullptr ? reinterpret_cast<get_fd_t>(dlsym(lib, "wl_display_get_fd")) : nullptr;
            g_display_fd = get_fd != nullptr ? get_fd(g_display) : -1;
            g_display_ino = fd_inode(g_display_fd);
        }
    }
    const pid_t pid = getpid();
    std::thread([pid, sig]() {
        int wakes = 0;
        for (int i = 0; i < 80; i++) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            const WaylandThreadState st = wayland_thread_state();
            // wątek zdarzeń zakończony – pthread_join w WaylandThread::destroy wrócił, błąd Wayland nie wystąpi.
            // Dalsze zamykanie silnika (pula wątków, serwery) zwykle trwa ułamek sekundy; strażnik drugiego etapu
            // (etap 11B: jedno zawieszenie po wybudzeniu w przebiegu RTX) – po 30 s od deinicjalizacji stan
            // wątków na stderr i kod 3 zamiast zawieszenia do zewnętrznego limitu czasu.
            if (st.tid == 0) {
                int main_in_poll = 0;
                int kicks = 0;
                for (int j = i + 1; j < 300; j++) {
                    std::this_thread::sleep_for(std::chrono::milliseconds(100));
                    main_in_poll = is_poll_syscall(task_syscall(pid)) ? main_in_poll + 1 : 0;
                    if (main_in_poll >= 10 && kicks < 3 && g_display_ino != 0 && fd_inode(g_display_fd) == g_display_ino) {
                        if (send_display_sync()) {
                            kicks++;
                            std::fprintf(stderr, "MWGODOT_WAYLAND_SYNC_KICK %d (%d ms po deinicjalizacji)\n", kicks, (j + 1) * 100);
                            std::fflush(stderr);
                        }
                        main_in_poll = 0;
                    }
                }
                std::fprintf(stderr,
                    "MWGODOT_EXIT_WATCHDOG zamykanie silnika trwa > 30 s po zakonczeniu watku \"Wayland Events\""
                    " (wybudzenia: %d) - wymuszone zakonczenie z kodem 3\n", wakes);
                dump_threads();
                std::fflush(stderr);
                std::fflush(stdout);
                _exit(3);
            }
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
