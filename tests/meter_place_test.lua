package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- Where the meter stands while no player has moved it (settings.lua, ui/overlay.lua): at the right of the picture, on
-- every display and at every size, clear of the boss's bar, with room for the largest one; and that nothing of a
-- character's details, which can be wider, is out of the picture, wherever the meter is. In the running mod: see
-- move_meter_test.lua and picture_test.lua.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local ExampleFight = require("DD2DamageMeter/example_fight")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")
local Bounds = require("window_bounds")
local every_part = require("every_part")
local rec = require("stubs/native").install()

local OVERLAY = "DD2DamageMeter overlay"

-- { width, height, the top of the meter at 100 % }
local DISPLAYS = { { 1280, 720, 86 }, { 1280, 800, 166 }, { 1366, 768, 134 }, { 1440, 900, 232 }, { 1600, 900, 242 },
    { 1680, 1050, 271 }, { 1920, 1080, 310 }, { 1920, 1200, 310 }, { 2560, 1440, 413 }, { 3440, 1440, 413 },
    { 3840, 2160, 620 } }

local function unit(d) return math.min(d[1] / 1920, d[2] / 1080) end
local function name_of(d) return d[1] .. "x" .. d[2] end

local function put(d) ui.display = { x = d[1], y = d[2] } end

-- Everything anew on the display d, with the settings `saved` in the file; the texts as wide as the game's.
local function fresh(d, saved)
    ui.reset()
    put(d)
    rec.width, rec.icons = Bounds.width, {}
    Gfx.fake(rec)
    Overlay.reset()
    local s = Settings.load({ read = function() return saved end, write = function(t) saved = t end })
    s:follow_display((Gfx.factor()))
    return s
end

local function frame(state, s)
    rec.clear()
    ui.clear_calls()
    local actions, err = Overlay.draw(state, s)
    eq(err, nil, "drawn")
    return actions
end

local function frames(state, s, n)
    for _ = 1, n do frame(state, s) end
end

-- Where the window is and, of what is seen, its box: { x0, y0, x1, y1 }.
local function stands()
    local p = ui.places[OVERLAY]
    return p.x .. " " .. p.y
end

local function seen()
    local left, right, down, x, y = Overlay.extent()
    return { x - left, y, x + right, y + down }
end

-- The largest meter in a fight and after it.
local function largest()
    local live, summary = ExampleFight.largest(nil, nil, { i18n = i18n })
    return { mode = "live", live = live, fight = 1 }, { mode = "summary", summary = summary }
end

local function example() return { mode = "live", live = ExampleFight.model({}, nil, { i18n = i18n }), fight = 1 } end

test("a meter no player has moved: its right end is as far from the picture's as the game's HUD is large, its top "
    .. "under the lines of experience", function()
    for _, d in ipairs(DISPLAYS) do
        local s = fresh(d)
        for _, state in ipairs({ example(), select(2, largest()) }) do
            frame(state, s)
            local x, y = stands():match("^(%d+) (%d+)$")
            eq(tonumber(y), d[3], name_of(d) .. ": its top, in the first frame")
            local gap = d[1] - seen()[3]
            eq(gap >= 20 * unit(d) and gap < 20 * unit(d) + 1, true, name_of(d) .. ": its right end: " .. gap)
            eq(table.concat({ Overlay.place(s) }, " "), x .. " " .. y, name_of(d) .. ": told as it is")
        end
    end
    local s = fresh({ 1920, 1080 })
    frame(example(), s)
    eq(stands(), "1454 310"); eq(s.values.window_x .. " " .. s.values.window_y, "1454 310", "the settings' numbers")
end)

