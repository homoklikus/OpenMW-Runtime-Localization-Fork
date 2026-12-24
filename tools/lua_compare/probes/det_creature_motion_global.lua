-- Audyt 2026-12 (2): sonda GLOBAL – ruch 45 rodzajów stworzeń bez AI i losowości (--real-cfg). Trzy tory na arenie; na każdym jedno
-- stworzenie przechodzi kolejno wszystkie tryby (chód, bieg, cofanie, kroki w bok, bieg z postawą bojową). Ekwipunek z list
-- losowych usuwany, żeby broń i obciążenie nie zmieniały wyniku.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local IDS = { 'mudcrab', 'rat', 'scamp', 'dremora', 'ogrim', 'clannfear', 'hunger', 'nix-hound', 'guar', 'alit', 'kagouti', 'skeleton',
  'ancestor_ghost', 'bonewalker', 'bonelord', 'atronach_flame', 'atronach_frost', 'atronach_storm', 'golden saint', 'winged twilight',
  'cliff racer', 'kwama forager', 'kwama worker', 'kwama warrior', 'scrib', 'shalk', 'corprus_stalker', 'corprus_lame', 'ash_zombie',
  'ash_slave', 'ash_ghoul', 'ascended_sleeper', 'centurion_spider', 'centurion_sphere', 'centurion_steam', 'daedroth', 'durzog_wild',
  'goblin_grunt', 'BM_wolf_grey', 'BM_bear_black', 'BM_draugr01', 'BM_spriggan', 'BM_riekling', 'BM_ice_troll', 'dagoth araynys' }
local CELL = 'Vivec, Arena Pit'
local ORDER = { 'walk', 'run', 'back', 'backrun', 'left', 'right', 'rightrun', 'combatrun' }
-- obrót względem toru (ruch zawsze w -Y): przód -Y; cofanie – przodem do +Y; w lewo/prawo – bokiem do toru
local ROT = { walk = math.pi, run = math.pi, combatrun = math.pi, back = 0, backrun = 0, left = -math.pi / 2, right = math.pi / 2, rightrun = math.pi / 2 }
local LANES = { -300, 0, 300 }
local t, nextId, lanes, left = 0, 0, {}, 0
local function put(l)
  local mode = ORDER[l.k]
  l.npc:teleport(CELL, util.vector3(l.x, 560, -470), { onGround = true, rotation = util.transform.rotateZ(ROT[mode]) })
  l.at = t l.sent = false
end
local function start(l)
  l.npc = nil
  repeat
    nextId = nextId + 1
    if IDS[nextId] and not types.Creature.records[IDS[nextId]] then print('RLF_LUA ' .. IDS[nextId]:gsub('[ -]', '_') .. ' {"none":1}') end
  until not IDS[nextId] or types.Creature.records[IDS[nextId]]
  if not IDS[nextId] then return end
  l.id = IDS[nextId] l.k = 1
  l.npc = world.createObject(l.id, 1)
  l.npc:addScript('scripts/rlfprobe/custom.lua')
  l.fresh = true
  put(l)
end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    local p = world.players[1]
    if left == 0 and t > 1 then left = 1 p:teleport(CELL, util.vector3(850, -600, -470))
    elseif left == 1 and t > 4 then left = 2 for i, x in ipairs(LANES) do lanes[i] = { x = x } start(lanes[i]) end
    elseif left == 2 then
      local any = false
      for _, l in ipairs(lanes) do
        if l.npc then
          any = true
          if not l.sent and t > l.at + 0.5 then
            if l.fresh then
              l.fresh = false
              for _, it in ipairs(types.Actor.inventory(l.npc):getAll()) do it:remove() end
            end
            l.sent = true l.npc:sendEvent('RlfMode', { mode = ORDER[l.k] })
          elseif t > l.at + 14 then
            print('RLF_LUA ' .. l.id:gsub('[ -]', '_') .. '.' .. ORDER[l.k] .. ' {"timeout":1}')
            l.k = l.k + 1
            if ORDER[l.k] then put(l) else l.npc:remove() start(l) end
          end
        end
      end
      if not any then left = 3 print('RLF_LUA DONE') core.quit() end
    end
  end },
  eventHandlers = { RlfMotion = function(r)
    for _, l in ipairs(lanes) do
      if l.npc and l.npc.id == r.id.id and ORDER[l.k] == r.mode then
        print(string.format('RLF_LUA %s.%s {"loop":%.2f,"whole":%.2f,"n":%d,"period":%.4f,"min":%.1f,"max":%.1f,"group":"%s","speed":%.4f,"cw":%.2f,"cr":%.2f,"enc":%.1f,"dist":%.0f,"fps":%.0f,"dz":%.1f}',
          l.id:gsub('[ -]', '_'), r.mode, r.loop, r.whole, r.n, r.period, r.min, r.max, r.group, r.speed, r.cw, r.cr, r.enc, r.dist, r.fps, r.dz))
        l.k = l.k + 1
        if ORDER[l.k] then put(l) else l.npc:remove() start(l) end
      end
    end
  end },
}
