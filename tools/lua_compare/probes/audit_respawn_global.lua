-- Audyt 2026-12: odradzanie (CellStore::respawn) – ciała, NPC i stworzenia z flagą „Respawns”, listy stworzeń,
-- pojemniki po iMonthsToRespawn. Aktorzy komórki startowej zabici z Lua, upływ czasu world.advanceTime, wyjście do
-- wnętrza i powrót; po każdym etapie stan tych samych obiektów.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')

local t, step, wait, home, cell, watch, boxes = 0, 0, 0, nil, nil, {}, {}
local function real(o) return not types.Player.objectIsInstance(o) end
local function snap(k)
  local L = {}
  for _, w in ipairs(watch) do
    local o = w.o
    local s = w.name .. '='
    if not o:isValid() or o.count == 0 then s = s .. 'gone'
    else s = s .. (types.Actor.isDead(o) and 'dead' or 'alive') .. ':' .. (((o.position - w.p):length() < 100) and 'home' or 'moved') end
    L[#L + 1] = s
  end
  for _, b in ipairs(boxes) do
    local c = {}
    for _, i in ipairs(types.Container.content(b.o):getAll()) do c[#c + 1] = i.recordId .. '*' .. i.count end
    table.sort(c)
    L[#L + 1] = b.name .. '=' .. (#c > 0 and table.concat(c, ',') or 'empty')
  end
  -- wszyscy żywi i martwi aktorzy komórki wg rekordu (nowe obiekty z list stworzeń mają inną tożsamość)
  local n = {}
  for _, ty in ipairs({ types.NPC, types.Creature }) do
    for _, o in ipairs(cell:getAll(ty)) do
      if real(o) and o.enabled and o.count > 0 then local key = o.recordId .. (types.Actor.isDead(o) and '!' or '') n[key] = (n[key] or 0) + 1 end
    end
  end
  local ks = {}
  for a, c in pairs(n) do ks[#ks + 1] = a .. '*' .. c end
  table.sort(ks)
  table.sort(L)
  print('RLF_LUA ' .. k .. ' {"watch":"' .. table.concat(L, ' ') .. '","all":"' .. table.concat(ks, ' ') .. '"}')
end
local function kill() for _, w in ipairs(watch) do if w.o:isValid() and w.o.count > 0 and not types.Actor.isDead(w.o) then w.o:sendEvent('RlfKill', {}) end end end
local function out() world.players[1]:teleport('', util.vector3(home[2].x + 90000, home[2].y + 90000, 3000), { onGround = true }) end
local function back() world.players[1]:teleport(home[1], home[2], { onGround = true }) end
local S = {
  { 2, function()     -- dane gry: ta sama komórka w obu silnikach (Seyda Neen, brzeg komórki startowej bywa różny)
    local ok, c = pcall(world.getExteriorCell, -2, -9)
    if ok and c and c.name == 'Seyda Neen' then world.players[1]:teleport('', util.vector3(-11288, -70632, 400), { onGround = true }) end
  end },
  { 4, function()
    local p = world.players[1]
    home, cell = { p.cell.name, p.position }, p.cell
    local list = {}
    for _, ty in ipairs({ types.NPC, types.Creature }) do for _, o in ipairs(cell:getAll(ty)) do if real(o) and o.enabled then list[#list + 1] = o end end end
    for _, o in ipairs(list) do
      watch[#watch + 1] = { o = o, p = o.startingPosition, name = o.recordId .. (o.contentFile and '' or '@') }
      o:addScript('scripts/rlfprobe/custom.lua')
    end
    for _, o in ipairs(cell:getAll(types.Container)) do
      boxes[#boxes + 1] = { o = o, name = o.recordId .. '/' .. tostring(types.Container.record(o).isRespawning) }
    end
    snap('r0') kill() end },
  { 6, function() snap('r1_dead') out() end },
  { 3, function() world.advanceTime(60) back() end },
  { 4, function() snap('r2_60h') out() end },
  { 3, function() world.advanceTime(20) back() end },
  { 4, function() snap('r3_80h') kill() end },
  { 6, function() for _, b in ipairs(boxes) do types.Container.content(b.o):resolve() for _, i in ipairs(types.Container.content(b.o):getAll()) do i:remove() end end end },
  { 1, function() snap('r4_dead2') out() end },
  { 3, function() world.advanceTime(24 * 125) back() end },
  { 4, function() snap('r5_125d') print('RLF_LUA DONE') core.quit() end },
}
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local s = S[step + 1]
  if s and t >= wait + s[1] then step = step + 1 wait = t s[2]() end
end } }
