-- MCP-openMW: porównanie walki dystansowej – skrypt gracza. Ustawia atrybuty i umiejętności z żądania, zakłada
-- broń/amunicję albo wybiera czar, celuje (yawChange/pitchChange do kierunku na punkt celu z wysokości oczu)
-- i strzela: self.controls.use przez `hold` s, potem czeka `wait` s i odsyła stan (kondycja broni, amunicja).
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local camera = require('openmw.camera')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local S, shot = nil, nil
local t, phase = 0, 'idle'
local before = {}

local function set_stats(p)
    if p == nil then return end
    for k, v in pairs(p.attributes or {}) do types.Actor.stats.attributes[k](self).base = v end
    for k, v in pairs(p.skills or {}) do types.NPC.stats.skills[k](self).base = v end
    local h = types.Actor.stats.dynamic.health(self)
    h.base = p.health or 10000; h.current = h.base
    local m = types.Actor.stats.dynamic.magicka(self)
    m.base = p.magicka or 1000; m.current = m.base
    local f = types.Actor.stats.dynamic.fatigue(self)
    f.current = f.base
end

local function weapon_item()
    return types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.CarriedRight)
end

local function cond(o)
    if o == nil then return nil end
    local d = types.Item.itemData(o)
    return d and d.condition or nil
end

local function inv_count(id)
    if id == nil then return 0 end
    return types.Actor.inventory(self):countOf(id)
end

local function eye()
    -- punkt wylotu pocisku gracza: wysokość kamery pierwszej osoby
    local c = camera.getPosition()
    return c
end

return {
    eventHandlers = {
        RlfRangedSetup = function(e)
            camera.setMode(camera.MODE.FirstPerson, true)
            I.Controls.overrideMovementControls(true)
            I.Controls.overrideCombatControls(true)
            set_stats(e.player)
        end,
        RlfRangedSeries = function(s)
            S = s
            set_stats({ attributes = {}, skills = s.skills or {} })
            if s.kind == 'spell' then
                types.Actor.spells(self):add(s.spell)
                types.Actor.setSelectedSpell(self, core.magic.spells.records[s.spell])
                types.Actor.setStance(self, types.Actor.STANCE.Spell)
            else
                local eq = {}
                eq[types.Actor.EQUIPMENT_SLOT.CarriedRight] = s.weapon
                if s.ammo then eq[types.Actor.EQUIPMENT_SLOT.Ammunition] = s.ammo end
                types.Actor.setEquipment(self, eq)
                types.Actor.setStance(self, types.Actor.STANCE.Weapon)
            end
        end,
        RlfRangedShot = function(e)
            shot = e
            -- broń i amunicja założone przed każdym strzałem (nowy stos z dodanych przedmiotów nie zakłada się sam;
            -- broń rzucana – kolejny egzemplarz stosu), czar – postawa magii
            if S.kind == 'spell' then
                if types.Actor.getStance(self) ~= types.Actor.STANCE.Spell then
                    types.Actor.setSelectedSpell(self, core.magic.spells.records[S.spell])
                    types.Actor.setStance(self, types.Actor.STANCE.Spell)
                end
            else
                local w = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.CarriedRight)
                local am = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.Ammunition)
                if w == nil or w.recordId ~= S.weapon or (S.ammo and (am == nil or am.recordId ~= S.ammo)) then
                    local eq = {}
                    eq[types.Actor.EQUIPMENT_SLOT.CarriedRight] = S.weapon
                    if S.ammo then eq[types.Actor.EQUIPMENT_SLOT.Ammunition] = S.ammo end
                    types.Actor.setEquipment(self, eq)
                end
                if types.Actor.getStance(self) ~= types.Actor.STANCE.Weapon then
                    types.Actor.setStance(self, types.Actor.STANCE.Weapon)
                end
            end
            local f = types.Actor.stats.dynamic.fatigue(self); f.current = f.base
            local m = types.Actor.stats.dynamic.magicka(self); m.current = m.base
            local h = types.Actor.stats.dynamic.health(self); h.current = h.base
            before = { cond = cond(weapon_item()), ammo = inv_count(S.ammo or (S.kind ~= 'spell' and S.weapon or nil)),
                magicka = m.current, weapon = S.weapon }
            phase, t = 'aim', 0
        end,
    },
    engineHandlers = {
        onFrame = function(dt)
            local c = self.controls
            c.movement, c.sideMovement, c.jump, c.run = 0, 0, false, false
            c.sneak = (S ~= nil and S.sneak) and true or false
            c.yawChange, c.pitchChange = 0, 0
            if phase == 'aim' and shot ~= nil then
                local tp = util.vector3(shot.target[1], shot.target[2], shot.target[3])
                local d = tp - eye()
                local yaw = math.atan2(d.x, d.y)
                local pitch = math.atan2(-d.z, util.vector2(d.x, d.y):length())
                local dy = yaw - self.rotation:getYaw()
                while dy > math.pi do dy = dy - 2 * math.pi end
                while dy < -math.pi do dy = dy + 2 * math.pi end
                c.yawChange = dy
                c.pitchChange = pitch - self.rotation:getPitch()
            elseif phase == 'hold' then
                c.use = self.ATTACK_TYPE.Any
            else
                c.use = self.ATTACK_TYPE.NoAttack
            end
        end,
        onUpdate = function(dt)
            if phase == 'idle' or dt <= 0 then return end
            t = t + dt
            if phase == 'aim' and t > 0.6 then
                local tp = util.vector3(shot.target[1], shot.target[2], shot.target[3])
                local d = tp - eye()
                before.aim = { yaw = self.rotation:getYaw(), pitch = self.rotation:getPitch(),
                    want_pitch = math.atan2(-d.z, util.vector2(d.x, d.y):length()),
                    eye_dz = eye().z - self.position.z }
                phase, t = 'hold', 0
            elseif phase == 'hold' and t >= (S.hold or 2.0) then
                phase, t = 'flight', 0
            elseif phase == 'flight' and t >= (S.wait or 2.0) then
                local m = types.Actor.stats.dynamic.magicka(self)
                core.sendGlobalEvent('RlfRangedShotDone', { aim = before.aim,
                    cond_before = before.cond, cond_after = cond(weapon_item()),
                    weapon_after = weapon_item() and weapon_item().recordId or nil,
                    ammo_before = before.ammo, ammo_after = inv_count(S.ammo or (S.kind ~= 'spell' and S.weapon or nil)),
                    magicka_used = before.magicka - m.current,
                    stance = types.Actor.getStance(self),
                    selected_spell = types.Actor.getSelectedSpell(self) and types.Actor.getSelectedSpell(self).id or nil })
                phase = 'idle'
            end
        end,
    },
}
