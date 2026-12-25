package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The gamepad: its buttons and signs (game/pad.lua, game/key_signs.lua) and what they are on the mod's screen
-- (main/pad_keys.lua).
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Pauses = require("stubs/pauses")
local Settings = require("DD2DamageMeter/settings")
local Pad = require("DD2DamageMeter/game/pad")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Menu = require("DD2DamageMeter/ui/menu")
local MouseStub = require("stubs/mouse")
local Skin = require("DD2DamageMeter/native/skin")

local B = Pad.B
local LEFT, UP, RIGHT, DOWN, PGUP, PGDN, ENTER, BACK = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22, 0x0D, 0x08
local F, ESC, DEL, KEY_R, F7, F8 = 0x46, 0x1B, 0x2E, 0x52, 0x76, 0x77
local TOUCHPAD, CHORD, CANCEL = 65536, B.l1 | B.r3, B.circle | B.cancel
local ALL = {}
for _, vk in ipairs({ LEFT, UP, RIGHT, DOWN, PGUP, PGDN, ENTER, BACK, F, DEL, KEY_R }) do ALL[vk] = true end

-- The places in the screen, as screen_view.lua has them.
local PLACES = {
    parts = { root = "settings", depth = 1 }, sections = { root = "settings", depth = 2 },
    rows = { root = "settings", depth = 3 }, fights = { root = "journal", depth = 2 },
    fight = { root = "journal", depth = 3, tab = "skills" },
}

local G, S, settings, clock, held

local function game(saved)
    R.new()
    G = Pauses.install(R)
    clock = 10
    KeySigns.reset()
    KeySigns.clock = function() return clock end
    Menu.reset()
    settings = Settings.load({ read = function() return saved end, write = function() end })
    S, held = {}, {}
    PLACES.fight.tab, PLACES.fight.dialog = "skills", nil
    PadKeys.init({ S = S, settings = settings })
end

