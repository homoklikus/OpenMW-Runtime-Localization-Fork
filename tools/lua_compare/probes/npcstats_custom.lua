-- Etap 11B, blok D: sonda CUSTOM na NPC – zapisy statystyk self (stats.cpp setValue, StatUpdateAction).
local self = require('openmw.self')
local types = require('openmw.types')
local S, N = types.Actor.stats, types.NPC.stats
local function js(x)
  if type(x) == 'number' then return string.format('%.3f', x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local done = false
return {
  engineHandlers = {
    onUpdate = function()
      if done then return end
      done = true
      S.attributes.strength(self).base = 61
      S.attributes.agility(self).modifier = -7
      S.attributes.speed(self).damage = 4
      S.attributes.intelligence(self).modifier = 5
      N.skills.longblade(self).base = 55
      N.skills.athletics(self).modifier = 3
      N.skills.block(self).damage = 2
      N.skills.longblade(self).progress = 0.25
      S.dynamic.health(self).modifier = 20
      S.level(self).current = 17
      S.level(self).progress = 3
      S.level(self).skillIncreasesForAttribute.strength = 4
      S.level(self).skillIncreasesForSpecialization.combat = 6
      S.ai.fight(self).base = 77
      S.ai.fight(self).modifier = 5
      N.reputation(self).current = 12
      -- odczyt z pamięci podręcznej przed StatUpdateAction
      out('s_cached', { str = S.attributes.strength(self).base, agm = S.attributes.agility(self).modifier,
        agd = S.attributes.agility(self).damage, lvl = S.level(self).current, hm = S.dynamic.health(self).modifier })
    end,
  },
  eventHandlers = {
    rlfprobe_step2 = function()
      S.dynamic.fatigue(self).base = 333
      S.dynamic.magicka(self).modifier = 11
      S.dynamic.health(self).current = 5
      S.attributes.agility(self).modifier = 2
      N.skills.block(self).damage = 0
    end,
  },
}
