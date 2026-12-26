package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install() -- the game's lists; a letter is half its font size wide

-- The boss bar as game/gauges.lua gives it on 1920 × 1080 (All not moved): from x 564 to 1340, its middle at 109.5.
local FULL_HD = { x = 564, y = 109.5, width = 776 }
local WIDE = { x = 665.3, y = 109.5, width = 776 }

local WHITE, DIM = 0x99F3FBFF, 0x99F0FBFF -- the words, the numbers: 60 % opaque

-- ImU32 (0xAABBGGRR) of an opaque 0xRRGGBB.
local function abgr(rgb)
    local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return 0xFF000000 | (b << 16) | (g << 8) | r
end

local function fresh(over)
    ui.reset()
    i18n.set("ru")
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

local function draw(bar, rows, s, t, row_ends)
    rec.clear()
    local err = BuildupBars.draw(bar, rows, s, t, row_ends)
    if err then error("draw failed: " .. err, 2) end
end

local function text_width(c) return utf8.len(c.text) * c.px / 2 end

-- The texts drawn in `color`, in order: the rows' words, their numbers.
local function texts_in(color)
    local out = {}
    for _, c in ipairs(rec.calls) do
        if c.text and c.color == color then out[#out + 1] = c end
    end
    return out
end

local function said(color)
    local out = {}
    for i, c in ipairs(texts_in(color)) do out[i] = c.text end
    return table.concat(out, "|")
end

-- fn(px) with the rows' texts of that size, px at 100 % on 1920 x 1080.
local function with_font(px, fn)
    local usual = BuildupBars.FONT_SIZE
    BuildupBars.FONT_SIZE = px
    local ok, err = pcall(fn, px)
    BuildupBars.FONT_SIZE = usual
    if not ok then error(px .. " px: " .. tostring(err), 0) end
end

-- With each they may get: the page has to be right with all.
local function each_font(fn)
    for _, px in ipairs({ 14, 16, 18 }) do with_font(px, fn) end
end

local FAINT = { id = 3, name = "Faint", value = 313, max = 1400 }
local FIRE = { id = 5, name = "FireSpread", value = 1800, max = 5000 }

test("the texts: the status word; value / threshold and nothing about hits", function()
    i18n.set("ru")
    eq(BuildupBars.label(FAINT), "Обморок", "the journal's status word")
    eq(BuildupBars.label({ id = 14, name = "WetElectric" }), "Оцепенение (мокрый)", "WetElectric's own word")
    eq(BuildupBars.numbers(FIRE), "1 800 / 5 000", "value / threshold")
    eq(BuildupBars.numbers({ value = 313.4, max = 1400 }), "313 / 1 400", "whole numbers")
    eq(BuildupBars.numbers({ value = 10, max = 100, hits = 7 }), "10 / 100", "no hits, whoever would give them")
    eq(BuildupBars.numbers({ value = 313 }), "313", "no threshold: the value alone")
    i18n.set("en")
    eq(BuildupBars.label(FAINT), "Unconscious", "en")
    eq(BuildupBars.numbers(FIRE), "1 800 / 5 000", "en")
    eq(BuildupBars.label({ id = 14, name = "WetElectric" }), "Shock (Wet)", "WetElectric's word in English")
    -- a status with no word: its enum name, else its number
    eq(BuildupBars.label({ id = 99, name = "Stun" }), "Stun", "no word: the enum name")
    eq(BuildupBars.label({ id = 42 }), "42", "no name: the number")
    i18n.set("ru")
end)

test("Blind's row: its word with « ?» after it, in both languages; another status's without", function()
    local BLIND = { id = 23, name = "Blind", value = 40, max = 100 }
    i18n.set("ru")
    eq(BuildupBars.label(BLIND), "Ослепление ?", "ru")
    eq(BuildupBars.label(FAINT), "Обморок", "Faint unmarked")
    i18n.set("en")
    eq(BuildupBars.label(BLIND), "Blindness ?", "en")
    eq(BuildupBars.label(FAINT), "Unconscious", "Faint unmarked in English")
    i18n.set("ru")
end)

test("the colour of each status, any other grey", function()
    local want = {
        Poison = 0x8FD16A, VirulentPoison = 0x8FD16A, FireSpread = 0xF0A050, OilSpread = 0xF0A050,
        Frostbite = 0x8EC8F0, Freeze = 0x8EC8F0, Faint = 0xD8D070, Sleep = 0xB79CE8, Electric = 0xE8E070,
        WetElectric = 0xE8E070, Wet = 0x6FA8DC, Oil = 0x9A8060, Stone = 0xB0B0B0,
    }
    for name, rgb in pairs(want) do eq(BuildupBars.color_of(name), abgr(rgb), name) end
    eq(BuildupBars.color_of(nil), abgr(0xB0B0B0), "no name: grey")
    -- drawn so: the bar in the status's colour, the word white, the numbers dimmer
    draw(FULL_HD, { FAINT, FIRE }, fresh())
    local bars = rec.calls_of("gauge")
    eq(bars[1].color, abgr(0xD8D070), "Faint's bar"); eq(bars[2].color, abgr(0xF0A050), "burning's")
    eq(said(WHITE), "Обморок|Воспламенение", "the words")
    eq(said(DIM), "313 / 1 400|1 800 / 5 000", "the numbers")
end)

test("a row is its word, its numbers and the boss's bar in the status's colour, between the bar's ends", function()
    draw(FULL_HD, { FAINT, FIRE }, fresh())
    eq(#rec.calls, 6, "three calls a row, in the order given")
    local word, numbers, gauge = rec.calls[1], rec.calls[2], rec.calls[3]
    for _, c in ipairs(rec.calls) do eq(c.layer, "back", "on the background list") end
    eq(word.text, "Обморок", "the word"); eq(word.color, WHITE, "warm white"); eq(word.style, "scene", "style")
    eq(BuildupBars.FONT_SIZE, 18, "px"); near(word.px, BuildupBars.FONT_SIZE / 1.2, 1e-9, "the game's font so high")
    eq(word.x, 564, "from the bar's left end")
    eq(numbers.text, "313 / 1 400", "the numbers"); eq(numbers.color, DIM, "in the dimmer white")
    eq(numbers.px, word.px, "as large as the word"); eq(numbers.style, "scene", "style")
    near(numbers.x + text_width(numbers), 1340, 1e-6, "to the bar's right end")
    eq(numbers.y, word.y, "on the word's line")
    eq(gauge.fn, "gauge", "the bar"); eq(gauge.color, abgr(0xD8D070), "in the status's colour")
    eq(gauge.x, 564, "as wide as the boss's"); eq(gauge.w, 776, "")
    near(gauge.h, 3.5, 1e-9, "thinner than the meter's")
    eq(word.fn, "text", "a word"); eq(numbers.fn, "number", "digits that stay where they are")
    eq(rec.calls[4].text, "Воспламенение", "the next row"); eq(rec.calls[6].color, abgr(0xF0A050), "its bar")
end)

test("the words and the numbers as opaque as the one constant says, the numbers never more than by themselves",
    function()
    local SceneText = require("DD2DamageMeter/ui/scene_text")
    local s, usual = fresh(), SceneText.OPACITY
    for _, case in ipairs({ { 1, 0xFF, 0xB3 }, { 0.8, 0xCC, 0xB3 }, { 0.6, 0x99, 0x99 }, { 0.3, 0x4D, 0x4D } }) do
        SceneText.OPACITY = case[1]
        local ok, err = pcall(draw, FULL_HD, { FAINT }, s)
        SceneText.OPACITY = usual
        if not ok then error(err, 0) end
        eq(rec.calls[1].color >> 24, case[2], "the word at " .. case[1])
        eq(rec.calls[2].color >> 24, case[3], "the numbers at " .. case[1])
        eq(rec.calls[3].color >> 24, 0xFF, "the bar is whole")
    end
end)

test("the bar's share: value / threshold, at most all of it; none without a threshold", function()
    local s = fresh()
    for _, case in ipairs({ { 313, 1400, 313 / 1400 }, { 700, 1400, 0.5 }, { 1400, 1400, 1 }, { 2000, 1400, 1 },
        { 1, 1400, 1 / 1400 } }) do
        draw(FULL_HD, { { id = 3, name = "Faint", value = case[1], max = case[2] } }, s)
        near(rec.calls_of("gauge")[1].share, case[3], 1e-9, case[1] .. " / " .. case[2])
    end
    draw(FULL_HD, { { id = 3, name = "Faint", value = 313 } }, s)
    eq(rec.calls_of("gauge")[1].share, 0, "no threshold: only the track"); eq(said(DIM), "313", "the value alone")
end)

test("the poise rows: «Пошатнуть» and «Сбить с ног», their colours, their numbers", function()
    i18n.set("ru")
    eq(BuildupBars.label({ id = "lean" }), "Пошатнуть", "stagger")
    eq(BuildupBars.label({ id = "blown" }), "Сбить с ног", "knock down")
    eq(BuildupBars.numbers({ id = "lean", value = 41841, max = 65000 }), "41 841 / 65 000", "value / threshold")
    eq(BuildupBars.color_of("lean"), abgr(0xD8D8D8), "lean's colour"); eq(BuildupBars.color_of("blown"),
        abgr(0xE07B6A), "blown's")
    i18n.set("en")
    eq(BuildupBars.label({ id = "lean" }), "Stagger", "en"); eq(BuildupBars.label({ id = "blown" }), "Knockdown", "en")
    i18n.set("ru")
    draw(FULL_HD, { { id = "lean", value = 41841, max = 65000 },
        { id = "blown", value = 41841, max = 195000 }, FAINT }, fresh())
    eq(said(WHITE), "Пошатнуть|Сбить с ног|Обморок", "in the order given: the poise first")
    local lean, blown = rec.calls_of("gauge")[1], rec.calls_of("gauge")[2]
    eq(lean.color, abgr(0xD8D8D8), "in its colour"); eq(blown.color, abgr(0xE07B6A), "and blown")
    near(lean.share, 41841 / 65000, 1e-9, "its share")
end)

test("six rows at most, the poise rows among them: of five statuses the last is left out", function()
    local rows = { { id = "lean", value = 100, max = 65000 }, { id = "blown", value = 100, max = 195000 } }
    for i, name in ipairs({ "Poison", "Faint", "FireSpread", "Frostbite", "Sleep" }) do
        rows[#rows + 1] = { id = i, name = name, value = 10, max = 100 }
    end
    draw(FULL_HD, rows, fresh())
    local bars = rec.calls_of("gauge")
    eq(#bars, 6, "six"); eq(bars[6].color, abgr(0x8EC8F0), "Frostbite, the sixth, is the last")
end)

test("nothing at all without a boss bar or a building status", function()
    local s = fresh()
    draw(nil, { FAINT }, s)
    eq(#rec.calls, 0, "no bar")
    draw(FULL_HD, {}, s)
    eq(#rec.calls, 0, "no status")
    draw(FULL_HD, nil, s)
    eq(#rec.calls, 0, "no rows")
    draw(FULL_HD, { 5, { id = 3, name = "Faint", value = 0, max = 100 }, { id = 3, value = "x" } }, s)
    eq(#rec.calls, 0, "rows that are not rows, or at 0")
end)

test("nothing drawn outside the bar's two ends: long texts at large sizes are cut, the word first", function()
    local rows = { { id = 3, name = "Faint", value = 12345, max = 100000, resistance = 0.2, immunity = 1 },
        FIRE }
    for _, bar in ipairs({ FULL_HD, { x = 564, y = 109.5, width = 150 } }) do
        for _, size in ipairs({ 1, 1.5, 2, 3 }) do
            local what = "size " .. size .. ", " .. bar.width
            draw(bar, rows, fresh({ enemy_plate_size = size }))
            for _, c in ipairs(rec.calls) do
                eq(c.x >= bar.x - 1e-6, true, "right of the left end: " .. tostring(c.text) .. ", " .. what)
                eq(c.x + (c.w or text_width(c)) <= bar.x + bar.width + 1e-6, true, "left of the right end: "
                    .. tostring(c.text) .. ", " .. what)
            end
        end
    end
    -- numbers wider than the bar: the resistance goes, then they are cut; the word goes
    draw({ x = 564, y = 109.5, width = 200 }, rows, fresh({ enemy_plate_size = 3 }))
    eq(said(WHITE), "", "no room for the words")
    local numbers = texts_in(DIM)[1].text
    eq(numbers:find("·", 1, true), nil, "the resistance left out: " .. numbers)
    eq(numbers:sub(-#"…"), "…", "and cut")
end)

test("the word and its numbers are of one size, which is one number, on one line", function()
    each_font(function(font)
        for _, size in ipairs({ 0.5, 1, 2 }) do
            draw(FULL_HD, { FAINT, FIRE }, fresh({ enemy_plate_size = size }))
            for i = 1, 4, 3 do
                local word, numbers = rec.calls[i], rec.calls[i + 1]
                near(word.px, font * size / 1.2, 1e-9, "the word at " .. size)
                eq(numbers.px, word.px, "its numbers"); eq(numbers.y, word.y, "on its line")
            end
        end
    end)
end)

test("all of it follows enemy_plate_size, the hints' own, and the display", function()
    draw(FULL_HD, { FAINT }, fresh({ enemy_plate_size = 1.5 }))
    local word, bar = rec.calls[1], rec.calls[3]
    near(word.px * 1.2, BuildupBars.FONT_SIZE * 1.5, 1e-9, "its px × 1.5")
    eq(word.y, 152, "16.5 px × 1.5 under the marks: round(127.5 + 24.75)")
    near(bar.h, 5.25, 1e-9, "3.5 px × 1.5")
    -- 3440 × 1440: the bar's ends where EnemyBars has them
    local s = fresh()
    ui.display = { x = 3440, y = 1440 }
    draw(WIDE, { FAINT }, s)
    local left, right = EnemyBars.boss_left(WIDE, 3440, 1440), EnemyBars.boss_anchor(WIDE, 3440, 1440)
    bar = rec.calls[3]
    eq(bar.x, math.ceil(left), "the left end"); eq(bar.x + bar.w, math.floor(right), "the right end")
end)

test("the first row's text starts below the bar's segment marks on every display", function()
    eq(BuildupBars.MARKS_BELOW, 18, "MARKS_BELOW")
    for _, display in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local dw, dh = display[1], display[2]
        local s = fresh()
        ui.display = { x = dw, y = dh }
        draw(FULL_HD, { FAINT }, s)
        local _, middle = EnemyBars.boss_left(FULL_HD, dw, dh)
        local unit = dh / 1080
        eq(rec.calls[1].y, math.floor(middle + 18 * unit + 16.5 * math.max(1, unit) + 0.5), dw .. " × " .. dh
            .. ": 16.5 px under them, more on a higher display")
    end
end)

test("under the row of signs, where that ends: 8 px, as much more as all of it is larger", function()
    for _, display in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 } }) do
        for _, size in ipairs({ 0.5, 1, 2 }) do
            local s = fresh({ enemy_plate_size = size })
            ui.display = { x = display[1], y = display[2] }
            draw(FULL_HD, { FAINT, FIRE }, s, nil, 200.3)
            local scale = size * math.max(1, display[2] / 1080)
            eq(rec.calls[1].y, math.floor(200.3 + 8 * scale + 0.5), display[1] .. " x " .. display[2] .. " " .. size)
            local first, next_one = rec.calls[1].y, rec.calls[4].y
            draw(FULL_HD, { FAINT, FIRE }, s)
            near(next_one - first, rec.calls[4].y - rec.calls[1].y, 1e-6, "the rows as far from each other as ever")
        end
    end
end)

test("the row of signs, the gauges under it, the bar's marks and the boss's numbers: none meets another", function()
    local SIGNS = { place = { kind = "spot", times = 2.5 }, weak = { "Fire", "Ice" }, weak_weapon = "Blow",
        resist = { "Thunder" }, resist_weapon = "Shoot" }
    local rows = { { id = "lean", value = 1800, max = 5000 }, { id = "blown", value = 100, max = 195000 },
        FAINT, FIRE, { id = 14, name = "WetElectric", active = true, remain = 5, duration = 20, at = 0,
            immunity = 2, resistance = 0.5 }, { id = 7, name = "VirulentPoison", value = 12345, max = 100000 } }
    -- how far a text's letters are from the place it is asked at, × the size asked
    local OVER, UNDER = 0.485 - 0.47 * 1.2, 0.485 + 0.55 * 1.2
    -- the pieces' upper and lower ends, and the rightmost of them
    local function ends()
        local top, bottom, right = math.huge, -math.huge, -math.huge
        for _, c in ipairs(rec.calls) do
            local y0, y1, x1
            if c.fn == "icon" then
                if c.color >> 24 ~= 0 then y0, y1, x1 = c.y, c.y + c.size, c.x + c.size end
            elseif c.fn == "add_quad_filled" then
                y0, y1, x1 = c.points[1].y, c.points[3].y, c.points[2].x
            elseif c.fn == "gauge" then
                y0, y1, x1 = c.y, c.y + c.h, c.x + c.w
            else
                y0, y1, x1 = c.y + OVER * c.px, c.y + UNDER * c.px, c.x + text_width(c)
            end
            if y0 then top, bottom, right = math.min(top, y0), math.max(bottom, y1), math.max(right, x1) end
        end
        return top, bottom, right
    end
    -- the rows alone: each text clear of its own bar and of the bar above it
    local function apart(what)
        local above = -math.huge
        for i = 1, #rec.calls, 3 do
            local word, numbers, bar = rec.calls[i], rec.calls[i + 1], rec.calls[i + 2]
            for _, c in ipairs({ word, numbers }) do
                eq(c.y + OVER * c.px > above, true, what .. ": «" .. c.text .. "» under the bar before it")
                eq(c.y + UNDER * c.px < bar.y, true, what .. ": «" .. c.text .. "» over its bar")
            end
            above = bar.y + bar.h
        end
        eq(#rec.calls, 18, what .. ": six rows")
    end
    each_font(function() for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 },
        { 2560, 1080 }, { 3440, 1440 }, { 1024, 768 }, { 1280, 1024 }, { 1600, 1200 } }) do
        for size = 0.5, 2, 0.25 do
            for _, lang in ipairs({ "ru", "en" }) do
                local s = fresh({ enemy_plate_size = size, signs_status = "all" })
                local what = d[1] .. "x" .. d[2] .. " " .. size
                i18n.set(lang)
                ui.display = { x = d[1], y = d[2] }
                local _, middle = EnemyBars.boss_left(FULL_HD, d[1], d[2])
                local marks = middle + BuildupBars.MARKS_BELOW * d[2] / 1080
                local numbers = EnemyBars.boss_anchor(FULL_HD, d[1], d[2])
                rec.clear()
                eq(BossSigns.draw(SIGNS, FULL_HD, s), nil, "the row")
                local row_top, row_bottom, row_right = ends()
                eq(row_top > marks, true, what .. ": the row under the marks")
                draw(FULL_HD, rows, s, 1, BossSigns.bottom(FULL_HD, s))
                local top, _, right = ends()
                eq(top >= row_bottom, true, what .. ": the gauges under the row")
                eq(math.max(right, row_right) <= numbers + 1e-6, true, what .. ": left of the numbers")
                if size <= 1.5 then apart(what .. " " .. lang) end
                draw(FULL_HD, rows, s, 1)
                eq(ends() > marks, true, what .. ": without the row under the marks")
            end
        end
    end end)
end)

test("the bar has the room it takes, also where it is as thin as it can be", function()
    local G = require("DD2DamageMeter/native/skin").GAUGE
    each_font(function()
        for _, size in ipairs({ 0.5, 1, 1.4, 2 }) do
            draw(FULL_HD, { FAINT, FIRE }, fresh({ enemy_plate_size = size }))
            local word, gauge, below = rec.calls[1], rec.calls[3], rec.calls[4]
            local base, middle = G.base.h * math.max(G.MIN_U, gauge.h / G.HEIGHT), gauge.y + gauge.h / 2
            near(middle - base / 2, word.y + word.px + 6 * size, 1e-6, "under the text at " .. size)
            near(below.y, middle + base / 2 + 12.5 * size, 1e-6, "above the next row at " .. size)
            -- a text is nearer to its own bar than to the one above it, by its lower line and the top of its digits
            local own = middle - (word.y + 0.9 * word.px)
            eq(below.y + 0.095 * below.px - middle > 1.4 * own, true, "whose text it is at " .. size)
        end
    end)
end)

-- fn() with texts as wide as `width` says.
local function measured(width, fn)
    rec.width = width
    Gfx.fake(rec) -- the epoch grows: the widths are measured anew
    local ok, err = pcall(fn)
    rec.width = nil
    Gfx.fake(rec)
    if not ok then error(err, 0) end
end

test("the numbers end at the bar's right end, whatever the widths of their letters", function()
    -- digits of different widths: each has a cell of the widest
    measured(function(text, px)
        local w = 0
        for ch in text:gmatch(utf8.charpattern) do w = w + (ch == "1" and 0.3 or 0.6) end
        return w * px
    end, function()
        draw(FULL_HD, { { id = 3, name = "Faint", value = 111, max = 1111 } }, fresh())
        local n = rec.calls[2]
        eq(n.text, "111 / 1 111", "the numbers"); near(n.x + 11 * 0.6 * n.px, 1340, 1e-6, "by their cells")
    end)
end)

test("between the word and the numbers are 12 px, less at a smaller size: a larger one has no letter cut for them",
    function()
    local row = { id = 3, name = "Faint", value = 313, max = 1400 }
    for _, size in ipairs({ 0.5, 1, 1.5, 2 }) do
        local s = fresh({ enemy_plate_size = size })
        draw(FULL_HD, { row }, s)
        local taken = text_width(rec.calls[1]) + text_width(rec.calls[2]) + 12 * math.min(1, size)
        draw({ x = 564, y = 109.5, width = math.ceil(taken) + 1 }, { row }, s)
        eq(said(WHITE), "Обморок", "the word is whole at " .. size)
        draw({ x = 564, y = 109.5, width = math.floor(taken) - 2 }, { row }, s)
        eq(said(WHITE):find("…$") ~= nil, true, "and with less room it is not: " .. said(WHITE))
    end
end)

test("draw never raises, whatever it is given", function()
    local s = fresh({ enemy_plate_size = 3 })
    local gauge = rec.back.gauge
    rec.back.gauge = function() error("draw list broke") end
    local err = BuildupBars.draw(FULL_HD, { FAINT }, s)
    rec.back.gauge = gauge
    eq(type(err), "string", "the error comes back")
    eq(type(BuildupBars.draw(FULL_HD, { FAINT }, nil)), "string", "no settings")
    for _, rows in ipairs({ {}, { {} }, { 5 }, { { value = 0, max = 0 } }, { { value = 1, max = 0 } },
        { { value = 1e18, max = 1e-9 } } }) do
        for _, bar in ipairs({ FULL_HD, {}, { x = 1e9, y = -1e9, width = 0 }, { x = 0, y = 0, width = -5 } }) do
            eq(BuildupBars.draw(bar, rows, s, 0), nil, "odd and huge rows, a bar that could not be read")
        end
    end
    ui.display = nil
    draw(FULL_HD, { FAINT }, s)
    eq(#rec.calls, 0, "the display's size not known: nothing")
end)

-- The time left --------------------------------------------------------------------------------------------

-- Faint on the snow ogre, set off at t 10 with 7.97 s of its 8 left (Buildup.read's active row).
local function ogre(over)
    local r = { id = 3, name = "Faint", active = true, remain = 7.97, duration = 8, at = 10 }
    for k, v in pairs(over or {}) do r[k] = v end
    return r
end

test("an active row's text: «ещё N с», the seconds whole and rounded up; en and ru", function()
    i18n.set("ru")
    eq(BuildupBars.numbers(ogre()), "ещё 8 с", "7.97 s: 8")
    eq(BuildupBars.numbers(ogre({ remain = 0.3 })), "ещё 1 с", "0.3 s: 1, until the end")
    eq(BuildupBars.numbers(ogre({ remain = 3 })), "ещё 3 с", "3 s: 3")
    eq(BuildupBars.numbers(ogre(), 15), "ещё 3 с", "at t 15: 2.97 s left")
    eq(BuildupBars.numbers(ogre(), 30), "ещё 0 с", "past the end: 0")
    i18n.set("en")
    eq(BuildupBars.numbers(ogre()), "8 s left", "en")
    eq(i18n.t("buildup_left", "12"), "12 s left", "en buildup_left")
    eq(i18n.t("buildup_resist", "20"), "resistance 20%", "en buildup_resist")
    i18n.set("ru")
    eq(i18n.t("buildup_left", "12"), "ещё 12 с", "ru buildup_left")
    eq(i18n.t("buildup_resist", "20"), "устойчивость 20%", "ru buildup_resist")
end)

test("the drawn time left drains with t: 7.97 at the read, 2.97 five seconds later, 0 past the end", function()
    local r = ogre()
    near(BuildupBars.left(r, 10), 7.97, 1e-9, "at the read")
    near(BuildupBars.left(r, 15), 2.97, 1e-9, "5 s later")
    near(BuildupBars.left(r, 17.97), 0, 1e-9, "at the end: 0")
    eq(BuildupBars.left(r, 30), 0, "past the end: 0, never below")
    eq(BuildupBars.left(r, nil), 7.97, "without a t: as read")
    eq(BuildupBars.left(r, 9), 7.97, "a t before the read: as read")
    r.at = nil
    eq(BuildupBars.left(r, 15), 7.97, "without the read's t: as read")
end)

test("an active row is drawn: its word, the time left, a bar full at the trigger that drains", function()
    local s = fresh()
    local full = ogre({ remain = 8 })
    local function at(row, t)
        draw(FULL_HD, { row }, s, t)
        return rec.calls_of("gauge")[1].share, said(DIM)
    end
    local share, left = at(full, 10)
    eq(said(WHITE), "Обморок", "the word"); eq(left, "ещё 8 с", "the time left"); eq(share, 1, "at the trigger: full")
    eq(rec.calls_of("gauge")[1].color, abgr(0xD8D070), "in Faint's colour")
    share, left = at(full, 14)
    eq(share, 0.5, "at half time: half"); eq(left, "ещё 4 с", "4 s left")
    share, left = at(full, 18)
    eq(share, 0, "at 0: empty"); eq(left, "ещё 0 с", "0 s left until the next read drops the row")
    near(at(ogre(), 10.5), 7.47 / 8, 1e-9, "remain / duration of the width")
    -- no duration: the text alone and a full bar
    local endless = ogre()
    endless.duration = nil
    share, left = at(endless, 14)
    eq(share, 1, "no duration: full"); eq(left, "ещё 4 с", "the time left")
    share, left = at(ogre(), nil)
    near(share, 7.97 / 8, 1e-9, "without a t: as read"); eq(left, "ещё 8 с", "7.97 s: 8")
end)

test("the resistance after the numbers at immunity 1 and above; none at 0", function()
    i18n.set("ru")
    local building = { id = 3, name = "Faint", value = 313, max = 1400, resistance = 0.2, immunity = 1 }
    eq(BuildupBars.numbers(building), "313 / 1 400 · устойчивость 20%", "a building row, 20 %")
    eq(BuildupBars.numbers(ogre({ resistance = 0.8, immunity = 3 })), "ещё 8 с · устойчивость 80%",
        "an active row, 80 %")
    eq(BuildupBars.numbers(ogre({ resistance = 0.5, immunity = 2 })), "ещё 8 с · устойчивость 50%", "50 %")
    eq(BuildupBars.numbers({ value = 313, max = 1400, resistance = 0, immunity = 0 }), "313 / 1 400",
        "immunity 0: none")
    eq(BuildupBars.numbers({ value = 313, max = 1400, resistance = 0.2, immunity = 0 }), "313 / 1 400",
        "immunity 0, a rate notwithstanding: none")
    eq(BuildupBars.numbers({ value = 313, max = 1400, resistance = 0, immunity = 1 }), "313 / 1 400",
        "a rate of 0: none")
    eq(BuildupBars.numbers({ value = 313, resistance = 0.2, immunity = 1 }), "313 · устойчивость 20%",
        "no threshold: after the value")
    eq(BuildupBars.numbers(building, nil, true), "313 / 1 400", "without the resistance")
    i18n.set("en")
    eq(BuildupBars.numbers(building), "313 / 1 400 · resistance 20%", "en")
    i18n.set("ru")
    -- drawn on both kinds of rows
    draw(FULL_HD, { building, ogre({ resistance = 0.2, immunity = 1 }) }, fresh(), 10)
    eq(said(DIM), "313 / 1 400 · устойчивость 20%|ещё 8 с · устойчивость 20%", "drawn")
end)

test("room short: the resistance goes before the word loses a letter, then the word is cut, then the numbers",
    function()
    local building = { id = 3, name = "Faint", value = 313, max = 1400, resistance = 0.2, immunity = 1 }
    local active = ogre({ resistance = 0.2, immunity = 1 })
    -- a letter is 22.5 px wide (54 px / 1.2 / 2): the word 157.5 px and the 12 px after it, the numbers whole 675 px,
    -- without the resistance 247.5 px; the active row's 585 px and 157.5 px
    local s = fresh({ enemy_plate_size = 3 })
    local BOTH = "Обморок|Обморок"
    with_font(18, function()
        for _, case in ipairs({ { 846, "313 / 1 400 · устойчивость 20%|ещё 8 с · устойчивость 20%", BOTH },
            { 843, "313 / 1 400|ещё 8 с · устойчивость 20%", BOTH },
            { 756, "313 / 1 400|ещё 8 с · устойчивость 20%", BOTH },
            { 753, "313 / 1 400|ещё 8 с", BOTH }, { 418, "313 / 1 400|ещё 8 с", BOTH },
            { 415, "313 / 1 400|ещё 8 с", "Обмор…|Обморок" }, { 250, "313 / 1 400|ещё 8 с", "Об…" },
            { 200, "313 / 1…|ещё 8 с", "" } }) do
            draw({ x = 564, y = 109.5, width = case[1] }, { building, active }, s, 10)
            eq(said(DIM), case[2], case[1] .. " px"); eq(said(WHITE), case[3], case[1] .. " px: the words")
        end
    end)
end)

test("active rows count too: seven active statuses give six rows", function()
    local s = fresh()
    local rows = {}
    for i, name in ipairs({ "Poison", "Faint", "FireSpread", "Frostbite", "Wet", "Oil", "Sleep" }) do
        rows[i] = { id = i, name = name, active = true, remain = 5, duration = 10, at = 1 }
    end
    draw(FULL_HD, rows, s, 1)
    local bars = rec.calls_of("gauge")
    eq(#bars, 6, "six"); eq(bars[6].color, abgr(0x9A8060), "Oil, the sixth, is the last")
    -- an active row that is not one: no time left as read, or none that is a number
    draw(FULL_HD, { { id = 3, name = "Faint", active = true, remain = 0, duration = 8, at = 1 },
        { id = 3, name = "Faint", active = true, remain = "x", duration = 8, at = 1 } }, s, 1)
    eq(#rec.calls, 0, "none drawn")
end)

i18n.set("en")
T.finish()
