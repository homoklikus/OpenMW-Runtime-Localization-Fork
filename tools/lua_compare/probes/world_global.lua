-- Etap 11B, blok C: sonda GLOBAL przypadku world – LevelledCreature, onNewExterior po teleporcie gracza.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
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
local t, stage, done = 0, 0, false
local newExt = {}
local function finish() if not done then done = true; print('RLF_LUA DONE'); core.quit() end end
return {
  engineHandlers = {
    onNewExterior = function(cell)
      if math.abs(cell.gridX) > 1 or math.abs(cell.gridY) > 1 then return end  -- CellPreloader OpenMW (w tle, losowo)
      newExt[#newExt + 1] = string.format('%d,%d,%s,%s', cell.gridX, cell.gridY, tostring(cell.isExterior), cell.worldSpaceId)
    end,
    onUpdate = function(dt)
      t = t + dt
      local player = world.players[1]
      if stage == 0 and t > 2 then
        stage = 1
        local L = types.LevelledCreature
        local r = L.record('MWG_CMP_LEV')
        local items = {}
        for i, it in ipairs(r.creatures) do items[i] = it.id .. ':' .. it.level end
        out('p_w_levrec', { id = r.id, chance = r.chanceNone, all = r.calculateFromAllLevels, items = table.concat(items, ';'),
          str = tostring(r), item = tostring(r.creatures[1]), none = L.record('mwg_cmp_none_list') == nil,
          allFlag = L.record('mwg_cmp_lev_all').calculateFromAllLevels, noneChance = L.record('mwg_cmp_lev_none').chanceNone })
        local n = 0
        for _ in ipairs(L.records) do n = n + 1 end
        local function ids(rec, lvl)
          local seen = {}
          for _ = 1, 30 do seen[rec:getRandomId(lvl) or ''] = true end
          local ks = {}
          for k in pairs(seen) do ks[#ks + 1] = (k == '' and '<empty>' or k) end
          table.sort(ks)
          return table.concat(ks, ',')
        end
        out('p_w_levrand', { count = #L.records == n, l0 = ids(r, 0), l1 = ids(r, 1), l5 = ids(r, 5),
          all3 = ids(L.record('mwg_cmp_lev_all'), 3), none = ids(L.record('mwg_cmp_lev_none'), 10),
          missing = ids(L.record('mwg_cmp_lev_missing'), 5),
          isInst = L.objectIsInstance(player), badSelf = (pcall(function() return r.getRandomId(nil, 1) end)) })
        -- createRecordDraft + world.createRecord (RefId::generated)
        local sd = types.Static.createRecordDraft({ model = 'meshes\\mwg\\Box.NIF' })
        local sr = world.createRecord(sd)
        local md = types.Miscellaneous.createRecordDraft({ name = 'Gen Thing', value = 7, weight = 1.5, isKey = true,
          model = 'Meshes/m/thing.nif', icon = 'm/thing.dds' })
        local mr = world.createRecord(md)
        local spd = core.magic.spells.createRecordDraft({ name = 'Gen Spell', type = core.magic.SPELL_TYPE.Power, cost = 4,
          effects = { { id = 'FortifyAttribute', affectedAttribute = 'speed', range = 0, magnitudeMin = 3, magnitudeMax = 2,
          duration = 5 } } })
        local spr = world.createRecord(spd)
        local spr2 = core.magic.spells.record(spr.id)
        local mo = world.createObject(mr.id)
        local tpl = types.Miscellaneous.createRecordDraft({ template = mr, value = 9 })
        out('p_w_create', { draft = tostring(sd), sid = sr.id, sstr = tostring(sr), smodel = sr.model, mid = mr.id,
          mname = mr.name, mval = mr.value, mw = mr.weight, key = mr.isKey, micon = mr.icon, mmodel = mr.model,
          lookup = types.Miscellaneous.record(mr.id).name, objRec = mo.recordId, objCount = mo.count,
          tplName = tpl.name, tplVal = tpl.value, tplId = tpl.id,
          sp = spr2.name .. '|' .. spr2.type .. '|' .. spr2.cost .. '|' .. spr2.effects[1].id .. '|' ..
            tostring(spr2.effects[1].affectedAttribute) .. '|' .. spr2.effects[1].magnitudeMin .. '|' .. spr2.effects[1].magnitudeMax,
          bad = (pcall(world.createRecord, {})),
          door = (function() local d = types.Door.createRecordDraft({ name = 'Gen Door', model = 'meshes/d/door.nif',
            openSound = 'Door Open', mwscript = 'x' }); return tostring(d) .. '|' .. d.name .. '|' .. tostring(d.openSound)
            .. '|' .. tostring(d.mwscript) end)(),
          badType = string.match(select(2, pcall(core.magic.spells.createRecordDraft, { type = 9 })) or '', 'Invalid spell type'),
          lamp = (function() local l = world.createRecord(types.Light.createRecordDraft({ name = 'L', radius = 300, isFire = true,
            isCarriable = true, duration = 10, color = util.color.rgb(1, 0.5, 0) })); return l.radius .. '|' .. tostring(l.isFire)
            .. '|' .. tostring(l.isCarriable) .. '|' .. l.duration .. '|' .. string.format('%.2f,%.2f,%.2f', l.color.r, l.color.g, l.color.b) end)(),
          badPath = string.match(select(2, pcall(types.Miscellaneous.createRecordDraft, { model = 'm/x.nif' })) or '',
            "Path should start with '[^']*'"), badTpl = (pcall(types.Miscellaneous.createRecordDraft, { template = sr })) })
        -- szkice broni, pancerza, ubrania i pojemnika (tableToWeapon/Armor/Clothing/Container)
        local wr = world.createRecord(types.Weapon.createRecordDraft({ template = types.Weapon.record('synth_sword'),
          name = 'Gen Blade', type = 2, chopMaxDamage = 33, isSilver = true, enchantCapacity = 2.5, mwscript = 'Abc' }))
        local ar = world.createRecord(types.Armor.createRecordDraft({ name = 'Gen Helm', type = 0, baseArmor = 7,
          health = 99, model = 'meshes/a/helm.nif', weight = 3 }))
        local cr = world.createRecord(types.Clothing.createRecordDraft({ template = types.Clothing.record('synth_shirt_cheap'),
          type = 8, value = 12 }))
        local co = world.createRecord(types.Container.createRecordDraft({ name = 'Gen Box', weight = 55, isOrganic = true,
          model = 'meshes/o/box.nif' }))
        local wo = world.createObject(wr.id)
        out('p_w_drafts', { w = wr.name .. '|' .. wr.type .. '|' .. wr.chopMaxDamage .. '|' .. wr.chopMinDamage .. '|' ..
            tostring(wr.isSilver) .. '|' .. wr.enchantCapacity .. '|' .. tostring(wr.mwscript) .. '|' .. wr.model,
          a = ar.name .. '|' .. ar.type .. '|' .. ar.baseArmor .. '|' .. ar.health .. '|' .. ar.model .. '|' .. ar.weight,
          c = cr.name .. '|' .. cr.type .. '|' .. cr.value .. '|' .. tostring(cr),
          o = co.name .. '|' .. co.weight .. '|' .. tostring(co.isOrganic) .. '|' .. tostring(co.isRespawning),
          obj = wo.recordId == wr.id,
          scrDraft = tostring(types.Activator.createRecordDraft({ mwscript = 'Abc' }).mwscript),
          scrDraft2 = tostring(types.Activator.createRecordDraft({ mwscript = 'mwg_cmp_script' }).mwscript),
          scrRec = tostring(world.createRecord(types.Activator.createRecordDraft({ mwscript = 'mwg_cmp_script' })).mwscript),
          badW = string.match(select(2, pcall(types.Weapon.createRecordDraft, { type = 20 })) or '', 'Invalid Weapon Type provided: %d+'),
          badA = string.match(select(2, pcall(types.Armor.createRecordDraft, { type = -1 })) or '', 'Invalid Armor Type provided: %-?%d+') })
        local floor
        for _, o in ipairs(player.cell:getAll(types.Static)) do
          if o.recordId == 'mwg_cmp_floor' then floor = o end
        end
        local bb = floor and floor:getBoundingBox()
        local function r1(x) return math.floor(x + 0.5) end
        out('p_w_core', { formId = core.getFormId('mwg_luacmp.esm', 1234), content = (function() local t = {} for i = 1, #core.contentFiles.list do t[i] = core.contentFiles.list[i] end return table.concat(t, ',') end)(), display = player.cell.displayName,
          pg = player.cell.pathGrid == nil,
          bb = bb and (r1(bb.center.x) .. ',' .. r1(bb.center.y) .. ',' .. r1(bb.center.z) .. '|' .. r1(bb.halfSize.x) .. ','
            .. r1(bb.halfSize.y) .. ',' .. r1(bb.halfSize.z)) or 'nil',
          badFile = (pcall(core.getFormId, 'nope.esm', 1)) })
        player:teleport(world.getExteriorCell(0, 0), util.vector3(4096, 4096, 300))
      elseif stage == 1 and t > 5 then
        stage = 2
        table.sort(newExt)
        out('p_w_newext', { cells = table.concat(newExt, ';'), cell = player.cell.isExterior and
          (player.cell.gridX .. ',' .. player.cell.gridY) or player.cell.name })
        local tex, plugin = core.land.getTextureAt(util.vector3(100, 100, 0), player.cell)
        out('p_w_land', { h = core.land.getHeightAt(util.vector3(100, 100, 0), player.cell), tex = tostring(tex),
          plugin = tostring(plugin), interior = (pcall(core.land.getHeightAt, util.vector3(0, 0, 0), 'Lua Test Hall')),
          pg = player.cell.pathGrid == nil })
      elseif stage == 2 and t > 8 then
        finish()
      end
    end,
  },
}
