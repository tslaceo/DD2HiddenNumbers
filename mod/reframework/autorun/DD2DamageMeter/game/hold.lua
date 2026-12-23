-- The game held still while one of the mod's windows is open: a pause in the mod's name (game/pause.lua) and with it
-- the game's HUD hidden, as in its own menus. The one part of the mod that sets anything in the game's play, so what it
-- took is noted before it is asked for, and given back until the game says it is gone. When to hold is not decided here
-- (main/windows.lua).
--
--   Hold.new() -> h             what is held: plain values, no object of the game
--   Hold.take(h) -> true        the pause was asked for (once, however often this is called) and the HUD hidden
--                -> false       not now: somebody else holds the game, or an earlier pause of the mod's is still there
--                -> false, why  this game does not do it: do not ask again
--   Hold.give_back(h)           both are given back at once. What the game does not take now is noted
--   Hold.look(h) -> others, ours   who holds the game now (Pause.look), once a frame
--   Hold.tend(h, ours)          every frame, with what Hold.look said of the mod's own pause: gives back again what
--                               was noted, and a pause in the mod's name that nothing here holds (left by an earlier
--                               load of the scripts), every AGAIN frames until it is gone
--   h.paused                    whether the pause is held now
--
-- The pause: app.PauseManager.requestPause counts by kind and name, so it is asked for once and given back once. The
-- HUD: app.GuiManager's hide bits are no counts, one bit serves all who ask: each is set only while it is not, and only
-- one set here is taken back, on the manager it was set on. The managers are looked up by name at each use.
--
-- The game may carry a request out some frames after it is asked. So nothing is made of its word for AGAIN frames after
-- one, nor in the first frames of a load: the load before may have given its pause back in its last moment, and it is
-- not to be given back twice.
local Safe = require("DD2DamageMeter/game/safe")
local Pause = require("DD2DamageMeter/game/pause")

local Hold = {}

local PAUSES, SCREENS = "app.PauseManager", "app.GuiManager"
local REQUEST = "requestPause(System.Boolean, app.PauseManager.PauseType, System.String, System.Action)"
local HIDDEN = "isHideHudBit(app.GuiDefine.HideHudBits)"
local HIDE = "setHideHudBit(app.GuiDefine.HideHudBits, System.Boolean)"
local BITS = { 1, 2 }           -- Common: the key guide; ShotCamera: the map, the bars and the pawns' plates
local AGAIN = 10                -- frames between two tries to give back, and until the game's word on it is taken

function Hold.new()
    return { paused = false, owed = false, bits = {}, wait = AGAIN, before = 0 }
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
-- dropped it itself) is not given back: a count may not go below none.
local function let_go(h, settled)
    h.wait = AGAIN
    if h.owed then
        local manager = Safe.singleton(PAUSES)
        if manager ~= nil then
            local gone = settled and Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER) == false
            if gone or request(manager, false) then h.owed = false end
        end
    end
    show_hud(h)
end

function Hold.take(h)
    if h.paused then return true end
    if h.owed then return false end
    if Safe.method(PAUSES, REQUEST) == nil or Safe.method(PAUSES, Pause.HELD) == nil then
        return false, "the game has no such pause"
    end
    local manager = Safe.singleton(PAUSES)
    if manager == nil or Safe.call(manager, "isPausedAny") ~= false then return false end
    local there = Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER)
    if there == true then return false end
    if there ~= false then return false, "the game does not say whose a pause is" end
    h.before = Pause.records(manager) or 0
    h.paused, h.wait, h.took = true, AGAIN, true
    if not request(manager, true) then
        -- it may be there all the same: Hold.tend looks
        h.paused, h.owed = false, true
        return false, "the game did not take the pause"
    end
    hide_hud(h)
    return true
end

function Hold.give_back(h)
    if not h.paused and not h.owed and next(h.bits) == nil then return end
    if h.paused then h.paused, h.owed = false, true end
    let_go(h, h.wait == 0)
end

function Hold.tend(h, ours)
    if h.wait > 0 then
        h.wait = h.wait - 1
        return
    end
    if h.paused then return end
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
