-- OpenMWGodot – etap 11B: powiązania API Lua OpenMW 0.51 dla portu.
--
-- Odpowiednik apps/openmw/mwlua (luabindings.cpp, objectbindings.cpp, corebindings.cpp, worldbindings.cpp,
-- cellbindings.cpp, nearbybindings.cpp, types/*.cpp) – sygnatury, walidacja, komunikaty błędów i semantyka
-- (natychmiastowe vs opóźnione zmiany świata) przeniesione z kodu OpenMW; tam, gdzie OpenMW sięga do MWWorld/
-- MWMechanics, ta warstwa pyta stan gry portu przez native.host(op, …) (godot/scripts/mw/mw_lua_host.gd).
-- Ładowana raz przez MWLuaRuntime::setup_game jako biblioteka wewnętrzna; skrypty modów nie mają dostępu do `native`.
--
-- Konteksty jak w OpenMW: global (GObject – pełny dostęp, openmw.world), local (LObject – odczyt cudzych obiektów,
-- openmw.self, openmw.nearby), player (local + pakiety gracza).
local native = ...
local util = native.util

local K_GLOBAL, K_LOCAL, K_SELF = 0, 1, 2
local API_REVISION = 167 -- OPENMW_LUA_API_REVISION z CMakeLists.txt OpenMW 0.52.0

local api = {}
local host = native.host
local newObject, objectId, objectKind = native.newObject, native.objectId, native.objectKind
local isObject, isList = native.isObject, native.isList

local function readOnly(t) return native.makeReadOnly(t) end
local function strictReadOnly(t) return native.makeStrictReadOnly(t) end

-- moduły portu (biblioteki wewnętrzne mwport.*) dostają te same narzędzia
local moduleCtx = { native = native, host = host, util = util, objectId = objectId, objectKind = objectKind,
    isObject = isObject, K_GLOBAL = K_GLOBAL, K_LOCAL = K_LOCAL, K_SELF = K_SELF, readOnly = readOnly,
    strictReadOnly = strictReadOnly }
moduleCtx.dialInfoRaw = setmetatable({}, { __mode = 'k' }) -- odpowiedź rozmowy (rekord Lua) → { temat, numer }
moduleCtx.newObject = newObject
local function loadModule(name)
    local f = native.loadInternal(name)
    return f(moduleCtx)
end
-- ESM::MagicEffect::sMagicEffectIds (loadmgef.cpp, OpenMW 0.51): indeks → nazwa; identyfikator Lua = nazwa małymi
-- literami (RefId::serializeText)
local MAGIC_EFFECT_NAMES = { 'WaterBreathing', 'SwiftSwim', 'WaterWalking', 'Shield', 'FireShield', 'LightningShield', 'FrostShield', 'Burden', 'Feather', 'Jump', 'Levitate', 'SlowFall', 'Lock', 'Open', 'FireDamage', 'ShockDamage', 'FrostDamage', 'DrainAttribute', 'DrainHealth', 'DrainMagicka', 'DrainFatigue', 'DrainSkill', 'DamageAttribute', 'DamageHealth', 'DamageMagicka', 'DamageFatigue', 'DamageSkill', 'Poison', 'WeaknessToFire', 'WeaknessToFrost', 'WeaknessToShock', 'WeaknessToMagicka', 'WeaknessToCommonDisease', 'WeaknessToBlightDisease', 'WeaknessToCorprusDisease', 'WeaknessToPoison', 'WeaknessToNormalWeapons', 'DisintegrateWeapon', 'DisintegrateArmor', 'Invisibility', 'Chameleon', 'Light', 'Sanctuary', 'NightEye', 'Charm', 'Paralyze', 'Silence', 'Blind', 'Sound', 'CalmHumanoid', 'CalmCreature', 'FrenzyHumanoid', 'FrenzyCreature', 'DemoralizeHumanoid', 'DemoralizeCreature', 'RallyHumanoid', 'RallyCreature', 'Dispel', 'Soultrap', 'Telekinesis', 'Mark', 'Recall', 'DivineIntervention', 'AlmsiviIntervention', 'DetectAnimal', 'DetectEnchantment', 'DetectKey', 'SpellAbsorption', 'Reflect', 'CureCommonDisease', 'CureBlightDisease', 'CureCorprusDisease', 'CurePoison', 'CureParalyzation', 'RestoreAttribute', 'RestoreHealth', 'RestoreMagicka', 'RestoreFatigue', 'RestoreSkill', 'FortifyAttribute', 'FortifyHealth', 'FortifyMagicka', 'FortifyFatigue', 'FortifySkill', 'FortifyMaximumMagicka', 'AbsorbAttribute', 'AbsorbHealth', 'AbsorbMagicka', 'AbsorbFatigue', 'AbsorbSkill', 'ResistFire', 'ResistFrost', 'ResistShock', 'ResistMagicka', 'ResistCommonDisease', 'ResistBlightDisease', 'ResistCorprusDisease', 'ResistPoison', 'ResistNormalWeapons', 'ResistParalysis', 'RemoveCurse', 'TurnUndead', 'SummonScamp', 'SummonClannfear', 'SummonDaedroth', 'SummonDremora', 'SummonAncestralGhost', 'SummonSkeletalMinion', 'SummonBonewalker', 'SummonGreaterBonewalker', 'SummonBonelord', 'SummonWingedTwilight', 'SummonHunger', 'SummonGoldenSaint', 'SummonFlameAtronach', 'SummonFrostAtronach', 'SummonStormAtronach', 'FortifyAttack', 'CommandCreature', 'CommandHumanoid', 'BoundDagger', 'BoundLongsword', 'BoundMace', 'BoundBattleAxe', 'BoundSpear', 'BoundLongbow', 'ExtraSpell', 'BoundCuirass', 'BoundHelm', 'BoundBoots', 'BoundShield', 'BoundGloves', 'Corprus', 'Vampirism', 'SummonCenturionSphere', 'SunDamage', 'StuntedMagicka', 'SummonFabricant', 'SummonWolf', 'SummonBear', 'SummonBonewolf', 'SummonCreature04', 'SummonCreature05' }
-- MagicEffect::sGmstEffectIds – GMST nazwy efektu (ESM::MagicEffect::mName)
local MAGIC_EFFECT_GMST = { 'sEffectWaterBreathing', 'sEffectSwiftSwim', 'sEffectWaterWalking', 'sEffectShield', 'sEffectFireShield', 'sEffectLightningShield', 'sEffectFrostShield', 'sEffectBurden', 'sEffectFeather', 'sEffectJump', 'sEffectLevitate', 'sEffectSlowFall', 'sEffectLock', 'sEffectOpen', 'sEffectFireDamage', 'sEffectShockDamage', 'sEffectFrostDamage', 'sEffectDrainAttribute', 'sEffectDrainHealth', 'sEffectDrainSpellpoints', 'sEffectDrainFatigue', 'sEffectDrainSkill', 'sEffectDamageAttribute', 'sEffectDamageHealth', 'sEffectDamageMagicka', 'sEffectDamageFatigue', 'sEffectDamageSkill', 'sEffectPoison', 'sEffectWeaknesstoFire', 'sEffectWeaknesstoFrost', 'sEffectWeaknesstoShock', 'sEffectWeaknesstoMagicka', 'sEffectWeaknesstoCommonDisease', 'sEffectWeaknesstoBlightDisease', 'sEffectWeaknesstoCorprusDisease', 'sEffectWeaknesstoPoison', 'sEffectWeaknesstoNormalWeapons', 'sEffectDisintegrateWeapon', 'sEffectDisintegrateArmor', 'sEffectInvisibility', 'sEffectChameleon', 'sEffectLight', 'sEffectSanctuary', 'sEffectNightEye', 'sEffectCharm', 'sEffectParalyze', 'sEffectSilence', 'sEffectBlind', 'sEffectSound', 'sEffectCalmHumanoid', 'sEffectCalmCreature', 'sEffectFrenzyHumanoid', 'sEffectFrenzyCreature', 'sEffectDemoralizeHumanoid', 'sEffectDemoralizeCreature', 'sEffectRallyHumanoid', 'sEffectRallyCreature', 'sEffectDispel', 'sEffectSoultrap', 'sEffectTelekinesis', 'sEffectMark', 'sEffectRecall', 'sEffectDivineIntervention', 'sEffectAlmsiviIntervention', 'sEffectDetectAnimal', 'sEffectDetectEnchantment', 'sEffectDetectKey', 'sEffectSpellAbsorption', 'sEffectReflect', 'sEffectCureCommonDisease', 'sEffectCureBlightDisease', 'sEffectCureCorprusDisease', 'sEffectCurePoison', 'sEffectCureParalyzation', 'sEffectRestoreAttribute', 'sEffectRestoreHealth', 'sEffectRestoreSpellPoints', 'sEffectRestoreFatigue', 'sEffectRestoreSkill', 'sEffectFortifyAttribute', 'sEffectFortifyHealth', 'sEffectFortifySpellpoints', 'sEffectFortifyFatigue', 'sEffectFortifySkill', 'sEffectFortifyMagickaMultiplier', 'sEffectAbsorbAttribute', 'sEffectAbsorbHealth', 'sEffectAbsorbSpellPoints', 'sEffectAbsorbFatigue', 'sEffectAbsorbSkill', 'sEffectResistFire', 'sEffectResistFrost', 'sEffectResistShock', 'sEffectResistMagicka', 'sEffectResistCommonDisease', 'sEffectResistBlightDisease', 'sEffectResistCorprusDisease', 'sEffectResistPoison', 'sEffectResistNormalWeapons', 'sEffectResistParalysis', 'sEffectRemoveCurse', 'sEffectTurnUndead', 'sEffectSummonScamp', 'sEffectSummonClannfear', 'sEffectSummonDaedroth', 'sEffectSummonDremora', 'sEffectSummonAncestralGhost', 'sEffectSummonSkeletalMinion', 'sEffectSummonLeastBonewalker', 'sEffectSummonGreaterBonewalker', 'sEffectSummonBonelord', 'sEffectSummonWingedTwilight', 'sEffectSummonHunger', 'sEffectSummonGoldenSaint', 'sEffectSummonFlameAtronach', 'sEffectSummonFrostAtronach', 'sEffectSummonStormAtronach', 'sEffectFortifyAttackBonus', 'sEffectCommandCreatures', 'sEffectCommandHumanoids', 'sEffectBoundDagger', 'sEffectBoundLongsword', 'sEffectBoundMace', 'sEffectBoundBattleAxe', 'sEffectBoundSpear', 'sEffectBoundLongbow', 'sEffectExtraSpell', 'sEffectBoundCuirass', 'sEffectBoundHelm', 'sEffectBoundBoots', 'sEffectBoundShield', 'sEffectBoundGloves', 'sEffectCorpus', 'sEffectVampirism', 'sEffectSummonCenturionSphere', 'sEffectSunDamage', 'sEffectStuntedMagicka', 'sEffectSummonFabricant', 'sEffectSummonCreature01', 'sEffectSummonCreature02', 'sEffectSummonCreature03', 'sEffectSummonCreature04', 'sEffectSummonCreature05' }
local MAGIC_EFFECT_INDEX = {}
for i, n in ipairs(MAGIC_EFFECT_NAMES) do MAGIC_EFFECT_INDEX[string.lower(n)] = i - 1 end
-- efekty z argumentem (ESM::MagicEffect::TargetAttribute / TargetSkill)
local FX_ATTR = { [17] = true, [22] = true, [74] = true, [79] = true, [85] = true }
local FX_SKILL = { [21] = true, [26] = true, [78] = true, [83] = true, [89] = true }
-- rekordy ESM3 w układzie Lua (records.lua) i openmw.content (content.lua) – blok C
-- Efekty dodane przez openmw.content (dowolny identyfikator tekstowy): stały numer wyznaczony z identyfikatora
-- (rekordy portu i zapisy trzymają numer efektu; ten sam przy każdym uruchomieniu)
local CUSTOM_EFFECT_BASE = 100000
local function customEffectIndex(id)
    local h = 5381
    for i = 1, #id do h = (h * 33 + string.byte(id, i)) % 1073741824 end
    return CUSTOM_EFFECT_BASE + h
end
setmetatable(MAGIC_EFFECT_INDEX, { __index = function(_, id)
    if type(id) ~= 'string' or id == '' then return nil end
    local idx = customEffectIndex(id)
    return host('records.raw', 'magiceffect', tostring(idx)) ~= nil and idx or nil
end })
setmetatable(MAGIC_EFFECT_NAMES, { __index = function(_, i)
    if type(i) ~= 'number' or i <= CUSTOM_EFFECT_BASE then return nil end
    local raw = host('records.raw', 'magiceffect', tostring(i - 1))
    return raw and raw.id or nil
end })
moduleCtx.names = { customEffectIndex = customEffectIndex, MAGIC_EFFECT_NAMES = MAGIC_EFFECT_NAMES, MAGIC_EFFECT_INDEX = MAGIC_EFFECT_INDEX,
    MAGIC_EFFECT_GMST = MAGIC_EFFECT_GMST }
local recordsM = loadModule('mwport.records')
local coreMagicPkg
moduleCtx.records = recordsM
moduleCtx.structs = loadModule('mwport.content_structs')
moduleCtx.weatherContent = function(validateId) return loadModule('mwport.weather').content(validateId) end
local contentM = loadModule('mwport.content')
-- magazyn rekordów tylko do odczytu (addRecordFunctionBinding: records – #, [i], [id], ipairs/pairs; record(id))
local function luaRecordStore(tname, keyOf, luaIdOf)
    local file = recordsM.TYPES[tname].file
    local function ids() return host('records.ids', file) or {} end
    local function rec(key)
        if key == nil then return nil end
        local raw = host('records.raw', file, key)
        if raw == nil then return nil end
        if tname == 'MagicEffect' then return recordsM.magicEffect(luaIdOf(key)) end
        return recordsM.readOnlyRecord(tname, luaIdOf(key), raw)
    end
    local proxy
    proxy = native.newProxy({
        len = function() return #ids() end,
        index = function(k)
            if type(k) == 'number' then return rec(ids()[k]) end
            if type(k) == 'string' then return rec(keyOf(k)) end
        end,
        pairs = function()
            local l = ids()
            return function(_, i)
                i = i + 1
                if l[i] ~= nil then return i, rec(l[i]) end
            end, proxy, 0
        end,
        tostring = function() return '{' .. #ids() .. ' ' .. tname .. ' records}' end,
    })
    return proxy, function(id)
        if type(id) ~= 'string' then error('bad argument #1 to record (string expected, got ' .. type(id) .. ')', 2) end
        return rec(keyOf(id))
    end
end
local function lowerKey(id) return string.lower(id) end
local function sameKey(k) return k end
local function effectKeyOf(id)
    local idx = MAGIC_EFFECT_INDEX[string.lower(id)]
    return idx ~= nil and tostring(idx) or nil
end
local function effectLuaId(k)
    local n = MAGIC_EFFECT_NAMES[(tonumber(k) or -2) + 1]
    return n and string.lower(n) or k
end
local statsM = loadModule('mwport.stats')
local coreStatsPkg = statsM.coreStats()
local uiM = loadModule('mwport.ui')
local soundM = loadModule('mwport.sound')
local cameraM = loadModule('mwport.camera')
local animationM = loadModule('mwport.animation')

local function vec3(a)
    if a == nil then return nil end
    return util.vector3(a[1] or 0, a[2] or 0, a[3] or 0)
end

-- OpenMW: obrót obiektu → TransformQ; aktorzy – tylko obrót wokół Z (toQuat(pos, isActor))
-- (Lua: a * b = osg b.mQ * a.mQ; OpenMW: aktor Quat(rx,-X)*Quat(rz,-Z), inne makeOsgQuat = Z*Y*X w osg)
local function rotationOf(r, isActor)
    local T = util.transform
    if r == nil then return T.identity end
    if isActor then
        return T.rotateZ(r[3]) * T.rotateX(r[1])
    end
    return T.rotateX(r[1]) * (T.rotateY(r[2]) * T.rotateZ(r[3]))
end

-- toEulerRotation: aktor – getAnglesXZ, inne – getAnglesZYX
local function toEuler(t, isActor)
    if isActor then
        local x, z = t:getAnglesXZ()
        return { x, 0, z }
    end
    local z, y, x = t:getAnglesZYX()
    return { x, y, z }
end

local function argError(fn, n, expected, got)
    error(string.format("bad argument #%d to '%s' (%s expected, got %s)", n, fn, expected, got), 3)
end

local function isGlobalObject(o) return isObject(o) and objectKind(o) == K_GLOBAL end

-- --------------------------------------------------------------------------------------------------------------
-- Obiekty
-- --------------------------------------------------------------------------------------------------------------

local function wrap(id, kind)
    if id == nil then return nil end
    return newObject(id, kind == K_SELF and K_LOCAL or kind)
end

-- Stan obiektów w czasie aktualizacji Lua jest stały (OpenMW: skrypty działają w osobnym wątku przy świecie tylko
-- do odczytu; zmiany idą przez opóźnione akcje) – migawka obiektu w obrębie klatki, unieważniana przez
-- api.invalidate() (początek update i synchronizedUpdate, po akcjach, fragmenty testów) i natychmiastowe zmiany
-- z Lua (removeFn). recordId, typ i plik treści obiektu nie zmieniają się nigdy.
local infoCache = {}
local staticInfo = setmetatable({}, { __mode = 'k' })
local staticById = {}
local function rawInfo(id)
    local i = infoCache[id]
    if i == nil then
        i = host('obj.info', id)
        if i == nil then return nil end
        infoCache[id] = i
        local s = staticById[id]
        if s == nil or s.type ~= i.type then             -- lista stworzeń wylosowała coś przy następnym wejściu
            i.recordId = recordsM.displayId(i.recordId)
            staticById[id] = { recordId = i.recordId, type = i.type, contentFile = i.contentFile, actor = i.actor }
        end
    end
    return i
end
local function info(o)
    local i = rawInfo(objectId(o))
    if i == nil then
        error('Object is not available: ' .. objectId(o), 3)
    end
    return i
end
local function sinfo(o)
    local id = objectId(o)
    local s = staticById[id]
    if s == nil then
        local i = rawInfo(id)
        if i == nil then error('Object is not available: ' .. id, 3) end
        s = staticById[id]
    end
    return s
end
local actorFlags = nil                 -- (niżej: flagsOf)
local refreshLists                     -- (niżej: listy obiektów sceny)
-- numery list działających czarów (active.list) aktorów sceny jednym pytaniem, gdy skrypty pytają o wielu aktorów
-- naraz (Tamriel_Data: co klatkę o każdego); ważność jak infoCache, zmiana czarów z Lua unieważnia
local activeTokens = nil
local activeAsks = 0
local askedIds, askedN = {}, 0           -- pytani od ostatniego unieważnienia
local lastAsked, lastN = {}, 0           -- pytani poprzednio (zwykle ci sami aktorzy co klatkę)
local function dropActive(...)
    activeTokens = nil
    activeAsks = -1000000                              -- do końca tej ważności każde pytanie osobno
    return host(...)
end
function api.invalidate()
    infoCache = {}
    actorFlags = nil
    activeTokens = nil
    activeAsks = 0
    if askedN > 0 then lastAsked, lastN, askedIds, askedN = askedIds, askedN, {}, 0 end
    refreshLists()
end
local function invalidateObject(id) infoCache[id] = nil end

-- Stan aktorów sceny, o który wbudowane skrypty pytają co klatkę dla każdego aktora (music/actor.lua: zasięg, koniec
-- śmierci, postawa, ucieczka): jedno pytanie do gospodarza na klatkę zamiast czterech na aktora. Ważność jak infoCache.
-- Bity: 1 – w zasięgu przetwarzania, 2 – śmierć zakończona, 4 – ucieka; postawa × 8; 32 – postawa niepodana. Brak wpisu (gracz, aktor spoza
-- sceny) → zwykłe pytanie.
local function flagsOf(id)
    if id == 'player' then return nil end              -- skrypty gracza pytają tylko o niego (nie licz całej listy)
    if actorFlags == nil then actorFlags = host('actors.flags') or {} end
    return actorFlags[id]
end

local typePackages = {} -- nazwa typu → tabela z openmw.types (ten sam obiekt dla wszystkich kontekstów)
local cellCache = setmetatable({}, { __mode = 'v' })
local makeCell -- (id, kind)
local PathGridMT -- (cellbindings.cpp ESM3_PathGrid)
local Inventory = {} -- metatablica
local function makeInventory(o) return setmetatable({ obj = o }, Inventory) end

local objGetters = {}
local objMethods = {}
local globalOnly = {}

-- ESM::RefNum::toString (GameObject.id): referencja z pliku treści – "0x" + szesnastkowo (indeks pliku na liście
-- treści << 24 | numer referencji); inne obiekty (utworzone w grze, gracz) – identyfikator portu
local contentIndex = nil
-- FormId::toString: obiekty z plików 0x<plik><numer>, utworzone w grze @0x<numer> (contentFile −1). Gracz – pierwszy
-- numer (WorldModel); obiekty portu dostają numery wyznaczone z sid (te same po wczytaniu zapisu).
local function generatedId(sid)
    if sid == 'player' then return '@0x1' end
    local kind, n = string.match(sid, '^(%a+)#(%d+)$')
    if kind == 'dyn' then return string.format('@0x%x', tonumber(n) * 4 + 2) end
    if kind == 'lua' then return string.format('@0x%x', tonumber(n) * 4 + 3) end
    local h1, h2 = 5381, 52711                       -- stos w ekwipunku: skrót sid
    for i = 1, #sid do
        local b = string.byte(sid, i)
        h1 = (h1 * 33 + b) % 4294967296
        h2 = (h2 * 31 + b) % 1048576
    end
    return string.format('@0x%x', (h2 + 1) * 4294967296 + h1)
end
local luaIds = {}                                    -- sid → id (stałe dla obiektu; skrypty czytają je co klatkę)
local makeLuaId
local function luaObjectId(sid)
    local id = luaIds[sid]
    if id == nil then
        id = makeLuaId(sid)
        luaIds[sid] = id
    end
    return id
end
makeLuaId = function(sid)
    if string.sub(sid, 1, 4) == 'lev|' then sid = string.sub(sid, 5)      -- lista stworzeń: referencja z pliku
    else
        -- stworzenie wylosowane z listy to osobny obiekt utworzony w grze (CreatureLevList::insertObjectRendering)
        local i = staticById[sid] or rawInfo(sid)
        if i and i.contentFile == nil then return generatedId(sid) end
    end
    local file, n = string.match(sid, '^(.+)#(%d+)$')
    if file == nil or file == 'dyn' or file == 'lua' then return generatedId(sid) end
    if contentIndex == nil then
        contentIndex = {}
        for i, f in ipairs(host('content.list') or {}) do contentIndex[string.lower(f)] = i - 1 end
    end
    local ci = contentIndex[string.lower(file)]
    if ci == nil then return sid end
    return string.format('0x%x', ci * 16777216 + tonumber(n))
end
api.luaObjectId = luaObjectId
objGetters.id = function(o) return luaObjectId(objectId(o)) end
objGetters.contentFile = function(o) return sinfo(o).contentFile end
objGetters.recordId = function(o) return sinfo(o).recordId end
objGetters.globalVariable = function(o) return info(o).globalVariable end
objGetters.enabled = function(o) return info(o).enabled end
objGetters.count = function(o) return info(o).count end
objGetters.scale = function(o) return info(o).scale end
objGetters.position = function(o) return vec3(info(o).position) end
objGetters.startingPosition = function(o) return vec3(info(o).startingPosition) end
objGetters.rotation = function(o)
    local i = info(o)
    return rotationOf(i.rotation, i.actor)
end
objGetters.startingRotation = function(o)
    local i = info(o)
    return rotationOf(i.startingRotation, i.actor)
end
objGetters.cell = function(o)
    local c = info(o).cell
    return c and makeCell(c, objectKind(o)) or nil
end
objGetters.startingCell = function(o)
    local i = info(o)
    if i.cell == nil then return nil end
    return makeCell(i.startingCell or i.cell, objectKind(o))
end
objGetters.parentContainer = function(o)
    local p = info(o).parent
    return p and wrap(p, objectKind(o)) or nil
end
objGetters.type = function(o) return typePackages[sinfo(o).type] end
-- objectbindings.cpp addOwnerbindings: własność referencji (CellRef::getOwner/getFaction/getFactionRank)
local OWNER_FIELDS = { recordId = 'owner', factionId = 'faction', factionRank = 'faction_rank' }
local OWNER_ERR = { recordId = 'an owner', factionId = 'an owner faction', factionRank = 'an owner faction rank' }
local ownerMeta = {
    __index = function(self, k)
        local f = OWNER_FIELDS[k]
        if not f then return nil end
        return host('obj.owner', objectId(rawget(self, 1)), f)
    end,
    __newindex = function(self, k, v)
        local f = OWNER_FIELDS[k]
        if not f then error("sol: cannot set (new_index) into this object: no defined new_index operation on usertype", 0) end
        local o = rawget(self, 1)
        if not (objectKind(o) == K_GLOBAL or objectKind(o) == K_SELF) then
            error('Local scripts can set ' .. OWNER_ERR[k] .. ' only on self', 0)
        end
        if k ~= 'factionRank' and v ~= nil and type(v) ~= 'string' then argError('owner.' .. k, 2, 'string', type(v)) end
        if k == 'factionRank' then v = math.max(0, (tonumber(v) or 0) - 1) end
        host('obj.setOwner', objectId(o), f, v)
    end,
    __tostring = function(self) return 'Owner[' .. tostring(rawget(self, 1)) .. ']' end,
    __metatable = false,
}
objGetters.owner = function(o) return setmetatable({ o }, ownerMeta) end

objGetters.saveState = function(o) return host('obj.saveState', objectId(o)) == true end
objMethods.setSaveState = function(o, save) host('obj.setSaveState', objectId(o), save and true or false) end
globalOnly.setSaveState = true
-- sol: metadane usertype (scripts/omw/combat/common.lua sprawdza rec.__type.name)
objGetters.__type = function(o)
    local k = objectKind(o)
    return { name = k == K_GLOBAL and 'MWLua::GObject' or k == K_SELF and 'MWLua::SelfObject' or 'MWLua::LObject' }
end

objMethods.isValid = function(o) return host('obj.exists', objectId(o)) end
-- objectbindings.cpp getBoundingBox: RenderingManager::getCullSafeBoundingBox – AABB świata węzła obiektu
objMethods.getBoundingBox = function(o)
    local b = host('obj.boundingBox', objectId(o))
    if b == nil then return util.box(util.vector3(0, 0, 0), util.vector3(0, 0, 0)) end
    return util.box(util.vector3(b[1], b[2], b[3]), util.vector3(b[4], b[5], b[6]))
end

objMethods.sendEvent = function(o, eventName, eventData)
    if type(eventName) ~= 'string' then argError('sendEvent', 2, 'string', type(eventName)) end
    native.sendLocalEvent(objectId(o), eventName, eventData, objectKind(o) ~= K_GLOBAL)
end

objMethods.activateBy = function(o, actor)
    if not isObject(actor) then argError('activateBy', 2, 'GameObject', type(actor)) end
    local t = info(actor).type
    if t ~= 'NPC' and t ~= 'Creature' and t ~= 'Player' then
        error('The argument of `activateBy` must be an actor who activates the object. Got: ' .. tostring(actor), 2)
    end
    host('obj.activateBy', objectId(o), objectId(actor))
end

-- objectbindings.cpp: removeFn – liczba zmniejszana od razu, skutki (usunięcie z pojemnika/świata) w akcji
local function removeFn(o, countToRemove)
    local i = info(o)
    local current = math.abs(i.count)
    if countToRemove <= 0 or countToRemove > current then
        error('Can\'t remove ' .. tostring(countToRemove) .. ' of ' .. tostring(current) .. ' items', 0)
    end
    host('obj.setCount', objectId(o), i.count - countToRemove)
    invalidateObject(objectId(o))
    if i.parent == nil and current > countToRemove then
        return nil
    end
    local id = objectId(o)
    return function()
        -- przywrócenie liczby i właściwe usunięcie (ContainerStore::remove / World::disable + deleteObject)
        host('obj.removeApply', id, countToRemove)
    end
end

globalOnly.enabled = true
local function setEnabled(o, enable)
    if enable and host('obj.isDeleted', objectId(o)) then
        error('Object is removed', 3)
    end
    local id = objectId(o)
    native.addAction(function()
        if host('obj.isDeleted', id) then return end
        local i = host('obj.info', id)
        if i == nil then return end
        if i.parent == nil then
            host('obj.setEnabled', id, enable)
        else
            if enable then
                host('obj.setEnabled', id, true)
            else
                error('Objects in containers can\'t be disabled', 0)
            end
        end
    end, 'SetEnabledAction')
end

globalOnly.setScale = true
objMethods.setScale = function(o, scale)
    if type(scale) ~= 'number' then argError('setScale', 2, 'number', type(scale)) end
    local id = objectId(o)
    native.addAction(function() host('obj.setScale', id, scale) end, 'SetScaleAction')
end

globalOnly.addScript = true
objMethods.addScript = function(o, path, initData)
    local sid = native.findScriptId(path)
    if sid == nil then error('Unknown script: ' .. tostring(path), 0) end
    if not native.isCustomScript(sid) then
        error('Script without CUSTOM tag can not be added dynamically: ' .. tostring(path), 0)
    end
    if info(o).type == 'Static' then
        error('Attaching scripts to Static is not allowed: ' .. tostring(path), 0)
    end
    native.addCustomScript(objectId(o), sid, initData ~= nil and native.serializeLocal(initData) or '')
end

globalOnly.hasScript = true
objMethods.hasScript = function(o, path)
    local sid = native.findScriptId(path)
    if sid == nil then return false end
    return native.hasScript(objectId(o), sid)
end

globalOnly.removeScript = true
objMethods.removeScript = function(o, path)
    local sid = native.findScriptId(path)
    if sid == nil then error('Unknown script: ' .. tostring(path), 0) end
    if not native.hasScript(objectId(o), sid) then
        error('There is no script ' .. tostring(path) .. ' on ' .. tostring(o), 0)
    end
    if native.isAutoStartedScript(objectId(o), sid) then
        error('Autostarted script can not be removed: ' .. tostring(path), 0)
    end
    native.removeScript(objectId(o), sid)
end

globalOnly.remove = true
objMethods.remove = function(o, count)
    if count ~= nil and type(count) ~= 'number' then argError('remove', 2, 'number', type(count)) end
    local delayed = removeFn(o, count or info(o).count)
    if delayed then native.addAction(delayed, 'RemoveAction') end
end

globalOnly.split = true
objMethods.split = function(o, count)
    if type(count) ~= 'number' then argError('split', 2, 'number', type(count)) end
    local newId = host('obj.split', objectId(o), count) -- nowa instancja wyłączona, poza komórkami
    local delayed = removeFn(o, count)
    if delayed then native.addAction(delayed, 'SplitAction') end
    return wrap(newId, K_GLOBAL)
end

globalOnly.moveInto = true
objMethods.moveInto = function(o, dest)
    local destId
    if isGlobalObject(dest) then
        destId = objectId(dest)
    elseif getmetatable(dest) == Inventory and isGlobalObject(rawget(dest, 'obj')) then
        destId = objectId(rawget(dest, 'obj'))
    else
        error('bad argument #2 to \'moveInto\' (GObject or Inventory expected)', 2)
    end
    if not host('obj.hasContainerStore', destId) then
        error('Object ' .. destId .. ' has no container store', 2) -- getContainerStore rzuca wyjątek
    end
    local count = info(o).count
    removeFn(o, count)
    local id = objectId(o)
    -- moveIntoApply: dodanie i usunięcie starego obiektu razem (obiekt zachowuje tożsamość w nowym stosie, więc
    -- osobne usunięcie po identyfikatorze skasowałoby przeniesiony przedmiot)
    native.addAction(function() host('obj.moveIntoApply', id, destId, count) end, 'MoveIntoAction')
end

globalOnly.teleport = true
objMethods.teleport = function(o, cellOrName, pos, options)
    local cellId
    if type(cellOrName) == 'string' then
        cellId = host('cell.find', cellOrName, pos and { pos.x, pos.y, pos.z } or nil)
    elseif type(cellOrName) == 'table' and rawget(cellOrName, '__cellId') then
        cellId = rawget(cellOrName, '__cellId')
    else
        error('Invalid cell argument', 2)
    end
    if cellId == nil then error("Can't find cell with name " .. tostring(cellOrName), 0) end
    local i = info(o)
    if i.count == 0 then
        error('Object is either removed or already in the process of teleporting', 0)
    end
    local rot = nil
    local onGround = false
    if type(options) == 'userdata' then
        rot = toEuler(options, i.actor)
    elseif options ~= nil then
        if type(options) ~= 'table' then error('bad argument #4 to \'teleport\' (table expected)', 2) end
        if options.rotation ~= nil then rot = toEuler(options.rotation, i.actor) end
        if options.onGround ~= nil then onGround = options.onGround end
    end
    local id = objectId(o)
    local p = { pos.x, pos.y, pos.z }
    if i.parent ~= nil then
        local delayed = removeFn(o, i.count)
        native.addAction(function()
            host('obj.teleportFromContainer', id, cellId, p, rot, onGround, i.count)
            delayed()
        end, 'TeleportFromContainerAction')
    elseif id == native.playerId() then
        native.addAction(function() host('obj.teleport', id, cellId, p, rot, onGround) end, 'TeleportPlayerAction')
    else
        host('obj.setCount', id, 0)
        invalidateObject(id)
        local count = i.count
        native.addAction(function()
            host('obj.setCount', id, count)
            host('obj.teleport', id, cellId, p, rot, onGround)
        end, 'TeleportAction')
    end
end

local objMeta = {}
local objToString
objMeta.__index = function(o, key)
    local m = objMethods[key]
    if m ~= nil then
        if globalOnly[key] and objectKind(o) ~= K_GLOBAL then return nil end
        return m
    end
    local g = objGetters[key]
    if g ~= nil then return g(o) end
    if objectKind(o) == K_SELF then
        local s = api._selfFields[key]
        if s ~= nil then return s(o) end
    end
    return nil
end
objMeta.__newindex = function(o, key, value)
    if key == 'enabled' and objectKind(o) == K_GLOBAL then
        if type(value) ~= 'boolean' then argError('enabled', 3, 'boolean', type(value)) end
        return setEnabled(o, value)
    end
    if objectKind(o) == K_SELF and api._selfSetters[key] then
        return api._selfSetters[key](o, value)
    end
    if objGetters[key] ~= nil then error('sol: cannot write to a readonly property', 0) end
    error('sol: cannot set (new_index) into this object: no defined new_index operation on usertype', 0)
end
objMeta.__tostring = function(o)
    if objectKind(o) == K_SELF then return 'openmw.self[' .. objToString(o) .. ']' end -- SelfObject::toString
    return objToString(o)
end
objToString = function(o)
    local i = host('obj.info', objectId(o))
    if i == nil then return 'object' .. luaObjectId(objectId(o)) .. ' (not found)' end
    return (i.deleted and 'deleted object' or 'object') .. luaObjectId(objectId(o)) .. ' (' .. (i.type == 'Player' and 'NPC' or i.type) .. ', "' .. i.recordId .. '")'
end
native.setObjectMeta(objMeta)

-- ObjectList: indeks 1..n, # , pairs/ipairs (ipairsForArray)
local listMeta = {}
-- listy sceny (liveList niżej): obiekty zapamiętane do następnej zmiany listy – skrypt przeglądający co klatkę
-- world.activeActors nie tworzy za każdym razem setek nowych obiektów
local liveObjs = setmetatable({}, { __mode = 'k' })
local function listIter(l, i)
    i = i + 1
    local c = liveObjs[l]
    if c ~= nil then
        local o = c[i]
        if o == nil then
            local id = native.listId(l, i)
            if id == nil then return nil end
            o = wrap(id, native.listKind(l))
            c[i] = o
        end
        return i, o
    end
    local id = native.listId(l, i)
    if id ~= nil then return i, wrap(id, native.listKind(l)) end
end
listMeta.__index = function(l, key)
    if type(key) == 'number' then
        local id = native.listId(l, key)
        return id and wrap(id, native.listKind(l)) or nil
    end
    return nil
end
listMeta.__next = listIter -- pairs/ipairs: (listIter, lista, 0)
native.setListMeta(listMeta)

local function objList(ids, kind)
    return native.newList(ids or {}, kind == K_SELF and K_LOCAL or kind)
end

-- Listy obiektów sceny (world.activeActors, nearby.actors/items/…): jeden obiekt listy, którego zawartość odświeża się
-- na początku klatki (ObjectLists::ObjectGroup::updateList) – skrypt może zapamiętać go raz przy wczytaniu
-- (np. Tamriel Data: local activeActors = world.activeActors).
local liveLists, liveVersion = {}, nil
local function liveList(key, kind, op, arg)
    local e = liveLists[key]
    if e == nil then
        if liveVersion == nil then liveVersion = host('lists.version') end
        e = { list = objList(host(op, arg), kind), op = op, arg = arg }
        liveLists[key] = e
        liveObjs[e.list] = {}
    end
    return e.list
end
refreshLists = function()
    if next(liveLists) == nil then return end
    local v = host('lists.version')
    if v == liveVersion then return end
    liveVersion = v
    for _, e in pairs(liveLists) do
        native.fillList(e.list, host(e.op, e.arg) or {})
        liveObjs[e.list] = {}
    end
end

-- Inventory<ObjectT>
Inventory.__index = function(inv, key)
    return Inventory[key]
end
Inventory.__tostring = function(inv) return 'Inventory[' .. tostring(rawget(inv, 'obj')) .. ']' end
Inventory.__newindex = function() error('Inventory is read-only', 2) end
local function invOwner(inv)
    if getmetatable(inv) ~= Inventory then error('Inventory expected', 3) end
    local o = rawget(inv, 'obj')
    if not host('obj.hasContainerStore', objectId(o)) then
        error('Object ' .. objectId(o) .. ' has no container store', 3)
    end
    return o
end
local INV_TYPE_MASK = {
    Potion = true, Armor = true, Book = true, Clothing = true, Ingredient = true, Light = true,
    Miscellaneous = true, Weapon = true, Apparatus = true, Lockpick = true, Probe = true, Repair = true,
}
function Inventory.getAll(inv, typ)
    local o = invOwner(inv)
    local tname = nil
    -- sol::optional<sol::table>: wartość innego typu niż tabela = brak argumentu
    if type(typ) == 'table' or type(typ) == 'userdata' then
        for name, t in pairs(typePackages) do
            if t == typ then tname = name end
        end
        if tname == nil or not INV_TYPE_MASK[tname] then
            error('Incorrect type argument in inventory:getAll: ' .. tostring(typ), 0)
        end
    end
    return objList(host('inv.items', objectId(o), tname), objectKind(o))
end
function Inventory.countOf(inv, recordId)
    local o = invOwner(inv)
    return host('inv.countOf', objectId(o), string.lower(recordId))
end
function Inventory.isResolved(inv)
    local o = invOwner(inv)
    return host('inv.isResolved', objectId(o))
end
function Inventory.resolve(inv)
    local o = invOwner(inv)
    if objectKind(o) ~= K_GLOBAL then error('attempt to call a nil value (method \'resolve\')', 2) end
    host('inv.resolve', objectId(o))
end
function Inventory.find(inv, recordId)
    local o = invOwner(inv)
    local id = host('inv.find', objectId(o), string.lower(recordId))
    return id and wrap(id, objectKind(o)) or nil
end
function Inventory.findAll(inv, recordId)
    local o = invOwner(inv)
    return objList(host('inv.findAll', objectId(o), string.lower(recordId)), objectKind(o))
end

-- --------------------------------------------------------------------------------------------------------------
-- Komórki (cellbindings.cpp)
-- --------------------------------------------------------------------------------------------------------------
local Cell = {}
PathGridMT = {
    __index = {
        -- getPoints: punkty (autoGenerated = mAutogenerated == 0 jak w OpenMW, relativePosition względem początku
        -- komórki) i połączenia z każdej krawędzi w obie strony
        getPoints = function(g)
            local pg = rawget(g, '_pg')
            local points = {}
            for i, p in ipairs(pg.points) do
                points[i] = { autoGenerated = (pg.auto and pg.auto[i] or 0) == 0,
                    relativePosition = util.vector3(p[1], p[2], p[3]), connections = {} }
            end
            for _, e in ipairs(pg.edges) do
                local p1, p2 = points[e[1] + 1], points[e[2] + 1]
                if p1 and p2 then
                    p1.connections[#p1.connections + 1] = p2
                    p2.connections[#p2.connections + 1] = p1
                end
            end
            return points
        end,
    },
    __tostring = function(g) return 'ESM3_PathGrid["' .. tostring(rawget(g, '_cell')) .. '"]' end,
}
local cellGetters = {
    name = function(c) return c.__info.name end,
    id = function(c) return c.__info.id end,
    region = function(c) return c.__info.region end,
    worldSpaceId = function(c) return c.__info.worldSpaceId end,
    isExterior = function(c) return c.__info.isExterior end,
    isQuasiExterior = function(c) return c.__info.isQuasiExterior end,
    gridX = function(c) return c.__info.gridX end,
    gridY = function(c) return c.__info.gridY end,
    hasWater = function(c) return c.__info.hasWater end,
    -- cellbindings.cpp: nil bez wody; komórki zewnętrzne ESM3 – woda na −1 (MWWorld::Cell)
    waterLevel = function(c)
        if not c.__info.hasWater then return nil end
        if c.__info.isExterior then return -1 end
        return c.__info.waterLevel
    end,
    hasBeenLoaded = function(c) return host('cell.hasBeenLoaded', rawget(c, '__cellId')) == true end,
    hasSky = function(c) return c.__info.hasSky end,
    -- translateCellName: port nie wczytuje plików .cel (lokalizacje nazw komórek) – nazwa z rekordu
    displayName = function(c) return c.__info.name end,
    -- ESM3_PathGrid (cellbindings.cpp): nil, gdy komórka nie ma siatki albo siatka jest pusta
    pathGrid = function(c)
        local pg = host('cell.pathgrid', rawget(c, '__cellId'))
        if pg == nil then return nil end
        return setmetatable({ _pg = pg, _cell = c.__info.id }, PathGridMT)
    end,
}
Cell.__index = function(c, key)
    local g = cellGetters[key]
    if g then return g(c) end
    return Cell[key]
end
-- cellbindings.cpp: exterior(x, y, <worldspace toDebugString>) / interior(<nazwa>)
Cell.__tostring = function(c)
    local i = c.__info
    if i.isExterior then return string.format('exterior(%d, %d, "%s")', i.gridX or 0, i.gridY or 0, i.worldSpaceId or 'sys::default') end
    return 'interior(' .. tostring(i.name) .. ')'
end
Cell.__eq = function(a, b) return rawget(a, '__cellId') == rawget(b, '__cellId') end
function Cell.isInSameSpace(c, obj)
    local oc = host('obj.info', objectId(obj))
    if oc == nil or oc.cell == nil then return false end
    local other = host('cell.info', oc.cell)
    return other ~= nil and other.worldSpaceId == c.__info.worldSpaceId
end
function Cell.hasTag(c, tag)
    if tag == 'NoSleep' then return c.__info.noSleep == true end
    if tag == 'QuasiExterior' then return c.__info.isQuasiExterior == true end
    return false
end
function Cell.getAll(c, typ)
    local tname = nil
    -- sol::optional<sol::table>: wartość innego typu niż tabela = brak argumentu
    if type(typ) == 'table' or type(typ) == 'userdata' then
        for name, t in pairs(typePackages) do
            if t == typ then tname = name end
        end
        if tname == nil then error('Incorrect type argument in cell:getAll: ' .. tostring(typ), 0) end
    end
    return objList(host('cell.objects', rawget(c, '__cellId'), tname), rawget(c, '__kind'))
end
-- komórka (GCell / LCell) → identyfikator; nil dla innych wartości (moduły: core.weather)
moduleCtx.cellIdOf = function(c)
    if type(c) == 'table' and getmetatable(c) == Cell then return rawget(c, '__cellId') end
    return nil
end
makeCell = function(id, kind)
    local key = id .. '\0' .. tostring(kind)
    local c = cellCache[key]
    if c then return c end
    local i = host('cell.info', id)
    if i == nil then return nil end
    c = setmetatable({ __cellId = id, __kind = kind == K_SELF and K_LOCAL or kind, __info = i }, Cell)
    cellCache[key] = c
    return c
end

-- --------------------------------------------------------------------------------------------------------------
-- Rekordy (types/*.cpp: record(), records) – pola jak w OpenMW, wartości z rekordów portu
-- --------------------------------------------------------------------------------------------------------------
local recordCache = {} -- typ → id → tabela (rekordy nie zmieniają się w trakcie gry; nowe przez createRecord)
local recordView -- (tname, dane gospodarza) → rekord tylko do odczytu
local recordStoreVersion = 0 -- zwiększane przez world.createRecord (NPC, Creature)
local worldCells -- world.cells (CellsStore)
local function makeRecord(tname, rid)
    local byType = recordCache[tname]
    if byType == nil then
        byType = {}
        recordCache[tname] = byType
    end
    local r = byType[rid]
    if r ~= nil then return r end
    local d = host('record.get', tname, rid)
    if d == nil then return nil end
    r = recordView(tname, d)
    byType[rid] = r
    return r
end
-- widok rekordu z danych gospodarza (_record_lua_raw): pola, travelDestinations, servicesOffered, tostring
recordView = function(tname, d)
    local r
    if type(d.id) == 'string' then d.id = recordsM.displayId(d.id) end
    if d.servicesOffered ~= nil then d.servicesOffered = readOnly(d.servicesOffered) end
    if d._travel ~= nil then
        -- addActorServicesBindings: travelDestinations {cellId, position, rotation} (makeOsgQuat(rot))
        local list = {}
        for i, t in ipairs(d._travel) do
            local p, rt = t.pos or {}, t.rot or {}
            local cellId = t.cell
            if cellId == nil or cellId == '' then
                cellId = string.format('Esm3ExteriorCell:%d:%d', math.floor((p[1] or 0) / 8192), math.floor((p[2] or 0) / 8192))
            else
                cellId = string.lower(cellId)
            end
            list[i] = readOnly({ cellId = cellId, position = util.vector3(p[1] or 0, p[2] or 0, p[3] or 0),
                rotation = util.transform.rotateX(rt[1] or 0) * util.transform.rotateY(rt[2] or 0)
                    * util.transform.rotateZ(rt[3] or 0) })
        end
        d._travel = nil
        d.travelDestinations = list
    end
    local tostr = nil
    if tname == 'NPC' or tname == 'Creature' then
        -- RefId::toDebugString: pusty – Empty{}, generowany – Generated:0x…, tekstowy – w cudzysłowie
        local sid = recordsM.displayId(tostring(d._shownId or d.id or ''))
        if sid == '' then sid = 'Empty{}' elseif string.sub(sid, 1, 10) ~= 'Generated:' then sid = '"' .. sid .. '"' end
        tostr = 'ESM3_' .. tname .. '[' .. sid .. ']'
    end
    d._shownId = nil
    r = readOnly(d)
    if tostr ~= nil then r = setmetatable({}, { __index = r, __newindex = function() error('Record is read-only', 2) end,
        __tostring = function() return tostr end }) end
    return r
end

local function recordStore(tname)
    -- usertype magazynu (recordstore.hpp: tablica tylko do odczytu – #, [i], [id], ipairs/pairs)
    local ids, ver = nil, -1
    local function load()
        -- world.createRecord dopisuje rekordy do części dynamicznej magazynu – lista od nowa po zmianie
        if ids == nil or ver ~= recordStoreVersion then
            ids = host('record.ids', tname) or {}
            ver = recordStoreVersion
        end
        return ids
    end
    local proxy
    proxy = native.newProxy({
        len = function() return #load() end,
        index = function(k)
            if type(k) == 'number' then
                local id = load()[k]
                return id and makeRecord(tname, id) or nil
            elseif type(k) == 'string' then
                return makeRecord(tname, string.lower(k))
            end
        end,
        pairs = function()
            local l = load()
            return function(_, i)
                i = i + 1
                if l[i] ~= nil then return i, makeRecord(tname, l[i]) end
            end, proxy, 0
        end,
        tostring = function() return '{' .. #load() .. ' ' .. tname .. ' records}' end,
    })
    return proxy
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.types (types.cpp, actor.cpp, npc.cpp, creature.cpp, item.cpp, container.cpp …)
-- --------------------------------------------------------------------------------------------------------------
local EQUIPMENT_SLOT = {
    Helmet = 0, Cuirass = 1, Greaves = 2, LeftPauldron = 3, RightPauldron = 4, LeftGauntlet = 5, RightGauntlet = 6,
    Boots = 7, Shirt = 8, Pants = 9, Skirt = 10, Robe = 11, LeftRing = 12, RightRing = 13, Amulet = 14, Belt = 15,
    CarriedRight = 16, CarriedLeft = 17, Ammunition = 18,
}
local SLOTS = 19
local STANCE = { Nothing = 0, Weapon = 1, Spell = 2 }

local TYPE_BASE = {
    NPC = 'Actor', Creature = 'Actor', Player = 'NPC',
    Armor = 'Item', Book = 'Item', Clothing = 'Item', Ingredient = 'Item', Light = 'Item', Miscellaneous = 'Item',
    Potion = 'Item', Weapon = 'Item', Apparatus = 'Item', Lockpick = 'Item', Probe = 'Item', Repair = 'Item',
    Container = 'Lockable', Door = 'Lockable',
}
local TYPE_ANCESTORS = {} -- typ obiektu → zbiór typów, których jest instancją
local function ancestorsOf(t)
    local a = TYPE_ANCESTORS[t]
    if a then return a end
    a = {}
    local cur = t
    while cur do
        a[cur] = true
        cur = TYPE_BASE[cur]
    end
    TYPE_ANCESTORS[t] = a
    return a
end

local function objectIsInstanceFn(tname)
    return function(o)
        if not isObject(o) then argError('objectIsInstance', 1, 'GameObject', type(o)) end
        local s = staticById[objectId(o)] or rawInfo(objectId(o)) and staticById[objectId(o)]
        return s ~= nil and ancestorsOf(s.type)[tname] == true
    end
end

-- wyjątki OpenMW dla obiektu niewłaściwego typu: types/actor.cpp i npc.cpp, magicbindings.cpp, MWWorld::Class
local TYPE_ERRORS = {
    Actor = { 'class does not have creature stats', getStance = 'Actor expected', setStance = 'Actor expected',
        isInActorsProcessingRange = 'Actor expected', activeEffects = 'Actor expected', spells = 'Actor expected',
        activeSpells = 'Actor expected', getSelectedSpell = 'Actor expected', setSelectedSpell = 'Actor expected',
        clearSelectedCastable = 'Actor expected', getEncumbrance = 'encumbrance not supported by class',
        getCapacity = 'capacity not supported by this class' },
    NPC = { 'class does not have NPC stats', isWerewolf = 'NPC or Player expected', setWerewolf = 'NPC or Player expected',
        getDisposition = 'The argument must be a NPC!', getBaseDisposition = 'The argument must be a NPC!',
        setBaseDisposition = 'The argument must be a NPC!', modifyBaseDisposition = 'The argument must be a NPC!',
        _runStandardCommitCrime = 'The argument must be a NPC!' },
    Player = 'The argument must be a player!',
}
local function checkType(tname, o, fn)
    if not isObject(o) then argError(fn, 1, 'GameObject', type(o)) end
    local i = sinfo(o)
    if not ancestorsOf(i.type)[tname] then
        local m = TYPE_ERRORS[tname]
        if type(m) == 'table' then m = m[fn] or m[1] end
        if m == nil then m = "Requires type '" .. tname .. "', but applied to " .. tostring(o) end  -- types.cpp verifyType
        error(m, 0)
    end
    return i
end
-- aktor – identyfikator po sprawdzeniu typu; dla openmw.self (jeden obiekt na aktora) sprawdzane raz
local actorSelf = setmetatable({}, { __mode = 'k' })
local function actorId(o, fn)
    local id = o ~= nil and actorSelf[o] or nil
    if id == nil then
        checkType('Actor', o, fn)
        id = objectId(o)
        if objectKind(o) == K_SELF then actorSelf[o] = id end
    end
    return id
end
-- Ptr::get<T> (livecellref.cpp): rekord innego typu niż obiektu
local REC_CODE = { NPC = 'NPC_', Creature = 'CREA', Armor = 'ARMO', Book = 'BOOK', Clothing = 'CLOT', Ingredient = 'INGR',
    Light = 'LIGH', Miscellaneous = 'MISC', Potion = 'ALCH', Weapon = 'WEAP', Apparatus = 'APPA', Lockpick = 'LOCK',
    Probe = 'PROB', Repair = 'REPA', Container = 'CONT', Door = 'DOOR', Activator = 'ACTI', Static = 'STAT',
    LevelledCreature = 'LEVC', BodyPart = 'BODY' }
local function checkRecordType(tname, o)
    local i = sinfo(o)
    if not ancestorsOf(i.type)[tname] then
        local from = i.type == 'Player' and 'NPC' or i.type == 'LevelledCreature' and 'CreatureLevList' or i.type
        error('Bad LiveCellRef cast to ' .. (REC_CODE[tname] or tname) .. ' from ' .. from, 0)
    end
    return i
end
local function isKindOf(tname, o, fn)
    if not isObject(o) then argError(fn, 1, 'GameObject', type(o)) end
    return ancestorsOf(sinfo(o).type)[tname] == true
end

-- typy z createRecordDraft/world.createRecord (worldbindings.cpp) obsługiwane przez records.lua
local CREATABLE = { Activator = true, Book = true, Door = true, Light = true, Miscellaneous = true, Potion = true,
    Probe = true, Static = true, Spell = true, Enchantment = true, Weapon = true, Armor = true, Clothing = true,
    Container = true, Ingredient = true }
-- types/npc.cpp tableToNPC, types/creature.cpp tableToCreature: pola tabeli szkicu (rodzaj konwersji sol)
local ACTOR_DRAFT_FIELDS = {
    NPC = { name = 's', model = 'path', mwscript = 's', race = 's', class = 's', head = 's', hair = 's',
        primaryFaction = 's', isMale = 'b', isEssential = 'b', isAutocalc = 'b', isRespawning = 'b',
        baseDisposition = 'i', baseGold = 'i', bloodType = 'i', primaryFactionRank = 'i', servicesOffered = 't' },
    Creature = { name = 's', model = 'path', mwscript = 's', baseCreature = 's', soulValue = 'i', type = 'i',
        baseGold = 'i', combatSkill = 'i', magicSkill = 'i', stealthSkill = 'i', attack = 'list', canFly = 'b',
        canSwim = 'b', canUseWeapons = 'b', canWalk = 'b', isBiped = 'b', isEssential = 'b', isRespawning = 'b',
        bloodType = 'i', servicesOffered = 't' },
}
local actorDrafts = setmetatable({}, { __mode = 'k' }) -- szkic → {tname, raw}
local function actorDraft(tname, tbl)
    if type(tbl) ~= 'table' then argError('createRecordDraft', 1, 'table', type(tbl)) end
    local tplId, tplRaw = nil, nil
    if tbl.template ~= nil then
        local d = actorDrafts[tbl.template]
        if d ~= nil and d.tname == tname then
            tplRaw = d.raw
        else
            -- LuaUtil::cast<ESM::NPC|Creature>: rekord tego typu
            local ok, rid = pcall(function() return tbl.template.id end)
            local ok2, shown = pcall(tostring, tbl.template)
            if not ok or type(rid) ~= 'string' or not ok2 or string.sub(shown, 1, #tname + 6) ~= 'ESM3_' .. tname .. '[' then
                error('Value is not a valid ESM3_' .. tname .. ' record', 2)
            end
            tplId = rid
        end
    end
    local f = {}
    for k, kind in pairs(ACTOR_DRAFT_FIELDS[tname]) do
        local v = tbl[k]
        if v ~= nil then
            if kind == 'path' then v = recordsM.strictPath('meshes', v)
            elseif kind == 's' then
                if type(v) ~= 'string' then argError('createRecordDraft', 1, k .. ' (string)', type(v)) end
            elseif kind == 'b' then v = v and true or false
            elseif kind == 'i' then
                if type(v) ~= 'number' then argError('createRecordDraft', 1, k .. ' (number)', type(v)) end
                v = recordsM.toInt(v)
            elseif kind == 'list' then
                local l = {}
                for i = 1, 6 do l[i] = v[i] ~= nil and recordsM.toInt(v[i]) or nil end
                for i = 1, 6 do if l[i] == nil then l[i] = false end end
                v = l
            elseif kind == 't' then
                local c = {}
                for sk, sv in pairs(v) do c[sk] = sv and true or false end
                v = c
            end
            f[k] = v
        end
    end
    local res = host('actor.draft', tname, tplId, tplRaw, f)
    if res.error ~= nil then error(res.error, 0) end
    local rec = recordView(tname, res.view)
    actorDrafts[rec] = { tname = tname, raw = res.raw }
    return rec
end
local function addRecordAccess(t, tname)
    if recordsM.TYPES[tname] ~= nil and recordsM.TYPES[tname].object ~= nil then
        -- typy z pełnym układem pól (records.lua): Activator, Book, Door, Ingredient, Light, Miscellaneous, Potion,
        -- Probe, Static
        local records, byId = luaRecordStore(tname, lowerKey, sameKey)
        t.record = function(objOrId)
            if isObject(objOrId) then
                local i = checkRecordType(tname, objOrId)
                return byId(i.recordId)
            end
            if type(objOrId) ~= 'string' then argError('record', 1, 'GameObject or string', type(objOrId)) end
            return byId(objOrId)
        end
        t.records = records
        if CREATABLE[tname] then
            t.createRecordDraft = function(tbl) return recordsM.draft(tname, tbl, contentM.mutableRaw) end
        end
        return
    end
    t.record = function(objOrId)
        if isObject(objOrId) then
            local i = checkRecordType(tname, objOrId)
            return makeRecord(i.type == 'Player' and 'NPC' or tname, i.recordId)
        end
        if type(objOrId) ~= 'string' then argError('record', 1, 'GameObject or string', type(objOrId)) end
        return makeRecord(tname, string.lower(objOrId))
    end
    t.records = recordStore(tname)
    if ACTOR_DRAFT_FIELDS[tname] then
        t.createRecordDraft = function(tbl) return actorDraft(tname, tbl) end
    end
end

-- magicbindings.cpp: ActorActiveEffects / ActiveEffect (MagicEffects aktora portu: czary, ekwipunek, modifyBase)
local function effectKey(idStr, argStr, fn)
    if type(idStr) ~= 'string' then argError(fn, 2, 'string', type(idStr)) end
    local idx = MAGIC_EFFECT_INDEX[string.lower(idStr)]
    if idx == nil then error('Magic effect not found: ' .. idStr, 3) end
    local arg = nil
    if argStr ~= nil and (FX_ATTR[idx] or FX_SKILL[idx]) then arg = string.lower(argStr) end
    return idx, arg
end
local ActiveEffectMT = {}
ActiveEffectMT.__index = function(e, k) return rawget(e, '_f')[k] end
ActiveEffectMT.__newindex = function() error('ActiveEffect is read-only', 2) end
ActiveEffectMT.__tostring = function(e) return 'ActiveEffect["' .. rawget(e, '_f').id .. '"]' end
-- EffectKey::toString → getMagicEffectString (magiceffects.cpp): sAbsorb/sDamage/sDrain/sFortify/sRestore + nazwa
-- atrybutu/umiejętności dla efektów z argumentem, inaczej nazwa efektu (GMST)
local FX_PREFIX = { [85] = 'sAbsorb', [89] = 'sAbsorb', [22] = 'sDamage', [26] = 'sDamage', [17] = 'sDrain',
    [21] = 'sDrain', [79] = 'sFortify', [83] = 'sFortify', [74] = 'sRestore', [78] = 'sRestore' }
local function gmstStr(name)
    local v = host('core.gmstString', name)
    return type(v) == 'string' and v or ''
end
local function effectString(idx, arg)
    local line = ''
    if arg and FX_PREFIX[idx] then line = gmstStr(FX_PREFIX[idx]) end
    if line == '' then
        -- MagicEffect::mName (openmw.content może zmienić nazwę), inaczej GMST
        local raw = host('records.raw', 'magiceffect', tostring(idx))
        line = raw and type(raw.lua_name) == 'string' and raw.lua_name or ''
        if line == '' and MAGIC_EFFECT_GMST[idx + 1] then line = gmstStr(MAGIC_EFFECT_GMST[idx + 1]) end
    end
    if arg and FX_SKILL[idx] then
        local r = coreStatsPkg.Skill.record(arg)
        if r then line = line .. ' ' .. r.name end
    elseif arg and FX_ATTR[idx] then
        local r = coreStatsPkg.Attribute.record(arg)
        if r then line = line .. ' ' .. r.name end
    end
    return line
end
local function activeEffect(idx, arg, mag, base)
    local id = string.lower(MAGIC_EFFECT_NAMES[idx + 1])
    local f = { id = id, magnitude = mag, magnitudeBase = base, magnitudeModifier = mag - base,
        name = effectString(idx, arg) }
    if FX_ATTR[idx] then f.affectedAttribute = arg end
    if FX_SKILL[idx] then f.affectedSkill = arg end
    return setmetatable({ _f = f }, ActiveEffectMT)
end
local ActorActiveEffects = {}
ActorActiveEffects.__index = ActorActiveEffects
ActorActiveEffects.__newindex = function() error('ActorActiveEffects is read-only', 2) end
ActorActiveEffects.__tostring = function(self) return 'ActorActiveEffects[' .. tostring(rawget(self, 'obj')) .. ']' end
local function checkModify(self)
    if objectKind(rawget(self, 'obj')) == K_LOCAL then
        error('Local scripts can modify effect only on the actor they are attached to.', 3)
    end
end
function ActorActiveEffects.getEffect(self, idStr, argStr)
    local idx, arg = effectKey(idStr, argStr, 'getEffect')
    local r = host('magic.effect', objectId(rawget(self, 'obj')), idx, arg)
    return activeEffect(idx, arg, r and r[1] or 0, r and r[2] or 0)
end
function ActorActiveEffects.remove(self, idStr, argStr)
    checkModify(self)
    local idx, arg = effectKey(idStr, argStr, 'remove')
    local id = objectId(rawget(self, 'obj'))
    -- ActiveSpells::purgeEffect jako akcja (jak OpenMW)
    native.addAction(function() host('magic.purgeEffect', id, idx, arg) end, 'removeEffect')
end
function ActorActiveEffects.set(self, value, idStr, argStr)
    checkModify(self)
    if type(value) ~= 'number' then argError('set', 2, 'number', type(value)) end
    local idx, arg = effectKey(idStr, argStr, 'set')
    local id = objectId(rawget(self, 'obj'))
    local cur = host('magic.effect', id, idx, arg)
    host('magic.modifyBase', id, idx, arg, recordsM.toInt(value) - math.floor(cur and cur[1] or 0))
end
function ActorActiveEffects.modify(self, value, idStr, argStr)
    checkModify(self)
    if type(value) ~= 'number' then argError('modify', 2, 'number', type(value)) end
    local idx, arg = effectKey(idStr, argStr, 'modify')
    host('magic.modifyBase', objectId(rawget(self, 'obj')), idx, arg, recordsM.toInt(value))
end
ActorActiveEffects.__pairs = function(self)
    local l = host('magic.effects', objectId(rawget(self, 'obj'))) or {}
    local i = 0
    return function()
        i = i + 1
        local e = l[i]
        if e == nil then return nil end
        local ae = activeEffect(e[1], e[2], e[3], e[4])
        return ae.name, ae
    end, self, nil
end

local function makeActorFunctions(T)
    T.EQUIPMENT_SLOT = strictReadOnly(EQUIPMENT_SLOT)
    -- types/actor.cpp: obciążenie, udźwig, złoto handlowe, prędkości, podłoże, pływanie
    T.getEncumbrance = function(o) if isKindOf('Container', o, 'getEncumbrance') then return host('container.encumbrance', objectId(o)) end; checkType('Actor', o, 'getEncumbrance'); return host('actorx.encumbrance', objectId(o)) end
    T.getCapacity = function(o) if isKindOf('Container', o, 'getCapacity') then return host('container.capacity', objectId(o)) end; checkType('Actor', o, 'getCapacity'); return host('actorx.capacity', objectId(o)) end
    T.getBarterGold = function(o) checkType('Actor', o, 'getBarterGold'); return host('actorx.barterGold', objectId(o)) end
    T.setBarterGold = function(o, gold)
        checkType('Actor', o, 'setBarterGold')
        if type(gold) ~= 'number' then argError('setBarterGold', 2, 'number', type(gold)) end
        if gold < 0 then error('Barter gold must be positive', 2) end
        if not (objectKind(o) == K_GLOBAL or objectKind(o) == K_SELF) then
            error('Can only be used in global scripts or in local scripts on self.', 2)
        end
        local id, g = objectId(o), recordsM.toInt(gold)
        native.addAction(function() host('actorx.setBarterGold', id, g) end, 'setBarterGold')
    end
    T.getWalkSpeed = function(o) if not isKindOf('Actor', o, 'getWalkSpeed') then return 0 end; return host('actorx.speed', objectId(o), 'walk') end
    T.getRunSpeed = function(o) if not isKindOf('Actor', o, 'getRunSpeed') then return 0 end; return host('actorx.speed', objectId(o), 'run') end
    T.getCurrentSpeed = function(o) if not isKindOf('Actor', o, 'getCurrentSpeed') then return 0 end; return host('actorx.speed', objectId(o), 'current') end
    T.walkSpeed, T.runSpeed, T.currentSpeed = T.getWalkSpeed, T.getRunSpeed, T.getCurrentSpeed
    T.isOnGround = function(o)
        checkType('Actor', o, 'isOnGround')
        if objectKind(o) == K_GLOBAL then error('isOnGround is available only in local scripts', 2) end
        return host('actorx.onGround', objectId(o))
    end
    T.isSwimming = function(o)
        checkType('Actor', o, 'isSwimming')
        if objectKind(o) == K_GLOBAL then error('isSwimming is available only in local scripts', 2) end
        return host('actorx.swimming', objectId(o))
    end
    T.activeEffects = function(o)
        checkType('Actor', o, 'activeEffects')
        return setmetatable({ obj = o }, ActorActiveEffects)
    end
    -- magicbindings.cpp: ActorSpells, ActorActiveSpells, zaznaczona magia
    local function toSpellId(v, fname)
        if type(v) == 'string' then return string.lower(v) end
        local ok, id = pcall(function() return v.id end)
        if ok and type(id) == 'string' then return string.lower(id) end
        error('bad argument #1 to ' .. fname .. ' (spell record or id expected)', 3)
    end
    local function spellRec(id) return coreMagicPkg.spells.record(id) end
    T.spells = function(o)
        checkType('Actor', o, 'spells')
        local id = objectId(o)
        local function ids() return host('spells.list', id) or {} end
        local function noLocalChange()
            if objectKind(o) == K_LOCAL then
                error('Local scripts can modify only spells of the actor they are attached to.', 3)
            end
        end
        local proxy
        proxy = native.newProxy({
            len = function() return #ids() end,
            index = function(k)
                if type(k) == 'number' then
                    local l = ids()
                    return l[k] and spellRec(l[k]) or nil
                end
                if k == 'add' then
                    return function(_, sp)
                        noLocalChange()
                        local sid = toSpellId(sp, 'add')
                        if spellRec(sid) == nil then error("Spell '\"" .. sid .. "\"' not found", 2) end
                        native.addAction(function() dropActive('spells.add', id, sid) end, 'AddSpellAction')
                    end
                elseif k == 'remove' then
                    return function(_, sp)
                        noLocalChange()
                        local sid = toSpellId(sp, 'remove')
                        if spellRec(sid) == nil then error("Spell '\"" .. sid .. "\"' not found", 2) end
                        native.addAction(function() dropActive('spells.remove', id, sid) end, 'RemoveSpellAction')
                    end
                elseif k == 'clear' then
                    return function()
                        noLocalChange()
                        native.addAction(function() dropActive('spells.clear', id) end, 'ClearSpellsAction')
                    end
                elseif k == 'canUsePower' then
                    return function(_, sp)
                        noLocalChange()
                        return host('spells.canUsePower', id, toSpellId(sp, 'canUsePower')) == true
                    end
                elseif type(k) == 'string' then
                    local key = string.lower(k)
                    for _, x in ipairs(ids()) do if x == key then return spellRec(key) end end
                    return nil
                end
            end,
            pairs = function()
                local l = ids()
                return function(_, i)
                    i = i + 1
                    if l[i] ~= nil then return i, spellRec(l[i]) end
                end, proxy, 0
            end,
            tostring = function() return 'ActorSpells[' .. tostring(o) .. ']' end,
        })
        return proxy
    end
    local PREFIX = { absorbattribute = 'sAbsorb', absorbskill = 'sAbsorb', damageattribute = 'sDamage',
        damageskill = 'sDamage', drainattribute = 'sDrain', drainskill = 'sDrain', fortifyattribute = 'sFortify',
        fortifyskill = 'sFortify', restoreattribute = 'sRestore', restoreskill = 'sRestore' }
    local function activeEffect(e)
        local mg = recordsM.magicEffect(MAGIC_EFFECT_NAMES[e.effect + 1] or '')
        local noMag = mg ~= nil and not mg.hasMagnitude
        local noDur = mg ~= nil and not mg.hasDuration
        local skills, attrs = recordsM.ids('skill'), recordsM.ids('attribute')
        local arg = nil
        local name = string.lower(MAGIC_EFFECT_NAMES[e.effect + 1] or '')
        local f = { id = name, index = e.index }
        if mg ~= nil and mg.hasSkill and e.skill >= 0 then f.affectedSkill = skills[e.skill + 1]; arg = f.affectedSkill end
        if mg ~= nil and mg.hasAttribute and e.attribute >= 0 then f.affectedAttribute = attrs[e.attribute + 1]; arg = f.affectedAttribute end
        -- EffectKey::toString → getMagicEffectString: przedrostek z GMST (sAbsorb/sDamage/sDrain/sFortify/sRestore –
        -- wartość albo nazwa, gdy GMST brak) zamiast nazwy efektu, potem nazwa rekordu umiejętności/atrybutu
        local line = nil
        if arg ~= nil then
            local g = PREFIX[name]
            if g ~= nil then
                local v = host('gmst', g)
                line = (type(v) == 'string' and v ~= '') and v or g
            end
        end
        line = line or (mg and mg.name or name)
        if arg ~= nil then
            local st = f.affectedSkill and coreStatsPkg.Skill.record(arg) or coreStatsPkg.Attribute.record(arg)
            line = line .. ' ' .. (st and st.name or arg)
        end
        f.name = line
        if not noMag then
            f.magnitudeThisFrame = e.magnitude
            f.minMagnitude = e.min
            f.maxMagnitude = e.max
        end
        if e.duration >= 0 and not noDur then
            f.duration = e.duration
            f.durationLeft = e.time_left
        end
        return setmetatable({}, { __index = readOnly(f), __newindex = function() error('Read-only', 2) end,
            __tostring = function() return 'ActiveSpellEffect["' .. (MAGIC_EFFECT_NAMES[e.effect + 1] or '') .. '"]' end })
    end
    local function activeSpell(o, e)
        local fx = {}
        for i, x in ipairs(e.effects or {}) do fx[i] = activeEffect(x) end
        local f = { name = e.name, id = recordsM.displayId(e.id), fromEquipment = e.equipment, temporary = e.temporary,
            affectsBaseValues = e.base_values, stackable = e.stackable, activeSpellId = e.aid, effects = fx }
        if e.caster ~= nil and e.caster ~= '' then f.caster = wrap(e.caster, objectKind(o) == K_GLOBAL and K_GLOBAL or K_LOCAL) end
        if e.item ~= nil and e.item ~= '' then f.item = wrap(e.item, objectKind(o) == K_GLOBAL and K_GLOBAL or K_LOCAL) end
        return setmetatable({}, { __index = readOnly(f), __newindex = function() error('Read-only', 2) end,
            __tostring = function() return 'ActiveSpellParams[' .. tostring(e.id) .. ']' end })
    end
    -- czary aktora bez działających czasowo (tylko stałe: zdolności, choroby, zaklęcia przedmiotów) nie zmieniają się
    -- z klatki na klatkę – gospodarz daje ich numer (tok), a niezmieniona lista nie jest budowana ponownie
    local activeCache = {}
    T.activeSpells = function(o)
        checkType('Actor', o, 'activeSpells')
        local id = objectId(o)
        local function noLocalChange()
            if objectKind(o) == K_LOCAL then
                error('Local scripts can modify effect only on the actor they are attached to.', 3)
            end
        end
        local api = {}
        api.isSpellActive = function(_, recOrId)
            local key
            if type(recOrId) == 'string' then key = recOrId
            else
                local ok, rid = pcall(function() return recOrId.id end)
                if not ok or type(rid) ~= 'string' then error('bad argument #1 to isSpellActive', 2) end
                key = rid
            end
            return host('active.isActive', id, string.lower(key)) == true
        end
        api.remove = function(_, aid)
            noLocalChange()
            native.addAction(function()
                local e = dropActive('active.remove', id, tostring(aid))
                if type(e) == 'table' and e.__error then error(e.__error) end
            end, 'RemoveActiveSpellAction')
        end
        api.add = function(_, options)
            noLocalChange()
            if type(options) ~= 'table' then error('bad argument #1 to add (table expected)', 2) end
            local opts = { id = options.id, name = options.name, stackable = options.stackable == true,
                ignoreReflect = options.ignoreReflect == true, ignoreSpellAbsorption = options.ignoreSpellAbsorption == true,
                ignoreResistances = options.ignoreResistances == true, quiet = options.quiet == true, effects = {} }
            -- getNameAndMagicEffects (0.52): indeks albo { index, magnitudeMin, magnitudeMax, duration }
            for _, v in pairs(options.effects or {}) do
                local e
                if type(v) == 'table' then
                    if type(v.index) ~= 'number' then error('Value is not convertible to int32_t', 2) end
                    e = { index = v.index, min = v.magnitudeMin, max = v.magnitudeMax, duration = v.duration }
                elseif type(v) == 'number' then e = v
                else error('Value is not convertible to int32_t', 2) end
                opts.effects[#opts.effects + 1] = e
            end
            if options.caster ~= nil then opts.caster = objectId(options.caster) end
            if options.item ~= nil then opts.item = objectId(options.item) end
            local e = dropActive('active.add', id, opts)
            if type(e) == 'table' and e.__error then error(e.__error, 2) end
            return e
        end
        api.getByActiveSpellId = function(_, aid)
            if type(aid) ~= 'string' then argError('getByActiveSpellId', 2, 'string', type(aid)) end
            local e = host('active.byId', id, aid)
            return e and activeSpell(o, e) or nil
        end
        return setmetatable({}, {
            __index = api,
            __pairs = function()
                local ck = objectKind(o) .. '|' .. id
                local c = activeCache[ck]
                local r
                if c ~= nil and c.tok ~= nil then
                    activeAsks = activeAsks + 1
                    askedN = askedN + 1
                    askedIds[askedN] = id
                    if activeTokens == nil and activeAsks > 0 and lastN > 8 then activeTokens = host('active.tokens', lastAsked) or {} end
                    if activeTokens ~= nil and activeTokens[id] == c.tok then r = true end
                end
                if r == nil then r = host('active.list', id, c and c.tok or -1) end
                if type(r) == 'table' then
                    c = { tok = r.tok, list = r.list or {}, obj = {} }
                    activeCache[ck] = c.tok ~= nil and c or nil
                elseif r ~= true then
                    c = { list = {}, obj = {} }
                end
                local list, obj, i = c.list, c.obj, 0
                return function()
                    i = i + 1
                    local e = list[i]
                    if e == nil then return nil end
                    if obj[i] == nil then obj[i] = activeSpell(o, e) end
                    return e.id, obj[i]
                end
            end,
            __tostring = function() return 'ActorActiveSpells[' .. tostring(o) .. ']' end,
        })
    end
    T.getSelectedSpell = function(o)
        checkType('Actor', o, 'getSelectedSpell')
        local sid = host('spells.selected', objectId(o))
        return sid and spellRec(sid) or nil
    end
    T.setSelectedSpell = function(o, spellOrId)
        if not (isObject(o) and objectKind(o) == K_SELF) then
            argError('setSelectedSpell', 1, 'SelfObject', isObject(o) and 'GameObject' or type(o))
        end
        checkType('Actor', o, 'setSelectedSpell')
        local sid = nil
        if spellOrId ~= nil then
            sid = toSpellId(spellOrId, 'setSelectedSpell')
            local r = spellRec(sid)
            if r == nil then error("Spell '\"" .. sid .. "\"' not found", 2) end
            if r.type ~= 0 and r.type ~= 5 then error('Ability or disease can not be casted: "' .. sid .. '"', 2) end
        end
        local id = objectId(o)
        native.addAction(function()
            local e = host('spells.select', id, sid)
            if type(e) == 'table' and e.__error then error(e.__error) end
        end, 'SetSelectedSpellAction')
    end
    T.clearSelectedCastable = function(o)
        checkType('Actor', o, 'clearSelectedCastable')
        local id = objectId(o)
        native.addAction(function() host('spells.select', id, nil); host('spells.selectItem', id, '') end,
            'ClearSelectedCastableAction')
    end
    T.getSelectedEnchantedItem = function(o)
        if not isKindOf('Actor', o, 'getSelectedEnchantedItem') then return nil end
        local it = host('spells.selectedItem', objectId(o))
        return it and wrap(it, objectKind(o) == K_GLOBAL and K_GLOBAL or K_LOCAL) or nil
    end
    T.setSelectedEnchantedItem = function(o, item)
        if not (isObject(o) and objectKind(o) == K_SELF) then
            argError('setSelectedEnchantedItem', 1, 'SelfObject', isObject(o) and 'GameObject' or type(o))
        end
        checkType('Actor', o, 'setSelectedEnchantedItem')
        local id = objectId(o)
        if not isObject(item) and type(item) ~= 'string' then
            error('Value "' .. tostring(item) .. '" can not be casted to string', 0)
        end
        local rid = isObject(item) and item.recordId or item
        native.addAction(function() host('spells.selectItem', id, rid) end, 'SetSelectedEnchantedItemAction')
    end
    T.STANCE = strictReadOnly(STANCE)
    T.inventory = function(o)
        checkType('Actor', o, 'inventory')
        return makeInventory(o)
    end
    T.getEquipment = function(o, slot)
        if not isKindOf('Actor', o, 'getEquipment') then return slot == nil and {} or nil end
        local eq = host('actor.equipment', objectId(o)) or {}
        if slot ~= nil then
            local id = eq[slot]
            return id and wrap(id, objectKind(o)) or nil
        end
        local res = {}
        for s, id in pairs(eq) do res[s] = wrap(id, objectKind(o)) end
        return res
    end
    T.equipment = T.getEquipment
    T.hasEquipped = function(o, item)
        if not isKindOf('Actor', o, 'hasEquipped') then return false end
        return host('actor.hasEquipped', objectId(o), objectId(item))
    end
    T.setEquipment = function(o, equipment)
        if not (isObject(o) and objectKind(o) == K_SELF) then
            argError('setEquipment', 1, 'SelfObject', isObject(o) and 'GameObject' or type(o))
        end
        local i = checkType('Actor', o, 'setEquipment')
        if not host('obj.hasInventoryStore', objectId(o)) then
            if next(equipment) ~= nil then error(tostring(o) .. ' has no equipment slots', 2) end
            return
        end
        local eqp = {} -- lista {slot, obj|rec} (klucze slotów 0..18 nie są ciągłą tablicą Lua)
        for k, v in pairs(equipment) do
            if type(k) ~= 'number' then error('bad argument: slot number expected', 2) end
            if isObject(v) then
                eqp[#eqp + 1] = { slot = k, obj = objectId(v) }
            elseif type(v) == 'string' then
                eqp[#eqp + 1] = { slot = k, rec = v }
            else
                error('bad argument: GameObject or recordId expected in equipment', 2)
            end
        end
        local id = objectId(o)
        native.addAction(function() host('actor.setEquipment', id, eqp) end, 'SetEquipmentAction')
    end
    T.getStance = function(o)
        local fl = flagsOf(actorId(o, 'getStance'))
        if fl and fl < 32 then return math.floor(fl / 8) end
        return host('actor.stance', objectId(o))
    end
    T.stance = T.getStance
    -- types/actor.cpp setStance(SelfObject, stance): tylko self; Nothing/Weapon/Spell, magia wymaga wybranego
    -- czaru albo przedmiotu, przygotowanie ataku przerwane, trwający atak – bez zmiany
    T.setStance = function(o, stance)
        if not isObject(o) or objectKind(o) ~= K_SELF then argError('setStance', 1, 'SelfObject', type(o)) end
        if type(stance) ~= 'number' then argError('setStance', 2, 'number', type(stance)) end
        host('actor.setStance', objectId(o), stance)
        actorFlags = nil
    end
    -- types/actor.cpp _onHit(SelfObject, opcje): Class::onHit w akcji (obrażenia po pancerzu z combat/local.lua)
    T._onHit = function(o, options)
        if not isObject(o) or objectKind(o) ~= K_SELF then argError('_onHit', 1, 'SelfObject', type(o)) end
        local dmg = {}
        if options.damage ~= nil then
            for k, v in pairs(options.damage) do
                if type(v) ~= 'number' then argError('_onHit', 2, 'number', type(v)) end
                if v ~= v or v == math.huge or v == -math.huge then error('Value must be a finite number', 0) end
                dmg[k] = v
            end
        end
        local weaponId = options.ammo
        if (weaponId == nil or weaponId == '') and options.weapon ~= nil and isObject(options.weapon) then
            local wi = host('obj.info', objectId(options.weapon))
            weaponId = wi and wi.recordId or nil
        end
        local attacker = options.attacker ~= nil and isObject(options.attacker) and objectId(options.attacker) or ''
        local id, successful, src = objectId(o), options.successful == true, options.sourceType or 'unspecified'
        native.addAction(function() host('actor.onHit', id, dmg, weaponId or '', attacker, successful, src) end, 'HitAction')
    end
    T._voiceHit = function(o)
        if not isObject(o) or objectKind(o) ~= K_SELF then argError('_voiceHit', 1, 'SelfObject', type(o)) end
        local id = objectId(o)
        native.addAction(function() host('actor.voiceHit', id) end, 'VoiceHitAction')
    end
    for name, key in pairs({ KnockedDown = 'knocked_down', HitRecovery = 'hit_recovery' }) do
        T['set' .. name] = function(o, value)
            if not isObject(o) then argError('set' .. name, 1, 'GameObject', type(o)) end
            if type(value) ~= 'boolean' then argError('set' .. name, 2, 'boolean', type(value)) end
            if objectKind(o) == K_LOCAL then
                error('Can only be used in global scripts or in local scripts on self.', 0)
            end
            local id = objectId(o)
            -- OpenMW nie sprawdza typu przed akcją (akcja na nie-aktorze zgłasza błąd do dziennika)
            native.addAction(function() host('actor.setHitState', id, key, value) end, 'Set' .. name .. 'Action')
        end
        T['get' .. name] = function(o)
            checkType('Actor', o, 'get' .. name)
            return host('actor.hitState', objectId(o), key) == true
        end
    end
    T.isDead = function(o)
        checkType('Actor', o, 'isDead')
        return host('actor.isDead', objectId(o))
    end
    T.isDeathFinished = function(o)
        local fl = flagsOf(actorId(o, 'isDeathFinished'))
        if fl then return math.floor(fl / 2) % 2 == 1 end
        return host('actor.isDeathFinished', objectId(o))
    end
    T.canMove = function(o)
        if not isKindOf('Actor', o, 'canMove') then return false end
        return host('actor.canMove', objectId(o))
    end
    -- MechanicsManager::isActorInActorsProcessingRange (odległość od gracza ≤ zasięg przetwarzania aktorów)
    -- types/actor.cpp: getPathfindingAgentBounds(LObject) – World::getPathfindingAgentBounds
    T.getPathfindingAgentBounds = function(o)
        if not isObject(o) then argError('getPathfindingAgentBounds', 1, 'LObject', type(o)) end
        if objectKind(o) == K_GLOBAL then argError('getPathfindingAgentBounds', 1, 'LObject', 'GObject') end
        local r = host('actor.agentBounds', objectId(o))
        return { shapeType = r[1], halfExtents = vec3(r[2]) }
    end
    T.isInActorsProcessingRange = function(o)
        local fl = flagsOf(actorId(o, 'isInActorsProcessingRange'))
        if fl then return fl % 2 == 1 end
        return host('actor.inProcessingRange', objectId(o))
    end
end

local function makeTypes()
    local types = {}
    local function newType(tname)
        local t = { objectIsInstance = objectIsInstanceFn(tname) }
        types[tname] = t
        typePackages[tname] = t
        return t
    end
    local Actor = newType('Actor')
    makeActorFunctions(Actor)
    local Item = newType('Item')
    Item.isCarriable = function(o) return host('item.isCarriable', objectId(o)) end
    -- item.cpp: isRestocking – CellRef::getCount(false) < 0 (stos uzupełniany kupca)
    Item.isRestocking = function(o) return host('item.isRestocking', objectId(o)) end
    Item.getEnchantmentCharge = function(o) return host('item.enchantmentCharge', objectId(o)) end
    -- item.cpp: setEnchantmentCharge (GObject; nil → -1, tj. pełne naładowanie z rekordu)
    Item.setEnchantmentCharge = function(o, charge)
        if not (isObject(o) and objectKind(o) == K_GLOBAL) then argError('setEnchantmentCharge', 1, 'GameObject', type(o)) end
        if charge ~= nil and type(charge) ~= 'number' then argError('setEnchantmentCharge', 2, 'number', type(charge)) end
        host('item.setEnchantmentCharge', objectId(o), charge)
    end
    -- itemdata.cpp: ItemData (condition, enchantmentCharge, soul) – zapis tylko w skryptach globalnych i self
    local ITEMDATA_PROPS = { condition = true, enchantmentCharge = true, soul = true }
    local ItemDataMeta = {
        __index = function(d, k)
            if not ITEMDATA_PROPS[k] then return nil end
            return host('item.data', rawget(d, '__id'), k)
        end,
        __newindex = function(d, k, v)
            if not ITEMDATA_PROPS[k] then error("Unknown ItemData property '" .. tostring(k) .. "'", 2) end
            local kind = rawget(d, '__kind')
            if kind ~= K_GLOBAL and kind ~= K_SELF then error('Only global or self scripts can set the value', 2) end
            if k == 'condition' and type(v) ~= 'number' then
                error("'condition' received invalid value type (" .. type(v) .. ")", 2)
            elseif k == 'enchantmentCharge' and v ~= nil and type(v) ~= 'number' then
                error("'enchantmentCharge' received invalid value type (" .. type(v) .. ")", 2)
            elseif k == 'soul' and v ~= nil and type(v) ~= 'string' then
                error("'soul' received invalid value type (" .. type(v) .. ")", 2)
            end
            host('item.setData', rawget(d, '__id'), k, v)
        end,
    }
    Item.itemData = function(o)
        if not isObject(o) then argError('itemData', 1, 'GameObject', type(o)) end
        if not host('item.hasData', objectId(o)) then return nil end
        return setmetatable({ __id = objectId(o), __kind = objectKind(o) }, ItemDataMeta)
    end
    local Lockable = newType('Lockable')
    Lockable.isLocked = function(o)
        if not isKindOf('Lockable', o, 'isLocked') then return false end
        return host('lockable.isLocked', objectId(o))
    end
    Lockable.getLockLevel = function(o)
        if not isKindOf('Lockable', o, 'getLockLevel') then return 0 end
        return host('lockable.lockLevel', objectId(o))
    end
    -- types/lockable.cpp: lock(GObject, poziom?) / unlock(GObject)
    Lockable.lock = function(o, level)
        checkType('Lockable', o, 'lock')
        if objectKind(o) ~= K_GLOBAL then argError('lock', 1, 'GObject', 'LObject') end
        if level ~= nil and type(level) ~= 'number' then argError('lock', 2, 'number', type(level)) end
        host('lockable.lock', objectId(o), level)
    end
    Lockable.unlock = function(o)
        checkType('Lockable', o, 'unlock')
        if objectKind(o) ~= K_GLOBAL then argError('unlock', 1, 'GObject', 'LObject') end
        host('lockable.unlock', objectId(o))
    end

    local NPC = newType('NPC')
    NPC.baseType = Actor
    makeActorFunctions(NPC)
    addRecordAccess(NPC, 'NPC')
    -- npc.cpp: getFactions (gracz – wszystkie frakcje, NPC – frakcja główna), getFactionRank (indeks Lua, 0 – brak)
    NPC.getFactions = function(o)
        checkType('NPC', o, 'getFactions')
        return host('npc.factions', objectId(o)) or {}
    end
    NPC.getFactionRank = function(o, faction)
        checkType('NPC', o, 'getFactionRank')
        if type(faction) ~= 'string' then argError('getFactionRank', 2, 'string', type(faction)) end
        local r = host('npc.factionRank', objectId(o), string.lower(faction))
        if r == nil then return 0 end
        return r + 1
    end
    NPC.isWerewolf = function(o)
        checkType('NPC', o, 'isWerewolf')
        return host('npc.isWerewolf', objectId(o))
    end
    -- types/npc.cpp: dyspozycja (MechanicsManager::getDerivedDisposition, NpcStats::base), frakcje gracza i frakcja
    -- główna NPC, reputacja, wydalenie, wilkołak
    local function onlySelf(o)
        if objectKind(o) == K_LOCAL then error('Local scripts can modify only self', 3) end
    end
    local function needPlayer(p)
        if not (isObject(p) and sinfo(p).type == 'Player') then error('The argument must be a player!', 3) end
    end
    NPC.getDisposition = function(o, player)
        needPlayer(player); checkType('NPC', o, 'getDisposition')
        return host('npcx.disposition', objectId(o), 'derived')
    end
    NPC.getBaseDisposition = function(o, player)
        needPlayer(player); checkType('NPC', o, 'getBaseDisposition')
        return host('npcx.disposition', objectId(o), 'base')
    end
    NPC.setBaseDisposition = function(o, player, value)
        onlySelf(o); needPlayer(player); checkType('NPC', o, 'setBaseDisposition')
        host('npcx.setDisposition', objectId(o), recordsM.toInt(value), false)
    end
    NPC.modifyBaseDisposition = function(o, player, value)
        onlySelf(o); needPlayer(player); checkType('NPC', o, 'modifyBaseDisposition')
        host('npcx.setDisposition', objectId(o), recordsM.toInt(value), true)
    end
    local function facId(f)
        if type(f) ~= 'string' then error('bad argument: faction id expected', 3) end
        local id = string.lower(f)
        if not host('npcx.factionExists', id) then error("Faction '" .. f .. "' does not exist", 3) end
        return id
    end
    NPC.setFactionRank = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'setFactionRank')
        local r = host('npcx.setFactionRank', objectId(o), facId(faction), recordsM.toInt(value), false)
        if type(r) == 'string' then error(r, 2) end
    end
    NPC.modifyFactionRank = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'modifyFactionRank')
        if value == 0 then return end
        if type(faction) ~= 'string' or not host('npcx.factionExists', string.lower(faction)) then return end
        local r = host('npcx.setFactionRank', objectId(o), string.lower(faction), recordsM.toInt(value), true)
        if type(r) == 'string' then error(r, 2) end
    end
    NPC.joinFaction = function(o, faction)
        onlySelf(o); checkType('NPC', o, 'joinFaction')
        local r = host('npcx.joinFaction', objectId(o), facId(faction), true)
        if type(r) == 'string' then error(r, 2) end
    end
    NPC.leaveFaction = function(o, faction)
        onlySelf(o); checkType('NPC', o, 'leaveFaction')
        local r = host('npcx.joinFaction', objectId(o), facId(faction), false)
        if type(r) == 'string' then error(r, 2) end
    end
    NPC.getFactionReputation = function(o, faction)
        checkType('NPC', o, 'getFactionReputation')
        return host('npcx.reputation', objectId(o), facId(faction))
    end
    NPC.setFactionReputation = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'setFactionReputation')
        host('npcx.setReputation', objectId(o), facId(faction), recordsM.toInt(value), false)
    end
    NPC.modifyFactionReputation = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'modifyFactionReputation')
        host('npcx.setReputation', objectId(o), facId(faction), recordsM.toInt(value), true)
    end
    NPC.expel = function(o, faction)
        onlySelf(o); checkType('NPC', o, 'expel')
        host('npcx.expel', objectId(o), facId(faction), true)
    end
    NPC.clearExpelled = function(o, faction)
        onlySelf(o); checkType('NPC', o, 'clearExpelled')
        host('npcx.expel', objectId(o), facId(faction), false)
    end
    NPC.isExpelled = function(o, faction)
        checkType('NPC', o, 'isExpelled')
        return host('npcx.isExpelled', objectId(o), facId(faction))
    end
    NPC.setWerewolf = function(o, werewolf)
        checkType('NPC', o, 'setWerewolf')
        if objectKind(o) == K_LOCAL then error('Local scripts can modify only self', 2) end
        local id, w = objectId(o), werewolf == true
        native.addAction(function() host('npcx.setWerewolf', id, w) end, 'setWerewolf')
    end

    local Creature = newType('Creature')
    -- ESM::Creature::Type
    Creature.TYPE = strictReadOnly({ Creatures = 0, Daedra = 1, Undead = 2, Humanoid = 3 })
    Creature.baseType = Actor
    makeActorFunctions(Creature)
    addRecordAccess(Creature, 'Creature')

    -- stats.cpp: Actor.stats (Creature dziedziczy), NPC.stats (skills, reputation + Actor.stats)
    local actorStats = statsM.actorStats()
    Actor.stats = readOnly(actorStats)
    Creature.stats = Actor.stats
    NPC.stats = readOnly(statsM.npcStats(actorStats))
    -- classbindings.cpp / racebindings.cpp
    NPC.classes = readOnly({ record = function(id) return makeRecord('Class', type(id) == 'string' and string.lower(id) or id) end,
        records = recordStore('Class') })
    NPC.races = readOnly({ record = function(id) return makeRecord('Race', type(id) == 'string' and string.lower(id) or id) end,
        records = recordStore('Race') })

    local Player = newType('Player')
    -- birthsignbindings.cpp: types.Player.birthSigns.records / record(id)
    do
        local bsRecords, bsRecord = luaRecordStore('BirthSign', lowerKey, sameKey)
        Player.birthSigns = readOnly({ records = bsRecords, record = bsRecord })
    end
    Player.baseType = NPC
    for k, v in pairs(NPC) do
        if Player[k] == nil and k ~= 'objectIsInstance' and k ~= 'baseType' then Player[k] = v end
    end
    -- types/player.cpp
    local function checkPlayer(o, fn)
        local i = checkType('Player', o, fn)
        return i
    end
    Player.isCharGenFinished = function(o)
        -- player.cpp: bez sprawdzania argumentu (zmienna globalna chargenstate)
        if not isObject(o) then argError('isCharGenFinished', 1, 'GameObject', type(o)) end
        return host('player.isCharGenFinished')
    end
    Player.sendMenuEvent = function(o, eventName, eventData)
        checkPlayer(o, 'sendMenuEvent')
        native.sendMenuEvent(eventName, eventData)
    end
    Player.getCrimeLevel = function(o)
        -- player.cpp: bez verifyPlayer – NpcStats::getBounty postaci (poza graczem zawsze 0)
        checkType('NPC', o, 'getCrimeLevel')
        if objectId(o) ~= native.playerId() then return 0 end
        return host('player.crimeLevel')
    end
    Player.isTeleportingEnabled = function(o)
        checkPlayer(o, 'isTeleportingEnabled')
        return host('player.isTeleportingEnabled')
    end
    Player.setTeleportingEnabled = function(o, state)
        checkPlayer(o, 'setTeleportingEnabled')
        if objectKind(o) == K_LOCAL then error('Only player and global scripts can toggle teleportation.', 2) end
        host('player.setTeleportingEnabled', state == true)
    end
    Player.setCrimeLevel = function(o, amount)
        checkPlayer(o, 'setCrimeLevel')
        if objectKind(o) ~= K_GLOBAL then error('Only global scripts can change crime level', 2) end
        if type(amount) ~= 'number' then argError('setCrimeLevel', 2, 'number', type(amount)) end
        host('player.setCrimeLevel', recordsM.toInt(amount))
    end
    Player.getBirthSign = function(o)
        checkPlayer(o, 'getBirthSign')
        return host('player.birthSign') or ''
    end
    Player.setBirthSign = function(o, recordOrId)
        checkPlayer(o, 'setBirthSign')
        if objectKind(o) ~= K_GLOBAL then error('Only global scripts can change birth signs', 2) end
        local id
        local text = recordOrId
        if type(recordOrId) == 'string' then id = string.lower(recordOrId)
        else
            local ok, x = pcall(function() return recordOrId.id end)
            if not ok or type(x) ~= 'string' then argError('setBirthSign', 2, 'BirthSignRecord or string', type(recordOrId)) end
            id = string.lower(x)
        end
        if Player.birthSigns.record(id) == nil then error('Failed to find birth sign: ' .. tostring(text), 0) end
        host('player.setBirthSign', id)
    end
    -- player.cpp: quests (Quest: id, stage, started, finished, addJournalEntry) i journal (wpisy, tematy)
    local function questObj(id, mutable)
        return setmetatable({}, {
            __index = function(_, k)
                if k == 'addJournalEntry' then
                    return function(_, stage, actor)
                        if not mutable then error('Can only be used in global or player scripts!', 2) end
                        local aid = actor and objectId(actor) or nil
                        native.addAction(function()
                            local e = host('quests.addEntry', id, recordsM.toInt(stage), aid)
                            if type(e) == 'table' and e.__error then error(e.__error, 0) end
                        end, 'addJournalEntryAction')
                    end
                end
                local q = host('quests.get', id)
                if q == nil then return nil end
                if k == 'id' or k == 'stage' or k == 'started' or k == 'finished' then return q[k] end
                return nil
            end,
            __newindex = function(_, k, v)
                if k == 'stage' then
                    if not mutable then error('Value can only be changed in global or player scripts!', 2) end
                    native.addAction(function() host('quests.setStage', id, recordsM.toInt(v)) end, 'setQuestStageAction')
                elseif k == 'finished' then
                    if not mutable then error('Value can only be changed in global or player scripts!', 2) end
                    native.addAction(function() host('quests.setFinished', id, v == true) end, 'setQuestFinishedAction')
                else
                    error('Read-only property ' .. tostring(k), 2)
                end
            end,
            __tostring = function() return 'Quest[' .. id .. ']' end,
        })
    end
    Player.quests = function(o)
        checkPlayer(o, 'quests')
        local mutable = objectKind(o) == K_GLOBAL or objectKind(o) == K_SELF
        local proxy
        proxy = native.newProxy({
            index = function(k)
                if type(k) ~= 'string' then return nil end
                local key = string.lower(k)
                if host('quests.get', key) == nil then return nil end
                return questObj(key, mutable)
            end,
            pairs = function()
                local ids = host('quests.list') or {}
                local i = 0
                return function()
                    i = i + 1
                    if ids[i] == nil then return nil end
                    return ids[i], questObj(ids[i], mutable)
                end, proxy, nil
            end,
            tostring = function() return 'Quests' end,
        })
        return proxy
    end
    local function listProxy(items, name, mk)
        local proxy
        proxy = native.newProxy({
            len = function() return #items end,
            index = function(k) if type(k) == 'number' and items[k] then return mk(items[k]) end end,
            pairs = function()
                return function(_, i)
                    i = i + 1
                    if items[i] ~= nil then return i, mk(items[i]) end
                end, proxy, 0
            end,
            tostring = function() return name(#items) end,
        })
        return proxy
    end
    local function roObj(t, s)
        local ro = readOnly(t)
        return setmetatable({}, { __index = ro, __newindex = function() error('Read-only', 2) end,
            __tostring = function() return s end })
    end
    Player.journal = function(o)
        checkPlayer(o, 'journal')
        local function topicsList() return host('journal.topics') or {} end
        local function entries() return host('journal.entries') or {} end
        local function mkTopic(t)
            return roObj({ id = t.id, name = t.name,
                entries = listProxy(t.entries or {}, function(n)
                    return 'MWDialogue_Journal_Topic_WrittenEntries for "' .. t.name .. '": ' .. n .. ' elements'
                end, function(e)
                    return roObj({ id = e.id, text = e.text, actor = e.actor },
                        'MWDialogue_Journal_Topic_WrittenEntry: "' .. e.id .. '"')
                end) }, 'MWDialogue_Journal_Topic: "' .. t.name .. '"')
        end
        local topics
        topics = native.newProxy({
            len = function() return #topicsList() end,
            index = function(k)
                if type(k) ~= 'string' then return nil end
                for _, t in ipairs(topicsList()) do if t.id == string.lower(k) then return mkTopic(t) end end
                return nil
            end,
            pairs = function()
                local l = topicsList()
                local i = 0
                return function()
                    i = i + 1
                    if l[i] == nil then return nil end
                    return l[i].id, mkTopic(l[i])
                end, topics, nil
            end,
            tostring = function() return '{MWDialogue_Journal_Topics: ' .. #topicsList() .. ' topics}' end,
        })
        local function journalEntries()
            return listProxy(entries(), function(n) return '{MWDialogue_Journal_WrittenEntries: ' .. n .. ' journal text entries}' end,
                function(e)
                    return roObj({ id = e.id, text = e.text, questId = e.questId, day = e.day, month = e.month,
                        dayOfMonth = e.dayOfMonth }, 'MWDialogue_Journal_WrittenEntry: "' .. (e.questName or e.questId) .. '"')
                end)
        end
        return setmetatable({}, {
            __index = function(_, k)
                if k == 'topics' then return topics end
                if k == 'journalTextEntries' then return journalEntries() end
                return nil
            end,
            __newindex = function() error('Read-only', 2) end,
            __tostring = function()
                return '{MWDialogue_Journal: ' .. #topicsList() .. ' topic entries, ' .. #entries() .. ' journal entries}'
            end,
        })
    end
    Player.addTopic = function(o, topicId)
        checkPlayer(o, 'addTopic')
        if type(topicId) ~= 'string' then argError('addTopic', 2, 'string', type(topicId)) end
        local e = host('player.addTopic', topicId)
        if type(e) == 'table' and e.__error then error(e.__error, 2) end
    end
    -- types/player.cpp: OFFENSE_TYPE, _runStandardCommitCrime (MechanicsManager::commitCrime – MWCrime.commit portu)
    Player.OFFENSE_TYPE = strictReadOnly({ Theft = 0, Assault = 1, Murder = 2, Trespassing = 3,
        SleepingInOwnedBed = 4, Pickpocket = 5 })
    Player._runStandardCommitCrime = function(o, victim, ctype, faction, arg, victimAware)
        checkPlayer(o, '_runStandardCommitCrime')
        if victim ~= nil and isObject(victim) then checkType('NPC', victim, '_runStandardCommitCrime') end
        if objectKind(o) ~= K_GLOBAL then error('Only global scripts can commit crime', 2) end
        if type(ctype) ~= 'number' or ctype < 0 or ctype > 5 then error('Invalid offense type', 2) end
        faction = faction or ''
        return host('player.commitCrime', victim ~= nil and objectId(victim) or nil, recordsM.toInt(ctype),
            string.lower(faction), recordsM.toInt(arg), victimAware == true)
    end
    Player.CONTROL_SWITCH = strictReadOnly({ Controls = 'playercontrols', Fighting = 'playerfighting',
        Jumping = 'playerjumping', Looking = 'playerlooking', Magic = 'playermagic', ViewMode = 'playerviewswitch',
        VanityMode = 'vanitymode' })
    local switchNames = {}
    for _, v in pairs(Player.CONTROL_SWITCH) do switchNames[v] = true end
    local function checkSwitch(fn, key)
        if type(key) ~= 'string' then argError(fn, 2, 'string', type(key)) end
        if not switchNames[key] then error('Incorrect ControlSwitch: ' .. key, 0) end
    end
    Player.getControlSwitch = function(o, key)
        checkPlayer(o, 'getControlSwitch')
        checkSwitch('getControlSwitch', key)
        return host('input.getControlSwitch', key)
    end
    Player.setControlSwitch = function(o, key, v)
        checkPlayer(o, 'setControlSwitch')
        if objectKind(o) == K_LOCAL then
            error('Only player and global scripts can toggle control switches.', 0)
        end
        if type(v) ~= 'boolean' then argError('setControlSwitch', 3, 'boolean', type(v)) end
        checkSwitch('setControlSwitch', key)
        host('input.setControlSwitch', key, v)
    end

    -- types/misc.cpp: getSoul/setSoul (CellRef::getSoul – identyfikator stworzenia; setSoul tylko w GObject)
    local function miscSoul(o) checkType('Miscellaneous', o, 'getSoul'); return host('item.data', objectId(o), 'soul') end
    local function miscSetSoul(o, soulId)
        if not (isObject(o) and objectKind(o) == K_GLOBAL) then argError('setSoul', 1, 'GameObject', type(o)) end
        checkType('Miscellaneous', o, 'setSoul')
        if type(soulId) ~= 'string' then argError('setSoul', 2, 'string', type(soulId)) end
        local e = host('item.setData', objectId(o), 'soul', soulId)
        if type(e) == 'table' and e.__error then error(e.__error, 2) end
    end
    for _, tname in ipairs({ 'Armor', 'Book', 'Clothing', 'Ingredient', 'Light', 'Miscellaneous', 'Potion', 'Weapon',
        'Apparatus', 'Lockpick', 'Probe', 'Repair' }) do
        local t = newType(tname)
        t.baseType = Item
        addRecordAccess(t, tname)
        if tname == 'Miscellaneous' then
            t.getSoul = miscSoul
            t.soul = miscSoul
            t.setSoul = miscSetSoul
        end
    end
    types.Armor.TYPE = strictReadOnly({ Helmet = 0, Cuirass = 1, LPauldron = 2, RPauldron = 3, Greaves = 4, Boots = 5,
        LGauntlet = 6, RGauntlet = 7, Shield = 8, LBracer = 9, RBracer = 10 })
    types.Clothing.TYPE = strictReadOnly({ Pants = 0, Shoes = 1, Shirt = 2, Belt = 3, Robe = 4, RGlove = 5,
        LGlove = 6, Skirt = 7, Ring = 8, Amulet = 9 })
    -- ESM::Apparatus::AppaType
    types.Apparatus.TYPE = strictReadOnly({ MortarPestle = 0, Alembic = 1, Calcinator = 2, Retort = 3 })
    types.Weapon.TYPE = strictReadOnly({ ShortBladeOneHand = 0, LongBladeOneHand = 1, LongBladeTwoHand = 2,
        BluntOneHand = 3, BluntTwoClose = 4, BluntTwoWide = 5, SpearTwoWide = 6, AxeOneHand = 7, AxeTwoHand = 8,
        MarksmanBow = 9, MarksmanCrossbow = 10, MarksmanThrown = 11, Arrow = 12, Bolt = 13 })

    for _, tname in ipairs({ 'Container', 'Door' }) do
        local t = newType(tname)
        t.baseType = Lockable
        addRecordAccess(t, tname)
    end
    types.Container.inventory = function(o)
        checkType('Container', o, 'inventory')
        return makeInventory(o)
    end
    types.Container.content = types.Container.inventory
    -- types/door.cpp: STATE, getDoorState, isOpen, isClosed, activateDoor (World::activateDoor – bez dźwięku)
    types.Door.STATE = strictReadOnly({ Idle = 0, Opening = 1, Closing = 2 })
    types.Door.getDoorState = function(o)
        checkType('Door', o, 'getDoorState')
        return host('door.state', objectId(o))
    end
    types.Door.isOpen = function(o)
        checkType('Door', o, 'isOpen')
        return host('door.isOpen', objectId(o))
    end
    types.Door.isClosed = function(o)
        checkType('Door', o, 'isClosed')
        return host('door.isClosed', objectId(o))
    end
    types.Door.activateDoor = function(o, openState)
        checkType('Door', o, 'activateDoor')
        if not (objectKind(o) == K_GLOBAL or objectKind(o) == K_SELF) then
            error('Can only be used in global scripts or in local scripts on self.', 2)
        end
        -- MWClass::Door::setDoorState: drzwi z teleportem nie mogą się obracać (wyjątek C++ – komunikat bez pozycji)
        if host('door.isTeleport', objectId(o)) then error("load doors can't be moved", 0) end
        host('door.activateDoor', objectId(o), openState == nil and -1 or (openState and 1 or 2))
    end
    -- types/door.cpp: cel teleportu (CellRef::getDoorDest, getDestCell)
    local function doorDest(o, fn)
        checkType('Door', o, fn)
        return host('door.dest', objectId(o)) or { teleport = false, pos = { 0, 0, 0 }, rot = { 0, 0, 0 } }
    end
    types.Door.destPosition = function(o)
        local d = doorDest(o, 'destPosition')
        return util.vector3(d.pos[1] or 0, d.pos[2] or 0, d.pos[3] or 0)
    end
    types.Door.destRotation = function(o)
        local d = doorDest(o, 'destRotation')
        return util.transform.rotateX(d.rot[1] or 0) * util.transform.rotateY(d.rot[2] or 0) * util.transform.rotateZ(d.rot[3] or 0)
    end
    types.Door.destCell = function(o)
        local d = doorDest(o, 'destCell')
        if not d.teleport or d.cell == nil then return nil end
        return makeCell(d.cell, objectKind(o) == K_GLOBAL and K_GLOBAL or K_LOCAL)
    end
    -- types/lockable.cpp: klucz i pułapka (rekord MISC / SPEL)
    types.Lockable.getKeyRecord = function(o)
        if not isKindOf('Lockable', o, 'getKeyRecord') then return nil end
        local k = host('lockable.key', objectId(o))
        if k == nil or k == '' then return nil end
        return types.Miscellaneous.record(k)
    end
    types.Lockable.getTrapSpell = function(o)
        if not isKindOf('Lockable', o, 'getTrapSpell') then return nil end
        local k = host('lockable.trap', objectId(o))
        if k == nil or k == '' then return nil end
        return coreMagicPkg.spells.record(k)
    end
    local function recId(v, fname, store, label)
        if v == nil then return '' end
        local id
        if type(v) == 'string' then id = string.lower(v)
        else
            local ok, x = pcall(function() return v.id end)
            if not ok or type(x) ~= 'string' then error('bad argument #2 to ' .. fname, 3) end
            id = string.lower(x)
        end
        if store(id) == nil then error(label .. " '\"" .. id .. "\"' not found", 3) end
        return id
    end
    types.Lockable.setKeyRecord = function(o, keyOrId)
        if not (isObject(o) and objectKind(o) == K_GLOBAL) then argError('setKeyRecord', 1, 'GameObject', type(o)) end
        checkType('Lockable', o, 'setKeyRecord')
        host('lockable.setKey', objectId(o), recId(keyOrId, 'setKeyRecord', types.Miscellaneous.record, 'Miscellaneous'))
    end
    types.Lockable.setTrapSpell = function(o, spellOrId)
        if not (isObject(o) and objectKind(o) == K_GLOBAL) then argError('setTrapSpell', 1, 'GameObject', type(o)) end
        checkType('Lockable', o, 'setTrapSpell')
        host('lockable.setTrap', objectId(o), recId(spellOrId, 'setTrapSpell', coreMagicPkg.spells.record, 'Spell'))
    end
    types.Container.getCapacity = function(o)
        checkType('Container', o, 'getCapacity')
        return host('container.capacity', objectId(o))
    end
    types.Container.capacity = types.Container.getCapacity
    types.Container.getEncumbrance = function(o)
        checkType('Container', o, 'getEncumbrance')
        return host('container.encumbrance', objectId(o))
    end
    types.Container.encumbrance = types.Container.getEncumbrance
    types.Door.isTeleport = function(o)
        checkType('Door', o, 'isTeleport')
        return host('door.isTeleport', objectId(o))
    end
    for _, tname in ipairs({ 'Activator', 'Static' }) do
        local t = newType(tname)
        addRecordAccess(t, tname)
    end
    do
        local lev = loadModule('mwport.levlist').install({ host = host, native = native, records = recordsM, isObject = isObject,
            argError = argError, checkRecordType = checkRecordType, mutableRaw = contentM.mutableRaw })
        moduleCtx.levlist = lev
        local LevC = newType('LevelledCreature')
        for k, v in pairs(lev.creatures) do LevC[k] = v end
        types.Item.levelledItems = readOnly(lev.items)
        lev.installBodyPart(newType('BodyPart'))
    end
    -- types.cpp: typy ESM4 (Oblivion/Skyrim/Fallout 4). Port wczytuje wyłącznie ESM3 (Morrowind), więc nie ma
    -- obiektów ani rekordów tych typów: objectIsInstance zawsze false, magazyn rekordów pusty, record → nil – tak
    -- samo jak OpenMW bez plików ESM4. Potrzebne m.in. scripts/omw/activationhandlers.lua (handlery ESM4Door/Book).
    local emptyStore = native.newProxy({
        len = function() return 0 end,
        index = function() return nil end,
        pairs = function() return function() return nil end, nil, 0 end,
    })
    for _, tname in ipairs({ 'ESM4Activator', 'ESM4Ammunition', 'ESM4Armor', 'ESM4Book', 'ESM4Clothing',
        'ESM4Container', 'ESM4Door', 'ESM4Flora', 'ESM4Furniture', 'ESM4Ingredient', 'ESM4ItemMod', 'ESM4Light',
        'ESM4Miscellaneous', 'ESM4MovableStatic', 'ESM4Potion', 'ESM4Static', 'ESM4StaticCollection', 'ESM4Terminal',
        'ESM4Tree', 'ESM4Weapon' }) do
        local t = newType(tname)
        if tname == 'ESM4Door' then t.baseType = Lockable end
        -- types.cpp: tylko ESM4Door i ESM4Terminal mają dowiązane rekordy (addESM4DoorBindings/TerminalBindings)
        if tname == 'ESM4Door' or tname == 'ESM4Terminal' then
            t.record = function(objOrId)
                if isObject(objOrId) then checkRecordType(tname, objOrId) end
                return nil
            end
            t.records = emptyStore
        end
    end
    for _, fn in ipairs({ 'isTeleport', 'destCell', 'destPosition', 'destRotation' }) do
        types.ESM4Door[fn] = function(o) checkType('ESM4Door', o, fn) end
    end
    -- types.cpp addType: tabela tylko do odczytu z __tostring = nazwa typu
    -- types.cpp addType: typ dziedziczy po bazowym przez metatabelę (pairs pokazuje tylko własne pola)
    for _, pr in ipairs({ { 'Player', 'NPC' }, { 'NPC', 'Actor' }, { 'Creature', 'Actor' } }) do
        local t, base = types[pr[1]], types[pr[2]]
        for k in pairs(base) do
            local own = k == 'objectIsInstance' or k == 'baseType' or (pr[1] == 'NPC' and k == 'stats')
            if not own then t[k] = nil end
        end
        setmetatable(t, { __index = base })
    end
    local proxyOf = {}
    for name, t in pairs(types) do
        types[name] = native.makeTypeTable(t, name)
        proxyOf[t] = types[name]
    end
    for t in pairs(proxyOf) do
        local b = rawget(t, 'baseType')
        if b ~= nil then t.baseType = proxyOf[b] or b end
    end
    -- obiekty zwracają w `type` te same (tylko do odczytu) tabele
    for name, t in pairs(types) do typePackages[name] = t end
    return readOnly(types)
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.core (corebindings.cpp)
-- --------------------------------------------------------------------------------------------------------------
-- magicbindings.cpp initCoreMagicBindings: stałe (RANGE, SPELL_TYPE, ENCHANTMENT_TYPE, EFFECT_TYPE) i magazyny
-- rekordów czarów, zaklęć i efektów (spells/enchantments/effects – records.lua, magictypebindings.cpp).
-- coreMagicPkg: zadeklarowane na początku pliku (używane w types.Actor.spells)
do
    local effectType = {}
    for _, n in ipairs(MAGIC_EFFECT_NAMES) do effectType[n] = string.lower(n) end
    local spellsRecords, spellRecord = luaRecordStore('Spell', lowerKey, sameKey)
    local enchRecords, enchRecord = luaRecordStore('Enchantment', lowerKey, sameKey)
    local effRecords, effRecord = luaRecordStore('MagicEffect', effectKeyOf, effectLuaId)
    coreMagicPkg = readOnly({
        spells = readOnly({ records = spellsRecords, record = spellRecord,
            createRecordDraft = function(t) return recordsM.draft('Spell', t, contentM.mutableRaw) end }),
        enchantments = readOnly({ records = enchRecords, record = enchRecord,
            createRecordDraft = function(t) return recordsM.draft('Enchantment', t, contentM.mutableRaw) end }),
        effects = readOnly({ records = effRecords, record = effRecord }),
        RANGE = strictReadOnly({ Self = 0, Touch = 1, Target = 2 }),
        SPELL_TYPE = strictReadOnly({ Spell = 0, Ability = 1, Blight = 2, Disease = 3, Curse = 4, Power = 5 }),
        ENCHANTMENT_TYPE = strictReadOnly({ CastOnce = 0, CastOnStrike = 1, CastOnUse = 2, ConstantEffect = 3 }),
        EFFECT_TYPE = strictReadOnly(effectType),
    })
end
-- core.dialogue (dialoguebindings.cpp, OpenMW 0.51): magazyny DIAL wg typu, rekordy, odpowiedzi (INFO) i warunki
local coreDialoguePkg
do
    local FN = { 'facreactionlowest', 'facreactionhighest', 'rankrequirement', 'reputation', 'health_percent',
        'pcreputation', 'pclevel', 'pchealthpercent', 'pcmagicka', 'pcfatigue', 'pcstrength', 'pcblock', 'pcarmorer',
        'pcmediumarmor', 'pcheavyarmor', 'pcbluntweapon', 'pclongblade', 'pcaxe', 'pcspear', 'pcathletics', 'pcenchant',
        'pcdestruction', 'pcalteration', 'pcillusion', 'pcconjuration', 'pcmysticism', 'pcrestoration', 'pcalchemy',
        'pcunarmored', 'pcsecurity', 'pcsneak', 'pcacrobatics', 'pclightarmor', 'pcshortblade', 'pcmarksman',
        'pcmercantile', 'pcspeechcraft', 'pchandtohand', 'pcgender', 'pcexpelled', 'pccommondisease', 'pcblightdisease',
        'pcclothingmodifier', 'pccrimelevel', 'samesex', 'samerace', 'samefaction', 'factionrankdifference', 'detected',
        'alarmed', 'choice', 'pcintelligence', 'pcwillpower', 'pcagility', 'pcspeed', 'pcendurance', 'pcpersonality',
        'pcluck', 'pccorprus', 'weather', 'pcvampire', 'level', 'attacked', 'talkedtopc', 'pchealth', 'creaturetarget',
        'friendhit', 'fight', 'hello', 'alarm', 'flee', 'shouldattack', 'werewolf', 'pcwerewolfkills', 'global', 'local',
        'journal', 'item', 'dead', 'notid', 'notfaction', 'notclass', 'notrace', 'notcell', 'notlocal' }
    local FN_CODE = {}
    for i, n in ipairs(FN) do FN_CODE[n] = i - 1 end
    local CMP = { ['=='] = 48, ['!='] = 49, ['>'] = 50, ['>='] = 51, ['<'] = 52, ['<='] = 53 }
    local RECORD_FN = { journal = true, item = true, dead = true, notid = true, notfaction = true, notclass = true,
        notrace = true }
    local VAR_FN = { global = true, ['local'] = true, notlocal = true }
    local TYPE_NAMES = { 'Topic', 'Voice', 'Greeting', 'Persuasion', 'Journal' }
    local TYPE_KEYS = { 'topic', 'voice', 'greeting', 'persuasion', 'journal' }
    local function dq(s) return '"' .. tostring(s) .. '"' end
    local function lowerOrNil(v) if v == nil or v == '' then return nil end return string.lower(v) end
    local function roTable(fields, tostr)
        return setmetatable({}, { __index = fields, __newindex = function() error('Read-only', 2) end,
            __tostring = function() return tostr end })
    end
    local function makeCondition(c)
        local fn = c.func or ''
        local name = c.name
        return roTable({ type = FN_CODE[fn], operator = CMP[c.cmp], value = tonumber(c.value) or 0,
            recordId = RECORD_FN[fn] and lowerOrNil(name) or nil,
            variableName = VAR_FN[fn] and name and string.lower(name) or nil,
            cellName = fn == 'notcell' and name or nil }, 'ESM3_Dialogue_Info_Condition')
    end
    local function makeInfo(i)
        local journal = (tonumber(i.type) or 0) == 4
        local f = { id = string.lower(i.id or ''), text = i.text or '',
            resultScript = (i.result ~= nil and i.result ~= '') and i.result or nil }
        if journal then
            f.questStage = tonumber(i.disposition) or 0
            f.isQuestFinished = i.quest == 'finished'
            f.isQuestRestart = i.quest == 'restart'
            f.isQuestName = i.quest == 'name'
        else
            f.filterActorId = lowerOrNil(i.actor)
            f.filterActorRace = lowerOrNil(i.race)
            f.filterActorClass = lowerOrNil(i.class)
            if i.faction ~= nil and i.faction ~= '' then
                f.filterActorFaction = i.factionless and '' or string.lower(i.faction)
            end
            if (tonumber(i.rank) or -1) ~= -1 then f.filterActorFactionRank = i.rank + 1 end
            f.filterPlayerCell = lowerOrNil(i.cell)
            f.filterActorDisposition = tonumber(i.disposition) or 0
            if (tonumber(i.gender) or -1) ~= -1 then f.filterActorGender = i.gender == 0 and 'male' or 'female' end
            f.filterPlayerFaction = lowerOrNil(i.pcfaction)
            if (tonumber(i.pcrank) or -1) ~= -1 then f.filterPlayerFactionRank = i.pcrank + 1 end
            if i.sound ~= nil and i.sound ~= '' then
                f.sound = 'sound/' .. string.gsub(string.lower(i.sound), '\\', '/')
            end
        end
        local conds
        local fields = f
        return setmetatable({}, {
            __index = function(_, k)
                if k == 'conditions' then
                    if journal then return nil end
                    if conds == nil then
                        conds = {}
                        for n, c in ipairs(i.conditions or {}) do conds[n] = makeCondition(c) end
                    end
                    local copy = {}
                    for n, c in ipairs(conds) do copy[n] = c end
                    return copy
                end
                return fields[k]
            end,
            __newindex = function() error('Read-only', 2) end,
            __tostring = function() return 'ESM3_Dialogue_Info[' .. dq(i.id or '') .. ']' end,
        })
    end
    local cache = {}
    local function makeDialogue(key)
        if key == nil then return nil end
        local d = cache[key]
        if d ~= nil then return d end
        local raw = host('dialogue.get', key)
        if raw == nil then return nil end
        local infos = raw.infos or {}
        local made = {}
        local function infoAt(n)
            if type(n) ~= 'number' or n < 1 or n > #infos or n % 1 ~= 0 then return nil end
            if made[n] == nil then
                made[n] = makeInfo(infos[n])
                moduleCtx.dialInfoRaw[made[n]] = { key = key, index = n }
            end
            return made[n]
        end
        local infoList
        infoList = native.newProxy({
            len = function() return #infos end,
            index = function(k) return infoAt(k) end,
            pairs = function()
                return function(_, n)
                    n = n + 1
                    local v = infoAt(n)
                    if v ~= nil then return n, v end
                end, infoList, 0
            end,
            tostring = function() return '{' .. #infos .. ' ESM3_Dialogue[' .. dq(raw.shown or raw.name) .. '] info elements}' end,
        })
        local questName
        if raw.type == 'journal' then
            for _, i in ipairs(infos) do
                if i.quest == 'name' then questName = i.text or ''; break end
            end
        end
        d = roTable({ id = raw.key, name = raw.name, questName = questName, infos = infoList },
            'ESM3_Dialogue[' .. dq(raw.shown or raw.name) .. ']')
        cache[key] = d
        return d
    end
    local pkg = {}
    for ti, tkey in ipairs(TYPE_KEYS) do
        local typeIdx = ti - 1
        local store
        -- magazyn dialogów nie zmienia się w trakcie gry (jak Store<ESM::Dialogue>) – lista i zbiór raz na typ
        local idList, idSet
        local function ids()
            if idList == nil then
                idList = host('dialogue.ids', tkey) or {}
                idSet = {}
                for _, x in ipairs(idList) do idSet[x] = true end
                if #idList == 0 then local l = idList idList = nil return l end
            end
            return idList
        end
        store = native.newProxy({
            len = function() return #ids() end,
            index = function(k)
                if type(k) == 'number' then return makeDialogue(ids()[k]) end
                if type(k) == 'string' then
                    local key = string.lower(k)
                    local raw = cache[key] or host('dialogue.get', key)
                    if raw == nil then return nil end
                    local d = makeDialogue(key)
                    -- FilteredDialogueStore::search: tylko dialog tego typu
                    ids()
                    return idSet[key] and d or nil
                end
            end,
            pairs = function()
                local l = ids()
                return function(_, n)
                    n = n + 1
                    if l[n] ~= nil then return n, makeDialogue(l[n]) end
                end, store, 0
            end,
            tostring = function() return '{' .. #ids() .. ' ESM3_Dialogue_Type' .. typeIdx .. ' records}' end,
        })
        pkg[tkey] = strictReadOnly({ records = store })
    end
    local ctype = {}
    local CT_NAMES = { FacReactionLowest = 'facreactionlowest', FacReactionHighest = 'facreactionhighest',
        RankRequirement = 'rankrequirement', Reputation = 'reputation', HealthPercent = 'health_percent',
        PcReputation = 'pcreputation', PcLevel = 'pclevel', PcHealthPercent = 'pchealthpercent', PcMagicka = 'pcmagicka',
        PcFatigue = 'pcfatigue', PcStrength = 'pcstrength', PcBlock = 'pcblock', PcArmorer = 'pcarmorer',
        PcMediumArmor = 'pcmediumarmor', PcHeavyArmor = 'pcheavyarmor', PcBluntWeapon = 'pcbluntweapon',
        PcLongBlade = 'pclongblade', PcAxe = 'pcaxe', PcSpear = 'pcspear', PcAthletics = 'pcathletics',
        PcEnchant = 'pcenchant', PcDestruction = 'pcdestruction', PcAlteration = 'pcalteration', PcIllusion = 'pcillusion',
        PcConjuration = 'pcconjuration', PcMysticism = 'pcmysticism', PcRestoration = 'pcrestoration',
        PcAlchemy = 'pcalchemy', PcUnarmored = 'pcunarmored', PcSecurity = 'pcsecurity', PcSneak = 'pcsneak',
        PcAcrobatics = 'pcacrobatics', PcLightArmor = 'pclightarmor', PcShortBlade = 'pcshortblade',
        PcMarksman = 'pcmarksman', PcMercantile = 'pcmercantile', PcSpeechcraft = 'pcspeechcraft',
        PcHandToHand = 'pchandtohand', PcGender = 'pcgender', PcExpelled = 'pcexpelled',
        PcCommonDisease = 'pccommondisease', PcBlightDisease = 'pcblightdisease',
        PcClothingModifier = 'pcclothingmodifier', PcCrimeLevel = 'pccrimelevel', SameGender = 'samesex',
        SameRace = 'samerace', SameFaction = 'samefaction', FactionRankDifference = 'factionrankdifference',
        Detected = 'detected', Alarmed = 'alarmed', Choice = 'choice', PcIntelligence = 'pcintelligence',
        PcWillpower = 'pcwillpower', PcAgility = 'pcagility', PcSpeed = 'pcspeed', PcEndurance = 'pcendurance',
        PcPersonality = 'pcpersonality', PcLuck = 'pcluck', PcCorprus = 'pccorprus', Weather = 'weather',
        PcVampire = 'pcvampire', Level = 'level', Attacked = 'attacked', TalkedToPc = 'talkedtopc', PcHealth = 'pchealth',
        CreatureTarget = 'creaturetarget', FriendHit = 'friendhit', Fight = 'fight', Hello = 'hello', Alarm = 'alarm',
        Flee = 'flee', ShouldAttack = 'shouldattack', Werewolf = 'werewolf', PcWerewolfKills = 'pcwerewolfkills',
        Global = 'global', Local = 'local', Journal = 'journal', Item = 'item', Dead = 'dead', NotId = 'notid',
        NotFaction = 'notfaction', NotClass = 'notclass', NotRace = 'notrace', NotCell = 'notcell', NotLocal = 'notlocal' }
    for k, v in pairs(CT_NAMES) do ctype[k] = FN_CODE[v] end
    pkg.CONDITION_TYPE = strictReadOnly(ctype)
    pkg.CONDITION_OPERATOR = strictReadOnly({ Equal = 48, NotEqual = 49, Greater = 50, GreaterEqual = 51, Less = 52,
        LessEqual = 53 })
    coreDialoguePkg = readOnly(pkg)
end
-- core.factions, core.regions, core.mwscripts, core.sound.records (factionbindings.cpp, regionbindings.cpp,
-- coremwscriptbindings.cpp, soundbindings.cpp)
local coreFactionsPkg, coreRegionsPkg, coreMwscriptsPkg, soundRecords, soundRecord
do
    local function dq(x) return '"' .. tostring(x) .. '"' end
    local function wrapRO(fields, tostr)
        local ro = readOnly(fields)
        return setmetatable({}, { __index = ro, __newindex = function() error('Record is read-only', 2) end,
            __tostring = function() return tostr end })
    end
    local function idsFrom(list, kind)
        local all = host(kind == 'skill' and 'stats.skillIds' or 'stats.attributeIds') or {}
        local out = {}
        for _, i in ipairs(list or {}) do
            local n = tonumber(i)
            if n ~= nil and n >= 0 and all[n + 1] ~= nil then out[#out + 1] = all[n + 1] end
        end
        return readOnly(out)
    end
    -- magazyn rekordów: ids() → klucze, make(klucz) → rekord
    local function store(name, ids, make)
        local cache = {}
        local function rec(key)
            if key == nil then return nil end
            key = string.lower(key)
            if cache[key] == nil then cache[key] = make(key) or false end
            return cache[key] or nil
        end
        local proxy
        proxy = native.newProxy({
            len = function() return #ids() end,
            index = function(k)
                if type(k) == 'number' then return rec(ids()[k]) end
                if type(k) == 'string' then return rec(k) end
            end,
            pairs = function()
                local l = ids()
                return function(_, i)
                    i = i + 1
                    if l[i] ~= nil then return i, rec(l[i]) end
                end, proxy, 0
            end,
            tostring = function() return '{' .. #ids() .. ' ' .. name .. ' records}' end,
        })
        return proxy, function(id)
            if type(id) ~= 'string' then error('bad argument #1 to record (string expected, got ' .. type(id) .. ')', 2) end
            return rec(id)
        end
    end
    local factionIds = function() return host('records.ids', 'faction') or {} end
    local fRecords, fRecord = store('Faction', factionIds, function(key)
        local raw = host('records.raw', 'faction', key)
        if raw == nil then return nil end
        local fid = raw.id or key
        local ranks = {}
        local names, reqs = raw.ranks or {}, raw.rank_requirements or {}
        for i = 1, math.min(#names, #reqs) do
            if names[i] == nil or names[i] == '' then break end
            local q = reqs[i]
            local a = q.attributes or {}
            ranks[i] = wrapRO({ name = names[i], primarySkillValue = q.primary_skill or 0,
                favouredSkillValue = q.favoured_skill or 0, factionReputation = q.reputation or 0,
                factionReaction = q.reputation or 0, attributeValues = readOnly({ a[1] or 0, a[2] or 0 }) },
                'ESM3_FactionRank[' .. dq(fid) .. ', ' .. i .. ']')
        end
        local reactions = {}
        for k, v in pairs(raw.reactions or {}) do reactions[string.lower(k)] = v end
        return wrapRO({ id = key, name = raw.name or '', hidden = raw.hidden == true, ranks = readOnly(ranks),
            reactions = readOnly(reactions), attributes = idsFrom(raw.attributes, 'attribute'),
            skills = idsFrom(raw.skills, 'skill') }, 'ESM3_Faction[' .. dq(fid) .. ']')
    end)
    coreFactionsPkg = readOnly({ records = fRecords, record = fRecord })
    local rRecords, rRecord = store('Region', function() return host('regions.ids') or {} end, function(key)
        local raw = host('regions.raw', key)
        if raw == nil then return nil end
        local snd = {}
        for i, sref in ipairs(raw.sounds or {}) do
            snd[i] = wrapRO({ soundId = string.lower(sref.id or ''), chance = sref.chance or 0 },
                'ESM3_RegionSoundRef[' .. dq(sref.id or '') .. ']')
        end
        local c = raw.map_color or { 0, 0, 0 }
        -- weatherProbabilities (0.52): bieżące szanse regionu (ModRegion, setProbability) dla każdej pogody magazynu
        local fields = readOnly({ id = key, name = raw.name or '',
            mapColor = util.color.rgba((c[1] or 0) / 255, (c[2] or 0) / 255, (c[3] or 0) / 255, 1),
            sleepList = (raw.sleep_list ~= nil and raw.sleep_list ~= '') and string.lower(raw.sleep_list) or nil,
            sounds = readOnly(snd),
            setProbability = function(_, weatherId, value)
                if type(weatherId) ~= 'string' then argError('setProbability', 2, 'string', type(weatherId)) end
                if type(value) ~= 'number' then argError('setProbability', 3, 'number', type(value)) end
                if host('weather.index', weatherId) == nil then
                    error("Weather '\"" .. weatherId .. "\"' not found", 0)
                end
                host('regions.setProbability', key, weatherId, math.max(0, math.min(100, recordsM.toInt(value))))
            end,
            resetProbability = function() host('regions.resetProbability', key) end })
        local shown = 'ESM3_Region[' .. dq(raw.id or key) .. ']'
        return setmetatable({}, { __newindex = function() error('Record is read-only', 2) end, __tostring = function() return shown end,
            __index = function(_, k)
                if k == 'weatherProbabilities' then return readOnly(host('regions.probabilities', key) or {}) end
                return fields[k]
            end })
    end)
    coreRegionsPkg = readOnly({ records = rRecords, record = rRecord })
    local sRecords, sRecord = store('Script', function() return host('records.ids', 'script') or {} end, function(key)
        local raw = host('records.raw', 'script', key)
        if raw == nil then return nil end
        return wrapRO({ id = key, text = raw.text or '' }, 'ESM3_Script[' .. dq(raw.id or key) .. ']')
    end)
    coreMwscriptsPkg = readOnly({ records = sRecords, record = sRecord })
    soundRecords, soundRecord = luaRecordStore('Sound', lowerKey, sameKey)
end
-- worldbindings.cpp / nearbybindings.cpp getObjectByFormId: FormId{index, plik treści} → obiekt (RefNum referencji ESM3)
local function objectByFormId(formIdStr, kind, fname)
    if type(formIdStr) ~= 'string' then argError(fname, 1, 'string', type(formIdStr)) end
    local hex = string.match(formIdStr, '^FormId:0x(%x+)$')
    if hex == nil then
        error('FormId expected, got ' .. formIdStr .. '; use core.getFormId', 0)
    end
    local v = tonumber(hex, 16)
    local index = v % 16777216
    local cf = math.floor(v / 16777216)
    local list = host('content.list') or {}
    local file = list[cf + 1]
    if file == nil then error('Content file not found: ' .. tostring(cf), 0) end
    return wrap(file .. '#' .. index, kind)
end
local function makeCore(ctx)
    local core = {}
    core.API_REVISION = API_REVISION
    core.quit = function() host('game.quit') end
    core.getSimulationTime = function() return native.simulationTime() end
    core.getSimulationTimeScale = function() return host('time.simulationTimeScale') end
    core.getGameTime = function() return native.gameTime() end
    core.getGameTimeScale = function() return host('time.gameTimeScale') end
    core.isWorldPaused = function() return native.isPaused() end
    core.getRealTime = function() return native.realTime() end
    if ctx ~= 'global' then
        core.getRealFrameDuration = function() return native.frameDuration() end
    end
    core.getGMST = function(setting)
        if type(setting) ~= 'string' then argError('getGMST', 1, 'string', type(setting)) end
        return host('gmst', setting)
    end
    core.getGameDifficulty = function() return host('settings.difficulty') end
    if ctx ~= 'menu' then
        core.sendGlobalEvent = function(eventName, eventData)
            if type(eventName) ~= 'string' then argError('sendGlobalEvent', 1, 'string', type(eventName)) end
            native.sendGlobalEvent(eventName, eventData)
        end
        core.sound = soundM.coreSound(soundRecords, soundRecord)
    else
        core.sendGlobalEvent = function(eventName, eventData)
            if host('menu.state') == 0 then error("Can't send global events when no game is loaded", 0) end
            native.sendGlobalEvent(eventName, eventData)
        end
    end
    core.stats = coreStatsPkg
    core.factions = coreFactionsPkg
    core.regions = coreRegionsPkg
    core.mwscripts = coreMwscriptsPkg
    core.magic = coreMagicPkg
    core.dialogue = coreDialoguePkg
    -- core.weather (weatherbindings.cpp) – moduł mwport.weather
    core.weather = loadModule('mwport.weather').coreWeather()
    core.l10n = native.l10n
    local list = host('content.list') or {}
    local lower = {}
    for i, f in ipairs(list) do lower[string.lower(f)] = i end
    core.contentFiles = readOnly({
        list = readOnly(list),
        indexOf = function(name) return lower[string.lower(name)] end,
        has = function(name) return lower[string.lower(name)] ~= nil end,
    })
    -- corebindings.cpp getFormId: ESM::RefId(ESM::FormId{index, indeks pliku treści}).serializeText()
    core.getFormId = function(contentFile, index)
        if type(contentFile) ~= 'string' then argError('getFormId', 1, 'string', type(contentFile)) end
        if type(index) ~= 'number' then argError('getFormId', 2, 'number', type(index)) end
        local i = lower[string.lower(contentFile)]
        if i == nil then error('Content file not found: ' .. contentFile, 2) end
        return native.formIdText(recordsM.toInt(index), i - 1)
    end
    -- landbindings.cpp (core.land): getHeightAt – World::getTerrainHeightAt; getTextureAt – VTEX/LTEX komórki
    local function landCell(cellOrId)
        local id
        if type(cellOrId) == 'table' and rawget(cellOrId, '__cellId') ~= nil then id = rawget(cellOrId, '__cellId')
        elseif type(cellOrId) == 'string' and cellOrId ~= '' then id = cellOrId end
        local info = id and host('cell.info', id) or nil
        if info == nil then error('Invalid cell', 3) end
        if not info.isExterior then error('Cell cannot be interior', 3) end
        return info
    end
    core.land = readOnly({
        getHeightAt = function(pos, cellOrId)
            local info = landCell(cellOrId)
            local h = host('land.heightAt', pos.x, pos.y, info.worldSpaceId)
            if type(h) == 'string' then error(h, 2) end
            return h
        end,
        getTextureAt = function(pos, cellOrId)
            local info = landCell(cellOrId)
            if info.worldSpaceId ~= 'sys::default' then return end
            local r = host('land.textureAt', pos.x, pos.y)
            if r == nil then return end
            if type(r) == 'string' then error(r, 2) end
            return r[1], r[2]
        end,
    })
    return readOnly(core)
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.world (worldbindings.cpp) – tylko skrypty globalne
-- --------------------------------------------------------------------------------------------------------------
-- worldbindings.cpp: CellsStore (#, [i], ipairs/pairs) – komórki rekordów ESM w kolejności magazynu
local worldCellsAddr = tostring({}):match('0x%x+') or '0x0'
worldCells = native.newProxy({
    len = function() return #(host('cell.all') or {}) end,
    index = function(k)
        if type(k) ~= 'number' then return nil end
        local id = (host('cell.all') or {})[k]
        return id and makeCell(id, K_GLOBAL) or nil
    end,
    pairs = function()
        local ids = host('cell.all') or {}
        return function(_, i)
            i = i + 1
            if ids[i] ~= nil then return i, makeCell(ids[i], K_GLOBAL) end
        end, worldCells, 0
    end,
    tostring = function() return 'userdata: ' .. worldCellsAddr end,
})
local function makeWorld()
    local world = {}
    world.getRealTime = function() return native.realTime() end
    local worldMeta = {}
    worldMeta.__pairs = function(t)
        local all = {}
        for k, v in next, t do all[k] = v end
        for _, k in ipairs({ 'activeActors', 'players', 'cells' }) do all[k] = worldMeta.__index(t, k) end
        return next, all, nil
    end
    worldMeta.__index = function(_, key)
        if key == 'activeActors' then return liveList('world.activeActors', K_GLOBAL, 'world.activeActors') end
        if key == 'players' then return objList({ native.playerId() }, K_GLOBAL) end
        if key == 'cells' then return worldCells end
        return nil
    end
    world.getCellByName = function(name)
        local id = host('cell.byName', name)
        if id == nil then error("Can't find cell with name " .. tostring(name), 0) end
        return makeCell(id, K_GLOBAL)
    end
    world.getCellById = function(id)
        local cid = host('cell.byId', id)
        if cid == nil then error('Cell does not exist: Empty{}', 0) end
        return makeCell(cid, K_GLOBAL)
    end
    world.getExteriorCell = function(x, y, worldSpace)
        if type(x) ~= 'number' then argError('getExteriorCell', 1, 'number', type(x)) end
        if type(y) ~= 'number' then argError('getExteriorCell', 2, 'number', type(y)) end
        -- worldspace komórki (GCell albo nazwa); wnętrze ma własny worldspace – nie jest to świat ESM3
        local cell = nil
        if moduleCtx.cellIdOf(worldSpace) ~= nil then cell = worldSpace
        elseif type(worldSpace) == 'string' and worldSpace ~= '' then cell = world.getCellByName(worldSpace) end
        if cell ~= nil and not cell.isExterior then
            error('Exterior ESM4 world is not found: "' .. cell.name .. '"', 0)
        end
        local id = host('cell.exterior', x, y)
        return makeCell(id, K_GLOBAL)
    end
    world.getSimulationTime = function() return native.simulationTime() end
    world.getSimulationTimeScale = function() return host('time.simulationTimeScale') end
    -- FiniteFloat (finite.hpp); skala czasu symulacji zmienia się akcją po aktualizacji Lua
    local function finite(fname, v)
        if type(v) ~= 'number' then argError(fname, 1, 'number', type(v)) end
        if v ~= v or v == math.huge or v == -math.huge then error('Value must be a finite number', 0) end
        return v
    end
    world.setSimulationTimeScale = function(scale)
        finite('setSimulationTimeScale', scale)
        native.addAction(function() host('time.setSimulationTimeScale', scale) end, 'setSimulationTimeScale')
    end
    world.getGameTime = function() return native.gameTime() end
    world.getGameTimeScale = function() return host('time.gameTimeScale') end
    world.setGameTimeScale = function(scale) host('time.setGameTimeScale', finite('setGameTimeScale', scale)) end
    -- worldbindings.cpp: _runStandardActivationAction – domyślna aktywacja jako akcja po aktualizacji Lua
    world._runStandardActivationAction = function(object, actor)
        if not isObject(object) then argError('_runStandardActivationAction', 1, 'GameObject', type(object)) end
        if not isObject(actor) then argError('_runStandardActivationAction', 2, 'GameObject', type(actor)) end
        local oid, aid = objectId(object), objectId(actor)
        native.addAction(function() host('world.runStandardActivation', oid, aid) end, '_runStandardActivationAction')
    end
    -- worldbindings.cpp: _runStandardUseAction – domyślne użycie przedmiotu jako akcja
    world._runStandardUseAction = function(object, actor, force)
        if not isObject(object) then argError('_runStandardUseAction', 1, 'GameObject', type(object)) end
        if not isObject(actor) then argError('_runStandardUseAction', 2, 'GameObject', type(actor)) end
        local oid, aid = objectId(object), objectId(actor)
        native.addAction(function() host('world.runStandardUse', oid, aid, force == true) end, '_runStandardUseAction')
    end
    world.isWorldPaused = function() return native.isPaused() end
    world.pause = function(tag) host('time.pause', tag or 'paused') end
    world.unpause = function(tag) host('time.unpause', tag or 'paused') end
    world.getPausedTags = function()
        local res = {}
        for _, tag in ipairs(host('time.pausedTags') or {}) do res[tag] = tag end
        return res
    end
    -- animationbindings.cpp initWorldVfxBindings: openmw.world.vfx (akcje)
    local vfx = {}
    vfx.spawn = function(model, pos, options)
        if type(model) ~= 'string' then argError('spawn', 1, 'string', type(model)) end
        local o = { mwMagicVfx = true, particleTextureOverride = '', scale = 1, vfxId = '', loop = false, useAmbientLight = true }
        if options ~= nil then
            for k, v in pairs(options) do o[k] = v end
        end
        local p = { pos.x, pos.y, pos.z }
        native.addAction(function() host('vfx.spawn', model, p, o) end, 'openmw.vfx.spawn')
    end
    vfx.remove = function(vfxId)
        if type(vfxId) ~= 'string' then argError('remove', 1, 'string', type(vfxId)) end
        native.addAction(function() host('vfx.remove', tostring(vfxId)) end, 'openmw.vfx.remove')
    end
    world.vfx = readOnly(vfx)
    -- World::createRecord (ESMStore::insert): nowy rekord z identyfikatorem generowanym, zapisywany z grą
    world.createRecord = function(rec)
        local ad = actorDrafts[rec]
        if ad ~= nil then
            if not host('game.initialized') then
                error('This function cannot be used until the game is fully initialized.', 2)
            end
            local id = host('actor.createRecord', ad.tname, ad.raw)
            recordStoreVersion = recordStoreVersion + 1
            return makeRecord(ad.tname, id)
        end
        local lev = moduleCtx.levlist ~= nil and moduleCtx.levlist.create(rec) or nil
        if lev ~= nil then
            if not host('game.initialized') then
                error('This function cannot be used until the game is fully initialized.', 2)
            end
            return lev()
        end
        local raw, tname = recordsM.rawOf(nil, rec)
        if raw == nil or not CREATABLE[tname] then
            error('bad argument #1 to createRecord (record expected, got ' .. type(rec) .. ')', 2)
        end
        if not host('game.initialized') then
            error('This function cannot be used until the game is fully initialized.', 2)
        end
        local file = recordsM.TYPES[tname].file
        local key = host('records.create', file, raw)
        return recordsM.readOnlyRecord(tname, key, host('records.raw', file, key))
    end
    -- MechanicsManager::getObjectsInRange: aktorzy i obiekty z animacją (aktywatory, pojemniki, drzwi, światła) sceny
    world.getObjectsInRange = function(position, range)
        finite('getObjectsInRange', range)
        return objList(host('world.inRange', { position.x, position.y, position.z }, range), K_GLOBAL)
    end
    -- WorldModel::getAll(id, przestrzeń, także niewczytane)
    world.getObjectsByRecordId = function(recordId, worldSpace, loadedOnly)
        if type(recordId) ~= 'string' then argError('getObjectsByRecordId', 1, 'string', type(recordId)) end
        if recordId == '' or worldSpace == '' then return {} end
        local res = {}
        for i, id in ipairs(host('world.byRecord', string.lower(recordId), worldSpace, loadedOnly == true) or {}) do
            res[i] = wrap(id, K_GLOBAL)
        end
        return res
    end
    world.getObjectByFormId = function(formIdStr) return objectByFormId(formIdStr, K_GLOBAL, 'getObjectByFormId') end
    -- World::advanceTime (akcja) + fastForwardAi
    world.advanceTime = function(hours)
        finite('advanceTime', hours)
        if hours <= 0 then error('Time may only be advanced forward', 0) end
        native.addAction(function() host('world.advanceTime', hours) end, 'AdvanceTimeAction')
    end
    world.createObject = function(recordId, count)
        if type(recordId) ~= 'string' then argError('createObject', 1, 'string', type(recordId)) end
        if count ~= nil and (type(count) ~= 'number' or count < 1) then error('Invalid count', 2) end
        local id = host('world.createObject', string.lower(recordId), count or 1)
        return wrap(id, K_GLOBAL)
    end
    -- MWScriptVariables: odczyt i zapis zmiennych globalnych MWScript (zapis nieistniejącej – błąd)
    -- GlobalStore (mwscriptbindings.cpp): #, [nazwa|indeks], przypisanie, pairs/ipairs, tostring
    local globalsProxy
    local function globalName(k)
        if type(k) == 'number' then return (host('mwscript.globals') or {})[k] end
        if type(k) == 'string' and host('mwscript.hasGlobal', k) then return k end
        return nil
    end
    globalsProxy = native.newProxy({
        len = function() return #(host('mwscript.globals') or {}) end,
        index = function(k)
            local name = globalName(k)
            return name and host('mwscript.getGlobal', name) or nil
        end,
        newindex = function(k, value)
            if type(value) ~= 'number' then argError('GlobalStore', 3, 'number', type(value)) end
            local name = globalName(k)
            if name == nil then
                if type(k) == 'number' then return end
                error('No variable "' .. tostring(k) .. '" in GlobalStore', 0)
            end
            host('mwscript.setGlobal', name, value)
        end,
        pairs = function()
            local ids = host('mwscript.globals') or {}
            local i = 0
            return function()
                i = i + 1
                if ids[i] ~= nil then return ids[i], host('mwscript.getGlobal', ids[i]) end
            end, globalsProxy, nil
        end,
        tostring = function() return 'ESM3_GlobalStore{' .. #(host('mwscript.globals') or {}) .. ' globals}' end,
    })
    -- MWScript (mwscriptbindings.cpp): skrypt globalny/lokalny, zmienne lokalne (#, [nazwa|indeks], przypisanie, pairs)
    local function checkPlayerArg(player, which)
        if isObject(player) and objectId(player) ~= native.playerId() then
            error((which or 'Second') .. ' argument must either be a player or be missing', 0)
        end
    end
    local function mwscriptRef(scriptId, sid)
        local vars
        vars = native.newProxy({
            len = function() return #(host('mws.vars', scriptId) or {}) end,
            index = function(k)
                local v = host('mws.get', scriptId, sid, k)
                if type(v) == 'table' then return nil end
                return v
            end,
            newindex = function(k, v)
                if type(v) ~= 'number' then error('bad argument: number expected', 2) end
                local e = host('mws.set', scriptId, sid, k, v)
                if type(e) == 'table' and e.__error then error(e.__error, 2) end
            end,
            pairs = function()
                local names = host('mws.vars', scriptId) or {}
                local i = 0
                return function()
                    i = i + 1
                    local n = names[i]
                    if n == nil then return nil end
                    return n, host('mws.get', scriptId, sid, n)
                end, vars, nil
            end,
            tostring = function() return 'MWScriptVariables' end,
        })
        local f = { recordId = scriptId, variables = vars, player = wrap(native.playerId(), K_GLOBAL) }
        return setmetatable({}, {
            __index = function(_, k)
                if k == 'isRunning' then return host('mws.running', scriptId, sid) == true end
                if k == 'object' then
                    -- lokalny: obiekt skryptu; globalny: GlobalScriptDesc::mTarget (StartScript z celem)
                    local o = sid or host('mws.target', scriptId)
                    return o and wrap(o, K_GLOBAL) or nil
                end
                return f[k]
            end,
            __newindex = function() error('Read-only', 2) end,
            __tostring = function() return 'MWScript{"' .. scriptId .. '"}' end,
        })
    end
    local function localScriptAction(fn, op, obj, player)
        checkPlayerArg(player)
        if not isObject(obj) then argError(fn, 1, 'GObject', type(obj)) end
        local id = objectId(obj)
        local scr = host('mws.local', id)
        if scr == nil or not host('mws.exists', scr) then return false end
        native.addAction(function() host(op, scr, id) end, fn)
        return true
    end
    world.mwscript = readOnly({
        getGlobalVariables = function(player) checkPlayerArg(player, 'First'); return globalsProxy end,
        getGlobalScript = function(recordId, player)
            checkPlayerArg(player)
            if type(recordId) ~= 'string' then argError('getGlobalScript', 1, 'string', type(recordId)) end
            local id = host('mws.global', recordId)
            return id and mwscriptRef(id, nil) or nil
        end,
        getLocalScript = function(obj, player)
            checkPlayerArg(player)
            if not isObject(obj) then argError('getLocalScript', 1, 'GameObject', type(obj)) end
            local id = host('mws.local', objectId(obj))
            return id and mwscriptRef(id, objectId(obj)) or nil
        end,
        -- 0.52: sterowanie skryptami MWScript (akcje opóźnione; false – brak skryptu)
        startGlobalScript = function(recordId, target, player)
            checkPlayerArg(player, 'Third')
            if type(recordId) ~= 'string' then argError('startGlobalScript', 1, 'string', type(recordId)) end
            if not host('mws.exists', recordId) then return false end
            local tid = target ~= nil and objectId(target) or nil
            native.addAction(function() host('mws.start', recordId, tid) end, 'startGlobalScript')
            return true
        end,
        stopGlobalScript = function(recordId, player)
            checkPlayerArg(player)
            if type(recordId) ~= 'string' then argError('stopGlobalScript', 1, 'string', type(recordId)) end
            if not host('mws.exists', recordId) then return false end
            native.addAction(function() host('mws.stop', recordId) end, 'stopGlobalScript')
            return true
        end,
        runResultScript = function(info, actor)
            local raw = moduleCtx.dialInfoRaw[info]
            if raw == nil then argError('runResultScript', 1, 'ESM3_Dialogue_Info', type(info)) end
            if not isObject(actor) then argError('runResultScript', 2, 'GObject', type(actor)) end
            if info.resultScript == nil then return false end
            local id = objectId(actor)
            native.addAction(function() host('mws.runResult', raw.key, raw.index, id) end, 'runResultScript')
            return true
        end,
        runLocalScript = function(obj, player) return localScriptAction('runLocalScript', 'mws.runLocal', obj, player) end,
        pauseLocalScript = function(obj, player) return localScriptAction('pauseLocalScript', 'mws.pauseLocal', obj, player) end,
        resumeLocalScript = function(obj, player) return localScriptAction('resumeLocalScript', 'mws.resumeLocal', obj, player) end,
    })
    return readOnly(setmetatable(world, worldMeta))
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.nearby (nearbybindings.cpp) – skrypty lokalne
-- --------------------------------------------------------------------------------------------------------------
local function vecArg(v) return { v.x, v.y, v.z } end
local function makeNearby()
    local nearby = {}
    local lists = { actors = 'actors', items = 'items', players = 'players', doors = 'doors',
        containers = 'containers', activators = 'activators' }
    -- MWPhysics::CollisionType (collisiontype.hpp)
    nearby.COLLISION_TYPE = strictReadOnly({ World = 1, Door = 2, Actor = 4, HeightMap = 8, Projectile = 16,
        Water = 32, Default = 15, AnyPhysical = 63, Camera = 64, VisualOnly = 128 })
    -- parseIgnoreList: obiekt, lista obiektów albo tablica obiektów
    local function ignoreList(options)
        local v = options.ignore
        if v == nil then return {} end
        if isObject(v) then return { objectId(v) } end
        local ids = {}
        if isList(v) then
            for _, o in ipairs(v) do ids[#ids + 1] = objectId(o) end
            return ids
        end
        if type(v) ~= 'table' then error('bad argument: ignore must be an object, an object list or a table', 3) end
        for _, o in pairs(v) do
            if isObject(o) then ids[#ids + 1] = objectId(o) end
        end
        return ids
    end
    -- RayCastingResult: hit, hitPos/hitNormal (nil bez trafienia), hitObject (nil – teren, woda, brak obiektu)
    local function rayResult(r)
        local hit = r ~= nil and r[1] == true
        return readOnly({
            hit = hit,
            hitPos = hit and vec3(r[2]) or nil,
            hitNormal = hit and vec3(r[3]) or nil,
            hitObject = (hit and r[4] ~= nil) and newObject(r[4], K_LOCAL) or nil,
        })
    end
    -- nawigacja (nearbybindings.cpp → DetourNavigator): siatka portu (MWNavmesh, NavigationServer3D); flagi
    -- Walk/Swim/OpenDoor/UsePathgrid → warstwy podłoża/wody/drzwi/siatki ścieżek; agentBounds – siatka dla granic
    -- agenta (we wnętrzu granice aktorów sceny, w świecie tylko domyślne – inaczej NavMeshNotFound); areaCosts –
    -- koszty przejścia obszarów
    nearby.NAVIGATOR_FLAGS = strictReadOnly({ Walk = 1, Swim = 2, OpenDoor = 4, UsePathgrid = 8 })
    nearby.COLLISION_SHAPE_TYPE = strictReadOnly({ Aabb = 0, RotatingBox = 1, Cylinder = 2 })
    nearby.FIND_PATH_STATUS = strictReadOnly({ Success = 0, PartialPath = 1, NavMeshNotFound = 2,
        StartPolygonNotFound = 3, EndPolygonNotFound = 4, TargetPolygonNotFound = 5, MoveAlongSurfaceFailed = 6,
        FindPathOverPolygonsFailed = 7, InitNavMeshQueryFailed = 8, FindStraightPathFailed = 9 })
    local function vecCheck(fn, i, v)
        if type(v) == 'userdata' and pcall(vecArg, v) then return vecArg(v) end
        argError(fn, i, 'Vec3', type(v))
    end
    local function navFlags(options) return (options and options.includeFlags) or 15 end
    -- AgentBounds (shapeType, halfExtents) i AreaCosts z opcji; brak – domyślne (nil → host)
    local function navBounds(options)
        local t = options and options.agentBounds
        if t == nil then return nil end
        return { t.shapeType or -1, t.halfExtents ~= nil and vecArg(t.halfExtents) or nil }
    end
    local function navCosts(options)
        local t = options and options.areaCosts
        if t == nil then return nil end
        return { ground = t.ground, water = t.water, door = t.door, pathgrid = t.pathgrid }
    end
    nearby.getObjectByFormId = function(formIdStr) return objectByFormId(formIdStr, K_LOCAL, 'getObjectByFormId') end
    nearby.findPath = function(source, destination, options)
        local tol, cps = 1, {}
        if options ~= nil then
            tol = options.destinationTolerance or 1
            if options.checkpoints ~= nil then
                for k, v in pairs(options.checkpoints) do
                    if k ~= #cps + 1 then error('checkpoints is not an array', 0) end
                    cps[#cps + 1] = vecArg(v)
                end
            end
        end
        local r = host('nearby.findPath', vecCheck('findPath', 1, source), vecCheck('findPath', 2, destination), navFlags(options), tol, cps,
            navBounds(options), navCosts(options))
        local path = {}
        for i, p in ipairs(r[2]) do path[i] = vec3(p) end
        return r[1], path
    end
    nearby.findRandomPointAroundCircle = function(position, maxRadius, options)
        local pos = vecCheck('findRandomPointAroundCircle', 1, position)
        if type(maxRadius) ~= 'number' then argError('findRandomPointAroundCircle', 2, 'number', type(maxRadius)) end
        local r = host('nearby.randomPoint', pos, maxRadius, navFlags(options), nil, nil, navBounds(options))
        return r and vec3(r) or nil
    end
    nearby.castNavigationRay = function(from, to, options)
        local r = host('nearby.navRay', vecCheck('castNavigationRay', 1, from), vecCheck('castNavigationRay', 2, to), navFlags(options), nil, nil, navBounds(options))
        return r and vec3(r) or nil
    end
    nearby.findNearestNavMeshPosition = function(position, options)
        local he = options and options.searchAreaHalfExtents
        local r = host('nearby.nearestNav', vecCheck('findNearestNavMeshPosition', 1, position), he and vecArg(he) or nil, navFlags(options), nil, nil,
            navBounds(options))
        return r and vec3(r) or nil
    end
    -- castRenderingRay / asyncCastRenderingRay (RenderingManager::castRay – przecięcie z geometrią widoczną:
    -- teren, obiekty, aktorzy, gracz; bez nieba, wody, efektów i roślinności)
    nearby.castRenderingRay = function(from, to, options)
        if not native.isProcessingInputEvents() then
            error('castRenderingRay can be used only in player scripts during processing of input events; '
                .. 'use asyncCastRenderingRay instead.', 2)
        end
        local ignore = options ~= nil and ignoreList(options) or {}
        return rayResult(host('nearby.castRenderingRay', vecArg(from), vecArg(to), ignore))
    end
    nearby.asyncCastRenderingRay = function(callback, from, to, options)
        if not native.isCallback(callback) then argError('asyncCastRenderingRay', 1, 'Callback', type(callback)) end
        local ignore = options ~= nil and ignoreList(options) or {}
        local f, t = vecArg(from), vecArg(to)
        native.addAction(function()
            native.queueCallback(callback, rayResult(host('nearby.castRenderingRay', f, t, ignore)))
        end, 'asyncCastRenderingRay')
    end
    nearby.castRay = function(from, to, options)
        local ignore, ctype, radius = {}, 15, 0
        if options ~= nil then
            ignore = ignoreList(options)
            ctype = options.collisionType or ctype
            radius = options.radius or 0
        end
        if radius > 0 and #ignore > 0 then
            error("Currently castRay doesn't support `ignore` when radius > 0", 2)
        end
        return rayResult(host('nearby.castRay', vecArg(from), vecArg(to), ignore, recordsM.toInt(ctype), radius))
    end
    return readOnly(setmetatable(nearby, {
        __index = function(_, key)
            local l = lists[key]
            if l then return liveList('nearby.' .. l, K_LOCAL, 'nearby.list', l) end
            return nil
        end,
        __pairs = function(t)
            local all = {}
            for k, v in next, t do all[k] = v end
            for k, l in pairs(lists) do all[k] = liveList('nearby.' .. l, K_LOCAL, 'nearby.list', l) end
            return next, all, nil
        end,
    }))
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.self (localscripts.cpp: SelfObject)
-- --------------------------------------------------------------------------------------------------------------
api._selfFields = {
    isActive = function(o)
        return function(self) return native.isActive(objectId(self)) end
    end,
    -- localscripts.cpp: self.object – zwykły obiekt (LObject) tego samego obiektu, np. do wysłania w zdarzeniu
    object = function(o) return newObject(objectId(o), K_LOCAL) end,
    -- self.controls (MWBase::LuaManager::ActorControls): zapis ustawia mChanged; silnik portu stosuje je w
    -- Actors::updateLuaControls (main.gd/mw_ai.gd → MWLuaRuntime.update_lua_controls)
    controls = function(o) return native.controls(objectId(o)) end,
    enableAI = function(o)
        return function(self, v)
            if type(v) ~= 'boolean' then argError('enableAI', 2, 'boolean', type(v)) end
            native.enableAI(objectId(self), v)
        end
    end,
    ATTACK_TYPE = function(o) return api._ATTACK_TYPE end,
    -- MechanicsManager::enableLuaAnimations: odtwarzanie animacji postaci przez _onPlayAnimation (animationcontroller.lua)
    _enableLuaAnimations = function(o)
        return function(self, v) host('anim.enableLua', objectId(self), v == true) end
    end,
}
api._ATTACK_TYPE = strictReadOnly({ NoAttack = 0, Any = 1, Chop = 2, Slash = 3, Thrust = 4 })
api._selfSetters = {}

-- AI (localscripts.cpp: _isFleeing, _getActiveAiPackage, _iterateAndFilterAiSequence, _startAi*) – na sekwencji AI
-- portu (MWAi.ai_state.packages); pakiet – tabela tylko do odczytu z polami AiPackage (type, target, sideWithTarget,
-- destPosition, distance, duration, idle, isRepeat).
local AI_IDLE = { 'idle2', 'idle3', 'idle4', 'idle5', 'idle6', 'idle7', 'idle8', 'idle9' }
local function aiPackage(p)
    local t = { type = p.type, sideWithTarget = p.sideWithTarget, destPosition = vec3(p.destPosition),
        distance = p.distance, duration = p.duration, isRepeat = p.isRepeat }
    if p.target ~= nil then t.target = wrap(p.target, K_LOCAL) end
    if p.idle ~= nil then
        local idle = {}
        for i, name in ipairs(AI_IDLE) do idle[name] = p.idle[i] or 0 end
        t.idle = idle
    end
    return readOnly(t)
end
local function selfMethod(f)
    return function(o) return function(self, ...) return f(objectId(self), ...) end end
end
api._selfFields._isFleeing = selfMethod(function(id)
    local fl = flagsOf(id)
    if fl then return math.floor(fl / 4) % 2 == 1 end
    return host('ai.isFleeing', id)
end)
api._selfFields._getActiveAiPackage = selfMethod(function(id)
    local l = host('ai.packages', id)
    if l == nil or l[1] == nil then return nil end
    return aiPackage(l[1])
end)
api._selfFields._iterateAndFilterAiSequence = selfMethod(function(id, callback)
    local l = host('ai.packages', id) or {}
    local keep = {}
    for i, p in ipairs(l) do
        local r = callback(aiPackage(p))
        keep[i] = r == nil or r == true -- 0.52: bez wyniku pakiet zostaje
    end
    host('ai.filter', id, keep)
end)
local function aiStart(kind, args)
    return selfMethod(function(id, ...) host('ai.start', id, kind, args(...)) end)
end
api._selfFields._startAiCombat = aiStart('combat', function(target, cancel)
    if not isKindOf('Actor', target, '_startAiCombat') then error('Combat target must be an actor', 0) end
    return { target = objectId(target), cancelOther = cancel } end)
api._selfFields._startAiPursue = aiStart('pursue', function(target, cancel)
    return { target = objectId(target), cancelOther = cancel } end)
api._selfFields._startAiFollow = aiStart('follow', function(target, cell, duration, dest, rep, cancel)
    return { target = objectId(target), cell = cell and rawget(cell, '__cellId') or nil, duration = duration,
        dest = vecArg(dest), isRepeat = rep, cancelOther = cancel } end)
api._selfFields._startAiEscort = aiStart('escort', function(target, cell, duration, dest, rep, cancel)
    return { target = objectId(target), cell = cell and rawget(cell, '__cellId') or nil, duration = duration,
        dest = vecArg(dest), isRepeat = rep, cancelOther = cancel } end)
api._selfFields._startAiWander = aiStart('wander', function(distance, duration, idle, rep, cancel)
    local l = {}
    for i = 1, #idle do l[i] = idle[i] end
    return { distance = distance, duration = duration, idle = l, isRepeat = rep, cancelOther = cancel } end)
api._selfFields._startAiTravel = aiStart('travel', function(dest, rep, cancel)
    return { dest = vecArg(dest), isRepeat = rep, cancelOther = cancel } end)

-- openmw.debug (debugbindings.cpp) – tryby rysowania i przełączniki konsoli portu (tgm, tai, tcl, togglescripts)
local function makeDebug()
    local d = {}
    -- MWRender::RenderMode
    d.RENDER_MODE = strictReadOnly({ CollisionDebug = 0, Wireframe = 1, Pathgrid = 2, Water = 3, Scene = 4,
        NavMesh = 5, ActorsPaths = 6, RecastMesh = 7 })
    d.toggleRenderMode = function(mode)
        if type(mode) ~= 'number' then error('bad argument #1 to toggleRenderMode (number expected)', 2) end
        native.addAction(function() host('debug.toggleRenderMode', mode) end, 'ToggleRenderModeAction')
    end
    d.toggleGodMode = function() host('debug.toggle', 'god') end
    d.isGodMode = function() return host('debug.state', 'god') end
    d.toggleAI = function() host('debug.toggle', 'ai') end
    d.isAIEnabled = function() return host('debug.state', 'ai') end
    d.toggleCollision = function() host('debug.toggle', 'collision') end
    d.isCollisionEnabled = function() return host('debug.state', 'collision') end
    d.toggleMWScript = function() host('debug.toggle', 'mwscript') end
    d.isMWScriptEnabled = function() return host('debug.state', 'mwscript') end
    -- Settings::NavMeshRenderMode; RenderingManager::setNavMeshMode (akcja opóźniona)
    d.NAV_MESH_RENDER_MODE = strictReadOnly({ AreaType = 0, UpdateFrequency = 1 })
    d.setNavMeshRenderMode = function(mode)
        if mode ~= 0 and mode ~= 1 then error('bad argument #1 to setNavMeshRenderMode (NavMeshRenderMode expected)', 2) end
        native.addAction(function() host('debug.navMeshMode', mode) end, 'SetNavMeshModeAction')
    end
    -- LuaManager::reloadAllScripts: przeładowanie wszystkich skryptów po bieżącej klatce (po akcjach opóźnionych)
    -- wspólna ścieżka z klawiszem zrzutu ekranu (akcja opóźniona)
    d.takeScreenshot = function() native.addAction(function() host('debug.takeScreenshot') end, 'TakeScreenshotAction') end
    d.reloadLua = function() host('debug.reloadLua') end
    -- PostProcessor::triggerShaderReload / mEnableLiveReload (akcje opóźnione)
    d.triggerShaderReload = function()
        native.addAction(function() host('debug.shaderReload') end, 'TriggerShaderReloadAction')
    end
    d.setShaderHotReloadEnabled = function(value)
        if type(value) ~= 'boolean' then error('bad argument #1 to setShaderHotReloadEnabled (boolean expected, got ' .. type(value) .. ')', 2) end
        native.addAction(function() host('debug.shaderHotReload', value) end, 'SetShaderHotReloadAction')
    end
    return readOnly(d)
end

-- --------------------------------------------------------------------------------------------------------------
-- pakiety kontekstów
-- --------------------------------------------------------------------------------------------------------------
-- openmw.menu (menuscripts.cpp: initMenuPackage)
local function makeMenu()
    local menu = {}
    -- MWBase::StateManager::State
    menu.STATE = strictReadOnly({ NoGame = 0, Ended = 1, Running = 2 })
    local function str(fn, i, v) if type(v) ~= 'string' then argError(fn, i, 'string', type(v)) end; return v end
    menu.getState = function() return host('menu.state') end
    menu.newGame = function(options) host('menu.newGame', type(options) == 'table' and options.bypass == true) end
    menu.loadGame = function(dir, slotName)
        local e = host('menu.loadGame', str('loadGame', 1, dir), str('loadGame', 2, slotName))
        if e then error(e, 0) end
    end
    menu.deleteGame = function(dir, slotName)
        local e = host('menu.deleteGame', str('deleteGame', 1, dir), str('deleteGame', 2, slotName))
        if e then error(e, 0) end
    end
    menu.getCurrentSaveDir = function() return host('menu.currentSaveDir') end
    menu.saveGame = function(description, slotName)
        str('saveGame', 1, description)
        if not native.isSynchronizedUpdateRunning() then
            error('menu.saveGame can only be used during engine or event handler processing', 0)
        end
        host('menu.saveGame', description, slotName)
    end
    menu.getSaves = function(dir)
        local s = host('menu.saves', str('getSaves', 1, dir))
        if s == nil then error('Saves not found: ' .. dir, 0) end
        return s
    end
    menu.getAllSaves = function() return host('menu.allSaves') or {} end
    menu.quit = function() host('game.quit') end
    return readOnly(menu)
end

local typesPkg = makeTypes()
local globalCore = makeCore('global')
local localCore = makeCore('local')
local menuCore = makeCore('menu')
local worldPkg = makeWorld()
local nearbyPkg = makeNearby()
local menuPkg = makeMenu()
local ambientPkg = soundM.ambient()
local debugPkg = makeDebug()

-- onNewExterior: obiekt komórki dla zdarzenia silnika (GlobalScripts::newExterior)
function api.cellObject(id) return makeCell(id, K_GLOBAL) end

-- kontekst LOAD (luabindings.cpp initLoadPackages): openmw.core i openmw.content; openmw.storage – w C++
function api.loadPackages()
    return {
        ['openmw.core'] = menuCore,
        ['openmw.content'] = contentM.package(),
    }
end
-- po skryptach LOAD: rekordy w pamięci podręcznej mogły się zmienić
function api.contentLoaded()
    for k in pairs(recordCache) do recordCache[k] = nil end
    host('content.loaded')
end

function api.globalPackages()
    return {
        ['openmw.core'] = globalCore,
        ['openmw.types'] = typesPkg,
        ['openmw.world'] = worldPkg,
        ['openmw.storage'] = native.storage['global'],
    }
end

-- openmw.postprocessing (postprocessingbindings.cpp): techniki .omwfx (MWPostprocessing/MWPostFX portu). Włączanie,
-- wyłączanie i uniformy – akcje opóźnione (LuaManager::addAction), isEnabled uwzględnia akcję w kolejce.
local postprocessingPkg
do
    local function localized(str)
        if type(str) ~= 'string' then return '' end
        return (string.gsub(str, '#{([%w_]+):([^}]+)}', function(ctx, key)
            local ok, f = pcall(native.l10n, ctx)
            if ok and f ~= nil then                          -- l10n(kontekst): obiekt wywoływalny
                local ok2, v = pcall(f, key)
                if ok2 and type(v) == 'string' then return v end
            end
            return key
        end))
    end
    local ShaderMT = {}
    local methods = {}
    local function shaderObj(d) return setmetatable({ _d = d, _q = 0 }, ShaderMT) end
    ShaderMT.__index = function(s, k)
        local d = rawget(s, '_d')
        if k == 'name' or k == 'description' or k == 'author' or k == 'version' then return localized(d[k]) end
        return methods[k]
    end
    ShaderMT.__newindex = function() error('Shader is read-only', 2) end
    ShaderMT.__tostring = function(s) return 'Shader(' .. rawget(s, '_d').name .. ', ' .. rawget(s, '_d').file .. ')' end
    local function check(s, fn)
        if getmetatable(s) ~= ShaderMT then error('bad argument #1 to ' .. fn .. ' (Shader expected)', 3) end
        return rawget(s, '_d').id
    end
    function methods.enable(self, pos)
        local id = check(self, 'enable')
        if pos ~= nil and type(pos) ~= 'number' then argError('enable', 2, 'number', type(pos)) end
        rawset(self, '_q', 1)
        native.addAction(function()
            rawset(self, '_q', 0)
            if not host('pp.enable', id, pos and recordsM.toInt(pos) or nil) then
                error("Failed enabling shader '" .. rawget(self, '_d').name .. "'")
            end
        end, 'EnableShaderAction')
    end
    function methods.disable(self)
        local id = check(self, 'disable')
        rawset(self, '_q', 2)
        native.addAction(function()
            rawset(self, '_q', 0)
            if not host('pp.disable', id) then
                error("Failed disabling shader '" .. rawget(self, '_d').name .. "'")
            end
        end, 'DisableShaderAction')
    end
    function methods.isEnabled(self)
        local id = check(self, 'isEnabled')
        local q = rawget(self, '_q')
        if q == 1 then return true elseif q == 2 then return false end
        return host('pp.isEnabled', id) == true
    end
    local function setter(fn, ty, conv)
        methods[fn] = function(self, name, value)
            local id = check(self, fn)
            if type(name) ~= 'string' then argError(fn, 2, 'string', type(name)) end
            local v = conv(value, fn)
            native.addAction(function() host('pp.setUniform', id, name, ty, v) end, 'SetUniformShaderAction')
        end
    end
    local function num(v, fn)
        if type(v) ~= 'number' then argError(fn, 3, 'number', type(v)) end
        return v
    end
    local function vec(n)
        return function(v, fn)
            local ok = type(v) == 'userdata' or type(v) == 'table'
            local r = ok and { v.x, v.y, n >= 3 and v.z or nil, n >= 4 and v.w or nil } or nil
            if r == nil or r[1] == nil or r[2] == nil or (n >= 3 and r[3] == nil) or (n >= 4 and r[4] == nil) then
                argError(fn, 3, 'Vector' .. n, type(v))
            end
            return r
        end
    end
    setter('setBool', 'bool', function(v, fn)
        if type(v) ~= 'boolean' then argError(fn, 3, 'boolean', type(v)) end
        return v
    end)
    setter('setInt', 'int', function(v, fn) return recordsM.toInt(num(v, fn)) end)
    setter('setFloat', 'float', num)
    setter('setVector2', 'vec2', vec(2))
    setter('setVector3', 'vec3', vec(3))
    setter('setVector4', 'vec4', vec(4))
    local function arraySetter(fn, ty, conv)
        methods[fn] = function(self, name, t)
            local id = check(self, fn)
            local size = host('pp.uniformSize', id, name)
            if type(t) ~= 'table' then argError(fn, 3, 'table', type(t)) end
            if size == nil then error("Failed setting uniform array '" .. tostring(name) .. "'", 0) end
            if #t ~= size then
                error(string.format('Mismatching uniform array size, got %d expected %d', #t, size), 0)
            end
            local vals = {}
            for i = 1, size do
                local ok, v = pcall(conv, t[i], fn)
                if not ok then error('Invalid type for uniform array', 0) end
                vals[i] = v
            end
            native.addAction(function() host('pp.setUniform', id, name, ty, vals) end, 'SetUniformShaderAction')
        end
    end
    arraySetter('setFloatArray', 'float', num)
    arraySetter('setIntArray', 'int', function(v, fn) return recordsM.toInt(num(v, fn)) end)
    arraySetter('setVector2Array', 'vec2', vec(2))
    arraySetter('setVector3Array', 'vec3', vec(3))
    arraySetter('setVector4Array', 'vec4', vec(4))
    postprocessingPkg = readOnly({
        load = function(name)
            if type(name) ~= 'string' then argError('load', 1, 'string', type(name)) end
            local d = host('pp.load', name)
            if d == nil then error(string.format("Failed loading shader '%s'", name), 0) end
            return shaderObj(d)
        end,
        getChain = function()
            local out = {}
            for i, d in ipairs(host('pp.chain') or {}) do out[i] = shaderObj(d) end
            return out
        end,
    })
end

-- initLocalPackages; gracz dodatkowo initPlayerPackages (ambient, input, ui, storage gracza)
function api.localPackages(id, player)
    infoCache[id] = nil
    staticById[id] = nil
    luaIds[id] = nil
    local pkgs = {
        ['openmw.core'] = localCore,
        ['openmw.types'] = typesPkg,
        ['openmw.nearby'] = nearbyPkg,
        ['openmw.storage'] = native.storage['local'],
        ['openmw.animation'] = animationM.package(),
    }
    if player then
        pkgs['openmw.camera'] = cameraM.package()
        pkgs['openmw.ambient'] = ambientPkg
        pkgs['openmw.input'] = native.input.player
        pkgs['openmw.ui'] = uiM.package(false)
        pkgs['openmw.storage'] = native.storage['player']
        pkgs['openmw.debug'] = debugPkg
        pkgs['openmw.postprocessing'] = postprocessingPkg
    end
    return pkgs
end

-- initMenuPackages
function api.menuPackages()
    return {
        ['openmw.core'] = menuCore,
        ['openmw.ambient'] = ambientPkg,
        ['openmw.ui'] = uiM.package(true),
        ['openmw.menu'] = menuPkg,
        ['openmw.input'] = native.input.menu,
        ['openmw.storage'] = native.storage['menu'],
    }
end

function api.uiDispatch(node, name, arg)
    return uiM.dispatch(node, name, arg)
end

function api.settingsPages()
    return uiM.settingsPagesInfo()
end

-- Fragment kodu w kontekście globalnym albo lokalnym (testy regresji, porównania MCP).
function api.runSnippet(code, selfId)
    api.invalidate()
    local pkgs
    if selfId == '\1menu' then
        pkgs = api.menuPackages()
    elseif selfId == '' then
        pkgs = api.globalPackages()
    else
        pkgs = api.localPackages(selfId, selfId == native.playerId())
        pkgs['openmw.self'] = newObject(selfId, K_SELF)
        -- interfejsy skryptów obiektu (ScriptsContainer::callInterface) – tylko dla fragmentów testowych
        pkgs['openmw.interfaces'] = setmetatable({}, { __index = function(_, iname)
            return setmetatable({}, { __index = function(_, fname)
                return function(a, b) return native.callInterface(selfId, iname, fname, a, b) end
            end })
        end })
    end
    pkgs['openmw.util'] = util
    local env = native.newSandboxEnv()
    for _, name in ipairs({ 'coroutine', 'math', 'string', 'table', 'utf8', 'os' }) do pkgs[name] = env[name] end
    env.require = function(name)
        local p = pkgs[name]
        if p == nil then error('Package not found: ' .. tostring(name), 2) end
        return p
    end
    return native.runInEnv(code, env)
end

function api.clear()
    cellCache = setmetatable({}, { __mode = 'v' })
    statsM.clear()
    uiM.clearGame()
end

return api
