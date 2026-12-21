-- Etap 11B: sonda PLAYER przypadku multi – stan interfejsu moda A po zdarzeniach (onUpdate moda A działa mimo
-- błędów moda C).
local core = require('openmw.core')
local I = require('openmw.interfaces')
local t, done = 0, false
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t > 7 and not done then
    done = true
    print('RLF_LUA p_multi {"count":' .. tostring(I.MWGA and I.MWGA.get()) .. ',"version":' .. tostring(I.MWGA and I.MWGA.version) .. '}')
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
