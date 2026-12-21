-- Etap 11B (test_lua_activation): types.Actor.activeEffects, core.magic.EFFECT_TYPE
local types = require('openmw.types')
local self = require('openmw.self')
local core = require('openmw.core')
local function log(...) print('MWGACT', ...) end
return {
  eventHandlers = {
    mwgact_fx = function()
      local fx = types.Actor.activeEffects(self)
      local before = fx:getEffect('fortifyattribute', 'strength').magnitude
      fx:set(7, 'fortifyattribute', 'strength')
      local e = fx:getEffect('fortifyattribute', 'strength')
      local listed = 0
      for k, v in pairs(fx) do
        if v.id == 'fortifyattribute' and v.affectedAttribute == 'strength' and v.magnitude == 7 and k == v.name then listed = listed + 1 end
      end
      fx:modify(-7, 'fortifyattribute', 'strength')
      local after = fx:getEffect('fortifyattribute', 'strength').magnitude
      local ok, err = pcall(function() return fx:getEffect('nosucheffect') end)
      log('fx', before, e.magnitude, e.magnitudeBase, e.affectedAttribute, tostring(e.affectedSkill), e.id, listed, after,
        core.magic.EFFECT_TYPE.Invisibility, core.magic.EFFECT_TYPE.FortifyAttribute, tostring(not ok))
    end,
  },
}
