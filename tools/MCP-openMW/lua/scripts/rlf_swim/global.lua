-- MCP-openMW: porównanie pływania (roadmapa 1.1) – scenariusz globalny: gracz w wodzie w punkcie z żądania
-- (scripts/rlf_swim/request.lua), potem skrypt gracza prowadzi fazy ruchu i zapisuje próbki do openmw.log
-- ("RLF_SWIM <rodzaj> <json>"). Te same fazy: godot/tools/swim_compare.gd.
local world = require('openmw.world')
local util = require('openmw.util')
local R = require('scripts.rlf_swim.request')

local clock, phase, next_t = 0, 'start', 0
return {
    engineHandlers = {
        onUpdate = function(dt)
            clock = clock + dt
            if clock < next_t or phase == 'running' then return end
            local player = world.players[1]
            if player == nil then return end
            if phase == 'start' then
                player:teleport(R.cell or '', util.vector3(R.pos[1], R.pos[2], R.pos[3]),
                    { rotation = util.transform.rotateZ(math.rad(R.yaw or 0)) })
                phase, next_t = 'teleported', clock + 1.0
            elseif phase == 'teleported' then
                player:sendEvent('RlfSwimRun', R)
                phase = 'running'
            end
        end,
    },
}
