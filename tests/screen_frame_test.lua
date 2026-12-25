package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The mod's screen in the running mod (main/screen_frame.lua with main/windows.lua, main/pad_keys.lua and the entry
-- file): what opens it, what every key, button and click does, that the game is given back on every way out and
-- whatever fails, and that no fight and no setting is lost. The meter moved from it: move_meter_test.lua; the phases by
-- themselves: windows_test.lua.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local json_decode = require("json_decode")
local Run = require("running_mod")
local ui, R, B = Run.ui, Run.R, Run.B
local HELD, FREE = Run.HELD, Run.FREE
local frame, frames, press, until_phase, leave = Run.frame, Run.frames, Run.press, Run.until_phase, Run.leave

local LEFT, UP, RIGHT, DOWN, PGUP, PGDN = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22
local F, ENTER, BACK, DEL, KEY_R, ESC, F6, F7, F8 = 0x46, 0x0D, 0x08, 0x2E, 0x52, 0x1B, 0x75, 0x76, 0x77
local SETTINGS_FILE, HISTORY_FILE = "DD2DamageMeter/settings.json", "DD2DamageMeter/history.json"
local PHASES = { "dark", "wait", "come", "open", "go", "light", "move" }

local function mod(name) return require("DD2DamageMeter/" .. name) end
local function sounds(W)
    local s = table.concat(W.sounds, " ")
    W.sounds = {}
    return s
end
local function log() return R.files["DD2DamageMeter/debug.log"] or "" end

-- The screen in that phase, on "settings" unless told; o as Run.world's, and fights.
local function into(phase, o, root)
    local W
    if phase == "dark" or phase == "wait" or phase == "come" then
        W = Run.world(o)
        frames(3)
        if o and o.fights then Run.fight(o.fights) end
        press(root == "journal" and F7 or F8)
        if phase == "wait" then W.page_ready = false end
        until_phase(phase)
        return W
    end
    W = Run.open(root or "settings", o)
    if phase == "go" or phase == "light" then
        leave()
        until_phase(phase)
    elseif phase == "move" then
        W.S.screen.at.settings = { page = "meter", inside = true, rows = { meter = "move_meter" } }
        W.S.screen.at.root, W.S.screen.at.depth = "settings", 3
        press(F)
        until_phase("move")
        frames(3)
    end
    return W
end

-- Closed, the game as it was, and the next press opens the screen as ever.
local function all_well(W, what, o)
    o = o or {}
    until_phase("closed")
    frames(2)
    eq(Run.held(), FREE, what .. ": the game goes on"); eq(W.S.screen.want, nil, what .. ": nothing is wanted")
    eq(W.S.move, nil, what .. ": no meter is moved")
    if not o.errors then eq(Run.errors(), "0 nil", what .. ": no error") end
    press(o.key or F8)
    until_phase("open")
    eq(Run.held(), HELD, what .. ": it opens again")
    leave()
    until_phase("closed")
end

-- What opens and closes it --------------------------------------------------------------------------

test("F7 opens the journal on the newest fight, F8 the settings where they were left; out of the black, held", function()
    local W = Run.world()
    frames(3)
    Run.fight(3)
    sounds(W)
    press(F7)
    eq(Run.phase(), "dark"); eq(Run.held(), "0 pause, bits 1 2, no lines", "the HUD goes with the light")
    until_phase("open")
    eq(Run.at(), "journal 2 fight 1"); eq(Run.held(), HELD); eq(sounds(W), "MenuOpen")
    press(DOWN) press(DOWN)
    eq(Run.at(), "journal 2 fight 3")
    press(F7)
    eq(sounds(W), "Cursor Cursor MenuClose")
    until_phase("closed")
    eq(Run.held(), FREE)
    press(F7)
    until_phase("open")
    eq(Run.at(), "journal 2 fight 1", "always the newest one")
    press(F7)
    until_phase("closed")
    press(F8)
    until_phase("open")
    eq(Run.at(), "settings 2 general")
    press(DOWN) press(F) press(DOWN)
    eq(Run.at(), "settings 3 meter summary_autohide")
    press(F8)
    until_phase("closed")
    press(F8)
    until_phase("open")
    eq(Run.at(), "settings 3 meter summary_autohide", "where the player left them")
    press(F7)
    press(BACK) press(F8)
    eq(Run.at(), "settings 3 meter summary_autohide", "also after a look into the journal")
    eq(Run.errors(), "0 nil")
end)

test("the other half's key changes to it at once, without the black, and its own closes it", function()
    local W = Run.open("journal", { fights = 1 })
    sounds(W)
    for _, to in ipairs({ { F8, "settings" }, { F7, "journal" }, { F8, "settings" } }) do
        ui.keys_down[to[1]] = true
        frame()
        ui.keys_down[to[1]] = nil
        eq(W.S.screen.at.root, to[2]); eq(Run.phase(), "open", "it stays as it is"); eq(W.cover, 0, "no black")
        frame()
        eq(Run.held(), HELD)
    end
    eq(sounds(W), "Decide Decide Decide")
    press(F8)
    eq(sounds(W), "MenuClose")
    all_well(W, "closed")
end)

