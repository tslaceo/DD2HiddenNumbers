-- The meter being moved by the player, a part of the entry file (DD2DamageMeter.lua): begun from its row of the
-- settings window, which gives way meanwhile (it stays open: the game is held as for it, main/windows.lua). The meter
-- is seen alone, the open fight's live window or an example (example_fight.lua), with a line of what the keys do
-- (ui/move_hints.lua).
-- The arrows or the gamepad's cross move it: a press by STEP, held on for AFTER s ever faster, two of them across; the
-- mouse, while the REFramework menu is open, takes it anywhere. All of it stays on the screen. Its place is S.move's
-- until the player confirms: only then do the settings `window_x`, `window_y` take it, so whatever else ends the
-- moving is a cancel, and the meter is where it stood: back or the settings key; the player character dead or gone (a
-- load, the title) or there again; a menu of the game; the REFramework menu opened or closed; the settings window
-- closed; an error of the drawing; a load of the scripts.
--
--   MoveMeter.init(env)          at each load, before anything else here. env = { S, settings, guard, ctx,
--                                player_character } of the entry file, live_show() -> the switches of the live window's
--                                blocks, and sign(vk) -> tag | nil, letters, the signs of the hints. What is kept is
--                                in S.move, nil while nothing is moved, and S.move_fade
--   MoveMeter.on() -> boolean    whether it is being moved: the settings window's keys are its own then
--   MoveMeter.start(), MoveMeter.cancel() -> whether there was something to cancel
--   MoveMeter.keys(pressed)      once a frame while it is on: the presses (PadKeys.pressed) and what is held down
--   MoveMeter.show(state)        before the meter is drawn: gives the overlay's state the place and the example
--   MoveMeter.take(actions) -> boolean   what the mouse did with the meter; true: nobody else's while it is on
--   MoveMeter.frame() -> boolean once a frame in the settings window's place, after the meter: draws the line of the
--                                keys. true: the window is not to be drawn. The one fades out before the other comes
local ExampleFight = require("DD2DamageMeter/example_fight")
local actors = require("DD2DamageMeter/game/actors")
local draw_failed = require("DD2DamageMeter/main/draw_failed")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Windows = require("DD2DamageMeter/main/windows")
local Gfx = require("DD2DamageMeter/ui/gfx")
local MoveHints = require("DD2DamageMeter/ui/move_hints")
local Overlay = require("DD2DamageMeter/ui/overlay")

local MoveMeter = {}

local ENTER, BACK = 0x0D, 0x08
-- Pixels on a display of 1920 x 1080, as many times more or less on another (a step is a whole one at least); seconds.
local STEP = 1
local AFTER, SLOW, FAST, GROWS = 0.25, 60, 1300, 1.2 -- held on: from SLOW a second to FAST within GROWS s
local LONGEST_FRAME = 0.1

local S, settings, guard, env                -- the entry file's, set by MoveMeter.init

function MoveMeter.on()
    return S.move ~= nil
end

local function dead()
    local hp = actors.health(env.player_character())
    return hp ~= nil and hp <= 0
end

function MoveMeter.start()
    local x, y = Overlay.place(settings)
    S.move = { x = x, y = y, at = { x = x, y = y }, clock = S.now, world = S.world == true, dead = dead() }
end

function MoveMeter.cancel()
    local was = S.move ~= nil
    S.move = nil
    return was
end

-- All of it on the display, by its size as it was drawn last (it was not yet in the frame it was begun in). One larger
-- than the display has its upper left corner there.
local function keep_inside(M)
    local w, h = Gfx.display()
    local left, right, down = Overlay.extent()
    if M.shown and w ~= nil and left ~= nil then
        M.x = math.max(math.ceil(left), math.min(M.x, math.floor(w - right)))
        M.y = math.max(0, math.min(M.y, math.floor(h - down)))
    end
    M.at.x, M.at.y = math.floor(M.x + 0.5), math.floor(M.y + 0.5)
end

-- Where he left it alone the settings keep their place, also one that this display has no room for.
local function confirm(M)
    keep_inside(M) -- a drag's end was told after this was done last
    if M.moved then
        settings:set("window_x", M.at.x)
        settings:set("window_y", M.at.y)
    end
    S.move = nil
