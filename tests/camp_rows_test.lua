package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- A camp meal's numbers in the game's rows: which row each one stands in and in what words (camp_model.lua), and where
-- it is drawn (ui/camp_rows.lua), in both looks and on every display.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local I18n = require("DD2DamageMeter/i18n")
local Model = require("DD2DamageMeter/camp_model")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local Bounds = require("window_bounds")

local FONT_K = 1.2
local DISPLAYS = { { 1280, 720 }, { 1280, 800 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 }, { 3440, 1440 },
    { 3840, 2160 }, { 5120, 1440 } }
-- the window of effects as read in the game, and its rows' middles from its top
local WINDOW = { x = 1000.2, y = 570 }
local MIDDLES = { 70, 118, 166, 214, 262 }

local WORDS = {
    ru = { attack = "Сила", defence = "Защита", stamina = "Выносливость", max_health = "Восстановление" },
    en = { attack = "Strength", defence = "Defense", stamina = "Stamina", max_health = "Recovery" },
    -- longer than any of these, as another language's may be: too long for our word beside the number, and for both
    long = { attack = "Angriffskraft", defence = "Verteidigung", stamina = "Ausdauer",
        max_health = "Wiederherstellungsrate" },
    longest = { attack = "Angriffskraft der ganzen Gruppe", defence = "Verteidigung", stamina = "Ausdauer",
        max_health = "Wiederherstellung der Gesundheit aller Begleiter" },
}
local KEYS = { "attack", "defence", "stamina", "max_health" }

local function set_of(a, d, s, h) return { attack = a, defence = d, stamina = s, max_health = h, cold = 30 } end

-- A Meal as game/camp_screen.lua gives it: the usual set, the one in force, the pluses the game shows.
local function meal(usual, set, pluses, lang, seconds)
    local words = {}
    for i, key in ipairs(KEYS) do
        local word = WORDS[lang or "ru"][key]
        words[key] = pluses[i] > 0 and word .. " " .. string.rep("+", pluses[i]) or word
    end
    return { usual = usual, set = set, seconds = seconds or 1440, words = words }
end
local ROTTEN = { set_of(2, 2, 0, 0), { 1, 1, 0, 0 } }
local STEAK = { set_of(10, 10, 10, 0), { 4, 4, 4, 0 } }
local NECK = { set_of(10, 10, 10, 10), { 4, 4, 4, 4 } }
local AGED = { set_of(15, 15, 15, 15), { 5, 5, 5, 5 } }
local HARE = { set_of(5, 5, 5, 0), { 3, 3, 3, 0 } }

local function usually(of, lang) return meal(of[1], of[1], of[2], lang) end

