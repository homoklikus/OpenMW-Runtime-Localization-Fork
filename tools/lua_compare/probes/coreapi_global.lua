-- Etap 11B: sonda GLOBAL – core.magic (efekty, czary, zaklęcia), contentFiles, GameObject, Cell, Inventory, world
-- (pauza, skala czasu, komórki, mwscript, vfx) i funkcje types bez wcześniejszego porównania z OpenMW 0.51.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local function js(x)
  if type(x) == 'number' then return x ~= x and '"nan"' or string.format('%.2f', x):gsub('^%-0%.00$', '0.00') end
  if type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local function try(f, ...) local r = { pcall(f, ...) }; if r[1] then return 'ok:' .. tostring(r[2]) end; local m = tostring(r[2]); if m:find('stack index') or m:find('bad argument') or m:find('attempt to') or m:find('no matching function call') then return 'err:type' end; return 'err:' .. (m:gsub('\n.*', ''):gsub('^%[string.-%]:%d+: ', ''):gsub('0x%x+', 'ADDR')) end
local function get(o, f) local ok, v = pcall(function() return o[f] end); if not ok then return '<err>' end; return v == nil and 'nil' or v end
local function v3(v) return { v.x, v.y, v.z } end
local ME = { 'id', 'icon', 'name', 'description', 'school', 'baseCost', 'harmful', 'continuousVfx', 'hasDuration', 'hasMagnitude',
  'isAppliedOnce', 'casterLinked', 'nonRecastable', 'particle', 'castStatic', 'hitStatic', 'areaStatic', 'bolt', 'castSound', 'hitSound',
  'areaSound', 'boltSound', 'hasAttribute', 'hasSkill', 'onSelf', 'onTouch', 'onTarget', 'unreflectable', 'allowsSpellmaking',
  'allowsEnchanting', 'negativeLight', 'speed' }
local EP = { 'id', 'affectedSkill', 'affectedAttribute', 'range', 'area', 'magnitudeMin', 'magnitudeMax', 'duration', 'index' }
local function effs(l)
  local r = {}
  for i, e in ipairs(l) do
    local t = { str = tostring(e), effect = e.effect and e.effect.id or 'nil', effStr = tostring(e.effect) }
    for _, f in ipairs(EP) do t[f] = get(e, f) end
    r[i] = t
  end
  return r
