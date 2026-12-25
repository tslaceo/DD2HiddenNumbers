package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The meter moved by the player from its row of the settings, in the running mod (main/move_meter.lua, with
-- ui/move_hints.lua): out into the paused world, with an example's numbers or the open fight's, by the arrows, the
-- gamepad's cross or the mouse; its place is the settings' only by a confirm, and whatever else ends it is a cancel.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local json_decode = require("json_decode")
local Run = require("running_mod")
local ui, R, B = Run.ui, Run.R, Run.B
local HELD, FREE = Run.HELD, Run.FREE
local frame, frames, press, until_phase = Run.frame, Run.frames, Run.press, Run.until_phase

local LEFT, UP, RIGHT, DOWN = 0x25, 0x26, 0x27, 0x28
local F, ENTER, BACK, ESC, F6, F7, F8 = 0x46, 0x0D, 0x08, 0x1B, 0x75, 0x76, 0x77
local OVERLAY = "DD2DamageMeter overlay"
local SETTINGS_FILE, HISTORY_FILE = "DD2DamageMeter/settings.json", "DD2DamageMeter/history.json"
local SHOWN = "1 pause, bits , no lines"       -- held, with the game's HUD to be seen, but no spoken line

local W

local function mod(name) return require("DD2DamageMeter/" .. name) end
local function kept() return W.v.window_x .. " " .. W.v.window_y end

-- Where the meter is drawn in this frame, "x y"; nil: it is not.
local function stands()
    if ui.find("begin_window", OVERLAY) == nil then return nil end
    local p = ui.places[OVERLAY]
    return string.format("%.0f %.0f", p.x, p.y)
end

local function example() return Run.has("Example") end
local function line() return Run.text("Done") ~= nil and Run.text("Cancel") ~= nil and Run.text("Move") ~= nil end

-- A world with the screen open on the meter's row, and the confirm on it.
local function moving(o)
    W = Run.open("settings", o)
    if o and o.ready then o.ready() end
    W.S.screen.at.settings = { page = "meter", inside = true, rows = { meter = "move_meter" } }
    W.S.screen.at.depth = 3
    frame()
    press(ENTER)
    until_phase("move")
    frames(20)
    eq(line(), true, "the line of the keys")
end

local function hold(keys, n)
    for _, vk in ipairs(keys) do ui.keys_down[vk] = true end
    frames(n)
    for _, vk in ipairs(keys) do ui.keys_down[vk] = nil end
    frame()
end

-- What a fight, the journal, its session, the damage numbers and the file know.
local function known()
    local S = W.S
    local total = S.session:total()
    return table.concat({ tostring(S.fight), S.history:count(), total and total.session.fights or 0, #S.numbers.items,
        tostring(R.files[HISTORY_FILE]), S.mode, tostring(S.hidden), tostring(S.history_write_due) }, " ")
end

test("out into the paused world and back onto the same row; the arrows move it, a confirm keeps it", function()
    W = Run.open("settings")
    local before = known()
    W.S.screen.at.settings, W.S.screen.at.depth = { page = "meter", inside = true, rows = { meter = "move_meter" } }, 3
    frame()
    eq(stands(), nil, "no meter on the screen")
    press(ENTER)
    until_phase("move")
    eq(W.page, nil, "the page is gone"); eq(Run.held(), SHOWN, "the HUD is there")
    frames(70)
    eq(W.cover, 0, "no black over the world")
    eq(stands(), "40 20", "where the settings have it"); eq(example(), true, "with an example's numbers")
    eq(Run.has("Guts"), true, "of this party"); eq(line(), true)
    press(RIGHT) press(RIGHT) press(DOWN) press(UP) press(DOWN)
    frame()
    eq(stands(), "42 21", "a pixel a press"); eq(kept(), "40 20", "the settings know nothing yet")
    press(F)
    eq(kept(), "42 21", "kept"); eq(W.S.screen.want, "screen")
    until_phase("open")
    eq(Run.at(), "settings 3 meter move_meter", "on the same row"); eq(Run.held(), HELD)
    eq(stands(), nil, "no meter"); eq(example() and line(), false); eq(known(), before, "nothing else knows of it")
    Run.leave()
    until_phase("closed")
    frames(3)
    eq(stands(), nil, "nor in the world: there is no fight"); eq(Run.held(), FREE)
    frames(330)
    eq(R.json_files[SETTINGS_FILE].window_x, 42, "saved"); eq(Run.errors(), "0 nil")
end)

