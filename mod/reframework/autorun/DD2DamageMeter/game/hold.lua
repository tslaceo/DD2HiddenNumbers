-- The game held still while one of the mod's windows is open: its HUD hidden, as in its own menus, and then a pause in
-- the mod's name (game/pause.lua). The one part of the mod that sets anything in the game's play, so what it took is
-- noted before it is asked for, and given back until the game says it is gone. When to hold is not decided here
-- (main/windows.lua).
--
-- The HUD goes first: it fades out in the game's own time, so a pause that came with it would leave it on the screen
-- half gone. The pause is asked for FADE s after the first frame that begins with the HUD hidden; the game goes on
-- until then. Whatever ends the hold ends that time as well.
--
--   Hold.new() -> h             what is held: plain values, no object of the game
--   Hold.take(h, t) -> true     the game is held: the HUD is hidden, and the pause was asked for (once, however often
--                               this is called) or will be: the next call starts the waiting, the first one FADE s
--                               after that asks. So call it every frame. t: seconds, as the frame began, also in a
--                               pause; one that goes back ends the waiting
--                   -> false    not now: somebody else holds the game, or an earlier pause of the mod's is still there.
--                               Also after the waiting: then the HUD was given back
--                   -> false, why  this game does not do it: do not ask again
--   Hold.on(h) -> boolean       whether the game is held now, from the hiding of the HUD on
--   Hold.give_back(h)           all is given back at once. What the game does not take now is noted
--   Hold.look(h) -> others, ours   who holds the game now (Pause.look), once a frame
--   Hold.tend(h, ours)          every frame, with what Hold.look said of the mod's own pause: gives back again what
--                               was noted, and a pause in the mod's name that nothing here holds (left by an earlier
--                               load of the scripts), every AGAIN frames until it is gone
--   h.paused                    whether the pause is held now
--   Hold.FADE                   seconds the HUD has to fade out before the pause
--
-- The pause: app.PauseManager.requestPause counts by kind and name, so it is asked for once and given back once. The
-- HUD: app.GuiManager's hide bits are no counts, one bit serves all who ask: each is set only while it is not, and only
-- one set here is taken back, on the manager it was set on. With none to set (somebody else hides the HUD already, or
-- the game has no such bits) there is no fade to wait for. The managers are looked up by name at each use.
--
-- The game may carry a request out some frames after it is asked. So nothing is made of its word for AGAIN frames after
-- one, nor in the first frames of a load: the load before may have given its pause back in its last moment, and it is
-- not to be given back twice.
local Safe = require("DD2DamageMeter/game/safe")
local Pause = require("DD2DamageMeter/game/pause")

local Hold = { FADE = 0.25 }     -- at 85 frames a second the HUD is still dimly there after 0.14 s, gone after 0.24 s

local PAUSES, SCREENS = "app.PauseManager", "app.GuiManager"
local REQUEST = "requestPause(System.Boolean, app.PauseManager.PauseType, System.String, System.Action)"
local HIDDEN = "isHideHudBit(app.GuiDefine.HideHudBits)"
local HIDE = "setHideHudBit(app.GuiDefine.HideHudBits, System.Boolean)"
local BITS = { 1, 2 }           -- Common: the key guide; ShotCamera: the map, the bars and the pawns' plates
local AGAIN = 10                -- frames between two tries to give back, and until the game's word on it is taken

function Hold.new()
    return { paused = false, owed = false, bits = {}, wait = AGAIN, before = 0 }
end

-- h.since: while the HUD is hidden for a pause that is still to come, when its fade began; false until the call after
-- the one that hid it: the frame that opens a window may be a long one, and the HUD is hidden at its end. nil at any
-- other time.
function Hold.on(h)
    return h.paused or h.since ~= nil
end

-- A load that has asked for nothing yet takes the game at its word. A record from before that is gone counts no more:
-- the next one is somebody's pause.
function Hold.look(h)
    local settling = h.took == true and h.wait > 0
    local others, ours, records = Pause.look({ settling = settling, before = h.before, held = h.paused })
    if records ~= nil and records < h.before then h.before = records end
    return others, ours
