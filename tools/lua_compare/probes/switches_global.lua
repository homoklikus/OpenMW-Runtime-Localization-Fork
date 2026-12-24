-- Sonda GLOBAL przypadku switches (NightDaySwitch, HerbalismSwitch).
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local HALL, FIELD = 'Lua Test Hall', 'Lua Test Field'
local P = util.vector3(0, 600, 0)
local obj, pl
local function hour(h) world.advanceTime(((h - core.getGameTime() / 3600) % 24)) end
local function make(id, cell, pos) obj = world.createObject(id, 1) obj:teleport(cell, pos) end
local function ray(tag, pos) pl:sendEvent('RlfRay', { tag = tag, pos = pos }) end
local function inv()
  local i = types.Actor.inventory(pl)
  return i:countOf('misc_synth_spoon') .. '/' .. i:countOf('synth_cuirass')
end
local F
local lamp
local STEPS = {
  { 1, function() pl = world.players[1]
      for _, w in pairs(core.weather.records) do w.glareView = 1 end
      make('mwg_cmp_lamp', HALL, P) lamp = obj hour(12) end },
  { 1.5, function() ray('hall_day', P) end },
  { 1, function() hour(23) end },
  { 1, function() ray('hall_night', P) end },
  { 1, function() for _, w in pairs(core.weather.records) do w.glareView = 0.4 end hour(12) end },
  { 1, function() ray('hall_day_overcast', P) end },
  { 1, function() lamp:remove() make('mwg_cmp_plant', HALL, P) end },
  { 1, function() ray('plant', P) end },
  { 1, function() obj:activateBy(pl) end },
  { 1, function() print('RLF_LUA p_harvest1 {"inv":"' .. inv() .. '","left":' .. #types.Container.content(obj):getAll() .. '}') ray('plant_harvested', P) end },
  { 1, function() obj:activateBy(pl) end },
  { 1, function() print('RLF_LUA p_harvest2 {"inv":"' .. inv() .. '"}') ray('plant_again', P) end },
  { 1, function() obj:remove() make('mwg_cmp_plantbox', HALL, P) end },
  { 1, function() obj:activateBy(pl) end },
  { 1, function() print('RLF_LUA p_box {"inv":"' .. inv() .. '"}') ray('box', P) end },
  { 1, function() F = util.vector3(5 * 8192 + 1000, 6 * 8192 + 1000, 200) pl:teleport(FIELD, F + util.vector3(0, -300, 0)) make('mwg_cmp_lamp', FIELD, F) hour(23) end },
  { 2.5, function() ray('field_night', F) end },
  { 1, function() hour(12) end },
  { 1, function() ray('field_day', F) end },
  { 4, function() print('RLF_LUA DONE') core.quit() end },
}
local last, k = core.getRealTime(), 1
return {
  engineHandlers = { onUpdate = function(dt)
    local s = STEPS[k]
    if s and core.getRealTime() > last + s[1] then last = core.getRealTime() k = k + 1 s[2]() end
  end },
  eventHandlers = { RlfMode = function(d) print('RLF_LUA p_opened_' .. d.mode .. ' {"open":true}') end, RlfRayResult = function(d)
    print(string.format('RLF_LUA r_%s {"ray":%.0f,"coll":%.0f}', d.tag, d.ray, d.coll))
  end },
}
