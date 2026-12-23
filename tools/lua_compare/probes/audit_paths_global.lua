-- Audyt 2026-12: sonda GLOBAL – trasy nawigacji na danych gry (--real-cfg): gracz przenoszony do kolejnych miejsc,
-- po zbudowaniu siatki nawigacji ta sama siatka punktów i te same pary (nearby.findPath) w obu silnikach.
local world = require('openmw.world')
local util = require('openmw.util')
local core = require('openmw.core')
local types = require('openmw.types')
local PLACES = {
  { 'seyda', '', util.vector3(-12288, -69632, 400) }, { 'seyda2', '', util.vector3(-11200, -71000, 600) },
  { 'balmora', '', util.vector3(-22500, -15000, 1500) }, { 'pelagiad', '', util.vector3(3000, -56500, 2500) },
  { 'caldera', '', util.vector3(-10500, 20500, 3500) }, { 'aldruhn', '', util.vector3(-14000, 53000, 4500) },
  { 'gnaarmok', '', util.vector3(-61000, 26500, 800) }, { 'wild', '', util.vector3(20000, -36000, 5000) },
  { 'arrille', "Seyda Neen, Arrille's Tradehouse" }, { 'addam', 'Addamasartus' }, { 'council', 'Balmora, Council Club' },
  { 'foreign', 'Vivec, Foreign Quarter Plaza' }, { 'arkng', 'Arkngthand, Hall of Centrifuge' }, { 'canalw', 'Vivec, Hlaalu Canalworks' },
}
local WAIT = 14
local t, i, at, c = 0, 0, 0, nil
local function q(s) return string.format('%q', s) end
local function arr(a) local o = {} for k, v in ipairs(a) do o[k] = q(v) end return '[' .. table.concat(o, ',') .. ']' end
local function go()
  i = i + 1
  local p, pl = PLACES[i], world.players[1]
  if not p then print('RLF_LUA DONE') core.quit() return end
  at = t
  if p[3] then
    c = p[3]
    pl:teleport(p[2], p[3], { onGround = true })
  else
    local best
    for _, d in ipairs(world.getCellByName(p[2]):getAll(types.Door)) do
      local a, b = d.position, best and best.position   -- wybór po położeniu (identyfikatory porządkują się różnie)
      if types.Door.isTeleport(d) and (best == nil or a.x < b.x - 1 or (math.abs(a.x - b.x) <= 1 and (a.y < b.y - 1 or (math.abs(a.y - b.y) <= 1 and a.z < b.z)))) then best = d end
    end
    c = best.position
    pl:teleport(p[2], c, { onGround = true })
  end
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if i == 0 and t > 2 then go() return end
  if at and i > 0 and PLACES[i] and t > at + WAIT then
    at = nil
    world.players[1]:sendEvent('RlfMeasure', { name = PLACES[i][1], c = c, z = PLACES[i][3] and c.z or world.players[1].position.z })
  end
end }, eventHandlers = { RlfPath = function(d)
  for k = 1, #d.near, 5 do
    local a, b = {}, {}
    for j = k, k + 4 do a[#a + 1] = d.near[j]; b[#b + 1] = d.res[j] end
    print('RLF_LUA p_' .. d.name .. '_' .. ((k - 1) / 5) .. ' {"near":' .. arr(a) .. ',"path":' .. arr(b) .. ',"ok":' .. d.ok .. '}')
  end
  go()
end } }
