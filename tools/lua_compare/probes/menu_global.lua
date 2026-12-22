-- Etap 11B: sonda GLOBAL przypadku menu – zdarzenie z menu do gry i z powrotem (Player.sendMenuEvent).
local world = require('openmw.world')
local types = require('openmw.types')
return { eventHandlers = { rlf_menu_go = function(d) types.Player.sendMenuEvent(world.players[1], 'rlf_menu_save', d) end } }
