-- Etap 11B (test_lua_multi): mod A – interfejs MWGA (licznik), zapis stanu w onSave/onLoad, sekcja storage gracza.
local storage = require('openmw.storage')
local section = storage.playerSection('MWGA')
local count, frames = 0, 0
return {
  interfaceName = 'MWGA',
  interface = {
    version = 3,
    inc = function(n) count = count + (n or 1); return count end,
    get = function() return count end,
  },
  engineHandlers = {
    onUpdate = function() frames = frames + 1 end,
    onSave = function() return { count = count } end,
    onLoad = function(data) count = data and data.count or 0; print('MWGM', 'A', 'loaded', count) end,
  },
  eventHandlers = {
    mwgm_report = function()
      section:set('frames_seen', frames > 0)
      print('MWGM', 'A', 'report', count, tostring(frames > 0), tostring(section:get('frames_seen')))
    end,
  },
}
