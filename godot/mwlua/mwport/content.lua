-- OpenMWGodot – etap 11B, blok C: openmw.content (kontekst LOAD) – apps/openmw/mwlua/contentbindings.cpp
-- (OpenMW 0.52).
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

-- klasy, rasy, frakcje, listy poziomowane, umiejętności, atrybuty – content_structs.lua
local S = ctx.structs
local STRUCT_TYPES = {
    Class = { file = 'class', tostr = 'ESM3_Class' }, Race = { file = 'race', tostr = 'ESM3_Race' },
    Faction = { file = 'faction', tostr = 'ESM3_Faction' }, Attribute = { file = 'attribute', tostr = 'ESM3_Attribute' },
    Skill = { file = 'skill', tostr = 'ESM3_Skill' },
    ItemLevList = { file = 'leveleditem', object = 'LEVI', tostr = 'ESM3_ItemLevelledList' },
    CreatureLevList = { file = 'leveledcreature', object = 'LEVC', tostr = 'ESM3_CreatureLevelledList' },
}
local function typeOf(tname) return STRUCT_TYPES[tname] or R.TYPES[tname] end

local M = {}
local READONLY = 'sol: cannot write to a readonly property'
local UNKNOWN = 'sol: cannot set (new_index) into this object: no defined new_index operation on usertype'

