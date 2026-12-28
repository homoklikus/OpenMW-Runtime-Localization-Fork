-- Etap 12: rozmowa klikana jak przez gracza; po każdym kroku zdarzenia DialogueResponse/UiModeChanged/onQuestUpdate i stan
-- gry (dziennik, tematy dziennika, przedmioty, frakcja, postawa).
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local nearby = require('openmw.nearby')
local I = require('openmw.interfaces')
local log, k, t0, frames, npc = {}, 1, nil, 0, nil
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function list(l) local r = {} for i, s in ipairs(l) do r[i] = esc(s) end return '[' .. table.concat(r, ',') .. ']' end
local function text(e)
  for _, info in pairs(core.dialogue[e.type].records[e.recordId].infos) do if info.id == e.infoId then return info.text end end
  return 'refusal'
end
local function out(name)
  local q, j, topics = {}, types.Player.journal(self), {}
  for id, x in pairs(types.Player.quests(self)) do q[#q + 1] = id .. ':' .. x.stage .. ':' .. tostring(x.finished) end
  table.sort(q)
  for id, t in pairs(j.topics) do topics[#topics + 1] = tostring(id) .. ':' .. #t.entries end
  table.sort(topics)
  local texts = {}
  for i, e in ipairs(j.journalTextEntries) do texts[i] = e.text end
  local inv = types.Player.inventory(self)
  local fac = {}
  for _, f in pairs(types.NPC.getFactions(self)) do fac[#fac + 1] = f .. ':' .. types.NPC.getFactionRank(self, f) .. ':' .. types.NPC.getFactionReputation(self, f) end
  print(string.format('RLF_LUA %s {"log":%s,"mode":%s,"quests":%s,"journal":%s,"topics":%s,"gold":%d,"gem":%d,"factions":%s,"disp":%d,"base":%d}', name,
    list(log), esc(I.UI.getMode()), list(q), list(texts), list(topics), inv:countOf('gold_001'), inv:countOf('misc_soulgem_synth'), list(fac),
    -- 'end': zamknięcie ekwipunku NPC to losowy rzut kieszonkowca (Pickpocket::finish) – wykrycie obniża postawę
    npc and name ~= 'end' and types.NPC.getDisposition(npc, self) or -1, npc and name ~= 'end' and types.NPC.getBaseDisposition(npc, self) or -1))
  log = {}
end
local function talk() I.UI.setMode('Dialogue', { target = npc }) end
local function send(c) print('RLF_INPUT ' .. c) end
local function click(x, y) return { function() send(('mousemove @%d,%d'):format(x, y)) end, function() send('click 1') end } end
local function shot(n) return function() print('RLF_SHOT ' .. n) end end
local steps, names = {}, {}
local function add(name, ...) for _, f in ipairs({ ... }) do if type(f) == 'table' then for _, g in ipairs(f) do steps[#steps + 1] = g end else steps[#steps + 1] = f end end names[#steps] = name end
add('spawn', function() core.sendGlobalEvent('MwgTalker', self.object) end, function() end, function()
  for _, a in ipairs(nearby.actors) do if a.recordId == 'mwg_cmp_talker' then npc = a end end end)
add('greet', talk, shot('d_greet'))
local X = 520
local function topic(n) return click(X, 423 + 24 * (n - 1)) end       -- tematy pod kreską co 24 px
local function menu(n) return click(X, 371 + 18 * (n - 1)) end           -- usługi
add('rumour1', topic(1))
add('rumour2', topic(1))
add('refusal', topic(2), shot('d_refusal'))
add('ask', topic(3), shot('d_ask'))
-- pytania: łącza na dole historii (przewiniętej do końca); wiersz 16 px, ostatni na y = 542
local function choice(fromLast) return click(150, 542 - 16 * fromLast) end
add('blocked', topic(1))                                                -- w trakcie pytania tematy nieczynne
add('no', choice(0), shot('d_no'))
add('never', choice(0), shot('d_never'))
add('goodbye', choice(0))
add('greet_again', talk)
add('ask_again', topic(3))
add('yes', click(150, 417), shot('d_yes'))
add('barter_refused', menu(2), shot('d_barter_refused'))
add('bye', click(X, 542))
add('greet_letter', talk)
add('reward', topic(3), shot('d_reward'))
add('trust', topic(2))
add('barter_ok', menu(2))
add('barter_back', function() I.UI.removeMode('Barter') end)
add('epilogue', topic(3), shot('d_epilogue'))
add('goodbye2', choice(0))
add('greet_done', talk)
add('force', function() I.UI.setMode() end)
add('barter1', function() I.UI.setMode('Barter', { target = npc }) end, shot('d_barter'))
add('barter0', function() I.UI.setMode() end)
add('train1', function() I.UI.addMode('Training', { target = npc }) end, shot('d_train'))
add('train0', function() I.UI.setMode() end)
add('cont1', function() I.UI.setMode('Container', { target = npc }) end)
add('end', function() I.UI.setMode() end)
return {
  eventHandlers = {
    UiModeChanged = function(d) log[#log + 1] = 'ui ' .. tostring(d.oldMode) .. '>' .. tostring(d.newMode) end,
    DialogueResponse = function(e)
      log[#log + 1] = table.concat({ 'say', e.type, tostring(e.recordId):lower(), e.infoId, tostring(e.actor == npc), text(e) }, '|')
    end,
  },
  engineHandlers = {
    onQuestUpdate = function(id, stage) log[#log + 1] = 'quest ' .. id .. ' ' .. stage end,
    onFrame = function()
      frames = frames + 1
      local now = core.getRealTime()
      t0 = t0 or now
      if k == 1 and now - t0 < 2 then return end
      if now - t0 < 0.7 or frames < 4 then return end
      t0, frames = now, 0
      if k == 1 then log = {} end
      if names[k - 1] then out(names[k - 1]) end
      if steps[k] then steps[k]() elseif k == #steps + 1 then print('RLF_LUA DONE') end
      k = k + 1
    end,
  },
}
