-- Etap 11B, blok A: sonda PLAYER przypadku controls (kamera i sterowanie z wbudowanych skryptów).
local core = require('openmw.core')
local camera = require('openmw.camera')
local input = require('openmw.input')
local self = require('openmw.self')
local util = require('openmw.util')
local storage = require('openmw.storage')
local I = require('openmw.interfaces')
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
local function r2(x) return math.floor(x * 100 + 0.5) / 100 end
local function err(f) local ok, e = pcall(f); return ok and 'ok' or tostring(e):gsub('^.-:%d+: ', '') end
local function keys(t)
  local r = {}
  for k in pairs(t) do r[#r + 1] = tostring(k) end
  table.sort(r)
  return table.concat(r, ',')
end
local t, stage, pos0, yaw0 = 0, 0, nil, nil
return { engineHandlers = { onFrame = function()
  t = t + core.getRealFrameDuration()
  if stage == 0 and t > 3 then
    stage = 1
    -- przez indeks (pairs rejestrów pomija pierwszy klucz, a kolejność rejestracji zależy od kolejności tabeli Lua)
    local acts, trig = {}, {}
    for _, k in ipairs({ 'MoveForward', 'MoveBackward', 'MoveLeft', 'MoveRight', 'Use', 'Run', 'Sneak', 'TogglePOV',
        'Zoom3rdPerson', 'SmoothMoveForward', 'SmoothMoveBackward', 'SmoothMoveLeft', 'SmoothMoveRight', 'Jump' }) do
      local a = input.actions[k]
      acts[#acts + 1] = k .. ':' .. (a and (tostring(a.type) .. '/' .. tostring(a.defaultValue) .. '/' .. a.l10n) or 'nil')
    end
    for _, k in ipairs({ 'Activate', 'AlwaysRun', 'AutoMove', 'Console', 'CycleSpellLeft', 'CycleWeaponRight', 'GameMenu',
        'Inventory', 'Journal', 'Jump', 'QuickKey1', 'QuickKey3', 'QuickKey9', 'QuickKey10', 'QuickKeysMenu', 'QuickLoad',
        'QuickSave', 'Screenshot', 'ToggleDebug', 'ToggleHUD', 'TogglePostProcessorHUD', 'ToggleSneak', 'ToggleSpell',
        'ToggleWeapon', 'Use' }) do
      local tr = input.triggers[k]
      trig[#trig + 1] = k .. ':' .. (tr and tr.name or 'nil')
    end
    local n = 0
    for _ in pairs(input.triggers) do n = n + 1 end
    trig[#trig + 1] = 'pairsCount:' .. n
    out('p_ctl_input', { actions = table.concat(acts, ','), triggers = table.concat(trig, ',') })
    local c = storage.playerSection('SettingsOMWControls')
    local tp = storage.playerSection('SettingsOMWCameraThirdPerson')
    local hb = storage.playerSection('SettingsOMWCameraHeadBobbing')
    out('p_ctl_settings', { alwaysRun = c:get('alwaysRun'), toggleSneak = c:get('toggleSneak'),
      smooth = c:get('smoothControllerMovement'), maxDistance = tp:get('maxDistance'), shoulder = tp:get('viewOverShoulder'),
      move360 = tp:get('move360'), bob = hb:get('enabled'), bobStep = hb:get('step') })
    out('p_ctl_ifaces', { camera = keys(I.Camera), controls = keys(I.Controls), gamepad = keys(I.GamepadControls),
      camVersion = I.Camera.version, ctlVersion = I.Controls.version, primary = I.Camera.getPrimaryMode(),
      base = I.Camera.getBaseThirdPersonDistance(), zoom = I.Camera.isZoomEnabled(), modeCtl = I.Camera.isModeControlEnabled(),
      bobbing = I.Camera.isHeadBobbingEnabled() })
    out('p_ctl_self', { any = self.ATTACK_TYPE.Any, thrust = self.ATTACK_TYPE.Thrust, chop = self.ATTACK_TYPE.Chop,
      enableAI = type(self.enableAI), mode = camera.getMode(), queued = tostring(camera.getQueuedMode()),
      movement = self.controls.movement, use = self.controls.use, badUse = err(function() self.controls.use = 9 end) })
    I.Controls.overrideMovementControls(true)
    pos0 = self.position
    yaw0 = self.rotation:getYaw()
    self.controls.movement = 1
    self.controls.run = false
  elseif stage == 1 and t > 5 then
    stage = 2
    local d = self.position - pos0
    local fwd = util.vector2(math.sin(yaw0), math.cos(yaw0))
    local d2 = util.vector2(d.x, d.y)
    local T = require('openmw.types')
    out('p_ctl_move', { forward = d2:length() > 50 and d2:normalize():dot(fwd) > 0.95, readMove = self.controls.movement,
      curIsWalk = math.abs(T.Actor.getCurrentSpeed(self) - T.Actor.getWalkSpeed(self)) < 0.01 })
    self.controls.movement = 0
    self.controls.sideMovement = 1
    yaw0 = self.rotation:getYaw()
    self.controls.yawChange = 0.5
  elseif stage == 2 and t > 6 then
    stage = 3
    local T = require('openmw.types')
    out('p_ctl_yaw', { delta = r2(util.normalizeAngle(self.rotation:getYaw() - yaw0)), yawChange = r2(self.controls.yawChange),
      strafeRatio = r2(T.Actor.getCurrentSpeed(self) / T.Actor.getWalkSpeed(self)) })
    self.controls.sideMovement = 0
    I.Controls.overrideMovementControls(false)
    I.Camera.disableModeControl('rlf')
    camera.setMode(camera.MODE.Static)
    camera.setStaticPosition(util.vector3(10, 20, 3000))
    camera.setYaw(0.5)
    camera.setPitch(0.2)
    camera.setProjectionOffset(util.vector2(10, -5))
  elseif stage == 3 and t > 7 then
    stage = 4
    local p = camera.getPosition()
    local m = camera.getViewTransform()
    local a = m:apply(p)
    local po = camera.getProjectionOffset()
    out('p_ctl_static', { mode = camera.getMode(), x = r2(p.x), y = r2(p.y), z = r2(p.z), yaw = r2(camera.getYaw()),
      pitch = r2(camera.getPitch()), viewAtPos = a:length() < 0.5, po = r2(po.x) .. ',' .. r2(po.y) })
    camera.setProjectionOffset(util.vector2(0, 0))
    camera.setMode(camera.MODE.ThirdPerson, true)
    out('p_ctl_static_err', { e = err(function() camera.setStaticPosition(util.vector3(0, 0, 0)) end),
      mode = camera.getMode() })
    I.Camera.enableModeControl('rlf')
    I.Camera.setBaseThirdPersonDistance(300)
  elseif stage == 4 and t > 9 then
    stage = 5
    out('p_ctl_third', { mode = camera.getMode(), primary = I.Camera.getPrimaryMode(), base = I.Camera.getBaseThirdPersonDistance(),
      target = r2(I.Camera.getTargetThirdPersonDistance()) })
    core.sendGlobalEvent('rlf_player_done', {})
  end
end } }
