-- MCP-openMW (etap 10): NPC przechodzący przez drzwi w pakiecie AiTravel – porównanie z portem
-- (godot/tools/travel_compare.gd). Żądanie: scripts/rlf_travel/request.lua – komórka, pozycja gracza (z dala),
-- recordId aktora, pozycja startu aktora, cel; `trials` prób po `duration` s. Co 0,25 s pozycja aktora, pakiet
-- i stan drzwi w promieniu `door_radius` od aktora. Wynik: wiersze RLF_TRAVEL (JSON) w openmw.log.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local core = require('openmw.core')
local R = require('scripts.rlf_travel.request')

local player = nil
local phase, t, trial, next_s = 'start', 0, 0, 0
local actor = nil
local pkg = '?'
local doors = {}

local function log(kind, s) print('RLF_TRAVEL ' .. kind .. ' ' .. s) end
local function v3(p) return string.format('[%.1f,%.1f,%.1f]', p.x, p.y, p.z) end

local function findActor()
    for _, a in ipairs(world.activeActors) do
        if a.recordId == R.actor and a ~= player then return a end
    end
    return nil
end

local function doorState(d)
    local ok, st = pcall(function() return types.Door.getDoorState(d) end)
    if ok then return tostring(st) end
    return '?'
end

-- drzwi z listy żądania ([x, y, z, ...]) – najbliższe w promieniu 16 j.
local function doorAt(e)
    local p = util.vector3(e[1], e[2], e[3])
    for _, d in ipairs(doors) do
        if (d.position - p):length() < 16 then return d end
    end
    return nil
end

local function startTrial()
    trial = trial + 1
    local p = util.vector3(R.actor_pos[1], R.actor_pos[2], R.actor_pos[3])
    actor:teleport(R.cell, p, { onGround = true })
    -- drzwi zamknięte na start (stan z danych); open_doors – otwarte; lock_doors – zamek [x, y, z, poziom]
    for _, d in ipairs(doors) do pcall(function() types.Door.activateDoor(d, false) end) end
    for _, e in ipairs(R.open_doors or {}) do
        local d = doorAt(e)
        if d then pcall(function() types.Door.activateDoor(d, true) end) else log('WARN', '"brak drzwi do otwarcia"') end
    end
    for _, e in ipairs(R.lock_doors or {}) do
        local d = doorAt(e)
        if d then
            local ok, err = pcall(function()
                if (e[4] or 0) > 0 then types.Lockable.lock(d, e[4]) else types.Lockable.unlock(d) end
            end)
            if not ok then log('WARN', '"lock ' .. tostring(err) .. '"') end
        end
    end
    t, next_s = 0, 0
    phase = 'settle'
end

return {
    engineHandlers = {
        onPlayerAdded = function(p) player = p end,
        onUpdate = function(dt)
            if player == nil then
                if world.players and world.players[1] then player = world.players[1] else return end
            end
            t = t + dt
            if phase == 'start' then
                player:teleport(R.cell, util.vector3(R.pos[1], R.pos[2], R.pos[3]), { onGround = true })
                phase = 'find'
                t = 0
            elseif phase == 'find' and t > 2 then
                actor = findActor()
                if not actor then log('ERROR', '"brak aktora"'); phase = 'quit'; t = 0; return end
                pcall(function() actor:addScript('scripts/rlf_travel/actor.lua') end)
                for _, d in ipairs(player.cell:getAll(types.Door)) do
                    if not types.Door.isTeleport(d) then doors[#doors + 1] = d end
                end
                log('DOORS', tostring(#doors))
                for _, id in ipairs(R.actor_items or {}) do       -- np. klucz do drzwi (AiPackage::openDoors)
                    local ok, err = pcall(function() world.createObject(id, 1):moveInto(types.Actor.inventory(actor)) end)
                    if not ok then log('WARN', '"item ' .. tostring(err) .. '"') end
                end
                startTrial()
            elseif phase == 'settle' and t > 1.0 then
                actor:sendEvent('RlfTravelStart', { dest = R.dest })
                phase = 'run'
                t, next_s = 0, 0
            elseif phase == 'run' then
                if t >= next_s then
                    next_s = next_s + 0.25
                    actor:sendEvent('RlfTravelQuery', {})
                    local near = {}
                    for _, d in ipairs(doors) do
                        if (d.position - actor.position):length() < (R.door_radius or 400) then
                            local lk = -1
                            pcall(function() lk = types.Lockable.getLockLevel(d) end)
                            near[#near + 1] = string.format('{"pos":%s,"state":"%s","rotz":%.3f,"lock":%d}', v3(d.position),
                                doorState(d), d.rotation:getYaw(), lk)
                        end
                    end
                    local dv = actor.position - util.vector3(R.dest[1], R.dest[2], R.dest[3])
                    local dd = math.sqrt(dv.x * dv.x + dv.y * dv.y)          -- odległość w poziomie (cel AiTravel)
                    if math.abs(dv.z) > 150 then dd = math.max(dd, math.abs(dv.z)) end  -- inne piętro
                    local ws, cs = -1, -1
                    pcall(function() ws = types.Actor.getWalkSpeed(actor) end)
                    pcall(function() cs = types.Actor.getCurrentSpeed(actor) end)
                    log('S', string.format('{"trial":%d,"t":%.2f,"pos":%s,"yaw":%.3f,"walk":%.1f,"speed":%.1f,"dist":%.1f,"pkg":"%s","doors":[%s]}',
                        trial, t, v3(actor.position), actor.rotation:getYaw(), ws, cs, dd, pkg, table.concat(near, ',')))
                    if dd < (R.reach or 64) then
                        log('END', string.format('{"trial":%d,"t":%.2f,"reached":true}', trial, t))
                        phase = 'next'
                        t = 0
                    elseif t > (R.duration or 40) then
                        log('END', string.format('{"trial":%d,"t":%.2f,"reached":false}', trial, t))
                        phase = 'next'
                        t = 0
                    end
                end
            elseif phase == 'next' and t > 1.0 then
                if trial >= (R.trials or 3) then
                    log('DONE', '{}')
                    phase = 'quit'
                    t = 0
                else
                    startTrial()
                end
            elseif phase == 'quit' and t > 1.0 then
                phase = 'done'
                core.quit()
            end
        end,
    },
    eventHandlers = {
        RlfTravelPkg = function(e) pkg = e.pkg end,
    },
}
