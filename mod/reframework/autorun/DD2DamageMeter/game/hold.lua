-- The game held still while the mod's screen is open: its HUD hidden, as in its own menus, and then a pause in the
-- mod's name (game/pause.lua). The one part of the mod that sets anything in the game's play, so what it took is noted
-- before it is asked for, and given back until the game says it is gone. When to hold is not decided here
-- (main/windows.lua).
--
-- The HUD goes first: it fades out in the game's own time, so a pause that came with it would leave it on the screen
-- half gone. The pause is asked for FADE s after the first frame that begins with the HUD hidden; the game goes on
-- until then. Whatever ends the hold ends that time as well. With the HUD go somebody's words, which its bits leave on
-- the screen and a pause would hold there. The spoken lines, with his face and his name, have a switch of their own. It
-- is theirs alone, the voice goes on until the pause, and a line that is not over is there again after it. Two more
-- have none, and their screens are not drawn: the balloon over the heads of passers-by, of pawns and of people who
-- fight, and the prompt beside somebody who can be hailed or talked to.
--
--   Hold.new() -> h             what is held: plain values, no object of the game
--   Hold.take(h, t, later) -> true   the game is held: the HUD is hidden, and the pause was asked for (once, however
--                               often this is called) or will be: the next call starts the waiting, the first one
--                               FADE s after that asks. So call it every frame. t: seconds, as the frame began, also
--                               in a pause; one that goes back ends the waiting. later: true while the pause is not
--                               to be asked for yet, however long the HUD has been gone
--                   -> false, nil, now   not now, and why: somebody else holds the game, or an earlier pause of the
--                               mod's is still there. Also after the waiting: then the HUD was given back
--                   -> false, why  this game does not do it: do not ask again. Both are for the log, with the game's
--                               own name of what was missing
--   Hold.due(h, t) -> boolean   whether Hold.take(h, t) would ask for the pause now, if the game lets it
--   Hold.on(h) -> boolean       whether the game is held now, from the hiding of the HUD on
--   Hold.hud(h, on) -> boolean  while the pause is held: the HUD's bits that were set here are taken off (on) or set
--                               again, the pause staying as it is, and the spoken lines hidden. Call it every frame:
--                               one the game did not take is told again. false: there is no pause, nothing was done
--   Hold.give_back(h)           all is given back at once. What the game does not take now is noted
--   Hold.look(h) -> others, ours   who holds the game now (Pause.look), once a frame
--   Hold.there(h, ours) -> true | false | nil   whether the pause held here is there by the game's own word, `ours` of
--                               Hold.look: false when it did not come or was taken away, nil while it was asked for
--                               a moment ago and is not told yet, and without one
--   Hold.tend(h, ours)          every frame, with what Hold.look said of the mod's own pause: gives back again what
--                               was noted, and a pause in the mod's name that nothing here holds (left by an earlier
--                               load of the scripts), every AGAIN frames until it is gone. While the game is held it
--                               hides the spoken lines again when the game shows them: a conversation that ends does;
--                               and the balloon and the prompt, should their screens be other ones
--   h.paused                    whether the pause is held now
--   Hold.FADE                   seconds the HUD has to fade out before the pause
--   Hold.hud_alpha() -> 0..1 | nil   how much of its HUD the game shows by its own number, also under a pause; nil when
--                               it does not say
--   Hold.speech() -> boolean    whether a spoken line is on the screen now: one that is there although the lines are
--                               hidden, or in a game without that switch, would stay for as long as the pause does
--
-- The pause: app.PauseManager.requestPause counts by kind and name, so it is asked for once and given back once. The
-- HUD: app.GuiManager's hide bits are no counts, one bit serves all who ask: each is set only while it is not, and only
-- one set here is taken back, on the manager it was set on. With none to set (somebody else hides the HUD already, or
-- the game has no such bits) there is no fade to wait for. The switch of the spoken lines is one for all in the same
-- way (a conversation sets it too, and takes it off as it ends): left alone while somebody else has it on. The line
-- goes without a fade, in the next frame the game makes. The managers are looked up by name at each use.
--
-- The balloon and the prompt: the game switches the drawing of the screen's GameObject on in every frame, and its own
-- ways to hide a line end it for good. It never touches whether the screen's via.gui.GUI is enabled, and the engine
-- asks that in every frame, in a pause too, before it draws a screen. So they are gone in the next frame, whenever
-- that comes, with nothing to wait for. The screens go on meanwhile: a line that is not over is there again.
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
local TALK_HIDDEN, HIDE_TALK = "get_IsHideTalkHud", "set_IsHideTalkHud(System.Boolean)"
local GUI, DRAWN, DRAW = "via.gui.GUI", "get_Enabled", "set_Enabled(System.Boolean)"
local WORDS = { "TalkBalloon", "TalkInteract" }  -- the balloon and the prompt, as the manager has their screens
local ALPHA = "<HudAlpha>k__BackingField"
local SPEECH = "ui021101"       -- the screen with the spoken lines, seen drawn only while there is one
local MAX_GUIS = 512            -- of the scene looked at for it (the game had about 30 to 80)
local AGAIN = 10                -- frames between two tries to give back, and until the game's word on it is taken

