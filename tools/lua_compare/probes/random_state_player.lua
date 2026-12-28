-- Losowe sytuacje: część PLAYER – scenariusz z własnego generatora (ten sam ciąg w obu silnikach), migawki po każdym kroku.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local A, N, P = types.Actor, types.NPC, types.Player
local SEED, COUNT = @SCENARIO@, @COUNT@
local AT = { 'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck' }
local st = 0
local function reseed(k) st = (SEED * 7919 + k * 104729 + 12345) % 2147483647 end
local function rnd(n) st = (st * 48271) % 2147483647 return st % n + 1 end          -- 1…n
local function pick(l) return l[rnd(#l)] end
local function n(v) return v == nil and 'null' or string.format('%.2f', v == 0 and 0 or v) end
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function obj(t) local k = {} for x in pairs(t) do k[#k + 1] = tostring(x) end table.sort(k)
  for i, x in ipairs(k) do k[i] = esc(x) .. ':' .. (t[x] or t[tonumber(x)]) end return '{' .. table.concat(k, ',') .. '}' end
local function out(k, t) print('RLF_LUA ' .. k .. ' ' .. obj(t)) end
local function effects(o)
  local r = {}
  for _, e in pairs(A.activeEffects(o)) do
    if e.magnitude ~= 0 then r[e.id .. (e.affectedAttribute or e.affectedSkill or '')] = n(e.magnitude) end
  end
  return obj(r)
end
local function actor(o, dyn)
  local r = {}
  for _, k in ipairs(AT) do local s = A.stats.attributes[k](o) r[k] = n(s.modified) .. '' end
  for _, k in ipairs({ 'health', 'magicka', 'fatigue' }) do
    local s = A.stats.dynamic[k](o)
    r[k] = n(s.base + s.modifier)
    if dyn then r[k .. '_cur'] = n(s.current) end
  end
  local sk = {}
  for _, s in ipairs(core.stats.Skill.records) do sk[s.id] = n(N.stats.skills[s.id](o).modified) end
  r.skills = obj(sk)
  r.fx = effects(o)
  r.paused = tostring(core.isWorldPaused())
  r.cap, r.enc = n(A.getCapacity(o)), n(A.getEncumbrance(o))
  r.walk, r.run = n(A.getWalkSpeed(o)), n(A.getRunSpeed(o))
  r.dead = tostring(A.isDead(o))
  local eq = {}
  for s, it in pairs(A.getEquipment(o)) do eq[tostring(s)] = esc(it.recordId) end
  r.eq = obj(eq)
  local ac = {}
  for _, s in pairs(A.activeSpells(o)) do ac[#ac + 1] = s.id .. (s.temporary and '' or '*') end
  table.sort(ac)
  r.active = esc(table.concat(ac, ','))
  return r
end
local ids = {}
local function list(name, f)
  if not ids[name] then local l = {} f(l) table.sort(l) ids[name] = l end
  return ids[name]
end
local function recs(ty) return function(l) for _, r in ipairs(ty.records) do if r.id ~= '' then l[#l + 1] = r.id end end end end
local function spells() return list('spells', function(l) for _, r in ipairs(core.magic.spells.records) do l[#l + 1] = r.id end end) end
local function quests() return list('quests', function(l) for id, q in pairs(core.dialogue.journal.records) do l[#l + 1] = type(id) == 'number' and q.id or id end end) end
local cells, npcs, said, answer = nil, {}, {}, nil
local queue, waitT, last, cond, k = {}, 0, 0, nil, 0
local function q(w, f, c) queue[#queue + 1] = { w, f, c } end
local function G(name, d) core.sendGlobalEvent(name, d) end
local cur = ''
local function situation(i)
  reseed(i)
  cur = string.format('s%03d', i)
  local cell = pick(cells)
  q(0, function() I.UI.setMode() G('MwgClear', { target = self.object }) answer = nil G('MwgGo', { player = self.object, cell = cell }) end)
  q(0.8, function() npcs = answer.data end, function() return answer and answer.name == 'go' and self.cell.name == cell end)
  -- postać gracza
  local facs = list('fac', function(l) for _, f in ipairs(core.factions.records) do l[#l + 1] = f.id end end)
  local join, info = {}, { cell = esc(cell) }
  for _ = 1, rnd(3) - 1 do
    local f = pick(facs)
    join[#join + 1] = { f, rnd(math.max(1, #core.factions.records[f].ranks)), rnd(60) - 1 }
  end
  local items, use = {}, {}
  for _ = 1, 2 + rnd(5) do
    local tn = pick({ 'Weapon', 'Armor', 'Armor', 'Clothing', 'Clothing', 'Potion', 'Ingredient' })
    local id = pick(list(tn, recs(types[tn])))
    local n1 = rnd(3)
    local scr = types[tn].records[id].mwscript
    items[#items + 1] = { id, (scr == nil or scr == '') and n1 or 1 }      -- przedmiot ze skryptem nigdy nie leży w stosie
    use[#use + 1] = id
  end
  local crime = pick({ 0, 0, 0, 35, 900, 6000 })
  q(0, function()
    A.stats.level(self).current = rnd(40)
    for _, a in ipairs(AT) do A.stats.attributes[a](self).base = rnd(100) A.stats.attributes[a](self).damage = 0 end
    for _, s in ipairs(core.stats.Skill.records) do N.stats.skills[s.id](self).base = rnd(100) N.stats.skills[s.id](self).damage = 0 end
    A.stats.dynamic.health(self).base = 300 + rnd(200)
    N.stats.reputation(self).current = rnd(50) - 1
    local old = {}
    for _, f in ipairs(N.getFactions(self)) do old[#old + 1] = f end
    answer = nil
    G('MwgSetup', { player = self.object, crime = crime, leave = old, join = join, items = items })
    -- zadania: do dwóch losowych wpisów
    for _ = 1, rnd(3) - 1 do
      local id = pick(quests())
      local stages = {}
      for _, inf in pairs(core.dialogue.journal.records[id].infos) do if inf.questStage and not inf.isQuestName then stages[#stages + 1] = inf.questStage end end
      table.sort(stages)
      if #stages > 0 then local s = pick(stages) P.quests(self)[id]:addJournalEntry(s) info['q_' .. id] = n(s) end
    end
    for _, d in pairs({ 'health', 'magicka', 'fatigue' }) do local s = A.stats.dynamic[d](self) s.current = s.base + s.modifier end
  end)
  q(0.3, function()
    local f = {}
    for _, x in ipairs(N.getFactions(self)) do f[x] = n(N.getFactionRank(self, x)) end
    info.factions = obj(f)
    info.npcs = n(#npcs)
    info.items = esc(table.concat(use, ','))
    out(cur .. '_info', info)
    out(cur .. '_player', actor(self))
  end, function() return answer and answer.name == 'setup' end)
  for j, id in ipairs(use) do
    q(0, function() G('MwgUse', { player = self.object, id = id }) end)
    q(0.35, function() local r = actor(self) r.used = esc(id) r.left = n(A.inventory(self):countOf(id)) out(cur .. '_use' .. j, r) end)
  end
  -- rozmówcy: powitanie i postawa (tryb Dialogue z celem), potem czar na NPC
  for j = 1, 6 do
    local r = {}
    local who
    q(0, function() who = npcs[rnd(#npcs)] said = {} if who and who:isValid() then
      r.id = esc(who.recordId) r.disp = n(N.getDisposition(who, self)) r.base = n(N.getBaseDisposition(who, self))
      I.UI.setMode('Dialogue', { target = who }) end end)
    q(0.3, function() r.mode = esc(I.UI.getMode()) r.stance = n(A.getStance(self)) r.said = esc(table.concat(said, ';')) I.UI.setMode() out(cur .. '_talk' .. j, r) end)
    q(0.1, function() end)
  end
  for j = 1, 3 do
    local onNpc, sp, who = rnd(2) == 1, pick(spells()), nil
    q(0, function() who = onNpc and npcs[rnd(#npcs)] or self.object
      if not who.enabled then who = self.object end      -- wyłączony skryptem po wejściu: OpenMW nie liczy jego czarów
      if who:isValid() then G('MwgClear', { target = who }) G('MwgSpell', { target = who, caster = who, spell = sp }) end end)
    q(0.35, function() if who:isValid() then local r = actor(who) r.spell = esc(sp) r.on = esc(who.recordId) r.cell = esc(self.cell.name) out(cur .. '_spell' .. j, r) end end)
  end
end
return {
  eventHandlers = {
    MwgR = function(d) answer = d if d.name == 'cells' then cells = d.data print('RLF_CELLS ' .. #cells) end end,
    DialogueResponse = function(e) said[#said + 1] = e.type .. '|' .. tostring(e.recordId):lower() .. '|' .. e.infoId end,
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
      if now - waitT > 20 then print('RLF_TIMEOUT ' .. cur) queue = {} end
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
