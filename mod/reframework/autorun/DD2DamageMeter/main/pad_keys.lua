-- The keys of the mod's windows on a gamepad, a part of the entry file (DD2DamageMeter.lua). The windows know keys only
-- as virtual key codes, so a button becomes the code of the key that does the same, and the signs beside the hints are
-- those of the device touched last. The pad is read (game/pad.lua) only while a window is open or may be opened by it,
-- and never while the game is paused by somebody else.
--
--   PadKeys.init(env)            at each load, before anything else here. env = { S, settings }, the entry file's; what
--                                is kept is in S.pad = { last = the buttons a frame ago | nil (not known), used =
--                                whether the pad was touched last, keys = this frame's presses, by key code, way =
--                                the button of the D-pad that counts again, tab = the journal's before L1 moved it }
--   PadKeys.read(t, window, ready) -> what | nil    once a frame, before the windows' keys. t: seconds, also in a
--                                pause; window: "journal" | "settings", the open one, "move" while the settings give
--                                way to the meter being moved, or nil; ready: whether the pad may open the journal
--                                now. what: "open" the journal, "close" the open window, "settings": from the journal
--                                to them. L1 of an L1 + R3 is the journal's tab before it is part of the two: when
--                                they close the journal, its tab is put back
--   PadKeys.forget()             instead of it in a frame the pad is not to be read: what is down then is no press
--                                later
--   PadKeys.pressed(keys, held) -> { [vk] = true }  which of the open window's `keys` (by code) went down in this
--                                frame, on the keyboard or on the pad; held: { [vk] = down a frame ago }, kept here (a
--                                key it does not know was never seen up). None while a wait for a key runs
--   PadKeys.ways(held) -> dx, dy    which way the arrows (by the same `held`) and the D-pad are down now, -1, 0 or 1
--                                each: right and down are 1, two against each other none
--   PadKeys.key_used()           a key of the keyboard's opened or closed a window
--   PadKeys.sign(vk) -> tag, letters | nil    the button that does in the window drawn what the key does; nil while the
--                                keyboard is in use, and for a key without one
--   PadKeys.up() -> boolean      whether every button is up now (the sticks do not count)
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Menu = require("DD2DamageMeter/ui/menu")
local Pad = require("DD2DamageMeter/game/pad")

local PadKeys = {}

local B = Pad.B
local LEFT, UP, RIGHT, DOWN, PAGE_UP, PAGE_DOWN, ENTER, BACK, ESC, R =
    0x25, 0x26, 0x27, 0x28, 0x21, 0x22, 0x0D, 0x08, 0x1B, 0x52
local CHORD = B.l1 | B.r3
local AGAIN_AFTER, AGAIN_EVERY = 0.4, 0.1   -- seconds a button of the D-pad is held until it counts again, and then

-- The D-pad's, in every window; then each window's own.
local WAYS = { [B.up] = UP, [B.down] = DOWN, [B.left] = LEFT, [B.right] = RIGHT }
local KEYS = {
    journal = { [B.l1] = LEFT, [B.r1] = RIGHT, [B.l2] = PAGE_UP, [B.r2] = PAGE_DOWN, [B.square] = R },
    settings = { [B.decide] = ENTER, [B.cancel] = BACK },
}
KEYS.move = KEYS.settings
-- The buttons by the key they stand for, as KeySigns.pad has them.
local NAMES = {
    journal = { [LEFT] = "l1", [RIGHT] = "r1", [PAGE_UP] = "l2", [PAGE_DOWN] = "r2", [UP] = "up", [DOWN] = "down",
        [R] = "square" },
    settings = { [LEFT] = "left", [RIGHT] = "right", [UP] = "up", [DOWN] = "down", [ENTER] = "decide",
        [BACK] = "cancel", [ESC] = "cancel" },
}

local S, settings                            -- the entry file's, set by PadKeys.init

-- The buttons down now. A pad that tells no confirm and cancel has them where most games do.
local function buttons()
    local now = Pad.buttons()
    if now & (B.cross | B.circle) ~= 0 and now & (B.decide | B.cancel) == 0 then
        if now & B.cross ~= 0 then now = now | B.decide end
        if now & B.circle ~= 0 then now = now | B.cancel end
    end
    return now
end

-- Whether what opens the journal was pressed just now. Two buttons never come down in one frame: both are down now and
-- were not both a frame ago.
local function opening(now, was)
    return settings.values.pad_open == "l1_r3" and now & CHORD == CHORD and was & CHORD ~= CHORD
end

-- The D-pad's presses: one held down counts again and again.
local function ways(P, t, now, was)
    for bit, vk in pairs(WAYS) do
        if now & bit ~= 0 then
            if was & bit == 0 then
                P.keys[vk], P.way, P.again = true, bit, t + AGAIN_AFTER
            elseif P.way == bit and P.again ~= nil and t >= P.again then
                P.keys[vk], P.again = true, t + AGAIN_EVERY
            end
        elseif P.way == bit then
            P.way = nil
        end
    end
end

function PadKeys.forget()
    local P = S.pad
    P.last, P.way, P.tab, P.keys = nil, nil, nil, {}
end

function PadKeys.read(t, window, ready)
    local P = S.pad
    if window == nil and (not ready or settings.values.pad_open == "off") then return PadKeys.forget() end
    local now, was = buttons(), P.last
    P.last, P.keys = now, {}
    -- a button of the D-pad held on from another window moves nothing in this one
    if window ~= P.window then P.window, P.way, P.tab = window, nil, nil end
    if was == nil then return nil end
    local function hit(bit) return now & bit ~= 0 and was & bit == 0 end
    if window ~= nil and now & ~was & Pad.REAL ~= 0 then P.used = true end
    if Menu.capturing() then
        P.way, P.tab = nil, nil
        if select(2, Menu.waiting_for()) == "window" and hit(B.cancel) then Menu.cancel() end
        return nil
    end
    local opens = opening(now, was)
    local what
    if window == nil then
        if not opens then return nil end
        P.used, what = true, "open"
    elseif opens or window == "journal" and hit(B.cancel) then
        what = "close"
        if opens and P.tab ~= nil then S.journal.tab, S.journal.dirty = P.tab, true end
    elseif window == "journal" and hit(B.triangle) then
        what = "settings"
    end
    if what ~= nil then return what end
    if now & ~was & Pad.REAL ~= 0 or now & B.l1 == 0 then
        P.tab = window == "journal" and hit(B.l1) and S.journal.tab or nil
    end
    ways(P, t, now, was)
    for bit, vk in pairs(KEYS[window]) do
        if hit(bit) then P.keys[vk] = true end
    end
    return nil
end

function PadKeys.pressed(keys, held)
    local P, out = S.pad, {}
    for vk in pairs(keys) do
        local down = reframework:is_key_down(vk) == true
        if down and held[vk] == false then out[vk], P.used = true, false end
        held[vk] = down
        if P.keys[vk] then out[vk] = true end
    end
    if Menu.capturing() then return {} end
    return out
end

function PadKeys.ways(held)
    local now = S.pad.last or 0
    local function down(vk, bit) return (held[vk] == true or now & bit ~= 0) and 1 or 0 end
    return down(RIGHT, B.right) - down(LEFT, B.left), down(DOWN, B.down) - down(UP, B.up)
end

function PadKeys.key_used()
    S.pad.used = false
end

function PadKeys.sign(vk)
    if not S.pad.used then return nil end
    local window = S.window.shown == "settings" and "settings" or "journal"
    local name = NAMES[window][vk]
    if name == nil and vk == settings.values.settings_key then
        name = window == "settings" and "cancel" or "triangle"
    elseif name == nil and vk == settings.values.journal_key and window == "journal" then
        name = "cancel"
    end
    if name == nil then return nil end
    return KeySigns.pad(name)
end

function PadKeys.up()
    return Pad.buttons() & Pad.REAL == 0
end

function PadKeys.init(env)
    S, settings = env.S, env.settings
    if type(S.pad) ~= "table" then S.pad = { used = false } end
    PadKeys.forget()
end

return PadKeys
