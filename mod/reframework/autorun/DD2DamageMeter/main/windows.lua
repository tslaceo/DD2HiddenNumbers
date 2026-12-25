-- The mod's one screen, the journal and the settings, as it comes and goes, a part of the entry file
-- (DD2DamageMeter.lua): the world goes black, the screen comes up from the black, and back the same way. Meanwhile the
-- game is held: its HUD hidden and, once that has faded out, paused in the mod's name (game/hold.lua). What is on the
-- screen is not known here, only when it is there and how black it is.
--
-- The phases, and how long each takes (seconds, whatever the frames). The times, and how the black comes and goes in
-- them (WAYS), are those of the game's own System screen:
--   "dark"   the world to black, DARK. The HUD goes with it: it lies over the mod's black, and takes Hold.FADE
--   "wait"   all is black, for BLACK at least. The pause is asked for, and all is waited for that has to end or to
--            come first (Windows.wait_for), no longer than it takes: the game goes on until it is paused. A fade or a
--            menu of the game's that began in this time closes the screen. The page can be built here, unseen
--   "come"   the screen up from the black, COME
--   "open"   the screen
--   "go"     the screen to black, and on in the black with the pause still there, GO in all
--   "light"  the world up from the black, LIGHT: most of its light at once, the rest slowly. The game is given back as
--            it begins, so nothing of the screen is ever seen over a game that goes on; but only once every key and
--            button that could have closed it is up (PadKeys.up), so that the press does nothing in the game, or
--            LONGEST s after. It lasts until then
--   "move"   the world up from the black with the pause kept and the HUD shown again, as far as the game shows it under
--            a pause: for the meter to be moved. It lasts until something else is wanted
-- A change of mind turns round where it is: the black goes on from what it was. From the journal to the settings
-- nothing of all this happens: it is one screen.
--
-- When the game is held. A pause or a hidden HUD that outlives the screen is the worst this mod could do, and the
-- screen over a game that goes on is the next: it covers everything. So nothing has to go right for the game to be
-- given back. In each frame the screen stays only if it was drawn in that very frame without an error, where it can be
-- seen, with the pause there by the game's own word, the player character there and nobody else pausing. Else it is
-- closed in that frame: all is given back, the black is gone, and it does not come again until it was not wanted for a
-- frame (Windows.lost tells the entry file, which has to close what it keeps of it). The same when no frame came for
-- IDLE ticks of the game (Windows.tick), and at a script reset (Windows.let_go).
-- Without the player character (the title, a load) there is nothing to hold, and the screen does not come.
--
--   Windows.init(env)            at each load, before anything else here. env = { S, guard, log_line, tell } of the
--                                entry file, and held(on), told when the game is held, from the hiding of its HUD on,
--                                and when no longer. Why the screen was closed goes to log_line; to tell, once each,
--                                what is a failure: a player sees no more of it than the black coming and going, and
--                                most have no debug.log. What is kept is in S.window and S.hold (Hold.new). Read of S:
--                                paused (somebody else pauses the game), pause_ours (Hold.look), world (the player
--                                character is there), fighting (a fight goes on), pad.used
--   Windows.step(t, want) -> phase, k    once a frame, before anything is drawn. t: seconds, also in a pause. want:
--                                "screen", "move", or nil for the world. phase: nil while all is over; k: how much of
--                                its time is over, 0..1. Tells Gfx.cover how black it is, and takes the page away
--                                (Gfx.page) where the world is seen; the page itself is told by who draws it, from
--                                "wait" on
--   Windows.phase() -> phase, k  the same again, for the rest of the frame
--   Windows.draw(where, frame, ...)    what is drawn in a phase, an error caught; where: its name in debug.log. Every
--                                frame of "come", "open", "go" and "move" needs one, or the screen is closed. A frame
--                                that raises or returns false is an error: it is closed too
--   Windows.wait_for() -> what | nil   what the black waits for: "page", its parts from the game; "speech", a spoken
--                                line that could not be hidden with the HUD (game/hold.lua), which the pause would
--                                leave on top of the screen, but never in a fight; both together at most WAIT s.
--                                "pause", and "hud", its fade
--   Windows.lost() -> why | nil  once after the screen was closed from here while it was wanted
--   Windows.close(why)           it is closed at once: an error of the entry file's own, a failure
--   Windows.hold(t)              at the end of each frame, whatever became of the rest
--   Windows.tick()               from the game's own update, which goes on when no frame comes. What was asked of
--                                Sounds.play is played here
--   Windows.let_go()             a script reset
local Fade = require("DD2DamageMeter/game/fade")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local Hold = require("DD2DamageMeter/game/hold")
local Mouse = require("DD2DamageMeter/game/mouse")
local Sounds = require("DD2DamageMeter/game/sounds")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Gfx = require("DD2DamageMeter/ui/gfx")

