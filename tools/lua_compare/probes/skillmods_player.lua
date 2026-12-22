-- Etap 11C: mody rozwoju umiejętności (Custom Skill Caps, Skill Multiplier, wersja bez limitu) – ten sam przebieg
-- w OpenMW 0.51 i w porcie: ustawienia moda przez openmw.storage, użycia umiejętności przez I.SkillProgression,
-- awanse blisko limitu 100 i ponad nim; porównywane są statystyki gracza po każdym kroku.
local self = require('openmw.self')
local types = require('openmw.types')
local storage = require('openmw.storage')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local S = types.NPC.stats.skills
local level = types.Actor.stats.level(self)
local function r(x) return string.format('%.5g', x) end
local function rec(name, id)
  local s = S[id](self)
  local parts = { '"base":' .. s.base, '"progress":"' .. r(s.progress) .. '"', '"level":' .. level.current,
    '"lp":"' .. r(level.progress) .. '"' }
  for _, a in ipairs({ 'strength', 'agility', 'intelligence', 'willpower', 'speed' }) do
    parts[#parts + 1] = '"' .. a .. '":' .. (level.skillIncreasesForAttribute[a] or -1)
  end
  for _, a in ipairs({ 'combat', 'magic', 'stealth' }) do
    parts[#parts + 1] = '"' .. a .. '":' .. (level.skillIncreasesForSpecialization[a] or -1)
  end
  print('RLF_LUA ' .. name .. ' {' .. table.concat(parts, ',') .. '}')
end
local function use(id, n, params) for _ = 1, n do I.SkillProgression.skillUsed(id, params or { useType = 0 }) end end
local function setAll(name, t)
  local sec = storage.playerSection(name)
  for k, v in pairs(t) do sec:set(k, v) end
end
local steps = {
  function() use('longblade', 3) rec('s1_default', 'longblade') end,
  function() use('longblade', 40) rec('s2_more', 'longblade') end,
  function()                                               -- mnożniki (Skill Multiplier); limity (Custom Skill Caps)
    setAll('SettingsSkillMult', { Multiplier = 3.5 })
    setAll('SettingsSkillMultPerSkill', { destruction = 2.0, block = 0.25 })
    setAll('SettingsPlayerCustomSkillCapsBasic', { SkillCapMethod = 'SharedCap', SharedSkillCap = 12 })
    use('destruction', 10) rec('s3_destruction', 'destruction')
  end,
  function() use('block', 30) rec('s4_block', 'block') end,
  function() use('destruction', 200) rec('s5_destruction', 'destruction') end,
  function() S.axe(self).base = 98 use('axe', 1, { skillGain = 150 }) rec('s6_axe', 'axe') end,
  function() use('axe', 4, { skillGain = 150 }) rec('s7_axe', 'axe') end,
  function() use('axe', 6, { skillGain = 90 }) rec('s8_axe', 'axe') end,
  function() setAll('SettingsSkillMult', { HideLevelUpMessage = true }) use('spear', 12) rec('s9_spear', 'spear') end,
  function() I.SkillProgression.skillLevelUp('marksman', I.SkillProgression.SKILL_INCREASE_SOURCES.Trainer) rec('s10_trainer', 'marksman') end,
  function() I.SkillProgression.skillLevelUp('axe', I.SkillProgression.SKILL_INCREASE_SOURCES.Book) rec('s11_book', 'axe') end,
  function()
    local cap = I.CSC and I.CSC.getSkillCap('axe')
    setAll('SettingsPlayerCustomSkillCapsBasic', { SkillCapMethod = 'UniqueCap', AxeCap = 105 })
    print('RLF_LUA s12_cap {"cap":"' .. tostring(cap) .. '","unique":"' .. tostring(I.CSC and I.CSC.getSkillCap('axe')) .. '"}')
    use('axe', 10, { skillGain = 400 }) rec('s12_axe', 'axe')
  end,
  function() setAll('SettingsSkillMult', { Enabled = false }) use('sneak', 5) rec('s13_off', 'sneak') end,
}
local i, frames = 1, 0
return { engineHandlers = { onFrame = function()
  frames = frames + 1
  if frames < 30 or frames % 3 ~= 0 then return end
  if steps[i] then
    local ok, err = pcall(steps[i])
    if not ok then print('RLF_LUA s' .. i .. '_error {"e":"' .. tostring(err):gsub('[%c"\\]', ' ') .. '"}') end
    i = i + 1
  elseif steps ~= nil then steps = {} print('RLF_LUA DONE') i = -1 end
end } }
