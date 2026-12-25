-- Etap 11C: magia Tamriel Data w Lua (summons, blink, banish, wabbajack, distract, resartus, slow time, corruption) –
-- skutek każdego czaru w świecie gry; wartości losowe tylko jako prawda/fałsz.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local A = types.Actor
local t, i, wait = 0, 0, 0
local S = {}
local function q(v) if type(v) == 'string' then return '"' .. v:gsub('"', "'") .. '"' elseif v == nil then return 'null' else return tostring(v) end end
local function out(k, d)
  local ks, o = {}, {}
  for a in pairs(d) do ks[#ks + 1] = a end
  table.sort(ks)
  for _, a in ipairs(ks) do o[#o + 1] = '"' .. a .. '":' .. q(d[a]) end
  print('RLF_LUA ' .. k .. ' {' .. table.concat(o, ',') .. '}')
end
local function P() return world.players[1] end
local function cast(target, id, caster)
  local ok, e = pcall(function()
    A.activeSpells(target):add({ id = id, effects = { 0 }, caster = caster, ignoreResistances = true, ignoreSpellAbsorption = true, ignoreReflect = true })
  end)
  if not ok then out('cast_err_' .. id, { e = tostring(e):match('[^\n]*') }) end
end
local function drop(target, id) for _, s in pairs(A.activeSpells(target)) do if s.id == id:lower() then A.activeSpells(target):remove(s.activeSpellId) end end end
local function near(o, r) return o:isValid() and o.count > 0 and o.cell and P().cell:isInSameSpace(o) and (o.position - P().position):length() < r end
local function creatures()
  local l = {}
  for _, o in ipairs(world.activeActors) do if types.Creature.objectIsInstance(o) and near(o, 600) then l[#l + 1] = o.recordId end end
  table.sort(l)
  return table.concat(l, ',')
end
local function place(id, x, y)
  local o = world.createObject(id, 1)
  o:teleport(P().cell, P().position + util.vector3(x, y, 20), { onGround = true })
  return o
end
local function spellWith(effect)
  local l = {}
  for _, s in pairs(core.magic.spells.records) do for _, e in pairs(s.effects) do if e.id == effect then l[#l + 1] = s.id end end end
  if #l == 0 then                                   -- brak czaru: zaklęty przedmiot z tym efektem (activeSpells:add po id przedmiotu)
    for _, ty in ipairs({ 'Weapon', 'Clothing', 'Armor', 'Book' }) do for _, r in pairs(types[ty].records) do
      local en = r.enchant and core.magic.enchantments.records[r.enchant]
      if en then for _, e in pairs(en.effects) do if e.id == effect then l[#l + 1] = r.id end end end
    end end
  end
  table.sort(l)
  return l[1]
end
local function summon(id)
  return { 1, function() S.before = creatures() cast(P(), id, P()) end }, { 3, function() out('sum_' .. id, { before = S.before, now = creatures() }) drop(P(), id) end },
    { 2, function() out('unsum_' .. id, { now = creatures() }) end }
end
local steps = {}
local function add(...) for _, s in ipairs({ ... }) do steps[#steps + 1] = s end end
-- to samo miejsce w obu silnikach (port zaczyna przy drzwiach, OpenMW na środku komórki)
add({ 0, function() P():teleport('', util.vector3(-12288, -69632, 0), { onGround = true }) end })
add({ 3, function() P():sendEvent('RlfHealth') S.home, S.cell = P().position, P().cell out('start', { cell = P().cell.id, god = 1 }) end })
for _, id in ipairs({ 'T_Com_Cnj_SummonDevourer', 'T_Com_Cnj_SummonOgrim', 'T_Com_Cnj_SummonDremoraArcher', 'T_Com_Cnj_SummonSeducer' }) do add(summon(id)) end
add({ 0, function() S.p0 = P().position cast(P(), 'T_Com_Mys_Blink', P()) end },
  { 2, function()
    local d = P().position - S.p0
    print('RLF_DBG blink ' .. tostring(d)) out('blink', { moved = d:length() > 40, far = d:length() <= 50 * 22.1 + 60 })
    P():teleport(S.cell, S.home, { onGround = true })
  end },
  { 1, function()
    S.w = world.createObject('devil spear', 1)
    types.Item.itemData(S.w).condition = 100
    S.w:moveInto(A.inventory(P()))
  end },
  { 1, function() P():sendEvent('RlfEquip', 'devil spear') end },
  { 1, function()
    local e = A.getEquipment(P(), A.EQUIPMENT_SLOT.CarriedRight)
    S.we = e
    S.c0 = e and types.Item.itemData(e).condition
    cast(P(), 'T_Com_Res_WeaponResartus', P())
  end },
  { 2, function()
    local c = S.we and types.Item.itemData(S.we).condition
    out('resartus', { had = S.we ~= nil, start = S.c0, more = c and c > S.c0, le = c and c - S.c0 <= 20 })
  end },
  { 0, function() S.scamp = place('scamp', 150, 100) end },
  { 1, function() S.lvl = A.stats.level(S.scamp).current A.stats.dynamic.health(S.scamp) cast(S.scamp, 'T_Com_Mys_BanishDaedra', P()) end },
  { 5, function()
    local box = 0
    for _, o in ipairs(P().cell:getAll(types.Container)) do if o.recordId == 't_glb_banishdae_empty' and (o.position - P().position):length() < 700 then box = box + 1 end end
    out('banish', { cell = S.scamp.cell and S.scamp.cell.id, dead = A.isDead(S.scamp), box = box, lvl = S.lvl })
  end },
  { 0, function() S.crab = place('mudcrab', -150, 100) end },
  { 1, function() S.wab = spellWith('t_alteration_wabbajack') out('wab_spell', { id = S.wab }) if S.wab then cast(S.crab, S.wab, P()) end end },
  { 3, function()
    local c = S.crab.cell and S.crab.cell.id
    local n = 0
    for _, o in ipairs(world.activeActors) do if types.Creature.objectIsInstance(o) and near(o, 1500) then
      print('RLF_DBG wab', o.recordId, A.isDead(o), o.position - P().position)
      for _, s in pairs(A.activeSpells(o)) do if s.id == 't_dae_alt_uni_wabbajacktrans' then S.morph = o end end end end
    for _, o in ipairs(world.activeActors) do if types.Creature.objectIsInstance(o) and near(o, 1500) then
      for _, s in pairs(A.activeSpells(o)) do if s.id == 't_dae_alt_uni_wabbajacktrans' then n = n + 1 end end end end
    out('wabbajack', { cell = c, morphed = n })
  end },
  { 17, function()
    local n = 0
    for _, o in ipairs(world.activeActors) do for _, s in pairs(A.activeSpells(o)) do if s.id == 't_dae_alt_uni_wabbajacktrans' then n = n + 1 end end end
    print('RLF_DBG wab_end', S.crab.cell and S.crab.cell.id, S.crab.position, S.morph and S.morph:isValid() and S.morph.count, S.morph and S.morph:isValid() and A.isDead(S.morph))
    out('wabbajack_end', { home = S.crab.cell == P().cell, morphed = n })
  end },
  { 0, function()
    local id
    for _, a in ipairs(world.activeActors) do if types.NPC.objectIsInstance(a) and not types.Player.objectIsInstance(a) and (id == nil or a.recordId < id) then id = a.recordId end end
    S.npc = place(id, 0, 250)
  end },
  { 2, function() S.n0 = S.npc.position cast(S.npc, 'T_Com_Ilu_DistractHumanoid', P()) end },
  { 4, function() out('distract', { moved = (S.npc.position - S.n0):length() > 30, eff = A.activeEffects(S.npc):getEffect('t_illusion_distracthumanoid').magnitude }) drop(S.npc, 'T_Com_Ilu_DistractHumanoid') end },
  { 1, function() out('distract_end', { eff = A.activeEffects(S.npc):getEffect('t_illusion_distracthumanoid').magnitude, hello = A.stats.ai.hello(S.npc).base }) end },
  { 0, function() S.slow = spellWith('t_mysticism_slowtime') S.fc = spellWith('t_restoration_fortifycasting') out('spells', { slow = S.slow, fc = S.fc }) if S.slow then cast(P(), S.slow, P()) end if S.fc then cast(P(), S.fc, P()) end end },
  { 1, function() out('slow', { scale = world.getSimulationTimeScale(), sound = A.activeEffects(P()):getEffect('sound').magnitude }) if S.slow then drop(P(), S.slow) end if S.fc then drop(P(), S.fc) end end },
  { 2, function() out('slow_end', { scale = world.getSimulationTimeScale(), sound = A.activeEffects(P()):getEffect('sound').magnitude }) end },
  { 0, function() cast(P(), 'T_Nor_Mys_KynesIntervention', P()) end },
  { 2, function() out('kyne', { cell = P().cell.id }) end },
  { 0, function() S.cor = spellWith('t_conjuration_corruption') S.rat = place('rat', 200, 0) out('cor_spell', { id = S.cor }) end },
  { 1, function() if S.cor then cast(S.rat, S.cor, P()) end S.before = creatures() end },
  { 3, function() out('corruption', { before = S.before, now = creatures() }) end },
  { 0, function() cast(P(), 'T_Com_Mys_ReflectDamage', P()) end },
  { 1, function() local m = A.activeEffects(P()):getEffect('t_mysticism_reflectdmg').magnitude out('reflect', { ok = m >= 10 and m <= 20 }) end })
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 2 then return end
  local s = steps[i + 1]
  if s == nil then print('RLF_LUA DONE') core.quit() return end
  wait = wait + dt
  if wait < s[1] then return end
  wait, i = 0, i + 1
  local ok, e = pcall(s[2])
  if not ok then out('step_' .. i, { err = tostring(e):match('[^\n]*'):gsub('^.-%d+: ', '') }) end
end } }
