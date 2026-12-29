-- Losowe czary: część lokalna aktora – pełny stan na żądanie.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local A = types.Actor
local AT = { 'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck' }
local function n(v) return v == nil and 'null' or string.format('%.2f', math.abs(v) < 0.005 and 0 or v) end
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function obj(t) local k = {} for x in pairs(t) do k[#k + 1] = x end table.sort(k)
  for i, x in ipairs(k) do k[i] = esc(x) .. ':' .. t[x] end return '{' .. table.concat(k, ',') .. '}' end
return { eventHandlers = { RmgState = function(k)
  local r = { dead = tostring(A.isDead(self)), cap = n(A.getCapacity(self)), walk = n(A.getWalkSpeed(self)), run = n(A.getRunSpeed(self)) }
  for _, a in ipairs(AT) do local s = A.stats.attributes[a](self) r[a] = n(s.modified) r[a .. '_dmg'] = n(s.damage) end
  for _, d in ipairs({ 'health', 'magicka', 'fatigue' }) do local s = A.stats.dynamic[d](self) r[d] = n(s.current) r[d .. '_max'] = n(s.base + s.modifier) end
  if types.NPC.objectIsInstance(self) then
    local sk = {}
    for _, s in ipairs(core.stats.Skill.records) do sk[s.id] = n(types.NPC.stats.skills[s.id](self).modified) end
    r.skills = obj(sk)
  end
  local fx = {}
  for _, e in pairs(A.activeEffects(self)) do if e.magnitude ~= 0 then fx[e.id .. (e.affectedAttribute or e.affectedSkill or '')] = n(e.magnitude) end end
  r.fx = obj(fx)
  local act, eq = {}, {}
  for _, s in pairs(A.activeSpells(self)) do
    local d = {}
    for _, e in pairs(s.effects) do d[#d + 1] = string.format('%s %s', e.id, e.duration and string.format('%.0f', e.duration) or '-') end
    if s.temporary then act[#act + 1] = s.id .. ' (' .. table.concat(d, '; ') .. ')' end
  end
  table.sort(act)
  r.active = esc(table.concat(act, ', '))
  for s, it in pairs(A.getEquipment(self)) do eq[tostring(s)] = esc(it.recordId) end
  r.eq = obj(eq)
  core.sendGlobalEvent('RmgOut', { k = k, s = obj(r) })
end } }
