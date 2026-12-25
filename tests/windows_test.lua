package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- main/windows.lua: how the mod's one screen comes and goes through the black, and that the game's pause and its
-- hidden HUD never outlive it, whatever ends it and in whichever phase.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Pauses = require("stubs/pauses")
local MouseStub = require("stubs/mouse")
local Keepers = require("stubs/keepers")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Fade = require("DD2DamageMeter/game/fade")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local Hold = require("DD2DamageMeter/game/hold")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Mouse = require("DD2DamageMeter/game/mouse")
local Sounds = require("DD2DamageMeter/game/sounds")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Windows = require("DD2DamageMeter/main/windows")

local NAME = "HiddenNumbers"
local F, ENTER, BACK, DEL, KEY_R, ESC, F7, F8 = 0x46, 0x0D, 0x08, 0x2E, 0x52, 0x1B, 0x76, 0x77
local CIRCLE = 262144
local HELD, FREE = "1 pause, bits 1 2, HUD 0, no lines", "0 pauses, bits none"
local WITH_PAGE = { come = true, open = true, go = true }
local PHASES = { "dark", "wait", "come", "open", "move", "go", "light" }
local RISES, FALLS = { dark = true, go = true }, { come = true, light = true, move = true }
local FASTEST = 13                -- the black changes by no more in a second: less than a quarter of it in a frame

local speech, tend, up = Hold.speech, Hold.tend, PadKeys.up
local FIND = "findComponents(System.Type)"

local G, P, V, S, dt       -- the game, its mouse, what is seen and said, the entry file's state, a frame's length