test("the largest meter ends in the picture; where it is that which holds the top up, right over the edge", function()
    local held = 0
    for _, lang in ipairs({ "en", "ru" }) do
        i18n.set(lang)
        for _, case in ipairs({ { 1, DISPLAYS }, { 1.1, { { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 } } } }) do
            for _, d in ipairs(case[2]) do
                local where = string.format("%s, %s x%g: ", lang, name_of(d), case[1])
                local s = fresh(d, every_part({ meter_size = case[1] }))
                local live, summary = largest()
                frame(summary, s)
                local k, box = unit(d), seen()
                local under = d[2] - box[4]
                eq(under >= 10 * k - 0.01, true, where .. "the summary: " .. under)
                if box[2] < math.floor(310 * k) then
                    held = held + 1
                    eq(under < 10 * k + 1, true, where .. "no higher than it has to be: " .. under)
                end
                frame(live, s)
                eq(d[2] - seen()[4] > under, true, where .. "the fight's is lower")
            end
        end
    end
    i18n.set("en")
    eq(held, 14, "displays where it has to be higher")
end)

test("a larger or a smaller one keeps its right end: it grows to the left, and up where it has to", function()
    for _, d in ipairs(DISPLAYS) do
        local s, state, usual = fresh(d), example(), nil
        for _, size in ipairs({ 1, 0.5, 0.8, 1.2, 1.5, 2, 1 }) do
            s:set("meter_size", size)
            local where = name_of(d) .. string.format(" x%g: ", size)
            frame(state, s)
            for _ = 1, 8 do                    -- on a low display a large one takes a few frames to its size
                local box, k = seen(), unit(d)
                local gap = d[1] - box[3]
                eq(gap >= 20 * k and gap < 20 * k + 1, true, where .. "its right end: " .. gap)
                eq(box[2] >= math.floor(20 * k) and box[2] <= 310 * k, true, where .. "its top: " .. box[2])
                frame(state, s)
            end
            if size == 1 then
                usual = usual or stands()
                eq(stands(), usual, where .. "where it was")
            end
        end
    end
    local s = fresh({ 1920, 1080 }, { meter_size = 1.5 })
    frame(example(), s)
    eq(stands(), "1235 20", "150 % on 1920 x 1080")
end)

test("nothing that comes or goes in a fight moves it, nor do the blocks and the thickness of the bars", function()
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 } }) do
        local s = fresh(d, every_part())
        local live, summary = largest()
        local state = example()
        frame(state, s)
        local place = stands()
        frame(state, fresh(d))
        eq(stands(), place, "a new install, which shows less of it")
        frame(state, s)
        for _, step in ipairs({ state, live, summary, state }) do
            for _, set in ipairs({ {}, { live_taken = false, live_heal = false, summary_enemies = false },
                    { bar_size = 1.5 }, { bar_size = 1, live_taken = true, live_heal = true, summary_enemies = true } }) do
                for key, value in pairs(set) do s:set(key, value) end
                frame(step, s)
                eq(stands(), place, name_of(d)); eq(#ui.calls_of("set_next_window_pos"), 0, "not put anew")
            end
        end
    end
end)

test("it follows the display and the size at once and at the next start; it is in no file until he moves it", function()
    local file
    local function start(d, saved)
        file = saved
        ui.reset()
        put(d)
        Gfx.fake(rec)
        Overlay.reset()
        local s = Settings.load({ read = function() return file end, write = function(t) file = t end })
        s:follow_display((Gfx.factor()))
        return s
    end
    local places = {}
    for _, d in ipairs(DISPLAYS) do
        frame(example(), start(d))
        places[name_of(d)] = stands()
    end
    local s, state = start({ 1920, 1080 }), example()
    frame(state, s)
    for _, d in ipairs({ { 3840, 2160 }, { 1280, 720 }, { 3440, 1440 }, { 1920, 1080 } }) do
        put(d)
        frame(state, s)
        eq(stands(), places[name_of(d)], name_of(d) .. " in the same session, at the first frame")
        frames(state, s, 3)
        eq(stands(), places[name_of(d)], name_of(d) .. ": it stays")
        s:follow_display((Gfx.factor()))
        s:set("debug", not s.values.debug)
        eq(s:flush(), true, "something else saved"); eq(file.window_x, nil, "no x"); eq(file.window_y, nil, "no y")
        eq(file.debug, s.values.debug)
    end
    s = start({ 3840, 2160 }, file)
    frame(state, s)
    eq(stands(), places["3840x2160"], "the next start on another display")
    -- a game without a size (minimized) moves nothing
    put({ 0, 0 })
    frames(state, s, 3)
    eq(stands(), places["3840x2160"], "minimized")
    -- moved: that place, to the pixel, whatever comes
    s:set("window_x", 700); s:set("window_y", 100)
    s:flush()
    eq(file.window_x .. " " .. file.window_y, "700 100", "in the file")
    for _, d in ipairs(DISPLAYS) do
        s = start(d, file)
        s:set("meter_size", s.values.meter_size == 1 and 0.8 or 1)
        frames(state, s, 3)
        eq(stands(), "700 100", "his own on " .. name_of(d)); eq(s:flush(), true, "saved"); eq(file.window_x, 700)
    end
end)

