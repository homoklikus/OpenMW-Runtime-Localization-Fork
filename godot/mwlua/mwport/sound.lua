-- OpenMWGodot – etap 11B: openmw.ambient i core.sound.
--
-- Odpowiednik apps/openmw/mwlua/soundbindings.cpp (OpenMW 0.51): te same opcje (loop, volume, pitch, timeOffset,
-- scale; fadeOut dla muzyki), błędy obiektów („Local scripts can only modify object they are attached to.”),
-- ambient bez pozycji (MWSound::PlayMode NoEnv / NoEnvNoScaling). Odtwarzanie – system dźwięku portu (MWAudio,
-- MWMusic) przez gospodarza.
local ctx = ...
local native, host = ctx.native, ctx.host
local isObject, objectId, objectKind = ctx.isObject, ctx.objectId, ctx.objectKind
local K_LOCAL = ctx.K_LOCAL
local readOnly = ctx.readOnly

local M = {}

local function playArgs(options)
    local a = { loop = false, volume = 1, pitch = 1, timeOffset = 0, scale = true }
    if options ~= nil then
        if type(options) ~= 'table' then error('bad argument: options table expected', 3) end
        if options.loop ~= nil then a.loop = options.loop == true end
        if options.volume ~= nil then a.volume = tonumber(options.volume) or 1 end
        if options.pitch ~= nil then a.pitch = tonumber(options.pitch) or 1 end
        if options.timeOffset ~= nil then a.timeOffset = tonumber(options.timeOffset) or 0 end
        if options.scale ~= nil then a.scale = options.scale == true end
    end
    return a
end

local function str(v, fn, n)
    if type(v) ~= 'string' then error('bad argument #' .. n .. ' to ' .. fn .. ': string expected, got ' .. type(v), 3) end
    return v
end

-- VFS::Path::Normalized
local function file(v, fn) return (string.gsub(string.lower(str(v, fn, 1)), '\\', '/')) end

local ambient = nil
function M.ambient()
    if ambient then return ambient end
    local api = {}
    api.playSound = function(soundId, options)
        host('sound.play', '', string.lower(str(soundId, 'playSound', 1)), playArgs(options))
    end
    api.playSoundFile = function(fileName, options)
        host('sound.playFile', '', file(fileName, 'playSoundFile'), playArgs(options))
    end
    api.stopSound = function(soundId) host('sound.stop', '', string.lower(str(soundId, 'stopSound', 1))) end
    api.stopSoundFile = function(fileName) host('sound.stopFile', '', file(fileName, 'stopSoundFile')) end
    api.isSoundPlaying = function(soundId)
        return host('sound.isPlaying', '', string.lower(str(soundId, 'isSoundPlaying', 1)))
    end
    api.isSoundFilePlaying = function(fileName)
        return host('sound.isFilePlaying', '', file(fileName, 'isSoundFilePlaying'))
    end
    api.streamMusic = function(fileName, options)
        local fade = 1
        if options ~= nil and options.fadeOut ~= nil then fade = tonumber(options.fadeOut) or 1 end
        host('music.stream', file(fileName, 'streamMusic'), fade)
    end
    api.say = function(fileName, text)
        host('sound.say', '', file(fileName, 'say'), text)
    end
    api.stopSay = function() host('sound.stopSay', '') end
    api.isSayActive = function() return host('sound.isSayActive', '') end
    api.isMusicPlaying = function() return host('music.isPlaying') end
    api.stopMusic = function() host('music.stop') end
    ambient = readOnly(api)
    return ambient
end

-- objectvariant.cpp: ObjectVariant(sol::object)
local function checkObj(o)
    if not isObject(o) then error('Expected game object, got: ' .. tostring(o), 0) end
end
local function mutableObj(o)
    checkObj(o)
    if objectKind(o) == K_LOCAL then error('Local scripts can only modify object they are attached to.', 0) end
    return objectId(o)
end
local function anyObj(o)
    checkObj(o)
    return objectId(o)
end

local coreSound = nil
function M.coreSound(records, record)
    if coreSound then return coreSound end
    local api = { records = records, record = record }
    api.isEnabled = function() return host('sound.isEnabled') end
    api.playSound3d = function(soundId, object, options)
        local okv, x, y, z = pcall(function() return object.x, object.y, object.z end)
        if okv and type(z) == 'number' then -- 0.52: pozycja zamiast obiektu
            host('sound.playAt', { x, y, z }, string.lower(str(soundId, 'playSound3d', 1)), playArgs(options))
            return
        end
        host('sound.play', mutableObj(object), string.lower(str(soundId, 'playSound3d', 1)), playArgs(options))
    end
    api.playSoundFile3d = function(fileName, object, options)
        host('sound.playFile', mutableObj(object), file(fileName, 'playSoundFile3d'), playArgs(options))
    end
    api.stopSound3d = function(soundId, object)
        host('sound.stop', mutableObj(object), string.lower(str(soundId, 'stopSound3d', 1)))
    end
    api.stopSoundFile3d = function(fileName, object)
        host('sound.stopFile', mutableObj(object), file(fileName, 'stopSoundFile3d'))
    end
    api.isSoundPlaying = function(soundId, object)
        return host('sound.isPlaying', anyObj(object), string.lower(str(soundId, 'isSoundPlaying', 1)))
    end
    api.isSoundFilePlaying = function(fileName, object)
        return host('sound.isFilePlaying', anyObj(object), file(fileName, 'isSoundFilePlaying'))
    end
    api.say = function(fileName, object, text)
        host('sound.say', mutableObj(object), file(fileName, 'say'), text)
    end
    api.stopSay = function(object) host('sound.stopSay', mutableObj(object)) end
    api.isSayActive = function(object) return host('sound.isSayActive', anyObj(object)) end
    coreSound = readOnly(api)
    return coreSound
end

return M
