package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The mod's windows in the running mod (main/windows.lua, main/pad_keys.lua, game/hold.lua through the entry file): the
-- game is held while one of them is there to be seen and never longer, whatever ends it; the gamepad drives them; they
-- fade in and out; the world's clock stands meanwhile.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local ui = require("stubs/ui")
local Pauses = require("stubs/pauses")

local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local SETTINGS_FILE = "DD2DamageMeter/settings.json"
local JOURNAL, SETTINGS, OVERLAY = "DD2DamageMeter journal", "DD2DamageMeter settings", "DD2DamageMeter overlay"
local F6, F7, F8, DOWN, RIGHT, ENTER = 0x75, 0x76, 0x77, 0x28, 0x27, 0x0D
local B = { up = 1, down = 2, left = 4, right = 8, triangle = 16, cross = 32, circle = 128, l1 = 256, r1 = 1024,
    r3 = 8192, touch = 65536 }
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
    W.goblin = char("ch220003_00_15", { name = "Goblin", hostile = true, hp = 100000 })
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

local function click(id)
    ui.drawing_ui = true
    ui.press(id)
    frame()
    ui.drawing_ui = false
end

-- A blow of the player's on the goblin.
local function blow(amount)
    local aud = R.object("app.AttackUserData", { _ElementType = -1 }, { get_Name = function() return "弱攻撃" end })
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = W.goblin.hc,
        ["<AttackHitController>k__BackingField"] = W.player.hc,
        ["<AttackUserData>k__BackingField"] = aud,
    }, {})
    local slot = R.obj_slot
    R.enter(R.hook_of(HC, "damageProc"), { R.CTX, slot(W.goblin.hc), slot(di) })
    R.enter(R.hook_of(HC, "updateDamage"), { R.CTX, slot(W.goblin.hc), slot(di), R.int_slot(0xFFFFFFFF),
        R.f32_slot(amount), R.int_slot(0) })
    W.goblin.hp = W.goblin.hp - amount
    R.leave(nil)
    R.leave(true)
end

local function asked() return table.concat(G.asked, " ") end
local function held() return G.ours() .. "|" .. G.hidden() end
local HELD, FREE = "1|1 2", "0|"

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
            eq(table.concat(G.set, " "), "+1 +2", "and the HUD")
            eq(M.state.paused, false, "no pause of a menu's to the mod"); eq(errors(M), "0 nil", "no error")
        end
    end
end)

-- Every way a player closes a window: what is open, and how it ends.
local CLOSINGS = {
    { "journal", "its key", function() press(F7) end },
    { "journal", "cancel on the pad", function() pad(CANCEL) end },
    { "journal", "the touchpad", function() pad(B.touch) end },
    { "journal", "a click on Close", function() click("jclose") end },
    { "journal", "the journal switched off", function(M) M.state.settings:set("journal", false) end },
    { "journal", "the settings' key, twice", function() press(F8) frames(30) press(F8) end },
    { "journal", "to the settings with the pad, then the touchpad", function()
        pad(B.triangle)
        frames(30)
        eq(drawn(SETTINGS), true, "the settings")
        pad(B.touch)
    end },
    { "journal", "a click on Settings, then their key", function() click("jsettings") frames(30) press(F8) end },
    { "journal", "closed as it was opening the settings", function() pad(B.triangle) pad(B.touch) end },
    { "settings", "their key", function() press(F8) end },
    { "settings", "the touchpad", function() pad(B.touch) end },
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
    eq(errors(M), "0 nil", "no error")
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

test("the player gone, or a menu of the game over it: the window has its pause again when that is over", function()
    for _, c in ipairs({ { function() W.player = nil end, function(p) W.player = p end },
                         { function() G.menu(true) end, function() G.menu(false) end } }) do
        local M = open("settings")
        local player = W.player
        c[1]()
        frames(60)
        eq(held(), FREE, "given back")
        eq(drawn(SETTINGS), not M.state.paused, "drawn at the title, not over a menu")
        c[2](player)
        frames(60)
        eq(drawn(SETTINGS), true, "the window is back"); eq(held(), HELD, "and the pause")
        press(F8)
        frames(30)
        eq(held(), FREE, "and it goes"); eq(asked(), "+ - + -", "each once"); eq(errors(M), "0 nil", "no error")
    end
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
        frames(10)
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
        frames(2)
        eq(held(), FREE, "given back in the first frames")
        frames(60)
        eq(asked(), "+ -", "once"); eq(errors(M), "0 nil", "no error")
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
        near(M.state.t - fight_from, 4, 0.2, by .. ": the world stood")
        near(M.state.now - fight_from, 34, 0.3, by .. ": the clock did not")
        if by == "the mod" then press(F7) else G.menu(false) end
        for _ = 1, 20 do frame(0.1) end
        blow(1000)
        for _ = 1, 105 do frame(0.1) end
        eq(M.state.fight, nil, by .. ": over 10 s after the last blow")
        local snap = M.state.history:get(1)
        near(snap.duration, 6, 0.3, by .. ": 6 s of fighting, none of reading")
        eq(errors(M), "0 nil", "no error")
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
    press(F8)
    frames(20)
    eq(read > 0, true, "read again after it"); eq(mod("main/debug_log").collecting(), true, "and it goes on")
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
            eq(held(), HELD, "held from the first frame on")
        end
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
    -- nor does one that is not to be seen yet
    M = open("journal")
    press(F8)
    press(DOWN)
    eq(drawn(JOURNAL), true, "the journal is going"); eq(choice(), "pages: general", "nothing moved")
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
    pad(B.touch)
    frames(20)
    eq(M.state.journal.open, true, "the touchpad opens it"); eq(held(), HELD, "held")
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
    pad(B.touch)
    frames(20)
    eq(M.state.settings_window.open or M.state.journal.open, false, "the touchpad closes all")
    eq(held(), FREE, "and the game goes on"); eq(errors(M), "0 nil", "no error")
end)

test("the gamepad opens nothing in a menu, at the title or with the journal off", function()
    local M = world()
    frames(3)
    G.menu(true)
    frames(3)
    pad(B.touch)
    eq(M.state.journal.open, false, "in a menu")
    eq(#R.calls_of("get_Button") <= 4, true, "where it is not even read")
    G.menu(false)
    frames(3)
    W.player = nil
    frames(3)
    pad(B.touch)
    eq(M.state.journal.open, false, "at the title")
    M = world({ settings = { journal = false } })
    frames(3)
    pad(B.touch)
    eq(M.state.journal.open, false, "with the journal off")
    M = world({ settings = { pad_open = "l1_r3" } })
    frames(3)
    G.buttons = B.l1
    frame()
    G.buttons = B.l1 | B.r3
    frame()
    G.buttons = 0
    frame()
    eq(M.state.journal.open, true, "L1 + R3")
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
    pad(OK) pad(B.down) pad(B.down)
    eq(choice(), "rows: keys pad_open", "what opens the journal on it")
    pad(B.right)
    eq(v.pad_open, "touchpad", "changed")
    -- a key's row: no button is the new key, the press that asks for it neither
    pad(B.down)
    pad(OK)
    local Menu = mod("ui/menu")
    eq(Menu.waiting_for(), "settings_key", "waiting for a key")
    for _, bits in ipairs({ OK, B.up, B.down, B.triangle, B.l1, B.r3 }) do pad(bits) end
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

T.finish()
