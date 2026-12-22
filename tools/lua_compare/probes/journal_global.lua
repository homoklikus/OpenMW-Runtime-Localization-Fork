-- Etap 11B, blok D: sonda GLOBAL – zadania i dziennik gracza (porównanie z OpenMW 0.51).
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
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
local t, stage = 0, 0
local function qstate(p, id)
  local q = types.Player.quests(p)[id]
  if q == nil then return { missing = true } end
  return { id = q.id, stage = q.stage, started = q.started, finished = q.finished, str = tostring(q) }
end
local function jstate(p)
  local j = types.Player.journal(p)
  local es = {}
  for i, e in ipairs(j.journalTextEntries) do
    es[i] = { id = e.id, text = e.text, questId = e.questId, day = e.day, month = e.month, dom = e.dayOfMonth, str = tostring(e) }
  end
  local ids = {}
  for id, q in pairs(types.Player.quests(p)) do ids[#ids + 1] = id .. ':' .. q.stage end
  table.sort(ids)
  return { str = tostring(j), n = #j.journalTextEntries, topics = #j.topics, topicsStr = tostring(j.topics), entries = es,
    quests = table.concat(ids, ',') }
end
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        out('j_initial', { q = qstate(p, 'MWG_Quest'), topic = qstate(p, 'zeta topic'), none = qstate(p, 'nope'), j = jstate(p) })
        types.Player.quests(p)['mwg_quest'].stage = 10
      elseif stage == 1 and t > 1.5 then
        stage = 2
        out('j_stage', { q = qstate(p, 'mwg_quest'), j = jstate(p) })
        types.Player.quests(p)['mwg_quest']:addJournalEntry(10)
      elseif stage == 2 and t > 2 then
        stage = 3
        out('j_entry', { q = qstate(p, 'mwg_quest'), j = jstate(p) })
        types.Player.quests(p)['mwg_quest']:addJournalEntry(100, p)
      elseif stage == 3 and t > 2.5 then
        stage = 4
        out('j_finished', { q = qstate(p, 'mwg_quest'), j = jstate(p) })
        types.Player.quests(p)['mwg_quest'].finished = false
      elseif stage == 4 and t > 3 then
        stage = 5
        out('j_unfinished', { q = qstate(p, 'mwg_quest') })
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
