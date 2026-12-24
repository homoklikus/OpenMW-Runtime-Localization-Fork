-- OpenMWGodot, test regresji API Lua: skrypt CUSTOM (addScript z initData).
local core = require('openmw.core')
local self = require('openmw.self')
local AI = require('openmw.interfaces').AI     -- wbudowane skrypty lokalne ładują się przed CUSTOM
return {
    engineHandlers = {
        onInit = function(data) core.sendGlobalEvent('mwgtest_custom', { value = (data and data.value or 'none') .. '@' .. self.recordId .. (AI and '' or '!AI') }) end,
    },
}