-- validateId (contentbindings.cpp): niepusty identyfikator tekstowy (ESM::StringRefId)
local function validateId(id)
    if type(id) ~= 'string' then error('bad argument: string expected, got ' .. type(id), 3) end
    if id == '' then error('ID cannot be empty', 0) end
    -- RefId::deserializeText: przedrostki identyfikatorów innych niż tekstowe (o ile tekst nie jest już w użyciu)
    for _, p in ipairs({ 'FormId:', 'Generated:', 'Index:', 'Esm3ExteriorCell:' }) do
        if string.sub(id, 1, #p) == p and host('refid.known', string.lower(id)) ~= true then
            error('Non-string ID not allowed', 0)
        end
    end
    return id
end

-- magazyn typu: identyfikatory Lua ↔ klucze rekordów portu
local function storeIds(tname)
    return host('records.ids', typeOf(tname).file) or {}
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
    return host('records.raw', typeOf(tname).file, key)
end
local function putRaw(tname, key, raw)
    host('content.put', typeOf(tname).file, key, raw, typeOf(tname).object)
end

-- ESM3_MutableEffectsList / ESM3_MutableEffectParams (magictypebindings.cpp)
local ingredientEffects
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
        error(k == 'index' and READONLY or UNKNOWN, 0)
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
    if type(i) ~= 'number' or i < 1 or i > #list + 1 then error('index out of range', 0) end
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

-- ESM3_MutableIngredientEffectsList (types/ingredient.cpp): zawsze 4 pozycje z id, affectedAttribute, affectedSkill
local ING_KEYS = { id = true, affectedAttribute = true, affectedSkill = true }
local ING_BLANK = { effect = -1, skill = -1, attribute = -1 }
local function ingRaw(key)
    local raw = getRaw('Ingredient', key)
    if raw == nil then error('Record no longer exists', 0) end
    local list = {}
    for i = 1, 4 do list[i] = ING_BLANK end
    for i, e in ipairs(raw.effects or {}) do
        local at = (tonumber(e.slot) or i - 1) + 1
        if at >= 1 and at <= 4 and (tonumber(e.effect) or -1) >= 0 then list[at] = e end
    end
    return raw, list
end
local function ingPut(key, raw, list)
    -- port trzyma listę bez pustych pozycji, z miejscem w IRDT w polu slot (jak konwerter)
    local out = {}
    for i = 1, 4 do
        local e = list[i]
        if (tonumber(e.effect) or -1) >= 0 then
            out[#out + 1] = { effect = e.effect, skill = e.skill, attribute = e.attribute, slot = #out ~= i - 1 and i - 1 or nil }
        end
    end
    raw.effects = out
    putRaw('Ingredient', key, raw)
end
-- setFromTable: tylko podane pola; nieznany efekt/atrybut/umiejętność – puste
local function ingFromTable(old, t)
    if type(t) ~= 'table' and type(t) ~= 'userdata' then error('bad argument: table expected, got ' .. type(t), 0) end
    local e = { effect = old.effect, skill = old.skill, attribute = old.attribute }
    if t.id ~= nil then e.effect = names.MAGIC_EFFECT_INDEX[string.lower(t.id)] or -1 end
    if t.affectedSkill ~= nil then e.skill = R.indexOfId('skill', t.affectedSkill) end
    if t.affectedAttribute ~= nil then e.attribute = R.indexOfId('attribute', t.affectedAttribute) end
    return e
end
local function ingredientItem(key, i)
    local function field(k)
        local _, list = ingRaw(key)
        if not ING_KEYS[k] or (tonumber(list[i].effect) or -1) < 0 and k == 'id' then return nil end
        return R.toLua('Potion', '', { effects = { list[i] } }).effects[1][k]
    end
    return native.newProxy({
        index = field,
        newindex = function(k, v)
            if not ING_KEYS[k] then error(UNKNOWN, 0) end
            local raw, list = ingRaw(key)
            local e = { effect = list[i].effect, skill = list[i].skill, attribute = list[i].attribute }
            if v == nil then
                if k == 'id' then e.effect = -1 elseif k == 'affectedSkill' then e.skill = -1 else e.attribute = -1 end
            else e = ingFromTable(e, { [k] = v }) end
            list[i] = e
            ingPut(key, raw, list)
        end,
    })
end
ingredientEffects = function(key)
    local proxy
    local function item(i) return i >= 1 and i <= 4 and ingredientItem(key, i) or nil end
    proxy = native.newProxy({
        len = function() return 4 end,
        index = function(i) ingRaw(key); return type(i) == 'number' and item(i) or nil end,
        newindex = function(i, v)
            local raw, list = ingRaw(key)
            if type(i) ~= 'number' or i < 1 or i > 4 then error('index out of range', 0) end
            list[i] = v == nil and ING_BLANK or ingFromTable(list[i], v)
            ingPut(key, raw, list)
        end,
        pairs = function()
            return function(_, i)
                i = i + 1
                local p = item(i)
                if p ~= nil then return i, p end
            end, proxy, 0
        end,
    })
    return proxy
end

-- dostęp do rekordu dla widoków content_structs.lua
function M.recordAccess(tname, key)
    local rec = {}
    function rec.raw()
        local raw = getRaw(tname, key)
        if raw == nil then error('Record no longer exists', 0) end
        return raw
    end
    function rec.edit(fn)
        local raw = rec.raw()
        fn(raw)
        putRaw(tname, key, raw)
    end
    return rec
end

-- MutableRecord<T>: odczyt i przypisanie pól bieżącego rekordu magazynu
local MutableMT = {}
MutableMT.__index = function(r, k)
    local tname, key = rawget(r, '_t'), rawget(r, '_k')
    local raw = getRaw(tname, key)
    if raw == nil then error('Record no longer exists', 2) end
    if k == 'id' then return rawget(r, '_id') end
    local st = STRUCT_TYPES[tname] and S[tname]
    if st then
        local f = k ~= 'fields' and k ~= 'blank' and k ~= 'fixedIds' and st[k] or nil
        return f and f.get(M.recordAccess(tname, key)) or nil
    end
    local spec
    for _, d in ipairs(R.TYPES[tname].fields) do
        if d[1] == k then spec = d end
    end
    if tname == 'Ingredient' and k == 'effects' then return ingredientEffects(key) end
    -- Miscellaneous::Key z referencji (ESMStore::validate) – ustawiany dopiero po skryptach LOAD
    if k == 'isKey' and raw.key_ref then return false end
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
    if k == 'id' then error(READONLY, 0) end
    local st = STRUCT_TYPES[tname] and S[tname]
    if st then
        local f = k ~= 'fields' and k ~= 'blank' and k ~= 'fixedIds' and st[k] or nil
        if f == nil then error(UNKNOWN, 0) end
        f.set(raw, v)
        putRaw(tname, key, raw)
        return
    end
    R.checkFieldValue(tname, k, v)
    if not R.setField(tname, raw, k, v) then error(UNKNOWN, 0) end
    if k == 'isKey' then raw.key_ref = nil end
    if k == 'name' and tname == 'MagicEffect' and tonumber(key) >= 100000 then raw.name = v end
    putRaw(tname, key, raw)
end
MutableMT.__tostring = function(r)
    -- RefId::toDebugString: pisownia z rekordu; efekty magiczne – nazwa indeksu
    local tname, key = rawget(r, '_t'), rawget(r, '_k')
    local raw = getRaw(tname, key)
    local id = raw and raw.id or rawget(r, '_id')
    if tname == 'MagicEffect' then id = names.MAGIC_EFFECT_NAMES[(tonumber(key) or -2) + 1] or id end
    return typeOf(tname).tostr .. '["' .. id .. '"]'
end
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

-- tableToClass/Race/Faction/…: `template`, potem pola obecne w tabeli
function M.structFromTable(tname, t)
    local st = S[tname]
    local raw = templateRaw(tname, t.template) or st.blank()
    for _, k in ipairs(st.fields) do
        if t[k] ~= nil then st[k].set(raw, t[k]) end
    end
    return raw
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
            if key == nil then key = tostring(names.customEffectIndex(string.lower(id))) end   -- nowy efekt magiczny
            if v == nil then
                host('content.erase', typeOf(tname).file, key, typeOf(tname).object)
                return
            end
            local st = STRUCT_TYPES[tname] and S[tname]
            if st and st.fixedIds and R.indexOfId(st.fixedIds, id) < 0 then
                -- ograniczenie portu: statystyki aktorów, zapisy i okna mają stały zestaw 8 atrybutów i 27 umiejętności
                error('OpenMWGodot: adding new ' .. st.fixedIds .. ' records is not supported yet', 0)
            end
            local raw
            if type(v) == 'table' and getmetatable(v) == MutableMT then
                local src = getRaw(rawget(v, '_t'), rawget(v, '_k'))
                raw = {}
                for kk, vv in pairs(src or {}) do raw[kk] = vv end
            elseif type(v) == 'table' then
                -- tableToX: tylko pola obsługiwane przez OpenMW (np. bez isKey)
                raw = STRUCT_TYPES[tname] and M.structFromTable(tname, v) or R.fromTable(tname, v, templateRaw(tname, v.template), tname == 'Miscellaneous' and R.DRAFT_FIELDS[tname] or nil)
                local rng = R.DRAFT_TYPE_RANGE[tname]
                if rng ~= nil then
                    local ty = tonumber(raw[rng[1]]) or 0
                    if ty < 0 or ty > rng[2] then error(rng[3], 0) end
                end
            else
                error('bad argument: record table expected', 3)
            end
            raw.id = id
            if tname == 'MagicEffect' and tonumber(key) >= 100000 then
                raw.index = tonumber(key)
                raw.name = raw.lua_name or id
            end
            putRaw(tname, key, raw)
        end,
        pairs = function()
            local ids = storeIds(tname)
            return function(_, i)
                i = i + 1
                if ids[i] ~= nil then return i, mutable(tname, ids[i]) end
            end, proxy, 0
        end,
        tostring = function() return 'userdata: ' .. (tostring({}):match('0x%x+') or '0x0') end,
    })
    return proxy