local Windows = { DARK = 9 / 60, BLACK = 11 / 60, COME = 7 / 60, GO = 19 / 60, LIGHT = 68 / 60, WAIT = 2 }

local LONGEST = 3
local LATE = 0.5              -- seconds in the black after which a pause that cannot be asked for yet is given up
local IDLE = 30

local LENGTH = { dark = Windows.DARK, come = Windows.COME, go = Windows.GO, light = Windows.LIGHT,
    move = Windows.LIGHT }
local GOES = 10 / 19           -- of "go": then all is black
local QUICK, MOST = 6 / 68, 0.75  -- of "light": then so much of the light is there

-- Of the phases in which the black comes or goes: how black it is when k of the time is over, and the k at which it is
-- that black. The game mixes the black with what is under it by their light, so a share here is one of the light.
local function smooth(k) return k * k * (3 - 2 * k) end
local function smooth_at(a) return a <= 0 and 0 or a >= 1 and 1 or 0.5 - math.sin(math.asin(1 - 2 * a) / 3) end
local WAYS = {
    dark = { smooth, smooth_at },
    come = { function(k) return smooth(1 - k) end, function(a) return 1 - smooth_at(a) end },
    go = { function(k) return 1 - (1 - math.min(1, k / GOES)) ^ 2 end,
        function(a) return GOES * (1 - math.sqrt(1 - a)) end },
    light = {
        function(k)
            if k < QUICK then return 1 - MOST * k / QUICK end
            return (1 - MOST) * ((1 - k) / (1 - QUICK)) ^ 2
        end,
        function(a)
            if a > 1 - MOST then return QUICK * (1 - a) / MOST end
            return 1 - (1 - QUICK) * math.sqrt(a / (1 - MOST))
        end },
}
WAYS.move = WAYS.light
local PAUSED = { come = true, open = true, go = true, move = true }        -- never over a game that goes on
local CURSOR = { come = true, open = true }                                -- the mouse is the screen's
local NO_PAGE = { dark = true, move = true, light = true }

-- The entry file's, set by Windows.init.
local S, guard, log_line, tell, held

local told = {}                  -- the failures told since this file was loaded

-- S.window = { phase, k = as Windows.step gave them, at = when, want = what was wanted then, there = the game's word on
-- the pause (Hold.there), waited = seconds in "wait", late = since when the pause cannot be asked for, speech = whether
-- a line is waited for, hidden = seconds the HUD was hidden again after "move" (false: not yet), left = when "light"
-- began, stepped, drawn = what this frame has done, why = what Windows.lost gives, refused = not wanted again since,
-- held = what held(on) was told, ticks }

local function black()
    local W = S.window
    if W.phase == nil or W.phase == "open" then return 0 end
    if W.phase == "wait" then return 1 end
    return math.max(0, math.min(1, WAYS[W.phase][1](W.k)))
end

-- Another phase, as black as it is now.
local function enter(phase)
    local W, a = S.window, black()
    local way = WAYS[phase]
    W.phase, W.k = phase, way and math.max(0, math.min(1, way[2](a))) or phase == "wait" and 0 or 1
    if phase == "wait" then W.waited, W.late, W.speech = 0, nil, nil end
    if phase == "light" then W.left = nil end
end

local function told_held()
    local W, on = S.window, Hold.on(S.hold)
    if (W.held == true) ~= on then
        W.held = on
        held(on)
    end
end

-- All over: no black and no page is left on the screen, whoever drew it last.
local function over()
    local W = S.window
    W.phase, W.k, W.speech, W.hidden, W.left = nil, 0, nil, nil, nil
end