test("Esc goes one step back, as in the game, and out of the first column it closes", function()
    local W = Run.open("settings")
    press(DOWN) press(F) press(DOWN)
    eq(Run.at(), "settings 3 meter summary_autohide")
    sounds(W)
    press(ESC)
    eq(Run.at(), "settings 2 meter", "from the rows to the sections"); eq(W.S.screen.want, "screen")
    press(ESC)
    eq(Run.at(), "settings 1", "from them to the first column"); eq(Run.phase(), "open"); eq(Run.held(), HELD)
    eq(sounds(W), "Cancel Cancel")
    press(F)
    eq(Run.at(), "settings 2 meter", "where it was")
    press(ESC) press(ESC)
    eq(W.S.screen.want, nil, "closed"); eq(sounds(W), "Decide Cancel MenuClose")
    all_well(W, "out of the settings")
    W = Run.open("journal", { fights = 2 })
    press(DOWN) press(F)
    eq(Run.at(), "journal 3 fight 2 enemies 1")
    press(ESC)
    eq(Run.at(), "journal 2 fight 2", "from an opened fight to the list")
    press(ESC)
    eq(Run.at(), "journal 1"); eq(W.S.screen.want, "screen")
    press(ESC)
    eq(W.S.screen.want, nil, "closed")
    all_well(W, "out of the journal")
end)

test("Esc over a question answers what back does: no, and the screen stays where it was", function()
    local W = Run.open("settings", { fights = 1, settings = { damage_numbers_size = 1.3 } })
    press(DEL)
    eq(Run.at(), "settings 2 general, reset? no")
    press(UP)
    eq(Run.at(), "settings 2 general, reset? yes")
    sounds(W)
    ui.keys_down[ESC] = true
    frames(60)
    eq(Run.at(), "settings 2 general", "the question alone, however long it is held")
    ui.keys_down[ESC] = nil
    frame()
    eq(W.S.screen.want, "screen"); eq(Run.phase(), "open"); eq(Run.held(), HELD); eq(sounds(W), "Cancel")
    eq(W.v.damage_numbers_size, 1.3, "nothing is reset")
    press(F7) press(UP) press(KEY_R)
    eq(Run.at(), "journal 2 fight 0, start_over? no")
    press(ESC)
    eq(Run.at(), "journal 2 fight 0"); eq(W.S.session:total().session.fights, 1, "nor started over")
    press(ESC) press(ESC)
    all_well(W, "after the questions")
end)

test("Esc held is one step back; held as it closes the screen it is not the game's until it is up", function()
    local W = Run.open("settings")
    press(F)
    frames(20)
    ui.keys_down[ESC] = true
    frames(120)
    eq(Run.at(), "settings 2 general", "one step in two seconds"); eq(Run.held(), HELD)
    ui.keys_down[ESC] = nil
    frame()
    press(ESC)
    eq(Run.at(), "settings 1")
    ui.keys_down[ESC] = true
    frame()
    eq(W.S.screen.want, nil, "it closes")
    frames(120)
    eq(W.cover, 0, "the world is seen"); eq(W.G.ours(), 1, "and stands")
    ui.keys_down[ESC] = nil
    frames(2)
    eq(Run.held(), FREE, "up: the game goes on")
    all_well(W, "after it")
end)

test("whatever closes it, the game goes on after it, with its pause and its HUD given back once", function()
    local ways = {
        { "Esc, out of the first column", function() press(ESC) press(ESC) end },
        { "Esc, out of a question", function() press(DEL) press(ESC) press(ESC) press(ESC) end },
        { "its key", function() press(F8) end },
        { "its key over a question", function() press(DEL) press(F8) end },
        { "the journal's key, twice", function() press(F7) press(F7) end },
        { "back, out of the first column", function() press(BACK) press(BACK) end },
        { "the right button, out of it", function() Run.right() Run.right() end },
        { "the circle, out of it", function() Run.pad(B.circle) Run.pad(B.circle) end },
        { "L1 + R3", Run.chord },
        { "Esc, out of a section", function() press(F) press(ESC) press(ESC) press(ESC) end },
    }
    for _, engine in ipairs({ false, true }) do
        for _, way in ipairs(ways) do
            local W = Run.open("settings", { engine = engine })
            local what = way[1] .. (engine and ", drawn by the game" or "")
            sounds(W)
            way[2]()
            eq(W.S.screen.want, nil, what .. ": closed"); eq(sounds(W):match("%w+$"), "MenuClose", what)
            until_phase("closed")
            eq(Run.held(), FREE, what); eq(table.concat(W.G.asked, " "), "+ -", what .. ": once")
            eq(table.concat(W.G.set, " "), "+1 +2 -1 -2", what .. ": the HUD too"); eq(Run.errors(), "0 nil", what)
        end
    end
end)

test("the pad opens the journal, never with the journal off", function()
    local W = Run.world()
    frames(3)
    Run.chord()
    until_phase("open")
    eq(Run.at(), "journal 1", "no fight: there is nothing to go into"); eq(W.S.pad.used, true, "its signs")
    Run.chord()
    until_phase("closed")
    W.S.settings:set("journal", false)
    Run.chord() press(F7)
    frames(3)
    eq(Run.phase(), nil, "the journal is off")
    W.S.settings:set("journal", true)
    W.S.settings:set("pad_open", "off")
    Run.chord()
    eq(Run.phase(), nil, "the gamepad opens nothing")
end)

