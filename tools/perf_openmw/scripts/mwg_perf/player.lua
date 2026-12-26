local core = require('openmw.core')
local cur, t0, last, frames, state = nil, 0, 0, nil, 'idle'

local function pct(q) return string.format('%.2f', frames[math.max(1, math.min(#frames, math.floor(#frames * q) + 1))]) end

local function onFrame()
    if not cur then return end
    local now = core.getRealTime()
    if state == 'settle' then
        if not cur.w and now - t0 > 2 then cur.w = true; core.sendGlobalEvent('MwgPerfWeather') end
        if now - t0 > cur.settle then
            state, t0, last, frames = 'measure', now, now, {}
            core.sendGlobalEvent('MwgPerfCount', { id = cur.id })
            print('MWG_PERF BEGIN ' .. cur.id)
        end
    elseif state == 'measure' then
        frames[#frames + 1] = (now - last) * 1000
        last = now
        if now - t0 > cur.measure then
            local n = #frames
            table.sort(frames)
            print(string.format('MWG_PERF END %s {"frames":%d,"fps":%.1f,"p25":%s,"p50":%s,"p95":%s,"p99":%s}', cur.id, n,
                n / (now - t0), pct(0.25), pct(0.5), pct(0.95), pct(0.99)))
            cur, state = nil, 'idle'
            core.sendGlobalEvent('MwgPerfNext')
        end
    end
end

return {
    engineHandlers = { onFrame = onFrame },
    eventHandlers = {
        MwgPerfPlace = function(e) cur, state, t0 = e, 'settle', core.getRealTime() end,
        MwgPerfEnd = function() print('MWG_PERF DONE'); core.quit() end,
    },
}