local function clear()
    Gfx.cover(0)
    Gfx.page(nil)
end

-- What this frame has drawn is the screen's or, as the meter is moved, what goes with that: with no page and no black
-- under it, it would be over the world.
local DRAWN = { wait = true, come = true, open = true, go = true, move = true }

local function failed(text)
    if told[text] then return log_line(text) end
    told[text] = true
    tell(text)
end

-- What was taken goes back first, and what may raise comes last. everyday: `why` is no failure.
local function close(why, everyday)
    local W, wanted, drawn = S.window, S.window.want ~= nil, DRAWN[S.window.phase]
    over()
    if Hold.on(S.hold) then Hold.give_back(S.hold) end
    Mouse.show(false)
    if wanted then W.why, W.refused = why, true end
    pcall(clear)
    if drawn then pcall(Gfx.empty) end
    if why ~= nil then (everyday and log_line or failed)("the screen is closed: " .. why) end
    told_held()
end

function Windows.close(why)
    if S.window.phase ~= nil then close(why) end
end

function Windows.lost()
    local W = S.window
    local why = W.why
    W.why = nil
    return why
end

function Windows.phase()
    local W = S.window
    if W.phase == nil then return nil end
    return W.phase, W.k
end

-- Why the screen cannot be there now, or cannot come; nil: it can. The second: whether that is an everyday reason.
local function trouble()
    local W = S.window
    if S.paused then return "somebody else pauses the game", true end
    if S.world ~= true then return "the player character is gone", true end
    local refused = Gfx.page_refused()
    if refused ~= nil then return "the game refuses it, it does not open until a save is loaded: " .. refused end
    if not (Gfx.native() and Gfx.seen()) then
        local state, err = Gfx.state()
        return "the game does not draw the mod now: " .. tostring(err or "its via.gui screen is " .. state)
    end
    if W.phase == nil then return nil end
    if W.there == false or PAUSED[W.phase] and not S.hold.paused then
        return "the pause is not there by app.PauseManager.isPaused"
    end
    return nil
end

function Windows.wait_for()
    local W = S.window
    if W.phase ~= "wait" then return nil end
    if W.speech then return "speech" end
    if W.there ~= true then return "pause" end
    if W.hidden ~= nil and (W.hidden or 0) < Hold.FADE then return "hud" end
    if W.waited < Windows.WAIT and not Gfx.page_ready() then return "page" end
    return nil
end

-- One frame on, `passed` seconds after the last.
local function go_on(want, passed)
    local W = S.window
    local length = LENGTH[W.phase]
    if length ~= nil then W.k = math.min(1, W.k + passed / length) end
    local done = W.k > 1 - 1e-6
    if done then W.k = 1 end
    if W.hidden ~= nil then W.hidden = W.hidden and W.hidden + passed or 0 end
    local phase = W.phase
    if phase == "dark" then
        if want == nil then enter("light") elseif done then enter("wait") end
    elseif phase == "come" or phase == "open" then
        if want ~= "screen" then enter("go") elseif done then enter("open") end
    elseif phase == "go" then
        if want == "screen" then enter("come") elseif done then enter(want == "move" and "move" or "light") end
    elseif phase == "move" then
        if want == "screen" then
            enter("dark")
            W.hidden = false
        elseif want == nil then
            enter("light")
        end
    elseif phase == "light" then
        if want ~= nil then
            enter("dark")
        elseif done and not Hold.on(S.hold) then
            over()
        end
    end
    if W.phase ~= "wait" then return end
    if phase == "wait" then W.waited = W.waited + passed end
    W.k = math.min(1, W.waited / Windows.WAIT)
    -- a line still there is let end before the pause; once that is there, nothing ends any more. In a fight every
    -- moment in the black costs more than a line on the screen
    W.speech = S.fighting ~= true and not S.hold.paused and W.waited < Windows.WAIT and Hold.speech()
    if phase ~= "wait" then return end       -- it lasts a frame at least, for the page to be asked for
    if want == nil then
        enter("light")
    elseif W.waited > Windows.BLACK - 1e-6 and Windows.wait_for() == nil then
        W.hidden = nil
        enter(want == "move" and "move" or "come")
    end
end

