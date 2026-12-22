-- OpenMWGodot – etap 11B, blok C: openmw.content (kontekst LOAD) – apps/openmw/mwlua/contentbindings.cpp
-- (OpenMW 0.51).
--
-- Skrypty LOAD (flaga LOAD w .omwscripts, handler onContentFilesLoaded) zmieniają dane wczytane z plików treści
-- przy starcie gry, zanim powstaną skrypty MENU – „jakby zrobił to plik treści”. Magazyny portu: rekordy
-- konwersji (world/records/<plik>.json w MWActorVisual) i obiekty świata (world/objects.json – modele, nazwy
-- i skrypty referencji); zmiany obowiązują do końca sesji (jak magazyn ESM w pamięci OpenMW, poza zapisem gry).
local ctx = ...
local native, host = ctx.native, ctx.host
local R = ctx.records
local names = ctx.names
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly

local M = {}

-- validateId (contentbindings.cpp): niepusty identyfikator tekstowy (ESM::StringRefId)
local function validateId(id)
    if type(id) ~= 'string' then error('ID must be a string', 3) end
    if id == '' then error('ID cannot be empty', 3) end
    local c = string.sub(id, 1, 1)
    if c == '#' or c == '@' then error('Non-string ID not allowed', 3) end
    return id
end

-- magazyn typu: identyfikatory Lua ↔ klucze rekordów portu
local function storeIds(tname)
    local T = R.TYPES[tname]
    return host('records.ids', T.file) or {}
end
local function keyOf(tname, id)
    if tname == 'MagicEffect' then
        local idx = names.MAGIC_EFFECT_INDEX[string.lower(id)]
        return idx ~= nil and tostring(idx) or nil
    end
    return string.lower(id)
end
local function luaIdOf(tname, key)
    if tname == 'MagicEffect' then
        local n = names.MAGIC_EFFECT_NAMES[(tonumber(key) or -2) + 1]
        return n and string.lower(n) or key
    end
    return key
end
local function getRaw(tname, key)
    if key == nil then return nil end
    return host('records.raw', R.TYPES[tname].file, key)
end
local function putRaw(tname, key, raw)
    host('content.put', R.TYPES[tname].file, key, raw, R.TYPES[tname].object)
end

-- ESM3_MutableEffectsList / ESM3_MutableEffectParams (magictypebindings.cpp)
local MutableParamsMT = {}
local function listRaw(l)
    local raw = getRaw(rawget(l, '_t'), rawget(l, '_k'))
    if raw == nil then error('Record no longer exists', 3) end
    return raw
end
MutableParamsMT.__index = function(p, k)
    local l = rawget(p, '_l')
    local raw = listRaw(l)
    local e = (raw.effects or {})[rawget(p, '_i')]
    if e == nil then error('index out of range', 2) end
    local rec = R.toLua(rawget(l, '_t'), '', { effects = { e } }).effects[1]
    local v = rec[k]
    if k == 'index' then return rawget(p, '_i') - 1 end
    return v
end
MutableParamsMT.__newindex = function(p, k, v)
    local l = rawget(p, '_l')
    local tname, key = rawget(l, '_t'), rawget(l, '_k')
    local raw = listRaw(l)
    local i = rawget(p, '_i')
    local cur = R.toLua(tname, '', { effects = { raw.effects[i] } }).effects[1]
    local t = { id = cur.id, affectedSkill = cur.affectedSkill, affectedAttribute = cur.affectedAttribute,
        range = cur.range, area = cur.area, magnitudeMin = cur.magnitudeMin, magnitudeMax = cur.magnitudeMax,
        duration = cur.duration }
    if t[k] == nil and k ~= 'affectedSkill' and k ~= 'affectedAttribute' then
        error("Unknown EffectParams property '" .. tostring(k) .. "'", 2)
    end
    t[k] = v
    local tmp = {}
    R.setField(tname, tmp, 'effects', { t })
    raw.effects[i] = tmp.effects[1]
    putRaw(tname, key, raw)
end
MutableParamsMT.__tostring = function(p) return 'ESM3_MutableEffectParams' end
local function listLen(l) return #(listRaw(l).effects or {}) end
local function listIndex(l, i)
    if type(i) ~= 'number' then return nil end
    if i < 1 or i > listLen(l) then return nil end
    return setmetatable({ _l = l, _i = i }, MutableParamsMT)
