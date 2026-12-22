-- OpenMWGodot – etap 11B, blok D: core.weather.
--
-- Odpowiednik apps/openmw/mwlua/weatherbindings.cpp (OpenMW 0.51): usertype Weather (właściwości MWWorld::Weather
-- z walidacją FiniteFloat / „Value must be greater than 0”), TimeOfDayInterpolatorFloat / Color, magazyn
-- WeatherWorldStore (#, [indeks], [identyfikator], ipairs/pairs), changeWeather oraz funkcje stanu pogody dla
-- aktywnej komórki (getCurrent, getNext, getTransition, getCurrentSunLightDirection, getCurrentSunVisibility,
-- getCurrentSunPercentage, getCurrentWindSpeed, getCurrentStormDirection). Stan pogody – MWWeather portu przez
-- gospodarza (godot/scripts/mw/mw_lua_host_ext.gd, „weather.*”).
local ctx = ...
local native, host, util = ctx.native, ctx.host, ctx.util
local readOnly = ctx.readOnly

local M = {}

-- Misc::FiniteValue (finitevalues.hpp)
local function finite(v)
    if type(v) ~= 'number' then error('bad argument: number expected, got ' .. type(v), 3) end
    if v ~= v or v == math.huge or v == -math.huge then error('Value must be a finite number', 0) end
    return v
end
local function finiteVec3(v)
    local ok = pcall(function() return v.x, v.y, v.z end)
    if not ok or type(v.x) ~= 'number' then error('bad argument: Vector3 expected', 3) end
    for _, c in ipairs({ v.x, v.y, v.z }) do
        if c ~= c or c == math.huge or c == -math.huge then error('Vector must contain finite numbers', 0) end
    end
    return { v.x, v.y, v.z }
end
local function colorArg(c)
    local ok, r, g, b, a = pcall(function() return c.r, c.g, c.b, c.a end)
    if not ok or type(r) ~= 'number' then error('bad argument: Color expected', 3) end
    return { r, g, b, a }
end
local function colorOf(t) return util.color.rgba(t[1], t[2], t[3], t[4]) end
-- Misc::ResourceHelpers::correctTexturePath(VFS::Path::toNormalized(...))
local function texturePath(p)
    return host('res.correct', { 'textures', 'bookart' }, p or '')
end
-- RefId::deserializeText: istniejący StringRefId albo pusty (nieznany tekst → brak dźwięku)
local function refIdText(v)
    if v == nil or v == '' then return '' end
    if type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 3) end
    if host('refid.known', v) then return v end
    -- identyfikatory utworzone przez Weather::Weather (Fallback: grzmoty, pętle deszczu i otoczenia, „rain”)
    local lv = string.lower(v)
    if lv == 'rain' then return v end
    for i = 0, (host('weather.count') or 0) - 1 do
        local d = host('weather.get', i)
        if d.rainLoopSoundID == lv or d.ambientLoopSoundID == lv then return v end
        for _, s in ipairs(d.thunderSoundID) do if s == lv then return v end end
    end
    return ''
end

local TOD = { 'sunrise', 'day', 'sunset', 'night' }
local TODI = { sunrise = 1, day = 2, sunset = 3, night = 4 }

-- TimeOfDayInterpolatorFloat / TimeOfDayInterpolatorColor (wskaźnik do pola pogody – odczyt i zapis na żywo)
local function interpolator(index, field, isColor)
    local mt = {}
    mt.__index = function(_, k)
        local i = TODI[k]
        if i == nil then return nil end
        local v = host('weather.get', index)[field][i]
        if isColor then return colorOf(v) end
        return v
    end
    mt.__newindex = function(_, k, v)
        if TODI[k] == nil then error("sol: cannot set (new_index) into this object", 2) end
        if isColor then host('weather.setTod', index, field, k, colorArg(v))
        else host('weather.setTod', index, field, k, finite(v)) end
    end
    mt.__tostring = function()
        return (isColor and 'TimeOfDayInterpolatorColor' or 'TimeOfDayInterpolatorFloat') .. ': ' .. field
    end
    return setmetatable({}, mt)
