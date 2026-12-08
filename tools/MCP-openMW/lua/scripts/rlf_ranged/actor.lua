-- MCP-openMW: porównanie walki dystansowej – skrypt ofiary. Zapisuje każde trafienie (I.Combat.addOnHitHandler –
-- wywoływany przed obsługą wbudowaną, więc obrażenia przed pancerzem i trudnością), trzyma ofiarę bez AI
-- w miejscu i na żądanie odnawia zdrowie oraz odsyła stan (zdrowie, amunicja w ekwipunku).
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local I = require('openmw.interfaces')

local hold = false
local hp_reset = nil

I.Combat.addOnHitHandler(function(a)
    if not hold then return end
    -- pola obiektów mogą być już niedostępne (broń rzucana zużyta w locie) – każde odczytywane osobno
    local function get(f) local ok, v = pcall(f); if ok then return v end; return nil end
    core.sendGlobalEvent('RlfRangedHit', { successful = a.successful, source = a.sourceType,
        damage = get(function() return a.damage.health end), fatigue = get(function() return a.damage.fatigue end),
        strength = a.strength, ammo = get(function() return a.ammo end),
        weapon = get(function() return a.weapon.recordId end), attacker = get(function() return a.attacker.recordId end),
        hit_dz = get(function() return a.hitPos.z - self.position.z end),
        health_before = types.Actor.stats.dynamic.health(self).current })
end)

return {
    eventHandlers = {
        RlfRangedHold = function() hold = true end,
        RlfRangedReset = function(e)
            local h = types.Actor.stats.dynamic.health(self)
            h.current = h.base
            hp_reset = h.base
            if e.reset_combat then I.AI.removePackages() end
        end,
        RlfRangedQuery = function(e)
            local h = types.Actor.stats.dynamic.health(self)
            core.sendGlobalEvent('RlfRangedVictimState', { health = h.current, health_base = h.base,
                health_lost = (hp_reset or h.base) - h.current, dead = types.Actor.isDead(self),
                ammo_in_inventory = e.ammo ~= '' and types.Actor.inventory(self):countOf(e.ammo) or 0,
                in_combat = I.AI.getActivePackage() ~= nil and I.AI.getActivePackage().type == 'Combat' })
        end,
    },
    engineHandlers = {
        onUpdate = function()
            if hold then I.AI.removePackages() end
        end,
    },
}
