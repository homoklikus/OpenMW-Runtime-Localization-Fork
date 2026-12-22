-- Etap 11B, blok D: sonda PLAYER – zaznaczony czar (SelfObject, akcje opóźnione).
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local t, stage = 0, 0
local function out(kind, v)
  local parts = {}
  for k, x in pairs(v) do parts[#parts + 1] = string.format('%q:%q', tostring(k), tostring(x)) end
  table.sort(parts)
  print('RLF_LUA ' .. kind .. ' {' .. table.concat(parts, ',') .. '}')
end
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if stage == 0 and t > 1.5 then
        stage = 1
        local ok, e = pcall(types.Actor.setSelectedSpell, self, 'synth_ability')
        out('p_sel_ability', { ok = ok, msg = string.match(tostring(e), 'can not be casted') or tostring(e) })
        local ok2, e2 = pcall(function() types.Actor.spells(self):add('synth_heal') end)
        out('p_self_add', { ok = ok2 })
      elseif stage == 1 and t > 2.5 then
        stage = 2
        types.Actor.setSelectedSpell(self, 'synth_power')
      elseif stage == 2 and t > 3.2 then
        stage = 3
        local s = types.Actor.getSelectedSpell(self)
        out('p_selected', { id = s and s.id or 'nil' })
        types.Actor.clearSelectedCastable(self)
      elseif stage == 3 and t > 3.8 then
        stage = 4
        out('p_cleared', { id = tostring(types.Actor.getSelectedSpell(self)) })
      elseif stage == 4 and t > 5 then
        stage = 5
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
