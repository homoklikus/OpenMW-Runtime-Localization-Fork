-- Pomiar wydajności OpenMW w tych samych miejscach co tools/city_perf.gd (tylko tymczasowa konfiguracja uruchomienia).
-- places.lua (lista {id, x, y, z, kąt°}) zapisuje tools/perf_openmw.py.
local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local P = require('scripts.mwg_perf.places')

local i, player = 0, nil

local function weather()
    local ok, err = pcall(function()
        local r = player.cell.region
        if r and r ~= '' then core.weather.changeWeather(r, core.weather.records[1]) end
    end)
    if not ok then print('MWG_PERF WARN ' .. tostring(err)) end
end

local function nextPlace()
    i = i + 1
    local p = P.places[i]
    if not p then
        player:sendEvent('MwgPerfEnd', {})
        return
    end
    world.mwscript.getGlobalVariables(player).gamehour = 12
    player:teleport('', util.vector3(p[2], p[3], p[4]), { rotation = util.transform.rotateZ(math.rad(p[5])), onGround = true })
    player:sendEvent('MwgPerfPlace', { id = p[1], settle = P.settle, measure = P.measure })
end

return {
    engineHandlers = { onPlayerAdded = function(p) player = p; nextPlace() end },
    eventHandlers = { MwgPerfNext = nextPlace, MwgPerfWeather = weather,
        MwgPerfCount = function(e) print('MWG_PERF ACTORS ' .. e.id .. ' ' .. #world.activeActors) end },
}
