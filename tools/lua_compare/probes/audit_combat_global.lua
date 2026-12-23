-- Audyt 2026-12: sonda GLOBAL – walka AI na danych gry (--real-cfg). Kolejne postacie walczą z graczem na arenie
-- (Vivec, Arena Pit); co 0,25 s zapisywany wybór akcji (postawa, czar, broń), odległość i czary działające na gracza.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local A = types.Actor
local IDS = { 'benar neleth', 'ordinator wander', 'imperial guard', 'hlaalu sharpshooter', 'divayth fyr', 'redoran guard female',
  'dremora_lord', 'atronach_flame', 'bonelord', 'ogrim', 'winged twilight', 'mudcrab' }
local TIME = 25
local CELL = 'Vivec, Arena Pit'
local t, stage, i, npc, at, nextS = 0, 0, 0, nil, 0, 0
local hist, dist, n, seen, first, moved, sp0
local function q(s) return string.format('%q', s) end
local function table_out(h)
  local k, o = {}, {}
  for a in pairs(h) do k[#k + 1] = a end
  table.sort(k)
  for _, a in ipairs(k) do o[#o + 1] = q(a) .. ':' .. (type(h[a]) == 'number' and string.format('%d', h[a]) or q(tostring(h[a]))) end
  return '{' .. table.concat(o, ',') .. '}'
end
local function action(o)
  local st = A.getStance(o)
  if st == A.STANCE.Spell then
    local s = A.getSelectedSpell(o)
    if s then return 'spell:' .. s.id end
    local e = A.getSelectedEnchantedItem(o)
    return e and ('item:' .. e.recordId) or 'spell:-'
  end
  local ok, w = pcall(A.getEquipment, o, A.EQUIPMENT_SLOT.CarriedRight)
  return (st == A.STANCE.Weapon and 'weapon:' or 'none:') .. ((ok and w) and w.recordId or '-')
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local p = world.players[1]
  if stage == 0 and t > 1 then
    stage = 1; at = t
    p:teleport(CELL, util.vector3(0, -350, -470))
    p:sendEvent('RlfImmortal', {})
  elseif stage == 1 and t > at + 2 then
    i = i + 1
    if not IDS[i] then
      print('RLF_LUA DONE'); core.quit(); stage = 9
      return
    end
    npc = world.createObject(IDS[i], 1)
    npc:teleport(CELL, util.vector3(0, 450, -470), { onGround = true })
    p:teleport(CELL, util.vector3(0, -350, -470))
    stage = 2; at = t
  elseif stage == 2 and t > at + 1 then
    npc:sendEvent('StartAIPackage', { type = 'Combat', target = p })
    hist, seen, first, dist, n, moved, sp0 = {}, {}, nil, 0, 0, 0, npc.position
    stage = 3; at = t; nextS = t
  elseif stage == 3 then
    if t >= nextS then
      nextS = nextS + 0.25
      local a = action(npc)
      if t > at + 0.6 then
        hist[a] = (hist[a] or 0) + 1
        first = first or a
        n = n + 1
        dist = dist + (npc.position - p.position):length()
        moved = moved + (npc.position - sp0):length()
        for id, s in pairs(A.activeSpells(p)) do
          if s.caster == npc or (s.caster and s.caster.recordId == npc.recordId) then seen[s.id] = 1 end
        end
      end
      sp0 = npc.position
    end
    if t > at + TIME then
      print(string.format('RLF_LUA k_%s {"first":%q,"hist":%s,"dist":%d,"moved":%d,"seen":%s,"dead":%s}', IDS[i]:gsub(' ', '_'), first or '-',
        table_out(hist), math.floor(dist / math.max(n, 1) + 0.5), math.floor(moved + 0.5), table_out(seen), tostring(A.isDead(npc))))
      npc:remove()
      p:sendEvent('RlfImmortal', {})
      stage = 1; at = t
    end
  end
end } }
