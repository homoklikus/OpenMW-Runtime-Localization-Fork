-- OpenMWGodot – etap 11B, blok D: core.weather.
--
-- Odpowiednik apps/openmw/mwlua/weatherbindings.cpp (OpenMW 0.52): usertype Weather (właściwości MWWorld::Weather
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
-- VFS::Path::Normalized: małe litery, „/”, bez powtórzeń i początkowego „/”
local function vfsNormal(p)
    return (string.gsub(string.gsub(string.gsub(string.lower(p), '\\', '/'), '/+', '/'), '^/', ''))
end
-- RefId::deserializeText: istniejący StringRefId albo pusty (nieznany tekst → brak dźwięku)
local function refIdText(v)
    if v == nil or v == '' then return '' end
    if type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 3) end
    if host('refid.known', v) then return v end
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
            host('weather.set', i, key, v and vfsNormal(v) or '')
        end,
    }
end
local function soundId(key)
    return {
        function(d) if d[key] == '' then return nil end return d[key] end,
        function(i, v) host('weather.set', i, key, refIdText(v)) end,
    }
end
local function boolean(key)
    return {
        function(d) return d[key] end,
        function(i, v)
            if type(v) ~= 'boolean' then error('bad argument: boolean expected, got ' .. type(v), 3) end
            host('weather.set', i, key, v)
        end,
    }
end
local function vec3(key)
    return {
        function(d) return util.vector3(d[key][1], d[key][2], d[key][3]) end,
        function(i, v) host('weather.set', i, key, finiteVec3(v)) end,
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
        function(d) return d.cloudTexture end,
        function(i, v)
            if type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 3) end
            host('weather.set', i, 'cloudTexture', texturePath(v))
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
    transitionDelta = num('transitionDelta'), thunderFrequency = num('thunderFrequency'),
    thunderThreshold = num('thunderThreshold'), flashDecrement = num('flashDecrement'),
    stormParticleRotation = vec3('stormParticleRotation'), hasRipples = boolean('hasRipples'),
    canUseTorches = boolean('canUseTorches'), isOccluded = boolean('isOccluded'),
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
    mt.__tostring = function() return 'Weather["' .. host('weather.get', index).shown .. '"]' end
    w = setmetatable({}, mt)
    weathers[index] = w
    return w
end
local function indexOf(w)
    for i, x in pairs(weathers) do if x == w then return i end end
    return nil
end

-- --- openmw.content.weathers (contentbindings.cpp 0.52): rekordy modyfikowalne – także thunderSoundID i pory dnia ----
local function setInterp(index, field, isColor, v)
    if v == nil then
        for _, k in ipairs(TOD) do host('weather.setTod', index, field, k, isColor and { 0, 0, 0, 0 } or 0) end
        return
    end
    for _, k in ipairs(TOD) do
        local x = v[k]
        if x ~= nil then host('weather.setTod', index, field, k, isColor and colorArg(x) or finite(x)) end
    end
end
local function setThunder(index, v)
    local out = { '', '', '', '' }
    if v ~= nil then
        if #v > 4 then error('cannot specify more than 4 thunder sound ids', 0) end
        for i = 1, #v do out[i] = refIdText(v[i]) end
    end
    host('weather.set', index, 'thunderSoundID', out)
end
local function thunderView(index)
    local proxy
    local function list() return host('weather.get', index).thunderSoundID end
    local function get(i) local x = list()[i]; if x == '' then return nil end; return x end
    proxy = native.newProxy({
        len = function() return 4 end,
        index = function(i) return type(i) == 'number' and get(i) or nil end,
        newindex = function(i, v)
            if type(i) ~= 'number' or i < 1 or i > 4 then error('index out of range', 0) end
            local l = list()
            l[i] = refIdText(v)
            host('weather.set', index, 'thunderSoundID', l)
        end,
        pairs = function()
            return function(_, i) i = i + 1; if i <= 4 then return i, get(i) end end, proxy, 0
        end,
    })
    return proxy
