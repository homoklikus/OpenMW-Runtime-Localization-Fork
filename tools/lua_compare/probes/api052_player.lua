-- OpenMW 0.52, etap A: sonda PLAYER – kursory, elementy, timery czasu rzeczywistego, spis funkcji.
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local function js(x)
  if type(x) == 'number' then return string.format('%.3f', x) end
  if type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local ui = require('openmw.ui')
local self = require('openmw.self')
local async = require('openmw.async')
local camera = require('openmw.camera')
local animation = require('openmw.animation')
local input = require('openmw.input')
local debug = require('openmw.debug')
local nearby = require('openmw.nearby')
local postprocessing = require('openmw.postprocessing')
local ambient = require('openmw.ambient')
local aux = require('openmw_aux.util')
local auxTime = require('openmw_aux.time')
local function err(f, ...)
  local ok, e = pcall(f, ...)
  e = tostring(e):gsub('^%[string "[^"]*"%]:%d+: ', ''):gsub('\n.*', '')
  return tostring(ok) .. '|' .. (ok and '' or e)
end
local function keys(t)
  local l = {}
  local ok = pcall(function() for k, v in pairs(t) do l[#l + 1] = tostring(k) .. (type(v) == 'function' and '()' or '') end end)
  table.sort(l)
  return ok and table.concat(l, ' ') or 'nieprzeglądalne'
end
local fired = {}
local cb = async:registerTimerCallback('rt', function(x) fired[#fired + 1] = 'saved:' .. tostring(x) end)
local t0, stage = 0, 0
return {
  eventHandlers = {
    Api052Done = function() out('timers', table.concat(fired, ',')) end,
  },
  engineHandlers = {
    onFrame = function(dt)
      t0 = t0 + dt
      if stage == 0 and t0 > 1 then
        stage = 1
        for name, pkg in pairs({ ui = ui, camera = camera, animation = animation, input = input, debug = debug, nearby = nearby,
            postprocessing = postprocessing, ambient = ambient, aux_util = aux, aux_time = auxTime }) do
          out('kp_' .. name, keys(pkg))
        end
        async:newRealTimeTimer(0.2, cb, 'a')
        async:newUnsavableRealTimeTimer(0.1, function() fired[#fired + 1] = 'u' end)
        out('rt_err', { err(function() async:newRealTimeTimer(1, function() end) end):sub(1, 6), type(core.getRealTime()) })
        local tex = ui.texture({ path = 'Textures\\tx_cursor.dds', offset = util.vector2(1, 2), size = util.vector2(3, 4) })
        out('texture', { path = tex.path, off = tostring(tex.offset), size = tostring(tex.size), str = tostring(tex), ro = err(function() tex.path = 'x' end) })
        local el = ui.create({ layer = 'HUD', name = 'mwg_a', props = { size = util.vector2(10, 10) } })
        local el2 = ui.create({ layer = 'HUD', name = 'mwg_b', props = { size = util.vector2(10, 10), padding = util.vector4(1, 2, 3, 4) } })
        local names = {}
        for _, e in ipairs(ui.getElements('HUD')) do if e.layout.name then names[#names + 1] = e.layout.name end end
        out('elements', { hud = table.concat(names, ','), none = #ui.getElements('Notification'), bad = err(ui.getElements, 'nie_ma') })
        el:destroy(); el2:destroy()
        out('cursor_err', { noname = err(ui.cursor, { path = 'textures/tx_cursor.dds' }), nofile = err(ui.cursor, { name = 'mwg_x', path = 'textures/nie_ma.dds', size = util.vector2(32, 32), hotspot = util.vector2(0, 0) }),
          set = err(ui.setCursor, 'nie_ma') })
        local c = ui.cursor({ name = 'mwg_cur', path = 'textures/tx_cursor.dds', size = util.vector2(32, 32), hotspot = util.vector2(7, 0) })
        out('cursor', { t = type(c), str = tostring(c) })
        out('cursor_mode', { t = type(ui.getCursorMode()), modes = keys(ui.CURSOR_MODE or ui.CursorMode or {}), v = type(ui.getCursorVisible()), p = tostring(ui.getCursorPosition()):sub(1, 1) })
        local fr = camera.getFocusRay()
        out('focus', { hit = type(fr.hit) })
        out('mytype', { own = self.saveState, set = tostring(self.setSaveState) })
        local W, ms = core.weather, {}
        for i, m in ipairs(W.getCurrentMoons(self.cell) or {}) do
          ms[i] = tostring(m.name) .. '/' .. tostring(m.phase) .. '/' .. string.format('%.2f', m.phaseValue) .. '/' .. string.format('%.1f', m.alpha)
        end
        out('moons', { n = #ms, l = table.concat(ms, ' '), phases = keys(W.MOON_PHASE) })
        out('auxr', { aux.random(5, 5), err(aux.random, 1, 2) })
      end
    end,
  },
}
