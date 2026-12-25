package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local I18n = require("DD2DamageMeter/i18n")
local Model = require("DD2DamageMeter/hidden_stats_model")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local Canvas = require("DD2DamageMeter/native/canvas")
local Bounds = require("window_bounds")
local Fixture = require("hidden_fixture")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install()
rec.width = Bounds.width -- its texts about as wide as in the game's font
Gfx.fake(rec)

-- a row's name and its number, as the elements of the game's own rows have them
local NAME, NUMBER, GUILD_GREY = 0x66F3FBFF, 0x59FFFFFF, 0x59F3FBFF
-- of the game's descriptions, for a line of words
local GOLD = 0x66B6D6EC
local FONT_K = 1.2
local SPACE = Bounds.width(" ", 1) / FONT_K -- how wide one is, x the font size
local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
    { 5120, 1440 } }

-- The anchors as game/hidden_screens.lua gives them: a ring's and any card's without a lower part, a weapon's and an
-- armour's, the guild's.
local ITEMS = { x = 1212, y = 423, width = 480, bottom = 974,
    section = { x = 1193.7, y = 408, line = { x = 1193.7, w = 530 } } }
local GEAR = { x = 1212, y = 888, width = 480, bottom = 974,
    section = { x = 1193.7, y = 888, line = { x = 1199.6, w = 520 } } }
local GUILD = { x = 967.4, y = 561, width = 523, up = true, section = { x = 967.4, y = 567 } }

-- The display d from here on, { width, height }.
local function on(d)
    ui.reset()
    ui.display = { x = d[1], y = d[2] }
end

-- How much of the length it is drawn at a line of the game's is to be seen: the rest of it fades out at its end.
local SEEN = 0.957