-- A game with the player in it, and the parts of the entry file the screen needs. o.title: without him; o.fps;
-- o.talk = false: a game that cannot hide the spoken lines; o.pointer = false: one that is not asked for its pointer;
-- o.queued: the hook on that is never made.
local function world(o)
    o = o or {}
    R.new()
    DD2DM_HOOKS = nil
    G, P = Pauses.install(R, { talk = o.talk }), MouseStub.install(R, { pointer = o.pointer })
    imgui.get_display_size = function() return { x = 1920, y = 1080 } end
    V = { t = 100, cover = 0, errors = {}, log = {}, told = {}, held = {}, lost = {}, ready = true, seen = true,
        native = true, old_way = o.pointer == false or o.queued }
    S = { world = not o.title, paused = false }
    dt = 1 / (o.fps or 60)
    Hold.speech = function() return G.drawn end
    Hold.tend, PadKeys.up = tend, up
    Gfx.cover = function(a) V.cover = a end
    Gfx.page = function(spec) V.page = spec end
    Gfx.page_ready = function() return V.ready end
    Gfx.empty = function() V.emptied = (V.emptied or 0) + 1 end
    Gfx.native, Gfx.seen = function() return V.native end, function() return V.seen end
    Gfx.state = function() return V.native and "ready" or "waiting", V.why end
    Sounds.reset()
    Mouse.show(false)
    P.set = {}
    if o.queued then MouseStub.queued() end
    Mouse.install()
    local function guard(where, fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then V.errors[#V.errors + 1] = where .. ": " .. tostring(err) end
        return ok
    end
    V.guard = guard
    PadKeys.init({ S = S, settings = { values = { journal_key = F7, settings_key = F8, pad_open = "l1_r3" } } })
    Windows.init({ S = S, guard = guard, log_line = function(text) V.log[#V.log + 1] = text end,
        tell = function(text) V.told[#V.told + 1] = text end,
        held = function(on) V.held[#V.held + 1] = on and "+" or "-" end })
end

-- V.silenced: somebody else hides the spoken lines. The passers-by's balloon and the prompt to talk are told where they
-- do not go with the rest.
local function held()
    local balloon, prompt = G.balloon.on, G.prompt.on
    if G.ours() == 0 and G.hidden() == "" and G.talk == (V.silenced == true) and balloon and prompt then return FREE end
    return string.format("%d pause, bits %s, HUD %.2g, %s%s%s", G.ours(), G.hidden(), G.hud(),
        G.talk and "no lines" or "lines", balloon and ", a balloon" or G.ours() == 0 and ", no balloon" or "",
        balloon ~= prompt and (prompt and ", a prompt" or ", no prompt") or "")
end
local function asked() return table.concat(G.asked, " ") end

-- Whether the mod has the game show a cursor now: its own pointer, or the ordinary one where it is not asked for that.
local function pointer()
    if not V.old_way then eq(#P.set, 0, "the ordinary cursor is never asked for") end
    return (P.ask()) or P.cursor
end

-- One frame as the entry file runs it. V.want is what it wants; V.skip: something raised before the screen's step;
-- V.owing: the game may have kept what it was given back.
-- Every frame of every test: no page over a game that goes on, no black jumps but when all is closed at once, and
-- nothing is held once the screen is gone.
local function frame(n)
    for _ = 1, n or 1 do
        V.t = V.t + dt
        G.pass(dt)
        P.pass()
        S.paused, S.pause_ours = Hold.look(S.hold)
        local before, was = V.cover, V.phase
        local why = Windows.lost()
        if why ~= nil then
            V.lost[#V.lost + 1] = why
            if not V.stubborn then V.want = nil end
        end
        V.phase, V.k = nil, nil
        if not V.skip then
            V.guard("step", function() V.phase, V.k = Windows.step(V.t, V.want) end)
        end
        local phase = V.phase
        if phase ~= nil then
            eq(V.k >= 0 and V.k <= 1, true, phase .. ": k " .. tostring(V.k))
            if phase == "open" then eq(V.cover, 0, "open: no black") end
            if phase == "wait" then eq(V.cover, 1, "wait: all black") end
            eq(V.cover >= 0 and V.cover <= 1, true, phase .. ": the black is a share: " .. V.cover)
            if phase == was and RISES[phase] then eq(V.cover >= before - 1e-9, true, phase .. ": it only grows") end
            if phase == was and FALLS[phase] then eq(V.cover <= before + 1e-9, true, phase .. ": it only goes") end
            if not V.jumps then
                near(V.cover, before, dt * FASTEST + 1e-6, tostring(was) .. " to " .. phase .. ": no jump")
            end
            if not WITH_PAGE[phase] and phase ~= "wait" then eq(V.page, nil, phase .. ": no page over the world") end
            if WITH_PAGE[phase] or phase == "move" then
                if WITH_PAGE[phase] then V.page = { phase } end
                if S.world then
                    eq(G.ours(), 1, phase .. ": over a game that stands")
                    if WITH_PAGE[phase] then eq(G.hidden(), "1 2", phase .. ": without its HUD") end
                    if not V.talks then eq(G.drawn, false, phase .. ": no spoken line on it") end
                end
                if not V.undrawn then
                    Windows.draw("screen", V.draw or function() end, phase)
                end
            end
        end
        V.guard("windows", Windows.hold, V.t)
        if Windows.phase() == nil then
            if not V.owing then eq(held(), FREE, "closed: nothing is held") end
            eq(pointer(), V.cursor == true, "closed: the cursor as it was")
            eq(V.cover, 0, "closed: no black"); eq(V.page, nil, "closed: no page")
        end
        P.after()
        if not V.no_ticks then V.guard("tick", Windows.tick) end
    end
end

-- On until the phase is there (or closed), at most 5 s; how long that took.
local function until_phase(phase)
    local from = V.t
    while V.phase ~= phase do
        if V.t - from > 5 then error("never " .. tostring(phase) .. ", but " .. tostring(V.phase), 2) end
        frame()
    end
    return V.t - from
end

local function seconds(s) frame(math.ceil(s / dt - 1e-6)) end

-- The screen brought into a phase, some frames into it.
local function into(phase, o)
    world(o)
    frame(20)
    V.want = "screen"
    if phase == "wait" then V.ready = false end
    if phase == "dark" or phase == "wait" or phase == "come" then
        until_phase(phase)
    else
        until_phase("open")
        if phase == "move" then V.want = "move" elseif phase ~= "open" then V.want = nil end
        until_phase(phase)
    end
    frame(phase == "open" and 10 or 2)
    eq(V.phase, phase, "as asked for")
    eq(#V.lost, 0, "nothing lost")
end

-- The whole way ------------------------------------------------------------------------------------

test("the whole way there and back, each part as long as it should be at any frame rate", function()
    for _, fps in ipairs({ 30, 60, 144 }) do
        world({ fps = fps })
        frame(5)
        local function lasts(phase, s, what)
            local took = until_phase(phase)
            eq(took > s - 1e-6 and took < s + dt + 1e-6, true, fps .. ", " .. what .. ": " .. took .. " for " .. s)
        end
        V.want = "screen"
        frame()
        eq(V.phase, "dark", "at once"); eq(V.k, 0, "from the world as it is"); eq(G.hidden(), "1 2", "the HUD goes")
        local from = V.t
        lasts("wait", Windows.DARK, "the world to black")
        eq(asked(), "", "the game goes on until all is black")
        lasts("come", Windows.BLACK, "all black")
        eq(V.t - from > Hold.FADE, true, fps .. ": the HUD is gone by then")
        eq(held(), HELD, "held as it comes"); eq(V.k, 0, "from the black")
        lasts("open", Windows.COME, "the screen from the black")
        eq(V.k, 1, "whole"); eq(V.cover, 0, "no black over it"); eq(pointer(), true, "with the cursor")
        seconds(3)
        eq(V.phase, "open", "it stays"); eq(asked(), "+", "one pause")
        eq(table.concat(G.set, " "), "+1 +2", "one hiding")
        V.want = nil
        frame()
        eq(V.phase, "go", "at once"); eq(pointer(), false, "the cursor goes")
        lasts("light", Windows.GO, "the screen to black")
        eq(held(), FREE, "given back as the world comes")
        lasts(nil, Windows.LIGHT, "the world from the black")
        eq(asked(), "+ -", "one pause"); eq(table.concat(V.held, " "), "+ -", "told once each")
        eq(#V.lost, 0, "nothing lost"); eq(#V.errors, 0, "no error"); eq(#V.log, 0, "nothing to tell")
    end
end)

-- How much of what is under the black was seen in a recording of the game's own System screen, ms after each part
-- began. A frame of the recording is 17 ms, in which up to a fifth of all may change.
local GAMES = {
    dark = { { 34, 0.9 }, { 51, 0.8 }, { 76, 0.49 }, { 97, 0.24 }, { 130, 0.14 }, { 155, 0 }, { 330, 0 } },
    come = { { 17, 0.08 }, { 33, 0.16 }, { 42, 0.31 }, { 62, 0.6 }, { 71, 0.65 }, { 92, 0.87 }, { 100, 0.93 },
        { 117, 0.99 } },
    go = { { 9, 0.96 }, { 30, 0.71 }, { 47, 0.51 }, { 63, 0.37 }, { 80, 0.26 }, { 105, 0.15 }, { 122, 0.1 },
        { 143, 0.05 }, { 159, 0 }, { 310, 0 } },
    light = { { 20, 0.15 }, { 41, 0.29 }, { 58, 0.44 }, { 70, 0.53 }, { 99, 0.75 }, { 179, 0.79 }, { 333, 0.86 },
        { 454, 0.89 }, { 574, 0.92 }, { 724, 0.95 }, { 824, 0.98 }, { 929, 0.99 }, { 1130, 1 } },
}

test("the black comes and goes as over the game's own menu", function()
    world({ fps = 1000 })
    frame(5)
    for _, part in ipairs({ { "dark", "screen" }, { "come", "screen" }, { "go", nil }, { "light", nil } }) do
        local phase = part[1]
        V.want = part[2]
        until_phase(phase)
        local from, i = V.t, 1
        while GAMES[phase][i] ~= nil do
            local ms, seen = table.unpack(GAMES[phase][i])
            if (V.t - from) * 1000 >= ms - 1e-6 then
                near(1 - V.cover, seen, 0.1, phase .. ", after " .. ms .. " ms")
                i = i + 1
            else
                frame()
            end
        end
        if phase == "come" then until_phase("open") end
    end
    until_phase(nil)
end)

test("the pause is kept as long as all is black on the way out", function()
    into("open")
    V.want = nil
    local black = 0
    while V.phase ~= "light" do
        frame()
        if V.cover == 1 and V.phase == "go" then
            black = black + dt
            eq(held(), HELD, "nothing goes on unseen")
        end
    end
    near(black, 0.15, 2 * dt, "as long as the game's"); eq(held(), FREE, "given back as the world comes")
end)

test("wanted again while all is black on the way out it comes at once", function()
    into("open")
    V.want = nil
    while V.cover < 1 do frame() end
    eq(V.phase, "go")
    V.want = "screen"
    frame()
    eq(V.phase, "come"); eq(asked(), "+", "the same pause")
    until_phase("open")
end)

test("from the journal to the settings nothing goes black: the same is wanted", function()
    into("open")
    for _ = 1, 60 do
        V.want = "screen"
        frame()
        eq(V.phase, "open", "open"); eq(V.cover, 0, "no black")
    end
    eq(asked(), "+", "the same pause")
end)

test("the page's parts are asked for from the first dark frame on, and never while the screen is closed", function()
    world()
    local asked_in = {}
    Gfx.page_ready = function()
        asked_in[V.phase or "?"] = true
        asked_in.n = (asked_in.n or 0) + 1
        return true
    end
    frame(20)
    eq(asked_in.n, nil, "closed: not")
    V.want = "screen"
    frame()
    eq(V.phase, "dark", "going dark"); eq(asked_in.n, 1, "asked at once")
    frame(); eq(asked_in.n, 2, "and in each frame of it")
    until_phase("open")
    local n = asked_in.n
    V.want = nil
    until_phase("light")
    until_phase(nil)
    frame(20)
    eq(asked_in.n, n, "not as it goes, and not after it")
end)

test("closed it asks nothing of the game", function()
    world()
    frame(30)
    local n = #R.calls
    for _ = 1, 100 do
        V.t = V.t + dt
        eq(Windows.step(V.t, nil), nil, "closed")
        Windows.hold(V.t)
        Windows.tick()
    end
    eq(#R.calls, n, "no call")
end)

test("a long frame as the page is built takes nothing from its coming, and a frame goes on by one phase", function()
    world()
    frame(5)
    V.want = "screen"
    until_phase("wait")
    until_phase("come")
    eq(V.k, 0, "from the black")
    V.jumps, dt = true, 2
    frame()
    eq(V.phase, "open", "one phase"); eq(V.cover, 0, "whole")
    V.want = nil
    for _, phase in ipairs({ "go", "light" }) do
        frame()
        eq(V.phase, phase, "one after the other")
    end
    frame()
    eq(V.phase, nil, "over")
end)

test("a clock that stands still or goes back holds nothing up for ever", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        V.t = V.t - 50
        V.ready = true
        frame(5)
        V.want = nil
        until_phase(nil)
        eq(held(), FREE, phase .. ": all is back"); eq(#V.errors, 0, "no error")
    end
end)

-- A change of mind ----------------------------------------------------------------------------------

test("pressed again on the way it turns round where it is, in each phase", function()
    for _, fps in ipairs({ 30, 60, 144 }) do
        for phase, back in pairs({ dark = "light", wait = "light", come = "go", open = "go", go = "come",
            light = "dark", move = "light" }) do
            into(phase, { fps = fps })
            local want = (phase == "go" or phase == "light") and "screen" or nil
            local cover = V.cover
            V.want = want
            frame()
            eq(V.phase, back, phase .. " turns round")
            near(V.cover, cover, dt * FASTEST + 1e-6, phase .. ": as black as it was")
            until_phase(want and "open" or nil)
            eq(held(), want and HELD or FREE, phase .. ": and all is as it should be"); eq(#V.lost, 0, "nothing lost")
        end
    end
end)

-- In a frame so short that nothing has the time to change, so that only the turn itself could.
test("turned round at any moment of each phase the black goes on from exactly what it was", function()
    local turns = 0
    for _, turn in ipairs({ { "dark", nil, "light" }, { "come", nil, "go" }, { "go", "screen", "come" },
            { "light", "screen", "dark" }, { "move", nil, "light" }, { "move", "screen", "dark" } }) do
        local phase, want, back = turn[1], turn[2], turn[3]
        for after = 0, 60, (phase == "light" or phase == "move") and 4 or 1 do
            into(phase)
            for _ = 1, after do
                if V.phase == phase then frame() end
            end
            if V.phase ~= phase then break end
            local cover = V.cover
            V.want, dt = want, 1e-6
            frame()
            local what = phase .. " to " .. back .. " at " .. cover
            eq(V.phase, back, what); near(V.cover, cover, 1e-4, what)
            dt, turns = 1 / 60, turns + 1
        end
    end
    eq(turns > 50, true, "at many of them: " .. turns)
end)

test("turned round before the pause was asked for: none is", function()
    for _, phase in ipairs({ "dark", "wait" }) do
        world({ talk = false })
        V.want, G.line = "screen", true
        until_phase(phase)
        V.want = nil
        frame()
        eq(held(), FREE, phase .. ": the HUD is back at once")
        until_phase(nil)
        seconds(1)
        eq(asked(), "", phase .. ": no pause")
    end
end)

test("the way back turned round keeps the pause it has", function()
    into("go")
    V.want = "screen"
    until_phase("open")
    eq(asked(), "+", "the same pause")
end)

test("pressed in every single frame it ends as it was left", function()
    world()
    for i = 1, 400 do
        V.want = i % 2 == 0 and "screen" or nil
        frame()
    end
    V.want = nil
    until_phase(nil)
    eq(held(), FREE, "closed")
    for i = 1, 401 do
        V.want = i % 7 < 4 and "screen" or nil
        frame()
    end
    V.want = "screen"
    until_phase("open")
    eq(held(), HELD, "open"); eq(G.below, nil, "none given back too often"); eq(#V.lost, 0, "nothing lost")
end)

-- The meter moved -----------------------------------------------------------------------------------

test("to move the meter the HUD is shown and the page is gone, without a frame unpaused, and back", function()
    into("open")
    local seen = {}
    local function to(phase)
        local from = V.t
        repeat
            frame()
            eq(G.ours(), 1, "the game stands: " .. tostring(V.phase))
            if seen[#seen] ~= V.phase then seen[#seen + 1] = V.phase end
        until V.phase == phase or V.t - from > 5
    end
    V.want = "move"
    to("move")
    eq(G.hidden(), "", "the HUD's bits are off"); eq(V.cover, 1, "from the black"); eq(pointer(), false, "no cursor")
    seconds(2)
    eq(V.phase, "move", "it stays"); eq(V.cover, 0, "the world is seen"); eq(V.page, nil, "no page")
    eq(held(), "1 pause, bits , HUD 0, no lines", "paused, and nobody's words over the world")
    V.want = "screen"
    to("open")
    eq(table.concat(seen, " "), "go move dark wait come open", "the way"); eq(held(), HELD, "as before")
    eq(asked(), "+", "one pause all along"); eq(table.concat(G.set, " "), "+1 +2 -1 -2 +1 +2", "the bits once each")
    eq(table.concat(G.told, " "), "+", "the lines hidden once")
end)

test("back from moving the meter the HUD has its time to go before the page comes", function()
    for _, fps in ipairs({ 30, 60, 144 }) do
        into("move", { fps = fps })
        seconds(1)
        V.want = "screen"
        until_phase("dark")
        local from = V.t
        until_phase("come")
        local took = V.t - from
        eq(took >= Hold.FADE - 1e-6 and took < Windows.DARK + Windows.BLACK + 2 * dt + 1e-6, true, fps .. ": " .. took)
    end
end)

test("closed from moving the meter: the pause goes back as the world is there", function()
    into("move")
    V.want = nil
    frame()
    eq(held(), FREE, "at once")
    until_phase(nil)
    eq(asked(), "+ -", "once"); eq(table.concat(G.set, " "), "+1 +2 -1 -2", "the bits once")
end)

test("moving the meter wanted at once, from the world", function()
    world()
    V.want = "move"
    until_phase("move")
    eq(G.ours(), 1, "paused"); eq(G.hidden(), "", "with the HUD")
    V.want = nil
    until_phase(nil)
    eq(held(), FREE, "over")
end)

-- The press that closes it --------------------------------------------------------------------------

test("the pause stays until the key that closed the screen is up", function()
    local function key(vk) return { function() R.state.keys_down[vk] = true end,
        function() R.state.keys_down[vk] = nil end } end
    local ways = { F = key(F), Enter = key(ENTER), Backspace = key(BACK), Del = key(DEL), R = key(KEY_R),
        Esc = key(ESC), F7 = key(F7), F8 = key(F8),
        ["the right button"] = { function() P.buttons = 2 end, function() P.buttons = 0 end },
        ["the pad"] = { function() G.buttons = CIRCLE end, function() G.buttons = 0 end } }
    for name, way in pairs(ways) do
        for _, from in ipairs({ "open", "move" }) do
            into(from)
            way[1]()
            V.want = nil
            seconds(2)
            eq(V.phase, "light", name .. ": not over yet"); eq(V.cover, 0, name .. ": the world is seen")
            eq(G.ours(), 1, name .. ", from " .. from .. ": the game stands")
            way[2]()
            frame()
            eq(held(), FREE, name .. ": up, the game goes on")
            frame()
            eq(V.phase, nil, name .. ": over"); eq(asked(), "+ -", name .. ": once")
        end
    end
    into("open")
    R.state.keys_down[0x41], P.buttons = true, 1
    V.want = nil
    until_phase("light")
    eq(held(), FREE, "another key and the left button hold nothing")
end)

test("a key that does not come up holds the game no longer than three seconds", function()
    for _, fps in ipairs({ 30, 144 }) do
        into("open", { fps = fps })
        R.state.keys_down[F] = true
        V.want = nil
        until_phase("light")
        local from = V.t
        until_phase(nil)
        near(V.t - from, 3, 2.5 * dt, fps .. ": three seconds"); eq(held(), FREE, "given back"); eq(#V.told, 1, "told")
    end
end)

test("a clock that goes back meanwhile makes it no longer: the game goes on at once", function()
    into("open")
    R.state.keys_down[F] = true
    V.want = nil
    until_phase("light")
    seconds(1)
    eq(G.ours(), 1, "the key is waited for")
    V.t = V.t - 50
    frame()
    eq(held(), FREE, "given back"); eq(#V.told, 1, "told")
end)

test("the same for a pause that cannot be asked for: closed at once", function()
    world()
    frame(12)
    V.want = "screen"
    until_phase("wait")
    G.gone("app.PauseManager")
    until_phase("wait")
    seconds(0.2)
    eq(V.phase, "wait", "it may come yet")
    V.t = V.t - 50
    frame(2)
    eq(Windows.phase(), nil, "closed"); eq(#V.lost, 1, "told"); eq(held(), FREE, "nothing is held")
end)

test("opened again while the key is still down: the same pause goes on", function()
    into("open")
    R.state.keys_down[F] = true
    V.want = nil
    until_phase("light")
    seconds(1)
    V.want = "screen"
    until_phase("open")
    eq(held(), HELD, "held"); eq(asked(), "+", "the same one")
    seconds(4)
    eq(V.phase, "open", "and it stays, the key down or not")
end)

-- Whatever ends it ----------------------------------------------------------------------------------

-- Each: what happens, then what makes it good again. `reset`: the scripts are gone after it.
local ENDS = {
    { "a menu of the game", function() G.menu(true) end, function() G.menu(false) end },
    { "the player gone: a load, a death", function() S.world = false end, function() S.world = true end },
    { "the pause taken away", function() G.counts[NAME] = nil end, function() end, paused = true },
    { "the game's managers made anew", function() G.renew() end, function() end, paused = true },
    { "the mod's screen in the game gone", function() V.seen = false end, function() V.seen = true end },
    { "the game's look lost", function() V.native = false end, function() V.native = true end },
    { "an error before it was drawn", function() V.skip = true end, function() V.skip = nil end },
    { "an error in its drawing", function() V.draw = function() error("boom") end end, function() V.draw = nil end,
        drawn = true, errors = 1 },
    { "a drawing that says it failed", function() V.draw = function() return false end end,
        function() V.draw = nil end, drawn = true },
    { "nothing drawn", function() V.undrawn = true end, function() V.undrawn = nil end, drawn = true },
    { "an error of the entry file's", function() Windows.close("an error") end, function() end },
    { "an error in the holding", function() Hold.tend = function() error("boom") end end,
        function() Hold.tend = tend end, errors = 1 },
}
local DRAWN = { come = true, open = true, go = true, move = true }
local PAUSED = { come = true, open = true, go = true, move = true }

test("whatever ends it, in each phase: all is given back in that very frame, and it does not come by itself", function()
    for _, phase in ipairs(PHASES) do
        for _, c in ipairs(ENDS) do
            if (not c.drawn or DRAWN[phase]) and (not c.paused or PAUSED[phase]) then
                local name = phase .. ", " .. c[1]
                into(phase)
                local wanted = V.want ~= nil
                R.state.keys_down[F] = true           -- a key down is waited for only when the player closed it
                if phase == "light" then R.state.keys_down[F] = nil end
                V.stubborn = true                     -- it is wanted on and on
                c[2]()
                frame()
                eq(held(), FREE, name .. ": given back"); eq(Windows.phase(), nil, name .. ": closed")
                eq(pointer(), false, name .. ": the cursor"); eq(V.cover, 0, name .. ": no black")
                eq(V.page, nil, name .. ": no page"); eq(#V.errors, c.errors or 0, name .. ": errors")
                c[3]()
                local n = #G.asked
                seconds(3)
                eq(#V.lost, wanted and 1 or 0, name .. ": told once"); eq(V.phase, nil, name .. ": not by itself")
                eq(#G.asked, n, name .. ": nothing asked for"); eq(G.below, nil, name .. ": none too many")
                -- not wanted for a frame, and wanted again
                R.state.keys_down[F] = nil
                V.want = nil
                frame()
                V.want = "screen"
                V.ready = true
                until_phase("open")
                eq(held(), HELD, name .. ": and it comes again")
            end
        end
    end
end)

test("closed at once, what the frame has drawn of the screen goes with it; what is drawn in the world stays", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        V.emptied = nil
        Hold.tend = function() error("boom") end
        frame()
        eq(Windows.phase(), nil, phase .. ": closed")
        eq(V.emptied, phase ~= "dark" and phase ~= "light" and 1 or nil, phase)
    end
    into("open")
    V.emptied, V.want = nil, nil
    until_phase(nil)
    eq(V.emptied, nil, "nothing is dropped on the way there and back")
end)

test("a script reset, in each phase: all is given back though no frame comes after it", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        Windows.let_go()
        eq(held(), FREE, phase .. ": given back"); eq(pointer(), false, phase .. ": the cursor")
        eq(V.cover, 0, phase .. ": no black"); eq(V.page, nil, phase .. ": no page"); eq(#V.log, 0, "no word on it")
    end
    -- the black cannot be taken away: the game is given back before it is tried
    into("open")
    Gfx.cover = function() error("boom") end
    Windows.let_go()
    eq(held(), FREE, "given back first"); eq(pointer(), false, "the cursor")
end)

test("no frame comes any more, in each phase: the game's own update gives all back", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        local wanted = V.want ~= nil
        for _ = 1, 25 do Windows.tick() end
        eq(Windows.phase(), phase, phase .. ": a short hitch")
        for _ = 1, 10 do Windows.tick() end
        eq(held(), FREE, phase .. ": given back"); eq(Windows.phase(), nil, phase .. ": closed")
        eq(pointer(), false, phase .. ": the cursor"); eq(V.cover, 0, phase .. ": no black")
        for _ = 1, 100 do Windows.tick() end
        eq(G.below, nil, phase .. ": once")
        frame(5)
        eq(#V.lost, wanted and 1 or 0, phase .. ": told when the frames are back"); eq(V.phase, nil, "closed")
    end
    -- what the game did not take back is tried again there, the ordinary cursor too
    into("open", { pointer = false })
    G.raising[Pauses.REQUEST], P.raising = true, true
    for _ = 1, 60 do Windows.tick() end
    eq(G.ours(), 1, "not taken back"); eq(P.cursor, true, "nor the cursor")
    G.raising, P.raising = {}, false
    for _ = 1, 30 do Windows.tick() end
    eq(G.ours(), 0, "then"); eq(P.cursor, false, "and that")
end)

test("whatever happens while all is black on the way out: no black is left", function()
    for what, happens in pairs({
        ["a script reset"] = function() Windows.let_go() end,
        ["a load"] = function() S.world = false frame() end,
        ["the pause gone"] = function() G.renew() frame() end,
        ["an error"] = function() V.draw = function() error("boom") end frame() end,
        ["no frame any more"] = function() for _ = 1, 40 do Windows.tick() end end,
        ["the clock set back"] = function() V.t = V.t - 1000 seconds(3) end,
        ["a frame of ten seconds"] = function() V.jumps = true V.t = V.t + 10 seconds(3) end,
        ["wanted anew and not"] = function() V.want = "screen" frame(2) V.want = nil seconds(3) end,
    }) do
        into("open")
        V.want = nil
        repeat frame() until V.cover == 1
        eq(V.phase, "go", what)
        happens()
        eq(V.cover, 0, what .. ": no black"); eq(held(), FREE, what .. ": given back")
        eq(Windows.phase(), nil, what .. ": closed")
    end
end)

test("the way out of the game raising, the pause goes all the same", function()
    into("open")
    V.guard("held", function() end)
    Gfx.cover = function() error("boom") end
    V.want = nil
    V.t = V.t + dt
    V.guard("step", Windows.step, V.t, nil)
    V.guard("windows", Windows.hold, V.t)
    eq(held(), FREE, "given back"); eq(Windows.phase(), nil, "closed")
    -- the entry file's own part of it raises
    into("open")
    PadKeys.up = function() error("boom") end
    V.want = nil
    seconds(1)
    eq(held(), FREE, "given back"); eq(Windows.phase(), nil, "closed")
end)

test("what the game did not take back is given back later, and the screen comes only then", function()
    into("open")
    G.raising[Pauses.REQUEST] = true
    V.want, V.owing = nil, true
    until_phase(nil)
    eq(G.ours(), 1, "still held by the game")
    V.want = "screen"
    seconds(1)
    eq(#V.lost, 1, "it does not come over that"); eq(Windows.phase(), nil, "closed")
    G.raising = {}
    frame(12)
    eq(held(), FREE, "given back"); eq(G.below, nil, "once")
    V.want = "screen"
    until_phase("open")
    eq(held(), HELD, "and it comes")
end)

-- The pause that does not come ----------------------------------------------------------------------

test("a pause the game refuses, or does not have, or says nothing of: closed at once, the HUD back", function()
    local ways = {
        { "it raises", function() G.raising[Pauses.REQUEST] = true end },
        { "it raises, having taken it", function() G.raising[Pauses.REQUEST] = "after" end },
        { "whose a pause is cannot be told", function() G.raising[Pauses.OURS] = true end },
        { "it says yes and does nothing", function() R.method("app.PauseManager", Pauses.REQUEST, function() end) end },
        { "no manager", function() G.gone("app.PauseManager") end },
        { "it has no such pause", function() R.undeclare("app.PauseManager") end },
    }
    for _, c in ipairs(ways) do
        world()
        frame(12)
        c[2]()
        V.want, V.owing = "screen", c[1] == "it raises, having taken it"
        local from = V.t
        repeat frame() until #V.lost > 0 or V.t - from > 3
        eq(#V.lost, 1, c[1] .. ": told"); eq(V.t - from < 1, true, c[1] .. ": soon")
        G.raising = {}
        if c[1] == "no manager" then G.back("app.PauseManager") end
        seconds(1)
        eq(held(), FREE, c[1] .. ": nothing is left")
        eq(#V.lost, 1, c[1] .. ": once"); eq(#V.told, 1, c[1] .. ": told in the log"); eq(#V.errors, 0, "no error")
        eq(G.below, nil, c[1] .. ": none too many")
    end
end)

-- Each: what is wrong as it is opened, or once it is there, and what the log has to name of it.
local FAILURES = {
    { "the pause has another name", function() R.undeclare("app.PauseManager") end, "app.PauseManager.requestPause" },
    { "it raises", function() G.raising[Pauses.REQUEST] = true end, "app.PauseManager.requestPause: " },
    { "whose a pause is cannot be told", function() G.raising[Pauses.OURS] = true end, "app.PauseManager.isPaused" },
    { "no manager", function() G.gone("app.PauseManager") end, "app.PauseManager is not there" },
    { "whether it is paused cannot be told", function() G.raising.isPausedAny = true end,
        "app.PauseManager.isPausedAny" },
    { "it says yes and does nothing", function() R.method("app.PauseManager", Pauses.REQUEST, function() end) end,
        "app.PauseManager.isPaused" },
    { "the drawer is not to be had", function() V.native, V.why = false, "set_Message: boom" end, "set_Message: boom" },
    { "the pause taken away", function() G.counts[NAME] = nil end, "app.PauseManager.isPaused", open = true },
    { "an error in its drawing", function() V.draw = function() error("boom") end end, "its drawing", open = true },
    { "an error before it was drawn", function() V.skip = true end, "before it was drawn", open = true },
    { "an error as the game was held", function() Hold.tend = function() error("boom") end end, "held", open = true },
}

test("what is a failure is told whatever the settings, once each, with the game's name of what was missing", function()
    for _, c in ipairs(FAILURES) do
        local what, name = c[1], c[3]
        world()
        frame(12)
        for press = 1, 3 do
            V.want, V.owing = "screen", true
            if c.open then until_phase("open") end
            c[2]()
            local n = #V.lost
            local from = V.t
            repeat frame() until #V.lost > n or V.t - from > 5
            eq(#V.lost, n + 1, what .. ", " .. press .. ": closed")
            G.raising, V.native, V.draw, V.skip, Hold.tend = {}, true, nil, nil, tend
            if what == "no manager" then G.back("app.PauseManager") end
            seconds(1)
        end
        eq(#V.told, 1, what .. ": one line, not one a press")
        eq(V.told[1]:find(name, 1, true) ~= nil, true, what .. ": " .. V.told[1])
        eq(#V.log >= 2, true, what .. ": the others for who asks for them (debug.log)")
    end
end)

test("everyday reasons are no failures: only debug.log has them", function()
    for _, c in ipairs({ { "a menu", function() G.menu(true) end, function() G.menu(false) end },
            { "the player gone", function() S.world = false end, function() S.world = true end } }) do
        world()
        frame(12)
        V.want = "screen"
        until_phase("open")
        c[2]()
        frame(3)
        eq(#V.lost, 1, c[1] .. ": closed"); eq(#V.told, 0, c[1] .. ": not told")
        eq(#V.log, 1, c[1] .. ": in debug.log")
        c[3]()
    end
end)

test("a game that carries out requests some frames later", function()
    for lag = 1, 8 do
        world()
        G.lag, G.late = lag, true
        frame(12)
        V.want = "screen"
        until_phase("open")
        seconds(1)
        eq(V.phase, "open", "it stays")
        V.want = nil
        until_phase(nil)
        V.want = "screen"
        until_phase("open")
        V.want = nil
        until_phase(nil)
        seconds(1)
        eq(asked(), "+ - + -", "lag " .. lag .. ": each once"); eq(#V.lost, 0, "nothing lost")
    end
end)

test("somebody else pauses the game as it is asked for: it does not come", function()
    world()
    frame(5)
    G.menu(true)
    V.want = "screen"
    frame(3)
    eq(#V.lost, 1, "told"); eq(asked(), "", "no pause"); eq(#G.set, 0, "the HUD is left alone")
end)

-- What the game's records say beside the screen: `on` before it opens, `later` while it is there.
local RECORDS = {
    { "a record that holds a pause though none is counted", on = function() G.stray = 1 end, stays = true },
    { "one that comes later", later = function() G.stray = 1 end },
    { "one that goes", on = function() G.stray = 2 end, later = function() G.stray = 1 end, stays = true },
    { "the mod's own twice", on = function() G.twice = true end },
    { "no word any more on whose a pause is", later = function() G.raising[Pauses.OURS] = true end, stays = true },
    { "no word any more on whether there is one", later = function() G.raising["isPausedAny"] = true end },
}

test("whatever the game says of its pauses: the screen stays or is closed once, and nothing is left", function()
    for _, c in ipairs(RECORDS) do
        world()
        frame(12)
        if c.on then c.on() end
        V.want = "screen"
        local from = V.t
        repeat frame() until V.phase == "open" or #V.lost > 0 or V.t - from > 5
        if c.later then c.later() end
        seconds(2)
        eq(Windows.phase(), c.stays and "open" or nil, c[1]); eq(#V.lost, c.stays and 0 or 1, c[1] .. ": told")
        eq(asked(), c.stays and "+" or "+ -", c[1] .. ": one pause")
        V.want = nil
        until_phase(nil)
        eq(held(), FREE, c[1] .. ": nothing is left"); eq(G.below, nil, c[1] .. ": none too many")
        eq(#V.errors, 0, c[1] .. ": no error")
    end
end)

test("a pause an earlier load of the scripts left is taken back, and the screen has its own after it", function()
    world()
    G.counts[NAME], G.bits[1], G.bits[2] = 1, true, true
    S.hold.took = nil
    for _ = 1, 30 do
        V.t = V.t + dt
        S.paused, S.pause_ours = Hold.look(S.hold)
        Windows.step(V.t, nil)
        Windows.hold(V.t)
    end
    eq(held(), FREE, "gone")
    V.want = "screen"
    until_phase("open")
    eq(held():sub(1, 7), "1 pause", "its own")
end)

test("a menu or a fade that began since the press and pauses nothing: no pause in the middle of it", function()
    local menu_up, fade_up = HiddenScreens.menu_up, Fade.up
    for what, set in pairs({ ["a campfire"] = function(fn) HiddenScreens.menu_up = fn end,
            ["a fade"] = function(fn) Fade.up = fn end }) do
        for _, at in ipairs({ 1, 5, 14 }) do
            world()
            local asks = 0
            local function answer(up)
                set(function()
                    asks = asks + 1
                    return up
                end)
            end
            answer(false)
            frame(20)
            eq(asks, 0, what .. ": closed nobody asks")
            V.want = "screen"
            frame(at)
            answer(true)
            seconds(1)
            eq(V.phase, nil, what .. ", " .. at .. " frames after the press: closed")
            eq(asked(), "", what .. ": without a pause"); eq(held(), FREE, what .. ": the HUD is back")
            eq(#V.lost, 1, what .. ": told"); eq(#V.told, 0, what .. ": no failure")
            answer(false)
            asks = 0
            V.want = nil
            frame()
            V.want = "screen"
            until_phase("open")
            seconds(1)
            eq(asks, 1, what .. ": asked once, right before the pause: the scene is looked through for it")
        end
    end
    HiddenScreens.menu_up, Fade.up = menu_up, fade_up
end)

-- The scripts loaded anew ---------------------------------------------------------------------------

-- main/windows.lua again, by an entry file that keeps its state (S) or has none.
local function load_again(state)
    S = state or { world = true, paused = false }
    package.loaded["DD2DamageMeter/main/windows"] = nil
    Windows = require("DD2DamageMeter/main/windows")
    PadKeys.init({ S = S, settings = { values = { journal_key = F7, settings_key = F8, pad_open = "l1_r3" } } })
    Windows.init({ S = S, guard = V.guard, log_line = function(text) V.log[#V.log + 1] = text end,
        tell = function(text) V.told[#V.told + 1] = text end,
        held = function(on) V.held[#V.held + 1] = on and "+" or "-" end })
end

test("loaded again in the same Lua state, in each phase: the screen and its one pause go on", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        load_again(S)
        V.ready = true
        frame()
        eq(V.phase ~= nil, true, phase .. ": it goes on")
        V.want = "screen"
        until_phase("open")
        V.want = nil
        until_phase(nil)
        eq(held(), FREE, phase .. ": and it goes"); eq(G.below, nil, phase .. ": none too many")
        eq(#V.errors, 0, phase .. ": no error"); eq(#V.lost, 0, phase .. ": nothing lost")
    end
end)

test("a reset that told nobody, in each phase: what is left goes in the first frames of the next load", function()
    for _, phase in ipairs(PHASES) do
        into(phase)
        local paused = G.ours() == 1
        Mouse.show(false)                 -- what the game does of itself is not known; the mod's own word on it is lost
        V.cover, V.page, V.want, V.owing, V.jumps = 0, nil, nil, true, true
        load_again()
        frame(12)
        if paused then
            eq(held(), FREE, phase .. ": given back"); eq(asked(), "+ -", phase .. ": once")
        end
        eq(G.below, nil, phase .. ": none too many"); eq(#V.errors, 0, phase .. ": no error")
    end
end)

test("a reset whose release the game carries out only under the next load", function()
    for lag = 1, 8 do
        into("open")
        G.lag, G.late = lag, true
        Windows.let_go()
        V.want = nil
        load_again()
        frame(60)
        eq(asked(), "+ -", "once at a lag of " .. lag); eq(G.below, nil, "none too many"); eq(held(), FREE, "gone")
        V.want = "screen"
        until_phase("open")
        eq(held(), HELD, "and it opens")
    end
end)

test("opened again in the middle of waiting for a button: the three seconds are those since the last closing",
    function()
        into("open")
        G.buttons, V.want = CIRCLE, nil
        until_phase("light")
        seconds(2)
        V.want = "screen"
        until_phase("open")
        G.buttons = 0
        frame()
        G.buttons, V.want = CIRCLE, nil
        until_phase("light")
        seconds(2)
        eq(G.ours(), 1, "2 s after it")
        seconds(1.1)
        eq(held(), FREE, "3 s after it"); eq(asked(), "+ -", "one pause")
        -- another button that is down counts, a tilted stick does not
        into("open")
        G.buttons, V.want = CIRCLE, nil
        until_phase("light")
        G.buttons = 1
        frame(5)
        eq(G.ours(), 1, "another one is down")
        G.buttons = 1 << 21
        frame()
        eq(held(), FREE, "all up, whatever the stick does")
    end)

test("nothing kept of the game's objects can be freed by Lua meanwhile, in any phase (stubs/keepers.lua)", function()
    world()
    R.enum("app.GUIBase.SeId", { MenuOpen = 11, Cursor = 12 })
    R.method("app.GUIBase", "callSe(System.UInt32)", function() end, { static = true })
    -- the real look for a spoken line, in a scene with some screens
    Hold.speech = speech
    R.type("via.gui.GUI", "via.Component")
    R.native("via.SceneManager", R.object("via.SceneManager"))
    local scene = R.object("via.Scene")
    R.method("via.SceneManager", "get_CurrentScene", function() return scene end, { static = true })
    local found = 0
    R.method("via.Scene", FIND, function()
        found = found + 1
        local list = {}
        for i, name in ipairs({ "ui020301", "ui021101" }) do
            local go = R.object("via.GameObject", {}, { get_Name = function() return name end,
                get_DrawSelf = function() return i == 1 or V.speaks == true end })
            list[i] = R.object("via.gui.GUI", {}, { get_GameObject = function() return go end })
        end
        return R.array(list, "via.Component[]")
    end)
    local K = Keepers.new(R, Keepers.mod({ S = S }))
    local function watched(what, n)
        for _ = 1, n do
            frame(3)
            if V.phase ~= nil then
                Mouse.read()
                PadKeys.read(V.t, V.want or "screen", true, { root = "journal", depth = 3, tab = "summary" })
                for vk in pairs({ [F] = true, [BACK] = true }) do KeySigns.message(PadKeys.sign(vk) or "R_D") end
                Sounds.play(n % 2 == 0 and "move" or "open")
            end
            eq(table.concat(K.collect(), " "), "", what)
        end
    end
    watched("the start", 10)
    for round = 1, 3 do
        V.want, V.ready, V.speaks = "screen", false, round == 2
        S.pad.used = round == 3
        until_phase("dark")
        watched("going black", 2)
        until_phase("wait")
        watched("in the black", 10)
        V.ready, V.speaks = true, false
        until_phase("come")
        watched("coming", 2)
        until_phase("open")
        watched("open", 10)
        V.want = "move"
        until_phase("move")
        watched("the meter moved", 10)
        V.want = "screen"
        until_phase("open")
        V.want = nil
        until_phase("go")
        watched("going", 2)
        G.buttons = CIRCLE
        until_phase("light")
        watched("a button down", 10)
        G.buttons = 0
        until_phase(nil)
        watched("closed", 10)
        -- another world: new managers, the player gone and there again
        G.renew()
        V.want = "screen"
        until_phase("open")
        S.world = false
        watched("the player gone", 10)
        S.world = true
        frame(2)
    end
    eq(found > 0, true, "the scene was asked"); eq(#V.errors, 0, "no error: " .. tostring(V.errors[1]))
    local n, where = K.held()
    eq(n >= 10, true, "watched: " .. n .. " " .. table.concat(where, " "):sub(1, 300))
end)

-- The title -----------------------------------------------------------------------------------------

test("without the player character it does not come, and nothing of the game is asked for", function()
    world({ title = true })
    frame(5)
    for _, want in ipairs({ "screen", "move" }) do
        V.want = want
        frame()
        eq(V.phase, nil, want .. ": not at the title"); eq(V.cover, 0, "nothing goes black")
        frame()
        eq(#V.lost, 1, want .. ": the entry file is told"); eq(V.lost[1], "the player character is gone", "why")
        V.want, V.lost = nil, {}
        frame()
    end
    eq(#G.asked + #G.set + #G.told, 0, "no pause, no hiding"); eq(#V.held, 0, "never held")
    -- the player character is there: the next press opens it, held
    S.world, V.want = true, "screen"
    until_phase("open")
    eq(held(), HELD, "held")
end)

-- What the black waits for --------------------------------------------------------------------------

test("a spoken line is hidden with the HUD: the screen comes as fast as without, and the line is back after it",
    function()
        for _, fps in ipairs({ 30, 60, 144 }) do
            local took = {}
            for _, line in ipairs({ false, true }) do
                world({ fps = fps })
                G.line = line
                frame(5)
                eq(G.drawn, line, "somebody speaks")
                V.want = "screen"
                took[#took + 1] = until_phase("come")
                eq(G.drawn, false, "nothing of it on the screen"); eq(held(), HELD, "held")
                until_phase("open")
                V.want = nil
                until_phase(nil)
                frame(2)
                eq(G.drawn, line, "and he speaks on"); eq(table.concat(G.told, " "), "+ -", "asked for once")
            end
            near(took[2], took[1], 1e-6, fps .. ": as fast")
        end
    end)

test("lines somebody else hides stay hidden, whatever becomes of the screen", function()
    for _, phase in ipairs(PHASES) do
        world()
        G.talk, V.silenced, V.want = true, true, "screen"
        until_phase(phase == "dark" and "dark" or phase == "wait" and "wait" or phase == "come" and "come" or "open")
        if phase == "move" then V.want = "move" elseif phase == "go" or phase == "light" then V.want = nil end
        until_phase(phase)
        S.world = false
        frame(3)
        eq(held(), FREE, phase .. ": the rest is back"); eq(#G.told, 0, phase .. ": his to show")
    end
end)

-- Each: a line that is still on the screen though it should not be.
local TALKS = { { "no such switch", talk = false }, { "drawn all the same", sticks = true },
    { "the switch raises", raises = true } }
local function talking(c, fps)
    world({ talk = c.talk, fps = fps })
    G.sticks, G.raising[Pauses.HIDE_TALK] = c.sticks, c.raises
    G.line, V.talks = true, true
    frame(5)
    V.want = "screen"
end

test("a line that cannot be hidden is let end before the pause, for two seconds at most", function()
    for _, c in ipairs(TALKS) do
        talking(c)
        until_phase("wait")
        seconds(1)
        eq(V.phase, "wait", c[1] .. ": in the black"); eq(Windows.wait_for(), "speech", c[1] .. ": for that")
        eq(asked(), "", c[1] .. ": no pause yet"); near(V.k, 0.5, 0.02, c[1] .. ": half of the time")
        G.line = false
        frame(3)
        eq(asked(), "+", c[1] .. ": the pause"); eq(until_phase("come") < 0.1, true, c[1] .. ": and it comes")
        talking(c)
        until_phase("wait")
        local took = until_phase("come")
        eq(took >= 2 - 1e-6 and took < 2.1, true, c[1] .. ": two seconds: " .. took)
        until_phase("open")
    end
end)

test("in a fight nothing waits for a line: the screen comes as fast as without one", function()
    for _, fps in ipairs({ 30, 60, 144 }) do
        for _, c in ipairs(TALKS) do
            talking(c, fps)
            S.fighting = true
            until_phase("dark")
            local took = until_phase("come")
            eq(took < Windows.DARK + Windows.BLACK + 2 * dt + 1e-6, true, fps .. ", " .. c[1] .. ": " .. took)
        end
    end
    -- it begins in the middle of the waiting
    talking(TALKS[1])
    until_phase("wait")
    seconds(0.5)
    eq(asked(), "", "waited for")
    S.fighting = true
    eq(until_phase("come") < 0.1, true, "no longer")
end)

test("the page's parts and a line are waited for two seconds together", function()
    for _, line in ipairs({ false, true }) do
        talking(TALKS[1])
        G.line, G.drawn, V.ready = line, line, false
        until_phase("wait")
        eq(Windows.wait_for(), line and "speech" or "pause", "what for")
        local took = until_phase("come")
        eq(took >= 2 - 1e-6 and took < 2.1, true, "two seconds: " .. took); eq(G.ours(), 1, "held then")
    end
    -- the page has its time in a fight too
    world()
    S.fighting, V.ready, V.want = true, false, "screen"
    until_phase("wait")
    local took = until_phase("come")
    eq(took >= 2 - 1e-6 and took < 2.1, true, "for the page: " .. took); eq(held(), HELD, "with the game paused")
end)

test("the page not there yet is waited for with the game paused", function()
    world()
    V.ready, V.want = false, "screen"
    until_phase("wait")
    seconds(0.5)
    eq(Windows.wait_for(), "page", "for that"); eq(held(), HELD, "held")
    V.ready = true
    frame()
    eq(V.phase, "come", "there"); eq(Windows.wait_for(), nil, "nothing more")
end)

test("a line on the screen once the game is paused holds nothing up", function()
    talking(TALKS[2])
    S.fighting = true
    until_phase("open")
    S.fighting = false
    V.want = "move"
    until_phase("move")
    V.want = "screen"
    eq(until_phase("open") < 1, true, "back as ever")
end)

-- The rest ------------------------------------------------------------------------------------------

test("the game's pointer: its own answer in every phase but those in which the screen takes the mouse", function()
    -- in each phase, with a gamepad in use as without
    for phase, yes in pairs({ dark = false, wait = false, come = true, open = true, go = false, light = false,
        move = false }) do
        into(phase)
        for _, used in ipairs({ false, true }) do
            S.pad.used = used
            V.t = V.t - dt                -- the same moment again: no phase goes on
            frame()
            eq(V.phase, phase, phase .. ": it stays"); eq(pointer(), yes, phase .. ", gamepad " .. tostring(used))
        end
    end
    -- an answer of the game's own is not touched
    into("move")
    P.menu = true
    eq(pointer(), true, "a menu of its own")
    -- closed by an error or a load the game has its mouse again in its next frame, not some frames later (that every
    -- end takes the answer back at once: "whatever ends it, in each phase")
    into("open")
    eq(P.pointer, true, "the pointer is there")
    P.x, P.y = 300, 200
    S.world = false
    frame()
    P.pass() P.after()
    eq(P.pointer, false, "gone")
    P.pass() P.after()
    eq(P.x .. " " .. P.y, "962 542", "the mouse is the game's")
    -- the frames stop, and with them all that could take it back: some calls later the game's answer is its own
    into("open")
    local n = 0
    while P.ask() and n < 100 do n = n + 1 end
    eq(n > 0 and n <= 10, true, "for some frames of the game's more: " .. n)
    eq(Windows.phase(), "open", "before the screen is closed for it")
    frame()
    eq(pointer(), true, "the frames are back")
end)

test("the hook on the game's question never made: the ordinary cursor, and none is left whatever ends it", function()
    local ends = {
        ["closed"] = function() V.want = nil until_phase(nil) end,
        ["to move the meter"] = function() V.want = "move" until_phase("move") end,
        ["an error in its drawing"] = function() V.draw = function() error("boom") end frame() end,
        ["a load"] = function() S.world = false frame() end,
        ["a script reset"] = function() Windows.let_go() end,
        ["no frame any more"] = function() for _ = 1, 40 do Windows.tick() end end,
    }
    for name, way in pairs(ends) do
        for _, long in ipairs({ true, false }) do         -- the ordinary cursor is there already, or not yet
            into("open", { queued = true })
            if long then seconds(2) end
            eq(P.cursor, long, name .. ": the ordinary cursor")
            way()
            eq(P.cursor, false, name .. ": gone")
            seconds(1)
            eq(P.cursor, false, name .. ": and it stays so")
        end
    end
end)

test("the ordinary cursor is the pad's to hide, and one that was there stays", function()
    into("open", { pointer = false })
    S.pad.used = true
    frame()
    eq(P.cursor, false, "the pad is in use")
    S.pad.used = false
    frame()
    eq(P.cursor, true, "the mouse again")
    P.cursor = false
    frame()
    eq(P.cursor, true, "hidden by the game: shown again")
    world({ pointer = false })
    P.cursor, V.cursor = true, true
    V.want = "screen"
    until_phase("open")
    V.want = nil
    until_phase(nil)
    eq(#P.set, 0, "never asked for")
end)

test("the sounds asked for in a frame are played by the game's update, the last of them", function()
    world()
    R.enum("app.GUIBase.SeId", { MenuOpen = 11, Cursor = 12 })
    local played = {}
    R.method("app.GUIBase", "callSe(System.UInt32)", function(id) played[#played + 1] = id end, { static = true })
    Sounds.play("move")
    Sounds.play("open")
    eq(#played, 0, "not at once")
    Windows.tick()
    Windows.tick()
    eq(table.concat(played, " "), "11", "one")
end)

Hold.speech, Hold.tend, PadKeys.up = speech, tend, up
T.finish()
