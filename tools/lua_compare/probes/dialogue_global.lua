-- Etap 12: rozmówca przypadku „dialogue” postawiony przed graczem.
local world = require('openmw.world')
return { eventHandlers = { MwgTalker = function(p)
  local o = world.createObject('mwg_cmp_talker', 1)
  o:teleport(p.cell, p.position + p.rotation:apply(require('openmw.util').vector3(0, 150, 0)))
end } }
