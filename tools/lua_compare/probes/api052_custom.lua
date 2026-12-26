-- OpenMW 0.52, etap A: sonda CUSTOM (NPC, skrzynia) – treść zdarzenia ApplyMagicEffects.
local core = require('openmw.core')
local self = require('openmw.self')
return {
  eventHandlers = {
    ApplyMagicEffects = function(d)
      local l = {}
      for i, e in ipairs(d.effects) do
        l[i] = type(e) == 'table' and (e.index .. '/' .. e.magnitudeMin .. '/' .. e.magnitudeMax .. '/' .. e.duration) or tostring(e)
      end
      core.sendGlobalEvent('Api052', { kind = 'ev_' .. self.recordId .. '_' .. d.id, v = { effects = table.concat(l, ' '), caster = d.caster and d.caster.recordId,
        item = d.item ~= nil, ignoreReflect = tostring(d.ignoreReflect), stackable = tostring(d.stackable), isReflect = tostring(d.isReflect) } })
    end,
    AddVfx = function(d) core.sendGlobalEvent('Api052', { kind = 'vfx_' .. self.recordId .. '_' .. tostring(d.options and d.options.vfxId), v = { model = d.model, loop = tostring(d.options and d.options.loop) } }) end,
    AddGlow = function(d) core.sendGlobalEvent('Api052', { kind = 'glow_' .. self.recordId, v = { color = d.color:asHex(), duration = d.duration } }) end,
  },
}
