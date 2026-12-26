-- OpenMW 0.52: nowe statystyki – zapis przez openmw.self i rozwój umiejętności (I.SkillProgression).
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local function js(x)
  if type(x) == 'number' then return x ~= x and '"nan"' or string.format('%.2f', x):gsub('^%-0%.00$', '0.00') end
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
local function try(f, ...) local r = { pcall(f, ...) }; if r[1] then return 'ok:' .. tostring(r[2]) end; local m = tostring(r[2]); if m:find('stack index') or m:find('bad argument') or m:find('attempt to') or m:find('no matching function call') then return 'err:type' end; return 'err:' .. (m:gsub('\n.*', ''):gsub('^%[string.-%]:%d+: ', ''):gsub('0x%x+', 'ADDR')) end

return { eventHandlers = { rlfprobe_step = function()
  local ok, e = pcall(function()
    local P = types.Player.stats
    P.attributes.mwgfortune(self).base = 41
    P.attributes.mwgfortune(self).damage = 3
    P.skills.mwgdig(self).base = 20
    P.skills.mwgdig(self).progress = 0.25
    P.level(self).skillIncreasesForAttribute.mwgfortune = 4
    out('p_req', { r = I.SkillProgression.getSkillProgressRequirement('mwgdig'), r2 = I.SkillProgression.getSkillProgressRequirement('mwglore') })
    I.SkillProgression.skillUsed('mwglore', { useType = 2, scale = 100 })
    I.SkillProgression.skillLevelUp('mwgcopy', I.SkillProgression.SKILL_INCREASE_SOURCES.Trainer)
    out('p_now', { f = P.attributes.mwgfortune(self).base, inc = P.level(self).skillIncreasesForAttribute.mwgfortune })
  end)
  if not ok then out('step_error', tostring(e)) end
end } }
