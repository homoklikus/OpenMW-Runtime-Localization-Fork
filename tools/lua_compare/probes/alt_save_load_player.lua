-- Stan gracza: atrybuty, umiejętność, czary działające (czas do pełnych sekund), znane czary.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local A = types.Actor
local function attr(k) local s = A.stats.attributes[k](self) return string.format('%s=%.0f/%.0f/%.0f/%.0f', k, s.base, s.damage, s.modifier, s.modified) end
return { eventHandlers = {
  RlfSetup = function(d)
    for k, v in pairs({ strength = 40, agility = 50, willpower = 0, luck = 0 }) do A.stats.attributes[k](self).base = v end
    A.spells(self):add('ataxia')
    for _, id in ipairs(d.ids) do
      local n = {} for k = 1, #core.magic.spells.records[id].effects do n[k] = k - 1 end
      A.activeSpells(self):add({ id = id, effects = n, caster = self.object })
    end
  end,
  RlfState = function(d)
    local sp, act = {}, {}
    for _, s in ipairs(A.spells(self)) do if s.id == 'ataxia' then sp[#sp + 1] = s.id end end
    for _, s in pairs(A.activeSpells(self)) do
      if s.name:find('Probe') or s.id == 'ataxia' then
        for _, e in ipairs(s.effects) do
          act[#act + 1] = string.format('%s|%s|%s|%d|%s', s.name, e.id, tostring(e.affectedAttribute or e.affectedSkill or ''), e.magnitudeThisFrame or -1,
            e.durationLeft and tostring(math.floor(e.durationLeft / 3 + 0.5) * 3) or '-')
        end
      end
    end
    table.sort(act)
    local sk = types.NPC.stats.skills.speechcraft(self)
    core.sendGlobalEvent('RlfStateOut', { tag = d.tag, a = attr('strength') .. ' ' .. attr('agility') .. ' ' .. attr('luck'),
      s = string.format('speechcraft=%.0f/%.0f/%.0f/%.0f', sk.base, sk.damage, sk.modifier, sk.modified), sp = table.concat(sp, ','), act = table.concat(act, '; ') })
  end,
} }
