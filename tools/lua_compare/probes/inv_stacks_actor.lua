-- Sonda gracza i NPC przypadku inv_stacks: ustawienie ekwipunku i opis inwentarza.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local A = types.Actor
return { eventHandlers = {
  RlfEquip = function(d)
    local e = {}
    for s, v in pairs(d.eq) do e[tonumber(s)] = v end
    A.setEquipment(self, e)
  end,
  RlfDump = function(d)
    local out, idx = {}, {}
    for i, o in ipairs(A.inventory(self):getAll()) do
      out[i] = o.recordId .. ':' .. o.count .. (A.hasEquipped(self, o) and '*' or '')
      idx[o.id] = i
    end
    local eq = {}
    for s = 0, 18 do
      local o = A.getEquipment(self, s)
      -- OpenMW zostawia w drugim slocie wskazanie na usunięty obiekt (liczba 0; InventoryStore::remove kończy po
      -- pierwszym slocie); port zdejmuje oba – obiekt, którego nie ma, nie jest porównywany
      if o and o.count > 0 then eq[#eq + 1] = s .. '=' .. o.recordId .. ':' .. o.count .. '@' .. tostring(idx[o.id]) end
    end
    core.sendGlobalEvent('RlfOut', { tag = d.tag, list = table.concat(out, ' '), eq = table.concat(eq, ' '),
      fa = #A.inventory(self):findAll('synth_shirt_cheap'), co = A.inventory(self):countOf('synth_shirt_cheap') })
  end,
} }