-- The boss's bar as game/gauges.lua gives it: the game keeps it in the middle, on 16:9 from 564 on.
local function boss_on(d)
    return { x = 960 - 396 * (1920 / 1080) / (d[1] / d[2]), y = 109.5, width = 776, hp = 273575, full = 288000 }
end

local SIGNS = { place = { kind = "head", times = 1.5 }, weak = { "Light", "Fire" }, resist = { "Thunder", "Ice" },
    weak_weapon = "Blow", resist_weapon = "Slash", status = { id = 3, name = "Faint", share = 0.8 } }

-- What the game and the mod have of a boss at the top: { what, x0, y0, x1, y1 }, the game's bar with its glow.
local function boss_parts(d, s)
    local bar = boss_on(d)
    local x, middle = EnemyBars.boss_left(bar, d[1], d[2])
    local right, u = EnemyBars.boss_anchor(bar, d[1], d[2]), d[2] / 1080
    local parts = { { "the bar", x, middle - 12 * u, right, middle + 12 * u } }
    rec.clear()
    eq(EnemyBars.draw_boss(bar, s), nil); eq(BossSigns.draw(SIGNS, bar, s), nil)
    for _, c in ipairs(rec.calls) do
        if Bounds.seen(c) then
            local x0, y0, x1, y1 = Bounds.box(c.fn == "number" and setmetatable({ fn = "text" }, { __index = c }) or c)
            parts[#parts + 1] = { c.text or c.name or c.fn, x0, y0, x1, y1 }
        end
    end
    eq(#parts > 5, true, "a row of signs")
    return parts
end

test("where it stands by default it meets neither the boss's bar, nor his health, nor the row under it", function()
    for _, lang in ipairs({ "en", "ru" }) do
        i18n.set(lang)
        for _, d in ipairs(DISPLAYS) do
            local s = fresh(d, every_part({ signs_status = "one", halo = true }))
            for _, state in ipairs({ largest() }) do
                frame(state, s)
                local m, back = seen(), rec.calls_of("back")[1]
                m[1], m[2] = math.min(m[1], back.x0), math.min(m[2], back.y0) -- with its backdrop
                for _, p in ipairs(boss_parts(d, s)) do
                    eq(p[2] >= m[3] or p[4] <= m[1] or p[3] >= m[4] or p[5] <= m[2], true,
                        string.format("%s %s: %s ends at %.0f, the meter begins at %.0f", lang, name_of(d), p[1], p[5],
                            m[2]))
                end
            end
        end
    end
    i18n.set("en")
end)

-- A character's details, as wide as they get: a hit of six figures, and a perfect one.
local function details(rows)
    local skills = {}
    for i = 1, rows do
        skills[i] = { label = "Standard Attacks " .. i, hits = "1 245", total = "1 243 798", max = "105 100",
            share = "17%", perfect = "117" }
    end
    return { mode = "live", live = example().live, fight = 1, details = { key = "example1", name = "Alexandrina-Marie",
        kind = "pawn", order = 1, job = 4, shade = 1, rows = skills, extra = {} } }
end

local function in_picture(d, what)
    local box = seen()
    eq(box[3] <= d[1] and box[2] >= 0 and (box[4] <= d[2] or box[2] == 0) and box[1] >= 0, true,
        string.format("%s: %.0f %.0f %.0f %.0f", what, table.unpack(box)))
end

test("a character's details are whole in the picture from their first frame on, and the meter is back after them",
    function()
    local shifted = 0
    for _, lang in ipairs({ "en", "ru" }) do
        i18n.set(lang)
        for _, d in ipairs(DISPLAYS) do
            local k = unit(d)
            for what, at in pairs({ ["by default"] = false, ["his own"] = { math.floor(d[1] - 621 * k), 100 },
                    ["low"] = { 40, math.floor(d[2] - 200 * k) }, ["far from the edges"] = { 60, 60 } }) do
                what = string.format("%s, %s, %s", lang, name_of(d), what)
                local s, usual, of = fresh(d), example(), details(8)
                ui.drawing_ui = true
                if at then s:set("window_x", at[1]); s:set("window_y", at[2]) end
                frames(usual, s, 3)
                local place = stands()
                for i = 1, 4 do
                    eq(frame(of, s).moved, nil, "no drag of his")
                    in_picture(d, what .. ", frame " .. i)
                    eq(ui.find("invisible_button", "back") ~= nil, true, "with their buttons")
                end
                if stands() ~= place then shifted = shifted + 1 end
                if at and at[1] == 60 then eq(stands(), place, what .. ": they stay where they have room") end
                eq(table.concat({ Overlay.place(s) }, " "), place, what .. ": the meter's place is the same")
                local again = stands()
                frames(of, s, 5)
                eq(stands(), again, what .. ": they rest")
                frame(usual, s)
                eq(stands(), place, what .. ": back at once")
                frames(usual, s, 2)
                eq(stands(), place, what .. ": to stay")
                eq(s.placed, at ~= false, what .. ": nothing for the settings")
            end
        end
    end
    i18n.set("en")
    eq(shifted > 20, true, "often there is no room: " .. shifted)
end)

test("details that are dragged leave the meter where he left them; a display that changes meanwhile keeps its place",
    function()
    local d = { 1920, 1080 }
    local s, usual, of = fresh(d), example(), details(8)
    ui.drawing_ui = true
    frames(usual, s, 2)
    local place = stands()
    frames(of, s, 2)
    eq(stands() ~= place, true, "they need room")
    -- he takes them elsewhere
    ui.mouse_down = true
    frame(of, s)
    ui.places[OVERLAY] = { x = 900, y = 200 }
    frames(of, s, 3)
    eq(stands(), "900 200", "with the mouse")
    ui.mouse_down = false
    local moved = frame(of, s).moved
    eq(moved.x .. " " .. moved.y, "900 200", "told")
    s:set("window_x", moved.x); s:set("window_y", moved.y)
    frames(of, s, 3)
    eq(stands(), "900 200"); eq(s.placed, true, "it is his now")
    frames(usual, s, 3)
    eq(stands(), "900 200", "the meter too")
    -- a place at the right edge of a wide display, which is gone while the details are there
    for _, own in ipairs({ false, true }) do
        s = fresh({ 3440, 1440 })
        ui.drawing_ui = true
        if own then s:set("window_x", 2800); s:set("window_y", 700) end
        frames(usual, s, 2)
        frames(of, s, 2)
        put(d)
        frame(of, s)
        in_picture(d, "on the smaller one")
        frames(usual, s, 2)
        in_picture(d, "the meter on it")
        eq(stands() == place, not own, "by default where it always is")
        put({ 3440, 1440 })
        frames(usual, s, 2)
        if own then eq(stands(), "2800 700", "and his is back") end
    end
end)

T.finish()
