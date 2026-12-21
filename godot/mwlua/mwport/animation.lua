-- OpenMWGodot – etap 11B: openmw.animation (skrypty lokalne).
--
-- Odpowiednik apps/openmw/mwlua/animationbindings.cpp (OpenMW 0.51) na warstwach animacji portu
-- (godot/scripts/mw/mw_anim_layers.gd – przeniesienie MWRender::Animation: stany grup, priorytety na grupę kości,
-- maska, klucze start/stop/pętle, autowyłączanie). Zmiany tylko dla `openmw.self` (SelfObject), odczyt dla
-- dowolnego aktora. Kolejka animacji (playQueued, clearAnimationQueue – CharacterController) oraz efekty VFX
-- oraz skipAnimationThisFrame (SkipAnim) nie są przeniesione: zwracają błąd. Czasy (getCurrentTime,
-- getTextKeyTime) liczone są względem klipu grupy (port: klip na grupę), nie względem pliku KF jak w OpenMW.
local ctx = ...
local native, host = ctx.native, ctx.host
local isObject, objectId, objectKind = ctx.isObject, ctx.objectId, ctx.objectKind
local K_SELF = ctx.K_SELF
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly

local M = {}

local PRIORITY = { Default = 0, WeaponLowerBody = 1, SneakIdleLowerBody = 2, SwimIdle = 3, Jump = 4, Movement = 5,
    Hit = 6, Weapon = 7, Block = 8, Knockdown = 9, Torch = 10, Storm = 11, Death = 12, Scripted = 13 }
local BLEND_MASK = { LowerBody = 1, Torso = 2, LeftArm = 4, RightArm = 8, UpperBody = 14, All = 15 }
local BONE_GROUP = { LowerBody = 0, Torso = 1, LeftArm = 2, RightArm = 3 }

local function anyObj(o, fn)
    if not isObject(o) then error('bad argument #1 to ' .. fn .. ': GameObject expected', 3) end
    return objectId(o)
end
local function selfObj(o, fn)
    if not (isObject(o) and objectKind(o) == K_SELF) then
        error('bad argument #1 to ' .. fn .. ' (SelfObject expected, got ' .. (isObject(o) and 'GameObject' or type(o)) .. ')', 3)
    end
    return objectId(o)
end
local function call(op, ...)
    local r = host(op, ...)
    return r
end

-- getPriorityArgument: liczba (wszystkie grupy kości) albo tablica BoneGroup → Priority
local function priorityArg(options)
    local p = options.priority
    if type(p) == 'number' then return p end
    if type(p) == 'table' then
        local res = { 0, 0, 0, 0 }
        for g, v in pairs(p) do
            if type(g) ~= 'number' or type(v) ~= 'number' then
                error('Priority table must consist of BoneGroup-Priority pairs only', 3)
            end
            if g < 0 or g >= 4 then error('Invalid bonegroup: ' .. tostring(g), 3) end
            res[g + 1] = v
        end
        return res
    end
    return PRIORITY.Default
end

local pkg = nil
function M.package()
    if pkg then return pkg end
    local api = {}
    api.PRIORITY = strictReadOnly(PRIORITY)
    api.BLEND_MASK = strictReadOnly(BLEND_MASK)
    api.BONE_GROUP = strictReadOnly(BONE_GROUP)
    api.hasAnimation = function(o) return call('anim.has', anyObj(o, 'hasAnimation')) end
    api.hasGroup = function(o, group) return call('anim.query', anyObj(o, 'hasGroup'), 'hasGroup', group) end
    api.hasBone = function(o, bone) return call('anim.query', anyObj(o, 'hasBone'), 'hasBone', bone) end
    api.getTextKeyTime = function(o, key) return call('anim.query', anyObj(o, 'getTextKeyTime'), 'textKeyTime', key) end
    api.isPlaying = function(o, group) return call('anim.query', anyObj(o, 'isPlaying'), 'isPlaying', group) end
    api.getCurrentTime = function(o, group) return call('anim.query', anyObj(o, 'getCurrentTime'), 'currentTime', group) end
    api.isLoopingAnimation = function(o, group) return call('anim.query', anyObj(o, 'isLoopingAnimation'), 'isLooping', group) end
    api.getCompletion = function(o, group) return call('anim.query', anyObj(o, 'getCompletion'), 'completion', group) end
    api.getLoopCount = function(o, group) return call('anim.query', anyObj(o, 'getLoopCount'), 'loopCount', group) end
    api.getSpeed = function(o, group) return call('anim.query', anyObj(o, 'getSpeed'), 'speed', group) end
    api.getActiveGroup = function(o, boneGroup)
        if type(boneGroup) ~= 'number' or boneGroup < 0 or boneGroup >= 4 then
            error('Invalid bonegroup: ' .. tostring(boneGroup), 2)
        end
        return call('anim.query', anyObj(o, 'getActiveGroup'), 'activeGroup', boneGroup)
    end
    api.cancel = function(o, group) call('anim.cancel', selfObj(o, 'cancel'), group) end
    api.setLoopingEnabled = function(o, group, enabled) call('anim.setLooping', selfObj(o, 'setLoopingEnabled'), group, enabled == true) end
    api.setSpeed = function(o, group, speed)
        if type(speed) ~= 'number' or speed ~= speed then error('bad argument #3 to setSpeed: finite number expected', 2) end
        call('anim.setSpeed', selfObj(o, 'setSpeed'), group, speed)
    end
    api.playBlended = function(o, group, options)
        local id = selfObj(o, 'playBlended')
        if type(group) ~= 'string' then error('bad argument #2 to playBlended: string expected', 2) end
        if type(options) ~= 'table' then error('bad argument #3 to playBlended: table expected', 2) end
        call('anim.play', id, string.lower(group), {
            loops = options.loops or 0, priority = priorityArg(options), blendMask = options.blendMask or 15,
            autoDisable = options.autoDisable ~= false, speed = options.speed or 1.0,
            startKey = options.startKey or 'start', stopKey = options.stopKey or 'stop',
            startPoint = options.startPoint or 0.0, forceLoop = options.forceLoop == true,
        })
    end
    api.skipAnimationThisFrame = function() error('animation.skipAnimationThisFrame is not implemented in the port', 2) end
    api.playQueued = function() error('animation.playQueued is not implemented in the port (no CharacterController queue)', 2) end
    api.clearAnimationQueue = function() error('animation.clearAnimationQueue is not implemented in the port', 2) end
    api.addVfx = function() error('animation.addVfx is not implemented in the port', 2) end
    api.removeVfx = function() error('animation.removeVfx is not implemented in the port', 2) end
    api.removeAllVfx = function() error('animation.removeAllVfx is not implemented in the port', 2) end
    pkg = readOnly(api)
    return pkg
end

return M