function Hold.new()
    return { paused = false, owed = false, bits = {}, undrawn = {}, wait = AGAIN, before = 0 }
end

-- h.since: while the HUD is hidden for a pause that is still to come, when its fade began; false until the call after
-- the one that hid it: the frame that opens the screen may be a long one, and the HUD is hidden at its end. nil at any
-- other time. h.seen: the game has said that the pause is there. h.bare: the HUD is shown under the pause. h.bits, by
-- bit, and h.talk: the address of the manager on which the HUD's bit or the switch of the spoken lines was set here,
-- true: on one that has none. h.undrawn, by the names of WORDS: the same of the GUI of such a screen.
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

function Hold.there(h, ours)
    if not h.paused then return nil end
    if ours then
        h.seen = true
        return true
    end
    if h.seen or h.wait == 0 then return false end
    return nil
end

local function ask(manager, on) manager:call(REQUEST, on, Pause.KIND, Pause.OWNER, nil) end

-- Whether the game took it, and what it raised.
local function request(manager, on)
    return pcall(ask, manager, on)
end

-- Whether there is nothing more to tell.
local function hide_hud(h)
    if Safe.method(SCREENS, HIDE) == nil then return true end
    local manager, told = Safe.singleton(SCREENS), true
    if manager == nil then return false end
    for _, bit in ipairs(BITS) do
        if Safe.call(manager, HIDDEN, bit) == false then
            h.bits[bit] = Safe.address(manager) or true
            told = Safe.done(manager, HIDE, bit, true) and told
        end
    end
    return told
end

local function hide_talk(h, manager)
    if Safe.method(SCREENS, HIDE_TALK) == nil or Safe.call(manager, TALK_HIDDEN) ~= false then return end
    h.talk = Safe.address(manager) or true
    Safe.done(manager, HIDE_TALK, true)
end

-- What was set on a manager that is no more is gone with it.
local function gone_with(at, here)
    return at ~= true and here ~= nil and at ~= here
end

local function show_talk(h)
    if h.talk == nil then return end
    local manager = Safe.singleton(SCREENS)
    if manager == nil then return end
    if gone_with(h.talk, Safe.address(manager)) or Safe.done(manager, HIDE_TALK, false) then h.talk = nil end
end

-- What draws a screen of WORDS, nil without one; and whether it can be asked now: not while the game is destroying it.
local function gui_of(manager, name)
    local gui = Safe.field(Safe.field(manager, name), "CachedGUI")
    return gui, Safe.game_object(gui) ~= nil
end

local function hide_words(h)
    local manager = Safe.singleton(SCREENS)
    hide_talk(h, manager)
    if Safe.method(GUI, DRAW) == nil then return end
    for _, name in ipairs(WORDS) do
        local gui, there = gui_of(manager, name)
        if there and Safe.call(gui, DRAWN) == true then
            h.undrawn[name] = Safe.address(gui) or true
            Safe.done(gui, DRAW, false)
        end
    end
end

local function show_words(h)
    show_talk(h)
    if next(h.undrawn) == nil then return end
    local manager = Safe.singleton(SCREENS)
    if manager == nil then return end
    for _, name in ipairs(WORDS) do
        local at = h.undrawn[name]
        if at ~= nil then
            local gui, there = gui_of(manager, name)
            if gui == nil or gone_with(at, Safe.address(gui)) or there and Safe.done(gui, DRAW, true) then
                h.undrawn[name] = nil
            end
        end
    end
end

local function show_hud(h)
    if next(h.bits) == nil then return end
    local manager = Safe.singleton(SCREENS)
    if manager == nil then return end
    local here = Safe.address(manager)
    for _, bit in ipairs(BITS) do
        local at = h.bits[bit]
        if at ~= nil and (gone_with(at, here) or Safe.done(manager, HIDE, bit, false)) then
            h.bits[bit] = nil
        end
    end