end
local function listNewIndex(l, i, v)
    local tname, key = rawget(l, '_t'), rawget(l, '_k')
    local raw = listRaw(l)
    local list = raw.effects or {}
    if type(i) ~= 'number' or i < 1 or i > #list + 1 then error('index out of range', 3) end
    if v == nil then
        if i <= #list then table.remove(list, i) end
    else
        local src = v
        if type(v) == 'table' and getmetatable(v) == MutableParamsMT then
            src = R.toLua(tname, '', { effects = { listRaw(rawget(v, '_l')).effects[rawget(v, '_i')] } }).effects[1]
        end
        local tmp = {}
        R.setField(tname, tmp, 'effects', { src })
        list[i] = tmp.effects[1]
    end
    raw.effects = list
    putRaw(tname, key, raw)
end
-- lista efektów rekordu modyfikowalnego (#, [i], przypisanie [i] / [#+1] / nil, ipairs/pairs)
local function mutableList(tname, key)
    local l = { _t = tname, _k = key }
    local proxy
    proxy = native.newProxy({
        len = function() return listLen(l) end,
        index = function(i) return listIndex(l, i) end,
        newindex = function(i, v) listNewIndex(l, i, v) end,
        pairs = function()
            return function(_, i)
                i = i + 1
                local p = listIndex(l, i)
                if p ~= nil then return i, p end
            end, proxy, 0
        end,
        tostring = function() return 'ESM3_MutableEffectsList' end,
    })
    return proxy
end

-- MutableRecord<T>: odczyt i przypisanie pól bieżącego rekordu magazynu
local MutableMT = {}
MutableMT.__index = function(r, k)
    local tname, key = rawget(r, '_t'), rawget(r, '_k')
    local raw = getRaw(tname, key)
    if raw == nil then error('Record no longer exists', 2) end
    if k == 'id' then return rawget(r, '_id') end
    local spec
    for _, d in ipairs(R.TYPES[tname].fields) do
        if d[1] == k then spec = d end
    end
    if spec ~= nil and spec[3] == 'effects' and not spec.readonlyOnly then
        return mutableList(tname, key)
    end
    if spec ~= nil and spec.readonlyOnly then return nil end
    return R.toLua(tname, rawget(r, '_id'), raw)[k]
end
MutableMT.__newindex = function(r, k, v)
    local tname, key = rawget(r, '_t'), rawget(r, '_k')
    local raw = getRaw(tname, key)
    if raw == nil then error('Record no longer exists', 2) end
    if k == 'id' or not R.setField(tname, raw, k, v) then
        error("Can't set property '" .. tostring(k) .. "' of " .. R.TYPES[tname].tostr, 2)
    end
    putRaw(tname, key, raw)
end
MutableMT.__tostring = function(r) return R.TYPES[rawget(r, '_t')].tostr .. '["' .. rawget(r, '_id') .. '"]' end
local function mutable(tname, key)
    return setmetatable({ _t = tname, _k = key, _id = luaIdOf(tname, key) }, MutableMT)
end

-- źródło szablonu (pole `template`): MutableRecord albo rekord tylko do odczytu tego samego typu
local function templateRaw(tname, tpl)
    if tpl == nil then return nil end
    if type(tpl) == 'table' and getmetatable(tpl) == MutableMT then
        if rawget(tpl, '_t') ~= tname then error('template has a different record type', 4) end
        return getRaw(tname, rawget(tpl, '_k'))
    end
    local ok, id = pcall(function() return tpl.id end)
    if ok and type(id) == 'string' then
        local raw = getRaw(tname, keyOf(tname, id))
        if raw ~= nil then return raw end
    end
    error('template must be a record of the same type', 4)
end

-- MutableRecord jako `template` szkicu (createRecordDraft): rekord portu albo nil
function M.mutableRaw(tname, tpl)
    if type(tpl) == 'table' and getmetatable(tpl) == MutableMT and rawget(tpl, '_t') == tname then
        return getRaw(tname, rawget(tpl, '_k'))
    end
    return nil
end

-- addRecordStoreBindings: #, [i], [id], ipairs/pairs (ipairsForArray), przypisanie rekordu/tabeli/nil
local function recordStore(tname)
    local proxy
    proxy = native.newProxy({
        len = function() return #storeIds(tname) end,
        index = function(k)
            if type(k) == 'number' then
                local key = storeIds(tname)[k]
                return key and mutable(tname, key) or nil
            elseif type(k) == 'string' then
                local key = keyOf(tname, k)
                if key == nil or getRaw(tname, key) == nil then return nil end
                return mutable(tname, key)
            end
        end,
        newindex = function(k, v)
            local id = validateId(k)
            local key = keyOf(tname, id)
            if key == nil then error('Unknown magic effect id: ' .. id, 3) end
            if v == nil then
                host('content.erase', R.TYPES[tname].file, key, R.TYPES[tname].object)
                return
            end
            local raw
            if type(v) == 'table' and getmetatable(v) == MutableMT then
                local src = getRaw(rawget(v, '_t'), rawget(v, '_k'))
                raw = {}
                for kk, vv in pairs(src or {}) do raw[kk] = vv end
            elseif type(v) == 'table' then
                raw = R.fromTable(tname, v, templateRaw(tname, v.template))
            else
                error('bad argument: record table expected', 3)
            end
            raw.id = id
            putRaw(tname, key, raw)
        end,
        pairs = function()
            local ids = storeIds(tname)
            return function(_, i)
                i = i + 1
                if ids[i] ~= nil then return i, mutable(tname, ids[i]) end
            end, proxy, 0
        end,
        tostring = function() return tname .. 'sContentStore' end,
    })
    return proxy
end

-- GameSettingsContentStore: wartości GMST (tekst, liczba całkowita, zmiennoprzecinkowa); zapis wg typu
local function gmstStore()
    local proxy
    proxy = native.newProxy({
        len = function() return #(host('records.ids', 'gmst') or {}) end,
        index = function(k)
            if type(k) == 'number' then
                local key = (host('records.ids', 'gmst') or {})[k]
                return key and host('content.gmst', key) or nil
            end
            return host('content.gmst', string.lower(tostring(k)))
        end,
        newindex = function(k, v)
            local id = validateId(k)
            if v ~= nil and type(v) ~= 'string' and type(v) ~= 'number' then
                error('bad argument: number or string expected', 3)
            end
            host('content.setGmst', id, v)
        end,
        pairs = function()
            local ids = host('records.ids', 'gmst') or {}
            return function(_, i)
                i = i + 1
                local key = ids[i]
                if key ~= nil then return host('content.gmstId', key), host('content.gmst', key) end
            end, proxy, 0
        end,
        tostring = function() return 'GameSettingsContentStore' end,
    })
    return proxy
end

local function globalsStore()
    local proxy
    proxy = native.newProxy({
        len = function() return #(host('records.ids', 'global') or {}) end,
        index = function(k)
            if type(k) == 'number' then
                local key = (host('records.ids', 'global') or {})[k]
                return key and host('content.global', key) or nil
            end
            return host('content.global', string.lower(tostring(k)))
        end,
        newindex = function(k, v)
            local id = validateId(k)
            if v ~= nil and type(v) ~= 'number' then error('bad argument: number expected', 3) end
            host('content.setGlobal', id, v)
        end,
        pairs = function()
            local ids = host('records.ids', 'global') or {}
            return function(_, i)
                i = i + 1
                if ids[i] ~= nil then return ids[i], host('content.global', ids[i]) end
            end, proxy, 0
        end,
        tostring = function() return 'GlobalsContentStore' end,
    })
    return proxy
end

function M.package()
    local function storeApi(tname, extra)
        local api = { records = recordStore(tname) }
        for k, v in pairs(extra or {}) do api[k] = v end
        return readOnly(api)
    end
    local gmstGmsts = {}
    for i, n in ipairs(names.MAGIC_EFFECT_NAMES) do gmstGmsts[string.lower(n)] = names.MAGIC_EFFECT_GMST[i] end
    return readOnly({
        activators = storeApi('Activator'),
        books = storeApi('Book'),
        doors = storeApi('Door'),
        enchantments = storeApi('Enchantment', { TYPE = strictReadOnly({ CastOnce = 0, CastOnStrike = 1,
            CastOnUse = 2, ConstantEffect = 3 }) }),
        gameSettings = readOnly({ records = gmstStore(), getFallbacks = function() return host('content.fallbacks') or {} end }),
        globals = readOnly({ records = globalsStore() }),
        ingredients = storeApi('Ingredient'),
        lights = storeApi('Light'),
        magicEffects = storeApi('MagicEffect', { _getGMSTs = function()
            local t = {}
            for k, v in pairs(gmstGmsts) do t[k] = v end
            return t
        end }),
        miscs = storeApi('Miscellaneous'),
        potions = storeApi('Potion'),
        probes = storeApi('Probe'),
        spells = storeApi('Spell', { TYPE = strictReadOnly({ Spell = 0, Ability = 1, Blight = 2, Disease = 3,
            Curse = 4, Power = 5 }) }),
        statics = storeApi('Static'),
        sounds = storeApi('Sound'),
        RANGE = strictReadOnly({ Self = 0, Touch = 1, Target = 2 }),
    })
end

return M
