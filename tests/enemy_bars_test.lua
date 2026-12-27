package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install() -- the game's lists; a letter is half its font size wide

local WHITE = 0x99F3FBFF -- 60 % opaque

local function make_settings(over)
    local saved = require("every_part")(over)
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

local function fresh(over)
    ui.reset()
    i18n.set("ru")
    return make_settings(over)
end

-- One frame; a drawing error fails the test.
local function draw(bars, s)
    rec.clear()
    local err = EnemyBars.draw(bars, s)
    if err then error("draw failed: " .. err, 2) end
end

local function width(c)
    return utf8.len(c.text) * c.px / 2
end

local function round(v)
    return math.floor(v + 0.5)
end

-- A text over the scene, on the list under every window, its digits in cells, 60 % opaque, `size` px high.
local function look(c, size, what)
    eq(c.fn .. " " .. c.layer .. " " .. c.style, "number back scene", "the look " .. what)
    eq(c.color, WHITE, "warm white, 60 % opaque " .. what); eq(c.alpha, nil, "and no less " .. what)
    near(c.px * 1.2, size, 1e-9, "the font size " .. what)
    eq(c.x, round(c.x), "a whole pixel " .. what); eq(c.y, round(c.y), "a whole pixel " .. what)
end

test("the six formats, with i18n's numbers and percent", function()
    i18n.set("ru")
    local text = EnemyBars.text
    eq(text("off", 12340, 18000), nil, "off: nothing")
    eq(text("current", 12340, 18000), "12 340", "current")
    eq(text("current_max", 12340, 18000), "12 340 / 18 000", "current_max")
    eq(text("percent", 12340, 18000), "69%", "percent: 12 340 of 18 000 is 68.6 %")
    eq(text("percent", 12240, 18000), "68%", "68 %")
    eq(text("current_percent", 12240, 18000), "12 240 · 68%", "current_percent")
    eq(text("all", 12240, 18000), "12 240 / 18 000 · 68%", "all")
    eq(text("all", 12340.4, 18000.2), "12 340 / 18 000 · 69%", "whole numbers, rounded")
    eq(text("all", -5, 18000), "0 / 18 000 · 0%", "below 0: 0")
    eq(text("all", 0, 18000), "0 / 18 000 · 0%", "killed")
    eq(text("all", 900, 900), "900 / 900 · 100%", "full")
    eq(text("percent", 950, 900), "100%", "never above 100 %")
    eq(text("whatever", 1, 2), nil, "a format the mod does not know: nothing")
    eq(text("all", "lots", 2), nil, "an HP that is not a number: nothing")
    eq(text("all", 1, 0), nil, "no full HP: nothing")
    i18n.set("en")
    eq(text("all", 12240, 18000), "12 240 / 18 000 · 68%", "the same in English")
end)

test("the settings' names of the formats are what the formats draw", function()
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        for _, format in ipairs({ "current", "current_max", "percent", "current_percent", "all" }) do
            eq(i18n.t("hpnum_" .. format), EnemyBars.text(format, 12340, 18000), format .. " in " .. lang)
        end
    end
    i18n.set("ru")
end)

test("a point of the bars' GUI space on the display", function()
    local x, y = EnemyBars.to_screen(960, 540, 1920, 1080)
    eq(x, 960, "1920 × 1080: as it is"); eq(y, 540, "y")
    x, y = EnemyBars.to_screen(960, 540, 3440, 1440)
    eq(x, 1720, "3440 × 1440: x × 3440 / 1920"); eq(y, 720, "y × 1440 / 1080")
    x, y = EnemyBars.to_screen(1920, 1080, 3440, 1440)
    eq(x, 3440, "the corner"); eq(y, 1440, "the corner")
    x, y = EnemyBars.to_screen(0, 0, 3440, 1440)
    eq(x, 0, "the origin"); eq(y, 0, "the origin")
    -- the bar's right edge and top: its half width and its top scaled like a height (BAR_HALF_WIDTH, BAR_TOP)
    eq(EnemyBars.BAR_HALF_WIDTH, 62, "62 GUI units"); eq(EnemyBars.BAR_TOP, 5, "5 GUI units")
    local right, top = EnemyBars.anchor(960, 540, 1920, 1080)
    eq(right, 960 + 62, "1920 × 1080: 62 px right of the centre"); eq(top, 540 - 5, "5 px above it")
    right, top = EnemyBars.anchor(960, 540, 3440, 1440)
    near(right, 1720 + 62 * 1440 / 1080, 1e-9, "3440 × 1440: 62 × 1440 / 1080 px right")
    near(top, 720 - 5 * 1440 / 1080, 1e-9, "5 × 1440 / 1080 px above")
end)

