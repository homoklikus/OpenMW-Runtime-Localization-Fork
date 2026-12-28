-- Sonda GLOBAL przypadku inv_stacks.
local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local util = require('openmw.util')
local pl, npc, box, held
local GIVE = { { 'misc_synth_spoon', 4 }, { 'synth_arrow', 20 }, { 'synth_dart', 6 }, { 'synth_sword', 3 }, { 'synth_shirt_cheap', 3 }, { 'synth_cmp_ring', 4 },
  { 'synth_cmp_shield', 2 }, { 'synth_cuirass', 1 } }
local EQ = { ['1'] = 'synth_cuirass', ['8'] = 'synth_shirt_cheap', ['12'] = 'synth_cmp_ring', ['13'] = 'synth_cmp_ring', ['16'] = 'synth_sword', ['17'] = 'synth_cmp_shield', ['18'] = 'synth_arrow' }
local EQ2 = { ['16'] = 'synth_dart', ['10'] = 'synth_cmp_ring' }
local function both(ev, d) pl:sendEvent(ev, d) npc:sendEvent(ev, d) end
local function dump(tag) pl:sendEvent('RlfDump', { tag = 'pl_' .. tag }) npc:sendEvent('RlfDump', { tag = 'npc_' .. tag }) end
local function find(a, id, eq)
  for _, o in ipairs(types.Actor.inventory(a):getAll()) do if o.recordId == id and (types.Actor.hasEquipped(a, o) == eq) then return o end end
end
local function content(o)
  local l, c = {}, types.Container.content(o)
  for i, x in ipairs(c:getAll()) do l[i] = x.recordId .. ':' .. x.count end
  return '"res":' .. tostring(c:isResolved()) .. ',"items":"' .. table.concat(l, ' ') .. '"'
end
local function chest() box = world.createObject('mwg_cmp_plantbox', 1) box:teleport(pl.cell, util.vector3(0, 700, 0)) end
local function scripted(n) for _, x in ipairs(types.Container.content(box):getAll()) do if x.recordId == 'mwg_cmp_scripted' and x.count == n then return x end end end
local STEPS = {
  function() pl = world.players[1]
    for _, a in ipairs(world.activeActors) do if a.recordId == 'synth_mt_none' then npc = a end end
    npc:addScript('scripts/rlfprobe/custom.lua')
    for _, a in ipairs({ pl, npc }) do for _, o in ipairs(types.Actor.inventory(a):getAll()) do o:remove() end end end,
  function() for _, a in ipairs({ pl, npc }) do for _, g in ipairs(GIVE) do world.createObject(g[1], g[2]):moveInto(types.Actor.inventory(a)) end end end,
  function() both('RlfEquip', { eq = {} }) end,
  function() dump('0_bare') end,
  function() both('RlfEquip', { eq = EQ }) end,
  function() dump('1_worn') end,
  function() for _, a in ipairs({ pl, npc }) do find(a, 'synth_shirt_cheap', true):remove(1) find(a, 'synth_sword', false):remove(1) end end,
  function() dump('2_removed') end,
  function() for _, a in ipairs({ pl, npc }) do find(a, 'synth_cmp_ring', true):remove(1) end end,
  function() dump('2b_ring') end,
  function() both('RlfEquip', { eq = EQ2 }) end,
  function() dump('3_swap') end,
  function() for _, a in ipairs({ pl, npc }) do find(a, 'synth_cmp_ring', false):remove(1) end end,
  function() dump('4_ring') end,
  function() both('RlfEquip', { eq = {} }) end,
  function() dump('5_bare') end,
  function() chest() end,
  function() print('RLF_LUA c0 {' .. content(box) .. '}') types.Container.content(box):getAll()[1]:remove(1) print('RLF_LUA c0b {' .. content(box) .. '}') end,
  function() print('RLF_LUA c1_remove {' .. content(box) .. '}') types.Container.content(box):getAll()[1]:remove(1) end,
  function() print('RLF_LUA c2_again {' .. content(box) .. '}') box:remove() chest() end,
  function() types.Container.content(box):find('misc_synth_spoon'):moveInto(types.Actor.inventory(npc)) end,
  function() print('RLF_LUA c3_move {' .. content(box) .. ',"npc":' .. types.Actor.inventory(npc):countOf('misc_synth_spoon') .. '}') box:remove() chest() end,
  function() held = types.Container.content(box):find('misc_synth_spoon'):split(1) end,
  function() print('RLF_LUA c4_split {' .. content(box) .. ',"held":' .. held.count .. '}') box:remove() chest() end,
  function() types.Container.content(box):find('misc_synth_spoon'):teleport(pl.cell, util.vector3(50, 700, 0)) end,
  function()
    local n = 0
    for _, o in ipairs(pl.cell:getAll(types.Miscellaneous)) do if o.recordId == 'misc_synth_spoon' then n = n + o.count end end
    print('RLF_LUA c5_tele {' .. content(box) .. ',"ground":' .. n .. '}') box:remove() chest() end,
  function() world.createObject('misc_synth_spoon', 2):moveInto(types.Container.content(box)) end,
  function() print('RLF_LUA c6_add {' .. content(box) .. '}') box:remove() chest() end,
  function() for i = 1, 3 do world.createObject('mwg_cmp_scripted', i):moveInto(types.Container.content(box)) end end,
  function() print('RLF_LUA c7_scripted {' .. content(box) .. '}') scripted(2):remove() end,
  function() print('RLF_LUA c8_removed {' .. content(box) .. '}') scripted(3):remove(1) end,
  function() print('RLF_LUA c9_part {' .. content(box) .. '}') scripted(1):moveInto(types.Actor.inventory(npc)) end,
  function() print('RLF_LUA c10_move {' .. content(box) .. ',"npc":' .. types.Actor.inventory(npc):countOf('mwg_cmp_scripted') .. '}') end,
  function() print('RLF_LUA DONE') core.quit() end,
}
local last, k = core.getRealTime(), 1
return {
  engineHandlers = { onUpdate = function()
    if STEPS[k] and core.getRealTime() > last + 0.6 then last = core.getRealTime() k = k + 1 STEPS[k - 1]() end
  end },
  eventHandlers = { RlfOut = function(d)
    print('RLF_LUA ' .. d.tag .. ' {"list":"' .. d.list .. '","eq":"' .. d.eq .. '","fa":' .. d.fa .. ',"co":' .. d.co .. '}')
  end },
}
