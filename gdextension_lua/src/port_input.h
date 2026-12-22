// OpenMWGodot – etap 11B: openmw.input (port_input.cpp)
#pragma once

#include <components/lua/inputactions.hpp>

#include <sol/sol.hpp>
#include <osg/Vec2f>

#include <functional>

namespace mwlua
{
    struct InputContext
    {
        LuaUtil::InputAction::Registry* actions = nullptr;
        LuaUtil::InputTrigger::Registry* triggers = nullptr;
        std::function<sol::object(const char* op, sol::object arg)> host;
    };

    void registerInputTypes(sol::state_view lua);
    sol::table initInputPackage(sol::state_view lua, InputContext& ctx, bool menu);
    const char* scancodeName(int code);
}

#include <SDL_keyboard.h>

#include <variant>

namespace mwlua
{
    // MWBase::LuaManager::InputEvent (apps/openmw/mwbase/luamanager.hpp) bez zdarzeń panelu dotykowego
    // (port nie przekazuje dotyku – onTouchPress/Release/Move nigdy nie są wywoływane)
    struct PortInputEvent
    {
        struct WheelChange
        {
            int x;
            int y;
        };
        // SDLUtil::TouchEvent (components/sdlutil/events.hpp) – touchpad kontrolera
        struct TouchEvent
        {
            int mDevice;
            int mFinger;
            float mX;
            float mY;
            float mPressure;
        };
        enum
        {
            KeyPressed,
            KeyReleased,
            ControllerPressed,
            ControllerReleased,
            Action,
            TouchPressed,
            TouchReleased,
            TouchMoved,
            MouseButtonPressed,
            MouseButtonReleased,
            MouseWheel,
        } mType;
        std::variant<SDL_Keysym, int, WheelChange, TouchEvent> mValue;
    };

    // apps/openmw/mwlua/inputprocessor.hpp – ta sama kolejność rejestracji i wywołań handlerów
    template <class Container>
    class InputProcessor
    {
    public:
        InputProcessor(Container* scriptsContainer)
            : mScriptsContainer(scriptsContainer)
        {
            mScriptsContainer->registerEngineHandlers({ &mKeyPressHandlers, &mKeyReleaseHandlers,
                &mControllerButtonPressHandlers, &mControllerButtonReleaseHandlers, &mActionHandlers, &mTouchpadPressed,
                &mTouchpadReleased, &mTouchpadMoved, &mMouseButtonPress, &mMouseButtonRelease, &mMouseWheel });
        }

        void processInputEvent(const PortInputEvent& event)
        {
            switch (event.mType)
            {
                case PortInputEvent::KeyPressed:
                    mScriptsContainer->callEngineHandlers(mKeyPressHandlers, std::get<SDL_Keysym>(event.mValue));
                    break;
                case PortInputEvent::KeyReleased:
                    mScriptsContainer->callEngineHandlers(mKeyReleaseHandlers, std::get<SDL_Keysym>(event.mValue));
                    break;
                case PortInputEvent::ControllerPressed:
                    mScriptsContainer->callEngineHandlers(mControllerButtonPressHandlers, std::get<int>(event.mValue));
                    break;
                case PortInputEvent::ControllerReleased:
                    mScriptsContainer->callEngineHandlers(
                        mControllerButtonReleaseHandlers, std::get<int>(event.mValue));
                    break;
                case PortInputEvent::Action:
                    mScriptsContainer->callEngineHandlers(mActionHandlers, std::get<int>(event.mValue));
                    break;
                case PortInputEvent::TouchPressed:
                    mScriptsContainer->callEngineHandlers(
                        mTouchpadPressed, std::get<PortInputEvent::TouchEvent>(event.mValue));
                    break;
                case PortInputEvent::TouchReleased:
                    mScriptsContainer->callEngineHandlers(
                        mTouchpadReleased, std::get<PortInputEvent::TouchEvent>(event.mValue));
                    break;
                case PortInputEvent::TouchMoved:
                    mScriptsContainer->callEngineHandlers(mTouchpadMoved, std::get<PortInputEvent::TouchEvent>(event.mValue));
                    break;
                case PortInputEvent::MouseButtonPressed:
                    mScriptsContainer->callEngineHandlers(mMouseButtonPress, std::get<int>(event.mValue));
                    break;
                case PortInputEvent::MouseButtonReleased:
                    mScriptsContainer->callEngineHandlers(mMouseButtonRelease, std::get<int>(event.mValue));
                    break;
                case PortInputEvent::MouseWheel:
                {
                    auto wheelEvent = std::get<PortInputEvent::WheelChange>(event.mValue);
                    mScriptsContainer->callEngineHandlers(mMouseWheel, wheelEvent.y, wheelEvent.x);
                    break;
                }
            }
        }

    private:
        Container* mScriptsContainer;
        typename Container::EngineHandlerList mKeyPressHandlers{ "onKeyPress" };
        typename Container::EngineHandlerList mKeyReleaseHandlers{ "onKeyRelease" };
        typename Container::EngineHandlerList mControllerButtonPressHandlers{ "onControllerButtonPress" };
        typename Container::EngineHandlerList mControllerButtonReleaseHandlers{ "onControllerButtonRelease" };
        typename Container::EngineHandlerList mActionHandlers{ "onInputAction" };
        typename Container::EngineHandlerList mTouchpadPressed{ "onTouchPress" };
        typename Container::EngineHandlerList mTouchpadReleased{ "onTouchRelease" };
        typename Container::EngineHandlerList mTouchpadMoved{ "onTouchMove" };
        typename Container::EngineHandlerList mMouseButtonPress{ "onMouseButtonPress" };
        typename Container::EngineHandlerList mMouseButtonRelease{ "onMouseButtonRelease" };
        typename Container::EngineHandlerList mMouseWheel{ "onMouseWheel" };
    };
}
