-- The meter being moved by the player, a part of the entry file (DD2DamageMeter.lua): begun from its row of the
-- settings, for which the mod's screen gives way to the paused world (main/windows.lua, its phase "move"). The meter is
-- seen with the open fight's numbers or an example's (example_fight.lua), a line of what the keys do and, where the
-- game does not show its HUD under the pause, frames in the places of its map, bars, hints and lines of what was
-- picked up (ui/move_hints.lua). A frame of the same look goes with the meter: the room it takes from its place on when
-- it is at its largest with the settings as they are. That is a party of four with a row for each in every block, in
-- the fight or in its summary, whichever is higher of those that come by themselves (by the toggle key alone: of both),
-- as the overlay lays it out itself (ExampleFight.largest, Overlay.measure); and never less than the meter that is
-- seen. A meter that grows stays where it stands, also over the picture's lower edge, and so the frame goes on under
-- that.
-- The arrows or the gamepad's cross move it: a press by STEP, held on for AFTER s ever faster, two of them across; the
-- mouse, while the REFramework menu is open, takes it anywhere. All of it stays in the picture (Overlay.inside). Its
-- place is S.move's until the player confirms: only then do the settings `window_x`, `window_y` take it, so whatever
-- else ends the moving is a cancel, and the meter is where it stood. It is over then, but what is seen of it stays until
-- the world is black (MoveMeter.forget).
--
--   MoveMeter.init(env)          at each load, before anything else here. env = { S, settings, guard, ctx } of the
--                                entry file, live_show(), summary_show() -> the switches of the live window's and
--                                the summary's blocks, and sign(vk) -> tag | nil, letters, the signs of the hints.
--                                What is kept is in S.move
--   MoveMeter.on() -> boolean    whether it is being moved
--   MoveMeter.start()
--   MoveMeter.cancel()           ends it, the meter back at its old place
--   MoveMeter.forget()           the world is not seen any more: nothing of it is kept
--   MoveMeter.keys(pressed, held, back) -> "enter" | "back" | nil    once a frame while it is on: the presses
--                                (PadKeys.pressed) and what is held down; back: Esc or the mouse says "back", as
--                                Backspace does. What it gives: it is over, the place taken or given up, and the
--                                screen comes back on the row it was begun from
--   MoveMeter.show(state)        before the meter is drawn: gives the overlay's state the place and the example
--   MoveMeter.take(actions) -> boolean   what the mouse did with the meter; true: nobody else's while there is a move
--   MoveMeter.hints() -> err     after the meter: the line of the keys and the frames. One that cannot be measured is
--                                left out, an error of the entry file's log
local ExampleFight = require("DD2DamageMeter/example_fight")
local actors = require("DD2DamageMeter/game/actors")
local gauges = require("DD2DamageMeter/game/gauges")
local Hold = require("DD2DamageMeter/game/hold")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Gfx = require("DD2DamageMeter/ui/gfx")
local MoveHints = require("DD2DamageMeter/ui/move_hints")
local Overlay = require("DD2DamageMeter/ui/overlay")

local MoveMeter = {}

local F, ENTER, BACK = 0x46, 0x0D, 0x08
-- Pixels on a display of 1920 x 1080, as many times more or less on another (a step is a whole one at least); seconds.
local STEP = 1
local AFTER, SLOW, FAST, GROWS = 0.25, 60, 1300, 1.2 -- held on: from SLOW a second to FAST within GROWS s
local LONGEST_FRAME = 0.1
-- The game's HUD fades in within a quarter of a second, if it does under a pause: so long is it waited for, and one
-- less lit than LIT is none. The frames come and go in COMES s.
local HUD_COMES, LIT, COMES = 0.5, 0.5, 0.25

local S, settings, guard, env                -- the entry file's, set by MoveMeter.init

-- S.move = { x, y = its place, at = the same in whole pixels, for the overlay, home = where it stood, clock = when its
-- keys were read last, moved, ended, dx, dy, since = the arrows held and since when, done = confirmed while the mouse
-- held it, shown = it was drawn, example, lang, largest = the overlay's states of the largest meter (false: they or
-- their sizes are not to be had), notice = the overlay's, seen = when its hints were drawn first, frames = how much of
-- the frames of the HUD is there, drawn_at }

function MoveMeter.on()
    return S.move ~= nil and not S.move.ended
end

function MoveMeter.start()
    local x, y = Overlay.place(settings)
    S.move = { x = x, y = y, at = { x = x, y = y }, home = { x = x, y = y }, clock = S.now, frames = 0 }
end

function MoveMeter.cancel()
    local M = S.move
    if M == nil or M.ended then return end
    M.x, M.y, M.ended = M.home.x, M.home.y, true
    M.at.x, M.at.y = M.home.x, M.home.y
end

function MoveMeter.forget()
    S.move = nil
end

-- All of it in the picture, by its size as it was drawn last (it was not yet in the frame it was begun in). One larger
-- than the picture has its upper left corner there.
local function keep_inside(M)
    local left, right, down = Overlay.extent()
    if M.shown and left ~= nil then M.x, M.y = Overlay.inside(M.x, M.y, left, right, down) end
    M.at.x, M.at.y = math.floor(M.x + 0.5), math.floor(M.y + 0.5)
