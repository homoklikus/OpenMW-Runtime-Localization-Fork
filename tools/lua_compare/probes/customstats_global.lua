-- OpenMW 0.52: nowe atrybuty i umiejętności – rekordy w grze, statystyki NPC, stworzeń i gracza, czary.
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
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

local N = types.NPC.stats
local function st(s) return { s.base, s.modifier, s.damage, s.modified } end
local function snap(n)
  local a, s = {}, {}
  for _, r in ipairs(core.stats.Attribute.records) do a[r.id] = st(types.Actor.stats.attributes[r.id](n)) end
  if types.NPC.objectIsInstance(n) then for _, r in ipairs(core.stats.Skill.records) do s[r.id] = st(N.skills[r.id](n)) end end
  local d = {}
  for _, k in ipairs({ 'health', 'magicka' }) do local x = types.Actor.stats.dynamic[k](n) d[k] = { x.base, x.modifier, x.current } end
  return { a = a, s = s, d = d, l = types.Actor.stats.level(n).current }
end
local function keys(t) local l = {} for k in pairs(t) do l[#l + 1] = tostring(k) end table.sort(l) return table.concat(l, ',') end
local t, stage = 0, 0
return { engineHandlers = { onUpdate = function(dt)
  t = t + dt
  if stage == 0 and t > 1 then
    stage = 1
    local ok, e = pcall(function()
      local A, S = core.stats.Attribute.records, core.stats.Skill.records
      out('g_n', { a = #A, s = #S, la = A[#A].id, ls = S[#S].id, ks = keys(types.NPC.stats.skills), ka = keys(types.Actor.stats.attributes) })
      for _, id in ipairs({ 'mwglore', 'mwgdig', 'mwgcopy' }) do
        local r = S[id]
        out('g_s_' .. id, { id = r.id, n = r.name, d = r.description, i = r.icon, a = tostring(r.attribute), sp = r.specialization, w = r.werewolfValue, g = r.skillGain[1], g2 = tostring(r.skillGain[2]), sc = r.school and r.school.name or 'nil', str = tostring(r) })
      end
      local f = A['MwgFortune']
      out('g_a', { id = f.id, n = f.name, d = f.description, i = f.icon, w = f.werewolfValue, str = tostring(f) })
      local rc = types.NPC.races.records['synth elf']
      out('g_race', { m = rc.attributes.mwgfortune.male, f = rc.attributes.mwgfortune.female, s = rc.skills.mwglore })
      local p = world.players[1]
      out('g_player', snap(p))
      local seen = {}
      for _, a in ipairs(p.cell:getAll()) do
        if (a.type == types.NPC or a.type == types.Creature) and not seen[a.recordId] then
          seen[a.recordId] = true
          out('g_npc_' .. a.recordId, snap(a))
          if a.recordId == 'synth_mt_r1' then types.Actor.spells(a):add('mwg_fort') types.Actor.spells(a):add('mwg_drain') types.Actor.spells(a):add('mwg_ab') end
        end
      end
      types.Actor.spells(p):add('mwg_fort') types.Actor.spells(p):add('mwg_ab')
      p:sendEvent('rlfprobe_step', {})
    end)
    if not ok then out('step_error', tostring(e)) end
  elseif stage == 1 and t > 3 then
    stage = 2
    local ok, e = pcall(function()
      local p = world.players[1]
      out('g_player2', snap(p))
      for _, a in ipairs(p.cell:getAll(types.NPC)) do if a.recordId == 'synth_mt_r1' then out('g_npc2', snap(a)) end end
    end)
    if not ok then out('step_error', tostring(e)) end
    print('RLF_LUA DONE'); core.quit()
  end
end } }
