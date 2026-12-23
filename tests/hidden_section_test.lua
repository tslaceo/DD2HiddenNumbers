package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local I18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Model = require("DD2DamageMeter/hidden_stats_model")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local Canvas = require("DD2DamageMeter/native/canvas")
local Bounds = require("window_bounds")
local Fixture = require("hidden_fixture")

local GOLD = 0x66B6D6EC
-- a row's name and its number, as the elements of the game's own rows have them
local NAME, NUMBER, GUILD_GREY = 0x66F3FBFF, 0x59FFFFFF, 0x59F3FBFF
local FONT_K = 1.2
local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
    { 5120, 1440 } }

-- The anchors as game/hidden_screens.lua gives them.
local ITEMS = { x = 1212, y = 423, width = 480, section = { x = 1193.7, y = 408 } }
local GUILD = { x = 967.4, y = 561, width = 523, up = true, section = { x = 967.4, y = 567 } }

local settings
-- fn(rec, d) with the native lists on the display d, texts as wide as the game's.
local function natively(d, fn)
    ui.reset()
    HiddenStatsUI.reset()
    settings = Settings.load({ read = function() return {} end, write = function() end })
    ui.display = { x = d[1], y = d[2] }
    local rec = require("stubs/native").install()
    rec.width = Bounds.width
    local ok, err = pcall(fn, rec, d)
    rec.remove()
    if not ok then error(err, 0) end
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
local function draw(rec, d, rows, anchor)
    rec.clear()
    local err = HiddenStatsUI.draw({ rows = rows }, anchor, settings)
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
                x0 = (x0 - left) / u, x1 = (x1 - left) / u, y0 = y0 / u, y1 = y1 / u,
                middle = (c.y + c.px * 0.485) / u }
        end
    end
    return out
end

local ROWS = { { name = "Макс. здоровье", value = "+100" }, { name = "Предел веса", value = "+5 кг" } }

