-- Etap 11B, blok D: sonda GLOBAL – statystyki NPC zapisane przez jego skrypt lokalny (porównanie z OpenMW 0.51).
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local function js(x)
  if type(x) == 'number' then return string.format('%.3f', x) end
  if type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local function snapshot(n)
  local S, N = types.Actor.stats, types.NPC.stats
  local a = {}
  for _, id in ipairs({ 'strength', 'agility', 'speed', 'endurance', 'intelligence' }) do
    local st = S.attributes[id](n)
    a[id] = { st.base, st.modifier, st.damage, st.modified }
  end
  local sk = {}
  for _, id in ipairs({ 'longblade', 'athletics', 'block' }) do
    local st = N.skills[id](n)
    sk[id] = { st.base, st.modifier, st.damage, st.modified, st.progress }
  end
  local d = {}
  for _, id in ipairs({ 'health', 'magicka', 'fatigue' }) do
    local st = S.dynamic[id](n)
    -- bieżąca kondycja regeneruje się co klatkę (czas zależny od tempa klatek) – z dokładnością do 10
    local cur = id == 'fatigue' and math.floor(st.current / 10 + 0.5) * 10 or st.current
    d[id] = { st.base, cur, st.modifier }
  end
  return { a = a, sk = sk, d = d, level = S.level(n).current, progress = S.level(n).progress,
    fight = { S.ai.fight(n).base, S.ai.fight(n).modifier, S.ai.fight(n).modified },
    rep = N.reputation(n).current,
    incStr = S.level(n).skillIncreasesForAttribute.strength, incCombat = S.level(n).skillIncreasesForSpecialization.combat }
end
local npc
local t, stage = 0, 0
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if stage == 0 and t > 0.5 then
        stage = 1
        local p = world.players[1]
        for _, a in ipairs(p.cell:getAll(types.NPC)) do if a.recordId == 'synth_mt_r1' then npc = a end end
        if not npc then out('s_err', 'no npc') return end
        out('s_before', snapshot(npc))
        npc:addScript('scripts/rlfprobe/custom.lua')
      elseif stage == 1 and t > 1.5 then
        stage = 2
        out('s_after1', snapshot(npc))
        npc:sendEvent('rlfprobe_step2')
      elseif stage == 2 and t > 2.5 then
        stage = 3
        out('s_after2', snapshot(npc))
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
