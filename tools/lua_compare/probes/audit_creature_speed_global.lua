-- Audyt 2026-12: sonda GLOBAL – prędkość stworzeń na danych gry (--real-cfg): chód (Travel) i bieg (Combat) po arenie.
-- Prędkość = droga / czas w odcinku 0,8–2,8 s od startu (ruch z animacji: chód i bieg mają różne tempo).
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
local A = types.Actor
local t, stage, i, npc, at, p0, t0, res = 0, 0, 0, nil, 0, nil, 0, {}
local function V(y) return util.vector3(0, y, -470) end
local function spawn()
  npc = world.createObject(IDS[i], 1)
  npc:teleport(CELL, V(700), { onGround = true, rotation = util.transform.rotateZ(math.pi) })
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  local p = world.players[1]
  if stage == 0 and t > 1 then stage = 1 at = t p:teleport(CELL, util.vector3(850, -600, -470)) p:sendEvent('RlfImmortal', {})
  elseif stage == 1 and t > at + 2 then
    i = i + 1
    while IDS[i] and not types.Creature.records[IDS[i]] do print('RLF_LUA s_' .. IDS[i]:gsub('[ -]', '_') .. ' {"none":1}') i = i + 1 end
    if not IDS[i] then print('RLF_LUA DONE') core.quit() stage = 9 return end
    res = {}
    spawn() stage = 2 at = t
  elseif stage == 2 and t > at + 1 then
    npc:sendEvent('StartAIPackage', { type = 'Travel', destPosition = V(-700) })
    stage = 3 at = t p0 = nil
  elseif stage == 3 or stage == 5 then
    if not p0 and t > at + 0.8 then p0 = npc.position t0 = t end
    if p0 and t > t0 + 2 then
      res[stage] = (npc.position - p0):length() / (t - t0)
      npc:remove()
      if stage == 3 then spawn() p:teleport(CELL, V(-800)) stage = 4 at = t
      else
        print(string.format('RLF_LUA s_%s {"walk":%.1f,"run":%.1f,"class_walk":%.1f}', IDS[i]:gsub('[ -]', '_'), res[3], res[5], res.w or -1))
        p:teleport(CELL, util.vector3(850, -600, -470)) p:sendEvent('RlfImmortal', {})
        stage = 1 at = t - 1.5
      end
    end
  elseif stage == 4 and t > at + 1 then
    res.w = A.getWalkSpeed(npc)
    npc:sendEvent('StartAIPackage', { type = 'Combat', target = p })
    stage = 5 at = t p0 = nil
  end
end } }
