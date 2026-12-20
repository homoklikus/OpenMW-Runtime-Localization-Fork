local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local t = 0
local done = false
local function enc(v)
  if type(v) == 'table' then
    local parts = {}
    local isArr = #v > 0
    for k, x in pairs(v) do
      if isArr then parts[#parts+1] = enc(x) else parts[#parts+1] = string.format('%q:%s', tostring(k), enc(x)) end
    end
    if isArr then return '[' .. table.concat(parts, ',') .. ']' end
    return '{' .. table.concat(parts, ',') .. '}'
  elseif type(v) == 'string' then return string.format('%q', v)
  elseif v == nil then return 'null'
  else return tostring(v) end
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if done or t < 4 then return end
  done = true
  for _, a in ipairs(world.activeActors) do
    if types.NPC.objectIsInstance(a) and a.recordId:find('^synth_mt') then
      local eq = {}
      for slot, it in pairs(types.Actor.getEquipment(a)) do eq[tostring(slot)] = it.recordId end
      local inv = {}
      for _, it in ipairs(types.Actor.inventory(a):getAll()) do inv[it.recordId] = (inv[it.recordId] or 0) + it.count end
      print('RLF_LUA actor ' .. enc({recordId = a.recordId, equipment = eq, inventory = inv}))
    end
  end
  print('RLF_LUA DONE')
  core.quit()
end } }