end

-- właściwości Weather: nazwa → {getter(d), setter(index, v)}
local function num(key, check)
    return {
        function(d) return d[key] end,
        function(i, v)
            v = finite(v)
            if check then check(v) end
            host('weather.set', i, key, v)
        end,
    }
end
local function positive(v) if v <= 0 then error('Value must be greater than 0', 0) end end
local function optString(key)
    return {
        function(d) if d[key] == '' then return nil end return d[key] end,
        function(i, v)
            if v ~= nil and type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 3) end
            host('weather.set', i, key, v or '')
        end,
    }
end
local function soundId(key)
    return {
        function(d) if d[key] == '' then return nil end return d[key] end,
        function(i, v) host('weather.set', i, key, refIdText(v)) end,
    }
end
local RO = {
    name = function(d) return d.name end,
    scriptId = function(d) return d.scriptId end,
    recordId = function(d) return d.recordId end,
    thunderSoundID = function(d)
        local t = {}
        for k, s in ipairs(d.thunderSoundID) do t[k] = s end
        return t
    end,
}
local RW = {
    windSpeed = num('windSpeed'),
    cloudSpeed = num('cloudSpeed'),
    cloudTexture = {
        function(d) return texturePath(d.cloudTexture) end,
        function(i, v)
            if type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 3) end
            host('weather.set', i, 'cloudTexture', v)
        end,
    },
    cloudsMaximumPercent = num('cloudsMaximumPercent', positive),
    isStorm = {
        function(d) return d.isStorm end,
        function(i, v) host('weather.set', i, 'isStorm', v and true or false) end,
    },
    stormDirection = {
        function(d) return util.vector3(d.stormDirection[1], d.stormDirection[2], d.stormDirection[3]) end,
        function(i, v) host('weather.set', i, 'stormDirection', finiteVec3(v)) end,
    },
    glareView = num('glareView'),
    rainSpeed = num('rainSpeed'),
    rainEntranceSpeed = num('rainEntranceSpeed', positive),
    rainEffect = optString('rainEffect'),
    rainMaxRaindrops = {
        function(d) return d.rainMaxRaindrops end,
        function(i, v)
            if type(v) ~= 'number' then error('bad argument: number expected, got ' .. type(v), 3) end
            host('weather.set', i, 'rainMaxRaindrops', math.floor(v))
        end,
    },
    rainDiameter = num('rainDiameter'),
    rainThreshold = num('rainThreshold'),
    rainMaxHeight = num('rainMaxHeight'),
    rainMinHeight = num('rainMinHeight'),
    rainLoopSoundID = soundId('rainLoopSoundID'),
    sunDiscSunsetColor = {
        function(d) return colorOf(d.sunDiscSunsetColor) end,
        function(i, v) host('weather.set', i, 'sunDiscSunsetColor', colorArg(v)) end,
    },
    ambientLoopSoundID = soundId('ambientLoopSoundID'),
    particleEffect = optString('particleEffect'),
    distantLandFogFactor = num('distantLandFogFactor'),
    distantLandFogOffset = num('distantLandFogOffset'),
}
local INTERP = { ambientColor = true, fogColor = true, skyColor = true, sunColor = true, landFogDepth = false }

local weathers = {}
local function weather(index)
    if index == nil then return nil end
    local w = weathers[index]
    if w then return w end
    local interps = {}
    local mt = {}
    mt.__index = function(_, k)
        local isColor = INTERP[k]
        if isColor ~= nil then
            interps[k] = interps[k] or interpolator(index, k, isColor)
            return interps[k]
        end
        local ro = RO[k]
        if ro then return ro(host('weather.get', index)) end
        local rw = RW[k]
        if rw then return rw[1](host('weather.get', index)) end
        return nil
    end
    mt.__newindex = function(_, k, v)
        local rw = RW[k]
        if rw == nil then error("sol: cannot set (new_index) into this object", 2) end
        rw[2](index, v)
    end
    mt.__tostring = function() return 'Weather[' .. host('weather.get', index).name .. ']' end
    w = setmetatable({}, mt)
    weathers[index] = w
    return w
