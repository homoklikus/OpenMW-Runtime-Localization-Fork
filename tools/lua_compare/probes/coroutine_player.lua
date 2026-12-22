-- Etap 11C: API openmw.* wywoływane z korutyny skryptu (mody uruchamiają w korutynach testy, animacje, sekwencje).
-- Te same wyrażenia liczone wprost i w korutynie (także zagnieżdżonej); wyniki porównywane z OpenMW 0.51.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local nearby = require('openmw.nearby')
local storage = require('openmw.storage')
local I = require('openmw.interfaces')

local E = {
  { 'cell', function() return self.cell.name end },
  { 'recordId', function() return self.recordId end },
  { 'object', function() return self.object.recordId end },
  { 'position', function() return type(self.position.x) end },
  { 'pairs_types', function() local n = 0 for _ in pairs(types.NPC) do n = n + 1 end return n > 5 end },
  { 'npc_stats', function() return type(types.NPC.stats) end },
  { 'health', function() return types.Actor.stats.dynamic.health(self).base > 0 end },
  { 'skill', function() return types.NPC.stats.skills.longblade(self).base end },
  { 'stance', function() return types.Actor.getStance(self) end },
  { 'weapon_records', function() return #types.Weapon.records > 0 end },
  { 'record', function() return types.NPC.record(self).name end },
  { 'record_list', function() return types.Weapon.record('synth_sword').id end },
  { 'inventory', function() return type(types.Actor.inventory(self):getAll()) end },
  { 'nearby', function() return #nearby.actors > 0 end },
  { 'gmst', function() return core.getGMST('fMiscSkillBonus') end },
  { 'skillrec', function() return core.stats.Skill.record('longblade').skillGain[1] end },
  { 'vector', function() return tostring(util.vector3(1, 2, 3) * 2) end },
  { 'storage', function() local s = storage.playerSection('MwgCo') s:set('a', { 1, 2 }) return s:get('a')[2] end },
  { 'uimode', function() return tostring(I.UI.getMode()) end },
  { 'isinstance', function() return types.Actor.objectIsInstance(self) end },
  { 'ray', function() return type(nearby.castRay(self.position, self.position + util.vector3(0, 0, -500)).hit) end },
  { 'event', function() self:sendEvent('MwgCoEvent', { a = 1 }) return 'sent' end },
  { 'list_pairs', function() local n = 0 for _, a in ipairs(nearby.actors) do n = n + (a.recordId ~= '' and 1 or 0) end return n > 0 end },
  { 'records_pairs', function() for i, r in ipairs(types.Weapon.records) do return i .. type(r.id) end end },
  { 'controls', function() local v = self.controls.movement self.controls.movement = 0 return v end },
  { 'object_eq', function() return self.object == nearby.players[1] end },
  { 'tostring', function() return type(tostring(self.object)) .. type(tostring(nearby.actors)) end },
  { 'local_list', function() return nearby.players[1].recordId end },
  { 'stat_write', function() local h = types.Actor.stats.dynamic.health(self) h.current = h.current return h.current > 0 end },
  { 'equipment', function() return type(types.Actor.getEquipment(self)) end },
  { 'error', function() return types.Weapon.record({}) end },
}
local function str(ok, v) return ok and type(v) .. ':' .. tostring(v) or 'error' end
local function run(tag)
  local parts = {}
  for _, e in ipairs(E) do parts[#parts + 1] = '"' .. e[1] .. '":"' .. str(pcall(e[2])) .. '"' end
  print('RLF_LUA co_' .. tag .. ' {' .. table.concat(parts, ',') .. '}')
end
local frames, co = 0, nil
return { engineHandlers = { onFrame = function()
  frames = frames + 1
  if frames == 20 then
    run('direct')
    co = coroutine.create(function()
      run('coroutine')
      coroutine.yield()
      run('resumed')
      local inner = coroutine.wrap(function() run('nested') coroutine.yield(1) run('nested2') end)
      inner() inner()
    end)
  end
  if frames >= 20 and coroutine.status(co) ~= 'dead' then
    local ok, err = coroutine.resume(co)
    if not ok then print('RLF_LUA co_error {"e":1}', err) end
  end
  if frames == 40 then print('RLF_LUA DONE') end
end } }
