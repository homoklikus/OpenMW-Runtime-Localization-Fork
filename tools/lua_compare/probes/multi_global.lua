-- Etap 11B: sonda GLOBAL przypadku multi – zdarzenie do modów (mwgm_start), koniec przebiegu.
local core = require('openmw.core')
local t, stage, done = 0, 0, false
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    if stage == 0 and t > 2 then stage = 1; core.sendGlobalEvent('mwgm_start', { n = 2 }) end
    if stage == 1 and t > 4 then stage = 2; core.sendGlobalEvent('mwgm_start', { n = 3 }) end
    if t > 30 and not done then done = true; print('RLF_LUA DONE'); core.quit() end
  end },
  eventHandlers = {
    rlf_player_done = function() if not done then done = true; print('RLF_LUA DONE'); core.quit() end end,
    mwgm_pong = function(d) print('RLF_LUA g_pong {"total":' .. tostring(d.total) .. '}') end,
  },
}
