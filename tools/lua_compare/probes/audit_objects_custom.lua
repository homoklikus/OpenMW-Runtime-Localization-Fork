-- Audyt 2026-12: skrypt CUSTOM na obiekcie utworzonym z Lua.
local self = require('openmw.self')
local core = require('openmw.core')
return {
  engineHandlers = {
    onActive = function() core.sendGlobalEvent('RlfActive', { obj = self.object, id = self.id }) end,
    onTeleported = function() core.sendGlobalEvent('RlfTele', { id = self.id }) end,
  },
  eventHandlers = { RlfPing = function(d) core.sendGlobalEvent('RlfPong', { obj = self.object, id = self.id, v = d.v }) end },
}
