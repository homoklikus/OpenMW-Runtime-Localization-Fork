-- Etap 11B, blok D: sonda GLOBAL – szkice rekordów NPC i stworzeń (porównanie z OpenMW 0.51).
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
local function services(r)
  local s = {}
  for k, v in pairs(r.servicesOffered) do if v then s[#s + 1] = k end end
  table.sort(s)
  return table.concat(s, ',')
end
local function npcView(r)
  return { str = tostring(r), id = tostring(r.id), name = r.name, race = r.race, class = r.class, head = r.head,
    hair = r.hair, isMale = r.isMale, gold = r.baseGold, disp = r.baseDisposition, ess = r.isEssential,
    resp = r.isRespawning, auto = r.isAutocalc, blood = r.bloodType, fac = tostring(r.primaryFaction),
    rank = r.primaryFactionRank, model = r.model, script = tostring(r.mwscript), services = services(r),
    travel = #r.travelDestinations }
end
local function creaView(r)
  local a = r.attack
  return { str = tostring(r), id = tostring(r.id), name = r.name, type = r.type, soul = r.soulValue, gold = r.baseGold,
    combat = r.combatSkill, magic = r.magicSkill, stealth = r.stealthSkill, model = r.model,
    attack = table.concat({ a[1], a[2], a[3], a[4], a[5], a[6] }, ','), fly = r.canFly, swim = r.canSwim,
    weap = r.canUseWeapons, walk = r.canWalk, biped = r.isBiped, ess = r.isEssential, resp = r.isRespawning,
    blood = r.bloodType, base = tostring(r.baseCreature), services = services(r) }
end
local function err(f)
  local ok, e = pcall(f)
  if ok then return 'ok' end
  return tostring(e)
end
local t, stage, created, obj = 0, 0, nil, nil
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        local pr = types.NPC.record('player')
        out('d_player', npcView(pr))
        local blank = types.NPC.createRecordDraft({})
        out('d_blank', npcView(blank))
        local d1 = types.NPC.createRecordDraft({ name = 'Draft Guy', race = pr.race, class = pr.class, head = pr.head,
          hair = pr.hair, isMale = false, baseGold = 77, baseDisposition = 300, bloodType = 2, isEssential = true,
          servicesOffered = { Barter = true, Spells = true, Travel = true }, model = 'meshes\\foo\\bar.NIF',
          race2 = 'ignored', mwscript = 'no_such_script_xyz' })
        out('d_npc1', npcView(d1))
        local d2 = types.NPC.createRecordDraft({ template = pr, name = 'Templated', primaryFaction = 'morag tong',
          primaryFactionRank = 3 })
        out('d_npc2', npcView(d2))
        local d3 = types.NPC.createRecordDraft({ template = d1, isAutocalc = true, isRespawning = true })
        out('d_npc3', npcView(d3))
        out('d_err', {
          fac = err(function() types.NPC.createRecordDraft({ primaryFaction = 'No Such Faction' }) end),
          rank = err(function() types.NPC.createRecordDraft({ primaryFaction = 'Morag Tong', primaryFactionRank = 11 }) end),
          rank0 = err(function() types.NPC.createRecordDraft({ primaryFaction = 'Morag Tong', primaryFactionRank = 0 }) end),
          rankNoFac = err(function() types.NPC.createRecordDraft({ primaryFactionRank = 99 }) end),
          model = err(function() types.NPC.createRecordDraft({ model = 'foo.nif' }) end),
        })
        local cb = types.Creature.createRecordDraft({})
        out('d_cblank', creaView(cb))
        local tpl = types.Creature.record('mwg_cmp_crea')
        local c1 = types.Creature.createRecordDraft({ template = tpl, name = 'Draft Beast', soulValue = 123, type = 2,
          attack = { 5, 6, nil, 8 }, canFly = true, canWalk = false, isBiped = true, combatSkill = 44,
          servicesOffered = { Repair = true, Misc = true }, bloodType = 1, baseCreature = 'mwg_cmp_crea' })
        out('d_crea1', creaView(c1))
        out('d_cerr', { model = err(function() types.Creature.createRecordDraft({ model = 'x.nif' }) end) })
        local n0 = #types.NPC.records
        created = world.createRecord(d1)
        local cc = world.createRecord(c1)
        out('d_created', { npc = npcView(created), crea = creaView(cc), grew = #types.NPC.records - n0,
          last = tostring(types.NPC.records[#types.NPC.records]), byId = tostring(types.NPC.record(created.id)),
          crec = tostring(types.Creature.record(cc.id)) })
        obj = world.createObject(created.id)
        obj:teleport(p.cell, p.position + util.vector3(0, 200, 0))
      elseif stage == 1 and t > 3 then
        stage = 2
        local found = nil
        for _, a in ipairs(p.cell:getAll(types.NPC)) do
          if a.recordId == created.id then found = a end
        end
        out('d_obj2', { valid = obj:isValid(), rid = obj.recordId, type = tostring(obj.type), cnt = obj.count,
          inCell = obj.cell ~= nil and obj.cell.name or 'nil', name = types.NPC.record(obj).name })
        out('d_obj', { found = found ~= nil, type = found and tostring(found.type) or 'nil',
          name = found and types.NPC.record(found).name or 'nil', isNpc = found and types.NPC.objectIsInstance(found) or false })
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
