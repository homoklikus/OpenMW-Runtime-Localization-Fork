-- Etap 11B: sonda PLAYER – całe openmw.camera (tryby, kąty, przesunięcia, odległości, pole widzenia, rzuty).
local camera = require('openmw.camera')
local util = require('openmw.util')
local self = require('openmw.self')
local core = require('openmw.core')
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
local function v3(v) return { v.x, v.y, v.z } end
local function v2(v) return { v.x, v.y } end
local M = camera.MODE
local step, wait = 0, 0
local steps = {
  function()
    out('cam_base', { mode = camera.getMode(), queued = tostring(camera.getQueuedMode()), baseFov = camera.getBaseFieldOfView(),
      fov = camera.getFieldOfView(), view = camera.getViewDistance() - camera.getBaseViewDistance(),
      fpo = v3(camera.getFirstPersonOffset()), focal = v2(camera.getFocalPreferredOffset()),
      speed = camera.getFocalTransitionSpeed(), extra = { camera.getExtraPitch(), camera.getExtraYaw(), camera.getExtraRoll() },
      roll = camera.getRoll(), proj = v2(camera.getProjectionOffset()), coll = camera.getCollisionType(), str = tostring(camera.getPosition()) ~= nil })
    camera.setMode(M.FirstPerson, true)
  end,
  function()
    local rel = camera.getPosition() - self.position
    out('cam_first', { mode = camera.getMode(), dist = camera.getThirdPersonDistance(), relx = rel.x, swayY = rel.y < -1 and rel.y > -8, z = math.floor(rel.z / 2 + 0.5),
      tracked = (camera.getPosition() - camera.getTrackedPosition()):length() < 1, dx = tostring(camera.getQueuedMode()) })
    camera.setPitch(0.3); camera.setYaw(1.2); camera.setRoll(0.1)
    out('cam_set', { p = camera.getPitch(), y = camera.getYaw(), r = camera.getRoll() })
    camera.setExtraPitch(0.05); camera.setExtraYaw(-0.07); camera.setExtraRoll(0.02)
    out('cam_extra', { camera.getExtraPitch(), camera.getExtraYaw(), camera.getExtraRoll(), p = camera.getPitch(), y = camera.getYaw() })
    camera.setFirstPersonOffset(util.vector3(1, 2, 3))
    out('cam_fpo', v3(camera.getFirstPersonOffset()))
  end,
  function()
    camera.setFirstPersonOffset(util.vector3(0, 0, 0))
    camera.setExtraPitch(0); camera.setExtraYaw(0); camera.setExtraRoll(0); camera.setRoll(0)
    camera.setPitch(5)
    out('cam_clamp', { p = camera.getPitch() })
    camera.setPitch(-5); out('cam_clamp2', { p = camera.getPitch() })
    camera.setYaw(7); out('cam_wrap', { y = camera.getYaw() })
    camera.setPitch(0); camera.setYaw(0)
    out('cam_errs', { nan = try(camera.setPitch, 0/0), str = try(camera.setYaw, 'x'), fov = try(camera.setFieldOfView, 1/0),
      static = try(camera.setStaticPosition, util.vector3(1, 2, 3)), mode = try(camera.setMode, 'x'), badvec = try(camera.setProjectionOffset, 3) })
    camera.setFocalPreferredOffset(util.vector2(30, -10)); camera.setFocalTransitionSpeed(2.5)
    out('cam_focal', { v2(camera.getFocalPreferredOffset()), camera.getFocalTransitionSpeed() })
    camera.setFieldOfView(1.0)
    out('cam_fov', { f = camera.getFieldOfView(), b = camera.getBaseFieldOfView() })
    camera.setViewDistance(3000)
    out('cam_view', { v = camera.getViewDistance(), bn = camera.getBaseViewDistance() > 0 })
    camera.setMode(M.Static)
    out('cam_static_q', { m = camera.getMode(), q = tostring(camera.getQueuedMode()) })
  end,
  function()
    camera.setStaticPosition(util.vector3(100, 50, 200)); camera.setPitch(0.2); camera.setYaw(0.5); camera.setRoll(0)
  end,
  function()
    local vt = camera.getViewTransform()
    out('cam_static', { m = camera.getMode(), pos = v3(camera.getPosition()), p = camera.getPitch(), y = camera.getYaw(),
      vt0 = v3(vt:apply(util.vector3(0, 0, 0))), vt1 = v3(vt:apply(util.vector3(100, 500, 200))) })
    out('cam_v2w', { c = v3(camera.viewportToWorldVector(util.vector2(0.5, 0.5))), tl = v3(camera.viewportToWorldVector(util.vector2(0, 0))),
      br = v3(camera.viewportToWorldVector(util.vector2(1, 1))) })
    local d = camera.viewportToWorldVector(util.vector2(0.25, 0.75))
    local w = camera.worldToViewportVector(camera.getPosition() + d * 300)
    out('cam_w2v', { wx = w.x, wy = w.y, wz = math.floor(w.z * 10 + 0.5) / 10, back = v2(camera.worldToViewportVector(camera.getPosition() - d * 300)) })
    camera.setProjectionOffset(util.vector2(0.1, -0.2))
  end,
  function()
    out('cam_proj', { o = v2(camera.getProjectionOffset()), w = v3(camera.worldToViewportVector(camera.getPosition() + camera.viewportToWorldVector(util.vector2(0.5, 0.5)) * 300)) })
    camera.setProjectionOffset(util.vector2(0, 0))
    camera.setFieldOfView(camera.getBaseFieldOfView()); camera.setViewDistance(camera.getBaseViewDistance())
    camera.setMode(M.ThirdPerson, true)
    out('cam_third_q', { m = camera.getMode(), q = tostring(camera.getQueuedMode()) })
    camera.setPreferredThirdPersonDistance(120)
    camera.setFocalPreferredOffset(util.vector2(0, 0))
    camera.setPitch(0); camera.setYaw(0)
    camera.instantTransition()
  end,
  function() end,
  function()
    local d = camera.getPosition() - camera.getTrackedPosition()
    out('cam_third', { m = camera.getMode(), dist = camera.getThirdPersonDistance(), len = d:length(), dir = v3(d:normalize()) })
    camera.setPreferredThirdPersonDistance(60)
  end,
  function()
    out('cam_third2', { dist = camera.getThirdPersonDistance() })
    out('cam_calls', { a = try(camera.allowCharacterDeferredRotation, false), b = try(camera.allowCharacterDeferredRotation, true),
      c = try(camera.showCrosshair, false), d = try(camera.showCrosshair, true), e = try(camera.showCrosshair), ro = try(function() camera.x = 1 end),
      noMode = try(function() return M.Nope end) })
    camera.setMode(M.Preview)
  end,
  function() out('cam_preview', { m = camera.getMode() }); camera.setMode(M.Vanity) end,
  function() out('cam_vanity', { m = camera.getMode() }); camera.setMode(M.FirstPerson) end,
  function() out('cam_back', { m = camera.getMode() }); print('RLF_LUA DONE'); core.quit() end,
}
local t = 0
return { engineHandlers = { onFrame = function(dt)
  t = t + core.getRealFrameDuration()
  if t < 2 or step >= #steps then return end
  wait = wait + core.getRealFrameDuration()
  if wait < 0.6 then return end
  wait = 0; step = step + 1
  steps[step]()
end } }
