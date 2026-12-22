class_name MWSdlKeys
extends RefCounted
## Etap 11B: klawisze Godota ↔ SDL2 (SDL_Scancode, SDL_Keycode, SDL_Keymod, przyciski i osie kontrolera) –
## OpenMW przekazuje skryptom Lua zdarzenia SDL (input.KEY, KeyEvent.code/symbol, CONTROLLER_BUTTON).
## Wartości z nagłówków SDL 2.30 (SDL_scancode.h, SDL_keycode.h, SDL_gamecontroller.h).

const SCANCODE_OF := {
	KEY_A: 4, KEY_B: 5, KEY_C: 6, KEY_D: 7, KEY_E: 8, KEY_F: 9, KEY_G: 10, KEY_H: 11, KEY_I: 12, KEY_J: 13,
	KEY_K: 14, KEY_L: 15, KEY_M: 16, KEY_N: 17, KEY_O: 18, KEY_P: 19, KEY_Q: 20, KEY_R: 21, KEY_S: 22, KEY_T: 23,
	KEY_U: 24, KEY_V: 25, KEY_W: 26, KEY_X: 27, KEY_Y: 28, KEY_Z: 29,
	KEY_1: 30, KEY_2: 31, KEY_3: 32, KEY_4: 33, KEY_5: 34, KEY_6: 35, KEY_7: 36, KEY_8: 37, KEY_9: 38, KEY_0: 39,
	KEY_ENTER: 40, KEY_ESCAPE: 41, KEY_BACKSPACE: 42, KEY_TAB: 43, KEY_SPACE: 44, KEY_MINUS: 45, KEY_EQUAL: 46,
	KEY_BRACKETLEFT: 47, KEY_BRACKETRIGHT: 48, KEY_BACKSLASH: 49, KEY_SEMICOLON: 51, KEY_APOSTROPHE: 52,
	KEY_QUOTELEFT: 53, KEY_COMMA: 54, KEY_PERIOD: 55, KEY_SLASH: 56, KEY_CAPSLOCK: 57,
	KEY_F1: 58, KEY_F2: 59, KEY_F3: 60, KEY_F4: 61, KEY_F5: 62, KEY_F6: 63, KEY_F7: 64, KEY_F8: 65, KEY_F9: 66,
	KEY_F10: 67, KEY_F11: 68, KEY_F12: 69, KEY_PRINT: 70, KEY_SCROLLLOCK: 71, KEY_PAUSE: 72, KEY_INSERT: 73,
	KEY_HOME: 74, KEY_PAGEUP: 75, KEY_DELETE: 76, KEY_END: 77, KEY_PAGEDOWN: 78, KEY_RIGHT: 79, KEY_LEFT: 80,
	KEY_DOWN: 81, KEY_UP: 82, KEY_NUMLOCK: 83, KEY_KP_DIVIDE: 84, KEY_KP_MULTIPLY: 85, KEY_KP_SUBTRACT: 86,
	KEY_KP_ADD: 87, KEY_KP_ENTER: 88, KEY_KP_1: 89, KEY_KP_2: 90, KEY_KP_3: 91, KEY_KP_4: 92, KEY_KP_5: 93,
	KEY_KP_6: 94, KEY_KP_7: 95, KEY_KP_8: 96, KEY_KP_9: 97, KEY_KP_0: 98, KEY_KP_PERIOD: 99,
	KEY_CTRL: 224, KEY_SHIFT: 225, KEY_ALT: 226, KEY_META: 227,
}
const SDLK_SCANCODE_MASK := 1 << 30
# SDL_Keymod
const KMOD_LSHIFT := 0x0001
const KMOD_RSHIFT := 0x0002
const KMOD_LCTRL := 0x0040
const KMOD_RCTRL := 0x0080
const KMOD_LALT := 0x0100
const KMOD_RALT := 0x0200
const KMOD_LGUI := 0x0400
const KMOD_RGUI := 0x0800

static var _key_of_scancode := {}

