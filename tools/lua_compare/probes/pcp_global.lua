-- Etap 11B: sonda GLOBAL przypadku pcp – tylko zakończenie przebiegu (dane zbiera sonda PLAYER).
local core = require('openmw.core')
local t, done = 0, false
local function finish()
  if done then return end
  done = true
  print('RLF_LUA DONE')
  core.quit()
end
return {
  engineHandlers = { onUpdate = function(dt) t = t + dt; if t > 60 then finish() end end },
  eventHandlers = { rlf_player_done = finish },
}
