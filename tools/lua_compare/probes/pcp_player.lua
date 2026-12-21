-- Etap 11B: sonda PLAYER przypadku pcp – Potential Character Progression w OpenMW 0.51 i w OpenMWGodot na tych
-- samych danych: ustawienia, awanse umiejętności przez I.SkillProgression, okno awansu i jego zamknięcie.
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local storage = require('openmw.storage')
local I = require('openmw.interfaces')
local A = types.Actor.stats
local SK = types.NPC.stats.skills
local t, stage = 0, 0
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
local function attrs()
  local r = {}
  for _, rec in ipairs(core.stats.Attribute.records) do
    r[rec.id] = { base = A.attributes[rec.id](self).base, pot = I.PCP.attributeGet(rec.id, 'potential'),
      ups = I.PCP.attributeGet(rec.id, 'ups') }
  end
  return r
end
local function skills(ids)
  local r = {}
  for _, id in ipairs(ids) do
    r[id] = { base = SK[id](self).base, ups = I.PCP.skillGet(id, 'ups'), cur = I.PCP.skillGet(id, 'upsCurLevel'),
      last = I.PCP.skillGet(id, 'upsLastLevels'), peak = I.PCP.skillGet(id, 'peak') }
  end
  return r
end
local function pcpVars()
  return { exp = I.PCP.get('experience'), lvlups = I.PCP.get('levelUps'), cur = I.PCP.get('totalSkillUpsCurLevel'),
    hp = I.PCP.get('totalHealthGained') }
end
local function level()
  local l = A.level(self)
  local inc = {}
  for _, rec in ipairs(core.stats.Attribute.records) do inc[rec.id] = l.skillIncreasesForAttribute[rec.id] end
  return { current = l.current, progress = l.progress, inc = inc }
end
local function modes() local r = {} for i, m in ipairs(I.UI.modes) do r[i] = m end return r end
local tracked = { 'longblade', 'athletics', 'block', 'alchemy' }
-- onFrame i czas rzeczywisty: okno awansu wstrzymuje grę (onUpdate nie jest wtedy wywoływane)
-- między etapami co najmniej 10 klatek (przy wolnym renderowaniu programowym czas mija, zanim opóźnione akcje
-- z poprzedniego etapu zostaną zastosowane – OpenMW i port stosują je w następnej klatce)
local t0 = nil
local frames, lastStage = 0, -1
return { engineHandlers = { onFrame = function()
  t0 = t0 or core.getRealTime()
  t = core.getRealTime() - t0
  frames = frames + 1
  if stage ~= lastStage then lastStage = stage; frames = 0 end
  if frames < 10 then return end
  if stage == 0 and t > 3 then
    stage = 1
    local groups = {}
    for _, g in ipairs({ 'Basic', 'Health', 'Balance', 'Skill' }) do
      local s = storage.playerSection('SettingsPlayerPotentialCharacterProgression' .. g):asTable()
      local plain = {}
      for k, v in pairs(s) do if type(v) ~= 'table' then plain[k] = v end end
      groups[g] = plain
    end
    out('p_pcp_settings', groups)
    local rec = types.Player.record(self)
    out('p_pcp_record', { id = rec.id, class = rec.class, race = rec.race, isMale = rec.isMale, name = rec.name })
    out('p_pcp_modes0', modes())
    out('p_pcp_init', { chargen = types.Player.isCharGenFinished(self), version = I.PCP.version, vars = pcpVars(),
      level = level(), skills = skills(tracked), attrs = attrs(), hp = A.dynamic.health(self).base, hpc = A.dynamic.health(self).current, dead = types.Actor.isDead(self) })
    for _ = 1, 7 do I.SkillProgression.skillLevelUp('longblade', I.SkillProgression.SKILL_INCREASE_SOURCES.Trainer) end
    for _ = 1, 3 do I.SkillProgression.skillLevelUp('athletics', I.SkillProgression.SKILL_INCREASE_SOURCES.Usage) end
    for _ = 1, 2 do I.SkillProgression.skillLevelUp('alchemy', I.SkillProgression.SKILL_INCREASE_SOURCES.Book) end
  elseif stage == 1 and t > 4 then
    stage = 2
    out('p_pcp_after', { vars = pcpVars(), level = level(), skills = skills(tracked), attrs = attrs() })
    I.UI.addMode('LevelUp')
  elseif stage == 2 and t > 5 then
    stage = 3
    out('p_pcp_levelup', { modes = modes(), vars = pcpVars(), level = level(), skills = skills(tracked) })
    print('RLF_SHOT pcp_levelup')       -- zrzut okna awansu moda (Xvfb, oba silniki) – tools/lua_compare.py
  elseif stage == 3 and t > 11 then   -- okno awansu otwarte ≥ 6 s: zrzut (odpytanie dziennika co 0,5 s + import) zdąży także pod obciążeniem
    stage = 4
    local ua = {}
    for _, rec in ipairs(core.stats.Attribute.records) do
      ua[rec.id] = { potential = I.PCP.attributeGet(rec.id, 'potential'), ups = 0 }
    end
    ua.strength.ups = 2
    ua.speed.ups = 1
    self:sendEvent('PotentialCharacterProgressionFinishMenu', { uiAttributes = ua, uiExperience = I.PCP.get('experience') - 3 })
  elseif stage == 4 and t > 12 then
    stage = 5
    out('p_pcp_finish', { modes = modes(), vars = pcpVars(), attrs = attrs(), hp = A.dynamic.health(self).base, hpc = A.dynamic.health(self).current, dead = types.Actor.isDead(self),
      level = level() })
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
