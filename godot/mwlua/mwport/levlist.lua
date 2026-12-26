-- OpenMWGodot – OpenMW 0.52: listy poziomowane (types/levelledlist.cpp) i części ciała (types/bodypart.cpp).
--
-- types.LevelledCreature i types.Item.levelledItems: record, records, createRecordDraft; rekordy ESM3_CreatureLevelledList /
-- ESM3_ItemLevelledList (id, chanceNone 0–1, creatures/items, flagi, getRandomId). Rekordów nie buforujemy –
-- AddToLevCreature / AddToLevItem podmieniają listę (ESMStore::overrideRecord), a record() zwraca bieżący rekord.
-- types.BodyPart: tylko odczyt.
local M = {}
local READONLY = 'sol: cannot write to a readonly property'

local LevItemMT = {
    __index = function(it, k) return rawget(it, '_f')[k] end,
    __newindex = function() error(READONLY, 0) end,
}
LevItemMT.__tostring = function(it)
    local f = rawget(it, '_f')
    return 'ESM3_LevelledListItem["' .. f.id .. '", ' .. tostring(f.level) .. ']'
end

local drafts = setmetatable({}, { __mode = 'k' }) -- szkic → { file, raw }

function M.install(ctx)
    local host, native, recordsM = ctx.host, ctx.native, ctx.records
    local toInt = recordsM.toInt

    local function shown(id)
        local s = recordsM.displayId(tostring(id or ''))
        if s == '' then return 'Empty{}' end
        return string.sub(s, 1, 10) == 'Generated:' and s or '"' .. s .. '"'
    end

    -- magazyn tylko do odczytu (recordstore.hpp)
    local function store(file, recordType, view)
        local ver, ids = nil, nil
        local function load()
            if ids == nil or ver ~= M.version then
                ids, ver = host('records.ids', file) or {}, M.version
            end
            return ids
        end
        local function get(id)
            local raw = host('records.raw', file, id)
            return raw and view(id, raw) or nil
        end
        local proxy
        proxy = native.newProxy({
            len = function() return #load() end,
            index = function(k)
                if type(k) == 'number' then local id = load()[k]; return id and get(id) or nil end
                if type(k) == 'string' then return get(string.lower(k)) end
            end,
            pairs = function()
                local l = load()
                return function(_, i)
                    i = i + 1
                    if l[i] ~= nil then return i, get(l[i]) end
                end, proxy, 0
            end,
            tostring = function() return '{' .. #load() .. ' ' .. recordType .. ' records}' end,
        })
        return proxy, get
    end

    local function levelled(file, recordType, usertype, field, creature)
        local MT = {}
        local function flag(raw, bit) return math.floor((tonumber(raw.flags) or 0) / bit) % 2 == 1 end
        local function view(id, raw) return setmetatable({ _id = id, _raw = raw }, MT) end
        MT.__index = function(r, k)
            local raw = rawget(r, '_raw')
            if k == 'id' then return recordsM.displayId(rawget(r, '_id')) end
            if k == 'chanceNone' then return math.max(0, math.min(1, native.float32((tonumber(raw.chance_none) or 0) / 100))) end
            -- CreatureLevList: AllLevels = 1; ItemLevList: Each = 1, AllLevels = 2 (loadlevlist.hpp)
            if k == 'calculateFromAllLevels' then return flag(raw, creature and 1 or 2) end
            if k == 'calculateForEach' and not creature then return flag(raw, 1) end
            if k == field then
                local res = {}
                for i, it in ipairs(raw.items or {}) do
                    res[i] = setmetatable({ _f = { id = string.lower(it.id or ''), level = it.level or 0 } }, LevItemMT)
                end
                return res
            end
            if k == 'getRandomId' then
                return function(self, level)
                    if type(self) ~= 'table' or getmetatable(self) ~= MT then
                        ctx.argError('getRandomId', 1, usertype, type(self))
                    end
                    if type(level) ~= 'number' then ctx.argError('getRandomId', 2, 'number', type(level)) end
                    -- 0.52: ESM::RefId – brak wyniku (pusty identyfikator) to nil
                    local id = host('levlist.random', rawget(self, '_raw'), creature, toInt(level))
                    if id == nil or id == '' then return nil end
                    return recordsM.displayId(id)
                end
            end
            if k == '__type' then return { name = 'ESM::' .. recordType } end
            return nil
        end
        MT.__newindex = function() error(READONLY, 0) end
        MT.__tostring = function(r) return usertype .. '[' .. shown(rawget(r, '_id')) .. ']' end

        local records, get = store(file, recordType, view)
        local t = { records = records }
        t.record = function(objOrId)
            if ctx.isObject(objOrId) then
                if not creature then error('Requires type \'' .. recordType .. '\'', 0) end
                return get(string.lower(ctx.checkRecordType('LevelledCreature', objOrId).recordId))
            end
            if type(objOrId) ~= 'string' then ctx.argError('record', 1, 'GameObject or string', type(objOrId)) end
            return get(string.lower(objOrId))
        end
        -- tableToCreatureLevList / tableToItemLevList
        local function levItem(v)
            if type(v) == 'table' and getmetatable(v) == LevItemMT then v = rawget(v, '_f') end
            local ok, id, level = pcall(function() return v.id, v.level end)
            if not ok then error('sol: runtime error: value is not a valid levelled list item', 0) end
            return { id = id ~= nil and string.lower(id) or '', level = level ~= nil and toInt(level) or 0 }
        end
        t.createRecordDraft = function(tbl)
            if type(tbl) ~= 'table' then ctx.argError('createRecordDraft', 1, 'table', type(tbl)) end
            local raw, id = { items = {}, flags = 0, chance_none = 0 }, ''
            if tbl.template ~= nil then
                local src
                if type(tbl.template) == 'table' and getmetatable(tbl.template) == MT then
                    src, id = rawget(tbl.template, '_raw'), rawget(tbl.template, '_id')
                else
                    src = ctx.mutableRaw(creature and 'CreatureLevList' or 'ItemLevList', tbl.template)
                    if src ~= nil then id = tbl.template.id or '' end
                end
                if src == nil then error('Value is not a valid ' .. usertype .. ' record', 0) end
                raw = { items = src.items or {}, flags = tonumber(src.flags) or 0, chance_none = tonumber(src.chance_none) or 0 }
            end
            if tbl.chanceNone ~= nil then
                raw.chance_none = math.floor(native.float32(math.max(0, math.min(1, tbl.chanceNone)) * 100))
            end
            if tbl[field] ~= nil then
                local l = {}
                for i = 1, #tbl[field] do l[i] = levItem(tbl[field][i]) end
                raw.items = l
            end
            local function setFlag(key, bit)
                if tbl[key] == nil then return end
                local on = flag(raw, bit)
                if on ~= (tbl[key] and true or false) then raw.flags = raw.flags + (on and -bit or bit) end
            end
            setFlag('calculateFromAllLevels', creature and 1 or 2)
            if not creature then setFlag('calculateForEach', 1) end
            local rec = view(id, raw)
            drafts[rec] = { file = file, raw = raw, get = get }
            return rec
        end
        return t
    end
    M.creatures = levelled('leveledcreature', 'CreatureLevList', 'ESM3_CreatureLevelledList', 'creatures', true)
    M.items = levelled('leveleditem', 'ItemLevList', 'ESM3_ItemLevelledList', 'items', false)

    -- ESM3_BodyPart
    local BodyMT = {}
    BodyMT.__index = function(r, k)
        local raw = rawget(r, '_raw')
        if k == 'id' then return recordsM.displayId(rawget(r, '_id')) end
        if k == 'race' then return (raw.race ~= nil and raw.race ~= '') and string.lower(raw.race) or nil end
        if k == 'model' then return recordsM.vfsPath('meshes', raw.model or '') end
        if k == 'isFemale' then return raw.female == true end
        if k == 'isPlayable' then return raw.playable == true end
        if k == 'isVampire' then return raw.vampire == true end
        if k == 'type' then return ({ [0] = 'skin', [1] = 'clothing', [2] = 'armor' })[tonumber(raw.mesh_type) or 0] end
        if k == '__type' then return { name = 'ESM::BodyPart' } end
        return nil
    end
    BodyMT.__newindex = function() error(READONLY, 0) end
    BodyMT.__tostring = function(r) return 'ESM3_BodyPart[' .. shown(rawget(r, '_id')) .. ']' end
    M.installBodyPart = function(t)
        local records, get = store('bodypart', 'BodyPart', function(id, raw) return setmetatable({ _id = id, _raw = raw }, BodyMT) end)
        t.records = records
        t.record = function(objOrId)
            if ctx.isObject(objOrId) then return get(string.lower(ctx.checkRecordType('BodyPart', objOrId).recordId)) end
            if type(objOrId) ~= 'string' then ctx.argError('record', 1, 'GameObject or string', type(objOrId)) end
            return get(string.lower(objOrId))
        end
    end

    -- World::createRecord(CreatureLevList | ItemLevList); nil – inny rodzaj rekordu
    M.create = function(rec)
        local d = drafts[rec]
        local mt = type(rec) == 'table' and getmetatable(rec) or nil
        if d == nil then return nil end
        return function()
            local id = host('records.create', d.file, d.raw)
            M.version = (M.version or 0) + 1
            return d.get(id)
        end
    end
    return M
end
M.version = 0
return M
