-- MCP-openMW (etap 10): broń i czary w pierwszej osobie – sterowanie gracza bez wejścia użytkownika.
-- Scenariusz: dobycie (stance), zamach do „<typ> max attack”, puszczenie (klucz „hit”/„release”), schowanie;
-- czar: gotowość, rzut (klucz „<zasięg> release”), lot pocisku. Zrzut na kluczu tekstowym z listy sc.shots
-- ({id, key, delay}) – opóźnienie w sekundach symulacji. Wiersze RLF_FP KEY/STATE do porównania czasu zdarzeń.
local self = require('openmw.self')
local camera = require('openmw.camera')
local types = require('openmw.types')
local core = require('openmw.core')
local anim = require('openmw.animation')
local I = require('openmw.interfaces')

local sc = nil
local step = ''
local t = 0            -- czas symulacji od początku scenariusza
local stepT = 0
local use = 0
local frozen = false
local blocked = false
local taken = {}
local pending = {}     -- zrzuty z opóźnieniem: {id, at}
local logAcc = 0
local yaw, pitch = 0, 0

local function log(msg) print('RLF_FP ' .. msg) end
local function q(s) return '"' .. tostring(s):gsub('"', "'") .. '"' end

local function stateRow(ev)
    local g = ''
    pcall(function() g = anim.getActiveGroup(self, anim.BONE_GROUP.RightArm) or '' end)
    local tm = -1
    if g ~= '' then pcall(function() tm = anim.getCurrentTime(self, g) or -1 end) end
    -- kamera względem korzenia aktora (jednostki MW, układ świata) – porównanie punktu zaczepienia efektów
    -- (Animation::addEffect: mInsert) z położeniem kamery pierwszej osoby (węzeł „Camera” szkieletu 1st)
    local cp = camera.getPosition() - self.position
    return string.format('{"ev":%s,"sc":%s,"t":%.3f,"stance":%d,"group":%s,"time":%.3f,"use":%d,"step":%s,'
        .. '"cam_rel":[%.2f,%.2f,%.2f],"cam_yaw":%.4f,"cam_pitch":%.4f,"fov":%.4f,"pos":[%.1f,%.1f,%.1f]}',
        q(ev), q(sc and sc.id or ''), t, types.Actor.getStance(self), q(g), tm, use, q(step),
        cp.x, cp.y, cp.z, camera.getYaw(), camera.getPitch(), camera.getFieldOfView(),
        self.position.x, self.position.y, self.position.z)
end

local function shoot(id)
    if taken[id] then return end
    taken[id] = true
    frozen = true
    log('STATE ' .. stateRow('shot:' .. id))
    core.sendGlobalEvent('RlfFpShot', { id = sc.id .. '-' .. id })
end

local function setStep(s)
    step = s
    stepT = 0
    log('STATE ' .. stateRow('step'))
end

I.AnimationController.addTextKeyHandler('', function(group, key)
    if sc == nil then return end
    local k = string.lower(key)
    local tm = -1
    pcall(function() tm = anim.getCurrentTime(self, group) or -1 end)
    -- klucz wieloliniowy w KF (np. „SpellCast: Equip Stop\r\nIdleSpell: Start”) wywołuje zdarzenia wszystkich
    -- linii, gdy przechodzi przez niego dowolna grupa; zdarzenie grupy, która tego miejsca nie odtwarza (czas
    -- grupy daleko od klucza albo grupa nieaktywna), jest obce – zapis z "foreign":1, bez wpływu na kroki i zrzuty
    local kt = -1
    pcall(function() kt = anim.getTextKeyTime(self, string.lower(group) .. ': ' .. k) or -1 end)
    local foreign = (tm < 0) or (kt >= 0 and (tm < kt - 0.02 or tm > kt + 0.25))
    log(string.format('KEY {"sc":%s,"t":%.3f,"group":%s,"key":%s,"time":%.3f,"ktime":%.3f,"foreign":%d}',
        q(sc.id), t, q(group), q(k), tm, kt, foreign and 1 or 0))
    if foreign then return end
    for _, s in ipairs(sc.shots or {}) do
        if not taken[s.id] and k == string.lower(s.key) then
            if (s.delay or 0) > 0 then
                table.insert(pending, { id = s.id, at = t + s.delay })
                taken[s.id] = 'pending'
            else
                shoot(s.id)
            end
        end
    end
    if step == 'draw' and k == 'equip stop' then
        setStep('ready')
    elseif step == 'windup' and k:match('max attack$') then
        setStep('hold')
    elseif step == 'windup' and sc.kind == 'spell' and k:match('release$') then
        use = 0
        setStep('after')
    elseif step == 'holster' and k == 'unequip stop' then
        setStep('end')
    end
end)

