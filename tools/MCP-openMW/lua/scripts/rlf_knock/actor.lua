-- MCP-openMW: porównanie powalenia/nokautu (roadmapa portu 1.2) – skrypt aktora: ustawia kondycję (nokaut przy < 0)
-- i odpowiada próbką: aktywna grupa animacji dolnej części ciała i tułowia, kondycja, odtwarzane grupy powalenia.
local self = require('openmw.self')
local types = require('openmw.types')
local anim = require('openmw.animation')
local core = require('openmw.core')

return {
    eventHandlers = {
        RlfKnockStart = function(e)
            types.Actor.stats.dynamic.fatigue(self).current = e.fatigue
        end,
        RlfKnockQuery = function(e)
            local f = types.Actor.stats.dynamic.fatigue(self)
            local s = { t = e.t, fatigue = f.current }
            pcall(function()
                s.lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
                s.torso = anim.getActiveGroup(self, anim.BONE_GROUP.Torso)
                s.knockout = anim.isPlaying(self, 'knockout')
                s.knockdown = anim.isPlaying(self, 'knockdown')
                s.time = anim.getCurrentTime(self, 'knockout')
            end)
            core.sendGlobalEvent('RlfKnockSample', s)
        end,
    },
}
