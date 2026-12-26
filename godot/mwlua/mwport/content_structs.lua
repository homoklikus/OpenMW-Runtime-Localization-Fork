-- OpenMWGodot – OpenMW 0.52: rekordy modyfikowalne openmw.content o złożonej budowie (contentbindings.cpp 0.52):
-- klasy, rasy, frakcje, listy poziomowane, umiejętności, atrybuty. Każde pole to para odczyt/zapis na rekordzie portu
-- (world/records/<plik>.json); podobiekty (tablice, mapy, rangi) są widokami „na żywo”, jak usertype MutableXxx.
local ctx = ...
local native, host = ctx.native, ctx.host
local R = ctx.records
local ids = R.ids
local UNKNOWN = 'sol: cannot set (new_index) into this object: no defined new_index operation on usertype'
local SPEC = { 'combat', 'magic', 'stealth' }
local EMPTY_SKILLS = 7                       -- ESM::Race::RADTstruct::mBonus, ESM::Faction::FADTstruct::mSkills

local M = {}

local function finite(v)
    if type(v) ~= 'number' then error('bad argument: number expected, got ' .. type(v), 0) end
    if v ~= v or v == math.huge or v == -math.huge then error('Value must be a finite number', 0) end
    return v
end
local function str(v)
    if type(v) ~= 'string' then error('bad argument: string expected, got ' .. type(v), 0) end
    return v
end
local function bool(v)
    if type(v) ~= 'boolean' then error('bad argument: boolean expected, got ' .. type(v), 0) end
    return v
end
local function int(v)
    if type(v) ~= 'number' then error('bad argument: number expected, got ' .. type(v), 0) end
    return R.toInt(v)
end
local function idOf(kind, i) return (tonumber(i) or -1) >= 0 and ids(kind)[i + 1] or nil end
local function indexOf(kind, v) return R.indexOfId(kind, str(v)) end
local function specGet(raw) return SPEC[(tonumber(raw.specialization) or 0) + 1] end
local function specSet(raw, v)
    str(v)
    for i, n in ipairs(SPEC) do if n == v then raw.specialization = i - 1; return end end
    error('invalid specialization', 0)
end
-- identyfikator rekordu (RefId::deserializeText: nieznany → pusty)
local function refId(v)
    local id = string.lower(str(v))
    return host('refid.known', id) == true and id or ''
end

-- widok tablicy: a.len(raw), a.get(raw, i), a.set(raw, i, v) – i od 1; edit(fn) zapisuje rekord
local function arrayView(rec, a)
    local proxy
    proxy = native.newProxy({
        len = function() return a.len(rec.raw()) end,
        index = function(i)
            if type(i) ~= 'number' then return nil end
            local raw = rec.raw()
            if i < 1 or i > a.len(raw) then return nil end
            return a.get(raw, i)
        end,
        newindex = function(i, v)
            rec.edit(function(raw)
                local n = a.len(raw)
                if type(i) ~= 'number' or i < 1 or i > n + (a.grow and 1 or 0) then error('index out of range', 0) end
                if v == nil and a.grow and i > n then return end
                a.set(raw, i, v)
            end)
        end,
        pairs = function()
            return function(_, i)
                i = i + 1
                local raw = rec.raw()
                if i <= a.len(raw) then return i, a.get(raw, i) end
            end, proxy, 0
        end,
    })
    M.sources[proxy] = { rec = rec, array = a }
    return proxy
end
-- widoki → skąd pochodzą (przypisanie widoku innego rekordu kopiuje jego wartość)
M.sources = setmetatable({}, { __mode = 'k' })