-- The lines asked for by `calls` as the player sees them on a display dh high: { { art, x0, y0, x1, y1 } } in px, from
-- the elements the canvas makes of them.
local function seen_lines(calls, dh)
    local host, made = { generation = 1 }, {}
    function host:room() return 1000 end
    function host:has() return true end
    function host:add(_, art)
        made[#made + 1] = { art = art, p = {} }
        return made[#made]
    end
    function host:set(el, name, a, b) el.p[name] = { a, b } end
    local canvas = Canvas.new({ px = function() return 20 end, width = function() return 0 end,
        stretch = function() return 1 end, epoch = function() return 0 end })
    canvas:begin(dh)
    for _, c in ipairs(calls) do canvas.back:seam(c.art, c.x0, c.y0, c.x1, c.y1, c.alpha) end
    canvas:publish()
    eq(canvas:apply(host), true, "shown whole"); eq(#made, #calls, "every line")
    table.sort(made, function(a, b) return a.p.Priority[1] < b.p.Priority[1] end)
    local out = {}
    for i, el in ipairs(made) do
        local x, y, length = el.p.Position[1], el.p.Position[2], el.p.Size[1] * SEEN
        local down = el.p.Rotation[1] == 90
        out[i] = { art = el.art, x0 = x, y0 = y, x1 = down and x or x + length, y1 = down and y + length or y }
    end
    return out
end

-- What the player sees of a frame: across = { line } and down = { line }, texts = { text }, all in GUI units from the
-- section's left end (x) and from the display's top (y).
local function draw(d, rows, anchor)
    rec.clear()
    local err = HiddenStatsUI.draw({ rows = rows }, anchor)
    if err then error("draw failed: " .. err, 2) end
    local u, left = d[2] / 1080, anchor.section.x * d[1] / 1920
    local out = { across = {}, down = {}, texts = {}, u = u }
    for _, c in ipairs(seen_lines(rec.calls_of("seam"), d[2])) do
        local l = { art = c.art, x0 = (c.x0 - left) / u, x1 = (c.x1 - left) / u, y0 = c.y0 / u, y1 = c.y1 / u }
        local list = c.y0 == c.y1 and out.across or out.down
        list[#list + 1] = l
    end
    for _, c in ipairs(rec.calls) do
        if c.fn ~= "seam" then
            local x0, y0, x1, y1 = Bounds.box(c)
            out.texts[#out.texts + 1] = { text = c.text, color = c.color, size = c.px * FONT_K / u, style = c.style,
                narrow = c.narrow, x0 = (x0 - left) / u, x1 = (x1 - left) / u, y0 = y0 / u, y1 = y1 / u,
                middle = (c.y + c.px * 0.485) / u }
        end
    end
    return out
end

local ROWS = { { name = "Макс. здоровье", value = "+100" }, { name = "Предел веса", value = "+5 кг" } }

test("items: under the block's last line, its standing lines and one under each row, on every display", function()
    for _, d in ipairs(DISPLAYS) do
        on(d)
        local what = d[1] .. "x" .. d[2] .. " "
        local p = draw(d, ROWS, ITEMS)
        eq(#p.down, 2, what .. "two standing lines")
        for i, x in ipairs({ 16, 502 }) do
            near(p.down[i].x0, x, 1e-6, what .. "where the block's are")
            near(p.down[i].y0, 408, 1e-6, what .. "from its last line")
        end
        eq(#p.across, 2, what .. "one under each row, none at the top: the game's is there")
        for i, l in ipairs(p.across) do
            near(l.x0, 0, 1e-6, what .. "from the left end")
            near(l.x1, 530 * SEEN, 1e-6, what .. "as far as the game's line over them")
            near(l.y0, 408 + 48 * i, 1e-6, what .. "48 a row")
        end
        for _, l in ipairs(p.across) do eq(l.art, "items_line", what .. "this screen's lines") end
        eq(#p.texts, 4, what .. "two rows")
        for i, c in ipairs(p.texts) do
            near(c.size, 24, 1e-6, what .. "as large as the game's rows"); eq(c.style, "menu", "its letters")
            near(c.middle, 408 + 48 * ((i + 1) // 2) - 24, 1e-6, what .. "in the middle of its row")
            eq(c.color, i % 2 == 1 and NAME or NUMBER, what .. "the game's greys: " .. i)
            if i % 2 == 1 then near(c.x0, 25, 1e-6, what .. "the names at the left")
            else near(c.x1, 493, 1e-6, what .. "the numbers at the right") end
        end
    end
end)

test("items: the standing lines go 6.5 past the last one, whatever the number of rows", function()
    for _, d in ipairs(DISPLAYS) do
        on(d)
        for n = 1, 3 do
            local what = d[1] .. "x" .. d[2] .. " " .. n .. ": "
            local p = draw(d, { table.unpack({ ROWS[1], ROWS[2], ROWS[1] }, 1, n) }, ITEMS)
            for _, l in ipairs(p.down) do
                near(l.y1 - p.across[n].y0, 6.5, 1e-6, what .. "seen past the last line")
            end
        end
    end
end)

test("under a weapon's card: its lines begin and end as the card's do, two rows share the room there is", function()
    for _, d in ipairs(DISPLAYS) do
        on(d)
        local from = (1199.6 - 1193.7) * d[1] / 1920 / (d[2] / 1080)
        for n, row in ipairs({ 48, 43 }) do
            local what = d[1] .. "x" .. d[2] .. " " .. n .. ": "
            local p = draw(d, { table.unpack(ROWS, 1, n) }, GEAR)
            eq(#p.across, n, what .. "one under each row"); eq(#p.down, 2, what .. "two standing lines")
            for i, l in ipairs(p.across) do
                near(l.x0, from, 1e-6, what .. "begins with the card's")
                near(l.x1, from + 520 * SEEN, 1e-6, what .. "ends with it")
                near(l.y0, 888 + row * i, 1e-6, what .. row .. " a row")
            end
            eq(p.across[n].y0 <= 974 + 1e-6, true, what .. "over the hints of the keys")
            for i, x in ipairs({ 16, 502 }) do
                near(p.down[i].x0, x, 1e-6, what .. "the standing ones where the card's are")
                near(p.down[i].y0, 888, 1e-6, what .. "from its last line")
                near(p.down[i].y1, 888 + row * n + 6.5, 1e-6, what .. "a little past the last one")
            end
            for i, c in ipairs(p.texts) do
                near(c.size, 24, 1e-6, what .. "the letters as large as ever")
                near(c.middle, 888 + row * ((i + 1) // 2) - row / 2, 1e-6, what .. "in the middle of the row")
            end
        end
    end
end)

test("with less room than 40 a row the rows are close together, with a text's letters; under 27 each none", function()
    local d = { 1920, 1080 }
    on(d)
    local function calls(y, n, bottom)
        rec.clear()
        local rows = {}
        for i = 1, n do rows[i] = ROWS[1] end
        local a = { x = 1212, y = y, width = 480, bottom = bottom, section = { x = 1193.7, y = y } }
        eq(HiddenStatsUI.draw({ rows = rows }, a), nil, "no error")
        return #rec.calls
    end
    local function under(y, ...)
        local a = { x = 1212, y = y, width = 480, bottom = 974, section = { x = 1193.7, y = y } }
        return draw(d, { ... }, a)
    end
    local p = under(888, ROWS[1], ROWS[2], ROWS[1])
    for i, l in ipairs(p.across) do near(l.y0, 888 + 86 / 3 * i, 1e-6, "three rows under 888: 28.7 each") end
    for i, c in ipairs(p.texts) do
        near(c.size, 20, 1e-6, "a text's letters")
        near(c.middle, 888 + 86 / 3 * ((i + 1) // 2 - 0.5), 1e-6, "in the middle of the row")
    end
    near(under(934, ROWS[1]).texts[1].size, 24, 1e-6, "40 for one"); near(under(935, ROWS[1]).texts[1].size, 20,
        1e-6, "39 for one")
    eq(calls(947, 1, 974) > 0, true, "27 for one"); eq(calls(948, 1, 974), 0, "26 for one")
    eq(calls(888, 4, 974), 0, "four rows under 888")
    eq(calls(950, 1, 974), 0, "under the panel of the special skills")
    eq(calls(974, 1, 974), 0, "no room at all"); eq(calls(950, 1, nil) > 0, true, "no limit said")
    -- a text takes the height it needs, the rows share what is left
    local text = { text = "Барбатос и ещё 1" }
    near(under(875, ROWS[1], text).across[1].y0, 875 + 48, 1e-6, "room for all of it")
    p = under(880, ROWS[1], text)
    near(p.across[1].y0, 880 + 45, 1e-6, "the row lower"); near(p.across[2].y0, 974, 1e-6, "the text as high")
    -- and is as close as they are when that is not enough
    p = under(888, text, ROWS[1], ROWS[2])
    for i, l in ipairs(p.across) do near(l.y0, 888 + 86 / 3 * i, 1e-6, "a text and two rows, all alike") end
    near(p.texts[1].middle, 888 + 86 / 6, 1e-6, "the text in the middle of its own")
    near(under(930, text).across[1].y0, 974, 1e-6, "a text alone in the room there is")
    rec.clear()
    HiddenStatsUI.draw({ rows = { text } }, { x = 1212, y = 950, width = 480, bottom = 974,
        section = { x = 1193.7, y = 950 } })
    eq(#rec.calls, 0, "a text alone that has none")
end)

-- The guild's: as far over the line of the header as the game's table begins under the header's other line.
local GAP = 15.5

test("the guild: a table of its own over the header, growing up, the game's table under the header mirrored", function()
    for _, d in ipairs(DISPLAYS) do
        on(d)
        for n = 1, 3 do
            local what = d[1] .. "x" .. d[2] .. " " .. n .. ": "
            local p = draw(d, { table.unpack({ ROWS[1], ROWS[2], ROWS[1] }, 1, n) }, GUILD)
            local foot = 567 - GAP
            local top = foot - 45 * n
            eq(#p.down, 2, what .. "two standing lines")
            eq(#p.across, n + 1, what .. "over, between and under the rows")
            for i, x in ipairs({ 4, 524 }) do
                near(p.down[i].x0, x, 1e-6, what .. "where the table's are")
                near(p.down[i].y0, top, 1e-6, what .. "from its first line")
                near(p.down[i].y1, foot + 4.5, 1e-6, what .. "a little past its last one")
                eq(p.down[i].art, "guild_line", what .. "this screen's lines")
            end
            for i, l in ipairs(p.across) do
                near(l.y0, top + 45 * (i - 1), 1e-6, what .. "45 a row, the last a gap over the header: " .. i)
                near(p.down[1].x0 - l.x0, 4, 1e-6, what .. "past the left one")
                near(l.x1 - p.down[2].x0, 3, 1e-6, what .. "past the right one")
                eq(l.art, "guild_line", what .. "this screen's lines")
            end
        end
        local what, p = d[1] .. "x" .. d[2] .. " ", draw(d, ROWS, GUILD)
        local top = 567 - GAP - 90
        near(p.texts[1].x0, 13, 1e-6, what .. "the names"); near(p.texts[2].x1, 515, 1e-6, what .. "the numbers")
        near(p.texts[1].middle, top + 22.5, 1e-6, what .. "in the middle of its row")
        for i, c in ipairs(p.texts) do eq(c.color, GUILD_GREY, what .. "one grey, the table's: " .. i) end
    end
end)

test("the section goes where the block is, and to the measured place when that is not read", function()
    local d = { 1920, 1080 }
    on(d)
    local lower = { x = 1, y = 2, width = 3, section = { x = 1000, y = 500 } }
    near(draw(d, ROWS, lower).down[1].y0, 500, 1e-6, "under another block's last line")
    near(rec.calls_of("seam")[1].x0, 1016, 1e-6, "from its left end")
    HiddenStatsUI.draw({ rows = ROWS }, lower)
    for _, c in ipairs({ { nil, 1193.7 + 16, 408 }, { true, 967.4 + 4, 567 - GAP - 90 } }) do
        rec.clear()
        eq(HiddenStatsUI.draw({ rows = ROWS }, { x = 1, y = 2, width = 3, up = c[1] }), nil, "no error")
        local first = rec.calls_of("seam")[1]
        near(first.x0, c[2], 1e-6, "the measured left end"); near(first.y0, c[3], 1e-6, "the measured line")
    end
end)

test("a text: smaller, all in gold, wrapped, the row as high as its lines need", function()
    local d = { 2560, 1440 }
    on(d)
    local bane = { text = "Низший дракон, Каратель, Разоритель Священного сада, Разоритель Агамена, Губитель "
        .. "Вермунда, Губитель островного лагеря и ещё 3" }
    local p = draw(d, { ROWS[1], bane, ROWS[2] }, ITEMS)
    local lines, words = {}, {}
    for _, c in ipairs(p.texts) do
        if c.size < 23 then lines[#lines + 1], words[#words + 1] = c, c.text end
    end
    eq(#lines >= 3, true, "several lines: " .. #lines); eq(table.concat(words, " "), bane.text, "every word")
    for i, c in ipairs(lines) do
        near(c.size, 20, 1e-6, "smaller"); eq(c.color, GOLD, "gold"); near(c.x0, 25, 1e-6, "from the left")
        near(c.middle, 456 + 11 + (i - 0.5) * 27, 1e-6, "27 a line")
    end
    near(p.across[2].y0, 456 + 22 + 27 * #lines, 1e-6, "its line under all of them")
    near(p.across[3].y0 - p.across[2].y0, 48, 1e-6, "then the next row")
end)

-- A row whose name and value are `long` units wide in all, in letters of the size `size`.
local function row_of(long, size)
    local value = "+20%"
    local letter = Bounds.width("о", size / FONT_K)
    local n = math.floor((long - Bounds.width(value, size / FONT_K)) / letter)
    return { name = string.rep("о", n), value = value }, n * letter + Bounds.width(value, size / FONT_K)
end

test("a name and a value with room for a space between them are as large as ever; with less their letters are narrower",
    function()
    -- the room of a row on each screen, from the left end of the names to the right one of the values
    for _, screen in ipairs({ { ITEMS, 468 }, { GUILD, 502 } }) do
        local anchor, room = screen[1], screen[2]
        for _, d in ipairs(DISPLAYS) do
            on(d)
            for _, want in ipairs({ room - 40, room - 8, room + 6, room + 40, room + 90 }) do
                local row, long = row_of(want, 24)
                local what = d[1] .. "x" .. d[2] .. " " .. room .. " for " .. long .. ": "
                local p = draw(d, { row, ROWS[1] }, anchor)
                local name, value = p.texts[1], p.texts[2]
                near(name.size, 24, 1e-6, what .. "as high as the rows beside it")
                near(value.size, 24, 1e-6, what .. "the value too")
                near(name.narrow, math.min(1, (room - SPACE * 24) / long), 1e-6, what .. "as wide as there is room")
                eq(value.narrow, name.narrow, what .. "both alike")
                near(value.x1 - name.x0, room, 1e-6, what .. "from end to end")
                eq(value.x0 - name.x1 >= SPACE * 24 - 1e-6, true, what .. "a space between them")
                eq(p.texts[3].narrow, 1, what .. "the next row as ever")
            end
        end
    end
end)

test("letters are never narrower than 0.8 of their width: a longer row is smaller as well", function()
    local d = { 1920, 1080 }
    on(d)
    local p = draw(d, { (row_of(700, 24)), ROWS[1] }, ITEMS)
    local name, value = p.texts[1], p.texts[2]
    eq(name.narrow, 0.8, "no narrower"); eq(value.narrow, 0.8, "the value too")
    eq(name.size < 24, true, "smaller"); near(value.size, name.size, 1e-6, "both alike")
    near(value.x0 - name.x1, SPACE * 24, 0.01, "apart"); near(value.x1, 493, 1e-6, "at the right")
end)

test("rows close together are all in the small letters, a long one of them narrower", function()
    local d = { 1920, 1080 }
    on(d)
    local row, long = row_of(490, 20)
    local anchor = { x = 1212, y = 888, width = 480, bottom = 974, section = { x = 1193.7, y = 888 } }
    local p = draw(d, { ROWS[1], row, ROWS[2] }, anchor)
    for i, c in ipairs(p.texts) do near(c.size, 20, 1e-6, "one height: " .. i) end
    near(p.texts[3].narrow, (468 - SPACE * 20) / long, 1e-6, "narrower"); eq(p.texts[1].narrow, 1, "the others not")
end)

-- How many lines the game's description of an augment takes at the guild, by its own line breaks: the most in any of its
-- languages. By vocation, a digit an augment.
local LINES = { Job01 = "21122", Job02 = "21222", Job03 = "13222", Job04 = "22231", Job05 = "12212", Job06 = "22121",
    Job07 = "22231", Job08 = "22222", Job09 = "33332", Job10 = "2235345" }
-- How many rows there is room for under one line, two, and so on.
local ROOM_FOR = { 3, 3, 2, 1, 1 }

local function description_lines(id)
    local job, n = id:match("^(Job%d%d)_(%d%d)$")
    return tonumber(LINES[job]:sub(n + 1, n + 1)) or error("not known: " .. id)
end

-- Rows that say it whole rather than shortly: the letters of their name and value are narrower; by name, how much of
-- their width they keep at least with the widths of this test (Bounds.width).
local NARROW = { ["Восстановление выносливости без пешек"] = 0.82, ["Отравление"] = 0.83,
    ["Скорость чтения заклинаний без пешек"] = 0.86, ["Шанс дополнительного золота / мяса"] = 0.88,
    ["Воскрешение наёмной пешки"] = 0.88, ["Восстановление выносливости"] = 0.92,
    ["Получаемый урон в забытых обрядах"] = 0.92, ["Расход выносливости на блок щитом"] = 0.93,
    ["Восстановление макс. выносливости"] = 0.93, ["Восстановление здоровья"] = 0.99,
    ["Устойчивость к ледяным оковам"] = 0.99, ["Устойчивость к дробящему урону"] = 0.99,
    ["Blighted"] = 0.85, ["Dash Stamina Cost without Pawns"] = 0.95, ["Stamina Recovery without Pawns"] = 0.97 }
-- Three rows under a weapon's card are close together, all of them in a text's letters: by its item.
local CLOSE = { [1906] = true }

-- Every augment, ring, weapon, armour, food and potion as it is shown, on every display, in both languages, for a
-- character at the end of the game, a pawn and one nobody knows; the player's food has the longest words a clock can
-- give it, the pawn's ring a win of those it takes: fn(item, panel's picture, what)
local SHOWN = { player = {}, pawn = { won = 1 }, unknown = Fixture.UNKNOWN }
for k, v in pairs(Fixture.PLAYER) do SHOWN.player[k] = v end
for k, v in pairs(Fixture.PAWN) do SHOWN.pawn[k] = v end
SHOWN.player.clock = { hours = 71, count = 12, of = 99, stored = true }
SHOWN.player.won = 0
local function each(fn)
    for _, d in ipairs(DISPLAYS) do
        on(d)
        for _, lang in ipairs({ "ru", "en" }) do
            I18n.set(lang)
            for _, item in ipairs(Fixture.LIST) do
                for who, shown in pairs(SHOWN) do
                    local panel = Model.panel(Fixture.entry(item), item.raw(), shown)
                    if panel then
                        local anchor = ({ augment = GUILD, ring = ITEMS, food = ITEMS, gear = GEAR })[item.kind]
                        fn(item, draw(d, panel.rows, anchor), panel, table.concat({ item.name, lang, who,
                            d[1] .. "x" .. d[2] }, " "), lang)
                    end
                end
            end
        end
    end
end

test("everything there is, in both languages, on every display: no name near its number, nothing out of its frame",
    function()
    local n, narrowed = 0, {}
    each(function(item, p, panel, what)
        n = n + 1
        local guild = item.kind == "augment"
        local left, right = p.down[1].x0 + 9, p.down[2].x0 - 9
        local top, bottom = p.down[1].y0, p.across[#p.across].y0
        local i = 0
        for _, r in ipairs(panel.rows) do
            if r.name then
                local name, value = p.texts[i + 1], p.texts[i + 2]
                eq(name.text .. "|" .. value.text, r.name .. "|" .. r.value, what .. ": whole")
                for _, c in ipairs({ name, value }) do
                    near(c.size, CLOSE[item.id] and 20 or 24, 1e-6, what .. ": as high as every row: " .. c.text)
                    eq(c.narrow, name.narrow, what .. ": both alike: " .. r.name)
                end
                if name.narrow < 1 then
                    narrowed[r.name] = math.min(narrowed[r.name] or 1, name.narrow)
                end
                if value.x0 - name.x1 < SPACE * name.size - 0.01 then
                    error(string.format("%s: %s and %s only %.1f apart", what, r.name, r.value, value.x0 - name.x1), 0)
                end
                i = i + 2
            else
                eq(guild, false, what .. ": no list of enemies at the guild")
                while p.texts[i + 1] and p.texts[i + 1].color == GOLD do i = i + 1 end
            end
        end
        eq(i, #p.texts, what .. ": all looked at")
        for _, c in ipairs(p.texts) do
            if c.x0 < left - 0.01 or c.x1 > right + 0.01 or c.y0 < top or c.y1 > bottom then
                error(string.format("%s: %s at %.1f %.1f %.1f %.1f is out of %.1f %.1f %.1f %.1f", what, c.text, c.x0,
                    c.y0, c.x1, c.y1, left, top, right, bottom), 0)
            end
            for _, l in ipairs(p.across) do
                if l.y0 > c.y0 and l.y0 < c.y1 then error(what .. ": a line through " .. c.text, 0) end
            end
        end
        eq(guild or bottom <= 974 + 1e-6, true, what .. ": over the hints of the keys")
        if guild then near(bottom, 567 - GAP, 1e-6, what .. ": over the header") end
        for _, l in ipairs(p.down) do
            local past = l.y1 - bottom
            if math.abs(past - (guild and 4.5 or 6.5)) > 1e-6 then
                error(what .. ": a standing line ends " .. past .. " past the last one", 0)
            end
        end
    end)
    eq(n > 1500, true, "looked at: " .. n)
    for name, k in pairs(narrowed) do
        eq(k >= (NARROW[name] or 1), true, "narrower than it may be: " .. name .. " " .. k)
    end
    for name in pairs(NARROW) do eq(narrowed[name] ~= nil, true, "in letters as wide as ever: " .. name) end
end)

test("the lines of every augment's description are known, and of no other", function()
    local digits, augments = 0, 0
    for _, of_job in pairs(LINES) do digits = digits + #of_job end
    for _, item in ipairs(Fixture.LIST) do
        if item.kind == "augment" then
            augments = augments + 1
            eq(description_lines(item.id) >= 1, true, item.name)
        end
    end
    eq(augments, 52, "augments"); eq(digits, 52, "lengths")
end)

test("the guild: the section stays clear of the description in every language of the game", function()
    each(function(item, p, _, what)
        if item.kind ~= "augment" then return end
        local lines, rows = description_lines(item.id), #p.across - 1
        eq(rows <= ROOM_FOR[lines], true, what .. ": " .. rows .. " rows under " .. lines .. " lines")
        -- thirty units a line; the lowest letters of the first one end at 382.5
        local room = p.across[1].y0 - (352.5 + 30 * lines)
        if room < 3 then error(string.format("%s: %.1f under %d lines of description", what, room, lines), 0) end
    end)
end)

T.finish()
