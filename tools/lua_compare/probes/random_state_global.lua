-- Losowe sytuacje: część GLOBAL – teleport do losowej komórki z NPC, przedmioty, frakcje, grzywna, czary na NPC, migawka NPC.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local cells
local function cellList()
  if cells then return cells end
  cells = {}
  for _, c in ipairs(world.cells) do
    if not c.isExterior and c.name ~= '' then
      local n, calm = 0, true                        -- bez komórek z wrogami: walka zmieniałaby stan w losowej chwili
      for _, o in ipairs(c:getAll(types.NPC)) do
        if not types.Player.objectIsInstance(o) and o.enabled then
          n = n + 1
          if types.Actor.stats.ai.fight(o).base > 60 then calm = false end
        end
      end
      if #c:getAll(types.Creature) > 0 then calm = false end
      if n > 0 and calm then cells[#cells + 1] = c.name end
    end
  end
  table.sort(cells)
  return cells
end
local function reply(p, name, d) p:sendEvent('MwgR', { name = name, data = d }) end
return { eventHandlers = {
  MwgCells = function(p) reply(p, 'cells', cellList()) end,
  MwgGo = function(d)
    local c = world.getCellByName(d.cell)
    local l = {}
    for _, o in ipairs(c:getAll(types.NPC)) do
      if not types.Player.objectIsInstance(o) and o.enabled and not types.Actor.isDead(o) then l[#l + 1] = o end
    end
    table.sort(l, function(a, b) return a.id < b.id end)
    local o = l[1]
    if o then d.player:teleport(c, o.position + util.vector3(40, 40, 10)) end
    reply(d.player, 'go', l)
  end,
  MwgSetup = function(d)
    local p = d.player
    for _, it in ipairs(types.Actor.inventory(p):getAll()) do it:remove() end
    types.Player.setCrimeLevel(p, d.crime)
    for _, f in ipairs(d.leave) do types.NPC.leaveFaction(p, f) end
    for _, f in ipairs(d.join) do
      types.NPC.joinFaction(p, f[1]); pcall(types.NPC.setFactionRank, p, f[1], f[2]); types.NPC.setFactionReputation(p, f[1], f[3])
    end
    for _, e in ipairs(d.items) do world.createObject(e[1], e[2]):moveInto(types.Actor.inventory(p)) end
    reply(p, 'setup')
  end,
  MwgUse = function(d)
    local it = types.Actor.inventory(d.player):find(d.id)
    if it then world._runStandardUseAction(it, d.player, true) end
  end,
  MwgSpell = function(d)
    local r = core.magic.spells.records[d.spell]
    local ix = {}
    for i = 1, #r.effects do ix[i] = i - 1 end
    types.Actor.activeSpells(d.target):add({ id = d.spell, effects = ix, caster = d.caster, stackable = false })
  end,
  MwgClear = function(d)
    for _, s in pairs(types.Actor.activeSpells(d.target)) do if s.temporary then types.Actor.activeSpells(d.target):remove(s.activeSpellId) end end
  end,
} }