-- tablica o stałym rozmiarze identyfikatorów (atrybuty/umiejętności jako indeksy portu)
local function idArray(field, kind, size, nilAllowed)
    local function list(raw)
        local out = {}
        for i = 1, size do out[i] = tonumber((raw[field] or {})[i]) or -1 end
        return out
    end
    local a = {
        len = function() return size end,
        get = function(raw, i) return idOf(kind, list(raw)[i]) end,
        set = function(raw, i, v)
            if v == nil and not nilAllowed then error('bad argument: string expected, got nil', 0) end
            local l = list(raw)
            l[i] = v == nil and -1 or indexOf(kind, v)
            raw[field] = l
        end,
    }
    return {
        get = function(rec) return arrayView(rec, a) end,
        set = function(raw, v)
            local l = {}
            for i = 1, size do
                local x = v ~= nil and v[i] or nil
                l[i] = x == nil and -1 or indexOf(kind, x)
            end
            raw[field] = l
        end,
    }
end

local function prop(field, conv, default, get)
    return {
        get = get and function(rec) return get(rec.raw()) end or function(rec)
            local v = rec.raw()[field]
            if v == nil then return default end
            return v
        end,
        set = function(raw, v) raw[field] = conv(v) end,
    }
end

-- obiekt z polami (szkoła magii, wzrost/waga, ranga, pozycja listy): f = {pole = {get(raw), set(raw, v)}}
local function objectView(rec, f, name)
    local p = setmetatable({}, {
        __index = function(_, k) local d = f[k]; return d and d[1](rec.raw()) or nil end,
        __newindex = function(_, k, v)
            local d = f[k]
            if d == nil then error(UNKNOWN, 0) end
            rec.edit(function(raw) d[2](raw, v) end)
        end,
        __tostring = name and function() return name end or nil,
    })
    M.sources[p] = { rec = rec, fields = f }
    return p
end

-- --- klasy (classbindings.cpp) ---------------------------------------------------------------------------------
M.Class = {
    fields = { 'name', 'description', 'isPlayable', 'specialization', 'attributes', 'minorSkills', 'majorSkills' },
    name = prop('name', str, ''), description = prop('description', str, ''), isPlayable = prop('playable', bool, false),
    specialization = { get = function(rec) return specGet(rec.raw()) end, set = specSet },
    attributes = idArray('attributes', 'attribute', 2), majorSkills = idArray('major_skills', 'skill', 5),
    minorSkills = idArray('minor_skills', 'skill', 5),
    blank = function() return { attributes = { -1, -1 }, major_skills = { -1, -1, -1, -1, -1 },
        minor_skills = { -1, -1, -1, -1, -1 }, specialization = 0, playable = false, services = 0 } end,
}

-- --- rasy (racebindings.cpp) -----------------------------------------------------------------------------------
local function heightWeight(field)
    local function side(s)
        return { function(raw) return tonumber((raw[field] or {})[s]) or 1 end,
            function(raw, v) raw[field] = { male = (raw[field] or {}).male or 1, female = (raw[field] or {}).female or 1 }; raw[field][s] = finite(v) end }
    end
    return {
        get = function(rec) return objectView(rec, { male = side('male'), female = side('female') }) end,
        set = function(raw, v)
            if v == nil then error('bad argument: table expected, got nil', 0) end
            raw[field] = { male = finite(v.male or 1), female = finite(v.female or 1) }
        end,
    }
end
local function raceAttr(raw, sex, i) return tonumber(((raw.attributes or {})[sex] or {})[i]) end
local function setRaceAttr(raw, i, male, female)
    local t = { male = {}, female = {} }
    for _, sex in ipairs({ 'male', 'female' }) do
        for k = 1, #ids('attribute') do t[sex][k] = raceAttr(raw, sex, k) or 0 end
    end
    t.male[i], t.female[i] = male or t.male[i], female or t.female[i]
    raw.attributes = t
