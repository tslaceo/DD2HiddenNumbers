package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local ui = require("stubs/ui")
local Engine = require("stubs/gui_engine")
local Native = require("stubs/native")

local WHITE = 0xFFFFFFFF
local SCREEN, NAME = "Gui/ui01/Common/Dummy.gui", "HiddenNumbers.gui"
local E, Gfx, imgui, now, settings

-- A fresh Lua state of the mod's on a fresh game; opts.engine = false: a game without what the native look needs.
local function world(opts)
    opts = opts or {}
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    R.new()
    ui.install()
    ui.display = { x = 3440, y = 1440 }
    E = opts.engine ~= false and Engine.install(R) or nil
    Gfx = require("DD2DamageMeter/ui/gfx")
    imgui = Gfx.imgui
    now = 100
    Gfx.clock = function() return now end
    settings = { values = { renderer = opts.renderer or "native" } }
end

local function draw_some()
    imgui.push_font_size(20)
    imgui.get_window_draw_list():add_text({ 10, 20 }, WHITE, "Guts")
    imgui.pop_font_size()
end

-- One frame as the entry file runs it: the drawing, then (dt later) the game's tick.
local function frame(draw, dt)
    Gfx.begin_frame(settings)
    local native = Gfx.native()
    ;(draw or draw_some)()
    eq(Gfx.native(), native, "constant within a frame")
    Gfx.end_frame()
    now = now + (dt or 0.016)
    if E then E.late(Gfx.tick) else Gfx.tick() end
end

local function frames(n, draw, dt)
    for _ = 1, n do frame(draw, dt) end
end

local function ready()
    for _ = 1, 100 do
        if Gfx.state() == "ready" then return end
        frame()
    end
    error("not ready: " .. tostring(select(1, Gfx.state())) .. " " .. tostring(select(2, Gfx.state())))
end

local function screen()
    for _, go in ipairs(E.live(NAME)) do
        if go.gui and go.gui.path == SCREEN then return go end
    end
    return nil
end

