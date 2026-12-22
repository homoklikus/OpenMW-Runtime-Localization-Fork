-- Etap 11B: sonda PLAYER – zdarzenia wejścia z klawiatury i myszy (xdotool na ekranie Xvfb: wiersze „RLF_INPUT …”):
-- MouseEvent widżetów ui, onKeyPress/onKeyRelease, onMouseButtonPress/Release, onMouseWheel, odczyt stanu wejścia.
local ui = require('openmw.ui')
local util = require('openmw.util')
local async = require('openmw.async')
local input = require('openmw.input')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local function js(x)
  if type(x) == 'number' then return x ~= x and '"nan"' or string.format('%.2f', x):gsub('^%-0%.00$', '0.00') end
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
local function try(f, ...) local r = { pcall(f, ...) }; if r[1] then return 'ok:' .. tostring(r[2]) end; local m = tostring(r[2]); if m:find('stack index') or m:find('bad argument') or m:find('attempt to') or m:find('no matching function call') then return 'err:type' end; return 'err:' .. (m:gsub('\n.*', ''):gsub('^%[string.-%]:%d+: ', ''):gsub('0x%x+', 'ADDR')) end
local function send(c) print('RLF_INPUT ' .. c) end
local log, el = {}, nil
local function ev(name) return async:callback(function(e) log[#log + 1] = { name = name, e = e } end) end
local function box()
  return ui.create({ layer = 'Windows', type = ui.TYPE.Widget, props = { position = util.vector2(100, 100), size = util.vector2(200, 100) },
    events = { mousePress = ev('press'), mouseRelease = ev('release'), mouseClick = ev('click'), mouseDoubleClick = ev('double'), mouseMove = ev('move'), focusGain = ev('gain'), focusLoss = ev('loss') } })
end
local function names(skipMove)
  local r = {}
  for _, x in ipairs(log) do if not (skipMove and x.name == 'move') then r[#r + 1] = x.name end end
  return table.concat(r, ',')
end
local function find(n) for _, x in ipairs(log) do if x.name == n then return x.e end end end
local function me(e) return e and { p = { e.position.x, e.position.y }, o = { e.offset.x, e.offset.y }, b = tostring(e.button) } or 'nil' end
local handled = {}
local steps = {
  function() send('mousemove @400,300') end,
  function() I.UI.setMode('Interface', { windows = {} }); el = box() end,
  function() log = {}; send('mousemove @150,140') end,
  function() local moves = 0; for _, x in ipairs(log) do if x.name == 'move' then moves = moves + 1 end end
    out('e_move', { gain = names(true), moved = moves > 0, last = me(log[#log] and log[#log].name == 'move' and log[#log].e) }); log = {}; send('mousedown 1') end,
  function() out('e_press', { n = names(true), e = me(find('press')), held = input.isMouseButtonPressed(1), held3 = input.isMouseButtonPressed(3) }); log = {}; send('mouseup 1') end,
  function() out('e_release', { n = names(true), e = me(find('release')), held = input.isMouseButtonPressed(1), c = tostring(find('click')) }); log = {}; send('click 3') end,
  function() out('e_right', { n = names(true), e = me(find('press')) }); log = {}; send('mousemove @500,400') end,
  function() out('e_leave', { n = names(true) }); log = {}; el:destroy(); I.UI.setMode(); handled = {} end,
  function() out('e_idle0', { i = input.isIdle(), p = core.isWorldPaused() }); handled = {}; send('keydown k') end,
  function() out('e_key', { h = table.concat(handled, ';'), k = input.isKeyPressed(input.KEY.K), j = input.isKeyPressed(input.KEY.J), idle = input.isIdle() }); handled = {}; send('keyup k') end,
  function() out('e_keyup', { h = table.concat(handled, ';'), k = input.isKeyPressed(input.KEY.K) }); handled = {}; send('keydown shift') end,
  function() out('e_shift', { h = table.concat(handled, ';'), s = input.isShiftPressed(), c = input.isCtrlPressed() }); handled = {}; send('key k') end,
  function() out('e_shiftk', { h = table.concat(handled, ';') }); handled = {}; send('keyup shift') end,
  function() handled = {}; send('keydown ctrl') end,
  function() out('e_ctrl', { c = input.isCtrlPressed(), a = input.isAltPressed() }); send('keyup ctrl') end,
  function() handled = {}; send('mousedown 3') end,
  function() out('e_mb', { h = table.concat(handled, ';'), r = input.isMouseButtonPressed(3) }); handled = {}; send('mouseup 3') end,
  function() out('e_mbup', { h = table.concat(handled, ';') }); handled = {}; send('click 4') end,
  function() out('e_wheel', { h = table.concat(handled, ';') }); handled = {}; send('keydown w') end,
  function() out('e_w', { fwd = input.isActionPressed(input.ACTION.MoveForward), ax = input.getAxisValue(input.CONTROLLER_AXIS.MoveForwardBackward), idle = input.isIdle() }); send('keyup w') end,
  function() print('RLF_LUA DONE'); core.quit() end,
}
local t, step = 0, 0
local function add(s) handled[#handled + 1] = s end
return { engineHandlers = {
  onKeyPress = function(k) add('kp:' .. k.code .. ':' .. k.symbol .. ':' .. tostring(k.withShift) .. ':' .. tostring(k.withCtrl)) end,
  onKeyRelease = function(k) add('kr:' .. k.code .. ':' .. k.symbol .. ':' .. tostring(k.withShift)) end,
  onMouseButtonPress = function(b) add('mp:' .. b) end,
  onMouseButtonRelease = function(b) add('mr:' .. b) end,
  onMouseWheel = function(v, h) add('mw:' .. v .. ':' .. tostring(h)) end,
  onFrame = function()
    t = t + core.getRealFrameDuration()
    if t < 2 or step >= #steps then return end
    t = 1.3; step = step + 1
    local ok, e = pcall(steps[step])
    if not ok then out('step_error_' .. step, tostring(e)) end
  end } }