test("the longer the arrows are held the faster it goes; two across, two against each other nowhere", function()
    moving()
    local function at() return W.S.move.x, W.S.move.y end
    ui.keys_down[RIGHT] = true
    local last, steps = at(), {}
    for i = 1, 90 do
        frame()
        steps[i] = at() - last
        last = at()
    end
    near(steps[1], 1, 1e-9, "a pixel at once"); near(steps[10], 0, 1e-9, "a moment to let it go")
    eq(steps[20] > 0.5 and steps[20] < 5, true, "then slowly: " .. steps[20])
    for i = 20, 60 do eq(steps[i] >= steps[i - 1], true, "never slower: " .. i) end
    eq(steps[60] > 8, true, "ever faster: " .. steps[60])
    -- turned about: slowly again
    ui.keys_down[RIGHT], ui.keys_down[LEFT] = nil, true
    frame()
    near(at() - last, -1, 1e-9, "a pixel back")
    frames(40)
    ui.keys_down[LEFT] = nil
    frames(2)
    local x, y = at()
    hold({ LEFT, DOWN }, 40)
    local x1, y1 = at()
    eq(x1 < x - 20, true, "left"); near(x - x1, y1 - y, 1e-9, "and as far down")
    hold({ LEFT, RIGHT }, 40)
    near(at(), x1, 1e-9, "left and right: it stays")
    eq(Run.errors(), "0 nil")
end)

test("a larger display: a press and the speed are larger alike; a smaller one: as at 1920 x 1080", function()
    for _, d in ipairs({ { 1280, 720, 1 }, { 3840, 2160, 2 }, { 3440, 1440, 4 / 3 } }) do
        moving({ display = d })
        local x = W.S.move.x
        press(RIGHT)
        near(W.S.move.x - x, d[3], 1e-9, d[1] .. ": a press")
        x = W.S.move.x
        hold({ RIGHT }, 60)
        -- the first step, and from 60 a second to 1300 within 1.2 s, for all but the first quarter of this second
        near((W.S.move.x - x) / d[3], 1 + 60 * 0.75 + 1240 * 0.75 ^ 3 / (3 * 1.2 ^ 2), 6, d[1] .. ": held for a second")
    end
end)

-- What ends the moving: what the player does, whether the place is kept, and what there is after it.
local OUTS = {
    { "F", function() press(F) end, keeps = true, to = "settings" },
    { "Enter", function() press(ENTER) end, keeps = true, to = "settings" },
    { "Backspace", function() press(BACK) end, to = "settings" },
    { "the right button", function() Run.right() end, to = "settings" },
    { "the circle", function() Run.pad(B.circle) end, to = "settings" },
    { "the cross", function() Run.pad(B.cross) end, keeps = true, to = "settings" },
    { "Esc", function() press(ESC) end, to = "settings" },
    { "Esc, held on", function() hold({ ESC }, 120) end, to = "settings" },
    { "Esc, twice", function() press(ESC) press(ESC) end },
    { "the settings' key", function() press(F8) end },
    { "L1 + R3", function() Run.chord() end },
    { "the journal's key", function() press(F7) end, to = "journal" },
    { "a menu of the game", function()
        W.careless = true
        W.G.menu(true)
        frame()
        eq(stands(), nil, "nothing over the menu")
        W.G.menu(false)
        frames(2)
        W.careless = false
    end },
    { "a load", function()
        local player = W.player
        W.player = nil
        Run.scene()
        frames(3)
        W.player = player
        Run.scene()
        frame()
    end },
    { "REFramework's menu opened", function()
        ui.drawing_ui = true
        frames(2)
        ui.drawing_ui = false
    end, to = "settings" },
    { "an error of the meter's drawing", function()
        local Overlay = mod("ui/overlay")
        local draw = Overlay.draw
        Overlay.draw = function() Overlay.draw = draw return {}, "it broke" end
        frames(2)
    end, to = "settings", errors = true },
    { "an error of the line's drawing", function()
        local Screen = mod("ui/screen")
        local hint_line = Screen.hint_line
        Screen.hint_line = function() Screen.hint_line = hint_line error("it broke") end
        frames(2)
    end, to = "settings", errors = true },
}

