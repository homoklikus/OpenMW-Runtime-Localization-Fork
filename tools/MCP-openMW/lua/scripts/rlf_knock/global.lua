-- MCP-openMW: porównanie nokautu (roadmapa portu 1.2) – te same wejścia co w OpenMWGodot (godot/tools/knock_compare.gd).
-- Żądanie: scripts/rlf_knock/request.lua {pos, settle, victim (recordId), fatigue, step, duration}.
-- Gracz w punkcie, po ustabilizowaniu kondycja ofiary ustawiona na `fatigue` (< 0 – nokaut), potem co `step` s
-- próbka aktora przez `duration` s. Wynik w openmw.log: "RLF_KNOCK <rodzaj> <id> <json>", koniec "RLF_KNOCK DONE".
local world = require('openmw.world')
local util = require('openmw.util')
local R = require('scripts.rlf_knock.request')

local function esc(s)
    return (s:gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end))
end

local function enc(v, d)
    d = d or 0
    local t = type(v)
    if v == nil then return 'null' end
    if t == 'boolean' then return tostring(v) end
    if t == 'number' then
        if v ~= v or v == math.huge or v == -math.huge then return 'null' end
        return string.format('%.6g', v)
    end
    if t == 'string' then return '"' .. esc(v) .. '"' end
    if d > 6 then return '"<deep>"' end
    if t == 'table' and #v > 0 then
        local parts = {}
        for i = 1, #v do parts[#parts + 1] = enc(v[i], d + 1) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = enc(tostring(k)) .. ':' .. enc(x, d + 1) end
    return '{' .. table.concat(parts, ',') .. '}'
end

local function out(kind, id, t) print('RLF_KNOCK ' .. kind .. ' ' .. enc(id) .. ' ' .. enc(t)) end

local player, victim = nil, nil
local clock, phase, next_t, t0 = 0, 'start', 0, 0
local samples = {}

local function update(dt)
    clock = clock + dt
    if clock < next_t then return end
    if phase == 'start' then
        player = world.players[1]
        if player == nil then return end
        player:teleport(R.cell or '', util.vector3(R.pos[1], R.pos[2], R.pos[3]), { onGround = true })
        phase, next_t = 'settle', clock + (R.settle or 3)
    elseif phase == 'settle' then
        local bd = math.huge
        for _, a in ipairs(world.activeActors) do
            if a ~= player and a.recordId == R.victim then
                local d = (a.position - player.position):length()
                if d < bd then victim, bd = a, d end
            end
        end
        if victim == nil then
            out('error', 'victim', { victim = R.victim })
            phase = 'done'
            return
        end
        out('meta', 'victim', { recordId = victim.recordId, distance = bd })
        victim:sendEvent('RlfKnockStart', { fatigue = R.fatigue })
        t0 = clock
        phase, next_t = 'sample', clock
    elseif phase == 'sample' then
        victim:sendEvent('RlfKnockQuery', { t = clock - t0 })
        next_t = clock + (R.step or 0.1)
        if clock - t0 >= (R.duration or 20) then phase, next_t = 'collect', clock + 0.5 end
    elseif phase == 'collect' then
        -- po 20 próbek w wierszu: dziennik OpenMW dzieli wiersze dłuższe niż ok. 4 KB i gubi znak na granicy
        for i = 1, #samples, 20 do
            local chunk = {}
            for j = i, math.min(i + 19, #samples) do chunk[#chunk + 1] = samples[j] end
            out('samples', victim.recordId, { samples = chunk })
        end
        phase = 'done'
    elseif phase == 'done' then
        print('RLF_KNOCK DONE')
        phase = 'idle'
    end
end

return {
    engineHandlers = { onUpdate = function(dt)
        local ok, err = pcall(update, dt)
        if not ok then print('RLF_KNOCK ERROR ' .. tostring(err)); phase = 'done' end
    end },
    eventHandlers = {
        RlfKnockSample = function(e)
            samples[#samples + 1] = { e.t, e.lower or '', e.torso or '', e.fatigue, e.knockout, e.knockdown, e.time or -1 }
        end,
    },
}
