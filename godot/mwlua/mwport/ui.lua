-- OpenMWGodot – etap 11B: openmw.ui.
--
-- Odpowiednik apps/openmw/mwlua/uibindings.cpp i components/lua_ui/element.cpp (OpenMW 0.51). Elementy,
-- szablony, treść (ui.content – oryginalny components/lua_ui/content.lua), zdarzenia i warstwy jak w OpenMW;
-- create/update/destroy to opóźnione akcje („Create UI”, „Update UI”, „Destroy UI”). Zamiast widżetów MyGUI
-- gospodarz dostaje rozwinięte drzewo widżetów (typ, nazwa, właściwości, właściwości i dzieci szablonu, dzieci,
-- external) i buduje je w Godocie (godot/scripts/mw/mw_lua_ui.gd – przeniesienie WidgetExtension, LuaFlex,
-- LuaContainer, LuaText, LuaTextEdit, LuaImage, LuaWindow). Zdarzenia wracają przez native.uiEvent.
local ctx = ...
local native, host, util = ctx.native, ctx.host, ctx.util
local readOnly, strictReadOnly = ctx.readOnly, ctx.strictReadOnly
local isObject, objectId = ctx.isObject, ctx.objectId

local M = {}

local contentNew = require('content').new

local WIDGET_TYPES = { Widget = 'LuaWidget', Text = 'LuaText', TextEdit = 'LuaTextEdit', Window = 'LuaWindow',
    Image = 'LuaImage', Flex = 'LuaFlex', Container = 'LuaContainer' }
local TYPE = {}
for name, internal in pairs(WIDGET_TYPES) do TYPE[name] = internal end
local NAME_OF = {}
for name, internal in pairs(WIDGET_TYPES) do NAME_OF[internal] = name end
local DEFAULT_TYPE = 'LuaWidget'
local MAX_DEPTH = 250

local LAYOUT_KEYS = { type = true, name = true, layer = true, template = true, props = true, events = true,
    content = true, external = true, userData = true }

-- --- tekstury (UiResourceManager::registerTexture) ----------------------------------------------------------
-- LuaUi::TextureResource – userdata bez pól; dane trzymane po stronie portu
local textures = setmetatable({}, { __mode = 'k' })
local function newTexture(t)
    -- usertype TextureResource (0.52): path, offset, size tylko do odczytu
    local p = native.newProxy({
        index = function(k)
            if k == 'path' then return t.path end
            if k == 'offset' or k == 'size' then local v = t[k] or { 0, 0 }; return util.vector2(v[1], v[2]) end
        end,
        newindex = function() error('sol: cannot write to a readonly property', 0) end,
        tostring = function() return 'TextureResource[' .. t.path .. ']' end,
    })
    textures[p] = t
    return p
end
local function isTexture(v) return type(v) == 'userdata' and textures[v] ~= nil end

-- --- elementy ----------------------------------------------------------------------------------------------
local ElementMeta = {}
local STATE_NEW, STATE_CREATED, STATE_UPDATE, STATE_DESTROY, STATE_DESTROYED = 1, 2, 3, 4, 5
local elements = { [false] = {}, [true] = {} } -- menu? → id → element
local nextElementId = 1
local nodeCallbacks = {} -- id węzła → {layout, events}

local function isElement(v) return type(v) == 'table' and rawget(v, '__element') == true end

local function widgetType(layout)
    local t = layout.type
    local typeName = t ~= nil and t or DEFAULT_TYPE
    local tmpl = layout.template
    if tmpl ~= nil and type(tmpl) == 'table' and tmpl.type ~= nil then
        if t ~= nil and tmpl.type ~= t then
            error('Template layout type ' .. tostring(t) .. " doesn't match template type " .. tostring(tmpl.type))
        end
        typeName = tmpl.type
    end
    return typeName
end