test("whatever ends the moving: the meter where it belongs, the keys and the game as they were", function()
    for _, engine in ipairs({ false, true }) do
        for _, o in ipairs(OUTS) do
            if not (engine and o.errors) then
                local what = (engine and "drawn by the game: " or "") .. o[1] .. ": "
                W = Run.open("settings", { engine = engine })
                W.S.screen.at.settings = { page = "meter", inside = true, rows = { meter = "move_meter" } }
                W.S.screen.at.depth = 3
                frame()
                local home, before = kept(), known()
                press(ENTER)
                until_phase("move")
                hold({ RIGHT, DOWN }, 40)
                local there = stands()
                eq(there ~= home, true, what .. "moved")
                o[2]()
                eq(kept(), o.keeps and there or home, what .. "the settings")
                if o.to then
                    until_phase("open")
                    eq(W.S.screen.at.root, o.to, what .. "what is there after it"); eq(Run.held(), HELD, what)
                    if o.to == "settings" then
                        eq(Run.at(), "settings 3 meter move_meter", what .. "the same row")
                        press(UP)
                        eq(Run.at(), "settings 3 meter bar_size", what .. "the arrows are the screen's again")
                    end
                    Run.leave()
                end
                until_phase("closed")
                frames(3)
                eq(W.S.move, nil, what .. "over"); eq(kept(), o.keeps and there or home, what .. "still")
                eq(Run.held(), FREE, what); eq(known(), before, what .. "nothing else knows of it")
                Run.battle(true)
                Run.blow(100)
                frames(10)
                eq(stands(), o.keeps and there or home, what .. "a fight's meter is where it belongs")
                if not engine then eq(example(), false, what .. "with its own numbers") end
                if not o.errors then eq(Run.errors(), "0 nil", what) end
            end
        end
    end
end)

test("Esc in the black on the way to the meter closes the screen, and nothing is moved", function()
    local ways = {
        ["the screen going"] = function() eq(W.cover > 0 and W.cover < 1, true, "not black yet") end,
        ["all black"] = function() while W.cover < 1 do frame() end end,
        ["the black still waiting"] = function()
            W = Run.world()
            frames(3)
            W.page_ready = false
            press(F8)
            until_phase("wait")
            mod("main/move_meter").start()
            W.S.screen.want = "move"
            frame()
        end,
    }
    for what, go in pairs(ways) do
        W = Run.open("settings")
        W.S.screen.at.settings = { page = "meter", inside = true, rows = { meter = "move_meter" } }
        W.S.screen.at.depth = 3
        frame()
        press(ENTER)
        go()
        eq(Run.phase(), what == "the black still waiting" and "wait" or "go", what)
        eq(W.S.screen.want, "move", what .. ": the meter is wanted")
        local home = kept()
        press(ESC)
        eq(W.S.screen.want, nil, what .. ": closed")
        until_phase("closed")
        frames(2)
        eq(Run.held(), FREE, what); eq(W.S.move, nil, what .. ": no meter is moved"); eq(kept(), home, what)
        eq(Run.errors(), "0 nil", what)
    end
end)