end

local function show_all(h)
    show_hud(h)
    show_words(h)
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
    show_all(h)
end

-- Whether the pause may be asked for now: its manager, or nil and why it never may, or nil, nil and why not now.
local function free(h)
    if h.owed then return nil, nil, "the game has not taken back the mod's last one" end
    for _, sig in ipairs({ REQUEST, Pause.HELD }) do
        if Safe.method(PAUSES, sig) == nil then return nil, "the game has no " .. PAUSES .. "." .. sig end
    end
    local manager = Safe.singleton(PAUSES)
    if manager == nil then return nil, nil, PAUSES .. " is not there" end
    local paused = Safe.call(manager, "isPausedAny")
    if paused ~= false then
        local says = paused == true and "says the game is paused" or "gives no answer"
        return nil, nil, PAUSES .. ".isPausedAny " .. says
    end
    local there = Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER)
    if there == true then return nil, nil, PAUSES .. ".isPaused says the mod's last one is still there" end
    if there ~= false then
        return nil, "the game does not say whose a pause is: no answer of " .. PAUSES .. ".isPaused"
    end
    return manager
end

function Hold.hud(h, on)
    if not h.paused then return false end
    if on then
        h.bare = true
        show_hud(h)
    elseif h.bare then
        h.bare = not hide_hud(h) or nil
    end
    return true
end

-- The HUD is given back where the pause does not come after it.
local function not_taken(h, why, now)
    h.since = nil
    show_all(h)
    return false, why, now
end

local function fading(h, t)
    if next(h.bits) == nil then return false end
    return h.since == false or t >= h.since and t - h.since < Hold.FADE
end

function Hold.due(h, t)
    return not h.paused and (h.since == nil or not fading(h, t))
end

function Hold.take(h, t, later)
    if h.paused then return true end
    if h.since == false then h.since = t end
    if h.since ~= nil and (later or fading(h, t)) then return true end
    local manager, why, now = free(h)
    if manager == nil then
        if h.since == nil then return false, why, now end
        return not_taken(h, why, now)
    end
    if h.since == nil then
        h.since = false
        hide_hud(h)
        hide_words(h)
        if later or next(h.bits) ~= nil or h.talk ~= nil then return true end
    end
    h.since, h.seen, h.bare = nil, nil, nil
    h.before = Pause.records(manager) or 0
    h.paused, h.wait, h.took, h.at = true, AGAIN, true, Safe.address(manager)
    local taken, err = request(manager, true)
    if not taken then
        -- it may be there all the same: Hold.tend looks
        h.paused, h.owed = false, true
        return not_taken(h, "the game did not take the pause, " .. PAUSES .. ".requestPause: " .. tostring(err))
    end
    return true
end

function Hold.give_back(h)
    -- a pause the game has shown once is there or gone as it says, with no time to settle
    local settled = h.wait == 0 or h.paused and h.seen == true
    h.since = nil
    if h.paused then h.paused, h.owed = false, true end
    if h.owed then let_go(h, settled) else show_all(h) end
end

function Hold.tend(h, ours)
    if Hold.on(h) then hide_words(h) end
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
            for _, name in ipairs(WORDS) do h.undrawn[name] = true end
            h.talk = true
        end
    end
    if h.owed or h.talk ~= nil or next(h.undrawn) ~= nil or next(h.bits) ~= nil then let_go(h, true) end
end

function Hold.hud_alpha()
    local alpha = Safe.field(Safe.singleton(SCREENS), ALPHA)
    if type(alpha) ~= "number" or alpha ~= alpha then return nil end
    return math.max(0, math.min(1, alpha))
end

local function elements(array) return array:get_elements() end

-- Looked for anew at each ask, so that nothing of the game's is kept.
function Hold.speech()
    local scene = Safe.native("via.SceneManager", "get_CurrentScene")
    local kind = Safe.try(sdk.typeof, "via.gui.GUI")
    if scene == nil or kind == nil then return false end
    local guis = Safe.call(scene, "findComponents(System.Type)", kind)
    if guis == nil then return false end
    for _, gui in ipairs(Safe.items(Safe.try(elements, guis), MAX_GUIS)) do
        local go = gui and Safe.game_object(gui) or nil
        if go ~= nil and Safe.call(go, "get_Name") == SPEECH and Safe.call(go, "get_DrawSelf") == true then
            return true
        end
    end
    return false
end

return Hold