test("above the bar: the text's right edge at the bar's right edge, its bottom 3 px above the bar's top", function()
    for _, display in ipairs({ { 1920, 1080, 1 }, { 3440, 1440, 4 / 3 } }) do
        local s, f = fresh(), display[3] -- the sizes follow the display
        ui.display = { x = display[1], y = display[2] }
        draw({ { x = 960, y = 400, hp = 12340, full = 18000 }, { x = 300, y = 700, hp = 50, full = 100 } }, s)
        eq(#rec.calls, 2, "one text per bar, drawn once")
        eq(rec.calls[1].text, "12 340 / 18 000 · 69%", "all of it")
        eq(rec.calls[2].text, "50 / 100 · 50%", "the second bar")
        for i, bar in ipairs({ { 960, 400 }, { 300, 700 } }) do
            local right, top = EnemyBars.anchor(bar[1], bar[2], display[1], display[2])
            local c = rec.calls[i]
            look(c, 18 * f, "at " .. display[1])
            near(c.x + width(c), right, 0.5, "the right edge at the bar's at " .. display[1])
            near(c.y + c.px, top - 3 * f, 0.5, "the bottom 3 px × the display's factor above the bar's top at "
                .. display[1])
        end
    end
end)

test("the size: 18 px and the gap × enemy_hp_size, over a head and at the boss", function()
    for _, size in ipairs({ 0.5, 1, 1.18, 1.5, 2, 3 }) do
        local what = "at size " .. size
        local s = fresh({ enemy_hp_size = size })
        draw({ { x = 960, y = 400, hp = 100, full = 200 } }, s)
        local text = rec.calls[1]
        look(text, 18 * size, what)
        local right, top = EnemyBars.anchor(960, 400, 1920, 1080)
        near(text.x + width(text), right, 0.5, "the right edge at the bar's " .. what)
        near(text.y + text.px, top - 3 * size, 0.5, "the bottom 3 px × the size above the bar " .. what)
        rec.clear()
        eq(EnemyBars.draw_boss({ x = 564, y = 109.5, width = 776, hp = 5, full = 10 }, s), nil, "no error")
        look(rec.calls[1], 18 * size, "of the boss " .. what)
    end
end)

test("a marked bar's text can be put over the bar's next place, as if it were drawn there", function()
    for _, over in ipairs({ {}, { enemy_hp_size = 1.55 }, { enemy_hp_size = 0.5 } }) do
        local s, mark = fresh(over), {}
        local function at(x, y, of)
            draw({ { x = x, y = y, hp = 12340, full = 18000, mark = of } }, s)
            return rec.calls[1]
        end
        eq(at(960, 540).tie, nil, "no mark, no tie")
        local tie = at(960, 540, mark).tie
        eq(tie.mark, mark, "the tie has the bar's mark")
        for i = 1, 60 do
            local x, y = 960 + i * 3.17, 540 - i * 2.43
            local x1, y1 = EnemyBars.over(tie, x, y)
            local c = at(x, y)
            eq(x1 .. " " .. y1, c.x .. " " .. c.y, "to the pixel")
        end
    end
end)

test("as opaque as the constant says, read at each draw: over the heads, with a mark or without, and at the boss",
    function()
    local s, usual = fresh(), SceneText.OPACITY
    for _, opacity in ipairs({ 1, 0.8, 0.3, 0.6 }) do
        SceneText.OPACITY = opacity
        local ok, err = pcall(function()
            draw({ { x = 960, y = 400, hp = 100, full = 200 },
                { x = 300, y = 400, hp = 50, full = 200, mark = {} } }, s)
            eq(EnemyBars.draw_boss({ x = 564, y = 109.5, width = 776, hp = 5, full = 10 }, s), nil, "no error")
            eq(#rec.calls, 3, "three numbers")
            for i, c in ipairs(rec.calls) do
                eq(c.color >> 24, math.floor(255 * opacity + 0.5), "number " .. i .. " at " .. opacity)
            end
        end)
        SceneText.OPACITY = usual
        if not ok then error(err, 0) end
    end
end)

test("a marked bar's text stays as opaque when it goes with the bar after the frame", function()
    local s = fresh()
    local canvas = require("DD2DamageMeter/native/canvas").new({ px = Gfx.px, epoch = function() return 0 end,
        stretch = function() return 1 end, width = function(text) return utf8.len(text) / 2 end })
    local host, made = { generation = 1 }, {}
    function host:room() return 1500 - #made end
    function host:has() return true end
    function host:set(el, name, a, b) el.is[name] = { a, b } end
    function host:add()
        made[#made + 1] = { is = {} }
        return made[#made]
    end
    Gfx.fake({ window = canvas.window, back = canvas.back })
    local ok, err = pcall(function()
        for frame = 1, 3 do
            canvas:begin(1080)
            eq(EnemyBars.draw({ { x = 900 + frame, y = 400, hp = 100, full = 200, mark = {} } }, s), nil, "no error")
            canvas:publish()
            canvas:apply(host)
            eq(#made, 1, "one text"); eq(made[1].is.Color[1], WHITE, "60 % where the frame has it")
            local x = made[1].is.Position[1]
            canvas:follow(host, function(tie) return EnemyBars.over(tie, 950 + frame, 400) end)
            eq(made[1].is.Position[1], x + 50, "it goes with the bar")
            eq(made[1].is.Color[1], WHITE, "60 % there too")
        end
    end)
    Gfx.fake(rec)
    if not ok then error(err, 0) end
end)

test("nothing at all for no bar, for off, or for a bar the format leaves without text", function()
    local s = fresh()
    draw({}, s)
    eq(#rec.calls, 0, "no bar")
    s:set("enemy_hp_numbers", "off")
    draw({ { x = 960, y = 400, hp = 100, full = 200 } }, s)
    eq(#rec.calls, 0, "off")
    s:set("enemy_hp_numbers", "current")
    draw({ { x = 960, y = 400, hp = "x", full = 200 }, { x = 100, y = 100, hp = 5, full = 10 } }, s)
    eq(table.concat(rec.texts(), "|"), "5", "a bar without numbers is skipped, of the other the current HP only")
end)

-- fn() with the background list's `number` broken.
local function broken(fn)
    local number = rec.back.number
    rec.back.number = function() error("draw list broke") end
    rec.clear()
    local ok, err = pcall(fn)
    rec.back.number = number
    if not ok then error(err, 0) end
end

test("draw never raises", function()
    local s = fresh()
    local bars = { { x = 960, y = 400, hp = 100, full = 200 } }
    broken(function() eq(type(EnemyBars.draw(bars, s)), "string", "the list's error comes back") end)
    -- no list, no settings: the error comes back too, nothing raises, nothing is drawn
    eq(type(EnemyBars.draw(nil, s)), "string", "no list of bars")
    eq(type(EnemyBars.draw(5, s)), "string", "a list that is not one")
    eq(type(EnemyBars.draw(bars, nil)), "string", "no settings")
    eq(type(EnemyBars.draw(bars, { values = { enemy_hp_numbers = "all", enemy_hp_size = "big" } })),
        "string", "a size that is not a number")
    eq(#rec.calls, 0, "nothing drawn")
    -- bars that are not bars are skipped
    draw({ 5, {}, { x = "a", y = 1, hp = 1, full = 2 }, { x = 1, y = 0 / 0, hp = 1, full = 2 },
        { x = 1, y = 1, width = 1 } }, s)
    eq(#rec.calls, 0, "nothing drawn for them")
    draw({ { x = 1e18, y = -1e18, hp = 1e18, full = 1e18 } }, s) -- huge ones raise nothing
    ui.display = nil
    draw(bars, s)
    eq(#rec.calls, 0, "the display's size not known: nothing")
end)

-- The boss bar ------------------------------------------------------------------------------------------------

-- The boss bar as game/gauges.lua gives it on a 3440 × 1440 display (the probes': its base at global (665.3, 106),
-- 776 × 7) and on a 1920 × 1080 one (All not moved: the base at its local (564, 106)).
local WIDE = { x = 665.3, y = 109.5, width = 776 }
local FULL_HD = { x = 564, y = 109.5, width = 776 }

local function boss(over)
    local b = { x = WIDE.x, y = WIDE.y, width = WIDE.width, hp = 40000, full = 90000 }
    for k, v in pairs(over or {}) do b[k] = v end
    return b
end

-- One frame of the boss's numbers; a drawing error fails the test.
local function draw_boss(bar, s)
    rec.clear()
    local err = EnemyBars.draw_boss(bar, s)
    if err then error("draw failed: " .. err, 2) end
end

test("the boss bar on the display: its right end and middle from its base, else where the game has it", function()
    local right, middle = EnemyBars.boss_anchor(WIDE, 3440, 1440)
    near(right, 2227, 0.5, "3440 × 1440: the right end at 2227 px")
    near(right, 665.3 * 3440 / 1920 + 776 * 1440 / 1080, 1e-9, "the left end × W / 1920, the width × H / 1080")
    near(middle, 146, 1e-9, "the middle at 146 px: 109.5 × 1440 / 1080")
    right, middle = EnemyBars.boss_anchor(FULL_HD, 1920, 1080)
    eq(right, 564 + 776, "1920 × 1080: as it is"); eq(middle, 109.5, "the middle")
    -- without its base: where the probes saw it, centred on the display, its sizes × H / 1080
    eq(EnemyBars.BOSS_RIGHT, 380, "the right end 380 units right of the centre: 564 + 776 - 960")
    eq(EnemyBars.BOSS_MIDDLE, 109.5, "the middle 109.5 units down: 106 + 7 / 2")
    for _, display in ipairs({ { 3440, 1440 }, { 1920, 1080 }, { 2560, 1080 } }) do
        local w, h = display[1], display[2]
        local r, m = EnemyBars.boss_anchor({}, w, h)
        near(r, w / 2 + 380 * h / 1080, 1e-9, "no base at " .. w .. ": the right end")
        near(m, 109.5 * h / 1080, 1e-9, "the middle")
    end
    local r, m = EnemyBars.boss_anchor({}, 3440, 1440)
    near(r, 2227, 0.5, "3440 × 1440: the same right end as the base gives"); near(m, 146, 1e-9, "and middle")
    eq(EnemyBars.boss_anchor({}, 1920, 1080), 1340, "1920 × 1080 too")
    -- a place that is not all numbers counts as none
    for _, bad in ipairs({ { x = 1, y = 2 }, { x = "a", y = 2, width = 3 }, { x = 1, y = 0 / 0, width = 3 },
                           { x = 1, y = 2, width = math.huge } }) do
        eq(EnemyBars.boss_anchor(bad, 1920, 1080), 1340, "a broken place: where the game has it")
    end
end)

test("the boss bar's left end and middle: from its base, else where the game has it", function()
    local left, middle = EnemyBars.boss_left(WIDE, 1920, 1080)
    near(left, 665.3, 1e-9, "1920 × 1080: the left end as it is"); eq(middle, 109.5, "the middle")
    left, middle = EnemyBars.boss_left(WIDE, 3440, 1440)
    near(left, 665.3 * 3440 / 1920, 1e-9, "3440 × 1440: the left end × W / 1920")
    near(middle, 146, 1e-9, "the middle × H / 1080")
    -- the left end and the right end are one bar's width apart, × H / 1080
    local right = EnemyBars.boss_anchor(WIDE, 3440, 1440)
    near(right - left, 776 * 1440 / 1080, 1e-9, "the width between them")
    -- without its base: 396 units left of the display's centre (564 - 960), × H / 1080, with BOSS_MIDDLE
    left, middle = EnemyBars.boss_left({}, 3440, 1440)
    near(left, 3440 / 2 - 396 * 1440 / 1080, 1e-9, "no base on 3440 × 1440: the left end")
    near(middle, 109.5 * 1440 / 1080, 1e-9, "the middle")
    eq(EnemyBars.boss_left({}, 1920, 1080), 564, "1920 × 1080: where the probes saw the base")
    for _, bad in ipairs({ { x = 1, y = 2 }, { x = "a", y = 2, width = 3 }, { x = 1, y = 0 / 0, width = 3 },
                           { x = 1, y = 2, width = math.huge } }) do
        eq(EnemyBars.boss_left(bad, 1920, 1080), 564, "a broken place: where the game has it")
    end
end)

test("right of the boss bar: the text begins 13 px after its right end, less only at a smaller size, its middle on the "
    .. "bar's", function()
    for _, case in ipairs({ { 3440, 1440, WIDE, 1 }, { 1920, 1080, FULL_HD, 1 }, { 3440, 1440, WIDE, 1.18 },
                            { 1920, 1080, FULL_HD, 2 }, { 1920, 1080, FULL_HD, 0.6 } }) do
        local w, h, place, size = case[1], case[2], case[3], case[4]
        local what = w .. " × " .. h .. " at size " .. size
        local s = fresh()
        s:set("enemy_hp_size", size)
        ui.display = { x = w, y = h }
        local gap = 13 * math.min(1, size) * h / 1080 -- the sizes follow the display
        size = size * h / 1080
        draw_boss(boss(place), s)
        eq(#rec.calls, 1, "one text at " .. what)
        local c = rec.calls[1]
        eq(c.text, "40 000 / 90 000 · 44%", "all of it at " .. what)
        look(c, 18 * size, "at " .. what)
        local right, middle = EnemyBars.boss_anchor(place, w, h)
        near(c.x, right + gap, 0.5, "the left edge that far after the bar at " .. what)
        near(c.y + c.px / 2, middle, 0.5, "the middle on the bar's at " .. what)
    end
    local s = fresh()
    draw_boss(boss(FULL_HD), s)
    eq(rec.calls[1].x .. " " .. rec.calls[1].y, "1353 102", "to the pixel on 1920 × 1080")
    -- the base not found: where the game has the bar
    draw_boss(boss({ x = false, y = false, width = false }), s)
    eq(rec.calls[1].x .. " " .. rec.calls[1].y, "1353 102", "the same place")
end)

test("the boss's numbers: the six formats of boss_hp_numbers, not of enemy_hp_numbers", function()
    local want = { off = nil, current = "40 000", current_max = "40 000 / 90 000", percent = "44%",
        current_percent = "40 000 · 44%", all = "40 000 / 90 000 · 44%" }
    for _, format in ipairs({ "off", "current", "current_max", "percent", "current_percent", "all" }) do
        draw_boss(boss(), fresh({ boss_hp_numbers = format, enemy_hp_numbers = "current" }))
        eq(table.concat(rec.texts(), "|"), want[format] or "", format)
    end
    local s = fresh({ enemy_hp_numbers = "off" })
    draw_boss(boss(), s)
    eq(rec.calls[1].text, "40 000 / 90 000 · 44%", "the numbers over enemies off: the boss's still")
    -- killed, full
    draw_boss(boss({ hp = 0 }), s); eq(rec.calls[1].text, "0 / 90 000 · 0%", "killed")
    draw_boss(boss({ hp = 90000 }), s); eq(rec.calls[1].text, "90 000 / 90 000 · 100%", "full")
    draw_boss(boss({ hp = "x" }), s); eq(#rec.calls, 0, "an HP that is not a number: nothing")
    draw_boss(boss({ full = 0 }), s); eq(#rec.calls, 0, "no full HP: nothing")
end)

test("draw_boss never raises", function()
    local s = fresh()
    broken(function() eq(type(EnemyBars.draw_boss(boss(), s)), "string", "the list's error comes back") end)
    eq(EnemyBars.draw_boss(nil, s), nil, "no bar: nothing, no error")
    eq(EnemyBars.draw_boss(5, s), nil, "a bar that is not one: nothing")
    eq(EnemyBars.draw_boss({}, s), nil, "an empty one: nothing")
    eq(type(EnemyBars.draw_boss(boss(), nil)), "string", "no settings")
    eq(type(EnemyBars.draw_boss(boss(), { values = { boss_hp_numbers = "all", enemy_hp_size = "big" } })),
        "string", "a size that is not a number")
    eq(#rec.calls, 0, "nothing drawn")
    draw_boss({ x = 1e18, y = -1e18, width = 1e18, hp = 1e18, full = 1e18 }, s) -- a huge one raises nothing
    ui.display = nil
    draw_boss(boss(), s)
    eq(#rec.calls, 0, "the display's size not known: nothing")
end)

i18n.set("en")
T.finish()
