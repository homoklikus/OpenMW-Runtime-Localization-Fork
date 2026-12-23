-- Audyt 2026-12: sonda PLAYER przypadku audit_paths – nearby.findPath i findNearestNavMeshPosition dla stałej siatki
-- punktów wokół gracza (wszyscy agenci z tymi samymi granicami – gracz).
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local core = require('openmw.core')
local types = require('openmw.types')
local ag = types.Actor.getPathfindingAgentBounds(self)

local function r(v, k) return math.floor(v / k + 0.5) * k end
local function measure(name, c, z)
  -- punkty siatki 5×5 co 500 j.; wysokość z najbliższego punktu siatki nawigacji
  local pts = {}
  for i = -2, 2 do for j = -2, 2 do
    local p = util.vector3(c.x + i * 500, c.y + j * 500, z)
    local q = nearby.findNearestNavMeshPosition(p, { agentBounds = ag, searchAreaHalfExtents = util.vector3(120, 120, 1500) })
    pts[#pts + 1] = { p = p, q = q }
  end end
  local near, ok = {}, 0
  for i, x in ipairs(pts) do
    if x.q then ok = ok + 1 end
    near[i] = x.q and (r(x.q.x - x.p.x, 25) .. ',' .. r(x.q.y - x.p.y, 25) .. ',' .. r(x.q.z, 25)) or 'nil'
  end
  local res = {}
  for i = 1, #pts do
    local a, b = pts[i], pts[(i * 7) % #pts + 1]
    if a.q and b.q then
      local st, path = nearby.findPath(a.q, b.q, { agentBounds = ag })
      local len, last = 0, a.q
      for _, w in ipairs(path) do len = len + (w - last):length(); last = w end
      res[i] = st .. '|' .. r(len, 100) .. '|' .. r((last - b.q):length(), 50) .. '|' .. r((b.q - a.q):length(), 100)
    else res[i] = '-' end
  end
  core.sendGlobalEvent('RlfPath', { name = name, near = near, res = res, ok = ok })
end
return { eventHandlers = { RlfMeasure = function(d) measure(d.name, d.c, d.z) end } }
