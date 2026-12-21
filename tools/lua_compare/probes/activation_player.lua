-- Etap 11B: sonda PLAYER przypadku activation – types.Actor.activeEffects (getEffect, set, modify, pairs),
-- core.magic.EFFECT_TYPE (wszystkie 143 efekty), błąd nieznanego efektu.
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local function out(kind, v)
  local parts = {}
  for k, x in pairs(v) do parts[#parts + 1] = string.format('%q:%s', k, tostring(x)) end
  table.sort(parts)
  print('RLF_LUA ' .. kind .. ' {' .. table.concat(parts, ',') .. '}')
end
local t, stage = 0, 0
return { engineHandlers = { onFrame = function(dt)
  t = t + core.getRealFrameDuration()
  if stage == 0 and t > 1 then
    stage = 1
    local et = {}
    for k, v in pairs(core.magic.EFFECT_TYPE) do et[k] = v end
    out('p_fx_types', et)
    local fx = types.Actor.activeEffects(self)
    local e0 = fx:getEffect('fortifyattribute', 'strength')
    fx:set(7, 'fortifyattribute', 'strength')
    fx:modify(3, 'resistfire')
    local e = fx:getEffect('fortifyattribute', 'strength')
    local r = fx:getEffect('resistfire')
    local listed = {}
    for k, v in pairs(fx) do listed[#listed + 1] = k .. '=' .. tostring(v.magnitude) end
    table.sort(listed)
    local ok, err = pcall(function() return fx:getEffect('nosucheffect') end)
    out('p_fx', { m0 = e0.magnitude, m = e.magnitude, base = e.magnitudeBase, modif = e.magnitudeModifier,
      attr = tostring(e.affectedAttribute), skill = tostring(e.affectedSkill), id = e.id, rf = r.magnitude,
      list = table.concat(listed, ';'), unknownFails = not ok })
  elseif stage == 1 and t > 2 then
    stage = 2
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
