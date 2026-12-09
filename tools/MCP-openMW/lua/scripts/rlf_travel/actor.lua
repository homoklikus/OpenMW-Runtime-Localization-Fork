-- MCP-openMW (etap 10): NPC z pakietem AiTravel (przejście przez drzwi) – pakiet na żądanie skryptu globalnego.
local self = require('openmw.self')
local util = require('openmw.util')
local core = require('openmw.core')
local I = require('openmw.interfaces')

return {
    eventHandlers = {
        RlfTravelStart = function(e)
            local ok, err = pcall(function()
                I.AI.startPackage({ type = 'Travel', destPosition = util.vector3(e.dest[1], e.dest[2], e.dest[3]),
                                    cancelOther = true })
            end)
            if not ok then print('RLF_TRAVEL WARN startPackage ' .. tostring(err)) end
        end,
        RlfTravelQuery = function()
            local t = 'none'
            pcall(function()
                local p = I.AI.getActivePackage()
                if p then t = tostring(p.type) end
            end)
            core.sendGlobalEvent('RlfTravelPkg', { pkg = t })
        end,
    },
}
