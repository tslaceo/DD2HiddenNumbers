package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The same picture on every display: what the meter, the journal, the settings window, the line of the keys while the
-- meter is moved and the numbers and signs by the game's bars draw on each is held against what they draw on
-- 1920 x 1080, in both looks, both languages, at the default size and at the largest.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local View = require("DD2DamageMeter/view")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")
local JournalUI = require("DD2DamageMeter/ui/journal")
local SettingsUI = require("DD2DamageMeter/ui/settings_window")
local MoveHints = require("DD2DamageMeter/ui/move_hints")
local ExampleFight = require("DD2DamageMeter/example_fight")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local Bounds = require("window_bounds")
local F = require("journal_fixture")

local MODULES = { Overlay, JournalUI, SettingsUI, MoveHints, EnemyBars, PlayerNumbers, BuildupBars, EnemyPlate,
    HiddenStatsUI, BossSigns, MealTimeUI }

-- { width, height, what the sizes are drawn times }
local FULL_HD = { 1920, 1080, 1 }
local DISPLAYS = { { 1280, 720, 2 / 3 }, { 1280, 800, 2 / 3 }, { 1600, 900, 5 / 6 }, FULL_HD, { 1920, 1200, 1 },
    { 2560, 1440, 4 / 3 }, { 3440, 1440, 4 / 3 }, { 3840, 2160, 2 }, { 5120, 1440, 4 / 3 } }

local function rows(kind, names, first)
    local out = {}
    for i, name in ipairs(names) do
        out[i] = { key = kind .. i, name = name, kind = kind, job = kind == "pawn" and i or nil, shade = 1,
            order = kind == "pawn" and i or nil, value = i == 1 and first or "8 604", fill = 1 / i, per_sec = "139/s",
            share = "34%" }
    end
    return out
end

local PARTY = { "Guts", "Torinald", "Alexandrina-Marie", "Yves" }

local function meter(fields)
    fields.history_index, fields.history_count = 2, 5
    return function(s) return Overlay.draw(fields, s) end
end

local function meter_cases()
    local t = i18n.t
    local live = {
        header = { title = "Norgan", hp_text = "31 200 / 80 000", time = "5:18" },
        damage = { title = t("damage_to_enemies"), total = "130 642", per_sec = "410/s",
            rows = rows("pawn", PARTY, "52 898") },
        taken = { title = t("damage_to_party"), total = "6 844",
            rows = { { label = "Norgan → Guts", value = "3 817", fill = 1 } } },
    }
    local summary = {
        title = t("victory"), time = "5:18",
        enemies = { { name = "Chimera", hp = "80 000 HP", hp_short = "80 000", status = "3:48", killed = true } },
        damage = { title = t("dealt"), total = "103 428", rows = rows("pawn", PARTY, "44 463") },
        heal = { title = t("healed"), total = "8 243", rows = rows("pawn", { "Guts" }, "7 012") },
        armor = { { label = t("absorbed_enemies"), value = "≈ 68 640", share = "88%" } },
    }
    -- the lines without bars of a fight with 36 enemies of 14 kinds, some with longer names than any of the game's
    local crowd = View.summary(F.crowd(), F.crowd_ctx(i18n.lang()))
    crowd.damage, crowd.allies, crowd.heal = nil, nil, nil
    local skills = {}
    for i = 1, 8 do
        skills[i] = { label = "Wild Fury " .. i, hits = "45", total = "43 798", max = "5 100", share = "17%",
            perfect = "7" }
    end
    local details = { key = "pawn4", name = "Yves", kind = "pawn", order = 4, job = 4, shade = 1, rows = skills,
        extra = { { label = t("details_full_damage"), value = "55 000" },
            { label = t("details_armor_saved"), value = "≈ 1 032", share = "88%" } } }
    return {
        { "meter", meter({ mode = "live", live = live }) },
        { "summary", meter({ mode = "summary", summary = summary }) },
        { "a crowd's summary", meter({ mode = "summary", summary = crowd }) },
        { "details", meter({ mode = "summary", summary = summary, details = details }) },
    }
end

