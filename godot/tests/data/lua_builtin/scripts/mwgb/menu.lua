-- Etap 11B: skrypt testowy MENU (onStateChanged, openmw.menu, storage, input, markup, vfs, zdarzenia menu).
local menu = require('openmw.menu')
local storage = require('openmw.storage')
local markup = require('openmw.markup')
local vfs = require('openmw.vfs')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local states = 0
return {
    engineHandlers = {
        onStateChanged = function()
            states = states + 1
            print('MWGB menustate ' .. menu.getState() .. ' ' .. states)
        end,
        onKeyPress = function(key) print('MWGB menukey ' .. key.code) end,
        onFrame = function(dt) end,
    },
    eventHandlers = {
        mwgb_menu = function(d)
            local y = markup.decodeYaml('a: 1\nb: [x, y]')
            print('MWGB menu ' .. tostring(d and d.x) .. ' ' .. y.a .. ' ' .. y.b[2] .. ' '
                .. tostring(vfs.fileExists('scripts/omw/ui.lua')) .. ' '
                .. tostring(storage.playerSection('SettingsPlayerMWGB'):get('Flag')) .. ' '
                .. tostring(I.Settings ~= nil))
        end,
    },
}
