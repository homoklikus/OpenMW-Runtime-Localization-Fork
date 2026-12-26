-- Etap 11B: skrypt testowy gracza dla wbudowanych skryptów OpenMW (I.UI, I.SkillProgression, I.Settings,
-- openmw.ui, input, ambient, storage, statystyki self).
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local async = require('openmw.async')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local storage = require('openmw.storage')
local input = require('openmw.input')
local util = require('openmw.util')

local function log(...)
    local t = {}
    for i = 1, select('#', ...) do t[i] = tostring((select(i, ...))) end
    print('MWGB ' .. table.concat(t, ' '))
end

I.SkillProgression.addSkillUsedHandler(function(skillid, params)
    log('used', skillid, params.skillGain)
end)
I.SkillProgression.addSkillLevelUpHandler(function(skillid, source, options)
    log('levelup', skillid, source, options.skillIncreaseValue, options.levelUpProgress)
end)

I.Settings.registerGroup({
    key = 'SettingsPlayerMWGB', page = 'MWGBPage', l10n = 'Interface', name = 'OK', permanentStorage = true,
    settings = { { key = 'Flag', renderer = 'checkbox', name = 'OK', default = true } },
})

input.registerTrigger({ key = 'mwgbTrigger', l10n = 'Interface', name = 'OK', description = 'OK' })
input.registerTriggerHandler('mwgbTrigger', async:callback(function() log('trigger') end))

local element = nil
local clicks = 0
local windowShown = 0

local function makeUi()
    element = ui.create({
        layer = 'Windows',
        type = ui.TYPE.Container,
        template = I.MWUI.templates.boxSolid,
        props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5) },
        content = ui.content({
            {
                type = ui.TYPE.Flex,
                content = ui.content({
                    { name = 'title', template = I.MWUI.templates.textHeader, props = { text = 'MWGB title' } },
                    {
                        name = 'btn', type = ui.TYPE.Text,
                        props = { text = 'Click me', textSize = 16, textColor = util.color.rgb(1, 1, 1) },
                        events = { mouseClick = async:callback(function()
                            clicks = clicks + 1
                            log('click', clicks)
                        end) },
                    },
                }),
            },
        }),
    })
end

return {
    engineHandlers = {
        onKeyPress = function(key) log('key', key.code, key.symbol, key.withShift) end,
        onKeyRelease = function(key) log('keyup', key.code) end,
        onMouseButtonPress = function(b) log('mouse', b) end,
    },
    eventHandlers = {
        mwgb_ui = function() makeUi() end,
        mwgb_ui_update = function()
            element.layout.content[1].content.title.props.text = 'MWGB updated'
            element:update()
        end,
        mwgb_wheel = function() -- 0.52: mouseWheel przekazywane do rodzica
            ui.create({ layer = 'Windows', name = 'mwg_w', props = { size = util.vector2(50, 50) },
                events = { mouseWheel = async:callback(function(e) log('wheel', e.delta.y .. '/' .. e.position.x) end) },
                content = ui.content({ { name = 'k', props = { size = util.vector2(20, 20) } } }) })
        end,
        mwgb_ui_destroy = function() element:destroy() end,
        mwgb_stats = function()
            local str = types.Actor.stats.attributes.strength(self)
            local before = str.base
            str.base = before + 7
            local lvl = types.Actor.stats.level(self)
            lvl.progress = 3
            local skill = types.NPC.stats.skills.longblade(self)
            skill.base = 42
            skill.progress = 0.25
            log('stats', before, str.base, lvl.progress, skill.base, skill.progress, str.modified)
        end,
        mwgb_storage = function()
            local s = storage.playerSection('MWGBPlayer')
            s:set('answer', 42)
            log('storage', s:get('answer'), storage.playerSection('SettingsPlayerMWGB'):get('Flag'))
        end,
        mwgb_l10n = function()
            local L = core.l10n('Interface')
            log('l10n', L('DurationMonth', { months = 1 }) .. '|' .. L('DurationMonth', { months = 2 }))
        end,
        mwgb_modes = function(d)
            if d.add then I.UI.addMode(d.add) end
            if d.remove then I.UI.removeMode(d.remove) end
            log('modes', I.UI.getMode(), #I.UI.modes)
        end,
        mwgb_replace_levelup = function()
            I.UI.registerWindow('LevelUpDialog', function()
                windowShown = windowShown + 1
                log('levelupwindow show', windowShown)
            end, function() log('levelupwindow hide') end)
        end,
        UiModeChanged = function(d) log('uimode', d.oldMode, d.newMode) end,
        mwgb_activate_trigger = function() input.activateTrigger('mwgbTrigger') end,
        mwgb_input_keys = function()
            log('keys', input.KEY.A, input.getKeyName(input.KEY.A), input.getKeyName(input.KEY.F1),
                input.ACTION.Jump, input.CONTROLLER_BUTTON.A)
        end,
    },
}
