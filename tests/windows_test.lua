package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The mod's windows in the running mod (main/windows.lua, main/pad_keys.lua, game/hold.lua through the entry file): the
-- game is held while one of them is there to be seen and never longer, whatever ends it, its HUD first and the pause
-- when that is gone; the gamepad drives them; they fade in and out; the world's clock stands meanwhile. And the meter
-- moved by hand from the settings (main/move_meter.lua).
local T = require("testlib")
local json_decode = require("json_decode")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Keepers = require("stubs/keepers")
local ui = require("stubs/ui")
local Pauses = require("stubs/pauses")

local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local SETTINGS_FILE = "DD2DamageMeter/settings.json"
local JOURNAL, SETTINGS, OVERLAY = "DD2DamageMeter journal", "DD2DamageMeter settings", "DD2DamageMeter overlay"
local HINTS = "DD2DamageMeter move"
local HISTORY_FILE = "DD2DamageMeter/history.json"
local F6, F7, F8, LEFT, UP, RIGHT, DOWN = 0x75, 0x76, 0x77, 0x25, 0x26, 0x27, 0x28
local ENTER, BACK = 0x0D, 0x08
local B = { up = 1, down = 2, left = 4, right = 8, triangle = 16, cross = 32, circle = 128, l1 = 256, r1 = 1024,
    r3 = 8192, touch = 65536 }
local PAUSED, SCENE = "isPausedAny", "findComponents(System.Type)"
local CANCEL = B.circle | 262144
local HC, DI = "app.HitController", "app.HitController.DamageInfo"
local UPDATE = "updateDamage(" .. DI .. ", System.UInt32, System.Single, System.Boolean)"
local STATIC = { static = true }
local DT = 1 / 60

local W, G, E
local begin_window                          -- the stub's own: a test puts another in its place

local function mod(name) return require("DD2DamageMeter/" .. name) end

local function new_state()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
end

local function char(go, o)
    local c = R.character({ go = go, hp = o.hp, max_hp = o.hp, chara_id = o.id })
    W.names[c] = o.name
    c.methods["isHostile(app.Character)"] = function() return o.hostile == true end
    c.hc = R.object(HC, {}, { get_Hp = function() return c.hp end, get_CachedCharacter = function() return c end })
    return c
end

