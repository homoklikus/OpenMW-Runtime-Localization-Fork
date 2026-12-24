-- Sonda PLAYER przypadku switches: promień z góry na obiekt – z widocznej geometrii (asyncCastRenderingRay) i z kolizji.
local core = require('openmw.core')
local util = require('openmw.util')
local async = require('openmw.async')
local nearby = require('openmw.nearby')
local UI = require('openmw.interfaces').UI
return { engineHandlers = { onFrame = function()   -- otwarte okno wstrzymuje grę: zgłoszenie i zamknięcie od razu
  local m = UI and UI.getMode()
  if m then core.sendGlobalEvent('RlfMode', { mode = tostring(m) }) UI.setMode() end
end }, eventHandlers = { RlfRay = function(d)
  local a, b = d.pos + util.vector3(0, 0, 300), d.pos + util.vector3(0, 0, -50)
  local c = nearby.castRay(a, b, { collisionType = nearby.COLLISION_TYPE.World })
  nearby.asyncCastRenderingRay(async:callback(function(r)
    core.sendGlobalEvent('RlfRayResult', { tag = d.tag, ray = r.hit and (r.hitPos - d.pos).z or -1, coll = c.hit and (c.hitPos - d.pos).z or -1 })
  end), a, b)
end } }
