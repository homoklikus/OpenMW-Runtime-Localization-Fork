-- Audyt 2026-12: sonda GLOBAL – wszystkie komórki świata i ich obiekty (skrót na typ), porównanie na danych gry.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local function hash(h, s) for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end return h end
local function q(v) if v == nil then return 'null' end if type(v) == 'string' then return string.format('%q', v) end return tostring(v) end
local function get(o, f) local ok, v = pcall(function() return o[f] end) if ok then return v end return '<error>' end
local t, list, i = 0, nil, 0
-- komórki wypisywane obiekt po obiekcie (szukanie przyczyny różnicy skrótu)
local RAW = { ["Esm3ExteriorCell:-13:8"] = 1, ["Esm3ExteriorCell:-26:23"] = 1, ["Esm3ExteriorCell:-2:5"] = 1, ["Esm3ExteriorCell:4:-11"] = 1, ["asha-ahhe egg mine"] = 1, ["assemanu, shrine"] = 1, ["dralas ancestral tomb"] = 1, ["favel ancestral tomb"] = 1, ["ravel ancestral tomb"] = 1, ["raven rock, factor's estate"] = 1, ["raven rock, sabinus oranius' house"] = 1, ["skaal village, the greathall"] = 1, ["telvayn ancestral tomb"] = 1, ["vivec, jobasha's rare books"] = 1, ["vivec, library of vivec"] = 1, ["tel vos, central tower"] = 1, ["sarys ancestral tomb"] = 1, ["nchardumz, lower level"] = 1, ["sud"] = 1, ["habinbaes"] = 1 }
local function cell(c)
  local out = {}
  for _, f in ipairs({ 'name', 'id', 'region', 'isExterior', 'hasWater', 'hasSky' }) do out[#out + 1] = q(f) .. ':' .. q(get(c, f)) end
  local w = get(c, 'waterLevel')
  out[#out + 1] = '"waterLevel":' .. (type(w) == 'number' and string.format('%.2f', w) or 'null')
  if get(c, 'isExterior') then out[#out + 1] = string.format('"grid":"%d,%d"', c.gridX, c.gridY) end
  local by = {}
  for _, o in ipairs(c:getAll()) do
    if not types.Player.objectIsInstance(o) then
      local tn = tostring(o.type)
      local p, a = o.position, { o.rotation:getAnglesZYX() }
      local fw = o.rotation:apply(require('openmw.util').vector3(0, 1, 0))
      local e = string.format('%s|%d,%d,%d|%.1f,%.1f,%.1f|%.2f|%d|%s', o.recordId, math.floor(p.x + 0.5), math.floor(p.y + 0.5),
        math.floor(p.z + 0.5), fw.x + 1e-6, fw.y + 1e-6, fw.z + 1e-6, o.scale, o.count, tostring(o.enabled))
      if types.Lockable.objectIsInstance(o) then
        local k = types.Lockable.getKeyRecord(o)
        local tr = types.Lockable.getTrapSpell(o)
        e = e .. string.format('|%d,%s,%s,%s', types.Lockable.getLockLevel(o), tostring(types.Lockable.isLocked(o)), k and k.id or '-', tr and tr.id or '-')
      end
      if types.Door.objectIsInstance(o) and types.Door.isTeleport(o) then
        local d = types.Door.destPosition(o)
        local dc = types.Door.destCell(o)
        e = e .. string.format('|%d,%d,%d,%s', math.floor(d.x + 0.5), math.floor(d.y + 0.5), math.floor(d.z + 0.5), dc and dc.id or '-')
      end
      local ow = o.owner
      e = e .. '|' .. tostring(ow.recordId) .. ',' .. tostring(ow.factionId) .. ',' .. tostring(ow.factionRank)
      by[tn] = by[tn] or {}
      by[tn][#by[tn] + 1] = e
    end
  end
  local keys = {}
  for k in pairs(by) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    table.sort(by[k])
    if RAW[tostring(c.id)] then
      for j, e in ipairs(by[k]) do print(string.format('RLF_LUA raw_%s_%s_%d {"e":%q}', tostring(c.id):gsub('[^%w%-]', '_'), k, j, e)) end
    end
    local h = 5381
    for _, e in ipairs(by[k]) do h = hash(h, e) end
    out[#out + 1] = string.format('%q:"%d:%08x"', 'T_' .. k, #by[k], h)
  end
  print('RLF_LUA c_' .. tostring(c.id):gsub('[^%w%-]', '_') .. ' {' .. table.concat(out, ',') .. '}')
end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 1 then return end
  if not list then
    list = {}
    for _, c in ipairs(world.cells) do list[#list + 1] = c end
    print('RLF_LUA cells_n {"n":' .. #list .. '}')
  end
  for _ = 1, 25 do
    i = i + 1
    if not list[i] then
      print('RLF_LUA DONE')
      core.quit()
      return
    end
    cell(list[i])
  end
end } }
