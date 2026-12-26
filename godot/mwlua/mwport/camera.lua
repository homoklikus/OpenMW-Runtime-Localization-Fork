-- OpenMWGodot – etap 11B: openmw.camera (skrypty gracza).
--
-- Odpowiednik apps/openmw/mwlua/camerabindings.cpp (OpenMW 0.51): tryby MWRender::Camera, kąty (setPitch/setYaw
-- z odwrotnym znakiem jak w OpenMW, obrót odroczony w trzeciej osobie), dodatkowe kąty, odległość trzeciej osoby,
-- przesunięcie ogniskowej, pole widzenia i zasięg widoku, przeliczenia ekran ↔ świat. Stan kamery – kamera gracza
-- portu (godot/scripts/mw/mw_camera.gd, przeniesienie Camera i scripts/omw/camera) przez gospodarza.
-- getViewTransform – macierz widoku kamery renderującej; projekcja z przesunięciem – ostrosłup przesunięty.
local ctx = ...
local native, host, util = ctx.native, ctx.host, ctx.util
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly

local M = {}
local function rayResult(r)
    local hit = r ~= nil and r[1] == true
    local function v(a) return util.vector3(a[1], a[2], a[3]) end
    return readOnly({ hit = hit, hitPos = hit and v(r[2]) or nil, hitNormal = hit and v(r[3]) or nil,
        hitObject = (hit and r[4] ~= nil) and ctx.newObject(r[4], ctx.K_LOCAL) or nil })
end
local MODE = { Static = 0, FirstPerson = 1, ThirdPerson = 2, Vanity = 3, Preview = 4 }

-- Misc::FiniteValue (finitevalues.hpp): zły typ – błąd argumentu, NaN/nieskończoność – „Value must be a finite number”
local function finite(v, fn)
    if type(v) ~= 'number' then error('bad argument #1 to ' .. fn .. ': number expected, got ' .. type(v), 3) end
    if v ~= v or v == math.huge or v == -math.huge then error('Value must be a finite number', 0) end
    return v
end
local function bool(v, fn)
    if type(v) ~= 'boolean' then error('bad argument #1 to ' .. fn .. ': boolean expected, got ' .. type(v), 3) end
    return v
end
local function vec(v, fn, n)
    local ok = type(v) == 'userdata' and pcall(function() return v.x + v.y + (n == 3 and v.z or 0) end)
    if not ok then error('bad argument #1 to ' .. fn .. ': vector' .. n .. ' expected, got ' .. type(v), 3) end
    return v
end
local function v3(a) return util.vector3(a[1], a[2], a[3]) end
local function v2(a) return util.vector2(a[1], a[2]) end

local pkg = nil
function M.package()
    if pkg then return pkg end
    local api = {}
    api.MODE = strictReadOnly(MODE)
    api.getMode = function() return host('camera.get', 'mode') end
    api.getQueuedMode = function() return host('camera.get', 'queuedMode') end
    api.setMode = function(mode, force)
        if type(mode) ~= 'number' then error('bad argument #1 to setMode: number expected', 2) end
        host('camera.set', 'mode', mode, force == true)
    end
    api.allowCharacterDeferredRotation = function(v) host('camera.set', 'deferredRotation', bool(v, 'allowCharacterDeferredRotation')) end
    api.showCrosshair = function(v) host('camera.set', 'crosshair', bool(v, 'showCrosshair')) end
    api.getTrackedPosition = function() return v3(host('camera.get', 'trackedPosition')) end
    api.getPosition = function() return v3(host('camera.get', 'position')) end
    api.setStaticPosition = function(pos) vec(pos, 'setStaticPosition', 3); host('camera.set', 'staticPosition', { pos.x, pos.y, pos.z }) end
    for _, k in ipairs({ 'Pitch', 'Yaw', 'Roll', 'ExtraPitch', 'ExtraYaw', 'ExtraRoll' }) do
        local key = string.lower(k:sub(1, 1)) .. k:sub(2)
        api['get' .. k] = function() return host('camera.get', key) end
        api['set' .. k] = function(v) host('camera.set', key, finite(v, 'set' .. k)) end
    end
    api.getThirdPersonDistance = function() return host('camera.get', 'thirdPersonDistance') end
    api.setPreferredThirdPersonDistance = function(v)
        host('camera.set', 'preferredThirdPersonDistance', finite(v, 'setPreferredThirdPersonDistance'))
    end
    api.getFirstPersonOffset = function() return v3(host('camera.get', 'firstPersonOffset')) end
    api.setFirstPersonOffset = function(v) vec(v, 'setFirstPersonOffset', 3); host('camera.set', 'firstPersonOffset', { v.x, v.y, v.z }) end
    api.getFocalPreferredOffset = function() return v2(host('camera.get', 'focalPreferredOffset')) end
    api.setFocalPreferredOffset = function(v) vec(v, 'setFocalPreferredOffset', 2); host('camera.set', 'focalPreferredOffset', { v.x, v.y }) end
    api.getFocalTransitionSpeed = function() return host('camera.get', 'focalTransitionSpeed') end
    api.setFocalTransitionSpeed = function(v)
        host('camera.set', 'focalTransitionSpeed', finite(v, 'setFocalTransitionSpeed'))
    end
    -- World::getFocusRay: trafienie promienia, którym silnik wybrał obiekt w fokusie
    api.getFocusRay = function() return rayResult(host('camera.focusRay')) end
    api.instantTransition = function() host('camera.set', 'instantTransition', true) end
    api.getCollisionType = function() return host('camera.get', 'collisionType') end
    api.setCollisionType = function(v) host('camera.set', 'collisionType', finite(v, 'setCollisionType')) end
    api.getBaseFieldOfView = function() return host('camera.get', 'baseFieldOfView') end
    api.getFieldOfView = function() return host('camera.get', 'fieldOfView') end
    api.setFieldOfView = function(v) host('camera.set', 'fieldOfView', finite(v, 'setFieldOfView')) end
    api.getBaseViewDistance = function() return host('camera.get', 'baseViewDistance') end
    api.getViewDistance = function() return host('camera.get', 'viewDistance') end
    api.setViewDistance = function(v) host('camera.set', 'viewDistance', finite(v, 'setViewDistance')) end
    api.viewportToWorldVector = function(pos) vec(pos, 'viewportToWorldVector', 2); return v3(host('camera.viewportToWorld', pos.x, pos.y)) end
    api.worldToViewportVector = function(pos) vec(pos, 'worldToViewportVector', 3); return v3(host('camera.worldToViewport', pos.x, pos.y, pos.z)) end
    -- Camera::getViewMatrix (TransformM): z obrotu i przesunięcia kamery renderującej portu
    api.getViewTransform = function()
        local v = host('camera.get', 'viewTransform')
        return util.transform.move(util.vector3(v[1], v[2], v[3]))
            * util.transform.rotate(v[7], util.vector3(v[4], v[5], v[6]))
    end
    -- RenderingManager::get/setProjectionOffset (piksele, przesunięcie macierzy projekcji)
    api.getProjectionOffset = function() return v2(host('camera.get', 'projectionOffset')) end
    api.setProjectionOffset = function(v) vec(v, 'setProjectionOffset', 2); host('camera.set', 'projectionOffset', { v.x, v.y }) end
    pkg = readOnly(api)
    return pkg
end

return M
