-- Etap 11B: sonda LOAD – openmw.content: magazyny (długość, indeks, nazwa, pairs), tworzenie z tabeli i szablonu,
-- zmiana pól, kopiowanie, usuwanie, GMST, zmienne globalne, fallbacki, komunikaty błędów. Wynik zmian w grze czyta
-- sonda globalna (content_global.lua).
local content = require('openmw.content')
local util = require('openmw.util')
local function js(x)
  if type(x) == 'number' then return x ~= x and '"nan"' or string.format('%.2f', x):gsub('^%-0%.00$', '0.00') end
  if type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local function try(f, ...) local r = { pcall(f, ...) }; if r[1] then return 'ok:' .. tostring(r[2]) end; local m = tostring(r[2]); if m:find('stack index') or m:find('bad argument') or m:find('attempt to') or m:find('no matching function call') then return 'err:type' end; return 'err:' .. (m:gsub('\n.*', ''):gsub('^%[string.-%]:%d+: ', ''):gsub('0x%x+', 'ADDR')) end
local function get(o, f) local ok, v = pcall(function() return o[f] end); if not ok then return '<err>' end; return v == nil and 'nil' or v end
local FIELDS = {
  activators = { 'id', 'name', 'model', 'mwscript' },
  books = { 'id', 'name', 'model', 'mwscript', 'icon', 'text', 'enchant', 'isScroll', 'value', 'skill', 'weight', 'enchantCapacity' },
  doors = { 'id', 'name', 'model', 'mwscript', 'openSound', 'closeSound' },
  enchantments = { 'id', 'type', 'isAutocalc', 'autocalcFlag', 'cost', 'charge' },
  ingredients = { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value' },
  lights = { 'id', 'name', 'model', 'mwscript', 'icon', 'sound', 'weight', 'value', 'duration', 'radius', 'isCarriable', 'isDynamic', 'isFire', 'isFlicker', 'isFlickerSlow', 'isNegative', 'isOffByDefault', 'isPulse', 'isPulseSlow' },
  magicEffects = { 'id', 'icon', 'name', 'description', 'school', 'baseCost', 'harmful', 'continuousVfx', 'hasDuration', 'hasMagnitude', 'isAppliedOnce', 'casterLinked', 'nonRecastable', 'particle', 'castStatic', 'hitStatic', 'areaStatic', 'bolt',
    'castSound', 'hitSound', 'areaSound', 'boltSound', 'hasAttribute', 'hasSkill', 'onSelf', 'onTouch', 'onTarget', 'unreflectable', 'allowsSpellmaking', 'allowsEnchanting', 'negativeLight', 'speed' },
  miscs = { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'isKey' },
  potions = { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'isAutocalc' },
  probes = { 'id', 'name', 'model', 'mwscript', 'icon', 'weight', 'value', 'maxCondition', 'quality' },
  spells = { 'id', 'name', 'type', 'cost', 'isAutocalc', 'autocalcFlag', 'starterSpellFlag', 'alwaysSucceedFlag' },
  statics = { 'id', 'model' },
  sounds = { 'id', 'fileName', 'volume', 'minRange', 'maxRange' },
}
local function dump(store, id)
  local r = content[store].records[id]
  if r == nil then return 'nil' end
  local t = { str = tostring(r) }
  for _, f in ipairs(FIELDS[store]) do t[f] = get(r, f) end
  local ok, e = pcall(function() return r.effects end)
  if ok and e then
    t.effects = {}
    for i, x in ipairs(e) do t.effects[i] = { get(x, 'id'), get(x, 'affectedAttribute'), get(x, 'affectedSkill'), get(x, 'range'), get(x, 'area'), get(x, 'magnitudeMin'), get(x, 'magnitudeMax'), get(x, 'duration'), get(x, 'index') } end
  end
  return t
end
out('l_const', { rs = content.RANGE.Self, rt = content.RANGE.Touch, rg = content.RANGE.Target, et = content.enchantments.TYPE.CastOnUse, e2 = content.enchantments.TYPE.ConstantEffect, st = content.spells.TYPE.Power, s2 = content.spells.TYPE.Spell, bad = try(function() return content.RANGE.Nope end) })
for k in pairs(FIELDS) do
  local R = content[k].records
  local n, first, p1 = #R, R[1], nil
  for i, r in pairs(R) do p1 = { tostring(i), get(r, 'id') }; break end
  out('l_store_' .. k, { n = n, first = first and get(first, 'id'), miss = tostring(R['mwg nope']), zero = tostring(R[0]), big = tostring(R[99999]), p = p1, dump = first and dump(k, get(first, 'id')) or 'nil', ro = try(function() content[k].records = 1 end), str = (tostring(R):gsub('0x%x+', 'A')) })
end
-- tworzenie z tabeli
local A = content
local NEW = {
  activators = { mwscript = 'mwg_cmp_target', model = 'meshes/mwg/cmp_door.nif', name = 'Load Act' },
  books = { name = 'Load Book', model = 'meshes/m/x.nif', icon = 'icons/m/x.dds', text = 'Hello', isScroll = true, value = 12, weight = 1.5, enchantCapacity = 3.5, skill = 'alchemy', mwscript = 'mwg_cmp_target' },
  doors = { name = 'Load Door', model = 'meshes/mwg/cmp_door.nif', openSound = 'mwg_tone', closeSound = 'mwg_tone', mwscript = 'mwg_cmp_target' },
  enchantments = { type = content.enchantments.TYPE.CastOnUse, charge = 10, cost = 2, isAutocalc = true, effects = { { id = 'FortifySkill', affectedSkill = 'enchant', duration = 5, magnitudeMin = 50, magnitudeMax = 100 } } },
  ingredients = { name = 'Load Ing', model = 'meshes/m/x.nif', icon = 'icons/m/x.dds', weight = 0.5, value = 7, effects = { { id = 'vampirism' }, { id = 'fortifyattribute', affectedAttribute = 'luck' } } },
  lights = { name = 'Load Light', model = 'meshes/l/x.nif', icon = 'icons/m/x.dds', weight = 2, value = 3, duration = -1, radius = 128, color = util.color.rgb(1, 0.5, 0), isCarriable = true, isFire = true, isFlickerSlow = true, sound = 'mwg_tone' },
  magicEffects = { name = 'Load Effect', description = 'Desc', school = 'alteration', baseCost = 2.5, harmful = true, onSelf = true, onTarget = true, hasDuration = false, hasMagnitude = false, icon = 's/tx_s_x.dds', color = util.color.rgb(0, 1, 0), speed = 2, hitSound = 'mwg_tone', particle = 'vfx_x.dds' },
  miscs = { name = 'Load Misc', model = 'meshes/m/x.nif', icon = 'icons/m/x.dds', weight = 5, value = 9, isKey = true },
  potions = { name = 'Load Potion', model = 'meshes/m/x.nif', icon = 'icons/m/x.dds', weight = 1, value = 20, isAutocalc = true, effects = { { id = 'FireDamage', duration = 10, range = content.RANGE.Self, magnitudeMin = 100 } } },
  probes = { name = 'Load Probe', model = 'meshes/m/x.nif', icon = 'icons/m/x.dds', weight = 1, value = 20, maxCondition = 30, quality = 5 },
  spells = { name = 'Load Spell', type = content.spells.TYPE.Spell, cost = 11, starterSpellFlag = true, isAutocalc = true, alwaysSucceedFlag = true, effects = { { id = 'FortifyAttribute', affectedAttribute = 'intelligence', duration = 5, magnitudeMin = 5, magnitudeMax = 10, area = 4, range = content.RANGE.Target } } },
  statics = { model = 'meshes/mwg/cmp_floor.nif' },
  sounds = { fileName = 'sound/fx/mwg_tone.wav', volume = 0.5, minRange = 3, maxRange = 30 },
}
for k, t in pairs(NEW) do
  local R = content[k].records
  local n0 = #R
  local r1 = try(function() R['Mwg_New_' .. k] = t end)
  out('l_new_' .. k, { r = r1, d = #R - n0, rec = dump(k, 'mwg_new_' .. k), last = get(R[#R] or {}, 'id') })
  -- szablon: kopia z nadpisaniem jednego pola
  local f = (k == 'statics' and 'model') or (k == 'sounds' and 'volume') or (k == 'enchantments' and 'cost') or 'name'
  local v = (f == 'model' and 'meshes/x/y.nif') or (f == 'volume' and 0.25) or (f == 'cost' and 33) or 'Templated'
  local r2 = try(function() R['mwg_tpl_' .. k] = { template = R['mwg_new_' .. k], [f] = v } end)
  out('l_tpl_' .. k, { r = r2, rec = dump(k, 'mwg_tpl_' .. k) })
  -- kopia rekordu, zmiana pola kopii, oryginał bez zmian
  local r3 = try(function() R['mwg_cpy_' .. k] = R['mwg_new_' .. k] end)
  local r4 = try(function() R['mwg_cpy_' .. k][f] = v end)
  out('l_cpy_' .. k, { r = r3, s = r4, c = get(R['mwg_cpy_' .. k] or {}, f), o = get(R['mwg_new_' .. k] or {}, f), badf = try(function() R['mwg_cpy_' .. k].nope = 1 end), idset = try(function() R['mwg_cpy_' .. k].id = 'x' end), badv = try(function() R['mwg_cpy_' .. k][f] = {} end) })
  local r5 = try(function() R['mwg_cpy_' .. k] = nil end)
  out('l_del_' .. k, { r = r5, x = tostring(R['mwg_cpy_' .. k]), d = #R - n0, none = try(function() R['mwg none'] = nil end), empty = try(function() R[''] = t end), form = try(function() R['FormId:0x1'] = t end), num = try(function() R['mwg num'] = 5 end) })
end
-- zmiana istniejących rekordów z pliku
out('l_mod', { m = try(function() A.miscs.records['misc_synth_spoon'].weight = 7.25 end), n = try(function() A.miscs.records['misc_synth_spoon'].name = 'Loaded Spoon' end), s = try(function() A.spells.records['synth_heal'].cost = 77.5 end) })
out('l_mod2', { e = try(function() A.spells.records['synth_heal'].effects = { { id = 'firedamage', magnitudeMin = 1, magnitudeMax = 2, duration = 3, area = 4, range = 1 } } end), l = try(function() A.lights.records['mwg_new_lights'].radius = 256 end), mg = try(function() A.magicEffects.records['waterbreathing'].baseCost = 9 end) })
out('l_mod3', { badeff = try(function() A.spells.records['synth_heal'].effects = { { id = 'nope' } } end), rng = try(function() A.spells.records['synth_heal'].effects = { { id = 'firedamage', range = 7 } } end) })
out('l_mod4', { bk = try(function() A.books.records['synth_book'].skill = 'nope' end), sk = tostring(A.books.records['synth_book'].skill), badtype = try(function() A.spells.records['mwg bad'] = { type = 9 } end), badench = try(function() A.enchantments.records['mwg bad'] = { type = 9 } end) })
do
  local E = A.spells.records['mwg_new_spells'].effects
  E[2] = { id = 'mwg_new_magiceffects', magnitudeMin = 2.5, range = 1 }
  E[1].duration = 9
  out('l_efl', { n = #E, a = E[2].id, b = E[2].magnitudeMin, c = E[2].magnitudeMax, d = E[1].duration, ix = E[2].index, none = tostring(E[3]), oob = try(function() E[5] = { id = 'firedamage' } end), ro = try(function() E[1].index = 4 end), un = try(function() E[1].nope = 4 end), cp = try(function() E[3] = E[1] end), n3 = #E, del = try(function() E[1] = nil end), n4 = #E, first = E[1].id, ix1 = E[1].index })
  local I = A.ingredients.records['mwg_new_ingredients'].effects
  I[3] = { id = 'firedamage' }; I[1].affectedSkill = 'alchemy'; I[2] = nil
  out('l_ing', { n = #I, a = I[1].id, b = I[1].affectedSkill, c = tostring(I[2].id), d = I[3].id, e = tostring(I[5]), oob = try(function() I[5] = { id = 'firedamage' } end) })
end
-- GMST i zmienne globalne
local G, V = content.gameSettings.records, content.globals.records
local keys = 0; for k, v in pairs(G) do keys = keys + 1 end
out('l_gmst', { n = #G == keys, f = G.fJumpAcrobaticsBase, i = G.iMaxActivateDist, miss = tostring(G.mwgNope), one = G[1] ~= nil, zero = tostring(G[0]) })
out('l_gmst_set', { a = try(function() G.fJumpAcrobaticsBase = 1024 end), av = G.fJumpAcrobaticsBase, b = try(function() G.sMwgNew = 'text' end), bv = G.sMwgNew, c = try(function() G.fMwgNew = 3 end), cv = G.fMwgNew, d = try(function() G.iMwgNew = 2.5 end), dv = G.iMwgNew, e = try(function() G.iMwgNew = nil end), ev = tostring(G.iMwgNew),
  bad = try(function() G.fX = {} end), em = try(function() G[''] = 1 end) })
local vn = 0; for k, v in pairs(V) do vn = vn + 1 end
out('l_glob', { n = #V == vn, h = V.gamehour, H = V.GameHour, miss = tostring(V.nope), one = V[1] })
out('l_glob_set', { a = try(function() V.MwgLoadVar = 42 end), av = V.mwgloadvar, b = try(function() V.MwgLoadFloat = 1.5 end), bv = V.mwgloadfloat, c = try(function() V.timescale = 60 end), cv = V.timescale, d = try(function() V.MwgTmp = 1; V.MwgTmp = nil end), dv = tostring(V.mwgtmp), bad = try(function() V.x = 'y' end) })
local F = content.gameSettings.getFallbacks()
out('l_fall', { t = type(F), a = tostring(F['Weather_Clear_Clouds_Maximum_Percent']), b = tostring(F['Water_SurfaceFrameCount']), c = tostring(F['nope']), n = next(F) ~= nil })
return {}