end
local mutables = setmetatable({}, { __mode = 'k' })
local function mutableWeather(id)
    local function idx() local i = host('weather.index', id); if i == nil then error('Record no longer exists', 0) end; return i end
    local m = setmetatable({}, {
        __index = function(_, k)
            if k == 'thunderSoundID' then return thunderView(idx()) end
            return weather(idx())[k]
        end,
        __newindex = function(_, k, v)
            local i = idx()
            if k == 'thunderSoundID' then return setThunder(i, v) end
            if INTERP[k] ~= nil then return setInterp(i, k, INTERP[k], v) end
            if k == 'name' and type(v) == 'string' or k == 'scriptId' and type(v) == 'number' then
                host('weather.set', i, k, v)
                return
            end
            weather(i)[k] = v
        end,
        __tostring = function() return tostring(weather(idx())) end,
    })
    mutables[m] = id
    return m
end
-- tableToWeather: szablon, potem pola tabeli
local TABLE_FIELDS = { 'name', 'scriptId', 'windSpeed', 'cloudSpeed', 'cloudTexture', 'cloudsMaximumPercent', 'isStorm',
    'stormDirection', 'glareView', 'rainSpeed', 'rainEntranceSpeed', 'rainEffect', 'rainMaxRaindrops', 'rainDiameter',
    'rainThreshold', 'rainMaxHeight', 'rainMinHeight', 'rainLoopSoundID', 'sunDiscSunsetColor', 'ambientLoopSoundID',
    'particleEffect', 'distantLandFogFactor', 'distantLandFogOffset', 'thunderSoundID', 'ambientColor', 'fogColor',
    'skyColor', 'sunColor', 'landFogDepth', 'transitionDelta', 'thunderFrequency', 'thunderThreshold', 'flashDecrement',
    'stormParticleRotation', 'hasRipples', 'canUseTorches', 'isOccluded' }
function M.content(validateId)
    host('weather.contentBegin')
    local function count() return host('weather.count') or 0 end
    local function idAt(i) return i >= 0 and i < count() and host('weather.get', i).shown or nil end
    local store
    store = native.newProxy({
        len = count,
        index = function(k)
            local id
            if type(k) == 'number' then id = idAt(math.floor(k) - 1)
            elseif type(k) == 'string' then local i = host('weather.index', k); id = i ~= nil and idAt(i) or nil end
            return id and mutableWeather(id) or nil
        end,
        newindex = function(k, v)
            local id = validateId(k)
            if v == nil then host('weather.contentErase', id); return end
            if type(v) ~= 'table' then error('bad argument: record table expected', 0) end
            local tpl = mutables[v] and v or v.template
            local src = nil
            if tpl ~= nil then
                local tid = mutables[tpl]
                src = tid and host('weather.index', tid) or nil
                if src == nil then
                    local ok, rid = pcall(function() return tpl.recordId end)
                    src = ok and type(rid) == 'string' and host('weather.index', rid) or nil
                end
                if src == nil then error('template must be a record of the same type', 0) end
            end
            host('weather.contentNew', id, src)
            if mutables[v] then return end
            local m = mutableWeather(id)
            for _, f in ipairs(TABLE_FIELDS) do if v[f] ~= nil then m[f] = v[f] end end
        end,
        pairs = function()
            return function(_, i)
                i = i + 1
                local id = idAt(i - 1)
                if id ~= nil then return i, mutableWeather(id) end
            end, store, 0
        end,
        tostring = function() return 'userdata: ' .. (tostring({}):match('0x%x+') or '0x0') end,
    })
    return readOnly({ records = store })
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
    -- MWRender::MoonState::Phase
    a.MOON_PHASE = ctx.strictReadOnly({ Full = 0, WaningGibbous = 1, ThirdQuarter = 2, WaningCrescent = 3, New = 4,
        WaxingCrescent = 5, FirstQuarter = 6, WaxingGibbous = 7 })
    a.getCurrentMoons = function(cell)
        if not activeCell(cell, true, 'getCurrentMoons') then return nil end
        local out = {}
        for i, m in ipairs(host('weather.moons') or {}) do out[i] = readOnly(m) end
        return readOnly(out)
    end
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
