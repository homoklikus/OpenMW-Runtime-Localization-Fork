-- Aktor scenariuszy 0.52: ustawienie Fight/Uspokojenia i cele walki.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local hold, calm = nil, false
return { engineHandlers = { onUpdate = function(dt)
  if hold then types.Actor.stats.ai.fight(self).base = hold end
  local tg = I.AI.getActiveTarget('Combat')
  local n = 0
  for _, x in ipairs(I.AI.getTargets('Combat')) do n = n + 1 end
  core.sendGlobalEvent('RlfAi', { o = self.object, tg = tg and tg.recordId or '', n = n })
end }, eventHandlers = { RlfSet = function(d)
  hold = d.fight
  if d.calm then types.Actor.activeEffects(self):modify(d.calm, 'calmhumanoid') end
end } }
