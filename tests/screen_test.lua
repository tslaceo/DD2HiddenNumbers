package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The frame of the mod's full screen (ui/screen.lua) and its dialog (ui/screen_dialog.lua): the page, the first column,
-- what moves and how fast, the light, the hints, what the mouse finds, an error. What is drawn is looked at in the
-- units of the game's menus (screen_fixture.lua).
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui")
ui.install()
local S = require("screen_fixture")
local F = require("journal_fixture")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local ScreenJournal = require("DD2DamageMeter/ui/screen_journal")

local FRAME = 1 / 60
local WHITE, GREY = 0x99F3FBFF, 0x59F3FBFF
local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 }, { 1280, 800 } }
local HINTS = { { "Подтвердить", "enter" }, { "Назад", "back" }, { "Сбросить всё", "reset_all" } }

local function only(list, what)
    eq(#list, 1, what)
    return list[1]
end

local function ids(shot)
    local out = {}
    for i, h in ipairs(shot.hits) do out[i] = h.id end
    return table.concat(out, " ")
end

-- `fn(shot, i)` for each of n frames, one after the other.
local function frames(show, n, more, fn)
    for i = 1, n do
        show.wait(FRAME)
        fn(show.frame(i == 1 and more or nil), i)
    end
end

-- The journal's three parts replaced for as long as `work` runs: what they were asked for goes into `asked`.
local function with_journal(parts, work)
    local own = {}
    for name in pairs(parts) do own[name], ScreenJournal[name] = ScreenJournal[name], parts[name] end
    local ok, err = pcall(work)
    for name, fn in pairs(own) do ScreenJournal[name] = fn end
    if not ok then error(err, 0) end
end

-- The page ------------------------------------------------------------------------------------------

test("the leather lies on the whole picture, the field stands in its middle", function()
    for _, d in ipairs(DISPLAYS) do
        local shot = S.open({ display = d, depth = 2 }).frame()
        local p, what = shot.page, d[1] .. "x" .. d[2]
        eq(shot.rec.pages, 1, what .. ": told once a frame")
        eq(p.w, d[1], what); eq(p.h, d[2], what)
        near(p.k, math.min(d[1] / 1920, d[2] / 1080), 1e-9, what .. ": pixels a unit")
        near(p.x, (d[1] - 1920 * p.k) / 2, 1e-9, what); near(p.y, (d[2] - 1080 * p.k) / 2, 1e-9, what)
        near((p.sheets[1].x - p.x) / p.k, 461, 1e-6, what .. ": the second column's sheet")
        near((p.sheets[2].x - p.x) / p.k, 864, 1e-6, what .. ": the third's")
        eq(p.sheets[1].alpha, 1, what); eq(p.sheets[2].alpha, 1, what)
        eq(p.hole, nil, what .. ": no example, no hole")
        eq(p.alpha, 1, what); eq(p.head, 1, what); eq(p.foot, 1, what)
    end
end)

test("the title and the first column stand where the game has them", function()
    local shot = S.open({ depth = 2 }).frame()
    local title = shot.text("Hidden Numbers")
    near(title.x, 93, 0.01); near(title.middle, 83.5, 0.01); near(title.size, 42, 0.01); eq(title.color, 0x99B6D6EC)
    for i, word in ipairs({ "Журнал боёв", "Настройки" }) do
        local c = shot.text(word)
        near(c.x, 118, 0.01, word); near(c.middle, 166 + 64 * (i - 1) + 32, 0.01, word); near(c.size, 28, 0.01, word)
        eq(c.color, i == 2 and WHITE or GREY, word .. ": the chosen one is bright")
    end
    eq(S.open({ depth = 2, root = "journal", journal = { header = nil } }).frame().text("Журнал боёв").color, WHITE,
        "the other one when it is chosen")
end)

test("the title alone is on the lower list, under its ornament and its lines, on every page", function()
    for _, o in ipairs({ { depth = 1 }, { depth = 2, root = "journal", journal = { header = nil } },
            { depth = 3, page = "numbers" }, { depth = 3, page = "keys" }, { depth = 2, dialog = { id = "reset" } } }) do
        o.hints, o.still = HINTS, true
        local shot, under = S.open(o).frame(), {}
        for _, c in ipairs(shot.calls) do
            if c.layer == "back" then under[#under + 1] = c.text or c.fn end
        end
        eq(table.concat(under, ", "), "Hidden Numbers", (o.page or o.root or "") .. " " .. o.depth)
        eq(#shot.calls > 10, true, "all the rest over them")
    end
end)

test("every display has the same layout", function()
    local pages = { { page = "keys", row = "journal_key", depth = 3 }, { page = "meter", row = "backdrop", depth = 2 },
        { page = "sections", row = "section_heal", col = 2, depth = 3, dialog = { id = "reset" } } }
    for _, o in ipairs(pages) do
        local want
        for _, d in ipairs(DISPLAYS) do
            local all = { display = d, hints = HINTS, still = true }
            for k, v in pairs(o) do all[k] = v end
            local shot = S.open(all).frame()
            local what, calls = o.page .. " " .. d[1] .. "x" .. d[2], {}
            for _, c in ipairs(shot.calls) do
                -- the example is as large as in a fight, by the display's height alone; the black covers the picture
                local of_example = shot.page.hole and c.x0 >= 1195 and c.y0 >= 303 and c.y1 < 980 and c.fn ~= "plate"
                -- the help looks out beside a list only where the picture ends there
                local out = o.depth == 2 and c.fn == "text" and c.x0 >= 1870
                if not of_example and not out and not (c.fn == "add_rect_filled" and c.x1 - c.x0 >= 1919) then
                    calls[#calls + 1] = c
                end
            end
            if want == nil then
                want = calls
            else
                eq(#calls, #want, what .. ": as many pieces")
                for i, c in ipairs(calls) do
                    eq(c.fn, want[i].fn, what .. " " .. i); eq(c.text, want[i].text, what .. " " .. i)
                    near(c.x0, want[i].x0, 1.6, what .. " x of " .. i .. " " .. (c.text or c.fn))
                    near(c.y0, want[i].y0, 1.6, what .. " y of " .. i .. " " .. (c.text or c.fn))
                end
            end
            for _, h in ipairs(shot.hits) do
                eq(h.x0 >= 0 and h.y0 >= 0 and h.x1 <= 1920 and h.y1 <= 1080, true, what .. ": " .. h.id)
            end
        end
    end
end)

-- What moves ----------------------------------------------------------------------------------------

test("a screen that is new has everything in its place", function()
    local shot = S.open({ depth = 3, page = "meter" }).frame()
    near(shot.page.sheets[2].x, 864 - 680, 1e-6); eq(shot.page.sheets[1].alpha, 0)
    eq(shot.text("Журнал боёв"), nil, "the first column is gone")
    near(only(shot.of("glow")).x0, 211 - 4, 0.01, "the light is under the row")
end)

test("the columns slide in 11 frames, evenly, there and back", function()
    local show = S.open({ depth = 2 })
    show.frame()
    frames(show, 12, { depth = 3 }, function(shot, i)
        local s = math.min(1, i / 11)
        near(shot.page.sheets[2].x, 864 - 680 * s, 0.01, "sheet, frame " .. i)
        near(shot.page.sheets[1].x, 461 - 392 * s, 0.01, "the other, frame " .. i)
        near(shot.page.sheets[1].alpha, 1 - s, 1e-6, "which goes, frame " .. i)
        near(shot.text("Язык").x, 229 + 680 * (1 - s), 0.01, "the rows with it, frame " .. i)
        local root = shot.text("Настройки")
        if s < 0.6 then
            near(root.color >> 24, 0x99 * (1 - s / 0.6), 1, "the first column pales, frame " .. i)
        else
            eq(root, nil, "and is gone, frame " .. i)
        end
    end)
    frames(show, 12, { depth = 2 }, function(shot, i)
        near(shot.page.sheets[2].x, 184 + 680 * math.min(1, i / 11), 0.01, "back, frame " .. i)
    end)
end)

test("turned back halfway they go on from where they are", function()
    local show = S.open({ depth = 2 })
    show.frame()
    frames(show, 5, { depth = 3 }, function() end)
    frames(show, 6, { depth = 2 }, function(shot, i)
        near(shot.page.sheets[2].x, 864 - 680 * math.max(0, (5 - i) / 11), 0.01, "frame " .. i)
    end)
end)

test("the time decides, not the frames: a long one has all of it", function()
    local show = S.open({ depth = 2 })
    show.frame()
    show.wait(0.5)
    near(show.frame({ depth = 3 }).page.sheets[2].x, 184, 0.01)
end)

test("the light reaches past its row and flies to the next one in 3 frames", function()
    local show = S.open({ page = "numbers", row = "hit_numbers" })
    S.near_box(only(show.frame().of("glow")), 207, 162, 1155, 218, 0.01)
    frames(show, 4, { row = "boss_hp_numbers" }, function(shot, i)
        near(only(shot.of("glow")).y0, 162 + 96 * math.min(1, i / 3), 0.01, "frame " .. i)
    end)
    show.wait(FRAME)
    show.frame({ row = "enemy_hp_size" })
    show.wait(FRAME)
    local shot = show.frame({ row = "hit_numbers" })
    local from = 162 + 96 + 144 / 3
    near(only(shot.of("glow")).y0, from + (162 - from) / 3, 0.01, "from where it is, not from the row before")
end)

test("the light stays on a row that moves with its column", function()
    local show = S.open({ depth = 2, page = "numbers", row = "hit_numbers" })
    S.near_box(only(show.frame().of("glow")), 500, 354, 872, 426, 0.01)
    frames(show, 11, { depth = 3 }, function(shot, i)
        if i >= 3 then
            near(only(shot.of("glow")).x0, shot.text("Цифры урона").x - 229 + 207, 0.01, "frame " .. i)
        end
    end)
end)

test("the light breathes: 3 s from its brightest to half of it and back", function()
    local show = S.open({})
    for _, at in ipairs({ { 0, 0x40 }, { 0.75, 0x30 }, { 1.5, 0x20 }, { 2.25, 0x30 }, { 3, 0x40 }, { 4.5, 0x20 } }) do
        show.t = 100 + at[1]
        near(only(show.frame().of("glow")).alpha, at[2] / 255, 1e-6, at[1] .. " s")
    end
end)

test("the light lies under the words", function()
    for _, o in ipairs({ { depth = 1 }, { depth = 2 }, { depth = 3 } }) do
        local shot = S.open(o).frame()
        eq(shot.calls[1].fn, "glow", "depth " .. o.depth)
    end
end)

-- The game's is 256 x 60 in a row of 64, and 4 larger all round.
test("the light of the first column", function()
    S.near_box(only(S.open({ depth = 1 }).frame().of("glow")), 108, 228, 372, 296, 0.01)
    S.near_box(only(S.open({ depth = 1, root = "journal" }).frame().of("glow")), 108, 164, 372, 232, 0.01)
end)

test("the lines of the first column are the game's: each as long, and none begins where another does", function()
    for _, size in ipairs({ { 1920, 1080 }, { 1280, 720 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local lines = {}
        for _, c in ipairs(S.open({ depth = 1, display = size }).frame().of("screen_line")) do
            if c.x0 < 200 then lines[#lines + 1] = c end
        end
        eq(#lines, 3)
        for i, x in ipairs({ 108, 109, 106 }) do
            near(lines[i].x0, x, 0.01, "line " .. i); near(lines[i].x1, x + 334, 0.01, "its end")
            near(lines[i].y0, 166 + 64 * (i - 1), 0.01, "its place")
        end
    end
end)

-- Under it the stem of the red ornament goes on, a part of the still page.
test("the line down the first column's side ends 160 under its start, as the game's", function()
    local side
    for _, c in ipairs(S.open({ depth = 1 }).frame().of("upright")) do
        if math.abs(c.x0 - 112) < 8 then side = c end
    end
    eq(side ~= nil, true); near(side.y0, 158, 0.01); near(side.y1, 318, 0.01)
end)

-- The hints and the mouse ---------------------------------------------------------------------------

test("the hints end at the right edge, each word after its key", function()
    local shot = S.open({ depth = 2, hints = HINTS }).frame()
    local keys, x = shot.of("key"), nil
    eq(#keys, 3)
    for i, want in ipairs({ { "F", "Подтвердить" }, { "BACK", "Назад" }, { "DELETE", "Сбросить всё" } }) do
        local word = shot.text(want[2])
        eq(keys[4 - i].tag, want[1], "the sign of " .. want[2])
        near(word.middle, 1002, 0.01); near(word.size, 18, 0.01); eq(word.color, WHITE)
        eq(keys[4 - i].x1 < word.x, true, want[2] .. ": after its sign")
        eq(keys[4 - i].x0 > (x or 0), true, want[2] .. ": clear of the last")
        x = word.x1
    end
    near(x, 1824, 0.01)
end)

test("the hints stand as near to each other as the game's", function()
    local pad = { [0x46] = "R_D", [0x08] = "R_R", [0x2E] = "R_U" }
    for _, sign in ipairs({ false, function(vk) return pad[vk], "" end }) do
        for _, lang in ipairs({ "ru", "en" }) do
            local shot = S.open({ lang = lang, depth = 2, hints = HINTS, sign = sign or nil }).frame()
            local keys = shot.of("key")
            eq(#keys, 3)
            for i = 1, 3 do
                local word, last = shot.text(HINTS[4 - i][1]), i < 3 and shot.text(HINTS[3 - i][1])
                near(word.x - keys[i].x1, 7, 0.01, word.text .. ": from its sign")
                if last then near(keys[i].x0 - last.x1, 9, 0.01, word.text .. ": from the last word") end
            end
        end
    end
end)

test("two keys of one word: both signs, or the one the game has for them", function()
    local hints = { { "Выбрать", "up", "down" }, { "Назад", "back" } }
    local shot = S.open({ depth = 2, hints = hints }).frame()
    local keys = shot.of("key")
    eq(keys[3].tag .. " " .. keys[2].tag, "ARROW_U ARROW_D", "the keyboard's")
    eq(keys[3].x1 <= keys[2].x0 and keys[2].x1 < shot.text("Выбрать").x, true, "side by side")
    local pad = { [0x26] = { "POV_U", "Up" }, [0x28] = { "POV_D", "Down" }, [0x08] = { "R_R", "Circle" } }
    keys = S.open({ depth = 2, hints = hints, sign = function(vk) return table.unpack(pad[vk]) end }).frame().of("key")
    eq(#keys, 2); eq(keys[2].tag, "POV_UD", "the gamepad's cross")
end)

test("a key without a sign of the game's has its name", function()
    local shot = S.open({ depth = 2, hints = { { "Назад", "back" } }, sign = function() return nil, "Backspace" end })
        .frame()
    eq(#shot.of("key"), 0)
    eq(shot.text("Backspace").x1 < shot.text("Назад").x, true)
end)

test("what the mouse finds, by the depth", function()
    eq(ids(S.open({ depth = 1 }).frame()):find("root:journal root:settings page:general", 1, true), 1)
    local shot = S.open({ depth = 2 }).frame()
    eq(ids(shot):find("row:"), nil, "the rows beside the list are only looked at")
    S.near_box(shot.by_id["page:meter"], 504, 230, 850, 294, 0.01)
    S.near_box(shot.by_id["root:settings"], 112, 230, 354, 294, 0.01)
    shot = S.open({ depth = 3, page = "numbers", row = "damage_numbers_size" }).frame()
    eq(ids(shot):find("root:"), nil, "inside there is no first column")
    S.near_box(shot.by_id["row:damage_numbers_size"], 211, 214, 1141, 262, 0.01)
    near(shot.by_id["page:meter"].x1, 184, 0.01, "of the sections what is left of them")
    local at = {}
    for i, h in ipairs(shot.hits) do at[h.id] = i end
    eq(at.less > at["row:damage_numbers_size"] and at.more > at.less, true, "the arrows over their row")
end)

test("nothing is found where a column is on its way", function()
    local show = S.open({ depth = 2 })
    show.frame()
    show.wait(4 * FRAME)
    local shot = show.frame({ depth = 3 })
    eq(ids(shot):find("page:"), nil); eq(ids(shot):find("root:"), nil)
end)

-- The dialog ----------------------------------------------------------------------------------------

local ASKED = { depth = 2, hints = HINTS, dialog = { id = "reset", yes = false } }

test("the dialog: the black over all, the plate, a line for each sentence, the answers", function()
    for _, d in ipairs({ { 1920, 1080 }, { 3440, 1440 }, { 1280, 800 } }) do
        local shot = S.open({ display = d, depth = 2, hints = HINTS, dialog = ASKED.dialog }).frame()
        local n
        for i, c in ipairs(shot.calls) do
            if c.fn == "add_rect_filled" and c.raw.x0 == 0 and c.raw.x1 == d[1] then n = i end
        end
        eq(shot.calls[n].raw.y1, d[2], "the whole picture"); eq(shot.calls[n].color, 0xDE000000)
        eq(shot.calls[n + 1].fn, "plate", "the plate over it")
        S.near_box(shot.calls[n + 1], 140, 310, 1780, 770, 0.01)
        eq(shot.calls[n + 2].fn, "glow")
        S.near_box(shot.calls[n + 2], 556.5, 655, 1363.5, 713, 0.01)
        local words = {}
        for i = n + 3, #shot.calls do
            local c = shot.calls[i]
            words[#words + 1] = c.text
            near((c.x + c.x1) / 2, 960, 0.6, c.text .. ": in the middle")
        end
        eq(table.concat(words, "|"), "Сбросить все настройки?|"
            .. "Клавиши и место метра вернутся к настройкам по умолчанию.|"
            .. "Язык и журнал боёв останутся как есть.|Да|Нет")
        near(shot.text("Сбросить все настройки?").middle, 422.5, 0.01)
        near(shot.text("Да").middle, 620, 0.01); near(shot.text("Нет").middle, 684, 0.01)
        eq(shot.text("Да").color, GREY); eq(shot.text("Нет").color, WHITE)
        eq(ids(shot), "yes no", "nothing else for the mouse")
    end
end)

test("both questions fit on the plate in both languages", function()
    for _, lang in ipairs({ "ru", "en" }) do
        for _, id in ipairs({ "reset", "start_over" }) do
            local shot, lines = S.open({ lang = lang, depth = 2, dialog = { id = id } }).frame(), 0
            for _, c in ipairs(shot.calls) do
                if c.size and math.abs(c.size - 26) < 0.01 then
                    lines = lines + 1
                    eq(c.x >= 960 - 641 and c.x1 <= 960 + 641, true, c.text)
                    eq(c.y1 < 588, true, "over the answers: " .. c.text)
                end
            end
            eq(lines, 3, lang .. " " .. id)
        end
    end
end)

test("under a dialog the hints and the light of the row are gone at once", function()
    local show = S.open({ depth = 2, hints = HINTS })
    eq(#show.frame().of("glow"), 1)
    show.wait(FRAME)
    local shot = show.frame({ dialog = ASKED.dialog })
    eq(#shot.of("glow"), 0); eq(shot.text("Назад"), nil)
end)

test("the dialog comes over 6 frames, then its light, at once and at its brightest; it goes over 5", function()
    local show = S.open({ depth = 2, hints = HINTS })
    show.frame()
    show.wait(1)
    show.frame()
    frames(show, 8, { dialog = ASKED.dialog }, function(shot, i)
        local k, what = math.min(1, i / 6), "frame " .. i
        near(only(shot.of("plate")).alpha, k, 1e-6, what)
        near(shot.text("Нет").color >> 24, 0x99 * k, 1, what .. ": the words with it")
        near(shot.text("Сбросить все настройки?").color >> 24, 0x99 * k, 1, what)
        local lit = shot.of("glow")
        eq(#lit, i >= 7 and 1 or 0, what .. ": the light, when all of it is there")
        if i == 7 then near(lit[1].alpha, 0x40 / 255, 1e-6, "its brightest") end
        eq(ids(shot), "yes no", what .. ": it can be answered from the first")
    end)
    frames(show, 6, { dialog = false }, function(shot, i)
        local k, what = 1 - i / 5, "going, frame " .. i
        if k > 0.001 then
            near(only(shot.of("plate")).alpha, k, 1e-6, what)
            near(shot.text("Нет").color >> 24, 0x99 * k, 1, what .. ": the words stay as they were")
        else
            eq(#shot.of("plate"), 0, what)
        end
        near(#shot.of("glow"), 1, 0, what .. ": the row has its light back, the answer none")
        near(shot.of("glow")[1].x0, 500, 0.01, what)
        eq(shot.text("Назад") ~= nil, true, what .. ": the hints too")
        eq(ids(shot):find("yes"), nil, what)
    end)
end)

test("the light flies between the two answers", function()
    local show = S.open({ depth = 2, dialog = { id = "reset", yes = false } })
    near(only(show.frame().of("glow")).y0, 655, 0.01)
    frames(show, 4, { dialog = { id = "reset", yes = true } }, function(shot, i)
        near(only(shot.of("glow")).y0, 655 - 64 * math.min(1, i / 3), 0.01, "frame " .. i)
        eq(shot.text("Да").color, WHITE); eq(shot.text("Нет").color, GREY)
    end)
end)

test("asked again while it goes, it comes anew", function()
    for _, id in ipairs({ "reset", "start_over" }) do
        local show = S.open({ depth = 2 })
        show.frame()
        show.wait(FRAME)
        show.frame({ dialog = ASKED.dialog })
        show.wait(1)
        show.frame()
        show.wait(FRAME)
        show.frame({ dialog = false })
        show.wait(FRAME)
        local shot = show.frame({ dialog = { id = id } })
        near(only(shot.of("plate")).alpha, 1 / 6, 1e-6, id); eq(#shot.of("glow"), 0, id)
    end
end)

test("after a dialog the light is under its row at once, at its brightest, also when the row is another", function()
    for _, row in ipairs({ "hit_numbers", "boss_hp_numbers" }) do
        local show = S.open({ page = "numbers", row = "hit_numbers" })
        show.frame()
        show.wait(1)
        show.frame({ dialog = { id = "reset" } })
        show.wait(1)
        show.frame()
        show.wait(FRAME)
        local lit = only(show.frame({ dialog = false, row = row }).of("glow"))
        near(lit.y0, row == "hit_numbers" and 162 or 258, 0.01, row); near(lit.alpha, 0x40 / 255, 1e-6, row)
    end
end)

-- The journal ---------------------------------------------------------------------------------------

test("the journal gets its model, its place and how far the columns are", function()
    local m, asked = { header = {} }, {}
    with_journal({
        list = function(p, model, at, o)
            asked[#asked + 1] = { "list", model, at.fight, o.slide }
            o.light(500 * p.u, 162 * p.u, 872 * p.u, 234 * p.u)
            return { { "fight:2", 1, 2, 3, 4 } }
        end,
        summary = function(_, model) asked[#asked + 1] = { "summary", model } end,
        fight = function(p, model, at, o)
            asked[#asked + 1] = { "fight", model, at.tab }
            o.light(207 * p.u, 162 * p.u, 900 * p.u, 218 * p.u)
            return { { "sel:1", 5, 6, 7, 8 } }
        end,
    }, function()
        local show = S.open({ root = "journal", depth = 2, fight = 2, journal = m })
        local shot = show.frame()
        eq(asked[1][1] .. " " .. asked[2][1] .. " " .. #asked, "list summary 2", "at rest the list and the summary")
        eq(asked[1][2], m); eq(asked[1][3], 2); eq(asked[1][4], 0); eq(asked[2][2], m)
        eq(shot.hits[#shot.hits].id, "fight:2", "what it says for the mouse")
        S.near_box(only(shot.of("glow")), 500, 162, 872, 234, 0.01)
        asked = {}
        shot = S.open({ root = "journal", depth = 3, fight = 2, tab = "enemies", journal = m }).frame()
        eq(asked[1][1] .. " " .. asked[2][1] .. " " .. #asked, "list fight 2", "inside the list and the fight")
        eq(asked[1][4], 1); eq(asked[2][3], "enemies")
        eq(shot.hits[#shot.hits].id, "sel:1")
        eq(shot.page.hole, nil, "no hole in the journal's page")
    end)
end)

test("the summary goes before the fight comes", function()
    local seen, faded = {}, 1
    local fade = Gfx.fade
    Gfx.fade = function(k) faded = k; fade(k) end
    local ok, err = pcall(with_journal, {
        list = function() seen.list = faded; return {} end,
        summary = function() seen.summary = faded end,
        fight = function() seen.fight = faded; return {} end,
    }, function()
        local show = S.open({ root = "journal", depth = 2 })
        show.frame()
        frames(show, 11, { depth = 3 }, function(_, i)
            local s = i / 11
            eq(seen.list, 1, "the list stays as it is")
            eq(seen.summary ~= nil, s < 0.5, "frame " .. i); eq(seen.fight ~= nil, s > 0.5, "frame " .. i)
            near(seen.summary or seen.fight, math.abs(1 - 2 * s), 1e-6, "frame " .. i)
            eq(faded, 1, "and is taken back")
            seen = {}
        end)
    end)
    Gfx.fade = fade
    if not ok then error(err, 0) end
end)

test("the summary and the fight go with their sheet, clear of the list that melts beside them", function()
    local ctx = F.ctx("ru")
    local m = { list = { [0] = { name = "Вся сессия", outcome = "2 боя", time = "5:55" },
        { name = "Ящер", outcome = "Победа", time = "0:48" }, { name = "Огр", outcome = "Победа", time = "3:51" } },
        header = Journal.header(F.snap, ctx, 1, 2), summary = JournalTabs.summary(F.snap, ctx),
        body = Journal.enemies(F.snap, ctx, 1) }
    local function leftmost(shot, edge)
        local x = math.huge
        for _, c in ipairs(shot.calls) do
            if c.text and c.middle > 150 and c.middle < 980 and c.x0 > edge then x = math.min(x, c.x0) end
        end
        return x
    end
    for _, way in ipairs({ { 2, 3 }, { 3, 2 } }) do
        local show = S.open({ root = "journal", depth = way[1], tab = "enemies", journal = m })
        local rest = { summary = 0, fight = 0 }
        rest.summary = leftmost(S.open({ root = "journal", depth = 2, tab = "enemies", journal = m }).frame(), 864)
        rest.fight = leftmost(S.open({ root = "journal", depth = 3, tab = "enemies", journal = m }).frame(), 184)
        show.frame()
        frames(show, 11, { depth = way[2] }, function(shot, i)
            local s = way[2] == 3 and i / 11 or 1 - i / 11
            local edge, what = 864 - 680 * s, way[2] .. ", frame " .. i
            near(leftmost(shot, edge), s < 0.5 and rest.summary - 680 * s or rest.fight + 680 * (1 - s), 0.05, what)
        end)
    end
end)

test("a journal without a fight is drawn too", function()
    local shot = S.open({ root = "journal", depth = 1, journal = { list = {} } }).frame()
    eq(shot.text("Журнал боёв").color, WHITE)
    shot = S.open({ root = "journal", depth = 1, journal = { list = {}, off = true } }).frame()
    eq(#shot.of("glow"), 1)
end)

-- Errors --------------------------------------------------------------------------------------------

test("an error in a page of the journal leaves only that page out", function()
    for _, bad in ipairs({ "list", "summary", "fight" }) do
        local seen, faded = {}, {}
        local pages, fade = {}, Gfx.fade
        for _, name in ipairs({ "list", "summary", "fight" }) do
            pages[name] = function()
                if name == bad then
                    Gfx.fade(0.3)
                    error("no " .. name)
                end
                seen[name] = true
                faded[#faded + 1] = seen.fade
                return { { "of:" .. name, 1, 2, 3, 4 } }
            end
        end
        with_journal(pages, function()
            Gfx.fade = function(k) seen.fade = k; fade(k) end
            for _, depth in ipairs({ 2, 3 }) do
                local what = bad .. " fails, depth " .. depth
                seen, faded = {}, {}
                local there = depth == 2 and "summary" or "fight"
                local shot = S.open({ root = "journal", depth = depth, broken = true }).frame()
                eq(shot.err, nil, what .. ": the screen stays")
                if bad == "list" or bad == there then
                    eq(shot.page_err:find("no " .. bad, 1, true) ~= nil, true, what .. ": told")
                else
                    eq(shot.page_err, nil, what)
                end
                for _, name in ipairs({ "list", there }) do
                    eq(seen[name] == true, name ~= bad, what .. ": " .. name)
                    eq(shot.by_id["of:" .. name] ~= nil, name ~= bad, what .. ": the mouse on " .. name)
                end
                eq(faded[1] or 1, 1, what .. ": nothing of the failed page's fading is left")
                eq(seen.fade, 1, what .. ": nor at the end")
                eq(#shot.texts(90, 96), 1, what .. ": the title is there")
            end
            Gfx.fade = fade
        end)
    end
end)

test("an error is told, not raised, and leaves nothing behind", function()
    local ScreenDialog = require("DD2DamageMeter/ui/screen_dialog")
    local draw, fade, faded = ScreenDialog.draw, Gfx.fade, nil
    ScreenDialog.draw = function() Gfx.fade(0.3); error("no dialog") end
    Gfx.fade = function(k) faded = k; fade(k) end
    local ok, shot = pcall(function() return S.open({ depth = 2, broken = true }).frame() end)
    ScreenDialog.draw, Gfx.fade = draw, fade
    eq(ok, true, tostring(shot))
    eq(shot.err:find("no dialog", 1, true) ~= nil, true); eq(#shot.hits, 0); eq(faded, 1, "the fade is taken back")
end)

test("a minimized game: nothing to draw on, no error", function()
    local shot = S.open({ display = { 0, 0 } }).frame
    local ok, got = pcall(shot)
    eq(ok, true, tostring(got)); eq(#got.calls, 0); eq(#got.hits, 0); eq(got.page, nil)
end)

T.finish()
