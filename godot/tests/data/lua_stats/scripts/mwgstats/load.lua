-- test_lua_stats: nowe atrybuty, umiejętności i pogoda z openmw.content (OpenMW 0.52).
local content = require('openmw.content')
return { engineHandlers = { onContentFilesLoaded = function()
    local A, S = content.attributes.records, content.skills.records
    A.MwgFortune = { name = 'Fortune', description = 'Fortune helps.', icon = 'icons/k/attribute_luck.dds' }
    for i = 1, 4 do
        S['MwgLore' .. i] = { name = 'Lore ' .. i, description = 'Lore text', icon = 'icons/k/magic_enchant.dds',
            attribute = 'mwgfortune', specialization = 'magic', skillGain = { 1, 2, 3, 4 } }
    end
    for _, r in pairs(content.races.records) do
        r.attributes.mwgfortune.male = 35
        r.attributes.mwgfortune.female = 35
        r.skills.mwglore1 = 15
    end
    content.spells.records.mwg_lore_spell = { name = 'Lore Boost', type = content.spells.TYPE.Spell, cost = 1, effects = {
        { id = 'fortifyskill', affectedSkill = 'mwglore2', range = 0, magnitudeMin = 9, magnitudeMax = 9, duration = 300 } } }
    content.weathers.records.MwgHaze = { template = content.weathers.records.foggy }
end } }
