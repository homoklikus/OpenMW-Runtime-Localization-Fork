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
local API_REVISION = 129 -- OPENMW_LUA_API_REVISION z CMakeLists.txt OpenMW 0.51.0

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
moduleCtx.names = { MAGIC_EFFECT_NAMES = MAGIC_EFFECT_NAMES, MAGIC_EFFECT_INDEX = MAGIC_EFFECT_INDEX,
    MAGIC_EFFECT_GMST = MAGIC_EFFECT_GMST }
local recordsM = loadModule('mwport.records')
moduleCtx.records = recordsM
local contentM = loadModule('mwport.content')
-- magazyn rekordów tylko do odczytu (addRecordFunctionBinding: records – #, [i], [id], ipairs/pairs; record(id))
local function luaRecordStore(tname, keyOf, luaIdOf)
    local file = recordsM.TYPES[tname].file
    local function ids() return host('records.ids', file) or {} end
    local function rec(key)
        if key == nil then return nil end
        local raw = host('records.raw', file, key)
        return raw and recordsM.readOnlyRecord(tname, luaIdOf(key), raw) or nil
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
        if staticById[id] == nil then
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
function api.invalidate()
    infoCache = {}
end
local function invalidateObject(id) infoCache[id] = nil end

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
local function luaObjectId(sid)
    local file, n = string.match(sid, '^(.+)#(%d+)$')
    if file == nil then return sid end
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
objGetters.owner = function(o)
    local i = info(o)
    return readOnly({ recordId = i.ownerRecordId, factionId = i.ownerFactionId,
        factionRank = i.ownerFactionId and ((i.ownerFactionRank or 0) + 1) or nil })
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
        error('Can\'t remove ' .. tostring(countToRemove) .. ' of ' .. tostring(current) .. ' items', 3)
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
    local id = objectId(o)
    native.addAction(function() host('obj.setScale', id, scale) end, 'SetScaleAction')
end

globalOnly.addScript = true
objMethods.addScript = function(o, path, initData)
    local sid = native.findScriptId(path)
    if sid == nil then error('Unknown script: ' .. tostring(path), 2) end
    if not native.isCustomScript(sid) then
        error('Script without CUSTOM tag can not be added dynamically: ' .. tostring(path), 2)
    end
    if info(o).type == 'Static' then
        error('Attaching scripts to Static is not allowed: ' .. tostring(path), 2)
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
    if sid == nil then error('Unknown script: ' .. tostring(path), 2) end
    if not native.hasScript(objectId(o), sid) then
        error('Script is not attached: ' .. tostring(path), 2)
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
    local delayed = removeFn(o, count)
    local id = objectId(o)
    native.addAction(function()
        host('obj.moveIntoApply', id, destId, count)
        if delayed then delayed() end
    end, 'MoveIntoAction')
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
    if cellId == nil then error('cell not found: ' .. tostring(cellOrName), 2) end
    local i = info(o)
    if i.count == 0 then
        error('Object is either removed or already in the process of teleporting', 2)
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
    error('sol: cannot write to a readonly property or a non-existent key \'' .. tostring(key) .. '\'', 2)
end
objMeta.__tostring = function(o)
    local i = host('obj.info', objectId(o))
    if i == nil then return 'object' .. luaObjectId(objectId(o)) .. ' (not found)' end
    return (i.deleted and 'deleted object' or 'object') .. luaObjectId(objectId(o)) .. ' (' .. i.type .. ', "' .. i.recordId .. '")'
end
native.setObjectMeta(objMeta)

-- ObjectList: indeks 1..n, # , pairs/ipairs (ipairsForArray)
local listMeta = {}
local function listIter(l, i)
    i = i + 1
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
    if typ ~= nil then
        for name, t in pairs(typePackages) do
            if t == typ then tname = name end
        end
        if tname == nil or not INV_TYPE_MASK[tname] then
            error('Incorrect type argument in inventory:getAll: ' .. tostring(typ), 2)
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
    waterLevel = function(c) return c.__info.waterLevel end,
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
Cell.__tostring = function(c) return 'Cell{' .. tostring(c.__info.name ~= '' and c.__info.name or c.__info.id) .. '}' end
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
    if typ ~= nil then
        for name, t in pairs(typePackages) do
            if t == typ then tname = name end
        end
        if tname == nil then error('Incorrect type argument in cell:getAll: ' .. tostring(typ), 2) end
    end
    return objList(host('cell.objects', rawget(c, '__cellId'), tname), rawget(c, '__kind'))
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
    r = readOnly(d)
    byType[rid] = r
    return r
end

local function recordStore(tname)
    -- usertype magazynu (recordstore.hpp: tablica tylko do odczytu – #, [i], [id], ipairs/pairs)
    local ids = nil
    local function load()
        if ids == nil then ids = host('record.ids', tname) or {} end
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

local function checkType(tname, o, fn)
    if not isObject(o) then argError(fn, 1, 'GameObject', type(o)) end
    local i = sinfo(o)
    if not ancestorsOf(i.type)[tname] then
        error(tostring(o) .. ' is not ' .. tname, 3)
    end
    return i
end

-- typy z createRecordDraft/world.createRecord (worldbindings.cpp) obsługiwane przez records.lua
local CREATABLE = { Activator = true, Book = true, Door = true, Light = true, Miscellaneous = true, Potion = true,
    Probe = true, Static = true, Spell = true, Enchantment = true }
local function addRecordAccess(t, tname)
    if recordsM.TYPES[tname] ~= nil and recordsM.TYPES[tname].object ~= nil then
        -- typy z pełnym układem pól (records.lua): Activator, Book, Door, Ingredient, Light, Miscellaneous, Potion,
        -- Probe, Static
        local records, byId = luaRecordStore(tname, lowerKey, sameKey)
        t.record = function(objOrId)
            if isObject(objOrId) then
                local i = checkType(tname, objOrId, 'record')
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
            local i = checkType(tname, objOrId, 'record')
            return makeRecord(i.type == 'Player' and 'NPC' or tname, i.recordId)
        end
        if type(objOrId) ~= 'string' then argError('record', 1, 'GameObject or string', type(objOrId)) end
        return makeRecord(tname, string.lower(objOrId))
    end
    t.records = recordStore(tname)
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
    if line == '' then line = gmstStr(MAGIC_EFFECT_GMST[idx + 1]) end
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
    host('magic.modifyBase', id, idx, arg, math.floor(value) - math.floor(cur and cur[1] or 0))
end
function ActorActiveEffects.modify(self, value, idStr, argStr)
    checkModify(self)
    if type(value) ~= 'number' then argError('modify', 2, 'number', type(value)) end
    local idx, arg = effectKey(idStr, argStr, 'modify')
    host('magic.modifyBase', objectId(rawget(self, 'obj')), idx, arg, math.floor(value))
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
    T.getEncumbrance = function(o) checkType('Actor', o, 'getEncumbrance'); return host('actorx.encumbrance', objectId(o)) end
    T.getCapacity = function(o) checkType('Actor', o, 'getCapacity'); return host('actorx.capacity', objectId(o)) end
    T.getBarterGold = function(o) checkType('Actor', o, 'getBarterGold'); return host('actorx.barterGold', objectId(o)) end
    T.setBarterGold = function(o, gold)
        checkType('Actor', o, 'setBarterGold')
        if type(gold) ~= 'number' then argError('setBarterGold', 2, 'number', type(gold)) end
        if gold < 0 then error('Barter gold must be positive', 2) end
        if not (objectKind(o) == K_GLOBAL or objectKind(o) == K_SELF) then
            error('Can only be used in global scripts or in local scripts on self.', 2)
        end
        local id, g = objectId(o), math.floor(gold)
        native.addAction(function() host('actorx.setBarterGold', id, g) end, 'setBarterGold')
    end
    T.getWalkSpeed = function(o) checkType('Actor', o, 'getWalkSpeed'); return host('actorx.speed', objectId(o), 'walk') end
    T.getRunSpeed = function(o) checkType('Actor', o, 'getRunSpeed'); return host('actorx.speed', objectId(o), 'run') end
    T.getCurrentSpeed = function(o) checkType('Actor', o, 'getCurrentSpeed'); return host('actorx.speed', objectId(o), 'current') end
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
    T.STANCE = strictReadOnly(STANCE)
    T.inventory = function(o)
        checkType('Actor', o, 'inventory')
        return makeInventory(o)
    end
    T.getEquipment = function(o, slot)
        checkType('Actor', o, 'getEquipment')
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
        checkType('Actor', o, 'hasEquipped')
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
        checkType('Actor', o, 'getStance')
        return host('actor.stance', objectId(o))
    end
    T.stance = T.getStance
    -- types/actor.cpp setStance(SelfObject, stance): tylko self; Nothing/Weapon/Spell, magia wymaga wybranego
    -- czaru albo przedmiotu, przygotowanie ataku przerwane, trwający atak – bez zmiany
    T.setStance = function(o, stance)
        if not isObject(o) or objectKind(o) ~= K_SELF then argError('setStance', 1, 'SelfObject', type(o)) end
        if type(stance) ~= 'number' then argError('setStance', 2, 'number', type(stance)) end
        host('actor.setStance', objectId(o), stance)
    end
    -- types/actor.cpp _onHit(SelfObject, opcje): Class::onHit w akcji (obrażenia po pancerzu z combat/local.lua)
    T._onHit = function(o, options)
        if not isObject(o) or objectKind(o) ~= K_SELF then argError('_onHit', 1, 'SelfObject', type(o)) end
        local dmg = {}
        if options.damage ~= nil then
            for k, v in pairs(options.damage) do
                if type(v) ~= 'number' or v ~= v or v == math.huge or v == -math.huge then
                    error('Value is not a finite number', 2)
                end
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
    T.isDead = function(o)
        checkType('Actor', o, 'isDead')
        return host('actor.isDead', objectId(o))
    end
    T.isDeathFinished = function(o)
        checkType('Actor', o, 'isDeathFinished')
        return host('actor.isDeathFinished', objectId(o))
    end
    T.canMove = function(o)
        checkType('Actor', o, 'canMove')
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
        checkType('Actor', o, 'isInActorsProcessingRange')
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
    Item.getEnchantmentCharge = function(o) return host('item.enchantmentCharge', objectId(o)) end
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
        checkType('Lockable', o, 'isLocked')
        return host('lockable.isLocked', objectId(o))
    end
    Lockable.getLockLevel = function(o)
        checkType('Lockable', o, 'getLockLevel')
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
        host('npcx.setDisposition', objectId(o), math.floor(value), false)
    end
    NPC.modifyBaseDisposition = function(o, player, value)
        onlySelf(o); needPlayer(player); checkType('NPC', o, 'modifyBaseDisposition')
        host('npcx.setDisposition', objectId(o), math.floor(value), true)
    end
    local function facId(f)
        if type(f) ~= 'string' then error('bad argument: faction id expected', 3) end
        local id = string.lower(f)
        if not host('npcx.factionExists', id) then error("Faction '" .. f .. "' does not exist", 3) end
        return id
    end
    NPC.setFactionRank = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'setFactionRank')
        local r = host('npcx.setFactionRank', objectId(o), facId(faction), math.floor(value), false)
        if type(r) == 'string' then error(r, 2) end
    end
    NPC.modifyFactionRank = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'modifyFactionRank')
        if value == 0 then return end
        if type(faction) ~= 'string' or not host('npcx.factionExists', string.lower(faction)) then return end
        local r = host('npcx.setFactionRank', objectId(o), string.lower(faction), math.floor(value), true)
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
        host('npcx.setReputation', objectId(o), facId(faction), math.floor(value), false)
    end
    NPC.modifyFactionReputation = function(o, faction, value)
        onlySelf(o); checkType('NPC', o, 'modifyFactionReputation')
        host('npcx.setReputation', objectId(o), facId(faction), math.floor(value), true)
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
        checkPlayer(o, 'isCharGenFinished')
        return host('player.isCharGenFinished')
    end
    Player.sendMenuEvent = function(o, eventName, eventData)
        checkPlayer(o, 'sendMenuEvent')
        native.sendMenuEvent(eventName, eventData)
    end
    Player.getCrimeLevel = function(o)
        checkPlayer(o, 'getCrimeLevel')
        return host('player.crimeLevel')
    end
    Player.isTeleportingEnabled = function(o)
        checkPlayer(o, 'isTeleportingEnabled')
        return host('player.isTeleportingEnabled')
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
        return host('player.commitCrime', victim ~= nil and objectId(victim) or nil, math.floor(ctype),
            string.lower(faction), math.floor(arg or 0), victimAware == true)
    end
    Player.CONTROL_SWITCH = strictReadOnly({ Controls = 'playercontrols', Fighting = 'playerfighting',
        Jumping = 'playerjumping', Looking = 'playerlooking', Magic = 'playermagic', ViewMode = 'playerviewswitch',
        VanityMode = 'vanitymode' })
    Player.getControlSwitch = function(o, key)
        checkPlayer(o, 'getControlSwitch')
        return host('input.getControlSwitch', key)
    end
    Player.setControlSwitch = function(o, key, v)
        if not (isObject(o) and objectKind(o) ~= K_LOCAL) then
            error('Only player and global scripts can toggle control switches.', 2)
        end
        host('input.setControlSwitch', key, v)
    end

    for _, tname in ipairs({ 'Armor', 'Book', 'Clothing', 'Ingredient', 'Light', 'Miscellaneous', 'Potion', 'Weapon',
        'Apparatus', 'Lockpick', 'Probe', 'Repair' }) do
        local t = newType(tname)
        t.baseType = Item
        addRecordAccess(t, tname)
    end
    types.Armor.TYPE = strictReadOnly({ Helmet = 0, Cuirass = 1, LPauldron = 2, RPauldron = 3, Greaves = 4, Boots = 5,
        LGauntlet = 6, RGauntlet = 7, Shield = 8, LBracer = 9, RBracer = 10 })
    types.Clothing.TYPE = strictReadOnly({ Pants = 0, Shoes = 1, Shirt = 2, Belt = 3, Robe = 4, RGlove = 5,
        LGlove = 6, Skirt = 7, Ring = 8, Amulet = 9 })
    -- ESM::Apparatus::AppaType
    types.Apparatus.TYPE = strictReadOnly({ MortarPestle = 0, Alembic = 1, Calcinator = 2, Retort = 3 })
    -- types.Book.SKILL (przestarzałe w OpenMW, nadal obecne): identyfikator umiejętności → ten sam identyfikator
    do
        local sk = {}
        for _, n in ipairs({ 'block', 'armorer', 'mediumarmor', 'heavyarmor', 'bluntweapon', 'longblade', 'axe', 'spear',
            'athletics', 'enchant', 'destruction', 'alteration', 'illusion', 'conjuration', 'mysticism', 'restoration',
            'alchemy', 'unarmored', 'security', 'sneak', 'acrobatics', 'lightarmor', 'shortblade', 'marksman',
            'mercantile', 'speechcraft', 'handtohand' }) do sk[n] = n end
        types.Book.SKILL = strictReadOnly(sk)
    end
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
        host('door.activateDoor', objectId(o), openState == nil and -1 or (openState and 1 or 2))
    end
    types.Door.isTeleport = function(o)
        checkType('Door', o, 'isTeleport')
        return host('door.isTeleport', objectId(o))
    end
    for _, tname in ipairs({ 'Activator', 'Static' }) do
        local t = newType(tname)
        addRecordAccess(t, tname)
    end
    -- types/levelledlist.cpp: LevelledCreature (CreatureLevList). Rekordów nie buforujemy – AddToLevCreature /
    -- RemoveFromLevCreature podmieniają listę (ESMStore::overrideRecord), a record() w OpenMW zwraca bieżący rekord.
    local LevItemMT = {
        __index = function(it, k) return rawget(it, '_f')[k] end,
        __newindex = function() error('ESM3_LevelledListItem is read-only', 2) end,
        __tostring = function(it)
            local f = rawget(it, '_f')
            return 'ESM3_LevelledListItem["' .. f.id .. '", ' .. tostring(f.level) .. ']'
        end,
    }
    local LevListMT = {}
    local LEVLIST_FIELDS = { id = true, chanceNone = true, calculateFromAllLevels = true }
    LevListMT.__index = function(r, k)
        local f = rawget(r, '_f')
        if LEVLIST_FIELDS[k] then return f[k] end
        if k == 'creatures' then
            local res = {}
            for i, it in ipairs(f.creatures) do res[i] = setmetatable({ _f = it }, LevItemMT) end
            return res
        end
        if k == 'getRandomId' then
            return function(self, level)
                if type(self) ~= 'table' or getmetatable(self) ~= LevListMT then argError('getRandomId', 1, 'ESM3_CreatureLevelledList', type(self)) end
                if type(level) ~= 'number' then argError('getRandomId', 2, 'number', type(level)) end
                return host('levc.randomId', rawget(self, '_f').id, math.floor(level))
            end
        end
        return nil
    end
    LevListMT.__newindex = function() error('ESM3_CreatureLevelledList is read-only', 2) end
    LevListMT.__tostring = function(r) return 'ESM3_CreatureLevelledList["' .. rawget(r, '_f').id .. '"]' end
    local function levRecord(id)
        local d = host('record.get', 'LevelledCreature', id)
        if d == nil then return nil end
        return setmetatable({ _f = d }, LevListMT)
    end
    local LevC = newType('LevelledCreature')
    LevC.record = function(objOrId)
        if isObject(objOrId) then
            local i = checkType('LevelledCreature', objOrId, 'record')
            return levRecord(i.recordId)
        end
        if type(objOrId) ~= 'string' then argError('record', 1, 'GameObject or string', type(objOrId)) end
        return levRecord(string.lower(objOrId))
    end
    do
        local ids = nil
        local function load()
            if ids == nil then ids = host('record.ids', 'LevelledCreature') or {} end
            return ids
        end
        local proxy
        proxy = native.newProxy({
            len = function() return #load() end,
            index = function(k)
                if type(k) == 'number' then
                    local id = load()[k]
                    return id and levRecord(id) or nil
                elseif type(k) == 'string' then
                    return levRecord(string.lower(k))
                end
            end,
            pairs = function()
                local l = load()
                return function(_, i)
                    i = i + 1
                    if l[i] ~= nil then return i, levRecord(l[i]) end
                end, proxy, 0
            end,
            tostring = function() return '{' .. #load() .. ' LevelledCreature records}' end,
        })
        LevC.records = proxy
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
        t.record = function(objOrId)
            if isObject(objOrId) then checkType(tname, objOrId, 'record') end
            return nil
        end
        t.records = emptyStore
    end
    for _, fn in ipairs({ 'isTeleport', 'destCell', 'destPosition', 'destRotation' }) do
        types.ESM4Door[fn] = function(o) checkType('ESM4Door', o, fn) end
    end
    for name, t in pairs(types) do types[name] = readOnly(t) end
    -- obiekty zwracają w `type` te same (tylko do odczytu) tabele
    for name, t in pairs(types) do typePackages[name] = t end
    return readOnly(types)
