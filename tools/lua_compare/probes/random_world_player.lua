-- Losowy świat: część PLAYER – wybór komórek i obiektów własnym generatorem, okna po aktywacji.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local SEED, COUNT = @SCENARIO@, @COUNT@
local st = 0
local function reseed(k) st = (SEED * 7919 + k * 104729 + 54321) % 2147483647 end
local function rnd(n) st = (st * 48271) % 2147483647 return st % n + 1 end
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function obj(t) local k = {} for x in pairs(t) do k[#k + 1] = tostring(x) end table.sort(k)
  for i, x in ipairs(k) do k[i] = esc(x) .. ':' .. esc(t[x]) end return '{' .. table.concat(k, ',') .. '}' end
local function out(k, t) print('RLF_LUA ' .. k .. ' ' .. obj(t)) end
local cells, answer, ui, k, last, waitT = nil, nil, {}, 0, 0, 0
local queue, cur = {}, ''
local function q(w, f, c) queue[#queue + 1] = { w, f, c } end
local function G(name, d) answer = nil core.sendGlobalEvent(name, d) end
local function got(n) return function() return answer and answer.name == n end end
local function situation(i)
  reseed(i)
  cur = string.format('w%03d', i)
  local cell = cells[rnd(#cells)]
  local targets = {}
  local function go(w) q(0, function() I.UI.setMode() G('MwgGo', { player = self.object, cell = cell }) end) q(w, function() end, got('go')) end
  q(0, function() core.sendGlobalEvent('MwgReset', self.object) types.Actor.stats.dynamic.health(self).base = 5000 types.Actor.stats.dynamic.health(self).current = 5000 end)
  go(1.5)
  q(0, function() G('MwgState', { player = self.object }) end)
  q(0, function()
    targets = answer.data.targets
    answer.data.state.where = cell
    -- po kilkanaście obiektów w wierszu: OpenMW gubi znak przy podziale wierszy dziennika dłuższych niż 4 KiB
    local ks, part, nr = {}, {}, 0
    for id in pairs(answer.data.state) do ks[#ks + 1] = id end
    table.sort(ks)
    for i, id in ipairs(ks) do
      part[id] = answer.data.state[id]
      if i % 25 == 0 or i == #ks then nr = nr + 1 out(cur .. '_cell' .. nr, part) part = {} end
    end
  end, got('state'))
  for j = 1, 6 do
    local r, t = {}, nil
    q(0, function()
      if #targets == 0 then return end
      t = targets[rnd(#targets)]
      r.what = t.recordId
      ui = {}
      core.sendGlobalEvent('MwgActivate', { player = self.object, target = t })
    end)
    q(0.8, function()
      if not t then return end
      r.ui, r.mode, r.at = table.concat(ui, ';'), I.UI.getMode(), self.cell.name
      I.UI.setMode()
      G('MwgAfter', { player = self.object, target = t })
    end)
    q(0, function() if t then for a, b in pairs(answer.data) do r[a] = b end out(cur .. '_act' .. j, r) end end, function() return not t or got('after')() end)
    go(0.6)
  end
end
return {
  eventHandlers = {
    MwgR = function(d) answer = d if d.name == 'cells' then cells = d.data print('RLF_CELLS ' .. #cells) end end,
    UiModeChanged = function(d) if d.oldMode ~= d.newMode then ui[#ui + 1] = tostring(d.newMode) end end,
  },
  engineHandlers = { onFrame = function()
    local now = core.getRealTime()
    if last == 0 then last = now + 2 G('MwgCells', self.object) return end
    if not cells or now < last then return end
    if #queue == 0 then
      k = k + 1
      if k > COUNT then if k == COUNT + 1 then print('RLF_LUA DONE') end return end
      situation(k)
      waitT = now
    end
    local e = queue[1]
    if e[3] and not e[3]() then
      if now - waitT > 25 then print('RLF_TIMEOUT ' .. cur) queue = {} end
      return
    end
    if not e.t then e.t, e.n = now, 0 end
    e.n = e.n + 1
    if now - e.t < e[1] or e[1] > 0 and e.n < 15 then return end        -- zacięcie klatki nie skraca czekania
    table.remove(queue, 1)
    waitT = now
    local ok, err = pcall(e[2])
    if not ok then print('RLF_LUA ' .. cur .. '_err' .. #queue .. ' {"error":' .. esc(err) .. '}') end
  end },
}
