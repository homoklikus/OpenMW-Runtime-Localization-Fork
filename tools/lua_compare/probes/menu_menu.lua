-- Etap 11B: sonda MENU – openmw.menu: stan, zapisy (zapis, lista, wczytanie, usunięcie), komunikaty błędów, przejścia stanu.
local menu = require('openmw.menu')
local core = require('openmw.core')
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
local step, t, states, saved, dir, slot = 0, 0, {}, false, nil, nil
local function count(x) local n = 0; for _ in pairs(x) do n = n + 1 end; return n end
local function info(s)
  local cf = {}; for i, f in ipairs(s.contentFiles or {}) do cf[i] = f end
  return { d = s.description, pn = s.playerName, pl = s.playerLevel, tp = type(s.timePlayed), tpv = s.timePlayed >= 0 and s.timePlayed < 600, ct = math.abs(s.creationTime - core.getRealTime()) < 1e12 and s.creationTime > 1.7e9, has = table.concat(cf, ',') }
end
local steps = {
  function()
    out('m_state', { st = menu.getState(), run = menu.STATE.Running, no = menu.STATE.NoGame, en = menu.STATE.Ended, strict = try(function() return menu.STATE.X end), all = count(menu.getAllSaves()), dir = tostring(menu.getCurrentSaveDir()) })
    out('m_err', { load = try(menu.loadGame, 'nodir', 'noslot'), del = try(menu.deleteGame, 'nodir', 'noslot'), saves = try(menu.getSaves, 'nodir'), arg = try(menu.getSaves), arg2 = try(menu.loadGame, 'a'), arg3 = try(menu.saveGame) })
    out('m_core', { ev = try(core.sendGlobalEvent, 'rlf_menu_go', { a = 1 }), snd = tostring(core.sound), rfd = type(core.getRealFrameDuration()), paused = core.isWorldPaused() })
  end,
  function() end, -- zapis w obsłudze zdarzenia rlf_menu_save
  function()
    dir = menu.getCurrentSaveDir()
    local S = menu.getSaves(dir)
    for k, v in pairs(S) do slot = k; out('m_save', info(v)) end
    out('m_slot', { s = (tostring(slot):gsub('%.%w+$', '')), n = count(S), all = count(menu.getAllSaves()), dir = tostring(dir) , inall = menu.getAllSaves()[dir] ~= nil, bad = try(menu.loadGame, dir, 'nope.omwsave') })
  end,
  function() core.sendGlobalEvent('rlf_menu_go', { second = true }) end,
  function()
    local S = menu.getSaves(dir)
    local d = {}; for k, v in pairs(S) do d[#d + 1] = k:gsub('%.%w+$', '') .. '|' .. v.description end; table.sort(d)
    out('m_two', { d = table.concat(d, ',') })
    for k, v in pairs(S) do if v.description == 'Second Save' then out('m_del', { r = try(menu.deleteGame, dir, k), n = count(menu.getSaves(dir)) }) end end
  end,
  function() states = {}; out('m_loading', { r = try(menu.loadGame, dir, slot), st = menu.getState() }) end,
  function() end,
  function()
    out('m_loaded', { st = menu.getState(), ev = table.concat(states, ','), dir = tostring(menu.getCurrentSaveDir()) })
    for k in pairs(menu.getSaves(dir)) do menu.deleteGame(dir, k) end
    out('m_empty', { n = count(menu.getAllSaves()), g = try(function() return count(menu.getSaves(dir)) end), dir = tostring(menu.getCurrentSaveDir()) })
  end,
  function() states = {}; out('m_new', { r = try(menu.newGame), st = menu.getState() }) end,
  function() end,
  function()
    out('m_newdone', { st = menu.getState(), ev = table.concat(states, ','), dir = tostring(menu.getCurrentSaveDir()) })
    print('RLF_LUA DONE'); menu.quit()
  end,
}
return {
  engineHandlers = {
    onStateChanged = function() states[#states + 1] = tostring(menu.getState()) end,
    onFrame = function()
      if menu.getState() ~= menu.STATE.Running then return end
      t = t + core.getRealFrameDuration()
      if t < 2.5 or step >= #steps then return end
      t = 1; step = step + 1
      local ok, e = pcall(steps[step])
      if not ok then out('step_error_' .. step, tostring(e)) end
    end,
  },
  eventHandlers = { rlf_menu_save = function(d)
    out('m_event', { a = tostring(d.a), sec = tostring(d.second) })
    out('m_dosave' .. (d.second and '2' or ''), { r = try(menu.saveGame, d.second and 'Second Save' or 'First: Save/1') })
  end },
}
