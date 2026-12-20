-- OpenMWGodot, test regresji API Lua: skrypt CUSTOM (addScript z initData).
local core = require('openmw.core')
local self = require('openmw.self')
return {
    engineHandlers = {
        onInit = function(data) core.sendGlobalEvent('mwgtest_custom', { value = (data and data.value or 'none') .. '@' .. self.recordId }) end,
    },
}