-- "row: left | right" of each, the game's text in brackets.
local function told(m)
    local out = {}
    for _, r in ipairs(Model.rows(m)) do
        out[#out + 1] = r.at .. ": " .. (r.name or r.game and "[" .. r.game .. "]" or "?") .. " | " .. r.value
    end
    return table.concat(out, "\n")
end

test("each number beside the game's word, the length in the fifth row, whatever the meal has", function()
    I18n.set("ru")
    eq(told(usually(ROTTEN)), "1: [Сила +] | +2%\n2: [Защита +] | +2%\n5: Длительность | 24 мин", "rotten")
    eq(told(usually(STEAK)), "1: [Сила ++++] | +10%\n2: [Защита ++++] | +10%\n3: [Выносливость ++++] | расход -10%\n"
        .. "5: Длительность | 24 мин", "28")
    eq(told(usually(NECK)), "1: [Сила ++++] | +10%\n2: [Защита ++++] | +10%\n3: [Выносливость ++++] | расход -10%\n"
        .. "4: [Восстановление ++++] | потеря -10%\n5: Длительность | 24 мин", "26")
    eq(told(usually(AGED)), "1: [Сила +++++] | +15%\n2: [Защита +++++] | +15%\n3: [Выносливость +++++] | расход -15%\n"
        .. "4: [Восстановление +++++] | потеря -15%\n5: Длительность | 24 мин", "29")
    I18n.set("en")
    eq(told(usually(AGED, "en")), "1: [Strength +++++] | +15%\n2: [Defense +++++] | +15%\n"
        .. "3: [Stamina +++++] | use -15%\n4: [Recovery +++++] | loss gauge -15%\n5: Duration | 24 min",
        "29 in English")
    I18n.set("ru")
end)

test("with an Orienteer the numbers in force; one the game has no row for takes the first free row with its word",
    function()
    I18n.set("ru")
    eq(told(meal(AGED[1], set_of(20, 20, 20, 20), AGED[2])), "1: [Сила +++++] | +20%\n2: [Защита +++++] | +20%\n"
        .. "3: [Выносливость +++++] | расход -20%\n4: [Восстановление +++++] | потеря -20%\n"
        .. "5: Длительность | 24 мин", "29")
    eq(told(meal(HARE[1], set_of(10, 10, 10, 10), HARE[2])), "1: [Сила +++] | +10%\n2: [Защита +++] | +10%\n"
        .. "3: [Выносливость +++] | расход -10%\n4: Восстановление | потеря -10%\n5: Длительность | 24 мин", "729")
    local m = meal(HARE[1], set_of(10, 10, 10, 10), HARE[2])
    m.words.max_health = nil
    eq(told(m):find("4:", 1, true), nil, "no number without a word at its left")
end)

test("what cannot be told is left out: the party, the length, a word", function()
    I18n.set("ru")
    local m = usually(AGED)
    m.set = nil
    eq(told(m), "5: Длительность | 24 мин", "the party unknown: no numbers")
    m = usually(ROTTEN)
    m.seconds = nil
    eq(told(m), "1: [Сила +] | +2%\n2: [Защита +] | +2%", "the length unknown")
    m = usually(ROTTEN)
    m.words = {}
    eq(told(m), "1: ? | +2%\n2: ? | +2%\n5: Длительность | 24 мин", "the game's words unknown: the numbers alone")
    eq(told(meal(ROTTEN[1], ROTTEN[1], ROTTEN[2], "ru", 1728.0001)):match("5: .*"), "5: Длительность | 28 мин 48 с",
        "with the augment")
end)

-- What the player sees, in GUI units from the window's left end and top: { text, x0, x1, middle, color, size }.
local function drawn(look, d, rows, anchor)
    ui.reset()
    HiddenStatsUI.reset()
    ui.display = { x = d[1], y = d[2] }
    local rec = look == "native" and require("stubs/native").install() or nil
    if rec then rec.width = Bounds.width end
    local ok, err = pcall(function()
        local e = HiddenStatsUI.draw_camp(rows, anchor)
        if e then error(e) end
    end)
    local u, left, top = d[2] / 1080, anchor.x * d[1] / 1920, anchor.y * d[2] / 1080
    local out = { others = 0, u = u }
    for _, c in ipairs(rec and rec.calls or ui.calls) do
        if c.fn == "text" then
            local x0, _, x1 = Bounds.box(c)
            out[#out + 1] = { text = c.text, x0 = (x0 - left) / u, x1 = (x1 - left) / u, color = c.color,
                middle = (c.y + c.px * 0.485 - top) / u, size = c.px * FONT_K / u, style = c.style }
        elseif c.fn == "add_text" then
            if c.col == EnemyPlate.COLORS.name then
                local w = utf8.len(c.text) * ui.char_w * c.px / 14
                out[#out + 1] = { text = c.text, x0 = (c.x - left) / u, x1 = (c.x + w - left) / u, color = c.col,
                    middle = (c.y + c.px / 2 - top) / u, size = c.px * FONT_K / u, layer = c.layer }
            end
        elseif c.fn and c.fn:find("^add_") or rec then
            out.others = out.others + 1
        end
    end
    if rec then rec.remove() end
    if not ok then error(err, 0) end
    eq(ui.balanced(), true, "stacks balanced")
    return out
end

local function each(fn)
    for _, look in ipairs({ "native", "imgui" }) do
        for _, d in ipairs(DISPLAYS) do
            for _, lang in ipairs({ "ru", "en" }) do
                I18n.set(lang)
                fn(look, d, lang, look .. " " .. lang .. " " .. d[1] .. "x" .. d[2] .. ": ")
            end
        end
    end
    I18n.set("ru")
end

test("in the middle of the game's rows, right-aligned as far from the right upright as its words are from the left one",
    function()
    each(function(look, d, lang, what)
        for _, of in ipairs({ ROTTEN, STEAK, NECK, AGED }) do
            local rows = Model.rows(usually(of, lang))
            local p = drawn(look, d, rows, WINDOW)
            -- places of the old look are whole pixels
            local near_to = look == "native" and 1e-6 or 0.51 / p.u
            eq(#p, #rows + 1, what .. "one text a row and the length's word"); eq(p.others, 0, what .. "nothing else")
            local i = 1
            for _, r in ipairs(rows) do
                if r.name then
                    eq(p[i].text, r.name, what .. "our word")
                    near(p[i].x0, 26, near_to, what .. "where the game's begin")
                    i = i + 1
                end
                local c = p[i]
                eq(c.text, r.value, what .. "whole in the languages the mod has")
                near(c.x1, 492, near_to, what .. "its right end")
                near(c.middle, MIDDLES[r.at], near_to, what .. "row " .. r.at)
                near(c.size, 24, 1e-6, what .. "as large as the game's words")
                if look == "native" then
                    eq(c.color, 0x66B6D6EC, what .. "their colour"); eq(c.style, "menu", what .. "their letters")
                    if r.game then
                        local ends = 26 + Bounds.width(r.game, 24 / FONT_K)
                        eq(c.x0 - ends >= 12, true, what .. "clear of «" .. r.game .. "»: " .. c.x0 - ends)
                    end
                else
                    eq(c.layer, "background", what .. "under the windows")
                end
                i = i + 1
            end
        end
    end)
end)

test("it goes with the window wherever that is", function()
    local rows = Model.rows(usually(AGED))
    for _, look in ipairs({ "native", "imgui" }) do
        local p = drawn(look, { 3440, 1440 }, rows, { x = 700.5, y = 400 })
        near(p[1].x1, 492, 0.5, look .. " right"); near(p[1].middle, 70, 0.5, look .. " first row")
        eq(HiddenStatsUI.draw_camp(rows, nil), nil, "no place: nothing")
        eq(HiddenStatsUI.draw_camp({}, WINDOW), nil, "no rows: nothing")
    end
end)

-- What is drawn in each of the window's rows, "+15% | - | use -15%...", nothing of it nearer than 12 units to the
-- game's text at its left (in the old look that is taken for 1.15 times as wide as the mod's own).
local function by_rows(look, d, rows, what)
    local p = drawn(look, d, rows, WINDOW)
    local out, texts = { "-", "-", "-", "-", "-" }, {}
    for _, r in ipairs(rows) do texts[r.at] = r.game end
    for _, c in ipairs(p) do
        for at, middle in ipairs(MIDDLES) do
            if math.abs(c.middle - middle) < 1 then
                out[at] = (out[at] ~= "-" and out[at] .. " " or "") .. c.text
                local s = texts[at]
                local wide = s and (look == "native" and Bounds.width(s, 24 / FONT_K)
                    or utf8.len(s) * ui.char_w * 24 / 14 * 1.15) or 0
                eq(s == nil or c.x0 - 26 - wide >= 12 - 1 / p.u, true, what .. c.text .. " is clear of «"
                    .. tostring(s) .. "»: " .. c.x0 - 26 - wide)
            end
        end
    end
    return table.concat(out, " | ")
end

test("beside a long word of another language the number stands alone, beside one longer still there is none",
    function()
    I18n.set("en")
    for _, look in ipairs({ "native", "imgui" }) do
        for _, d in ipairs(DISPLAYS) do
            local what = look .. " " .. d[1] .. "x" .. d[2] .. ": "
            eq(by_rows(look, d, Model.rows(usually(AGED, "long")), what),
                "+15% | +15% | use -15% | -15% | Duration 24 min", what .. "no room for «loss»")
            eq(by_rows(look, d, Model.rows(usually(AGED, "longest")), what),
                "- | +15% | use -15% | - | Duration 24 min", what .. "no room for a number")
            eq(by_rows(look, d, Model.rows(meal(HARE[1], set_of(10, 10, 10, 10), HARE[2], "longest")), what),
                "- | +10% | use -10% | - | Duration 24 min", what .. "nor is our own word there without its number")
            local m = usually(AGED)
            m.words = {}
            eq(by_rows(look, d, Model.rows(m), what), "+15% | +15% | -15% | -15% | Duration 24 min",
                what .. "the words not known: the numbers alone")
        end
    end
    -- the least room: 12 units
    local width = Bounds.width("loss gauge -15%", 24 / FONT_K)
    local free = 492 - 26 - width - 12
    local dots = math.floor(free / Bounds.width("i", 24 / FONT_K))
    for more, want in pairs({ [0] = "loss gauge -15%", [1] = "-15%" }) do
        local rows = { { at = 4, value = "loss gauge -15%", bare = "-15%", game = string.rep("i", dots + more) } }
        eq(drawn("native", { 1920, 1080 }, rows, WINDOW)[1].text, want, "a letter more: " .. more)
    end
    dots = math.floor((492 - 26 - Bounds.width("+15%", 24 / FONT_K) - 12) / Bounds.width("i", 24 / FONT_K))
    for more, want in pairs({ [0] = 1, [1] = 0 }) do
        local rows = { { at = 1, value = "+15%", game = string.rep("i", dots + more) } }
        eq(#drawn("native", { 1920, 1080 }, rows, WINDOW), want, "a number without a shorter form, more: " .. more)
    end
    I18n.set("ru")
end)

T.finish()
