package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- game/hold.lua and what game/pause.lua makes of a pause in the mod's name: the HUD hidden first, the pause when it has
-- faded out; asked for once, given back once, until the game says it is gone.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Pauses = require("stubs/pauses")
local Hold = require("DD2DamageMeter/game/hold")
local Pause = require("DD2DamageMeter/game/pause")
local Safe = require("DD2DamageMeter/game/safe")

local DT = 1 / 60
local G, h, clock

local function game(opts)
    R.new()
    G = Pauses.install(R, opts)
    h, clock = Hold.new(), 100
end

-- One frame as the entry file runs it: the read, then what is noted.
local function frame(n)
    local others, ours
    for _ = 1, n or 1 do
        clock = clock + DT
        G.pass(DT)
        others, ours = Hold.look(h)
        Hold.tend(h, ours)
    end
    return others, ours
end

-- Asked for in every frame, as the windows do, until the pause is there or it is refused.
local function take()
    for _ = 1, 100 do
        local taken, why = Hold.take(h, clock)
        if h.paused or not taken then return taken, why end
        frame()
    end
    error("the pause never came")
end

local function asked() return table.concat(G.asked, " ") end
local function set() return table.concat(G.set, " ") end

test("taken once and given back once, the HUD with it", function()
    game()
    frame()
    for _ = 1, 30 do
        eq(Hold.take(h, clock), true, "taken")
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

-- The HUD goes, then the pause ----------------------------------------------------------------------

test("the HUD is hidden at once and the pause comes when it has faded out, by the clock and not by the frames",
    function()
        for _, fps in ipairs({ 20, 60, 85, 240 }) do
            game()
            eq(Hold.take(h, clock), true, "held"); eq(Hold.on(h), true, "from now on")
            eq(G.hidden(), "1 2", "the HUD hidden"); eq(asked(), "", "no pause yet"); eq(h.paused, false, "and known")
            local from = clock
            while not h.paused do
                eq(asked(), "", "none while it fades")
                clock = clock + 1 / fps
                G.pass(1 / fps)
                eq(Hold.take(h, clock), true, "held")
            end
            local after = clock - from - 1 / fps         -- counted from the frame after the one that hid it
            eq(after > Hold.FADE - 1e-9 and after < Hold.FADE + 1 / fps + 1e-9, true,
                fps .. " frames a second: " .. after)
            eq(asked(), "+", "the pause"); eq(set(), "+1 +2", "the HUD once"); eq(G.hud(), 0, "not to be seen")
            Hold.give_back(h)
            eq(Hold.on(h), false, "over"); eq(G.ours() .. G.hidden(), "0", "all is back")
        end
    end)

-- The HUD is hidden at the end of a frame, whose time is told as it began: what that frame took is no time of the fade.
test("a long frame that hides the HUD takes nothing from the time it has to fade", function()
    for _, fps in ipairs({ 20, 60, 240 }) do
        for _, longer in ipairs({ 0, 0.1, 1 }) do
            game()
            Hold.take(h, clock)
            clock = clock + 1 / fps + longer
            local faded, n = 0, 0
            while n < 100 and Hold.take(h, clock) and not h.paused do
                clock, faded, n = clock + 1 / fps, faded + 1 / fps, n + 1
                G.pass(1 / fps)
            end
            local name = string.format("%d frames a second, the first %.1f s longer: %.3f", fps, longer, faded)
            eq(h.paused, true, name .. ": paused"); eq(G.hud(), 0, name .. ": the HUD is gone")
            eq(faded > Hold.FADE - 1e-9 and faded < Hold.FADE + 1 / fps + 1e-9, true, name .. ": its whole time")
        end
    end
end)

test("nothing to wait for: a HUD that somebody else hides, or that cannot be hidden", function()
    for what, on in pairs({
        ["hidden already"] = function() G.bits[1], G.bits[2], G.level = true, true, { 0, 0 } end,
        ["no manager of the HUD"] = function() G.gone("app.GuiManager") end,
        ["no word on what is hidden"] = function() G.raising[Pauses.IS_HIDDEN] = true end,
    }) do
        game({ talk = false })
        on()
        eq(Hold.take(h, clock), true, what); eq(h.paused, true, what .. ": paused at once")
        eq(asked(), "+", what .. ": asked for"); eq(set(), "", what .. ": the HUD not touched")
        Hold.give_back(h)
        G.raising = {}
        frame(30)
        eq(set(), "", what .. ": nor afterwards"); eq(G.ours(), 0, what .. ": given back")
    end
end)

test("given back before the pause came: the HUD at once, no pause ever", function()
    game()
    Hold.take(h, clock)
    frame(5)
    Hold.give_back(h)
    eq(G.hidden(), "", "back"); eq(Hold.on(h), false, "not held")
    -- a menu right after it is seen, and the next hold has its whole fade
    G.menu(true)
    eq((frame()), true, "the menu is seen at once")
    G.menu(false)
    frame(60)
    eq(asked(), "", "no pause came of it")
    eq(Hold.take(h, clock), true, "held again"); eq(h.paused, false, "the HUD first, as ever")
    eq(take(), true, "then the pause"); eq(G.hud(), 0, "with the HUD gone")
    -- the game does not show the HUD when it is asked to: later
    game()
    Hold.take(h, clock)
    G.raising[Pauses.HIDE] = true
    Hold.give_back(h)
    frame(20)
    eq(G.hidden(), "1 2", "still hidden")
    G.raising = {}
    frame(15)
    eq(G.hidden(), "", "shown"); eq(asked(), "", "and nothing else asked for")
end)

test("somebody else pauses by the time the pause would come: none is asked for, and the HUD is back", function()
    for what, c in pairs({
        ["a menu"] = { on = function() G.menu(true) end, off = function() G.menu(false) end },
        ["no manager"] = { on = function() G.gone("app.PauseManager") end,
            off = function() G.back("app.PauseManager") end },
        ["no word on whose a pause is"] = { on = function() G.raising[Pauses.OURS] = true end, why = true,
            off = function() G.raising = {} end },
        ["the game refuses it"] = { on = function() G.raising[Pauses.REQUEST] = true end, why = true,
            off = function() G.raising = {} end },
    }) do
        game()
        frame(20)
        Hold.take(h, clock)
        frame(5)
        eq(Hold.take(h, clock), true, what .. ": held")
        c.on()
        local taken, why = take()
        eq(taken, false, what .. ": not taken"); eq(why ~= nil, c.why == true, what .. ": for good or not")
        eq(G.hidden(), "", what .. ": the HUD is back"); eq(Hold.on(h), false, what .. ": not held")
        frame(30)
        c.off()
        frame(30)
        eq(G.ours() .. G.hidden(), "0", what .. ": nothing is left"); eq(G.below, nil, what .. ": never below none")
        eq(take(), true, what .. ": and later it can be taken")
    end
end)

test("a clock that jumps does not make the waiting endless", function()
    for jump, most in pairs({ [-1000] = 1, [1000] = 1, [-0.05] = 20 }) do
        for calls = 0, 5 do                  -- after the one that hid the HUD, until the clock jumps
            game()
            Hold.take(h, clock)
            for _ = 1, calls do
                frame()
                Hold.take(h, clock)
            end
            clock = clock + jump
            local n = 0
            while not h.paused and n < 100 do
                frame()
                n = n + 1
                eq(Hold.take(h, clock), true, "held")
            end
            -- the time counts from the first of these calls: a jump before it is none
            eq(n <= (calls == 0 and 17 or most), true,
                "a jump of " .. jump .. " s after " .. calls .. " calls: the pause came after " .. n .. " frames")
        end
    end
    -- one that goes back in every frame
    game()
    local n = 0
    repeat
        Hold.take(h, clock)
        clock, n = clock - DT, n + 1
    until h.paused or n > 100
    eq(n <= 3, true, "always back: " .. n .. " calls")
end)

test("a pause in the mod's name that nothing here holds, seen while the HUD fades: the HUD is back, then that goes",
    function()
        game()
        frame(20)
        Hold.take(h, clock)
        frame(3)
        G.counts.HiddenNumbers = 1
        eq(take(), false, "not beside it"); eq(G.hidden(), "", "the HUD is back")
        frame(30)
        eq(G.ours() .. G.hidden(), "0", "all is given back"); eq(G.below, nil, "never below none")
    end)

-- The pause ------------------------------------------------------------------------------------------

test("the mod's own pause is no pause of somebody else's; a menu's beside it is", function()
    game()
    local function look() return table.concat({ tostring((Pause.look())), tostring(select(2, Pause.look())) }, " ") end
    eq(look(), "false false", "nobody")
    G.menu(true)
    eq(look(), "true false", "a menu of the same kind"); eq(Pause.paused(), true, "paused")
    G.menu(false)
    take()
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
    eq(Hold.take(h, clock), false, "not while a menu is open")
    eq(select(2, Hold.take(h, clock)), nil, "but later perhaps")
    eq(asked() .. set(), "", "nothing asked for")
    G.menu(false)
    G.bits[2] = true
    eq(Hold.take(h, clock), true, "taken"); eq(set(), "+1", "the bit that was not set")
    eq(h.paused, false, "which fades out first"); eq(take(), true, "paused"); eq(set(), "+1", "and no other")
    Hold.give_back(h)
    eq(G.hidden(), "2", "the other one stays"); eq(set(), "+1 -1", "never touched")
end)

test("whether the next ask is the one for the pause is known before it is made", function()
    for _, nothing in ipairs({ false, true }) do
        game()
        if nothing then G.bits[1], G.bits[2], G.talk = true, true, true end
        local before = asked()
        for i = 1, 100 do
            local due, later = Hold.due(h, clock), i < 10
            Hold.take(h, clock, later)
            if not later then eq(h.paused, due, i .. ": asked for when it was said to be") end
            if h.paused then break end
            frame(1)
        end
        eq(before, "", "not before"); eq(asked(), "+", "asked for"); eq(Hold.due(h, clock), false, "and never twice")
        Hold.give_back(h)
        frame(30)
    end
end)

test("a game without the pause is not asked again and again: it says why", function()
    game()
    R.undeclare("app.PauseManager")
    local taken, why = Hold.take(h, clock)
    eq(taken, false, "not taken"); eq(type(why), "string", "why")
    eq(Hold.on(h), false, "nothing held"); eq(set(), "", "the HUD stays")
    -- no manager yet: later perhaps
    game()
    G.gone("app.PauseManager")
    local now
    taken, why, now = Hold.take(h, clock)
    eq(taken, false, "not now"); eq(why, nil, "ask again"); eq(set(), "", "the HUD stays")
    eq(now, "app.PauseManager is not there", "and why not now")
    -- one of the two methods is missing, as after a patch: it is named
    game()
    local methods = sdk.find_type_definition("app.PauseManager").methods
    for i = #methods, 1, -1 do
        if methods[i].name == "requestPause" then table.remove(methods, i) end
    end
    why = select(2, Hold.take(h, clock))
    eq(tostring(why):find("the game has no app.PauseManager.requestPause(", 1, true), 1, tostring(why))
end)

test("a pause that raises as it is asked for is given back if it is there after all", function()
    for how, left in pairs({ [true] = "", after = "+ -" }) do
        game()
        G.raising[Pauses.REQUEST] = how
        local taken, why = take()
        eq(taken, false, "not taken"); eq(type(why), "string", "why")
        eq(set(), "+1 +2 -1 -2", "the HUD is back at once")
        G.raising = {}
        frame(30)
        eq(G.ours(), 0, "none left"); eq(asked(), left, "given back only when there was one")
        eq(G.below, nil, "never below none"); eq(set(), "+1 +2 -1 -2", "once")
    end
end)

test("while the last pause is not given back no other is asked for: the game never counts two", function()
    for lag = 2, 8 do
        game()
        G.lag, G.late = lag, true
        eq(take(), true, "taken")
        G.raising[Pauses.REQUEST] = true
        Hold.give_back(h)                    -- the game shows nothing of the pause yet, and does not take it back
        G.raising = {}
        for _ = 1, 60 do
            local taken, why, now = Hold.take(h, clock)
            eq(G.ours() <= 1, true, "lag " .. lag .. ": never two")
            if h.owed then
                eq(taken, false, "not taken meanwhile"); eq(why, nil, "but later")
                eq(now, "the game has not taken back the mod's last one", "why not now")
            end
            frame()
        end
        eq(h.paused, true, "lag " .. lag .. ": then it is"); eq(G.ours(), 1, "once")
        Hold.give_back(h)
        frame(60)
        eq(G.ours(), 0, "none left"); eq(G.below, nil, "none given back too often")
    end
end)

test("what the game does not take back now is given back later", function()
    -- the call raises
    game()
    take()
    G.raising[Pauses.REQUEST], G.raising[Pauses.HIDE] = true, true
    Hold.give_back(h)
    frame(100)
    eq(G.ours(), 1, "still held"); eq(G.hidden(), "1 2", "still hidden")
    eq(Hold.take(h, clock), false, "not taken anew meanwhile")
    G.raising = {}
    frame(15)
    eq(G.ours(), 0, "given back"); eq(G.hidden(), "", "shown")
    -- it raises only after it has given it back: not twice
    game()
    take()
    G.raising[Pauses.REQUEST] = "after"
    Hold.give_back(h)
    G.raising = {}
    frame(50)
    eq(asked(), "+ -", "once"); eq(G.below, nil, "never below none")
    -- a manager that is not there for a while
    for _, name in ipairs({ "app.PauseManager", "app.GuiManager" }) do
        game()
        take()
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
    take()
    frame(20)
    G.renew()
    G.bits[1] = true                     -- somebody else's, on the new one
    Hold.give_back(h)
    frame(50)
    eq(asked(), "+", "no pause given back that is not there"); eq(G.below, nil, "never below none")
    eq(G.hidden(), "1", "the other's bit stays"); eq(set(), "+1 +2", "not touched")
    eq(take(), true, "and it can be taken again")
    -- made anew a moment after the pause was asked for, before the game's word on it is taken
    game()
    take()
    frame(3)
    G.renew()
    Hold.give_back(h)
    frame(50)
    eq(asked(), "+", "nor then"); eq(G.below, nil, "never below none"); eq(G.hidden(), "", "the HUD is there")
end)

test("a game that carries a request out later: nobody else's pause, neither way, nothing given back twice", function()
    for _, late in ipairs({ false, true }) do
        for lag = 1, 8 do
            game()
            G.lag, G.late = lag, late
            frame(20)
            take()
            for i = 1, 30 do eq((frame()), false, "taken: frame " .. i .. " at a lag of " .. lag) end
            Hold.give_back(h)
            for i = 1, 30 do eq((frame()), false, "given back: frame " .. i) end
            eq(asked(), "+ -", "once each"); eq(G.below, nil, "never below none")
            -- taken again before it is through: when it is
            take()
            frame(30)
            Hold.give_back(h)
            for _ = 1, 30 do
                eq(select(2, Hold.take(h, clock)), nil, "never a reason not to ask again")
                frame()
            end
            eq(G.ours(), 1, "held again"); eq(asked(), "+ - + - +", "each once")
            -- a menu that opens right after it is seen at once
            G.lag = 0
            Hold.give_back(h)
            G.menu(true)
            eq((frame()), true, "the menu")
            -- the scripts reset right after it was given back: the next load waits for the game's word
            G.menu(false)
            frame(30)
            take()
            frame(30)
            G.lag = lag
            Hold.give_back(h)
            local n = #G.asked
            h = Hold.new()
            frame(40)
            eq(#G.asked, n, "nothing asked for by the next load"); eq(G.below, nil, "never below none")
        end
    end
end)

-- What the manager's records hold while the game goes on is not known, so neither may matter.
test("a record that holds a pause while the game counts none is nobody's; one more is somebody's", function()
    for stray = 0, 3 do
        game()
        G.stray = stray
        eq((frame(5)), false, "nobody"); eq(take(), true, "taken beside " .. stray)
        for i = 1, 60 do eq((frame()), false, "frame " .. i .. ": nobody else's") end
        G.menu(true)
        eq((frame()), true, "a menu is")
        G.menu(false)
        eq((frame()), false, "closed")
        -- one of them goes: the next one that comes is no old one
        if stray > 0 then
            G.stray = stray - 1
            eq((frame()), false, "one gone")
            G.menu(true)
            eq((frame()), true, "a menu in its place")
            G.menu(false)
            frame()
        end
        Hold.give_back(h)
        for i = 1, 30 do eq((frame()), false, "given back: frame " .. i) end
        eq(asked(), "+ -", "once each")
    end
end)

test("the game does not say whether the mod's pause is there: held on, a menu seen, given back once", function()
    game()
    take()
    frame(20)
    G.raising[Pauses.OURS] = true
    local others, ours = frame(30)
    eq(others, false, "nobody else"); eq(ours, true, "taken to be there")
    G.menu(true)
    eq((frame()), true, "a menu")
    G.menu(false)
    Hold.give_back(h)
    frame(50)
    eq(G.ours(), 0, "given back"); eq(asked(), "+ -", "once"); eq(G.below, nil, "never below none")
    -- one that does not say so before it is asked for a pause is not asked
    local taken, why = Hold.take(h, clock)
    eq(taken, false, "not taken"); eq(type(why), "string", "why"); eq(asked(), "+ -", "not asked for")
end)

test("a pause in the mod's name from an earlier load is given back, with the HUD", function()
    game()
    take()
    h = Hold.new()                       -- a new Lua state that knows nothing
    eq(Hold.take(h, clock), false, "not taken over: it is another's to this one")
    eq(select(2, Hold.take(h, clock)), nil, "but later perhaps")
    frame(12)
    eq(G.ours(), 0, "given back in the first frames"); eq(G.hidden(), "", "the HUD shown")
    eq(G.talk, false, "the lines too")
    frame(50)
    eq(asked(), "+ -", "once")
    -- nothing of the kind there: nothing is asked for
    game()
    G.menu(true)
    frame(50)
    eq(asked() .. set(), "", "a menu's pause is left alone")
end)

-- The HUD under a kept pause, and what a pause has to wait for ----------------------------------------

test("the HUD is shown and hidden again under the pause, which stays as it is", function()
    game()
    eq(Hold.hud(h, true), false, "nothing is held: nothing done")
    Hold.take(h, clock)
    eq(Hold.hud(h, true), false, "the pause is still to come: nothing done"); eq(G.hidden(), "1 2", "hidden")
    take()
    eq(Hold.hud(h, false), true, "hidden already"); eq(set(), "+1 +2", "nothing asked for")
    for _ = 1, 20 do
        eq(Hold.hud(h, true), true, "shown")
        frame()
        eq(G.hidden(), "", "no bit"); eq(G.ours(), 1, "paused"); eq(h.paused, true, "and known")
    end
    for _ = 1, 20 do
        Hold.hud(h, false)
        frame()
        eq(G.hidden(), "1 2", "hidden again"); eq(G.ours(), 1, "paused")
    end
    eq(set(), "+1 +2 -1 -2 +1 +2", "each once")
    Hold.give_back(h)
    eq(G.ours() .. G.hidden(), "0", "all is back"); eq(asked(), "+ -", "one pause")
    -- given back while it is shown: nothing is left to do, and the next hold hides it as ever
    take()
    Hold.hud(h, true)
    Hold.give_back(h)
    frame(30)
    eq(G.ours() .. G.hidden(), "0", "all is back")
    take()
    eq(G.hidden(), "1 2", "hidden"); eq(h.paused, true, "held")
end)

test("a HUD the game did not show or hide is told again; one somebody else hides is left alone", function()
    game()
    take()
    G.raising[Pauses.HIDE] = true
    Hold.hud(h, true)
    eq(G.hidden(), "1 2", "not taken")
    G.raising = {}
    Hold.hud(h, true)
    eq(G.hidden(), "", "then")
    G.raising[Pauses.HIDE] = true
    Hold.hud(h, false)
    eq(G.hidden(), "", "not taken")
    G.raising = {}
    for _ = 1, 3 do Hold.hud(h, false) end
    eq(G.hidden(), "1 2", "then"); eq(set():sub(-5), "+1 +2", "once")
    game()
    G.bits[1], G.bits[2] = true, true
    take()
    Hold.hud(h, true)
    eq(G.hidden(), "1 2", "not the mod's to show")
    Hold.hud(h, false)
    Hold.give_back(h)
    eq(G.hidden(), "1 2", "nor to give back"); eq(#G.set, 0, "nothing asked for")
end)

test("a pause put off is not asked for, however long the HUD has been gone, and comes at once after it", function()
    for _, bare in ipairs({ false, true }) do
        game()
        if bare then G.bits[1], G.bits[2] = true, true end
        for _ = 1, 120 do
            eq(Hold.take(h, clock, true), true, "held"); eq(Hold.on(h), true, "and known")
            frame()
        end
        eq(asked(), "", "no pause"); eq(G.hidden(), "1 2", "the HUD is gone")
        Hold.take(h, clock)
        eq(asked(), "+", "at once"); eq(h.paused, true, "held")
        Hold.give_back(h)
        eq(asked(), "+ -", "given back")
    end
    -- given up before it came
    game()
    Hold.take(h, clock, true)
    Hold.give_back(h)
    frame(30)
    eq(G.hidden() .. asked(), "", "the HUD is back, and there was no pause")
end)

test("whether the pause is there, by the game's word: not known at first, then yes, then no", function()
    game()
    eq(Hold.there(h, false), nil, "none is held")
    G.lag, G.late = 4, true
    take()
    local list = {}
    for _ = 1, 20 do
        local _, ours = frame()
        list[#list + 1] = tostring(Hold.there(h, ours))
    end
    eq(table.concat(list, " "):gsub("true", "T"):gsub("nil", "?"), ("? "):rep(4) .. ("T "):rep(15) .. "T", "in order")
    G.counts = {}
    G.lag = 0
    local _, ours = frame()
    eq(Hold.there(h, ours), false, "taken away")
    -- one that never comes
    game()
    R.method("app.PauseManager", Pauses.REQUEST, function() end)
    take()
    list = {}
    for _ = 1, 12 do
        _, ours = frame()
        list[#list + 1] = tostring(Hold.there(h, ours))
    end
    eq(list[1] .. " " .. list[9] .. " " .. list[10], "nil nil false", "after the time it has to come")
end)

test("a pause taken away a moment after it came is not given back", function()
    for after = 1, 20 do
        game()
        take()
        local _, ours = frame()
        eq(Hold.there(h, ours), true, "there")
        frame(after - 1)
        G.counts = {}
        frame()
        Hold.give_back(h)
        frame(30)
        eq(G.below, nil, after .. ": never below none"); eq(G.hidden(), "", "the HUD is back"); eq(asked(), "+", "once")
    end
end)

-- The spoken lines ----------------------------------------------------------------------------------

local function told() return table.concat(G.told, " ") end

test("a spoken line goes with the HUD and is back with it, each asked for once", function()
    game()
    G.line = true
    frame()
    eq(G.drawn, true, "somebody speaks")
    Hold.take(h, clock)
    eq(G.talk, true, "hidden at once"); eq(told(), "+", "asked for")
    take()
    eq(G.drawn, false, "gone before the pause")
    frame(50)
    eq(told(), "+", "once")
    Hold.give_back(h)
    eq(G.talk, false, "given back at once")
    frame(20)
    eq(G.drawn, true, "and it goes on"); eq(told(), "+ -", "once")
end)

test("the lines stay hidden while the HUD is shown under the pause", function()
    game()
    take()
    for _ = 1, 20 do
        Hold.hud(h, true)
        frame()
        eq(G.hidden(), "", "the HUD is shown"); eq(G.talk, true, "the lines are not")
    end
    Hold.hud(h, false)
    Hold.give_back(h)
    eq(G.talk, false, "given back"); eq(told(), "+ -", "each once")
end)

test("lines that somebody else hides are his to show", function()
    game()
    G.talk = true
    take()
    frame(30)
    Hold.give_back(h)
    frame(30)
    eq(G.talk, true, "still hidden"); eq(told(), "", "nothing asked for")
end)

test("the game shows the lines again meanwhile (a conversation ends): hidden again, and shown in the end", function()
    for _, paused in ipairs({ false, true }) do
        game()
        Hold.take(h, clock)
        if paused then take() end
        G.talk = false
        frame()
        eq(G.talk, true, "hidden again")
        Hold.give_back(h)
        eq(G.talk, false, "shown"); eq(told(), "+ + -", "as often as it had to be")
    end
    -- somebody else's switch, taken off by him meanwhile: from then on it is the mod's
    game()
    G.talk = true
    take()
    G.talk = false
    frame()
    eq(G.talk, true, "hidden by the mod")
    Hold.give_back(h)
    eq(G.talk, false, "and shown by it")
end)

test("lines the game did not show again are told again later; ones of a manager that is no more are not", function()
    game()
    take()
    G.raising[Pauses.HIDE_TALK] = true
    Hold.give_back(h)
    eq(G.talk, true, "not taken"); eq(G.ours() .. G.hidden(), "0", "the rest is back all the same")
    G.raising = {}
    frame(12)
    eq(G.talk, false, "then")
    game()
    take()
    G.renew()
    G.talk = true
    Hold.give_back(h)
    frame(12)
    eq(G.talk, true, "a new manager's switch is not the mod's")
    game()
    take()
    G.gone("app.GuiManager")
    Hold.give_back(h)
    eq(G.talk, true, "no manager: not now")
    G.back("app.GuiManager")
    frame(12)
    eq(G.talk, false, "back again: then")
end)

test("a pause that does not come gives the lines back too", function()
    for _, how in ipairs({ "refused", "somebody else's came first" }) do
        game()
        Hold.take(h, clock)
        if how == "refused" then G.raising[Pauses.REQUEST] = true else G.menu(true) end
        clock = clock + DT
        Hold.take(h, clock)
        clock = clock + 1
        eq(Hold.take(h, clock), false, how); eq(G.talk, false, how .. ": shown again")
    end
end)

test("with nothing else to hide the pause comes a frame after the lines went, not in the same", function()
    game()
    G.bits[1], G.bits[2], G.line = true, true, true
    frame()
    Hold.take(h, clock)
    eq(asked(), "", "not yet")
    frame()
    Hold.take(h, clock)
    eq(asked(), "+", "now"); eq(G.drawn, false, "with the line gone")
end)

test("a game without that switch, or one that raises: all else as ever", function()
    for _, how in ipairs({ "none", "raising", "says nothing" }) do
        game(how == "none" and { talk = false } or nil)
        if how == "raising" then G.raising[Pauses.IS_TALK_HIDDEN], G.raising[Pauses.HIDE_TALK] = true, true end
        if how == "says nothing" then R.method("app.GuiManager", Pauses.IS_TALK_HIDDEN, function() end) end
        take()
        eq(G.ours() .. " " .. G.hidden(), "1 1 2", how .. ": held")
        Hold.give_back(h)
        frame(30)
        eq(G.ours() .. G.hidden(), "0", how .. ": given back"); eq(told(), "", how .. ": nothing asked for")
    end
end)

-- The balloon of the passers-by and the prompt to talk to somebody ------------------------------------------

-- `it`: "balloon" or "prompt", which are alike in all of this.
local function told(it) return table.concat(G[it .. "_told"], " ") end
local function remake(it) G["other_" .. it]() end

for _, it in ipairs({ "balloon", "prompt" }) do
    test("the " .. it .. " goes with the HUD and is back with it, each asked for once", function()
        game()
        frame()
        eq(G[it].on, true, "somebody chatters")
        Hold.take(h, clock)
        eq(G[it].on, false, "not drawn at once"); eq(asked(), "", "before the pause")
        take()
        frame(50)
        for _, on in ipairs({ true, false }) do
            Hold.hud(h, on)
            frame()
            eq(G[it].on, false, on and "nor with the HUD shown under the pause" or "nor with it hidden again")
        end
        eq(told(it), "+", "once")
        Hold.give_back(h)
        eq(G[it].on, true, "given back at once")
        frame(20)
        eq(told(it), "+ -", "once")
    end)

    test("a " .. it .. " that somebody else does not have drawn is his to show", function()
        game()
        G[it].on = false
        take()
        frame(30)
        Hold.give_back(h)
        frame(30)
        eq(G[it].on, false, "still not drawn"); eq(told(it), "", "nothing asked for")
    end)

    test("a " .. it .. " drawn again meanwhile, or made anew, is hidden again; the one there is shown in the end",
        function()
        for _, paused in ipairs({ false, true }) do
            for _, how in ipairs({ "drawn again", "made anew" }) do
                game()
                Hold.take(h, clock)
                if paused then take() end
                if how == "made anew" then remake(it) else G[it].on = true end
                frame()
                eq(G[it].on, false, how .. ": hidden again")
                Hold.give_back(h)
                eq(G[it].on, true, how .. ": shown")
                frame(20)
                eq(told(it), "+ + -", how .. ": as often as it had to be")
            end
        end
    end)

    test("a " .. it .. " the game did not show again is told again later; one that is no more is not", function()
        game()
        take()
        G.raising[Pauses.DRAW] = true
        Hold.give_back(h)
        eq(G[it].on, false, "not taken"); eq(G.ours() .. G.hidden(), "0", "the rest is back all the same")
        G.raising = {}
        frame(12)
        eq(G[it].on, true, "then")
        game()
        take()
        remake(it)
        G[it].on = false
        Hold.give_back(h)
        frame(12)
        eq(G[it].on, false, "another screen's is not the mod's")
        game()
        take()
        G[it] = nil
        Hold.give_back(h)
        eq(next(h.undrawn), nil, "nothing is owed without that screen")
        remake(it)
        G[it].on = false
        frame(12)
        eq(G[it].on, false, "gone with its screen"); eq(told(it), "+", "nothing more is asked for")
        -- one the game is about to destroy is not asked for anything, neither way
        for _, when in ipairs({ "before", "after" }) do
            game()
            Safe.reset()
            local alive = when == "after"
            R.method("via.Component", "get_Valid", function() return alive end)
            take()
            local asked_for = told(it)
            eq(asked_for, alive and "+" or "", when)
            alive = false
            Hold.give_back(h)
            frame(12)
            eq(told(it), asked_for, when)
            alive = true
            frame(12)
            eq(told(it), when == "after" and "+ -" or "", when .. ": and it was not destroyed after all")
        end
        Safe.reset()
        game()
        take()
        local shown = G[it]
        G.gone("app.GuiManager")
        Hold.give_back(h)
        eq(shown.on, false, "no manager: not now")
        G.back("app.GuiManager")
        frame(12)
        eq(shown.on, true, "back again: then")
    end)

    test("a pause that does not come gives the " .. it .. " back, and so does one from an earlier load", function()
        for _, how in ipairs({ "refused", "somebody else's came first" }) do
            game()
            Hold.take(h, clock)
            if how == "refused" then G.raising[Pauses.REQUEST] = true else G.menu(true) end
            clock = clock + DT
            Hold.take(h, clock)
            clock = clock + 1
            eq(Hold.take(h, clock), false, how); eq(G[it].on, true, how .. ": drawn again")
        end
        game()
        take()
        h = Hold.new()
        frame(12)
        eq(G[it].on, true, "an earlier load's")
        frame(50)
        eq(told(it), "+ -", "once")
    end)

    test("the " .. it .. " alone is nothing to wait for: it goes under the pause too", function()
        game({ talk = false })
        G.bits[1], G.bits[2] = true, true
        eq(Hold.take(h, clock), true)
        eq(asked(), "+", "at once"); eq(G[it].on, false)
        Hold.give_back(h)
        eq(G[it].on, true)
    end)

    test("a game without the " .. it .. "'s screen or its switch, or one that raises: all else as ever", function()
        for _, how in ipairs({ "none", "no switch", "not there now", "raising", "says nothing" }) do
            game((how == "none" or how == "no switch") and { words = false } or nil)
            Safe.reset()
            if how == "no switch" then remake(it) end
            if how == "not there now" then G[it] = nil end
            if how == "raising" then G.raising[Pauses.IS_DRAWN], G.raising[Pauses.DRAW] = true, true end
            if how == "says nothing" then G[it].gui.methods[Pauses.IS_DRAWN] = function() end end
            take()
            eq(G.ours() .. " " .. G.hidden() .. " " .. tostring(G.talk), "1 1 2 true", how .. ": held")
            Hold.give_back(h)
            frame(30)
            eq(G.ours() .. G.hidden() .. tostring(G.talk), "0false", how .. ": given back")
            eq(told(it), "", how .. ": nothing asked for")
        end
    end)
end

test("the balloon and the prompt do not hang on each other", function()
    for _, there in ipairs({ "balloon", "prompt" }) do
        local other = there == "balloon" and "prompt" or "balloon"
        game()
        G[other] = nil
        take()
        eq(G[there].on, false, there .. ": hidden without the " .. other)
        Hold.give_back(h)
        eq(G[there].on, true, there .. ": shown")
        game()
        take()
        G[other].gui.methods[Pauses.DRAW] = function() error("not now") end
        Hold.give_back(h)
        eq(G[there].on, true, there .. ": back though the " .. other .. " is not")
        eq(next(h.undrawn) ~= nil, true, "and that one is told again")
    end
end)

test("how much of the HUD the game shows, by its own number", function()
    game()
    local manager = sdk.get_managed_singleton("app.GuiManager")
    for value, want in pairs({ [0] = 0, [1] = 1, [0.7] = 0.7, [3] = 1, [-1] = 0 }) do
        manager.fields["<HudAlpha>k__BackingField"] = value
        eq(Hold.hud_alpha(), want, "at " .. value)
    end
    for _, value in ipairs({ "much", 0 / 0, false }) do
        manager.fields["<HudAlpha>k__BackingField"] = value
        eq(Hold.hud_alpha(), nil, "no number")
    end
    G.gone("app.GuiManager")
    eq(Hold.hud_alpha(), nil, "no manager")
end)

test("a spoken line is on the screen while its screen of the game's is drawn", function()
    local function screen(name, drawn, valid)
        local go = R.object("via.GameObject", {}, { get_Name = function() return name end,
            get_DrawSelf = function() return drawn end })
        return R.object("via.gui.GUI", {}, { get_GameObject = function() return go end,
            get_Valid = function() return valid ~= false end })
    end
    local list
    local function scene(guis)
        game()
        list = guis
        R.type("via.gui.GUI", "via.Component")
        R.native("via.SceneManager", R.object("via.SceneManager"))
        local it = R.object("via.Scene")
        R.method("via.SceneManager", "get_CurrentScene", function() return it end, { static = true })
        R.method("via.Scene", "findComponents(System.Type)", function() return R.array(list, "via.Component[]") end)
    end
    scene({ screen("ui020301", true), screen("ui021101", false) })
    eq(Hold.speech(), false, "nobody speaks")
    list = { screen("ui020301", true), screen("ui021101", true) }
    eq(Hold.speech(), true, "somebody does")
    list = { screen("ui021101", false), screen("ui021101", true) }
    eq(Hold.speech(), true, "two of the name, one drawn")
    list = {}
    eq(Hold.speech(), false, "no screens")
    R.method("via.Scene", "findComponents(System.Type)", function() error("boom") end)
    eq(Hold.speech(), false, "it raises")
    game()
    eq(Hold.speech(), false, "no scene")
end)

T.finish()
