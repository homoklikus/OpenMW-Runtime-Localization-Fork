-- Etap 11B, blok D: sonda GLOBAL – ActorSpells i ActorActiveSpells gracza (porównanie z OpenMW 0.51).
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local function js(x)
  if type(x) == 'number' then return string.format('%.3f', x) end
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
local t, stage = 0, 0
local aid
local function spellIds(p)
  local ids = {}
  for _, r in ipairs(types.Actor.spells(p)) do ids[#ids + 1] = r.id end
  table.sort(ids)
  return table.concat(ids, ',')
end
local function active(p)
  local l = {}
  for id, sp in pairs(types.Actor.activeSpells(p)) do
    local fx = {}
    for i, e in ipairs(sp.effects) do
      fx[i] = { id = e.id, index = e.index, name = e.name, affectedSkill = e.affectedSkill, affectedAttribute = e.affectedAttribute,
        minMagnitude = e.minMagnitude, maxMagnitude = e.maxMagnitude, duration = e.duration,
        left = e.durationLeft ~= nil, mag = e.magnitudeThisFrame ~= nil, str = tostring(e) }
    end
    if id == 'synth_potion' or id == 'synth_strength' or id == 'synth_resist_disease' then
      l[id] = { name = sp.name, temporary = sp.temporary, stackable = sp.stackable, fromEquipment = sp.fromEquipment,
        affectsBaseValues = sp.affectsBaseValues, gen = string.sub(sp.activeSpellId, 1, 12), str = tostring(sp),
        caster = sp.caster ~= nil, item = sp.item ~= nil, effects = fx }
      if id == 'synth_potion' then aid = sp.activeSpellId end
    end
  end
  return l
end
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        local s = types.Actor.spells(p)
        out('s_initial', { n = #s, ids = spellIds(p), str = string.sub(tostring(s), 1, 12) })
        s:add('synth_strength')
        s:add(core.magic.spells.record('synth_power'))
        s:add('synth_resist_disease')
        types.Actor.activeSpells(p):add({ id = 'synth_potion', effects = { 0, 1 }, stackable = true })
        types.Actor.activeSpells(p):add({ id = 'synth_resist_disease', effects = { 2, 0 }, name = 'Custom Name' })
        out('s_same_frame', { ids = spellIds(p), potion = types.Actor.activeSpells(p):isSpellActive('synth_potion') })     -- ActiveSpells::mQueue
        local ok, e = pcall(function() types.Actor.activeSpells(p):add({ id = 'synth_heal', effects = {} }) end)
        out('s_bad', { ok = ok, msg = string.match(tostring(e), "cannot be an empty") or tostring(e) })
      elseif stage == 1 and t > 2 then
        stage = 2
        local s = types.Actor.spells(p)
        out('s_after_add', { n = #s, ids = spellIds(p), power = s:canUsePower('synth_power'),
          byId = s['synth_strength'] and s['synth_strength'].id, missing = s['synth_heal'] == nil })
        out('s_active', active(p))
        out('s_isactive', { potion = types.Actor.activeSpells(p):isSpellActive('synth_potion'),
          rec = types.Actor.activeSpells(p):isSpellActive(core.magic.spells.record('synth_heal')) })
        s:remove('synth_strength')
        if aid then types.Actor.activeSpells(p):remove(aid) end
      elseif stage == 2 and t > 3 then
        stage = 3
        out('s_after_remove', { ids = spellIds(p), potion = types.Actor.activeSpells(p):isSpellActive('synth_potion') })
        types.Actor.spells(p):clear()
      elseif stage == 3 and t > 4 then
        stage = 4
        out('s_after_clear', { n = #types.Actor.spells(p) })
      end
    end,
  },
}
