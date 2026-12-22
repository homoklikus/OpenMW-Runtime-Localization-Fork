-- Etap 11B, blok D: sonda GLOBAL – core.weather (porównanie z OpenMW 0.51).
local core = require('openmw.core')
local world = require('openmw.world')
local util = require('openmw.util')
local W = core.weather
local function js(x)
  if type(x) == 'number' then return string.format('%.4f', x) end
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
local function col(c) return string.format('%.3f,%.3f,%.3f,%.3f', c.r, c.g, c.b, c.a) end
local function v3(v) return string.format('%.3f,%.3f,%.3f', v.x, v.y, v.z) end
local function tod(t, isColor)
  local f = isColor and col or function(x) return string.format('%.3f', x) end
  return f(t.sunrise) .. '/' .. f(t.day) .. '/' .. f(t.sunset) .. '/' .. f(t.night)
end
local function err(f)
  local ok, e = pcall(f)
  if ok then return 'ok' end
  return tostring(e)
end
local function wfields(w)
  return { name = w.name, scriptId = w.scriptId, recordId = w.recordId, str = tostring(w),
    thunder = table.concat(w.thunderSoundID, ';'), nThunder = #w.thunderSoundID, wind = w.windSpeed, cloud = w.cloudSpeed,
    tex = w.cloudTexture, cmax = w.cloudsMaximumPercent, storm = w.isStorm, sdir = v3(w.stormDirection),
    glare = w.glareView, rspeed = w.rainSpeed, rentr = w.rainEntranceSpeed, reff = tostring(w.rainEffect),
    rmax = w.rainMaxRaindrops, rdiam = w.rainDiameter, rthr = w.rainThreshold, rmaxh = w.rainMaxHeight,
    rminh = w.rainMinHeight, rloop = tostring(w.rainLoopSoundID), disc = col(w.sunDiscSunsetColor),
    aloop = tostring(w.ambientLoopSoundID), peff = tostring(w.particleEffect), dlf = w.distantLandFogFactor,
    dlo = w.distantLandFogOffset }
end
local function wcolors(w)
  return { amb = tod(w.ambientColor, true), fog = tod(w.fogColor, true), sky = tod(w.skyColor, true),
    sun = tod(w.sunColor, true), depth = tod(w.landFogDepth, false) }
end
local t, stage = 0, 0
return {
  engineHandlers = {
    onUpdate = function(dt)
      t = t + dt
      local p = world.players[1]
      if stage == 0 and t > 1 then
        stage = 1
        local n = 0
        for i, w in ipairs(W.records) do n = n + 1 end
        local m = 0
        for i, w in pairs(W.records) do m = m + 1 end
        out('w_store', { len = #W.records, str = tostring(W.records), ipairs = n, pairs = m,
          byId = tostring(W.records['Thunderstorm']), byIdLower = tostring(W.records['blizzard']),
          missing = tostring(W.records['nope']), zero = tostring(W.records[0]), eleven = tostring(W.records[11]),
          same = W.records[3] == W.records['Foggy'] })
        for i = 1, #W.records do
          out('w_f' .. i, wfields(W.records[i]))
          out('w_c' .. i, wcolors(W.records[i]))
        end
      elseif stage == 1 and t > 1.5 then
        stage = 2
        local w = W.records[1]
        w.windSpeed = 2.5
        w.cloudSpeed = 1.25
        w.cloudTexture = 'Sky\\Tx_Sky_Foo.TGA'
        w.isStorm = true
        w.stormDirection = util.vector3(0.5, -0.5, 0.25)
        w.glareView = 0.75
        w.rainEffect = 'meshes\\raindrop.nif'
        w.rainMaxRaindrops = 77
        w.rainLoopSoundID = 'Menu Click'
        w.ambientLoopSoundID = 'no_such_sound_xyz'
        w.sunDiscSunsetColor = util.color.rgba(0.1, 0.2, 0.3, 0.4)
        w.particleEffect = 'meshes/snow.nif'
        w.distantLandFogFactor = 0.33
        w.distantLandFogOffset = 12
        w.skyColor.day = util.color.rgba(0.25, 0.5, 0.75, 1)
        w.fogColor.night = util.color.rgba(0.6, 0.5, 0.4, 0.3)
        w.landFogDepth.sunset = 0.42
        local r = W.records[5]
        r.rainLoopSoundID = 'rain heavy'
        r.rainEffect = nil
        r.particleEffect = nil
        r.ambientLoopSoundID = nil
        out('w_set1', wfields(w))
        out('w_setc1', wcolors(w))
        out('w_set5', wfields(r))
      elseif stage == 2 and t > 2 then
        stage = 3
        local w = W.records[2]
        out('w_err', {
          cmax0 = err(function() w.cloudsMaximumPercent = 0 end),
          cmaxNeg = err(function() w.cloudsMaximumPercent = -1 end),
          rentr0 = err(function() w.rainEntranceSpeed = 0 end),
          nan = err(function() w.windSpeed = 0 / 0 end),
          inf = err(function() w.glareView = math.huge end),
          vinf = err(function() w.stormDirection = util.vector3(1, math.huge, 0) end),
          todNan = err(function() w.landFogDepth.day = 0 / 0 end),
          okCmax = err(function() w.cloudsMaximumPercent = 0.5 end),
          cmaxAfter = w.cloudsMaximumPercent,
          region = err(function() W.changeWeather('no_such_region_xyz', W.records[2]) end),
          regionOk = err(function() W.changeWeather('MWG Cmp Region', W.records[5]) end),
        })
      elseif stage == 3 and t > 2.5 then
        stage = 4
        local c = p.cell
        local sd = W.getCurrentSunLightDirection(c)
        out('w_state', { cur = tostring(W.getCurrent(c)), nxt = tostring(W.getNext(c)), tr = tostring(W.getTransition(c)),
          vis = tostring(W.getCurrentSunVisibility(c)), pct = tostring(W.getCurrentSunPercentage(c)),
          wind = tostring(W.getCurrentWindSpeed(c)), storm = tostring(W.getCurrentStormDirection(c)),
          sun = sd and string.format('%.3f,%.3f,%.3f,%.3f', sd.x, sd.y, sd.z, sd.w) or 'nil',
          inactive = tostring(W.getCurrentSunLightDirection(world.getExteriorCell(40, 40))) })
        -- na zewnątrz (komórka 0,0 bez regionu – pogoda bez zmian): funkcje stanu aktywnej komórki
        p:teleport('', util.vector3(4096, 4096, 3000))
      elseif stage == 4 and t > 4 then
        stage = 5
        local c = p.cell
        local sd = W.getCurrentSunLightDirection(c)
        local wind = W.getCurrentWindSpeed(c)
        local storm = W.getCurrentStormDirection(c)
        out('w_ext', { ext = c.isExterior, cur = tostring(W.getCurrent(c)), nxt = tostring(W.getNext(c)),
          tr = W.getTransition(c), vis = W.getCurrentSunVisibility(c), pct = W.getCurrentSunPercentage(c),
          windOk = type(wind) == 'number' and wind >= 0, storm = storm and v3(storm) or 'nil',
          sunW = sd and string.format('%.3f', sd.w) or 'nil', sunLen = sd and string.format('%.3f', sd:length()) or 'nil' })
        print('RLF_LUA DONE')
        core.quit()
      end
    end,
  },
}
