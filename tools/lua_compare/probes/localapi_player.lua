-- Etap 11B: sonda PLAYER – ambient, animation, debug, input, nearby, postprocessing, self, ui (warstwy, konsola, strony
-- ustawień): funkcje bez wcześniejszego porównania z OpenMW 0.51 – wartości, kolejkowanie i komunikaty błędów.
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local self = require('openmw.self')
local ambient = require('openmw.ambient')
local anim = require('openmw.animation')
local debug = require('openmw.debug')
local input = require('openmw.input')
local nearby = require('openmw.nearby')
local postprocessing = require('openmw.postprocessing')
local ui = require('openmw.ui')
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
local function v3(v) return v and { v.x, v.y, v.z } or 'nil' end
local npc
-- punkt siatki nawigacji płyty 200 × 200 (góra z = 20): wysokość różni się w obrębie jednego woksela recast (6,8 j.)
local function onFloor(v, exact)
  if not v then return 'nil' end
  return { x = exact and v.x or math.abs(v.x - 3000) < 101, y = exact and v.y or math.abs(v.y - 3000) < 101, z = v.z > 13 and v.z < 34 }
end
local GR = { 'idle', 'idle2', 'idle3', 'idle9', 'idlesneak', 'walkforward', 'runforward', 'jump', 'handtohand', 'death1', 'hit1', 'spellcast', 'nope', 'IDLE', 'mwgtest', 'MWGTest' }
local step = 0
local shader
local steps = {
  function()
    for _, a in ipairs(nearby.actors) do if a.recordId == 'synth_mt_r1' then npc = a end end
    out('n_lists', { players = #nearby.players, p1 = nearby.players[1] == self.object, act = #nearby.actors, str = tostring(nearby.players), pid = nearby.players[1].id, pstr = tostring(nearby.players[1]), door = #nearby.doors, cont = #nearby.containers, items = #nearby.items, acti = #nearby.activators })
    local id = core.getFormId('mwg_luacmp.esm', 1)
    local o = nearby.getObjectByFormId(id)
    out('n_formid', { rec = o.recordId, v = o:isValid(), bad = try(nearby.getObjectByFormId, 'synth_mt_r1'), miss = try(function() return nearby.getObjectByFormId(core.getFormId('mwg_luacmp.esm', 9999)):isValid() end), num = try(nearby.getObjectByFormId, 5) })
    local st, path = nearby.findPath(self.position, self.position + util.vector3(100, 0, 0))
    out('n_path', { st = st, n = #path, badcp = try(nearby.findPath, self.position, self.position, { checkpoints = { [2] = util.vector3(0, 0, 0) } }), badarg = try(nearby.findPath, 1, 2), far = (nearby.findPath(self.position + util.vector3(5000, 0, 0), self.position)), far2 = (nearby.findPath(self.position, self.position + util.vector3(5000, 0, 0))), cp = (nearby.findPath(self.position, self.position + util.vector3(20, 0, 0), { checkpoints = { self.position + util.vector3(0, 9000, 0) } })),
      ac = (nearby.findPath(self.position, self.position + util.vector3(20, 0, 0), { areaCosts = { ground = 2, water = 3, door = 4, pathgrid = 5 }, destinationTolerance = 5, agentBounds = types.Actor.getPathfindingAgentBounds(self) })),
      nomesh = (nearby.findPath(self.position, self.position, { agentBounds = { halfExtents = util.vector3(1, 1, 1) } })), swim = (nearby.findPath(self.position, self.position, { includeFlags = nearby.NAVIGATOR_FLAGS.Swim })) })
    out('n_nav', { r = onFloor(nearby.findRandomPointAroundCircle(self.position, 100)), nn = onFloor(nearby.findNearestNavMeshPosition(self.position), true), far = tostring(nearby.findRandomPointAroundCircle(self.position + util.vector3(0, 0, 5000), 100)), farn = tostring(nearby.findNearestNavMeshPosition(self.position, { searchAreaHalfExtents = util.vector3(1, 1, 1) })),
      farn2 = tostring(nearby.findNearestNavMeshPosition(self.position + util.vector3(5000, 0, 0), { searchAreaHalfExtents = util.vector3(100, 100, 100) })), bad = try(nearby.findRandomPointAroundCircle, self.position), bad2 = try(nearby.findNearestNavMeshPosition, 'x') })
    out('s_self', { act = self:isActive(), str = (tostring(self):gsub('0x%x+', 'A')), ty = tostring(self.type), obj = self.object == nearby.players[1], ctl = type(self.controls) })
  end,
  function()
    local P = 'Sound/Fx/mwg_tone.wav'
    ambient.playSoundFile(P, { loop = true })
    out('a_file', { on = ambient.isSoundFilePlaying(P), case = ambient.isSoundFilePlaying('sound\\fx\\MWG_TONE.wav') })
    ambient.stopSoundFile('sound/fx/MWG_tone.wav')
    out('a_stop', { on = ambient.isSoundFilePlaying(P), stopNone = try(ambient.stopSoundFile, 'nope.wav'), bad = try(ambient.stopSoundFile, {}) })
    ambient.say(P)
    out('a_say', { on = ambient.isSayActive(), badArg = try(ambient.say, nil), text = try(ambient.say, P, 'hello') })
    ambient.stopSay()
    out('a_stopsay', { on = ambient.isSayActive() })
  end,
  function()
    local P, S = 'sound/fx/mwg_tone.wav', core.sound
    S.playSoundFile3d(P, self, { loop = true }); S.playSound3d('menu click', self, { loop = true })
    out('a_3d', { f = S.isSoundFilePlaying(P, self), s = S.isSoundPlaying('Menu Click', self), on = S.isEnabled(), npc = S.isSoundFilePlaying(P, npc), rec = S.records['menu click'].id })
    S.stopSoundFile3d(P, self); S.stopSound3d('menu click', self)
    out('a_3dstop', { f = S.isSoundFilePlaying(P, self), s = S.isSoundPlaying('menu click', self) })
    S.say(P, self); out('a_3dsay', { on = S.isSayActive(self), npc = S.isSayActive(npc), badf = try(S.playSoundFile3d, P, npc), badst = try(S.stopSay, npc) })
    S.stopSay(self); out('a_3dsay2', { on = S.isSayActive(self) })
  end,
  function()
    out('d_init', { god = debug.isGodMode(), ai = debug.isAIEnabled(), col = debug.isCollisionEnabled(), scr = debug.isMWScriptEnabled() })
    debug.toggleGodMode(); debug.toggleAI(); debug.toggleCollision(); debug.toggleMWScript()
    out('d_on', { god = debug.isGodMode(), ai = debug.isAIEnabled(), col = debug.isCollisionEnabled(), scr = debug.isMWScriptEnabled() })
    debug.toggleGodMode(); debug.toggleAI(); debug.toggleCollision(); debug.toggleMWScript()
    out('d_off', { god = debug.isGodMode(), ai = debug.isAIEnabled(), col = debug.isCollisionEnabled(), scr = debug.isMWScriptEnabled() })
    out('d_modes', { rm = try(debug.toggleRenderMode, debug.RENDER_MODE.Water), rm2 = try(debug.toggleRenderMode, debug.RENDER_MODE.Water), rmbad = try(debug.toggleRenderMode, 'x'), nm = try(debug.setNavMeshRenderMode, debug.NAV_MESH_RENDER_MODE.UpdateFrequency),
      nm2 = try(debug.setNavMeshRenderMode, debug.NAV_MESH_RENDER_MODE.AreaType), nmbad = try(debug.setNavMeshRenderMode, 'x'), nmbad3 = try(debug.setNavMeshRenderMode), hot = try(debug.setShaderHotReloadEnabled, true), hot2 = try(debug.setShaderHotReloadEnabled, false), hotbad = try(debug.setShaderHotReloadEnabled), trig = try(debug.triggerShaderReload) })
  end,
  function()
    out('i_state', { idle = type(input.isIdle()), act = input.isActionPressed(input.ACTION.Jump), key = input.isKeyPressed(input.KEY.A), keyBig = input.isKeyPressed(5000), keyNeg = input.isKeyPressed(-1), pad = input.isControllerButtonPressed(input.CONTROLLER_BUTTON.A),
      sh = input.isShiftPressed(), ct = input.isCtrlPressed(), al = input.isAltPressed(), su = input.isSuperPressed(), mb = input.isMouseButtonPressed(1), mb3 = input.isMouseButtonPressed(3), mx = input.getMouseMoveX(), my = input.getMouseMoveY(),
      ax = input.getAxisValue(input.CONTROLLER_AXIS.LeftX), axm = input.getAxisValue(input.CONTROLLER_AXIS.MoveForwardBackward), axl = input.getAxisValue(input.CONTROLLER_AXIS.LookLeftRight), tr = input.getAxisValue(input.CONTROLLER_AXIS.TriggerLeft) })
    out('i_err', { act = try(input.isActionPressed, 'x'), key = try(input.isKeyPressed), mb = try(input.isMouseButtonPressed), ax = try(input.getAxisValue, 'x'), sw = try(input.getControlSwitch, 'nope'), sws = try(input.setControlSwitch, 'nope', true), swt = try(input.setControlSwitch, 'playerjumping') })
    local r = {}
    for k, v in pairs(input.CONTROL_SWITCH) do
      input.setControlSwitch(v, false); r[k] = { input.getControlSwitch(v), types.Player.getControlSwitch(self, v) }
      input.setControlSwitch(v, true); r[k][3] = input.getControlSwitch(v)
    end
    out('i_switch', r)
    out('i_names', { a = input.getKeyName(input.KEY.A), sp = input.getKeyName(input.KEY.Space), ent = input.getKeyName(input.KEY.Enter), np = input.getKeyName(input.KEY.NP_Plus), big = input.getKeyName(4000) })
  end,
  function()
    local L = {}
    for i, l in ipairs(ui.layers) do L[i] = l.name .. '|' .. tostring(l) end
    local L2 = 0; for _ in pairs(ui.layers) do L2 = L2 + 1 end
    out('u_layers', { l = L, n = #ui.layers, n2 = L2, hud = ui.layers.indexOf('HUD'), no = tostring(ui.layers.indexOf('nope')), sz = { ui.layers[1].size.x, ui.layers[1].size.y }, one = ui.layers[1].name, bad = try(ui.layers.indexOf) })
    ui.layers.insertAfter('HUD', 'MwgAfter', { interactive = false })
    ui.layers.insertBefore('HUD', 'MwgBefore')
    out('u_ins0', { n = #ui.layers, a = tostring(ui.layers.indexOf('MwgAfter')) })
    local C = {}
    for _, k in ipairs({ 'Default', 'Error', 'Success', 'Info' }) do C[k] = ui.CONSOLE_COLOR[k]:asHex() end
    out('u_console', { c = C, strict = try(function() return ui.CONSOLE_COLOR.Nope end), pr = try(ui.printToConsole, 'hello', ui.CONSOLE_COLOR.Info), prbad = try(ui.printToConsole, 'hello'), prbad2 = try(ui.printToConsole, 'x', 'red'), obj = try(ui.setConsoleSelectedObject, npc), objn = try(ui.setConsoleSelectedObject),
      objbad = try(ui.setConsoleSelectedObject, 5), mode = ui._getMenuTransparency() })
    ui.setConsoleMode('Lua[mwg]')
    out('u_reg', { nokey = try(ui.registerSettingsPage, {}), nokey2 = try(ui.registerSettingsPage), rm = try(ui.removeSettingsPage, {}) })
    out('u_misc', { txt = try(ui.texture, {}), txt2 = try(function() return type(ui.texture({ path = 'icons/k/attribute_luck.dds', size = util.vector2(1, 1) })) end), sz = { ui.screenSize().x > 0, ui.screenSize().y > 0 }, msg = try(ui.showMessage), msg2 = try(ui.showMessage, 'x', { showInDialogue = false }) })
  end,
  function()
    local L = {}
    for i, l in ipairs(ui.layers) do L[i] = l.name end
    out('u_ins1', { l = L, before = try(ui.layers.insertBefore, 'nope', 'X'), oob = try(function() return ui.layers[99].name end) })
    out('g_has', { p = anim.hasAnimation(self), n = anim.hasAnimation(npc), c = anim.hasAnimation(nearby.containers[1]), bad = try(anim.hasAnimation, 1), noanim = try(anim.isPlaying, nearby.containers[1], 'idle') })
    local g, gn = {}, {}
    for _, k in ipairs(GR) do g[k] = anim.hasGroup(self, k); gn[k] = anim.hasGroup(npc, k) end
    out('g_groups', { p = g, n = gn })
    local b = {}
    for _, k in ipairs({ 'Bip01', 'bip01 spine', 'Bip01 Head', 'Nope', 'Weapon Bone', 'Camera' }) do b[k] = anim.hasBone(npc, k) end
    out('g_bones', b)
    out('g_none', { pl = anim.isPlaying(self, 'nope'), lo = anim.isLoopingAnimation(self, 'nope'), idl = anim.isLoopingAnimation(self, 'idle'), walk = anim.isLoopingAnimation(self, 'walkforward'), comp = tostring(anim.getCompletion(self, 'nope')), lc = tostring(anim.getLoopCount(self, 'nope')), sp = tostring(anim.getSpeed(self, 'nope')),
      cur = tostring(anim.getCurrentTime(self, 'nope')), key = tostring(anim.getTextKeyTime(self, 'nope: start')), badgrp = try(anim.getActiveGroup, self, 7), cancel = try(anim.cancel, npc, 'idle'), cancelnone = try(anim.cancel, self, 'nope'), sel = try(anim.setSpeed, self, 'idle', 0/0), sel2 = try(anim.setLoopingEnabled, self, 'nope', true) })
    local ag = {}
    for k, v in pairs(anim.BONE_GROUP) do ag[k] = anim.getActiveGroup(npc, v) end
    out('g_active_npc', ag)
    local function st(o, g) local c, t = anim.getCompletion(o, g), anim.getCurrentTime(o, g); return { pl = anim.isPlaying(o, g), comp = c and c >= 0 and c <= 1, t = t and t >= 0 and t <= 2, lc = (anim.getLoopCount(o, g) or 0) > 4294960000, sp = tostring(anim.getSpeed(o, g)) } end
    out('g_idle', { npc = st(npc, 'idle'), pl = st(self, 'idle'), up = st(npc, 'Idle') })
    anim.setSpeed(self, 'idle', 2); out('g_idle_speed', { sp = anim.getSpeed(self, 'idle') }); anim.setSpeed(self, 'idle', 1)
    anim.playBlended(self, 'MWGTest', { priority = anim.PRIORITY.Scripted, speed = 0, startPoint = 0.5, loops = 4, autoDisable = false })
    out('g_play', { pl = anim.isPlaying(self, 'mwgtest'), plu = anim.isPlaying(self, 'MWGTest'), comp = anim.getCompletion(self, 'mwgtest'), lc = anim.getLoopCount(self, 'mwgtest'), sp = anim.getSpeed(self, 'mwgtest'), lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody), arm = anim.getActiveGroup(self, anim.BONE_GROUP.LeftArm) })
    anim.setSpeed(self, 'mwgtest', 0.25)
    out('g_speed', { sp = anim.getSpeed(self, 'mwgtest') })
    anim.setSpeed(self, 'mwgtest', 0)
    out('g_opts', { badp = try(anim.playBlended, self, 'idle', { priority = { [9] = 1 } }), badp2 = try(anim.playBlended, self, 'idle', { priority = { a = 1 } }), noopt = try(anim.playBlended, self, 'idle'), other = try(anim.playBlended, npc, 'idle', {}) })
  end,
  function()
    out('g_hold', { pl = anim.isPlaying(self, 'mwgtest'), comp = anim.getCompletion(self, 'mwgtest'), lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody) })
    anim.playBlended(self, 'mwgtest', { priority = { [anim.BONE_GROUP.LeftArm] = anim.PRIORITY.Scripted }, blendMask = anim.BLEND_MASK.LeftArm, speed = 0, startKey = 'start', stopKey = 'stop', autoDisable = false })
    local ag2 = {}; for k, v in pairs(anim.BONE_GROUP) do ag2[k] = anim.getActiveGroup(self, v) end; out('g_active_self', ag2)
    out('g_mask', { arm = anim.getActiveGroup(self, anim.BONE_GROUP.LeftArm), rarm = anim.getActiveGroup(self, anim.BONE_GROUP.RightArm), lc = tostring(anim.getLoopCount(self, 'mwgtest')) })
    anim.cancel(self, 'mwgtest'); anim.cancel(self, 'mwgtest')
    out('g_cancel', { pl = anim.isPlaying(self, 'mwgtest'), comp = tostring(anim.getCompletion(self, 'mwgtest')), arm = anim.getActiveGroup(self, anim.BONE_GROUP.LeftArm) ~= 'mwgtest' })
    out('p_err', { miss = try(postprocessing.load, 'nope_shader'), bad = try(postprocessing.load), chain = #postprocessing.getChain() })
    local ok, s = pcall(postprocessing.load, 'adjustments')
    out('p_load', { ok = ok, err = ok and '' or tostring(s) })
    if ok then
      shader = s
      out('p_sh', { str = tostring(s), n = s.name, a = s.author, d = s.description, v = s.version, en = s:isEnabled() })
      s:enable()
      out('p_en0', { en = s:isEnabled(), n = #postprocessing.getChain() })
      out('p_set', { f = try(s.setFloat, s, 'gamma', 1.1), fbad = try(s.setFloat, s, 'gamma', 'x'), b = try(s.setBool, s, 'nope', true), i = try(s.setInt, s, 'nope', 1), v2 = try(s.setVector2, s, 'nope', util.vector2(1, 1)), v3 = try(s.setVector3, s, 'nope', util.vector3(1, 1, 1)), v4 = try(s.setVector4, s, 'nope', util.vector4(1, 1, 1, 1)),
        v3bad = try(s.setVector3, s, 'nope', 1), arr = try(s.setFloatArray, s, 'nope', { 1 }), arr1 = try(s.setFloatArray, s, 'gamma', { 1, 2, 3 }), ia = try(s.setIntArray, s, 'nope', { 1 }), va2 = try(s.setVector2Array, s, 'nope', {}), va3 = try(s.setVector3Array, s, 'nope', {}), va4 = try(s.setVector4Array, s, 'nope', {}) })
    end
  end,
  function()
    out('u_mode', { m = ui.getConsoleMode and ui.getConsoleMode() or 'nil' })
    ui.setConsoleMode('')
    if shader then
      local C = {}
      for i, c in ipairs(postprocessing.getChain()) do C[i] = tostring(c) end
      out('p_chain', { c = C, en = shader:isEnabled() })
      shader:disable()
      out('p_dis0', { en = shader:isEnabled() })
    end
  end,
  function()
    local A = types.Actor
    local eq = A.getEquipment(npc)
    local n, item = 0, nil
    for _, o in pairs(eq) do n = n + 1; item = item or o end
    out('t_eq', { n = n > 0, has = item and A.hasEquipped(npc, item), other = item and A.hasEquipped(self, item), sel = tostring(A.getSelectedEnchantedItem(self)), nosel = try(A.setSelectedEnchantedItem, npc, nil), selbad = try(A.setSelectedEnchantedItem, self, 5) })
    out('t_stance', { s0 = A.getStance(self), st = A.STANCE.Weapon, set = try(A.setStance, self, A.STANCE.Weapon), s1 = A.getStance(self), bad = try(A.setStance, self, 7), other = try(A.setStance, npc, 1), sp = try(A.setStance, self, A.STANCE.Spell), s2 = A.getStance(self), back = try(A.setStance, self, A.STANCE.Nothing) , s3 = A.getStance(self) })
    out('t_misc', { dead = A.isDeathFinished(self), rng = A.isInActorsProcessingRange(self), npcr = A.isInActorsProcessingRange(npc), mv = A.canMove(self), rs = try(types.Item.isRestocking, npc), itr = item and types.Item.isRestocking(item), carr = item and types.Item.isCarriable(item) })
  end,
  function()
    out('p_dis1', { en = shader and shader:isEnabled(), n = #postprocessing.getChain() })
    out('c_rfd', { t = type(core.getRealFrameDuration()), pos = core.getRealFrameDuration() > 0, st = core.getSimulationTimeScale(), w = core.isWorldPaused(), snd = type(core.sound.isEnabled()) })
    out('c_local', { ev = try(core.sendGlobalEvent, 'X', { 1 }), evbad = try(core.sendGlobalEvent), addS = tostring(self.object.addScript), rem = tostring(self.object.remove), tele = tostring(self.object.teleport), pcs = try(function() npc:sendEvent('x') end), snd = try(core.sound.playSound3d, 'nope', npc), stop = try(core.sound.stopSound3d, 'nope', self), sel = try(core.sound.isSoundPlaying, 'nope', npc),
      say = try(core.sound.say, 'a.wav', npc), sound = try(core.sound.playSoundFile3d, 'a.wav', 5) })
    print('RLF_LUA DONE'); core.quit()
  end,
}
local t = 0
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if t < 2 or step >= #steps then return end
  t = 1.5; step = step + 1
  local ok, e = pcall(steps[step])
  if not ok then out('step_error_' .. step, tostring(e)) end
end } }
