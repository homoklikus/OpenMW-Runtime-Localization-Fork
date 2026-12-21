-- Etap 11B: sonda PLAYER porównania API (statystyki self – pamięć podręczna i StatUpdateAction, input, storage
-- gracza, ui.content, stałe interfejsów wbudowanych skryptów, camera, animation).
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local input = require('openmw.input')
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')
local camera = require('openmw.camera')
local animation = require('openmw.animation')
local util = require('openmw.util')
local t = 0
local stage = 0
local before
local function enc(v)
  if type(v) == 'table' then
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local isArr = #v > 0 and #keys == #v
    local parts = {}
    for _, k in ipairs(keys) do
      if isArr then parts[#parts + 1] = enc(v[k]) else parts[#parts + 1] = string.format('%q:%s', tostring(k), enc(v[k])) end
    end
    if isArr then return '[' .. table.concat(parts, ',') .. ']' end
    return '{' .. table.concat(parts, ',') .. '}'
  elseif type(v) == 'string' then return string.format('%q', v)
  elseif type(v) == 'number' then return string.format('%.4f', v)
  elseif v == nil then return 'null'
  else return tostring(v) end
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. enc(v)) end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if stage == 0 and t > 2 then
    stage = 1
    local A = types.Actor.stats
    local str = A.attributes.strength(self)
    before = { str = str.base, lvl = A.level(self).current, prog = A.level(self).progress,
      block = types.NPC.stats.skills.block(self).base, hp = A.dynamic.health(self).base }
    str.base = str.base + 3
    A.level(self).progress = 4
    types.NPC.stats.skills.block(self).progress = 0.5
    out('p_stats_cache', { str = str.base, prog = A.level(self).progress, bprog = types.NPC.stats.skills.block(self).progress,
      sinc = A.level(self).skillIncreasesForAttribute.strength, spec = A.level(self).skillIncreasesForSpecialization.combat })
    local ok, err = pcall(function() local x = types.Actor.stats.attributes.strength(self).modified; return x end)
    out('p_input', { input.KEY.A, input.KEY.F1, input.getKeyName(input.KEY.A), input.getKeyName(input.KEY.Space),
      input.ACTION.Jump, input.CONTROLLER_BUTTON.A, input.CONTROLLER_AXIS.LeftX, input.ACTION_TYPE.Boolean ~= nil })
    local ps = storage.playerSection('RlfProbeP')
    ps:set('v', { 1, 2, 3 })
    out('p_storage', { ps:get('v')[3], ps:getCopy('v')[1] })
    local c = ui.content({ { name = 'a' }, { name = 'b' } })
    out('p_ui', { #c, c.b.name, c:indexOf('b'), ui.TYPE.Text ~= nil, ui.TYPE.Flex ~= nil })
    out('p_interfaces', { I.SkillProgression.SKILL_USE_TYPES.Weapon_SuccessfulHit, I.SkillProgression.SKILL_USE_TYPES.Athletics_SwimOneSecond,
      I.SkillProgression.SKILL_INCREASE_SOURCES.Book, I.UI.MODE.Interface, I.UI.WINDOW.LevelUpDialog })
    local function dump(t) local r = {} for k, v in pairs(t) do r[k] = v end return r end
    out('p_input_key', dump(input.KEY))
    out('p_input_action', dump(input.ACTION))
    out('p_input_controller', { buttons = dump(input.CONTROLLER_BUTTON), axes = dump(input.CONTROLLER_AXIS) })
    local names = {}
    for name, code in pairs(input.KEY) do names[name] = input.getKeyName(code) end
    out('p_input_keynames', names)
    out('p_anim_consts', { p = dump(animation.PRIORITY), m = dump(animation.BLEND_MASK), b = dump(animation.BONE_GROUP) })
    out('p_camera', dump(camera.MODE))
    local ss = ui.screenSize()
    out('p_ui_consts', { type = dump(ui.TYPE), align = dump(ui.ALIGNMENT), screen = { ss.x, ss.y },
      api = core.API_REVISION, gmst = { core.getGMST('iLevelupTotal'), core.getGMST('fFatigueBase'), core.getGMST('sLevel') } })
    do  -- nearby.castRay: promień i kula w dół spod gracza (podłoże), stałe COLLISION_TYPE
      local nearby = require('openmw.nearby')
      local p = self.position
      local r = nearby.castRay(p + util.vector3(0, 0, 300), p - util.vector3(0, 0, 2000), { ignore = self })
      local s = nearby.castRay(p + util.vector3(0, 0, 300), p - util.vector3(0, 0, 2000), { radius = 10 })
      local miss = nearby.castRay(p + util.vector3(0, 0, 300), p + util.vector3(0, 0, 900), { ignore = self })
      local function r10(x) return math.floor(x / 10 + 0.5) * 10 end
      out('p_castray', { hit = r.hit, dz = r.hit and r10(r.hitPos.z - p.z) or 'nil', nz = r.hit and string.format('%.1f', r.hitNormal.z) or 'nil',
        obj = tostring(r.hitObject), shit = s.hit, sdz = s.hit and r10(s.hitPos.z - p.z) or 'nil', miss = miss.hit,
        missPos = tostring(miss.hitPos), ct = dump(nearby.COLLISION_TYPE) })
    end
    out('p_animation', { animation.PRIORITY.Scripted, animation.BLEND_MASK.UpperBody, animation.BONE_GROUP.RightArm })
  elseif stage == 1 then
    stage = 2   -- następna klatka: StatUpdateAction zastosowany
  elseif stage == 2 then
    stage = 3
    local A = types.Actor.stats
    out('p_stats_applied', { dstr = A.attributes.strength(self).base - before.str, prog = A.level(self).progress,
      bprog = types.NPC.stats.skills.block(self).progress })
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
