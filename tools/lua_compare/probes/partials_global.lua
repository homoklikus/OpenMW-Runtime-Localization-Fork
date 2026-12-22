-- Etap 11B, blok D: sonda GLOBAL – przegląd symboli „częściowych” (porównanie z OpenMW 0.51).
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
local function v3(v) return v and string.format('%.1f,%.1f,%.1f', v.x, v.y, v.z) or 'nil' end
local function rot(t)
  if t == nil then return 'nil' end
  local f = t:apply(util.vector3(0, 1, 0))
  local u = t:apply(util.vector3(0, 0, 1))
  return string.format('%.3f,%.3f,%.3f|%.3f,%.3f,%.3f', f.x, f.y, f.z, u.x, u.y, u.z)
end
local TYPES = { 'Actor', 'Item', 'Creature', 'NPC', 'Player', 'Armor', 'Book', 'Clothing', 'Ingredient', 'Lockable', 'Light',
  'Miscellaneous', 'Potion', 'Weapon', 'Apparatus', 'Lockpick', 'Probe', 'Repair', 'Activator', 'Container', 'Door', 'Static' }
local function inst(o)
  local s = {}
  for _, n in ipairs(TYPES) do if types[n].objectIsInstance(o) then s[#s + 1] = n end end
  return table.concat(s, ',')
end
local function cellv(c)
  if c == nil then return 'nil' end
  return { name = c.name, disp = c.displayName, region = tostring(c.region), ext = c.isExterior, quasi = c.isQuasiExterior,
    water = c.hasWater, wl = c.waterLevel, sky = c.hasSky, nosleep = c:hasTag('NoSleep'), qtag = c:hasTag('QuasiExterior'),
    gx = c.gridX, gy = c.gridY, id = c.id, str = tostring(c), ws = tostring(c.worldSpaceId) }
end
local t, stage, tchest, tnpc = 0, 0, nil, nil
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        out('p_time', { rt = type(core.getRealTime()) == 'number' and core.getRealTime() > 0, sts = core.getSimulationTimeScale(),
          gts = core.getGameTimeScale(), diff = core.getGameDifficulty(), wgts = world.getGameTimeScale(),
          wsts = world.getSimulationTimeScale(), paused = world.isWorldPaused(), st = world.getSimulationTime() > 0,
          gtOk = math.abs(world.getGameTime() - core.getGameTime()) < 1 })
        world.setGameTimeScale(12)
        out('p_scale', { gts = core.getGameTimeScale(), wgts = world.getGameTimeScale() })
        world.setGameTimeScale(30)
        local base = {}
        for _, n in ipairs(TYPES) do
          base[n] = types[n].baseType and tostring(types[n].baseType) or 'nil'
        end
        out('p_basetype', base)
        local tn = {}
        for _, n in ipairs(TYPES) do tn[n] = tostring(types[n]) end
        out('p_typenames', tn)
        local objs = p.cell:getAll()
        local list = {}
        for _, o in ipairs(objs) do list[#list + 1] = o end
        table.sort(list, function(a, b) if a.recordId ~= b.recordId then return a.recordId < b.recordId end
          return v3(a.position) < v3(b.position) end)
        for i, o in ipairs(list) do
          local ow = o.owner
          out('p_obj_' .. o.recordId:gsub('[^%w]', '_') .. '_' .. i, { type = tostring(o.type), scale = o.scale, rot = rot(o.rotation),
            spos = v3(o.startingPosition), srot = rot(o.startingRotation),
            scell = o.startingCell and o.startingCell.name or 'nil', cnt = o.count, valid = o:isValid(), inst = inst(o),
            owner = tostring(ow.recordId) .. '/' .. tostring(ow.factionId) .. '/' .. tostring(ow.factionRank),
            gvar = tostring(o.globalVariable), enabled = o.enabled,
            dead = types.Actor.objectIsInstance(o) and tostring(types.Actor.isDead(o)) or '-',
            stance = types.Actor.objectIsInstance(o) and types.Actor.getStance(o) or -1 })
        end
        out('p_player', { type = tostring(p.type), inst = inst(p), scale = p.scale, cnt = p.count, ww = types.NPC.isWerewolf(p),
          dead = types.Actor.isDead(p), stance = types.Actor.getStance(p), STANCE = types.Actor.STANCE.Weapon .. ',' ..
          types.Actor.STANCE.Spell .. ',' .. types.Actor.STANCE.Nothing, scell = p.startingCell and p.startingCell.name or 'nil' })
        out('p_cell', cellv(p.cell))
        out('p_cell_ext', cellv(world.getExteriorCell(0, 0)))
        out('p_cell_byid', { annex = cellv(world.getCellById('lua test annex')), byName = cellv(world.getCellByName('Lua Test Annex')),
          same = p.cell:isInSameSpace(p), sameExt = world.getExteriorCell(0, 0):isInSameSpace(p) })
        local names = {}
        for _, c in ipairs(world.cells) do if not c.isExterior then names[#names + 1] = c.name end end
        table.sort(names)
        out('p_cells', { interiors = table.concat(names, ';'), str = tostring(world.cells):gsub('0x%x+', 'ADDR') })
        -- Inventory
        local inv = types.Actor.inventory(p)
        local chest = nil
        for _, o in ipairs(p.cell:getAll(types.Container)) do chest = o end
        local ci = chest and types.Container.inventory(chest)
        local r0 = ci and ci:isResolved()
        if ci then ci:resolve() end
        local found = {}
        for _, it in ipairs(inv:getAll()) do found[#found + 1] = it.recordId .. 'x' .. it.count end
        table.sort(found)
        local fa = {}
        local firstId = found[1] and found[1]:match('^(.-)x%d+$')
        if firstId then for _, it in ipairs(inv:findAll(firstId)) do fa[#fa + 1] = it.recordId end end
        out('p_inv', { pres = inv:isResolved(), items = table.concat(found, ';'), findAll = table.concat(fa, ';'),
          chest = chest and chest.recordId or 'nil', r0 = tostring(r0), r1 = ci and tostring(ci:isResolved()) or 'nil',
          ccontent = chest and tostring(types.Container.content(chest) == ci) or 'nil',
          cnum = ci and #ci:getAll() or -1 })
        for _, o in ipairs(p.cell:getAll(types.Container)) do tchest = o end
        if tchest then tchest:teleport('Lua Test Annex', util.vector3(1, 2, 3)) end
        -- statystyki NPC: AI i reputacja (zapis z globalnego skryptu)
        for _, a in ipairs(p.cell:getAll(types.NPC)) do if a.recordId == 'synth_mt_r1' then tnpc = a end end
        if tnpc then
          local S = types.Actor.stats
          out('p_npcstats0', { fight = S.ai.fight(tnpc).base, fmod = S.ai.fight(tnpc).modified, hello = S.ai.hello(tnpc).base,
            flee = S.ai.flee(tnpc).base, alarm = S.ai.alarm(tnpc).base, rep = types.NPC.stats.reputation(tnpc).current,
            level = S.level(tnpc).current })
        end
      elseif stage == 1 and t > 2 then
        stage = 2
        local n = 0
        for _, o in ipairs(p.cell:getAll(types.Container)) do n = n + 1 end
        if tnpc then
          local S = types.Actor.stats
          out('p_npcstats1', { fight = S.ai.fight(tnpc).base, fmod = S.ai.fight(tnpc).modified, flee = S.ai.flee(tnpc).base,
            fleemod = S.ai.flee(tnpc).modifier, fleeall = S.ai.flee(tnpc).modified, hello = S.ai.hello(tnpc).base,
            hellomod = S.ai.hello(tnpc).modified, rep = types.NPC.stats.reputation(tnpc).current })
        end
        out('p_tele', { cell = tchest and tchest.cell and tchest.cell.name or 'nil', pos = tchest and v3(tchest.position) or 'nil',
          inHall = n, valid = tchest and tchest:isValid() or false, scell = tchest and tchest.startingCell and tchest.startingCell.name or 'nil' })
      elseif stage == 2 and t > 3 then
        stage = 3
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
