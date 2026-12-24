-- Fargoth: czary z rekordów utworzonych przez sondę globalną; pomiar w trakcie i po wygaśnięciu.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local A = types.Actor
local job, t
local function stat()
  local o = {}
  for _, k in ipairs({ 'fight', 'flee', 'alarm', 'hello' }) do
    local s = A.stats.ai[k](self)
    o[#o + 1] = string.format('%s=%d/%d/%d', k, s.base, s.modifier, s.modified)
  end
  local act = {}
  for _, sp in pairs(A.activeSpells(self)) do
    if job and sp.id == job.id then for _, e in ipairs(sp.effects) do act[#act + 1] = e.id .. ':' .. string.format('%d', e.magnitudeThisFrame or -1) end end
  end
  return { ai = table.concat(o, ' '), fx = table.concat(act, ' ') }
end
return { engineHandlers = { onUpdate = function(dt)
  if not job then return end
  t = t + dt
  if job.stage == 0 then
    job.stage = 1
    A.stats.attributes.willpower(self).base = 0      -- bez losowego częściowego oporu (getEffectResistance)
    A.stats.attributes.luck(self).base = 0
    job.before = stat()
    -- rzucający = cel: czar gracza to przestępstwo, a strażnik zatrzymałby grę oknem rozmowy (przyczyna „zawieszania”
    -- OpenMW w fx_npc_ai)
    A.activeSpells(self):add({ id = job.id, effects = { 0 }, caster = self.object })
  elseif job.stage == 1 and t > 1 then
    job.stage = 2
    core.sendGlobalEvent('RlfAi', { name = job.name, when = 'on', s = stat(), b = job.before })
  elseif job.stage == 2 and t > 4 then
    core.sendGlobalEvent('RlfAi', { name = job.name, when = 'off', s = stat(), b = job.before })
    job = nil
  end
end }, eventHandlers = { RlfCast = function(d) job = d job.stage = 0 t = 0 end } }
