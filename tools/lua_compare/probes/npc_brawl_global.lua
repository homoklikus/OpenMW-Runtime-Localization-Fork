-- Audyt 2026-12 (6): sonda GLOBAL przypadku npc_brawl.
local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local types = require('openmw.types')
local t, stage, scamp, farg, st, series = 0, 0, nil, nil, {}, {}
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local pl = world.players[1]
  if stage == 0 and t > 2 then
    stage, t = 1, 0
    pl:teleport(pl.cell, util.vector3(-12288, -69632, 120), { onGround = true })
    for _, a in ipairs(world.activeActors) do if a.recordId == 'fargoth' then farg = a end end
    farg:teleport(pl.cell, util.vector3(-12288, -69432, 120), { onGround = true })
    scamp = world.createObject('scamp', 1)
    scamp:teleport(pl.cell, util.vector3(-12288, -69302, 120), { onGround = true })
  elseif stage == 1 and t > 1 then
    stage, t = 2, 0
    -- broń strażników z listy losowej: w OpenMW ziarno na nią nie wpływa (8 ziaren = ten sam los), a scamp jest odporny na
    -- zwykłą broń – bez wyrównania wynik zależy od jednego rzutu. Wszyscy dostają srebrną włócznię.
    for _, a in ipairs(world.activeActors) do
      if a.recordId == 'imperial guard' then
        for _, w in ipairs(types.Actor.inventory(a):getAll(types.Weapon)) do w:remove() end
        world.createObject('silver spear', 1):moveInto(types.Actor.inventory(a))
      end
    end
    for _, a in ipairs(world.activeActors) do if a ~= pl and (a.position - farg.position):length() < 4000 then a:addScript('scripts/rlfprobe/custom.lua') end end
    scamp:sendEvent('StartAIPackage', { type = 'Combat', target = farg })
  elseif stage == 2 and t > 12 then
    stage = 3
    local helpers, n = {}, 0
    for id, d in pairs(st) do if id ~= 'scamp' and id ~= 'fargoth' and d.first then helpers[#helpers + 1] = id n = n + 1 end end
    table.sort(helpers)
    local s, f = st.scamp or {}, st.fargoth or {}
    print(string.format('RLF_LUA brawl {"scamp_hp":%.1f,"farg_hp":%.1f,"scamp_hits":%d,"scamp_miss":%d,"farg_hits":%d,"farg_miss":%d,"farg_first":%.1f,"helpers":%d}',
      s.hp or -1, f.hp or -1, s.hits or -1, s.miss or -1, f.hits or -1, f.miss or -1, f.first or -1, n))
    print('RLF_BRAWL helpers=' .. table.concat(helpers, ','))
    for _, l in ipairs(series) do print('RLF_BRAWL ' .. l) end
    print('RLF_LUA DONE') core.quit()
  end
end }, eventHandlers = { RlfBrawl = function(d)
  st[d.id] = d
  if d.id == 'scamp' or d.id == 'fargoth' or d.first then
    series[#series + 1] = string.format('%.1f %s hp=%.0f tg=%s hits=%d miss=%d stance=%d pos=%.0f,%.0f', t, d.id, d.hp, d.tg, d.hits, d.miss, d.st, d.x, d.y)
  end
end } }
