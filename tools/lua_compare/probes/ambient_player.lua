-- Etap 11B: sonda PLAYER przypadku ambient – openmw.ambient (playSound z opcjami, playSoundFile z głośnością
-- i wysokością, pętla i stopSound, streamMusic/stopMusic, isSoundPlaying/isSoundFilePlaying/isMusicPlaying)
-- w OpenMW 0.51 i w porcie (z music.lua). Dźwięk nagrywany: OpenMW – OpenAL Soft „wave”, port – AudioEffectRecord
-- (--audio-record); bez głośników. Kroki: odstęp liczony od poprzedniego kroku (czas rzeczywisty) i co najmniej
-- 3 klatki (krok 2 – jedna); stany sprawdzane z zapasem względem długości dźwięków (start dźwięku w OpenMW bywa opóźniony
-- wczytaniem bufora).
local core = require('openmw.core')
local ambient = require('openmw.ambient')
-- JSON jednego poziomu (zagnieżdżone tablice – rekurencyjnie): liczby i wartości logiczne wprost, reszta jako tekst
local function js(x)
  if type(x) == 'number' or type(x) == 'boolean' then return tostring(x) end
  if type(x) == 'table' then
    local parts = {}
    for k, y in pairs(x) do parts[#parts + 1] = js(tostring(k)) .. ':' .. js(y) end
    table.sort(parts)
    return '{' .. table.concat(parts, ',') .. '}'
  end
  return '"' .. tostring(x):gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end) .. '"'
end
local function out(kind, v) print('RLF_LUA ' .. kind .. ' ' .. js(v)) end
local TONE = 'Sound/Fx/mwg_tone.wav'
local tStream = 0
local steps = {
  { 3.0, function()                                   -- ton 440 Hz 1 s
      ambient.playSound('MWG Tone')
      out('p_amb_1', { tone = ambient.isSoundPlaying('MWG Tone'), music = ambient.isMusicPlaying() })
    end },
  { 0.3, function()                                   -- następna klatka po ≥ 0,3 s: ton jeszcze gra
      out('p_amb_2', { tone = ambient.isSoundPlaying('MWG Tone') })
    end, 1 },
  { 3.0, function()                                   -- po końcu tonu; klik 1200 Hz z głośnością 0,5
      out('p_amb_3', { tone = ambient.isSoundPlaying('MWG Tone') })
      ambient.playSound('Menu Click', { volume = 0.5 })
    end },
  { 2.0, function()                                   -- plik: głośność 0,25, wysokość 2 (880 Hz, 0,5 s)
      ambient.playSoundFile(TONE, { volume = 0.25, pitch = 2.0 })
      out('p_amb_4', { file = ambient.isSoundFilePlaying(TONE) })
    end },
  { 3.0, function()
      out('p_amb_5', { file = ambient.isSoundFilePlaying(TONE) })
      ambient.playSound('MWG Tone', { loop = true, volume = 0.5 })
    end },
  { 2.5, function()                                   -- pętla nadal gra po 2,5 s (ton ma 1 s)
      out('p_amb_6', { looping = ambient.isSoundPlaying('MWG Tone') })
      ambient.stopSound('MWG Tone')
    end },
  { 1.0, function()
      out('p_amb_7', { looping = ambient.isSoundPlaying('MWG Tone') })
      ambient.streamMusic('Music/mwg/mwg_theme.mp3')
      tStream = core.getRealTime()
    end },
  { 0, function()                                     -- pierwsza klatka po streamMusic: music.lua już ją zatrzymał
      out('p_amb_7b', { music = ambient.isMusicPlaying() })
      print(string.format('RLF_STREAM_FRAME %.4f', core.getRealTime() - tStream))
    end, 1 },
  { 1.5, function()                                   -- bez utworów eksploracji music.lua zatrzymuje muzykę
      out('p_amb_8', { music = ambient.isMusicPlaying() })
      ambient.stopMusic()
    end },
  { 2.0, function()
      out('p_amb_9', { music = ambient.isMusicPlaying() })
      core.sendGlobalEvent('rlf_player_done', {})
    end },
}
local i, tPrev, frames = 1, nil, 0
return { engineHandlers = { onFrame = function()
  local now = core.getRealTime()
  tPrev = tPrev or now
  frames = frames + 1
  local s = steps[i]
  if s and now - tPrev >= s[1] and frames >= (s[3] or 3) then
    s[2](); i = i + 1; tPrev = now; frames = 0
  end
end } }