test("the scripts reset while it is moved: the game is given back, the next load knows nothing of it", function()
    moving()
    hold({ RIGHT }, 30)
    Run.reset()
    eq(Run.held(), FREE, "given back")
    W = Run.reload("new")
    frames(30)
    eq(W.S.move, nil); eq(stands(), nil, "no example"); eq(kept(), "40 20", "its place"); eq(Run.errors(), "0 nil")
    -- the same file again in the same Lua state
    moving()
    hold({ RIGHT }, 30)
    W = Run.reload()
    frame()
    eq(W.S.move, nil, "not moved any more"); eq(kept(), "40 20")
    until_phase("open")
    eq(Run.at(), "settings 3 meter move_meter", "the screen is there again, on its row")
    Run.leave()
    until_phase("closed")
    eq(Run.held(), FREE); eq(Run.errors(), "0 nil")
end)

test("moved during a fight the meter is the fight's own window; the fight stands and goes on after it", function()
    W = Run.world()
    Run.battle(true)
    frames(3)
    Run.blow(1000)
    frames(10)
    local fight = W.S.fight
    press(F8)
    until_phase("open")
    local t = W.S.t
    W.S.screen.at.settings, W.S.screen.at.depth = { page = "meter", inside = true, rows = { meter = "move_meter" } }, 3
    frame()
    press(ENTER)
    until_phase("move")
    frames(5)
    eq(example(), false, "no example"); eq(Run.has("Goblin"), true, "the fight's enemy")
    hold({ DOWN }, 40)
    local there = stands()
    press(ENTER)
    until_phase("open")
    eq(W.S.t, t, "the world's time stood")
    press(F8)
    until_phase("closed")
    frames(5)
    eq(W.S.fight, fight, "the fight goes on"); eq(stands(), there, "its meter in the new place")
    eq(fight.actors[mod("game/actors").of(W.player).key].dealt, 1000, "with its one blow"); eq(Run.errors(), "0 nil")
end)

test("with a summary to show the example stands in for it, by the switches of the live window", function()
    W = Run.world({ settings = { live_heal = false, show_allies = false, live_other = false, history_file = true } })
    frames(3)
    Run.fight(1)
    eq(Run.has("Fight Over"), true, "its summary in the world")
    local place = stands()
    press(F8)
    until_phase("open")
    local before = known()
    W.S.screen.at.settings, W.S.screen.at.depth = { page = "meter", inside = true, rows = { meter = "move_meter" } }, 3
    frame()
    press(ENTER)
    until_phase("move")
    frames(5)
    eq(example(), true, "the example"); eq(Run.has("Fight Over"), false, "not the summary")
    eq(Run.has(mod("i18n").t("damage_to_party")), true, "a block that is on"); eq(Run.has("Healing"), false, "one off")
    press(BACK)
    until_phase("open")
    Run.leave()
    until_phase("closed")
    frames(3)
    eq(Run.has("Fight Over"), true, "the summary again"); eq(stands(), place); eq(known(), before, "one fight still")
    eq(Run.errors(), "0 nil")
end)

test("in a talk it is moved as ever, and is not seen again before the talk is over", function()
    moving({ fights = 1, ready = function() W.talk.on = true end })
    eq(stands(), "40 20", "there to be moved")
    press(RIGHT)
    frame()
    eq(stands(), "41 20", "moved")
    press(F)
    until_phase("open")
    Run.leave()
    for _ = 1, 300 do
        frame()
        eq(stands(), nil, "back in the talk: none")
    end
    eq(Run.phase(), nil, "the screen is gone")
    W.talk.on = false
    frame()
    eq(stands(), "41 20", "the summary, at its new place"); eq(Run.errors(), "0 nil")
end)

