-- Etap 11B (test_lua_multi): mod B – korzysta z interfejsu moda A (I.MWGA) i moda PCP (I.PCP), odbiera zdarzenia
-- skryptu globalnego, przekazuje dalej zdarzenie, którego handler moda A zwraca wynik.
local I = require('openmw.interfaces')
local core = require('openmw.core')
local self = require('openmw.self')
return {
  eventHandlers = {
    mwgm_ping = function(d)
      local a = I.MWGA and I.MWGA.inc(d.n) or -1
      print('MWGM', 'B', 'ping', d.n, a, I.MWGA and I.MWGA.version or 'nil', I.PCP and I.PCP.version or 'nil')
      core.sendGlobalEvent('mwgm_pong', { player = self.object, total = a })
    end,
  },
}
