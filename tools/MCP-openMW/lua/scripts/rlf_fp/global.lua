-- MCP-openMW (etap 10): broń i czary w pierwszej osobie – porównanie z portem (fpcmp.py, godot/tools/fp_compare.gd).
-- Skrypt globalny: postać na sprawdzonej pozycji (placement.gate), godzina, pogoda, przedmioty/czary scenariuszy,
-- a na zrzut – zatrzymanie czasu symulacji (setSimulationTimeScale(0): animacje stoją w klatce klucza tekstowego),
-- znacznik RLF_FP READY <id> dla programu MCP (F12 do okna bez aktywowania) i wznowienie po captureSeconds.
local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local types = require('openmw.types')
local R = require('scripts.rlf_fp.request')

local player = nil
local phase = 'wait_player'
local deadline = 0
local index = 0
local frozenUntil = nil

local function log(msg) print('RLF_FP ' .. msg) end

local function setup()
    local ok, err = pcall(function()
        local g = world.mwscript.getGlobalVariables(player)
        g.gamehour = R.hour or 12
    end)
    if not ok then log('WARN gamehour ' .. tostring(err)) end
    -- pogoda jak rlf_capture: changeWeather w regionie komórki gracza i advanceTime (koniec przejścia od razu)
    if R.weather and player.cell and player.cell.isExterior and player.cell.region then
        local record = core.weather.records[R.weather]
        if record then
            local okw, errw = pcall(core.weather.changeWeather, player.cell.region, record)
            if not okw then log('WARN weather ' .. tostring(errw)) end
            pcall(world.advanceTime, 0.001)
        else
            log('WARN brak rekordu pogody ' .. tostring(R.weather))
        end
    end
    local inv = types.Actor.inventory(player)
    for _, sc in ipairs(R.scenarios) do
        for _, id in pairs({ w = sc.weapon, a = sc.ammo, s = sc.shield }) do  -- pairs: ipairs kończy na pierwszym nil (brak amunicji)
            if id and id ~= '' then
                local ok2, err2 = pcall(function() world.createObject(id, sc.ammo == id and (sc.ammo_count or 50) or 1):moveInto(inv) end)
                if not ok2 then log('WARN item ' .. id .. ' ' .. tostring(err2)) end
            end
        end
    end
end

return {
    engineHandlers = {
        onPlayerAdded = function(p) player = p end,
        onUpdate = function()
            if player == nil then
                if world.players and world.players[1] then player = world.players[1] else return end
            end
            local now = core.getRealTime()
            if frozenUntil and now >= frozenUntil then
                frozenUntil = nil
                world.setSimulationTimeScale(1)
                player:sendEvent('RlfFpResume', {})
            end
            if phase == 'wait_player' then
                log('START ' .. #R.scenarios)
                player:teleport(R.cell or '', util.vector3(R.pos[1], R.pos[2], R.pos[3]),
                    { onGround = true, rotation = util.transform.rotateZ(R.yaw or 0) })
                phase = 'setup'
                deadline = now + (R.settle or 3)
            elseif phase == 'setup' and now >= deadline then
                setup()
                world.setGameTimeScale(0)
                phase = 'next'
                deadline = now + 1
            elseif phase == 'next' and now >= deadline then
                index = index + 1
                local sc = R.scenarios[index]
                if sc == nil then
                    log('DONE')
                    phase = 'quit'
                    deadline = now + 1
                    return
                end
                log('SCENARIO ' .. sc.id)
                player:sendEvent('RlfFpStart', { sc = sc, pitch = R.pitch or 0, yaw = R.yaw or 0 })
                phase = 'running'
                deadline = now + (sc.timeout or 40)
            elseif phase == 'running' and now >= deadline then
                log('WARN timeout ' .. R.scenarios[index].id)
                player:sendEvent('RlfFpAbort', {})
                phase = 'next'
                deadline = now + 2
            elseif phase == 'quit' and now >= deadline then
                phase = 'done'
                core.quit()
            end
        end,
    },
    eventHandlers = {
        RlfFpShot = function(e)
            -- klatka klucza tekstowego: czas symulacji stoi, MCP robi zrzut ekranu silnika
            world.setSimulationTimeScale(0)
            log('READY ' .. e.id)
            frozenUntil = core.getRealTime() + (R.captureSeconds or 2.5)
        end,
        RlfFpDone = function(e)
            log('END ' .. e.id)
            phase = 'next'
            deadline = core.getRealTime() + 1.5
        end,
    },
}
