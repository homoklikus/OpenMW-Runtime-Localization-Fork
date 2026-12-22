-- Etap 11B: sonda PLAYER – debug.reloadLua: onSave → nowe skrypty → onLoad z zapisanymi danymi, magazyn gracza, timery.
local debug = require('openmw.debug')
local storage = require('openmw.storage')
local core = require('openmw.core')
local async = require('openmw.async')
local S = storage.playerSection('RlfReload')
S:setLifeTime(storage.LIFE_TIME.Temporary)
local T = async:registerTimerCallback('rlf_t', function(a) print('RLF_LUA r_timer {"a":' .. a .. '}') end)
local loaded, t, asked = nil, 0, false
print('RLF_LUA r_body {"n":' .. tostring(S:get('n') or 0) .. '}')
return {
  engineHandlers = {
    onInit = function() if not S:get('n') then S:set('n', 1); print('RLF_LUA r_init {"v":1}') else print('RLF_LUA r_init2 {"v":1}') end end,
    onSave = function() print('RLF_LUA r_save {"v":1}'); return { x = 42 } end,
    onLoad = function(d) loaded = d; print('RLF_LUA r_load {"x":' .. tostring(d and d.x) .. '}') end,
    onUpdate = function(dt)
      t = t + dt
      if not loaded and t > 2 and not asked then asked = true; async:newSimulationTimer(1.5, T, 7); debug.reloadLua() end
      if loaded and t > 3 then print('RLF_LUA DONE'); core.quit() end
    end,
  },
}
