// Obejście błędu Godota 4.8 (rysowanie w osobnym wątku): awaria sterownika karty przy zamykaniu.
//
// RenderingServerDefault::finish() (servers/rendering/rendering_server_default.cpp) kończy wątek rysowania, ale nie oddaje
// urządzenia (RenderingDevice::render_thread_id) wątkowi głównemu. DisplayServer kasuje je potem z wątku głównego:
// RenderingDevice::finalize() odmawia pracy („can only be called from the render thread”), urządzenie Vulkan zostaje
// niezamknięte, a sterownik NVIDIA kończy się naruszeniem pamięci (RTX 5090, pusty projekt: 5 na 5 zamknięć).
// W gałęzi master Godota finish() wywołuje na końcu rd->make_current() z wątku głównego; 4.8 tego nie ma.
//
// Obejście robi to samo w tym samym miejscu. make_current() nie jest dostępne dla rozszerzeń, więc zapisujemy wprost jego
// jedyny skutek – pole render_thread_id. Chwila: obiekt RenderingServer jest kasowany w wątku głównym zaraz po finish(),
// a przed DisplayServer; Object::~Object wywołuje wtedy free_callback powiązań rozszerzeń – tam następuje zapis.
//
// Zakres (wszystkie warunki naraz, inaczej nic się nie dzieje):
//  * Godot 4.8.x; główne RenderingDevice istnieje i działa w innym wątku niż główny;
//  * pole znalezione jednoznacznie: pierwsze pola klasy to rekurencyjny mutex (_THREAD_SAFE_CLASS_) i za nim
//    render_thread_id równe identyfikatorowi wątku, w którym wykonuje się RenderingServer.call_on_render_thread;
//  * MWGODOT_RENDER_THREAD_EXIT_FIX różne od „0” (wyłącznik); biblioteka przypięta w pamięci (wywołanie następuje po
//    wyładowaniu rozszerzeń).
#include "render_thread_exit_fix.h"
#include "wayland_exit_fix.h"

#if defined(__linux__) && defined(__x86_64__)
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/callable_method_pointer.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <pthread.h>

using namespace godot;

namespace mwplatform {
namespace {

constexpr size_t SCAN = 1024;          // RenderingDevice ma kilka kB; szukane pole jest zaraz za klasą bazową Object
uint64_t* g_field = nullptr;           // &RenderingDevice::render_thread_id
uint64_t g_render_id = 0;
uint64_t g_main_id = 0;
int g_token = 0;

void read_render_id()
{
    g_render_id = OS::get_singleton()->get_thread_caller_id();
}

void* binding_create(void*, void*) { return &g_token; }

void binding_free(void*, void*, void*)
{
    // ~RenderingServerDefault: wątek rysowania już zakończony, urządzenie jeszcze istnieje
    if (g_field != nullptr && *g_field == g_render_id)
        *g_field = g_main_id;
    g_field = nullptr;
}

GDExtensionBool binding_reference(void*, void*, GDExtensionBool) { return true; }

// Mutex i identyfikator wątku obok siebie; nullptr, gdy nie ma dokładnie jednego takiego miejsca.
uint64_t* find_field(void* object, uint64_t id)
{
    pthread_mutex_t ref;
    pthread_mutexattr_t attr;
    pthread_mutexattr_init(&attr);
    pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE);
    pthread_mutex_init(&ref, &attr);
    pthread_mutexattr_destroy(&attr);
    uint64_t* found = nullptr;
    int n = 0;
    char* base = static_cast<char*>(object);
    for (size_t off = sizeof(pthread_mutex_t); off + sizeof(uint64_t) <= SCAN; off += sizeof(uint64_t)) {
        uint64_t* p = reinterpret_cast<uint64_t*>(base + off);
        if (*p == id && std::memcmp(base + off - sizeof(pthread_mutex_t), &ref, sizeof(ref)) == 0) {
            found = p;
            n++;
        }
    }
    pthread_mutex_destroy(&ref);
    return n == 1 ? found : nullptr;
}

const char* locate()
{
    g_field = nullptr;
    const char* off = std::getenv("MWGODOT_RENDER_THREAD_EXIT_FIX");
    if (off != nullptr && std::strcmp(off, "0") == 0)
        return "wyłączone zmienną MWGODOT_RENDER_THREAD_EXIT_FIX";
    const Dictionary v = Engine::get_singleton()->get_version_info();
    if (int(v.get("major", 0)) != 4 || int(v.get("minor", 0)) != 8)
        return "inna wersja Godota niż 4.8";
    Object* rs = Engine::get_singleton()->get_singleton("RenderingServer");
    Object* rd = rs != nullptr ? (Object*)rs->call("get_rendering_device") : nullptr;
    if (rd == nullptr)
        return "brak RenderingDevice";
    g_main_id = OS::get_singleton()->get_thread_caller_id();
    g_render_id = 0;
    rs->call("call_on_render_thread", callable_mp_static(&read_render_id));
    rs->call("force_sync");
    if (g_render_id == 0 || g_render_id == g_main_id)
        return "rysowanie w wątku głównym";
    uint64_t* f = find_field(rd->_owner, g_render_id);
    if (f == nullptr)
        return "nieznany układ RenderingDevice";
    g_field = f;
    return nullptr;
}

} // namespace

const char* render_thread_exit_fix_check()
{
    const char* r = locate();
    g_field = nullptr;
    return r;
}

bool render_thread_exit_fix_arm()
{
    if (locate() != nullptr)
        return false;
    if (!pin_library()) {
        g_field = nullptr;
        return false;
    }
    static const GDExtensionInstanceBindingCallbacks cb = { binding_create, binding_free, binding_reference };
    ::godot::internal::gdextension_interface_object_get_instance_binding(Engine::get_singleton()->get_singleton("RenderingServer")->_owner, &g_token, &cb);
    return true;
}

} // namespace mwplatform

#else

namespace mwplatform {
const char* render_thread_exit_fix_check() { return "nie Linux x86_64"; }
bool render_thread_exit_fix_arm() { return false; }
} // namespace mwplatform

#endif
