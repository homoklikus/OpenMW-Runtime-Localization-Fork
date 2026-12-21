-- Etap 11B, blok A: sonda GLOBAL przypadku controls – kończy po sygnale sondy gracza.
local core = require('openmw.core')
local t, done, pdone = 0, false, false
local function finish() if not done then done = true; print('RLF_LUA DONE'); core.quit() end end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    if pdone and t > 1 then finish() end
    if t > 60 then finish() end
  end },
  eventHandlers = { rlf_player_done = function() pdone = true end },
}
