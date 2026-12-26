-- OpenMW 0.52: nowe atrybuty i umiejętności z openmw.content (LOAD) – rekordy, kolejność, rasa, klasa, czar.
local content = require('openmw.content')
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

-- onContentFilesLoaded: po esmfallbacks.lua, które wypełnia magazyn 8 atrybutów
return { engineHandlers = { onContentFilesLoaded = function()
local A, S = content.attributes.records, content.skills.records
out('l_n0', { a = #A, s = #S, miss = tostring(A['MwgFortune']), ty = tostring(S['block']) })
A['MwgFortune'] = { name = 'Fortune', description = 'New attribute', icon = 'icons/k/attribute_luck.dds', werewolfValue = 33 }
S['MwgLore'] = { name = 'Lore', description = 'New skill', icon = 'icons/k/magic_enchant.dds', attribute = 'mwgfortune', specialization = 'magic', werewolfValue = 11,
  skillGain = { 0.5, 1, 2, 0 }, school = { name = 'Lore School', autoCalcMax = 2, castSound = 'mwg_tone', hitSound = 'mwg_tone', areaSound = 'mwg_tone', boltSound = 'mwg_tone', failureSound = 'mwg_tone' } }
S['mwgdig'] = { name = 'Digging', attribute = 'strength', specialization = 'combat', skillGain = { 1 } }
S['MwgCopy'] = { template = S['MwgLore'], name = 'Copy' }
A['mwgtmp'] = { name = 'Tmp' }
A['mwgtmp'] = nil
S['MwgLore'].name = 'Old Lore'
local function ids(R) local l = {} for _, r in ipairs(R) do l[#l + 1] = r.id end return table.concat(l, ',') end
out('l_ids', { a = ids(A), s = ids(S), na = #A, ns = #S, tmp = tostring(A['mwgtmp']), sa = tostring(A['MwgFortune']), ss = tostring(S['mwglore']) })
local l = S['mwglore']
out('l_skill', { id = l.id, n = l.name, d = l.description, i = l.icon, a = l.attribute, sp = l.specialization, w = l.werewolfValue, g1 = l.skillGain[1], g3 = l.skillGain[3], sc = l.school.name, sm = l.school.autoCalcMax, cs = l.school.castSound })
for _, r in pairs(content.races.records) do
  r.attributes['mwgfortune'].male = 35
  r.attributes['mwgfortune'].female = 45
  r.skills['mwglore'] = 15
end
for _, c in pairs(content.classes.records) do
  out('l_class', { id = c.id, a1 = tostring(c.attributes[1]), m1 = tostring(c.majorSkills[1]), n1 = tostring(c.minorSkills[1]) })
  c.majorSkills[1] = 'mwglore'
  c.minorSkills[1] = 'MwgDig'
  c.attributes[2] = 'MwgFortune'
end
content.spells.records['mwg_fort'] = { name = 'Fortify New', type = content.spells.TYPE.Ability, cost = 1, effects = {
  { id = 'fortifyattribute', affectedAttribute = 'mwgfortune', range = 0, magnitudeMin = 7, magnitudeMax = 7, duration = 1 },
  { id = 'fortifyskill', affectedSkill = 'mwglore', range = 0, magnitudeMin = 9, magnitudeMax = 9, duration = 1 } } }
content.spells.records['mwg_ab'] = { name = 'Ab', type = content.spells.TYPE.Ability, cost = 1, effects = {
  { id = 'fortifyattribute', affectedAttribute = 'agility', range = 0, magnitudeMin = 12, magnitudeMax = 12, duration = 1 },
  { id = 'fortifyhealth', range = 0, magnitudeMin = 15, magnitudeMax = 15, duration = 1 },
  { id = 'fortifymagicka', range = 0, magnitudeMin = 16, magnitudeMax = 16, duration = 1 } } }
content.spells.records['mwg_drain'] = { name = 'Drain New', type = content.spells.TYPE.Curse, cost = 1, effects = {
  { id = 'fortifyskill', affectedSkill = 'axe', range = 0, magnitudeMin = 6, magnitudeMax = 6, duration = 1 },
  { id = 'drainskill', affectedSkill = 'mwgdig', range = 0, magnitudeMin = 4, magnitudeMax = 4, duration = 1 } } }
end } }
