-- Etap 11B (test_lua_ai): openmw.debug i zdarzenia celów walki dla music.lua (scripts/omw/music/actor.lua).
local debug = require('openmw.debug')
local types = require('openmw.types')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local function log(...) print('MWGAI', 'player', ...) end
return {
  eventHandlers = {
    OMWMusicCombatTargetsChanged = function(d)
      local n = 0
      for _ in pairs(d.targets) do n = n + 1 end
      log('music_targets', d.actor.recordId, n)
    end,
    mwgai_debug = function()
      local a = debug.isAIEnabled()
      debug.toggleAI()
      local b = debug.isAIEnabled()
      debug.toggleAI()
      log('debug', tostring(a), tostring(b), tostring(debug.isAIEnabled()), tostring(debug.isGodMode()),
        tostring(debug.isCollisionEnabled()), tostring(debug.isMWScriptEnabled()), tostring(debug.RENDER_MODE.Wireframe))
    end,
    mwgai_range = function()
      local inR, outR = 0, 0
      for _, a in ipairs(nearby.actors) do
        if types.Actor.isInActorsProcessingRange(a) then inR = inR + 1 else outR = outR + 1 end
      end
      log('range', inR, outR)
    end,
  },
}
