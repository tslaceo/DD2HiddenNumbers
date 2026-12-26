package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local ui = require("stubs/ui")

local Hook, DebugLog, draw_failed, Gfx, S, values

-- The mod's files loaded anew, as after a script reset. R.logs: what REFramework's own log got.
local function world()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    R.new()
    ui.install()
    _G.DD2DM_HOOKS = nil                   -- where Hook counts the errors
    Hook = require("DD2DamageMeter/game/hook")
    DebugLog = require("DD2DamageMeter/main/debug_log")
    draw_failed = require("DD2DamageMeter/main/draw_failed")
    Gfx = require("DD2DamageMeter/ui/gfx")
    values = { debug = false }
    S = { window = {}, hold = {}, signs = {} }
    DebugLog.init({ S = S, settings = { values = values }, guard = pcall, data = "", stat_after_pause = 1 })
end

test("the third failed frame running switches that part off, and no other", function()
    world()
    for i = 1, 3 do
        eq(draw_failed.off("boss bar"), false, "before failure " .. i); eq(draw_failed.any(), false, "none is off")
        draw_failed("boss bar", "boom")
    end
    eq(draw_failed.off("boss bar"), true, "off"); eq(draw_failed.any(), true, "one is")
    eq(draw_failed.off("overlay"), false, "another one is not")
    draw_failed("overlay", "boom"); draw_failed("overlay", "boom")
    eq(draw_failed.off("overlay"), false, "each has its own count")
end)

test("two failed frames, a good one, two more: it stays on", function()
    world()
    for _ = 1, 5 do
        draw_failed("overlay", "boom")
        draw_failed.note("overlay", "boom")
        draw_failed.fine("overlay")
    end
    for _ = 1, 5 do
        draw_failed("overlay", "boom")
        draw_failed.note("overlay", "boom")
        draw_failed.note("overlay", nil)
    end
    eq(draw_failed.off("overlay"), false, "on")
    draw_failed.note("overlay", "boom"); draw_failed.note("overlay", "boom"); draw_failed.note("overlay", "boom")
    eq(draw_failed.off("overlay"), true, "three running")
end)

test("a loaded save brings every part back, with all of its three frames", function()
    world()
    for _ = 1, 3 do draw_failed("overlay", "boom") end
    draw_failed("boss bar", "boom"); draw_failed("boss bar", "boom")
    draw_failed.reset()
    eq(draw_failed.off("overlay"), false, "on again"); eq(draw_failed.any(), false, "all are")
    for _, where in ipairs({ "overlay", "boss bar" }) do
        draw_failed(where, "boom"); draw_failed(where, "boom")
        eq(draw_failed.off(where), false, where .. ": counted from the start")
        draw_failed(where, "boom")
        eq(draw_failed.off(where), true, where .. ": off again")
    end
end)

