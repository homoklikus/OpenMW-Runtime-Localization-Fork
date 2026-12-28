-- Losowy ruch: część PLAYER – sterowanie self.controls przez 4 s i położenie co sekundę symulacji.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local SEED, COUNT = @SCENARIO@, @COUNT@
local st = 0
local function reseed(k) st = (SEED * 7919 + k * 104729 + 54321) % 2147483647 end
local function rnd(n) st = (st * 48271) % 2147483647 return st % n + 1 end
local function esc(s) return '"' .. tostring(s):gsub('[%c"\\]', ' ') .. '"' end
local function out(k, t)
  local l = {}
  for x in pairs(t) do l[#l + 1] = x end
  table.sort(l)
  for i, x in ipairs(l) do local v = t[x] l[i] = esc(x) .. ':' .. (type(v) == 'number' and string.format('%.1f', v) or esc(v)) end
  print('RLF_LUA ' .. k .. ' {' .. table.concat(l, ',') .. '}')
end
local A, S = types.Actor.stats, types.NPC.stats
local cells, answer, k, last, phase, cur, m, t, nextMark, waitT = nil, nil, 0, 0, 'next', '', nil, 0, 1, 0
local function mark(name)
  local par = name == '_start' and string.format('yaw %.2f run %s sneak %s jump %s side %d turn %.2f', m.yaw, tostring(m.run), tostring(m.sneak), tostring(m.jump), m.side, m.turn) or ''
  local p = self.position
  out(cur .. name, { x = p.x, y = p.y, z = p.z, ground = types.Actor.isOnGround(self), swim = types.Actor.isSwimming(self),
    at = self.cell.name, speed = types.Actor.getCurrentSpeed(self), hp = A.dynamic.health(self).current, par = par })
end
return {
  eventHandlers = { MwgR = function(d) answer = d if d.name == 'cells' then cells = d.data print('RLF_CELLS ' .. #cells) end end },
  engineHandlers = {
    onFrame = function()
      local now = core.getRealTime()
      if last == 0 then last = now + 2 core.sendGlobalEvent('MwgCells', self.object) I.Controls.overrideMovementControls(true) return end
      if not cells or now < last then return end
      if phase == 'next' then
        k = k + 1
        if k > COUNT then if k == COUNT + 1 then print('RLF_LUA DONE') end return end
        reseed(k)
        cur = string.format('m%03d', k)
        answer, phase = nil, 'doors'
        core.sendGlobalEvent('MwgDoors', { player = self.object, cell = cells[rnd(#cells)] })
      elseif phase == 'doors' and answer and answer.name == 'doors' then
        if #answer.data == 0 then
          answer = nil
          core.sendGlobalEvent('MwgDoors', { player = self.object, cell = cells[rnd(#cells)] })
          return
        end
        local door = answer.data[rnd(#answer.data)]
        m = { yaw = rnd(628) / 100, run = rnd(3) > 1, sneak = rnd(5) == 1, jump = rnd(2) == 1 and rnd(30) / 10 or nil,
          side = rnd(3) - 2, turn = rnd(3) == 1 and (rnd(200) - 100) / 100 or 0 }
        A.attributes.speed(self).base = 20 + rnd(100)
        A.attributes.agility(self).base = 20 + rnd(80)
        A.attributes.strength(self).base = 20 + rnd(80)
        S.skills.athletics(self).base = rnd(100)
        S.skills.acrobatics(self).base = rnd(100)
        A.dynamic.health(self).base = 5000
        A.dynamic.health(self).current = 5000
        A.dynamic.fatigue(self).current = 300
        answer, phase = nil, 'go'
        core.sendGlobalEvent('MwgGo', { player = self.object, door = door, yaw = m.yaw })
      elseif phase == 'go' and answer and answer.name == 'go' then
        phase, waitT, t = 'settle', now, 0
      elseif phase == 'settle' and now - waitT > 3 and t > 2 then
        mark('_start')
        phase, t, nextMark, waitT = 'move', 0, 1, now
      elseif (phase == 'move' or phase == 'settle') and now - waitT > 20 then
        print('RLF_TIMEOUT ' .. cur .. ' ' .. tostring(I.UI.getMode()) .. ' ' .. tostring(core.isWorldPaused()) .. ' ' .. t)
        I.UI.setMode()
        phase = 'next'
      end
    end,
    onUpdate = function(dt)
      t = t + dt
      local c = self.controls
      if phase ~= 'move' then c.movement, c.sideMovement, c.run, c.sneak, c.jump, c.yawChange = 0, 0, false, false, false, 0 return end
      c.movement, c.sideMovement, c.run, c.sneak = 1, m.side == 0 and 0 or m.side * 0.5, m.run, m.sneak
      c.yawChange = m.turn * dt
      -- skok wciśnięty przez 0,1 s: pojedyncza klatka przy 300 kl./s mogłaby wypaść między kroki fizyki OpenMW
      c.jump = m.jump ~= nil and t >= m.jump and t < m.jump + 0.1
      if t >= nextMark then
        mark('_t' .. nextMark)
        nextMark = nextMark + 1
        if nextMark > 4 then phase = 'next' end
      end
    end,
  },
}
