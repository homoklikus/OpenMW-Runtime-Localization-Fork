-- Audyt 2026-12 (3): sonda GLOBAL przypadku held_lights.
local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local types = require('openmw.types')
local A = types.Actor
local PL = { { 'council', 'Balmora, Council Club', util.vector3(-256, 256, -315) }, { 'mages', 'Balmora, Guild of Mages', util.vector3(768, -512, -699) },
  { 'foreign', 'Vivec, Foreign Quarter Plaza', util.vector3(1391, 293, 227) }, { 'ghost', 'Ghostgate, Tower of Dusk Lower Level', util.vector3(-1487, 1739, -128) },
  { 'seyda_day', '', util.vector3(-12288, -69632, 120), 12 }, { 'seyda_night', '', util.vector3(-12288, -69632, 120), 23 },
  { 'balmora_night', '', util.vector3(-22460, -15900, 500), 23 }, { 'balmora_day', '', util.vector3(-22460, -15900, 500), 12 } }
local i, t, on = 0, 0, false
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if i == 0 and t > 2 or on and t > 5 then
    if on then
      local out = {}
      for _, a in ipairs(world.activeActors) do
        if types.NPC.objectIsInstance(a) then
          local it = A.getEquipment(a, A.EQUIPMENT_SLOT.CarriedLeft)
          if it then out[#out + 1] = a.recordId .. '=' .. it.recordId end
        end
      end
      table.sort(out)
      print('RLF_LUA held_' .. PL[i][1] .. ' {"left":"' .. table.concat(out, ' ') .. '"}')
    end
    i = i + 1 t = 0 on = true
    local p = PL[i]
    if not p then print('RLF_LUA DONE') core.quit() on = false i = 99 return end
    if p[4] then world.mwscript.getGlobalVariables(world.players[1]).gamehour = p[4] end
    world.players[1]:teleport(p[2], p[3], { onGround = true })
  end
end } }
