-- MCP-openMW: porównanie walki dystansowej (etap 10 portu) – scenariusz globalny. Te same wejścia co
-- godot/tools/ranged_compare.gd. Żądanie: scripts/rlf_ranged/request.lua:
--   {cell, pos, victim_pos, victim (recordId), settle, player = {attributes, skills, health, magicka},
--    series = {{name, kind = 'weapon'|'spell', weapon, ammo, spell, count, skills = {...}, sneak, aim_dz, hold, wait}}}
-- Ofiara stoi w tym samym punkcie (powrót przed każdym strzałem, AI zdjęte co klatkę, zdrowie odnowione); gracz
-- celuje w punkt victim.position + aim_dz i strzela (self.controls.use przez `hold` s). Na strzał jeden wiersz
-- "RLF_RANGED shot {...}": trafienia z I.Combat (kontakt, successful, damage, strength, hitPos), zdrowie ofiary,
-- stan broni, amunicja gracza i ofiary, pociski w komórce. Koniec: "RLF_RANGED DONE".
local world = require('openmw.world')
local util = require('openmw.util')
local types = require('openmw.types')
local C = require('scripts.rlf_ranged.common')
local R = require('scripts.rlf_ranged.request')

local clock, phase, next_t = 0, 'start', 0
local player, victim = nil, nil
local si, shot = 1, 0                 -- seria, numer strzału w serii
local cur = nil                       -- zbierany strzał
local vstate = nil

local function vec(a) return util.vector3(a[1], a[2], a[3]) end

local function yaw_to(from, to)
    local d = to - from
    return math.atan2(d.x, d.y)
end

local function count_world(id)
    local n = 0
    if player == nil or player.cell == nil then return 0 end
    for _, o in ipairs(player.cell:getAll(types.Weapon)) do
        if o.recordId == id then n = n + o.count end
    end
    return n
end

local function give(id, count)
    local inv = types.Actor.inventory(player)
    if inv:countOf(id) < count then
        world.createObject(id, count - inv:countOf(id)):moveInto(inv)
    end
end

local function place_victim()
    local vp = vec(R.victim_pos)
    victim:teleport(R.cell or '', vp, { onGround = true, rotation = util.transform.rotateZ(yaw_to(vp, vec(R.pos))) })
end

local function update(dt)
    clock = clock + dt
    if clock < next_t then return end
    if phase == 'start' then
        player = world.players[1]
        if player == nil then return end
        player:teleport(R.cell or '', vec(R.pos), { onGround = true,
            rotation = util.transform.rotateZ(yaw_to(vec(R.pos), vec(R.victim_pos))) })
        phase, next_t = 'settle', clock + (R.settle or 3)
    elseif phase == 'settle' then
        -- inni aktorzy w pobliżu wyłączeni (zasłanialiby tor pocisków i atakowali)
        for _, a in ipairs(world.activeActors) do
            if a ~= player and a.enabled and (a.position - player.position):length() < (R.calm_radius or 3000) then
                a.enabled = false
            end
        end
        victim = world.createObject(R.victim, 1)
        place_victim()
        player:sendEvent('RlfRangedSetup', { player = R.player })
        phase, next_t = 'victim', clock + 1.5
    elseif phase == 'victim' then
        victim:sendEvent('RlfRangedHold', { pos = R.victim_pos })
        local box = victim:getBoundingBox()
        C.out('meta', { victim = victim.recordId, victim_pos = { victim.position.x, victim.position.y, victim.position.z },
            box_center = { box.center.x, box.center.y, box.center.z }, box_half = { box.halfSize.x, box.halfSize.y, box.halfSize.z },
            player_pos = { player.position.x, player.position.y, player.position.z } })
        phase, next_t = 'series', clock + 0.5
    elseif phase == 'series' then
        local s = R.series[si]
        if s == nil then phase = 'done'; return end
        if s.weapon then give(s.weapon, s.ammo and 1 or ((s.count or 10) + 5)) end
        if s.ammo then give(s.ammo, (s.count or 10) + 5) end
        player:sendEvent('RlfRangedSeries', s)
        shot = 0
        phase, next_t = 'shot', clock + 1.0
    elseif phase == 'shot' then
        local s = R.series[si]
        shot = shot + 1
        if shot > (s.count or 10) then
            si = si + 1
            phase, next_t = 'series', clock + 0.5
            return
        end
        place_victim()
        vstate = nil
        cur = { series = s.name, n = shot, hits = {}, ammo = s.ammo or s.weapon, world_ammo_before = s.ammo and count_world(s.ammo) or 0 }
        victim:sendEvent('RlfRangedReset', { reset_combat = true })
        phase, next_t = 'aim', clock + 0.3
    elseif phase == 'aim' then
        local s = R.series[si]
        local tp = victim.position + util.vector3(0, 0, s.aim_dz or 0)
        player:sendEvent('RlfRangedShot', { target = { tp.x, tp.y, tp.z }, victim = victim })
        cur.dist = (victim.position - player.position):length()
        cur.victim_z = victim.position.z
        phase, next_t = 'fired', clock + 30          -- czeka na RlfRangedShotDone
    elseif phase == 'collect' then
        victim:sendEvent('RlfRangedQuery', { ammo = R.series[si].ammo or R.series[si].weapon or '' })
        phase, next_t = 'collected', clock + 30
    elseif phase == 'emit' then
        cur.victim = vstate
        cur.world_ammo_after = R.series[si].ammo and count_world(R.series[si].ammo) or 0
        C.out('shot', cur)
        phase, next_t = 'shot', clock + 0.2
    elseif phase == 'done' then
        print('RLF_RANGED DONE')
        phase = 'idle'
    end
end

return {
    engineHandlers = { onUpdate = function(dt)
        local ok, err = pcall(update, dt)
        if not ok then print('RLF_RANGED ERROR ' .. tostring(err)); phase = 'done' end
    end },
    eventHandlers = {
        RlfRangedHit = function(e) if cur then cur.hits[#cur.hits + 1] = e end end,
        RlfRangedShotDone = function(e)
            if cur == nil then return end
            for k, v in pairs(e) do cur[k] = v end
            phase, next_t = 'collect', clock + 0.1
        end,
        RlfRangedVictimState = function(e)
            vstate = e
            phase, next_t = 'emit', clock
        end,
        RlfRangedLog = function(e) C.out('log', e) end,
    },
}