end
local function indexOf(w)
    for i, x in pairs(weathers) do if x == w then return i end end
    return nil
end

-- overloadForActiveCell: GCell / LCell; komórka nieaktywna (albo wnętrze przy requireExterior) → wynik pusty
local function activeCell(cell, requireExterior, fn)
    local id = ctx.cellIdOf(cell)
    if id == nil then
        error(fn .. ': No matching function call takes this number of arguments and the specified types', 3)
    end
    local s = host('weather.cellActive', id)
    if not s.active then return false end
    if requireExterior and not s.exterior then return false end
    return true
end

local api = nil
function M.coreWeather()
    if api then return api end
    local a = {}
    a.changeWeather = function(regionId, w)
        if type(regionId) ~= 'string' then error('bad argument #1 to changeWeather (string expected)', 2) end
        local idx = indexOf(w)
        if idx == nil then error('bad argument #2 to changeWeather (Weather expected)', 2) end
        -- ESMStore::get<ESM::Region>().find(region): „Region '<id>' not found”
        local key = string.lower(regionId)
        if host('regions.raw', key) == nil then
            local shown = host('refid.known', regionId) and ('"' .. regionId .. '"') or 'Empty{}'
            error("Region '" .. shown .. "' not found", 0)
        end
        host('weather.change', key, idx)
    end
    local function count() return host('weather.count') or 0 end
    local store
    store = native.newProxy({
        len = function() return count() end,
        index = function(k)
            if type(k) == 'number' then
                local i = math.floor(k) - 1
                if i >= 0 and i < count() then return weather(i) end
                return nil
            elseif type(k) == 'string' then
                return weather(host('weather.index', k))
            end
        end,
        pairs = function()
            return function(_, i)
                i = i + 1
                if i <= count() then return i, weather(i - 1) end
            end, store, 0
        end,
        tostring = function() return '{' .. count() .. ' Weather records}' end,
    })
    a.records = store
    a.getCurrent = function(cell)
        if not activeCell(cell, true, 'getCurrent') then return nil end
        return weather(host('weather.state').current)
    end
    a.getNext = function(cell)
        if not activeCell(cell, true, 'getNext') then return nil end
        local n = host('weather.state').next
        if n < 0 then return nil end
        return weather(n)
    end
    a.getTransition = function(cell)
        if not activeCell(cell, true, 'getTransition') then return nil end
        return host('weather.state').transition
    end
    a.getCurrentSunLightDirection = function(cell)
        if not activeCell(cell, false, 'getCurrentSunLightDirection') then return nil end
        -- sunPos.normalize(); return -sunPos
        local p = host('weather.sunLight')
        local l = math.sqrt(p[1] * p[1] + p[2] * p[2] + p[3] * p[3] + p[4] * p[4])
        if l > 0 then for k = 1, 4 do p[k] = p[k] / l end end
        return util.vector4(-p[1], -p[2], -p[3], -p[4])
    end
    a.getCurrentSunVisibility = function(cell)
        if not activeCell(cell, true, 'getCurrentSunVisibility') then return nil end
        return host('weather.sunVisibility')
    end
    a.getCurrentSunPercentage = function(cell)
        if not activeCell(cell, true, 'getCurrentSunPercentage') then return nil end
        return host('weather.sunPercentage')
    end
    a.getCurrentWindSpeed = function(cell)
        if not activeCell(cell, true, 'getCurrentWindSpeed') then return nil end
        return host('weather.state').wind
    end
    a.getCurrentStormDirection = function(cell)
        if not activeCell(cell, true, 'getCurrentStormDirection') then return nil end
        local s = host('weather.state').storm
        return util.vector3(s[1], s[2], s[3])
    end
    api = readOnly(a)
    return api
end

return M
