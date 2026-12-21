#pragma once

namespace mwplatform {
// nullptr – obejście zostanie włączone przy zamykaniu; inaczej powód pominięcia
const char* wayland_exit_fix_skip_reason();
// włącza obejście (wywoływane przy deinicjalizacji poziomu SCENE); false – pominięte
bool wayland_exit_fix_arm();
}
