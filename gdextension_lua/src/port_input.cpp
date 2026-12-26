// OpenMWGodot – etap 11B: pakiet openmw.input.
// Przeniesione z apps/openmw/mwlua/inputbindings.cpp (OpenMW 0.51.0, GPL-3.0): te same nazwy, stałe SDL (nagłówki
// SDL2 2.30.10 – tylko stałe), rejestry akcji i wyzwalaczy z components/lua/inputactions (oryginał). Zmiana:
// stan klawiatury, myszy i kontrolera oraz akcje gry pochodzą z gry portu (MWInput) przez gospodarza (lua_call),
// a nie z SDL i MWBase::InputManager; nazwy klawiszy – tablica SDL_scancode_names (SDL_keyboard.c, zlib).
#include "port_input.h"

#include <set>
#include <SDL_gamecontroller.h>
#include <SDL_keyboard.h>
#include <SDL_keycode.h>
#include <SDL_scancode.h>

#include <apps/openmw/mwinput/actions.hpp>
#include <components/lua/inputactions.hpp>
#include <components/lua/luastate.hpp>
#include <components/lua/util.hpp>

namespace
{
#include "sdl_scancode_names.inc"

    using namespace MWInput; // Actions z apps/openmw/mwinput/actions.hpp (oryginalny nagłówek OpenMW)
}

namespace sol
{
    template <>
    struct is_automagical<SDL_Keysym> : std::false_type
    {
    };
    template <>
    struct is_automagical<LuaUtil::InputAction::Info> : std::false_type
    {
    };
    template <>
    struct is_automagical<LuaUtil::InputAction::Registry> : std::false_type
    {
    };
    template <>
    struct is_automagical<LuaUtil::InputTrigger::Info> : std::false_type
    {
    };
    template <>
    struct is_automagical<LuaUtil::InputTrigger::Registry> : std::false_type
    {
    };
}

namespace mwlua
{
    const char* scancodeName(int code)
    {
        if (code < 0 || code >= SDL_NUM_SCANCODES || SDL_scancode_names[code] == nullptr)
            return "";
        return SDL_scancode_names[code];
    }

