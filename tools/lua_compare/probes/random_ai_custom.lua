-- Losowe AI: część lokalna aktora – co 0,25 s stan do sondy globalnej.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local A = types.Actor
local acc, hits, miss = 0, 0, 0
if I.Combat then I.Combat.addOnHitHandler(function(a) if a.successful then hits = hits + 1 else miss = miss + 1 end end) end
return { engineHandlers = { onUpdate = function(dt)
  acc = acc + dt
  if acc < 0.25 then return end
  acc = 0
  local p = I.AI.getActivePackage()
  local ok, w = pcall(A.getEquipment, self, A.EQUIPMENT_SLOT.CarriedRight)
  local sp = A.getSelectedSpell(self)
  core.sendGlobalEvent('RaiState', { id = self.id, pkg = p and p.type or '-', tg = p and p.target and p.target.recordId or '-', st = A.getStance(self),
    wpn = ok and w and w.recordId or '-', spell = sp and sp.id or '-', hp = A.stats.dynamic.health(self).current, fat = A.stats.dynamic.fatigue(self).current,
    pos = self.position, dead = A.isDead(self), hits = hits, miss = miss, speed = A.getCurrentSpeed(self) })
end } }