-- One frame with these buttons down at this place of the screen (nil: it is closed) -> what, the keys pressed
-- ("25 28").
local function frame(buttons, place, o)
    o = o or {}
    clock = clock + (o.dt or 0.02)
    G.buttons = buttons
    local what = PadKeys.read(clock, o.window or place and "screen" or nil, o.ready ~= false, PLACES[place])
    local list = {}
    if place then
        for vk in pairs(PadKeys.pressed(o.keys or ALL, held)) do list[#list + 1] = string.format("%02X", vk) end
    end
    table.sort(list)
    return what, table.concat(list, " ")
end

-- A button pressed there, let go before.
local function tap(bits, place, o)
    frame(0, place, o)
    return frame(bits, place, o)
end

-- L1, then R3 with it: the two never come in one frame.
local function chord(place, o)
    tap(B.l1, place, o)
    return frame(CHORD, place, o)
end

test("the buttons and whose signs the game draws; nothing readable is no button", function()
    game()
    G.buttons = B.l1 | B.r3
    eq(Pad.buttons(), 256 | 8192, "the bits"); eq(Pad.playstation(), true, "PlayStation's")
    G.suffix = ""
    eq(Pad.playstation(), false, "another's")
    G.raising["get_Button"] = true
    eq(Pad.buttons(), 0, "the call raises")
    R.native("via.hid.GamePad", nil)
    eq(Pad.buttons(), 0, "no pad"); eq(PadKeys.up(), true, "nothing held then")
    R.singleton("app.MessageManager", nil)
    eq(Pad.playstation(), nil, "no answer")
end)

test("the signs: whole tags the canvas knows, and the names of the pad in use", function()
    local names = { "l1", "r1", "l2", "r2", "triangle", "square", "decide", "cancel", "up", "down", "left",
        "right" }
    local want = {
        _PS = "LT_T=L1 RT_T=R1 LT_B=L2 RT_B=R2 R_U=Triangle R_L=Square R_D=Cross R_R=Circle",
        [""] = "LT_T=LB RT_T=RB LT_B=LT RT_B=RT R_U=Y R_L=X R_D=A R_R=B",
    }
    for suffix, first in pairs(want) do
        game()
        G.suffix = suffix
        local list = {}
        for i, name in ipairs(names) do
            local tag, letters = KeySigns.pad(name)
            eq(Skin.PAD[tag], true, tag .. ": a sign of the pad's")
            list[i] = tag .. "=" .. letters
        end
        eq(table.concat(list, " "), first .. " POV_U=Up POV_D=Down POV_L=Left POV_R=Right", "the signs")
    end
    -- the game puts confirm and cancel the other way round
    game()
    G.decide, G.cancel = "R_R", "R_D"
    eq(KeySigns.pad("decide"), "R_R", "confirm"); eq(KeySigns.pad("cancel"), "R_D", "cancel")
    -- it does not say: where most games have them
    game()
    R.singleton("app.GuiManager", nil)
    eq(KeySigns.pad("decide"), "R_D", "confirm"); eq(KeySigns.pad("cancel"), "R_R", "cancel")
end)

test("a button's picture is what the game makes of its tag, asked again when another pad may be there", function()
    game()
    eq(KeySigns.message("R_U"), "<ICON R_U_PS>", "PlayStation's")
    local calls = #R.calls
    for _ = 1, 50 do KeySigns.message("R_U") end
    eq(#R.calls, calls, "kept, not asked in each frame")
    G.suffix = "_X"
    clock = clock + 3
    eq(KeySigns.message("R_U"), "<ICON R_U_X>", "the other pad's")
    G.suffix = nil
    clock = clock + 3
    eq(KeySigns.message("R_U"), "<ICON R_U>", "no answer: the plain tag")
end)

test("what opens the screen: L1 + R3 on every pad, unless the setting is off", function()
    -- each: the setting, whose pad, whether the two open it
    for _, c in ipairs({ { nil, "_PS", true }, { nil, "", true }, { nil, nil, true }, { "l1_r3", "_PS", true },
                         { "l1_r3", "", true }, { "off", "_PS", false }, { "off", "", false } }) do
        game({ pad_open = c[1] })
        G.suffix = c[2]
        local name = tostring(c[1]) .. " " .. tostring(c[2])
        -- in either order
        for _, first in ipairs({ B.l1, B.r3 }) do
            frame(0)
            eq(frame(first), nil, name .. ": one alone")
            eq((frame(CHORD)) == "open", c[3], name .. ": both")
            eq(frame(CHORD), nil, name .. ": held")
        end
        eq(tap(B.r3), nil, name .. ": R3 alone"); eq(tap(B.l1), nil, name .. ": L1 alone")
    end
end)

test("with the setting off L1 + R3 does not close it either; cancel still does its part", function()
    for place in pairs(PLACES) do
        game({ pad_open = "off" })
        eq(tostring((chord(place))), "nil", place .. ": it stays")
        eq(select(2, tap(CANCEL, place)), "08", place .. ": back")
    end
end)

test("the touchpad alone does nothing, wherever; L1 + R3 opens the screen and closes it from every place", function()
    for _, suffix in ipairs({ "_PS", "" }) do
        for _, place in ipairs({ "none", "parts", "sections", "rows", "fights", "fight" }) do
            game()
            G.suffix = suffix
            local name = place .. " " .. suffix
            if place == "none" then place = nil end
            for _ = 1, 3 do
                local what, keys = tap(TOUCHPAD, place)
                eq(tostring(what) .. keys, "nil", name .. ": the touchpad")
                eq(frame(TOUCHPAD, place), nil, name .. ": held")
                eq(PadKeys.up(), false, name .. ": a button that is down like any other")
            end
            eq(chord(place), place and "close" or "open", name .. ": L1 + R3")
        end
        game()
        G.suffix = suffix
        frame(0, "rows")
        Menu.capture("journal_key", "window")
        for _, press in ipairs({ function() return tap(TOUCHPAD, "rows") end, function() return chord("rows") end }) do
            local what, keys = press()
            eq(tostring(what) .. keys, "nil", "a wait for a key " .. suffix)
            eq(Menu.waiting_for(), "journal_key", "which goes on")
        end
        eq(tap(CANCEL, "rows"), nil, "cancel closes nothing"); eq(Menu.capturing(), false, "it gives the wait up")
    end
end)

test("the pad is not read when it may open nothing, and what is down then is no press later", function()
    game({ pad_open = "off" })
    chord()
    eq(#R.calls_of("get_Button"), 0, "off: not read")
    game()
    frame(0, nil, { ready = false })
    eq(#R.calls_of("get_Button"), 0, "nobody there to open it: not read")
    eq(frame(CHORD), nil, "down in the first frame it is read: unknown since when")
    eq(chord(), "open", "pressed anew")
    -- after a pause of somebody else's as well
    frame(0)
    PadKeys.forget()
    eq(frame(CHORD), nil, "held as the pause ended")
    -- opened with a key while a button is held
    PadKeys.forget()
    eq(select(2, frame(B.down, "fights")), "", "held as it opened")
    eq(select(2, tap(B.down, "fights")), "28", "pressed anew")
end)

test("the buttons as keys: everywhere the same but for the square and the shoulders", function()
    local all = { [B.up] = "26", [B.down] = "28", [B.left] = "25", [B.right] = "27", [B.l2] = "21", [B.r2] = "22",
        [B.cross | B.decide] = "0D", [CANCEL] = "08", [B.triangle] = "", [B.r3] = "" }
    for place in pairs(PLACES) do
        game()
        for bits, want in pairs(all) do
            local what, keys = tap(bits, place)
            eq(keys, want, place .. ": button " .. bits); eq(what, nil, "nothing else")
        end
        eq(select(2, tap(B.square, place)), place == "sections" and "2E" or "52", place .. ": the square")
        eq(select(2, tap(B.l1, place)), place == "fight" and "25" or "", place .. ": L1")
        eq(select(2, tap(B.r1, place)), place == "fight" and "27" or "", place .. ": R1")
    end
    -- the game says which button it is; one that says nothing has them where most games do
    eq(select(2, tap(B.circle | B.decide, "rows")), "0D", "confirm on the circle")
    eq(select(2, tap(B.cross | B.cancel, "rows")), "08", "and cancel on the cross")
    eq(select(2, tap(B.cross, "rows")), "0D", "no bit of the game's: the cross")
    eq(select(2, tap(B.circle, "rows")), "08", "and the circle")
    -- only the keys the screen asks for
    frame(0, "rows")
    eq(select(2, frame(B.up, "rows", { keys = { [DOWN] = true } })), "", "a key it does not ask for")
    -- a question over the open fight has no tabs
    PLACES.fight.dialog = { id = "start_over" }
    eq(select(2, tap(B.l1, "fight")), "", "no tab under a question")
end)

test("while the meter is moved: the D-pad, confirm and cancel, and L1 + R3 closes", function()
    game()
    local o = { window = "move" }
    for bits, want in pairs({ [B.up] = "26", [B.left] = "25", [B.cross | B.decide] = "0D", [CANCEL] = "08",
        [B.square] = "", [B.l1] = "", [B.r1] = "", [B.l2] = "", [B.r2] = "", [B.triangle] = "" }) do
        local what, keys = tap(bits, "rows", o)
        eq(keys, want, "button " .. bits); eq(what, nil, "nothing else")
    end
    eq(chord("rows", o), "close", "L1 + R3")
    -- which way it is moved: the keys and the buttons held, two against each other none
    frame(B.right | B.up, "rows", o)
    local dx, dy = PadKeys.ways({ [DOWN] = true })
    eq(dx .. " " .. dy, "1 0", "right, and up against down")
end)

test("a D-pad button held counts again after 0.4 s, then every 0.1 s; the others count once", function()
    game()
    frame(0, "fight")
    local at, from = {}, clock
    for _ = 1, 100 do
        if select(2, frame(B.down, "fight", { dt = 0.01 })) == "28" then at[#at + 1] = clock - from end
    end
    T.near(at[1], 0.01, 1e-6, "at once"); T.near(at[2], 0.41, 0.011, "after 0.4 s")
    T.near(at[3] - at[2], 0.1, 0.011, "then every 0.1 s"); eq(#at >= 7 and #at <= 8, true, "in a second: " .. #at)
    frame(0, "fight")
    local n = 0
    for _ = 1, 100 do
        if select(2, frame(B.r1, "fight")) ~= "" then n = n + 1 end
    end
    eq(n, 1, "a shoulder once")
    -- held from the screen into the moving of the meter and back it moves nothing there
    local move = { window = "move" }
    tap(B.down, "rows")
    for _ = 1, 50 do eq(select(2, frame(B.down, "rows", move)), "", "still held") end
    eq(select(2, tap(B.down, "rows", move)), "28", "pressed anew")
    for _ = 1, 50 do eq(select(2, frame(B.down, "rows")), "", "still held") end
end)

test("an arrow of the keyboard held counts again as the D-pad's; the other keys once, and none held from before", function()
    game()
    local down = R.state.keys_down
    frame(0, "rows")
    down[DOWN] = true
    local at, from = {}, clock
    for _ = 1, 100 do
        if select(2, frame(0, "rows", { dt = 0.01 })) == "28" then at[#at + 1] = clock - from end
    end
    T.near(at[1], 0.01, 1e-6, "at once"); T.near(at[2], 0.41, 0.011, "after 0.4 s")
    T.near(at[3] - at[2], 0.1, 0.011, "then every 0.1 s"); eq(#at >= 7 and #at <= 8, true, "in a second: " .. #at)
    -- another one with it: the last to come down counts
    down[RIGHT] = true
    eq(select(2, frame(0, "rows")), "27", "the other at once")
    local list = {}
    for _ = 1, 50 do list[#list + 1] = select(2, frame(0, "rows")) end
    eq(table.concat(list):gsub("27", "."):match("^%.%.%.%.+$") ~= nil, true, "and it alone goes on: "
        .. table.concat(list))
    down[RIGHT], down[DOWN] = nil, nil
    frame(0, "rows")
    for _, vk in ipairs({ F, KEY_R, PGDN, BACK }) do
        local n = 0
        down[vk] = true
        for _ = 1, 100 do
            if select(2, frame(0, "rows")) ~= "" then n = n + 1 end
        end
        down[vk] = nil
        eq(n, 1, string.format("%02X once", vk))
        frame(0, "rows")
    end
    -- the screen opened anew knows nothing of its keys: what is held then was not pressed there
    down[DOWN] = true
    frame(0, "rows")
    held = {}
    for _ = 1, 100 do eq(select(2, frame(0, "rows")), "", "held on from before") end
    -- a wait for a key ends it
    down[DOWN] = nil
    frame(0, "rows"); down[DOWN] = true
    eq(select(2, frame(0, "rows")), "28", "pressed anew")
    Menu.capture("toggle_key", "window")
    frame(0, "rows")
    Menu.cancel()
    for _ = 1, 100 do eq(select(2, frame(0, "rows")), "", "not after a wait") end
end)

test("L1 of the L1 + R3 that closes an open fight leaves its tab as it was; a tab chosen with it stays", function()
    game()
    local at = PLACES.fight
    -- the screen's own part: L1 turns the tab
    local function left(bits)
        local what, keys = frame(bits, "fight")
        if keys == "25" then at.tab = "enemies" end
        return what
    end
    frame(0, "fight")
    left(B.l1)
    eq(at.tab, "enemies", "L1 alone is the tab before")
    for _ = 1, 20 do left(B.l1) end
    eq(left(CHORD), "close", "and R3 closes"); eq(at.tab, "skills", "on the tab it had")
    -- L1 let go in between, or another button pressed after it: chosen
    for _, between in ipairs({ { 0, B.r3 }, { B.l1 | B.down, B.l1 } }) do
        at.tab = "skills"
        frame(0, "fight")
        left(B.l1)
        for _, bits in ipairs(between) do frame(bits, "fight") end
        eq(frame(CHORD, "fight"), "close", "closed"); eq(at.tab, "enemies", "the tab chosen stays")
    end
    -- L1 let go in a wait for a key (REFramework's menu has them beside the screen), and pressed again with R3 held
    at.tab = "skills"
    frame(0, "fight")
    left(B.l1)
    Menu.capture("journal_key", "menu")
    for _, bits in ipairs({ B.l1, 0, B.r3 }) do frame(bits, "fight") end
    Menu.cancel()
    eq(frame(CHORD, "fight"), "close", "closed"); eq(at.tab, "enemies", "the tab chosen stays")
end)

test("the signs are those of the device touched last; a stick touches nothing", function()
    game()
    local function signs()
        local list = {}
        for _, vk in ipairs({ LEFT, RIGHT, UP, DOWN, PGUP, PGDN, ENTER, F, BACK, ESC, KEY_R, DEL, F7 }) do
            list[#list + 1] = (PadKeys.sign(vk)) or "-"
        end
        return table.concat(list, " ")
    end
    local none = "- - - - - - - - - - - - -"
    frame(0, "fight")
    eq(signs(), none, "opened with a key")
    frame(1 << 22, "fight")
    eq(signs(), none, "a stick tilted")
    frame(B.r1, "fight")
    eq(signs(), "LT_T RT_T POV_U POV_D LT_B RT_B R_D R_D R_R R_R R_L R_L -", "in a fight, by the pad")
    frame(0, "rows")
    eq(signs(), "POV_L POV_R POV_U POV_D LT_B RT_B R_D R_D R_R R_R R_L R_L -", "among the rows")
    eq(select(2, PadKeys.sign(ENTER)), "Cross", "with its name")
    R.state.keys_down[DOWN] = true
    frame(0, "rows")
    eq(signs(), none, "a key again")
    tap(CANCEL, "rows")
    PadKeys.key_used()
    eq(signs(), none, "opened with a key, or the mouse used")
    eq(chord(), "open", "L1 + R3")
    eq(signs() ~= none, true, "opened with the pad")
end)

test("what can have closed the screen is up: the buttons, its keys, the keys that open it, the right button", function()
    game({ journal_key = 0x4A })
    local P = MouseStub.install(R)
    eq(PadKeys.up(), true, "nothing down")
    for _, vk in ipairs({ F, ENTER, BACK, DEL, KEY_R, ESC, 0x4A, F8 }) do
        R.state.keys_down[vk] = true
        eq(PadKeys.up(), false, string.format("key %02X", vk))
        R.state.keys_down[vk] = nil
    end
    R.state.keys_down[UP], R.state.keys_down[F7], P.buttons = true, true, 1
    eq(PadKeys.up(), true, "an arrow, a key that opens nothing now, the left button")
    P.buttons = 2
    eq(PadKeys.up(), false, "the right button")
    P.buttons = 0
    for _, bits in ipairs({ B.cross | B.decide, CANCEL, B.square, CHORD, TOUCHPAD }) do
        G.buttons = bits
        eq(PadKeys.up(), false, "button " .. bits)
    end
    G.buttons = 1 << 22
    eq(PadKeys.up(), true, "a stick")
end)

test("a wait for a key takes nothing from the pad; cancel gives it up", function()
    game()
    frame(0, "rows")
    Menu.capture("journal_key", "window")
    for _, bits in ipairs({ B.down, B.cross | B.decide, B.triangle }) do
        local what, keys = tap(bits, "rows")
        eq(tostring(what) .. keys, "nil", "nothing"); eq(Menu.capturing(), true, "it goes on waiting")
    end
    eq(tap(B.circle | B.cancel, "rows"), nil, "the screen stays"); eq(Menu.capturing(), false, "given up")
    Menu.capture("settings_key", "menu")
    tap(B.circle | B.cancel, "rows")
    eq(Menu.capturing(), true, "the menu's own wait is its own")
end)

test("a key and a button in one frame are one press", function()
    game()
    for vk in pairs(ALL) do held[vk] = false end
    frame(0, "fight")
    R.state.keys_down[DOWN] = true
    eq(select(2, frame(B.down, "fight")), "28", "once")
end)

T.finish()