test("left where it was the meter keeps a place that this display has no room for", function()
    for _, out in ipairs({ ENTER, BACK }) do
        moving({ settings = { window_x = 3000, window_y = 1300 } })
        local x, y = stands():match("(%d+) (%d+)")
        eq(tonumber(x) < 1920 - 200 and tonumber(y) < 1080 - 100, true, "all of it is seen: " .. stands())
        press(out)
        until_phase("open")
        eq(kept(), "3000 1300", "the settings' place is the same")
    end
end)

test("the display changes while it is moved: it is inside of the new one; cancelled it is where the settings say",
    function()
    moving()
    hold({ RIGHT, DOWN }, 150)
    ui.display = { x = 1280, y = 720 }
    frames(3)
    local x, y = stands():match("(%d+) (%d+)")
    eq(tonumber(x) < 1280 - 150 and tonumber(y) < 720 - 80, true, "inside: " .. stands())
    press(BACK)
    ui.display = { x = 1920, y = 1080 }
    until_phase("open")
    Run.leave()
    until_phase("closed")
    Run.battle(true)
    Run.blow(100)
    frames(5)
    eq(stands(), "40 20", "where it was"); eq(Run.errors(), "0 nil")
end)

-- REFramework's menu is open from before, and its mouse takes the meter.
local function with_the_menu(o)
    o = o or {}
    o.ready = function() ui.drawing_ui = true frame() end
    moving(o)
end

local function drag(x, y)
    ui.mouse_down = true
    frame()
    ui.places[OVERLAY] = { x = x, y = y }
    frames(2)
    ui.mouse_down = false
    frames(2)
end

test("the mouse with REFramework's menu: the meter goes where it is dragged, all of it in the picture", function()
    with_the_menu()
    drag(700.4, 200)
    eq(stands(), "700 200", "where it was let go"); eq(kept(), "40 20", "the settings know nothing yet")
    drag(-50, 5000)
    local x, y = stands():match("(%-?%d+) (%d+)")
    eq(tonumber(x) >= 0 and tonumber(x) < 30, true, "not beyond the left: " .. x)
    eq(tonumber(y) < 1080 - 100, true, "nor the bottom: " .. y)
    drag(600, 300)
    -- while it is held no confirm counts, and none is remembered
    ui.mouse_down = true
    frame()
    ui.places[OVERLAY] = { x = 640, y = 320 }
    frame()
    press(ENTER)
    frames(3)
    eq(W.S.screen.want, "move", "held"); eq(kept(), "40 20")
    ui.mouse_down = false
    frames(3)
    eq(W.S.screen.want, "move", "let go: that confirm is not remembered")
    press(ENTER)
    eq(kept(), "640 320", "now it is")
    until_phase("open")
    eq(Run.held(), HELD); eq(Run.errors(), "0 nil")
    ui.drawing_ui = false
    frame()
end)

test("a confirm in the very frame the mouse lets it go, or just after: the new place", function()
    for later = 0, 2 do
        with_the_menu()
        ui.mouse_down = true
        frame()
        ui.places[OVERLAY] = { x = 700, y = 200 }
        frame()
        ui.mouse_down = false
        frames(later)
        press(ENTER)
        eq(W.S.screen.want, "screen", later .. " frames later: done"); eq(kept(), "700 200", later .. ": the new place")
        ui.drawing_ui = false
        frame()
    end
end)

test("a cancel while the mouse still holds it: back at once, and letting go of it moves nothing", function()
    with_the_menu()
    ui.mouse_down = true
    frame()
    ui.places[OVERLAY] = { x = 700, y = 200 }
    frame()
    press(BACK)
    for i = 1, 5 do                            -- imgui goes on taking the window along
        ui.places[OVERLAY] = { x = 700 + i, y = 200 }
        frame()
        eq(stands() == nil or stands() == "40 20", true, "not with the mouse: " .. tostring(stands()))
    end
    ui.mouse_down = false
    until_phase("open")
    frames(3)
    eq(kept(), "40 20", "the settings as they were"); eq(Run.errors(), "0 nil")
    ui.drawing_ui = false
    frame()
end)