local function begin(e)
    sc, t, use, taken, pending, frozen, blocked = e.sc, 0, 0, {}, {}, false, false
    yaw, pitch = e.yaw, e.pitch
    pcall(function() I.Controls.overrideCombatControls(true) end)
    pcall(function() I.Controls.overrideMovementControls(true) end)
    if I.Camera then
        pcall(function() I.Camera.disableModeControl('rlf_fp') end)
        pcall(function() I.Camera.disableHeadBobbing('rlf_fp') end)
    end
    camera.setMode(camera.MODE.FirstPerson, true)
    if I.UI and I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
    types.Actor.setStance(self, types.Actor.STANCE.Nothing)
    if sc.kind == 'spell' then
        -- rzut bez porażki (port: player_cast(0, true)): umiejętności szkół magii i atrybuty na 100
        pcall(function()
            for _, sk in ipairs({ 'destruction', 'restoration', 'alteration', 'illusion', 'conjuration', 'mysticism' }) do
                types.NPC.stats.skills[sk](self).base = 100
            end
            types.Actor.stats.attributes.willpower(self).base = 100
            types.Actor.stats.attributes.luck(self).base = 100
        end)
        pcall(function() types.Actor.spells(self):add(sc.spell) end)
        local ok, err = pcall(types.Actor.setSelectedSpell, self, sc.spell)
        if not ok then log('WARN spell ' .. tostring(err)) end
        local eq = types.Actor.getEquipment(self)
        eq[types.Actor.EQUIPMENT_SLOT.CarriedRight] = nil
        types.Actor.setEquipment(self, eq)
    else
        local eq = types.Actor.getEquipment(self)
        eq[types.Actor.EQUIPMENT_SLOT.CarriedRight] = sc.weapon
        if sc.ammo then eq[types.Actor.EQUIPMENT_SLOT.Ammunition] = sc.ammo end
        if sc.shield then eq[types.Actor.EQUIPMENT_SLOT.CarriedLeft] = sc.shield end
        types.Actor.setEquipment(self, eq)
    end
    setStep('equip')
end

return {
    engineHandlers = {
        -- playercontrols.lua ustawia controls.movement z wejścia w onFrame – ruch scenariusza (sc.move) po nim
        onFrame = function()
            if sc ~= nil and sc.move and step ~= 'equip' and step ~= 'draw' then
                self.controls.movement = 1
            end
        end,
        onUpdate = function(dt)
            if sc == nil then return end
            -- sc.move: ruch do przodu od gotowości (efekty magiczne w ruchu – cząsteczki świata zostają w miejscu
            -- emisji); sterowanie przez controls (bez przejmowania klawiatury)
            self.controls.movement = (sc.move and step ~= 'equip' and step ~= 'draw') and 1 or 0
            self.controls.sideMovement = 0
            self.controls.use = use
            camera.setPitch(pitch)
            -- nachylenie postaci jak przy sterowaniu myszą (playercontrols: controls.pitchChange) – szyja modelu
            -- 1. osoby obraca się z rot[0] aktora (NpcAnimation::runAnimation), nie z samej kamery
            pcall(function()
                self.controls.pitchChange = pitch - self.rotation:getPitch()
            end)
            if frozen then return end
            t = t + dt
            stepT = stepT + dt
            pcall(function()
                local m = types.Actor.stats.dynamic.magicka(self)
                if m.current < m.base then m.current = m.base end
                local f = types.Actor.stats.dynamic.fatigue(self)
                if f.current < f.base then f.current = f.base end
            end)
            for i = #pending, 1, -1 do
                if t >= pending[i].at then
                    local id = pending[i].id
                    table.remove(pending, i)
                    taken[id] = nil
                    shoot(id)
                    return
                end
            end
            logAcc = logAcc + dt
            if logAcc >= 0.1 then
                logAcc = 0
                log('STATE ' .. stateRow('s'))
            end
            if step == 'equip' and stepT > 0.5 then
                types.Actor.setStance(self, sc.kind == 'spell' and types.Actor.STANCE.Spell or types.Actor.STANCE.Weapon)
                setStep('draw')
            elseif step == 'draw' and stepT > 6 then
                log('WARN brak klucza equip stop')
                setStep('ready')
            elseif step == 'ready' and stepT > 0.6 then
                if sc.attack == false then setStep('wait') else
                    use = 1                      -- self.ATTACK_TYPE.Any: typ ataku wg ruchu (stoi – rąbanie)
                    setStep('windup')
                end
            elseif step == 'windup' and stepT > 8 then
                log('WARN brak max attack / release')
                use = 0
                setStep('after')
            elseif step == 'hold' and stepT > (sc.hold or 0.3) then
                use = 0
                setStep('after')
            elseif step == 'wait' and sc.block and not blocked and stepT > 0.2 then
                -- udany blok jak refreshHitRecoilAnims (CharState_Block): „shield” od „block start” do „block stop”,
                -- priorytet Hit, lewe ramię Block, dół WeaponLowerBody, maska całego ciała
                blocked = true
                local ok, err = pcall(function()
                    I.AnimationController.playBlendedAnimation('shield', {
                        startKey = 'block start', stopKey = 'block stop', loops = 2147483647,
                        blendMask = anim.BLEND_MASK.All, autoDisable = true,
                        priority = {
                            [anim.BONE_GROUP.LeftArm] = anim.PRIORITY.Block,
                            [anim.BONE_GROUP.RightArm] = anim.PRIORITY.Hit,
                            [anim.BONE_GROUP.Torso] = anim.PRIORITY.Hit,
                            [anim.BONE_GROUP.LowerBody] = anim.PRIORITY.WeaponLowerBody,
                        },
                    })
                end)
                if not ok then log('WARN block ' .. tostring(err)) end
            elseif (step == 'after' and stepT > (sc.after or 2.5)) or (step == 'wait' and stepT > (sc.block and 2.5 or 1.5)) then
                types.Actor.setStance(self, types.Actor.STANCE.Nothing)
                setStep('holster')
            elseif step == 'holster' and stepT > 6 then
                log('WARN brak klucza unequip stop')
                setStep('end')
            elseif step == 'end' and stepT > 0.5 and #pending == 0 then
                local id = sc.id
                sc = nil
                core.sendGlobalEvent('RlfFpDone', { id = id })
            end
        end,
    },
    eventHandlers = {
        RlfFpStart = begin,
        RlfFpResume = function() frozen = false end,
        RlfFpAbort = function() sc = nil; use = 0 end,
    },
}
