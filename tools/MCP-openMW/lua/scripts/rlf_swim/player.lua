-- MCP-openMW: porównanie pływania (roadmapa 1.1) – skrypt gracza: kamera trzeciej osoby, sterowanie przejęte
-- (I.Controls.overrideMovementControls), kolejne fazy z żądania (ruch, bieg, obrót, pochylenie), co `step` s
-- próbka: grupy animacji na częściach ciała (animation.getActiveGroup), czas i tempo grupy, pozycja, poziom
-- wody komórki, isSwimming. Wynik w openmw.log: "RLF_SWIM sample {...}", na końcu "RLF_SWIM DONE".
local self = require('openmw.self')
local types = require('openmw.types')
local camera = require('openmw.camera')
local anim = require('openmw.animation')
local util = require('openmw.util')
local I = require('openmw.interfaces')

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
        if v == math.floor(v) and math.abs(v) < 9007199254740992 then return string.format('%.0f', v) end
        return string.format('%.6g', v)
    end
    if t == 'string' then return '"' .. esc(v) .. '"' end
    if d > 5 then return '"<deep>"' end
    if t == 'table' and #v > 0 then
        local parts = {}
        for i = 1, #v do parts[#parts + 1] = enc(v[i], d + 1) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = enc(tostring(k)) .. ':' .. enc(x, d + 1) end
    return '{' .. table.concat(parts, ',') .. '}'
end

local R = nil
local eye_t, eye = -1, nil
local clock, idx, phase_t, next_sample = 0, 0, 0, 0
local last_pos, last_t = nil, 0
local BG = { lower = anim.BONE_GROUP.LowerBody, torso = anim.BONE_GROUP.Torso,
    larm = anim.BONE_GROUP.LeftArm, rarm = anim.BONE_GROUP.RightArm }

local function controls(ph)
    local c = self.controls
    c.movement = ph.movement or 0
    c.sideMovement = ph.side or 0
    c.run = ph.run or false
    c.yawChange = 0
    c.pitchChange = 0
    c.jump = false
end

local function sample()
    local dt = clock - last_t
    last_t = clock
    local s = { t = clock, phase = R.phases[idx].name }
    local p = self.position
    s.pos = { p.x, p.y, p.z }
    s.yaw = math.deg(self.rotation:getYaw())
    s.pitch = math.deg(self.rotation:getPitch())
    s.swimming = types.Actor.isSwimming(self)
    s.water = self.cell and self.cell.waterLevel or nil
    s.camera = camera.getMode()
    if last_pos ~= nil and dt > 0 then
        s.speed = (p - last_pos):length() / dt
        local d = p - last_pos
        s.hspeed = util.vector2(d.x, d.y):length() / dt
    end
    last_pos = p
    s.groups = {}
    for k, g in pairs(BG) do
        local grp = anim.getActiveGroup(self, g)
        if grp ~= nil and grp ~= '' then
            s.groups[k] = { group = grp, time = anim.getCurrentTime(self, grp), speed = anim.getSpeed(self, grp) }
        end
    end
    print('RLF_SWIM sample ' .. enc(s))
end

return {
    eventHandlers = {
        RlfSwimEye = function()
            camera.setMode(camera.MODE.FirstPerson, true)
            eye_t, eye = 0, { first = {}, third = {} }
        end,
        RlfSwimRun = function(req)
            R = req
            I.Controls.overrideMovementControls(true)
            camera.setMode(camera.MODE.ThirdPerson, true)
            idx, phase_t, clock, next_sample = 1, 0, 0, 0
            local rec = types.NPC.record(self)
            local race = types.NPC.races.record(rec.race)
            print('RLF_SWIM actor ' .. enc({ race = rec.race, male = rec.isMale, scale = self.scale,
                height = race and (rec.isMale and race.height.male or race.height.female) or nil,
                weight = race and (rec.isMale and race.weight.male or race.weight.female) or nil }))
            print('RLF_SWIM PHASE ' .. R.phases[1].name)
        end,
    },
    engineHandlers = {
        onFrame = function(dt)
            if R == nil or idx == 0 or idx > #R.phases then return end
            local ph = R.phases[idx]
            controls(ph)
            if ph.yaw then self.controls.yawChange = math.rad(ph.yaw) * dt end
            if ph.pitch then self.controls.pitchChange = math.rad(ph.pitch) * dt end
        end,
        onUpdate = function(dt)
            if eye_t >= 0 and dt > 0 then
                -- Camera: pierwsza osoba – węzeł „Camera” szkieletu 1st, trzecia – punkt śledzenia (mHeight × skala)
                eye_t = eye_t + dt
                local mode = camera.getMode()
                local key = (mode == camera.MODE.FirstPerson) and 'first' or 'third'
                if eye_t > 0.5 then
                    local z = camera.getPosition().z - self.position.z
                    local tp = camera.getTrackedPosition and camera.getTrackedPosition() or nil
                    eye[key][#eye[key] + 1] = { z = z, tracked = tp and (tp.z - self.position.z) or nil }
                end
                if eye_t > 1.2 and key == 'first' then
                    camera.setMode(camera.MODE.ThirdPerson, true)
                    eye_t = 0.01
                    eye.switched = true
                elseif eye_t > 1.2 and eye.switched then
                    print('RLF_SWIM eye ' .. enc(eye))
                    eye_t = -1
                end
            end
            if R == nil or idx == 0 or idx > #R.phases or dt <= 0 then return end
            clock = clock + dt
            phase_t = phase_t + dt
            local hp = types.Actor.stats.dynamic.health(self)
            hp.current = math.max(hp.current, hp.base)        -- bez śmierci (ryby, utonięcie)
            if clock >= next_sample then
                sample()
                next_sample = clock + R.step
            end
            if phase_t >= R.phases[idx].duration then
                idx = idx + 1
                phase_t = 0
                if idx > #R.phases then
                    controls({})
                    I.Controls.overrideMovementControls(false)
                    print('RLF_SWIM DONE')
                else
                    print('RLF_SWIM PHASE ' .. R.phases[idx].name)
                end
            end
        end,
    },
}