    void registerInputTypes(sol::state_view lua)
    {
        sol::usertype<SDL_Keysym> keyEvent = lua.new_usertype<SDL_Keysym>("KeyEvent");
        keyEvent["symbol"] = sol::readonly_property([](const SDL_Keysym& e) {
            if (e.sym > 0 && e.sym <= 255)
                return std::string(1, static_cast<char>(e.sym));
            else
                return std::string();
        });
        keyEvent["code"] = sol::readonly_property([](const SDL_Keysym& e) -> int { return e.scancode; });
        keyEvent["withShift"] = sol::readonly_property([](const SDL_Keysym& e) -> bool { return e.mod & KMOD_SHIFT; });
        keyEvent["withCtrl"] = sol::readonly_property([](const SDL_Keysym& e) -> bool { return e.mod & KMOD_CTRL; });
        keyEvent["withAlt"] = sol::readonly_property([](const SDL_Keysym& e) -> bool { return e.mod & KMOD_ALT; });
        keyEvent["withSuper"] = sol::readonly_property([](const SDL_Keysym& e) -> bool { return e.mod & KMOD_GUI; });

        // inputbindings.cpp: TouchpadEvent (device, finger, position, pressure)
        using TE = mwlua::PortInputEvent::TouchEvent;
        auto touchpadEvent = lua.new_usertype<TE>("TouchpadEvent");
        touchpadEvent["device"] = sol::readonly_property([](const TE& e) -> int { return e.mDevice; });
        touchpadEvent["finger"] = sol::readonly_property([](const TE& e) -> int { return e.mFinger; });
        touchpadEvent["position"]
            = sol::readonly_property([](const TE& e) -> osg::Vec2f { return { e.mX, e.mY }; });
        touchpadEvent["pressure"] = sol::readonly_property([](const TE& e) -> float { return e.mPressure; });

        auto inputActions = lua.new_usertype<LuaUtil::InputAction::Registry>("InputActions");
        inputActions[sol::meta_function::index]
            = [](LuaUtil::InputAction::Registry& registry, std::string_view key) { return registry[key]; };
        inputActions[sol::meta_function::pairs] = [](LuaUtil::InputAction::Registry& self) {
            auto next = [](LuaUtil::InputAction::Registry& registry,
                            sol::optional<std::string_view> key) -> sol::optional<std::tuple<std::string, LuaUtil::InputAction::Info>> {
                std::optional<std::string> nextKey(key.has_value() ? registry.nextKey(*key) : registry.firstKey());
                if (!nextKey.has_value())
                    return sol::nullopt;
                return std::make_tuple(*nextKey, registry[*nextKey].value());
            };
            return std::make_tuple(next, self, sol::nil);
        };
        auto actionInfo = lua.new_usertype<LuaUtil::InputAction::Info>("ActionInfo");
        actionInfo["key"] = sol::readonly_property(
            [](const LuaUtil::InputAction::Info& info) -> std::string_view { return info.mKey; });
        actionInfo["name"] = sol::readonly_property(
            [](const LuaUtil::InputAction::Info& info) -> std::string_view { return info.mName; });
        actionInfo["description"] = sol::readonly_property(
            [](const LuaUtil::InputAction::Info& info) -> std::string_view { return info.mDescription; });
        actionInfo["l10n"] = sol::readonly_property(
            [](const LuaUtil::InputAction::Info& info) -> std::string_view { return info.mL10n; });
        actionInfo["type"] = sol::readonly_property([](const LuaUtil::InputAction::Info& info) { return info.mType; });
        actionInfo["defaultValue"]
            = sol::readonly_property([](const LuaUtil::InputAction::Info& info) { return info.mDefaultValue; });

        auto inputTriggers = lua.new_usertype<LuaUtil::InputTrigger::Registry>("InputTriggers");
        inputTriggers[sol::meta_function::index]
            = [](LuaUtil::InputTrigger::Registry& registry, std::string_view key) { return registry[key]; };
        inputTriggers[sol::meta_function::pairs] = [](LuaUtil::InputTrigger::Registry& self) {
            auto next = [](LuaUtil::InputTrigger::Registry& registry,
                            sol::optional<std::string_view> key) -> sol::optional<std::tuple<std::string, LuaUtil::InputTrigger::Info>> {
                std::optional<std::string> nextKey(key.has_value() ? registry.nextKey(*key) : registry.firstKey());
                if (!nextKey.has_value())
                    return sol::nullopt;
                return std::make_tuple(*nextKey, registry[*nextKey].value());
            };
            return std::make_tuple(next, self, sol::nil);
        };
        auto triggerInfo = lua.new_usertype<LuaUtil::InputTrigger::Info>("TriggerInfo");
        triggerInfo["key"] = sol::readonly_property(
            [](const LuaUtil::InputTrigger::Info& info) -> std::string_view { return info.mKey; });
        triggerInfo["name"] = sol::readonly_property(
            [](const LuaUtil::InputTrigger::Info& info) -> std::string_view { return info.mName; });
        triggerInfo["description"] = sol::readonly_property(
            [](const LuaUtil::InputTrigger::Info& info) -> std::string_view { return info.mDescription; });
        triggerInfo["l10n"] = sol::readonly_property(
            [](const LuaUtil::InputTrigger::Info& info) -> std::string_view { return info.mL10n; });
    }

    sol::table initInputPackage(sol::state_view lua, InputContext& ctx, bool menu)
    {
        InputContext* c = &ctx;
        sol::table api(lua, sol::create);
        auto hostBool = [c](const char* op, sol::object arg = sol::lua_nil) -> bool {
            sol::object r = c->host(op, arg);
            return r.is<bool>() && r.as<bool>();
        };
        auto hostNum = [c](const char* op, sol::object arg = sol::lua_nil) -> double {
            sol::object r = c->host(op, arg);
            return r.is<double>() ? r.as<double>() : 0.0;
        };

        api["ACTION_TYPE"]
            = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, LuaUtil::InputAction::Type>(lua,
                {
                    { "Boolean", LuaUtil::InputAction::Type::Boolean },
                    { "Number", LuaUtil::InputAction::Type::Number },
                    { "Range", LuaUtil::InputAction::Type::Range },
                }));

