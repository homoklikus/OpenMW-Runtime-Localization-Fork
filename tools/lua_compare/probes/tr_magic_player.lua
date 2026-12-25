local self = require('openmw.self')
local types = require('openmw.types')
return { eventHandlers = { RlfHealth = function()          -- losowe stwory Wabbajacka nie zabiją gracza
  local h = types.Actor.stats.dynamic.health(self)
  h.base, h.current = 100000, 100000
end, RlfEquip = function(id)
  local e = types.Actor.getEquipment(self)
  e[types.Actor.EQUIPMENT_SLOT.CarriedRight] = id
  types.Actor.setEquipment(self, e)
end } }