end

-- Where he left it alone the settings keep their place, also one that this display has no room for.
local function confirm(M)
    keep_inside(M) -- a drag's end was told after this was done last
    if M.moved then
        settings:set("window_x", M.at.x)
        settings:set("window_y", M.at.y)
    end
    M.ended = true
end

local function move_by(M, dx, dy)
    M.x, M.y, M.moved = M.x + dx, M.y + dy, true
end

local function step(M, dx, dy)
    local far = STEP * Gfx.factor()
    move_by(M, dx * far, dy * far)
end

-- The arrows held now. One that comes down moves it a step at once; turned about, they start slowly again.
local function held_on(M, held, passed)
    local dx, dy = PadKeys.ways(held)
    local was_x, was_y = M.dx or 0, M.dy or 0
    M.dx, M.dy = dx, dy
    if dx == 0 and dy == 0 then
        M.since = nil
        return
    end
    if M.since == nil or dx * was_x < 0 or dy * was_y < 0 then M.since = S.now end
    step(M, dx ~= was_x and dx or 0, dy ~= was_y and dy or 0)
    local long = S.now - M.since - AFTER
    if long > 0 then
        local way = (SLOW + (FAST - SLOW) * math.min(1, long / GROWS) ^ 2) * passed * Gfx.factor()
        move_by(M, dx * way, dy * way)
    end
end

function MoveMeter.keys(pressed, held, back)
    local M = S.move
    if back or pressed[BACK] then
        MoveMeter.cancel()
        return "back"
    end
    -- not while the mouse holds it; a confirm in the frame it is let go waits for the place, told as that one is drawn
    local down, dragged = Overlay.mouse()
    if (pressed[F] or pressed[ENTER]) and not down then M.done = true end
    if M.done then
        if dragged then return nil end
        confirm(M)
        return "enter"
    end
    local passed = math.max(0, math.min(LONGEST_FRAME, S.now - M.clock))
    M.clock = S.now
    held_on(M, held, passed)
    keep_inside(M)
    return nil
end

-- The largest meter in the views that come by themselves, or in both.
local function largest_views()
    local live, summary = ExampleFight.largest(env.live_show(), env.summary_show(), env.ctx)
    local in_fight, after = settings.values.meter_in_fight ~= false, settings.values.summary_after_fight
    local views = {}
    if in_fight or not after then views[1] = { mode = "live", live = live } end
    if after or not in_fight then views[#views + 1] = { mode = "summary", summary = summary } end
    return views
end

function MoveMeter.show(state)
    local M = S.move
    if M == nil then return end
    M.notice = state.notice
    if M.largest == nil then
        M.largest = false
        guard("largest meter", function() M.largest = largest_views() end)
    end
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
    -- over, it is the settings' again, and a mouse that still holds it does not take it along
    state.details, state.at, M.shown = nil, not M.ended and M.at or nil, true
end

function MoveMeter.take(a)
    local M = S.move
    if M == nil then return false end
    if type(a.moved) == "table" and not M.ended then M.x, M.y, M.moved = a.moved.x, a.moved.y, true end
    return true
end

-- By the bars the game draws of him, and by its own number for the whole HUD where it has one.
local function hud_there()
    local hud = S.world == true and gauges.player(S.t) or nil
    return hud ~= nil and hud.alpha >= LIT and (Hold.hud_alpha() or 1) >= LIT
end

-- How much of the frames there is now.
local function frames_now(M)
    local passed = math.max(0, S.now - (M.drawn_at or S.now))
    M.drawn_at, M.seen = S.now, M.seen or S.now
    local there = true
    guard("player bars", function() there = hud_there() end)
    if there then
        M.frames = math.max(0, M.frames - passed / COMES)
    elseif S.now - M.seen >= HUD_COMES then
        M.frames = math.min(1, M.frames + passed / COMES)
    end
    return M.frames
end

-- The room of the largest meter at the place of the one that is seen, `meter`, and at least that one's; nil: not to be
-- had.
local function room(M, meter, x, y)
    if not M.largest then return nil end
    local all = { table.unpack(meter) }
    local ok = guard("largest meter", function()
        for _, view in ipairs(M.largest) do
            view.notice = M.notice
            local left, right, down, err = Overlay.measure(view, settings)
            if err then error(err, 0) end
            all[1], all[3], all[4] = math.min(all[1], x - left), math.max(all[3], x + right), math.max(all[4], y + down)
        end
    end)
    if not ok then M.largest = false end
    return ok and all or nil
end

function MoveMeter.hints()
    local M, meter, largest = S.move, nil, nil
    if M == nil then return nil end
    local left, right, down, x, y = Overlay.extent()
    if left ~= nil then
        meter = { x - left, y, x + right, y + down }
        largest = room(M, meter, x, y)
    end
    return MoveHints.draw({ sign = env.sign, meter = meter, largest = largest, frames = frames_now(M) })
end

function MoveMeter.init(e)
    env, S, settings, guard = e, e.S, e.settings, e.guard
    S.move = nil
end

return MoveMeter
