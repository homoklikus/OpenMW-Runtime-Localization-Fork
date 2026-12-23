-- Audyt 2026-12: sonda GLOBAL – statystyki, czary, ekwipunek i AI każdego NPC i stworzenia we wszystkich komórkach.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local A = types.Actor
local AT = { 'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck' }
local t, list, i = 0, nil, 0
local seen = {}
local function n(v) return v == nil and 'null' or string.format('%.2f', v) end
local function actor(o)
  local out = {}
  local isNpc = types.NPC.objectIsInstance(o)
  local a = {}
  for _, k in ipairs(AT) do a[#a + 1] = n(A.stats.attributes[k](o).base) end
  out[#out + 1] = '"attr":"' .. table.concat(a, ',') .. '"'
  a = {}
  for _, k in ipairs({ 'health', 'magicka', 'fatigue' }) do local d = A.stats.dynamic[k](o) a[#a + 1] = n(d.base) .. '/' .. n(d.current) end
  out[#out + 1] = '"dyn":"' .. table.concat(a, ',') .. '"'
  a = {}
  for _, k in ipairs({ 'fight', 'flee', 'alarm', 'hello' }) do a[#a + 1] = n(A.stats.ai[k](o).base) end
  out[#out + 1] = '"ai":"' .. table.concat(a, ',') .. '"'
  out[#out + 1] = '"level":' .. n(A.stats.level(o).current)
  if isNpc then
    a = {}
    for _, r in ipairs(core.stats.Skill.records) do a[#a + 1] = n(types.NPC.stats.skills[r.id](o).base) end
    out[#out + 1] = '"skills":"' .. table.concat(a, ',') .. '"'
    local f = {}
    for _, id in ipairs(types.NPC.getFactions(o)) do f[#f + 1] = id .. '=' .. tostring(types.NPC.getFactionRank(o, id)) end
    table.sort(f)
    out[#out + 1] = string.format('"factions":%q', table.concat(f, ','))
    out[#out + 1] = '"disp":' .. n(types.NPC.getBaseDisposition(o, world.players[1])) .. ',"disp2":' .. n(types.NPC.getDisposition(o, world.players[1]))
    out[#out + 1] = '"rep":' .. n(types.NPC.stats.reputation(o).current)
  end
  local s = {}
  for _, sp in ipairs(A.spells(o)) do s[#s + 1] = sp.id end
  table.sort(s)
  out[#out + 1] = string.format('"spells":%q', table.concat(s, ','))
  out[#out + 1] = '"cap":' .. n(A.getCapacity(o)) .. ',"dead":' .. tostring(A.isDead(o))
  local items = {}
  for _, it in ipairs(A.inventory(o):getAll()) do items[#items + 1] = it.recordId .. 'x' .. it.count end
  table.sort(items)
  out[#out + 1] = string.format('"items":%q', table.concat(items, ','))
  return '{' .. table.concat(out, ',') .. '}'
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 1 then return end
  if not list then
    list = {}
    for _, c in ipairs(world.cells) do list[#list + 1] = c end
  end
  for _ = 1, 15 do
    i = i + 1
    if not list[i] then
      print('RLF_LUA DONE')
      core.quit()
      return
    end
    for _, ty in ipairs({ types.NPC, types.Creature }) do
      for _, o in ipairs(list[i]:getAll(ty)) do
        if not types.Player.objectIsInstance(o) and not seen[o.recordId] then
          seen[o.recordId] = true
          local ok, r = pcall(actor, o)
          print('RLF_LUA a_' .. o.recordId:gsub('[^%w]', '_') .. ' ' .. (ok and r or string.format('{"error":%q}', tostring(r))))
        end
      end
    end
  end
end } }