test("at every edge all of it is to be seen, its ornament too", function()
    for _, engine in ipairs({ false, true }) do
        for _, size in ipairs({ 1, 1.5 }) do
            local what = (engine and "drawn by the game " or "") .. size .. ": "
            moving({ engine = engine or nil, settings = { meter_size = size }, ready = engine and function()
                line = function() return true end
            end or nil })
            local function at_edge(keys)
                hold(keys, 200)
                local left, right, down = mod("ui/overlay").extent()
                local x, y = stands():match("(%d+) (%d+)")
                return tonumber(x), tonumber(y), left, right, down
            end
            local x, y, left = at_edge({ LEFT, UP })
            eq(x, math.ceil(left), what .. "the left"); eq(y, 0, what .. "the top")
            local _, right, down
            x, y, _, right, down = at_edge({ RIGHT, DOWN })
            eq(x, math.floor(ui.display.x - right), what .. "the right")
            eq(y, math.floor(ui.display.y - down), what .. "the bottom"); eq(Run.errors(), "0 nil", what)
        end
    end
end)

test("the gamepad alone: its cross moves it; what is held on moves nothing after it", function()
    W = Run.open("settings")
    Run.pad(B.down)
    Run.pad(B.cross)
    for _ = 1, 10 do
        if Run.at() == "settings 3 meter move_meter" then break end
        Run.pad(B.down)
    end
    eq(Run.at(), "settings 3 meter move_meter")
    Run.pad(B.cross)
    until_phase("move")
    frames(5)
    local x, y = W.S.move.x, W.S.move.y
    W.G.buttons = B.right | B.down
    frames(60)
    eq(W.S.move.x > x + 50, true, "right"); near(W.S.move.x - x, W.S.move.y - y, 1e-9, "and down")
    W.G.buttons = B.down | B.cross             -- confirmed with the cross still held down
    frame()
    eq(W.S.screen.want, "screen", "done")
    W.G.buttons = B.down
    until_phase("open")
    frames(60)
    eq(Run.at(), "settings 3 meter move_meter", "it moves no choice")
    W.G.buttons = 0
    frames(3)
    Run.pad(B.up)
    eq(Run.at(), "settings 3 meter bar_size", "the next press does"); eq(Run.errors(), "0 nil")
end)

test("where the game does not show its HUD under the pause its places are framed, but not at once", function()
    local function rects()
        local n = 0
        for _, c in ipairs(W.rec.calls_of("add_rect")) do n = n + (c.color >> 24 > 0 and 1 or 0) end
        return n
    end
    -- the bars are there: no frame ever
    W = Run.open("settings")
    local gauges = mod("game/gauges")
    gauges.player = function() return { alpha = 1 } end
    W.S.screen.at.settings, W.S.screen.at.depth = { page = "meter", inside = true, rows = { meter = "move_meter" } }, 3
    frame()
    press(ENTER)
    until_phase("move")
    for _ = 1, 90 do
        frame()
        eq(rects(), 0, "with the HUD there is none")
    end
    -- they go: the frames come
    gauges.player = function() return { alpha = 0 } end
    frames(30)
    eq(rects(), 3, "without it all")
    gauges.player = function() return nil end
    frames(5)
    eq(rects(), 3, "nor when nothing is known of it")
    gauges.player = function() error("no bars") end
    frames(5)
    eq(Run.phase(), "move", "an error of that ends nothing")
    gauges.player = function() return { alpha = 1 } end
    frames(30)
    eq(rects(), 0, "gone as it is there")
end)

test("the meter's own key and its time to hide do nothing to it meanwhile", function()
    moving({ settings = { summary_autohide = 5 } })
    press(F6)
    frames(3)
    eq(stands(), "40 20", "still there"); eq(W.S.hidden, false)
    frames(600)
    eq(stands(), "40 20", "ten seconds later too"); eq(Run.held(), SHOWN); eq(Run.errors(), "0 nil")
end)

T.finish()
