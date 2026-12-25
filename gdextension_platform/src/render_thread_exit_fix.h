#pragma once

namespace mwplatform {
// nullptr – obejście zostanie włączone przy zamykaniu; inaczej powód pominięcia.
const char* render_thread_exit_fix_check();
// Uzbrojenie przy deinicjalizacji poziomu SCENE; true – włączone.
bool render_thread_exit_fix_arm();
} // namespace mwplatform