end
local raceAttributes = {
    get = function(rec)
        local proxy
        local function entry(id)
            local i = R.indexOfId('attribute', id) + 1
            if i < 1 then return nil end
            return objectView(rec, {
                male = { function(raw) return raceAttr(raw, 'male', i) end, function(raw, v) setRaceAttr(raw, i, int(v), nil) end },
                female = { function(raw) return raceAttr(raw, 'female', i) end, function(raw, v) setRaceAttr(raw, i, nil, int(v)) end },
            })
        end
        proxy = native.newProxy({
            len = function() return #((rec.raw().attributes or {}).male or {}) end,
            index = function(id) return type(id) == 'string' and entry(id) or nil end,
            newindex = function(id, v)
                rec.edit(function(raw)
                    local i = R.indexOfId('attribute', str(id)) + 1
                    if i < 1 then return end
                    setRaceAttr(raw, i, v and int(v.male or 0) or 0, v and int(v.female or 0) or 0)
                end)
            end,
            pairs = function()
                -- std::map<RefId, …>: kolejność identyfikatorów
                local l = {}
                for _, id in ipairs(ids('attribute')) do l[#l + 1] = id end
                table.sort(l)
                local i = 0
                return function()
                    i = i + 1
                    if l[i] ~= nil then return l[i], entry(l[i]) end
                end, proxy, nil
            end,
        })
        return proxy
    end,
    set = function(raw, v)
        raw.attributes = nil
        for i, id in ipairs(ids('attribute')) do
            local x = v ~= nil and v[id] or nil
            if x == nil and v ~= nil then
                for k, y in pairs(v) do if type(k) == 'string' and string.lower(k) == id then x = y end end
            end
            setRaceAttr(raw, i, x and int(x.male or 0) or 0, x and int(x.female or 0) or 0)
        end
    end,
}
local raceSkills = {
    get = function(rec)
        local proxy
        proxy = native.newProxy({
            len = function() return 0 end,
            index = function(id)
                if type(id) ~= 'string' then return nil end
                local i = R.indexOfId('skill', id)
                for _, b in ipairs(rec.raw().skill_bonuses or {}) do if i >= 0 and b.skill == i then return b.bonus end end
            end,
            newindex = function(id, v)
                rec.edit(function(raw)
                    local i = R.indexOfId('skill', str(id))
                    if i < 0 then return end
                    local out, done = {}, false
                    for _, b in ipairs(raw.skill_bonuses or {}) do
                        if b.skill ~= i then out[#out + 1] = b
                        elseif v ~= nil and not done then out[#out + 1] = { skill = i, bonus = int(v) }; done = true end
                    end
                    if v ~= nil and not done then
                        if #out >= EMPTY_SKILLS then error('cannot add more than 7 skill bonuses', 0) end
                        out[#out + 1] = { skill = i, bonus = int(v) }
                    end
                    raw.skill_bonuses = out
                end)
            end,
            pairs = function()
                local l, i = rec.raw().skill_bonuses or {}, 0
                return function()
                    i = i + 1
                    if l[i] ~= nil then return idOf('skill', l[i].skill), l[i].bonus end
                end, proxy, nil
            end,
        })
        return proxy
    end,
    set = function(raw, v)
        local out, n = {}, 0
        for k, b in pairs(v or {}) do
            n = n + 1
            if n > EMPTY_SKILLS then error('cannot add more than 7 skill bonuses', 0) end
            local i = R.indexOfId('skill', str(k))
            if i >= 0 then out[#out + 1] = { skill = i, bonus = int(b) } end
        end
        raw.skill_bonuses = out
    end,
}
local raceSpellArray = {
    grow = true,
    len = function(raw) return #(raw.powers or {}) end,
    get = function(raw, i) return string.lower(raw.powers[i]) end,
    set = function(raw, i, v)
        local l = {}
        for k, x in ipairs(raw.powers or {}) do l[k] = x end
        if v == nil then table.remove(l, i) else l[i] = refId(v) end
        raw.powers = l
    end,
}
local function raceFlag(field, bit)
    return { get = function(rec) return rec.raw()[field] == true end, set = function(raw, v)
        raw[field] = v and true or false
        local f = tonumber(raw.flags) or 0
        local on = math.floor(f / bit) % 2 == 1
        if on ~= raw[field] then raw.flags = f + (raw[field] and bit or -bit) end
    end }
end
M.Race = {
    fields = { 'name', 'description', 'spells', 'skills', 'isPlayable', 'isBeast', 'height', 'weight', 'attributes' },
    name = prop('name', str, ''), description = prop('description', str, ''),
    isPlayable = raceFlag('playable', 1), isBeast = raceFlag('beast', 2),
    height = heightWeight('height'), weight = heightWeight('weight'),
    attributes = raceAttributes, skills = raceSkills,
    spells = { get = function(rec) return arrayView(rec, raceSpellArray) end, set = function(raw, v)
        local l = {}
        if v ~= nil then for i = 1, #v do local id = refId(v[i]); if id ~= '' then l[#l + 1] = id end end end
        raw.powers = l
    end },
    blank = function()
        local raw = { skill_bonuses = {}, powers = {}, flags = 0, playable = false, beast = false,
            height = { male = 1, female = 1 }, weight = { male = 1, female = 1 } }
        setRaceAttr(raw, 1, 0, 0)
        return raw
    end,
}

-- --- frakcje (factionbindings.cpp) -----------------------------------------------------------------------------
local RANKS = 10
local function rankReq(raw, i)
    local r = (raw.rank_requirements or {})[i] or {}
    local a = r.attributes or {}
    return { attributes = { tonumber(a[1]) or 0, tonumber(a[2]) or 0 }, primary_skill = tonumber(r.primary_skill) or 0,
        favoured_skill = tonumber(r.favoured_skill) or 0, reputation = tonumber(r.reputation) or 0 }
end
local function setReq(raw, i, fn)
    local l = {}
    for k = 1, RANKS do l[k] = rankReq(raw, k) end
    fn(l[i])
    raw.rank_requirements = l
end
-- nazwy rang: port trzyma je bez pustych na końcu
local function setRankName(raw, i, name)
    local l = {}
    for k = 1, RANKS do l[k] = (raw.ranks or {})[k] or '' end
    l[i] = name
    local n = RANKS
    while n > 0 and l[n] == '' do l[n] = nil; n = n - 1 end
    raw.ranks = l
end
local function rankAttributes(rec, i)
    return arrayView(rec, {
        len = function() return 2 end,
        get = function(raw, k) return rankReq(raw, i).attributes[k] end,
        set = function(raw, k, v) setReq(raw, i, function(r) r.attributes[k] = int(v) end) end,
    })
end
local function setRankAttributes(raw, i, v)
    setReq(raw, i, function(r) r.attributes = { v and v[1] and int(v[1]) or 0, v and v[2] and int(v[2]) or 0 } end)
end
local function rankView(rec, i)
    local function num(key) return { function(raw) return rankReq(raw, i)[key] end,
        function(raw, v) setReq(raw, i, function(r) r[key] = int(v) end) end } end
    local f = {
        name = { function(raw) return (raw.ranks or {})[i] or '' end, function(raw, v) setRankName(raw, i, str(v)) end },
        primarySkillValue = num('primary_skill'), favouredSkillValue = num('favoured_skill'), factionReputation = num('reputation'),
        attributeValues = { function() return rankAttributes(rec, i) end, function(raw, v) setRankAttributes(raw, i, v) end },
    }
    return objectView(rec, f)
end
local function setRank(raw, i, v)
    setRankName(raw, i, v and v.name or '')
    setReq(raw, i, function(r)
        r.primary_skill, r.favoured_skill = v and int(v.primarySkillValue or 0) or 0, v and int(v.favouredSkillValue or 0) or 0
        r.reputation = v and int(v.factionReputation or 0) or 0
    end)
    setRankAttributes(raw, i, v and v.attributeValues or nil)
end
local reactions = {
    get = function(rec)
        local proxy
        local function map() return rec.raw().reactions or {} end
        proxy = native.newProxy({
            len = function() local n = 0; for _ in pairs(map()) do n = n + 1 end; return n end,
            index = function(id)
                if type(id) ~= 'string' then return nil end
                for k, v in pairs(map()) do if string.lower(k) == string.lower(id) then return v end end
            end,
            newindex = function(id, v)
                rec.edit(function(raw)
                    local key, out = refId(id), {}
                    for k, x in pairs(raw.reactions or {}) do if string.lower(k) ~= key then out[k] = x end end
                    if v ~= nil then out[key] = int(v) end
                    raw.reactions = out
                end)
            end,
            pairs = function()
                local l, m, i = {}, map(), 0
                for k in pairs(m) do l[#l + 1] = k end
                table.sort(l, function(a, b) return string.lower(a) < string.lower(b) end)
                return function()
                    i = i + 1
                    if l[i] ~= nil then return string.lower(l[i]), m[l[i]] end
                end, proxy, nil
            end,
        })
        return proxy
    end,
    set = function(raw, v)
        local out = {}
        for k, x in pairs(v or {}) do local id = refId(k); if id ~= '' then out[id] = int(x) end end
        raw.reactions = out
    end,
}
M.Faction = {
    fields = { 'name', 'hidden', 'ranks', 'reactions', 'attributes', 'skills' },
    name = prop('name', str, ''), hidden = { get = function(rec) return rec.raw().hidden == true end,
        set = function(raw, v) raw.hidden = v and true or false end },
    attributes = idArray('attributes', 'attribute', 2, true), skills = idArray('skills', 'skill', EMPTY_SKILLS, true),
    reactions = reactions,
    ranks = {
        get = function(rec)
            return arrayView(rec, { len = function() return RANKS end, get = function(_, i) return rankView(rec, i) end,
                set = function(raw, i, v) setRank(raw, i, v) end })
        end,
        set = function(raw, v)
            local n = v ~= nil and #v or 0
            for i = 1, RANKS do setRank(raw, i, i <= n and v[i] or nil) end
        end,
    },
    blank = function()
        local raw = { attributes = { -1, -1 }, skills = {}, reactions = {}, hidden = false, ranks = {} }
        setReq(raw, 1, function() end)
        return raw
    end,
}

-- --- listy poziomowane (types/levelledlist.cpp) ----------------------------------------------------------------
local function levItem(v)
    if type(v) ~= 'table' and type(v) ~= 'userdata' then error('bad argument: table expected, got ' .. type(v), 0) end
    return { id = v.id ~= nil and refId(v.id) or '', level = v.level ~= nil and int(v.level) or 0 }
end
local levArray
local function levItemView(rec, i)
    local function item(raw)
        local e = (raw.items or {})[i]
        if e == nil then error('index out of range', 0) end
        return e
    end
    local function set(key, conv)
        return function(raw, v)
            item(raw)
            local l = {}
            for k, x in ipairs(raw.items) do l[k] = { id = x.id, level = x.level } end
            l[i][key] = conv(v)
            raw.items = l
        end
    end
    return objectView(rec, { id = { function(raw) local id = item(raw).id; return id ~= '' and string.lower(id) or nil end, set('id', refId) },
        level = { function(raw) return item(raw).level or 0 end, set('level', int) } })
end
local function levelled(itemsField, each)
    local function flag(bit)
        return { get = function(rec) return math.floor((tonumber(rec.raw().flags) or 0) / bit) % 2 == 1 end, set = function(raw, v)
            local f = tonumber(raw.flags) or 0
            local on = math.floor(f / bit) % 2 == 1
            if on ~= (v and true or false) then raw.flags = f + (v and bit or -bit) end
        end }
    end
    local T = {
        fields = { 'chanceNone', itemsField, 'calculateFromAllLevels', each and 'calculateForEach' or nil },
        chanceNone = { get = function(rec) return math.max(0, math.min(1, (tonumber(rec.raw().chance_none) or 0) / 100)) end,
            -- static_cast<unsigned char>(clamp(chance) * 100.f) – obliczenie w pojedynczej precyzji
            set = function(raw, v) raw.chance_none = math.floor(native.float32(math.max(0, math.min(1, finite(v))) * 100)) end },
        -- ItemLevList: Each = 1, AllLevels = 2; CreatureLevList: AllLevels = 1 (loadlevlist.hpp)
        calculateFromAllLevels = flag(each and 2 or 1),
        blank = function() return { items = {}, flags = 0, chance_none = 0 } end,
    }
    if each then T.calculateForEach = flag(1) end
    T[itemsField] = {
        get = function(rec)
            return arrayView(rec, { grow = true, len = function(raw) return #(raw.items or {}) end,
                get = function(_, i) return levItemView(rec, i) end,
                set = function(raw, i, v)
                    local l = {}
                    for k, x in ipairs(raw.items or {}) do l[k] = x end
                    if v == nil then table.remove(l, i) else l[i] = levItem(v) end
                    raw.items = l
                end })
        end,
        set = function(raw, v)
            local l = {}
            if v ~= nil then for i = 1, #v do l[i] = levItem(v[i]) end end
            raw.items = l
        end,
    }
    return T
end
M.ItemLevList = levelled('items', true)
M.CreatureLevList = levelled('creatures', false)

-- --- atrybuty i umiejętności (stats.cpp) -----------------------------------------------------------------------
local function icon() return { get = function(rec) return host('res.correct', { 'icons' }, rec.raw().icon or '') end,
    set = function(raw, v) raw.icon = str(v) end } end
M.Attribute = {
    fields = { 'description', 'icon', 'name', 'werewolfValue' },
    name = prop('name', str, ''), description = prop('description', str, ''), icon = icon(),
    werewolfValue = prop('werewolf_value', finite, 0),
    blank = function() return {} end,
    fixedIds = 'attribute',
}
local SCHOOL = { name = str, areaSound = false, boltSound = false, castSound = false, failureSound = false, hitSound = false, autoCalcMax = int }
local function schoolFrom(v)
    local s = { name = v.name or '', autoCalcMax = v.autoCalcMax and int(v.autoCalcMax) or 0 }
    for k, conv in pairs(SCHOOL) do if conv == false then s[k] = v[k] and refId(v[k]) or '' end end
    return s
end
local schoolFields = {}
for k, conv in pairs(SCHOOL) do
    schoolFields[k] = { function(raw) local x = (raw.school or {})[k]; if x == '' and conv == false then return nil end; return x end,
        function(raw, v)
            local s = schoolFrom(raw.school or {})
            s[k] = conv and conv(v) or v ~= nil and refId(v) or ''
            raw.school = s
        end }
end
local gainArray = {
    len = function() return 4 end,
    get = function(raw, i) return tonumber((raw.use_values or {})[i]) or 0 end,
    set = function(raw, i, v)
        local l = {}
        for k = 1, 4 do l[k] = tonumber((raw.use_values or {})[k]) or 0 end
        l[i] = finite(v)
        raw.use_values = l
    end,
}
M.Skill = {
    fields = { 'description', 'name', 'icon', 'attribute', 'specialization', 'werewolfValue', 'skillGain', 'school' },
    name = prop('name', str, ''), description = prop('description', str, ''), icon = icon(),
    werewolfValue = prop('werewolf_value', finite, 0),
    attribute = { get = function(rec) return idOf('attribute', rec.raw().attribute) end,
        set = function(raw, v) raw.attribute = v == nil and -1 or indexOf('attribute', v) end },
    specialization = { get = function(rec) return specGet(rec.raw()) end, set = specSet },
    school = { get = function(rec) return rec.raw().school and objectView(rec, schoolFields) or nil end,
        set = function(raw, v) raw.school = v ~= nil and schoolFrom(v) or false end },
    skillGain = { get = function(rec) return arrayView(rec, gainArray) end, set = function(raw, v)
        local l = {}
        for i = 1, 4 do l[i] = v ~= nil and v[i] ~= nil and finite(v[i]) or 0 end
        raw.use_values = l
    end },
    blank = function() return { attribute = -1, specialization = 0, use_values = { 0, 0, 0, 0 } } end,
    fixedIds = 'skill',
}

return M