test("each error is counted as any other; that a part is off is told once in REFramework's log, without `debug`",
    function()
    world()
    for _ = 1, 5 do draw_failed("boss bar", "a nil value") end
    eq(Hook.info().errors, 5, "counted"); eq(Hook.info().last_error, "boss bar: a nil value", "the last one")
    eq(#R.logs, 1, "one line")
    eq(R.logs[1], "[DD2DamageMeter] boss bar: switched off after 3 failed frames running, until a save is loaded or "
        .. "the scripts are reset (a nil value)", "what it says")
    draw_failed.reset()
    for _ = 1, 3 do draw_failed("boss bar", "again") end
    eq(#R.logs, 2, "told again when it is off again")
end)

test("that the game's screen cannot be had is told in REFramework's log, without `debug`, and that it is over",
    function()
    world()
    local state, err = "opening", nil
    Gfx.state = function() return state, err, 0, nil end
    local function frames(to, why)
        state, err = to, why
        for _ = 1, 5 do DebugLog.note_renderer() end
    end
    frames("opening")
    frames("ready")
    eq(#R.logs, 0, "nothing to tell")
    frames("waiting", "no text")
    eq(table.concat(R.logs, "|"), "[DD2DamageMeter] renderer: waiting (no text)", "once")
    frames("waiting", "not ready after 10 s")
    eq(#R.logs, 1, "another reason meanwhile is debug.log's")
    frames("ready")
    eq(R.logs[2], "[DD2DamageMeter] renderer: ready", "over")
    for _ = 1, 100 do
        frames("waiting", "no text")
        frames("ready")
    end
    eq(#R.logs, 20, "no more than that in a game session")
end)

-- The frames of the parts (main/bars_frame.lua) with drawings that raise.

local BAR = { character = {}, x = 100, y = 50, width = 200 }

-- BarsFrame over stand-ins for the drawing: draws[where] counts the frames drawn, broken[where]: its error.
local function bars_frame()
    world()
    local draws, broken = {}, {}
    local function stand_in(where)
        return function()
            draws[where] = (draws[where] or 0) + 1
            return broken[where]
        end
    end
    local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
    local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
    EnemyBars.draw, EnemyBars.draw_boss = stand_in("enemy bars"), stand_in("boss bar")
    PlayerNumbers.draw = stand_in("player numbers")
    PlayerNumbers.px = function() return 15 end
    local MealTime = require("DD2DamageMeter/ui/meal_time")
    local as_large_as
    MealTime.draw = function(_, _, _, px)
        as_large_as = px
        return stand_in("meal time")()
    end
    require("DD2DamageMeter/ui/ailment_time").draw = stand_in("ailment time")
    require("DD2DamageMeter/ui/buildup_bars").draw = stand_in("buildup bars")
    require("DD2DamageMeter/ui/boss_signs").draw = stand_in("boss signs")
    require("DD2DamageMeter/game/actors").health = function() return 50, 100 end
    require("DD2DamageMeter/game/actors").cached = function() return nil end
    require("DD2DamageMeter/game/buildup").read = function() return nil end
    require("DD2DamageMeter/game/player_vitals").read = function() return {} end
    require("DD2DamageMeter/game/fade").up = function() return false end
    require("DD2DamageMeter/signs_model").build = function() return {} end
    local gauges = require("DD2DamageMeter/game/gauges")
    gauges.mark = function() return "mark" end
    gauges.signs = function() return { left = 1, right = 2 } end
    gauges.icons = function() return {} end
    local BarsFrame = require("DD2DamageMeter/main/bars_frame")
    values.player_numbers, values.signs_status = "on", "all"
    BarsFrame.init({ S = S, settings = { values = values }, log_line = function() end,
        player_character = function() return nil end })
    local function frame()
        BAR.hp, BAR.mark = nil, nil
        BarsFrame.enemy_bars_frame({ BAR })
        eq(BAR.hp, 50, "the HP is read whatever is drawn"); eq(BAR.mark, "mark", "the bar is marked")
        BAR.hp = nil
        BarsFrame.boss_bar_frame(BAR)
        eq(BAR.hp, 50, "the boss's too")
        BarsFrame.signs_frame(1, BAR)
        BarsFrame.buildup_frame(1)
        BarsFrame.player_frame(1, {}, { left = 60 }, {})
    end
    return frame, draws, broken, function() return as_large_as end
end

test("a part over the game's bars that raises is drawn three times, the others go on; a loaded save has it back",
    function()
    local PARTS = { "enemy bars", "boss bar", "buildup bars", "boss signs", "player numbers", "meal time",
        "ailment time" }
    for _, bad in ipairs(PARTS) do
        local frame, draws, broken = bars_frame()
        broken[bad] = "boom"
        for _ = 1, 10 do frame() end
        for _, where in ipairs(PARTS) do eq(draws[where], where == bad and 3 or 10, bad .. " raises: " .. where) end
        draw_failed.reset()
        broken[bad] = nil
        for _ = 1, 4 do frame() end
        eq(draws[bad], 7, bad .. ": back"); eq(draw_failed.any(), false, "all are on")
    end
end)

test("the time of the meal goes by the size of the player's numbers only while they are drawn", function()
    local frame, _, broken, as_large_as = bars_frame()
    frame()
    eq(as_large_as(), 15, "theirs")
    broken["player numbers"] = "boom"
    for _ = 1, 4 do frame() end
    eq(as_large_as(), nil, "they are off: none")
end)

T.finish()