        api["actions"] = std::ref(*ctx.actions);
        api["registerAction"] = [c, persistent = menu](sol::table options) {
            LuaUtil::InputAction::Info parsedOptions;
            parsedOptions.mKey = options["key"].get<std::string_view>();
            parsedOptions.mType = options["type"].get<LuaUtil::InputAction::Type>();
            parsedOptions.mL10n = options["l10n"].get<std::string_view>();
            parsedOptions.mName = options["name"].get<std::string_view>();
            parsedOptions.mDescription = options["description"].get<std::string_view>();
            parsedOptions.mDefaultValue = options["defaultValue"].get<sol::main_object>();
            parsedOptions.mPersistent = persistent;
            c->actions->insert(std::move(parsedOptions));
        };
        api["bindAction"] = [c](std::string_view key, const sol::table& callback, sol::table dependencies) {
            std::vector<std::string_view> parsedDependencies;
            parsedDependencies.reserve(dependencies.size());
            for (size_t i = 1; i <= dependencies.size(); ++i)
            {
                sol::object dependency = dependencies[i];
                if (!dependency.is<std::string_view>())
                    throw std::domain_error("The dependencies argument must be a list of Action keys");
                parsedDependencies.push_back(dependency.as<std::string_view>());
            }
            if (!c->actions->bind(key, LuaUtil::Callback::fromLua(callback), parsedDependencies))
                throw std::domain_error("Cyclic action binding");
        };
        api["registerActionHandler"] = [c](std::string_view key, const sol::table& callback) {
            c->actions->registerHandler(key, LuaUtil::Callback::fromLua(callback));
        };
        api["getBooleanActionValue"] = [c](std::string_view key) {
            return c->actions->valueOfType(key, LuaUtil::InputAction::Type::Boolean);
        };
        api["getNumberActionValue"]
            = [c](std::string_view key) { return c->actions->valueOfType(key, LuaUtil::InputAction::Type::Number); };
        api["getRangeActionValue"]
            = [c](std::string_view key) { return c->actions->valueOfType(key, LuaUtil::InputAction::Type::Range); };

        api["triggers"] = std::ref(*ctx.triggers);
        api["registerTrigger"] = [c, persistent = menu](sol::table options) {
            LuaUtil::InputTrigger::Info parsedOptions;
            parsedOptions.mKey = options["key"].get<std::string_view>();
            parsedOptions.mL10n = options["l10n"].get<std::string_view>();
            parsedOptions.mName = options["name"].get<std::string_view>();
            parsedOptions.mDescription = options["description"].get<std::string_view>();
            parsedOptions.mPersistent = persistent;
            c->triggers->insert(std::move(parsedOptions));
        };
        api["registerTriggerHandler"] = [c](std::string_view key, const sol::table& callback) {
            c->triggers->registerHandler(key, LuaUtil::Callback::fromLua(callback));
        };
        api["activateTrigger"] = [c](std::string_view key) { c->triggers->activate(key); };

        api["isIdle"] = [hostBool]() { return hostBool("input.isIdle"); };
        api["isActionPressed"] = [hostBool, lua](int action) mutable {
            return hostBool("input.isActionPressed", sol::make_object(lua, action));
        };
        api["isKeyPressed"] = [hostBool, lua](int code) mutable {
            return hostBool("input.isKeyPressed", sol::make_object(lua, code));
        };
        api["isShiftPressed"] = [hostNum]() -> bool { return int(hostNum("input.modState")) & KMOD_SHIFT; };
        api["isCtrlPressed"] = [hostNum]() -> bool { return int(hostNum("input.modState")) & KMOD_CTRL; };
        api["isAltPressed"] = [hostNum]() -> bool { return int(hostNum("input.modState")) & KMOD_ALT; };
        api["isSuperPressed"] = [hostNum]() -> bool { return int(hostNum("input.modState")) & KMOD_GUI; };
        api["isControllerButtonPressed"] = [hostBool, lua](int button) mutable {
            return hostBool("input.isControllerButtonPressed", sol::make_object(lua, button));
        };
        api["isMouseButtonPressed"] = [hostBool, lua](int button) mutable {
            return hostBool("input.isMouseButtonPressed", sol::make_object(lua, button));
        };
        api["_isGamepadCursorActive"] = [hostBool]() -> bool { return hostBool("input.isGamepadCursorActive"); };
        api["_isControllerMenusEnabled"] = [hostBool]() -> bool { return hostBool("input.isControllerMenusEnabled"); };
        api["_setGamepadCursorActive"] = [c, lua](bool v) mutable {
            c->host("input.setGamepadCursorActive", sol::make_object(lua, v));
        };
        api["getMouseMoveX"] = [hostNum]() { return hostNum("input.mouseMoveX"); };
        api["getMouseMoveY"] = [hostNum]() { return hostNum("input.mouseMoveY"); };
        api["getAxisValue"] = [hostNum, lua](int axis) mutable {
            if (axis < SDL_CONTROLLER_AXIS_MAX)
                return hostNum("input.controllerAxis", sol::make_object(lua, axis));
            else
                return hostNum("input.actionValue", sol::make_object(lua, axis - SDL_CONTROLLER_AXIS_MAX)) * 2 - 1;
        };

