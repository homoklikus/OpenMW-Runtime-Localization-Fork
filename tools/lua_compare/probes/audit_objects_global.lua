-- Audyt 2026-12: tożsamość obiektów utworzonych z Lua (createObject → teleport → zdarzenia lokalne, listy komórki),
-- własność (owner), cel drzwi komórki spoza sceny, znaczniki w getAll, skala i obrót po teleporcie.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local NPC
local t, stage, npc, sp, tele = 0, 0, nil, nil, 0
local pick, was
local live = world.activeActors                 -- zapamiętana raz lista sceny jest żywa (ObjectLists::updateList)
local function s(v)
  if type(v) == 'boolean' then return tostring(v) end
  if type(v) == 'number' then return string.format('%.4g', v) end
  return '"' .. tostring(v):gsub('\\', '\\\\'):gsub('"', "'") .. '"'
end
local function out(k, d)
  local ks, o = {}, {}
  for a in pairs(d) do ks[#ks + 1] = a end
  table.sort(ks)
  for _, a in ipairs(ks) do o[#o + 1] = '"' .. a .. '":' .. s(d[a]) end
  print('RLF_LUA ' .. k .. ' {' .. table.concat(o, ',') .. '}')
end
local function try(f, ...) local ok, e = pcall(f, ...) return ok and 'ok' or 'err:' .. tostring(e):match('[^\n]*'):gsub('^.-%d+: ', '') end
local function own(o) return tostring(o.owner.recordId) .. ',' .. tostring(o.owner.factionId) .. ',' .. tostring(o.owner.factionRank) end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local p = world.players[1]
  if t > 20 then print('RLF_LUA DONE') core.quit() return end
  if stage == 0 and t > 1 then
    stage = 1
    for _, a in ipairs(world.activeActors) do
      if types.NPC.objectIsInstance(a) and not types.Player.objectIsInstance(a) and (NPC == nil or a.recordId < NPC) then NPC = a.recordId end
    end
    npc = world.createObject(NPC, 1)
    npc:addScript('scripts/rlfprobe/custom.lua')
    npc:teleport(p.cell, p.position + util.vector3(100, 60, 0), { rotation = util.transform.rotateZ(1) })
    sp = world.createObject('misc_synth_spoon', 3)
    out('o_new', { own = own(sp), str = tostring(sp.owner):gsub('0x%x+', 'X'), cell = tostring(sp.cell), en = sp.enabled, cnt = sp.count })
    sp.owner.recordId = NPC
    sp:teleport(p.cell, p.position + util.vector3(0, 80, 10))
  elseif stage == 1 and t > 2 then
    stage = 2
    local fn, fs, mark = false, false, 0
    for _, o in ipairs(p.cell:getAll()) do
      if o == npc then fn = o.id == npc.id end
      if o == sp then fs = o.id == sp.id end
      if o.recordId == 'northmarker' or o.recordId == 'divinemarker' or o.recordId == 'prisonmarker' or o.recordId == 'templemarker' then mark = mark + 1 end
    end
    local act = false
    for _, o in ipairs(world.activeActors) do if o == npc then act = true end end
    local inlive = false
    for _, o in ipairs(live) do if o == npc then inlive = true end end
    out('o_ident', { live = inlive, livesame = #live == #world.activeActors, npc = fn, spoon = fs, markers = mark, active = act, cnt = sp.count, rot = npc.rotation:getYaw(), valid = npc:isValid() })
    out('o_own', { set = own(sp), badrec = try(function() sp.owner.recordId = 'nope_npc' end), badfac = try(function() sp.owner.factionId = 'nope_fac' end),
      clear = (function() sp.owner.recordId = nil return own(sp) end)(), rank = (function() sp.owner.factionRank = 3 return own(sp) end)(),
      new = try(function() sp.owner.other = 1 end), set2 = try(function() sp.owner = nil end) })
    npc:sendEvent('RlfPing', { v = 7 })
  elseif stage == 2 and t > 3 then
    stage = 3
    sp:setScale(1.5)
    npc:teleport(p.cell, p.position + util.vector3(-100, 60, 0))
  elseif stage == 3 and t > 4 then
    stage = 4
    npc:sendEvent('RlfPing', { v = 8 })
    out('o_scale', { sc = sp.scale, start = (sp.startingPosition - sp.position):length() < 1 })
    sp:remove(1)
  elseif stage == 4 and t > 5 then
    stage = 5
    out('o_end', { cnt = sp.count, tele = tele > 0 })
    npc:remove()
  elseif stage == 5 and t > 6 then
    out('o_removed', { valid = npc:isValid(), cnt = npc.count })
    p:teleport('Lua Test Annex', util.vector3(0, 0, 10))
    stage = 6
  elseif stage == 6 and t > 7.5 then
    -- podniesiony przedmiot (ActionTake) to nadal ten sam obiekt, teraz w ekwipunku
    for _, o in ipairs(p.cell:getAll(types.Weapon)) do if o.contentFile and o.count == 1 and (pick == nil or o.id < pick.id) then pick = o end end
    if pick then was = { id = pick.id, pos = pick.position, file = pick.contentFile } pick:activateBy(p) end
    stage = 7
  elseif stage == 7 and t > 8.5 then
    if pick then
      local inv = types.Actor.inventory(p):find(pick.recordId)
      out('o_picked', { valid = pick:isValid(), cnt = pick.count, id = pick.id == was.id, file = pick.contentFile == was.file, pos = (pick.position - was.pos):length() < 0.5,
        same = inv == pick, rec = pick.recordId, cell = tostring(pick.cell) })
    else out('o_picked', { none = true }) end
    print('RLF_LUA DONE') core.quit() stage = 9
  end
end }, eventHandlers = {
  RlfPong = function(d) out('o_pong' .. d.v, { same = d.obj == npc, id = d.id == npc.id, rec = d.obj.recordId }) end,
  RlfActive = function(d) out('o_active', { same = d.obj == npc, id = d.id == npc.id }) end,
  RlfTele = function(d) tele = tele + (d.id == npc.id and 1 or 0) end,
} }
