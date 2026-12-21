-- OpenMWGodot, test regresji API Lua: skrypt lokalny NPC.
local core = require('openmw.core')
local self = require('openmw.self')
local actives = 0
local pongs = 0
return {
    engineHandlers = {
        onActive = function() actives = actives + 1 end,
        onInactive = function() core.sendGlobalEvent('mwgtest_inactive', { id = self.id }) end,
        onTeleported = function() core.sendGlobalEvent('mwgtest_teleported', { id = self.id }) end,
        onSave = function() return { actives = actives, pongs = pongs } end,
        onLoad = function(d) actives = d.actives; pongs = d.pongs end,
    },
    eventHandlers = {
        -- LuaManager::actorDied
        Died = function() core.sendGlobalEvent('mwgtest_died', { id = self.id }) end,
        mwgtest_pong = function(d)
            pongs = pongs + 1
            core.sendGlobalEvent('mwgtest_back', { n = d.n + 1, id = self.id })
        end,
    },
}
