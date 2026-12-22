-- Etap 11B, blok B: sonda PLAYER przypadku combat – I.Combat gracza, ModifyStat, animacje.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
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
local function r2(x) return x and math.floor(x * 100 + 0.5) / 100 end
local t, stage, fat0, hp0, reg0 = 0, 0, nil, nil, nil
return { engineHandlers = { onFrame = function()
  t = t + core.getRealFrameDuration()
  if stage == 0 and t > 2 then
    stage = 1
    local skills = {}
    for slot, it in pairs(types.Actor.getEquipment(self)) do
      skills[#skills + 1] = tostring(slot) .. '=' .. tostring(I.Combat.getArmorSkill(it))
        .. '/' .. tostring(r2(types.Armor.objectIsInstance(it) and I.Combat.getEffectiveArmorRating(it) or 0))
    end
    table.sort(skills)
    out('p_cb_iface', { rating = r2(I.Combat.getArmorRating()), adj10 = r2(I.Combat.adjustDamageForArmor(10)),
      adj1 = r2(I.Combat.adjustDamageForArmor(1)), skills = table.concat(skills, ','), noItem = tostring(I.Combat.getArmorSkill(nil)),
      types = I.Combat.ATTACK_TYPES.Thrust, src = I.Combat.ATTACK_SOURCE_TYPES.Ranged, version = I.Combat.version })
    hp0 = types.Actor.stats.dynamic.health(self).current
    self:sendEvent('ModifyStat', { stat = 'health', amount = -2 })
    out('p_cb_anim', { has = anim.hasAnimation(self), idle = anim.hasGroup(self, 'idle'),
      queued = (function() local ok = pcall(anim.playQueued, self, 'idle', { loops = 1 }) return ok end)() })
  elseif stage == 1 and t > 2.6 then
    stage = 2
    out('p_cb_modstat', { dh = r2(types.Actor.stats.dynamic.health(self).current - hp0) })
    reg0 = nil
    out('p_cb_anim2', { playing = anim.isPlaying(self, 'idle') })
    anim.clearAnimationQueue(self, true)
    -- czasy w pliku KF: grupa MWGTest 2,5–3,5 s (Animation::getTextKeyTime, getCurrentTime)
    anim.playBlended(self, 'mwgtest', { priority = anim.PRIORITY.Scripted })
    out('p_cb_anim_time', { has = anim.hasGroup(self, 'mwgtest'), tkStart = r2(anim.getTextKeyTime(self, 'mwgtest: start')),
      tkHit = r2(anim.getTextKeyTime(self, 'mwgtest: hit')), tkStop = r2(anim.getTextKeyTime(self, 'mwgtest: stop')),
      tkIdle = r2(anim.getTextKeyTime(self, 'idle: stop')), tkNone = tostring(anim.getTextKeyTime(self, 'mwgtest: nope')),
      cur = r2(anim.getCurrentTime(self, 'mwgtest')), curIdle = tostring(anim.getCurrentTime(self, 'nogroup')) })
  elseif stage == 2 and not reg0 and t > 7 then
    stage = 3
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
