-- OpenMWGodot – etap 11B: statystyki aktorów i rekordy statystyk.
--
-- Odpowiednik apps/openmw/mwlua/stats.cpp (OpenMW 0.51): Actor.stats (level, dynamic, attributes, ai),
-- NPC.stats (skills, reputation), core.stats (Attribute, Skill). Semantyka zapisu jak w OpenMW:
--  * zmieniać można tylko statystyki `openmw.self` (inaczej „Allowed only in local scripts for 'openmw.self'.”);
--  * zapis trafia do pamięci podręcznej obiektu (SelfObject::cacheStat), odczyt widzi ją od razu, a gra dostaje
--    zmiany w jednej opóźnionej akcji „StatUpdateAction” (LocalScripts::applyStatsCache);
--  * statystyki dostępne tylko dla właściwych typów (create() zwraca nil: aktor / NPC).
-- Wartości stanu gry pochodzą od gospodarza (mw_lua_host.gd: actor.stat, actor.setStats, stats.*Records).
local ctx = ...
local native, host = ctx.native, ctx.host
local objectId, objectKind, isObject = ctx.objectId, ctx.objectKind, ctx.isObject
local K_SELF = ctx.K_SELF
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly

local M = {}

-- --- pamięć podręczna zapisów (SelfObject::mStatsCache) -------------------------------------------------------
local caches = {} -- id obiektu → { klucz → {kind, index, prop, value} }

local function cacheKey(kind, index, prop) return kind .. '\0' .. tostring(index) .. '\0' .. prop end

local function requireSelf(o)
    if not (isObject(o) and objectKind(o) == K_SELF) then
        error("Allowed only in local scripts for 'openmw.self'.", 3)
    end
end