## SDL_Scancode klawisza fizycznego (0 – nieznany). Prawe modyfikatory: RCTRL 228, RSHIFT 229, RALT 230, RGUI 231.
static func scancode(e: InputEventKey) -> int:
	var k := e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	var sc := int(SCANCODE_OF.get(k, 0))
	if sc >= 224 and sc <= 227 and e.location == KEY_LOCATION_RIGHT:
		sc += 4
	return sc

## SDL_Keycode: znaki drukowalne – kod ASCII małej litery/znaku (układ klawiatury), pozostałe – scancode | maska.
static func keycode(e: InputEventKey) -> int:
	var label := e.key_label if e.key_label != KEY_NONE else e.keycode
	if label >= 32 and label < 127:
		return String.chr(label).to_lower().unicode_at(0)
	match label:
		KEY_ENTER: return 13
		KEY_ESCAPE: return 27
		KEY_BACKSPACE: return 8
		KEY_TAB: return 9
		KEY_DELETE: return 127
	var sc := scancode(e)
	return sc | SDLK_SCANCODE_MASK if sc != 0 else 0

static func mod_of(e: InputEventWithModifiers) -> int:
	var m := 0
	if e.shift_pressed:
		m |= KMOD_LSHIFT
	if e.ctrl_pressed:
		m |= KMOD_LCTRL
	if e.alt_pressed:
		m |= KMOD_LALT
	if e.meta_pressed:
		m |= KMOD_LGUI
	# SDL_SendKeyboardKey: stan modyfikatorów zmieniony, zanim powstanie zdarzenie – wciśnięty Shift ma już KMOD_SHIFT,
	# puszczony już go nie ma (w Godocie flaga własnego klawisza jest odwrotna)
	if e is InputEventKey:
		var own: int = {KEY_SHIFT: KMOD_LSHIFT, KEY_CTRL: KMOD_LCTRL, KEY_ALT: KMOD_LALT, KEY_META: KMOD_LGUI}.get(e.physical_keycode, 0)
		if own != 0:
			m = (m | own) if e.pressed else (m & ~own)
	return m

## SDL_GetModState z bieżącego stanu klawiatury.
static func mod_state() -> int:
	var m := 0
	if Input.is_physical_key_pressed(KEY_SHIFT):
		m |= KMOD_LSHIFT
	if Input.is_physical_key_pressed(KEY_CTRL):
		m |= KMOD_LCTRL
	if Input.is_physical_key_pressed(KEY_ALT):
		m |= KMOD_LALT
	if Input.is_physical_key_pressed(KEY_META):
		m |= KMOD_LGUI
	return m

static func key_event(e: InputEventKey) -> Dictionary:
	return {"sym": keycode(e), "scancode": scancode(e), "mod": mod_of(e)}

static func godot_key_of_scancode(sc: int) -> int:
	if _key_of_scancode.is_empty():
		for k in SCANCODE_OF:
			_key_of_scancode[int(SCANCODE_OF[k])] = k
		for r in [[228, KEY_CTRL], [229, KEY_SHIFT], [230, KEY_ALT], [231, KEY_META]]:
			_key_of_scancode[r[0]] = r[1]
	return int(_key_of_scancode.get(sc, KEY_NONE))

## SDL_GameControllerButton → JoyButton Godota (ten sam układ SDL w obu – Godot używa bazy SDL)
static func godot_joy_button(b: int) -> int:
	return b if b >= 0 and b <= 20 else -1

## SDL_GameControllerAxis → JoyAxis (LeftX 0, LeftY 1, RightX 2, RightY 3, TriggerLeft 4, TriggerRight 5)
static func godot_joy_axis(a: int) -> int:
	return a if a >= 0 and a <= 5 else -1

## Przycisk myszy Godota → SDL_BUTTON (1 lewy, 2 środkowy, 3 prawy, 4/5 X1/X2); 0 – brak
static func sdl_mouse_button(b: int) -> int:
	match b:
		MOUSE_BUTTON_LEFT: return 1
		MOUSE_BUTTON_MIDDLE: return 2
		MOUSE_BUTTON_RIGHT: return 3
		MOUSE_BUTTON_XBUTTON1: return 4
		MOUSE_BUTTON_XBUTTON2: return 5
	return 0
