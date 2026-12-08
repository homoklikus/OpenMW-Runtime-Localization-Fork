-- MCP-openMW: sprawdzenie pozycji testowych w działającym silniku (etap 10). Dla każdego punktu z żądania gracz
-- jest teleportowany z onGround (jak w scenariuszach porównań), po `settle` s zapisywana jest pozycja, potem próba
-- ruchu w 4 kierunkach (`move` s każdy, powrót do punktu przed kolejnym). Zaklinowanie: brak ruchu we wszystkich
-- kierunkach albo wypchnięcie daleko od celu. Wynik w openmw.log: "RLF_PLACE <rodzaj> <id> <json>", koniec "RLF_PLACE DONE".
local world = require('openmw.world')
local util = require('openmw.util')
local R = require('scripts.rlf_place.request')

local function enc(v)
    local t = type(v)
    if v == nil then return 'null' end
    if t == 'boolean' then return tostring(v) end
    if t == 'number' then
        if v ~= v or v == math.huge or v == -math.huge then return 'null' end
        return string.format('%.6g', v)
    end
    if t == 'string' then return '"' .. v:gsub('[%c"\\]', '') .. '"' end
    local parts = {}
    if #v > 0 then
        for i = 1, #v do parts[#parts + 1] = enc(v[i]) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    for k, x in pairs(v) do parts[#parts + 1] = enc(tostring(k)) .. ':' .. enc(x) end
    return '{' .. table.concat(parts, ',') .. '}'
end

local function out(kind, id, t) print('RLF_PLACE ' .. kind .. ' ' .. enc(id) .. ' ' .. enc(t)) end
local function v3(t) return util.vector3(t[1], t[2], t[3]) end
local function arr(v) return { v.x, v.y, v.z } end

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }   -- przód, tył, prawo, lewo (movement, sideMovement)
local player = nil
local clock, phase, next_t = 0, 'start', 0
local idx, dir, cur, settled, moves = 0, 0, nil, nil, {}

local function goto_point(p)
    player:teleport(p.cell or '', v3(p.pos), { onGround = true, rotation = util.transform.rotateZ(p.yaw or 0) })
end

return {
    engineHandlers = {
        onUpdate = function(dt)
            clock = clock + dt
            if clock < next_t then return end
            if phase == 'start' then
                player = world.players[1]
                if player == nil then return end
                if R.points[1] then goto_point(R.points[1]) end       -- od pierwszej klatki – bez postoju w środku komórki
                phase, next_t = 'next', clock + (R.initial or 3)
            elseif phase == 'next' then
                idx = idx + 1
                cur = R.points[idx]
                if cur == nil then
                    print('RLF_PLACE DONE')
                    phase = 'done'
                    return
                end
                goto_point(cur)
                phase, next_t = 'settle', clock + (R.settle or 1.5)
            elseif phase == 'settle' then
                settled = player.position
                out('settled', cur.id, { pos = arr(settled), cell = player.cell.name, exterior = player.cell.isExterior })
                dir, moves = 0, {}
                phase = 'move'
            elseif phase == 'move' then
                dir = dir + 1
                if dir > #DIRS then
                    out('moves', cur.id, { moves = moves })
                    phase = 'next'
                    return
                end
                player:teleport(player.cell.isExterior and '' or player.cell.name, settled,
                    { onGround = false, rotation = util.transform.rotateZ(cur.yaw or 0) })
                player:sendEvent('RlfPlaceMove', { f = DIRS[dir][1], s = DIRS[dir][2] })
                phase, next_t = 'measure', clock + (R.move or 0.6)
            elseif phase == 'measure' then
                player:sendEvent('RlfPlaceMove', { f = 0, s = 0 })
                local d = player.position - settled
                moves[#moves + 1] = { dx = d.x, dy = d.y, dz = d.z, dist = util.vector2(d.x, d.y):length() }
                phase, next_t = 'move', clock + 0.2
            end
        end,
    },
}
