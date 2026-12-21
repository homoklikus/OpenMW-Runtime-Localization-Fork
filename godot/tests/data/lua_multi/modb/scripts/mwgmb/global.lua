local world = require('openmw.world')
local got = 0
return {
  engineHandlers = {
    onSave = function() return { got = got } end,
    onLoad = function(d) got = d and d.got or 0; print('MWGM', 'Bg', 'loaded', got) end,
  },
  eventHandlers = {
    mwgm_start = function(d)
      for _, p in ipairs(world.players) do p:sendEvent('mwgm_ping', { n = d.n }) end
    end,
    mwgm_pong = function(d) got = got + 1; print('MWGM', 'Bg', 'pong', d.total, got) end,
  },
}