local function cacheStat(o, kind, index, prop, value)
    requireSelf(o)
    local id = objectId(o)
    local c = caches[id]
    if c == nil then
        c = {}
        caches[id] = c
        native.addAction(function()
            local entries = caches[id]
            caches[id] = nil
            if entries == nil then return end
            local list = {}
            for _, e in pairs(entries) do list[#list + 1] = e end
            host('actor.setStats', id, list)
        end, 'StatUpdateAction')
    end
    c[cacheKey(kind, index, prop)] = { kind = kind, index = index, prop = prop, value = value }
end

local function getValue(o, kind, index, prop)
    if objectKind(o) == K_SELF then
        local c = caches[objectId(o)]
        local e = c and c[cacheKey(kind, index, prop)]
        if e ~= nil then return e.value end
    end
    return host('actor.stat', objectId(o), kind, index, prop)
end

local function toNumber(v, fn)
    if type(v) ~= 'number' then error('bad argument to ' .. fn .. ': number expected, got ' .. type(v), 3) end
    return v
end

-- obiekt statystyki: pola z getterami/setterami (sol::property), nieznane pola – nil, zapis nieznanego – błąd
local function statObject(name, o, kind, index, props, readonlyProps)
    local s = {}
    return setmetatable(s, {
        __index = function(_, k)
            if props[k] then return getValue(o, kind, index, k) end
            local f = readonlyProps and readonlyProps[k]
            if f then return f(o) end
            return nil
        end,
        __newindex = function(_, k, v)
            if props[k] then
                cacheStat(o, kind, index, k, toNumber(v, name .. '.' .. k))
                return
            end
            error('sol: cannot set (new_index) into this object', 2)
        end,
        __tostring = function() return name end,
    })
end

local function info(o)
    if not isObject(o) then error('bad argument #1: GameObject expected, got ' .. type(o), 3) end
    return host('obj.info', objectId(o))
end
local function isActor(o)
    local i = info(o)
    return i ~= nil and i.actor == true
end
local function isNpc(o)
    local i = info(o)
    return i ~= nil and (i.type == 'NPC' or i.type == 'Player')
end

-- --- Actor.stats -------------------------------------------------------------------------------------------
local DYN = { 'health', 'magicka', 'fatigue' }
local DYN_PROPS = { base = true, current = true, modifier = true }
local ATTR_PROPS = { base = true, damage = true, modifier = true }
local SKILL_PROPS = { base = true, damage = true, modifier = true, progress = true }
local AI_PROPS = { base = true, modifier = true }

local function modifiedOf(o, kind, index)
    local base = getValue(o, kind, index, 'base')
    local damage = getValue(o, kind, index, 'damage')
    local modifier = getValue(o, kind, index, 'modifier')
    return math.max(0, base - damage + modifier) -- AttributeValue::getModified / SkillValue::getModified
end

local function attributeIds() return host('stats.attributeIds') or {} end
local function skillIds() return host('stats.skillIds') or {} end

local function makeLevelStat(o)
    local incAttr = setmetatable({}, {
        __index = function(_, attr)
            if not isNpc(o) then return nil end
            return getValue(o, 'skillIncreasesForAttribute', attr, 'value')
        end,
        __newindex = function(_, attr, v)
            if not isNpc(o) then return end
            cacheStat(o, 'skillIncreasesForAttribute', attr, 'value', toNumber(v, 'skillIncreasesForAttribute'))
        end,
    })
    local incSpec = setmetatable({}, {
        __index = function(_, spec)
            if not isNpc(o) then return nil end
            return getValue(o, 'skillIncreasesForSpecialization', spec, 'value')
        end,
        __newindex = function(_, spec, v)
            if not isNpc(o) then return end
            cacheStat(o, 'skillIncreasesForSpecialization', spec, 'value',
                toNumber(v, 'skillIncreasesForSpecialization'))
        end,
    })
    return setmetatable({}, {
        __index = function(_, k)
            if k == 'current' then return getValue(o, 'level', 0, 'current') end
            if k == 'progress' then
                if not isNpc(o) then return nil end
                return getValue(o, 'level', 0, 'progress')
            end
            if k == 'skillIncreasesForAttribute' then return incAttr end
            if k == 'skillIncreasesForSpecialization' then return incSpec end
            return nil
        end,
        __newindex = function(_, k, v)
            if k == 'current' then
                cacheStat(o, 'level', 0, 'current', toNumber(v, 'LevelStat.current'))
            elseif k == 'progress' then
                if not isNpc(o) then return end
                cacheStat(o, 'level', 0, 'progress', toNumber(v, 'LevelStat.progress'))
            else
                error('sol: cannot set (new_index) into this object', 2)
            end
        end,
        __tostring = function() return 'LevelStat' end,
    })
end

local function indexedAccessor(create)
    return function(o)
        if not isObject(o) then error('bad argument #1: GameObject expected, got ' .. type(o), 2) end
        return create(o)
    end
end

-- atrybuty i umiejętności dodane skryptami LOAD (pakiety portu powstają przed nimi, w OpenMW – initPostLoad – po nich)
local adders = {}
local stores = { attribute = {}, skill = {} }     -- types.Actor.stats.attributes, types.NPC.stats.skills
local resets = {}
ctx.records.onStatAdded(function(kind, id, removed)
    if removed then stores[kind][id] = nil elseif adders[kind] then adders[kind](id) end
    for _, f in ipairs(resets) do f() end
end)

function M.actorStats()
    local stats = {}
    stats.level = indexedAccessor(function(o)
        if not isActor(o) then return nil end
        return makeLevelStat(o)
    end)
    local dynamic = {}
    for i, name in ipairs(DYN) do
        dynamic[name] = indexedAccessor(function(o)
            if not isActor(o) then return nil end
            return statObject('DynamicStat', o, 'dynamic', i - 1, DYN_PROPS)
        end)
    end
    stats.dynamic = readOnly(dynamic)
    local attributes = stores.attribute
    adders.attribute = function(id)
        attributes[id] = indexedAccessor(function(o)
            if not isActor(o) then return nil end
            return statObject('AttributeStat', o, 'attribute', id, ATTR_PROPS,
                { modified = function(obj) return modifiedOf(obj, 'attribute', id) end })
        end)
    end
    for _, id in ipairs(attributeIds()) do adders.attribute(id) end
    stats.attributes = readOnly(attributes)
    local ai = {}
    for _, name in ipairs({ 'alarm', 'fight', 'flee', 'hello' }) do
        ai[name] = indexedAccessor(function(o)
            if not isActor(o) then return nil end
            return statObject('AIStat', o, 'ai', name, AI_PROPS, {
                modified = function(obj)
                    return math.max(0, getValue(obj, 'ai', name, 'base') + getValue(obj, 'ai', name, 'modifier'))
                end,
            })
        end)
    end
    stats.ai = readOnly(ai)
    return stats
end

-- NPC.stats: skills, reputation; pozostałe pola z Actor.stats (metatablica jak addNpcStatsBindings)
function M.npcStats(actorStats)
    local npcStats = {}
    local skills = stores.skill
    adders.skill = function(id)
        skills[id] = indexedAccessor(function(o)
            if not isNpc(o) then return nil end
            return statObject('SkillStat', o, 'skill', id, SKILL_PROPS,
                { modified = function(obj) return modifiedOf(obj, 'skill', id) end })
        end)
    end
    for _, id in ipairs(skillIds()) do adders.skill(id) end
    npcStats.skills = readOnly(skills)
    npcStats.reputation = function(o)
        if not isNpc(o) then return nil end
        return statObject('ReputationStat', o, 'reputation', 0, { current = true })
    end
    return setmetatable(npcStats, { __index = actorStats })
end

-- --- core.stats (initCoreStatsBindings) --------------------------------------------------------------------
local DISPLAY_IDS = {}
for _, n in ipairs({ 'Block', 'Armorer', 'MediumArmor', 'HeavyArmor', 'BluntWeapon', 'LongBlade', 'Axe', 'Spear',
    'Athletics', 'Enchant', 'Destruction', 'Alteration', 'Illusion', 'Conjuration', 'Mysticism', 'Restoration', 'Alchemy',
    'Unarmored', 'Security', 'Sneak', 'Acrobatics', 'LightArmor', 'ShortBlade', 'Marksman', 'Mercantile', 'Speechcraft',
    'HandToHand', 'Strength', 'Intelligence', 'Willpower', 'Agility', 'Speed', 'Endurance', 'Personality', 'Luck' }) do
    DISPLAY_IDS[string.lower(n)] = n
end
local function recordTable(kind, idsFn)
    local cache = {}
    local function rec(id)
        if type(id) ~= 'string' then return nil end
        id = string.lower(id)
        local r = cache[id]
        if r == nil then
            local d = host('stats.record', kind, id)
            if d == nil then return nil end
            local shownId = d._shown
            d._shown = nil
            if d.skillGain then d.skillGain = readOnly(d.skillGain) end
            if d.school then d.school = readOnly(d.school) end
            -- RefId::toDebugString: identyfikator w pisowni ESM::Skill/Attribute (np. "BluntWeapon")
            local shown = (kind == 'attribute' and 'ESM3_Attribute["' or 'ESM3_Skill["') .. (DISPLAY_IDS[id] or shownId or id) .. '"]'
            local ro = readOnly(d)
            r = setmetatable({}, { __index = ro, __newindex = function() error('Record is read-only', 2) end,
                __tostring = function() return shown end })
            cache[id] = r
        end
        return r
    end
    local ids = nil
    local function all()
        if ids == nil then ids = idsFn() end
        return ids
    end
    resets[#resets + 1] = function() ids = nil; cache = {} end
    local records
    records = native.newProxy({
        len = function() return #all() end,
        index = function(k)
            if type(k) == 'number' then
                local id = all()[k]
                return id and rec(id) or nil
            end
            return rec(k)
        end,
        pairs = function()
            local l = all()
            return function(_, i)
                i = i + 1
                if l[i] ~= nil then return i, rec(l[i]) end
            end, records, 0
        end,
        tostring = function() return '{' .. #all() .. ' ' .. (kind == 'attribute' and 'Attribute' or 'Skill') .. ' records}' end,
    })
    local t = {
        record = function(id)
            if isObject(id) then error('bad argument #1 to record: string expected', 2) end
            return rec(id)
        end,
        records = records,
    }
    return readOnly(setmetatable(t, { __tostring = function() return kind == 'attribute' and 'Attribute' or 'Skill' end }))
end

function M.coreStats()
    return readOnly({
        Attribute = recordTable('attribute', attributeIds),
        Skill = recordTable('skill', skillIds),
    })
end

function M.clear()
    caches = {}
end

return M
