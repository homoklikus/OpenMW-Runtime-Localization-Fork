-- Etap 11B: sonda PLAYER przypadku activation – types.Actor.activeEffects (getEffect, set, modify, pairs),
-- core.magic.EFFECT_TYPE (wszystkie 143 efekty), błąd nieznanego efektu.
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
return { engineHandlers = { onFrame = function(dt)
  t = t + core.getRealFrameDuration()
  if stage == 0 and t > 1 then
    stage = 1
    -- w kilku wierszach: dziennik OpenMW potrafi wstawić znacznik czasu w środek bardzo długiego wiersza
    local keys = {}
    for k in pairs(core.magic.EFFECT_TYPE) do keys[#keys + 1] = k end
    table.sort(keys)
    for part = 1, math.ceil(#keys / 30) do
      local et = {}
      for i = (part - 1) * 30 + 1, math.min(#keys, part * 30) do et[keys[i]] = core.magic.EFFECT_TYPE[keys[i]] end
      out('p_fx_types_' .. part, et)
    end
    out('p_fx_count', { n = #keys })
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