-- wartości właściwości → postać dla gospodarza (wektory, kolory, tekstury, wyrównania)
local function plain(v, depth)
    local tv = type(v)
    if tv == 'number' or tv == 'string' or tv == 'boolean' then return v end
    if isTexture(v) then local t = textures[v]; return { __texture = true, path = t.path, offset = t.offset, size = t.size } end
    if tv == 'userdata' then
        local ok, r = pcall(function() return v.r end)
        if ok and r ~= nil then return { __color = { v.r, v.g, v.b, v.a } } end
        local okw, w = pcall(function() return v.w end)
        if okw and w ~= nil then return { __vec4 = { v.x, v.y, v.z, w } } end
        local okz, z = pcall(function() return v.z end)
        if okz and z ~= nil then return { __vec3 = { v.x, v.y, z } } end
        local okx, x = pcall(function() return v.x end)
        if okx and x ~= nil then return { __vec2 = { x, v.y } } end
        return nil
    end
    if tv == 'table' and (depth or 0) < 4 then
        local o = {}
        for k, x in pairs(v) do
            if type(k) == 'string' or type(k) == 'number' then o[k] = plain(x, (depth or 0) + 1) end
        end
        return o
    end
    return nil
end

local function plainProps(props)
    if props == nil then return nil end
    if type(props) ~= 'table' then error('"props" must be a table', 4) end
    local o = {}
    for k, v in pairs(props) do
        if type(k) == 'string' then o[k] = plain(v) end
    end
    return o
end

local buildNode
local elementCreate

local function buildContent(content, idPrefix, depth, menu)
    if content == nil then return {} end
    if not native.isUiContent(content) then
        error('Invalid UI Content', 4)
    end
    local res = {}
    for i = 1, #content do
        local child = rawget(content, i)
        if isElement(child) then
            if child.__state == STATE_DESTROYED or child.__state == STATE_DESTROY then
                error('Using a destroyed element as a layout child', 4)
            end
            -- element utworzony w tej klatce, którego akcja jeszcze nie przeszła (pluckElementRoot)
            if child.__state == STATE_NEW then elementCreate(child) end
            res[i] = { element = child.__id }
        else
            res[i] = buildNode(child, idPrefix .. '/' .. i, depth + 1, menu)
        end
    end
    return res
end

