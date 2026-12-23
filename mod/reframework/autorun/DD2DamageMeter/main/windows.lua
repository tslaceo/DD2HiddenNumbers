-- The mod's two windows, the journal and the settings, as they come and go, a part of the entry file
-- (DD2DamageMeter.lua). Which of them is open is told by S.journal.open and S.settings_window.open; what is drawn
-- follows that with a short fade, the one that goes first, then the one that comes. While one is there to be seen the
-- game is held: paused in the mod's name, its HUD hidden (game/hold.lua).
--
-- When the game is held. A pause that outlives its window is the worst this mod could do, so nothing has to go right
-- for it to be given back: in each frame it stays only if a window was drawn in that very frame, without an error,
-- where it can be seen, with the player character there and nobody else pausing. In any other frame it is given back:
--   at once    the window's drawing or its models raised, the game's look was lost under it, or the player character
--              is gone (a load, the title): that window goes on without a pause until it is closed; the window cannot
--              be seen for a while; somebody else pauses (a menu of the game); a script reset; no frame came for IDLE
--              ticks of the game (Windows.tick)
--   gently     the window closed: once every button of the gamepad is up, so that the press that closed it does nothing
--              in the game, or LONGEST s after it went
-- And a pause that comes and goes would be no better: one given back to somebody else within SOON frames after it was
-- taken, twice running, is not taken again until the window is closed.
--
--   Windows.init(env)            at each load, before anything else here. env = { S, settings, guard, log_line } of the
--                                entry file, and held(on), told when the game is held and when no longer. What is kept
--                                is in S.window = { shown = the window drawn | nil, k = how much of it, 0..1, ... } and
--                                S.hold (Hold.new)
--   Windows.open() -> "journal" | "settings" | nil    the one that is open; its own keys wait until it is drawn, the
--                                gamepad's buttons that close it or lead from the journal to the settings do not
--   Windows.step(t) -> the same  once a frame: the one to draw now (also one that is going). t: seconds, also in a
--                                pause. None while somebody else pauses the game
--   Windows.draw(where, frame, t)    its frame, at its strength, an error caught: where: its name in debug.log
--   Windows.refuse()             the open window's keys raised, or Windows.hold: no pause until every window was closed
--   Windows.hold(t)              at the end of each frame, whatever became of the drawing
--   Windows.tick()               from the game's own update, which goes on when no frame comes
--   Windows.let_go()             a script reset
--   Windows.SECONDS              how long a window takes to come or to go (0: at once)
local Hold = require("DD2DamageMeter/game/hold")
local Hook = require("DD2DamageMeter/game/hook")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Gfx = require("DD2DamageMeter/ui/gfx")

local Windows = { SECONDS = 10 / 60 }        -- as long as the game's own menus take

local LONGEST = 3
local IDLE, SOON = 30, 30

local S, settings, guard, log_line, held     -- the entry file's, set by Windows.init

function Windows.open()
    if S.journal.open then return "journal" end
    if S.settings_window.open then return "settings" end
    return nil
end

function Windows.step(t)
    local W = S.window
    local passed = W.at ~= nil and math.max(0, t - W.at) or 0
    W.at = t
    if S.paused then
        W.shown, W.k = nil, 0
        return nil
    end
    local wanted = Windows.open()
    local by = Windows.SECONDS > 0 and passed / Windows.SECONDS or 1
    if W.shown ~= nil and W.shown ~= wanted then
        W.k = W.k - by
        if W.k > 0 then return W.shown end
        W.shown, W.k = nil, 0
    end
    if wanted == nil then return nil end
    W.shown, W.k = wanted, math.min(1, W.k + by)
    return wanted
end

function Windows.draw(where, frame, t)
    local W, errors = S.window, Hook.info().errors
    Gfx.fade(W.k)
    guard(where, frame, t)
    Gfx.fade(1)
    -- after an error W.drawn is not told: Windows.hold gives the pause back
    if Hook.info().errors == errors and (W.shown ~= "settings" or S.settings_window.model ~= nil) then
        W.drawn = Gfx.seen()
    end
end

function Windows.refuse()
    S.window.refused = true
end

local function give_back()
    S.window.left = nil
    Hold.give_back(S.hold)
    held(false)
end

local function refuse(why)
    S.window.refused = true
    log_line("window: the game goes on: " .. why)
end

local function take()
    local taken, why = Hold.take(S.hold)
    if taken then
        S.window.frames = 0
        return held(true)
    end
    if why ~= nil then refuse(why) end
end

-- Somebody else pauses the game, or seems to.
local function give_way()
    local W = S.window
    W.short = W.frames <= SOON and (W.short or 0) + 1 or 0
    give_back()
    if W.short >= 2 then refuse("somebody else pauses it whenever the mod does") end
end

local function hold(t)
    local W, h = S.window, S.hold
    local drawn = W.drawn
    W.drawn = nil
    W.frames = (W.frames or 0) + 1       -- since the pause was taken
    Hold.tend(h, S.pause_ours == true)
    -- one that did not come to be drawn, or not without an error, or was open without the player there (a save loaded
    -- under it may not start in a pause): no pause again until every window was closed
    if W.shown == nil and Windows.open() == nil then
        W.refused, W.short = false, 0
    elseif S.world ~= true or W.shown ~= nil and drawn == nil then
        W.refused = true
    end
    local native = Gfx.native()
    if W.native and not native and settings.values.renderer ~= "imgui" then W.refused = true end
    W.native = native
    if W.shown ~= nil and drawn and not W.refused and not S.paused then
        W.left = nil
        if not h.paused then take() end
    elseif h.paused then
        if S.paused then return give_way() end
        if W.shown ~= nil or S.world ~= true then return give_back() end
        W.left = W.left or t
        if PadKeys.up() then return give_back() end
        if t < W.left or t - W.left >= LONGEST then
            log_line("window: a button of the gamepad did not come up, the game goes on")
            give_back()
        end
    end
end

-- The ticks start anew last: a frame that raises here is none.
function Windows.hold(t)
    hold(t)
    S.window.ticks = 0
end

function Windows.tick()
    local W, h = S.window, S.hold
    W.ticks = (W.ticks or 0) + 1
    if W.ticks <= IDLE then return end
    if h.paused then give_back() else Hold.tend(h, false) end
end

function Windows.let_go()
    if S.hold.paused then give_back() else Hold.give_back(S.hold) end
end

function Windows.init(env)
    S, settings, guard, log_line, held = env.S, env.settings, env.guard, env.log_line, env.held
    if type(S.window) ~= "table" then S.window = { k = 0 } end
    if type(S.hold) ~= "table" then S.hold = Hold.new() end
end

return Windows
