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
    E.widths = setmetatable({}, { __index = function() error("no width") end })
    frame(function() imgui.get_window_draw_list():text(1, 2, WHITE, "漢", 20, "hud") end)
    local state, err = Gfx.state()
    eq(state, "failed", "failed"); eq(tostring(err):find("no width", 1, true) ~= nil, true, tostring(err))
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
    E.widths = {}
    settings.values.renderer = "imgui"
    frame()
    settings.values.renderer = "native"
    ready()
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
    eq(#E.live(), 4, "nothing is looked for in the tick that closes")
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
    E.ready[SCREEN] = 400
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
    local epoch = Gfx.epoch()
    frame()
    eq(Gfx.epoch(), epoch, "the same display")
    ui.display = { x = 1920, y = 1080 }
    frame()
    eq(Gfx.epoch(), epoch + 1, "another one")
    eq(screen().gui.view.props.ScreenSize.h, 1080, "the screen follows")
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
    win:text(1, 2, WHITE, "a", nil, "hud")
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

test("the lists of the fake have exactly the calls of the canvas's", function()
    world({ engine = false })
    local rec = Native.install()
    local Canvas = require("DD2DamageMeter/native/canvas")
    local canvas = Canvas.new({ px = function() return 20 end, width = function() return 1 end })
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
