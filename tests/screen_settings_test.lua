package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The settings on the mod's full screen (ui/screen_settings.lua): the sections and the strip that is left of them, the
-- rows with their values, the slider, the table, a key that is waited for, the help and the place of the example. What
-- is drawn is looked at in the units of the game's menus (screen_fixture.lua).
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui")
ui.install()
local S = require("screen_fixture")
local Bounds = require("window_bounds")
local Example = require("DD2DamageMeter/ui/example")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SettingsView = require("DD2DamageMeter/settings_view")

local WHITE, GREY, GOLD, HELP = 0x99F3FBFF, 0x59F3FBFF, 0xFF6EB4DC, 0x66B6D6EC
local HOLE = { 1196, 304, 1824, 658 }
local FRAME = 1 / 60
-- What an example shows more of than as new.
local FULL = { signs_status = "all" }

local function only(list, what)
    eq(#list, 1, what)
    return list[1]
end

-- fn(shot, what, key, col) for every row of every page in both languages, the row chosen, in each of its columns.
local function every_row(o, fn)
    for _, lang in ipairs({ "ru", "en" }) do
        for _, set in ipairs({ {}, FULL }) do
            local settings = S.settings(set)
            for _, page in ipairs(SettingsView.GROUPS) do
                for _, key in ipairs(page.keys) do
                    if SettingsView.shown(settings, key) then
                        for col = 1, page.table and 2 or 1 do
                            local all = { lang = lang, set = set, page = page.id, row = key, col = col, still = true }
                            for k, v in pairs(o) do all[k] = v end
                            fn(S.open(all).frame(), table.concat({ lang, page.id, key, col }, " "), key, col)
                        end
                    end
                end
            end
        end
    end
end

local function in_hole(shot, c)
    local box = shot.page.hole
    return box and c.x0 >= HOLE[1] - 1 and c.y0 >= (box[2] - shot.y) / shot.k - 1 and c.y1 < 980
end

-- The texts --------------------------------------------------------------------------------------------

test("no text of any page in any language is cut or goes past its column's end", function()
    every_row({}, function(shot, what, key)
        eq(shot.example_err, nil, what)
        eq(shot.row.key, key, what)
        local rows = shot.model.pages[1]
        for _, page in ipairs(shot.model.pages) do
            if page.id == shot.chosen_page.id then rows = page.rows end
        end
        for i, row in ipairs(rows) do
            local middle, name = 166 + 48 * (i - 1) + 24, nil
            local line = {}
            for _, c in ipairs(shot.calls) do
                if c.fn == "text" and c.x >= 220 and c.x < 1190 and math.abs(c.middle - middle) < 0.01 then
                    line[#line + 1] = c
                    if c.text == row.label and name == nil then name = c end
                end
            end
            eq(name ~= nil, true, what .. ": the whole name of " .. row.key)
            near(name.x, 229, 0.01, what)
            table.sort(line, function(a, b) return a.x < b.x end)
            for n = 2, #line do
                eq(line[n].x >= line[n - 1].x1 + 10 - 0.01, true, what .. ": " .. line[n - 1].text .. " | "
                    .. line[n].text)
            end
            eq(line[#line].x1 <= 1141, true, what .. ": " .. line[#line].text)
            if row.value and row.kind ~= "key" then
                local value
                for _, c in ipairs(line) do value = value or c.text == row.value and c end
                eq(value ~= nil or row.value == "", true, what .. ": the whole value of " .. row.key)
            end
        end
        for _, c in ipairs(shot.texts(1190, 1905)) do
            if not in_hole(shot, c) and c.color == HELP then
                eq(c.x1 <= 1824.01, true, what .. ": help " .. c.text)
            end
        end
    end)
end)

test("the sections' names fit their column", function()
    for _, lang in ipairs({ "ru", "en" }) do
        local shot = S.open({ lang = lang, depth = 2 }).frame()
        for i, page in ipairs(shot.model.pages) do
            local c = shot.text(page.name)
            near(c.x, 510, 0.01, page.name); near(c.middle, 166 + 64 * (i - 1) + 32, 0.01, page.name)
            near(c.size, 28, 0.01, page.name)
            eq(c.x1 <= 850, true, page.name)
            eq(c.color, i == 1 and WHITE or GREY, page.name)
        end
    end
end)

-- Where the game's thirteen begin, from the column's left side; the journal's list has the same.
local LINES = { -6, -8, -7, -6, -8, -10, -6, -8, -4, -8, -8, -8, -8 }

test("the section list has the game's lines: thirteen, each as long, and the one down its side", function()
    for _, size in ipairs({ { 1920, 1080 }, { 1280, 720 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local shot = S.open({ depth = 2, display = size }).frame()
        local lines = {}
        for _, c in ipairs(shot.of("screen_line")) do
            if c.kind ~= "track" and c.x0 > 480 and c.x0 < 520 then lines[#lines + 1] = c end
        end
        eq(#lines, 13)
        for i, x in ipairs(LINES) do
            near(lines[i].x0, 504 + x, 0.01, "line " .. i); near(lines[i].x1, 504 + x + 364, 0.01, "its end")
            near(lines[i].y0, 166 + 64 * (i - 1), 0.01, "its place")
        end
        local side
        for _, c in ipairs(shot.of("upright")) do
            if math.abs(c.x0 - 504) < 0.01 then side = c end
        end
        near(side.y0, 158, 0.01); near(side.y1, 158 + 832, 0.01, "down past the last line")
    end
end)

test("the lines: twelve sections' worth, and one under each row", function()
    local shot = S.open({ page = "meter", row = "backdrop" }).frame()
    local rows, sections = {}, {}
    for _, c in ipairs(shot.of("screen_line")) do
        if c.kind ~= "track" then
            local into = c.x0 > 200 and rows or sections
            into[#into + 1] = c
        end
    end
    eq(#sections, 13); eq(#rows, 1 + #shot.chosen_page.rows)
    eq(rows[1].kind, "top"); near(rows[1].y0, 166, 0.01)
    near(rows[1].x0, 221, 0.01); near(rows[1].x1, 1189, 0.01)
    for i = 2, #rows do eq(rows[i].kind, "row"); near(rows[i].y0, 166 + 48 * (i - 1), 0.01) end
    for i, c in ipairs(sections) do
        near(c.y0, 166 + 64 * (i - 1), 0.01); near(c.x0, 504 + LINES[i] - 392, 0.01)
        near(c.x1, 864 - 680, 0.01, "they end at the sheet's edge")
    end
end)

-- The strip of the sections ----------------------------------------------------------------------------

-- How much of a letter of the strip the game shows whose middle is at x, the sheet's edge at `edge`.
local function strip_at(edge, x) return math.max(0, math.min(1, (edge - x) / 190)) end

test("inside a section the names of the others melt under the sheet", function()
    for _, lang in ipairs({ "ru", "en" }) do
        local shot = S.open({ lang = lang, page = "numbers" }).frame()
        for i, page in ipairs(shot.model.pages) do
            local middle, last, joined = 166 + 64 * (i - 1) + 32, nil, ""
            local full = (page.id == "numbers" and WHITE or GREY) >> 24
            for _, c in ipairs(shot.texts(100, 200)) do
                if math.abs(c.middle - middle) < 0.01 then
                    if last == nil then near(c.x, 118, 0.01, page.name) end
                    eq((c.x0 + c.x1) / 2 < 184, true, page.name .. ": past the edge")
                    eq(last == nil or c.color >> 24 <= last, true, page.name .. ": the nearer the fainter")
                    near((c.color >> 24) / full, strip_at(184, (c.x0 + c.x1) / 2), 0.02, page.name .. ": " .. c.text)
                    last, joined = c.color >> 24, joined .. c.text
                end
            end
            eq(page.name:gsub(" ", ""):sub(1, #joined:gsub(" ", "")), (joined:gsub(" ", "")), "its beginning")
            eq(joined ~= "", true, page.name)
            if #joined < #page.name then eq(last < full / 2, true, page.name .. ": faint at the edge") end
        end
    end
end)

test("on the way a name melts more and more and loses no letter before the edge", function()
    local show = S.open({ depth = 2, page = "numbers" })
    show.frame()
    local before = math.huge
    for i = 1, 11 do
        show.wait(FRAME)
        local shot = show.frame(i == 1 and { depth = 3 } or nil)
        local edge, n = shot.page.sheets[2].x, 0
        for _, c in ipairs(shot.calls) do
            if c.fn == "text" and math.abs(c.middle - (166 + 32)) < 0.01 and math.abs(c.size - 28) < 0.01
                and c.x > 509 - 392 * i / 11 then
                local at = (c.x0 + c.x1) / 2
                eq(at < edge, true, "frame " .. i)
                local alpha = 1 + (strip_at(edge, at) - 1) * i / 11
                near((c.color >> 24) / 0x59, alpha, 0.02, "frame " .. i .. ": " .. c.text)
                eq(c.x1 <= edge - 60 + 0.01 or utf8.len(c.text) == 1, true, "frame " .. i .. ": letter by letter")
                n = n + utf8.len(c.text)
            end
        end
        eq(n <= before, true, "frame " .. i)
        before = n
    end
end)

-- The values -------------------------------------------------------------------------------------------

test("the chosen row is bright and has the arrows, the others neither", function()
    local shot = S.open({ page = "numbers", row = "hit_numbers" }).frame()
    eq(shot.text("Цифры урона").color, WHITE); eq(shot.text(shot.row.value).color, WHITE)
    eq(shot.text("Здоровье босса").color, GREY)
    local arrows = shot.of("picture", "arrow")
    eq(#arrows, 2)
    near(arrows[1].cx, 952 - 176, 0.01); near(arrows[2].cx, 952 + 176, 0.01)
    near(arrows[1].cy, 166 + 24 + 1, 0.01)
    eq(arrows[1].turn or 0, 0); eq(arrows[2].turn, 180)
    S.near_box(shot.by_id.less, 752, 166, 800, 214, 0.01)
    S.near_box(shot.by_id.more, 1104, 166, 1152, 214, 0.01)
    local value = shot.text(shot.row.value)
    near((value.x + value.x1) / 2, 952, 0.6, "in the middle between them")
end)

test("an action has neither value nor arrows, a key its sign", function()
    local shot = S.open({ page = "meter", row = "move_meter" }).frame()
    eq(#shot.of("picture", "arrow"), 0); eq(shot.by_id.less, nil); eq(shot.by_id.more, nil)
    shot = S.open({ page = "keys", row = "journal_key" }).frame()
    eq(#shot.of("picture", "arrow"), 0); eq(shot.by_id.less, nil)
    for _, c in ipairs(shot.of("key")) do near((c.x0 + c.x1) / 2, 952, 0.6) end
    eq(#shot.of("key"), 3, "the three keys")
end)

test("the signs of the keys that are values are the keyboard's, whatever the hints have", function()
    local shot = S.open({ page = "keys", row = "journal_key", hints = { { "Назад", "back" } },
        sign = function() return "R_R", "Circle" end, key_sign = function() return "F7", "F7" end }).frame()
    local n = {}
    for _, c in ipairs(shot.of("key")) do n[c.tag] = (n[c.tag] or 0) + 1 end
    eq(n.R_R, 1); eq(n.F7, 3)
end)

test("a row that waits for a key says so, in gold and without arrows", function()
    for _, lang in ipairs({ "ru", "en" }) do
        for _, pad in ipairs({ false, true }) do
            local shot = S.open({ lang = lang, page = "keys", row = "journal_key", waiting = "journal_key", pad = pad })
                .frame()
            local c
            for _, t in ipairs(shot.texts(560, 1141)) do c = t.color == GOLD and t or c end
            eq(c ~= nil, true, "the words"); near((c.x + c.x1) / 2, 952, 0.6)
            eq(c.text, require("DD2DamageMeter/lang/" .. lang)[pad and "press_a_key_pad" or "press_a_key"])
            eq(c.text:find("…"), nil, c.text)
            eq(c.x > shot.text(shot.row.label).x1 + 10, true, "clear of the name")
            eq(#shot.of("key"), 2, "the other two keys"); eq(shot.by_id.less, nil)
        end
    end
end)

-- The slider -------------------------------------------------------------------------------------------

test("the knob: on its mark, between two, at the ends", function()
    for _, want in ipairs({ { 0.45, 0, "45%" }, { 0.5, 0, "50%" }, { 1, 5, "100%" }, { 1.05, 5.5, "105%" },
            { 1.5, 10, "150%" }, { 3, 10, "300%" } }) do
        for _, at in ipairs({ { "meter", "meter_size" }, { "meter", "bar_size" }, { "numbers", "damage_numbers_size" },
                { "numbers", "enemy_hp_size" }, { "enemy", "enemy_plate_size" } }) do
            local shot = S.open({ page = at[1], row = at[2], sizes = { [at[2]] = want[1] } }).frame()
            local y, what = shot.by_id["row:" .. at[2]].y0 + 24, at[2] .. " " .. want[3]
            local knob, number
            for _, c in ipairs(shot.of("picture", "knob")) do
                if math.abs(c.cy - y) < 2 then knob = c end
            end
            near(knob.cx, 814 + want[2] * 27.6, 0.01, what)
            near(knob.w, 20, 0.01); near(knob.h, 30, 0.01)
            for _, c in ipairs(shot.texts(560, 760)) do
                if math.abs(c.middle - y) < 0.01 then number = c end
            end
            eq(number.text:gsub("\u{A0}", " "), want[3], what .. ": the real number beside it")
            near(number.x1, 757, 0.01, what)
        end
    end
end)

test("the slider's marks, its line and the two signs", function()
    local shot = S.open({ page = "enemy", row = "enemy_plate_size" }).frame()
    local ticks, row = shot.of("picture", "tick"), shot.by_id["row:enemy_plate_size"]
    eq(#ticks, 11)
    for i, h in ipairs({ 12, 4, 6, 7, 8, 18, 9, 10, 11, 12, 12 }) do
        near(ticks[i].cx, 814 + 27.6 * (i - 1), 0.01, "tick " .. i); near(ticks[i].h, h, 0.01, "tick " .. i)
    end
    local track = only(shot.of("screen_line", "track"))
    near((track.x0 + track.x1) / 2, 952, 0.01)
    local bars = {}
    for _, c in ipairs(shot.of("add_rect_filled")) do
        if c.x0 > 780 and c.x1 < 1130 and c.y0 > row.y0 and c.y1 < row.y1 then bars[#bars + 1] = c end
    end
    eq(#bars, 3, "a minus, a plus of two")
    near((bars[1].x0 + bars[1].x1) / 2, 952 - 153, 0.6); near((bars[2].x0 + bars[2].x1) / 2, 952 + 153, 0.6)
end)

test("the backdrop is a slider from nothing on: switched off its knob is at the start", function()
    for _, want in ipairs({ { { halo = false, opacity = 0.7 }, 0 }, { { halo = true, opacity = 0.7 }, 7 },
            { { halo = true, opacity = 1 }, 10 } }) do
        local shot = S.open({ page = "meter", row = "backdrop", set = want[1] }).frame()
        near(shot.of("picture", "knob")[1].cx, 814 + 27.6 * want[2], 0.01)
    end
end)

test("a number that is no size has no slider", function()
    local shot = S.open({ page = "meter", row = "summary_autohide", set = { summary_autohide = 25 } }).frame()
    local value = shot.text(shot.row.value)
    near((value.x + value.x1) / 2, 952, 0.6)
end)

-- The table --------------------------------------------------------------------------------------------

test("the table: its heads, a dash where there is no switch, the light on one cell", function()
    for _, lang in ipairs({ "ru", "en" }) do
        for col = 1, 2 do
            local shot = S.open({ lang = lang, page = "sections", row = "section_heal", col = col }).frame()
            for c, name in ipairs(shot.chosen_page.columns) do
                local head = shot.text(name)
                near((head.x + head.x1) / 2, ({ 800, 1020 })[c], 0.6, name)
                near(head.middle, 150, 0.01, name); near(head.size, 18, 0.01, name)
                eq(head.color, HELP, name .. ": as dim as the help")
            end
            local dashes = 0
            for _, c in ipairs(shot.texts(560, 1190)) do dashes = dashes + (c.text == "—" and 1 or 0) end
            local none = 0
            for _, row in ipairs(shot.chosen_page.rows) do
                for _, cell in ipairs(row.cells) do none = none + (cell and 0 or 1) end
            end
            eq(dashes, none); eq(none > 0, true)
            local x = ({ 800, 1020 })[col]
            S.near_box(only(shot.of("glow")), x - 114, 306, x + 132, 362, 0.01)
            local cell = shot.by_id["cell:section_heal:" .. col]
            S.near_box(cell, x - 110, 310, x + 110, 358, 0.01)
            eq(shot.by_id["cell:section_enemies:1"], nil, "no switch, nothing for the mouse")
            eq(#shot.of("picture", "arrow"), 0)
            for _, c in ipairs(shot.texts(560, 1190)) do
                if math.abs(c.middle - 334) < 0.01 then
                    eq(c.color, math.abs((c.x + c.x1) / 2 - x) < 1 and WHITE or GREY, "the chosen cell alone is bright")
                end
            end
        end
    end
end)

-- The help and the example's place ---------------------------------------------------------------------

test("the help stands beside the rows, the hole of the example under it", function()
    local most = 0
    every_row({}, function(shot, what, key, col)
        local n = 0
        for _, c in ipairs(shot.texts(1195, 1197)) do
            if c.color == HELP and math.abs(c.size - 24) < 0.01 then
                near(c.middle, 190 + 36 * n, 0.01, what)
                n = n + 1
            end
        end
        most = math.max(most, n)
        eq(n > 0, true, what .. ": has a help")
        local kind = Example.of(shot.settings, key, col)
        if kind == nil or Example.on_leather(kind) then
            eq(shot.page.hole, nil, what)
        else
            local h, down = shot.page.hole, math.max(0, n - 3) * 36
            near((h[1] - shot.x) / shot.k, 1196, 0.01, what); near((h[2] - shot.y) / shot.k, 304 + down, 0.01, what)
            near((h[3] - shot.x) / shot.k, 1824, 0.01, what); near((h[4] - shot.y) / shot.k, 658 + down, 0.01, what)
            eq(h[4] / shot.k < 960, true, what .. ": clear of the hints")
        end
    end)
    eq(most >= 3, true, "the longest help of all was among them")
end)

-- The letters of the help in a shot, line after line from the top: { { text (without its spaces), x, { call } } }.
local function help_of(shot)
    local lines = {}
    for _, c in ipairs(shot.calls) do
        local n = c.fn == "text" and math.floor((c.middle - 190) / 36 + 1.5)
        -- an example on the leather has texts of this colour too, but not on these lines
        if n and c.color & 0xFFFFFF == HELP & 0xFFFFFF and math.abs(c.size - 24) < 0.01 and not in_hole(shot, c)
            and math.abs(c.middle - 190 - 36 * (n - 1)) < 0.01 then
            lines[n] = lines[n] or { text = "", x = c.x, calls = {} }
            lines[n].text = lines[n].text .. c.text:gsub(" ", "")
            table.insert(lines[n].calls, c)
        end
    end
    return lines
end

-- How much of a letter the game shows whose middle is at x.
local function shown_at(x) return math.max(0, math.min(1, (1912 - x) / 38)) end

-- What is seen of a line that starts at x, without its spaces.
local function seen_from(x, s)
    local seen, before = "", 0
    for i, code in utf8.codes(s) do
        local one = utf8.char(code)
        local after = Bounds.width(s:sub(1, i + #one - 1), 20)
        if x + (before + after) / 2 < 1912 then seen = seen .. one end
        before = after
    end
    return (seen:gsub(" ", ""))
end

local function melts(lines, what)
    for _, line in ipairs(lines) do
        for _, c in ipairs(line.calls) do
            local alpha = (c.color >> 24) / (HELP >> 24)
            if c.x1 > 1874 or alpha < 1 then
                near(alpha, shown_at((c.x + c.x1) / 2), 0.02, what .. ": " .. c.text)
                eq(alpha > 0, true, what .. ": nothing that is not seen: " .. c.text)
                eq(utf8.len(c.text), 1, what .. ": letter by letter: " .. c.text)
            end
        end
    end
end

test("beside the list the help looks out at the picture's edge, and there is no example", function()
    for _, depth in ipairs({ 1, 2 }) do
        every_row({ depth = depth }, function(shot, what, key, col)
            what = what .. " " .. depth
            eq(shot.page.hole, nil, what)
            local inside = help_of(S.open({ lang = what:sub(1, 2), set = shot.settings.values,
                page = shot.chosen_page.id, row = key, col = col, still = true }).frame())
            local out = help_of(shot)
            eq(#out, #inside, what .. ": each line of it")
            for n, line in ipairs(out) do
                near(line.x, 1196 + 680, 0.01, what)
                eq(line.text, seen_from(1876, inside[n].calls[1].text), what .. ": its first letters")
                eq(line.text ~= "", true, what)
            end
            melts(out, what)
        end)
    end
end)

test("with leather left at the right the help does not look out", function()
    for _, d in ipairs({ { 1280, 720 }, { 1280, 800 }, { 1366, 768 }, { 2560, 1440 }, { 3840, 2160 } }) do
        eq(#help_of(S.open({ depth = 2, page = "meter", display = d }).frame()) > 0, true, d[1] .. "x" .. d[2])
    end
    for _, d in ipairs({ { 2560, 1080 }, { 3440, 1440 }, { 5120, 1440 } }) do
        eq(#help_of(S.open({ depth = 2, page = "meter", display = d }).frame()), 0, d[1] .. "x" .. d[2])
        eq(#help_of(S.open({ depth = 3, page = "meter", display = d }).frame()) > 0, true, d[1] .. "x" .. d[2])
    end
end)

test("the example comes in over the last of the way and pales nothing else", function()
    local show, now, seen = S.open({ depth = 2, page = "numbers", row = "boss_hp_numbers" }), 1, {}
    local fade, draw = Gfx.fade, Example.draw
    Gfx.fade = function(k) now = k; fade(k) end
    Example.draw = function(...) seen[#seen + 1] = now; return draw(...) end
    local ok, err = pcall(function()
        show.frame()
        for i = 1, 12 do
            show.wait(FRAME)
            show.frame(i == 1 and { depth = 3 } or nil)
            eq(now, 1, "frame " .. i .. ": taken back")
        end
    end)
    Gfx.fade, Example.draw = fade, draw
    if not ok then error(err, 0) end
    eq(#seen, 5, "in the last frames of the way, then for good")
    for i = 2, 4 do eq(seen[i] > seen[i - 1], true, "more and more") end
    near(seen[1], (8 / 11 - 0.7) / 0.3, 1e-6); eq(seen[4], 1); eq(seen[5], 1)
end)

test("on the way in the help melts where the game's does, and the example is cut there", function()
    local show, seen, whole = S.open({ depth = 2, page = "numbers", row = "enemy_hp_size" }), false, false
    local before = #help_of(show.frame())
    for i = 1, 11 do
        show.wait(FRAME)
        local shot = show.frame(i == 1 and { depth = 3 } or nil)
        local what, of_help = "frame " .. i, {}
        local lines = help_of(shot)
        eq(#lines, before, what .. ": as many lines")
        melts(lines, what)
        for _, line in ipairs(lines) do
            near(line.x, 1196 + 680 * (1 - i / 11), 0.01, what)
            whole = whole or #line.calls == 1
            for _, c in ipairs(line.calls) do of_help[c] = true end
        end
        for _, c in ipairs(shot.calls) do
            if c.x0 > 1150 and c.y0 > 170 and c.y1 < 960 and c.fn ~= "screen_line" and not of_help[c] then
                eq(c.x1 <= 1905.5, true, what .. ": " .. (c.text or c.fn))
            end
        end
        if shot.page.hole then
            seen = true
            eq(shot.page.hole[3] <= 1905.01, true, what)
            eq(shot.page.hole[3] - shot.page.hole[1] > 0, true, what)
            near((shot.page.hole[5] - shot.page.hole[1]) / shot.k, 628, 0.01, what .. ": its picture is not squeezed")
        end
    end
    eq(seen, true)
    eq(whole, true, "one text again when it is clear of the edge")
end)

T.finish()