test("a press in the very frame after the screen closed itself leaves nothing wanted, and the next one opens it",
    function()
    for what, breaks in pairs({
        ["the pause gone"] = function(W) W.G.renew() end,
        ["an error in its drawing"] = function()
            local Screen = mod("ui/screen")
            local draw = Screen.draw
            Screen.draw = function()
                Screen.draw = draw
                error("boom")
            end
        end,
    }) do
        -- the third: the gamepad's second button, the first one is down already
        for _, open in ipairs({ function() press(F8) end, function() press(F7) end,
                function() Run.pad(Run.B.l1 | Run.B.r3) end }) do
            local W = Run.open("settings")
            W.G.buttons = Run.B.l1
            frame()
            breaks(W)
            frame()
            eq(Run.phase(), nil, what .. ": closed")
            open()
            frames(3)
            eq(Run.phase(), nil, what .. ": it does not come yet")
            eq(W.S.screen.want, nil, what .. ": nor is it wanted")
            W.G.buttons = 0
            local hidden = W.S.hidden
            press(0x75)
            eq(W.S.hidden, not hidden, what .. ": the meter's key works")
            all_well(W, what, { errors = true })
        end
    end
end)

-- REFramework's button for the settings pressed.
local function button(W)
    ui.drawing_ui, ui.header_open = true, true
    ui.press("dd2dm_open_settings")
    for _, fn in ipairs(W.draw_ui) do fn() end
    ui.drawing_ui = false
    frame()
end

test("without the player character nothing opens it: the title's menu would take the same keys behind it", function()
    local W = Run.world({ title = true })
    frames(3)
    local function nothing(what)
        for i, open in ipairs({ function() press(F7) end, function() press(F8) end, Run.chord,
                function() button(W) end }) do
            open()
            for _ = 1, 5 do
                eq(Run.phase(), nil, what .. ", " .. i); eq(W.S.screen.want, nil, what .. ", " .. i)
                frame()
            end
        end
        eq(sounds(W), "", what .. ": and nothing sounds"); eq(Run.held(), FREE, what)
    end
    nothing("at the title")
    W.player = Run.char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 })
    frames(3)
    eq(Run.phase(), nil, "a press from before does nothing once he is there")
    all_well(W, "in the world")
    local player = W.player
    W.player, W.sounds = nil, {}
    frame()
    nothing("in a load")
    W.player = player
    eq(Run.errors(), "0 nil")
end)

test("nothing opens over a menu of the game, the campfire's and the guild's included, nor under its fade", function()
    local W = Run.world()
    frames(3)
    local HiddenScreens, Fade = mod("game/hidden_screens"), mod("game/fade")
    local menu_up, up = HiddenScreens.menu_up, Fade.up
    local function nothing(what)
        for _, open in ipairs({ function() press(F7) end, function() press(F8) end, Run.chord }) do
            open()
            for _ = 1, 5 do
                eq(Run.phase(), nil, what); eq(Run.held(), FREE, what)
                frame()
            end
        end
    end
    W.G.menu(true)
    frame()
    W.careless = true                          -- the menu's own pause is there
    for _, open in ipairs({ function() press(F7) end, function() press(F8) end, Run.chord }) do
        open()
        eq(Run.phase(), nil, "a menu"); eq(W.G.ours(), 0)
    end
    W.G.menu(false)
    W.careless = false
    frames(2)
    HiddenScreens.menu_up = function() return true end
    nothing("the campfire")
    HiddenScreens.menu_up = menu_up
    Fade.up = function() return true end
    nothing("the game's fade")
    Fade.up = up
    eq(sounds(W), "", "and nothing sounds")
    all_well(W, "all gone")
end)

test("the scene is looked through for those menus at a press that would open it and before the pause, no more",
    function()
    local W = Run.world()
    local asks, HiddenScreens = 0, mod("game/hidden_screens")
    HiddenScreens.menu_up = function() asks = asks + 1 return false end
    frames(60)
    eq(asks, 0, "closed it costs a key read")
    press(F8)
    eq(asks, 1, "at the press")
    until_phase("open")
    eq(asks, 2, "and once more, in the black")
    press(F7) press(F7)
    until_phase("closed")
    eq(asks, 2, "not to change to the journal, nor to close")
    eq(W.S.screen.want, nil)
end)

test("REFramework's button opens the settings, also out of the journal; not over a menu of the game", function()
    local W = Run.world()
    frames(3)
    local function button()
        ui.drawing_ui, ui.header_open = true, true
        ui.press("dd2dm_open_settings")
        for _, fn in ipairs(W.draw_ui) do fn() end
        frame()
    end
    W.G.menu(true) W.careless = true
    frame()
    button()
    eq(Run.phase(), nil, "a menu of the game's")
    W.G.menu(false)
    frames(2)
    W.careless = false
    eq(Run.phase(), nil, "and not after it")
    button()
    until_phase("open")
    eq(Run.at(), "settings 2 general")
    button()
    eq(Run.phase(), "open", "it is there already"); eq(W.S.screen.want, "screen")
    press(F7)
    eq(W.S.screen.at.root, "journal")
    button()
    eq(Run.at(), "settings 2 general"); eq(Run.errors(), "0 nil")
end)

