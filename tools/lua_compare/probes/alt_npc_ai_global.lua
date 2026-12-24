-- Audyt 2026-12 (7): sonda GLOBAL przypadku alt_npc_ai.
local world = require('openmw.world')
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local FX = { { 'calmhumanoid', 30 }, { 'calmcreature', 30 }, { 'frenzyhumanoid', 25 }, { 'frenzycreature', 25 }, { 'demoralizehumanoid', 34 },
  { 'demoralizecreature', 34 }, { 'rallyhumanoid', 20 }, { 'charm', 15 }, { 'turnundead', 20 } }
local t, i, npc, wait = 0, 0, nil, false
local function next_()
  i = i + 1
  local f = FX[i]
  if not f then print('RLF_LUA DONE') core.quit() return end
  local rec = world.createRecord(core.magic.spells.createRecordDraft({ name = 'Probe ' .. f[1], type = core.magic.SPELL_TYPE.Spell, cost = 1, isAutocalc = false,
    effects = { { id = f[1], range = core.magic.RANGE.Touch, area = 0, duration = 3, magnitudeMin = f[2], magnitudeMax = f[2] } } }))
  npc:sendEvent('RlfCast', { id = rec.id, name = f[1], caster = world.players[1] })
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if not npc and t > 2 then
    for _, a in ipairs(world.activeActors) do if a.recordId == 'fargoth' then npc = a end end
    if not npc then
      npc = world.createObject('fargoth', 1)
      npc:teleport(world.players[1].cell, world.players[1].position + util.vector3(200, 0, 0), { onGround = true })
    end
    npc:addScript('scripts/rlfprobe/custom.lua')
    t = 0
  elseif npc and i == 0 and t > 1 then next_() end
end }, eventHandlers = { RlfAi = function(d)
  print(string.format('RLF_LUA ai_%s_%s {"before":"%s","ai":"%s","fx":"%s","disp":%d}', d.name, d.when, d.b.ai, d.s.ai, d.s.fx,
    types.NPC.getDisposition(npc, world.players[1])))
  if d.when == 'off' then next_() end
end } }
