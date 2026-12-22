-- Etap 11B, blok C: sonda PLAYER przypadku world – castRenderingRay w onFrame, granice agenta, findPath.
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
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
local t, stage = 0, 0
local function ray(from, to)
  local r = nearby.castRenderingRay(from, to)
  return { hit = r.hit, z = r.hitPos and math.floor(r.hitPos.z + 0.5), nz = r.hitNormal and math.floor(r.hitNormal.z * 100 + 0.5),
    obj = r.hitObject and r.hitObject.recordId or 'nil' }
end
local function bounds()
  local b = types.Actor.getPathfindingAgentBounds(self)
  return { shape = b.shapeType, x = math.floor(b.halfExtents.x * 10 + 0.5), y = math.floor(b.halfExtents.y * 10 + 0.5),
    z = math.floor(b.halfExtents.z * 10 + 0.5) }
end
local odd = { agentBounds = { shapeType = nearby.COLLISION_SHAPE_TYPE.Cylinder, halfExtents = util.vector3(150, 150, 150) } }
return {
  engineHandlers = {
    onFrame = function(dt)
      t = t + dt
      if stage == 0 and t > 1.5 then
        stage = 1
        local ok, err = pcall(function() return nearby.castRenderingRay(self.position, self.position) end)
        out('p_w_ray', { floor = ray(util.vector3(3000, 3000, 500), util.vector3(3000, 3000, -500)),
          water = ray(util.vector3(3000, -3000, 500), util.vector3(3000, -3000, -1500)), inFrame = ok })
        out('p_w_bounds_int', bounds())
        out('p_w_path_int', { odd = (nearby.findPath(self.position, self.position + util.vector3(100, 0, 0), odd)) })
        -- castNavigationRay (dtNavMeshQuery::raycast): krótki odcinek – koniec; daleki cel – brzeg siatki podłogi
        local function r10(v) return v and (math.floor(v.x / 10 + 0.5) .. ',' .. math.floor(v.y / 10 + 0.5)) or 'nil' end
        local p0 = self.position
        out('p_w_navray', { short = r10(nearby.castNavigationRay(p0, p0 + util.vector3(50, 30, 0))),
          far = r10(nearby.castNavigationRay(p0, p0 + util.vector3(100000, 0, 0))),
          odd = tostring(nearby.castNavigationRay(p0, p0 + util.vector3(50, 0, 0), odd)), p0 = r10(p0) })
      elseif stage == 1 and t > 4.5 then
        stage = 2
        out('p_w_bounds_ext', bounds())
        out('p_w_path_ext', { odd = (nearby.findPath(self.position, self.position + util.vector3(100, 0, 0), odd)) })
      end
    end,
  },
  eventHandlers = {},
}