end
local function count(it) local n = 0; for _ in pairs(it) do n = n + 1 end; return n end
local function names(l) local r = {}; for _, o in ipairs(l) do r[#r + 1] = o.recordId .. 'x' .. o.count end; table.sort(r); return table.concat(r, ',') end
local CUST = 'scripts/rlfprobe/custom.lua'
local p, chest, npc, coin, split
local step = 0
local steps = {
  function()
    p = world.players[1]
    for _, o in ipairs(p.cell:getAll(types.Container)) do chest = o end
    for _, a in ipairs(p.cell:getAll(types.NPC)) do if a.recordId == 'synth_mt_r1' then npc = a end end
    local E = core.magic.effects.records
    out('m_eff_store', { n = #E, str = tostring(E), n2 = count(E), miss = tostring(E['nope']), one = tostring(E['fireshield']), idx = tostring(E[1]) })
    for i, e in ipairs(E) do
      local t = { str = tostring(e), color = e.color and e.color:asHex() }
      for _, f in ipairs(ME) do t[f] = get(e, f) end
      out('m_eff_' .. tostring(e.id), t)
    end
    local S = core.magic.spells.records
    out('m_sp_store', { n = #S, str = tostring(S), miss = tostring(S['nope']), rec = tostring(core.magic.spells.record('synth_heal')), rmiss = tostring(core.magic.spells.record('nope')) })
    for _, s in ipairs(S) do
      if s.id:sub(1, 9) ~= 'generated' and s.id:sub(1, 1) ~= '$' then
        out('m_sp_' .. s.id:gsub('[^%w]', '_'), { str = tostring(s), id = s.id, name = s.name, type = s.type, cost = s.cost, asf = s.alwaysSucceedFlag,
          ssf = s.starterSpellFlag, af = get(s, 'autocalcFlag'), ia = get(s, 'isAutocalc'), eff = effs(s.effects), n = #s.effects })
      end
    end
    local N = core.magic.enchantments.records
    out('m_en_store', { n = #N, str = tostring(N), miss = tostring(N['nope']) })
    for _, s in ipairs(N) do
      out('m_en_' .. tostring(s.id):gsub('[^%w]', '_'), { str = tostring(s), id = s.id, type = s.type, cost = s.cost, charge = s.charge,
        af = get(s, 'autocalcFlag'), ia = get(s, 'isAutocalc'), eff = effs(s.effects) })
    end
  end,
  function()
    local cf = core.contentFiles
    out('c_content', { l1 = cf.list[1], io = tostring(cf.indexOf('MWG_LuaCmp.ESM')), no = tostring(cf.indexOf('x.esm')), has = cf.has('mwg_luacmp.esm'),
      hasno = cf.has('x'), ro = try(function() cf.list[1] = 'a' end) })
    out('c_time', { gt = math.floor(core.getGameTime() / 600), wgt = math.abs(core.getGameTime() - world.getGameTime()) < 1, paused = core.isWorldPaused(),
      rfd = tostring(core.getRealFrameDuration), st = core.getSimulationTime() > 0 and core.getSimulationTime() == world.getSimulationTime() })
    out('c_obj_err', { scale = try(function() npc:setScale('x') end), unk = try(function() npc:addScript('nope.lua') end), rm = try(function() npc:removeScript(CUST) end),
      rmUnk = try(function() npc:removeScript('nope.lua') end), auto = try(function() npc:addScript('scripts/rlfprobe/global.lua') end), has0 = npc:hasScript(CUST), hasU = npc:hasScript('nope.lua'),
      act = try(function() npc:activateBy(chest) end) })
    out('c_obj', { pos = v3(chest.position), valid = chest:isValid(), pc = tostring(chest.parentContainer), cell = chest.cell.name, str = (tostring(chest):gsub('0x%x+', 'A')), eq = chest == chest, ne = chest == npc,
      cf = chest.contentFile, bad = try(function() return chest.nope end), badset = try(function() chest.position = nil end) })
    local st
    for _, o in ipairs(p.cell:getAll(types.Static)) do st = o end
    out('c_static', { add = try(function() st:addScript(CUST) end) })
    local c = p.cell
    out('c_cell', { all = #c:getAll(), npc = #c:getAll(types.NPC), misc = #c:getAll(types.Miscellaneous), door = #c:getAll(types.Door), id = c.id, ext = c.isExterior, gx = get(c, 'gridX'), ws = get(c, 'worldSpaceId'),
      bad = try(function() return c:getAll(5) end), str = tostring(c:getAll()) })
    local e = world.getExteriorCell(2, -3)
    out('c_ext', { id = e.id, gx = e.gridX, gy = e.gridY, ws = e.worldSpaceId, ext = e.isExterior, name = e.name, eq = e == world.getExteriorCell(2, -3), n = #e:getAll(),
      byWs = try(function() return world.getExteriorCell(1, 1, 'Lua Test Hall').id end), byCell = try(function() return world.getExteriorCell(1, 1, e).id end),
      badName = try(function() return world.getCellByName('No Such Cell') end), byNm = world.getCellByName('lua test hall').name })
    out('c_byname', { field = try(function() return world.getCellByName('Lua Test FIELD').id end), n = #world.getCellByName('lua test field'):getAll(), def = try(function() return world.getCellByName('sDefaultCellname').id end),
      byId = try(function() return world.getCellById('nope').id end), numx = try(world.getExteriorCell, 'a', 1), adv = try(world.advanceTime, 0/0), badrec = try(types.NPC.record, chest), badrec2 = try(types.Weapon.record, npc), badrec3 = try(types.Container.record, npc),
      unkset = try(function() chest.nope = 1 end), cont = try(types.Container.getCapacity, npc), door = try(types.Door.isOpen, npc), doorTel = try(types.Door.isTeleport, chest) })
    local A = types.Actor
    out('c_notactor', { spd = try(A.getWalkSpeed, chest), rs = try(A.getRunSpeed, chest), cs = try(A.getCurrentSpeed, chest), mv = try(A.canMove, chest), he = try(A.hasEquipped, chest, npc), eq = try(function() return #A.getEquipment(chest) end), sel = try(A.getSelectedEnchantedItem, chest),
      dead = try(A.isDead, chest), enc = try(A.getEncumbrance, chest), gold = try(A.getBarterGold, chest), sp = try(function() return #A.spells(chest) end), ae = try(function() return A.activeEffects(chest):getEffect('burden').magnitude end), ss = try(A.getSelectedSpell, chest),
      fac = try(types.NPC.getFactions, chest), rank = try(types.NPC.getFactionRank, chest, 'morag tong'), ww = try(types.NPC.isWerewolf, chest), disp = try(types.NPC.getBaseDisposition, chest, p), disp2 = try(types.NPC.getDisposition, npc, npc), exp = try(types.NPC.isExpelled, chest, 'morag tong'),
      cg = try(types.Player.isCharGenFinished, npc), pq = try(types.Player.quests, npc), crime = try(types.Player.getCrimeLevel, chest), kl = try(types.Lockable.getKeyRecord, npc), tr = try(types.Lockable.getTrapSpell, npc) })
    local far = {}
    local annex = world.getCellByName('Lua Test Annex')
    for _, o in ipairs(annex:getAll()) do
      far[o.recordId] = { p = v3(o.position), c = o.cell and o.cell.id, n = o.count, t = tostring(o.type), v = o:isValid(), e = o.enabled, z = o.rotation:getYaw(), cond = types.Item.objectIsInstance(o) and types.Item.itemData(o).condition or -1,
        lock = types.Lockable.objectIsInstance(o) and types.Lockable.getLockLevel(o) or -1 }
      if o.recordId == 'synth_sword' then
        local half = o:split(1)
        far.half = { cond = types.Item.itemData(half).condition, left = o.count, en = half.enabled }
        half:moveInto(types.Actor.inventory(p))
      elseif o.recordId == 'misc_synth_spoon' then
        o:teleport(p.cell, util.vector3(-50, 60, 5))
      end
    end
    far.n = #annex:getAll(); far.nw = #annex:getAll(types.Weapon)
    out('c_far', far)
    npc:addScript(CUST, { a = 1 }); npc:setScale(1.5)
    out('c_addnow', { has = npc:hasScript(CUST) })
    coin = world.createObject('misc_synth_spoon', 5)
    out('c_created', { cnt = coin.count, valid = coin:isValid(), en = coin.enabled, cell = tostring(coin.cell), pc = tostring(coin.parentContainer) })
    coin:moveInto(types.Container.inventory(chest))
  end,
  function()
    local farAfter = {}
    for _, o in ipairs(world.getCellByName('Lua Test Annex'):getAll()) do farAfter[o.recordId] = o.count end
    local spoon
    for _, o in ipairs(p.cell:getAll(types.Miscellaneous)) do if o.recordId == 'misc_synth_spoon' then spoon = { p = v3(o.position), sc = o.startingCell and o.startingCell.id } end end
    local sw = types.Actor.inventory(p):find('synth_sword')
    out('c_far2', { a = farAfter, sp = spoon, sw = sw and types.Item.itemData(sw).condition })
    out('c_scale', { s = npc.scale, has = npc:hasScript(CUST) })
    local inv = types.Container.inventory(chest)
    local it = inv:find('misc_synth_spoon')
    out('c_inv', { of = inv:countOf('misc_synth_spoon'), of0 = inv:countOf('nope'), find = it and it.recordId, fnil = tostring(inv:find('nope')), pc = it and it.parentContainer == chest,
      cell = it and tostring(it.cell), cnt = it and it.count, misc = #inv:getAll(types.Miscellaneous), w = #inv:getAll(types.Weapon), str = (tostring(inv):gsub('0x%x+', 'A')),
      badType = try(function() return inv:getAll(types.NPC) end) })
    split = it:split(2)
    out('c_split', { cnt = split.count, left = it.count, id = split.recordId, valid = split:isValid(), cell = tostring(split.cell) ~= 'nil', en = split.enabled, bad = try(function() return it:split(100) end), zero = try(function() return it:split(0) end),
      dis = try(function() it.enabled = false end) })
    split:teleport(p.cell, util.vector3(50, 60, 5))
    npc:removeScript(CUST)
    out('c_rm', { has = npc:hasScript(CUST), again = try(function() npc:removeScript(CUST) end) })
  end,
  function()
    local inv = types.Container.inventory(chest)
    out('c_split2', { of = inv:countOf('misc_synth_spoon'), n = split.count, cell = split.cell and split.cell.name, pos = split.position and { split.position.x, split.position.y } })
    split:remove(1)
    out('c_remove', { n = split.count, bad = try(function() split:remove(9) end), neg = try(function() split:remove(-1) end) })
    npc:setScale(1)
    -- pauza i skala czasu
    world.pause('mwg'); world.pause()
    local t = {}; for k, v in pairs(world.getPausedTags()) do t[k] = v end
    out('w_pause', { t = t, p = world.isWorldPaused(), c = core.isWorldPaused() })
    world.unpause('mwg'); world.unpause('unknown')
    local t2 = {}; for k, v in pairs(world.getPausedTags()) do t2[k] = v end
    out('w_unpause', { t = t2, p = world.isWorldPaused() })
    world.unpause()
    out('w_unpause2', { p = world.isWorldPaused(), n = count(world.getPausedTags()) })
    world.setSimulationTimeScale(2)
    out('w_scale0', { s = world.getSimulationTimeScale(), nan = try(world.setSimulationTimeScale, 0/0), gts = try(world.setGameTimeScale, 1/0), adv = try(world.advanceTime, -1), adv0 = try(world.advanceTime, 0) })
  end,
  function()
    out('w_scale', { s = world.getSimulationTimeScale(), c = core.getSimulationTimeScale() })
    world.setSimulationTimeScale(1)
    local G = world.mwscript.getGlobalVariables(p)
    G.gamehour = 13.5
    G.day = 7.9
    local hasPc, n = false, 0
    for k, v in pairs(G) do n = n + 1; if tostring(k):lower() == 'gamehour' then hasPc = true end end
    out('w_mws', { h = G.gamehour, H = G.GameHour, d = G.day, miss = tostring(G.nope), str = tostring(G), len = #G == n, has = hasPc, set = try(function() G.nope = 1 end), badp = try(function() return world.mwscript.getGlobalVariables(npc) end),
      loc = tostring(world.mwscript.getLocalScript(npc)), glob = tostring(world.mwscript.getGlobalScript('nope')), badg = try(function() return world.mwscript.getGlobalScript('x', npc) end) })
    local gl = {}
    for i, k in ipairs({ 1, 2, 17, 0, 18 }) do gl[tostring(k)] = tostring(G[k]) end
    local gn = {}
    for k, v in pairs(G) do gn[#gn + 1] = k end
    out('w_glist', { i = gl, names = table.concat(gn, ','), n = #G })
    out('w_vfx', { ok = try(world.vfx.spawn, 'meshes/mwg/cmp_door.nif', util.vector3(0, 0, 0)), opt = try(world.vfx.spawn, 'meshes/mwg/cmp_door.nif', util.vector3(0, 0, 0), { vfxId = 'a', loop = true, scale = 2 }),
      rm = try(world.vfx.remove, 'a'), bad = try(world.vfx.spawn, 1, 2), badrm = try(world.vfx.remove) })
    out('w_players', { n = #world.players, t = tostring(world.players[1].type), nil2 = tostring(world.players[2]), str = tostring(world.players) })
  end,
  function()
    local A, D, L, P = types.Actor, types.Door, types.Lockable, types.Player
    out('t_actor', { dead = A.isDeathFinished(npc), rng = A.isInActorsProcessingRange(npc), move = A.canMove(npc), pmove = A.canMove(p), st = A.getStance(npc), he = try(A.hasEquipped, npc, p),
      sel = tostring(A.getSelectedEnchantedItem(p)), badst = try(A.setStance, npc, 1), badact = try(A.getStance, chest), itemErr = try(A.isDeathFinished, chest) })
    local door; for _, d in ipairs(p.cell:getAll(types.Door)) do if d.recordId == 'mwg_cmp_door' then door = d end end
    out('t_lock0', { ll = L.getLockLevel(chest), l = L.isLocked(chest), tel = D.isTeleport(door), key = tostring(L.getKeyRecord(chest)), trap = tostring(L.getTrapSpell(chest)), bad = try(L.isLocked, npc), dl = L.getLockLevel(door) })
    L.lock(chest, 40)
    out('t_lock1', { ll = L.getLockLevel(chest), l = L.isLocked(chest) })
    L.unlock(chest)
    out('t_lock2', { ll = L.getLockLevel(chest), l = L.isLocked(chest) })
    L.lock(chest)
    out('t_lock3', { ll = L.getLockLevel(chest), l = L.isLocked(chest) })
    L.unlock(chest)
    out('t_disp', { b = types.NPC.getBaseDisposition(npc, p), set = try(types.NPC.setBaseDisposition, npc, p, 77), g = types.NPC.getBaseDisposition(npc, p), mod = try(types.NPC.modifyBaseDisposition, npc, p, -7), g2 = types.NPC.getBaseDisposition(npc, p), bad = try(types.NPC.setBaseDisposition, npc, npc, 3) })
    out('t_crime', { l = P.getCrimeLevel(p), set = try(P.setCrimeLevel, p, 123), l2 = P.getCrimeLevel(p), bad = try(P.getCrimeLevel, npc), menu = try(P.sendMenuEvent, p, 'x', { 1 }), menuBad = try(P.sendMenuEvent, npc, 'x') })
    P.setCrimeLevel(p, 0)
    out('t_ww', { w = types.NPC.isWerewolf(p), w2 = types.NPC.isWerewolf(npc), set = try(types.NPC.setWerewolf, npc, true) })
    out('t_switch', { j = P.getControlSwitch(p, P.CONTROL_SWITCH.Jumping), set = try(P.setControlSwitch, p, P.CONTROL_SWITCH.Jumping, false), j2 = P.getControlSwitch(p, P.CONTROL_SWITCH.Jumping), bad = try(P.getControlSwitch, p, 'nope'), badN = try(P.getControlSwitch, npc, 'playerjumping') })
    P.setControlSwitch(p, P.CONTROL_SWITCH.Jumping, true)
    local E4 = {}
    for _, n in ipairs({ 'Activator', 'Ammunition', 'Armor', 'Book', 'Clothing', 'Door', 'Flora', 'Terminal', 'Ingredient', 'ItemMod', 'Light', 'Miscellaneous', 'MovableStatic', 'Potion', 'Static', 'StaticCollection', 'Weapon' }) do
      local T = types['ESM4' .. n]
      local ks = {}
      for k in pairs(T) do ks[#ks + 1] = k end
      table.sort(ks)
      E4[n] = { s = tostring(T), k = table.concat(ks, ','), base = tostring(T.baseType), inst = T.objectIsInstance(npc), rec = try(function() return #T.records end) }
    end
    out('t_esm4', E4)
    out('t_esm4b', { door = try(types.ESM4Door.isTeleport, door), rec = try(types.ESM4Door.record, 'x'), term = try(types.ESM4Terminal.record, 'x'), dst = try(types.ESM4Door.destCell, door) })
  end,
  function()
    out('t_ww2', { w2 = types.NPC.isWerewolf(npc) })
    npc:remove()
    out('c_gone', { v = npc:isValid(), n = npc.count })
  end,
  function()
    out('c_gone2', { v = npc:isValid(), n = try(function() return npc.count end), tele = try(function() npc:teleport('Lua Test Hall', util.vector3(0, 0, 0)) end) })
    print('RLF_LUA DONE'); core.quit()
  end,
}
local t = 0
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 1 or step >= #steps then return end
  t = 0.5; step = step + 1
  local ok, e = pcall(steps[step])
  if not ok then out('step_error_' .. step, tostring(e)) end
end } }
