-- Przejazd NPC: bez powitań i walki, droga liczona co klatkę; koniec po dotarciu (64 j. w poziomie) albo po czasie.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local AI = require('openmw.interfaces').AI
local r
return { engineHandlers = { onUpdate = function(dt)
  if not r then return end
  local p = self.position
  r.t = r.t + dt
  if r.last then r.len = r.len + (p - r.last):length() end
  if r.last and (p - r.last):length() < 1 * dt then r.still = r.still + dt end
  r.last = p
  local d = ((p - r.dest):emul(require('openmw.util').vector3(1, 1, 0))):length()
  r.best = math.min(r.best, d)
  if (d < 64 and math.abs(p.z - r.dest.z) < 150) or r.t > r.limit then
    core.sendGlobalEvent('RlfArrived', { id = self.object, k = r.k, t = r.t, len = r.len, d = d, best = r.best, still = r.still, sp = types.Actor.getWalkSpeed(self) })
    r = nil
  end
end }, eventHandlers = { RlfGo = function(d)
  types.Actor.stats.ai.hello(self).base = 0
  types.Actor.stats.ai.fight(self).base = 0
  AI.filterPackages(function() return false end)
  AI.startPackage({ type = 'Travel', destPosition = d.dest, cancelOther = true })
  r = { k = d.k, dest = d.dest, limit = d.limit, t = 0, len = 0, best = 1e9, still = 0 }
end } }
