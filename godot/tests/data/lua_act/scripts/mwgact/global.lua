-- Etap 11B (test_lua_activation): I.Activation z wbudowanego scripts/omw/activationhandlers.lua
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local function log(...) print('MWGACT', ...) end
local block = false
local registered = {}
I.Activation.addHandlerForType(types.Door, function(obj, actor)
  log('typehandler', obj.recordId, actor.recordId)
end)
local blockUse = false
I.ItemUsage.addHandlerForType(types.Clothing, function(obj, actor, options)
  log('usehandler', obj.recordId, actor.recordId, tostring(options.force))
  if blockUse then return false end
end)
return {
  eventHandlers = {
    mwgact_blockuse = function(d) blockUse = d.on end,
    mwgact_block = function(d)
      block = d.on
      if not registered[d.id] then
        for _, o in ipairs(world.players[1].cell:getAll(types.Door)) do
          if o.id == d.id then
            I.Activation.addHandlerForObject(o, function(obj)
              if block then log('blocked', obj.recordId) return false end
            end)
            registered[d.id] = true
          end
        end
      end
      log('block', tostring(block), tostring(registered[d.id] == true))
    end,
  },
  engineHandlers = {
    onActivate = function(obj, actor) log('onActivate', obj.recordId, actor.recordId) end,
  },
}
