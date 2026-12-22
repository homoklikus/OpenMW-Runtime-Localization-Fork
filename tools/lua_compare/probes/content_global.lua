-- Etap 11B: sonda GLOBAL przypadku content – skutki zmian z kontekstu LOAD widziane w grze (types, core, GMST, zmienne).
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
local function js(x)
  if type(x) == 'number' then return x ~= x and '"nan"' or string.format('%.2f', x):gsub('^%-0%.00$', '0.00') end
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
local function try(f, ...) local r = { pcall(f, ...) }; if r[1] then return 'ok:' .. tostring(r[2]) end; local m = tostring(r[2]); if m:find('stack index') or m:find('bad argument') or m:find('attempt to') or m:find('no matching function call') then return 'err:type' end; return 'err:' .. (m:gsub('\n.*', ''):gsub('^%[string.-%]:%d+: ', ''):gsub('0x%x+', 'ADDR')) end
local t = 0
local done = false
local function rec(f, id) local r = f(id); return r and { n = r.name, w = r.weight, v = r.value, s = tostring(r) } or 'nil' end
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if done or t < 1 then return end
  done = true
  local ok, e = pcall(function()
    out('g_types', { act = rec(types.Activator.record, 'mwg_new_activators'), book = rec(types.Book.record, 'mwg_new_books'), door = rec(types.Door.record, 'mwg_new_doors'), ing = rec(types.Ingredient.record, 'mwg_new_ingredients'), li = rec(types.Light.record, 'mwg_new_lights'), mi = rec(types.Miscellaneous.record, 'mwg_new_miscs'),
      po = rec(types.Potion.record, 'mwg_new_potions'), pr = rec(types.Probe.record, 'mwg_new_probes'), st = types.Static.record('mwg_new_statics').model, spoon = rec(types.Miscellaneous.record, 'misc_synth_spoon'), del = tostring(types.Miscellaneous.record('mwg_cpy_miscs')) })
    local s = core.magic.spells.records['synth_heal']
    out('g_magic', { c = s.cost, e = s.effects[1].id, n = #s.effects, es = tostring(s.effects[1]), nsp = core.magic.spells.records['mwg_new_spells'].effects[1].id, nse = tostring(core.magic.spells.records['mwg_new_spells'].effects[1].effect), key = types.Miscellaneous.record('misc_synth_spoon').isKey, nkey = types.Miscellaneous.record('mwg_new_miscs').isKey, cnt = #core.magic.effects.records, last = core.magic.effects.records[#core.magic.effects.records].id, ing = #types.Ingredient.record('mwg_new_ingredients').effects, ing1 = types.Ingredient.record('mwg_new_ingredients').effects[1].id, ns = core.magic.spells.records['mwg_new_spells'].cost, en = core.magic.enchantments.records['mwg_new_enchantments'].cost, ef = core.magic.effects.records['mwg_new_magiceffects'].name, wb = core.magic.effects.records['waterbreathing'].baseCost, snd = core.sound.records['mwg_new_sounds'].fileName })
    out('g_gmst', { a = core.getGMST('fJumpAcrobaticsBase'), b = core.getGMST('sMwgNew'), c = core.getGMST('fMwgNew'), d = tostring(core.getGMST('iMwgNew')) })
    local G = world.mwscript.getGlobalVariables()
    out('g_glob', { a = G.MwgLoadVar, b = G.MwgLoadFloat, c = G.timescale, d = tostring(G.MwgTmp), g = world.getGameTimeScale() })
    local o = world.createObject('mwg_new_miscs', 3)
    o:moveInto(types.Actor.inventory(world.players[1]))
    out('g_obj', { r = o.recordId, c = o.count, ty = tostring(o.type) })
  end)
  if not ok then out('step_error', tostring(e)) end
  print('RLF_LUA DONE'); core.quit()
end } }
