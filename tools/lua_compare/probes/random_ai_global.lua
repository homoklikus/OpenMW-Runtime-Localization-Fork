-- Losowe zachowanie AI: część GLOBAL – komórka, aktorzy i polecenie z własnego generatora, podsumowanie 12 s obserwacji.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local A = types.Actor
local SEED, COUNT = @SCENARIO@, @COUNT@
local TIME = 12
local OUT = @OUT@ -- komórki zewnętrzne zamiast wnętrz
-- tworzenie postaci: rozmowa i pytania, których Lua nie zamknie
local CHARGEN = 'Seyda Neen, Census and Excise Office'
local st = 0
local function reseed(k) st = (SEED * 7919 + k * 104729 + 99991) % 2147483647 end
local function rnd(n) st = (st * 48271) % 2147483647 return st % n + 1 end
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function obj(t) local k = {} for x in pairs(t) do k[#k + 1] = tostring(x) end table.sort(k)
  for i, x in ipairs(k) do local v = t[x] k[i] = esc(x) .. ':' .. (type(v) == 'number' and string.format('%.1f', v) or esc(v)) end return '{' .. table.concat(k, ',') .. '}' end
local cells, i, stage, at, t = nil, 0, 0, 0, 0
local a, b, mode, goal, seen, start, players0
local function actors(cell)
  local l = {}
  for _, ty in ipairs({ types.NPC, types.Creature }) do
    for _, x in ipairs(cell:getAll(ty)) do
      if not types.Player.objectIsInstance(x) and x.enabled and x.contentFile ~= nil and x.contentFile ~= '' and not A.isDead(x) then l[#l + 1] = x end
    end
  end
  table.sort(l, function(x, y) return x.id < y.id end)
  return l
end
local function most(h) local k, n = '-', 0 local ks = {} for x in pairs(h) do ks[#ks + 1] = x end table.sort(ks) for _, x in ipairs(ks) do if h[x] > n then k, n = x, h[x] end end return k end
local function inc(h, k) h[k] = (h[k] or 0) + 1 end
local function rec(id)
  local s = seen[id]
  if not s then s = { pkg = {}, wpn = {}, st = {}, tg = {}, spell = {}, n = 0, dist = 0, moved = 0, near = 1e9 } seen[id] = s end
  return s
end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    local p = world.players[1]
    if not cells and t > 1 then
      cells = {}
      if OUT then
        for _, c in ipairs(world.cells) do if c.isExterior then cells[#cells + 1] = { c.gridX, c.gridY } end end
        table.sort(cells, function(x, y) if x[1] ~= y[1] then return x[1] < y[1] end return x[2] < y[2] end)
      else
        for _, c in ipairs(world.cells) do if not c.isExterior and c.name ~= '' then cells[#cells + 1] = c.name end end
        table.sort(cells)
      end
      stage = 1
    elseif stage == 1 then
      i = i + 1
      if i > COUNT then stage = 9 print('RLF_LUA DONE') return end
      reseed(i)
      local l, cell
      for _ = 1, OUT and 400 or 60 do
        local c = cells[rnd(#cells)]
        cell = OUT and world.getExteriorCell(c[1], c[2]) or world.getCellByName(c)
        l = actors(cell)
        if #l >= 2 and cell.name ~= CHARGEN then break end
      end
      a = table.remove(l, rnd(#l))
      b = table.remove(l, rnd(#l))
      mode = ({ 'player', 'player', 'brawl', 'brawl', 'follow', 'travel', 'crime', 'wander' })[rnd(8)]
      goal = b.startingPosition
      print(string.format('RLF_CASE n%03d %s %s %s %s', i, OUT and string.format('%s [%d,%d]', cell.name, cell.gridX, cell.gridY) or cell.name, mode, a.recordId, b.recordId))
      types.Player.setCrimeLevel(p, 0)
      if OUT and cell.region then core.weather.changeWeather(cell.region, core.weather.records['Clear']) end
      p:sendEvent('RaiReset')
      -- połowa sytuacji z bliska: gracz obok A; bijący się obok siebie
      local close = rnd(2) == 1
      p:teleport(cell, (close and mode ~= 'travel' and a or b).startingPosition + util.vector3(60, 0, 10), { onGround = true })
      if mode == 'brawl' then b:teleport(cell, a.startingPosition + util.vector3(-80, 0, 10), { onGround = true }) end
      stage, at = 2, t
    elseif stage == 2 and t > at + 1.5 then
      seen = {}
      for _, x in ipairs(world.activeActors) do
        if x.type ~= types.Player and not x:hasScript('scripts/rlfprobe/custom.lua') then x:addScript('scripts/rlfprobe/custom.lua') end
      end
      start = { a.position, b.position }
      if mode == 'player' then a:sendEvent('StartAIPackage', { type = 'Combat', target = p })
      elseif mode == 'brawl' then a:sendEvent('StartAIPackage', { type = 'Combat', target = b })
      elseif mode == 'follow' then a:sendEvent('StartAIPackage', { type = 'Follow', target = p })
      elseif mode == 'travel' then a:sendEvent('StartAIPackage', { type = 'Travel', destPosition = goal })
      elseif mode == 'wander' then a:sendEvent('StartAIPackage', { type = 'Wander', distance = 512 })
      else types.Player.setCrimeLevel(p, 2000) end
      stage, at = 3, t
    elseif stage == 3 and t > at + TIME then
      local r = { cell = p.cell.name, mode = mode }
      for k, x in pairs({ a = a, b = b }) do
        local s = rec(x.id)
        r[k] = x.recordId
        r[k .. '_pkg'], r[k .. '_tg'], r[k .. '_wpn'], r[k .. '_st'], r[k .. '_spell'] = most(s.pkg), most(s.tg), most(s.wpn), most(s.st), most(s.spell)
        r[k .. '_hp'], r[k .. '_fat'], r[k .. '_dead'] = s.hp or -1, s.fat or -1, s.dead or false
        r[k .. '_moved'], r[k .. '_speed'] = s.moved, s.speed or -1
        r[k .. '_x'], r[k .. '_y'], r[k .. '_z'] = x.position.x, x.position.y, x.position.z
        r[k .. '_hitn'] = (s.hits or 0) + (s.miss or 0)
      end
      r.near = rec(a.id).near
      local pl = rec(p.id)
      r.p_hp, r.ui = pl.hp or -1, pl.ui or ''
      local fight = 0
      for id, s in pairs(seen) do if s.pkg.Combat then fight = fight + 1 end end
      r.fighting = fight
      print('RLF_LUA ' .. string.format('n%03d', i) .. ' ' .. obj(r))
      stage = 1
    end
  end },
  eventHandlers = { RaiState = function(d)
    if stage ~= 3 or t < at + 0.5 then return end
    local s = rec(d.id)
    s.hp = d.hp
    if d.player then s.ui, s.pos = d.ui, d.pos return end
    inc(s.pkg, d.pkg) inc(s.wpn, d.wpn) inc(s.st, tostring(d.st)) inc(s.tg, d.tg) inc(s.spell, d.spell)
    if s.pos then s.moved = s.moved + (d.pos - s.pos):length() end
    s.pos, s.fat, s.dead, s.hits, s.miss = d.pos, d.fat, d.dead, d.hits, d.miss
    s.speed = math.max(s.speed or 0, d.speed)
    if d.id == a.id then
      local to = mode == 'brawl' and rec(b.id).pos or (mode == 'player' or mode == 'follow') and rec(world.players[1].id).pos or goal
      if to then s.near = math.min(s.near, (d.pos - to):length()) end
    end
  end },
}
