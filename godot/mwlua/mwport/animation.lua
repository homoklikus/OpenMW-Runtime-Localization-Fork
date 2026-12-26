-- OpenMWGodot – etap 11B: openmw.animation (skrypty lokalne).
--
-- Odpowiednik apps/openmw/mwlua/animationbindings.cpp (OpenMW 0.51) na warstwach animacji portu
-- (godot/scripts/mw/mw_anim_layers.gd – przeniesienie MWRender::Animation: stany grup, priorytety na grupę kości,
-- maska, klucze start/stop/pętle, autowyłączanie). Zmiany tylko dla `openmw.self` (SelfObject), odczyt dla
-- dowolnego aktora. Kolejka animacji (playQueued, clearAnimationQueue) – mw_anim_queue.gd (CharacterController
-- mAnimQueue), efekty VFX – MWSpellVfx.add_effect/Vfx.remove (Animation::addEffect), skipAnimationThisFrame –
-- pominięcie kroku warstw w klatce (SkipAnim). Czasy (getCurrentTime,
-- getTextKeyTime) liczone są względem klipu grupy (port: klip na grupę), nie względem pliku KF jak w OpenMW.
local ctx = ...
local native, host = ctx.native, ctx.host
local isObject, objectId, objectKind = ctx.isObject, ctx.objectId, ctx.objectKind
local K_SELF = ctx.K_SELF
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly

local util = ctx.util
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
                error('Priority table must consist of BoneGroup-Priority pairs only', 0)
            end
            if g < 0 or g >= 4 then error('Invalid bonegroup: ' .. string.format('%d', g), 0) end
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
        if type(boneGroup) ~= 'number' then error('bad argument #2 to getActiveGroup: number expected', 2) end
        if boneGroup < 0 or boneGroup >= 4 then error('Invalid bonegroup: ' .. string.format('%d', boneGroup), 0) end
        return call('anim.query', anyObj(o, 'getActiveGroup'), 'activeGroup', boneGroup)
    end
    api.cancel = function(o, group) call('anim.cancel', selfObj(o, 'cancel'), group) end
    api.setLoopingEnabled = function(o, group, enabled) call('anim.setLooping', selfObj(o, 'setLoopingEnabled'), group, enabled == true) end
    api.setSpeed = function(o, group, speed)
        if type(speed) ~= 'number' then error('bad argument #3 to setSpeed: number expected', 2) end
        if speed ~= speed or speed == math.huge or speed == -math.huge then error('Value must be a finite number', 0) end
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
    -- MechanicsManager::skipAnimation (SkipAnim): pominięcie aktualizacji animacji w tej klatce
    api.skipAnimationThisFrame = function(o) call('anim.skip', selfObj(o, 'skipAnimationThisFrame')) end
    -- CharacterController::playGroupLua / clearAnimQueue (kolejka animacji)
    api.playQueued = function(o, group, options)
        local id = selfObj(o, 'playQueued')
        if type(group) ~= 'string' then error('bad argument #2 to playQueued: string expected', 2) end
        local opt = { loops = 4294967295, speed = 1, startKey = 'start', stopKey = 'stop', forceLoop = false }
        if options ~= nil then
            if type(options) ~= 'table' then error('bad argument #3 to playQueued: table expected', 2) end
            for k in pairs(opt) do if options[k] ~= nil then opt[k] = options[k] end end
        else
            opt.loops = 2147483647
        end
        call('anim.playQueued', id, group, opt)
    end
    api.clearAnimationQueue = function(o, clearScripted)
        call('anim.clearQueue', selfObj(o, 'clearAnimationQueue'), clearScripted == true)
    end
    -- Animation::addEffect / removeEffect / removeEffects (akcje)
    api.addVfx = function(o, model, options)
        local id = selfObj(o, 'addVfx')
        if type(model) ~= 'string' then error('bad argument #2 to addVfx: string expected', 2) end
        local opt = { vfxId = '', loop = false, boneName = '', particleTextureOverride = '', useAmbientLight = true, autoTransform = true }
        if options ~= nil then for k in pairs(opt) do if options[k] ~= nil then opt[k] = options[k] end end end
        -- transform (TransformM / TransformQ): macierz wierszami obraz osi X, Y, Z i przesunięcie
        local tr = options ~= nil and options.transform or nil
        if tr ~= nil then
            local ok, o = pcall(function() return tr:apply(util.vector3(0, 0, 0)) end)
            if ok then
                local m = { o.x, o.y, o.z }
                for _, axis in ipairs({ util.vector3(1, 0, 0), util.vector3(0, 1, 0), util.vector3(0, 0, 1) }) do
                    local v = tr:apply(axis) - o
                    m[#m + 1], m[#m + 2], m[#m + 3] = v.x, v.y, v.z
                end
                for _, v in ipairs(m) do
                    if v ~= v or v == math.huge or v == -math.huge then error("Transform provided for 'addVfx' is invalid", 2) end
                end
                opt.transform = m
            end
        end
        native.addAction(function() call('anim.addVfx', id, model, opt) end, 'addVfxAction')
    end
    api.addGlow = function(o, options)
        local id = selfObj(o, 'addGlow')
        local c, d = options.color, options.duration
        if c == nil then error('bad argument: color expected', 2) end
        if type(d) ~= 'number' or d ~= d or d == math.huge or d == -math.huge then error('Value must be a finite number', 0) end
        native.addAction(function() call('anim.addGlow', id, { c.r, c.g, c.b, c.a }, d) end, 'addGlowAction')
    end
    api.removeVfx = function(o, vfxId)
        local id = selfObj(o, 'removeVfx')
        native.addAction(function() call('anim.removeVfx', id, tostring(vfxId)) end, 'removeVfxAction')
    end
    api.removeAllVfx = function(o)
        local id = selfObj(o, 'removeAllVfx')
        native.addAction(function() call('anim.removeAllVfx', id) end, 'removeVfxAction')
    end
    pkg = readOnly(api)
    return pkg
end

return M