        // input.CONTROL_SWITCH is deprecated, remove after releasing 0.49
        // ControlSwitch::get/set: nieznany klucz – wyjątek
        auto checkSwitch = [](std::string_view key) {
            static const std::set<std::string_view> keys = { "playercontrols", "playerfighting", "playerjumping",
                "playerlooking", "playermagic", "playerviewswitch", "vanitymode" };
            if (!keys.count(key))
                throw std::runtime_error("Incorrect ControlSwitch: " + std::string(key));
        };
        api["getControlSwitch"] = [hostBool, lua, checkSwitch](std::string_view key) mutable {
            checkSwitch(key);
            return hostBool("input.getControlSwitch", sol::make_object(lua, key));
        };
        api["setControlSwitch"] = [c, lua, checkSwitch](std::string_view key, bool v) mutable {
            checkSwitch(key);
            sol::table t(lua, sol::create);
            t[1] = key;
            t[2] = v;
            c->host("input.setControlSwitch", t);
        };

        api["getKeyName"] = [](int code) { return std::string(scancodeName(code)); };

        api["ACTION"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, int>(lua,
            {
                { "GameMenu", A_GameMenu },
                { "Screenshot", A_Screenshot },
                { "Inventory", A_Inventory },
                { "Console", A_Console },
                { "MoveLeft", A_MoveLeft },
                { "MoveRight", A_MoveRight },
                { "MoveForward", A_MoveForward },
                { "MoveBackward", A_MoveBackward },
                { "Activate", A_Activate },
                { "Use", A_Use },
                { "Jump", A_Jump },
                { "AutoMove", A_AutoMove },
                { "Rest", A_Rest },
                { "Journal", A_Journal },
                { "Run", A_Run },
                { "CycleSpellLeft", A_CycleSpellLeft },
                { "CycleSpellRight", A_CycleSpellRight },
                { "CycleWeaponLeft", A_CycleWeaponLeft },
                { "CycleWeaponRight", A_CycleWeaponRight },
                { "AlwaysRun", A_AlwaysRun },
                { "Sneak", A_Sneak },
                { "QuickSave", A_QuickSave },
                { "QuickLoad", A_QuickLoad },
                { "QuickMenu", A_QuickMenu },
                { "ToggleWeapon", A_ToggleWeapon },
                { "ToggleSpell", A_ToggleSpell },
                { "TogglePOV", A_TogglePOV },
                { "QuickKey1", A_QuickKey1 },
                { "QuickKey2", A_QuickKey2 },
                { "QuickKey3", A_QuickKey3 },
                { "QuickKey4", A_QuickKey4 },
                { "QuickKey5", A_QuickKey5 },
                { "QuickKey6", A_QuickKey6 },
                { "QuickKey7", A_QuickKey7 },
                { "QuickKey8", A_QuickKey8 },
                { "QuickKey9", A_QuickKey9 },
                { "QuickKey10", A_QuickKey10 },
                { "QuickKeysMenu", A_QuickKeysMenu },
                { "ToggleHUD", A_ToggleHUD },
                { "ToggleDebug", A_ToggleDebug },
                { "TogglePostProcessorHUD", A_TogglePostProcessorHUD },
                { "ZoomIn", A_ZoomIn },
                { "ZoomOut", A_ZoomOut },
            }));

