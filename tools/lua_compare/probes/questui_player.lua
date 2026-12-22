-- Etap 11C: onQuestUpdate po wpisach dziennika z Lua i tryby GUI z I.UI (MainMenu, Journal, Interface): stos trybów,
-- pauza świata, zdarzenia UiModeChanged – różnice znalezione modem Wayfinder.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local log, k, t0, frames = {}, 1, nil, 0
local function q() return types.Player.quests(self)['mwg_quest'] end
local function out(name)
  local modes = {}
  for i, m in ipairs(I.UI.modes) do modes[i] = '"' .. m .. '"' end
  local l = {}
  for i, s in ipairs(log) do l[i] = '"' .. s .. '"' end
  print(string.format('RLF_LUA %s {"mode":"%s","modes":[%s],"paused":%s,"stage":%d,"log":[%s]}', name,
    tostring(I.UI.getMode()), table.concat(modes, ','), tostring(core.isWorldPaused()), q().stage, table.concat(l, ',')))
  log = {}
end
local steps = {
  { 'u0', function() q():addJournalEntry(5) end },
  { 'u1', function() q():addJournalEntry(10) end },
  { 'u2', function() q():addJournalEntry(5) end },
  { 'u3', function() q().stage = 3 end },
  { 'u4', function() q():addJournalEntry(100) end },
  { 'm0', function() I.UI.addMode('MainMenu') end },
  { 'm1', function() I.UI.addMode('Journal') end },
  { 'm2', function() I.UI.removeMode('Journal') end },
  { 'm3', function() I.UI.setMode('Interface') end },
  { 'm4', function() I.UI.addMode('MainMenu') end },
  { 'm5', function() I.UI.removeMode('MainMenu') end },
  { 'm6', function() I.UI.setMode() end },
  { 'm7', function() I.UI.setPauseOnMode('Interface', false) I.UI.setMode('Interface') end },
  { 'm8', function() I.UI.setMode() end },
}
return {
  eventHandlers = { UiModeChanged = function(d) log[#log + 1] = 'ui ' .. tostring(d.oldMode) .. '>' .. tostring(d.newMode) end },
  engineHandlers = {
    onQuestUpdate = function(id, stage) log[#log + 1] = 'quest ' .. id .. ' ' .. stage end,
    onFrame = function()
      frames = frames + 1
      local now = core.getRealTime()
      t0 = t0 or now
      if k == 1 and now - t0 < 2 then return end
      if now - t0 < 0.5 or frames < 4 then return end
      t0, frames = now, 0
      if k == 1 then log = {} end                       -- tryby ekranu wczytywania przed startem pomijane
      if k > 1 and steps[k - 1] then out(steps[k - 1][1]) end
      if steps[k] then steps[k][2]() elseif k == #steps + 1 then print('RLF_LUA DONE') end
      k = k + 1
    end,
  },
}
