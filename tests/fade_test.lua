package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local fade = require("DD2DamageMeter/game/fade")

-- A fresh game whose app.GuiManager answers as the probe read it through a sleep: state.any for isFadeDispAny()
-- (and isFadeDisp()), state.ex for isFadeDispExAny(), state.move for isFadeMove(); all false in play. Before the two
-- read, an overload of each with a parameter that always answers true: a call by the bare name could reach it, one
-- by the full signature never does. state.lookups counts sdk.get_managed_singleton.
local function game()
    R.new()
    local state = { any = false, ex = false, move = false, lookups = 0 }
    R.method("app.GuiManager", "isFadeDispAny(System.Int32)", function() return true end)
    R.method("app.GuiManager", "isFadeDispExAny(System.Int32)", function() return true end)
    R.method("app.GuiManager", "isFadeDisp()", function() return state.any end)
    R.method("app.GuiManager", "isFadeDispAny()", function() return state.any end)
    R.method("app.GuiManager", "isFadeDispExAny()", function() return state.ex end)
    R.method("app.GuiManager", "isFadeMove()", function() return state.move end)
    state.manager = R.object("app.GuiManager")
    R.singleton("app.GuiManager", state.manager)
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        state.lookups = state.lookups + 1
        return lookup(name)
    end
    return state
end

-- The game calls made on `object` so far.
local function calls_on(object)
    local n = 0
    for _, c in ipairs(R.calls) do
        if c.this == object then n = n + 1 end
    end
    return n
end

test("up while the game's screen fade is: isFadeDispAny() or isFadeDispExAny(), never isFadeMove() alone", function()
    local state = game()
    -- the probe's readings, every 3 s through a sleep at an inn: { isFadeDispAny, isFadeDispExAny, isFadeMove }
    for _, case in ipairs({
        { false, false, false, false, "in play" },
        { true, true, false, true, "falling asleep, the screen black (sleep_01, sleep_08)" },
        { false, true, true, true, "on the black, fading (sleep_02)" },
        { false, false, true, false, "isFadeMove alone (sleep_03)" },
        { false, true, true, true, "waking: the HUD drawn again on the black (sleep_09)" },
        { false, false, true, false, "the picture back, isFadeMove still true (sleep_10)" },
        { true, false, false, true, "isFadeDispAny alone" },
        { false, true, false, true, "isFadeDispExAny alone" },
    }) do
        state.any, state.ex, state.move = case[1], case[2], case[3]
        eq(fade.up(), case[4], case[5])
    end
    eq(#R.calls_of("isFadeMove()"), 0, "isFadeMove never asked")
    eq(#R.calls_of("isFadeDisp()"), 0, "nor isFadeDisp")
end)

test("a read is one lookup and at most two calls; isFadeDispExAny true is enough", function()
    local state = game()
    for _ = 1, 10 do fade.up() end
    eq(state.lookups, 10, "one lookup a read")
    eq(#R.calls_of("isFadeDispExAny()"), 10, "isFadeDispExAny each read")
    eq(#R.calls_of("isFadeDispAny()"), 10, "and isFadeDispAny, the first false")
    eq(#R.calls, 20, "nothing else asked")
    state.ex = true
    local before = #R.calls
    eq(fade.up(), true, "up")
    eq(#R.calls - before, 1, "one call: isFadeDispExAny true is enough")
end)

test("a manager the game made anew is read at once; the old one is never asked again", function()
    local state = game()
    state.ex = true
    eq(fade.up(), true, "the first manager answers")
    local old = state.manager
    local fresh = R.object("app.GuiManager")
    R.singleton("app.GuiManager", fresh)
    local before = calls_on(old)
    eq(fade.up(), true, "the new manager answers")
    eq(fade.up(), true, "and again")
    eq(calls_on(old), before, "the old manager not asked")
    eq(calls_on(fresh), 2, "the new one asked each read")
end)

test("nothing to read counts as no fade", function()
    local state = game()
    state.any, state.ex = true, true
    -- no manager: nothing but the lookup, again on the next read
    R.singleton("app.GuiManager", nil)
    eq(fade.up(), false, "no manager")
    eq(fade.up(), false, "still none")
    eq(state.lookups, 2, "looked up each read")
    eq(#R.calls, 0, "nothing called")
    -- the lookup raises
    sdk.get_managed_singleton = function() error("no singletons") end
    eq(fade.up(), false, "the lookup raises")
end)

test("calls that raise or odd answers count as no fade", function()
    local state = game()
    state.any, state.ex = true, true
    eq(fade.up(), true, "read once")
    -- the calls raise (the game destroyed the manager): no fade; the next read takes the new one
    state.manager.poison = true
    eq(fade.up(), false, "calls that raise")
    R.singleton("app.GuiManager", R.object("app.GuiManager"))
    eq(fade.up(), true, "the new manager answers")
    -- an answer that is not true
    for _, odd in ipairs({ 1, "true", {}, false }) do
        state.any, state.ex = odd, odd
        eq(fade.up(), false, "answers " .. tostring(odd))
    end
    state.any, state.ex = nil, nil
    eq(fade.up(), false, "no answer")
    -- one of the two odd, the other true: up
    state.ex, state.any = "true", true
    eq(fade.up(), true, "isFadeDispAny true")
    -- the methods gone after a game update: an unknown method gives nil
    R.undeclare("app.GuiManager")
    R.singleton("app.GuiManager", R.object("app.GuiManager"))
    eq(fade.up(), false, "no methods")
    -- only isFadeDispExAny gone: isFadeDispAny still read
    R.method("app.GuiManager", "isFadeDispAny()", function() return true end)
    R.singleton("app.GuiManager", R.object("app.GuiManager"))
    eq(fade.up(), true, "isFadeDispAny alone answers")
end)

T.finish()
