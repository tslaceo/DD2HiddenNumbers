package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- game/mouse.lua: where the mouse is on the mod's screen, its presses and its wheel, and the game's cursor, shown for
-- the screen and as it was after it.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local MouseStub = require("stubs/mouse")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Mouse = require("DD2DamageMeter/game/mouse")

local corner = Gfx.corner
local P

local function game(o)
    Mouse.show(false)
    R.new()
    P = MouseStub.install(R, o)
    Gfx.corner = function() end
    R.state.drawing_ui = true
    Mouse.read()                       -- forgets what an earlier test read
    R.state.drawing_ui = false
end

test("the place, the presses as they begin, the way the wheel is turned", function()
    for _, o in ipairs({ {}, { device = "get_Device" } }) do
        game(o)
        P.buttons = 1
        local m = Mouse.read()
        eq(m.x .. " " .. m.y, "100 50", "the place"); eq(m.moved, false, "not moved since nothing")
        eq(m.left, false, "down when it was first read: no press")
        P.buttons = 3
        m = Mouse.read()
        eq(m.left, false, "held"); eq(m.right, true, "the right one went down")
        eq(Mouse.read().right, false, "once")
        P.buttons = 0
        Mouse.read()
        P.buttons, P.x = 1, 110
        m = Mouse.read()
        eq(m.left, true, "the left one"); eq(m.moved, true, "moved"); eq(m.x, 110, "there")
        eq(Mouse.read().moved, false, "at rest")
        for turn, want in pairs({ [0] = 0, [120] = 1, [-240] = -1, [0.5] = 1 }) do
            P.wheel = turn
            eq(Mouse.read().wheel, want, "the wheel at " .. turn)
        end
    end
end)

test("with black beside the picture the place is the picture's", function()
    game()
    Gfx.corner = function() return 80, 20 end
    local m = Mouse.read()
    eq(m.x .. " " .. m.y, "20 30", "from its corner")
end)

test("nothing while REFramework's menu is open, and no press or move out of what was before it", function()
    game()
    Mouse.read()
    R.state.drawing_ui = true
    eq(Mouse.read(), nil, "the menu's mouse")
    R.state.drawing_ui = false
    P.buttons, P.x = 1, 500
    local m = Mouse.read()
    eq(m.left, false, "no press"); eq(m.moved, false, "no move")
end)

test("where imgui has it, for the time REFramework's menu is open; nil when it does not say", function()
    game()
    R.state.drawing_ui = true
    eq(Mouse.in_menu(), nil)
    P.at_imgui = { x = 640, y = 360 }
    local x, y = Mouse.in_menu()
    eq(x, 640); eq(y, 360)
    P.at_imgui = { x = 0.5, y = 0.5 }
    eq(Mouse.in_menu(), nil, "in other units")
    imgui.get_mouse = nil
    eq(Mouse.in_menu(), nil, "a REFramework without that call")
end)

test("the place: the cursor's in the window, else the device's, else imgui's; whole pixels, or it is none", function()
    game()
    P.at_device, P.at_imgui = { x = 5, y = 6 }, { x = 7, y = 8 }
    eq(Mouse.read().x, 100, "the cursor's")
    P.x = nil
    eq(Mouse.read().x, 5, "the device's")
    -- a part of the picture, from -1 to 1: other units
    P.x, P.y, P.at_device = 0.25, -0.5, { x = 0.25, y = -0.5 }
    eq(Mouse.read().x, 7, "imgui's")
    P.at_imgui = nil
    eq(Mouse.read(), nil, "none")
    P.x, P.y = 0, 0
    eq(Mouse.read().x, 0, "the corner is a place")
    R.method("via.hid.Mouse", "get_ViewCursorPosition", function() return { x = 3, y = 4 } end, { static = true })
    eq(Mouse.read().y, 4, "read either way REFramework gives it")
end)

test("a game that does not tell: nil; the place alone may come from imgui", function()
    local ways = {
        ["no buttons"] = function() P.buttons = nil end,
        ["no place"] = function() P.x = nil end,
        ["a place that is none"] = function() P.x = 0 / 0 end,
        ["a place far out"] = function() P.y = 1 / 0 end,
        ["it raises"] = function() P.raising = true end,
        ["no device"] = function() R.native("via.hid.Mouse", nil) end,
        ["no such type"] = function() R.undeclare("via.hid.Mouse") end,
    }
    for name, way in pairs(ways) do
        game()
        way()
        eq(Mouse.read(), nil, name)
    end
    game()
    P.x, P.at_imgui = nil, { x = 7, y = 8 }
    eq(Mouse.read().x, 7, "imgui's place with the game's buttons")
    P.wheel = "up"
    eq(Mouse.read().wheel, 0, "a wheel that is none")
end)

test("the right button down: the game's word, else imgui's", function()
    game()
    eq(Mouse.right_down(), false, "up")
    P.buttons = 2
    eq(Mouse.right_down(), true, "down")
    P.buttons, P.imgui_right = 1, true
    eq(Mouse.right_down(), false, "the game's word first")
    P.raising = true
    eq(Mouse.right_down(), true, "it says nothing: imgui's")
    imgui.is_mouse_down = nil
    eq(Mouse.right_down(), false, "nobody tells")
end)

test("the cursor is shown and taken back, asked for only when it is not as it should be", function()
    for _, o in ipairs({ {}, { instance = true } }) do
        game(o)
        for _ = 1, 10 do Mouse.show(true) end
        eq(P.cursor, true, "shown")
        P.cursor = false
        Mouse.show(true)
        eq(P.cursor, true, "the game hid it: again")
        for _ = 1, 10 do Mouse.show(false) end
        eq(P.cursor, false, "as it was"); eq(table.concat(P.set, " "), "+ + -", "no more than that")
    end
end)

test("a cursor that was there, or of which the game says nothing, is left alone", function()
    game()
    P.cursor = true
    Mouse.show(true)
    Mouse.show(false)
    eq(P.cursor, true, "it stays"); eq(#P.set, 0, "nothing asked for")
    for _, way in ipairs({ function() P.raising = true end, function() R.undeclare("via.hid.Mouse") end,
        function() R.method("via.hid.Mouse", "get_ShowCursor", function() end, { static = true }) end }) do
        game()
        way()
        Mouse.show(true)
        Mouse.show(false)
        eq(#P.set, 0, "nothing asked for")
    end
end)

test("what was done with the mouse while the cursor was not the screen's is no press and no move of its", function()
    game()
    Mouse.show(true)
    Mouse.read()
    Mouse.show(false)
    P.x, P.y, P.buttons = 700, 400, 3
    Mouse.show(true)
    local m = Mouse.read()
    eq(m.left or m.right or m.moved, false, "the first read after it")
    P.buttons = 0
    Mouse.read()
    P.buttons = 1
    eq(Mouse.read().left, true, "the next press is one")
    P.buttons = 0
    Mouse.show(false)
end)

test("one the game did not take back is told again", function()
    game()
    Mouse.show(true)
    P.raising = true
    Mouse.show(false)
    eq(P.cursor, true, "not taken")
    P.raising = false
    Mouse.show(false)
    eq(P.cursor, false, "then")
end)

Gfx.corner = corner
T.finish()
