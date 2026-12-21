-- Etap 11B (test_lua_multi): mod C – błąd w każdym onUpdate (izolacja błędów: inne skrypty działają dalej).
local n = 0
return {
  engineHandlers = {
    onUpdate = function() n = n + 1; if n % 30 == 0 then error('mwgmc deliberate update error ' .. n) end end,
  },
}