test("pressed in the very frame a menu of the game opens: the screen goes for the menu, without a word of its own",
    function()
    for what, press_it in pairs({
        ["its own key"] = function() ui.keys_down[F8] = true end,
        ["the other half's"] = function() ui.keys_down[F7] = true end,
        ["REFramework's button"] = function(W) W.S.screen.asked = true end,
    }) do
        local W = Run.open(what == "REFramework's button" and "journal" or "settings")
        sounds(W)
        W.careless = true
        W.G.menu(true)
        press_it(W)
        frame()
        ui.keys_down[F7], ui.keys_down[F8] = nil, nil
        frames(3)
        eq(Run.phase(), nil, what .. ": closed"); eq(W.S.screen.want, nil, what .. ": not wanted")
        eq(sounds(W), "", what .. ": without a sound"); eq(W.G.ours(), 0, what .. ": the pause is the menu's alone")
        W.G.menu(false)
        frames(2)
        W.careless = false
        eq(Run.phase(), nil, what .. ": and it does not come after it")
        all_well(W, what)
    end
end)

test("a battle that ends while the world goes black is in the journal as it comes", function()
    local W = Run.world()
    frames(3)
    Run.battle(true)
    Run.blow(100)
    frame(1)
    Run.blow(100)
    press(F7)
    eq(Run.phase(), "dark", "going"); eq(W.S.history:count(), 0, "it goes on")
    W.mode = 0
    until_phase("open")
    eq(W.S.history:count(), 1, "ended meanwhile, and there"); eq(Run.has("Goblin"), true, "in the list")
    leave()
    until_phase("closed")
    eq(Run.errors(), "0 nil")
end)