        api["CONTROL_SWITCH"]
            = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, std::string_view>(lua,
                {
                    { "Controls", "playercontrols" },
                    { "Fighting", "playerfighting" },
                    { "Jumping", "playerjumping" },
                    { "Looking", "playerlooking" },
                    { "Magic", "playermagic" },
                    { "ViewMode", "playerviewswitch" },
                    { "VanityMode", "vanitymode" },
                }));

        api["CONTROLLER_BUTTON"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, int>(lua,
            {
                { "A", SDL_CONTROLLER_BUTTON_A },
                { "B", SDL_CONTROLLER_BUTTON_B },
                { "X", SDL_CONTROLLER_BUTTON_X },
                { "Y", SDL_CONTROLLER_BUTTON_Y },
                { "Back", SDL_CONTROLLER_BUTTON_BACK },
                { "Guide", SDL_CONTROLLER_BUTTON_GUIDE },
                { "Start", SDL_CONTROLLER_BUTTON_START },
                { "LeftStick", SDL_CONTROLLER_BUTTON_LEFTSTICK },
                { "RightStick", SDL_CONTROLLER_BUTTON_RIGHTSTICK },
                { "LeftShoulder", SDL_CONTROLLER_BUTTON_LEFTSHOULDER },
                { "RightShoulder", SDL_CONTROLLER_BUTTON_RIGHTSHOULDER },
                { "DPadUp", SDL_CONTROLLER_BUTTON_DPAD_UP },
                { "DPadDown", SDL_CONTROLLER_BUTTON_DPAD_DOWN },
                { "DPadLeft", SDL_CONTROLLER_BUTTON_DPAD_LEFT },
                { "DPadRight", SDL_CONTROLLER_BUTTON_DPAD_RIGHT },
                { "Misc1", SDL_CONTROLLER_BUTTON_MISC1 },
                { "Paddle1", SDL_CONTROLLER_BUTTON_PADDLE1 },
                { "Paddle2", SDL_CONTROLLER_BUTTON_PADDLE2 },
                { "Paddle3", SDL_CONTROLLER_BUTTON_PADDLE3 },
                { "Paddle4", SDL_CONTROLLER_BUTTON_PADDLE4 },
                { "Touchpad", SDL_CONTROLLER_BUTTON_TOUCHPAD },
                { "Max", SDL_CONTROLLER_BUTTON_MAX },
            }));

        api["CONTROLLER_AXIS"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, int>(lua,
            {
                { "LeftX", SDL_CONTROLLER_AXIS_LEFTX },
                { "LeftY", SDL_CONTROLLER_AXIS_LEFTY },
                { "RightX", SDL_CONTROLLER_AXIS_RIGHTX },
                { "RightY", SDL_CONTROLLER_AXIS_RIGHTY },
                { "TriggerLeft", SDL_CONTROLLER_AXIS_TRIGGERLEFT },
                { "TriggerRight", SDL_CONTROLLER_AXIS_TRIGGERRIGHT },
                { "LookUpDown", SDL_CONTROLLER_AXIS_MAX + static_cast<int>(A_LookUpDown) },
                { "LookLeftRight", SDL_CONTROLLER_AXIS_MAX + static_cast<int>(A_LookLeftRight) },
                { "MoveForwardBackward", SDL_CONTROLLER_AXIS_MAX + static_cast<int>(A_MoveForwardBackward) },
                { "MoveLeftRight", SDL_CONTROLLER_AXIS_MAX + static_cast<int>(A_MoveLeftRight) },
            }));

        api["KEY"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, int>(lua,
            {
                { "_0", SDL_SCANCODE_0 },
                { "_1", SDL_SCANCODE_1 },
                { "_2", SDL_SCANCODE_2 },
                { "_3", SDL_SCANCODE_3 },
                { "_4", SDL_SCANCODE_4 },
                { "_5", SDL_SCANCODE_5 },
                { "_6", SDL_SCANCODE_6 },
                { "_7", SDL_SCANCODE_7 },
                { "_8", SDL_SCANCODE_8 },
                { "_9", SDL_SCANCODE_9 },
                { "NP_0", SDL_SCANCODE_KP_0 },
                { "NP_1", SDL_SCANCODE_KP_1 },
                { "NP_2", SDL_SCANCODE_KP_2 },
                { "NP_3", SDL_SCANCODE_KP_3 },
                { "NP_4", SDL_SCANCODE_KP_4 },
                { "NP_5", SDL_SCANCODE_KP_5 },
                { "NP_6", SDL_SCANCODE_KP_6 },
                { "NP_7", SDL_SCANCODE_KP_7 },
                { "NP_8", SDL_SCANCODE_KP_8 },
                { "NP_9", SDL_SCANCODE_KP_9 },
                { "NP_Divide", SDL_SCANCODE_KP_DIVIDE },
                { "NP_Enter", SDL_SCANCODE_KP_ENTER },
                { "NP_Minus", SDL_SCANCODE_KP_MINUS },
                { "NP_Multiply", SDL_SCANCODE_KP_MULTIPLY },
                { "NP_Delete", SDL_SCANCODE_KP_PERIOD },
                { "NP_Plus", SDL_SCANCODE_KP_PLUS },
                { "F1", SDL_SCANCODE_F1 },
                { "F2", SDL_SCANCODE_F2 },
                { "F3", SDL_SCANCODE_F3 },
                { "F4", SDL_SCANCODE_F4 },
                { "F5", SDL_SCANCODE_F5 },
                { "F6", SDL_SCANCODE_F6 },
                { "F7", SDL_SCANCODE_F7 },
                { "F8", SDL_SCANCODE_F8 },
                { "F9", SDL_SCANCODE_F9 },
                { "F10", SDL_SCANCODE_F10 },
                { "F11", SDL_SCANCODE_F11 },
                { "F12", SDL_SCANCODE_F12 },
                { "A", SDL_SCANCODE_A },
                { "B", SDL_SCANCODE_B },
                { "C", SDL_SCANCODE_C },
                { "D", SDL_SCANCODE_D },
                { "E", SDL_SCANCODE_E },
                { "F", SDL_SCANCODE_F },
                { "G", SDL_SCANCODE_G },
                { "H", SDL_SCANCODE_H },
                { "I", SDL_SCANCODE_I },
                { "J", SDL_SCANCODE_J },
                { "K", SDL_SCANCODE_K },
                { "L", SDL_SCANCODE_L },
                { "M", SDL_SCANCODE_M },
                { "N", SDL_SCANCODE_N },
                { "O", SDL_SCANCODE_O },
                { "P", SDL_SCANCODE_P },
                { "Q", SDL_SCANCODE_Q },
                { "R", SDL_SCANCODE_R },
                { "S", SDL_SCANCODE_S },
                { "T", SDL_SCANCODE_T },
                { "U", SDL_SCANCODE_U },
                { "V", SDL_SCANCODE_V },
                { "W", SDL_SCANCODE_W },
                { "X", SDL_SCANCODE_X },
                { "Y", SDL_SCANCODE_Y },
                { "Z", SDL_SCANCODE_Z },
                { "LeftArrow", SDL_SCANCODE_LEFT },
                { "RightArrow", SDL_SCANCODE_RIGHT },
                { "UpArrow", SDL_SCANCODE_UP },
                { "DownArrow", SDL_SCANCODE_DOWN },
                { "LeftAlt", SDL_SCANCODE_LALT },
                { "LeftCtrl", SDL_SCANCODE_LCTRL },
                { "LeftBracket", SDL_SCANCODE_LEFTBRACKET },
                { "LeftSuper", SDL_SCANCODE_LGUI },
                { "LeftShift", SDL_SCANCODE_LSHIFT },
                { "RightAlt", SDL_SCANCODE_RALT },
                { "RightCtrl", SDL_SCANCODE_RCTRL },
                { "RightSuper", SDL_SCANCODE_RGUI },
                { "RightBracket", SDL_SCANCODE_RIGHTBRACKET },
                { "RightShift", SDL_SCANCODE_RSHIFT },
                { "Apostrophe", SDL_SCANCODE_APOSTROPHE },
                { "BackSlash", SDL_SCANCODE_BACKSLASH },
                { "Backspace", SDL_SCANCODE_BACKSPACE },
                { "CapsLock", SDL_SCANCODE_CAPSLOCK },
                { "Comma", SDL_SCANCODE_COMMA },
                { "Delete", SDL_SCANCODE_DELETE },
                { "End", SDL_SCANCODE_END },
                { "Enter", SDL_SCANCODE_RETURN },
                { "Equals", SDL_SCANCODE_EQUALS },
                { "Escape", SDL_SCANCODE_ESCAPE },
                { "Home", SDL_SCANCODE_HOME },
                { "Insert", SDL_SCANCODE_INSERT },
                { "Minus", SDL_SCANCODE_MINUS },
                { "NumLock", SDL_SCANCODE_NUMLOCKCLEAR },
                { "PageDown", SDL_SCANCODE_PAGEDOWN },
                { "PageUp", SDL_SCANCODE_PAGEUP },
                { "Period", SDL_SCANCODE_PERIOD },
                { "Pause", SDL_SCANCODE_PAUSE },
                { "PrintScreen", SDL_SCANCODE_PRINTSCREEN },
                { "ScrollLock", SDL_SCANCODE_SCROLLLOCK },
                { "Semicolon", SDL_SCANCODE_SEMICOLON },
                { "Slash", SDL_SCANCODE_SLASH },
                { "Space", SDL_SCANCODE_SPACE },
                { "Tab", SDL_SCANCODE_TAB },
            }));

        return LuaUtil::makeReadOnly(api);
    }
}
