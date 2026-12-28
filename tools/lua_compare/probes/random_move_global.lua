-- Losowy ruch: część GLOBAL – komórki, miejsca startu (cele drzwi), teleport gracza.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local core = require('openmw.core')
local function reply(p, name, d) p:sendEvent('MwgR', { name = name, data = d }) end
return { eventHandlers = {
  MwgCells = function(p)
    local l = {}
    for _, c in ipairs(world.cells) do
      if not c.isExterior and c.name ~= '' then l[#l + 1] = 'i|' .. c.name end
    end
    table.sort(l)
    reply(p, 'cells', l)
  end,
  -- drzwi wnętrza: cel (na zewnątrz albo w innym wnętrzu) to miejsce, w którym gracz na pewno może stać
  MwgDoors = function(d)
    local doors = {}
    for _, x in ipairs(world.getCellByName(d.cell:sub(3)):getAll(types.Door)) do
      -- Seyda Neen: okno z przyciskiem z CharGenJournalMessage zatrzymałoby świat
      if types.Door.isTeleport(x) and types.Door.destCell(x).name ~= 'Seyda Neen' then doors[#doors + 1] = x end
    end
    table.sort(doors, function(x, y) return x.id < y.id end)
    reply(d.player, 'doors', doors)
  end,
  MwgGo = function(d)
    local c = types.Door.destCell(d.door)
    -- burza (popiół, zaraza, zamieć) przyspiesza albo spowalnia chód, a pogodę losuje silnik: wszędzie bezchmurnie
    if c.isExterior and c.region then core.weather.changeWeather(c.region, core.weather.records['Clear']) end
    d.player:teleport(c, types.Door.destPosition(d.door), { rotation = util.transform.rotateZ(d.yaw), onGround = true })
    reply(d.player, 'go', { cell = c.name })
  end,
} }
