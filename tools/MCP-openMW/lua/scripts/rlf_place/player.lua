-- MCP-openMW: sprawdzenie pozycji testowych – ruch gracza na polecenie skryptu globalnego (bez wejścia użytkownika).
local self = require('openmw.self')
local camera = require('openmw.camera')
local I = require('openmw.interfaces')

local f, s = 0, 0
return {
    engineHandlers = {
        onUpdate = function()
            self.controls.movement = f
            self.controls.sideMovement = s
            self.controls.run = true
        end,
    },
    eventHandlers = {
        RlfPlaceMove = function(e)
            I.Controls.overrideMovementControls(true)
            camera.setMode(camera.MODE.FirstPerson, true)
            f, s = e.f, e.s
        end,
    },
}
