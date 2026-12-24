-- Audyt 2026-12 (7): sonda GLOBAL przypadku alt_save_load; postęp przechowywany w zapisie gry (onSave/onLoad).
local world = require('openmw.world')
local core = require('openmw.core')
local stage, t = 0, 0
local M = core.magic
local function spell(name, fx)
  return world.createRecord(M.spells.createRecordDraft({ name = 'Probe ' .. name, type = M.SPELL_TYPE.Spell, cost = 1, isAutocalc = false, effects = fx })).id
end
local function fx(id, dur, mag, extra)
  local e = { id = id, range = M.RANGE.Self, area = 0, duration = dur, magnitudeMin = mag, magnitudeMax = mag }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end
local function ask(tag) world.players[1]:sendEvent('RlfState', { tag = tag }) end
return {
  engineHandlers = {
    onSave = function() return { stage = stage, t = t } end,
    onLoad = function(d) if d then stage, t = d.stage, d.t end end,
    onUpdate = function(dt)
      t = t + dt
      if stage == 0 and t > 2 then
        stage, t = 1, 0
        world.players[1]:sendEvent('RlfSetup', { ids = {
          spell('Fortify', { fx('fortifyattribute', 30, 20, { affectedAttribute = 'strength' }), fx('drainskill', 30, 3, { affectedSkill = 'speechcraft' }) }),
          spell('Damage', { fx('damageattribute', 2, 5, { affectedAttribute = 'agility' }) }),
          spell('Short', { fx('fortifyattribute', 10, 7, { affectedAttribute = 'luck' }) }),
          spell('Summon', { fx('summonscamp', 30, 1) }) } })
      elseif stage == 1 and t > 3.5 then stage = 2 ask('before')
      elseif stage == 2 and t > 4 then stage = 3 world.players[1]:sendEvent('RlfAskSave') world.players[1].type.sendMenuEvent(world.players[1], 'RlfSave', {})
      elseif stage == 4 and t > 1 then stage = 5 ask('loaded')
      elseif stage == 5 and t > 14 then stage = 6 ask('expired_short')
      elseif stage == 6 and t > 34 then stage = 7 ask('expired_all')
      elseif stage == 7 and t > 35 then stage = 8 print('RLF_LUA DONE') core.quit() end
    end },
  eventHandlers = {
    RlfLoaded = function() stage, t = 4, 0 end,
    RlfStateOut = function(d)
      local n = 0
      for _, a in ipairs(world.activeActors) do if a.recordId == 'scamp_summon' then n = n + 1 end end
      print(string.format('RLF_LUA s_%s {"attr":"%s","skill":"%s","spells":"%s","active":"%s","scamps":%d}', d.tag, d.a, d.s, d.sp, d.act, n))
    end },
}
