package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The gamepad: its buttons and signs (game/pad.lua, game/key_signs.lua) and what they are in the mod's windows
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
local JournalUI = require("DD2DamageMeter/ui/journal")
local Skin = require("DD2DamageMeter/native/skin")

local B = Pad.B
local LEFT, UP, RIGHT, DOWN, PGUP, PGDN, ENTER, BACK = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22, 0x0D, 0x08
local F7, F8 = 0x76, 0x77
local TOUCHPAD, CHORD, CANCEL = 65536, B.l1 | B.r3, B.circle | B.cancel
local ALL = {}
for _, vk in ipairs({ LEFT, UP, RIGHT, DOWN, PGUP, PGDN, ENTER, BACK, 0x52 }) do ALL[vk] = true end

local G, S, settings, clock, held

local function game(saved)
    R.new()
    G = Pauses.install(R)
    clock = 10
    KeySigns.reset()
    KeySigns.clock = function() return clock end
    Menu.reset()
    settings = Settings.load({ read = function() return saved end, write = function() end })
    S, held = { window = { shown = nil }, journal = { tab = "skills" } }, {}
    PadKeys.init({ S = S, settings = settings })
end

-- One frame with these buttons down in this window -> what, the keys pressed ("25 28").
local function frame(buttons, window, o)
    o = o or {}
    clock = clock + (o.dt or 0.02)
    G.buttons, S.window.shown = buttons, window
    local what = PadKeys.read(clock, window, o.ready ~= false)
    local list = {}
    if window then
        for vk in pairs(PadKeys.pressed(o.keys or ALL, held)) do list[#list + 1] = string.format("%02X", vk) end
    end
    table.sort(list)
    return what, table.concat(list, " ")
end

-- A button pressed in a window, let go before.
local function tap(bits, window)
    frame(0, window)
    return frame(bits, window)
end

-- L1, then R3 with it: the two never come in one frame.
local function chord(window)
    tap(B.l1, window)
    return frame(CHORD, window)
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

test("what opens the journal: L1 + R3 on every pad, unless the setting is off", function()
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

test("with the setting off L1 + R3 closes neither window; cancel still does its part", function()
    for _, window in ipairs({ "journal", "settings" }) do
        game({ pad_open = "off" })
        local what, keys = chord(window)
        eq(tostring(what) .. keys, "nil", window .. ": it stays")
    end
    eq(select(2, tap(CANCEL, "settings")), "08", "back in the settings")
    eq(tap(CANCEL, "journal"), "close", "the journal closed")
end)

test("the touchpad alone does nothing, whatever is open; L1 + R3 opens the journal and closes either window", function()
    for _, suffix in ipairs({ "_PS", "" }) do
        for _, window in ipairs({ "none", "journal", "settings" }) do
            game()
            G.suffix = suffix
            local name = window .. " " .. suffix
            if window == "none" then window = nil end
            for _ = 1, 3 do
                local what, keys = tap(TOUCHPAD, window)
                eq(tostring(what) .. keys, "nil", name .. ": the touchpad")
                eq(frame(TOUCHPAD, window), nil, name .. ": held")
                eq(PadKeys.up(), false, name .. ": a button that is down like any other")
            end
            eq(chord(window), window and "close" or "open", name .. ": L1 + R3")
        end
        game()
        G.suffix = suffix
        frame(0, "settings")
        Menu.capture("journal_key", "window")
        for _, press in ipairs({ function() return tap(TOUCHPAD, "settings") end,
                                 function() return chord("settings") end }) do
            local what, keys = press()
            eq(tostring(what) .. keys, "nil", "a wait for a key " .. suffix)
            eq(Menu.waiting_for(), "journal_key", "which goes on")
        end
        eq(tap(CANCEL, "settings"), nil, "cancel closes nothing"); eq(Menu.capturing(), false, "it gives the wait up")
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
    -- a window opened with a key while a button is held
    PadKeys.forget()
    eq(select(2, frame(B.down, "journal")), "", "held as the window opened")
    eq(select(2, tap(B.down, "journal")), "28", "pressed anew")
end)

test("in the journal: the shoulders are its tabs and fights, cancel closes, triangle opens the settings", function()
    game()
    for bits, want in pairs({ [B.l1] = "25", [B.r1] = "27", [B.l2] = "21", [B.r2] = "22", [B.up] = "26",
                              [B.down] = "28", [B.left] = "25", [B.right] = "27", [B.square] = "52",
                              [B.cross | B.decide] = "" }) do
        local what, keys = tap(bits, "journal")
        eq(keys, want, "button " .. bits); eq(what, nil, "nothing else")
    end
    eq(tap(CANCEL, "journal"), "close", "cancel")
    eq(tap(B.triangle, "journal"), "settings", "triangle")
    eq(chord("journal"), "close", "L1 + R3")
    -- only the keys the window has
    frame(0, "journal")
    eq(select(2, frame(B.up, "journal", { keys = { [DOWN] = true } })), "", "a key it does not know")
end)

test("in the settings: the D-pad, confirm and cancel as keys; L1 + R3 closes", function()
    game()
    for bits, want in pairs({ [B.cross | B.decide] = "0D", [B.circle | B.cancel] = "08", [B.up] = "26",
                              [B.down] = "28", [B.left] = "25", [B.right] = "27", [B.l1] = "", [B.r1] = "",
                              [B.triangle] = "" }) do
        local what, keys = tap(bits, "settings")
        eq(keys, want, "button " .. bits); eq(what, nil, "nothing else")
    end
    eq(chord("settings"), "close", "L1 + R3")
    -- the game says which button it is; one that says nothing has them where most games do
    eq(select(2, tap(B.circle | B.decide, "settings")), "0D", "confirm on the circle")
    eq(select(2, tap(B.cross, "settings")), "0D", "no bit of the game's: the cross")
    eq(select(2, tap(B.circle, "settings")), "08", "and the circle")
end)

test("a D-pad button held counts again after 0.4 s, then every 0.1 s; the others count once", function()
    game()
    frame(0, "journal")
    local at, from = {}, clock
    for _ = 1, 100 do
        if select(2, frame(B.down, "journal", { dt = 0.01 })) == "28" then at[#at + 1] = clock - from end
    end
    T.near(at[1], 0.01, 1e-6, "at once"); T.near(at[2], 0.41, 0.011, "after 0.4 s")
    T.near(at[3] - at[2], 0.1, 0.011, "then every 0.1 s"); eq(#at >= 7 and #at <= 8, true, "in a second: " .. #at)
    frame(0, "journal")
    local n = 0
    for _ = 1, 100 do
        if select(2, frame(B.r1, "journal")) ~= "" then n = n + 1 end
    end
    eq(n, 1, "a shoulder once")
    -- held into the next window it moves nothing there, whatever led to it
    tap(B.down, "journal")
    eq(frame(B.down | B.triangle, "journal"), "settings", "to the settings")
    for _ = 1, 50 do eq(select(2, frame(B.down, "settings")), "", "still held") end
    tap(B.down, "settings")
    eq(select(2, frame(B.down | B.cancel, "settings")), "08", "back, a key of the window's")
    for _ = 1, 50 do eq(select(2, frame(B.down, "journal")), "", "still held") end
    eq(select(2, tap(B.down, "journal")), "28", "pressed anew")
end)

test("L1 of the L1 + R3 that closes the journal leaves its tab as it was; a tab chosen with it stays", function()
    game()
    -- the journal's own part: L1 moves the tab
    local function left(bits)
        local what, keys = frame(bits, "journal")
        if keys == "25" then S.journal.tab, S.journal.dirty = "enemies", false end
        return what
    end
    frame(0, "journal")
    left(B.l1)
    eq(S.journal.tab, "enemies", "L1 alone is the tab before")
    for _ = 1, 20 do left(B.l1) end
    eq(left(CHORD), "close", "and R3 closes")
    eq(S.journal.tab, "skills", "on the tab it had"); eq(S.journal.dirty, true, "built again")
    -- L1 let go in between, or another button pressed after it: chosen
    for _, between in ipairs({ { 0, B.r3 }, { B.l1 | B.down, B.l1 } }) do
        S.journal.tab = "skills"
        frame(0, "journal")
        left(B.l1)
        for _, bits in ipairs(between) do frame(bits, "journal") end
        eq(frame(CHORD, "journal"), "close", "closed"); eq(S.journal.tab, "enemies", "the tab chosen stays")
    end
    -- L1 let go in a wait for a key (REFramework's menu has them beside the journal), and pressed again with R3 held
    S.journal.tab = "skills"
    frame(0, "journal")
    left(B.l1)
    Menu.capture("journal_key", "menu")
    for _, bits in ipairs({ B.l1, 0, B.r3 }) do frame(bits, "journal") end
    Menu.cancel()
    eq(frame(CHORD, "journal"), "close", "closed"); eq(S.journal.tab, "enemies", "the tab chosen stays")
    -- cancel closes it as well: L1 held then was a press of its own
    game()
    S.journal.tab = "skills"
    frame(0, "journal")
    left(B.l1)
    eq(left(B.l1 | CANCEL), "close", "closed"); eq(S.journal.tab, "enemies", "the tab chosen stays")
end)

test("the signs are those of the device touched last; a stick touches nothing", function()
    game()
    local function signs(window)
        S.window.shown = window
        local list = {}
        for _, vk in ipairs({ LEFT, RIGHT, UP, DOWN, PGUP, PGDN, ENTER, BACK, F7, F8 }) do
            list[#list + 1] = (PadKeys.sign(vk)) or "-"
        end
        return table.concat(list, " ")
    end
    local none = "- - - - - - - - - -"
    frame(0, "journal")
    eq(signs("journal"), none, "opened with a key")
    frame(1 << 22, "journal")
    eq(signs("journal"), none, "a stick tilted")
    frame(B.r1, "journal")
    eq(signs("journal"), "LT_T RT_T POV_U POV_D LT_B RT_B - - R_R R_U", "the journal's, by the pad")
    eq(signs("settings"), "POV_L POV_R POV_U POV_D - - R_D R_R - R_R", "the settings'")
    eq(select(2, PadKeys.sign(ENTER)), "Cross", "with its name")
    R.state.keys_down[DOWN] = true
    frame(0, "journal")
    eq(signs("journal"), none, "a key again")
    tap(CANCEL, "journal")
    PadKeys.key_used()
    eq(signs("journal"), none, "a window opened with a key")
    eq(chord(), "open", "L1 + R3")
    eq(signs("journal") ~= none, true, "opened with the pad")
    -- a key of the settings window's own chosen for one of the two: the button that does the same in the journal
    settings:set("settings_key", BACK)
    eq(signs("journal"), "LT_T RT_T POV_U POV_D LT_B RT_B - R_U R_R -", "Backspace for the settings")
    settings:set("settings_key", F8)
    settings:set("journal_key", BACK)
    eq(signs("journal"), "LT_T RT_T POV_U POV_D LT_B RT_B - R_R - R_U", "Backspace for the journal")
end)

test("a wait for a key takes nothing from the pad; cancel gives it up", function()
    game()
    frame(0, "settings")
    Menu.capture("journal_key", "window")
    for _, bits in ipairs({ B.down, B.cross | B.decide, B.triangle }) do
        local what, keys = tap(bits, "settings")
        eq(tostring(what) .. keys, "nil", "nothing"); eq(Menu.capturing(), true, "it goes on waiting")
    end
    eq(tap(B.circle | B.cancel, "settings"), nil, "the window stays"); eq(Menu.capturing(), false, "given up")
    Menu.capture("settings_key", "menu")
    tap(B.circle | B.cancel, "settings")
    eq(Menu.capturing(), true, "the menu's own wait is its own")
end)

test("a key and a button in one frame are one press", function()
    game()
    for vk in pairs(JournalUI.KEYS) do held[vk] = false end
    frame(0, "journal")
    R.state.keys_down[DOWN] = true
    eq(select(2, frame(B.down, "journal")), "28", "once")
end)

T.finish()