test("nothing of how it moved the last time is there when it comes again, nor of what the mouse could hit", function()
    local W = Run.open("settings")
    local motion = W.S.screen.motion
    motion.of_before = true
    leave()
    until_phase("closed")
    W.S.screen.hits = { { "of before", 0, 0, 1920, 1080 } }
    local Screen = mod("ui/screen")
    local draw, first = Screen.draw, nil
    Screen.draw = function(o)
        first = first or { o.motion.of_before, #W.S.screen.hits }
        return draw(o)
    end
    press(F8)
    until_phase("open")
    Screen.draw = draw
    eq(first[1], nil, "no motion"); eq(first[2], 0, "no hit")
end)

-- Keys at the wrong moment --------------------------------------------------------------------------

test("a key held as it opens does nothing in it until it was let go", function()
    for _, vk in ipairs({ F, ENTER, BACK, DOWN, ESC, DEL, KEY_R }) do
        local W = Run.world()
        frames(3)
        ui.keys_down[vk] = true
        frames(2)
        press(F8)
        until_phase("open")
        frames(60)
        eq(Run.at(), "settings 2 general", "key " .. vk .. " held on"); eq(W.S.screen.want, "screen")
        ui.keys_down[vk] = nil
        frame()
        ui.keys_down[vk] = true
        frame()
        ui.keys_down[vk] = nil
        if vk ~= KEY_R then                    -- nothing to reset among the sections
            eq(Run.at() ~= "settings 2 general" or W.S.screen.want == nil, true, "pressed anew it does")
        end
    end
end)

test("until it is seen only what opens and closes it is heard", function()
    for _, phase in ipairs({ "dark", "wait" }) do
        local W = into(phase)
        for _, vk in ipairs({ F, DOWN, BACK, DEL }) do press(vk) end
        Run.right() Run.wheel(-1)
        W.page_ready = true
        until_phase("open")
        eq(Run.at(), "settings 2 general", phase)
        leave()
        until_phase("closed")
        for _, vk in ipairs({ ESC, F8 }) do
            W = into(phase)
            press(vk)
            until_phase("closed")
            eq(#W.G.asked == 0 or table.concat(W.G.asked, " ") == "+ -", true, phase .. ": given back")
            all_well(W, phase .. ", closed by " .. vk)
        end
        -- the other half's
        W = into(phase)
        press(F7)
        W.page_ready = true
        until_phase("open")
        eq(W.S.screen.at.root, "journal", phase); eq(Run.errors(), "0 nil")
    end
end)

test("two keys in one frame: one thing is done; both that open it: the settings", function()
    local W = Run.world()
    frames(3)
    ui.keys_down[F7], ui.keys_down[F8] = true, true
    frame()
    ui.keys_down[F7], ui.keys_down[F8] = nil, nil
    until_phase("open")
    eq(W.S.screen.at.root, "settings"); eq(Run.held(), HELD)
    ui.keys_down[F], ui.keys_down[DOWN] = true, true
    frame()
    ui.keys_down[F], ui.keys_down[DOWN] = nil, nil
    frame()
    eq(Run.at(), "settings 3 general language", "the confirm, of what was chosen")
    ui.keys_down[BACK], ui.keys_down[F] = true, true
    frame()
    ui.keys_down[BACK], ui.keys_down[F] = nil, nil
    frame()
    eq(Run.at(), "settings 2 general", "back before all")
    ui.keys_down[F8], ui.keys_down[F7] = true, true
    frame()
    ui.keys_down[F8], ui.keys_down[F7] = nil, nil
    frames(3)
    eq(Run.at(), "settings 2 general", "to the journal and back"); eq(Run.phase(), "open")
    leave()
    all_well(W, "after both")
end)

test("a key that opens it and is one of its own opens it, and is its own there", function()
    for _, vk in ipairs({ F, KEY_R, ENTER, DEL }) do
        local W = Run.world({ settings = { settings_key = vk } })
        frames(3)
        press(vk)
        until_phase("open")
        eq(Run.at(), "settings 2 general", "opened by " .. vk)
        press(vk)
        eq(W.S.screen.want, "screen", vk .. ": it does not close it")
        eq(Run.at(), (vk == F or vk == ENTER) and "settings 3 general language" or vk == DEL
            and "settings 2 general, reset? no" or "settings 2 general", "it is its own")
        leave()
        all_well(W, "closed by Esc", { key = vk })
    end
    -- the same for the meter's key, which does nothing at all while the screen is there
    local W = Run.open("settings", { settings = { toggle_key = DOWN } })
    press(DOWN)
    eq(Run.at(), "settings 2 meter"); eq(W.S.hidden, false)
    leave()
    until_phase("closed")
    press(DOWN)
    eq(W.S.hidden, true, "in the world it hides the meter")
end)

-- What ends it without the player ---------------------------------------------------------------------

test("a pause taken away, a menu, the player gone, a load: closed in that frame, in whatever phase", function()
    local ends = {
        { "a menu of the game", function(W) W.G.menu(true) W.careless = true end,
            function(W) W.G.menu(false) frames(2) W.careless = false end },
        { "the player gone", function(W) W.was, W.player = W.player, nil end, function(W) W.player = W.was end },
        { "a load", function(W) W.was, W.player = W.player, nil Run.scene() end,
            function(W) W.player = W.was Run.scene() end },
        { "the pause gone", function(W) W.G.renew() end, function() end, held = true },
        { "the drawer lost", function() mod("ui/gfx").seen = function() return false end end, function(W)
            mod("ui/gfx").seen = function() return true end
        end },
    }
    for _, e in ipairs(ends) do
        for _, phase in ipairs(PHASES) do
            if not (e.held and (phase == "dark" or phase == "wait" or phase == "light")) then
                local W = into(phase)
                local what = e[1] .. " in " .. phase
                e[2](W)
                frame()
                eq(Run.phase(), nil, what .. ": gone in the frame"); eq(W.S.screen.want, nil, what)
                eq(W.G.ours(), 0, what .. ": no pause"); eq(W.G.hidden(), "", what .. ": the HUD")
                eq(W.cover, 0, what .. ": no black"); eq(W.page, nil, what .. ": no page")
                e[3](W)
                all_well(W, what)
            end
        end
    end
end)

test("a question up, a key waited for, a tab open: the same", function()
    for what, there in pairs({
        ["a question"] = function() press(DEL) eq(Run.at(), "settings 2 general, reset? no") end,
        ["a key waited for"] = function(W)
            W.S.screen.at.settings = { page = "keys", rows = { keys = "journal_key" } }
            press(F) press(F)
            eq(W.S.screen.waits, "journal_key")
        end,
    }) do
        local W = Run.open("settings")
        there(W)
        W.G.menu(true) W.careless = true
        frame()
        eq(Run.phase(), nil, what); eq(W.S.screen.waits, nil); eq(mod("ui/menu").capturing(), false, what)
        W.G.menu(false)
        frames(2)
        W.careless = false
        press(F8)
        until_phase("open")
        eq(W.S.screen.at.dialog, nil, what .. ": nothing of it is there the next time")
        eq(W.v.journal_key, F7)
    end
end)

test("a game that refuses the pause: closed, the HUD back, and the next press tries again", function()
    for _, how in ipairs({ true, "after" }) do
        local W = Run.world()
        frames(3)
        W.G.raising[require("stubs/pauses").REQUEST] = how
        W.careless = how == "after"
        press(F8)
        frames(120)
        eq(Run.phase(), nil, "given up"); eq(W.G.hidden(), "", "the HUD is back"); eq(W.S.screen.want, nil)
        W.G.raising = {}
        frames(60)
        eq(W.G.ours(), 0, "no pause is left")
        W.careless = false
        local errors = { errors = true }
        all_well(W, "the pause can be had again", errors)
    end
end)

test("the scripts reset in any phase: the game is given back, the settings and the fights are saved", function()
    for _, phase in ipairs(PHASES) do
        local W = into(phase, { fights = 1, settings = { history_file = true } })
        W.S.settings:set("damage_numbers_size", 1.3)
        W.S.history_write_due = true
        R.files[HISTORY_FILE] = nil
        Run.reset()
        eq(Run.held(), FREE, phase .. ": in that very moment")
        eq(R.json_files[SETTINGS_FILE].damage_numbers_size, 1.3, phase .. ": the settings")
        eq(R.files[HISTORY_FILE] ~= nil and #R.files[HISTORY_FILE] > 100, true, phase .. ": the fights")
        W.player = W.player
        Run.reload("new")
        ui.keys_down = {}
        frames(5)
        eq(Run.phase(), nil, phase .. ": the next load has no screen"); eq(W.v.damage_numbers_size, 1.3)
        all_well(W, phase .. ", after the reset")
    end
end)

test("the mod's file loaded again in the same Lua state, in any phase: the screen goes on, with one pause", function()
    for _, phase in ipairs(PHASES) do
        local W = into(phase, { fights = 1 })
        W = Run.reload()
        frames(2)
        W.page_ready = true
        if phase == "go" or phase == "light" then
            until_phase("closed")
        else
            until_phase("open")
            eq(Run.held(), HELD, phase); leave()
        end
        until_phase("closed")
        eq(W.S.history:count(), 1, phase .. ": the fights")
        all_well(W, phase .. ", loaded again")
    end
end)

test("no frame comes any more: the game's own update gives it back, and a frame later nothing is there", function()
    for _, phase in ipairs(PHASES) do
        local W = into(phase)
        W.no_frames, W.careless = true, true
        frames(40)
        eq(Run.held(), FREE, phase); eq(W.cover, 0, phase .. ": no black"); eq(W.page, nil, phase)
        W.no_frames, W.careless = false, false
        all_well(W, phase)
    end
end)

-- What raises -------------------------------------------------------------------------------------------

test("an error in the keys closes it, and the player is never left in a game that stands", function()
    local broken = {
        { "the gamepad", "main/pad_keys", "read" }, { "the mouse", "game/mouse", "read" },
        { "the choice", "screen_view", "act" }, { "the presses", "main/pad_keys", "pressed" },
        { "the settings", "settings_view", "act", function() press(DOWN) end },
    }
    for _, b in ipairs(broken) do
        local W = Run.open("settings")
        press(DOWN)
        eq(Run.at(), "settings 2 meter")
        local M = mod(b[2])
        local fn = M[b[3]]
        M[b[3]] = function() error("boom") end
        if b[4] then b[4]() else frame() end
        eq(Run.phase(), nil, b[1] .. ": gone"); eq(Run.held(), FREE, b[1]); eq(W.S.screen.want, nil, b[1])
        eq(Run.errors():find("boom", 1, true) ~= nil, true, b[1] .. ": told")
        eq(log():find("the screen is closed: an error in its keys", 1, true) ~= nil, true, b[1])
        frames(5)
        eq(Run.phase(), nil, b[1] .. ": and stays so")
        M[b[3]] = fn
        frame()
        eq(Run.at(), "journal 1", b[1] .. ": what the choice was on is forgotten, the error may be there")
        all_well(W, b[1], { errors = true })
        press(F8)
        eq(Run.at(), "settings 2 general", b[1])
    end
end)

test("the table of an enemy's weaknesses that only the newest fight has is on the card of an older one too", function()
    local W = Run.open("journal", { fights = 2 })
    local history = W.S.history
    local kinds = {}
    for i = 1, 2 do
        history:get(i).detail.weaknesses = nil
        for _, e in pairs(history:get(i).enemies) do kinds[i] = mod("fight").kind_key(e.actor) end
    end
    history:get(1).detail.weaknesses = { [kinds[2]] = { { place = "hard", mult = { 0.5, 1, 1, 1, 1, 1, 1, 1 } } } }
    press(DOWN) press(F)
    frames(20)
    eq(Run.at(), "journal 3 fight 2 enemies 1")
    eq(Run.has("Toughest Part"), true, "its row"); eq(Run.has("×0.5"), true, "its number")
    eq(Run.errors(), "0 nil")
end)

test("a choice past the last row, before its rows are counted, is on the last one, and its page is built once", function()
    local W = Run.open("journal", { fights = 1 })
    press(F)
    frames(20)
    local at, J = W.S.screen.at, mod("journal")
    at.tab = "enemies"
    frames(2)
    local build, built = J.enemies, 0
    J.enemies = function(...) built = built + 1 return build(...) end
    at.sel, W.S.screen.models.rows = 99, nil
    frames(5)
    J.enemies = build
    eq(at.sel, 1); eq(built, 1); eq(Run.errors(), "0 nil")
end)

test("an error in its drawing closes it, in every phase it is drawn in", function()
    for _, phase in ipairs({ "wait", "come", "open", "go" }) do
        local W = into(phase)
        local Dialog = mod("ui/screen_dialog")
        local draw = Dialog.draw
        Dialog.draw = function() error("boom") end
        frame()
        eq(Run.phase(), nil, phase); eq(Run.held(), FREE, phase)
        eq(Run.errors():find("boom", 1, true) ~= nil, true, phase .. ": told")
        Dialog.draw = draw
        W.page_ready = true
        all_well(W, phase, { errors = true })
    end
end)

test("a model that cannot be built is not tried again each frame; the others and the way back are there", function()
    local W = Run.open("journal", { fights = 2 })
    local Journal, JournalTabs = mod("journal"), mod("journal_tabs")
    local tries = 0
    JournalTabs.summary = function() tries = tries + 1 error("no summary") end
    press(DOWN)
    frames(30)
    eq(tries, 1, "tried once for this fight"); eq(Run.phase(), "open", "the screen stays")
    eq(Run.has("Goblin 1"), true, "the list is there")
    Journal.enemies = function() error("no enemies") end
    press(F)
    frames(20)
    eq(Run.at(), "journal 3 fight 2 enemies 1"); eq(Run.phase(), "open"); eq(Run.has("Skills"), true, "its tabs")
    press(RIGHT)
    frames(3)
    eq(Run.has("Standard Attacks"), true, "another tab is whole")
    press(BACK) leave()
    all_well(W, "closed", { errors = true })
end)

test("a model that raised once is built at the next press", function()
    for _, m in ipairs({ { "settings_view", "build", F8, "settings", "Fight Journal" },
            { "journal", "list", F7, "journal", "Goblin 2" }, { "journal_tabs", "summary", F7, "journal", "Party" } }) do
        local what = m[1] .. "." .. m[2]
        local W = Run.world()
        frames(3)
        Run.fight(3)
        local M, tries = mod(m[1]), 0
        local build = M[m[2]]
        M[m[2]] = function(...)
            tries = tries + 1
            if tries == 1 then error("once") end
            return build(...)
        end
        press(m[3])
        frames(60)
        eq(Run.has(m[5]), false, what .. ": not there")
        eq(log():find("once", 1, true) ~= nil, true, what .. ": told")
        if Run.phase() ~= nil then leave() end
        until_phase("closed")
        press(m[3])
        until_phase("open")
        eq(W.S.screen.at.root, m[4], what); eq(Run.has(m[5]), true, what .. ": all of it is there")
        eq(tries, 2, what .. ": built once more")
    end
end)

test("a damaged fight of the file: the list is there with a line for it, and the others are whole", function()
    local W = Run.world({ settings = { history_file = true } })
    frames(3)
    Run.fight(4)
    local history = json_decode(R.files[HISTORY_FILE])
    local key = next(history[2].enemies)
    history[2].enemies[key].actor = nil
    W = Run.open("journal", { settings = { history_file = true }, history = history })
    -- (the game of the tests has no names for the enemies of an earlier one: they are as they were met)
    for i, name in ipairs({ "Goblin 4", "Fight Over", "Goblin 2", "Goblin 1" }) do
        eq(W.S.screen.models.journal.list[i].name, name, "fight " .. i)
    end
    eq(Run.has("Fight Over, 0:01"), true, "down to the last one")
    press(DOWN)
    frames(5)
    eq(Run.has("No fights yet"), false); eq(Run.phase(), "open"); eq(Run.has("Fight Over, 0:01"), true, "on it too")
    press(DOWN) press(F)
    frames(20)
    eq(Run.at(), "journal 3 fight 3 enemies 1"); eq(W.S.screen.models.journal.body.rows[1].name, "Goblin 2")
    leave()
    until_phase("closed")
end)

-- The journal, open on a fight with these enemies, { { name, full health }, ... }, among the rows of its enemies. Their
-- names are asked of the game anew: rename(from, to), the models are built anew by it.
local function among_enemies(list)
    local W = Run.world()
    local told, Names = {}, mod("names")
    Names.enemy = function(_, base_id) return told[base_id] or "Unnamed Enemy" end
    frames(3)
    Run.battle(true)
    for i, e in ipairs(list) do
        local id = "ch22000" .. i .. "_00"
        told[id] = e[1]
        Run.blow(100, { victim = Run.char(id .. "_1", { name = e[1], id = 220000 + i, hostile = true, hp = e[2] }) })
        frame(0.5)
    end
    Run.battle(false)
    frame(3.1)
    frame()
    press(F7)
    until_phase("open")
    press(F)
    frames(20)
    return W, function(from, to)
        for id, name in pairs(told) do if name == from then told[id] = to end end
        mod("main/screen_frame").changed()
        frame()
    end
end

-- The fight of `snap` with one more enemy, larger than its others.
local function with_a_larger(snap)
    local copy, enemies = {}, { larger = { actor = { key = "larger", kind = "enemy", base_id = "ch220001_00",
        chara_id = 9 }, hp = 5000, max_hp = 5000 } }
    for k, v in pairs(snap) do copy[k] = v end
    for k, v in pairs(snap.enemies) do enemies[k] = v end
    copy.enemies = enemies
    return copy
end

test("an enemy that is chosen stays chosen when names told late make other rows of them", function()
    local W, rename
    local function chosen() return Run.at() .. " " .. W.S.screen.models.journal.body.card.name end
    local function begin()
        W, rename = among_enemies({ { "Goblin", 900 }, { "Hobgoblin", 800 }, { "Chief", 800 }, { "Wolf", 500 },
            { "Boar", 400 } })
        eq(chosen(), "journal 3 fight 1 enemies 1 Goblin")
        press(DOWN) press(DOWN) press(DOWN)
        eq(chosen(), "journal 3 fight 1 enemies 4 Wolf")
    end
    begin()
    rename("Chief", "Hobgoblin")
    eq(chosen(), "journal 3 fight 1 enemies 3 Wolf", "the row over it is gone")
    press(UP)
    eq(chosen(), "journal 3 fight 1 enemies 2 Hobgoblin", "the keys go on from there")
    rename("Hobgoblin", "Hob")
    eq(chosen(), "journal 3 fight 1 enemies 2 Hob", "another name, the same row")
    begin()
    press(RIGHT)
    eq(Run.at(), "journal 3 fight 1 skills 1")
    rename("Chief", "Hobgoblin")
    press(LEFT)
    eq(chosen(), "journal 3 fight 1 enemies 3 Wolf", "from another tab")
    begin()
    press(F7)
    until_phase("closed")
    rename("Chief", "Hobgoblin")
    press(F7)
    until_phase("open")
    press(F)
    eq(chosen(), "journal 3 fight 1 enemies 3 Wolf", "the screen opened anew")
    begin()
    press(F7)
    until_phase("closed")
    local history = W.S.history
    local before = history:get(1)
    local longer = with_a_larger(before)
    history:replace_newest(longer)
    mod("main/screen_frame").fight_kept(longer, before)
    press(F7)
    until_phase("open")
    press(F)
    eq(chosen(), "journal 3 fight 1 enemies 5 Wolf", "the fight went on")
    eq(Run.errors(), "0 nil")
end)

test("another fight with the same enemies begins at its first row", function()
    local W = among_enemies({ { "Goblin", 900 }, { "Wolf", 500 } })
    W.S.history:push(with_a_larger(W.S.history:get(1)))
    mod("main/screen_frame").changed()
    frame()
    eq(W.S.screen.models.journal.body.rows[2].name, "Goblin", "the larger one is over it")
    press(PGDN)
    press(PGUP)
    eq(Run.at(), "journal 3 fight 1 enemies 1", "not where the other fight has the first one of this")
end)

test("a session that cannot be summed up is left out: the settings and the fights are there", function()
    local W = Run.world()
    frames(3)
    Run.fight(3)
    W.S.session.total = function() error("no sum") end
    press(F8)
    until_phase("open")
    frames(30)
    eq(Run.phase(), "open"); eq(Run.at(), "settings 2 general")
    eq(Run.errors():match("^1 session: .*no sum$") ~= nil, true, "told")
    press(F7)
    frames(30)
    press(UP)
    eq(Run.at(), "journal 2 fight 1", "nothing is over the newest one"); eq(Run.has("Goblin 3"), true)
    eq(Run.errors():match("^1 "), "1 ", "told once")
    press(F7)
    all_well(W, "closed", { errors = true })
end)

test("an error of the example or of a page of the journal leaves out that alone, and is told once", function()
    local W = Run.open("settings")
    local Example = mod("ui/example")
    local draw = Example.draw
    Example.draw = function() return "no example" end
    press(DOWN) press(F)
    frames(30)
    eq(Run.phase(), "open"); eq(Run.errors(), "1 example: no example", "once")
    eq(Run.has("Meter Size"), true)
    Example.draw = draw
    press(F7)
    local Page = mod("ui/screen_journal")
    Page.list = function() error("no list") end
    frames(30)
    eq(Run.phase(), "open", "the journal's list"); eq(Run.errors():match("^2 journal: .*no list$") ~= nil, true)
    leave()
    all_well(W, "closed", { errors = true })
end)

-- A fight that is opened slides out to the right for a moment after the player has gone back from it.
test("the page that slides out is the one that was there or none, whatever is chosen meanwhile", function()
    local W = Run.open("journal", { fights = 3 })
    local at, Tabs, JournalTabs = W.S.screen.at, mod("ui/journal_tabs"), mod("journal_tabs")
    local drawn, pairs_seen = {}, 0
    for _, name in ipairs({ "summary", "session", "enemies", "skills", "defense" }) do
        local draw = Tabs[name]
        Tabs[name] = function(p, m)
            drawn[#drawn + 1] = m
            return draw(p, m)
        end
    end
    local all = {}
    for fight = 0, 2 do
        for _, id in ipairs(mod("journal").TABS) do
            if JournalTabs.has(id, fight == 0) then all[#all + 1] = { fight, id } end
        end
    end
    for _, from in ipairs(all) do
        for _, to in ipairs(all) do
            local what = table.concat(from, " ") .. " to " .. table.concat(to, " ")
            at.depth, at.fight, at.tab, at.back_tab, at.sel_tab, at.sel, at.sels = 3, from[1], from[2], nil, nil, 1, {}
            frames(15)
            local page = W.S.screen.models.journal.body
            eq(page ~= nil, true, what .. ": it is there")
            at.depth, at.fight, at.tab, at.sel_tab = 2, to[1], to[2], nil
            drawn = {}
            frames(15)
            for _, m in ipairs(drawn) do eq(m, page, what .. ": another page than the one that was there") end
            eq(#drawn > 0, from == to, what .. ": still seen as it goes")
            eq(Run.errors(), "0 nil", what)
            pairs_seen = pairs_seen + 1
        end
    end
    eq(pairs_seen, 11 * 11)
end)

test("the ways by which the player leaves an opened page for another one while it slides out: no error", function()
    local ways = {
        { "the session started over from its page", { UP, F, 20, KEY_R, UP, F } },
        { "from a fight to the session over it", { F, 20, BACK, UP } },
        { "from the session to the fight under it", { UP, F, 20, BACK, DOWN } },
        { "from a fight to the next one", { F, 20, BACK, DOWN } },
        { "closed, and opened again at once", { UP, F, 20, F7, F7 } },
        { "to the settings and back", { UP, F, 20, F8, F7 } },
        { "in again before it is out", { F, 20, BACK, F } },
        { "another tab, back, the session, in again", { F, 20, RIGHT, BACK, UP, F } },
    }
    for _, way in ipairs(ways) do
        local W = Run.open("journal", { fights = 3 })
        for _, step in ipairs(way[2]) do
            if step == 20 then frames(20) else press(step) end
        end
        frames(30)
        eq(Run.errors(), "0 nil", way[1])
        eq(W.S.screen.models.journal.body ~= nil, W.S.screen.at.depth == 3, way[1] .. ": the page of what is open")
    end
end)

test("an error of the entry file's own before the screen is drawn: closed at the end of that frame", function()
    for _, phase in ipairs(PHASES) do
        local W = into(phase)
        local Clock = getmetatable(W.S.clock).__index
        local fighting = Clock.fighting
        Clock.fighting = function() error("boom") end
        W.careless = true
        frame()
        W.careless = false
        eq(Run.held(), FREE, phase)
        Clock.fighting = fighting
        frame()
        eq(Run.phase(), nil, phase); eq(W.cover, 0, phase); eq(W.page, nil, phase)
        W.page_ready = true
        all_well(W, phase, { errors = true })
    end
end)

T.finish()
