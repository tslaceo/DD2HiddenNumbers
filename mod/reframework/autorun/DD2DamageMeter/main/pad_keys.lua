-- The keys of the mod's screen on a gamepad, a part of the entry file (DD2DamageMeter.lua). The screen knows keys only
-- as virtual key codes, so a button becomes the code of the key that does the same, and the signs beside the hints are
-- those of the device touched last. The pad is read (game/pad.lua) only while the screen is open or may be opened by
-- it, and never while the game is paused by somebody else.
--
-- The button the game confirms with is Enter, the one it cancels with Backspace; the D-pad is the arrows; L2 and R2 are
-- PgUp and PgDn; the square is R, in the list of the settings' sections Del; L1 and R1 are the left and the right arrow
-- in an open fight, whose tabs they turn, and nothing elsewhere. L1 + R3 opens and closes.
--
--   PadKeys.init(env)            at each load, before anything else here. env = { S, settings }, the entry file's; what
--                                is kept is in S.pad = { last = the buttons a frame ago | nil (not known), used =
--                                whether the pad was touched last, keys = this frame's presses, by key code, way =
--                                the button of the D-pad that counts again, at = the place told last, tab = the tab
--                                before L1 turned it }
--   PadKeys.read(t, window, ready, at) -> what | nil    once a frame, before the screen's keys. t: seconds, also in a
--                                pause; window: "screen", "move" while it gives way to the meter being moved, or nil;
--                                ready: whether the pad may open it now; at: the place in it (screen_view.lua: root,
--                                depth, tab, dialog). what: "open" or "close" it. L1 of an L1 + R3 turns the tab before
--                                it is part of the two: when they close the screen, at.tab is put back
--   PadKeys.forget()             instead of it in a frame the pad is not to be read: what is down then is no press
--                                later
--   PadKeys.pressed(keys, held) -> { [vk] = true }  which of the screen's `keys` (by code) went down in this frame, on
--                                the keyboard or on the pad; an arrow held down counts again and again, as the
--                                D-pad. held: { [vk] = down a frame ago }, kept here (a key it does not know was
--                                never seen up). None while a wait for a key runs. After PadKeys.read or .forget
--   PadKeys.ways(held) -> dx, dy    which way the arrows (by the same `held`) and the D-pad are down now, -1, 0 or 1
--                                each: right and down are 1, two against each other none
--   PadKeys.key_used()           a key of the keyboard's opened or closed the screen, or the mouse was used on it
--   PadKeys.sign(vk) -> tag, letters | nil    the button that does what the key does, at the place told last; nil while
--                                the keyboard is in use, and for a key without one
--   PadKeys.up() -> boolean      whether all that can have closed the screen is up now, so that it does nothing in the
--                                game: every button (the sticks do not count), CLOSING, the keys that open the screen,
--                                and the mouse's right button
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Mouse = require("DD2DamageMeter/game/mouse")
local Menu = require("DD2DamageMeter/ui/menu")
local Pad = require("DD2DamageMeter/game/pad")

local PadKeys = {}

local B = Pad.B
local LEFT, UP, RIGHT, DOWN, PAGE_UP, PAGE_DOWN, ENTER, BACK, ESC, DEL, F, R =
    0x25, 0x26, 0x27, 0x28, 0x21, 0x22, 0x0D, 0x08, 0x1B, 0x2E, 0x46, 0x52
local CLOSING = { F, ENTER, BACK, DEL, R, ESC }
local OPENS = { "journal_key", "settings_key" }
local CHORD = B.l1 | B.r3
local AGAIN_AFTER, AGAIN_EVERY = 0.4, 0.1   -- seconds an arrow or a button of the D-pad is held until it counts again,
                                            -- and from then on

local WAYS = { [B.up] = UP, [B.down] = DOWN, [B.left] = LEFT, [B.right] = RIGHT }
local ARROWS = { [UP] = true, [DOWN] = true, [LEFT] = true, [RIGHT] = true }
local KEYS = {
    screen = { [B.decide] = ENTER, [B.cancel] = BACK, [B.l2] = PAGE_UP, [B.r2] = PAGE_DOWN },
    move = { [B.decide] = ENTER, [B.cancel] = BACK },
}
local TABS = { [B.l1] = LEFT, [B.r1] = RIGHT }
-- The buttons by the key they stand for, as KeySigns.pad has them.
local NAMES = { [LEFT] = "left", [RIGHT] = "right", [UP] = "up", [DOWN] = "down", [PAGE_UP] = "l2", [PAGE_DOWN] = "r2",
    [ENTER] = "decide", [F] = "decide", [BACK] = "cancel", [ESC] = "cancel", [R] = "square", [DEL] = "square" }
