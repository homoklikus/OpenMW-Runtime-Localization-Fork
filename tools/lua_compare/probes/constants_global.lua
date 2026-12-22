-- Etap 11B, blok D: sonda GLOBAL – tabele stałych API (porównanie nazw i wartości z OpenMW 0.51).
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
local storage = require('openmw.storage')
local function enc(v, depth)
  depth = depth or 0
  if type(v) == 'table' or type(v) == 'userdata' then
    if depth > 6 then return '"<deep>"' end
    local ok, it = pcall(function()
      local keys, vals = {}, {}
      for k, x in pairs(v) do keys[#keys + 1] = k; vals[k] = x end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      local parts = {}
      for _, k in ipairs(keys) do parts[#parts + 1] = string.format('%q:%s', tostring(k), enc(vals[k], depth + 1)) end
      return '{' .. table.concat(parts, ',') .. '}'
    end)
    if ok then return it end
    return '"<' .. type(v) .. '>"'
  elseif type(v) == 'string' then return string.format('%q', v)
  elseif type(v) == 'number' then return string.format('%.4f', v)
  elseif type(v) == 'boolean' then return tostring(v)
  elseif v == nil then return 'null' end
  return '"<' .. type(v) .. '>"'
end
local function dump(kind, getter)
  local ok, v = pcall(getter)
  print('RLF_LUA ' .. kind .. ' ' .. (ok and enc(v) or '"error"'))
end

local t, done = 0, false
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if done or t < 1 then return end
      done = true
      dump('c_actor_slot', function() return types.Actor.EQUIPMENT_SLOT end)
      dump('c_actor_stance', function() return types.Actor.STANCE end)
      dump('c_book_skill', function() return types.Book.SKILL end)
      dump('c_weapon_type', function() return types.Weapon.TYPE end)
      dump('c_armor_type', function() return types.Armor.TYPE end)
      dump('c_clothing_type', function() return types.Clothing.TYPE end)
      dump('c_apparatus_type', function() return types.Apparatus.TYPE end)
      dump('c_creature_type', function() return types.Creature.TYPE end)
      dump('c_player_switch', function() return types.Player.CONTROL_SWITCH end)
      dump('c_player_offense', function() return types.Player.OFFENSE_TYPE end)
      dump('c_magic_range', function() return core.magic.RANGE end)
      dump('c_magic_spell', function() return core.magic.SPELL_TYPE end)
      dump('c_magic_ench', function() return core.magic.ENCHANTMENT_TYPE end)
      do
        local keys = {}
        for k in pairs(core.magic.EFFECT_TYPE) do keys[#keys + 1] = k end
        table.sort(keys)
        for part = 1, 4 do
          dump('c_magic_effect' .. part, function()
            local t = {}
            for i = (part - 1) * 40 + 1, math.min(part * 40, #keys) do t[keys[i]] = core.magic.EFFECT_TYPE[keys[i]] end
            return t
          end)
        end
      end
      dump('c_dlg_ctype', function() return core.dialogue.CONDITION_TYPE end)
      dump('c_dlg_cop', function() return core.dialogue.CONDITION_OPERATOR end)
      dump('c_storage_life', function() return storage.LIFE_TIME end)
      dump('c_api_rev', function() return core.API_REVISION end)
      -- core.dialogue: magazyny i rekordy (dane syntetyczne przypadku)
      for _, tk in ipairs({ 'topic', 'voice', 'greeting', 'persuasion', 'journal' }) do
        dump('c_dlg_store_' .. tk, function()
          local st = core.dialogue[tk].records
          local ids = {}
          for i, d in ipairs(st) do ids[i] = d.id end
          return { str = tostring(st), n = #st, ids = table.concat(ids, ','), zero = st[0] == nil,
            missing = st['nope_nope'] == nil }
        end)
      end
      -- rekordy dialogów: wszystkie pola rekordu, odpowiedzi i warunków
      for _, tk in ipairs({ 'topic', 'voice', 'greeting', 'persuasion', 'journal' }) do
        for i, d in ipairs(core.dialogue[tk].records) do
          if string.sub(d.id, 1, 3) == 'mwg' or d.id == 'zeta topic' or d.id == 'alpha topic' then
            local key = 'c_dlg_rec_' .. d.id:gsub('[^%w]', '_')
            dump(key, function()
              return { str = tostring(d), id = d.id, name = d.name, questName = d.questName, infosStr = tostring(d.infos),
                n = #d.infos, zero = d.infos[0] == nil, over = d.infos[#d.infos + 1] == nil,
                byId = core.dialogue[tk].records[d.name] ~= nil,
                otherType = core.dialogue[tk == 'topic' and 'journal' or 'topic'].records[d.id] == nil }
            end)
            for n, inf in ipairs(d.infos) do
              dump(key .. '_' .. n, function()
                local conds = inf.conditions
                return { str = tostring(inf), id = inf.id, text = inf.text, questStage = inf.questStage,
                  isQuestFinished = inf.isQuestFinished, isQuestRestart = inf.isQuestRestart, isQuestName = inf.isQuestName,
                  filterActorId = inf.filterActorId, filterActorRace = inf.filterActorRace,
                  filterActorClass = inf.filterActorClass, filterActorFaction = inf.filterActorFaction,
                  filterActorFactionRank = inf.filterActorFactionRank, filterPlayerCell = inf.filterPlayerCell,
                  filterActorDisposition = inf.filterActorDisposition, filterActorGender = inf.filterActorGender,
                  filterPlayerFaction = inf.filterPlayerFaction, filterPlayerFactionRank = inf.filterPlayerFactionRank,
                  sound = inf.sound, resultScript = inf.resultScript, ncond = conds and #conds or -1 }
              end)
              if inf.conditions then
                for ci, c in ipairs(inf.conditions) do
                  dump(key .. '_' .. n .. '_c' .. ci, function()
                    return { type = c.type, operator = c.operator, value = c.value, recordId = c.recordId,
                      variableName = c.variableName, cellName = c.cellName }
                  end)
                end
              end
            end
          end
        end
      end
      print('RLF_LUA DONE_G')
    end,
  },
}
