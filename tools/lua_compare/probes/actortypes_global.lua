-- Etap 11B: sonda GLOBAL przypadku actortypes – types.Actor (obciążenie, udźwig, prędkości, złoto handlowe)
-- i types.NPC (dyspozycja, frakcje gracza i frakcja główna NPC, reputacja, wydalenie) – OpenMW 0.51 i port.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
-- JSON jednego poziomu (zagnieżdżone tablice – rekurencyjnie): liczby i wartości logiczne wprost, reszta jako tekst
local function js(x)
  if type(x) == 'number' or type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local function r1(x) return math.floor(x * 10 + 0.5) / 10 end
local function err(f) local ok, e = pcall(f); return ok and 'ok' or tostring(e):gsub('^.-:%d+: ', '') end
local t, stage, done = 0, 0, false
local function finish() if not done then done = true; print('RLF_LUA DONE'); core.quit() end end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    if stage == 0 and t > 2 then
      stage = 1
      local A, N = types.Actor, types.NPC
      local player = world.players[1]
      local npc
      for _, a in ipairs(world.activeActors) do
        if a.recordId == 'synth_mt_r3' then npc = a end
      end
      out('p_at_actor', { enc = r1(A.getEncumbrance(player)), cap = r1(A.getCapacity(player)),
        walk = r1(A.getWalkSpeed(player)), run = r1(A.getRunSpeed(player)), nwalk = r1(A.getWalkSpeed(npc)),
        nrun = r1(A.getRunSpeed(npc)), ncap = r1(A.getCapacity(npc)), nenc = r1(A.getEncumbrance(npc)),
        gold = A.getBarterGold(npc), alias = A.walkSpeed == A.getWalkSpeed })
      A.setBarterGold(npc, 123)
      local d0 = N.getBaseDisposition(npc, player)
      local dd0 = N.getDisposition(npc, player)
      N.modifyBaseDisposition(npc, player, 7)
      out('p_at_disp', { base0 = d0, derived0 = dd0, base1 = N.getBaseDisposition(npc, player),
        derived1 = N.getDisposition(npc, player), notPlayer = err(function() N.getDisposition(npc, npc) end) })
      local f = 'morag tong'
      local r = {}
      r.notMember = err(function() N.setFactionRank(player, f, 1) end)
      N.joinFaction(player, f)
      r.joined = N.getFactionRank(player, f)
      N.setFactionRank(player, f, 3)
      r.set3 = N.getFactionRank(player, f)
      N.modifyFactionRank(player, f, 2)
      r.mod2 = N.getFactionRank(player, f)
      N.modifyFactionRank(player, f, 100)
      r.modMax = N.getFactionRank(player, f)
      r.badRank = err(function() N.setFactionRank(player, f, 0) end)
      N.setFactionReputation(player, f, 5)
      N.modifyFactionReputation(player, f, 3)
      r.rep = N.getFactionReputation(player, f)
      N.expel(player, f)
      r.expelled = N.isExpelled(player, f)
      N.clearExpelled(player, f)
      r.cleared = N.isExpelled(player, f)
      N.leaveFaction(player, f)
      r.left = N.getFactionRank(player, f)
      r.npcJoin = err(function() N.joinFaction(npc, f) end)
      r.npcRank0 = N.getFactionRank(npc, f)
      N.modifyFactionRank(npc, f, 1)
      r.npcRank1 = N.getFactionRank(npc, f)
      r.npcOther = err(function() N.setFactionRank(npc, 'nosuchfaction', 1) end)
      out('p_at_fac', r)
    elseif stage == 1 and t > 2.5 then
      stage = 2
      for _, a in ipairs(world.activeActors) do
        if a.recordId == 'synth_mt_r3' then out('p_at_gold', { gold = types.Actor.getBarterGold(a) }) end
      end
    end
    if t > 30 then finish() end
  end },
  eventHandlers = { rlf_player_done = function() if stage >= 2 then finish() end end },
}