end

-- --------------------------------------------------------------------------------------------------------------
-- openmw.core (corebindings.cpp)
-- --------------------------------------------------------------------------------------------------------------
-- magicbindings.cpp initCoreMagicBindings: stałe (RANGE, SPELL_TYPE, ENCHANTMENT_TYPE, EFFECT_TYPE) i magazyny
-- rekordów czarów, zaklęć i efektów (spells/enchantments/effects – records.lua, magictypebindings.cpp).
local coreMagicPkg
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
            if made[n] == nil then made[n] = makeInfo(infos[n]) end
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
            tostring = function() return '{' .. #infos .. ' ESM3_Dialogue[' .. dq(raw.name) .. '] info elements}' end,
        })
        local questName
        if raw.type == 'journal' then
            for _, i in ipairs(infos) do
                if i.quest == 'name' then questName = i.text or ''; break end
            end
        end
        d = roTable({ id = raw.key, name = raw.name, questName = questName, infos = infoList },
            'ESM3_Dialogue[' .. dq(raw.name) .. ']')
        cache[key] = d
        return d
    end
    local pkg = {}
    for ti, tkey in ipairs(TYPE_KEYS) do
        local typeIdx = ti - 1
        local store
        local function ids() return host('dialogue.ids', tkey) or {} end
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
                    local ok = false
                    for _, x in ipairs(ids()) do if x == key then ok = true break end end
                    return ok and d or nil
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
        core.sound = soundM.coreSound()
    else
        core.sendGlobalEvent = function(eventName, eventData)
            if host('menu.state') == 0 then error("Can't send global events when no game is loaded", 2) end
            native.sendGlobalEvent(eventName, eventData)
        end
    end
    core.stats = coreStatsPkg
    core.magic = coreMagicPkg
    core.dialogue = coreDialoguePkg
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
        return native.formIdText(math.floor(index), i - 1)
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
local function makeWorld()
    local world = {}
    local worldMeta = {}
    worldMeta.__index = function(_, key)
        if key == 'activeActors' then return objList(host('world.activeActors'), K_GLOBAL) end
        if key == 'players' then return objList({ native.playerId() }, K_GLOBAL) end
        if key == 'cells' then
            local ids = host('cell.all')
            local res = {}
            for i, id in ipairs(ids) do res[i] = makeCell(id, K_GLOBAL) end
            return res
        end
        return nil
    end
    world.getCellByName = function(name)
        local id = host('cell.byName', name)
        if id == nil then error('cell not found: ' .. tostring(name), 2) end
        return makeCell(id, K_GLOBAL)
    end
    world.getCellById = function(id)
        local cid = host('cell.byId', id)
        if cid == nil then error('cell not found: ' .. tostring(id), 2) end
        return makeCell(cid, K_GLOBAL)
    end
    world.getExteriorCell = function(x, y, worldSpace)
        local id = host('cell.exterior', x, y, worldSpace)
        return makeCell(id, K_GLOBAL)
    end
    world.getSimulationTime = function() return native.simulationTime() end
    world.getSimulationTimeScale = function() return host('time.simulationTimeScale') end
    world.setSimulationTimeScale = function(scale) host('time.setSimulationTimeScale', scale) end
    world.getGameTime = function() return native.gameTime() end
    world.getGameTimeScale = function() return host('time.gameTimeScale') end
    world.setGameTimeScale = function(scale) host('time.setGameTimeScale', scale) end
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
    world.getPausedTags = function() return host('time.pausedTags') or {} end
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
        native.addAction(function() host('vfx.remove', tostring(vfxId)) end, 'openmw.vfx.remove')
    end
    world.vfx = readOnly(vfx)
    -- World::createRecord (ESMStore::insert): nowy rekord z identyfikatorem generowanym, zapisywany z grą
    world.createRecord = function(rec)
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
    world.createObject = function(recordId, count)
        if type(recordId) ~= 'string' then argError('createObject', 1, 'string', type(recordId)) end
        if count ~= nil and (type(count) ~= 'number' or count < 1) then error('Invalid count', 2) end
        local id = host('world.createObject', string.lower(recordId), count or 1)
        return wrap(id, K_GLOBAL)
    end
    -- MWScriptVariables: odczyt i zapis zmiennych globalnych MWScript (zapis nieistniejącej – błąd)
    local globalsProxy = setmetatable({}, {
        __index = function(_, name)
            if not host('mwscript.hasGlobal', name) then return nil end
            return host('mwscript.getGlobal', name)
        end,
        __newindex = function(_, name, value)
            if not host('mwscript.hasGlobal', name) then
                error('No variable "' .. tostring(name) .. '" in GlobalVariables', 2)
            end
            host('mwscript.setGlobal', name, value)
        end,
    })
    world.mwscript = readOnly({
        getGlobalVariables = function(player) return globalsProxy end,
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
    local function navFlags(options) return (options and options.includeFlags) or 15 end
    -- AgentBounds (shapeType, halfExtents) i AreaCosts z opcji; brak – domyślne (nil → host)
    local function navBounds(options)
        local t = options and options.agentBounds
        if t == nil then return nil end
        return { t.shapeType, t.halfExtents ~= nil and vecArg(t.halfExtents) or nil }
    end
    local function navCosts(options)
        local t = options and options.areaCosts
        if t == nil then return nil end
        return { ground = t.ground, water = t.water, door = t.door, pathgrid = t.pathgrid }
    end
    nearby.findPath = function(source, destination, options)
        local tol, cps = 1, {}
        if options ~= nil then
            tol = options.destinationTolerance or 1
            if options.checkpoints ~= nil then
                for k, v in pairs(options.checkpoints) do
                    if k ~= #cps + 1 then error('checkpoints is not an array', 2) end
                    cps[#cps + 1] = vecArg(v)
                end
            end
        end
        local r = host('nearby.findPath', vecArg(source), vecArg(destination), navFlags(options), tol, cps,
            navBounds(options), navCosts(options))
        local path = {}
        for i, p in ipairs(r[2]) do path[i] = vec3(p) end
        return r[1], path
    end
    nearby.findRandomPointAroundCircle = function(position, maxRadius, options)
        local r = host('nearby.randomPoint', vecArg(position), maxRadius, navFlags(options), nil, nil, navBounds(options))
        return r and vec3(r) or nil
    end
    nearby.castNavigationRay = function(from, to, options)
        local r = host('nearby.navRay', vecArg(from), vecArg(to), navFlags(options), nil, nil, navBounds(options))
        return r and vec3(r) or nil
    end
    nearby.findNearestNavMeshPosition = function(position, options)
        local he = options and options.searchAreaHalfExtents
        local r = host('nearby.nearestNav', vecArg(position), he and vecArg(he) or nil, navFlags(options), nil, nil,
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
        return rayResult(host('nearby.castRay', vecArg(from), vecArg(to), ignore, math.floor(ctype), radius))
    end
    return readOnly(setmetatable(nearby, {
        __index = function(_, key)
            local l = lists[key]
            if l then return objList(host('nearby.list', l), K_LOCAL) end
            return nil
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
api._selfFields._isFleeing = selfMethod(function(id) return host('ai.isFleeing', id) end)
api._selfFields._getActiveAiPackage = selfMethod(function(id)
    local l = host('ai.packages', id)
    if l == nil or l[1] == nil then return nil end
    return aiPackage(l[1])
end)
api._selfFields._iterateAndFilterAiSequence = selfMethod(function(id, callback)
    local l = host('ai.packages', id) or {}
    local keep = {}
    for i, p in ipairs(l) do
        keep[i] = callback(aiPackage(p)) == true
    end
    host('ai.filter', id, keep)
end)
local function aiStart(kind, args)
    return selfMethod(function(id, ...) host('ai.start', id, kind, args(...)) end)
end
api._selfFields._startAiCombat = aiStart('combat', function(target, cancel)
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
    return readOnly(d)
end

-- --------------------------------------------------------------------------------------------------------------
-- pakiety kontekstów
-- --------------------------------------------------------------------------------------------------------------
-- openmw.menu (menuscripts.cpp: initMenuPackage)
local function makeMenu()
    local menu = {}
    menu.STATE = strictReadOnly({ NoGame = 0, Running = 1, Ended = 2 })
    menu.getState = function() return host('menu.state') end
    menu.newGame = function() host('menu.newGame') end
    menu.loadGame = function(dir, slotName)
        local e = host('menu.loadGame', dir, slotName)
        if e then error(e, 2) end
    end
    menu.deleteGame = function(dir, slotName)
        local e = host('menu.deleteGame', dir, slotName)
        if e then error(e, 2) end
    end
    menu.getCurrentSaveDir = function() return host('menu.currentSaveDir') end
    menu.saveGame = function(description, slotName)
        if not native.isSynchronizedUpdateRunning() then
            error('menu.saveGame can only be used during engine or event handler processing', 2)
        end
        host('menu.saveGame', description, slotName)
    end
    menu.getSaves = function(dir)
        local s = host('menu.saves', dir)
        if s == nil then error('Saves not found: ' .. tostring(dir), 2) end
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
            if ok and type(f) == 'function' then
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
            if not host('pp.enable', id, pos and math.floor(pos) or nil) then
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
    setter('setInt', 'int', function(v, fn) return math.floor(num(v, fn)) end)
    setter('setFloat', 'float', num)
    setter('setVector2', 'vec2', vec(2))
    setter('setVector3', 'vec3', vec(3))
    setter('setVector4', 'vec4', vec(4))
    local function arraySetter(fn, ty, conv)
        methods[fn] = function(self, name, t)
            local id = check(self, fn)
            local size = host('pp.uniformSize', id, name)
            if size == nil then error("Failed setting uniform array '" .. tostring(name) .. "'", 2) end
            if type(t) ~= 'table' then argError(fn, 3, 'table', type(t)) end
            if #t ~= size then
                error(string.format('Mismatching uniform array size, got %d expected %d', #t, size), 2)
            end
            local vals = {}
            for i = 1, size do
                local ok, v = pcall(conv, t[i], fn)
                if not ok then error('Invalid type for uniform array', 2) end
                vals[i] = v
            end
            native.addAction(function() host('pp.setUniform', id, name, ty, vals) end, 'SetUniformShaderAction')
        end
    end
    arraySetter('setFloatArray', 'float', num)
    arraySetter('setIntArray', 'int', function(v, fn) return math.floor(num(v, fn)) end)
    arraySetter('setVector2Array', 'vec2', vec(2))
    arraySetter('setVector3Array', 'vec3', vec(3))
    arraySetter('setVector4Array', 'vec4', vec(4))
    postprocessingPkg = readOnly({
        load = function(name)
            if type(name) ~= 'string' then argError('load', 1, 'string', type(name)) end
            local d = host('pp.load', name)
            if d == nil then error(string.format("Failed loading shader '%s'", name), 2) end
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
