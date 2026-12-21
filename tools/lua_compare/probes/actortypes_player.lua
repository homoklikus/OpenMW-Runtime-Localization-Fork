-- Etap 11B: sonda PLAYER przypadku actortypes – isOnGround, isSwimming, getCurrentSpeed (gracz stoi).
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
-- JSON jednego poziomu (zagnieżdżone tablice – rekurencyjnie): liczby i wartości logiczne wprost, reszta jako tekst
local function js(x)
  if type(x) == 'number' or type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local t, stage = 0, 0
return { engineHandlers = { onFrame = function()
  t = t + core.getRealFrameDuration()
  if stage == 0 and t > 3 then
    stage = 1
    out('p_at_local', { ground = types.Actor.isOnGround(self), swim = types.Actor.isSwimming(self),
      speed = types.Actor.getCurrentSpeed(self) })
    core.sendGlobalEvent('rlf_player_done', {})
  elseif stage == 1 and t > 6 then
    core.sendGlobalEvent('rlf_player_done', {})
    stage = 2
  end
end } }
