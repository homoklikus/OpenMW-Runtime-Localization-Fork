-- Etap 11B: sonda GLOBAL porównania API (core.stats, l10n, markup, vfs, storage, rekordy klas/ras) – wiersze
-- „RLF_LUA <rodzaj> <json>”; koniec po raporcie sondy gracza (zdarzenie rlf_player_done) albo po 20 s.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local storage = require('openmw.storage')
local markup = require('openmw.markup')
local vfs = require('openmw.vfs')
local t = 0
local reported = false
local done = false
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
local function report()
  local attrs = {}
  for i, a in ipairs(core.stats.Attribute.records) do attrs[i] = { a.id, a.name, a.icon } end
  out('g_attributes', { n = #core.stats.Attribute.records, list = attrs, str = core.stats.Attribute.record('strength').name })
  local skills = {}
  for i, s in ipairs(core.stats.Skill.records) do
    skills[i] = { s.id, s.attribute, s.specialization, s.icon, s.skillGain[1], s.school and s.school.name or 'none' }
  end
  out('g_skills', { n = #core.stats.Skill.records, list = skills, missing = core.stats.Skill.record('nosuch') == nil })
  local L = core.l10n('Interface')
  out('g_l10n', { L('DurationMonth', { months = 1 }), L('DurationMonth', { months = 2 }), L('DurationSecond', { seconds = 7 }) })
  local y = markup.decodeYaml('a: 1\nb:\n  - x\n  - y\nc: {d: true}')
  out('g_markup', { a = y.a, b = y.b, d = y.c.d })
  out('g_vfs', { vfs.fileExists('scripts/omw/ui.lua'), vfs.fileExists('scripts/omw/nosuch.lua') })
  local s = storage.globalSection('RlfProbe')
  s:set('k', 5)
  local copy = s:asTable()
  out('g_storage', { s:get('k'), copy.k, s:get('missing') == nil })
  local cls = types.NPC.classes.records
  local c1 = cls[1]
  out('g_class', { n = #cls, c1 and c1.id, c1 and c1.specialization, c1 and #c1.majorSkills, c1 and c1.attributes[1] })
  local r1 = types.NPC.races.records[1]
  out('g_race', { r1 and r1.id, r1 and r1.isPlayable, r1 and r1.isBeast })
end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    if not reported and t > 2 then reported = true; report() end
    if not done and (t > 20 or (reported and _G == nil and false)) then
      done = true
      print('RLF_LUA DONE')
      core.quit()
    end
  end },
  eventHandlers = { rlf_player_done = function()
    if done then return end
    if not reported then reported = true; report() end
    done = true
    print('RLF_LUA DONE')
    core.quit()
  end },
}
