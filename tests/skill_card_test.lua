package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local SkillCard = require("DD2DamageMeter/ui/skill_card")
local Bounds = require("window_bounds")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install()
rec.width = Bounds.width -- its texts about as wide as in the game's font
Gfx.fake(rec)

local GREY = 0x59F3FBFF -- the rows of the guild's own
local FONT_K = 1.2
local SPACE = Bounds.width(" ", 1) / FONT_K -- how wide one is, x the font size
local SEEN = 0.957      -- how much of the length it is drawn at a line of the game's is to be seen
local DISPLAYS = { { 1280, 720 }, { 1280, 800 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
    { 5120, 1440 } }

-- The card in the canvas of 1920 x 1080 which the game centres on the display: the left end of its texts, the end of
-- the line over the hint as it is seen, the header under it, and the film at its left with its frame.
local LEFT, RIGHT, HINT, LINE_H, UNDER = 1234, 1234 + 520 * SEEN, 495, 30, 631
local NAME_X, NAME_Y = 1234, 319
local FILM = { x1 = 1209, y0 = 370, y1 = 606 }

local d -- the display, { width, height }

-- The place as game/guild_skills.lua reads it: across stretched with the display.
local function place(lines, name_w)
    local function across(x)
        local u = d[2] / 1080
        return ((d[1] - 1920 * u) / 2 + x * u) * 1920 / d[1]
    end
    return { x = across(LEFT), y = HINT, lines = lines, line = { x = across(LEFT), w = 520 }, bottom = UNDER,
        name = { x = across(NAME_X), y = NAME_Y, w = name_w or 150 } }
end

-- What the player sees of a card, in the canvas's units: lines and texts from the top down.
local function draw(card, at)
    ui.reset()
    ui.display = { x = d[1], y = d[2] }
    rec.clear()
    local err = SkillCard.draw(card, at)
    if err then error("draw failed: " .. err, 2) end
    local u = d[2] / 1080
    local left = (d[1] - 1920 * u) / 2
    local out = { lines = {}, texts = {} }
    for _, c in ipairs(rec.calls) do
        if c.fn == "seam" then
            eq(c.art, "guild_line", "a line of the guild's")
            eq(c.y0, c.y1, "across")
            out.lines[#out.lines + 1] = { x0 = (c.x0 - left) / u, x1 = (c.x1 - left) / u, y = c.y0 / u }
        else
            local x0, y0, x1, y1 = Bounds.box(c)
            eq(c.style, "menu", "in the menus' letters"); eq(c.color, GREY, "and the guild's grey")
            out.texts[#out.texts + 1] = { text = c.text, size = c.px * FONT_K / u, narrow = c.narrow,
                x0 = (x0 - left) / u, x1 = (x1 - left) / u, y0 = y0 / u, y1 = y1 / u, middle = (c.y + c.px * 0.485) / u,
                foot = (c.y + c.px * 0.9) / u }
        end
    end
    return out
end

local function each_display(fn)
    for _, size in ipairs(DISPLAYS) do
        d = size
        fn(d[1] .. "x" .. d[2] .. " ")
    end
end

local ROWS = { { name = "Рассеется через", value = "30 с или 9 атак" }, { name = "Урон", value = "+20%" },
    { text = "Не действует на боссов" }, { name = "Четвёртая", value = "4" } }
local function rows(n) return table.move(ROWS, 1, n, 1, {}) end

test("the rows stand right under the last line of the hint, 28 high, with a line over, between and under them",
    function()
    each_display(function(what)
        for lines = 1, 3 do
            local n = 4 - lines
            local p = draw({ rows = rows(n) }, place(lines))
            eq(#p.lines, n + 1, what .. "lines for " .. n)
            local top = HINT + lines * LINE_H
            for i, l in ipairs(p.lines) do
                near(l.y, top + (i - 1) * 28, 1e-6, what .. "line " .. i)
                near(l.x0, LEFT, 1e-6, what .. "from the left end of the texts")
                near(l.x1, RIGHT, 1e-6, what .. "as far as the game's line over the hint")
            end
            eq(p.lines[n + 1].y <= UNDER, true, what .. "nothing on what comes next")
            for _, t in ipairs(p.texts) do
                near(t.size, 20, 1e-6, what .. "letters of 20: " .. t.text); eq(t.narrow, 1, what .. "wide: " .. t.text)
                near((t.middle - top) % 28, 14, 1e-6, what .. "in the middle of its row: " .. t.text)
                eq(t.x0 >= FILM.x1, true, what .. "beside the film: " .. t.text)
            end
            near(p.texts[1].x0, LEFT, 1e-6, what .. "a name at the left")
            near(p.texts[2].x1, RIGHT, 1e-6, what .. "its value at the right")
        end
    end)
end)

test("rows there is no room for are left out from the end; the price stays", function()
    each_display(function(what)
        for lines, fit in pairs({ [1] = 3, [2] = 2, [3] = 1, [4] = 0, [5] = 0 }) do
            local p = draw({ cost = "Стамина 300", rows = rows(4) }, place(lines))
            eq(#p.lines, fit > 0 and fit + 1 or 0, what .. lines .. " lines of the hint")
            eq(p.texts[1].text, "Стамина 300", what .. "the price")
            eq(p.texts[2] and p.texts[2].text, fit > 0 and ROWS[1].name or nil, what .. "the first ones")
        end
    end)
end)

test("the price ends where the values do, on the line of the name", function()
    each_display(function(what)
        local p = draw({ cost = "300 выносливости", rows = {} }, place(2))
        eq(#p.texts, 1, what .. "alone"); eq(#p.lines, 0, what .. "no rows, no lines")
        near(p.texts[1].x1, RIGHT, 1e-6, what .. "at the right")
        near(p.texts[1].foot, NAME_Y + 9.8, 1e-6, what .. "on the lower line of the name")
        near(p.texts[1].size, 20, 1e-6, what .. "in a row's letters")
    end)
end)

-- `n` letters, how wide they are in the font size of a row.
local function letters(n) return string.rep("о", n), Bounds.width("о", 20 / FONT_K) * n end

test("the price keeps 20 from the name: in narrower letters for a long one, none where there is no room", function()
    each_display(function(what)
        local cost = "300 выносливости + 45/с"
        local short = draw({ cost = cost }, place(2)).texts[1]
        for _, w in ipairs({ 300, 470 }) do
            local t = draw({ cost = cost }, place(2, w)).texts[1]
            near(t.x1, RIGHT, 1e-6, what .. "still at the right")
            eq(t.x0 >= NAME_X + w / 2 + 20 - 1e-6, true, what .. "20 from a name of " .. w)
        end
        local room = RIGHT - (NAME_X + 235 + 20)
        for _, n in ipairs({ 22, 26, 40 }) do
            local long, wide = letters(n)
            local t = draw({ cost = long }, place(2, 470)).texts[1]
            near(t.narrow, math.max(0.8, room / wide), 1e-6, what .. "narrower: " .. n)
            near(t.size, 20 * math.min(1, room / wide / 0.8), 1e-6, what .. "smaller past the least width: " .. n)
            near(t.x0, NAME_X + 235 + 20, 1e-6, what .. "just as much")
            near(t.foot, short.foot, 1e-6, what .. "on the same line")
        end
        eq(#draw({ cost = cost }, place(2, 1000)).texts, 0, what .. "a name as long as the line")
    end)
end)

test("one too long for its line has narrower letters: a name and its value, a space between them, a text by itself",
    function()
    each_display(function(what)
        local value = "30 с или 9 атак"
        local line, value_w = RIGHT - LEFT, Bounds.width(value, 20 / FONT_K)
        for _, long in ipairs({ line - 14, line + 20, line + 90, line + 300 }) do
            local n = math.floor((long - value_w) / Bounds.width("о", 20 / FONT_K))
            local name, name_w = letters(n)
            local k = (line - SPACE * 20) / (name_w + value_w)
            local text, text_w = letters(math.floor(long / Bounds.width("о", 20 / FONT_K)))
            local p = draw({ rows = { { name = name, value = value }, { text = text } } }, place(2))
            eq(#p.texts, 3, what .. "in one line each")
            local at_left, at_right, words = p.texts[1], p.texts[2], p.texts[3]
            near(at_left.narrow, math.max(0.8, math.min(1, k)), 1e-6, what .. "narrower: " .. long)
            near(at_left.size, 20 * math.min(1, k / 0.8), 1e-6, what .. "smaller past the least width: " .. long)
            eq(at_right.narrow, at_left.narrow, what .. "alike"); eq(at_right.size, at_left.size, what .. "alike")
            near(at_left.x0, LEFT, 1e-6, what .. "from the left")
            near(at_right.x1, RIGHT, 1e-6, what .. "to the right")
            eq(at_right.x0 - at_left.x1 >= SPACE * 20 - 1e-6, true, what .. "a space between them")
            near(at_left.middle, HINT + 60 + 14, 1e-6, what .. "in the middle of its row all the same")
            near(words.x0, LEFT, 1e-6, what .. "a text from the left")
            near(words.narrow, math.max(0.8, math.min(1, line / text_w)), 1e-6, what .. "a text by itself: " .. long)
            near(words.x1, LEFT + math.min(line, text_w), 1e-6, what .. "no farther than the line")
        end
    end)
end)

test("what could not be read of the place is where it was measured", function()
    each_display(function(what)
        local card = { cost = "300 выносливости", rows = rows(4) }
        local full = draw(card, place(3, 470))
        for part, at in pairs({
            everything = { name = {} }, ["the name too"] = {}, ["the line"] = place(3, 470),
            ["the width of the name"] = place(3),
        }) do
            if part == "the line" then at.line = nil end
            if part == "the width of the name" then at.name.w = nil end
            local p = draw(card, at)
            eq(#p.lines, #full.lines, what .. part .. ": as many lines"); eq(#p.texts, #full.texts, what .. part)
            for i, l in ipairs(p.lines) do
                near(l.x0, full.lines[i].x0, 1e-6, what .. part); near(l.x1, full.lines[i].x1, 1e-6, what .. part)
                near(l.y, full.lines[i].y, 1e-6, what .. part)
            end
            for i, t in ipairs(p.texts) do
                near(t.x0, full.texts[i].x0, 1e-6, what .. part)
                near(t.middle, full.texts[i].middle, 1e-6, what .. part)
            end
        end
    end)
end)

test("nothing to show draws nothing, and nothing raises", function()
    d = { 1920, 1080 }
    for _, card in ipairs({ {}, { rows = {} }, { cost = " ", rows = { {}, { name = "a" }, { text = "" }, 5 } },
            { cost = 300, rows = "x" }, 5 }) do
        local p = draw(card, place(1))
        eq(#p.texts + #p.lines, 0, "nothing")
    end
    eq(SkillCard.draw(nil, place(1)), nil, "no card"); eq(SkillCard.draw({ cost = "a" }, nil), nil, "no place")
    eq(#rec.calls, 0, "nothing drawn")
    local p = draw({ rows = { { name = "a" }, ROWS[2] } }, place(1))
    eq(#p.lines, 2, "a row without words takes no place"); near(p.lines[1].y, HINT + LINE_H, 1e-6)
    ui.display = nil
    eq(SkillCard.draw({ cost = "a" }, place(1)), nil, "no display")
    ui.display = { x = 1920, y = 1080 }
    local err = SkillCard.draw({ rows = rows(1) }, { x = "left", name = {} })
    eq(type(err), "string", "an error is given, not raised")
end)

T.finish()
