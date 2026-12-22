-- Etap 11B, blok B: sonda GLOBAL przypadku combat – Hit do gracza, ModifyItemCondition, Lock/Unlock drzwi.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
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
local function r2(x) return x and math.floor(x * 100 + 0.5) / 100 end
local t, stage, done, pdone = 0, 0, false, false
local door, slotItem, cond0, fat0
local function finish() if not done then done = true; print('RLF_LUA DONE'); core.quit() end end
return {
  engineHandlers = { onUpdate = function(dt)
    t = t + dt
    local player = world.players[1]
    local H = types.Actor.stats.dynamic.health(player)
    if stage == 0 and t > 3 then
      stage = 1
      out('p_cb_h0', { h = r2(H.current) })
      player:sendEvent('Hit', { successful = true, damage = { health = 3 }, sourceType = 'melee', type = 1, strength = 1 })
    elseif stage == 1 and t > 3.5 then
      stage = 2
      out('p_cb_hit', { h = r2(H.current) })
      player:sendEvent('Hit', { successful = false, damage = { health = 3 }, sourceType = 'melee', type = 0, strength = 0.5 })
    elseif stage == 2 and t > 4 then
      stage = 3
      out('p_cb_miss', { h = r2(H.current) })
      fat0 = types.Actor.stats.dynamic.magicka(player).current
      player:sendEvent('Hit', { successful = true, damage = { magicka = 2 }, sourceType = 'unspecified' })
    elseif stage == 3 and t > 4.5 then
      stage = 4
      out('p_cb_mag', { d = r2(types.Actor.stats.dynamic.magicka(player).current - fat0) })
      for _, o in ipairs(world.activeActors) do end
      for slot, it in pairs(types.Actor.getEquipment(player)) do
        if types.Armor.objectIsInstance(it) and slotItem == nil then slotItem = it end
      end
      if slotItem then
        cond0 = types.Item.itemData(slotItem).condition
        core.sendGlobalEvent('ModifyItemCondition', { actor = player, item = slotItem, amount = -4 })
      end
      for _, d in ipairs(world.players[1].cell:getAll(types.Door)) do
        if d.recordId == 'mwg_cmp_door' then door = d end
      end
      if door then
        core.sendGlobalEvent('Lock', { target = door, magnitude = 35 })
      end
    elseif stage == 4 and t > 5 then
      stage = 5
      out('p_cb_cond', { has = slotItem ~= nil, c0 = r2(cond0), c1 = slotItem and r2(types.Item.itemData(slotItem).condition),
        rid = slotItem and slotItem.recordId })
      out('p_cb_lock', { door = door ~= nil, locked = door and types.Lockable.isLocked(door),
        level = door and types.Lockable.getLockLevel(door) })
      if door then core.sendGlobalEvent('Unlock', { target = door }) end
    elseif stage == 5 and t > 5.5 then
      stage = 6
      out('p_cb_unlock', { locked = door and types.Lockable.isLocked(door), level = door and types.Lockable.getLockLevel(door) })
      if door then
        types.Lockable.lock(door)
        out('p_cb_relock', { locked = types.Lockable.isLocked(door), level = types.Lockable.getLockLevel(door) })
      end
    end
    if pdone and stage >= 6 then finish() end
    if t > 40 then finish() end
  end },
  eventHandlers = { rlf_player_done = function() pdone = true end },
}
