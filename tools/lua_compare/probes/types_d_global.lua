-- Etap 11B, blok D: sonda GLOBAL – pozostałe funkcje openmw.types (porównanie z OpenMW 0.51).
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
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
local function errmsg(f, pat)
  local ok, e = pcall(f)
  return tostring(ok) .. '|' .. (pat and (string.match(tostring(e), pat) or tostring(e)) or '')
end
local t, stage = 0, 0
local gem
local gt0
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        local tdoor, door, chest
        for _, o in ipairs(p.cell:getAll()) do
          if o.recordId == 'mwg_cmp_tdoor' then tdoor = o
          elseif o.recordId == 'mwg_cmp_door' then door = o
          elseif o.recordId == 'synth_chest' then chest = o end
        end
        local f = types.Door.destRotation(tdoor):apply(util.vector3(0, 1, 0))
        local pos = types.Door.destPosition(tdoor)
        local tgs = world.mwscript.getGlobalScript('mwg_cmp_target')
        out('d_mwtarget', { obj = tgs and tgs.object and tgs.object.recordId or 'nil', y = tgs and tgs.variables.y or -1,
          running = tgs and tgs.isRunning or false, starter = world.mwscript.getGlobalScript('mwg_cmp_starter') and
          tostring(world.mwscript.getGlobalScript('mwg_cmp_starter').object) or 'none' })
        out('d_door', { tele = types.Door.isTeleport(tdoor), cell = types.Door.destCell(tdoor) and types.Door.destCell(tdoor).name,
          pos = string.format('%.1f,%.1f,%.1f', pos.x, pos.y, pos.z), fwd = string.format('%.3f,%.3f,%.3f', f.x, f.y, f.z),
          plainCell = tostring(types.Door.destCell(door)), plainPos = tostring(types.Door.destPosition(door)),
          loadMove = select(2, pcall(types.Door.activateDoor, tdoor, true)) })
        local k, tr = types.Lockable.getKeyRecord(tdoor), types.Lockable.getTrapSpell(tdoor)
        out('d_lock', { key = k and k.id, trap = tr and tr.id, chestKey = types.Lockable.getKeyRecord(chest) and types.Lockable.getKeyRecord(chest).id,
          chestTrap = tostring(types.Lockable.getTrapSpell(chest)), level = types.Lockable.getLockLevel(chest),
          locked = types.Lockable.isLocked(chest) })
        types.Lockable.setKeyRecord(chest, 'misc_synth_spoon')
        types.Lockable.setTrapSpell(chest, core.magic.spells.record('synth_heal'))
        types.Lockable.setKeyRecord(tdoor, nil)
        types.Lockable.setTrapSpell(tdoor, nil)
        out('d_lock2', { key = types.Lockable.getKeyRecord(chest).id, trap = types.Lockable.getTrapSpell(chest).id,
          doorKey = tostring(types.Lockable.getKeyRecord(tdoor)), doorTrap = tostring(types.Lockable.getTrapSpell(tdoor)),
          badKey = errmsg(function() types.Lockable.setKeyRecord(chest, 'no_such_key') end, "not found"),
          badTrap = errmsg(function() types.Lockable.setTrapSpell(chest, 'no_such_spell') end, "not found") })
        out('d_cont', { cap = types.Container.getCapacity(chest), enc = types.Container.getEncumbrance(chest),
          alias = types.Container.capacity == types.Container.getCapacity })
        gem = world.createObject('misc_soulgem_synth')
        gem:teleport(p.cell, p.position + util.vector3(0, 300, 0))
        out('d_soul0', { soul = tostring(types.Miscellaneous.getSoul(gem)) })
        types.Miscellaneous.setSoul(gem, 'mwg_cmp_crea')
        out('d_soul1', { soul = tostring(types.Miscellaneous.getSoul(gem)), alias = types.Miscellaneous.soul == types.Miscellaneous.getSoul,
          bad = errmsg(function() types.Miscellaneous.setSoul(gem, 'nobody') end, 'Cannot use non%-existent creature as a soul') })
        local dag = world.createObject('synth_dagger_fire')
        dag:teleport(p.cell, p.position + util.vector3(0, 320, 0))
        local c0 = types.Item.getEnchantmentCharge(dag)
        types.Item.setEnchantmentCharge(dag, 5)
        local c1 = types.Item.getEnchantmentCharge(dag)
        types.Item.setEnchantmentCharge(dag, nil)
        out('d_charge', { c0 = tostring(c0), c1 = c1, c2 = tostring(types.Item.getEnchantmentCharge(dag)) })
        local m = world.mwscript
        local gs = m.getGlobalScript('mwg_cmp_script')
        local vars = gs and gs.variables
        local before = vars and vars.x
        if vars then vars.x = 5 end
        out('d_mws', { present = gs ~= nil, rid = gs and gs.recordId, running = gs and gs.isRunning, n = vars and #vars,
          x0 = before, x1 = vars and vars.x, byIdx = vars and vars[1], nope = tostring(vars and vars.nope),
          str = tostring(gs), obj = tostring(gs and gs.object), missing = tostring(m.getGlobalScript('nope_script')),
          loc = tostring(m.getLocalScript(chest)),
          badSet = errmsg(function() vars.nope = 1 end, 'No variable'),
          badPlayer = errmsg(function() m.getGlobalScript('mwg_cmp_script', chest) end, 'Second argument must either be a player or be missing') })
        local fid = core.getFormId('mwg_luacmp.esm', 1)
        local byForm = world.getObjectByFormId(fid)
        out('d_formid', { fid = fid, rid = byForm and byForm.recordId, valid = byForm and byForm:isValid(),
          bad = errmsg(function() world.getObjectByFormId('abc') end, 'FormId expected'),
          badTime = errmsg(function() world.advanceTime(-1) end, 'Time may only be advanced forward') })
        gt0 = core.getGameTime()
        world.advanceTime(2)
        types.Player.setCrimeLevel(p, 321)
        local crime = types.Player.getCrimeLevel(p)
        types.Player.setCrimeLevel(p, 0)
        types.Player.setTeleportingEnabled(p, false)
        local tele = types.Player.isTeleportingEnabled(p)
        types.Player.setTeleportingEnabled(p, true)
        local bs0 = types.Player.getBirthSign(p)
        types.Player.setBirthSign(p, 'Synth Sign')
        out('d_player', { crime = crime, crime0 = types.Player.getCrimeLevel(p), tele = tele, tele2 = types.Player.isTeleportingEnabled(p),
          bs0 = bs0, bs = types.Player.getBirthSign(p),
          badBs = errmsg(function() types.Player.setBirthSign(p, 'nope') end, 'not found'),
          topic = errmsg(function() types.Player.addTopic(p, 'Zeta Topic') end),
          notTopic = errmsg(function() types.Player.addTopic(p, 'MWG_Quest') end, 'record is not a topic'),
          noTopic = errmsg(function() types.Player.addTopic(p, 'nope_topic') end, 'topic record not found') })
      elseif stage == 1 and t > 2 then
        stage = 2
        out('d_time', { hours = math.floor((core.getGameTime() - gt0) / 3600) })
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
