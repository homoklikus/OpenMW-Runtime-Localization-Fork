-- OpenMWGodot, test regresji API Lua (godot/tests/test_lua_api.gd): skrypt globalny – zdarzenia silnika, zdarzenia,
-- interfejs, zapis. Wiersze „MWGTEST <rodzaj> …” czyta test.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local async = require('openmw.async')
local simTimer = async:registerTimerCallback('mwgtest_sim', function(tag) print('MWGTEST simtimer ' .. tostring(tag)) end)
local gameTimer = async:registerTimerCallback('mwgtest_game', function(tag) print('MWGTEST gametimer ' .. tostring(tag)) end)
local dtLog = false
local state = { actorActive = 0, objectActive = 0, playerAdded = 0, newGame = 0, loads = 0, saves = 0 }
local frame = 0
local pingFrame = nil

local function log(kind, s) print('MWGTEST ' .. kind .. ' ' .. tostring(s)) end

return {
    engineHandlers = {
        onNewGame = function() state.newGame = state.newGame + 1; log('newgame', state.newGame) end,
        onPlayerAdded = function(p) state.playerAdded = state.playerAdded + 1; log('playeradded', p.recordId) end,
        onActorActive = function(a) state.actorActive = state.actorActive + 1 end,
        onObjectActive = function(o) state.objectActive = state.objectActive + 1 end,
        -- 0.52
        onDropped = function(o, actor, pos, rot) log('dropped', o.recordId .. ' ' .. actor.recordId .. ' ' .. tostring(pos.z < 1e9) .. ' ' .. type(rot.apply)) end,
        onPlaced = function(o, actor) log('placed', o.recordId .. ' ' .. actor.recordId) end,
        onActivate = function(o, actor) log('activate', o.recordId .. ' ' .. actor.recordId) end,
        onUpdate = function(dt)
            frame = frame + 1
            if dtLog then log('dt', string.format('%.4f', dt)) end
        end,
        onSave = function()
            state.saves = state.saves + 1
            return { state = state }
        end,
        onLoad = function(data)
            state = data.state
            state.loads = state.loads + 1
            log('load', state.loads)
        end,
    },
    eventHandlers = {
        mwgtest_ping = function(d)
            pingFrame = frame
            log('ping', d.n)
            d.target:sendEvent('mwgtest_pong', { n = d.n + 1, from = world.players[1] })
        end,
        mwgtest_back = function(d) log('back', d.n .. ' ' .. d.id .. ' ' .. tostring(frame - (pingFrame or frame))) end,
        mwgtest_custom = function(d) log('custom', d.value) end,
        mwgtest_teleported = function(d) log('teleported', d.id) end,
        mwgtest_died = function(d) log('died', d.id) end,
        -- poprawny, ale kosztowny skrypt (limit instrukcji na wywołanie): sito Eratostenesa do n
        mwgtest_heavy = function(d)
            local n = d.n
            local sieve = {}
            local count = 0
            for i = 2, n do
                if not sieve[i] then
                    count = count + 1
                    for j = i * i, n, i do sieve[j] = true end
                end
            end
            local acc = 0
            for r = 1, d.rounds do
                for i = 1, 100000 do acc = (acc + i * r) % 1000003 end
            end
            log('heavy', count .. ' ' .. acc)
        end,
        mwgtest_inactive = function(d) log('inactive', d.id) end,
        mwgtest_timers = function(d)
            async:newSimulationTimer(d.sim, simTimer, 'sim')
            async:newGameTimer(d.game, gameTimer, 'game')
        end,
        mwgtest_dtlog = function(on) dtLog = on end,
        mwgtest_hang = function() local x = 0; while true do x = x + 1 end end,   -- zawieszony skrypt
        mwgtest_error = function() error('mwgtest deliberate error') end,
    },
    interfaceName = 'MWGTest',
    interface = { state = function() return state end },
}
