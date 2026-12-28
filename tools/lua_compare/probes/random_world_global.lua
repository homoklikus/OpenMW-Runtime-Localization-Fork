-- Losowy świat: część GLOBAL – lista komórek, teleport, stan obiektów komórki, aktywacje.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local T = { Activator = types.Activator, Container = types.Container, Door = types.Door, Item = types.Item, NPC = types.NPC, Creature = types.Creature, Light = types.Light }
local function reply(p, name, d) p:sendEvent('MwgR', { name = name, data = d }) end
local function n(v) return string.format('%.1f', v) end
local function inv(o)
  local l = {}
  for _, it in ipairs(types.Actor.objectIsInstance(o) and types.Actor.inventory(o):getAll() or types.Container.inventory(o):getAll()) do l[#l + 1] = it.recordId .. 'x' .. it.count end
  table.sort(l)
  return table.concat(l, ',')
end
local function kind(o)
  for _, k in ipairs({ 'NPC', 'Creature', 'Door', 'Container', 'Activator' }) do if T[k].objectIsInstance(o) then return k end end
  if types.Item.objectIsInstance(o) then return 'Item' end
  return 'Static'
end
local function state(o)
  local k = kind(o)
  local s = k .. '|' .. o.recordId .. '|' .. tostring(o.enabled) .. '|' .. o.count .. '|' .. n(o.scale)
  if k ~= 'NPC' and k ~= 'Creature' then s = s .. '|' .. n(o.position.x) .. ' ' .. n(o.position.y) .. ' ' .. n(o.position.z) end
  if types.Lockable.objectIsInstance(o) then
    s = s .. '|' .. tostring(types.Lockable.isLocked(o)) .. ' ' .. types.Lockable.getLockLevel(o) .. ' ' .. tostring(types.Lockable.getTrapSpell(o) and types.Lockable.getTrapSpell(o).id)
  end
  if types.Actor.objectIsInstance(o) then s = s .. '|' .. tostring(types.Actor.isDead(o)) .. ' ' .. n(types.Actor.stats.dynamic.health(o).base) end
  return s
end
local function fromContent(o) return o.contentFile ~= nil and o.contentFile ~= '' end
return { eventHandlers = {
  MwgCells = function(p)
    local l = {}
    for _, c in ipairs(world.cells) do
      if not c.isExterior and c.name ~= '' then l[#l + 1] = 'i|' .. c.name
      elseif c.isExterior and #c:getAll(types.Door) > 0 then l[#l + 1] = string.format('e|%d|%d', c.gridX, c.gridY) end
    end
    table.sort(l)
    reply(p, 'cells', l)
  end,
  MwgGo = function(d)
    local a, b, c = d.cell:match('^(%a)|([^|]*)|?(.*)$')
    local cell = a == 'i' and world.getCellByName(d.cell:sub(3)) or world.getExteriorCell(tonumber(b), tonumber(c))
    local pos
    local doors = {}
    for i, x in ipairs(cell:getAll(types.Door)) do doors[i] = x end
    table.sort(doors, function(x, y) return x.id < y.id end)
    -- przy NPC, a bez niego przy drzwiach (gracz postawiony w skrzydle drzwi utyka w OpenMW na zawsze, a w porcie wychodzi)
    local npcs = {}
    for _, x in ipairs(cell:getAll(types.NPC)) do if not types.Player.objectIsInstance(x) and x.enabled then npcs[#npcs + 1] = x end end
    table.sort(npcs, function(x, y) return x.id < y.id end)
    if npcs[1] then pos = npcs[1].startingPosition + util.vector3(50, 0, 10) elseif doors[1] then pos = doors[1].position + util.vector3(0, 0, 40) end
    if not pos then local all = cell:getAll() pos = all[1] and all[1].position + util.vector3(0, 0, 60) or util.vector3(0, 0, 0) end
    d.player:teleport(cell, pos)
    reply(d.player, 'go', { ext = cell.isExterior })
  end,
  MwgState = function(d)
    local cell = d.player.cell
    local r, targets = { cell = cell.name }, {}
    for _, o in ipairs(cell:getAll()) do
      if fromContent(o) and kind(o) ~= 'Static' then
        r[o.id] = state(o)
        if o.enabled and not types.Player.objectIsInstance(o) then targets[#targets + 1] = o end
      end
    end
    table.sort(targets, function(x, y) return x.id < y.id end)
    reply(d.player, 'state', { state = r, targets = targets })
  end,
  MwgActivate = function(d) if d.target:isValid() and d.target.count > 0 then d.target:activateBy(d.player) end end,
  MwgAfter = function(d)
    local o = d.target
    reply(d.player, 'after', { obj = o:isValid() and o.count > 0 and state(o) or 'gone', inv = inv(d.player), crime = types.Player.getCrimeLevel(d.player),
      cont = o:isValid() and types.Container.objectIsInstance(o) and inv(o) or '' })
  end,
  MwgReset = function(p)
    for _, it in ipairs(types.Actor.inventory(p):getAll()) do it:remove() end
    types.Player.setCrimeLevel(p, 0)
  end,
} }