local TAB_NAMES = { [LEFT] = "l1", [RIGHT] = "r1" }

local S, settings                            -- the entry file's, set by PadKeys.init

-- What the place in the screen changes: the tabs of an open fight, the list of the settings' sections.
local function has_tabs(at)
    return at ~= nil and at.dialog == nil and at.root == "journal" and at.depth == 3
end

local function in_sections(at)
    return at ~= nil and at.root == "settings" and at.depth == 2
end

-- The buttons down now. A pad that tells no confirm and cancel has them where most games do.
local function buttons()
    local now = Pad.buttons()
    if now & (B.cross | B.circle) ~= 0 and now & (B.decide | B.cancel) == 0 then
        if now & B.cross ~= 0 then now = now | B.decide end
        if now & B.circle ~= 0 then now = now | B.cancel end
    end
    return now
end

-- Whether what opens the screen was pressed just now. Two buttons never come down in one frame: both are down now and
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

function PadKeys.read(t, window, ready, at)
    local P = S.pad
    P.now = t
    P.at = window ~= nil and at or nil
    if window == nil and (not ready or settings.values.pad_open == "off") then return PadKeys.forget() end
    local now, was = buttons(), P.last
    P.last, P.keys = now, {}
    -- a button of the D-pad held on from somewhere else moves nothing here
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
    if window == nil then
        if not opens then return nil end
        P.used = true
        return "open"
    end
    if opens then
        if P.tab ~= nil and has_tabs(at) then at.tab = P.tab end
        return "close"
    end
    if now & ~was & Pad.REAL ~= 0 or now & B.l1 == 0 then
        P.tab = window == "screen" and has_tabs(at) and hit(B.l1) and at.tab or nil
    end
    ways(P, t, now, was)
    for bit, vk in pairs(KEYS[window]) do
        if hit(bit) then P.keys[vk] = true end
    end
    if window ~= "screen" then return nil end
    if hit(B.square) then P.keys[in_sections(at) and DEL or R] = true end
    if has_tabs(at) then
        for bit, vk in pairs(TABS) do
            if hit(bit) then P.keys[vk] = true end
        end
    end
    return nil
end

-- Whether an arrow that stays down counts again; `went`: it came down just now. The one that came down last does.
local function again(P, vk, went, down)
    if went then
        P.arrow, P.arrow_at = vk, P.now + AGAIN_AFTER
    elseif P.arrow == vk then
        if not down then
            P.arrow = nil
        elseif P.now >= P.arrow_at then
            P.arrow_at = P.now + AGAIN_EVERY
            return true
        end
    end
    return false
end

function PadKeys.pressed(keys, held)
    local P, out = S.pad, {}
    for vk in pairs(keys) do
        local down = reframework:is_key_down(vk) == true
        local went = down and held[vk] == false
        if went then out[vk], P.used = true, false end
        -- one that was held on from somewhere else does nothing here
        if ARROWS[vk] and again(P, vk, went, down and held[vk] == true) then out[vk] = true end
        held[vk] = down
        if P.keys[vk] then out[vk] = true end
    end
    if Menu.capturing() then
        P.arrow = nil
        return {}
    end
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
    local P = S.pad
    if not P.used then return nil end
    local name = has_tabs(P.at) and TAB_NAMES[vk] or NAMES[vk]
    if name == nil then return nil end
    return KeySigns.pad(name)
end

function PadKeys.up()
    if Pad.buttons() & Pad.REAL ~= 0 or Mouse.right_down() then return false end
    for _, vk in ipairs(CLOSING) do
        if reframework:is_key_down(vk) == true then return false end
    end
    for _, key in ipairs(OPENS) do
        if reframework:is_key_down(settings.values[key]) == true then return false end
    end
    return true
end

function PadKeys.init(env)
    S, settings = env.S, env.settings
    if type(S.pad) ~= "table" then S.pad = { used = false } end
    S.pad.now = S.pad.now or 0
    PadKeys.forget()
end

return PadKeys
