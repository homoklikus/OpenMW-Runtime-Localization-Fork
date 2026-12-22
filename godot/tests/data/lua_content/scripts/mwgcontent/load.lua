-- Etap 11B blok C (test_lua_content): skrypt LOAD – zmiany danych przez openmw.content przy starcie gry.
local content = require('openmw.content')
local core = require('openmw.core')
local function try(f) local ok, e = pcall(f); return ok and 'ok' or (string.gsub(tostring(e), '\n.*', '')) end

return {
    engineHandlers = {
        onContentFilesLoaded = function()
            local out = {}
            content.statics.records.mwg_new_static = { model = 'meshes/synth/test_crate.nif' }
            content.miscs.records.mwg_new_misc = { template = content.miscs.records['misc_synth_spoon'], name = 'New Spoon', value = 77 }
            content.gameSettings.records.fMwgTest = 2.5
            content.gameSettings.records.sMwgText = 'hello'
            content.gameSettings.records.iMwgInt = 3
            content.globals.records.mwgglob = 5
            content.spells.records.mwg_spell = { name = 'Mwg Spell', type = content.spells.TYPE.Spell, cost = 5,
                effects = { { id = 'fortifyattribute', affectedAttribute = 'strength', range = content.RANGE.Self,
                    magnitudeMin = 5, magnitudeMax = 10, duration = 30 } } }
            local sp = content.spells.records.mwg_spell
            sp.effects[2] = { id = 'restorehealth', range = content.RANGE.Touch, magnitudeMin = 7, magnitudeMax = 3 }
            sp.effects[1].magnitudeMax = 20
            sp.alwaysSucceedFlag = true
            local lamp = content.lights.records.synth_lamp
            lamp.radius = 1000
            lamp.isFire = true
            content.books.records.synth_book.text = 'Changed text'
            content.potions.records.synth_potion = nil
            content.statics.records.mwg_copy_static = content.statics.records.mwg_new_static
            out[#out + 1] = 'empty=' .. try(function() content.statics.records[''] = { model = 'x.nif' } end)
            out[#out + 1] = 'badfield=' .. try(function() lamp.notAField = 1 end)
            out[#out + 1] = 'badeffect=' .. try(function() sp.effects[3] = { id = 'nosucheffect' } end)
            out[#out + 1] = 'badrange=' .. try(function() sp.effects[3] = { id = 'light', range = 7 } end)
            out[#out + 1] = 'count=' .. tostring(#content.spells.records > 0)
            local n = 0
            for i, r in pairs(content.statics.records) do n = n + 1 end
            out[#out + 1] = 'statics=' .. n
            out[#out + 1] = 'gmst=' .. tostring(content.gameSettings.records.fMwgTest) .. ',' .. tostring(content.gameSettings.records.iMwgInt)
                .. ',' .. tostring(content.gameSettings.records.sMwgText)
            out[#out + 1] = 'spelleff=' .. #sp.effects .. ',' .. sp.effects[2].magnitudeMax .. ',' .. sp.effects[1].affectedAttribute
            out[#out + 1] = 'core=' .. type(core.getGMST)
            print('MWGLOAD ' .. table.concat(out, ' | '):gsub('\n', ' '))
        end,
    },
}