end

-- LuaUtil::cast / toString: tekst w cudzysłowie, reszta jak tostring
local function castText(v) return type(v) == 'string' and '"' .. v .. '"' or tostring(v) end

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
                error('Value "' .. castText(v) .. '" can not be casted to double', 0)
            end
            host('content.setGmst', id, v)
        end,
        pairs = function()
            local ids = host('records.ids', 'gmst') or {}
            local i = 0                                     -- klucz iteracji to identyfikator (as_function ze stanem)
            return function()
                i = i + 1
                local key = ids[i]
                if key ~= nil then return host('content.gmstId', key), host('content.gmst', key) end
            end, proxy, nil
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
            if v ~= nil and type(v) ~= 'number' then error('Value "' .. castText(v) .. '" can not be casted to float', 0) end
            host('content.setGlobal', id, v)
        end,
        pairs = function()
            local ids = host('records.ids', 'global') or {}
            local i = 0
            return function()
                i = i + 1
                if ids[i] ~= nil then return ids[i], host('content.global', ids[i]) end
            end, proxy, nil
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
        apparatuses = storeApi('Apparatus', { TYPE = strictReadOnly({ MortarPestle = 0, Alembic = 1, Calcinator = 2, Retort = 3 }) }),
        attributes = storeApi('Attribute'),
        classes = storeApi('Class'),
        factions = storeApi('Faction'),
        levelledCreatures = storeApi('CreatureLevList'),
        levelledItems = storeApi('ItemLevList'),
        lockpicks = storeApi('Lockpick'),
        races = storeApi('Race'),
        repairs = storeApi('Repair'),
        skills = storeApi('Skill'),
        weathers = ctx.weatherContent(validateId),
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
