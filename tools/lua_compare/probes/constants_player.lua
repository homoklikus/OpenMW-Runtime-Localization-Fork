-- Etap 11B, blok D: sonda PLAYER – tabele stałych API kontekstu lokalnego/gracza.
local core = require('openmw.core')
local input = require('openmw.input')
local camera = require('openmw.camera')
local self = require('openmw.self')
local animation = require('openmw.animation')
local nearby = require('openmw.nearby')
local debug = require('openmw.debug')
local function enc(v, depth)
  depth = depth or 0
  if type(v) == 'table' or type(v) == 'userdata' then
    if depth > 3 then return '"<deep>"' end
    local ok, it = pcall(function()
      local keys, vals = {}, {}
      for k, x in pairs(v) do keys[#keys + 1] = k; vals[k] = x end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      local parts = {}
      for _, k in ipairs(keys) do parts[#parts + 1] = string.format('%q:%s', tostring(k), enc(vals[k], depth + 1)) end
      return '{' .. table.concat(parts, ',') .. '}'
    end)
    if ok then return it end
    return '"<' .. type(v) .. '>"'
  elseif type(v) == 'string' then return string.format('%q', v)
  elseif type(v) == 'number' then return string.format('%.4f', v)
  elseif type(v) == 'boolean' then return tostring(v)
  elseif v == nil then return 'null' end
  return '"<' .. type(v) .. '>"'
end
local function dump(kind, getter)
  local ok, v = pcall(getter)
  print('RLF_LUA ' .. kind .. ' ' .. (ok and enc(v) or '"error"'))
end

local t, done = 0, false
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      if done or t < 2 then return end
      done = true
      dump('c_in_action', function() return input.ACTION end)
      dump('c_in_atype', function() return input.ACTION_TYPE end)
      dump('c_in_axis', function() return input.CONTROLLER_AXIS end)
      dump('c_in_button', function() return input.CONTROLLER_BUTTON end)
      dump('c_in_switch', function() return input.CONTROL_SWITCH end)
      dump('c_in_key', function() return input.KEY end)
      dump('c_cam_mode', function() return camera.MODE end)
      dump('c_self_attack', function() return self.ATTACK_TYPE end)
      dump('c_anim_prio', function() return animation.PRIORITY end)
      dump('c_anim_bone', function() return animation.BONE_GROUP end)
      dump('c_anim_blend', function() return animation.BLEND_MASK end)
      dump('c_near_ctype', function() return nearby.COLLISION_TYPE end)
      dump('c_near_shape', function() return nearby.COLLISION_SHAPE_TYPE end)
      dump('c_near_status', function() return nearby.FIND_PATH_STATUS end)
      dump('c_near_flags', function() return nearby.NAVIGATOR_FLAGS end)
      dump('c_dbg_render', function() return debug.RENDER_MODE end)
      dump('c_dbg_nav', function() return debug.NAV_MESH_RENDER_MODE end)
      print('RLF_LUA DONE')
      core.quit()
    end,
  },
}
