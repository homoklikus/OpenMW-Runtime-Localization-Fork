-- Gracz nieśmiertelny na czas sondy walki AI.
local self = require('openmw.self')
local types = require('openmw.types')
local on = false
local function heal()
  local D = types.Actor.stats.dynamic
  D.health(self).base = 100000
  D.health(self).current = 100000
  D.fatigue(self).current = D.fatigue(self).base
end
return { engineHandlers = { onUpdate = function() if on then heal() end end },
  eventHandlers = { RlfImmortal = function()
    on = true
    for id, s in pairs(types.Actor.activeSpells(self)) do if s.temporary then types.Actor.activeSpells(self):remove(s.activeSpellId) end end
  end } }
