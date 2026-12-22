-- Etap 11B: sonda GLOBAL przypadku activation – I.Activation (scripts/omw/activationhandlers.lua), onActivate,
-- obj:activateBy, handler typu i obiektu (blokada), types.Door (STATE, getDoorState, isOpen/isClosed, activateDoor).
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')
-- JSON jednego poziomu (zagnieżdżone tablice – rekurencyjnie): liczby i wartości logiczne wprost, reszta jako tekst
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
local ev = {}
local block = false
local door, player
local function doorState()
  return { state = types.Door.getDoorState(door), open = types.Door.isOpen(door), closed = types.Door.isClosed(door) }
end
I.Activation.addHandlerForType(types.Door, function(obj, actor) ev[#ev + 1] = 'type:' .. obj.recordId end)
local t, stage, done = 0, 0, false
local function finish()
  if done then return end
  done = true
  print('RLF_LUA DONE')
  core.quit()
end
return {
  engineHandlers = {
    onActivate = function(obj, actor) ev[#ev + 1] = 'onActivate:' .. obj.recordId .. ':' .. actor.recordId end,
    onUpdate = function(dt)
      t = t + dt
      if stage == 0 and t > 2 then
        stage = 1
        player = world.players[1]
        for _, o in ipairs(player.cell:getAll(types.Door)) do if o.recordId == 'mwg_cmp_door' then door = o end end
        I.Activation.addHandlerForObject(door, function(obj)
          ev[#ev + 1] = 'object:' .. tostring(block)
          if block then return false end
        end)
        local s = doorState()
        s.STATE = types.Door.STATE.Opening * 10 + types.Door.STATE.Closing
        out('p_act_0', s)
        door:activateBy(player)
        out('p_act_1', { n = #ev, state = types.Door.getDoorState(door) })    -- ta sama klatka: nic jeszcze
      elseif stage == 1 and t > 2.5 then
        stage = 2
        out('p_act_2', { events = table.concat(ev, ','), state = types.Door.getDoorState(door) })
        ev = {}
      elseif stage == 2 and t > 6 then
        stage = 3
        local s = doorState()
        out('p_act_3', s)
        block = true
        door:activateBy(player)
      elseif stage == 3 and t > 6.5 then
        stage = 4
        out('p_act_4', { events = table.concat(ev, ','), state = types.Door.getDoorState(door) })
        ev = {}
        block = false
        types.Door.activateDoor(door, false)
      elseif stage == 4 and t > 7 then
        stage = 5
        out('p_act_5', { events = table.concat(ev, ','), state = types.Door.getDoorState(door) })
      elseif stage == 5 and t > 11 then
        stage = 6
        out('p_act_6', doorState())
        -- I.Crimes (crimes.lua → types.Player._runStandardCommitCrime)
        local victim
        for _, a in ipairs(world.activeActors) do
          if types.NPC.objectIsInstance(a) and a ~= player then victim = victim or a end
        end
        local okBad = pcall(function() I.Crimes.commitCrime(player, { type = 99 }) end)
        local okFac = pcall(function() I.Crimes.commitCrime(player, { type = 0, faction = 'nosuchfaction' }) end)
        local r = I.Crimes.commitCrime(player, { type = types.Player.OFFENSE_TYPE.Trespassing, victim = victim, victimAware = true })
        out('p_crime', { seen = r.wasCrimeSeen, bad = okBad, badFaction = okFac, level = types.Player.getCrimeLevel(player),
          ot = types.Player.OFFENSE_TYPE.Pickpocket })
      end
      if t > 60 then finish() end
    end,
  },
  eventHandlers = { rlf_player_done = function() if stage >= 6 then finish() else core.sendGlobalEvent('rlf_player_done', {}) end end },
}
