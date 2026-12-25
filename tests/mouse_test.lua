package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- game/mouse.lua: where the mouse is on the mod's screen, its presses and its wheel, and the game's own pointer, there
-- for the screen and the game's own matter again after it; in a game that is not asked for it, the ordinary cursor.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local MouseStub = require("stubs/mouse")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Mouse = require("DD2DamageMeter/game/mouse")

local corner = Gfx.corner
local P

-- o.window: the size of the game's window; o.queued: its hooks are taken and not made, until P.make().
local function game(o)
    Mouse.show(false)
    R.new()
    DD2DM_HOOKS = nil
    P = MouseStub.install(R, o)
    P.make = o and o.queued and MouseStub.queued()
    P.installed, P.missing = Mouse.install()
    local window = o and o.window or { 1920, 1080 }
    imgui.get_display_size = function() return { x = window[1], y = window[2] } end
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

-- The game's own pointer ----------------------------------------------------------------------------

-- A frame: the game's part of it, the screen's.
local function frames(n, on, pad)
    for _ = 1, n do
        P.pass()
        Mouse.show(on, pad)
        P.after()
    end
end

test("the game's pointer is there while the screen is, with no other cursor, whatever its own screens say", function()
    game()
    eq(P.installed, 1, "one hook"); eq(#P.missing, 0, "nothing missing"); eq(#R.hooks, 1, "one sdk.hook call")
    eq(P.ask(), false, "not before the screen")
    for _, pad in ipairs({ false, true }) do       -- a gamepad in use: the game hides the pointer by itself
        for i = 1, 200 do
            Mouse.show(true, pad)
            eq(P.ask(), true, "frame " .. i)
        end
    end
    frames(3, true)
    eq(P.pointer, true, "shown")
    P.x, P.y = 300, 200
    frames(100, true)
    eq(P.x .. " " .. P.y, "300 200", "and the mouse stays where it was moved")
    P.pad = true
    frames(2, true, true)
    eq(P.pointer, false, "the gamepad's turn"); eq(P.x .. " " .. P.y, "962 542", "the game puts the mouse back")
    eq(#P.set, 0, "the ordinary cursor is never asked for"); eq(P.cursor, false, "nor there")
end)

test("the game's own answer goes back untouched at all other times, and at once when the screen goes", function()
    game()
    local function own(what)
        for _, menu in ipairs({ true, false }) do
            P.menu = menu
            local own_value = R.fire(R.hook_of("app.GuiManager", "IsMousePointerDispGui"), nil, P)
            eq(rawequal(own_value, P), true, what .. ": the very value the game had")
            eq(P.ask(), menu, what)
        end
    end
    own("before the screen")
    Mouse.show(true)
    Mouse.show(false)
    own("the screen gone")
    for _ = 1, 100 do Mouse.show(true) end
    Mouse.show(false)
    own("nothing is saved up")
    eq(#P.set, 0, "no other cursor")
end)

test("without the mod's frames the game's own answer is back by itself", function()
    game()
    for _ = 1, 100 do Mouse.show(true) end
    local yes = 0
    for _ = 1, 100 do
        if P.ask() then yes = yes + 1 end
    end
    eq(yes >= 2 and yes <= 10, true, "a few times more, not " .. yes)
    eq(P.ask(), false, "then its own")
    Mouse.show(true)
    eq(P.ask(), true, "the frames are back")
    Mouse.show(false)
end)

test("the mod loaded again asks for no second hook, and nothing is left of what it had asked for", function()
    game()
    Mouse.show(true)
    eq(Mouse.install(), 1, "counted"); eq(#R.hooks, 1, "one sdk.hook call"); eq(P.ask(), false, "nothing left")
    Mouse.show(true)
    eq(P.ask(), true, "it goes on")
    Mouse.show(false)
end)

test("a game that is not asked for its pointer, or a refused hook: the ordinary cursor, and it is told", function()
    for _, way in ipairs({ "no method", "refused" }) do
        game({ pointer = way == "refused" })
        if way == "refused" then
            DD2DM_HOOKS = nil
            sdk.hook = function() error("refused") end
            P.installed, P.missing = Mouse.install()
        end
        eq(P.installed, 0, way); eq(table.concat(P.missing, " "), "app.GuiManager.IsMousePointerDispGui", way)
        Mouse.show(true)
        eq(P.cursor, true, way .. ": the ordinary one")
        Mouse.show(true, true)
        eq(P.cursor, false, way .. ": not with a gamepad in use")
        Mouse.show(false)
        eq(table.concat(P.set, " "), "+ -", way)
    end
end)

test("a hook that is taken and never called: some frames later the ordinary cursor, then at each opening", function()
    game({ queued = true })
    eq(P.installed, 1, "it was taken"); eq(#R.hooks, 0, "and not made")
    frames(40, true, true)
    eq(#P.set, 0, "the game has time to ask first")
    frames(40, true)
    eq(P.cursor, true, "the ordinary one"); eq(table.concat(P.set, " "), "+", "once")
    frames(1, true, true)
    eq(P.cursor, false, "not with a gamepad in use")
    frames(1, true)
    eq(P.cursor, true, "the mouse again")
    P.cursor = false
    frames(1, true)
    eq(P.cursor, true, "hidden by the game: shown again")
    P.raising = true
    Mouse.show(false)
    eq(P.cursor, true, "the game does not take it back")
    P.raising = false
    Mouse.show(false)
    eq(P.cursor, false, "then it does")
    local n = #P.set
    frames(100, false)
    eq(#P.set, n, "closed: nothing asked for")
    frames(1, true)
    eq(P.cursor, true, "opened again: at once")
    Mouse.show(false)
    eq(P.cursor, false, "closed again")
    -- closed before that: nothing was shown
    game({ queued = true })
    frames(20, true)
    frames(200, false)
    eq(#P.set, 0, "nothing to take back")
end)

test("a game that asks late after all: its own pointer from then on, and the ordinary cursor is put away", function()
    for _, frames_before in ipairs({ 0, 30, 100 }) do
        for _, open in ipairs({ true, false }) do
            local what = frames_before .. " frames before, " .. (open and "open" or "closed")
            game({ queued = true })
            frames(frames_before, true)
            eq(P.cursor, frames_before == 100, what)
            if not open then Mouse.show(false) end
            P.make()
            P.pass()                               -- the game asks for the first time
            eq(P.pointer, open and frames_before > 0, what .. ": its pointer")
            Mouse.show(open)
            eq(P.cursor, false, what .. ": the ordinary one is gone in the same frame")
            local n = #P.set
            frames(300, true)
            eq(P.pointer, true, what .. ": the pointer stays"); eq(#P.set, n, what .. ": and no other comes")
            Mouse.show(false)
            eq(P.ask() or P.cursor, false, what .. ": closed, neither")
        end
    end
end)

test("the game and the mod out of step, or the game not asking for a while: never the ordinary cursor", function()
    -- { times the game asks, frames of the mod's }, over and over
    for _, step in ipairs({ { 1, 1 }, { 2, 3 }, { 3, 2 }, { 1, 30 }, { 4, 1 } }) do
        game()
        local yes = 0
        for _ = 1, 200 do
            for _ = 1, step[2] do Mouse.show(true) end
            for _ = 1, step[1] do yes = yes + (P.ask() and 1 or 0) end
        end
        eq(#P.set, 0, step[1] .. " to " .. step[2]); eq(yes, 200 * step[1], "and a yes each time")
        Mouse.show(false)
    end
    -- with another window in front the game does not ask at all; it has asked in the world, before the screen
    game()
    P.ask()
    for _ = 1, 1000 do Mouse.show(true) end
    eq(#P.set, 0, "not with another window in front either")
    Mouse.show(false)
end)

test("the mouse put back to the middle by the game has not been moved by the player", function()
    for _, size in ipairs({ { 1920, 1080 }, { 3440, 1440 }, { 1366, 767 }, { 2560, 1600 } }) do
        game({ window = size })
        local what = size[1] .. " x " .. size[2]
        frames(3, true)
        P.x, P.y = 300, 200
        Mouse.read()
        frames(3, true)
        P.pad = true
        frames(1, true)
        local m
        for i = 1, 4 do
            P.pass()
            m = Mouse.read()
            eq(m.moved, false, what .. ": frame " .. i .. " of the gamepad's")
            Mouse.show(true)
            P.after()
        end
        eq(m.x ~= 300, true, what .. ": it was put back")
        P.x = P.x + 5
        P.pass()
        eq(Mouse.read().moved, true, what .. ": moved from there")
        Mouse.show(false)
    end
    -- with black beside the picture it is the window's middle all the same, and the picture's place of it is given
    game({ window = { 3440, 1440 } })
    Gfx.corner = function() return 440, 0 end
    P.x, P.y = 600, 300
    Mouse.read()
    P.x, P.y = 1722, 722
    local m = Mouse.read()
    eq(m.moved, false, "the middle"); eq(m.x .. " " .. m.y, "1282 722", "in the picture")
    P.x = 1700
    eq(Mouse.read().moved, true, "beside it")
    imgui.get_display_size = nil
    P.x = 1722
    eq(Mouse.read().moved, true, "the window's size is not told")
end)

-- The ordinary cursor, in a game without the question ---------------------------------------------------

test("the cursor is shown and taken back, asked for only when it is not as it should be", function()
    for _, o in ipairs({ { pointer = false }, { pointer = false, instance = true } }) do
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
    game({ pointer = false })
    P.cursor = true
    Mouse.show(true)
    Mouse.show(false)
    eq(P.cursor, true, "it stays"); eq(#P.set, 0, "nothing asked for")
    for _, way in ipairs({ function() P.raising = true end, function() R.undeclare("via.hid.Mouse") end,
        function() R.method("via.hid.Mouse", "get_ShowCursor", function() end, { static = true }) end }) do
        game({ pointer = false })
        way()
        Mouse.show(true)
        Mouse.show(false)
        eq(#P.set, 0, "nothing asked for")
    end
end)

test("what was done with the mouse while the cursor was not the screen's is no press and no move of its", function()
    for _, pointer in ipairs({ true, false }) do
        game({ pointer = pointer })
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
    end
end)

test("one the game did not take back is told again", function()
    game({ pointer = false })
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
