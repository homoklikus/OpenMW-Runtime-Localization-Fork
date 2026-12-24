-- Audyt 2026-12 (2): sonda GLOBAL przypadku det_routes (dane gry). Punkty: węzły PGRD z danych (te same w obu silnikach).
local world = require('openmw.world')
local util = require('openmw.util')
local core = require('openmw.core')
local types = require('openmw.types')
local V = util.vector3
-- name, komórka ('' – zewnętrzna: siatka), siatka, dodatkowe przejazdy przez granicę komórki
local PLACES = {
  { 'balmora', '', { -3, -2 }, { { V(-22460, -15900, 500), V(-22460, -16900, 500) } } }, { 'balmora2', '', { -3, -3 } },
  { 'seyda', '', { -2, -9 }, { { V(-9400, -72500, 300), V(-7500, -72500, 300) } } }, { 'pelagiad', '', { 0, -7 } },
  { 'aldruhn', '', { -2, 6 } }, { 'gnisis', '', { -11, 11 } }, { 'suran', '', { 6, -6 } },
  { 'arrille', "Seyda Neen, Arrille's Tradehouse" }, { 'census', 'Seyda Neen, Census and Excise Office' }, { 'addam', 'Addamasartus' },
  { 'council', 'Balmora, Council Club' }, { 'mages', 'Balmora, Guild of Mages' }, { 'foreign', 'Vivec, Foreign Quarter Plaza' },
  { 'arkng', 'Arkngthand, Hall of Centrifuge' }, { 'canalw', 'Vivec, Hlaalu Canalworks' }, { 'ghost', 'Ghostgate, Tower of Dusk Lower Level' },
  { 'mudan', 'Mudan Grotto' }, { 'ilunibi', 'Ilunibi, Carcass of the Saint' }, { 'caldera_mine', 'Caldera Mine' },
}
local NPC = 'chargen name' -- zastępowany niżej istniejącym rekordem
local t, i, at, stage, nodes, runs, left = 0, 0, 0, 0, nil, nil, 0
local pl
local function q(a) local o = {} for k, v in ipairs(a) do o[k] = '"' .. v .. '"' end return '[' .. table.concat(o, ',') .. ']' end
local function finish() print('RLF_LUA DONE') core.quit() stage = 9 end
local function nextPlace()
  i = i + 1
  local p = PLACES[i]
  if not p then return finish() end
  local cell = p[3] and world.getExteriorCell(p[3][1], p[3][2]) or world.getCellByName(p[2])
  local pg = cell and cell.pathGrid
  nodes = {}
  local off = p[3] and V(p[3][1] * 8192, p[3][2] * 8192, 0) or V(0, 0, 0)     -- punkty PGRD względem rogu komórki
  if pg then
    local all = pg:getPoints()
    local n = #all
    for k = 0, math.min(n, 24) - 1 do nodes[#nodes + 1] = all[1 + math.floor(k * n / math.min(n, 24))].relativePosition + off end
  end
  if #nodes < 4 then print('RLF_LUA n_' .. p[1] .. ' {"nodes":' .. #nodes .. '}') return nextPlace() end
  pl:teleport(p[2], nodes[1], { onGround = true })
  stage = 1 at = t
end
local function pick()
  -- przejazdy: pary węzłów odległych 500–2600 j. (w poziomie), najwyżej 6
  local out = {}
  for k = 1, #nodes do
    for s = 3, #nodes - 1, 5 do
      local a, b = nodes[k], nodes[(k + s - 1) % #nodes + 1]
      local d = (V(a.x, a.y, 0) - V(b.x, b.y, 0)):length()
      if #out < 6 and d > 500 and d < 2600 and k % 3 == 1 then out[#out + 1] = { a, b } break end
    end
  end
  for _, e in ipairs(PLACES[i][4] or {}) do out[#out + 1] = e end
  return out
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if stage == 0 and t > 2 then
    pl = world.players[1]
    for _, id in ipairs({ 'fargoth', 'arrille' }) do if types.NPC.records[id] then NPC = id break end end
    nextPlace()
  elseif stage == 1 and t > at + 12 then
    stage = 2 at = t
    local prs = {}
    for k = 1, #nodes do prs[#prs + 1] = { k, (k * 7) % #nodes + 1 } prs[#prs + 1] = { k, (k + math.floor(#nodes / 2) - 1) % #nodes + 1 } end
    pl:sendEvent('RlfNav', { pts = nodes, pairs = prs })
  elseif stage == 3 and t > at + 1 and runs then
    for k, r in ipairs(runs) do
      if not r.sent then
        r.sent = true
        local d = (r[2] - r[1]):length()
        r.npc:sendEvent('RlfGo', { k = k, dest = r[2], limit = math.max(20, d / 60 * 2.5) })
      end
    end
    if left == 0 or t > at + 130 then
      for _, r in ipairs(runs) do if r.npc and r.npc:isValid() then r.npc:remove() end end
      runs = nil
      nextPlace()
    end
  end
end }, eventHandlers = {
  RlfNavDone = function(d)
    local name = PLACES[i][1]
    for k = 1, #d.out, 8 do
      local a = {}
      for j = k, math.min(#d.out, k + 7) do a[#a + 1] = d.out[j] end
      print('RLF_LUA n_' .. name .. '_' .. math.floor(k / 8) .. ' {"nodes":' .. #nodes .. ',"on":' .. d.on .. ',"path":' .. q(a) .. '}')
    end
    runs = pick()
    left = #runs
    for _, r in ipairs(runs) do
      r.npc = world.createObject(NPC, 1)
      r.npc:addScript('scripts/rlfprobe/custom.lua')
      r.npc:teleport(PLACES[i][2], r[1], { onGround = true })
    end
    stage = 3 at = t
  end,
  RlfArrived = function(d)
    local r = runs and runs[d.k]
    if not r or r.npc.id ~= d.id.id then return end
    left = left - 1
    print(string.format('RLF_LUA t_%s_%d {"ok":%s,"t":%.1f,"len":%.0f,"straight":%.0f,"d":%.0f,"best":%.0f,"still":%.1f,"sp":%.1f}',
      PLACES[i][1], d.k, tostring(d.d < 64), d.t, d.len, (r[2] - r[1]):length(), d.d, d.best, d.still, d.sp))
  end,
} }
