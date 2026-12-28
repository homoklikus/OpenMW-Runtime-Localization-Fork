-- Losowe AI: część PLAYER – zdrowie i cechy gracza stałe, okna (aresztowanie, powitania) zamykane i liczone.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local A, S = types.Actor.stats, types.NPC.stats
local acc, modes, last = 0, {}, core.getRealTime()
return {
  eventHandlers = { RaiReset = function()
    for id, s in pairs(types.Actor.activeSpells(self)) do if s.temporary then types.Actor.activeSpells(self):remove(s.activeSpellId) end end
    for _, a in ipairs({ 'strength', 'agility', 'speed', 'endurance', 'luck', 'willpower', 'personality', 'intelligence' }) do A.attributes[a](self).base = 50 A.attributes[a](self).damage = 0 end
    for _, k in ipairs({ 'block', 'unarmored', 'sneak' }) do S.skills[k](self).base = 20 end
    A.dynamic.health(self).base = 5000
    A.dynamic.health(self).current = 5000
    A.dynamic.fatigue(self).current = 200
    modes, last = {}, core.getRealTime()
  end },
  engineHandlers = {
    onFrame = function()
      local m = I.UI.getMode()
      -- okno, którego Lua nie zamknie (pytanie skryptu), zatrzymuje świat: koniec z tym, co już jest
      if core.getRealTime() > last + 90 then last = 1e18 print('RLF_TIMEOUT') print('RLF_LUA DONE') end
      if m then modes[m] = (modes[m] or 0) + 1 I.UI.setMode() end
    end,
    onUpdate = function(dt)
      acc = acc + dt
      if acc < 0.25 then return end
      acc = 0
      local l = {}
      for k in pairs(modes) do l[#l + 1] = k end
      table.sort(l)
      core.sendGlobalEvent('RaiState', { id = self.id, player = true, hp = A.dynamic.health(self).current, pos = self.position, ui = table.concat(l, ','), st = types.Actor.getStance(self) })
    end,
  },
}
