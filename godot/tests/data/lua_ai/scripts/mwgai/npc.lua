-- Etap 11B (test_lua_ai): I.AI (scripts/omw/ai.lua – oryginalny skrypt OpenMW) na sekwencji AI portu.
local self = require('openmw.self')
local I = require('openmw.interfaces')
local util = require('openmw.util')
local nearby = require('openmw.nearby')
local function log(...) print('MWGAI', self.recordId, ...) end
local function pkgs()
  local l = {}
  I.AI.forEachPackage(function(p)
    local t = p.type
    if p.target then t = t .. '@' .. p.target.recordId end
    if p.idle then t = t .. '#' .. tostring(p.idle.idle2) .. ',' .. tostring(p.idle.idle9) end
    if p.type == 'Travel' then t = t .. string.format('(%d,%d)', p.destPosition.x, p.destPosition.y) end
    if p.isRepeat then t = t .. '!' end
    l[#l + 1] = t
  end)
  return table.concat(l, ' ')
end
return {
  eventHandlers = {
    mwgai_query = function()
      local a = I.AI.getActivePackage()
      local tg = {}
      for _, o in ipairs(I.AI.getTargets('Combat')) do tg[#tg + 1] = o.recordId end
      log('state', a and a.type or 'none', 'targets=' .. table.concat(tg, ','), 'fleeing=' .. tostring(I.AI.isFleeing()),
        'pkgs=' .. pkgs())
    end,
    mwgai_start = function(d)
      if d.target == 'player' then d.target = nearby.players[1] end
      if d.destPosition then d.destPosition = util.vector3(d.destPosition[1], d.destPosition[2], d.destPosition[3]) end
      local ok, err = pcall(I.AI.startPackage, d)
      log('start', d.type, ok and 'ok' or ('error ' .. tostring(err)))
    end,
    mwgai_remove = function(t)
      I.AI.removePackages(t)
      log('removed', tostring(t))
    end,
    mwgai_filter = function()
      I.AI.filterPackages(function(p) return p.type ~= 'Wander' end)
      log('filtered')
    end,
  },
}
