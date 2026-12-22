-- Etap 11B, blok D: sonda PLAYER – listy openmw.nearby (porównanie z OpenMW 0.51).
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local function js(x)
  if type(x) == 'number' or type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local function ids(l)
  local s = {}
  for _, o in ipairs(l) do s[#s + 1] = o.recordId end
  table.sort(s)
  return table.concat(s, ';')
end
local t, done = 0, false
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if not done and t > 1.5 then
        done = true
        out('p_nearby', { items = ids(nearby.items), doors = ids(nearby.doors), containers = ids(nearby.containers),
          activators = ids(nearby.activators), actors = ids(nearby.actors), players = #nearby.players,
          selfObj = tostring(self.object == self), selfType = tostring(self.object.type), str = tostring(nearby.items):gsub('0x%x+', 'ADDR') })
      end
    end,
  },
}