function Windows.step(t, want)
    local W = S.window
    local passed = W.at ~= nil and math.max(0, t - W.at) or 0
    W.at, W.drawn = t, nil
    if want == nil then W.refused = nil elseif W.refused then want = nil end
    W.want = want
    if W.phase ~= nil or want ~= nil then
        W.there = Hold.there(S.hold, S.pause_ours == true)
        local why, everyday = trouble()
        if why ~= nil then
            close(why, everyday)
        else
            if W.phase == nil then enter("dark") else go_on(want, passed) end
            if W.phase ~= nil then Gfx.cover(black()) else clear() end
            if NO_PAGE[W.phase] then Gfx.page(nil) end
            -- asked from here on the page's parts begin to come beside the fade; never while the screen is closed
            if W.phase == "dark" then Gfx.page_ready() end
        end
    elseif S.world == true and not S.paused then
        -- the page's files, read while the game goes on: a screen of the game's made before its file is loaded is of no
        -- use, and one made under the pause was never tried
        Gfx.page_soon()
    end
    W.stepped = true
    return Windows.phase()
end

local result                  -- what the frame drawn in Windows.draw gave

local function run(frame, ...)
    result = frame(...)
end

function Windows.draw(where, frame, ...)
    local W = S.window
    result = nil
    local ok = guard(where, run, frame, ...)
    W.drawn = ok and result ~= false and W.drawn ~= false
end

-- The HUD hidden as the world goes black, the pause once all is black and no spoken line is waited for.
local function take(t)
    local W, h = S.window, S.hold
    if h.paused then return Hold.hud(h, false) end
    local later = W.phase == "dark" or W.speech == true
    -- what pauses nothing itself may have begun since the press: it is not to be stopped in the middle
    if not later and Hold.due(h, t) and (Fade.up() or HiddenScreens.menu_up()) then
        return close("a fade or a menu of the game's is there", true)
    end
    local taken, why, now = Hold.take(h, t, later)
    if taken then return end
    if why == nil and W.phase == "wait" then
        W.late = W.late or t
        if t < W.late or t - W.late >= LATE then why = "the pause cannot be asked for: " .. tostring(now) end
    end
    if why ~= nil then close(why) end
end

local function let_go_gently(t)
    local W, h = S.window, S.hold
    W.left = W.left or t
    if h.paused and not PadKeys.up() then
        if t >= W.left and t - W.left < LONGEST then return end
        failed("the screen: a key or a button did not come up, the game goes on")
    end
    Hold.give_back(h)
end

local function hold(t)
    local W, h = S.window, S.hold
    local stepped, drawn = W.stepped, W.drawn
    W.stepped, W.drawn = nil, nil
    Hold.tend(h, S.pause_ours == true)
    if W.phase == nil then
        if Hold.on(h) then Hold.give_back(h) end
    elseif not stepped then
        close("an error before it was drawn")
    elseif drawn == false or PAUSED[W.phase] and not drawn then
        close("an error in its drawing")
    elseif W.phase == "light" then
        if Hold.on(h) then let_go_gently(t) end
    elseif W.phase == "move" then
        Hold.hud(h, true)
    elseif not PAUSED[W.phase] then
        take(t)
    end
    Mouse.show(CURSOR[W.phase] == true, S.pad ~= nil and S.pad.used)
    told_held()
end

-- The ticks start anew last: a frame that raises here is none.
function Windows.hold(t)
    local ok, err = pcall(hold, t)
    if not ok then
        close("an error as the game was held")
        error(err, 0)
    end
    S.window.ticks = 0
end

function Windows.tick()
    local W, h = S.window, S.hold
    W.ticks = (W.ticks or 0) + 1
    if W.ticks > IDLE then
        if W.phase ~= nil or Hold.on(h) then
            close("no frame came any more")
        else
            Hold.tend(h, false)
            Mouse.show(false)
        end
    end
    Sounds.flush()
end

function Windows.let_go()
    Hold.give_back(S.hold)
    close(nil)
end

function Windows.init(env)
    S, guard, log_line, tell, held = env.S, env.guard, env.log_line, env.tell, env.held
    told = {}
    if type(S.window) ~= "table" then S.window = { k = 0 } end
    if type(S.hold) ~= "table" then S.hold = Hold.new() end
end

return Windows
