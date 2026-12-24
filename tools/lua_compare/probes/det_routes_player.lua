-- Zapytania nawigacji na węzłach PGRD: najbliższy punkt siatki (60 × 60 × 120 j.) i droga między parami.
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local core = require('openmw.core')
local types = require('openmw.types')
return { eventHandlers = { RlfNav = function(d)
  local ag = types.Actor.getPathfindingAgentBounds(self)
  local q = {}
  local on = 0
  for i, p in ipairs(d.pts) do
    q[i] = nearby.findNearestNavMeshPosition(p, { agentBounds = ag, searchAreaHalfExtents = util.vector3(60, 60, 120) }) or false
    if q[i] then on = on + 1 end
  end
  local out = {}
  for k, pr in ipairs(d.pairs) do
    local a, b = q[pr[1]], q[pr[2]]
    if a and b then
      local st, path = nearby.findPath(a, b, { agentBounds = ag })
      local len, last = 0, a
      for _, w in ipairs(path) do len = len + (w - last):length() last = w end
      out[k] = string.format('%d:%.0f:%.0f:%.0f', st, len, (last - b):length(), (b - a):length())
    else out[k] = (a and '+' or '-') .. (b and '+' or '-') end
  end
  core.sendGlobalEvent('RlfNavDone', { on = on, out = out })
end } }
