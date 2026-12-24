-- Aktor: cel walki, zdrowie, trafienia i chybienia przyjęte (I.Combat), chwila pierwszej walki.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local t, first, hits, miss, acc = 0, nil, 0, 0, 0
if I.Combat then I.Combat.addOnHitHandler(function(a) if self.recordId == 'scamp' then print('RLF_HIT '..tostring(a.attacker and a.attacker.recordId)..' w='..tostring(a.weapon and a.weapon.recordId)..' ok='..tostring(a.successful)..' src='..tostring(a.sourceType)..' h='..tostring(a.damage and a.damage.health)..' f='..tostring(a.damage and a.damage.fatigue)..' rnw='..tostring(types.Actor.activeEffects(self):getEffect('resistnormalweapons').magnitude)) end if a.successful then hits = hits + 1 else miss = miss + 1 end end) end
return { engineHandlers = { onUpdate = function(dt)
  if t == 0 and self.recordId == 'imperial guard' then local o = {} for _, w in ipairs(types.Actor.inventory(self):getAll(types.Weapon)) do o[#o + 1] = w.recordId end print('RLF_WPN ' .. table.concat(o, ',')) end
  t = t + dt
  local tg = I.AI.getActiveTarget('Combat')
  if tg and not first then first = t end
  acc = acc + dt
  if acc >= 0.5 then
    acc = 0
    core.sendGlobalEvent('RlfBrawl', { id = self.recordId, hp = types.Actor.stats.dynamic.health(self).current, tg = tg and tg.recordId or '', first = first, hits = hits, miss = miss,
      st = types.Actor.getStance(self), x = self.position.x, y = self.position.y })
  end
end } }