test("items: under the block's last line, its standing lines and one under each row, on every display", function()
    for _, d in ipairs(DISPLAYS) do
        natively(d, function(rec)
            local what = d[1] .. "x" .. d[2] .. " "
            local p = draw(rec, d, ROWS, ITEMS)
            eq(#p.down, 2, what .. "two standing lines")
            for i, x in ipairs({ 16, 502 }) do
                near(p.down[i].x0, x, 1e-6, what .. "where the block's are")
                near(p.down[i].y0, 408, 1e-6, what .. "from its last line")
                near(p.down[i].y1, 504, 1e-6, what .. "to the last line")
            end
            eq(#p.across, 2, what .. "one under each row, none at the top: the game's is there")
            for i, l in ipairs(p.across) do
                near(l.x0, 0, 1e-6, what .. "from the left end")
                near(l.x1, 507, 1e-6, what .. "as far as the game's line over them")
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
        end)
    end
end)

test("the guild: on the header's line, growing up, with a line of its own at the top", function()
    for _, d in ipairs(DISPLAYS) do
        natively(d, function(rec)
            local what = d[1] .. "x" .. d[2] .. " "
            local p = draw(rec, d, ROWS, GUILD)
            local top = 567 - 90
            for i, x in ipairs({ 4, 524 }) do
                near(p.down[i].x0, x, 1e-6, what .. "where the table's are")
                near(p.down[i].y0, top, 1e-6, what .. "from its top")
                near(p.down[i].y1, 567, 1e-6, what .. "to the header")
            end
            eq(#p.across, 2, what .. "at the top and between the rows, none at the bottom: the header's is there")
            near(p.across[1].y0, top, 1e-6, what .. "the top"); near(p.across[2].y0, top + 45, 1e-6, what .. "45 a row")
            for _, l in ipairs(p.across) do
                near(l.x0, 0, 1e-6, what .. "from the left end"); near(l.x1, 528, 1e-6, what .. "to the right one")
                eq(l.art, "guild_line", what .. "this screen's lines")
            end
            near(p.texts[1].x0, 13, 1e-6, what .. "the names"); near(p.texts[2].x1, 515, 1e-6, what .. "the numbers")
            near(p.texts[1].middle, top + 22.5, 1e-6, what .. "in the middle of its row")
            for i, c in ipairs(p.texts) do eq(c.color, GUILD_GREY, what .. "one grey, the table's: " .. i) end
        end)
    end
end)

test("the section goes where the block is, and to the measured place when that is not read", function()
    natively({ 1920, 1080 }, function(rec, d)
        local lower = { x = 1, y = 2, width = 3, section = { x = 1000, y = 500 } }
        near(draw(rec, d, ROWS, lower).down[1].y0, 500, 1e-6, "under another block's last line")
        near(rec.calls_of("seam")[1].x0, 1016, 1e-6, "from its left end")
        HiddenStatsUI.draw({ rows = ROWS }, lower, settings)
        for _, c in ipairs({ { nil, 1193.7 + 16, 408 }, { true, 967.4 + 4, 567 - 90 } }) do
            rec.clear()
            eq(HiddenStatsUI.draw({ rows = ROWS }, { x = 1, y = 2, width = 3, up = c[1] }, settings), nil, "no error")
            local first = rec.calls_of("seam")[1]
            near(first.x0, c[2], 1e-6, "the measured left end"); near(first.y0, c[3], 1e-6, "the measured line")
        end
    end)
end)

test("a text: smaller, all in gold, wrapped, the row as high as its lines need", function()
    natively({ 2560, 1440 }, function(rec, d)
        local bane = { text = "Низший дракон, Каратель, Разоритель Священного сада, Разоритель Агамена, Губитель "
            .. "Вермунда, Губитель островного лагеря и ещё 3" }
        local p = draw(rec, d, { ROWS[1], bane, ROWS[2] }, ITEMS)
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
end)

test("a name and a value too long for a line are drawn smaller, twenty units apart", function()
    natively({ 1920, 1080 }, function(rec, d)
        local row = { name = string.rep("Урон ", 8) .. "Урон", value = "+100 и +200%" }
        local p = draw(rec, d, { row, ROWS[1] }, ITEMS)
        eq(p.texts[1].size < 24, true, "smaller"); near(p.texts[1].size, p.texts[2].size, 1e-6, "both alike")
        near(p.texts[2].x0 - p.texts[1].x1, 20, 0.01, "apart"); near(p.texts[2].x1, 493, 1e-6, "at the right")
        near(p.texts[3].size, 24, 1e-6, "the next row as ever")
    end)
end)

-- How many lines the game's description of an augment takes at the guild. In Russian as seen in the game: these, two
-- at most for any other. In English by its length in letters, a line taken for forty, fewer than it holds; three lines
-- where the length is not known.
local RUSSIAN = { Job10_03 = 4, Job03_01 = 3, Job10_05 = 3, Job10_06 = 3 }
local ENGLISH = {
    Provocation = 59, Mettle = 43, Thew = 48, Dominion = 59, Diligence = 71, Ambuscade = 84, Endurance = 38,
    Radiance = 77, Lethality = 61, Avidity = 78, Apotropaism = 41, Beatitude = 104, Intervention = 68,
    Perpetuation = 84, Exaltation = 54, Subtlety = 58, Gratification = 72, Poise = 68, Vigor = 74, Verve = 29,
    Vitality = 37, Impact = 73, Pertinacity = 66, Dominance = 37, Intrepidity = 65, Asperity = 78, Stasis = 51,
    Constancy = 42, Catalysis = 83, Sagacity = 27, Conveyance = 56, Opulence = 58, Polarity = 75, Refulgence = 96,
    Athleticism = 46, Sustainment = 78, Voracity = 67, Prolificity = 69, Ascendancy = 62, Amelioration = 72,
    Detection = 116, Enlightenment = 93, Fugacity = 104, Obfuscation = 103, Allure = 63, Zeal = 66, Dynamism = 81,
    Advertence = 76, Fortuity = 175, Lupinity = 77,
}
local function description_lines(item, lang)
    if lang == "ru" then return RUSSIAN[item.id] or 2 end
    return math.ceil((ENGLISH[item.name] or 120) / 40)
end

-- Names that are clearer whole than short: a little smaller than the game's rows, so that they stand apart from the value.
local LONG = { ["Вся атака после парирования"] = true, ["Здоровье без попаданий"] = true,
    ["Strength with a load up to 10 kg"] = true, ["Strength with a load up to 20 kg"] = true }

-- Every augment and ring as it is shown, on every display, in both languages, for a character at the end of the game,
-- a pawn and one nobody knows: fn(item, panel's picture, what)
local SHOWN = { player = Fixture.PLAYER, pawn = Fixture.PAWN, unknown = Fixture.UNKNOWN }
local function each(fn)
    for _, d in ipairs(DISPLAYS) do
        natively(d, function(rec)
            for _, lang in ipairs({ "ru", "en" }) do
                I18n.set(lang)
                for _, item in ipairs(Fixture.LIST) do
                    for who, shown in pairs(SHOWN) do
                        local panel = Model.panel(Fixture.entry(item), item.raw(lang), shown)
                        if panel then
                            local anchor = item.kind == "augment" and GUILD or ITEMS
                            fn(item, draw(rec, d, panel.rows, anchor), panel, table.concat({ item.name, lang, who,
                                d[1] .. "x" .. d[2] }, " "), lang)
                        end
                    end
                end
            end
        end)
    end
end

test("every augment and ring, both languages, every display: no name near its number, nothing out of its frame",
    function()
    local n = 0
    each(function(item, p, panel, what)
        n = n + 1
        local guild = item.kind == "augment"
        local left, right = p.down[1].x0 + 9, p.down[2].x0 - 9
        local top, bottom = p.down[1].y0, p.down[1].y1
        local i = 0
        for _, r in ipairs(panel.rows) do
            if r.name then
                local name, value = p.texts[i + 1], p.texts[i + 2]
                eq(name.text .. "|" .. value.text, r.name .. "|" .. r.value, what .. ": whole")
                if LONG[r.name] then
                    eq(name.size < 24 and name.size > 22.8, true, what .. ": a little smaller: " .. r.name .. " "
                        .. name.size)
                else
                    near(name.size, 24, 1e-6, what .. ": as large as the game's rows: " .. r.name)
                end
                if value.x0 - name.x1 < 19.99 then
                    error(string.format("%s: %s and %s only %.1f apart", what, r.name, r.value, value.x0 - name.x1), 0)
                end
                i = i + 2
            else
                eq(guild, false, what .. ": no list of enemies at the guild")
                while p.texts[i + 1] and p.texts[i + 1].size < 23 do i = i + 1 end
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
        eq(bottom <= 1080, true, what .. ": on the screen")
    end)
    eq(n > 1500, true, "looked at: " .. n)
end)

test("the lengths known are of augments there are", function()
    local names = {}
    for _, item in ipairs(Fixture.LIST) do
        if item.kind == "augment" then names[item.name] = true end
    end
    for name in pairs(ENGLISH) do eq(names[name], true, name) end
    for id in pairs(RUSSIAN) do eq(Fixture.of(id) ~= nil, true, id) end
end)

test("the guild: the section stays clear of the description, however long it is", function()
    each(function(item, p, _, what, lang)
        if item.kind ~= "augment" then return end
        local lines = description_lines(item, lang)
        local room = p.down[1].y0 - (355 + 30 * lines)
        if room < 10 then error(string.format("%s: %.0f under %d lines of description", what, room, lines), 0) end
    end)
end)

T.finish()
