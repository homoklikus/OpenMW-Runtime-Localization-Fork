-- Pomiar deterministyczny ruchu stworzenia: AI wyłączone, sterowanie wprost (self.controls). Po rozpędzeniu prędkość
-- liczona między pełnymi obiegami pętli animacji, więc nie zależy od chwili startu ani od długości odcinka.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local anim = require('openmw.animation')
local MODES = {
  walk = { 1, 0, false }, run = { 1, 0, true }, back = { -1, 0, false }, backrun = { -1, 0, true },
  left = { 0, -1, false }, right = { 0, 1, false }, rightrun = { 0, 1, true }, combatrun = { 1, 0, true, true },
}
local m, t, p0, s, moved0 = nil, 0, nil, nil, nil
local function stop() self.controls.movement = 0 self.controls.sideMovement = 0 self.controls.run = false end
return {
  engineHandlers = { onUpdate = function(dt)
    self:enableAI(false)
    if not m or dt <= 0 then return end
    t = t + dt
    local c = MODES[m]
    if t < 0.7 then stop() types.Actor.setStance(self, c[4] and types.Actor.STANCE.Weapon or types.Actor.STANCE.Nothing) p0 = self.position return end
    if c[4] and t < 2.0 then stop() p0 = self.position return end
    self.controls.movement = c[1] self.controls.sideMovement = c[2] self.controls.run = c[3]
    local p = self.position
    local d = (p - p0):length()
    if not s then s = { t = t, n = 0, prev = nil, tw = nil, max = 0, min = 1e9, lp = p, frames = 0 } end
    local run = t - s.t
    if run < 0.35 then s.lp = p return end
    s.frames = s.frames + 1
    if not s.t0 then s.t0 = t s.p0 = p end
    local v = (p - s.lp):length() / dt
    s.lp = p
    s.max = math.max(s.max, v) s.min = math.min(s.min, v)
    local g = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody) or ''
    local q = g ~= '' and anim.getCompletion(self, g) or nil
    if q and s.prev and q < s.prev - 0.3 then
      if not s.tw then s.tw = t s.pw = p else s.n = s.n + 1 s.te = t s.pe = p end
    end
    s.prev = q
    if d > 1050 or run > 7 then
      local whole = (p - s.p0):length() / (t - s.t0)
      local loop = s.n > 0 and (s.pe - s.pw):length() / (s.te - s.tw) or -1
      local r = { id = self.object, mode = m, group = g, speed = g ~= '' and anim.getSpeed(self, g) or -1, whole = whole, loop = loop, n = s.n,
        period = s.n > 0 and (s.te - s.tw) / s.n or -1, max = s.max, min = s.min, fps = s.frames / (t - s.t0), dist = d,
        dz = (p.z - s.p0.z) / (t - s.t0), cw = types.Actor.getWalkSpeed(self), cr = types.Actor.getRunSpeed(self), enc = types.Actor.getEncumbrance(self) }
      m = nil stop() core.sendGlobalEvent('RlfMotion', r)
    end
  end },
  eventHandlers = { RlfMode = function(d) m = d.mode t = 0 s = nil end },
}