end

local function request(manager, on)
    return Safe.done(manager, REQUEST, on, Pause.KIND, Pause.OWNER, nil)
end

local function hide_hud(h)
    local manager = Safe.singleton(SCREENS)
    if manager == nil or Safe.method(SCREENS, HIDE) == nil then return end
    for _, bit in ipairs(BITS) do
        if Safe.call(manager, HIDDEN, bit) == false then
            h.bits[bit] = Safe.address(manager) or true
            Safe.done(manager, HIDE, bit, true)
        end
    end
end

-- The bits set on a manager that is no more are gone with it.
local function show_hud(h)
    if next(h.bits) == nil then return end
    local manager = Safe.singleton(SCREENS)
    if manager == nil then return end
    local here = Safe.address(manager)
    for _, bit in ipairs(BITS) do
        local at = h.bits[bit]
        if at ~= nil and ((at ~= true and here ~= nil and at ~= here) or Safe.done(manager, HIDE, bit, false)) then
            h.bits[bit] = nil
        end
    end
end

-- `settled`: the game's word on whether the pause is there can be taken. One that is not there any more (the game
-- dropped it itself) is not given back: a count may not go below none. Until its word can be taken, one asked of a
-- manager that is no more is gone with it.
local function let_go(h, settled)
    h.wait = AGAIN
    if h.owed then
        local manager = Safe.singleton(PAUSES)
        if manager ~= nil then
            local here, gone = Safe.address(manager), nil
            if settled then
                gone = Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER) == false
            else
                gone = h.at ~= nil and here ~= nil and h.at ~= here
            end
            if gone or request(manager, false) then h.owed = false end
        end
    end
    show_hud(h)
end

-- Whether the pause may be asked for now: its manager, or nil and, when it never may, why.
local function free(h)
    if h.owed then return nil end
    if Safe.method(PAUSES, REQUEST) == nil or Safe.method(PAUSES, Pause.HELD) == nil then
        return nil, "the game has no such pause"
    end
    local manager = Safe.singleton(PAUSES)
    if manager == nil or Safe.call(manager, "isPausedAny") ~= false then return nil end
    local there = Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER)
    if there == true then return nil end
    if there ~= false then return nil, "the game does not say whose a pause is" end
    return manager
end

-- The HUD is given back where the pause does not come after it.
local function not_taken(h, why)
    h.since = nil
    show_hud(h)
    return false, why
end

function Hold.take(h, t)
    if h.paused then return true end
    if h.since == false then h.since = t end
    if h.since ~= nil and t >= h.since and t - h.since < Hold.FADE then return true end
    local manager, why = free(h)
    if manager == nil then
        if h.since == nil then return false, why end
        return not_taken(h, why)
    end
    if h.since == nil then
        h.since = false
        hide_hud(h)
        if next(h.bits) ~= nil then return true end
    end
    h.since = nil
    h.before = Pause.records(manager) or 0
    h.paused, h.wait, h.took, h.at = true, AGAIN, true, Safe.address(manager)
    if not request(manager, true) then
        -- it may be there all the same: Hold.tend looks
        h.paused, h.owed = false, true
        return not_taken(h, "the game did not take the pause")
    end
    return true
end

function Hold.give_back(h)
    h.since = nil
    if h.paused then h.paused, h.owed = false, true end
    -- without a pause to give back the game's word on who pauses it needs no time to settle
    if h.owed then let_go(h, h.wait == 0) else show_hud(h) end
end

function Hold.tend(h, ours)
    if h.wait > 0 then
        h.wait = h.wait - 1
        return
    end
    if Hold.on(h) then return end
    if ours then
        h.owed = true
        -- an earlier load's: it hid the HUD too, and what it knew of that is lost
        if not h.took then
            h.took = true
            for _, bit in ipairs(BITS) do h.bits[bit] = true end
        end
    end
    if h.owed or next(h.bits) ~= nil then let_go(h, true) end
end

return Hold
