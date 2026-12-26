-- OpenMWGodot – etap 11B, blok C: rekordy ESM3 w układzie Lua OpenMW 0.51 (types/*.cpp, magictypebindings.cpp,
-- soundbindings.cpp) dla rekordów portu (konwerter: world/records/<plik>.json, world/objects.json).
--
-- Każdy typ ma listę pól: nazwa pola Lua, klucz rekordu portu i rodzaj konwersji. Na tej podstawie powstają:
--  * odczyt (toLua) – rekord tylko do odczytu (types.X.record, core.magic.*.records, core.sound.records);
--  * zapis (fromLua / setField) – openmw.content (skrypty LOAD): tabela z polami (tableToX, także `template`),
--    przypisanie pola rekordu modyfikowalnego (MutableRecord) i listy efektów (ESM3_MutableEffectsList).
local ctx = ...
local native, host, util = ctx.native, ctx.host, ctx.util
local readOnly = ctx.readOnly
local names = ctx.names        -- MAGIC_EFFECT_NAMES, MAGIC_EFFECT_INDEX (api.lua)
-- identyfikatory umiejętności i atrybutów w kolejności indeksów ESM (stats.skillIds / stats.attributeIds gospodarza)
local idLists = {}
local function ids(kind)
    if idLists[kind] == nil then idLists[kind] = host(kind == 'skill' and 'stats.skillIds' or 'stats.attributeIds') or {} end
    return idLists[kind]
end

local M = {}
M.ids = ids

-- nowy atrybut/umiejętność z openmw.content (0.52): kolejny indeks w magazynie gospodarza
local onStatAdded
function M.onStatAdded(f) onStatAdded = f end
function M.addStatId(kind, id)
    host('content.addStat', kind, string.lower(id))
    idLists[kind] = nil
    if onStatAdded then onStatAdded(kind, string.lower(id)) end
end
function M.removeStatId(kind, id)
    if host('content.removeStat', kind, string.lower(id)) == false then
        -- indeksy kolejnych pozycji są już użyte w rekordach
        error('OpenMWGodot: only the most recently added ' .. kind .. ' can be removed', 0)
    end
    idLists[kind] = nil
    if onStatAdded then onStatAdded(kind, string.lower(id), true) end
end

-- operacje bitowe na nieujemnych liczbach całkowitych (bez modułu bit w środowisku bibliotek portu)
local function band(a, b)
    local r, m = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + m end
        a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2
    end
    return r
end
local function bor(a, b) return a + b - band(a, b) end
local function bclear(a, b) return a - band(a, b) end

local function lowerOrNil(v)
    if v == nil or v == '' then return nil end
    return string.lower(v)
end

-- ścieżki VFS jak Types::addModelProperty / addIconProperty (Misc::ResourceHelpers::correctMeshPath/IconPath)
local function vfsPath(prefix, v)
    if v == nil or v == '' then return prefix .. '/' end      -- correctMeshPath(""): „meshes/”
    v = string.lower(string.gsub(v, '\\', '/'))
    if string.sub(v, 1, #prefix + 1) == prefix .. '/' then return v end
    return prefix .. '/' .. v
end
local function rawPath(prefix, v)
    if v == nil or v == '' then return '' end
    v = string.gsub(v, '\\', '/')
    local l = string.lower(v)
    if string.sub(l, 1, #prefix + 1) == prefix .. '/' then v = string.sub(v, #prefix + 2) end
    return string.gsub(v, '/', '\\')
end

-- Misc::ResourceHelpers::stripBaseDirectory (meshPathForESM3, soundPathForESM3): ścieżka musi zaczynać się od
-- „<dir>\\” albo „<dir>/” (bez względu na wielkość liter), inaczej błąd
local function strictPath(prefix, v)
    if v == nil then return '' end
    v = tostring(v)
    local sep = string.sub(v, #prefix + 1, #prefix + 1)
    if #v < #prefix + 1 or string.lower(string.sub(v, 1, #prefix)) ~= prefix or (sep ~= '/' and sep ~= '\\') then
        error("Path should start with '" .. prefix .. "\\'", 0)
    end
    return (string.gsub(string.sub(v, #prefix + 2), '/', '\\'))
end

M.strictPath = function(prefix, v) return strictPath(prefix, v) end

-- liczba całkowita z argumentu Lua: sol2 (Lua 5.1) – llround(lua_tonumber): połówki od zera
local function toInt(v)
    v = tonumber(v) or 0
    return v >= 0 and math.floor(v + 0.5) or -math.floor(-v + 0.5)
end
M.toInt = toInt
local function skillId(i)
    if i == nil or i < 0 then return nil end
    return ids('skill')[i + 1]
end
local function attrId(i)
    if i == nil or i < 0 then return nil end
    return ids('attribute')[i + 1]
end
local function indexOf(list, id)
    if id == nil then return -1 end
    id = string.lower(id)
    for i, v in ipairs(list) do
        if v == id then return i - 1 end
    end
    return -1                                        -- RefId::deserializeText nieznanego tekstu – pusty
end

-- indeks atrybutu/umiejętności; nieznany identyfikator – pusty RefId (−1)
function M.indexOfId(kind, id)
    for i, v in ipairs(ids(kind)) do if v == string.lower(id) then return i - 1 end end
    return -1
end

-- ESM::IndexedENAMstruct ↔ {effect, skill, attribute, range, area, duration, min, max}
-- RefId efektu z pisownią indeksu (MagicEffect::indexToRefId, toDebugString)
local function effectShown(id)
    local idx = names.MAGIC_EFFECT_INDEX[string.lower(id)]
    return idx and names.MAGIC_EFFECT_NAMES[idx + 1] or id
end
local EffectParamsMT = {}
EffectParamsMT.__index = function(p, k)
    local f = rawget(p, '_f')
    if k == 'effect' then return M.magicEffect(f.id) end
    return f[k]
end
EffectParamsMT.__newindex = function() error('EffectParams is read-only', 2) end
EffectParamsMT.__tostring = function(p) return 'ESM3_EffectParams["' .. effectShown(rawget(p, '_f').id) .. '"]' end

local function effectToLua(e, i)
    local idx = tonumber(e.effect) or -1
    return {
        id = names.MAGIC_EFFECT_NAMES[idx + 1] and string.lower(names.MAGIC_EFFECT_NAMES[idx + 1]) or tostring(idx),
        affectedSkill = skillId(e.skill), affectedAttribute = attrId(e.attribute),
        range = e.range or 0, area = e.area or 0, magnitudeMin = e.min or 0, magnitudeMax = e.max or 0,
        duration = e.duration or 0, index = i - 1,
    }
end

-- tableToEnamStruct: identyfikator efektu wymagany i istniejący, zakres Self/Touch/Target, area/duration ≥ 0,
-- magnitudeMax ≥ magnitudeMin
local function effectFromLua(t)
    if type(t) ~= 'table' then error('EffectParams expected', 3) end
    local f = rawget(t, '_f')
    if f ~= nil then t = f end
    local idx = t.id ~= nil and names.MAGIC_EFFECT_INDEX[string.lower(t.id)] or nil
    if idx == nil then error('EffectParams require a valid magic effect id', 0) end
    local range = t.range or 0
    if range ~= 0 and range ~= 1 and range ~= 2 then error('invalid range type', 0) end
    local mn = toInt(t.magnitudeMin)
    return { effect = idx, skill = t.affectedSkill ~= nil and indexOf(ids('skill'), t.affectedSkill) or -1,
        attribute = t.affectedAttribute ~= nil and indexOf(ids('attribute'), t.affectedAttribute) or -1,
        range = range, area = math.max(toInt(t.area), 0), min = mn,
        max = math.max(toInt(t.magnitudeMax), mn), duration = math.max(toInt(t.duration), 0) }
end

-- rodzaje pól: {pole Lua, klucz portu, rodzaj, dodatkowy parametr}
local K = {
    str = { get = function(v) return v or '' end, set = function(v) return v == nil and '' or tostring(v) end },
    -- RefId::deserializeText: nieznany identyfikator (StringRefId::deserializeExisting) → pusty
    ref = { get = lowerOrNil, set = function(v)
        if v == nil then return '' end
        local id = string.lower(tostring(v))
        if host('refid.known', id) ~= true then return '' end
        return id
    end },
    num = { get = function(v) return tonumber(v) or 0 end, set = function(v) return tonumber(v) or 0 end },
    int = { get = function(v) return math.floor(tonumber(v) or 0) end, set = function(v) return toInt(v) end },
    bool = { get = function(v) return v == true end, set = function(v) return v == true end },
    model = { get = function(v) return vfsPath('meshes', v) end, set = function(v) return strictPath('meshes', v) end },
    -- Misc::ResourceHelpers::correctIconPath (VFS: .dds, oryginalne rozszerzenie, plik w icons/)
    icon = { get = function(v) return host('res.correct', { 'icons' }, v or '') end, set = function(v) return rawPath('icons', v) end },
    skill = { get = function(v) return skillId(tonumber(v)) end,
        set = function(v) return v == nil and -1 or indexOf(ids('skill'), v) end },
    sound = { get = function(v) return vfsPath('sound', v) end, set = function(v) return strictPath('sound', v) end },
}

-- Color::fromRGB (światło) i kolor efektu magicznego: alfa zawsze 1
local function colorGet(c)
    if type(c) ~= 'table' then return util.color.rgba(0, 0, 0, 1) end
    return util.color.rgba((c[1] or 0) / 255, (c[2] or 0) / 255, (c[3] or 0) / 255, 1)
end
-- Color::toRGBA: składowe z koloru (z alfą)
local function colorSet(c, old)
    if c == nil then return old end
    local function b(x) return math.max(0, math.min(255, math.floor((tonumber(x) or 0) * 255))) end
    return { b(c.r), b(c.g), b(c.b), b(c.a) }
end

local COMMON = { { 'name', 'name', 'str' }, { 'model', 'model', 'model' }, { 'mwscript', 'script', 'ref' } }
local ITEM = { { 'icon', 'icon', 'icon' }, { 'weight', 'weight', 'num' }, { 'value', 'value', 'int' } }
local function concat(...)
    local out = {}
    for _, l in ipairs({ ... }) do for _, x in ipairs(l) do out[#out + 1] = x end end
    return out
end

-- Light::LHDT flags (loadligh.hpp)
local LIGHT_FLAGS = { isDynamic = 0x001, isCarriable = 0x002, isNegative = 0x004, isFlicker = 0x008, isFire = 0x010,
    isOffByDefault = 0x020, isFlickerSlow = 0x040, isPulse = 0x080, isPulseSlow = 0x100 }
local LIGHT_BOOL_KEYS = { isCarriable = 'carry', isNegative = 'negative', isOffByDefault = 'off_default' }

M.TYPES = {
    Activator = { file = 'activator', object = 'ACTI', tostr = 'ESM3_Activator', fields = COMMON },
    Book = { file = 'book', object = 'BOOK', tostr = 'ESM3_Book', fields = concat(COMMON, ITEM, {
        { 'enchant', 'enchant', 'ref' }, { 'text', 'text', 'str' }, { 'skill', 'skill', 'skill' },
        { 'isScroll', 'scroll', 'bool' }, { 'enchantCapacity', 'enchant_capacity', 'ench' } }) },
    Door = { file = 'door', object = 'DOOR', tostr = 'ESM3_Door', fields = concat(COMMON, {
        { 'openSound', 'open_sound', 'ref' }, { 'closeSound', 'close_sound', 'ref' } }) },
    Ingredient = { file = 'ingredient', object = 'INGR', tostr = 'ESM3_Ingredient', fields = concat(COMMON, ITEM, {
        { 'effects', 'effects', 'effects' } }) },
    Light = { file = 'light', object = 'LIGH', tostr = 'ESM3_Light', fields = concat(COMMON, ITEM, {
        { 'sound', 'sound', 'ref' }, { 'duration', 'time', 'int' }, { 'radius', 'radius', 'int' },
        { 'color', 'color', 'color' } }), flags = LIGHT_FLAGS },
    Miscellaneous = { file = 'misc', object = 'MISC', tostr = 'ESM3_Miscellaneous', fields = concat(COMMON, ITEM, {
        { 'isKey', 'key', 'bool' } }) },
    Potion = { file = 'potion', object = 'ALCH', tostr = 'ESM3_Potion', fields = concat(COMMON, ITEM, {
        { 'isAutocalc', 'autocalc', 'bool' }, { 'effects', 'effects', 'effects' } }) },
    Probe = { file = 'probe', object = 'PROB', tostr = 'ESM3_Probe', fields = concat(COMMON, ITEM, {
        { 'maxCondition', 'uses', 'int' }, { 'quality', 'quality', 'num' } }) },
    Static = { file = 'static', object = 'STAT', tostr = 'ESM3_Static', fields = { { 'model', 'model', 'model' } } },
    Weapon = { file = 'weapon', object = 'WEAP', tostr = 'ESM3_Weapon', fields = concat(COMMON, ITEM, {
        { 'enchant', 'enchant', 'ref' }, { 'isMagical', 'magical', 'bool' }, { 'isSilver', 'silver', 'bool' },
        { 'type', 'weapon_type', 'int' }, { 'health', 'health', 'int' }, { 'speed', 'speed', 'num' },
        { 'reach', 'reach', 'num' }, { 'enchantCapacity', 'enchant_capacity', 'ench' },
        { 'chopMinDamage', 'chop', 'idx', 1 }, { 'chopMaxDamage', 'chop', 'idx', 2 },
        { 'slashMinDamage', 'slash', 'idx', 1 }, { 'slashMaxDamage', 'slash', 'idx', 2 },
        { 'thrustMinDamage', 'thrust', 'idx', 1 }, { 'thrustMaxDamage', 'thrust', 'idx', 2 } }) },
    Armor = { file = 'armor', object = 'ARMO', tostr = 'ESM3_Armor', fields = concat(COMMON, ITEM, {
        { 'enchant', 'enchant', 'ref' }, { 'type', 'armor_type', 'int' }, { 'health', 'health', 'int' },
        { 'baseArmor', 'armor', 'int' }, { 'enchantCapacity', 'enchant_capacity', 'ench' } }) },
    Clothing = { file = 'clothing', object = 'CLOT', tostr = 'ESM3_Clothing', fields = concat(COMMON, ITEM, {
        { 'enchant', 'enchant', 'ref' }, { 'type', 'clothing_type', 'int' },
        { 'enchantCapacity', 'enchant_capacity', 'ench' } }) },
    Apparatus = { file = 'apparatus', object = 'APPA', tostr = 'ESM3_Apparatus', fields = concat(COMMON, ITEM, {
        { 'type', 'apparatus_type', 'int' }, { 'quality', 'quality', 'num' } }) },
    Lockpick = { file = 'lockpick', object = 'LOCK', tostr = 'ESM3_Lockpick', fields = concat(COMMON, ITEM, {
        { 'maxCondition', 'uses', 'int' }, { 'quality', 'quality', 'num' } }) },
    Repair = { file = 'repair', object = 'REPA', tostr = 'ESM3_Repair', fields = concat(COMMON, ITEM, {
        { 'maxCondition', 'uses', 'int' }, { 'quality', 'quality', 'num' } }) },
    Container = { file = 'container', object = 'CONT', tostr = 'ESM3_Container', fields = concat(COMMON, {
        { 'weight', 'capacity', 'num' }, { 'isOrganic', 'organic', 'bool' }, { 'isRespawning', 'respawn', 'bool' } }) },
    BirthSign = { file = 'birthsign', tostr = 'ESM3_BirthSign', fields = {
        { 'name', 'name', 'str' }, { 'description', 'description', 'str' }, { 'texture', 'texture', 'texture' },
        { 'spells', 'spells', 'reflist' } } },
    Spell = { file = 'spell', tostr = 'ESM3_Spell', fields = {
        { 'name', 'name', 'str' }, { 'type', 'spell_type', 'int' }, { 'cost', 'cost', 'int' },
        { 'alwaysSucceedFlag', 'always_succeeds', 'bool' }, { 'starterSpellFlag', 'pc_start', 'bool' },
        { 'isAutocalc', 'autocalc', 'bool' }, { 'autocalcFlag', 'autocalc', 'bool', readonlyOnly = true },
        { 'effects', 'effects', 'effects' } } },
    Enchantment = { file = 'enchantment', tostr = 'ESM3_Enchantment', fields = {
        { 'type', 'type', 'int' }, { 'cost', 'cost', 'int' }, { 'charge', 'charge', 'int' },
        { 'isAutocalc', 'autocalc', 'bool' }, { 'autocalcFlag', 'autocalc', 'bool', readonlyOnly = true },
        { 'effects', 'effects', 'effects' } } },
    Sound = { file = 'sound', tostr = 'ESM3_Sound', fields = {
        { 'fileName', 'file', 'sound' }, { 'volume', 'volume', 'int' }, { 'minRange', 'min_range', 'int' },
        { 'maxRange', 'max_range', 'int' } } },
    MagicEffect = { file = 'magiceffect', tostr = 'ESM3_MagicEffect', fields = {
        { 'icon', 'icon', 'icon' }, { 'particle', 'particle', 'str' }, { 'continuousVfx', 'continuous_vfx', 'bool' },
        { 'areaSound', 'area_sound', 'ref' }, { 'boltSound', 'bolt_sound', 'ref' }, { 'castSound', 'cast_sound', 'ref' },
        { 'hitSound', 'hit_sound', 'ref' }, { 'areaStatic', 'area_vfx', 'ref' }, { 'bolt', 'bolt_vfx', 'ref' },
        { 'castStatic', 'cast_vfx', 'ref' }, { 'hitStatic', 'hit_vfx', 'ref' }, { 'name', 'lua_name', 'str' },
        { 'description', 'description', 'str' }, { 'school', 'school_skill', 'skill' }, { 'baseCost', 'base_cost', 'num' },
        { 'color', 'color', 'color' }, { 'harmful', 'harmful', 'bool' }, { 'hasDuration', 'no_duration', 'notbool' },
        { 'hasMagnitude', 'no_magnitude', 'notbool' }, { 'isAppliedOnce', 'applied_once', 'bool' },
        { 'casterLinked', 'caster_linked', 'bool' }, { 'nonRecastable', 'non_recastable', 'bool' },
        { 'hasAttribute', 'target_attribute', 'bool' }, { 'hasSkill', 'target_skill', 'bool' },
        { 'onSelf', 'cast_self', 'bool' }, { 'onTouch', 'cast_touch', 'bool' }, { 'onTarget', 'cast_target', 'bool' },
        { 'unreflectable', 'unreflectable', 'bool' }, { 'allowsSpellmaking', 'spellmaking', 'bool' },
        { 'allowsEnchanting', 'enchanting', 'bool' }, { 'negativeLight', 'negative_light', 'bool' },
        { 'speed', 'speed', 'num' } } },
}

local function fieldGet(desc, raw, recType)
    local kind, key = desc[3], desc[2]
    local v = raw[key]
    if kind == 'effects' then
        local out = {}
        for i, e in ipairs(v or {}) do
            -- składnik: puste pozycje (z openmw.content) są pomijane – luka w tabeli
            -- (indeks = miejsce w IRDT; „slot” w danych, gdy przed efektem jest puste miejsce)
            if recType ~= 'Ingredient' then
                out[i] = setmetatable({ _f = effectToLua(e, i) }, EffectParamsMT)
            elseif (tonumber(e.effect) or -1) >= 0 then
                local at = (tonumber(e.slot) or i - 1) + 1
                out[at] = setmetatable({ _f = effectToLua(e, at) }, EffectParamsMT)
            end
        end
        return out
    elseif kind == 'color' then
        return colorGet(v)
    elseif kind == 'notbool' then
        return v ~= true
    elseif kind == 'ench' then
        return (tonumber(v) or 0) * 0.1
    elseif kind == 'idx' then
        return math.floor(tonumber(type(v) == 'table' and v[desc[4]] or 0) or 0)
    elseif kind == 'reflist' then
        -- createReadOnlyRefIdTable: identyfikatory (serializeText – małe litery)
        local out = {}
        for i, x in ipairs(type(v) == 'table' and v or {}) do out[i] = string.lower(x) end
        return readOnly(out)
    elseif kind == 'texture' then
        -- Misc::ResourceHelpers::correctTexturePath: katalog textures/ (albo bookart/ w ścieżce), .dds, gdy istnieje
        -- w VFS, inaczej oryginalne rozszerzenie
        return host('res.correct', { 'textures', 'bookart' }, v or '')
    end
    return K[kind].get(v)
end

local function fieldSet(desc, raw, value)
    local kind, key = desc[3], desc[2]
    if kind == 'effects' then
        local list = {}
        if value ~= nil then
            local i = 1
            while true do
                local e = value[i]
                if e == nil then break end
                list[i] = effectFromLua(e)
                i = i + 1
            end
        end
        raw[key] = list
    elseif kind == 'color' then
        raw[key] = colorSet(value, raw[key])
    elseif kind == 'notbool' then
        raw[key] = value ~= true
    elseif kind == 'ench' then
        raw[key] = math.floor((tonumber(value) or 0) * 10 + 0.5)
    elseif kind == 'idx' then
        local t = {}
        for i, x in ipairs(type(raw[key]) == 'table' and raw[key] or { 0, 0 }) do t[i] = x end
        t[desc[4]] = math.max(0, math.min(255, toInt(value)))
        raw[key] = t
    else
        raw[key] = K[kind].set(value)
    end
end

local function lightFlags(raw)
    local fl = tonumber(raw.flags) or 0
    return fl
end

-- rekord portu → tabela pól Lua (bez metatabeli)
function M.toLua(tname, id, raw)
    local T = M.TYPES[tname]
    local out = { id = id }
    for _, d in ipairs(T.fields) do out[d[1]] = fieldGet(d, raw, tname) end
    if T.flags then
        local fl = lightFlags(raw)
        for k, b in pairs(T.flags) do out[k] = band(fl, b) ~= 0 end
    end
    return out
end

-- typ wartości przypisywanej polu rekordu modyfikowalnego (setter usertype: niezgodny typ – wyjątek sol)
local KIND_TYPE = { str = 'string', ref = 'string', num = 'number', int = 'number', bool = 'boolean', model = 'string',
    icon = 'string', skill = 'string', sound = 'string', color = 'userdata', notbool = 'boolean', ench = 'number', idx = 'number' }
function M.checkFieldValue(tname, field, value)
    local T = M.TYPES[tname]
    local want
    if T.flags and T.flags[field] then want = 'boolean' end
    for _, d in ipairs(T.fields) do if d[1] == field then want = want or KIND_TYPE[d[3]]; if value == nil and (d[3] == 'ref' or d[3] == 'skill') then return end end end
    if want ~= nil and type(value) ~= want then
        error("bad argument #2: " .. want .. ' expected, got ' .. type(value), 0)
    end
    if want == 'number' and (value ~= value or value == math.huge or value == -math.huge) then
        error('Value must be a finite number', 0)
    end
end

-- pole Lua → rekord portu (zmiana w miejscu); false – nieznane pole
function M.setField(tname, raw, field, value)
    local T = M.TYPES[tname]
    if T.flags and T.flags[field] then
        local fl = lightFlags(raw)
        if value then fl = bor(fl, T.flags[field]) else fl = bclear(fl, T.flags[field]) end
        raw.flags = fl
        if LIGHT_BOOL_KEYS[field] then raw[LIGHT_BOOL_KEYS[field]] = value == true end
        return true
    end
    for _, d in ipairs(T.fields) do
        if d[1] == field and not d.readonlyOnly then
            fieldSet(d, raw, value)
            return true
        end
    end
    return false
end

-- tableToX: `template` (rekord, z którego kopiowane są pola), potem pola obecne w tabeli
function M.fromTable(tname, t, templateRaw, allowed)
    local raw = {}
    if templateRaw ~= nil then
        for k, v in pairs(templateRaw) do raw[k] = v end
    end
    local T = M.TYPES[tname]
    for _, d in ipairs(T.fields) do
        if not d.readonlyOnly and t[d[1]] ~= nil and (allowed == nil or allowed[d[1]]) then fieldSet(d, raw, t[d[1]]) end
    end
    if T.flags then
        for k in pairs(T.flags) do
            if t[k] ~= nil and (allowed == nil or allowed[k]) then M.setField(tname, raw, k, t[k]) end
        end
    end
    return raw
end

-- pola obsługiwane przez tableToX w OpenMW 0.51 (types/*.cpp, magictypebindings.cpp) – pozostałe pola tabeli
-- szkicu są pomijane (np. Miscellaneous.isKey, Door.openSound)
local function set(...)
    local o = {}
    for _, k in ipairs({ ... }) do o[k] = true end
    return o
end
M.DRAFT_FIELDS = {
    Activator = set('name', 'model', 'mwscript'),
    Book = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'enchant', 'enchantCapacity', 'isScroll', 'skill',
        'text'),
    Door = set('name', 'model'),
    Light = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'color', 'duration', 'radius', 'isCarriable',
        'isDynamic', 'isFire', 'isFlicker', 'isFlickerSlow', 'isNegative', 'isOffByDefault', 'isPulse', 'isPulseSlow'),
    Miscellaneous = set('name', 'model', 'icon', 'mwscript', 'weight', 'value'),
    Potion = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'isAutocalc', 'effects'),
    Probe = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'maxCondition', 'quality'),
    Lockpick = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'maxCondition', 'quality'),
    Repair = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'maxCondition', 'quality'),
    Apparatus = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'type', 'quality'),
    Ingredient = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'effects'),
    Static = set('model'),
    Weapon = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'enchant', 'enchantCapacity', 'isMagical',
        'isSilver', 'type', 'health', 'speed', 'reach', 'chopMinDamage', 'chopMaxDamage', 'slashMinDamage',
        'slashMaxDamage', 'thrustMinDamage', 'thrustMaxDamage'),
    Armor = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'enchant', 'enchantCapacity', 'type', 'health',
        'baseArmor'),
    Clothing = set('name', 'model', 'icon', 'mwscript', 'weight', 'value', 'enchant', 'enchantCapacity', 'type'),
    Container = set('name', 'model', 'mwscript', 'weight', 'isOrganic', 'isRespawning'),
    Spell = set('name', 'type', 'cost', 'alwaysSucceedFlag', 'starterSpellFlag', 'isAutocalc', 'effects'),
    Enchantment = set('type', 'cost', 'charge', 'isAutocalc', 'effects'),
}
-- zakres typu (tableToSpell: ST_Spell..ST_Power, tableToEnchantment: CastOnce..ConstantEffect)
M.DRAFT_TYPE_RANGE = { Spell = { 'spell_type', 5, 'Invalid spell type' },
    Enchantment = { 'type', 3, 'Invalid enchantment type' } }

-- identyfikator Lua rekordu: GeneratedRefId::toDebugString ("Generated:0x…"), pozostałe bez zmian
M.vfsPath = vfsPath
function M.displayId(k)
    if type(k) == 'string' and string.sub(k, 1, 10) == 'generated:' then return 'Generated:' .. string.sub(k, 11) end
    return k
end

-- rekord tylko do odczytu (tostring jak ESM3_<Typ>["id"])
local ROMT = {}
ROMT.__index = function(r, k)
    if k == '__type' then return { name = 'ESM::' .. tostring(rawget(r, '_n')) } end -- sol: usertype
    return rawget(r, '_f')[k]
end
ROMT.__newindex = function() error('Record is read-only', 2) end
-- RefId::toDebugString: pusty – Empty{}, generowany – Generated:0x…, tekstowy – w cudzysłowie
ROMT.__tostring = function(r)
    local id = rawget(r, '_s') or rawget(r, '_f').id
    local s
    if id == '' or id == nil then s = 'Empty{}'
    elseif string.sub(id, 1, 10) == 'Generated:' then s = id
    else s = '"' .. id .. '"' end
    return rawget(r, '_t') .. '[' .. s .. ']'
end
function M.readOnlyRecord(tname, id, raw)
    id = M.displayId(id)
    -- RefId::toDebugString – pisownia identyfikatora z pliku treści (rekord portu: pole id)
    local shown = id
    if type(raw.id) == 'string' and string.lower(raw.id) == string.lower(id or '') then shown = M.displayId(raw.id) end
    return setmetatable({ _f = M.toLua(tname, id, raw), _t = M.TYPES[tname].tostr, _n = tname, _raw = raw, _s = shown },
        ROMT)
end

-- rekord portu z rekordu Lua tego typu (rekord tylko do odczytu albo szkic); nil – inny typ/obiekt
function M.rawOf(tname, rec)
    if type(rec) ~= 'table' or getmetatable(rec) ~= ROMT then return nil end
    if tname ~= nil and rawget(rec, '_n') ~= tname then return nil end
    return rawget(rec, '_raw'), rawget(rec, '_n')
end

-- tableToX (types/*.cpp, magicbindings.cpp): szkic rekordu – pola z `template` (rekord tego samego typu albo
-- MutableRecord z openmw.content), potem pola tabeli; identyfikator pusty (nadaje go world.createRecord)
function M.draft(tname, t, mutableRaw)
    if type(t) ~= 'table' then error('bad argument #1 to createRecordDraft (table expected, got ' .. type(t) .. ')', 3) end
    local tpl = nil
    if t.template ~= nil then
        tpl = M.rawOf(tname, t.template)
        if tpl == nil and mutableRaw ~= nil then tpl = mutableRaw(tname, t.template) end
        if tpl == nil then error('template must be a record of type ' .. tname, 3) end
    end
    -- tableToWeapon/Armor/Clothing: zakres typu podanego w tabeli
    local TYPE_MAX = { Weapon = 13, Armor = 10, Clothing = 9 }
    if TYPE_MAX[tname] ~= nil and t.type ~= nil then
        local ty = math.floor(tonumber(t.type) or -1)
        if ty < 0 or ty > TYPE_MAX[tname] then
            error('Invalid ' .. tname .. ' Type provided: ' .. ty, 0)
        end
    end
    local raw = M.fromTable(tname, t, tpl, M.DRAFT_FIELDS[tname])
    if M.TYPES[tname].object == nil and raw.effects == nil then raw.effects = {} end
    local rng = M.DRAFT_TYPE_RANGE[tname]
    if rng ~= nil then
        local v = tonumber(raw[rng[1]]) or 0
        if v < 0 or v > rng[2] then error(rng[3], 0) end
    end
    -- initFromTemplate kopiuje cały rekord szablonu (z identyfikatorem); bez szablonu – blank(), identyfikator pusty
    return M.readOnlyRecord(tname, tpl ~= nil and tpl.id or '', raw)
end

-- efekt magiczny po identyfikatorze Lua (rekord portu kluczowany indeksem)
function M.magicEffect(id)
    local idx = names.MAGIC_EFFECT_INDEX[string.lower(id or '')]
    if idx == nil then return nil end
    local raw = host('records.raw', 'magiceffect', tostring(idx))
    if raw == nil then return nil end
    local rec = M.readOnlyRecord('MagicEffect', string.lower(names.MAGIC_EFFECT_NAMES[idx + 1]), raw)
    rawset(rec, '_s', names.MAGIC_EFFECT_NAMES[idx + 1])
    return rec
end

return M
