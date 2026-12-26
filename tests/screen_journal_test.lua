package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The journal on the full screen (ui/screen_journal.lua with the pages of ui/journal_tabs.lua and the pen of
-- ui/journal_pen.lua). What is drawn is looked at in the units of the game's menus (1920 x 1080 on the picture), the
-- same on every display.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Kit = require("DD2DamageMeter/ui/kit")
local Overlay = require("DD2DamageMeter/ui/overlay")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local ScreenJournal = require("DD2DamageMeter/ui/screen_journal")
local F = require("journal_fixture")

local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 }, { 1280, 800 } }

local TAGS = { [0x25] = "ARROW_L", [0x27] = "ARROW_R" }
local function sign_of(vk) return TAGS[vk], "?" end

-- What the page's list draws besides the calls of stubs/native.lua.
local function add_screen_calls(rec)
    local function add(fn, names)
        rawset(rec.window, fn, function(_, ...)
            local c = { fn = fn }
            for i, name in ipairs(names) do
                c[name] = select(i, ...)
                if name ~= "kind" and type(c[name]) ~= "number" then error(fn .. ": no number " .. name, 2) end
            end
            rec.calls[#rec.calls + 1] = c
        end)
    end
    add("screen_line", { "kind", "x0", "x1", "y", "alpha" })
    add("upright", { "x", "y0", "y1", "alpha" })
    add("glow", { "x0", "y0", "x1", "y1", "alpha" })
end

-- One frame of some of the three. what: { "list", "summary", "fight" }; o: display, light, slide, friezes (false: the
-- strips behind the headings are not to be had).
-- -> { calls (their places in units, a text with its x1 and middle), hits (in units, all of them), u }
local function draw(what, m, at, o)
    o = o or {}
    local d = o.display or { 2560, 1440 }
    local u = math.min(d[1] / 1920, d[2] / 1080)
    local x, y = (d[1] - 1920 * u) / 2, (d[2] - 1080 * u) / 2
    local rec = Native.install()
    rec.width, rec.friezes = Bounds.width, o.friezes
    add_screen_calls(rec)
    local kit = Kit.new({ dl = rec.window, x = x, y = y, w = 1920 * u, h = 1080 * u })
    local pen = Pen.new(kit, u, sign_of)
    local shot = { calls = {}, hits = {}, u = u }
    local ok, err = pcall(function()
        for _, fn in ipairs(what) do
            for _, h in ipairs(ScreenJournal[fn](pen, m, at, o) or {}) do
                shot.hits[#shot.hits + 1] = { h[1], (h[2] - x) / u, (h[3] - y) / u, (h[4] - x) / u, (h[5] - y) / u }
            end
        end
    end)
    rec.remove()
    if not ok then error("draw raised: " .. tostring(err), 2) end
    for _, c in ipairs(rec.calls) do
        local r = setmetatable({}, { __index = c })
        for _, f in ipairs({ "x", "x0", "x1", "cx" }) do r[f] = c[f] and (c[f] - x) / u end
        for _, f in ipairs({ "y", "y0", "y1", "cy" }) do r[f] = c[f] and (c[f] - y) / u end
        for _, f in ipairs({ "w", "h", "size", "px" }) do r[f] = c[f] and c[f] / u end
        if c.points then
            r.points = {}
            for i, q in ipairs(c.points) do r.points[i] = { x = (q.x - x) / u, y = (q.y - y) / u } end
        end
        if c.text then
            r.x1 = r.x + Bounds.width(c.text, c.px) * c.narrow / u
            r.middle = r.y + Pen.TEXT_MIDDLE * r.px
        end
        shot.calls[#shot.calls + 1] = r
    end
    return shot
end

local function of(shot, fn)
    local out = {}
    for _, c in ipairs(shot.calls) do
        if c.fn == fn then out[#out + 1] = c end
    end
    return out
end

local function texts(shot)
    local out = {}
    for _, c in ipairs(shot.calls) do
        if c.text then out[#out + 1] = c end
    end
    return out
end

local function find(shot, s)
    for _, c in ipairs(texts(shot)) do
        if c.text == s then return c end
    end
end

-- Whether that name, which may be cut, has its middle at this height.
local function beside(shot, name, middle)
    for _, c in ipairs(texts(shot)) do
        if c.text:sub(1, 10) == name:sub(1, 10) and math.abs(c.middle - middle) < 1.5 then return true end
    end
    return false
end

local function hit(shot, id)
    for _, h in ipairs(shot.hits) do
        if h[1] == id then return h end
    end
end

-- A list of n fights, with the session's line unless it is told not to have one.
local function lines(n, without_session)
    local list = {}
    for i = 1, n do list[i] = { name = "Огр " .. i, outcome = "Победа", time = i .. ":00" } end
    if not without_session then list[0] = { name = "Вся сессия", outcome = n .. " боёв", time = "52:29" } end
    return list
end

local LONG, LONG_TOO = "Высший скелет-военачальник", "Dread Behemoth of the Unmoored World"

local function at(depth, fight, tab, sel)
    return { root = "journal", depth = depth, fight = fight, tab = tab or "summary", sel = sel or 1 }
end

local BUILD = { summary = JournalTabs.summary, enemies = Journal.enemies, skills = JournalTabs.skills,
    defense = JournalTabs.defense }

local function model(o)
    local ctx = (o.ctx or F.ctx)(o.lang or "ru")
    local m = { list = o.list or lines(3) }
    if o.session then
        m.header = JournalTabs.session_header(o.session, ctx)
        m.summary = JournalTabs.session(o.session, ctx)
        m.body = (o.tab or "summary") == "summary" and m.summary or BUILD[o.tab](o.session, ctx, o.sel or 1)
    else
        local snap = o.snap or F.snap
        m.header, m.summary = Journal.header(snap, ctx, 1, 3), JournalTabs.summary(snap, ctx)
        m.body = BUILD[o.tab or "summary"](snap, ctx, o.sel or 1)
    end
    return m
end

-- The list --------------------------------------------------------------------------------------------

test("list: the whole session first, a fight under it: who, how it ended, how long, in rows of 64", function()
    local list = { [0] = { name = "Вся сессия", outcome = "2 боя", time = "5:55" },
        { name = "Ящер", times = "×2", outcome = "Победа", time = "0:48" }, { name = "Бой окончен", time = "3:51" } }
    local shot = draw({ "list" }, { list = list }, at(2, 1))
    eq(#texts(shot), 7, "two lines a row, and how many of it")
    for i, s in ipairs({ "Вся сессия", "Ящер", "Бой окончен" }) do
        near(find(shot, s).x, 510, 0.01, s .. ": at the column's left")
        near(find(shot, s).middle, 166 + 64 * (i - 1) + 23.5, 0.01, s .. ": in its row")
        near(find(shot, s).px, 25 / 1.2, 0.01, s .. ": the size of the game's")
    end
    for i, s in ipairs({ "2 боя, 5:55", "Победа, 0:48", "3:51" }) do
        near(find(shot, s).middle, 166 + 64 * (i - 1) + 48, 0.01, s .. ": under the name")
    end
    near(find(shot, "×2").middle, find(shot, "Ящер").middle, 0.01, "how many beside the name")
end)

test("list: the game's lines, 13 of them, and one down the left side", function()
    local shot = draw({ "list" }, { list = lines(3) }, at(2, 1))
    local rules = of(shot, "screen_line")
    eq(#rules, 13, "over the twelve rows and under them, empty ones too")
    local starts = { 498, 496, 497, 498, 496, 494, 498, 496, 500, 496, 496, 496, 496 }
    for i, c in ipairs(rules) do
        eq(c.kind, "row")
        near(c.y, 166 + 64 * (i - 1), 0.01, "line " .. i)
        near(c.x0, starts[i], 0.01, "line " .. i .. " starts")
        near(c.x1 - c.x0, 364, 0.01, "line " .. i .. " is as long as the game's")
    end
    local side = of(shot, "upright")
    eq(#side, 1)
    near(side[1].x, 504, 0.01)
    near(side[1].y1 - side[1].y0, 832, 0.01)
end)

-- The medallions that are drawn: a number without a picture is none.
local function medallions(shot)
    local out = {}
    for _, c in ipairs(of(shot, "badge")) do
        if c.drawn then out[#out + 1] = c end
    end
    return out
end

test("list: a big enemy's medallion at the right end of its row, as bright as the row; a name ends before it", function()
    local list = lines(4)
    list[1].name, list[1].badge = LONG .. " " .. LONG, 21
    list[2].name, list[2].badge = LONG .. " " .. LONG, 28
    list[3].name = LONG .. " " .. LONG
    list[4].badge = 0                             -- one the sheet has no picture of
    for _, depth in ipairs({ 1, 2 }) do
        local shot = draw({ "list" }, { list = list }, at(depth, 2))
        local m = medallions(shot)
        eq(#m, 2, "of the two that have one")
        for i, c in ipairs(m) do
            eq(c.number, ({ 21, 28 })[i])
            near(c.y + c.size / 2, 166 + 64 * i + 32, 0.01, "in the middle of its row's height")
            near(c.x + c.size / 2, 504 + 315, 0.01, "at its right end")
            eq(c.x + c.size < 504 + 346, true, "inside the row")
        end
        near(m[1].alpha, 0.82, 0.001, "a little dimmer in a row not chosen"); eq(m[2].alpha or 1, 1, "the chosen one's")
        local names = {}
        for _, c in ipairs(texts(shot)) do
            if c.text:sub(1, 20) == LONG:sub(1, 20) then names[#names + 1] = c end
        end
        eq(#names, 3)
        for i, c in ipairs(names) do
            eq(c.x1 <= (i < 3 and m[i].x or 504 + 338) + 0.01, true, "ends before it: " .. i)
        end
        eq(names[3].x1 > m[1].x, true, "a name without one has the whole row")
        eq(#hit(shot, "fight:1"), 5, "the row is one for the mouse all the same")
    end
end)

test("list: a medallion goes left with its row and is gone before the sheet's edge gets to it", function()
    local list = lines(2)
    list[1].name, list[1].badge = LONG .. " " .. LONG, 21
    local was, first
    for i = 0, 100 do
        local k = i / 100
        local shot = draw({ "list" }, { list = list }, at(3, 2), { slide = k })
        local x, edge = 504 - 392 * k, 864 - 680 * k
        local c = medallions(shot)[1]
        if i == 0 then first = c.alpha or 1 end
        if c then
            near(c.x + c.size / 2, x + 315, 0.01, "with its row")
            eq(c.x + c.size <= edge, true, "not over the edge at " .. k)
            local alpha = c.alpha or 1
            eq(was == nil or alpha < was, true, "fainter and fainter")
            if was then eq(was - alpha < 0.2, true, "not at once") end
            was = alpha
            for _, t in ipairs(texts(shot)) do
                if t.middle < 166 + 128 and t.middle > 166 + 64 then eq(t.x1 <= c.x + 0.01, true, "no letter on it") end
            end
        end
        if i == 100 then eq(c, nil, "none in the strip") end
    end
    eq(first, 0.82, "from as bright as it was"); eq(was < 0.2, true, "to nearly nothing")
end)

test("list: a name beside a medallion gets no longer as the medallion goes, there and back", function()
    local list = lines(2)
    list[1].name, list[1].badge = LONG .. " " .. LONG, 21
    list[2].name = LONG .. " " .. LONG
    -- how far the texts of a row reach, from where the row is
    local function reach(shot, row, x)
        local right = 0
        for _, t in ipairs(texts(shot)) do
            if t.middle > 166 + 64 * row and t.middle < 166 + 64 * (row + 1) then right = math.max(right, t.x1 - x) end
        end
        return right
    end
    local last
    for i = 0, 100 do
        local k = i / 100
        local shot = draw({ "list" }, { list = list }, at(3, 2), { slide = k })
        local x = 504 - 392 * k
        local with, without = reach(shot, 1, x), reach(shot, 2, x)
        eq(with <= 293.01, true, "up to where the medallion was, at " .. k .. ": " .. with)
        eq(i < 2 or with <= last + 0.01, true, "never longer, at " .. k)
        if k == 0.1 then eq(without > 310, true, "one without a medallion has the whole row") end
        if i == 100 then near(with, without, 0.01, "the strip is the same for both") end
        last = with
    end
end)

test("list: the light is around the chosen row, its texts are brighter; only these with the choice left", function()
    local shot = draw({ "list" }, { list = lines(3) }, at(2, 2))
    local glow = of(shot, "glow")
    eq(#glow, 1)
    near(glow[1].x0, 500, 0.01)
    near(glow[1].y0, 166 + 128 - 4, 0.01)
    near(glow[1].x1, 872, 0.01)
    near(glow[1].y1, 166 + 192 + 4, 0.01)
    eq(find(shot, "Огр 2").color, 0x99F3FBFF, "chosen")
    eq(find(shot, "Огр 1").color, 0x59F3FBFF, "not chosen")
    eq(find(shot, "Победа, 2:00").color >> 24 > find(shot, "Победа, 1:00").color >> 24, true, "its second line too")
    shot = draw({ "list" }, { list = lines(3) }, at(1, 2))
    eq(#of(shot, "glow"), 0, "the choice is in the first column")
    eq(find(shot, "Огр 2").color, 0x99F3FBFF, "whose summary is beside the list")
    eq(find(shot, "Огр 1").color, 0x59F3FBFF, "the others")
    eq(find(shot, "Победа, 2:00").color >> 24 > find(shot, "Победа, 1:00").color >> 24, true, "the second line too")
end)

test("list: the light is the caller's when he gives one: asked in pixels, nothing drawn here", function()
    local asked = {}
    local shot = draw({ "list" }, { list = lines(3) }, at(2, 0),
        { light = function(...) asked[#asked + 1] = { ... } end, display = { 3440, 1440 } })
    eq(#of(shot, "glow"), 0)
    eq(#asked, 1)
    near(asked[1][1], 440 + 500 * 4 / 3, 0.01)
    near(asked[1][2], 162 * 4 / 3, 0.01)
    near(asked[1][3], 440 + 872 * 4 / 3, 0.01)
    near(asked[1][4], 234 * 4 / 3, 0.01)
end)

test("list: a row is one for the mouse, in the first column's time too", function()
    for _, depth in ipairs({ 1, 2 }) do
        local shot = draw({ "list" }, { list = lines(3) }, at(depth, 1))
        eq(#shot.hits, 4)
        for i = 0, 3 do
            local h = hit(shot, "fight:" .. i)
            near(h[2], 504, 0.01)
            near(h[3], 166 + 64 * i, 0.01)
            near(h[4], 850, 0.01)
            near(h[5], 166 + 64 * (i + 1), 0.01)
        end
    end
end)

test("list: one fight, no session: a row; as many as have room: no scroll bar", function()
    local shot = draw({ "list" }, { list = lines(1, true) }, at(2, 1))
    eq(#texts(shot), 2)
    near(find(shot, "Огр 1").middle, 189.5, 0.01, "in the first row")
    eq(#shot.hits, 1)
    eq(#of(draw({ "list" }, { list = lines(11) }, at(2, 11)), "add_rect_filled"), 0, "twelve with the session")
    eq(#of(draw({ "list" }, { list = lines(12) }, at(2, 11)), "add_rect_filled") > 0, true, "thirteen")
end)

test("list: a hundred fights go along with the choice, which is in the middle but at the ends", function()
    local list, last = lines(100), nil
    for fight = 0, 100 do
        local shot = draw({ "list" }, { list = list }, at(2, fight))
        eq(#shot.hits, 12, "twelve rows")
        local first = math.max(0, math.min(fight - 6, 89))
        eq(shot.hits[1][1], "fight:" .. first, "from")
        eq(shot.hits[12][1], "fight:" .. first + 11, "to")
        near(of(shot, "glow")[1].y0, 166 + 64 * (fight - first) - 4, 0.01, "the light is on it")
        local top, bottom = math.huge, 0
        for _, c in ipairs(of(shot, "add_rect_filled")) do
            eq(c.x0 >= 846 and c.x1 <= 864, true, "the scroll bar is left of the sheet's edge")
            if c.x1 - c.x0 > 6 then top, bottom = math.min(top, c.y0), math.max(bottom, c.y1) end
        end
        near((bottom - top) / 768, 12 / 101, 0.004, "as much of it as is seen")
        near((top - 166) / 768, first / 101, 0.004, "where that is")
        eq(last == nil or top >= last, true, "it goes down")
        last = top
    end
end)

test("list: with a place kept it goes along only as far as the choice would leave it", function()
    local list, kept = lines(100), {}
    local function first_at(fight, m)
        local shot = draw({ "list" }, { list = m or list }, at(2, fight), { kept = kept })
        near(of(shot, "glow")[1].y0, hit(shot, "fight:" .. fight)[3] - 4, 0.01, "the light is on it")
        return tonumber(shot.hits[1][1]:match("%d+"))
    end
    for fight = 1, 100 do eq(first_at(fight), math.max(0, fight - 11), "down to " .. fight) end
    for fight = 100, 0, -1 do eq(first_at(fight), math.min(89, fight), "up to " .. fight) end
    eq(first_at(50), 39, "from elsewhere: at the nearer end")
    eq(first_at(45), 39, "it stands")
    eq(first_at(3), 3)
    -- a new fight at the top: every one is a row further down
    first_at(14)
    table.insert(list, 1, { name = "Гуль", outcome = "Победа", time = "0:39" })
    eq(first_at(15), 4, "the choice was in the last row")
    eq(first_at(3, lines(5)), 0, "a list that is short now")
    eq(first_at(5, lines(5)), 0)
end)

test("list: a fight that is no longer there is not chosen, and nothing breaks", function()
    for _, n in ipairs({ 1, 5, 100 }) do
        local shot = draw({ "list", "summary" }, { list = lines(n) }, at(2, n + 1))
        eq(#of(shot, "glow"), 0)
        eq(#shot.hits, math.min(12, n + 1))
    end
    for _, tab in ipairs(Journal.TABS) do
        local shot = draw({ "list", "fight" }, { list = lines(2) }, at(3, 7, tab))
        eq(hit(shot, "tab:skills") ~= nil, true, "the tabs stay")
    end
    draw({ "list" }, { list = lines(3) }, { root = "journal", depth = 1 })
end)

test("list: a fight that came while one is open moves the strip, the open one keeps its place in it", function()
    local list = lines(3)
    local before = draw({ "list" }, { list = list }, at(3, 2))
    table.insert(list, 1, { name = "Гуль", outcome = "Победа", time = "0:39" })
    local after = draw({ "list" }, { list = list }, at(3, 3))
    local function bright(shot)
        local out = {}
        for _, c in ipairs(texts(shot)) do
            if c.x < 119 and c.color >> 24 == 0x50 then out[#out + 1] = c end
        end
        return out
    end
    eq(#bright(before), 1)
    eq(#bright(after), 1)
    near(bright(after)[1].y - bright(before)[1].y, 64, 0.01)
end)

test("list: on its way to the strip it goes left and gets dim, and no letter reaches over the sheet's edge", function()
    local list = lines(3)
    list[1].name, list[1].times = "Высший скелет-военачальник", "×3"
    local was
    for i = 0, 10 do
        local k = i / 10
        local shot = draw({ "list" }, { list = list }, at(3, 2), { slide = k })
        local x, edge = 504 - 392 * k, 864 - 680 * k
        near(of(shot, "upright")[1].x, x, 0.01)
        for _, c in ipairs(of(shot, "screen_line")) do eq(c.x1 <= edge + 0.01, true, "a line ends at the edge") end
        for _, c in ipairs(texts(shot)) do
            eq(c.x >= x + 5.99 and c.x1 <= edge + 0.01, true, "«" .. c.text .. "» at " .. k)
        end
        local alpha = texts(shot)[1].color >> 24
        eq(was == nil or alpha < was, true, "dimmer")
        was = alpha
        eq(#shot.hits > 0, k == 0, "for the mouse only where it stands in the column")
        eq(#of(shot, "glow") > 0, k == 0, "the light too")
    end
    local shot = draw({ "list" }, { list = list }, at(3, 2))
    near(of(shot, "upright")[1].x, 112, 0.01, "the strip, without being told")
    eq(#shot.hits, 0)
end)

test("list: the letters of the strip get fainter towards the edge", function()
    local shot = draw({ "list" }, { list = { { name = "Мммммммммм", outcome = "Победа", time = "1:00" } } }, at(3, 1))
    local row = {}
    for _, c in ipairs(texts(shot)) do
        if c.text:find("м", 1, true) or c.text:find("М", 1, true) then row[#row + 1] = c end
    end
    table.sort(row, function(a, b) return a.x < b.x end)
    eq(#row >= 2, true, "letters by themselves")
    for i = 2, #row do eq(row[i].color >> 24 < row[i - 1].color >> 24, true, "letter " .. i) end
end)

test("switched off: where to switch it on in place of the list, nothing else, at every display and language", function()
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        for _, d in ipairs(DISPLAYS) do
            local shot = draw({ "list", "summary" }, { off = true, list = lines(3) }, at(2, 0), { display = d })
            local all = {}
            for _, c in ipairs(shot.calls) do
                eq(c.text ~= nil, true, "words alone")
                eq(c.x >= 509.9 and c.x1 <= 850, true, "in the column: " .. c.text)
                eq(c.color, 0x66B6D6EC, "as dim as the game's help")
                all[#all + 1] = c.text
            end
            eq(table.concat(all, " "), i18n.t("journal_off_where"))
            eq(#all > 1, true, "in lines")
            eq(#shot.hits, 0)
        end
    end
end)

-- The summary -----------------------------------------------------------------------------------------

test("summary: without a fight it says so in its place, and the list has lines without rows", function()
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        local shot = draw({ "list", "summary" }, { list = {} }, at(2, 1))
        eq(#texts(shot), 1)
        eq(texts(shot)[1].text, i18n.t("journal_empty")); eq(texts(shot)[1].color, 0x66B6D6EC)
        near(texts(shot)[1].x, 911, 0.01)
        eq(#of(shot, "screen_line"), 13)
        eq(#shot.hits, 0)
    end
end)

test("summary: a list that is not there is not one without a fight: nothing is said, the summary stays", function()
    eq(#texts(draw({ "list", "summary" }, {}, at(2, 1))), 0)
    local m = model({})
    m.list = nil
    local shot = draw({ "list", "summary" }, m, at(2, 1))
    eq(find(shot, i18n.t("journal_empty")), nil)
    eq(find(shot, m.header.outcome) ~= nil and find(shot, m.summary.dealt) ~= nil, true, "of the fight chosen")
end)

test("summary: how the fight ended, the sums, the members with crests and bars, the bosses' medallions", function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local shot = draw({ "summary" }, m, at(2, 1))
    eq(find(shot, m.header.outcome).color, 0x99F3FBFF, "white")
    eq(find(shot, m.header.time) ~= nil, true, "how long")
    for _, s in ipairs({ m.summary.dealt, m.summary.per_sec, m.summary.taken, m.summary.healed }) do
        eq(find(shot, s) ~= nil, true, "the party's " .. s)
    end
    for _, one in ipairs(m.summary.people) do
        eq(beside(shot, one.name, find(shot, one.dealt).middle), true, one.name .. ": his number in his line")
    end
    local bars = of(shot, "gauge")
    eq(#bars, #m.summary.people, "a bar each")
    for i, c in ipairs(bars) do
        near(c.x, 960.5, 0.01)
        near(c.x + c.w, 1822.5, 0.01)
        near(c.share, m.summary.people[i].fill, 0.001)
    end
    eq(#of(shot, "crest"), 4, "a crest each")
    local drawn = medallions(shot)
    eq(#drawn, 2, "the bosses among the rows shown")
    for i, c in ipairs(drawn) do
        eq(c.number, ({ 33, 31 })[i])
        eq(beside(shot, m.summary.rows[({ 1, 5 })[i]].name, c.y + c.size / 2), true, "beside its name")
    end
end)

test("summary: a highlight says what and whose under it; the armour's lines have nothing there", function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local shot = draw({ "summary" }, m, at(2, 1))
    local under, without = 0, 0
    for _, t in ipairs(m.summary.top) do
        local label = find(shot, t.label)
        eq(label ~= nil, true, t.label)
        if t.who then
            local line = find(shot, t.name .. ", " .. t.who)
            eq(line ~= nil and line.y > label.y, true, "under " .. t.label)
            under = under + 1
        else
            eq(find(shot, t.name), nil, "nothing under " .. t.label)
            without = without + 1
        end
    end
    eq(under > 0 and without > 0, true, "both kinds are there")
end)

test("summary: what a highlight was with, and whose, is a little smaller than its label, narrower before it is cut",
    function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local top = m.summary.top
    top[1].name, top[1].who = "Огонь", "Guts"
    top[2].name, top[2].who = "Великое землетрясение", "Alexandrina-Marie"
    top[3].name, top[3].who = LONG .. " " .. LONG, "Alexandrina-Marie"
    local shot = draw({ "summary" }, m, at(2, 1))
    local function line(t)
        for _, c in ipairs(texts(shot)) do
            if c.text:sub(1, 10) == t.name:sub(1, 10) and c.x > 1380 then return c end
        end
    end
    local label, value = find(shot, top[1].label), find(shot, top[1].value)
    local short, long, cut = line(top[1]), line(top[2]), line(top[3])
    near(short.px, 18 / 1.2, 0.01, "18 of the game's units"); eq(short.color, 0x66B6D6EC, "in the help texts' colour")
    eq(short.px < label.px, true, "still under its label")
    eq(long.text, top[2].name .. ", " .. top[2].who, "whole")
    eq(short.narrow, 1, "wide"); eq(long.narrow < 1 and long.narrow > 0.8, true, "narrower: " .. long.narrow)
    eq(cut.narrow, 0.8, "no narrower than that"); eq(cut.text:sub(-3), "…", "it is cut")
    for i, c in ipairs({ short, long, cut }) do
        near(c.px, short.px, 0.01, "as high: " .. i)
        eq(c.x1 < find(shot, top[i].value).x, true, "clear of the number: " .. i)
    end
    -- the rows are where they are, whatever stands in them
    near(value.middle - label.middle, 7.5, 0.01, "a label with something under it")
    near(find(shot, top[2].value).middle - value.middle, 59, 0.01, "a row")
end)

test("summary: the highlights stand apart, all of them above the bottom; with more members closer, none left out",
    function()
    -- the heights of the rows of `people` members: of those with a second line and of the others; the lowest text
    local function rows(people, lang)
        local m = model({ snap = F.crowd(people), ctx = F.crowd_ctx, lang = lang })
        local shot, high, low = draw({ "summary" }, m, at(2, 1)), {}, 0
        eq(#m.summary.top, 5, "the most there can be")
        for i, t in ipairs(m.summary.top) do
            local label, value, under = find(shot, t.label), find(shot, t.value), nil
            eq(label ~= nil and value ~= nil, true, people .. " people: " .. t.label)
            for _, c in ipairs(texts(shot)) do
                if t.who and c.x == label.x and math.abs(c.middle - label.middle - 22) < 2 then under = c end
            end
            eq(under ~= nil, t.who ~= nil, people .. " people: under " .. t.label)
            low = math.max(low, (under or label).middle)
            high[i] = value.middle
        end
        for i = 1, 4 do high[i] = high[i + 1] - high[i] end
        eq(m.summary.top[3].who ~= nil and m.summary.top[4].who == nil, true, "those with a second line come first")
        near(high[2], high[1], 0.01, "alike"); near(high[3], high[1], 0.01, "alike")
        return high[1], high[4], low
    end
    for _, lang in ipairs({ "ru", "en" }) do
        for people = 1, 4 do
            local two, one, low = rows(people, lang)
            near(two, 59, 0.01, people .. " people: a row of two lines"); near(one, 46.5, 0.01, "one of one line")
            eq(low <= 940, true, people .. " people: above the bottom: " .. low)
        end
        local was = 59
        for people = 5, 8 do
            local two, one = rows(people, lang)
            eq(two <= was + 0.01 and two >= 46.5 - 0.01, true, people .. " people: closer: " .. two)
            near(one, 46.5, 0.01, "one of one line")
            was = two
        end
        near(was, 46.5, 0.01, "as close as they get")
    end
end)

-- Where the lowest bar ends and where the title of the block under them is; h: a row's height.
local function under_people(shot, title, h)
    local bars, y = of(shot, "gauge"), nil
    for _, c in ipairs(texts(shot)) do
        if c.text == title and c.middle > 300 then y = c.middle end
    end
    return y - bars[#bars].y, #bars, bars[#bars].y - bars[1].y - h * (#bars - 1)
end

test("the blocks under the members come up to the last one, on every page of a summary", function()
    for _, page in ipairs({ { "summary", 2, 66 }, { "fight", 3, 72 * 0.902 } }) do
        local after = {}
        for _, people in ipairs({ 1, 2, 3, 4 }) do
            for i, m in ipairs({ model({ snap = F.crowd(people), ctx = F.crowd_ctx }),
                model({ session = F.crowd_session(people, 3), ctx = F.crowd_ctx }) }) do
                local shot = draw({ page[1] }, m, at(page[2], i == 1 and 1 or 0))
                local far, bars, off = under_people(shot, i18n.t("jtop"), page[3])
                eq(bars, people)
                near(off, 0, 0.1, "the rows as high as ever")
                near(far, after[i] or far, 0.1, table.concat({ page[1], i, people }, " "))
                after[i] = far
            end
        end
    end
end)

-- The strips behind the titles of the blocks under the members, the left one first; the second: those above them.
local function strips_of(shot)
    local blocks, above = {}, {}
    for _, c in ipairs(of(shot, "frieze")) do
        local list = c.y0 > 300 and blocks or above
        list[#list + 1] = c
    end
    table.sort(blocks, function(a, b) return a.x0 < b.x0 end)
    return blocks, above
end

-- The titles of the blocks under the members: { the left one's, the right one's }.
local function block_titles(shot, session)
    local out = {}
    for i, key in ipairs({ session and "jbosses" or "jtab_enemies", "jtop" }) do
        for _, c in ipairs(texts(shot)) do
            if c.text == i18n.t(key) and c.middle > 300 then out[i] = c end
        end
    end
    return out
end

test("the title of a block lies on the game's patterned strip, on every page of a summary and at every display",
    function()
    for _, d in ipairs(DISPLAYS) do
        for _, page in ipairs({ { "summary", 2 }, { "fight", 3 } }) do
            for i, m in ipairs({ model({ snap = F.crowd(4), ctx = F.crowd_ctx }),
                model({ session = F.crowd_session(4, 3), ctx = F.crowd_ctx }) }) do
                local where = table.concat({ page[1], i, d[1], d[2] }, " ")
                local shot = draw({ page[1] }, m, at(page[2], i == 1 and 1 or 0), { display = d })
                local strips, titles = strips_of(shot), block_titles(shot, i == 2)
                eq(#strips, 2, where .. ": one a block")
                eq(#of(shot, "screen_line"), 0, where .. ": and no plain line")
                for n, strip in ipairs(strips) do
                    local title, what = titles[n], where .. ": block " .. n
                    near((strip.y0 + strip.y1) / 2, title.middle, 0.6, what .. ": the title is in its middle")
                    near(strip.y1 - strip.y0, 2 * 1.2 * title.px, 0.1, what .. ": as high as the game's to its words")
                    near(title.x - strip.x0, 6, 1, what .. ": it begins a little before them")
                    for _, c in ipairs(texts(shot)) do
                        if c.middle > strip.y1 and c.x1 > strip.x0 and c.x < strip.x1 then
                            eq(c.y > strip.y1 and c.x1 < strip.x1, true, what .. ": «" .. c.text .. "» is under it")
                        end
                    end
                end
                eq(strips[1].x1 < strips[2].x0 - 10, true, where .. ": the two are apart")
            end
        end
    end
end)

test("the strip is drawn before the words on it; without it a thin line is under the title, as wide as the block",
    function()
    for _, page in ipairs({ { "summary", 2 }, { "fight", 3 } }) do
        local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
        local shot, strips = draw({ page[1] }, m, at(page[2], 1)), 0
        local title = block_titles(shot)[1]
        for _, c in ipairs(shot.calls) do
            if c.fn == "frieze" and c.y0 > 300 then strips = strips + 1 end
            if c == title then eq(strips, 1, page[1] .. ": the strip first") end
            if c.text == m.summary.killed then eq(strips, 1, page[1] .. ": before how many were killed too") end
        end
        local strip = strips_of(shot)[1]
        shot = draw({ page[1] }, m, at(page[2], 1), { friezes = false })
        local under = {}
        for _, c in ipairs(of(shot, "screen_line")) do
            if c.y > 300 then under[#under + 1] = c end
        end
        eq(#under, 2, page[1] .. ": a line a block")
        for i, plain in ipairs(block_titles(shot)) do
            eq(under[i].kind, "row"); near(under[i].x0, plain.x, 0.01, "from the title's first letter")
            near(under[i].y - plain.middle, 21, 0.6, "under it")
        end
        near(block_titles(shot)[1].middle, title.middle, 0.01, page[1] .. ": the title is where it was")
        eq(under[1].x1 < strip.x1, true, "no wider than the block")
    end
end)

test("summary: how the fight ended lies on a strip as high as a title's and as wide as both blocks; so does a session's",
    function()
    for _, d in ipairs(DISPLAYS) do
        for i, m in ipairs({ model({ snap = F.crowd(4), ctx = F.crowd_ctx }),
            model({ session = F.crowd_session(4, 3), ctx = F.crowd_ctx }) }) do
            local where = table.concat({ i, d[1], d[2] }, " ")
            local shot = draw({ "summary" }, m, at(2, i == 1 and 1 or 0), { display = d })
            local blocks, above = strips_of(shot)
            eq(#above, 1, where .. ": one")
            local strip, outcome = above[1], find(shot, m.header.outcome)
            near((strip.y0 + strip.y1) / 2, outcome.middle, 0.6, where .. ": the words are in its middle")
            near(strip.y1 - strip.y0, blocks[1].y1 - blocks[1].y0, 0.6, where .. ": as high as a title's")
            near(strip.x0, blocks[1].x0, 0.6, where .. ": from where the left block's begins")
            near(strip.x1, blocks[2].x1, 0.6, where .. ": to where the right one's ends")
            for _, c in ipairs(texts(shot)) do
                eq(c.middle < strip.y1 or c.y > strip.y1, true, where .. ": «" .. c.text .. "» is under it")
            end
            for _, c in ipairs(shot.calls) do
                if c.fn == "frieze" then break end
                eq(c.text, nil, where .. ": no word is under it")
            end
        end
    end
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local shot, plain = draw({ "summary" }, m, at(2, 1), { friezes = false }), {}
    for _, c in ipairs(of(shot, "screen_line")) do
        if c.y < 300 then plain[#plain + 1] = c end
    end
    eq(#plain, 1, "without the strip a line"); near(plain[1].x0, 911, 0.01); near(plain[1].x1, 1822.5, 0.01)
    near(plain[1].y - find(shot, m.header.outcome).middle, 21, 0.01, "under the words")
end)

test("summary: a long name of an enemy has narrower letters before it is cut", function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local rows = m.summary.rows
    local function names(...)
        for i, one in ipairs({ ... }) do
            rows[i].name, rows[i].times, rows[i].hp, rows[i].status = one[1], one[2], "9 000", "0:48"
        end
        return draw({ "summary" }, m, at(2, 1))
    end
    local shot = names({ "Огр" }, { "Норганский великан" }, { "Блуждающий воин", "×2" }, { LONG })
    near(find(shot, "Огр").px, 21.5 / 1.2, 0.3, "one that fits")
    local alone, counted = find(shot, "Норганский великан"), find(shot, "Блуждающий воин")
    eq(alone ~= nil and counted ~= nil, true, "whole")
    eq(alone.narrow < 1 and alone.narrow > 0.8, true, "narrower: " .. alone.narrow)
    local times = find(shot, "×2")
    eq(counted.narrow < 1, true, "narrower"); eq(times.narrow, counted.narrow, "how many of them as the name")
    near(times.middle, counted.middle, 0.01); eq(times.x > counted.x1, true, "after it")
    local cut
    for _, c in ipairs(texts(shot)) do
        if c.text:sub(1, 12) == LONG:sub(1, 12) and math.abs(c.x - alone.x) < 0.01 then cut = c end
    end
    eq(cut.narrow, 0.8, "one that is too long for that too"); eq(cut.text ~= LONG, true, "is cut")
    for _, c in ipairs({ alone, counted, times, cut }) do
        near(c.px, find(shot, "Огр").px, 0.01, "as high: " .. c.text)
    end
end)

test("summary: more than eight members: the last row says how many more", function()
    local m = model({ session = F.crowd_session(16, 5), ctx = F.crowd_ctx })
    local shot = draw({ "summary" }, m, at(2, 0))
    eq(#of(shot, "gauge"), 7)
    local rest = find(shot, m.summary.people_rest[8].name)
    near(rest.x, 960.5, 0.01, "in the names' column")
end)

test("summary: the whole session has its own columns and its bosses", function()
    local m = model({ session = F.crowd_session(4, 5), ctx = F.crowd_ctx })
    local shot = draw({ "summary" }, m, at(2, 0))
    for _, key in ipairs({ "jcol_fought", "jcol_per_sec", "jcol_share", "jcol_boss", "jcol_rest", "jcol_total",
        "jbosses", "jtop" }) do
        eq(find(shot, i18n.t(key)) ~= nil, true, key)
    end
    for _, b in ipairs(m.summary.bosses) do eq(find(shot, b.per_sec) ~= nil, true, b.name) end
    m = model({ session = F.crowd_session(4, 0), ctx = F.crowd_ctx })
    eq(find(draw({ "summary" }, m, at(2, 0)), i18n.t("jbosses")), nil, "none: no title")
end)

-- An opened fight -------------------------------------------------------------------------------------

test("fight: four tabs over the whole width, the current one white, a key's sign at each end", function()
    for _, tab in ipairs(Journal.TABS) do
        local shot = draw({ "fight" }, model({ tab = tab }), at(3, 1, tab))
        local last = 240 + 52.5
        for _, id in ipairs(Journal.TABS) do
            local word, h = find(shot, i18n.t("jtab_" .. id)), nil
            for _, one in ipairs(shot.hits) do
                if one[1] == "tab:" .. id and one[4] - one[2] > 60 then h = one end
            end
            near(h[2], last, 0.01, id .. ": beside the one before")
            near(h[4] - h[2], (1582.5 - 105) / 4, 0.01, id .. ": equal parts")
            near((word.x + word.x1) / 2, (h[2] + h[4]) / 2, 1, id .. ": in the middle")
            eq(word.color == 0x99F3FBFF, id == tab, id .. ": white")
            last = h[4]
        end
        local keys = of(shot, "key")
        eq(#keys, 2)
        eq(keys[1].tag .. " " .. keys[2].tag, "ARROW_L ARROW_R")
        near(keys[1].x, 266.25, 0.01)
        near(keys[2].x, 1796.25, 0.01)
    end
    local shot = draw({ "fight" }, model({ tab = "skills" }), at(3, 1, "skills"))
    local function alpha(id) return find(shot, i18n.t("jtab_" .. id)).color >> 24 end
    eq(alpha("skills") > alpha("summary"), true, "the current one stands out")
    eq(alpha("enemies"), alpha("summary"), "the others are alike")
end)

test("fight: the sign at an end of the tabs leads the mouse where the key does; nothing at the last one", function()
    local function ends(tab, session)
        local m = session and model({ tab = tab, session = F.crowd_session(4, 5), ctx = F.crowd_ctx })
            or model({ tab = tab })
        local shot = draw({ "fight" }, m, at(3, session and 0 or 1, tab))
        local left, right = "-", "-"
        for _, h in ipairs(shot.hits) do
            if h[1]:find("^tab:") and h[4] - h[2] < 60 then
                if h[2] < 300 then left = h[1] else right = h[1] end
            end
        end
        return left .. " " .. right
    end
    eq(ends("summary"), "- tab:enemies")
    eq(ends("enemies"), "tab:summary tab:skills")
    eq(ends("defense"), "tab:skills -")
    eq(ends("summary", true), "- tab:skills", "the session has no enemies: over them")
    eq(ends("skills", true), "tab:summary tab:defense")
end)

test("fight: a tab the whole session has not is dimmer and nothing for the mouse", function()
    local shot = draw({ "fight" }, model({ session = F.crowd_session(4, 5), ctx = F.crowd_ctx }), at(3, 0))
    eq(hit(shot, "tab:enemies"), nil)
    local word, other = find(shot, i18n.t("jtab_enemies")), find(shot, i18n.t("jtab_skills"))
    eq(word.color >> 24 < other.color >> 24, true)
    eq(find(shot, i18n.t("jcol_total")) ~= nil, true, "its summary is the session's")
end)

test("fight: its line under the tabs: how it ended, how long, whom", function()
    local m = model({ tab = "skills" })
    local shot = draw({ "fight" }, m, at(3, 1, "skills"))
    local outcome, time, names = find(shot, m.header.outcome), find(shot, m.header.time), find(shot, m.header.names[1])
    near(outcome.x, 240, 0.01)
    near(outcome.middle, 249, 0.01)
    eq(outcome.x1 < time.x and time.x1 < names.x, true, "one after another")
end)

test("fight: its line lies on a strip over the whole width, between the tabs and the page, in every tab", function()
    for _, d in ipairs(DISPLAYS) do
        for _, tab in ipairs(Journal.TABS) do
            local where = table.concat({ tab, d[1], d[2] }, " ")
            local m = model({ tab = tab, snap = F.crowd(4), ctx = F.crowd_ctx })
            local shot = draw({ "fight" }, m, at(3, 1, tab), { display = d })
            local _, above = strips_of(shot)
            eq(#above, 1, where .. ": one")
            local strip = above[1]
            near((strip.y0 + strip.y1) / 2, find(shot, m.header.outcome).middle, 0.6, where .. ": about the words")
            near(strip.x0, 234, 0.6, where); near(strip.x1, 1828.5, 0.6, where)
            for _, h in ipairs(shot.hits) do
                eq(h[5] < strip.y0 or h[3] > strip.y1, true, where .. ": clear of " .. h[1])
            end
            for _, c in ipairs(texts(shot)) do
                eq(c.middle < strip.y1 or c.y > strip.y1, true, where .. ": «" .. c.text .. "» is under it")
            end
        end
    end
end)

test("whom it was with: the fullest of the header's lines that fits, not cut, in the summary and the fight", function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    eq(#m.header.names > 1, true, "there are shorter ones")
    for _, fn in ipairs({ "summary", "fight" }) do
        local shot, shown = draw({ fn }, m, at(fn == "fight" and 3 or 2, 1)), nil
        for i, names in ipairs(m.header.names) do shown = shown or find(shot, names) and i end
        eq(shown ~= nil, true, fn .. ": one of them, not cut")
        local c = find(shot, m.header.names[shown])
        eq(c.x > find(shot, m.header.time).x1, true, fn .. ": right of the time")
        eq(c.x1 <= 1822.6, true, fn .. ": inside")
        if shown > 1 then
            local wider = Bounds.width(m.header.names[shown - 1], c.px)
            eq(wider > 1822.5 - find(shot, m.header.time).x1 - 34, true, fn .. ": the fuller one has no room")
        end
    end
    eq(find(draw({ "summary" }, m, at(2, 1)), m.header.names[1]), nil, "the fullest is too long beside the list")
end)

test("fight: the enemies: the chosen row is lit, each is one for the mouse, the medallion is the card's", function()
    local m = model({ tab = "enemies", sel = 1, snap = F.crowd(4), ctx = F.crowd_ctx })
    local shot = draw({ "fight" }, m, at(3, 1, "enemies", 1))
    eq(m.body.rows[1].badge ~= nil, true, "a boss")
    local badges = of(shot, "badge")
    eq(#badges, 1, "in the card alone")
    eq(badges[1].drawn and badges[1].x > 630, true, "beside the list")
    eq(#of(shot, "glow"), 1)
    for i = 1, Pen.LIST_ROWS do
        local h = hit(shot, "sel:" .. i)
        near(h[2], 240, 0.01)
        eq(h[4] < badges[1].x, true, "left of the card")
    end
    local asked = {}
    shot = draw({ "fight" }, m, at(3, 1, "enemies", 1), { light = function(...) asked[#asked + 1] = { ... } end })
    eq(#asked, 1, "the caller's light")
    eq(#of(shot, "glow"), 0)
end)

test("the enemies' health: a number alone in both summaries, with its unit under a name in the tab's list", function()
    for lang, unit in pairs({ en = " HP", ru = " здоровья" }) do
        for _, page in ipairs({ { "summary", at(2, 1) }, { "fight", at(3, 1, "summary") },
            { "fight", at(3, 1, "enemies", 1) } }) do
            local m = model({ lang = lang, tab = page[2].tab or "summary", snap = F.crowd(4), ctx = F.crowd_ctx })
            local shot = draw({ page[1] }, m, page[2])
            local what = lang .. " " .. page[1] .. " " .. tostring(page[2].tab)
            local first = m.summary.rows[1]
            eq(first.hp:find("^%d[%d ]*$") ~= nil, true, "a number: " .. first.hp)
            local in_list = page[2].tab == "enemies"
            eq(find(shot, first.hp) ~= nil, not in_list, what .. ": alone")
            eq(find(shot, first.hp .. unit) ~= nil, in_list, what .. ": with the unit")
        end
    end
end)

test("fight: a long list of enemies stands, with a place kept, until the choice would leave it", function()
    local kept = {}
    local function first_at(sel, with)
        local m = model({ tab = "enemies", sel = 1 })
        m.body.rows, m.body.sel = {}, sel
        for i = 1, 24 do m.body.rows[i] = { name = "Огр " .. i, under = "1", status = "1" } end
        local shot = draw({ "fight" }, m, at(3, 1, "enemies", sel), { kept = with })
        local first
        for _, h in ipairs(shot.hits) do first = first or h[1]:match("^sel:(%d+)$") end
        near(of(shot, "glow")[1].y0, hit(shot, "sel:" .. sel)[3] - 4, 3, "the light is on it")
        return tonumber(first)
    end
    for sel = 1, 24 do eq(first_at(sel, kept), math.max(1, sel - 9), "down to " .. sel) end
    for sel = 24, 1, -1 do eq(first_at(sel, kept), math.min(15, sel), "up to " .. sel) end
    eq(first_at(12), 7, "without one the choice is in the middle")
end)

test("fight: every line of the party's table is there while it has room, and higher than in a crowd", function()
    local function table_of(skills)
        local m = model({ tab = "enemies" })
        local people = {}
        for i = 1, 4 do
            people[i] = { name = "Guts", kind = "player", job = 2, value = "1", share = "1%", hits = "1", skills = {},
                rest = {} }
            for j = 1, skills do
                local line = { name = "s" .. i .. j, value = "1", share = "1%", hits = "1", avg = "1", max = "1" }
                people[i].skills[j], people[i].rest[j] = line, { name = "rest", value = "1", share = "1%" }
            end
        end
        m.body.card.people, m.body.card.others = people, {}
        local shot, lines_seen = draw({ "fight" }, m, at(3, 1, "enemies")), 0
        for _, c in ipairs(texts(shot)) do lines_seen = lines_seen + (c.text:find("^s%d%d$") and 1 or 0) end
        return lines_seen, find(shot, "s12").middle - find(shot, "s11").middle, find(shot, "rest")
    end
    local n, high, rest = table_of(2)
    eq(n, 8, "all of them")
    near(high, 31 * 0.902, 0.01, "as high as there is room for")
    eq(rest, nil)
    n, high, rest = table_of(3)
    eq(n < 12 and rest ~= nil, true, "not all of them: how many more is said")
    near(high, 28 * 0.902, 0.01, "closer in a crowd")
end)

test("fight: with nothing in the card's corner the name has the whole line, and nothing else moves", function()
    local LONG_NAME = LONG .. " " .. LONG .. " " .. LONG
    for _, lang in ipairs({ "ru", "en" }) do
        for _, d in ipairs(DISPLAYS) do
            for _, badge in ipairs({ 21, false }) do
                for _, times in ipairs({ "×23", false }) do
                    local where = string.format("%s, %dx%d, %s, %s: ", lang, d[1], d[2], badge, times)
                    local function card_with(status, name)
                        local m = model({ tab = "enemies", snap = F.chart, lang = lang })
                        local c = m.body.card
                        c.badge, c.name, c.times, c.status = badge or nil, name, times or nil, status
                        return draw({ "fight" }, m, at(3, 1, "enemies"), { display = d })
                    end
                    -- the texts of the name's line, by the left edge
                    local function line(shot)
                        local out, name = {}, nil
                        for _, c in ipairs(texts(shot)) do
                            if c.x > 640 and c.text:sub(1, 6) == LONG:sub(1, 6) then name = c end
                        end
                        for _, c in ipairs(texts(shot)) do
                            if c.x > 640 and math.abs(c.middle - name.middle) < 8 then out[#out + 1] = c end
                        end
                        table.sort(out, function(a, b) return a.x < b.x end)
                        return out
                    end
                    local with, without = card_with("status", LONG_NAME), card_with(nil, LONG_NAME)
                    local a, b = line(with), line(without)
                    eq(#a, times and 3 or 2, where .. "the name and the corner")
                    eq(#b, #a - 1, where .. "the name alone")
                    eq(b[1].text:sub(-3), "…", where .. "too long for the line too")
                    near(b[1].x, a[1].x, 0.01, where .. "it starts where it did")
                    local ends, letter = b[#b].x1, b[1].px * 1.3
                    eq(ends <= 1822.6 and ends > 1822.5 - letter, true, where .. "to the page's side: " .. ends)
                    eq(#texts(without), #texts(with) - 1, where .. "no other text is gone or new")
                    local short = line(card_with(nil, LONG))
                    eq(short[1].text, LONG, where .. "one with room is whole")
                    local function places(shot, but)
                        local out = {}
                        for _, c in ipairs(shot.calls) do
                            local its = false
                            for _, one in ipairs(but) do its = its or one == c end
                            if not its then
                                local x, y = c.x or c.x0 or 0, c.y or c.y0 or 0
                                out[#out + 1] = table.concat({ c.fn, c.text or "", x, y }, " ")
                            end
                        end
                        return table.concat(out, "\n")
                    end
                    eq(places(without, b), places(with, a), where .. "all the rest is where it was")
                end
            end
        end
    end
end)

test("fight: what an enemy dealt, to four of the party in numbers of six digits: whole, or how many more", function()
    local total, folded, whole = "3 333 333", 0, 0
    for _, lang in ipairs({ "ru", "en" }) do
        for _, names in ipairs({ { "Alex", "Victor", "Casca", "Rook" },
            { "Gustave Константинович", "Alexandrina-Marie", "Broderick the Elder", "Grigory-Rook" } }) do
            local m = model({ tab = "enemies", snap = F.chart, lang = lang })
            local rows = {}
            for i, name in ipairs(names) do rows[i] = { name = name, value = "888 88" .. i } end
            m.body.card.attacks = { total = total, rows = rows }
            local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
            local label = find(shot, i18n.t("jattacks"))
            near(find(shot, total).x, label.x1 + 10 * 0.902, 0.01, "the sum right after the words")
            local n, right = 0, 0
            for _, c in ipairs(texts(shot)) do
                if c.x > 640 and math.abs(c.middle - label.middle) < 1 then right = math.max(right, c.x1) end
            end
            for _, r in ipairs(rows) do
                eq(find(shot, r.name) ~= nil, find(shot, r.value) ~= nil, r.name .. ": with his number")
                if find(shot, r.name) then n = n + 1 end
            end
            eq(right <= 1822.6, true, lang .. ", " .. names[1] .. ": inside")
            if n < 4 then
                folded = folded + 1
                eq(find(shot, i18n.t("jmore_kinds", 4 - n)) ~= nil, true, lang .. ": how many more")
            else
                whole = whole + 1
            end
        end
    end
    eq(whole > 0 and folded > 0, true, "both: " .. whole .. ", " .. folded)
end)

-- The card's table as it is drawn: { [heading] = its call }, and by the rows' labels their cells, left to right.
local function takes_drawn(shot, takes)
    local heads, rows = {}, {}
    for _, head in ipairs(takes.heads) do heads[head] = find(shot, head) end
    for i, r in ipairs(takes.rows) do
        rows[i] = { label = find(shot, r.label), cells = {} }
        for _, c in ipairs(texts(shot)) do
            if c.text:find("^×") and c.x > heads[takes.heads[1]].x - 40
                and math.abs(c.middle - rows[i].label.middle) < 1 then
                table.insert(rows[i].cells, c)
            end
        end
        table.sort(rows[i].cells, function(a, b) return a.x < b.x end)
    end
    return heads, rows
end

test("fight: the table of an enemy's weaknesses: a column under each heading, the same ones on every card", function()
    local GOOD, BAD, WHITE, DIM = 0xFF6EC878, 0xFF5462DE, 0x99F3FBFF, 0x40B6D6EC -- as the page has them
    for _, lang in ipairs({ "ru", "en" }) do
        local columns
        for sel = 1, 2 do
            local m = model({ tab = "enemies", sel = sel, snap = F.with_tables(F.crowd(4)), ctx = F.crowd_ctx,
                lang = lang })
            local takes = m.body.card.takes
            local shot = draw({ "fight" }, m, at(3, 1, "enemies", sel))
            local where = lang .. " " .. sel .. ": "
            eq(#of(shot, "badge"), sel == 1 and 1 or 0, where .. "with a medallion and without")
            local heads, rows = takes_drawn(shot, takes)
            local ends = {}
            for i, head in ipairs(takes.heads) do ends[i] = heads[head].x1 end
            near(ends[8], 1822.5, 0.6, where .. "the last one at the page's side")
            for i, x in ipairs(columns or ends) do near(ends[i], x, 0.6, where .. "column " .. i) end
            columns = ends
            local from
            for i, r in ipairs(rows) do
                eq(#r.cells, 8, where .. "row " .. i)
                eq(r.label.text, takes.rows[i].label, where .. "its label whole")
                for n, c in ipairs(r.cells) do
                    eq(c.text, takes.rows[i].cells[n].text)
                    near(c.x1, ends[n], 0.6, where .. c.text .. " under its type")
                end
                eq(r.label.x1 < r.cells[1].x - 10, true, where .. "clear of the label")
                if not takes.rows[i].weak then
                    from = from or r.label.x
                    near(r.label.x, from, 0.6, where .. "in a line")
                end
            end
            for i = 2, #rows do
                near(rows[i].label.middle - rows[i - 1].label.middle, 27 * 0.902, 0.6, where .. "evenly")
            end
            local first, body, hard = rows[1].cells, rows[2].cells, rows[3].cells
            eq(first[1].color, GOOD, "more than as it is"); eq(first[3].color, BAD, "less")
            eq(body[1].color, WHITE, "as it is")
            eq(hard[3].color, DIM, "nothing")
            -- the best of a row: a line under it in its colour
            local lines_seen = 0
            for _, c in ipairs(of(shot, "add_rect_filled")) do
                for _, r in ipairs(rows) do
                    for n, cell in ipairs(r.cells) do
                        if math.abs(c.x0 - cell.x) < 1 and c.y0 > cell.middle and c.y0 < cell.middle + 20 then
                            lines_seen = lines_seen + 1
                            near(c.x1, cell.x1, 1, "as wide as the number"); eq(c.color, cell.color, "its colour")
                            eq(cell.text:find("10") ~= nil or cell.text:find("6") ~= nil or n == 6, true, "the most")
                        end
                    end
                end
            end
            eq(lines_seen, 2 + 0 + 1 + 2 + 1, where .. "ties too, none in a row of one number")
        end
    end
end)

test("fight: under a table the card's bar and people are lower and end where they did, a short one moves nothing",
    function()
    -- where the bar is, the headings under it, the last line; how many lines of skills, how many of them "N more"
    local function drawn(rows, immune)
        local m = model({ tab = "enemies", snap = F.with_tables(F.crowd(4)), ctx = F.crowd_ctx })
        local c = m.body.card
        c.takes.rows = table.move(c.takes.rows, 1, rows, 1, {})
        if rows == 0 then c.takes = nil end
        if not immune then c.immune = nil end
        c.others = { c.others[1] }
        local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
        local o = { bar = math.huge, heads = find(shot, i18n.t("jcol_hits")).y, low = 0, lines = 0, more = 0 }
        for _, g in ipairs(of(shot, "gauge")) do o.bar = math.min(o.bar, g.y) end
        local attacks = find(shot, i18n.t("jattacks")).y
        for _, t in ipairs(texts(shot)) do
            if t.x > 660 and t.y > o.heads + 10 and t.y < attacks - 1 then
                o.low = math.max(o.low, t.middle)
                if t.text:find("^Ещё") then o.more = o.more + 1 end
                for _, p in ipairs(c.people) do
                    for _, s in ipairs(p.skills) do
                        if s.name == t.text then
                            o.lines = o.lines + 1
                            break
                        end
                    end
                end
            end
        end
        for _, p in ipairs(c.people) do eq(find(shot, p.name) ~= nil, true, "everybody is there") end
        return o
    end
    local none, one, five = drawn(0, true), drawn(1, true), drawn(5, true)
    near(one.bar, none.bar, 0.01, "one row: the bar stays")
    eq(five.bar > none.bar + 60 and five.bar < none.bar + 90, true, "five rows: lower by " .. five.bar - none.bar)
    near(five.heads - five.bar, none.heads - none.bar, 0.01, "the people with it")
    eq(math.abs(five.low - none.low) < 28, true, "they end where they did: " .. none.low .. ", " .. five.low)
    eq(five.lines < none.lines and five.more > 0, true, "fewer lines, and how many are not there")
    eq(drawn(5, false).bar < five.bar - 20, true, "without «No Effect» less low")
end)

-- A height of a tab's page, in the units of the picture.
local function page_y(y) return 285 + (y - 170) * 0.902 end

-- The height the highest bar of the page was asked at: it is drawn thinner, about the same middle.
local function bar_of(shot)
    local y = math.huge
    for _, g in ipairs(of(shot, "gauge")) do y = math.min(y, g.y) end
    return y + 6.1875 / 2 - 8.25 / 2 * 0.902
end

-- The crowd's first enemy (sel: another one) with `rows` rows in its table, each member with at most `skills` lines.
-- o: people (4), others (false: nobody else hit it), immune (false: every status works on it), lang, sel
local crowds = {}
local function with_table(rows, skills, o)
    local people = o.people or 4
    crowds[people] = crowds[people] or F.with_tables(F.crowd(people))
    local m = model({ tab = "enemies", snap = crowds[people], ctx = F.crowd_ctx, lang = o.lang, sel = o.sel })
    local c = m.body.card
    c.takes.rows[6] = { label = "Шестая", cells = c.takes.rows[2].cells }
    c.takes.rows = table.move(c.takes.rows, 1, rows, 1, {})
    for _, p in ipairs(c.people) do
        if #p.skills > skills then p.skills = table.move(p.skills, 1, skills, 1, {}) end
    end
    if o.others == false then c.others = {} end
    if o.immune == false then c.immune = nil end
    return m
end

-- The heights of a card with a table as it is drawn: heads, first and last (the table's rows), immune | nil, bar, and
-- column = { { text, y } }, what stands at the left under the bar, from the top down.
local function card_drawn(shot, c)
    local rows = c.takes.rows
    local o = { heads = find(shot, c.takes.heads[1]).y, first = find(shot, rows[1].label).y,
        last = find(shot, rows[#rows].label).y, bar = bar_of(shot), column = {} }
    if c.immune then o.immune = find(shot, i18n.t("jimmune")).y end
    local name = c.people and find(shot, c.people[1].name)
    for _, t in ipairs(texts(shot)) do
        if name and math.abs(t.x - name.x) < 0.6 and t.y > o.bar and t.y < page_y(895) - 0.1 then
            table.insert(o.column, { t.text, t.y })
        end
    end
    table.sort(o.column, function(a, b) return a[2] < b[2] end)
    return o
end

test("fight: the rows of an enemy's table stand apart where the page has room, and take nothing from who hit it",
    function()
    local K, seen = 0.902, { close = 0, roomy = 0 }
    -- all the lines of all of them, as high and with as much air as they get at the most; the second: where they end
    local function everything(c)
        local list, y = {}, 68
        for _, p in ipairs(c.people) do
            list[#list + 1] = { p.name, y }
            for i, s in ipairs(p.skills) do list[#list + 1] = { s.name, y + 35 + 31 * (i - 1) } end
            y = y + 35 + 31 * #p.skills + 22
        end
        y = y - (#c.others > 0 and 8 or 22)
        for _, one in ipairs(c.others) do
            list[#list + 1] = { one.name, y }
            y = y + 31
        end
        return list, y
    end
    for rows = 1, 6 do
        for _, immune in ipairs({ true, false }) do
            local least = with_table(rows, 1, { people = 1, others = false, immune = immune })
            local free = card_drawn(draw({ "fight" }, least, at(3, 1, "enemies")), least.body.card)
            eq(free.first - free.heads > 24.5 * K, true, rows .. " rows, one line under them: roomy")
            local close = math.max(346, 253 + 27 * rows + 4 + (immune and 31 or 0) + 10)
            for people = 1, 4 do
                for _, others in ipairs({ true, false }) do
                    for _, skills in ipairs({ 0, 1, 2, 3, 5, 10 }) do
                        local m = with_table(rows, skills, { people = people, others = others, immune = immune })
                        local c = m.body.card
                        local o = card_drawn(draw({ "fight" }, m, at(3, 1, "enemies")), c)
                        local where = string.format("%d rows, %d people, %d lines, others %s, no effect %s: ", rows,
                            people, skills, others, immune)
                        local all, high = everything(c)
                        local fits = free.bar + high * K <= page_y(884) + 0.01
                        if o.first - o.heads > 24.5 * K then
                            seen.roomy = seen.roomy + 1
                            eq(fits, true, where .. "roomy only with room")
                            near(o.bar, free.bar, 0.01, where .. "one roomy height")
                            if rows > 1 then near(o.last - o.first, 35 * K * (rows - 1), 0.01, where .. "a row") end
                            eq(#o.column, #all, where .. "every line of theirs")
                            for i, line in ipairs(all) do
                                eq(o.column[i][1], line[1], where .. i)
                                near(o.column[i][2] - o.bar, line[2] * K, 0.01, where .. i .. ": as high as ever")
                            end
                        else
                            seen.close = seen.close + 1
                            eq(fits, false, where .. "close only without it")
                            near(o.first - o.heads, 24 * K, 0.01, where .. "the headings")
                            near(o.last - o.first, 27 * K * (rows - 1), 0.01, where .. "a row")
                            near(o.bar, page_y(close), 0.01, where .. "the bar, and what is under it, where it was")
                        end
                    end
                end
            end
        end
    end
    eq(seen.roomy > 100 and seen.close > 100, true, "both: " .. seen.roomy .. ", " .. seen.close)
end)

test("fight: a table with room: with one or two who hit it, not with four; so for an enemy that nothing hit", function()
    local function roomy(m)
        local o = card_drawn(draw({ "fight" }, m, at(3, 1, "enemies")), m.body.card)
        return o.first - o.heads > 24.5 * 0.902
    end
    for _, lang in ipairs({ "ru", "en" }) do
        for sel = 1, 2 do
            local where = lang .. " " .. sel
            eq(roomy(with_table(3, 2, { people = 1, lang = lang, sel = sel })), true, where .. ": one")
            eq(roomy(with_table(3, 2, { people = 2, lang = lang, sel = sel })), true, where .. ": two")
            eq(roomy(with_table(3, 2, { lang = lang, sel = sel })), false, where .. ": four")
            eq(roomy(with_table(3, 10, { people = 1, lang = lang, sel = sel })), false, where .. ": a long list")
            local m = with_table(5, 0, { lang = lang, sel = sel })
            local c = m.body.card
            c.people, c.bar, c.others, c.empty = nil, nil, nil, i18n.t("jno_hits")
            eq(roomy(m), true, where .. ": nobody")
            local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
            local line = find(shot, i18n.t("jno_hits"))
            eq(line.y - find(shot, i18n.t("jimmune")).y > 35 * 0.902, true, where .. ": what is said of it is under")
            eq(line.y < find(shot, i18n.t("jattacks")).y - 27, true, where .. ": and over what it did")
        end
    end
end)

test("fight: a table with room: the headings are its own, «No Effect» and the bar apart, a line is of its row", function()
    for _, lang in ipairs({ "ru", "en" }) do
        for _, d in ipairs(DISPLAYS) do
            local m = with_table(5, 1, { people = 1, others = false, lang = lang })
            local shot = draw({ "fight" }, m, at(3, 1, "enemies"), { display = d })
            local c = m.body.card
            local o, where = card_drawn(shot, c), lang .. " " .. d[1] .. "x" .. d[2] .. ": "
            local _, rows = takes_drawn(shot, c.takes)
            local row = (o.last - o.first) / 4
            eq(o.first - o.heads < row and o.first - o.heads > 0.8 * row, true, where .. "the headings by the rows")
            eq(o.immune - o.last > row + 3, true, where .. "«No Effect» further than a row")
            eq(o.bar - o.immune > row + 3, true, where .. "the bar too")
            local lines_seen = 0
            for _, line in ipairs(of(shot, "add_rect_filled")) do
                for i, r in ipairs(rows) do
                    for _, cell in ipairs(r.cells) do
                        if math.abs(line.x0 - cell.x) < 1 and line.y0 > cell.middle and line.y0 < cell.middle + 20 then
                            lines_seen = lines_seen + 1
                            local under = (i < #rows and rows[i + 1].label or find(shot, i18n.t("jimmune"))).middle
                            eq(under - line.y1 > 1.6 * (line.y0 - cell.middle), true, where .. "nearer to its own")
                        end
                    end
                end
            end
            eq(lines_seen, 6, where .. "a line under the most of a row")
        end
    end
end)

test("fight: a card without a table has its lines where they were, however much room there is", function()
    for _, signs in ipairs({ true, false }) do
        local m = model({ tab = "enemies", snap = F.crowd(1), ctx = F.crowd_ctx })
        local c = m.body.card
        eq(c.takes == nil and c.signs ~= nil and c.immune ~= nil and #c.mults > 0, true, "all that can be there")
        if not signs then c.signs = nil end
        c.people[1].skills, c.others = {}, {}
        local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
        local y = 229 + (signs and 42 or 0)
        near(find(shot, i18n.t("jimmune")).y, page_y(y), 0.01, "what does nothing to it")
        near(find(shot, c.mults[1].mult).y, page_y(y + 31), 0.01, "how much of each type it took")
        near(bar_of(shot), page_y(346), 0.01, "its health")
    end
end)

test("fight: the multipliers of an enemy that have no room are counted", function()
    for _, lang in ipairs({ "ru", "en" }) do
        local m = model({ tab = "enemies", lang = lang })
        i18n.set(lang)
        local all = {}
        for i, jt in ipairs({ "Slash", "Blow", "Shoot", "Magic", "Fire", "Ice", "Thunder", "Light", "Dark",
                "Status" }) do
            all[i] = { label = Journal.type_label(jt), mult = "×0." .. 70 + i }
        end
        for n = 0, #all do
            m.body.card.mults = table.move(all, 1, n, 1, {})
            local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
            local seen, ends = 0, 0
            for i = 1, n do
                local c = find(shot, all[i].mult)
                if c then
                    seen, ends = seen + 1, c.x1
                    eq(seen, i, "from the first one on")
                    eq(find(shot, all[i].label) ~= nil, true, "with its name")
                end
            end
            local more = find(shot, i18n.t("jmore_kinds", n - seen))
            local what = lang .. " " .. n .. ": " .. seen
            if n <= 5 then eq(seen, n, what) end
            eq(more ~= nil, seen < n, what .. ": how many are not there")
            if more then eq(more.x > ends + 10 and more.x1 <= 1824.5, true, what .. ": after them, in its room") end
            if n == #all then eq(seen >= 5 and seen < n, true, what) end
        end
    end
end)

test("fight: the number of a highlight is clear of the crest before it, however long", function()
    for _, value in ipairs({ "9 999", "110 799", "1 107 991", "11 107 991" }) do
        local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
        m.body.top[1].value = value
        local shot = draw({ "fight" }, m, at(3, 1))
        local number, crest = find(shot, value), nil
        for _, c in ipairs(of(shot, "crest")) do
            local x0, y0, x1, y1 = Bounds.box(c)
            if x0 > 1500 and math.abs((y0 + y1) / 2 - number.middle) < 6 then crest = x1 end
        end
        eq(number.x - crest >= 7, true, value .. ": " .. number.x - crest) -- 8, but for whole pixels
    end
end)

test("fight: a model that is not there yet leaves the page empty, the tabs and the line stay", function()
    local m = model({ tab = "skills" })
    m.body = nil
    local shot = draw({ "fight" }, m, at(3, 1, "skills"))
    eq(find(shot, m.header.outcome) ~= nil, true)
    eq(#of(shot, "gauge"), 0)
    eq(#texts(shot) <= 7, true, "four tabs and the line")
end)

-- Each number in its place ----------------------------------------------------------------------------
-- Every value of the rows is made another one here, the names too: two that are swapped, or one of another row, are not
-- where they are looked for.

-- fields: "dealt share ...": what is made different in each row given.
local function telling()
    local n = 100
    return function(rows, fields)
        for _, row in ipairs(rows) do
            for field in fields:gmatch("%S+") do
                n = n + 1
                row[field] = (field == "name" or field == "skill" or field == "who") and "N" .. n or tostring(n)
            end
        end
        return rows
    end
end

-- Each value ends where its heading does, and under it. columns: { { the heading's key or its text, a field of the
-- row } }
local function under(shot, what, row, columns)
    for _, c in ipairs(columns) do
        local heading, value = find(shot, i18n.t(c[1])) or find(shot, c[1]), find(shot, row[c[2]])
        local place = what .. ", " .. c[2]
        eq(heading ~= nil and value ~= nil, true, place .. " is there")
        near(value.x1, heading.x1, 1, place .. ": under its heading")
        eq(value.middle > heading.middle + 10, true, place)
    end
end

-- The same, all of them in the line of the text `name`. -> its middle
local function line_of(shot, what, name, row, columns)
    local line = find(shot, name)
    eq(line ~= nil, true, what .. " " .. name .. " is there")
    under(shot, what .. " " .. name, row, columns)
    for _, c in ipairs(columns) do
        near(find(shot, row[c[2]]).middle, line.middle, 5, what .. " " .. name .. ", " .. c[2] .. ": in its line")
    end
    return line.middle
end

-- The value stands in the line of `name`, right of it. -> where it ends
local function beside_it(shot, what, name, value)
    local line, c = find(shot, name), find(shot, value)
    eq(line ~= nil and c ~= nil, true, what .. " " .. name .. " is there")
    near(c.middle, line.middle, 9, what .. " " .. name .. ": in its line"); eq(c.x > line.x1, true, what .. ": after it")
    return c.x1
end

-- Of what stands for the rows that have no room one is drawn. -> it
local function one_of(shot, what, rest)
    local drawn
    for _, r in pairs(rest) do
        if find(shot, r.name) then drawn = drawn == nil and r or error(what .. ": two rows for the others") end
    end
    return drawn or error(what .. ": no row for the others")
end

local MEMBER = { { "dealt", "dealt" }, { "jcol_per_sec", "per_sec" }, { "jcol_taken", "taken" }, { "healed", "healed" } }

local function fight_rows(m)
    local tell = telling()
    tell({ m }, "dealt per_sec taken healed killed")
    tell(m.people, "name dealt share per_sec taken healed")
    m.rows[2] = {}
    tell(m.rows, "name hp status")
    tell(m.top, "label name who value")
end

test("each number in its place: the summary beside the list", function()
    local m = model({ snap = F.chart, tab = "enemies" })
    local s = m.summary
    fight_rows(s)
    local shot = draw({ "summary" }, m, at(2, 1))
    line_of(shot, "all", i18n.t("jparty"), s, MEMBER)
    eq(#s.people, 2)
    for _, one in ipairs(s.people) do
        line_of(shot, "member", one.name, one, MEMBER)
        local share = find(shot, one.share)
        eq(share.x > find(shot, one.dealt).x1 and share.x1 < find(shot, one.per_sec).x, true, "between the two")
        beside_it(shot, "member", one.name, one.share)
    end
    for _, r in ipairs(s.rows) do
        eq(beside_it(shot, "enemy", r.name, r.hp) < beside_it(shot, "enemy", r.name, r.status), true, r.name)
    end
    beside_it(shot, "enemies", i18n.t("jtab_enemies"), s.killed)
    eq(#s.top > 1, true)
    for _, t in ipairs(s.top) do
        beside_it(shot, "highlight", t.label, t.value)
        near(find(shot, t.name .. ", " .. t.who).x, find(shot, t.label).x, 0.01, "under its label")
        near(find(shot, t.name .. ", " .. t.who).middle, find(shot, t.label).middle + 22, 0.5, "right under it")
    end
end)

local WHOLE = { { "jcol_fought", "time" }, { "jcol_per_sec", "per_sec" }, { "jcol_boss", "boss" },
    { "jcol_rest", "rest" }, { "jcol_total", "dealt" } }

test("each number in its place: the whole session, beside the list and opened", function()
    for _, page in ipairs({ "summary", "fight" }) do
        for _, size in ipairs({ { 4, 3 }, { 16, 14 } }) do
            local m = model({ session = F.crowd_session(size[1], size[2]), ctx = F.crowd_ctx })
            local s, tell = m.summary, telling()
            local what = page .. ", " .. size[1] .. " people:"
            tell({ s }, "time per_sec boss rest dealt")
            tell(s.people, "name time per_sec share boss rest dealt")
            tell(s.bosses, "name time per_sec")
            for _, r in pairs(s.people_rest) do tell({ r }, "name dealt") end
            for _, r in pairs(s.bosses_rest) do tell({ r }, "name time per_sec") end
            local shot = draw({ page }, m, at(page == "fight" and 3 or 2, 0))
            line_of(shot, what .. " all", i18n.t("jparty"), s, WHOLE)
            local columns, seen = { { "jcol_share", "share" }, table.unpack(WHOLE) }, 0
            for _, one in ipairs(s.people) do
                if find(shot, one.name) then
                    line_of(shot, what, one.name, one, columns)
                    seen = seen + 1
                end
            end
            if size[1] == 4 then eq(seen, 4) else
                eq(seen > 4, true, what .. " " .. seen)
                local rest = one_of(shot, what .. " people", s.people_rest)
                line_of(shot, what, rest.name, rest, { { "jcol_total", "dealt" } })
            end
            -- the bosses' own headings are the lower ones of their names
            local title, low = find(shot, i18n.t("jbosses")), {}
            for _, c in ipairs(texts(shot)) do
                if math.abs(c.middle - title.middle) < 4 then low[c.text] = c.x1 end
            end
            local bosses = 0
            local function boss(b)
                near(beside_it(shot, what, b.name, b.time), low[i18n.t("jcol_fought")], 1, what .. " its time")
                near(beside_it(shot, what, b.name, b.per_sec), low[i18n.t("jcol_per_sec")], 1, what .. " a second")
                bosses = bosses + 1
            end
            for _, b in ipairs(s.bosses) do if find(shot, b.name) then boss(b) end end
            if size[2] == 3 then eq(bosses, 3) else boss(one_of(shot, what .. " bosses", s.bosses_rest)) end
        end
    end
end)

test("each number in its place: the tab of the summary", function()
    local m = model({ snap = F.chart })
    local s = m.body
    fight_rows(s)
    local shot = draw({ "fight" }, m, at(3, 1))
    line_of(shot, "all", i18n.t("jparty"), s, MEMBER)
    for _, one in ipairs(s.people) do
        -- the heading of the damage is over the share too
        line_of(shot, "member", one.name, one, { { "dealt", "share" }, MEMBER[2], MEMBER[3], MEMBER[4] })
        local dealt = beside_it(shot, "member", one.name, one.dealt)
        near(dealt, find(shot, one.share).x1 - 80 * 0.902, 1, "left of its share")
    end
    for _, r in ipairs(s.rows) do
        eq(beside_it(shot, "enemy", r.name, r.hp) < beside_it(shot, "enemy", r.name, r.status), true, r.name)
    end
    local title
    for _, c in ipairs(texts(shot)) do title = c.text == i18n.t("jtab_enemies") and c or title end -- not the tab's name
    near(find(shot, s.killed).middle, title.middle, 5, "how many were killed: in the title of the enemies")
    eq(#s.top > 1, true)
    for _, t in ipairs(s.top) do
        eq(beside_it(shot, "highlight", t.label, t.name) < beside_it(shot, "highlight", t.label, t.value), true, t.label)
    end
end)

local TABLE = { { "jcol_hits", "hits" }, { "jcol_damage", "value" }, { "%", "share" }, { "jcol_avg", "avg" },
    { "jcol_max", "max" } }

-- The list at the left of a tab: the name and at the end of its line `note`, `under` right under it.
local function listed(shot, rows, under, note)
    for _, r in ipairs(rows) do
        beside_it(shot, "list", r.name, r[note])
        local name, second = find(shot, r.name), find(shot, r[under])
        near(second.x, name.x, 0.01, r.name); near(second.middle, name.middle + 26, 8, r.name .. ": under it")
    end
end

test("each number in its place: the tab of the enemies", function()
    local m = model({ snap = F.chart, tab = "enemies" })
    local tell, body = telling(), m.body
    local c = body.card
    tell(body.rows, "name under status")
    tell({ c }, "name status")
    tell(c.people, "name hits value share avg max")
    for _, one in ipairs(c.people) do tell(one.skills, "name hits value share avg max") end
    c.others = tell({ {}, {} }, "name value share")
    c.attacks = { total = "777", rows = tell({ {}, {} }, "name value") }
    local shot = draw({ "fight" }, m, at(3, 1, "enemies"))
    listed(shot, body.rows, "under", "status")
    beside_it(shot, "card", c.name, c.status)
    local skills = 0
    for _, one in ipairs(c.people) do
        local last = line_of(shot, "member", one.name, one, TABLE)
        for _, s in ipairs(one.skills) do
            local y = line_of(shot, "skill", s.name, s, TABLE)
            eq(y > last, true, "one under another")
            last, skills = y, skills + 1
        end
    end
    eq(#c.people > 1 and skills > 2, true)
    for _, o in ipairs(c.others) do line_of(shot, "other", o.name, o, { TABLE[2], TABLE[3] }) end
    beside_it(shot, "attacks", i18n.t("jattacks"), "777")
    for _, r in ipairs(c.attacks.rows) do
        near(find(shot, r.value).x, find(shot, r.name).x1 + 8 * 0.902, 1, "its attack " .. r.name)
        beside_it(shot, "attacks", r.name, r.value)
    end
end)

test("each number in its place: the tab of the skills", function()
    for _, many in ipairs({ false, true }) do
        local m = model({ tab = "skills", snap = many and F.crowd(4) or F.chart, ctx = many and F.crowd_ctx or nil })
        local tell, body = telling(), m.body
        tell(body.choices, "name value share")
        tell(body.rows, "skill who hits value share avg max")
        for _, r in pairs(body.rest) do tell({ r }, "name value share") end
        local shot, seen = draw({ "fight" }, m, at(3, 1, "skills")), 0
        listed(shot, body.choices, "value", "share")
        for _, r in ipairs(body.rows) do
            if find(shot, r.skill) then
                line_of(shot, "skill", r.skill, r, TABLE)
                beside_it(shot, "skill", r.skill, r.who)
                seen = seen + 1
            end
        end
        eq(many and seen < #body.rows or seen == #body.rows and seen > 2, true, seen .. " of " .. #body.rows)
        if many then
            local rest = one_of(shot, "skills", body.rest)
            line_of(shot, "the others", rest.name, rest, { TABLE[2], TABLE[3] })
        end
    end
end)

test("each number in its place: the tab of the defense", function()
    local LOST, GOT = { "jcol_taken", "taken" }, { "healed", "healed" }
    local m = model({ tab = "defense" })
    local tell, body = telling(), m.body
    tell({ body }, "armor taken healed")
    tell(body.people, "name armor taken healed")
    for i, one in ipairs(body.people) do
        one.hurts, one.heals = tell({ {}, {} }, "name value"), tell({ {}, {} }, "name value")
        one.taken_fill, one.healed_fill = 0.1 * i, 0.1 * i + 0.05
    end
    eq(#body.people, 2)
    local shot = draw({ "fight" }, m, at(3, 1, "defense"))
    under(shot, "all", body, { { "jcol_armor", "armor" }, LOST, GOT })
    for i, one in ipairs(body.people) do
        local y = line_of(shot, "member", one.name, one, { { "jcol_armor", "armor" }, LOST, GOT })
        for _, s in ipairs(one.hurts) do line_of(shot, "hurt", s.name, s, { { "jcol_taken", "value" } }) end
        for _, s in ipairs(one.heals) do line_of(shot, "heal", s.name, s, { { "healed", "value" } }) end
        local bars = {}
        for _, c in ipairs(of(shot, "gauge")) do
            if c.y > y and c.y < y + 40 then bars[#bars + 1] = c end
        end
        table.sort(bars, function(a, b) return a.x < b.x end)
        eq(#bars, 2, "two bars under " .. one.name)
        near(bars[1].share, 0.1 * i, 0.001, "lost"); near(bars[2].share, 0.1 * i + 0.05, 0.001, "healed")
    end
end)

test("the enemies' titles and the damage taken have the light purple of the meter's enemies, on every page", function()
    local LIGHT = Overlay.COLORS.enemy_label
    -- one of the texts `s` has it: the name of a tab can be the same word
    local function purple(shot, s, what)
        local got = {}
        for _, c in ipairs(texts(shot)) do
            if c.text == s then
                if c.color == LIGHT then return end
                got[#got + 1] = string.format("0x%08X", c.color)
            end
        end
        error(what .. ": " .. s .. ": " .. table.concat(got, " "), 2)
    end
    local m = model({ snap = F.chart })
    telling()({ m.summary }, "taken")
    purple(draw({ "summary" }, m, at(2, 1)), i18n.t("jtab_enemies"), "beside the list")
    purple(draw({ "summary" }, m, at(2, 1)), m.summary.taken, "beside the list, taken")
    m = model({ snap = F.chart })
    telling()({ m.body }, "taken")
    purple(draw({ "fight" }, m, at(3, 1)), i18n.t("jtab_enemies"), "opened")
    purple(draw({ "fight" }, m, at(3, 1)), m.body.taken, "opened, taken")
    m = model({ session = F.crowd_session(4, 3), ctx = F.crowd_ctx })
    purple(draw({ "summary" }, m, at(2, 0)), i18n.t("jbosses"), "the session beside the list")
    purple(draw({ "fight" }, m, at(3, 0)), i18n.t("jbosses"), "the session opened")
    m = model({ snap = F.chart, tab = "enemies" })
    m.body.card.attacks = { total = "777", rows = {} }
    purple(draw({ "fight" }, m, at(3, 1, "enemies")), i18n.t("jattacks"), "what an enemy dealt")
    m = model({ tab = "defense" })
    telling()({ m.body }, "taken")
    purple(draw({ "fight" }, m, at(3, 1, "defense")), m.body.taken, "the defense, taken")
end)

-- Everything -------------------------------------------------------------------------------------------

-- What a call covers of the picture; nil for what may lie under a text. The second: whether it is a line.
local function seen(c)
    if c.text then
        local half = 1.2 * c.px * 0.4
        return false, c.x, c.middle - half, c.x1, c.middle + half
    elseif c.fn == "badge" then
        if not c.drawn then return nil end
        -- its picture has an empty edge
        local e = c.size * 0.07
        return false, c.x + e, c.y + e, c.x + c.size - e, c.y + c.size - e
    elseif c.fn == "crest" or c.fn == "key" or c.fn == "gauge" or c.fn == "icon" and c.color >> 24 > 0 then
        return false, Bounds.box(c)
    elseif c.fn == "screen_line" then
        return true, c.x0, c.y - 0.5, c.x1, c.y + 0.5
    elseif c.fn == "upright" then
        return true, c.x - 0.5, c.y0, c.x + 0.5, c.y1
    elseif c.fn == "add_rect_filled" then
        return true, c.x0, c.y0, c.x1, c.y1
    end
end

local function name_of(c) return c.text and "«" .. c.text .. "»" or c.fn end

local FRIEZE_OUT = 6           -- a strip behind a heading reaches so far past its block

local function problems(shot, room, where, out)
    local list = {}
    local function put(c, more, is_line, x0, y0, x1, y1)
        if x0 == nil then return end
        list[#list + 1] = { x0, y0, x1, y1, c, is_line }
        if x0 < room[1] - more or y0 < room[2] - 0.6 or x1 > room[3] + more or y1 > room[4] + 0.6 then
            out[#out + 1] = string.format("%s: %s is out at %.1f %.1f %.1f %.1f", where, name_of(c), x0, y0, x1, y1)
        end
    end
    for _, c in ipairs(shot.calls) do
        if c.fn == "frieze" then
            -- its edges: what is on it is between them
            for _, y in ipairs({ c.y0, c.y1 }) do put(c, FRIEZE_OUT + 0.6, true, c.x0, y - 0.5, c.x1, y + 0.5) end
        else
            put(c, 0.6, seen(c))
        end
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    local e = 0.6 / shot.u -- places are whole pixels in the end
    for i, a in ipairs(list) do
        for j = i + 1, #list do
            local b = list[j]
            if b[2] >= a[4] - e then break end
            if a[1] < b[3] - e and b[1] < a[3] - e and not (a[6] and b[6]) and not (a[6] and b[5].fn == "key") then
                out[#out + 1] = string.format("%s: %s and %s", where, name_of(a[5]), name_of(b[5]))
            end
        end
    end
    return #list
end

local function first_of(list) return #list .. ": " .. table.concat(list, "\n", 1, math.min(#list, 12)) end

local function long_list(lang)
    local list = lines(100)
    for i = 1, 100 do
        list[i].name = i % 2 == 0 and LONG or LONG_TOO
        list[i].times = i % 3 == 0 and "×23" or nil
        list[i].badge = i % 5 < 3 and 20 + i % 14 or nil
        list[i].outcome = lang == "ru" and "Бой окончен" or "Fight Over"
        list[i].time = "1:59:59"
    end
    list[0].outcome, list[0].time = lang == "ru" and "1234 боя" or "1234 fights", "99:59:59"
    return list
end

-- Where a text's lower line is: under the top it is asked with, in font sizes.
local FOOT = 0.9
local function foot(c) return c.y + FOOT * c.px end

-- The texts beside each other that do not stand on one lower line. split: { x, y }: right of x and under y there is a
-- block of its own; skip: texts that stand between two lines.
local function uneven(shot, where, split, skip, out)
    local function block(c) return c.y >= split[2] and (c.x >= split[1] and 2 or 1) or 0 end
    local list, sizes = {}, 0
    for _, c in ipairs(texts(shot)) do if not skip[c.text] then list[#list + 1] = c end end
    for i, a in ipairs(list) do
        for j = i + 1, #list do
            local b = list[j]
            if block(a) == block(b) and math.abs(a.middle - b.middle) < 0.6 * math.min(a.px, b.px) then
                if math.abs(a.px - b.px) > 0.01 then sizes = sizes + 1 end
                if math.abs(foot(a) - foot(b)) > 0.02 then
                    out[#out + 1] = string.format("%s: «%s» %.2f, «%s» %.2f", where, a.text, foot(a), b.text, foot(b))
                end
            end
        end
    end
    return sizes
end

test("texts of two sizes in a line stand on one lower line, on every page", function()
    local out, pairs_seen = {}, 0
    local function look_at(what, m, place, name)
        -- the blocks begin at the title of the highlights, the pages of the others have a list at the left
        local shot = draw({ what }, m, place, { display = { 1920, 1080 } })
        local title, skip = nil, {}
        for _, c in ipairs(texts(shot)) do if c.text == i18n.t("jtop") then title = c end end
        local split = title and { title.x - 1, title.y - 5 } or { what == "fight" and place.tab ~= "defense" and 640
            or 9999, 285 }
        for _, t in ipairs(what == "summary" and m.summary.top or {}) do
            if t.who then skip[t.value] = true end
        end
        local n = uneven(shot, what .. ", " .. name, split, skip, out)
        eq(n > 0, true, name .. ": there are such")
        pairs_seen = pairs_seen + n
    end
    for _, lang in ipairs({ "ru", "en" }) do
        for _, people in ipairs({ 1, 4, 8 }) do
            local function of_tab(tab, sel)
                return model({ snap = F.crowd(people), ctx = F.crowd_ctx, lang = lang, tab = tab, sel = sel })
            end
            local where = lang .. ", " .. people .. " people "
            look_at("summary", of_tab("summary"), at(2, 1), where)
            for _, tab in ipairs(Journal.TABS) do look_at("fight", of_tab(tab, 2), at(3, 1, tab, 2), where .. tab) end
            look_at("fight", of_tab("enemies", 1), at(3, 1, "enemies", 1), where .. "enemies, one with a weak place")
            local tables = model({ snap = F.with_tables(F.crowd(people)), ctx = F.crowd_ctx, lang = lang,
                tab = "enemies" })
            look_at("fight", tables, at(3, 1, "enemies", 1), where .. "enemies, one with a table")
        end
        for _, size in ipairs({ { 4, 5 }, { 16, 14 } }) do
            local total = F.crowd_session(size[1], size[2])
            local where = lang .. " session, " .. size[1] .. " people "
            local function of_tab(tab) return model({ session = total, ctx = F.crowd_ctx, lang = lang, tab = tab }) end
            look_at("summary", of_tab("summary"), at(2, 0), where)
            for _, tab in ipairs({ "summary", "skills", "defense" }) do
                look_at("fight", of_tab(tab), at(3, 0, tab), where .. tab)
            end
        end
    end
    eq(pairs_seen > 1000, true, "looked at: " .. pairs_seen)
    eq(#out, 0, first_of(out))
end)

test("the word for the party's sums stands on the line of the numbers, on every page that has them", function()
    for _, fight in ipairs({ 1, 0 }) do
        for _, page in ipairs({ { "summary", "summary" }, { "fight", "summary" }, { "fight", "defense" } }) do
            local m = model({ tab = page[2], session = fight == 0 and F.crowd_session(4, 5) or nil, ctx = F.crowd_ctx })
            local shot = draw({ page[1] }, m, at(page[1] == "fight" and 3 or 2, fight, page[2]))
            local sums, line = page[1] == "summary" and m.summary or m.body, foot(find(shot, i18n.t("jparty")))
            telling()({ sums }, page[2] == "defense" and "armor taken healed"
                or fight == 0 and "time per_sec boss rest dealt" or "dealt per_sec taken healed")
            shot = draw({ page[1] }, m, at(page[1] == "fight" and 3 or 2, fight, page[2]))
            local seen = 0
            for _, field in ipairs({ "dealt", "per_sec", "taken", "healed", "armor", "time", "boss", "rest" }) do
                local number = type(sums[field]) == "string" and find(shot, sums[field])
                if number then
                    seen = seen + 1
                    near(foot(number), line, 0.02, page[1] .. " " .. page[2] .. ", fight " .. fight .. ": " .. field)
                end
            end
            eq(seen >= 3, true, "all of them are looked at")
        end
    end
end)

-- `n` of the digit whose width is known.
local function digits(n) return string.rep("1", n) end

test("a number too long for its room has narrower letters, as high as the others; past the least width it is smaller",
    function()
    local ROOM = 160           -- of the damage dealt, in both summaries
    for _, page in ipairs({ { "summary", at(2, 1), 1 }, { "fight", at(3, 1), 0.902 } }) do
        for _, d in ipairs(DISPLAYS) do
            for _, n in ipairs({ 5, 12, 13, 14, 20, 40 }) do
                local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
                local s = page[1] == "summary" and m.summary or m.body
                s.people[1].dealt = digits(n)
                local shot = draw({ page[1] }, m, page[2], { display = d })
                local number, other = find(shot, s.people[1].dealt), find(shot, s.people[1].taken)
                local k = ROOM * page[3] / (Bounds.width(number.text, other.px))
                local what = page[1] .. " " .. d[1] .. "x" .. d[2] .. ", " .. n .. " digits: "
                near(number.narrow, math.max(0.8, math.min(1, k)), 1e-6, what .. "its letters")
                near(number.px, other.px * math.min(1, k / 0.8), 1e-6, what .. "its size")
                eq(number.x1 - number.x <= ROOM * page[3] + 1e-6, true, what .. "in its room")
                near(foot(number), foot(other), 1.01 / shot.u, what .. "on the same lower line")
            end
        end
    end
end)

test("summary: a heading over a column is whole: its letters are narrower before it leaves its room", function()
    local own = i18n.t
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local ok, err = pcall(function()
        for _, n in ipairs({ 6, 19, 30 }) do
            local word = string.rep("о", n)
            i18n.t = function(key, ...) return key == "healed" and word or own(key, ...) end
            local shot = draw({ "summary" }, m, at(2, 1))
            local heading, beside_one = find(shot, word), find(shot, own("jcol_taken"))
            local k = 165 / Bounds.width(word, 17 / 1.2)
            near(heading.narrow, math.max(0.8, math.min(1, k)), 1e-6, n .. " letters: narrower")
            near(heading.px, beside_one.px * math.min(1, k / 0.8), 1e-6, n .. " letters: as high as the others")
            near(heading.x1, 1822.5, 1, n .. " letters: at its end")
        end
    end)
    i18n.t = own
    if not ok then error(err, 0) end
end)

test("a vocation has narrower letters before it is left out beside its crest or, without one, cut", function()
    -- where the text begins, the room it has: up to the number before it, 14 or 10 units clear of it
    for _, page in ipairs({ { "summary", at(2, 1), 18.5 / 1.2, 10, 1 },
            { "fight", at(3, 1), 18 * 0.902, 14, 0.902 } }) do
        local seen = {}
        for n = 4, 60 do
            for _, crested in ipairs({ true, false }) do
                local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
                local one = (page[1] == "summary" and m.summary or m.body).people[1]
                one.name, one.job_label = "Guts", string.rep("о", n)
                if not crested then one.kind = "ally" end
                local shot = draw({ page[1] }, m, page[2])
                local name, number, label = find(shot, "Guts"), find(shot, one.dealt), nil
                for _, c in ipairs(texts(shot)) do
                    if c.text:sub(1, 6) == one.job_label:sub(1, 6) then label = c end
                end
                local gap = page[4] * page[5]
                local k = (number.x - gap - (name.x1 + gap)) / Bounds.width(one.job_label, page[3])
                local what = page[1] .. ", " .. n .. " letters, crest " .. tostring(crested) .. ": "
                if k >= 0.8 or not crested then
                    near(label.narrow, math.max(0.8, math.min(1, k)), 0.01, what .. "its letters")
                    near(label.px, page[3], 0.01, what .. "as high as ever")
                    eq(label.text == one.job_label, k >= 0.8, what .. "whole")
                    seen[k >= 1 and "wide" or k >= 0.8 and "narrow" or "cut"] = true
                else
                    eq(label, nil, what .. "left out")
                    seen.out = true
                end
            end
        end
        for _, kind in ipairs({ "wide", "narrow", "cut", "out" }) do eq(seen[kind], true, page[1] .. ": " .. kind) end
    end
end)

test("fight: the name of a highlight has narrower letters before it is cut", function()
    local seen = {}
    for n = 4, 60 do
        local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
        local t = m.body.top[1]
        t.name = string.rep("о", n)
        local shot = draw({ "fight" }, m, at(3, 1))
        local label, name = find(shot, t.label), nil
        for _, c in ipairs(texts(shot)) do
            if c.text:sub(1, 6) == t.name:sub(1, 6) then name = c end
        end
        near(name.px, label.px, 0.01, n .. " letters: as high as the label")
        eq(name.x - label.x1 >= 14 * 0.902 - 1, true, n .. " letters: clear of it")
        if name.text ~= t.name then eq(name.narrow, 0.8, n .. " letters: cut only at the least width") end
        seen[name.text ~= t.name and "cut" or name.narrow < 1 and "narrow" or "wide"] = true
    end
    eq(seen.wide and seen.narrow and seen.cut, true, "all three")
end)

test("a number that got smaller for its room stands where it would have", function()
    local m = model({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local s = m.summary
    s.people[1].dealt = "123 456 789 012 345"
    local shot = draw({ "summary" }, m, at(2, 1))
    local whole, small = find(shot, s.people[1].taken), find(shot, s.people[1].dealt)
    eq(small.px < whole.px - 1, true, "smaller"); near(foot(small), foot(whole), 0.02, "on the same lower line")
end)

test("a key's name that has no sign in the game is written narrower to fit its place", function()
    local rec = Native.install()
    rec.width = Bounds.width
    local ok, err = pcall(function()
        local kit = Kit.new({ dl = rec.window, x = 0, y = 0 })
        for _, n in ipairs({ 1, 12, 13, 30 }) do
            local name = digits(n)
            rec.clear()
            Pen.new(kit, 1, function() return nil, name end):sign(0x90, 500, 100, 20, 120)
            local c = rec.find_text(name)
            local k = 120 / Bounds.width(name, 16)
            near(c.narrow, math.max(0.8, math.min(1, k)), 1e-6, n .. " letters: narrower")
            near(c.px, 16 * math.min(1, k / 0.8), 1e-6, n .. " letters: as high as the other names")
            near(c.x + Bounds.width(name, c.px) * c.narrow / 2, 500, 0.51, n .. " letters: in the middle")
        end
    end)
    rec.remove()
    if not ok then error(err, 0) end
end)

test("a crowd with long names on every display, in both languages: nothing over another, nothing out", function()
    local out, looked = {}, 0
    local COLUMN, SUMMARY, WHOLE = { 490, 157, 864, 991 }, { 904, 160, 1822.5, 990 }, { 235, 150, 1826, 960 }
    local function look_at(what, m, place, room, name)
        for _, d in ipairs(DISPLAYS) do
            looked = looked + problems(draw({ what }, m, place, { display = d }), room,
                string.format("%s, %s, %dx%d", what, name, d[1], d[2]), out)
        end
    end
    for _, lang in ipairs({ "ru", "en" }) do
        local list = long_list(lang)
        look_at("list", { list = list }, at(2, 50), COLUMN, lang)
        look_at("list", { list = list }, at(2, 0), COLUMN, lang .. " the session")
        look_at("list", { list = list }, at(3, 50), { 100, 157, 184, 991 }, lang .. " the strip")
        for _, people in ipairs({ 1, 4, 5, 7, 8 }) do
            local snap, where = F.crowd(people), lang .. ", " .. people .. " people"
            local function of_tab(tab, sel, with)
                return model({ snap = with or snap, ctx = F.crowd_ctx, lang = lang, tab = tab, sel = sel, list = list })
            end
            look_at("summary", of_tab("summary"), at(2, 1), SUMMARY, where)
            for _, tab in ipairs(Journal.TABS) do
                for _, sel in ipairs(tab == "enemies" and { 1, 2, 9, 20 } or tab == "skills" and { 1, 3 } or { 1 }) do
                    look_at("fight", of_tab(tab, sel), at(3, 1, tab, sel), WHOLE, where .. " " .. tab .. " " .. sel)
                end
            end
            local tables = F.with_tables(F.crowd(people))
            for _, sel in ipairs({ 1, 2, 9 }) do
                look_at("fight", of_tab("enemies", sel, tables), at(3, 1, "enemies", sel), WHOLE,
                    where .. " table " .. sel)
            end
            for _, rows in ipairs(people <= 4 and { 1, 3, 5 } or {}) do
                for skills = 0, 3 do
                    local few = with_table(rows, skills, { people = people, lang = lang, sel = 1 + skills % 2 })
                    look_at("fight", few, at(3, 1, "enemies", 1 + skills % 2), WHOLE,
                        string.format("%s, a table of %d and %d lines", where, rows, skills))
                end
            end
        end
        for _, size in ipairs({ { 4, 14 }, { 7, 5 }, { 16, 0 } }) do
            local total = F.crowd_session(size[1], size[2])
            total.session.time, total.session.fights, total.session.rest.fights = 360000, 1234, 1234
            for _, a in pairs(total.actors) do
                if a.session then a.session.time = 359999 end
            end
            local where = lang .. " session, " .. size[1] .. " people"
            local function of_tab(tab)
                return model({ session = total, ctx = F.crowd_ctx, lang = lang, tab = tab, list = list })
            end
            look_at("summary", of_tab("summary"), at(2, 0), SUMMARY, where)
            for _, tab in ipairs({ "summary", "skills", "defense" }) do
                look_at("fight", of_tab(tab), at(3, 0, tab), WHOLE, where .. " " .. tab)
            end
        end
    end
    eq(looked > 50000, true, "looked at: " .. looked)
    eq(#out, 0, first_of(out))
end)

test("only names are cut, with «…»; a number, a word of the table or a label never", function()
    local cut, stop = Bounds.cuts(Kit)
    local ok, err = pcall(function()
        for _, lang in ipairs({ "ru", "en" }) do
            for _, people in ipairs({ 4, 8 }) do
                for _, tab in ipairs(Journal.TABS) do
                    for _, sel in ipairs({ 1, 5, 9 }) do
                        local m = model({ snap = F.crowd(people), ctx = F.crowd_ctx, lang = lang, tab = tab, sel = sel,
                            list = long_list(lang) })
                        draw({ "list", "summary", "fight" }, m, at(2, 1, tab, sel))
                    end
                end
                for sel = 1, 2 do
                    draw({ "fight" }, model({ snap = F.with_tables(F.crowd(people)), ctx = F.crowd_ctx, lang = lang,
                        tab = "enemies", sel = sel }), at(3, 1, "enemies", sel))
                end
                for _, tab in ipairs({ "summary", "skills", "defense" }) do
                    local m = model({ session = F.crowd_session(people * 2, 5), ctx = F.crowd_ctx, lang = lang,
                        tab = tab })
                    draw({ "summary", "fight" }, m, at(3, 0, tab))
                end
            end
        end
    end)
    stop()
    if not ok then error(err) end
    local allowed = { [LONG] = true, [LONG_TOO] = true }
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        for job = 1, 10 do allowed[i18n.t("job_" .. job)] = true end
    end
    eq(#cut > 0, true, "some are")
    for _, c in ipairs(cut) do
        -- under a highlight: what it was with, and whose
        local fine = allowed[c.text] or F.is_crowd_name(c.text) or F.is_crowd_name(c.text:match("^(.*), ") or "")
        eq(fine, true, "cut: «" .. c.text .. "» to «" .. c.shown .. "»")
    end
end)

test("the same places on every display", function()
    local function places(d)
        local shot = draw({ "list", "summary" }, model({ list = lines(20) }), at(2, 7), { display = d })
        local out = {}
        for _, c in ipairs(texts(shot)) do out[#out + 1] = { c.text, c.x, c.middle } end
        return out
    end
    local first = places({ 1920, 1080 })
    for _, d in ipairs(DISPLAYS) do
        local other = places(d)
        eq(#other, #first)
        for i, c in ipairs(other) do
            eq(c[1], first[i][1])
            near(c[2], first[i][2], 1, c[1])
            near(c[3], first[i][3], 1, c[1])
        end
    end
end)

T.finish()
