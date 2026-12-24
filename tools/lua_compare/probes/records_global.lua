-- Etap 11B, blok D: sonda GLOBAL – pola wszystkich rekordów types.* w danych przypadku (porównanie z OpenMW 0.51).
local core = require('openmw.core')
local types = require('openmw.types')
local function enc(v, depth)
  depth = depth or 0
  local tv = type(v)
  if tv == 'table' or tv == 'userdata' then
    if depth > 5 then return '"<deep>"' end
    local ok, it = pcall(function()
      if tv == 'userdata' then
        local okx, x = pcall(function() return v.x end)
        if okx and type(x) == 'number' then
          return string.format('"v(%.3f,%.3f,%.3f)"', v.x, v.y, v.z or 0)
        end
        local okr, r = pcall(function() return v.r end)
        if okr and type(r) == 'number' then return string.format('"c(%.3f,%.3f,%.3f,%.3f)"', v.r, v.g, v.b, v.a) end
      end
      local keys, vals = {}, {}
      for k, x in pairs(v) do keys[#keys + 1] = k; vals[k] = x end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      local parts = {}
      for _, k in ipairs(keys) do parts[#parts + 1] = string.format('%q:%s', tostring(k), enc(vals[k], depth + 1)) end
      return '{' .. table.concat(parts, ',') .. '}'
    end)
    if ok then return it end
    return '"<' .. tv .. '>"'
  elseif tv == 'string' then   -- %q rozbija wiersz na znakach nowej linii (opis klasy Mabrigash) – ucieczki JSON
    return '"' .. v:gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
  elseif tv == 'number' then return string.format('%.4f', v)
  elseif tv == 'boolean' then return tostring(v)
  elseif v == nil then return 'null' end
  return '"<' .. tv .. '>"'
end
local FIELDS = {
  { 'Weapon', { 'id', 'name', 'model', 'mwscript', 'icon', 'enchant', 'isMagical', 'isSilver', 'weight', 'value', 'type', 'health', 'speed', 'reach', 'enchantCapacity', 'chopMinDamage', 'chopMaxDamage', 'slashMinDamage', 'slashMaxDamage', 'thrustMinDamage', 'thrustMaxDamage' } },
  { 'Armor', { 'id', 'name', 'model', 'mwscript', 'icon', 'enchant', 'weight', 'value', 'type', 'health', 'baseArmor', 'enchantCapacity' } },
  { 'Clothing', { 'id', 'name', 'model', 'mwscript', 'icon', 'enchant', 'weight', 'value', 'type', 'enchantCapacity' } },
  { 'Apparatus', { 'id', 'name', 'model', 'mwscript', 'icon', 'type', 'weight', 'value', 'quality' } },
  { 'Lockpick', { 'id', 'name', 'model', 'mwscript', 'icon', 'maxCondition', 'weight', 'value', 'quality' } },
  { 'Probe', { 'id', 'name', 'model', 'mwscript', 'icon', 'maxCondition', 'weight', 'value', 'quality' } },
  { 'Repair', { 'id', 'name', 'model', 'mwscript', 'icon', 'maxCondition', 'weight', 'value', 'quality' } },
  { 'Container', { 'id', 'name', 'model', 'mwscript', 'weight', 'isOrganic', 'isRespawning' } },
  { 'Book', { 'id', 'name', 'model', 'mwscript', 'icon', 'enchant', 'text', 'weight', 'value', 'skill', 'isScroll', 'enchantCapacity' } },
  { 'Potion', { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'effects', 'isAutocalc' } },
  { 'Ingredient', { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'effects' } },
  { 'Light', { 'id', 'name', 'model', 'mwscript', 'icon', 'sound', 'weight', 'value', 'duration', 'radius', 'color', 'isCarriable', 'isDynamic', 'isFire', 'isFlicker', 'isFlickerSlow', 'isNegative', 'isOffByDefault', 'isPulse', 'isPulseSlow' } },
  { 'Miscellaneous', { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'isKey' } },
  { 'Activator', { 'id', 'name', 'model', 'mwscript' } },
  { 'Door', { 'id', 'name', 'model', 'mwscript', 'openSound', 'closeSound' } },
  { 'Static', { 'id', 'model' } },
  { 'Creature', { 'id', 'name', 'baseCreature', 'model', 'mwscript', 'soulValue', 'type', 'baseGold', 'combatSkill', 'magicSkill', 'stealthSkill', 'attack', 'travelDestinations', 'canFly', 'canSwim', 'canWalk', 'canUseWeapons', 'isBiped', 'isAutocalc', 'primaryFaction', 'primaryFactionRank', 'isEssential', 'isRespawning', 'bloodType' } },
  { 'NPC', { 'id', 'name', 'race', 'class', 'model', 'mwscript', 'hair', 'head', 'baseGold', 'baseDisposition', 'isMale', 'travelDestinations', 'isEssential', 'isRespawning', 'isAutocalc', 'bloodType' } },
}
local EFFECT_FIELDS = { 'id', 'affectedSkill', 'affectedAttribute', 'range', 'area', 'magnitudeMin', 'magnitudeMax',
  'duration', 'index' }
local function val(rec, f)
  local ok, v = pcall(function() return rec[f] end)
  if not ok then return '<error>' end
  if f == 'text' and type(v) == 'string' then     -- skrót zamiast treści: na danych gry teksty nie trafiają do wyników
    local h = 5381
    for i = 1, #v do h = (h * 33 + v:byte(i)) % 4294967296 end
    return string.format('%d:%08x', #v, h)
  end
  if f == 'effects' and v ~= nil then
    local l = {}
    for i, e in ipairs(v) do
      local t = {}
      for _, ef in ipairs(EFFECT_FIELDS) do t[ef] = e[ef] end
      l[i] = t
    end
    return l
  end
  if f == 'travelDestinations' and v ~= nil then
    local l = {}
    for i, d in ipairs(v) do
      local util = require('openmw.util')
      local f = d.rotation:apply(util.vector3(0, 1, 0))
      l[i] = { cellId = d.cellId, position = d.position, fwd = string.format('%.3f,%.3f,%.3f', f.x, f.y, f.z) }
    end
    return l
  end
  return v
end
local t, done = 0, false
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if done or t < 1 then return end
      done = true
      for _, spec in ipairs(FIELDS) do
        local tname, fl = spec[1], spec[2]
        local store = types[tname].records
        local ids = {}
        for i, rec in ipairs(store) do ids[i] = rec.id end
        table.sort(ids)
        -- długi wiersz dziennika OpenMW bywa dzielony znacznikiem czasu: skrót listy, a braki widać po rekordach
        local h, l = 5381, table.concat(ids, ',')
        for ci = 1, #l do h = (h * 33 + l:byte(ci)) % 4294967296 end
        print('RLF_LUA r_' .. tname .. '_ids ' .. enc({ n = #store, str = tostring(store), ids = #l < 800 and l or string.format('%08x', h) }))
        for _, id in ipairs(ids) do
          if string.sub(id, 1, 7) ~= 'mwg_gen' then
            local rec = types[tname].record(id)
            local o = { str = tostring(rec) }
            for _, f in ipairs(fl) do o[f] = val(rec, f) end
            print('RLF_LUA r_' .. tname .. '_' .. id:gsub('[^%w]', '_') .. ' ' .. enc(o))
          end
        end
      end
      for _, kind in ipairs({ 'birthSigns', 'classes', 'races' }) do
        local holder = kind == 'birthSigns' and types.Player.birthSigns or types.NPC[kind]
        local ok, store = pcall(function() return holder.records end)
        if ok and store then
          for _, rec in ipairs(store) do
            local o = {}
            for _, f in ipairs({ 'id', 'name', 'description', 'texture', 'spells', 'attributes', 'majorSkills',
              'minorSkills', 'isPlayable', 'specialization', 'isBeast', 'height', 'weight', 'skills' }) do
              o[f] = val(rec, f)
            end
            print('RLF_LUA r_' .. kind .. '_' .. tostring(rec.id):gsub('[^%w]', '_') .. ' ' .. enc(o))
          end
        end
      end
      -- rekordy core: umiejętności, atrybuty, frakcje, regiony, dźwięki, skrypty MWScript
      local CORE = {
        { 'skill', function() return core.stats.Skill.records end,
          { 'id', 'name', 'description', 'icon', 'specialization', 'school', 'attribute', 'skillGain' } },
        { 'attribute', function() return core.stats.Attribute.records end, { 'id', 'name', 'description', 'icon' } },
        { 'faction', function() return core.factions.records end, { 'id', 'name', 'ranks', 'attributes', 'skills', 'hidden' } },
        { 'region', function() return core.regions.records end,
          { 'id', 'name', 'mapColor', 'sleepList', 'sounds', 'weatherProbabilities' } },
        { 'sound', function() return core.sound.records end, { 'id', 'fileName', 'volume', 'minRange', 'maxRange' } },
        { 'mwscript', function() return core.mwscripts.records end, { 'id', 'text' } },
      }
      for _, spec in ipairs(CORE) do
        local ok, store = pcall(spec[2])
        if not ok or store == nil then
          print('RLF_LUA c_' .. spec[1] .. '_store ' .. enc({ error = true }))
        else
          print('RLF_LUA c_' .. spec[1] .. '_store ' .. enc({ n = #store, str = tostring(store) }))
          for i, rec in ipairs(store) do
            local o = { str = tostring(rec) }
            for _, f in ipairs(spec[3]) do
              local v = val(rec, f)
              if f == 'ranks' and type(v) ~= 'string' and v ~= nil then
                local l = {}
                for ri, rk in ipairs(v) do
                  l[ri] = { name = rk.name, attributeValues = rk.attributeValues, primarySkillValue = rk.primarySkillValue,
                    favouredSkillValue = rk.favouredSkillValue, factionReputation = rk.factionReputation }
                end
                v = l
              elseif f == 'school' and v ~= nil and type(v) ~= 'string' then
                v = { name = v.name, areaSound = v.areaSound, boltSound = v.boltSound, castSound = v.castSound,
                  failureSound = v.failureSound, hitSound = v.hitSound }
              elseif f == 'sounds' and v ~= nil and type(v) ~= 'string' then
                local l = {}
                for si, sr in ipairs(v) do l[si] = { soundId = sr.soundId, chance = sr.chance } end
                v = l
              elseif f == 'text' and type(v) == 'string' then
                v = #v .. ':' .. string.sub((string.gsub(v, '%c', function(c) return '<' .. c:byte() .. '>' end)), 1, 60)
              end
              o[f] = v
            end
            print('RLF_LUA c_' .. spec[1] .. '_' .. tostring(rec.id):gsub('[^%w]', '_') .. ' ' .. enc(o))
          end
        end
      end
      print('RLF_LUA DONE')
      core.quit()
    end,
  },
}
