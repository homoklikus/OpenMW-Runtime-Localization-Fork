-- OpenMW 0.52 (etap B): scenariusze walki o wyniku niezależnym od losu.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local CELL = 'Vivec, Arena Pit'
local Z = -470
local t, at, stage, i = 0, 0, 0, 0
local objs, tg, near, last, cnt = {}, {}, 1e9, 0, 0
local function put(id, x, y, o)
  local a = world.createObject(id, 1)
  a:teleport(CELL, util.vector3(x, y, Z), { onGround = true })
  objs[#objs + 1] = a
  return a
end
local function fight(a, b) a:sendEvent('StartAIPackage', { type = 'Combat', target = b }) end
-- strażnik 450 j. od skriba (sam z siebie spokojny) walczącego z Fargothem; Fight strażnika 30
local function guard(f, calm)
  return { time = 8, setup = function()
    local g = put('imperial guard', -350, 450)
    local s = put('scrib', 100, 450)
    local v = put('fargoth', 200, 450)
    return { g, s, v }
  end, start = function(o)
    o[1]:sendEvent('RlfSet', { fight = 30, calm = calm })
    o[2]:sendEvent('RlfSet', { fight = f })
    fight(o[2], o[3])
  end, out = function(o) return string.format('"guard_target":%q', tg[o[1].id] or '') end }
end
local S = {
  { 'guard_friendly', guard(10) },
  { 'guard_hostile', guard(200) },
  { 'guard_calmed', guard(200, 50) },
  { 'nearest_target', { time = 1.5, setup = function()
      return { put('ordinator wander', 0, 350), put('mudcrab', 150, 450) }
    end, start = function(o)
      o[2]:sendEvent('RlfSet', { fight = 0 })
      fight(o[1], world.players[1])
      fight(o[1], o[2])
    end, out = function(o) return string.format('"target":%q', tg[o[1].id] or '') end } },
  { 'approach', { time = 8, setup = function() return { put('redoran guard female', 0, 100) } end,
    start = function(o) fight(o[1], world.players[1]) end, watch = true,
    out = function()
      print(string.format('RLF_INFO podejście: najbliżej %.1f, średnio %.1f', near, last / math.max(cnt, 1)))
      return string.format('"close":%s,"mean_close":%s', tostring(near < 135), tostring(last / math.max(cnt, 1) < 170)) end } },
}
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local p = world.players[1]
  if stage == 0 and t > 1 then
    stage, at = 1, t
    p:teleport(CELL, util.vector3(0, -350, Z))
    p:sendEvent('RlfImmortal', {})
  elseif stage == 1 and t > at + 1.5 then
    i = i + 1
    if not S[i] then print('RLF_LUA DONE') core.quit() stage = 9 return end
    p:teleport(CELL, util.vector3(0, -350, Z))
    S[i].o = S[i][2].setup()
    stage, at = 2, t
  elseif stage == 2 and t > at + 0.3 then
    for _, a in ipairs(S[i].o) do a:addScript('scripts/rlfprobe/custom.lua') end
    stage, at = 3, t
  elseif stage == 3 and t > at + 0.2 then
    tg, near, last, cnt = {}, 1e9, 0, 0
    S[i][2].start(S[i].o)
    stage, at = 4, t
  elseif stage == 4 then
    if S[i][2].watch then
      local d = (S[i].o[1].position - p.position):length()
      near = math.min(near, d)
      if t > at + 4 then last, cnt = last + d, cnt + 1 end
    end
    if t > at + S[i][2].time then
      print(string.format('RLF_LUA d_%s {%s}', S[i][1], S[i][2].out(S[i].o)))
      for _, a in ipairs(S[i].o) do a:remove() end
      stage, at = 1, t
    end
  end
end }, eventHandlers = { RlfAi = function(d) if d.n > 0 then tg[d.o.id] = d.tg end end } }