end

local function move_by(M, dx, dy)
    M.x, M.y, M.moved = M.x + dx, M.y + dy, true
end

local function step(M, dx, dy)
    local far = math.max(1, STEP * Gfx.factor())
    move_by(M, dx * far, dy * far)
end

-- The arrows held now. One that comes down moves it a step at once; turned about, they start slowly again.
local function held_on(M, passed)
    local dx, dy = PadKeys.ways(S.settings_window.keys)
    local was_x, was_y = M.dx or 0, M.dy or 0
    M.dx, M.dy = dx, dy
    if dx == 0 and dy == 0 then
        M.since = nil
        return
    end
    if M.since == nil or dx * was_x < 0 or dy * was_y < 0 then M.since = S.now end
    step(M, dx ~= was_x and dx or 0, dy ~= was_y and dy or 0)
    local held = S.now - M.since - AFTER
    if held > 0 then
        local way = (SLOW + (FAST - SLOW) * math.min(1, held / GROWS) ^ 2) * passed * Gfx.factor()
        move_by(M, dx * way, dy * way)
    end
end

function MoveMeter.keys(pressed)
    local M = S.move
    if pressed[BACK] or (S.world == true) ~= M.world or not M.dead and dead() then return MoveMeter.cancel() end
    -- not while the mouse holds it; a confirm in the frame it is let go waits for the place, told as that one is drawn
    local down, dragged = Overlay.mouse()
    if pressed[ENTER] and not down then M.done = true end
    if M.done then
        if not dragged then confirm(M) end
        return
    end
    local passed = math.max(0, math.min(LONGEST_FRAME, S.now - M.clock))
    M.clock = S.now
    held_on(M, passed)
    keep_inside(M)
end

function MoveMeter.show(state)
    local M = S.move
    if M == nil then return end
    if state.mode ~= "live" or state.live == nil then
        local lang = env.ctx.i18n.lang()
        if M.lang ~= lang then
            M.lang, M.example = lang, nil
            guard("example fight", function()
                M.example = ExampleFight.model(actors.party(), env.live_show(), env.ctx)
            end)
        end
        if M.example == nil then return MoveMeter.cancel() end
        state.mode, state.live, state.fight = "live", M.example, "example"
    end
    state.details, state.at, M.shown = nil, M.at, true
end

function MoveMeter.take(a)
    local M = S.move
    if M == nil then return false end
    if type(a.moved) == "table" then M.x, M.y, M.moved = a.moved.x, a.moved.y, true end
    return true
end

local function draw_hints()
    local M, meter = S.move, nil
    local left, right, down = Overlay.extent()
    if M ~= nil and left ~= nil then meter = { M.at.x - left, M.at.y, M.at.x + right, M.at.y + down } end
    local a, err = MoveHints.draw({ sign = env.sign, meter = meter }, settings)
    if err then
        draw_failed("moving the meter", err)
        MoveMeter.cancel()
    elseif M ~= nil then
        if a.cancel then return MoveMeter.cancel() end
        if a.done then return confirm(M) end
        if a.dx ~= 0 or a.dy ~= 0 then step(M, a.dx, a.dy) end
    end
end

-- S.move_fade = { hints = whether the line is what is drawn, k = how much of it or of the window, at = when }.
function MoveMeter.frame()
    local F, wanted = S.move_fade, S.move ~= nil
    local by = Windows.SECONDS > 0 and math.max(0, S.now - F.at) / Windows.SECONDS or 1
    F.at = S.now
    if F.hints ~= wanted then
        F.k = F.k - by
        if F.k <= 0 then F.hints, F.k = wanted, 0 end
    end
    if F.hints == wanted then F.k = math.min(1, F.k + by) end
    if F.k < 1 then Gfx.fade(S.window.k * F.k) end
    if F.hints then draw_hints() end
    return F.hints
end

function MoveMeter.init(e)
    env, S, settings, guard = e, e.S, e.settings, e.guard
    S.move, S.move_fade = nil, { hints = false, k = 1, at = S.now }
end

return MoveMeter
