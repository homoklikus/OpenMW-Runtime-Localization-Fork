-- OpenMW 0.52, etap A: sonda GLOBAL nowego API (porównanie z OpenMW 0.52).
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
local I = require('openmw.interfaces')
local function err(f, ...)
  local ok, e = pcall(f, ...)
  e = tostring(e):gsub('^%[string "[^"]*"%]:%d+: ', ''):gsub('\n.*', '')
  return tostring(ok) .. '|' .. (ok and '' or e)
end
local function keys(t)
  local l = {}
  local ok = pcall(function() for k, v in pairs(t) do l[#l + 1] = tostring(k) .. (type(v) == 'function' and '()' or '') end end)
  table.sort(l)
  return ok and table.concat(l, ' ') or 'nieprzeglądalne'
end
local function ids(list)
  local l = {}
  for _, o in ipairs(list) do l[#l + 1] = o.recordId end
  table.sort(l)
  return #l .. ':' .. table.concat(l, ',')
end
local function lev(r, field)
  local l = {}
  for i, it in ipairs(r[field]) do l[i] = it.id .. '@' .. it.level .. '=' .. tostring(it) end
  return { chance = r.chanceNone, all = r.calculateFromAllLevels, each = tostring(r.calculateForEach), items = table.concat(l, ' '),
    str = tostring(r):gsub('0x%x+', '0x') }
end
local t, stage = 0, 0
local npc, chest, door, plant, aid, aid2, wait
local fr, sf, ls = 0, 0, 0
return {
  eventHandlers = { Api052 = function(d) out(d.kind, d.v) end },
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      -- opóźnione zdarzenia i akcje potrzebują kilku klatek: przy wolnych klatkach (zajęty komputer) sam czas nie wystarcza
      fr = fr + 1
      if stage ~= ls then ls, sf = stage, fr end
      if stage == 0 and t > 1 then
        stage = 1
        for _, o in ipairs(p.cell:getAll()) do
          if o.recordId == 'synth_chest' then chest = o
          elseif o.recordId == 'mwg_cmp_door' then door = o end
          if o.type == types.NPC and npc == nil then npc = o end
        end
        -- spis funkcji
        for name, pkg in pairs({ core = core, world = world, types = types, util = util, stats = core.stats, sound = core.sound,
            magic = core.magic, vfx = world.vfx, mwscript = world.mwscript, weather = core.weather, regions = core.regions,
            Actor = types.Actor, NPC = types.NPC, Creature = types.Creature, Player = types.Player, Item = types.Item,
            Lockable = types.Lockable, Container = types.Container, Door = types.Door, Ingredient = types.Ingredient,
            Potion = types.Potion, Weapon = types.Weapon, Armor = types.Armor, Book = types.Book, Clothing = types.Clothing,
            Light = types.Light, Miscellaneous = types.Miscellaneous, Apparatus = types.Apparatus, Lockpick = types.Lockpick,
            Probe = types.Probe, Repair = types.Repair, Static = types.Static, Activator = types.Activator,
            LevelledCreature = types.LevelledCreature, levelledItems = types.Item.levelledItems, BodyPart = types.BodyPart,
            I_SpellCasting = I.SpellCasting, I_Projectiles = I.Projectiles, I_Combat = I.Combat }) do
          out('k_' .. name, keys(pkg))
        end
        -- listy poziomowane
        local LI, LC = types.Item.levelledItems, types.LevelledCreature
        out('lev_store', { items = tostring(LI.records):gsub('%d+', 'N'), creatures = tostring(LC.records):gsub('%d+', 'N') })
        local d = LI.createRecordDraft({ chanceNone = 0.299, calculateForEach = true, items = { { id = 'Synth_Potion', level = 1 }, { id = 'synth_potion', level = 5 } } })
        out('lev_draft', lev(d, 'items'))
        local r = world.createRecord(d)
        out('lev_created', lev(r, 'items'))
        out('lev_random', { r = types.Item.levelledItems.record(world.createRecord(LI.createRecordDraft({ items = { { id = 'synth_potion', level = 3 } } })).id):getRandomId(3),
          none = tostring(world.createRecord(LI.createRecordDraft({ items = { { id = 'synth_potion', level = 3 } } })):getRandomId(1)) })
        local c = world.createRecord(LC.createRecordDraft({ calculateFromAllLevels = true, creatures = { { id = 'synth_creature', level = 2 } } }))
        out('lev_creature', lev(c, 'creatures'))
        out('lev_template', lev(LI.createRecordDraft({ template = r, calculateForEach = false, chanceNone = 2 }), 'items'))
        out('lev_ro', { err(function() d.chanceNone = 1 end) })
        -- składnik
        local ing
        for _, x in ipairs(types.Ingredient.records) do ing = x; break end
        out('ingr', { has = ing ~= nil })
        local id = types.Ingredient.createRecordDraft({ name = 'Szkic', weight = 0.5, value = 7, effects = { { id = 'restorehealth' }, nil, nil, nil } })
        local ir = world.createRecord(id)
        out('ingr_draft', { name = ir.name, w = ir.weight, v = ir.value, n = #ir.effects, e1 = ir.effects[1] and ir.effects[1].id })
        -- część ciała
        local bp = types.BodyPart.records[1]
        out('body', { race = tostring(bp.race), female = bp.isFemale, playable = bp.isPlayable, vampire = bp.isVampire, type = tostring(bp.type),
          model = bp.model, str = tostring(bp), store = tostring(types.BodyPart.records):gsub('%d+', 'N') })
        -- przeszukiwanie świata
        out('range', { near = ids(world.getObjectsInRange(p.position, 400)), far = ids(world.getObjectsInRange(p.position, 100000)),
          bad = err(world.getObjectsInRange, p.position, 0 / 0) })
        out('byid', { chest = ids(world.getObjectsByRecordId('synth_chest')), loaded = ids(world.getObjectsByRecordId('SYNTH_CHEST', nil, true)),
          none = ids(world.getObjectsByRecordId('nie_ma')), ext = ids(world.getObjectsByRecordId('synth_chest', 'sys::default')),
          empty = ids(world.getObjectsByRecordId('')) })
        out('loaded', { here = p.cell.hasBeenLoaded, far = world.getExteriorCell(70, 70).hasBeenLoaded })
        out('state0', { door = door.saveState, ro = err(function() door.saveState = true end) })
        types.Lockable.lock(door, 40)
        -- MWScript
        local M = world.mwscript
        out('mws', { start = M.startGlobalScript('mwg_cmp_target'), missing = M.startGlobalScript('nie_ma'), stop0 = M.stopGlobalScript('nie_ma'),
          run = M.runLocalScript(door), pause = M.pauseLocalScript(door), resume = M.resumeLocalScript(door),
          arg = err(M.startGlobalScript, 'mwg_cmp_target', nil, door) })
        -- czary
        local A = types.Actor.activeSpells(npc)
        aid = A:add({ id = 'synth_potion', effects = { { index = 0, magnitudeMin = 3, magnitudeMax = 3, duration = 50 } }, stackable = true })
        out('spell_add', { type = type(aid), gen = string.sub(tostring(aid), 1, 12), queued = A:getByActiveSpellId(aid) == nil })
        out('spell_err', { tab = err(function() A:add({ id = 'synth_potion', effects = { { magnitudeMin = 1 } } }) end):sub(1, 5),
          none = tostring(A:getByActiveSpellId('Generated:0xffffff')) })
        types.Actor.setKnockedDown(npc, true)
        types.Actor.setHitRecovery(npc, true)
        out('knock0', { k = types.Actor.getKnockedDown(npc), h = types.Actor.getHitRecovery(npc), bad = err(types.Actor.setKnockedDown, door, true) })
        npc:addScript('scripts/rlfprobe/custom.lua')
        chest:addScript('scripts/rlfprobe/custom.lua')
      elseif stage == 1 and t > 1.3 then
        stage = 2
        local A = types.Actor.activeSpells(npc)
        local s = A:getByActiveSpellId(aid)
        out('spell_by_id', s and { id = s.id, n = #s.effects, min = s.effects[1].minMagnitude, max = s.effects[1].maxMagnitude,
          dur = s.effects[1].duration, idx = s.effects[1].index } or 'brak')
        out('state1', { door = door.saveState })
        door:setSaveState(false)
        out('state2', { door = door.saveState })
        door:setSaveState(true)
        out('state3', { door = door.saveState })
        out('mws_run', { on = world.mwscript.getGlobalScript('mwg_cmp_target') ~= nil and world.mwscript.getGlobalScript('mwg_cmp_target').isRunning })
        world.mwscript.stopGlobalScript('mwg_cmp_target')
        -- I.SpellCasting: nałożenie na cel i wybuch
        I.SpellCasting.inflict({ id = 'synth_potion', caster = p }, npc, core.magic.RANGE.Self)
        I.SpellCasting.inflict({ id = 'mwg_lock_spell', caster = p }, chest, core.magic.RANGE.Touch)
        out('inflict_ingr', { err(I.SpellCasting.inflict, { id = types.Ingredient.records[1].id }, npc, 0) })
      elseif stage == 2 and t > 1.6 and fr - sf >= 8 then
        stage = 3
        out('mws_stopped', { on = world.mwscript.getGlobalScript('mwg_cmp_target') ~= nil and world.mwscript.getGlobalScript('mwg_cmp_target').isRunning })
        out('chest_lock', { locked = types.Lockable.isLocked(chest), level = types.Lockable.getLockLevel(chest) })
        I.SpellCasting.inflict({ id = 'mwg_open_spell', caster = p }, chest, core.magic.RANGE.Touch)
      elseif stage == 3 and t > 2 and fr - sf >= 8 then
        stage = 4
        out('chest_open', { locked = types.Lockable.isLocked(chest), crime = types.Player.getCrimeLevel(p) })
        I.SpellCasting.explodeSpell({ id = 'mwg_area_spell', caster = p }, { position = npc.position, range = core.magic.RANGE.Target })
      elseif stage == 4 and t > 2.6 and fr - sf >= 8 then
        stage = 5
        local l = {}
        for k, s in pairs(types.Actor.activeSpells(npc)) do if k == 'mwg_area_spell' then l[#l + 1] = #s.effects end end
        out('explode', { n = #l, fx = l[1] or 0, self = types.Actor.activeSpells(p):isSpellActive('mwg_area_spell') })
        p:sendEvent('Api052Done', {})
      elseif stage == 5 and t > 4 and fr - sf >= 8 then
        stage = 6
        print('RLF_LUA DONE')
      end
    end,
  },
}
