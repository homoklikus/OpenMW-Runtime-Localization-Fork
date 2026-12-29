-- Losowe czary i mikstury na losowym aktorze: część GLOBAL – komórka, aktor, dwa działania (czar, mikstura, zaklęcie przedmiotu), migawki po czasie.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local A = types.Actor
local SEED, COUNT = @SCENARIO@, @COUNT@
local TIMES = { 0.5, 2, 5, 9 }
local CHARGEN = 'Seyda Neen, Census and Excise Office'
local st = 0
local function reseed(k) st = (SEED * 7919 + k * 104729 + 424243) % 2147483647 end
local function rnd(n) st = (st * 48271) % 2147483647 return st % n + 1 end
local cells, src, i, stage, at, t = nil, {}, 0, 0, 0, 0
local a, acts, step, near0
local SKIP = { divineintervention = true, almsiviintervention = true, recall = true, mark = true }
-- tylko efekty o stałej sile: wynik nie zależy od rzutu
local function fixed(r)
  if #r.effects == 0 then return false end
  for _, e in ipairs(r.effects) do if e.magnitudeMin ~= e.magnitudeMax or SKIP[e.id] then return false end end
  return true
end
local function collect()
  local sp, po, en = {}, {}, {}
  for _, r in ipairs(core.magic.spells.records) do
    if (r.type == core.magic.SPELL_TYPE.Spell or r.type == core.magic.SPELL_TYPE.Power) and fixed(r) then sp[#sp + 1] = r.id end
  end
  for _, r in ipairs(types.Potion.records) do if fixed(r) then po[#po + 1] = r.id end end
  for _, ty in ipairs({ types.Weapon, types.Clothing, types.Armor, types.Book }) do
    for _, r in ipairs(ty.records) do
      local e = r.enchant and r.enchant ~= '' and core.magic.enchantments.records[r.enchant]
      if e and e.type ~= core.magic.ENCHANTMENT_TYPE.ConstantEffect and fixed(e) then en[#en + 1] = r.id end
    end
  end
  for _, l in ipairs({ sp, po, en }) do table.sort(l) end
  src = { sp, po, en }
  print(string.format('RLF_INFO czary %d mikstury %d przedmioty %d', #sp, #po, #en))
end
local function count() local n = 0 for _, x in ipairs(world.activeActors) do if not types.Player.objectIsInstance(x) then n = n + 1 end end return n end
local function effectsOf(kind, id)
  if kind == 1 then return core.magic.spells.records[id].effects end
  if kind == 2 then return types.Potion.records[id].effects end
  for _, ty in ipairs({ types.Weapon, types.Clothing, types.Armor, types.Book }) do local r = ty.records[id] if r then return core.magic.enchantments.records[r.enchant].effects end end
end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    local p = world.players[1]
    if not cells and t > 1 then
      cells = {}
      for _, c in ipairs(world.cells) do if not c.isExterior and c.name ~= '' and c.name ~= CHARGEN then cells[#cells + 1] = c.name end end
      table.sort(cells)
      collect()
      stage = 1
    elseif stage == 1 then
      i = i + 1
      if i > COUNT then stage = 9 print('RLF_LUA DONE') return end
      reseed(i)
      local cell
      a = nil
      for _ = 1, 60 do
        cell = world.getCellByName(cells[rnd(#cells)])
        local l = {}
        for _, ty in ipairs({ types.NPC, types.Creature }) do
          for _, x in ipairs(cell:getAll(ty)) do if x.enabled and x.contentFile and x.contentFile ~= '' and not types.Player.objectIsInstance(x) and not A.isDead(x) then l[#l + 1] = x end end
        end
        table.sort(l, function(x, y) return x.id < y.id end)
        if #l > 0 then a = l[rnd(#l)] break end
      end
      acts = {}
      local ids = {}
      for _ = 1, 2 do
        local k = ({ 1, 1, 1, 2, 2, 3 })[rnd(6)]
        local id = src[k][rnd(#src[k])]
        acts[#acts + 1] = { k, id }
        ids[#ids + 1] = id
      end
      print(string.format('RLF_CASE g%03d %s %s: %s', i, cell.name, a.recordId, table.concat(ids, ' + ')))
      p:sendEvent('RaiReset')
      p:teleport(cell, a.startingPosition + util.vector3(300, 0, 10), { onGround = true })
      stage, at = 2, t
    elseif stage == 2 and t > at + 1.5 then
      if not a:hasScript('scripts/rlfprobe/custom.lua') then a:addScript('scripts/rlfprobe/custom.lua') end
      stage, at, step = 3, t, 0
      near0 = count()
    elseif stage == 3 and step == 0 and t > at + 0.3 then
      if not a.enabled or a.cell ~= p.cell then print(string.format('RLF_INFO g%03d wyłączony przez skrypt', i)) stage = 1 return end
      a:sendEvent('RmgState', 0)
      step, at = 0.5, t
    elseif stage == 3 and step == 0.5 and t > at + 0.1 then
      step, at = 1, t
      for n, x in ipairs(acts) do
        local idx = {}
        for q = 1, #effectsOf(x[1], x[2]) do idx[q] = q - 1 end
        A.activeSpells(a):add({ id = x[2], effects = idx, caster = a, ignoreResistances = true, ignoreReflect = true, ignoreSpellAbsorption = true, stackable = x[1] == 2 })
      end
    elseif stage == 3 and step >= 1 and step <= #TIMES and t > at + TIMES[step] then
      a:sendEvent('RmgState', step)
      step = step + 1
      if step > #TIMES then stage, at = 4, t end
    elseif stage == 4 and t > at + 0.3 then
      print(string.format('RLF_LUA g%03d_n {"near":%d}', i, count() - near0))
      stage = 1
    end
  end },
  eventHandlers = { RmgOut = function(d) print(string.format('RLF_LUA g%03d_t%d %s', i, d.k, d.s)) end },
}
