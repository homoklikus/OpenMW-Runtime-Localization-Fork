-- Zapis, potem odczyt tego zapisu; po odczycie zdarzenie do sondy globalnej.
local menu = require('openmw.menu')
local core = require('openmw.core')
local st, t0 = 0, 0
return { eventHandlers = { RlfSave = function() menu.saveGame('rlfprobe', 'rlfprobe') st = 1 t0 = core.getRealTime() end },
  engineHandlers = {
    onStateChanged = function() if st == 2 and menu.getState() == menu.STATE.Running then st = 3 core.sendGlobalEvent('RlfLoaded', {}) end end,
    onFrame = function()
      if st == 1 and core.getRealTime() > t0 + 1 then
        local dir = menu.getCurrentSaveDir()
        for k, v in pairs(dir and menu.getSaves(dir) or {}) do
          if v.description == 'rlfprobe' then st = 2 menu.loadGame(dir, k) return end
        end
      end
    end } }
