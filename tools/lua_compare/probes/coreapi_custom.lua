-- Etap 11B: sonda CUSTOM przypadku coreapi – dane początkowe, zdarzenia i usunięcie skryptu (onActive nie zależy od silnika).
return { engineHandlers = { onInit = function(d) print('RLF_LUA c_custom_init {"a":' .. tostring(d and d.a) .. '}') end } }
