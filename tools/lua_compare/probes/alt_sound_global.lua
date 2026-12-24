-- Audyt 2026-12 (7): sonda GLOBAL przypadku alt_sound – ten sam scenariusz co aud_sound (PlaySound3D, PlayLoopSound3D, StopSound, GetSoundPlaying).
local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local S = core.sound
local a, b, pl
local function q(x) return tostring(S.isSoundPlaying('Fire 50', x)) .. ',' .. tostring(S.isSoundPlaying('Fire', x)) .. ',' .. tostring(S.isSoundPlaying('Door Heavy Open', x)) end
local function out(tag) print(string.format('RLF_LUA snd_%s {"a":"%s","b":"%s","player":"%s"}', tag, q(a), q(b), q(pl))) end
local STEPS = {
  function() pl = world.players[1]
    a = world.createObject('fargoth', 1) a:teleport(pl.cell, pl.position + util.vector3(150, 0, 0), { onGround = true })
    b = world.createObject('eldafire', 1) b:teleport(pl.cell, pl.position + util.vector3(-150, 0, 0), { onGround = true }) end,
  function() out('0_silence') end,
  function() S.playSound3d('Fire 50', a) S.playSound3d('Fire', b, { loop = true }) S.playSound3d('Door Heavy Open', pl) S.playSound3d('Fire', a, { loop = true, volume = 0.5 }) end,
  function() out('1_playing') end,
  function() S.stopSound3d('Fire', b) end,
  function() out('2_stop_b') end,
  function() S.stopSound3d('Fire', a) S.stopSound3d('Fire 50', a) end,
  function() out('3_stop_a') end,
  function() S.playSound3d('Door Heavy Open', a) end, function() end, function() end, function() end, function() end, function() end, function() end, function() end,
  function() out('4_short_ended') print('RLF_LUA DONE') core.quit() end,
}
local last, k = core.getRealTime(), 0
return { engineHandlers = { onUpdate = function()
  if k <= #STEPS and core.getRealTime() > last + (k == 0 and 3 or 0.5) then last = core.getRealTime() k = k + 1 if STEPS[k] then STEPS[k]() end end
end } }
