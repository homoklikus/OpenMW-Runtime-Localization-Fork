-- OpenMWGodot: pomiar wydajności (godot/tests/bench_lua.gd) – typowy skrypt lokalny: stan, onUpdate z odczytem
-- pól obiektu co klatkę, zdarzenie co ~1 s, zapis stanu.
local self = require('openmw.self')
local core = require('openmw.core')
local t, n, hist = 0, 0, {}
return {
    engineHandlers = {
        onUpdate = function(dt)
            t = t + dt
            n = n + 1
            local id = self.recordId
            hist[(n % 32) + 1] = #id + t
            if t > 1 then
                t = 0
                core.sendGlobalEvent('bench_tick', { id = self.id, n = n })
            end
        end,
        onSave = function() return { n = n } end,
        onLoad = function(d) n = d.n end,
    },
}
