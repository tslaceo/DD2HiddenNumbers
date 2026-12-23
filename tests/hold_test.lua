package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- game/hold.lua and what game/pause.lua makes of a pause in the mod's name: asked for once, given back once, until the
-- game says it is gone.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Pauses = require("stubs/pauses")
local Hold = require("DD2DamageMeter/game/hold")
local Pause = require("DD2DamageMeter/game/pause")

local G, h

local function game()
    R.new()
    G = Pauses.install(R)
    h = Hold.new()
end

-- One frame as the entry file runs it: the read, then what is noted.
local function frame(n)
    local others, ours
    for _ = 1, n or 1 do
        others, ours = Pause.look(Hold.settling(h))
        Hold.tend(h, ours)
    end
    return others, ours
end

local function asked() return table.concat(G.asked, " ") end
local function set() return table.concat(G.set, " ") end

test("taken once and given back once, the HUD with it", function()
    game()
    frame()
    for _ = 1, 5 do
        eq(Hold.take(h), true, "taken")
        frame()
    end
    eq(asked(), "+", "asked for once"); eq(set(), "+1 +2", "both bits once")
    eq(G.ours(), 1, "held"); eq(h.paused, true, "and known")
    frame(50)
    Hold.give_back(h)
    eq(G.ours(), 0, "given back at once"); eq(G.hidden(), "", "the HUD too"); eq(h.paused, false, "and known")
    for _ = 1, 50 do
        Hold.give_back(h)
        frame()
    end
    eq(asked(), "+ -", "once"); eq(set(), "+1 +2 -1 -2", "and the bits"); eq(G.below, nil, "never below none")
end)

test("the mod's own pause is no pause of somebody else's; a menu's beside it is", function()
    game()
    local function look() return table.concat({ tostring((Pause.look())), tostring(select(2, Pause.look())) }, " ") end
    eq(look(), "false false", "nobody")
    G.menu(true)
    eq(look(), "true false", "a menu of the same kind"); eq(Pause.paused(), true, "paused")
    G.menu(false)
    Hold.take(h)
    eq(look(), "false true", "the mod alone"); eq(Pause.paused(), false, "not in a menu")
    G.menu(true)
    eq(look(), "true true", "both"); eq(Pause.paused(), true, "in a menu again")
    -- the records cannot be read: the mod's own is known by its name, and nobody else is made up
    G.managers["app.PauseManager"].fields.PauseInfoList = nil
    local answer = G.managers["app.PauseManager"].methods
    answer.isPausedAny = function() return true end
    eq(look(), "false true", "no list")
end)

test("somebody else's pause, or a hide bit somebody else set, is not touched", function()
    game()
    G.menu(true)
    eq(Hold.take(h), false, "not while a menu is open"); eq(select(2, Hold.take(h)), nil, "but later perhaps")
    eq(asked() .. set(), "", "nothing asked for")
    G.menu(false)
    G.bits[2] = true
    eq(Hold.take(h), true, "taken"); eq(set(), "+1", "the bit that was not set")
    Hold.give_back(h)
    eq(G.hidden(), "2", "the other one stays"); eq(set(), "+1 -1", "never touched")
end)

test("a game without the pause is not asked again and again: it says why", function()
    game()
    R.undeclare("app.PauseManager")
    local taken, why = Hold.take(h)
    eq(taken, false, "not taken"); eq(type(why), "string", "why")
    eq(h.paused, false, "nothing held"); eq(set(), "", "the HUD stays")
    -- no manager yet: later perhaps
    game()
    G.gone("app.PauseManager")
    taken, why = Hold.take(h)
    eq(taken, false, "not now"); eq(why, nil, "ask again")
end)

test("a pause that raises as it is asked for is given back if it is there after all", function()
    for how, left in pairs({ [true] = "", after = "+ -" }) do
        game()
        G.raising[Pauses.REQUEST] = how
        local taken, why = Hold.take(h)
        eq(taken, false, "not taken"); eq(type(why), "string", "why"); eq(set(), "", "the HUD stays")
        G.raising = {}
        frame(30)
        eq(G.ours(), 0, "none left"); eq(asked(), left, "given back only when there was one")
        eq(G.below, nil, "never below none")
    end
end)

test("what the game does not take back now is given back later", function()
    -- the call raises
    game()
    Hold.take(h)
    G.raising[Pauses.REQUEST], G.raising[Pauses.HIDE] = true, true
    Hold.give_back(h)
    frame(100)
    eq(G.ours(), 1, "still held"); eq(G.hidden(), "1 2", "still hidden")
    eq(Hold.take(h), false, "not taken anew meanwhile")
    G.raising = {}
    frame(15)
    eq(G.ours(), 0, "given back"); eq(G.hidden(), "", "shown")
    -- it raises only after it has given it back: not twice
    game()
    Hold.take(h)
    G.raising[Pauses.REQUEST] = "after"
    Hold.give_back(h)
    G.raising = {}
    frame(50)
    eq(asked(), "+ -", "once"); eq(G.below, nil, "never below none")
    -- a manager that is not there for a while
    for _, name in ipairs({ "app.PauseManager", "app.GuiManager" }) do
        game()
        Hold.take(h)
        G.gone(name)
        Hold.give_back(h)
        frame(40)
        G.back(name)
        frame(15)
        eq(G.ours(), 0, name .. ": given back"); eq(G.hidden(), "", name .. ": shown")
        eq(asked(), "+ -", name .. ": once")
    end
end)

test("managers the game made anew hold nothing of the mod's: nothing is given back on them", function()
    game()
    Hold.take(h)
    frame(20)
    G.renew()
    G.bits[1] = true                     -- somebody else's, on the new one
    Hold.give_back(h)
    frame(50)
    eq(asked(), "+", "no pause given back that is not there"); eq(G.below, nil, "never below none")
    eq(G.hidden(), "1", "the other's bit stays"); eq(set(), "+1 +2", "not touched")
    eq(Hold.take(h), true, "and it can be taken again")
end)

test("records that lag behind make nobody else's pause, neither way", function()
    for lag = 1, 8 do
        game()
        G.lag = lag
        frame(20)
        Hold.take(h)
        for i = 1, 30 do eq((frame()), false, "taken: frame " .. i .. " at a lag of " .. lag) end
        Hold.give_back(h)
        for i = 1, 30 do eq((frame()), false, "given back: frame " .. i) end
        eq(asked(), "+ -", "once each"); eq(G.below, nil, "never below none")
        -- a menu that opens right after it is seen at once
        Hold.take(h)
        frame(30)
        G.lag = 0
        Hold.give_back(h)
        G.menu(true)
        eq((frame()), true, "the menu")
    end
end)

test("a pause in the mod's name from an earlier load is given back, with the HUD", function()
    game()
    Hold.take(h)
    h = Hold.new()                       -- a new Lua state that knows nothing
    frame()
    eq(G.ours(), 0, "given back in the first frame"); eq(G.hidden(), "", "the HUD shown")
    frame(50)
    eq(asked(), "+ -", "once")
    -- nothing of the kind there: nothing is asked for
    game()
    G.menu(true)
    frame(50)
    eq(asked() .. set(), "", "a menu's pause is left alone")
end)

T.finish()