local function texts_seen()
    local out = {}
    for _, o in ipairs(screen().gui.view.children) do
        if o.class == "Text" and o.props.Visible ~= false then out[#out + 1] = o.props.Message end
    end
    return table.concat(out, " ")
end

test("imgui's look: every field is the global imgui's of that moment, a missing one stays missing", function()
    world({ renderer = "imgui" })
    Gfx.begin_frame(settings)
    eq(Gfx.native(), false, "not native")
    for name, fn in pairs(_G.imgui) do eq(imgui[name], fn, name) end
    eq(imgui.no_such_call, nil, "nil stays nil")
    local real = _G.imgui.get_window_draw_list
    _G.imgui.get_window_draw_list = nil
    eq(imgui.get_window_draw_list, nil, "one taken away is missing at once")
    _G.imgui.get_window_draw_list = real
    eq(pcall(function() imgui.text = 1 end), false, "nobody writes into it")
    Gfx.end_frame()
end)

test("without what the native look stands on, imgui draws from the first frame on", function()
    world({ engine = false })
    eq(Gfx.available(), false, "not available")
    frame(function()
        eq(Gfx.native(), false, "the first frame is imgui's")
        draw_some()
    end)
    local s = Gfx.status()
    eq(s.state, "failed", "state"); eq(s.error, "sdk.create_resource is missing", "why"); eq(s.elements, 0, "elements")
    eq(ui.has_text("Guts"), true, "drawn by imgui")
    local epoch = Gfx.epoch()
    frames(5)
    eq(Gfx.epoch(), epoch, "nothing changes any more")
end)

test("the first frame is the game's already: recorded while the host opens, shown once it is ready", function()
    world()
    eq(Gfx.status().state, "off", "off before the first frame")
    E.late(Gfx.tick)
    eq(#E.objects, 0, "a tick before it does nothing")
    local epoch = Gfx.epoch()
    frame(function()
        eq(Gfx.native(), true, "native at once")
        eq(imgui.get_window_draw_list().native, true, "the native list")
        draw_some()
    end)
    eq(Gfx.epoch() > epoch, true, "native switched on")
    eq(ui.has_text("Guts"), false, "imgui draws nothing of it")
    eq(ui.balanced(), true, "the real font sizes are still pushed and popped")
    eq(#ui.calls_of("push_font_size"), 1, "a")
    eq(Gfx.status().state, "opening", "opening")
    epoch = Gfx.epoch()
    for _ = 1, 100 do
        if Gfx.state() == "ready" then break end
        eq(screen() == nil or screen().drawn == false, true, "nothing shows")
        frame()
    end
    eq(Gfx.state(), "ready", "ready")
    eq(Gfx.epoch() > epoch, true, "widths are to be asked again")
    eq(screen().drawn, true, "the last frame shows in that very tick"); eq(texts_seen(), "Guts", "its text")
    eq(Gfx.status().elements, 2, "the text and the ruler")
    eq(ui.has_text("Guts"), false, "imgui never drew it")
end)

test("a first frame too large for one tick: nothing shows until all of it is there; a later one shows as it comes",
    function()
        world()
        local function many(n)
            return function()
                local dl = imgui.get_window_draw_list()
                for i = 1, n do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
                draw_some()
            end
        end
        local function there()
            local n = 0
            for _, o in ipairs(screen().gui.view.children) do
                if o.props.Visible ~= false then n = n + 1 end
            end
            return n
        end
        local waited = 0
        for _ = 1, 100 do
            frame(many(200))
            if Gfx.state() == "ready" then
                if screen().drawn then break end
                waited = waited + 1
            end
        end
        eq(waited > 0, true, "it takes more than one tick"); eq(screen().drawn, true, "shown in the end")
        eq(there(), 201, "the first time it shows, every strip and the text are there")
        frame(many(500))
        eq(there() < 501, true, "a larger frame is not whole in a tick either")
        eq(screen().drawn, true, "the screen stays")
    end)

test("the settings of an older load, without the key, mean the default", function()
    world()
    settings.values.renderer = nil
    frame()
    eq(Gfx.native(), true, "native")
end)

test("text widths are the game font's, at the size pushed last", function()
    world()
    ready()
    Gfx.begin_frame(settings)
    imgui.push_font_size(30)
    imgui.push_font_size(10)
    eq(Gfx.px(), 10, "the inner size")
    local d = imgui.calc_text_size("abc")
    near(d.x, 3 * 0.6 * 10 * 1.2, 1e-9, "width"); eq(d.y, 10, "height: the size asked for")
    imgui.pop_font_size()
    near(imgui.calc_text_size("abc").x, 3 * 0.6 * 30 * 1.2, 1e-9, "the outer size again")
    imgui.pop_font_size()
    eq(Gfx.px(), 16, "imgui's own size when none is pushed")
    imgui.push_font_size(99) -- a piece that raised between its push and its pop
    Gfx.end_frame()
    frame(function() eq(Gfx.px(), 16, "forgotten by the next frame") end)
end)

test("a number is as wide in the game as asked, with the face of the title and then with the world's", function()
    world()
    local function face(one, four, space) E.widths["1"], E.widths["4"], E.widths[" "] = one, four, space end
    face(0.61, 0.61, 0.31)
    E.stretch = { [16] = 1.03, [20] = 1.02, [24] = 1.015, [60] = 1 } -- the glyphs made small come out a little wider
    ready()
    local epoch, asked = nil, {}
    -- as the ui files: a width is kept until the epoch grows
    local function width(s)
        if epoch ~= Gfx.epoch() then epoch, asked = Gfx.epoch(), {} end
        asked[s] = asked[s] or Gfx.number_width(s, 20, "scene")
        return asked[s]
    end
    local function draw()
        for i, s in ipairs({ "11 414 / 11 111", "44 444 / 40 404" }) do
            imgui.get_window_draw_list():number(500 - width(s), 30 * i, WHITE, s, 20, "scene")
        end
    end
    local display_size = sdk.find_type_definition("via.gui.Text"):get_method("get_DisplaySize()")
    local function check(what)
        local widths = {}
        for _, o in ipairs(screen().gui.view.children) do
            if o.class == "Text" and o.props.Visible ~= false then
                o.measured = nil        -- as wide as it is drawn now, in the face of this moment
                widths[#widths + 1] = display_size:call(o).w
                near(o.props.Position.x + widths[#widths], 500, 0.7, what .. ": the right edge")
            end
        end
        eq(#widths, 2, what .. ": two texts"); near(widths[1], widths[2], 0.33, what .. ": of one width")
    end
    frames(3, draw)
    check("the title's")
    face(0.504, 0.497, 0.328)
    Gfx.scene_changed()
    frames(60, draw)
    eq(Gfx.state(), "ready", "it went on")
    check("the world's")
end)

test("when no frame comes for thirty ticks everything is hidden, and the next frame brings it back", function()
    world()
    ready()
    frame()
    for _ = 1, 29 do E.late(Gfx.tick) end
    eq(screen().drawn, true, "still there")
    for _ = 1, 3 do E.late(Gfx.tick) end
    eq(screen().drawn, false, "hidden")
    frame()
    eq(screen().drawn, true, "back")
    frame(function() end)
    eq(texts_seen(), "", "an empty frame shows nothing")
end)

test("the setting switched to imgui destroys the host, switched back opens it anew", function()
    world()
    ready()
    local epoch = Gfx.epoch()
    settings.values.renderer = "imgui"
    ui.clear_calls()
    frame(function()
        eq(Gfx.native(), false, "imgui from this frame on")
        draw_some()
    end)
    eq(ui.has_text("Guts"), true, "drawn by imgui")
    eq(#E.live(), 0, "nothing of the mod's is left in the game"); eq(Gfx.state(), "off", "off")
    eq(Gfx.epoch() > epoch, true, "the epoch grew")
    local writes = E.writes
    frames(5)
    eq(E.writes, writes, "and nothing is written")
    settings.values.renderer = "native"
    frame()
    eq(Gfx.native(), true, "back at once")
    ready()
    eq(texts_seen(), "Guts", "shown")
end)

test("a write that raises fails the host once: all is destroyed and imgui draws the next frame", function()
    world()
    ready()
    local method = sdk.find_type_definition("via.gui.Text"):get_method("set_Message")
    local call = method.call
    rawset(method, "call", function() error("no message") end)
    frame(function() imgui.get_window_draw_list():text(1, 2, WHITE, "漢", 20, "scene") end)
    local state, err = Gfx.state()
    eq(state, "failed", "failed"); eq(tostring(err):find("no message", 1, true) ~= nil, true, tostring(err))
    eq(#E.live(), 0, "nothing left")
    local objects = #E.objects
    local epoch = Gfx.epoch()
    frame(function()
        eq(Gfx.native(), false, "imgui draws")
        draw_some()
    end)
    eq(Gfx.epoch() > epoch, true, "the epoch grew"); eq(ui.has_text("Guts"), true, "drawn")
    frames(50)
    Gfx.scene_changed()
    frames(50)
    eq(#E.objects, objects, "never tried again by itself")
    eq(select(2, Gfx.state()), err, "the first error is kept")
    rawset(method, "call", call)
    settings.values.renderer = "imgui"
    frame()
    settings.values.renderer = "native"
    ready()
end)

-- The elements of the screen itself that are seen, by class.
local function count_seen(class)
    local n = 0
    for _, o in ipairs(screen().gui.view.children) do
        if o.class == class and o.props.Visible ~= false then n = n + 1 end
    end
    return n
end

-- What the game can refuse of an element that shows a look of its own, each as a switch: on(class) before the first
-- frame gives set(refused).
local function setter(name)
    return function(class)
        local refused, plain = false, sdk.find_type_definition("via.gui." .. class):get_method(name)
        local fn = plain.fn
        R.method("via.gui." .. class, plain.sig, function(...)
            if refused then error(name .. " raised") end
            return fn(...)
        end)
        return function(on) refused = on end
    end
end
local REFUSALS = {
    ["no instance"] = function(class)
        local refused, create = false, sdk.create_instance
        sdk.create_instance = function(name)
            if refused and name == "via.gui." .. class then return nil end
            return create(name)
        end
        return function(on) refused = on end
    end,
    ["the screen"] = function(class)
        local refused = false
        local add = sdk.find_type_definition("via.gui.View"):get_method("addChildByScript")
        local fn = add.fn
        R.method("via.gui.TransformObject", add.sig, function(parent, child)
            if refused and child.class == class then return false end
            return fn(parent, child)
        end)
        return function(on) refused = on end
    end,
}
for _, name in ipairs({ "copyProperties", "set_ControlPoint", "set_Rotation", "set_Visible", "set_MaskType",
        "set_Position", "set_Size", "set_Color", "set_Priority" }) do
    REFUSALS[name] = setter(name)
end

local function draw_lines(length)
    local bg = imgui.get_background_draw_list()
    bg:seam("items_line", 100, 200, 100 + length, 200)
    bg:seam("items_line", 100, 200, 100, 260)
    draw_some()
end

test("a line of the game's that it refuses: plain strips from the next frame on, all the rest stays the game's",
    function()
    for what, on in pairs(REFUSALS) do
        world()
        on("Material")(true)
        ready()
        local function draw() draw_lines(600) end
        frame(draw)
        eq(Gfx.state(), "ready", what .. ": the game goes on drawing (" .. tostring(select(2, Gfx.state())) .. ")")
        local s = Gfx.status()
        eq(table.concat(s.lost, ","), "items_line", what .. ": told"); eq(s.reasons.items_line ~= nil, true, "with why")
        eq(texts_seen(), "Guts", what .. ": the rest is there")
        frame(draw)
        eq(Gfx.native(), true, what .. ": native"); eq(count_seen("Rect"), 2, what .. ": two strips")
        -- the one that is refused even that cannot be hidden
        if what ~= "set_Visible" then eq(count_seen("Material"), 0, what .. ": nothing left of the line") end
        local made, objects = #E.elements, #E.objects
        frames(500, draw, 0.25)
        Gfx.scene_changed()
        frames(500, draw, 0.25)
        eq(#E.elements, made, what .. ": not tried again"); eq(#E.objects, objects, what .. ": nor its screen opened")
        eq(Gfx.state(), "ready", what .. ": still the game's"); eq(select(3, Gfx.state()), 1, what .. ": told once")
    end
end)

test("a screen of the lines' that the game does not have: plain strips, the other screen's lines are the game's",
    function()
    world()
    E.screens[require("DD2DamageMeter/native/skin").DONORS.items_line.path] = nil
    ready()
    local function draw()
        imgui.get_background_draw_list():seam("guild_line", 300, 200, 300, 260)
        draw_lines(600)
    end
    for _, when in ipairs({ "while it is waited for", "given up", "after a scene change" }) do
        frame(draw)
        frame(draw)
        eq(Gfx.state(), "ready", when .. ": the game draws")
        eq(count_seen("Rect"), 2, when .. ": two strips"); eq(count_seen("Material"), 1, when .. ": the guild's line")
        eq(texts_seen(), "Guts", when .. ": the rest")
        if when == "given up" then Gfx.scene_changed() end
        frames(100, draw, 0.25)
        eq(table.concat(Gfx.status().lost, ","), "items_line", when .. ": told in the end")
    end
end)

test("lines that were there and are refused while they are shown: all of them are strips then", function()
    for what, on in pairs(REFUSALS) do
        if what:find("^set_[PS]") then          -- the ones written again when a line is another
            world()
            local refuse = on("Material")
            ready()
            frame(function() draw_lines(600) end)
            eq(count_seen("Material"), 2, what .. ": the game's lines"); eq(count_seen("Rect"), 0, "no strips")
            refuse(true)
            local function draw()
                imgui.get_background_draw_list():add_text({ 1, 2 }, WHITE, "first")
                imgui.get_background_draw_list():seam("guild_line", 300, 200, 300, 260)
                imgui.get_background_draw_list():seam("items_line", 300, 200, 400, 200)
                draw_lines(500)
            end
            frame(draw)
            eq(Gfx.state(), "ready", what .. ": the game goes on drawing")
            frame(draw)
            eq(count_seen("Material"), 0, what .. ": no line")
            eq(count_seen("Rect"), 4, what .. ": strips"); eq(texts_seen(), "Guts first", what .. ": the rest")
        end
    end
end)

test("the leather and the bar's frames refused: only they are missing, and the game goes on drawing", function()
    world()
    REFUSALS.copyProperties("Texture")(true)
    REFUSALS.copyProperties("Scale9Grid")(true)
    ready()
    local function draw()
        local dl = imgui.get_window_draw_list()
        dl:leather(100, 100, 900, 600)
        dl:gauge(200, 200, 300, 6, 0.5, WHITE, 1)
        draw_some()
    end
    frame(draw)
    eq(Gfx.state(), "ready", "the game goes on drawing")
    frames(2, draw)
    local s = Gfx.status()
    table.sort(s.lost)
    eq(s.state, "ready", tostring(s.error)); eq(table.concat(s.lost, ","), "base,glow,leather", "told")
    eq(count_seen("Texture"), 0, "no leather"); eq(count_seen("Panel"), 2, "its dark edge and the bar")
    eq(texts_seen(), "Guts", "the text on it")
end)

-- The strips on the bar's panel that are seen and lie under its line, and its looks of the game's.
local function on_the_bar()
    local strips, looks = 0, 0
    for _, panel in ipairs(screen().gui.view.children) do
        for _, o in ipairs(panel.class == "Panel" and panel.children or {}) do
            local seen = o.props.Visible ~= false
            if seen and o.class == "Rect" and o.props.Priority < 20 then strips = strips + 1 end
            if seen and o.class == "Scale9Grid" then looks = looks + 1 end
        end
    end
    return strips, looks
end

test("a bar's frames that the game refuses: plain strips at once, from the next frame on if they were shown",
    function()
    local when_shown = { set_Position = true, set_Size = true, set_Color = true }
    for name, on in pairs(REFUSALS) do
        world()
        on("Scale9Grid")(true)
        ready()
        local function draw_bar() imgui.get_window_draw_list():gauge(200, 200, 300, 6, 0.5, WHITE, 1) end
        frame(draw_bar)
        if when_shown[name] then frame(draw_bar) end
        eq(Gfx.state(), "ready", name .. ": the game goes on drawing"); eq((on_the_bar()), 2, name .. ": two strips")
    end
    for _, name in ipairs({ "set_Size", "set_Color", "set_Visible" }) do
        world()
        local refuse = REFUSALS[name]("Scale9Grid")
        ready()
        local share, color = 0.5, WHITE
        local function draw() imgui.get_window_draw_list():gauge(200, 200, 300, 6, share, color, 1) end
        frame(draw)
        local strips, looks = on_the_bar()
        eq(strips, 0, name .. ": no strips"); eq(looks, 2, name .. ": the game's")
        refuse(true)
        share, color = name == "set_Visible" and 0 or 0.25, 0xFF0000FF
        frame(draw)
        share = 0.75
        frames(2, draw)
        eq(Gfx.state(), "ready", name .. ": the game goes on drawing")
        local lost = {}
        for _, art in ipairs(Gfx.status().lost) do lost[art] = true end
        strips, looks = on_the_bar()
        eq(lost.glow, true, name .. ": the colour is refused"); eq(strips, lost.base and 2 or 1, name .. ": strips")
    end
end)

test("looks whose screens the game loads only minutes after the world is there: the bars and lines drawn get them",
    function()
    world()
    local DONORS = require("DD2DamageMeter/native/skin").DONORS
    for art, donor in pairs(DONORS) do E.unloaded[donor.path] = art ~= "leather" or nil end
    ready()
    local function draw()
        imgui.get_window_draw_list():gauge(200, 200, 300, 6, 0.5, WHITE, 1)
        draw_lines(600)
    end
    frames(40, draw, 0.25)
    Gfx.scene_changed()
    for _, when in ipairs({ "at once", "ten seconds later", "minutes later" }) do
        frames(2, draw)
        local strips, looks = on_the_bar()
        eq(strips, 2, when .. ": the bar has its colour and its dark base"); eq(looks, 0, when .. ": not the game's")
        eq(count_seen("Rect"), 2, when .. ": plain lines"); eq(count_seen("Material"), 0, when .. ": not the game's")
        frames(when == "at once" and 44 or 400, draw, 0.25)
    end
    eq(select(3, Gfx.state()), 4, "four are missing")
    E.unloaded = {}
    frames(24, draw, 0.25)
    local strips, looks = on_the_bar()
    eq(strips, 0, "no strips any more"); eq(looks, 2, "the bar's own")
    eq(count_seen("Rect"), 0, "no plain lines"); eq(count_seen("Material"), 2, "the game's")
    eq(select(3, Gfx.state()), 0, "nothing is missing")
end)

test("a drawing part that raised in a native frame hands the next frame to imgui", function()
    world()
    Gfx.fail("outside of a frame")
    ready()
    Gfx.fail("still outside")
    eq(Gfx.state(), "ready", "nothing happened")
    frame(function()
        Gfx.fail("overlay: a nil")
        eq(Gfx.native(), true, "this frame stays as it is")
    end)
    eq(Gfx.state(), "failed", "failed"); eq(select(2, Gfx.state()), "overlay: a nil", "why")
    eq(#E.live(), 0, "destroyed by the tick")
    frame(function()
        eq(Gfx.native(), false, "imgui")
        Gfx.fail("imgui's own")
    end)
    eq(select(2, Gfx.state()), "overlay: a nil", "an error of imgui's look is no failure of the host")
end)

test("switched to imgui while the screen could not be asked whether it is there: it is gone all the same", function()
    world()
    ready()
    settings.values.renderer = "imgui"
    E.unsure = true
    frame()
    eq(#E.live(), 6, "nothing is looked for in the tick that closes")
    E.unsure = nil
    frame()
    eq(#E.live(), 0, "nothing of the mod's is left in the game"); eq(Gfx.state(), "off", "off")
end)

test("a REFramework without add_ref_permanent: imgui draws", function()
    world()
    E.no_permanent = true
    frame()
    frame()
    eq(Gfx.native(), false, "imgui"); eq(ui.has_text("Guts"), true, "drawn")
    eq(select(2, Gfx.state()), "add_ref_permanent is missing", "why"); eq(#E.objects, 0, "nothing made")
    eq(Gfx.available(), false, "known from now on")
end)

test("a frame with more than there is room for: said, apart from what was not found", function()
    world()
    ready()
    local lost = select(3, Gfx.state())
    eq(select(4, Gfx.state()), nil, "room"); eq(Gfx.status().limit, nil, "room")
    local function many()
        local dl = imgui.get_window_draw_list()
        for i = 1, 1600 do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
    end
    frames(40, many)
    eq(Gfx.state(), "ready", "it goes on"); eq(select(3, Gfx.state()), lost, "nothing more was not found")
    eq(select(4, Gfx.state()), 1500, "the most there can be"); eq(Gfx.status().limit, 1500, "told")
end)

test("a script reset hides the screen from anywhere", function()
    world()
    Gfx.on_reset()
    ready()
    Gfx.on_reset()
    eq(screen().drawn, false, "hidden")
end)

test("a host slow to open: imgui after two seconds, the game's look again when it is ready", function()
    world()
    E.ready[SCREEN] = 200         -- 3.2 s
    local text = "old"
    local function draw()
        imgui.push_font_size(20)
        imgui.get_window_draw_list():add_text({ 10, 20 }, WHITE, text)
        imgui.pop_font_size()
    end
    frames(100, draw)
    eq(Gfx.native(), true, "1.6 s: still waiting")
    frames(40, draw)
    eq(Gfx.native(), false, "imgui meanwhile"); eq(Gfx.state(), "opening", "still opening")
    text = "new"
    for _ = 1, 500 do
        if Gfx.state() == "ready" then break end
        frame(draw)
        eq(screen() == nil or not screen().drawn, true, "the frame from before never comes up beside imgui's")
    end
    eq(Gfx.state(), "ready", "ready")
    frame(draw)
    eq(Gfx.native(), true, "the game's look"); eq(texts_seen(), "new", "with the frame of now")
end)

test("a game that never ticks is not waited for", function()
    world()
    for _ = 1, 125 do
        Gfx.begin_frame(settings)
        Gfx.end_frame()
    end
    eq(Gfx.native(), false, "imgui draws")
    frame()
    frame()
    eq(Gfx.native(), true, "until ticks come")
end)

test("a host that was not ready in time is tried again after a scene change", function()
    world()
    E.ready[SCREEN] = false
    frames(700)
    eq(Gfx.state(), "failed", "failed")
    E.ready[SCREEN] = nil
    Gfx.scene_changed()
    frame()
    eq(Gfx.native(), true, "native again")
    ready()
end)

test("another world: the screen comes back with the last frame, without imgui in between", function()
    world()
    ready()
    for _, go in ipairs(E.live()) do E.kill(go) end
    for _ = 1, 100 do
        frame()
        eq(Gfx.native(), true, "native all the time")
        if Gfx.state() == "ready" then break end
    end
    eq(texts_seen(), "Guts", "shown again")
end)

test("another display size grows the epoch", function()
    world()
    ready()
    frames(2)       -- the stretch of the glyphs it draws with is measured
    local epoch = Gfx.epoch()
    frame()
    eq(Gfx.epoch(), epoch, "the same display")
    ui.display = { x = 1920, y = 1080 }
    frame()
    eq(Gfx.epoch() > epoch, true, "another one")
    epoch = Gfx.epoch()
    frames(3)
    eq(Gfx.epoch(), epoch, "once")
    eq(screen().gui.view.props.ScreenSize.h, 1080, "the screen follows")
end)

local DISPLAYS = { { 1280, 720, 2 / 3 }, { 1280, 800, 2 / 3 }, { 1600, 900, 5 / 6 }, { 1920, 1080, 1 },
    { 1920, 1200, 1 }, { 2560, 1440, 4 / 3 }, { 3440, 1440, 4 / 3 }, { 3840, 2160, 2 }, { 5120, 1440, 4 / 3 } }

test("the sizes follow the display, by its width or its height, whichever leaves less room", function()
    world()
    for _, look in ipairs({ "native", "imgui" }) do
        settings.values.renderer = look
        frame()
        for _, d in ipairs(DISPLAYS) do
            ui.display = { x = d[1], y = d[2] }
            local f, known = Gfx.factor()
            near(f, d[3], 1e-12, look .. " " .. d[1] .. "x" .. d[2]); eq(known, true, "known")
            near(Gfx.scale({ scale = 1.5, scale_by_display = true }), 1.5 * d[3], 1e-12, "the setting times it")
            near(Gfx.scale({ scale = 1.5 }), 1.5 * d[3], 1e-12, "settings of an older load too")
            eq(Gfx.scale({ scale = 1.5, scale_by_display = false }), 1.5, "a scale still in pixels alone")
        end
    end
    ui.display = { x = 1920, y = 1080 }
    eq(Gfx.scale({ scale = 0.85, scale_by_display = true }), 0.85, "at 1920x1080 exactly the setting")
end)

test("a display that cannot be asked or is no size (a minimized game): the last one known, before that 1", function()
    world()
    local real = _G.imgui.get_display_size
    _G.imgui.get_display_size = nil
    local f, known = Gfx.factor()
    _G.imgui.get_display_size = real
    eq(f, 1, "without the call"); eq(known, false, "not known")
    ui.display = { x = 0, y = 0 }
    f, known = Gfx.factor()
    eq(f, 1, "no size"); eq(known, false, "not known either")
    ui.display = { x = 3840, y = 2160 }
    eq(Gfx.factor(), 2, "4K")
    for _, bad in ipairs({ { 0, 0 }, { 0 / 0, 1080 }, { 1920, 0 / 0 }, { math.huge, math.huge }, { -5, 20 },
        { "a", "b" } }) do
        ui.display = { x = bad[1], y = bad[2] }
        f, known = Gfx.factor()
        eq(f, 2, "kept at " .. tostring(bad[1]) .. "x" .. tostring(bad[2])); eq(known, false, "but not known now")
    end
end)

test("imgui's look clears away once what an earlier script state left", function()
    world({ renderer = "imgui" })
    local left = E.other(NAME)
    frame()
    eq(left.dead, true, "destroyed"); eq(#E.objects, 1, "nothing made"); eq(Gfx.state(), "off", "off")
end)

test("nothing drawn outside of a frame shows", function()
    world()
    ready()
    -- after the frame, before the tick that shows it
    Gfx.begin_frame(settings)
    draw_some()
    Gfx.end_frame()
    imgui.get_window_draw_list():add_text({ 1, 1 }, WHITE, "outside")
    imgui.get_background_draw_list():add_text({ 1, 1 }, WHITE, "outside")
    E.late(Gfx.tick)
    eq(texts_seen(), "Guts", "the frame as it was handed over")
    imgui.get_window_draw_list():add_text({ 1, 1 }, WHITE, "outside")
    frame()
    eq(texts_seen(), "Guts", "the frame's own")
    imgui.get_window_draw_list():add_text({ 1, 1 }, WHITE, "outside")
    E.late(Gfx.tick)
    eq(texts_seen(), "Guts", "still")
    Gfx.end_frame()
    E.late(Gfx.tick)
    eq(texts_seen(), "Guts", "an end without a beginning hands nothing over")
end)

test("the fake for the ui files' tests", function()
    world({ engine = false })
    local epoch = Gfx.epoch()
    local rec = Native.install()
    eq(Gfx.native(), true, "native"); eq(Gfx.epoch() > epoch, true, "the epoch grew")
    Gfx.begin_frame(settings)
    eq(Gfx.native(), true, "whatever the host says"); eq(Gfx.state(), "off", "which is left alone")
    imgui.push_font_size(20)
    near(imgui.calc_text_size("абвг").x, 40, 1e-9, "half the size a character")
    eq(imgui.calc_text_size("a").y, 20, "y")
    rec.width = function(s, size) return #s * size end
    near(imgui.calc_text_size("ab").x, 40, 1e-9, "the test's own width")
    local win, back = imgui.get_window_draw_list(), imgui.get_background_draw_list()
    eq(win, rec.window, "window"); eq(back, rec.back, "back")
    win:text(1, 2, WHITE, "a", nil, "scene")
    back:gauge(1, 2, 3, 4, 0.5, WHITE, 1)
    win:add_rect_filled({ 1, 2 }, { 3, 4 }, WHITE)
    imgui.pop_font_size()
    eq(rec.calls[1].fn, "text", "fn"); eq(rec.calls[1].layer, "window", "layer"); eq(rec.calls[1].px, 20, "the size")
    eq(rec.calls_of("gauge", "back")[1].share, 0.5, "by name"); eq(rec.calls_of("gauge", "window")[1], nil, "by list")
    eq(rec.calls[3].x1, 3, "a point's numbers"); eq(rec.find_text("a"), rec.calls[1], "found")
    eq(pcall(function() win:add_circle() end), false, "a call the contract has not")
    eq(pcall(function() win:gauge(1, 2, nil, 4, 1, WHITE) end), false, "a number missing")
    eq(#rec.calls, 3, "neither is recorded")
    Gfx.end_frame()
    Gfx.tick()
    rec.remove()
    eq(Gfx.native(), false, "ended"); eq(imgui.get_window_draw_list, _G.imgui.get_window_draw_list, "imgui's again")
end)

test("Gfx.fade in REFramework's look: the colours of every call have their share, sizes and points stay", function()
    world({ renderer = "imgui" })
    Gfx.begin_frame(settings)
    Gfx.fade(0.5)
    local win, back = imgui.get_window_draw_list(), imgui.get_background_draw_list()
    win:add_text({ 1, 2 }, 0xCC112233, "a")
    win:add_rect_filled({ 1, 2 }, { 3, 4 }, 0xCC112233, 5, 0)
    back:add_quad({ 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, 0xCC112233, 2)
    back:add_quad_filled({ 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, 0xCC112233)
    win:add_rect_filled_multi_color({ 1, 2 }, { 3, 4 }, 0xCC112233, 0x00112233, 0x00112233, 0xCC112233)
    Gfx.fade(1)
    imgui.get_window_draw_list():add_text({ 1, 2 }, 0xCC112233, "whole")
    local seen = {}
    for _, c in ipairs(ui.calls) do
        if c.fn:find("^add_") then seen[#seen + 1] = c end
    end
    eq(#seen, 6, "all of them")
    for i = 1, 4 do eq(seen[i].col, 0x66112233, seen[i].fn .. ": half as strong, the same colour") end
    local g = seen[5]
    eq(string.format("%08X %08X %08X %08X", g.ul, g.ur, g.br, g.bl), "66112233 00112233 00112233 66112233",
        "each corner of a gradient has its share")
    eq(seen[6].col, 0xCC112233, "after it: whole")
    -- one that was never ended does not last
    Gfx.fade(0.5)
    Gfx.end_frame()
    ui.clear_calls()
    Gfx.begin_frame(settings)
    imgui.get_window_draw_list():add_text({ 1, 2 }, 0xCC112233, "next")
    eq(ui.calls_of("add_text")[1].col, 0xCC112233, "the next frame is whole")
    Gfx.end_frame()
end)

test("Gfx.seen: in the game's look only when its screen is ready and the game goes on", function()
    world({ renderer = "imgui" })
    frame()
    eq(Gfx.seen(), true, "REFramework's: always")
    world()
    Gfx.begin_frame(settings)
    eq(Gfx.seen(), false, "not ready yet")
    Gfx.end_frame()
    ready()
    frame()
    eq(Gfx.seen(), true, "ready")
    for _ = 1, 40 do                     -- frames, but no tick of the game's
        Gfx.begin_frame(settings)
        draw_some()
        Gfx.end_frame()
    end
    eq(Gfx.seen(), false, "nothing is shown any more")
    frame()
    eq(Gfx.seen(), true, "it goes on")
end)

-- A frame with a number that goes with something in the world, and where the game has it.
local function draw_tied()
    imgui.get_background_draw_list():number(100, 200, WHITE, "77", 20, "scene", nil, "bar")
end

local function number_x()
    for _, o in ipairs(screen().gui.view.children) do
        if o.class == "Text" and o.props.Message == "77" then return o.props.Position.x end
    end
end

test("after LateUpdateBehavior a number with a tie goes where it is told, whatever tick did before", function()
    world()
    local asked, x = 0, 150
    local function place(tie)
        eq(tie, "bar", "its tie")
        asked, x = asked + 1, x + 1
        return x, 200
    end
    local function follow() return E.late(Gfx.follow, place) end
    eq(follow(), nil, "before the first frame")
    frame(draw_tied)
    eq(Gfx.state(), "opening", "opening")
    eq(follow(), nil, "while it opens"); eq(asked, 0, "nothing asked")
    ready()
    frame()
    local from = #R.calls
    eq(follow(), nil, "a frame without such a number"); eq(asked, 0, "nothing asked")
    eq(#R.calls, from, "not one game call")
    frame(draw_tied)
    eq(number_x(), 100, "tick puts it where the frame has it")
    eq(follow(), nil, "no error"); eq(number_x(), 151, "it goes")
    E.late(Gfx.tick)
    follow()
    eq(number_x(), 152, "the same frame shown again: where it is told, nothing added")
    frame(draw_tied)
    eq(number_x(), 100, "the next frame has it at its own place again")
    -- the game has destroyed the screen since the tick: a write on it would raise
    E.kill(screen())
    asked = 0
    eq(follow(), nil, "no error"); eq(asked, 0, "nothing asked")
end)

test("after LateUpdateBehavior nothing is asked while nothing is seen: hidden, reset, imgui's look", function()
    world()
    ready()
    frame(draw_tied)
    local function quiet(what)
        local from = #R.calls
        eq(Gfx.follow(function() error("asked") end), nil, what); eq(#R.calls, from, what .. ": no game call")
    end
    for _ = 1, 31 do E.late(Gfx.tick) end
    eq(screen().drawn, false, "no frame came")
    quiet("hidden")
    frame(draw_tied)
    Gfx.on_reset()
    quiet("a script reset")
    frame(draw_tied)
    Gfx.begin_frame(settings)
    draw_tied()
    Gfx.fail("boom")
    Gfx.end_frame()
    eq(screen().drawn, true, "still there")
    quiet("a look just given up")
    settings.values.renderer = "imgui"
    frame()
    quiet("imgui")
    world({ engine = false })
    frame(draw_some)
    quiet("the game's look cannot be had")
end)

test("an error after LateUpdateBehavior is told once; the look stays, the number is where tick puts it", function()
    world()
    ready()
    frame(draw_tied)
    local tries = 0
    local function boom()
        tries = tries + 1
        error("boom")
    end
    eq(tostring(E.late(Gfx.follow, boom)):find("boom", 1, true) ~= nil, true, "told")
    for _ = 1, 20 do
        frame(draw_tied)
        eq(E.late(Gfx.follow, boom), nil, "not again")
    end
    eq(tries, 1, "not tried again"); eq(Gfx.state(), "ready", "the look stays"); eq(number_x(), 100, "in its place")
    Gfx.scene_changed()
    frame(draw_tied)
    eq(E.late(Gfx.follow, function() return 120, 200 end), nil, "a scene change: tried again")
    eq(number_x(), 120, "it goes")
    -- a write the game refuses: the next tick makes up for it
    local set = R.type("via.gui.Text"):get_method("set_Position")
    local fn = set.fn
    set.fn = function() error("refused") end
    eq(tostring(E.late(Gfx.follow, function() return 140, 200 end)):find("refused", 1, true) ~= nil, true, "told")
    set.fn = fn
    eq(number_x(), 120, "not written")
    frame(function() imgui.get_background_draw_list():number(140, 200, WHITE, "77", 20, "scene", nil, "bar") end)
    eq(number_x(), 140, "written by the tick")
end)

test("the lists of the fake have exactly the calls of the canvas's", function()
    world({ engine = false })
    local rec = Native.install()
    local Canvas = require("DD2DamageMeter/native/canvas")
    local canvas = Canvas.new({ px = function() return 20 end, width = function() return 1 end,
        epoch = function() return 0 end })
    local real, faked = {}, {}
    for name, v in pairs(getmetatable(canvas.window).__index) do
        if type(v) == "function" then real[#real + 1] = name end
    end
    for name, v in pairs(rec.window) do
        if type(v) == "function" then faked[#faked + 1] = name end
    end
    table.sort(real); table.sort(faked)
    eq(table.concat(faked, " "), table.concat(real, " "), "calls")
    eq(canvas.window.native and canvas.back.native and rec.back.native, true, "all say they are native")
    rec.remove()
end)

T.finish()
