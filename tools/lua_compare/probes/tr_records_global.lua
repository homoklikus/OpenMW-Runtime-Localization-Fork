-- Etap 11C: Tamriel Data / Tamriel Rebuilt z danymi gracza – rekordy po skryptach LOAD (openmw.content): efekty, czary,
-- zaklęcia, mikstury, składniki i przedmioty o id „t_…” oraz zmienna globalna moda.
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
local function esc(v) return '"' .. tostring(v):gsub('\\', '\\\\'):gsub('"', "'"):gsub('%c', ' ') .. '"' end
local function num(v) return type(v) == 'number' and string.format('%.4g', v) or tostring(v) end
local function effs(list)
  local o = {}
  for i, e in ipairs(list or {}) do
    o[#o + 1] = table.concat({ e.index or i, e.id, num(e.range), num(e.area), num(e.duration), num(e.magnitudeMin), num(e.magnitudeMax), tostring(e.affectedSkill), tostring(e.affectedAttribute) }, '/')
  end
  return table.concat(o, ';')
end
local function out(k, id, s) print('RLF_LUA ' .. k .. '_' .. id:gsub('[^%w]', '_') .. ' {"id":' .. esc(id) .. ',"v":' .. esc(s) .. '}') end
local function each(store, k, f)
  local ids = {}
  for _, r in pairs(store) do if r.id:sub(1, 2):lower() == 't_' then ids[#ids + 1] = r end end
  table.sort(ids, function(a, b) return a.id < b.id end)
  for _, r in ipairs(ids) do out(k, r.id, f(r)) end
  print('RLF_LUA n_' .. k .. ' {"n":' .. #ids .. ',"all":' .. #store .. '}')
end
local steps = {
  function()
    local list = {}
    for _, r in pairs(core.magic.effects.records) do list[#list + 1] = r end
    table.sort(list, function(a, b) return a.id < b.id end)
    for _, r in ipairs(list) do
      local o = {}
      for _, f in ipairs({ 'name', 'icon', 'school', 'baseCost', 'harmful', 'hasDuration', 'hasMagnitude', 'isAppliedOnce', 'casterLinked', 'nonRecastable',
          'onSelf', 'onTouch', 'onTarget', 'allowsSpellmaking', 'allowsEnchanting', 'bolt', 'castStatic', 'hitStatic', 'areaStatic', 'castSound', 'hitSound', 'areaSound', 'boltSound', 'description' }) do
        local ok, v = pcall(function() return r[f] end)
        o[#o + 1] = f .. '=' .. (ok and num(v) or '<err>')
      end
      out('eff', r.id, table.concat(o, '|'))
    end
    print('RLF_LUA n_eff {"n":' .. #list .. '}')
  end,
  function() each(core.magic.spells.records, 'spell', function(r) return table.concat({ r.name, num(r.type), num(r.cost), tostring(r.isAutocalc), effs(r.effects) }, '|') end) end,
  function() each(core.magic.enchantments.records, 'ench', function(r) return table.concat({ num(r.type), num(r.cost), num(r.charge), tostring(r.isAutocalc), effs(r.effects) }, '|') end) end,
  function() each(types.Potion.records, 'potion', function(r) return table.concat({ r.name, num(r.value), num(r.weight), effs(r.effects) }, '|') end) end,
  function() each(types.Ingredient.records, 'ingr', function(r)
    local o = {}
    for _, e in ipairs(r.effects) do o[#o + 1] = tostring(e.id) .. '/' .. tostring(e.affectedSkill) .. '/' .. tostring(e.affectedAttribute) end
    return table.concat({ r.name, num(r.value), table.concat(o, ';') }, '|') end) end,
}
for _, t in ipairs({ 'Armor', 'Book', 'Clothing', 'Weapon' }) do
  steps[#steps + 1] = function() each(types[t].records, t:lower(), function(r) return table.concat({ r.name, num(r.value), tostring(r.enchant), num(r.enchantCapacity), tostring(r.mwscript) }, '|') end) end
end
steps[#steps + 1] = function()
  local g = world.mwscript.getGlobalVariables(world.players[1])
  print('RLF_LUA globvar {"v":' .. num(g['T_Glob_OpenMwLuaUsed']) .. '}')
end
local t, i = 0, 0
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 2 then return end
  i = i + 1
  if not steps[i] then print('RLF_LUA DONE') core.quit() return end
  steps[i]()
end } }