-- The settings window: each page beside its rows, then its rows with a row in the middle chosen; and on the way between
-- the two, frame after frame.
local function settings_window(s, picture)
    local clock, now = Gfx.clock, 0
    Gfx.clock = function() return now end
    local ok, err = pcall(function()
        for _, g in ipairs(SettingsView.GROUPS) do
            local motion = {}
            local at = { page = g.id, rows = { [g.id] = g.keys[#g.keys // 2 + 1] } }
            local function frame()
                local page, row, col = SettingsView.place(s, at)
                picture.clear()
                local _, e = SettingsUI.draw({ model = SettingsView.build(s, i18n), page = page, row = row, col = col,
                    inside = at.inside, motion = motion, sure = "reset",
                    sign = function(vk) return vk == 0x77 and "F8" or nil, "k" .. vk end }, s)
                if e then error(e) end
                picture.take()
            end
            frame()
            at.inside = true
            for _ = 1, 4 do
                frame()
                now = now + 3 / 60
            end
        end
    end)
    Gfx.clock = clock
    if not ok then error(err) end
end

-- The meter moved by hand, with its example and the line of the keys: in each corner of the display and in the middle
-- of its sides, as far as all of it is seen there; with the signs of the keyboard and of the gamepad.
local WAYS = { [0x25] = "POV_L", [0x26] = "POV_U", [0x27] = "POV_R", [0x28] = "POV_D", [0x0D] = "R_D", [0x08] = "R_R" }
local KEYS = { [0x25] = "ARROW_L", [0x26] = "ARROW_U", [0x27] = "ARROW_R", [0x28] = "ARROW_D", [0x0D] = "ENTER_L",
    [0x08] = "BACK" }

local STANDS = { { 0, 0 }, { 0.5, 0 }, { 1, 0 }, { 0, 0.5 }, { 1, 0.5 }, { 0, 1 }, { 0.5, 1 }, { 1, 1 } }

local function moving(s, picture)
    local party = {}
    for i, name in ipairs(PARTY) do
        party[i] = { key = i, name = name, kind = i == 1 and "player" or "pawn", job = i, order = i - 1 }
    end
    local live = ExampleFight.model(party, nil, { i18n = i18n })
    local function meter_at(x, y)
        local _, e = Overlay.draw({ mode = "live", live = live, fight = "example", at = { x = x, y = y } }, s)
        if e then error(e) end
    end
    for _, signs in ipairs({ KEYS, WAYS }) do
        for _, corner in ipairs(STANDS) do
            meter_at(0, 0)
            local left, right, down = Overlay.extent()
            local x = math.ceil(left + corner[1] * math.max(0, math.floor(ui.display.x - right) - left))
            local y = math.floor(corner[2] * math.max(0, ui.display.y - down))
            for n = 1, 2 do -- the line knows how wide it is once it was drawn
                picture.clear()
                meter_at(x, y)
                local _, e = MoveHints.draw({ sign = function(vk) return signs[vk], "key " .. vk end,
                    meter = { x - left, y, x + right, y + down } }, s)
                if e then error(e) end
                if n == 2 then picture.take() end
            end
        end
    end
end

local function window_cases(lang)
    local list = {}
    local ctx = F.ctx(lang)
    for _, tab in ipairs(Journal.TABS) do
        local build = tab == "enemies" and Journal.enemies or JournalTabs[tab]
        local state = { tab = tab, header = Journal.header(F.snap, ctx, 2, 32), body = build(F.snap, ctx, 1),
            sign = function(vk) return vk == 0x76 and "F7" or nil, string.format("%02X", vk) end }
        list[#list + 1] = { "journal " .. tab, function(s) return JournalUI.draw(state, s) end }
    end
    local total = F.crowd_session(9, 6)
    local names = F.crowd_ctx(lang)
    local whole = { tab = "summary", header = JournalTabs.session_header(total, names),
        body = JournalTabs.session(total, names), session = { sure = false },
        sign = function(vk) return vk == 0x76 and "F7" or nil, string.format("%02X", vk) end }
    list[#list + 1] = { "journal session", function(s) return JournalUI.draw(whole, s) end }
    list[#list + 1] = { "settings window", pages = settings_window }
    list[#list + 1] = { "moving the meter", pages = moving }
    return list
end

-- The game's bars as it gives them on a 16:9 display.
local BOSS = { x = 564, y = 109.5, width = 776, hp = 273575, full = 288000 }
local HEADS = { { x = 700, y = 420, hp = 12340, full = 18000 }, { x = 1200, y = 600, hp = 900, full = 90000 } }
local HUD = { hp = { x = 570, y = 1010, width = 780, height = 7 },
    sp = { x = 570, y = 1026.6, width = 780, height = 6 } }
local VITALS = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }
local SIGNS = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = { "Thunder" },
    status = { id = 3, name = "Faint", share = 0.82 } }

-- The time of the player's meal beside his numbers, with `n` of the game's signs over his HP bar, which stands in the
-- middle of any display: its places across are squeezed by a wide one.
local function meal_case(n, choice, left)
    return { string.format("%d signs, a meal's %s, %d s", n, choice, left), function(s)
        local squeeze = (1920 / 1080) / (ui.display.x / ui.display.y)
        local x = 960 - 390 * squeeze
        local bars = { hp = { x = x, y = 1010, width = 780, height = 7 },
            sp = { x = x, y = 1026.6, width = 780, height = 6 } }
        s.values.meal_time = choice
        local first, last = { x = 960 - (n - 1) * 12 * squeeze, y = 996 }, { x = 960 + (n - 1) * 12 * squeeze, y = 996 }
        local err = PlayerNumbers.draw(bars, VITALS, s, last)
        return nil, err or MealTimeUI.draw({ left = left, gone = 1 - left / 1440, picture = 1009 }, first, bars,
            PlayerNumbers.box(), s)
    end, roomy = true } -- smaller for want of room, as the weapon's stats below
end

local function scene_cases()
    return {
        meal_case(1, "picture", 1080), meal_case(5, "both", 1080), meal_case(20, "both", 42),
        meal_case(20, "number", 1080),
        { "enemy numbers", function(s) return nil, EnemyBars.draw(HEADS, s) end },
        { "boss numbers", function(s) return nil, EnemyBars.draw_boss(BOSS, s) end },
        { "player numbers", function(s) return nil, PlayerNumbers.draw(HUD, VITALS, s) end, roomy = true },
        { "buildup bars", function(s)
            return nil, BuildupBars.draw(BOSS, { { id = 3, name = "Faint", value = 313, max = 1000 } }, s)
        end },
        { "hidden stats", function(s)
            local rows = { { name = "Damage", value = "+50%" }, { text = "Lich, Dragon, Skeleton, Drake" } }
            return nil, HiddenStatsUI.draw({ rows = rows }, { x = 1212, y = 423, width = 470 }, s)
        end, by_height = "native" }, -- there a part of the game's own block
        { "hidden stats of a weapon", function(s)
            local rows = { { name = "Strength per hit", value = "now +21" },
                { name = "Per combo at most", value = "now +420" } }
            return nil, HiddenStatsUI.draw({ rows = rows }, { x = 1212, y = 888, width = 480, bottom = 974,
                section = { x = 1193.7, y = 888, line = { x = 1199.6, w = 520 } } }, s)
        end, by_height = "native", roomy = true }, -- drawn smaller for want of room, less so on a higher display
        -- in the game's own rows, in both looks
        { "campfire", function()
            return nil, HiddenStatsUI.draw_camp({ { at = 1, value = "+15%", game = "Strength +++++" },
                { at = 3, value = "use -15%", bare = "-15%", game = "Stamina +++++" },
                { at = 4, value = "loss gauge -15%", bare = "-15%", name = "Recovery" },
                { at = 5, name = "Duration", value = "28 min 48 s" } }, { x = 1000.2, y = 570 })
        end, by_height = true },
        -- sized by the display's height alone, as the game's own bar above them
        { "boss signs", function(s) return nil, BossSigns.draw(SIGNS, BOSS, s) end, by_height = true },
    }
end

-- What was drawn: texts = { { text, px, x0, y0, x1, y1 } }, a list a page, and `far`: how far right and down anything
-- reached (0..1 of the display), `near`: how far left and up.
local function picture(rec, d)
    local p = { pages = {}, right = 0, bottom = 0, left = 1, top = 1 }
    local function reach(x0, y0, x1, y1)
        p.left, p.top = math.min(p.left, x0 / d[1]), math.min(p.top, y0 / d[2])
        p.right, p.bottom = math.max(p.right, x1 / d[1]), math.max(p.bottom, y1 / d[2])
    end
    function p.clear()
        ui.clear_calls()
        if rec then rec.clear() end
    end
    function p.take()
        local texts = {}
        for _, c in ipairs(rec and rec.calls or ui.calls) do
            if c.text ~= nil and c.px ~= nil then
                local w = rec and rec.width(c.text, c.px) or utf8.len(c.text) * ui.char_w * c.px / 14
                texts[#texts + 1] = { text = c.text, px = c.px, x0 = c.x, y0 = c.y, x1 = c.x + w, y1 = c.y + c.px }
                reach(c.x, c.y, c.x + w, c.y + c.px)
            elseif rec and c.fn ~= "back" and c.fn ~= "rule" then -- their soft ends may leave it
                reach(Bounds.box(c))
            elseif not rec and c.x0 then
                reach(c.x0, c.y0, c.x1, c.y1)
            end
        end
        p.pages[#p.pages + 1] = texts
    end
    return p
end

local function settings_for(look, scale)
    local saved = { renderer = look, scale = scale, scale_by_display = true }
    local s = Settings.load({ read = function() return saved end, write = function() end })
    s:follow_display((Gfx.factor()))
    return s
end

-- The picture of one case on one display.
local function look_at(case, look, d, scale)
    ui.reset()
    ui.display = { x = d[1], y = d[2] }
    for _, M in ipairs(MODULES) do M.reset() end
    local rec = look == "native" and Native.install() or nil
    if rec then rec.width = Bounds.width end
    local p, s = picture(rec, d), settings_for(look, scale)
    local ok, err = pcall(function()
        if case.pages then return case.pages(s, p) end
        p.clear()
        local _, e = case[2](s)
        if e then error(e) end
        p.take()
    end)
    if rec then rec.remove() end
    if not ok then error(case[1] .. ": " .. tostring(err)) end
    return p
end

-- Each case in each look, language and size on each display: fn(where, case, base, picture, display, look), `base` the
-- picture on 1920 x 1080. Drawn once for all the tests.
local drawn
local function draw_all(fn)
    for _, look in ipairs({ "native", "imgui" }) do
        for _, lang in ipairs({ "en", "ru" }) do
            i18n.set(lang)
            local cases = meter_cases()
            table.move(window_cases(lang), 1, 20, #cases + 1, cases)
            table.move(scene_cases(), 1, 20, #cases + 1, cases)
            for _, scale in ipairs({ 1, 2 }) do
                for _, case in ipairs(cases) do
                    local base = look_at(case, look, FULL_HD, scale)
                    for _, d in ipairs(DISPLAYS) do
                        fn(string.format("%s %s %s x%d on %dx%d", case[1], look, lang, scale, d[1], d[2]), case, base,
                            look_at(case, look, d, scale), d, look)
                    end
                end
            end
        end
    end
end

local function each(fn)
    if drawn == nil then
        drawn = {}
        draw_all(function(...) drawn[#drawn + 1] = table.pack(...) end)
    end
    for _, r in ipairs(drawn) do fn(table.unpack(r, 1, r.n)) end
end

local function first_of(list)
    return #list .. ": " .. table.concat(list, "\n", 1, math.min(#list, 12))
end

test("a text is as high on every display, against the display's height or, where it is narrower, its width", function()
    local wrong, n = {}, 0
    each(function(where, case, base, p, d, look)
        local sizes = {}
        for _, page in ipairs(base.pages) do
            for _, t in ipairs(page) do
                sizes[t.text] = sizes[t.text] or {}
                sizes[t.text][#sizes[t.text] + 1] = t.px
            end
        end
        local by_height = case.by_height == true or case.by_height == look
        local f = by_height and d[2] / 1080 or d[3]
        for _, page in ipairs(p.pages) do
            for _, t in ipairs(page) do
                local same = sizes[t.text] == nil
                for _, px in ipairs(sizes[t.text] or {}) do
                    same = same or math.abs(t.px / f - px) < 1e-6
                        or case.roomy and d[2] / d[1] > 1080 / 1920 and t.px / f > px
                end
                n = n + 1
                if not same then wrong[#wrong + 1] = string.format("%s: «%s» %.2f px", where, t.text, t.px) end
            end
        end
    end)
    eq(n > 10000, true, "texts looked at: " .. n)
    eq(#wrong, 0, first_of(wrong))
end)

test("everything stays on the display", function()
    local out = {}
    each(function(where, _, base, p)
        eq(base.right <= 1 and base.bottom <= 1, true, "it fits on 1920x1080: " .. where)
        if p.left < 0 or p.top < 0 or p.right > 1 or p.bottom > 1 then
            out[#out + 1] = string.format("%s: %.3f %.3f %.3f %.3f", where, p.left, p.top, p.right, p.bottom)
        end
    end)
    eq(#out, 0, first_of(out))
end)

test("no text lies over another", function()
    local over = {}
    each(function(where, _, _, p)
        for _, page in ipairs(p.pages) do
            table.sort(page, function(a, b) return a.y0 < b.y0 end)
            for i, a in ipairs(page) do
                for j = i + 1, #page do
                    local b = page[j]
                    if b.y0 >= a.y1 - 1.01 then break end -- places are whole pixels
                    if a.text ~= b.text and a.x0 < b.x1 - 1.01 and b.x0 < a.x1 - 1.01 then
                        over[#over + 1] = string.format("%s: «%s» and «%s»", where, a.text, b.text)
                    end
                end
            end
        end
    end)
    eq(#over, 0, first_of(over))
end)

test("no text is cut that is whole on 1920 x 1080", function()
    local cut = {}
    local function mark(text) return text:match("^(.*)%.%.$") or text:match("^(.*)…$") end
    each(function(where, _, base, p)
        local cut_there = {}
        for _, page in ipairs(base.pages) do
            for _, t in ipairs(page) do
                local kept = mark(t.text)
                if kept then cut_there[#cut_there + 1] = kept end
            end
        end
        for _, page in ipairs(p.pages) do
            for _, t in ipairs(page) do
                local kept = mark(t.text)
                local fine = not kept
                for _, k in ipairs(cut_there) do fine = fine or kept:sub(1, 6) == k:sub(1, 6) end
                if not fine then cut[#cut + 1] = where .. ": " .. t.text end
            end
        end
    end)
    eq(#cut, 0, first_of(cut))
end)

-- The statuses with the longest names, as a sign's word, a buildup row and a line of the plate.
local LONG = { "VirulentPoison", "Freeze", "FireSpread", "WetElectric" }

test("the longest names of statuses stay in their room by the boss's bar, on every display", function()
    local wrong, looked = {}, 0
    local function check(where, texts, left, right)
        for i, a in ipairs(texts) do
            looked = looked + 1
            if a.x0 < left - 1 or a.x1 > right + 1 then
                wrong[#wrong + 1] = string.format("%s: «%s» %.0f..%.0f of %.0f..%.0f", where, a.text, a.x0, a.x1,
                    left, right)
            end
            if a.text:find("…", 1, true) and not where:find(" x2 ", 1, true) then
                wrong[#wrong + 1] = string.format("%s: «%s» cut at the default size", where, a.text)
            end
            for j = i + 1, #texts do
                local b = texts[j]
                local same_line = b.y0 < a.y1 - 1.01 and a.y0 < b.y1 - 1.01
                if a.text ~= b.text and same_line and a.x0 < b.x1 - 1.01 and b.x0 < a.x1 - 1.01 then
                    wrong[#wrong + 1] = string.format("%s: «%s» over «%s»", where, a.text, b.text)
                end
            end
        end
    end
    -- the places of the texts, and where the gauge at the bar's right end begins
    local function drawn_by(look, d, scale, words_only, draw)
        ui.reset()
        ui.display = { x = d[1], y = d[2] }
        for _, M in ipairs(MODULES) do M.reset() end
        local rec = look == "native" and Native.install() or nil
        if rec then
            rec.width = Bounds.width
            if words_only then setmetatable(rec.icons, { __index = function() return false end }) end
        end
        local p = picture(rec, d)
        p.clear()
        local ok, err = pcall(draw, settings_for(look, scale))
        p.take()
        local gauge
        for _, c in ipairs(rec and rec.calls_of("gauge") or ui.calls_of("add_rect_filled")) do
            gauge = math.min(gauge or math.huge, c.x or c.x0)
        end
        if rec then rec.remove() end
        eq(ok and err, nil, "drawn")
        return p.pages[1], gauge
    end
    for _, look in ipairs({ "native", "imgui" }) do
        for _, lang in ipairs({ "en", "ru" }) do
            i18n.set(lang)
            for _, d in ipairs(DISPLAYS) do
                local left, right = EnemyBars.boss_left(BOSS, d[1], d[2]), EnemyBars.boss_anchor(BOSS, d[1], d[2])
                for _, name in ipairs(LONG) do
                    local where = string.format("%s %s %s %dx%d", name, look, lang, d[1], d[2])
                    local signs = { place = SIGNS.place, weak = SIGNS.weak, resist = SIGNS.resist,
                        status = { id = 7, name = name, share = 0.5 } }
                    local building = { id = 7, name = name, value = 11800, max = 15000, hits = 17, resistance = 0.5,
                        immunity = 2 }
                    local active = { id = 7, name = name, active = true, remain = 12, duration = 20, at = 1 }
                    local plate = { boss = { chara_id = 2501, name = "Norgan", count = 1, types = {}, parts = {},
                        part_rows = {}, immune = LONG }, rows = {}, more = 0 }
                    for _, words_only in ipairs({ false, true }) do
                        local texts, gauge = drawn_by(look, d, 1, words_only, function(s)
                            return BossSigns.draw(signs, BOSS, s)
                        end)
                        check("signs " .. where, texts, left, gauge)
                    end
                    for _, scale in ipairs({ 1, 2 }) do
                        check("buildup x" .. scale .. " " .. where, drawn_by(look, d, scale, false, function(s)
                            return BuildupBars.draw(BOSS, { building, active }, s, 1)
                        end), left, right)
                        check("plate x" .. scale .. " " .. where, drawn_by(look, d, scale, false, function(s)
                            return EnemyPlate.draw(plate, s, BOSS, 1)
                        end), 0, left)
                    end
                end
            end
        end
    end
    eq(looked > 5000, true, "texts looked at: " .. looked)
    eq(#wrong, 0, first_of(wrong))
end)

test("the sizes follow a display that changes while the game runs, at the next frame", function()
    for _, look in ipairs({ "native", "imgui" }) do
        i18n.set("en")
        local cases = meter_cases()
        table.move(window_cases("en"), 1, 20, #cases + 1, cases)
        table.move(scene_cases(), 1, 20, #cases + 1, cases)
        for _, case in ipairs(cases) do
            if not case.pages then
                ui.reset()
                for _, M in ipairs(MODULES) do M.reset() end
                local rec = look == "native" and Native.install() or nil
                local s = settings_for(look, 1)
                local function size(w, h)
                    ui.display = { x = w, y = h }
                    ui.clear_calls()
                    if rec then rec.clear() end
                    case[2](s)
                    for _, c in ipairs(rec and rec.calls or ui.calls) do
                        if c.text and c.px then return c.px end
                    end
                end
                local small, large, small_again = size(1920, 1080), size(3840, 2160), size(1920, 1080)
                if rec then rec.remove() end
                near(large, 2 * small, 1e-9, case[1] .. " " .. look)
                near(small_again, small, 1e-9, case[1] .. " " .. look .. " back")
            end
        end
    end
end)

T.finish()