buildNode = function(layout, id, depth, menu)
    if depth >= MAX_DEPTH then
        error('Maximum layout depth exceeded, probably caused by a circular reference', 3)
    end
    if type(layout) ~= 'table' then error('Layout must be a table', 3) end
    local t = widgetType(layout)
    if NAME_OF[t] == nil then error('Invalid widget type ' .. tostring(t), 3) end
    local node = { t = NAME_OF[t], n = layout.name, id = id }
    node.p = plainProps(layout.props)
    if layout.props ~= nil then
        local c = M.widgetCursor(layout.props, menu)
        if c ~= nil then node.p._cursor = c end
    end
    local tmpl = layout.template
    if tmpl ~= nil then
        node.tp = plainProps(tmpl.props)
        if tmpl.props ~= nil then
            local c = M.widgetCursor(tmpl.props, menu)
            if c ~= nil then node.tp._cursor = c end
        end
        node.tc = buildContent(tmpl.content, id .. '/t', depth + 1, menu)
    end
    if layout.external ~= nil then node.ext = plain(layout.external) end
    local events = layout.events
    if events ~= nil then
        if type(events) ~= 'table' then error('The "events" layout field must be a table of callbacks', 3) end
        local names = {}
        for name, cb in pairs(events) do
            if type(name) == 'string' and native.isCallback(cb) then
                names[#names + 1] = name
            elseif type(name) ~= 'string' then
                print('[W] UI event key must be a string')
            else
                print('[W] UI event handler for key "' .. name .. '" must be an openmw.async.callback')
            end
        end
        if #names > 0 then node.ev = names end
    end
    nodeCallbacks[id] = { layout = layout }
    node.c = buildContent(layout.content, id, depth, menu)
    return node
end

local function renderElement(e)
    -- węzły poprzedniego drzewa elementu tracą callbacki (WidgetExtension::clearCallbacks)
    local prefix = 'e' .. e.__id
    for k in pairs(nodeCallbacks) do
        if k == prefix or string.sub(k, 1, #prefix + 1) == prefix .. '/' then nodeCallbacks[k] = nil end
    end
    local layer = e.layout.layer
    if layer ~= nil and type(layer) ~= 'string' then error('Layer must be a string', 2) end
    local tree = buildNode(e.layout, prefix, 0, e.__menu)
    local err = host('ui.render', e.__id, tree, layer or '', e.__menu)
    if err ~= nil then error(err, 2) end
end

elementCreate = function(e)
    if e.__state == STATE_NEW then
        renderElement(e)
        e.__state = STATE_CREATED
    end
end

local function elementUpdate(e)
    if e.__state == STATE_UPDATE then
        renderElement(e)
        e.__state = STATE_CREATED
    end
end

local function elementErase(e)
    if e.__state ~= STATE_DESTROYED then
        host('ui.destroy', e.__id)
        local prefix = 'e' .. e.__id
        for k in pairs(nodeCallbacks) do
            if k == prefix or string.sub(k, 1, #prefix + 1) == prefix .. '/' then nodeCallbacks[k] = nil end
        end
        rawset(e, 'layout', nil)
    end
    e.__state = STATE_DESTROYED
    elements[e.__menu][e.__id] = nil
end

ElementMeta.__index = {
    update = function(e)
        if e.__state ~= STATE_CREATED then return end
        native.addAction(function() elementUpdate(e) end, 'Update UI')
        e.__state = STATE_UPDATE
    end,
    destroy = function(e)
        if e.__state == STATE_DESTROYED then return end
        native.addAction(function() elementErase(e) end, 'Destroy UI')
        e.__state = STATE_DESTROY
    end,
}
ElementMeta.__tostring = function(e)
    local layer = e.layout and e.layout.layer
    return 'UiElement' .. ((layer and layer ~= '') and ('[' .. layer .. ']') or '')
end

local function makeElement(layout, menu, options)
    if type(layout) ~= 'table' then error('bad argument #1 to create: table expected', 3) end
    local e = setmetatable({ __element = true, __id = nextElementId, __menu = menu, __state = STATE_NEW,
        layout = layout }, ElementMeta)
    e.__noWarnUnused = options ~= nil and options.noWarnUnused or false
    nextElementId = nextElementId + 1
    elements[menu][e.__id] = e
    return e
end

M.makeElement = makeElement

-- Zdarzenie z gospodarza: WidgetExtension::triggerEvent – callback(argument, layout)
function M.dispatch(nodeId, name, arg)
    local n = nodeCallbacks[nodeId]
    if n == nil or n.layout == nil then return true end
    local events = n.layout.events
    local cb = events and events[name]
    if cb == nil or not native.isCallback(cb) then return true end
    if type(arg) == 'table' then
        if arg.position then arg.position = util.vector2(arg.position[1], arg.position[2]) end
        if arg.offset then arg.offset = util.vector2(arg.offset[1], arg.offset[2]) end
        if arg.delta then arg.delta = util.vector2(arg.delta[1], arg.delta[2]) end
        if arg.size then arg.size = util.vector2(arg.size[1], arg.size[2]) end
        if arg.__key then arg = native.makeKeyEvent(arg.__key.sym, arg.__key.scancode, arg.__key.mod) end
    end
    -- wynik true – zdarzenie idzie dalej do rodzica (WidgetExtension::propagateEvent)
    local ok, res = pcall(cb, arg, n.layout)
    if not ok then
        print('[W] ' .. name .. ' event propagation has failed: ' .. tostring(res))
        return false
    end
    return res == true
end

-- --- tryby GUI i okna (WindowManager) ----------------------------------------------------------------------
local MODES = { 'Interface', 'Container', 'Companion', 'MainMenu', 'Journal', 'Scroll', 'Book', 'Alchemy',
    'Repair', 'Dialogue', 'Barter', 'Rest', 'SpellBuying', 'Travel', 'SpellCreation', 'Enchanting', 'Recharge',
    'Training', 'MerchantRepair', 'LevelUp', 'ChargenName', 'ChargenRace', 'ChargenBirth', 'ChargenClass',
    'ChargenClassGenerate', 'ChargenClassPick', 'ChargenClassCreate', 'ChargenClassReview', 'Loading',
    'LoadingWallpaper', 'Jail', 'QuickKeysMenu' }
local MODE_SET = {}
for _, m in ipairs(MODES) do MODE_SET[m] = true end

local CONSOLE_COLOR = nil

-- --- strony ustawień (LuaUi::registerSettingsPage) ---------------------------------------------------------
local settingsPages = {}
local function registerSettingsPage(options)
    -- scriptsettings.cpp: strona to tabela opcji; pola czytane dopiero przy wyświetlaniu (LuaUi::parse)
    if type(options) ~= 'table' then error('bad argument #1 to registerSettingsPage: table expected', 2) end
    settingsPages[#settingsPages + 1] = options
    host('ui.settingsPages', M.settingsPagesInfo())
end
local function removeSettingsPage(options)
    if type(options) ~= 'table' then error('bad argument #1 to removeSettingsPage: table expected', 2) end
    for i = #settingsPages, 1, -1 do
        if settingsPages[i] == options then
            table.remove(settingsPages, i)
        end
    end
    host('ui.settingsPages', M.settingsPagesInfo())
end
function M.settingsPagesInfo()
    local out = {}
    for i, p in ipairs(settingsPages) do
        -- ensureScriptSettingsPage (0.52): strona z polem layout dostaje element przy pierwszym użyciu
        if not isElement(p.element) and type(p.layout) == 'table' then
            local e = M.makeElement(p.layout, true, nil)
            p.element = e
            native.addAction(function() elementCreate(e) end, 'Create UI')
        end
        -- LuaUi::parse: brak nazwy albo elementu – strona pozostaje (z ostrzeżeniem w dzienniku)
        out[i] = { name = type(p.name) == 'string' and p.name or '', searchHints = type(p.searchHints) == 'string' and p.searchHints or '',
            element = isElement(p.element) and p.element.__id or nil }
    end
    return out
end

-- --- kursory sprzętowe (LuaUi::CursorResource, uibindings.cpp 0.52) ----------------------------------------------
local cursors = {}                 -- resourceName → zasób
local nextCursor = 0
-- usertype CursorResource (userdata): dane w tabeli słabej
local cursorData = setmetatable({}, { __mode = 'k' })
local function cursorOf(c) return cursorData[c] end
local function makeCursor(d)
    local c = native.newProxy({
        index = function(k)
            if k == 'name' or k == 'path' or k == 'rotation' then return d[k] end
            if k == 'size' or k == 'hotspot' then return util.vector2(d[k][1], d[k][2]) end
        end,
        newindex = function() error('sol: cannot write to a readonly property', 0) end,
        tostring = function() return 'CursorResource[' .. d.name .. ']' end,
    })
    cursorData[c] = d
    return c
end
local function isCursor(v) return type(v) == 'userdata' and cursorData[v] ~= nil end
M.isCursor = isCursor
local function cursorRes(name, menu) return (menu and 'lua_menu_cursor_' or 'lua_game_cursor_') .. name end
-- findCursor(nazwa, menu): w kontekście gracza najpierw jego rejestr, potem MENU
local function findCursor(name, menu)
    return not menu and cursors[cursorRes(name, false)] or cursors[cursorRes(name, true)] or nil
end
-- kursor widżetu: props.cursor (zasób) albo props.pointer (nazwa); nil – dziedziczony
function M.widgetCursor(props, menu)
    if isCursor(props.cursor) then return cursorOf(props.cursor).res end
    if type(props.pointer) == 'string' and props.pointer ~= '' then
        local c = findCursor(props.pointer, menu)
        return c and cursorOf(c).res or cursorRes(props.pointer, menu)
    end
    return nil
end
local function vec2(v)
    local ok, x, y = pcall(function() return v.x, v.y end)
    if type(v) ~= 'userdata' or not ok or type(x) ~= 'number' or type(y) ~= 'number' then return nil end
    return { x, y }
end
local function newCursor(options, menu)
    if type(options) ~= 'table' then error('bad argument #1 to cursor: table expected', 3) end
    local path = type(options.path) == 'string' and
        (string.gsub(string.gsub(string.gsub(string.lower(options.path), '\\', '/'), '/+', '/'), '^/', '')) or ''
    if path == '' then error('Invalid cursor path', 0) end
    if host('res.exists', path) ~= true then error('Cursor texture does not exist: ' .. path, 0) end
    local size, hot = vec2(options.size), vec2(options.hotspot)
    if size == nil or hot == nil then error('Cursor size and hotspot must be vectors', 0) end
    local rot = 0
    if options.rotation ~= nil then
        rot = options.rotation
        if type(rot) ~= 'number' or rot ~= rot or rot == math.huge or rot == -math.huge then error('Value must be a finite number', 0) end
        rot = math.fmod(rot, 2 * math.pi)
        if rot < 0 then rot = rot + 2 * math.pi end
    end
    local function integral(v) return v == v and v ~= math.huge and v ~= -math.huge and math.floor(v) == v end
    if not integral(size[1]) or not integral(size[2]) or not integral(hot[1]) or not integral(hot[2]) or size[1] <= 0 or size[2] <= 0
        or hot[1] < 0 or hot[2] < 0 or hot[1] >= size[1] or hot[2] >= size[2] then
        error('Invalid cursor size or hotspot', 0)
    end
    if size[1] > 128 or size[2] > 128 then error('Cursor size cannot exceed 128 pixels', 0) end
    local name = type(options.name) == 'string' and options.name or ''
    while name == '' or options.name == nil and findCursor(name, false) do
        nextCursor = nextCursor + 1
        name = 'lua_cursor_' .. nextCursor
        if not findCursor(name, false) then break end
        name = ''
    end
    local d = { name = name, path = path, size = size, hotspot = hot, rotation = rot, res = cursorRes(name, menu), menu = menu }
    local c = makeCursor(d)
    cursors[d.res] = c
    native.addAction(function() host('ui.cursorRegister', d.res, path, size, hot, -rot * 180 / math.pi) end, 'Create cursor')
    return c
end

-- --- pakiet ------------------------------------------------------------------------------------------------
local packages = {}

function M.package(menu)
    if packages[menu] then return packages[menu] end
    local api = {}
    api._setHudVisibility = function(state)
        native.addAction(function() host('ui.setHudVisibility', state == true) end)
    end
    api._isHudVisible = function() return host('ui.isHudVisible') end
    api._getDefaultFontSize = function() return host('ui.defaultFontSize') end
    api.showMessage = function(message, options)
        if type(message) ~= 'string' then error('bad argument #1 to showMessage: string expected', 2) end
        local mode = 'ifPossible'
        if options ~= nil and options.showInDialogue ~= nil then
            mode = options.showInDialogue and 'only' or 'never'
        end
        native.addUIMessage(message, mode)
    end
    api._showInteractiveMessage = function(message, options)
        host('ui.interactiveMessage', message)
    end
    if CONSOLE_COLOR == nil then
        local function hex(s)
            return util.color.rgb(tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255,
                tonumber(s:sub(5, 6), 16) / 255)
        end
        -- MWBase::WindowManager::sConsoleColor_*
        CONSOLE_COLOR = strictReadOnly({ Default = hex('FFFFFF'), Error = hex('FF2222'), Success = hex('FF00FF'),
            Info = hex('AAAAAA') })
    end
    api.CONSOLE_COLOR = CONSOLE_COLOR
    api.printToConsole = function(message, color)
        if type(message) ~= 'string' then error('bad argument #1 to printToConsole: string expected', 2) end
        local ok, c = pcall(function() return { color.r + 0, color.g + 0, color.b + 0 } end)
        if type(color) ~= 'userdata' or not ok then
            error('bad argument #2 to printToConsole: Color expected, got ' .. type(color), 2)
        end
        native.addConsoleMessage(message .. '\n', c)
    end
    api.setConsoleMode = function(mode)
        native.addAction(function() host('ui.setConsoleMode', mode) end)
    end
    api.getConsoleMode = function() return host('ui.getConsoleMode') or '' end
    api.setConsoleSelectedObject = function(obj)
        if obj == nil then
            native.addAction(function() host('ui.setConsoleSelectedObject', nil) end)
        else
            if not isObject(obj) then error('Game object expected', 0) end
            local id = objectId(obj)
            native.addAction(function() host('ui.setConsoleSelectedObject', id) end)
        end
    end
    api.content = contentNew
    api.create = function(layout, options)
        local e = makeElement(layout, menu, options)
        native.addAction(function() elementCreate(e) end, 'Create UI')
        return e
    end
    api.updateAll = function()
        for _, e in pairs(elements[menu]) do
            if e.__state == STATE_CREATED then e.__state = STATE_UPDATE end
        end
        native.addAction(function()
            for _, e in pairs(elements[menu]) do elementUpdate(e) end
        end, 'Update all menu UI elements')
    end
    api._getMenuTransparency = function() return host('ui.menuTransparency') end
    -- warstwy (LuaUi::Layer)
    local layersTable = {
        indexOf = function(name)
            if type(name) ~= 'string' then error('bad argument #1 to indexOf: string expected, got ' .. type(name), 2) end
            local l = host('ui.layers')
            for i, n in ipairs(l) do if n.name == name then return i end end
            return nil
        end,
        insertAfter = function(afterName, name, opt)
            local interactive = true
            if type(opt) == 'table' and opt.interactive ~= nil then interactive = opt.interactive end
            native.addAction(function()
                local e = host('ui.insertLayer', afterName, name, interactive, 1)
                if e then error(e) end
            end, 'Insert after UI layer')
        end,
        insertBefore = function(beforeName, name, opt)
            local interactive = true
            if type(opt) == 'table' and opt.interactive ~= nil then interactive = opt.interactive end
            native.addAction(function()
                local e = host('ui.insertLayer', beforeName, name, interactive, 0)
                if e then error(e) end
            end, 'Insert before UI layer')
        end,
    }
    local function layerObj(i, l)
        local size = util.vector2(l.size[1], l.size[2])
        return native.newProxy({
            index = function(k) return k == 'name' and l.name or k == 'size' and size or nil end,
            tostring = function() return 'UiLayer(' .. l.name .. ')' end,
        })
    end
    local layersProxy
    layersProxy = native.newProxy({
        index = function(k)
            if type(k) == 'number' then
                local l = host('ui.layers')[k]
                if l == nil then error('Invalid layer index', 0) end           -- layers.hpp Layer::at
                return layerObj(k, l)
            end
            return layersTable[k]
        end,
        len = function() return #host('ui.layers') end,
        pairs = function()
            local l = host('ui.layers')
            return function(_, i)
                i = i + 1
                if l[i] then return i, layerObj(i, l[i]) end
            end, layersProxy, 0
        end,
        tostring = function() return 'UiLayers' end,
    })
    api.layers = layersProxy
    api.TYPE = strictReadOnly(TYPE)
    api.ALIGNMENT = strictReadOnly({ Start = 0, Center = 1, End = 2 })   -- LuaUi::Alignment (alignment.hpp)
    api.registerSettingsPage = registerSettingsPage
    api.removeSettingsPage = removeSettingsPage
    api.texture = function(options)
        local path = options and options.path
        if type(path) ~= 'string' or path == '' then error('Invalid texture path', 0) end
        local t = { path = string.lower(string.gsub(path, '\\', '/')) }
        local okO, off = pcall(function() return options.offset and { options.offset.x, options.offset.y } end)
        local okS, size = pcall(function() return options.size and { options.size.x, options.size.y } end)
        if okO then t.offset = off end
        if okS then t.size = size end
        return newTexture(t)
    end
    api.cursor = function(options) return newCursor(options, menu) end
    api.setCursor = function(c)
        if c ~= nil and not isCursor(c) then error('CursorResource or nil expected', 0) end
        native.addAction(function() host('ui.cursorOverride', c and cursorOf(c).res or '') end)
    end
    api.getCursor = function()
        local c = cursors[host('ui.cursorCurrent') or '']
        if c ~= nil and (not menu or cursorOf(c).menu) then return c end
        return nil
    end
    api.CursorMode = strictReadOnly({ CONFINED = 0, FREE = 1, LOCKED = 2 })      -- MWBase::CursorMode
    api.setCursorMode = function(mode)
        if type(mode) ~= 'number' then error('bad argument #1 to setCursorMode: number expected, got ' .. type(mode), 2) end
        native.addAction(function() host('ui.setCursorMode', mode) end)
    end
    api.getCursorMode = function() return host('ui.getCursorMode') end
    api.setCursorPosition = function(p)
        local v = vec2(p)
        if v == nil then error('bad argument #1 to setCursorPosition: Vector2 expected', 2) end
        for _, x in ipairs(v) do if x ~= x or x == math.huge or x == -math.huge then error('Vector must contain finite numbers', 0) end end
        native.addAction(function() host('ui.setCursorPosition', v) end)
    end
    api.getCursorPosition = function() local p = host('ui.getCursorPosition'); return util.vector2(p[1], p[2]) end
    api.setCursorVisible = function(v)
        if type(v) ~= 'boolean' then error('bad argument #1 to setCursorVisible: boolean expected, got ' .. type(v), 2) end
        native.addAction(function() host('ui.setCursorVisible', v) end)
    end
    api.getCursorVisible = function() return host('ui.getCursorVisible') == true end
    -- elementy główne w kolejności warstw, w warstwie od dołu do góry (Element::forEachShared, getElements)
    api.getElements = function(layer)
        if layer ~= nil and type(layer) ~= 'string' then error('bad argument #1 to getElements: string expected, got ' .. type(layer), 2) end
        local res = {}
        for _, id in ipairs(host('ui.elements', layer or '') or {}) do
            local e = elements[menu][id]
            if e ~= nil and (e.__state == STATE_CREATED or e.__state == STATE_UPDATE) then res[#res + 1] = e end
        end
        return res
    end
    api.screenSize = function()
        local s = host('ui.screenSize')
        return util.vector2(s[1], s[2])
    end
    api._getAllUiModes = function()
        local res = {}
        for _, m in ipairs(MODES) do res[m] = m end
        return res
    end
    api._getUiModeStack = function() return host('ui.modeStack') or {} end
    api._setUiModeStack = function(modes, arg)
        local newStack = {}
        for i = 1, #modes do
            local m = modes[i]
            if not MODE_SET[m] then error('Invalid mode: ' .. tostring(m), 2) end
            newStack[i] = m
        end
        if host('game.initialized') ~= true then
            for _, m in ipairs(newStack) do
                if m ~= 'MainMenu' and m ~= 'Loading' and m ~= 'LoadingWallpaper' then
                    error("Can't open UI mode " .. m .. ' when no game is loaded', 0)
                end
            end
        end
        local argId = arg ~= nil and isObject(arg) and objectId(arg) or nil
        native.addAction(function() host('ui.setModeStack', newStack, argId) end, 'Set UI modes')
    end
    api._getAllWindowIds = function()
        local res = {}
        for _, w in ipairs(host('ui.windowIds') or {}) do res[w] = w end
        return res
    end
    api._getAllowedWindows = function(mode)
        if not MODE_SET[mode] then error('Invalid mode: ' .. tostring(mode), 2) end
        local res = {}
        for _, w in ipairs(host('ui.allowedWindows', mode) or {}) do res[w] = w end
        return res
    end
    api._setWindowDisabled = function(window, disabled)
        native.addAction(function() host('ui.setWindowDisabled', window, disabled == true) end)
    end
    api._isWindowVisible = function(window)
        local v = host('ui.isWindowVisible', window)
        if v == nil then error('Invalid window name: ' .. tostring(window), 2) end
        return v
    end
    packages[menu] = readOnly(api)
    return packages[menu]
end

-- LuaUi::clearGameInterface (wczytanie / nowa gra): elementy skryptów gry znikają, menu zostaje
function M.clearGame()
    for k, c in pairs(cursors) do
        if not cursorOf(c).menu then
            cursors[k] = nil
            host('ui.cursorRemove', k)
        end
    end
    for _, e in pairs(elements[false]) do
        if e.__state ~= STATE_DESTROYED then
            host('ui.destroy', e.__id)
            e.__state = STATE_DESTROYED
        end
    end
    elements[false] = {}
    for k, n in pairs(nodeCallbacks) do
        local id = tonumber(string.match(k, '^e(%d+)'))
        if id and elements[true][id] == nil then nodeCallbacks[k] = nil end
    end
    for i = #settingsPages, 1, -1 do
        local e = settingsPages[i].element
        if isElement(e) and not e.__menu then table.remove(settingsPages, i) end
    end
end

return M
