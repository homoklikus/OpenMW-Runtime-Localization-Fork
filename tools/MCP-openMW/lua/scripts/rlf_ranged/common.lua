-- MCP-openMW: wspólne – zapis wartości Lua jako JSON do openmw.log (wiersze "RLF_RANGED <rodzaj> <json>").
local M = {}

local function esc(s)
    return (s:gsub('[%c"\\]', function(c) return string.format('\\u%04x', c:byte()) end))
end

function M.enc(v, d)
    d = d or 0
    local t = type(v)
    if v == nil then return 'null' end
    if t == 'boolean' then return tostring(v) end
    if t == 'number' then
        if v ~= v or v == math.huge or v == -math.huge then return 'null' end
        if v == math.floor(v) and math.abs(v) < 9007199254740992 then return string.format('%.0f', v) end
        return string.format('%.6g', v)
    end
    if t == 'string' then return '"' .. esc(v) .. '"' end
    if d > 6 then return '"<deep>"' end
    if t == 'table' and #v > 0 then
        local parts = {}
        for i = 1, #v do parts[#parts + 1] = M.enc(v[i], d + 1) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = M.enc(tostring(k)) .. ':' .. M.enc(x, d + 1) end
    return '{' .. table.concat(parts, ',') .. '}'
end

function M.out(kind, t) print('RLF_RANGED ' .. kind .. ' ' .. M.enc(t)) end

return M
