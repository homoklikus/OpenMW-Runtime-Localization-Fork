-- Etap 11B (test_lua_ai): openmw.debug i zdarzenia celów walki dla music.lua (scripts/omw/music/actor.lua).
local debug = require('openmw.debug')
local types = require('openmw.types')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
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
    mwgai_ray = function()
      local CT = nearby.COLLISION_TYPE
      local p = self.position
      local down = nearby.castRay(p + util.vector3(0, 0, 300), p - util.vector3(0, 0, 2000), { ignore = self })
      local guard
      for _, a in ipairs(nearby.actors) do
        if a.recordId:find('synth_guard') then guard = a end
      end
      local eye = util.vector3(0, 0, 90)
      local toGuard = nearby.castRay(p + eye, guard.position + eye, { ignore = self, collisionType = CT.Actor })
      local noActor = nearby.castRay(p + eye, guard.position + eye, { ignore = { self, guard }, collisionType = CT.Actor })
      local sphere = nearby.castRay(p + util.vector3(0, 0, 300), p - util.vector3(0, 0, 2000), { radius = 10, collisionType = CT.HeightMap + CT.World })
      local ok, err = pcall(nearby.castRay, p, p + eye, { ignore = self, radius = 5 })
      log('ray', tostring(down.hit), string.format('%.0f', down.hitPos.z - p.z), string.format('%.2f', down.hitNormal.z),
        tostring(down.hitObject), tostring(toGuard.hit), toGuard.hitObject and tostring(types.NPC.objectIsInstance(toGuard.hitObject)) or 'nil',
        tostring(noActor.hitObject ~= nil and noActor.hitObject == guard),
        tostring(sphere.hit), string.format('%.0f', sphere.hit and (sphere.hitPos.z - p.z) or 0),
        tostring(not ok and tostring(err):find("doesn't support `ignore`") ~= nil), CT.Default, CT.AnyPhysical)
    end,
    mwgai_nav = function()
      local p = self.position
      local dst = p + util.vector3(300, 150, 0)
      local st, path = nearby.findPath(p, dst)
      local last = path[#path]
      local near = nearby.findNearestNavMeshPosition(p + util.vector3(0, 0, 30))
      local rnd = nearby.findRandomPointAroundCircle(p, 200)
      local ray = nearby.castNavigationRay(p, dst)
      local st2 = nearby.findPath(p, dst, { includeFlags = nearby.NAVIGATOR_FLAGS.Swim })
      log('nav', st, #path, last and string.format('%.0f', util.vector2(last.x - dst.x, last.y - dst.y):length()) or -1,
        near and string.format('%.0f', (near - p):length()) or -1,
        rnd and string.format('%.0f', (rnd - nearby.findNearestNavMeshPosition(rnd)):length()) or -1,
        ray and 'v' or 'nil', st2, nearby.FIND_PATH_STATUS.NavMeshNotFound, nearby.NAVIGATOR_FLAGS.UsePathgrid)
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