-- What the callbacks of a Lua state are registered in.
local function callbacks()
    W.entries, W.resets, W.draw_ui = {}, {}, {}
    re.on_pre_application_entry = function(name, fn) W.entries[#W.entries + 1] = { name = name, fn = fn } end
    re.on_script_reset = function(fn) W.resets[#W.resets + 1] = fn end
    re.on_draw_ui = function(fn) W.draw_ui[#W.draw_ui + 1] = fn end
end

-- A fresh game with the player in the world. o: settings (the saved ones), native (the game can draw the mod), pauses
-- (false: it has no such pause).
local function world(o)
    o = o or {}
    new_state()
    R.new({ io = true })
    ui.install()
    begin_window = begin_window or imgui.begin_window
    imgui.begin_window = begin_window
    W = { t = 100, names = {}, mode = 0 }
    callbacks()
    local saved = { renderer = o.native and "native" or "imgui", debug = true }
    for k, v in pairs(o.settings or {}) do saved[k] = v end
    R.json_files[SETTINGS_FILE] = saved
    if o.pauses ~= false then G = Pauses.install(R) else G = nil end
    R.method("app.GUIBase", "getName(app.Character)", function(c) return W.names[c] end, STATIC)
    R.method(HC, "damageProc(" .. DI .. ")", function() return true end)
    R.method(HC, UPDATE, function() end)
    R.method("app.GuiManager", "OnChangeSceneType(System.Int32)", function() end)
    R.method("app.BattleManager", "get_BattleMode", function() return W.mode end)
    R.method("app.BattleManager", "get_IsBattleEnding", function() return false end)
    R.singleton("app.BattleManager", R.object("app.BattleManager"))
    W.player = char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 })
    W.goblin = char("ch220003_00_15", { name = "Goblin", id = 220003, hostile = true, hp = 100000 })
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    R.singleton("app.CharacterManager", R.object("app.CharacterManager"))
    R.method("app.PawnManager", "get_PawnCharacterList", function() return R.list({}) end)
    R.singleton("app.PawnManager", R.object("app.PawnManager"))
    E = nil
    if o.native then
        ui.display = { x = 2560, y = 1440 }
        E = require("stubs/gui_engine").install(R)
    end
    DD2DM = { clock = function() return W.t end }
    return dofile(ENTRY)
end

local function late()
    for _, e in ipairs(W.entries) do
        if e.name == "LateUpdateBehavior" then
            if E then E.late(e.fn) else e.fn() end
        end
    end
end

local function frame(dt)
    W.t = W.t + (dt or DT)
    if G then G.pass(dt or DT) end
    for i = #W.entries, 1, -1 do
        local e = W.entries[i]
        if e.name == "BeginRendering" and e.fn() == re.CallbackNextAction.STOP then table.remove(W.entries, i) end
    end
    ui.clear_calls()
    if W.on_frame then W.on_frame() else R.advance(1) end
    late()
end

local function frames(n)
    for _ = 1, n do frame() end
end

local function drawn(name) return ui.find("begin_window", name) ~= nil end

local function press(vk)
    ui.keys_down[vk] = true
    frame()
    ui.keys_down[vk] = nil
    frame()
end

local function pad(bits)
    G.buttons = bits
    frame()
    G.buttons = 0
    frame()
end

-- L1, then R3 with it.
local function chord()
    G.buttons = B.l1
    frame()
    pad(B.l1 | B.r3)
end

local function click(id)
    ui.drawing_ui = true
    ui.press(id)
    frame()
    ui.drawing_ui = false
end

-- A blow, of the player's on the goblin when nobody else is named. point: where it lands.
local function blow(amount, victim, attacker, point)
    victim, attacker = victim or W.goblin, attacker or W.player
    local aud = R.object("app.AttackUserData", { _ElementType = -1 }, { get_Name = function() return "弱攻撃" end })
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = victim.hc,
        ["<AttackHitController>k__BackingField"] = attacker.hc,
        ["<AttackUserData>k__BackingField"] = aud,
        ["<Position>k__BackingField"] = point,
    }, {})
    local slot = R.obj_slot
    R.enter(R.hook_of(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    R.enter(R.hook_of(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF),
        R.f32_slot(amount), R.int_slot(0) })
    victim.hp = victim.hp - amount
    R.leave(nil)
    R.leave(true)
end

local function asked() return table.concat(G.asked, " ") end
local function held() return G.ours() .. "|" .. G.hidden() end
local HELD, FADING, FREE = "1|1 2", "0|1 2", "0|"        -- FADING: the HUD is on its way out, no pause yet

local function errors(M) return M.info().errors .. " " .. tostring(M.info().last_error) end

-- A window open and held: "journal" or "settings".
local function open(name, o)
    local M = world(o)
    frames(3)
    if o and o.native then
        for _ = 1, 200 do
            if M.info().renderer.state == "ready" then break end
            frame()
        end
        eq(M.info().renderer.state, "ready", "the game's look is there")
    end
    press(name == "journal" and F7 or F8)
    frames(20)
    eq(M.state[name == "journal" and "journal" or "settings_window"].open, true, name .. " is open")
    eq(held(), HELD, name .. ": the game is held")
    return M
end

-- A window that has just opened: the HUD fades, the pause is still to come.
local function opening(name, o)
    local M = world(o)
    frames(3)
    press(name == "journal" and F7 or F8)
    frames(4)
    eq(held(), FADING, name .. ": the HUD first"); eq(asked(), "", name .. ": no pause yet")
    return M
end

-- Where the choice is in the settings window: "pages: general", "rows: sections section_damage 2".
local function choice()
    local view, SW = mod("settings_view"), DD2DM.state.settings_window
    local page, row, col = view.place(DD2DM.state.settings, SW)
    if not SW.inside then return "pages: " .. view.GROUPS[page].id end
    return "rows: " .. view.GROUPS[page].id .. " " .. row .. (col and " " .. col or "")
end

-- The hold ------------------------------------------------------------------------------------------

test("a window open: the game paused once in the mod's name and its HUD hidden, in both looks", function()
    for _, native in ipairs({ false, true }) do
        for _, name in ipairs({ "journal", "settings" }) do
            local M = open(name, { native = native })
            frames(300)
            eq(held(), HELD, "as long as it is open"); eq(asked(), "+", "asked for once")
            eq(table.concat(G.set, " "), "+1 +2", "and the HUD"); eq(G.hud(), 0, "which is not to be seen any more")
            eq(M.state.paused, false, "no pause of a menu's to the mod"); eq(errors(M), "0 nil", "no error")
        end
    end
end)

test("the HUD goes as the window opens, the pause comes a quarter of a second later; the game goes on till then",
    function()
        for _, name in ipairs({ "journal", "settings" }) do
            local M = world({ settings = { damage_numbers = true } })
            frames(3)
            blow(1000)
            frames(3)
            eq(#M.state.numbers.items, 0, "a blow without a place has no number")
            ui.keys_down[name == "journal" and F7 or F8] = true
            frame()
            eq(held(), FADING, name .. ": hidden in the first frame")
            local from, world_from = W.t, M.state.t
            local read = 0
            mod("game/gauges").boss = function() read = read + 1 end
            while held() == FADING do
                eq(W.t - from < 0.25 + DT, true, name .. ": not longer than it takes")
                blow(10, nil, nil, { x = 1, y = 2, z = 3 })
                frame()
            end
            eq(held(), HELD, name .. ": then the pause"); eq(G.hud(), 0, name .. ": the HUD is gone")
            near(W.t - from, 0.25 + DT, DT + 1e-6, name .. ": after a quarter of a second, from the next frame on")
            near(M.state.t - world_from, W.t - from, 1e-6, name .. ": which is time of the world's")
            eq(read, 0, name .. ": what the mod draws in the world is gone with the HUD")
            eq(#M.state.numbers.items, 0, name .. ": no number for a blow meanwhile")
            local stood = M.state.t
            frames(30)
            near(M.state.t - stood, 0, 1e-6, name .. ": and then the world stands")
            eq(errors(M), "0 nil", "no error")
        end
    end)

test("a HUD that somebody else hides already: the pause comes at once", function()
    local M = world()
    frames(3)
    G.bits[1], G.bits[2] = true, true
    ui.keys_down[F7] = true
    frame()
    eq(held(), HELD, "in the first frame"); eq(table.concat(G.set, " "), "", "the HUD not touched")
    ui.keys_down[F7] = nil
    frames(20)
    press(F7)
    frames(30)
    eq(held(), FADING, "the pause is gone, the other's bits are not"); eq(asked(), "+ -", "once")
    eq(errors(M), "0 nil", "no error")
end)

-- Every way a player closes a window: what is open, and how it ends.
local CLOSINGS = {
    { "journal", "L1 + R3", chord },
    { "settings", "L1 + R3", chord },
    { "journal", "L1 + R3 on a gamepad that is not PlayStation's", function() G.suffix = "" chord() end },
    { "settings", "L1 + R3 on a gamepad that is not PlayStation's", function() G.suffix = "" chord() end },
    { "journal", "its key", function() press(F7) end },
    { "journal", "cancel on the pad", function() pad(CANCEL) end },
    { "journal", "a click on Close", function() click("jclose") end },
    { "journal", "the journal switched off", function(M) M.state.settings:set("journal", false) end },
    { "journal", "the settings' key, twice", function() press(F8) frames(30) press(F8) end },
    { "journal", "to the settings with the pad, then L1 + R3", function()
        pad(B.triangle)
        frames(30)
        eq(drawn(SETTINGS), true, "the settings")
        chord()
    end },
    { "journal", "a click on Settings, then their key", function() click("jsettings") frames(30) press(F8) end },
    { "journal", "closed as it was opening the settings", function() pad(B.triangle) chord() end },
    { "settings", "their key", function() press(F8) end },
    { "settings", "a click on the ×", function() click("##dd2dm_sclose") end },
    { "settings", "the journal's key, twice", function() press(F7) frames(30) press(F7) end },
}

test("whatever closes a window, the game goes on after it: given back once, the HUD with it", function()
    for _, native in ipairs({ false, true }) do
        for _, c in ipairs(CLOSINGS) do
            local M = open(c[1], { native = native })
            local name = c[1] .. ", " .. c[2] .. (native and ", the game's look" or "")
            c[3](M)
            for _ = 1, 40 do
                eq(G.ours() == 0 or M.state.window.shown ~= nil, true, name .. ": no pause without a window")
                frame()
            end
            eq(M.state.window.shown, nil, name .. ": gone")
            eq(held(), FREE, name .. ": the game goes on"); eq(asked(), "+ -", name .. ": once")
            eq(table.concat(G.set, " "), "+1 +2 -1 -2", name .. ": the HUD too")
            eq(errors(M), "0 nil", name .. ": no error")
        end
    end
end)

test("closed again before the pause came: the HUD is back in that frame, and no pause comes", function()
    for _, c in ipairs({
        { "journal", "its key", function() ui.keys_down[F7] = true end },
        { "journal", "cancel on the pad", function() G.buttons = CANCEL end },
        { "journal", "L1 + R3", function() G.buttons = B.l1 frame() G.buttons = B.l1 | B.r3 end },
        { "journal", "the journal switched off", function(M) M.state.settings:set("journal", false) end },
        { "settings", "their key", function() ui.keys_down[F8] = true end },
        { "settings", "L1 + R3", function() G.buttons = B.l1 frame() G.buttons = B.l1 | B.r3 end },
    }) do
        local M = opening(c[1])
        c[3](M)
        frame()
        local name = c[1] .. ", " .. c[2]
        eq(M.state.window.shown, c[1], name .. ": it is still going"); eq(held(), FREE, name .. ": the HUD is back")
        for _ = 1, 60 do
            frame()
            eq(held(), FREE, name .. ": and stays")
        end
        eq(asked(), "", name .. ": never a pause"); eq(table.concat(G.set, " "), "+1 +2 -1 -2", name .. ": once")
        eq(errors(M), "0 nil", name .. ": no error")
    end
    -- one opened again while it goes has its own quarter of a second
    local M = opening("journal")
    press(F7)
    eq(held(), FREE, "closed")
    press(F7)
    eq(held(), FADING, "opened again"); eq(M.state.window.shown, "journal", "it never went")
    frames(20)
    eq(held(), HELD, "held"); eq(G.hud(), 0, "with the HUD gone"); eq(asked(), "+", "one pause")
end)

test("from the journal to the settings before the pause came: the HUD stays hidden, one pause comes in its time",
    function()
        local M = opening("journal")
        press(F8)
        for _ = 1, 9 do
            eq(held(), FADING, "still hidden")
            frame()
        end
        frames(4)
        eq(drawn(SETTINGS), true, "the settings"); eq(held(), HELD, "held"); eq(asked(), "+", "one pause")
        eq(table.concat(G.set, " "), "+1 +2", "the HUD hidden once"); eq(errors(M), "0 nil", "no error")
    end)

test("the pause goes back when the last button is up, a tilted stick or not, and at the latest after 3 s", function()
    local M = open("journal")
    G.buttons = CANCEL
    frames(60)
    eq(M.state.window.shown, nil, "the window is gone"); eq(held(), HELD, "the button is still down")
    G.buttons = B.down
    frames(5)
    eq(held(), HELD, "another one is")
    G.buttons = 1 << 21
    frame()
    eq(held(), FREE, "all up: at once, whatever the stick does")
    -- one that never comes up
    M = open("journal")
    G.buttons = CANCEL
    frames(60)
    eq(held(), HELD, "held down")
    frames(180)
    eq(held(), FREE, "not for ever"); eq(asked(), "+ -", "once")
    -- opened again while it is held down: the same pause
    M = open("journal")
    G.buttons = CANCEL
    frames(30)
    press(F7)
    G.buttons = 0
    frames(300)
    eq(held(), HELD, "still held for the window that is back"); eq(asked(), "+", "never given back between")
    -- and closed again: the 3 s are those since then
    G.buttons = CANCEL
    frames(120)
    eq(held(), HELD, "2 s after"); eq(M.state.window.shown, nil, "gone")
    frames(90)
    eq(held(), FREE, "3 s after"); eq(asked(), "+ -", "once")
    -- also when it was opened again in the middle of the wait
    M = open("journal")
    G.buttons = CANCEL
    frames(120)
    ui.keys_down[F7] = true
    frames(60)
    ui.keys_down[F7] = nil
    G.buttons = 0
    frame()
    G.buttons = CANCEL
    frames(120)
    eq(M.state.window.shown, nil, "closed again"); eq(held(), HELD, "2 s after it")
    frames(90)
    eq(held(), FREE, "3 s after it"); eq(errors(M), "0 nil", "no error")
end)

-- What takes the pause away at once, without the window's closing: the game may not stand for one frame more.
local LOST = {
    { "the player character gone", function() W.player = nil end },
    { "a menu of the game", function() G.menu(true) end },
    { "the scripts reset", function() for _, fn in ipairs(W.resets) do fn() end end, now = true },
    { "an error in its drawing", function(name)
        imgui.begin_window = function(id, ...)
            if id == name then error("boom") end
            return begin_window(id, ...)
        end
    end },
    { "an error in its models", function(_, M)
        mod("journal").header = function() error("boom") end
        mod("settings_view").build = function() error("boom") end
        M.state.journal.dirty, M.state.settings_window.dirty = true, true
    end },
    { "an error in the frame before it is drawn", function()
        mod("ui/menu").capturing = function() error("boom") end
    end },
}

test("a pause never outlives what it is for: given back in the very frame", function()
    for _, name in ipairs({ "journal", "settings" }) do
        for _, c in ipairs(LOST) do
            local M = open(name)
            G.buttons = 64               -- a button down is waited for only when the window was closed
            c[2](name == "journal" and JOURNAL or SETTINGS, M)
            if not c.now then frame() end
            eq(held(), FREE, name .. ", " .. c[1] .. ": given back"); eq(asked(), "+ -", c[1] .. ": once")
            if not c.now then
                frames(120)
                eq(held(), FREE, name .. ", " .. c[1] .. ": and not taken again"); eq(asked(), "+ -", "never")
            end
        end
    end
end)

test("the player gone while the button that closed the window is down: the pause goes back in that frame", function()
    for _, name in ipairs({ "journal", "settings" }) do
        local M = open(name)
        G.buttons = CANCEL
        frames(60)
        eq(M.state.window.shown, nil, name .. ": the window is gone"); eq(held(), HELD, "the button is still down")
        W.player = nil
        frame()
        eq(held(), FREE, name .. ": given back"); eq(asked(), "+ -", "once"); eq(errors(M), "0 nil", "no error")
    end
end)

test("the same before the pause came: the HUD back in the very frame, and no pause comes after it", function()
    for _, name in ipairs({ "journal", "settings" }) do
        for _, c in ipairs(LOST) do
            local M = opening(name)
            G.buttons = 64
            c[2](name == "journal" and JOURNAL or SETTINGS, M)
            if not c.now then frame() end
            eq(held(), FREE, name .. ", " .. c[1] .. ": the HUD is back"); eq(asked(), "", c[1] .. ": no pause")
            if not c.now then
                frames(120)
                eq(held(), FREE, name .. ", " .. c[1] .. ": nor later"); eq(asked(), "", "never")
                eq(table.concat(G.set, " "), "+1 +2 -1 -2", c[1] .. ": the HUD once")
            end
        end
    end
    -- no frame comes any more
    opening("journal")
    for _ = 1, 31 do late() end
    eq(held(), FREE, "the game's update gives the HUD back")
    for _ = 1, 100 do late() end
    eq(asked(), "", "and asks for no pause")
    frames(30)
    eq(held(), HELD, "the frames are back: held"); eq(G.hud(), 0, "with the HUD gone")
end)

test("a game that refuses the pause, or its word on it, once the HUD is hidden: it is back, and that was that",
    function()
        for _, sig in ipairs({ Pauses.REQUEST, Pauses.OURS }) do
            local M = opening("journal")
            G.raising[sig] = true
            while held() == FADING do frame() end
            eq(held(), FREE, sig .. ": the HUD is back")
            eq(M.state.summary_at, M.state.t, sig .. ": and what counts from the end of a hold does from here")
            G.raising = {}
            frames(200)
            eq(held(), FREE, "not held again"); eq(table.concat(G.set, " "), "+1 +2 -1 -2", "the HUD once")
            eq(drawn(JOURNAL), true, "the window goes on"); eq(errors(M), "0 nil", "no error")
            press(F7)
            frames(30)
            press(F7)
            frames(30)
            eq(held(), HELD, "closed and opened again: held")
        end
    end)

test("a HUD that would come and go stays: somebody else twice there before the pause, and it is not hidden again",
    function()
        for _, how in ipairs({ "a menu", "no manager as it would come" }) do
            local M = world()
            frames(3)
            press(F8)
            for i = 1, 2 do
                eq(G.hidden(), "1 2", how .. ": hidden, time " .. i)
                if how == "a menu" then
                    frames(5)
                    G.menu(true)
                    frames(3)
                    eq(held(), FREE, how .. ": the HUD is back")
                    G.menu(false)
                else
                    frames(10)
                    G.gone("app.PauseManager")
                    while G.hidden() ~= "" do frame() end
                    G.back("app.PauseManager")
                    eq(M.state.summary_at, M.state.t, how .. ": what counts from the end of a hold does from here")
                end
                frames(2)
            end
            for _ = 1, 100 do
                eq(held(), FREE, how .. ": not hidden again")
                frame()
            end
            eq(drawn(SETTINGS), true, how .. ": the window goes on"); eq(asked(), "", how .. ": never a pause")
            press(F8)
            frames(30)
            press(F8)
            frames(30)
            eq(held(), HELD, how .. ": closed and opened again: held"); eq(errors(M), "0 nil", "no error")
        end
    end)

test("after an error the window goes on without a pause; the next one opened has it again", function()
    local M = open("journal")
    local header = mod("journal").header
    mod("journal").header = function() error("boom") end
    press(RIGHT)
    mod("journal").header = header
    press(RIGHT)
    frames(60)
    eq(drawn(JOURNAL), true, "the journal is there"); eq(held(), FREE, "without a pause")
    press(F8)
    frames(60)
    eq(drawn(SETTINGS), true, "from it to the settings"); eq(held(), FREE, "without one too")
    press(F8)
    frames(30)
    press(F7)
    frames(30)
    eq(held(), HELD, "closed and opened again: held"); eq(asked(), "+ - +", "asked for anew")
    eq(M.info().errors, 1, "one error")
end)

test("a menu of the game over a window: it waits unseen, and has its pause again when that is over", function()
    local M = open("settings")
    for _ = 1, 3 do
        G.menu(true)
        frames(60)
        eq(held(), FREE, "given back"); eq(drawn(SETTINGS), false, "not over a menu")
        G.menu(false)
        frames(60)
        eq(drawn(SETTINGS), true, "the window is back"); eq(held(), HELD, "and the pause")
    end
    press(F8)
    frames(30)
    eq(held(), FREE, "and it goes"); eq(asked(), "+ - + - + - + -", "each once"); eq(errors(M), "0 nil", "no error")
end)

test("a window that was open without the player there has no pause until it is closed: a load goes on under it",
    function()
        for _, name in ipairs({ "journal", "settings" }) do
            local key, title = name == "journal" and F7 or F8, name == "journal" and JOURNAL or SETTINGS
            for _, where in ipairs({ "at the title", "in the world" }) do
                local M, player
                if where == "at the title" then
                    M = world()
                    player, W.player = W.player, nil
                    frames(3)
                    press(key)
                else
                    M = open(name)
                    player, W.player = W.player, nil
                end
                frames(60)
                W.player = player
                local before = asked()
                for _ = 1, 120 do
                    frame()
                    eq(held(), FREE, name .. ", " .. where .. ": the game goes on as he comes")
                end
                eq(drawn(title), true, "the window is there"); eq(asked(), before, "never asked for")
                press(key)
                frames(30)
                press(key)
                frames(30)
                eq(held(), HELD, "closed and opened again: held"); eq(errors(M), "0 nil", "no error")
            end
        end
    end)

-- What the game's records say beside a window: `on` before it opens, or `later`, while it is there.
local RECORDS = {
    { "a record that holds a pause though none is counted", on = function() G.stray = 1 end, held = true },
    { "one that comes later", later = function() G.stray = 1 end, short = 1 },
    { "one that goes", on = function() G.stray = 2 end, later = function() G.stray = 1 end, held = true },
    { "the mod's own twice", on = function() G.twice = true end, short = 2 },
    { "no word on whose a pause is", on = function() G.raising[Pauses.OURS] = true end, short = 0 },
    { "no word on it any more", later = function() G.raising[Pauses.OURS] = true end, held = true },
    { "no word on whether there is one", later = function() G.raising[PAUSED] = true end, held = true },
    { "requests carried out later", on = function() G.lag, G.late = 6, true end, held = true },
}

test("whatever the game says of its pauses, the mod's does not come and go: held on, or not asked for any more",
    function()
        for _, name in ipairs({ "journal", "settings" }) do
            for _, c in ipairs(RECORDS) do
                local what = name .. ", " .. c[1]
                local key, title = name == "journal" and F7 or F8, name == "journal" and JOURNAL or SETTINGS
                local M = world()
                frames(20)
                if c.on then c.on() end
                press(key)
                frames(40)
                if c.later then c.later() end
                frames(200)
                if c.held then
                    eq(held(), HELD, what .. ": held"); eq(asked(), "+", what .. ": asked for once")
                elseif c.short ~= 1 then
                    eq(held(), FREE, what .. ": the game goes on")
                    eq(asked(), c.short == 2 and "+ - + -" or "", what .. ": and not asked again and again")
                end
                eq(#G.asked <= 4, true, what .. ": " .. asked())
                for _ = 1, 60 do
                    local n = #G.asked
                    frame()
                    eq(#G.asked, n, what .. ": nothing asked for"); eq(drawn(title), true, what .. ": always seen")
                end
                -- the game's own menu, where it can be told
                if c.held and not next(G.raising) then
                    G.menu(true)
                    frames(3)
                    eq(held(), FREE, what .. ": a menu is seen"); eq(drawn(title), false, what .. ": over it nothing")
                    G.menu(false)
                    frames(40)
                    eq(held(), HELD, what .. ": and gone")
                end
                press(key)
                frames(60)
                eq(held(), FREE, what .. ": closed, the game goes on"); eq(G.below, nil, what .. ": none too many")
                eq(errors(M), "0 nil", what .. ": no error")
            end
        end
    end)

test("the look lost under a window by another part's error: it goes on in the old one, without a pause", function()
    local M = open("settings", { native = true })
    local overlay = mod("ui/overlay")
    local draw = overlay.draw
    overlay.draw = function() return {}, "boom" end
    frame()
    overlay.draw = draw
    for _ = 1, 120 do
        frame()
        eq(held(), FREE, "the game goes on")
    end
    eq(M.info().renderer.state, "failed", "the game's look failed"); eq(drawn(SETTINGS), true, "the window goes on")
    eq(asked(), "+ -", "never asked for again")
    press(F8)
    frames(30)
    press(F8)
    frames(30)
    eq(held(), HELD, "opened again: held")
end)

test("\"Drawn by\" switched in the open settings: the window comes in the other look, held, both ways", function()
    local M = open("settings", { native = true })
    M.state.settings:set("renderer", "imgui")
    frames(60)
    eq(mod("ui/gfx").native(), false, "REFramework draws it"); eq(held(), HELD, "held"); eq(asked(), "+", "all along")
    M.state.settings:set("renderer", "native")
    frames(400)
    eq(mod("ui/gfx").native(), true, "the game draws it"); eq(M.info().renderer.state, "ready", "ready")
    eq(held(), HELD, "held"); eq(asked(), "+ - +", "but for the moment it was not there to be seen")
    press(F8)
    frames(40)
    eq(held(), FREE, "closed: the game goes on"); eq(G.below, nil, "none too many"); eq(errors(M), "0 nil", "no error")
end)

test("an error in the holding itself: the game's update gives the pause back, and it does not come again", function()
    -- before anything is decided; as the pause is waiting for a button
    for _, c in ipairs({ { "game/hold", "tend" }, { "main/pad_keys", "up" } }) do
        open("journal")
        mod(c[1])[c[2]] = function() error("boom") end
        if c[2] == "up" then pad(CANCEL) end
        frames(45)
        eq(held(), FREE, c[2] .. ": given back")
        frames(200)
        eq(asked(), "+ -", c[2] .. ": once")
    end
    -- as the game begins to be held
    local M = world()
    frames(3)
    M.state.numbers.clear = function() error("boom") end
    press(F8)
    frames(200)
    eq(held(), FREE, "given back"); eq(table.concat(G.set, " "), "+1 +2 -1 -2", "the HUD once")
    eq(asked(), "", "no pause came"); eq(drawn(SETTINGS), true, "the window goes on")
end)

test("a scene change with the player there leaves the window and its pause; the managers may be new ones", function()
    local M = open("journal")
    R.fire(R.hook_of("app.GuiManager", "OnChangeSceneType"), { R.CTX, R.null_slot(), R.int_slot(3) }, nil)
    frames(5)
    eq(held(), HELD, "held")
    G.renew()
    frames(60)
    press(F7)
    frames(60)
    eq(held(), FREE, "nothing is left"); eq(G.below, nil, "nothing given back that was not there")
    eq(errors(M), "0 nil", "no error")
end)

test("no frame comes any more: the game's own update gives the pause back, and a frame takes it again", function()
    for _, native in ipairs({ false, true }) do
        local M = open("journal", { native = native })
        for _ = 1, 25 do late() end
        eq(held(), HELD, "a short hitch")
        for _ = 1, 10 do late() end
        eq(held(), FREE, "given back")
        for _ = 1, 100 do late() end
        eq(asked(), "+ -", "once")
        frames(20)
        eq(held(), HELD, "the frames are back"); eq(errors(M), "0 nil", "no error")
    end
    -- what the game did not take back is tried again there as well
    open("journal")
    G.raising[Pauses.REQUEST] = true
    for _ = 1, 60 do late() end
    eq(G.ours(), 1, "not taken back")
    G.raising = {}
    for _ = 1, 30 do late() end
    eq(G.ours(), 0, "then")
end)

test("the frame callback of the mod raises before anything: the pause goes", function()
    local M = open("journal")
    M.on_frame = function() error("boom") end
    frames(40)
    eq(held(), FREE, "given back by the game's update")
end)

test("a script reset gives it back though nothing else works, and what is left all the same goes at the next load",
    function()
        local M = open("journal", { native = true })
        mod("ui/gfx").on_reset = function() error("boom") end
        for _, fn in ipairs(W.resets) do fn() end
        eq(held(), FREE, "given back before the rest")
        -- a reset that told nobody
        M = open("journal")
        new_state()
        callbacks()
        DD2DM = { clock = function() return W.t end }
        W.on_frame = nil
        re.on_frame = function(fn) W.on_frame = fn end      -- the old state's callback is gone with it
        M = dofile(ENTRY)
        eq(M.state.journal.open, false, "the journal is not open any more"); eq(held(), HELD, "the pause is")
        frames(12)
        eq(held(), FREE, "given back in the first frames")
        frames(60)
        eq(asked(), "+ -", "once"); eq(errors(M), "0 nil", "no error")
        -- a reset whose release the game carries out only under the next load
        for lag = 1, 8 do
            open("journal")
            G.lag, G.late = lag, true
            for _, fn in ipairs(W.resets) do fn() end
            new_state()
            callbacks()
            DD2DM = { clock = function() return W.t end }
            re.on_frame = function(fn) W.on_frame = fn end
            M = dofile(ENTRY)
            frames(60)
            eq(asked(), "+ -", "once at a lag of " .. lag); eq(G.below, nil, "none too many")
            eq(held(), FREE, "and it is gone"); eq(errors(M), "0 nil", "no error")
        end
    end)

test("the mod's file loaded again in the same Lua state: the window and its one pause go on", function()
    open("journal")
    local M = dofile(ENTRY)
    frames(60)
    eq(drawn(JOURNAL), true, "the journal"); eq(held(), HELD, "held"); eq(asked(), "+", "the same pause")
    press(F7)
    frames(60)
    eq(held(), FREE, "and it goes"); eq(errors(M), "0 nil", "no error")
end)

test("never asked for over a menu of the game or without the player; the windows open without it", function()
    local M = world()
    frames(3)
    G.menu(true)
    press(F7)
    frames(20)
    eq(M.state.journal.open, false, "nothing opens over a menu")
    G.menu(false)
    W.player = nil
    frames(5)
    press(F7)
    frames(60)
    eq(drawn(JOURNAL), true, "at the title the journal opens as ever"); eq(asked(), "", "without a pause")
    pad(CANCEL)
    frames(20)
    eq(drawn(JOURNAL), false, "and closes")
    -- a game that has no such pause, and one whose call raises
    M = world({ pauses = false })
    frames(3)
    press(F7)
    frames(60)
    eq(drawn(JOURNAL), true, "a game without it"); eq(errors(M), "0 nil", "no error")
    M = world()
    frames(3)
    G.raising[Pauses.REQUEST] = true
    press(F7)
    frames(200)
    eq(drawn(JOURNAL), true, "one that raises"); eq(held(), FREE, "nothing held"); eq(errors(M), "0 nil", "no error")
end)

test("in the game's look: held only while its screen is ready to be seen, given back when that is lost", function()
    local M = world({ native = true })
    E.ready["Gui/ui01/Common/Dummy.gui"] = false
    frames(3)
    press(F7)
    for _ = 1, 60 do
        frame()
        eq(asked(), "", "its screen is not there yet: no pause")
    end
    E.ready["Gui/ui01/Common/Dummy.gui"] = nil
    for _ = 1, 200 do frame() end
    eq(M.info().renderer.state, "ready", "ready"); eq(held(), HELD, "seen: held")
    -- the game destroys the screen (another world): not held until it is back
    for _, go in ipairs(E.live()) do E.kill(go) end
    frames(3)
    eq(held(), FREE, "gone: the game goes on")
    for _ = 1, 300 do frame() end
    eq(held(), HELD, "back: held again")
    -- the look fails for good: imgui draws the journal, without a pause
    mod("native/canvas").apply = function() error("boom") end
    press(RIGHT)
    frames(5)
    eq(M.info().renderer.state, "failed", "failed")
    eq(held(), FREE, "given back")
    frames(60)
    eq(drawn(JOURNAL), true, "the journal goes on"); eq(held(), FREE, "without a pause")
    press(F7)
    frames(30)
    press(F7)
    frames(30)
    eq(held(), HELD, "opened again in the old look: held")
end)

-- The world's time ----------------------------------------------------------------------------------

test("reading the journal in the middle of a fight: its time, its end after quiet and its DPS stand still", function()
    for _, by in ipairs({ "the mod", "a menu" }) do
        local M = world()
        frames(3)
        local fight_from = M.state.t
        blow(1000)
        for _ = 1, 40 do frame(0.1) end          -- 4 s of a fight without the battle mode
        local fight = M.state.fight
        eq(fight ~= nil, true, "the fight")
        if by == "the mod" then press(F7) else G.menu(true) end
        for _ = 1, 300 do frame(0.1) end         -- 30 s
        eq(M.state.fight, fight, by .. ": still open after 30 s of reading")
        local till = by == "the mod" and 0.3 or 0         -- it goes on until the HUD is gone
        near(M.state.t - fight_from, 4 + till, 0.2, by .. ": the world stood")
        near(M.state.now - fight_from, 34, 0.3, by .. ": the clock did not")
        if by == "the mod" then press(F7) else G.menu(false) end
        for _ = 1, 20 do frame(0.1) end
        blow(1000)
        for _ = 1, 105 do frame(0.1) end
        eq(M.state.fight, nil, by .. ": over 10 s after the last blow")
        local snap = M.state.history:get(1)
        near(snap.duration, 6 + till, 0.3, by .. ": 6 s of fighting, none of reading")
        eq(errors(M), "0 nil", "no error")
    end
end)

-- A battle: the mode, a blow of 1000 after 1 s, its end 1 s later, and `after` s more -> the mod, when it was seen to
-- start and to end in the world's time.
local function battle(M, after)
    W.mode = 2
    frame()
    local from = M.state.t
    for _ = 1, 10 do frame(0.1) end
    blow(1000)
    for _ = 1, 10 do frame(0.1) end
    W.mode = 0
    frame()
    local to = M.state.t
    for _ = 1, after * 10 do frame(0.1) end
    return from, to
end

local function dealt(snap)
    local sum = 0
    for _, s in pairs(snap.actors) do sum = sum + s.dealt end
    return sum
end

test("the journal opened right after a battle has that fight, as it is kept when nothing comes back", function()
    for _, by in ipairs({ "its key", "the settings and its key", "the settings' back" }) do
        local M = world({ settings = { history_file = true } })
        frames(3)
        local from, to = battle(M, 1)
        eq(M.state.history:count(), 0, "the clock still waits")
        if by ~= "its key" then
            press(F8)
            frames(30)
        end
        press(F7)
        frames(30)
        eq(M.state.history:count(), 1, by .. ": the fight is there"); eq(M.state.journal.index, 1, "shown")
        eq(M.state.journal.model.header.time ~= nil, true, "in the window")
        local seen = M.state.history:get(1)
        near(seen.duration, to - from, 1e-6, "with its end"); eq(dealt(seen), 1000, "and all of its damage")
        eq(seen.detail ~= nil, true, "and the journal's detail")
        if by == "the settings' back" then
            pad(B.triangle)
            frames(30)
            pad(CANCEL)
            frames(30)
        end
        -- opened again within the wait: the same one
        press(F7)
        frames(30)
        press(F7)
        frames(300)
        eq(M.state.history:count(), 1, "still one"); eq(M.state.mode, "live", "not at its end yet: the world stands")
        press(F7)
        for _ = 1, 40 do frame(0.1) end
        eq(M.state.fight, nil, "over"); eq(M.state.mode, "summary", "the summary")
        eq(M.state.history:count(), 1, "kept once")
        local kept = M.state.history:get(1)
        near(kept.duration, to - from, 1e-6, "as long"); eq(dealt(kept), 1000, "the same damage")
        eq(R.files[HISTORY_FILE] ~= nil or R.json_files["DD2DamageMeter/history.json"] ~= nil, true,
            "written")
        eq(errors(M), "0 nil", "no error")
    end
end)

test("a battle that comes back after the journal goes on as the fight in it, exactly as without the journal", function()
    -- how it comes back within the 3 s, and how many fights there are then
    local BACK = {
        { "the battle", function() W.mode = 2 end, 1 },
        { "a blow on the same enemy", function() blow(500) end, 1 },
        { "a blow on another enemy", function() blow(500, W.other) end, 2 },
    }
    for _, c in ipairs(BACK) do
        for _, journal in ipairs({ false, true }) do
            local M = world()
            W.other = char("ch221000_00_16", { name = "Harpy", id = 221000, hostile = true, hp = 100000 })
            frames(3)
            local what = c[1] .. (journal and ", the journal between" or "")
            local from, to = battle(M, 1)
            local fight = M.state.fight
            if journal then
                press(F7)
                frames(120)
                eq(M.state.history:count(), 1, what .. ": in the journal")
                press(F7)
                frames(12)
            end
            c[2]()
            frame()
            eq(M.state.fight == fight, c[3] == 1, what .. ": the same fight goes on, or another")
            W.mode = 2
            for _ = 1, 10 do frame(0.1) end
            if c[3] == 1 then
                near(fight:snapshot(M.state.t).duration, M.state.t - from, 1e-6, what .. ": its time goes on")
            end
            blow(500, c[3] == 2 and W.other or nil)
            W.mode = 0
            frame()
            local last = M.state.t
            for _ = 1, 40 do frame(0.1) end
            local H = M.state.history
            eq(H:count(), c[3], what .. ": the fights")
            local total = 0
            for i = 1, H:count() do total = total + dealt(H:get(i)) end
            eq(total, c[2] == BACK[1][2] and 1500 or 2000, what .. ": every blow once")
            near(H:get(c[3]).duration, (c[3] == 1 and last or to) - from, 1e-6, what .. ": its time")
            eq(M.state.journal.index <= H:count(), true, "the journal's place"); eq(errors(M), "0 nil", "no error")
        end
    end
end)

test("a fight whose end waits while it might still be the one before: its own in the journal, and kept once", function()
    local M = world()
    frames(3)
    battle(M, 5)
    eq(M.state.history:count(), 1, "the first one, its enemy alive")
    W.mode = 2
    frame()
    blow(10, W.player, W.goblin)
    frame(0.1)
    eq(M.state.returning ~= nil, true, "no blow of the party's yet")
    W.mode = 0
    frame()
    press(F7)
    frames(30)
    eq(M.state.history:count(), 2, "both in the journal")
    press(F7)
    frames(12)
    W.mode = 2
    frame()
    blow(500)
    W.mode = 0
    for _ = 1, 40 do frame(0.1) end
    eq(M.state.history:count(), 2, "still two"); eq(dealt(M.state.history:get(2)), 1000, "the first as it was")
    eq(errors(M), "0 nil", "no error")
end)

test("a battle without a blow does not come into the journal; a fight of blows alone comes after its 10 s", function()
    local M = world()
    frames(3)
    W.mode = 2
    frames(30)
    W.mode = 0
    frame()
    press(F7)
    frames(30)
    eq(M.state.history:count(), 0, "nothing to show")
    press(F7)
    for _ = 1, 40 do frame(0.1) end
    eq(M.state.history:count(), 0, "nor kept")
    blow(1000)
    for _ = 1, 50 do frame(0.1) end
    press(F7)
    frames(60)
    eq(M.state.history:count(), 0, "5 s after the blow: it goes on")
    press(F7)
    for _ = 1, 60 do frame(0.1) end
    eq(M.state.history:count(), 1, "10 s after it: kept"); eq(errors(M), "0 nil", "no error")
end)

test("what does not go by the world's time goes on in every pause: a menu's and the mod's", function()
    for _, by in ipairs({ "a menu", "the settings" }) do
        local M = world({ settings = { language = "auto" } })
        local looks = 0
        R.type("via.gui.GUI")
        local scene = R.object("via.Scene", {}, { [SCENE] = function()
            looks = looks + 1
            local arr = R.object("via.gui.GUI[]")
            arr.items = {}
            return arr
        end })
        R.method("via.SceneManager", "get_CurrentScene", function() return scene end, STATIC)
        R.native("via.SceneManager", R.object("via.SceneManager"))
        frames(3)
        if by == "a menu" then G.menu(true) else press(F8) end
        frames(30)
        local stood = M.state.t
        -- the panel of hidden stats looks for the item and equipment screens: they are open in a menu's pause
        looks = 0
        frames(180)
        eq(looks >= 5 and looks <= 7, true, by .. ": looked for every 0.5 s: " .. looks .. " times in 3 s")
        -- the party's names
        local reads = #R.calls_of("getName(app.Character)")
        frames(180)
        eq(#R.calls_of("getName(app.Character)") - reads >= 3, true, by .. ": the party is read every second")
        -- the language chosen in the game's own menu
        mod("game/names_game").language = function() return "ru" end
        frames(150)
        eq(M.info().language, "ru", by .. ": the game's language is followed")
        -- a change in the window or in REFramework's menu is saved while either is open
        ui.drawing_ui = by == "a menu"
        frames(10)
        M.state.settings:set("damage_numbers_size", 1.3)
        frames(330)
        eq((R.json_files[SETTINGS_FILE] or {}).damage_numbers_size, 1.3, by .. ": saved after 5 s")
        ui.drawing_ui = false
        eq(M.state.t, stood, by .. ": the world stood"); eq(errors(M), "0 nil", "no error")
    end
end)

test("the summary's time to hide counts from the window's end, and stands while it is open", function()
    local M = world({ settings = { summary_autohide = 5 } })
    frames(3)
    blow(1000)
    for _ = 1, 105 do frame(0.1) end
    eq(M.state.mode, "summary", "the summary"); eq(M.state.hidden, false, "shown")
    press(F7)
    for _ = 1, 200 do frame(0.1) end
    press(F7)
    for _ = 1, 45 do frame(0.1) end
    eq(M.state.hidden, false, "4.5 s after the journal")
    for _ = 1, 10 do frame(0.1) end
    eq(M.state.hidden, true, "5 s after it")
end)

test("beside the settings the meter goes on, the numbers in the world do not, the debug collector neither", function()
    local M = world({ settings = { damage_numbers = true } })
    frames(3)
    blow(1000)
    frames(30)
    M.state.numbers:add({ t = M.state.t, point = { x = 0, y = 0, z = 0 }, attacker = { kind = "player", key = 1 },
        victim = { key = 2 } }, 10, M.state.t, function() end)
    press(F8)
    frames(20)
    eq(held(), HELD, "held"); eq(drawn(OVERLAY) and drawn(SETTINGS), true, "both windows")
    eq(mod("main/debug_log").collecting(), false, "the collector waits")
    local read = 0
    mod("game/gauges").boss = function() read = read + 1 end
    frames(20)
    eq(read, 0, "the bars are not read")
    -- nor where a blow lands that comes all the same: no number is to be made of it
    local points = 0
    local point = { x = 1, y = 2, z = 3 }
    local place = setmetatable({}, { __index = function(_, k)
        points = points + 1
        return point[k]
    end })
    blow(1000, nil, nil, place)
    frame()
    eq(points, 0, "its place is not read"); eq(#M.state.numbers.items, 0, "no number")
    press(F8)
    frames(20)
    eq(read > 0, true, "read again after it"); eq(mod("main/debug_log").collecting(), true, "and it goes on")
    blow(1000, nil, nil, place)
    eq(#M.state.numbers.items, 1, "and a blow has its number")
end)

-- The fade ------------------------------------------------------------------------------------------

-- How strong the window's ground is drawn, 0..1 (imgui: its panel); nil when it is not there.
local function strength(name)
    if not drawn(name) then return nil end
    local full = mod("ui/kit").COLORS.panel >> 24
    for _, c in ipairs(ui.calls_of("add_rect_filled")) do
        if c.layer == "background" and c.col & 0xFFFFFF == mod("ui/kit").COLORS.panel & 0xFFFFFF then
            return (c.col >> 24) / full
        end
    end
    return 0
end

test("a window comes in 10/60 s and goes in as long; the game stands until it is gone", function()
    for _, c in ipairs({ { F7, JOURNAL }, { F8, SETTINGS } }) do
        world()
        frames(3)
        ui.keys_down[c[1]] = true
        for i = 1, 14 do
            frame()
            near(strength(c[2]), math.min(1, i / 10), 0.01, "coming, frame " .. i)
            eq(G.hidden(), "1 2", "the HUD hidden from the first frame on")
        end
        frames(6)
        eq(held(), HELD, "and the game paused")
        ui.keys_down[c[1]] = nil
        frame()
        ui.keys_down[c[1]] = true
        for i = 1, 9 do
            frame()
            near(strength(c[2]), 1 - i / 10, 0.01, "going, frame " .. i); eq(held(), HELD, "still held")
        end
        frames(2)
        eq(drawn(c[2]), false, "gone"); eq(held(), FREE, "and the game goes on")
    end
end)

test("from the journal to the settings and back the old one goes first; one that comes back turns round", function()
    local M = open("journal")
    ui.keys_down[F8] = true
    local order = {}
    for _ = 1, 22 do
        frame()
        local name = drawn(JOURNAL) and "journal" or drawn(SETTINGS) and "settings" or "none"
        eq(drawn(JOURNAL) and drawn(SETTINGS), false, "never both"); eq(held(), HELD, "held all the time")
        if order[#order] ~= name then order[#order + 1] = name end
    end
    eq(table.concat(order, " "), "journal settings", "no frame without one"); eq(asked(), "+", "one pause")
    ui.keys_down[F8] = nil
    frame()
    press(F8)
    frames(2)
    local low = strength(SETTINGS)
    eq(low < 0.8, true, "going")
    ui.keys_down[F8] = true
    frame()
    eq(strength(SETTINGS) > low, true, "pressed again: it comes back from there")
    frames(12)
    near(strength(SETTINGS), 1, 0.01, "whole"); eq(errors(M), "0 nil", "no error")
end)

test("a window that is going takes no keys, buttons or clicks", function()
    local M = open("settings")
    local before = choice()
    ui.drawing_ui = true
    press(F8)
    ui.keys_down[DOWN], G.buttons = true, B.down
    ui.press("dd2dm_spage:keys")
    frame()
    eq(drawn(SETTINGS), true, "still there"); eq(choice(), before, "no move")
    M = open("journal")
    local tab = M.state.journal.tab
    ui.drawing_ui = true
    press(F7)
    ui.keys_down[RIGHT], G.buttons = true, B.r1
    ui.press("jtab:skills")
    frame()
    eq(drawn(JOURNAL), true, "still there"); eq(M.state.journal.tab, tab, "the same tab")
    -- nor does one that is not to be seen yet take a key of its own; the pad's buttons that close it work already
    M = open("journal")
    press(F8)
    press(DOWN)
    eq(drawn(JOURNAL), true, "the journal is going"); eq(choice(), "pages: general", "nothing moved")
    chord()
    eq(M.state.settings_window.open, false, "closed before it was seen")
    press(F8)
    frames(20)
    press(DOWN)
    eq(choice(), "pages: meter", "now it does")
end)

test("in the game's look every piece of the window fades, the meter beside it does not", function()
    local M = open("settings", { native = true })
    press(F8)
    frames(30)
    blow(1000)
    for _ = 1, 110 do frame(0.1) end
    local canvas
    for i = 1, 60 do
        local name, v = debug.getupvalue(mod("ui/gfx").fade, i)
        if name == nil then break end
        if name == "canvas" then canvas = v end
    end
    -- each piece shown: whether it is the window's (drawn after the meter's), and how strong it is
    local function pieces(meter)
        local list = {}
        for _, layer in ipairs({ "back", "window" }) do
            local buf = canvas.shown[layer]
            for i = 1, buf.n do
                local c = buf[i]
                local flat = c.kind == "soft" or c.kind == "select" or c.kind == "gauge"
                local strong = flat and c.alpha or ((c.from or c.color) >> 24) / 255
                list[#list + 1] = { meter == nil or i > meter[layer], strong }
            end
        end
        return list
    end
    local meter = { back = canvas.shown.back.n, window = canvas.shown.window.n }
    press(F8)
    frames(30)
    local whole, seen = pieces(meter), { [true] = 0, [false] = 0 }
    ui.keys_down[F8] = true
    frames(4)
    local weak = pieces(meter)
    eq(#weak, #whole, "the same pieces")
    for i, piece in ipairs(whole) do
        seen[piece[1]] = seen[piece[1]] + 1
        near(weak[i][2], piece[2] * (piece[1] and 0.6 or 1), 0.01, "piece " .. i)
    end
    eq(seen[true] > 20 and seen[false] > 5, true, "both are there: " .. T.str(seen))
    eq(errors(M), "0 nil", "no error")
end)

-- The gamepad ---------------------------------------------------------------------------------------

test("the journal and the settings by the gamepad alone, with its signs; a key brings the keyboard's back", function()
    local M = world({ native = true })
    frames(120)
    chord()
    frames(20)
    eq(M.state.journal.open, true, "L1 + R3 opens it"); eq(held(), HELD, "held")
    local function signs()
        local list = {}
        for _, go in ipairs(E.live("HiddenNumbers.gui")) do
            for _, el in ipairs(go.gui and go.gui.view.children or {}) do
                local tag = el.class == "Text" and el.props.Visible ~= false
                    and tostring(el.props.Message):match("<ICON ([%w_]+)>")
                if tag then list[#list + 1] = tag end
            end
        end
        table.sort(list)
        return table.concat(list, " ")
    end
    eq(signs(), "LT_T_PS POV_UD_PS RT_T_PS R_R_PS R_U_PS", "the pad's signs")
    local tab = M.state.journal.tab
    pad(B.r1)
    eq(M.state.journal.tab ~= tab, true, "R1: the next tab")
    press(DOWN)
    eq(signs():find("LT_T", 1, true), nil, "a key: the keyboard's"); eq(signs():find("KEY_", 1, true) ~= nil or
        signs() == "", true, "signs")
    pad(B.triangle)
    frames(20)
    eq(M.state.settings_window.open, true, "triangle: the settings"); eq(M.state.journal.open, false, "alone")
    eq(M.state.settings_window.from_journal, true, "from the journal")
    pad(B.down)
    eq(choice(), "pages: meter", "the D-pad moves")
    pad(CANCEL)
    frames(20)
    eq(M.state.journal.open and M.state.journal.tab ~= tab, true, "cancel: back in the journal as it was")
    eq(held(), HELD, "held all the way"); eq(asked(), "+", "with one pause")
    pad(B.triangle)
    frames(20)
    chord()
    frames(20)
    eq(M.state.settings_window.open or M.state.journal.open, false, "L1 + R3 closes all")
    eq(held(), FREE, "and the game goes on"); eq(errors(M), "0 nil", "no error")
end)

test("the signs follow what opened the window: its key the keyboard's, the gamepad the gamepad's", function()
    local M = world()
    frames(3)
    for _, key in ipairs({ F7, F8 }) do
        chord()
        frames(20)
        eq(M.state.pad.used, true, "opened with the gamepad")
        eq(M.state.journal.open, true, "the journal")
        chord()
        frames(20)
        press(key)
        frames(20)
        eq(M.state.pad.used, false, "opened with a key"); eq(mod("main/pad_keys").sign(key), nil, "its own sign")
        press(key)
        frames(20)
    end
    eq(errors(M), "0 nil", "no error")
end)

test("L1 + R3 closes the journal on the tab it had, also for the next time", function()
    local M = open("journal")
    M.state.journal.tab, M.state.journal.dirty = "skills", true
    frame()
    G.buttons = B.l1
    frames(3)
    eq(M.state.journal.tab, "enemies", "L1 alone: the tab before")
    pad(B.l1 | B.r3)
    eq(M.state.journal.open, false, "closed"); eq(M.state.journal.tab, "skills", "its tab")
    frames(20)
    press(F7)
    frames(20)
    eq(M.state.journal.tab, "skills", "opened again on it"); eq(errors(M), "0 nil", "no error")
end)

test("the touchpad is the game's: it opens the map, no window of the mod's, and closes none", function()
    local M = world()
    frames(3)
    pad(B.touch)
    eq(M.state.journal.open or M.state.settings_window.open, false, "no window")
    G.menu(true)
    frames(30)
    pad(B.touch)
    G.menu(false)
    frames(30)
    eq(M.state.journal.open or M.state.settings_window.open, false, "nor one after the map")
    eq(M.state.window.shown, nil, "nothing drawn"); eq(held(), FREE, "nothing held"); eq(asked(), "", "or asked for")
    eq(errors(M), "0 nil", "no error")
    for name, title in pairs({ journal = JOURNAL, settings = SETTINGS }) do
        M = open(name)
        pad(B.touch)
        frames(30)
        eq(drawn(title), true, name .. ": it stays"); eq(held(), HELD, name .. ": held as before")
        eq(asked(), "+", name .. ": once"); eq(errors(M), "0 nil", "no error")
    end
end)

test("a button of the D-pad held while cancel leads back to the journal moves nothing there", function()
    local M = open("journal")
    M.state.journal.tab, M.state.journal.dirty = "skills", true
    pad(B.triangle)
    frames(20)
    G.buttons = B.left
    frames(5)
    G.buttons = B.left | CANCEL
    frame()
    G.buttons = B.left
    eq(M.state.journal.open, true, "back in the journal")
    frames(120)
    eq(M.state.journal.tab, "skills", "the same tab 2 s later")
    G.buttons = 0
    frame()
    pad(B.left)
    eq(M.state.journal.tab, "enemies", "pressed anew it moves"); eq(errors(M), "0 nil", "no error")
end)

test("the gamepad opens nothing in a menu, at the title or with the journal off", function()
    local M = world()
    frames(3)
    G.menu(true)
    frames(3)
    chord()
    eq(M.state.journal.open, false, "in a menu")
    eq(#R.calls_of("get_Button") <= 4, true, "where it is not even read")
    G.menu(false)
    frames(3)
    W.player = nil
    frames(3)
    chord()
    eq(M.state.journal.open, false, "at the title")
    M = world({ settings = { journal = false } })
    frames(3)
    chord()
    eq(M.state.journal.open, false, "with the journal off")
    M = world({ settings = { pad_open = "off" } })
    frames(3)
    chord()
    eq(M.state.journal.open, false, "switched off")
    M = world()
    frames(3)
    chord()
    eq(M.state.journal.open, true, "else it does")
end)

-- The campfire's choice of meat in the scene, drawn at the step W.flow (a function is asked); the looks through the
-- scene are counted in W.looks.
local function campfire(flow)
    W.flow, W.looks = flow, 0
    R.type("via.gui.GUI")
    R.type("app.ui041901")
    local comp = R.object("app.ui041901", {})
    setmetatable(comp.fields, { __index = function(_, k)
        if k ~= "FlowNow" then return nil end
        if type(W.flow) == "function" then return W.flow() end
        return W.flow
    end })
    local go = R.object("via.GameObject", {}, { get_Name = function() return "ui041901" end,
        get_DrawSelf = function() return true end, ["getComponent(System.Type)"] = function() return comp end })
    local gui = R.object("via.gui.GUI", {}, { get_GameObject = function() return go end })
    local scene = R.object("via.Scene", {}, { [SCENE] = function()
        W.looks = W.looks + 1
        if W.flow == nil then error("Invoke threw an exception") end
        return R.array({ gui }, "via.gui.GUI[]")
    end })
    R.method("via.SceneManager", "get_CurrentScene", function() return scene end, STATIC)
    R.native("via.SceneManager", R.object("via.SceneManager"))
end

local ALL_OFF = { hidden_augments = false, hidden_rings = false, hidden_gear = false, hidden_food = false,
    hidden_camp = false, enemy_hp_numbers = "off", boss_hp_numbers = "off", player_numbers = false, enemy_info = "off" }
-- The three ways a window opens: what goes down, and the window.
local WAYS_IN = {
    { "F7", function(on) ui.keys_down[F7] = on or nil end, "journal" },
    { "F8", function(on) ui.keys_down[F8] = on or nil end, "settings" },
    { "L1 + R3", function(on) G.buttons = on and B.l1 | B.r3 or 0 end, "journal" },
}

test("over the campfire's choice of meat no window opens, by F7, F8 or L1 + R3, nor when it closes", function()
    for _, way in ipairs(WAYS_IN) do
        for _, off in ipairs({ true, false }) do
            local M = world({ settings = off and ALL_OFF or {} })
            campfire(2)
            local what = way[1] .. (off and ", every part off: " or ": ")
            local function now_open() return mod("main/windows").open() end
            frames(120)
            if off then eq(W.looks, 0, what .. "not looked for") end
            local looks = W.looks
            way[2](true)
            frame()
            eq(now_open(), nil, what .. "nothing opens")
            if off then eq(W.looks - looks, 1, what .. "one look at the press") end
            frames(30)
            eq(held(), FREE, what .. "nothing held"); eq(asked(), "", what .. "no pause asked for")
            -- the screen closes with the button still down, and it comes up
            W.flow = 6
            frames(5)
            eq(now_open(), nil, what .. "none later")
            way[2](false)
            frames(5)
            eq(now_open(), nil, what .. "nor after it")
            if off then eq(W.looks, 1, what .. "no look but that one") end
            way[2](true)
            frame()
            eq(now_open(), way[3], what .. "the next press opens it, though the screen is still drawn")
            looks = W.looks
            way[2](false)
            frames(3)
            way[2](true)
            frame()
            eq(now_open(), nil, what .. "and closes it")
            if off then eq(W.looks, looks, what .. "without a look") end
            eq(errors(M), "0 nil", what .. "no error")
        end
    end
end)

test("a campfire's screen that cannot be read keeps no window shut; without the player there is no look", function()
    for _, way in ipairs(WAYS_IN) do
        for what, flow in pairs({ ["its step"] = function() end, ["it raises"] = function() error("no field") end,
            ["the scene"] = false }) do
            local M = world({ settings = ALL_OFF })
            campfire(flow or nil)
            frames(3)
            way[2](true)
            frame()
            eq(mod("main/windows").open(), way[3], way[1] .. ", unread: " .. what)
            eq(errors(M), "0 nil", "no error")
        end
    end
    world({ settings = ALL_OFF })
    campfire(2)
    W.player = nil
    frames(3)
    press(F8)
    eq(mod("main/windows").open(), "settings", "no player there"); eq(W.looks, 0, "the scene is not read")
end)

test("the table of the sections and the page of the keys by the D-pad, confirm and cancel alone", function()
    local M = open("settings")
    local v = M.state.settings.values
    local OK = B.cross | 131072
    pad(B.down) pad(B.down)
    eq(choice(), "pages: sections", "the third page")
    pad(OK)
    eq(choice(), "rows: sections section_enemies 2", "among its rows, on the only switch of the first")
    pad(B.down)
    pad(B.left)
    eq(choice(), "rows: sections section_damage 1", "its first column")
    pad(OK)
    eq(v.live_damage, false, "flipped"); eq(v.summary_damage, true, "alone")
    pad(B.right)
    eq(choice(), "rows: sections section_damage 2", "its second")
    pad(OK)
    eq(v.summary_damage, false, "the other one")
    pad(CANCEL)
    eq(choice(), "pages: sections", "back among the pages")
    for _ = 1, 5 do pad(B.down) end
    pad(OK) pad(B.down) pad(B.down) pad(B.down)
    eq(choice(), "rows: keys pad_open", "what opens the journal on it")
    pad(B.right)
    eq(v.pad_open, "off", "changed")
    pad(B.right)
    eq(v.pad_open, "l1_r3", "and back")
    -- a key's row: no button is the new key, the press that asks for it neither
    pad(B.up)
    pad(OK)
    local Menu = mod("ui/menu")
    eq(Menu.waiting_for(), "settings_key", "waiting for a key")
    for _, bits in ipairs({ OK, B.up, B.down, B.triangle, B.l1, B.r3, B.touch }) do pad(bits) end
    chord()
    ui.keys_down[0xC3] = true                -- Windows' own code of a gamepad's button
    frame()
    ui.keys_down[0xC3] = nil
    eq(Menu.waiting_for(), "settings_key", "still"); eq(choice(), "rows: keys settings_key", "nothing moved")
    eq(table.concat(ui.texts(), " "):find("Circle", 1, true) ~= nil, true, "it says what gives it up")
    pad(CANCEL)
    eq(Menu.capturing(), false, "cancel gives it up"); eq(choice(), "rows: keys settings_key", "and that alone")
    eq(v.settings_key, F8, "the key is the same")
    pad(OK)
    press(0x41)
    eq(v.settings_key, 0x41, "a key is taken")
    pad(CANCEL) pad(CANCEL)
    frames(30)
    eq(M.state.settings_window.open, false, "cancel from the pages closes it"); eq(held(), FREE, "the game goes on")
    eq(errors(M), "0 nil", "no error")
end)

test("the keys' page shows the keyboard's signs also while the gamepad is in use; the hints show the pad's", function()
    local M = open("settings", { native = true })
    for _ = 1, 7 do pad(B.down) end
    pad(B.cross | 131072)
    frames(20)
    eq(choice(), "rows: keys toggle_key", "among the keys")
    local seen = {}
    local UI = mod("ui/settings_window")
    local draw = UI.draw
    UI.draw = function(state, settings)
        for _, vk in ipairs({ F6, F7, F8, ENTER }) do
            seen[vk] = { state.key_sign(vk), (select(2, state.key_sign(vk))), state.sign(vk) }
        end
        return draw(state, settings)
    end
    frame()
    eq(M.state.pad.used, true, "the pad is in use")
    for vk, name in pairs({ [F6] = "F6", [F7] = "F7", [F8] = "F8" }) do
        eq(seen[vk][1], mod("game/key_signs").tag(vk), name .. "'s own sign, if the game has it")
        eq(seen[vk][2], name, name .. " in letters")
    end
    eq(tostring(seen[ENTER][3]):find("R_D", 1, true) ~= nil, true, "a hint's: " .. tostring(seen[ENTER][3]))
    eq(seen[F8][4], "Circle", "and the one of Close: what closes it on the pad")
    eq(errors(M), "0 nil", "no error")
end)

test("an error in the settings' keys: the window goes on without a pause", function()
    local M = open("settings")
    mod("settings_view").act = function() error("boom") end
    press(DOWN)
    eq(drawn(SETTINGS), true, "it is there"); eq(held(), FREE, "the game goes on")
    frames(60)
    eq(held(), FREE, "and is not held again"); eq(M.info().errors, 1, "one error")
end)

test("the meter's key works as before while the game is held", function()
    local M = open("settings")
    press(F6)
    eq(M.state.hidden, true, "hidden"); eq(held(), HELD, "still held")
end)

-- The meter moved by hand ---------------------------------------------------------------------------

-- The settings open on the row that moves the meter, and the confirm on it; `frames` later the line of the keys stands
-- alone with the meter.
local function moving(o, M)
    M = M or open("settings", o)
    if not M.state.settings_window.open then press(F8) end
    local SW = M.state.settings_window
    SW.page, SW.inside, SW.rows = "meter", true, { meter = "move_meter" }
    press(ENTER)
    eq(M.state.move ~= nil, true, "it is being moved")
    frames(25)
    return M
end

-- Where the meter's window is now, "x y".
local function stands()
    local p = ui.places[OVERLAY]
    return string.format("%.0f %.0f", p.x, p.y)
end

local function kept(M) return M.state.settings.values.window_x .. " " .. M.state.settings.values.window_y end

local function hold_keys(keys, n)
    for _, vk in ipairs(keys) do ui.keys_down[vk] = true end
    frames(n)
    for _, vk in ipairs(keys) do ui.keys_down[vk] = nil end
    frame()
end

local function example() return table.concat(ui.texts(), " "):find("Example", 1, true) ~= nil end

-- The mod in a Lua state of its own, after "Reset scripts" or in a new session of the game: only the files are left.
local function start_anew()
    local text = R.files[HISTORY_FILE]
    R.json_files[HISTORY_FILE] = text and json_decode(text) or nil
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
    callbacks()
    DD2DM = { clock = function() return W.t end }
    return dofile(ENTRY)
end

-- What a fight, the journal, its session, the damage numbers and the files know.
local function known(M)
    local S = M.state
    local total = S.session:total()
    return table.concat({ tostring(S.fight), S.history:count(), total and total.session.fights or 0,
        #S.numbers.items, tostring(R.files[HISTORY_FILE]), S.mode, tostring(S.hidden),
        tostring(S.history_write_due) }, " ")
end

test("moving the meter: the settings give way, the game stays held; the arrows move it, confirm keeps it", function()
    local M = open("settings")
    local before = known(M)
    eq(drawn(OVERLAY), false, "no fight yet: nothing beside the settings")
    M.state.settings_window.page, M.state.settings_window.inside = "meter", true
    M.state.settings_window.rows = { meter = "move_meter" }
    ui.keys_down[ENTER] = true
    for i = 1, 40 do
        frame()
        if i == 3 then ui.keys_down[ENTER] = nil end
        eq(held(), HELD, "held in frame " .. i); eq(example(), true, "the example at once")
        eq(drawn(SETTINGS) and drawn(HINTS), false, "one of the two at a time")
        if i > 25 then eq(drawn(HINTS), true, "the line of the keys"); eq(drawn(SETTINGS), false, "alone") end
    end
    eq(stands(), "40 300", "where the settings have it")
    local said = table.concat(ui.texts(), " ")
    for _, word in ipairs({ "Guts", "Pawn", "Move", "Done", "Cancel", "Left", "Right", "Up", "Down" }) do
        eq(said:find(word, 1, true) ~= nil, true, word .. " in: " .. said)
    end
    -- a press is a pixel, whatever the row beside would have done with it
    press(RIGHT) press(RIGHT) press(DOWN) press(UP) press(DOWN)
    frame()
    eq(stands(), "42 301", "moved"); eq(kept(M), "40 300", "the settings know nothing yet")
    press(ENTER)
    eq(M.state.move, nil, "done"); eq(kept(M), "42 301", "kept")
    frames(25)
    eq(drawn(SETTINGS), true, "the settings again"); eq(drawn(HINTS), false, "alone")
    eq(example(), false, "no example")
    eq(choice(), "rows: meter move_meter", "on the same row"); eq(held(), HELD, "still held")
    eq(known(M), before, "nothing else knows of it")
    press(F8)
    frames(20)
    eq(held(), FREE, "closed: the game goes on"); eq(drawn(OVERLAY), false, "without a meter")
    eq(R.json_files[SETTINGS_FILE].window_x, 42, "saved"); eq(errors(M), "0 nil", "no error")
end)

test("the longer the arrows are held the faster it goes; two across, two against each other nowhere", function()
    local M = moving()
    local function at() return M.state.move.x, M.state.move.y end
    ui.keys_down[RIGHT] = true
    local last, steps = at(), {}
    for i = 1, 90 do
        frame()
        steps[i] = at() - last
        last = at()
    end
    near(steps[1], 1, 1e-9, "a pixel at once"); near(steps[10], 0, 1e-9, "a moment to let it go")
    eq(steps[20] > 0.5 and steps[20] < 5, true, "then slowly: " .. steps[20])
    for i = 20, 90 do eq(steps[i] >= steps[i - 1], true, "never slower: " .. i) end
    near(steps[90], 1300 / 60, 1e-6, "at its fastest")
    -- turned about: slowly again
    ui.keys_down[RIGHT], ui.keys_down[LEFT] = nil, true
    frame()
    near(at() - last, -1, 1e-9, "a pixel back")
    ui.keys_down[LEFT] = nil
    frames(2)
    -- two at once: as far down as right
    local x, y = at()
    hold_keys({ RIGHT, DOWN }, 40)
    local x1, y1 = at()
    eq(x1 > x + 20, true, "right"); near(x1 - x, y1 - y, 1e-9, "and down")
    hold_keys({ LEFT, RIGHT }, 40)
    near(at(), x1, 1e-9, "left and right: it stays")
    -- one that joins the other goes as fast as it
    ui.keys_down[UP] = true
    frames(60)
    ui.keys_down[LEFT] = true
    frame()
    x, y = at()
    frame()
    x1, y1 = at()
    near(x - x1, y - y1, 1e-9, "across at once")
    eq(errors(M), "0 nil", "no error")
end)

test("a larger display: a press and the speed are larger alike, a smaller one: never less than a pixel", function()
    for _, d in ipairs({ { 1280, 720, 1, 2 / 3 }, { 3840, 2160, 2, 2 }, { 5120, 1440, 4 / 3, 4 / 3 } }) do
        local M = world()
        ui.display = { x = d[1], y = d[2] }
        frames(3)
        press(F8)
        frames(20)
        moving(nil, M)
        local x = M.state.move.x
        press(RIGHT)
        near(M.state.move.x - x, d[3], 1e-9, d[1] .. ": a press")
        x = M.state.move.x
        hold_keys({ RIGHT }, 100)
        local far = M.state.move.x - x
        x = M.state.move.x
        near(far, 839 * d[4], 60 * d[4], d[1] .. ": held 1.7 s")
    end
end)

-- What ends the moving, and whether the settings are open after it. Each is done in the frame that is returned from.
local OUTS = {
    { "confirm", function() press(ENTER) end, open = true, keeps = true },
    { "back", function() press(BACK) end, open = true },
    { "the settings key", function() press(F8) end, open = true },
    { "the gamepad's cancel", function() pad(CANCEL) end, open = true },
    { "the gamepad's confirm", function() pad(B.cross | 131072) end, open = true, keeps = true },
    { "L1 + R3", function() chord() end },
    { "the journal key", function() press(F7) end, journal = true },
    { "the player's death", function() W.player.hp = 0; frame() end, open = true },
    { "a load", function() W.player, W.was = nil, W.player; frames(2); W.player = W.was end, open = true,
        refused = true },
    { "a menu of the game", function() G.menu(true); frames(3); eq(example(), false, "nothing over the menu")
        G.menu(false) end, open = true },
    { "the REFramework menu opened", function() ui.drawing_ui = true; frame() end, open = true },
    { "an error of the meter's drawing", function()
        local Overlay = mod("ui/overlay")
        local draw = Overlay.draw
        Overlay.draw = function() Overlay.draw = draw; return {}, "it broke" end
        frame()
    end, open = true, errors = true },
    { "an error of the line's drawing", function()
        local Pen = mod("ui/journal_pen")
        local width = Pen.hints_width
        Pen.hints_width = function() Pen.hints_width = width; error("it broke") end
        frame()
    end, open = true, errors = true, refused = true },
    { "the mod's file loaded again", function() dofile(ENTRY); frame() end, open = true },
}

test("whatever ends the moving: the meter where it belongs, no example, the keys and the game as they were", function()
    for _, native in ipairs({ false, true }) do
        for _, o in ipairs(OUTS) do
            local what = (native and "native: " or "") .. o[1] .. ": "
            local M = open("settings", { native = native })
            local home, before = kept(M), known(M)
            local held_before = held()
            moving(nil, M)
            hold_keys({ RIGHT, DOWN }, 40)
            local there = stands()
            eq(there ~= home, true, what .. "moved")
            o[2]()
            M = DD2DM
            eq(M.state.move, nil, what .. "ended")
            eq(kept(M), o.keeps and there or home, what .. "the settings")
            ui.drawing_ui = false
            frames(30)
            eq(M.state.settings_window.open, o.open == true, what .. "the settings window")
            eq(M.state.journal.open, o.journal == true, what .. "the journal")
            eq(drawn(SETTINGS), o.open == true, what .. "drawn"); eq(drawn(HINTS), false, what .. "without the line")
            eq(example(), false, what .. "no example")
            -- an error in the game's look gives that look up, and the pause of the window with it
            local refused = o.refused or o.errors and native
            eq(held(), (o.open or o.journal) and not refused and held_before or FREE,
                what .. "held for the window alone")
            if o.open and W.player.hp > 0 then
                eq(choice(), "rows: meter move_meter", what .. "the same row")
                -- its keys are the window's again, the meter does not move with them
                press(UP)
                eq(choice(), "rows: meter " .. (M.info().renderer.state == "ready" and "bar_size" or "bar_px"),
                    what .. "up is the window's")
                eq(kept(M), o.keeps and there or home, what .. "and moves nothing")
            end
            -- the meter itself, as it stands when it is seen again
            if M.state.settings_window.open then press(F8) end
            if M.state.journal.open then press(F7) end
            frames(30)
            eq(held(), FREE, what .. "closed: the game goes on")
            eq(known(M), before, what .. "nothing else knows of it")
            W.player.hp, W.mode = 2400, 2
            frames(3)
            blow(100)
            frames(10)
            eq(drawn(OVERLAY), true, what .. "a fight"); eq(example(), false, what .. "its own window")
            eq(stands(), o.keeps and there or home, what .. "where it belongs")
            if not o.errors then eq(errors(M), "0 nil", what .. "no error") end
        end
    end
end)

test("the scripts reset while the meter is moved: the pause is given back, the next load knows nothing of it",
    function()
    moving()
    hold_keys({ RIGHT }, 30)
    for _, fn in ipairs(W.resets) do fn() end
    eq(held(), FREE, "given back")
    local M = start_anew()
    frames(30)
    eq(M.state.move, nil, "not moved"); eq(example(), false, "no example"); eq(held(), FREE, "not held")
    eq(kept(M), "40 300", "its place"); eq(errors(M), "0 nil", "no error")
end)

test("moved during a fight the meter is the fight's own window; the fight stands and goes on after it", function()
    local M = world()
    W.mode = 2
    frames(3)
    blow(1000)
    frames(10)
    press(F8)
    frames(20)
    local t = M.state.t
    moving(nil, M)
    eq(example(), false, "no example"); eq(ui.has_text("Goblin"), true, "the fight's enemy")
    hold_keys({ DOWN }, 40)
    press(ENTER)
    eq(M.state.t, t, "the world's time stood")
    press(F8)
    frames(30)
    eq(M.info().fighting, true, "the fight goes on")
    eq(M.state.fight.actors[mod("game/actors").of(W.player).key].dealt, 1000, "with its one blow")
    eq(errors(M), "0 nil", "no error")
end)

test("with a summary to show the example stands in for it, by the switches of the live window, and is gone after it",
    function()
    local M = world({ settings = { live_heal = false, show_allies = false, live_other = false, history_file = true } })
    W.mode = 2
    frames(3)
    blow(1000)
    W.mode = 0
    frames(300)
    eq(M.info().history, 1, "a fight kept")
    press(F8)
    frames(20)
    eq(ui.has_text("Fight over"), true, "its summary beside the settings")
    local before = known(M)
    eq(before:find("Goblin", 1, true) ~= nil, true, "the file has the fight")
    moving(nil, M)
    eq(example(), true, "the example"); eq(ui.has_text("Fight over"), false, "not the summary")
    eq(ui.has_text(mod("i18n").t("damage_to_party")), true, "a block that is on")
    for _, off in ipairs({ "Healing", "Ally", "Falls and environment" }) do eq(ui.has_text(off), false, off) end
    press(BACK)
    frames(25)
    eq(ui.has_text("Fight over"), true, "the summary again"); eq(known(M), before, "one fight still, in the file too")
    eq(errors(M), "0 nil", "no error")
end)

test("left where it was the meter keeps a place that this display has no room for", function()
    for _, out in ipairs({ ENTER, BACK }) do
        local M = open("settings", { settings = { window_x = 3000, window_y = 1300, scale_by_display = true } })
        moving(nil, M)
        frames(3)
        local x, y = stands():match("(%d+) (%d+)")
        eq(tonumber(x) < 1920 - 300 and tonumber(y) < 1080 - 100, true, "all of it is seen: " .. stands())
        press(out)
        frames(25)
        eq(kept(M), "3000 1300", "the settings' place is the same")
    end
end)

test("the display changes while it is moved: it is inside of the new one; cancelled it is where the settings say",
    function()
    local M = open("settings")
    moving(nil, M)
    hold_keys({ RIGHT, DOWN }, 200)
    ui.display = { x = 1280, y = 720 }
    frames(3)
    local x, y = stands():match("(%d+) (%d+)")
    eq(tonumber(x) < 1280 - 200 and tonumber(y) < 720 - 100, true, "inside: " .. stands())
    press(BACK)
    ui.display = { x = 1920, y = 1080 }
    W.mode = 2
    press(F8)
    frames(30)
    eq(stands(), "40 300", "where it was"); eq(errors(M), "0 nil", "no error")
end)

test("the mouse: the row by a click, the meter dragged, the line's words clicked", function()
    local M = open("settings")
    M.state.settings_window.page, M.state.settings_window.inside = "meter", true
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_srow:move_meter")
    frame()
    eq(M.state.move ~= nil, true, "a click on the row")
    frames(25)
    eq(ui.find("invisible_button", "hide"), nil, "the meter has no buttons in the way")
    local function drag(x, y)
        ui.mouse_down = true
        frame()
        ui.places[OVERLAY] = { x = x, y = y }
        frames(2)
        ui.mouse_down = false
        frames(2)
    end
    drag(700.4, 200)
    eq(stands(), "700 200", "where it was let go"); eq(kept(M), "40 300", "the settings know nothing yet")
    drag(-50, 5000)
    local x, y = stands():match("(%-?%d+) (%d+)")
    eq(x, "0", "not beyond the left"); eq(tonumber(y) < 1080 - 100, true, "nor the bottom: " .. y)
    drag(600, 300)
    ui.press("dd2dm_mright")
    frames(3)
    eq(stands(), "601 300", "a sign of the line is its key")
    ui.press("dd2dm_mdone")
    frames(3)
    eq(kept(M), "601 300", "Done")
    frames(25)
    ui.press("dd2dm_srow:move_meter")
    frames(27)
    drag(100, 100)
    ui.press("dd2dm_mcancel")
    frames(3)
    eq(M.state.move, nil, "Cancel"); eq(kept(M), "601 300", "as it was")
    frames(25)
    ui.press("dd2dm_srow:move_meter")
    frames(3)
    eq(stands(), "601 300", "there it stands when it is moved again")
    eq(held(), HELD, "held all the time"); eq(errors(M), "0 nil", "no error")
    ui.drawing_ui = false
    frame()
end)

-- The meter being moved with the mouse holding it at x, y; let go with ui.mouse_down = false. A fight is kept, so its
-- summary is drawn beside the settings after that.
local function grabbed(x, y)
    local M = world()
    W.mode = 2
    frames(3)
    blow(1000)
    W.mode = 0
    frames(300)
    press(F8)
    frames(20)
    M.state.settings_window.page, M.state.settings_window.inside = "meter", true
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_srow:move_meter")
    frames(28)
    eq(M.state.move ~= nil, true, "it is being moved")
    ui.mouse_down = true
    frame()
    ui.places[OVERLAY] = { x = x, y = y }
    frame()
    return M
end

test("a confirm with the mouse: none while it holds the meter, the new place from the moment it is let go", function()
    -- while it is held
    local M = grabbed(700, 200)
    press(ENTER)
    frames(3)
    eq(M.state.move ~= nil, true, "held: still being moved"); eq(kept(M), "40 300", "nothing kept")
    ui.mouse_down = false
    frames(3)
    eq(M.state.move ~= nil, true, "let go: that confirm is not remembered")
    press(ENTER)
    eq(M.state.move, nil, "now it is done"); eq(kept(M), "700 200", "where it was let go")
    frames(3)
    eq(stands(), "700 200", "there it stands")
    -- in the very frame it is let go, and in each of the next ones
    for later = 0, 2 do
        M = grabbed(700, 200)
        ui.mouse_down = false
        frames(later)
        press(ENTER)
        eq(M.state.move, nil, later .. " frames later: done"); eq(kept(M), "700 200", later .. ": the new place")
        frames(3)
        eq(stands(), "700 200", later .. ": there it stands")
    end
    -- let go beyond the edge: inside, also in the settings
    M = grabbed(-300, 5000)
    ui.mouse_down = false
    frame()
    press(ENTER)
    frames(3)
    local x, y = kept(M):match("(%-?%d+) (%d+)")
    eq(x, "0", "not beyond the left"); eq(tonumber(y) < 1080 - 100, true, "nor the bottom: " .. y)
    eq(stands(), kept(M), "there it stands"); eq(errors(M), "0 nil", "no error")
    ui.drawing_ui = false
    frame()
end)

test("a cancel while the mouse still holds the meter: back at once, and letting go of it moves nothing", function()
    for name, out in pairs({ back = function() press(BACK) end,
        ["a menu of the game"] = function() G.menu(true) frames(2) G.menu(false) frames(2) end }) do
        local M = grabbed(700, 200)
        out()
        eq(M.state.move, nil, name .. ": cancelled")
        for i = 1, 5 do -- imgui goes on taking the window along
            ui.places[OVERLAY] = { x = 700 + i, y = 200 }
            frame()
            eq(stands(), "40 300", name .. ": not with the mouse")
        end
        ui.mouse_down = false
        frames(30)
        eq(kept(M), "40 300", name .. ": the settings as they were")
        eq(drawn(OVERLAY), true, "the summary"); eq(stands(), "40 300", name .. ": and so is its place")
        -- the mouse takes it as ever after that
        ui.mouse_down = true
        frames(2)
        ui.places[OVERLAY] = { x = 500, y = 400 }
        frames(2)
        ui.mouse_down = false
        frames(2)
        eq(stands(), "500 400", name .. ": dragged again"); eq(errors(M), "0 nil", "no error")
        ui.drawing_ui = false
        frame()
    end
end)

test("at the left edge the meter's ornament is whole too, at the right, the top and the bottom all of it", function()
    for _, native in ipairs({ true, false }) do
        for _, scale in ipairs({ 1, 2 }) do
            local what = (native and "native " or "imgui ") .. scale .. ": "
            local M = moving({ native = native, settings = { scale = scale, scale_by_display = true } })
            local function at_edge(keys)
                hold_keys(keys, 260)
                local left, right, down = mod("ui/overlay").extent()
                local x, y = stands():match("(%d+) (%d+)")
                return tonumber(x), tonumber(y), left, right, down
            end
            local x, y, left = at_edge({ LEFT, UP })
            eq(x, math.ceil(left), what .. "the left"); eq(y, 0, what .. "the top")
            if native then eq(left > 0, true, what .. "it reaches out to the left of its place") end
            local _, right, down
            x, y, _, right, down = at_edge({ RIGHT, DOWN })
            eq(x, math.floor(ui.display.x - right), what .. "the right")
            eq(y, math.floor(ui.display.y - down), what .. "the bottom")
            eq(errors(M), "0 nil", what .. "no error")
        end
    end
end)

test("by the gamepad alone: its cross moves it; what is held on moves nothing after it", function()
    local M = open("settings", { native = true })
    local OK = B.cross | 131072
    pad(B.down)
    pad(OK)
    while choice() ~= "rows: meter move_meter" do pad(B.down) end
    pad(OK)
    frames(25)
    local x, y = M.state.move.x, M.state.move.y
    G.buttons = B.right | B.down
    frames(60)
    eq(M.state.move.x > x + 50, true, "right"); near(M.state.move.x - x, M.state.move.y - y, 1e-9, "and down")
    -- confirmed with the cross still held down
    G.buttons = B.down | OK
    frame()
    eq(M.state.move, nil, "done")
    G.buttons = B.down
    frames(60)
    eq(choice(), "rows: meter move_meter", "it moves no choice")
    G.buttons = 0
    frames(3)
    pad(B.up)
    eq(choice(), "rows: meter bar_size", "the next press does"); eq(held(), HELD, "held")
    chord()
    frames(20)
    eq(held(), FREE, "closed"); eq(errors(M), "0 nil", "no error")
end)

-- The reset of the settings --------------------------------------------------------------------------

local SURE = "Sure? Press Again"

-- The settings open on the reset's row, with settings that are not the defaults.
local function on_reset(o)
    o = o or {}
    o.settings = { language = "en", toggle_key = F7, journal_key = F6, scale = 1.5, window_x = 700, window_y = 100,
        damage_numbers = false, enemy_info = "off", history_file = true, summary_after_fight = false,
        renderer = o.native and "native" or "imgui" }
    local M = world(o)
    W.mode = 2
    frames(3)
    blow(1000)
    W.mode = 0
    frames(300)
    eq(M.info().history, 1, "a fight in the journal")
    press(F8)
    M.state.settings_window.page, M.state.settings_window.inside = "general", true
    M.state.settings_window.rows = { general = "reset" }
    frames(30)
    return M
end

local function is_reset(M)
    for key, default in pairs(mod("settings").DEFAULTS) do
        if key:find("^window_") then default = math.floor(default * ui.display.y / 1080 + 0.5) end
        if key ~= "language" and key ~= "history_file" then eq(M.state.settings.values[key], default, key) end
    end
    eq(M.state.settings.values.language, "en", "the language stays")
    eq(M.state.settings.values.history_file, true, "the fights go on being saved")
end

local function asked(M) return M.state.settings_window.sure ~= nil end

local function not_reset(M, what) eq(M.state.settings.values.window_x, 700, what) end

test("the reset: a confirm asks, a second one gives every setting its default; the fights stay", function()
    for _, native in ipairs({ false, true }) do
        local M = on_reset({ native = native })
        local file = R.files[HISTORY_FILE]
        eq(file ~= nil, true, "the fight is on the disk")
        press(ENTER)
        not_reset(M, "asked first"); eq(asked(M), true, "for three seconds")
        press(ENTER)
        is_reset(M)
        eq(asked(M), false, "asked no more")
        frames(30)
        eq(choice(), "rows: general reset", "on the same row"); eq(held(), HELD, "the window is there, the game held")
        eq(M.info().history, 1, "the fight is still in the journal"); eq(M.state.session:total() ~= nil, true, "both")
        eq(R.files[HISTORY_FILE], file, "and in its file")
        eq(M.state.settings_window.model.pages[2].rows[1].value, "During and After Fights", "the window shows it")
        -- the keys are the first ones again
        press(F8)
        frames(30)
        eq(held(), FREE, "closed by its key"); eq(R.json_files[SETTINGS_FILE].toggle_key, F6, "saved")
        press(F7)
        frames(20)
        eq(M.state.journal.open, true, "the journal by F7 again")
        press(F7)
        frames(20)
        local hidden = M.state.hidden
        press(F6)
        eq(M.state.hidden, not hidden, "the meter by F6"); eq(errors(M), "0 nil", "no error")
    end
end)

test("the fights saved on the disk are there at the next start after a reset", function()
    local M = on_reset()
    press(ENTER) press(ENTER)
    is_reset(M)
    press(F8)
    frames(20)
    M = start_anew()
    frames(5)
    eq(M.state.settings.values.window_x, 40, "the settings of the reset")
    eq(M.info().history, 1, "the fight is there")
    press(F7)
    frames(20)
    eq(M.state.journal.open, true, "the journal opens")
    local said = table.concat(ui.texts(), " ")
    for _, text in ipairs({ "Fight 1 of 1", "alive, 99 000 of 100 000 HP", "Guts" }) do
        eq(said:find(text, 1, true) ~= nil, true, text .. " in: " .. said)
    end
    eq(errors(M), "0 nil", "no error")
    -- a journal that is off stays off
    M = on_reset()
    M.state.settings:set("journal", false)
    press(ENTER) press(ENTER)
    eq(M.state.settings.values.window_x, 40, "reset"); eq(M.state.settings.values.journal, false, "the journal is off")
end)

test("the reset is not done by a second confirm that comes late, or after anything else", function()
    local M = on_reset()
    press(ENTER)
    eq(ui.has_text(SURE), true, "it asks in its row")
    frames(170)
    eq(ui.has_text(SURE), true, "still")
    frames(15)
    eq(ui.has_text(SURE), false, "three seconds, in a paused game too")
    press(ENTER)
    not_reset(M, "too late: it asks anew")
    for name, go in pairs({
        ["another row"] = function() press(UP) press(DOWN) end,
        ["back"] = function() press(BACK) press(ENTER) end,
        ["left and right"] = function() press(LEFT) end,
        ["closed and opened"] = function()
            press(F8) frames(20) press(F8) frames(20)
            eq(ui.has_text("Reset Settings"), true, "there again"); eq(ui.has_text(SURE), false, "without the question")
            press(RIGHT)
        end,
    }) do
        frames(200)
        press(ENTER)
        eq(asked(M), true, name .. ": asked")
        go()
        eq(choice(), "rows: general reset", name .. ": there again")
        press(ENTER)
        not_reset(M, name)
    end
    press(ENTER)
    is_reset(M)
    eq(errors(M), "0 nil", "no error")
end)

test("the reset by the gamepad and by the mouse, on a small display as a new install there", function()
    local M = on_reset({ native = true })
    pad(B.cross | 131072) pad(B.cross | 131072)
    is_reset(M)
    chord()
    frames(20)
    eq(held(), FREE, "closed")
    M = on_reset()
    ui.drawing_ui = true
    ui.display = { x = 1280, y = 720 }
    frames(3)
    ui.press("dd2dm_srow:reset")
    frames(3)
    not_reset(M, "a click asks")
    ui.press("dd2dm_srow:reset")
    frames(3)
    local v = M.state.settings.values
    eq(v.window_x .. " " .. v.window_y .. " " .. v.scale, "27 200 1.5", "the place and the size of that display")
    eq(errors(M), "0 nil", "no error")
    ui.drawing_ui = false
    frame()
end)

test("nothing the running mod keeps of the game's objects can be freed by Lua meanwhile (stubs/keepers.lua)",
    function()
    for _, native in ipairs({ true, false }) do
        local M = world({ native = native, settings = { damage_numbers = true } })
        local K = Keepers.new(R, Keepers.mod({ entries = W.entries, resets = W.resets }))
        local function watched(what, n)
            for _ = 1, n do
                frames(4)
                eq(table.concat(K.collect(), " "), "", (native and "the game's look, " or "the old look, ") .. what)
            end
        end
        watched("the start", 50)
        blow(1000)
        watched("a fight", 10)
        press(F7)
        watched("the journal", 10)
        press(F8)
        watched("the settings", 10)
        press(F8)
        if E then
            for _, go in ipairs(E.live("HiddenNumbers.gui")) do E.kill(go) end
        end
        W.player = char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 })
        watched("another world", 60)
        blow(1000, nil, W.player)
        watched("a fight in it", 10)
        eq(errors(M), "0 nil", "no error")
        local n, where = K.held()
        eq(n >= (native and 80 or 3), true, "watched: " .. n .. " " .. table.concat(where, " "):sub(1, 300))
    end
end)

T.finish()
