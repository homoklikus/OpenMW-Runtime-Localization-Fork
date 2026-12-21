-- Etap 11B: skrypt testowy globalny (storage globalny, zdarzenia „Died”).
local storage = require('openmw.storage')
local world = require('openmw.world')
return {
    eventHandlers = {
        mwgb_gstorage = function()
            local s = storage.globalSection('MWGBGlobal')
            s:set('value', 'abc')
            print('MWGB gstorage ' .. tostring(s:get('value')) .. ' ' .. tostring(world.isWorldPaused()))
        end,
    },
}
