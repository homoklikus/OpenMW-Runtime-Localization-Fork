-- Etap 11B (test_lua_combat): handlery I.Combat i I.AnimationController aktora – wypisują otrzymane dane.
local I = require('openmw.interfaces')
I.Combat.addOnHitHandler(function(d)
    print(string.format('MWGHIT %s %s %s %s %s %.2f %s', tostring(d.successful), tostring(d.sourceType),
        tostring(d.attacker and d.attacker.recordId), tostring(d.weapon ~= nil), tostring(d.ammo), d.strength or -1,
        tostring(d.type)))
end)
I.AnimationController.addPlayBlendedAnimationHandler(function(g, o)
    if g == 'mwgskip' then o.skip = true end
    print('MWGPLAY ' .. g .. ' ' .. tostring(o.priority) .. ' ' .. tostring(o.startKey))
end)
I.AnimationController.addTextKeyHandler('', function(g, k) print('MWGKEY ' .. g .. ' ' .. k) end)
return {}
