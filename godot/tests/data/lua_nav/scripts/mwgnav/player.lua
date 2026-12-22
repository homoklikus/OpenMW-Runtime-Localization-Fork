-- Etap 11B blok C (test_lua_nav): castRenderingRay w onFrame (przetwarzanie wejścia) na żądanie testu.
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local util = require('openmw.util')
local async = require('openmw.async')
local pending = nil
local function v(t) return util.vector3(t[1], t[2], t[3]) end

local function fmt(r)
    return string.format('%s %s %s %s', tostring(r.hit),
        r.hitPos and string.format('%.1f,%.1f,%.1f', r.hitPos.x, r.hitPos.y, r.hitPos.z) or 'nil',
        r.hitNormal and string.format('%.2f', r.hitNormal.z) or 'nil',
        r.hitObject and (r.hitObject == self.object and 'self' or r.hitObject.id) or 'nil')
end

return {
    engineHandlers = {
        onFrame = function()
            if pending == nil then return end
            local d = pending
            pending = nil
            local opts = d.ignoreSelf and { ignore = self } or nil
            local ok, r = pcall(nearby.castRenderingRay, v(d.from), v(d.to), opts)
            print('MWGRAY ' .. d.tag .. ' ' .. (ok and fmt(r) or ('error ' .. tostring(r))))
        end,
    },
    eventHandlers = {
        mwgnav_ray = function(d) pending = d end,
        mwgnav_async = function(d)
            nearby.asyncCastRenderingRay(async:callback(function(r) print('MWGRAY ' .. d.tag .. ' ' .. fmt(r)) end),
                v(d.from), v(d.to), d.ignoreSelf and { ignore = self } or nil)
        end,
    },
}
