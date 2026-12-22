-- Etap 11B, blok D: zdarzenia touchpada kontrolera (onTouchPress / onTouchMove / onTouchRelease, TouchpadEvent).
local function log(kind, e)
  print(string.format('MWGTOUCH %s device=%d finger=%d x=%.2f y=%.2f pressure=%.2f type=%s', kind, e.device, e.finger,
    e.position.x, e.position.y, e.pressure, tostring(e)))
end
return {
  engineHandlers = {
    onTouchPress = function(e) log('press', e) end,
    onTouchMove = function(e) log('move', e) end,
    onTouchRelease = function(e) log('release', e) end,
  },
}
