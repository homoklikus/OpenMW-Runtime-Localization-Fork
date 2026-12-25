// GDExtension mw_platform: obejścia błędów platformy i silnika, oddzielone od Lua i mechaniki gry.
#include "render_thread_exit_fix.h"
#include "wayland_exit_fix.h"

#include <gdextension_interface.h>
#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

namespace mwplatform {
// Stan obejść dla testów i diagnostyki (MWPlatform.wayland_exit_fix_status()).
class MWPlatform : public Object {
    GDCLASS(MWPlatform, Object)
protected:
    static void _bind_methods()
    {
        ClassDB::bind_static_method("MWPlatform", D_METHOD("wayland_exit_fix_status"), &MWPlatform::wayland_exit_fix_status);
        ClassDB::bind_static_method("MWPlatform", D_METHOD("render_thread_exit_fix_status"), &MWPlatform::render_thread_exit_fix_status);
    }
public:
    // „aktywne przy zamykaniu” albo powód pominięcia
    static String wayland_exit_fix_status()
    {
        const char* r = wayland_exit_fix_skip_reason();
        return r == nullptr ? String("aktywne przy zamykaniu") : String::utf8(r);
    }
    static String render_thread_exit_fix_status()
    {
        const char* r = render_thread_exit_fix_check();
        return r == nullptr ? String("aktywne przy zamykaniu") : String::utf8(r);
    }
};
} // namespace mwplatform

void initialize_mw_platform(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
    GDREGISTER_CLASS(mwplatform::MWPlatform);
}

void uninitialize_mw_platform(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
        return;
    mwplatform::render_thread_exit_fix_arm();
    mwplatform::wayland_exit_fix_arm();
}

extern "C" GDExtensionBool GDE_EXPORT mw_platform_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
    const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization* r_initialization)
{
    GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
    init_obj.register_initializer(initialize_mw_platform);
    init_obj.register_terminator(uninitialize_mw_platform);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init_obj.init();
}
