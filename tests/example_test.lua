package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The live example beside the settings (ui/example.lua): which one each row has, that nothing of it is outside of its
-- box, that rows are whole or not there, that the block in question is seen, its size, and an error of its own.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui")
ui.install()
local S = require("screen_fixture")
local every_part = require("every_part")
local Bounds = require("window_bounds")
local Example = require("DD2DamageMeter/ui/example")
local ExampleFight = require("DD2DamageMeter/example_fight")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Skin = require("DD2DamageMeter/native/skin")
local Overlay = require("DD2DamageMeter/ui/overlay")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local SettingsView = require("DD2DamageMeter/settings_view")
local i18n = require("DD2DamageMeter/i18n")

local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 }, { 1280, 800 },
    { 1024, 768 }, { 1280, 960 }, { 1280, 1024 } }
local LARGE = { DISPLAYS[2], DISPLAYS[3], DISPLAYS[4], DISPLAYS[5] } -- those of 1920 x 1080 and more

-- What a call covers, in pixels: Bounds.box, for a number as for a text, for the backing with the soft edge around it,
-- for a line across with the height it has when it is asked for none. u: pixels of a unit of the display's height.
local function box_of(c, u)
    if c.fn == "number" then
        local middle, size = c.y + c.px * 0.485, c.px * 1.2
        return c.x, middle - 0.47 * size, c.x + Gfx.number_width(c.text, c.px, c.style), middle + 0.55 * size
    end
    if c.fn == "rule" then
        local h = c.h or Skin.RULE.h * u
        return c.x0, c.y - h / 2, c.x1, c.y + h / 2
    end
    local x0, y0, x1, y1 = Bounds.box(c)
    if c.fn == "back" then
        local out = math.min(Skin.BACK.border * u, (x1 - x0) / 3, (y1 - y0) / 3) / 2
        return x0 - out, y0 - out, x1 + out, y1 + out
    end
    return x0, y0, x1, y1
end

-- One example in the box the screen gives it, with every part of the mod on. o = { lang, display, set, sizes, focus,
-- edge (in units), new = with the settings of a new install instead }
-- -> { calls = { { fn, text, x0, y0, x1, y1, raw } } in pixels, box, err, u (pixels of a unit of the display's height),
--      text(s) -> call | nil, of(fn) -> { call }, rec }
local function draw(kind, o)
    o = o or {}
    local d = o.display or { 1920, 1080 }
    ui.reset()
    ui.display = { x = d[1], y = d[2] }
    i18n.set(o.lang or "ru")
    local set = o.set
    if not o.new then set = every_part(set) end
    local settings = S.settings(set)
    for k, v in pairs(o.sizes or {}) do settings.values[k] = v end
    local k = math.min(d[1] / 1920, d[2] / 1080)
    local x, y = (d[1] - 1920 * k) / 2, (d[2] - 1080 * k) / 2
    local box = { x0 = x + 1196 * k, y0 = y + 304 * k, x1 = x + 1824 * k, y1 = y + 658 * k,
        edge = o.edge and x + o.edge * k }
    local rec = S.record()
    local ok, err = pcall(Example.draw, kind, settings, box, o.focus)
    i18n.set("en")
    if not ok or err and not o.broken then
        rec.remove()
        error("Example.draw: " .. tostring(err), 2)
    end
    local shot = { calls = {}, box = box, err = err, u = d[2] / 1080, rec = rec }
    for _, c in ipairs(rec.calls) do
        -- a picture and a ring with an alpha of 0 are only asked for
        if Bounds.seen(c) and not ((c.fn == "dial" or c.fn == "ring") and c.alpha == 0) then
            local x0, y0, x1, y1 = box_of(c, shot.u)
            shot.calls[#shot.calls + 1] = { fn = c.fn, text = c.text, color = c.color, raw = c, x0 = x0, y0 = y0,
                x1 = x1, y1 = y1 }
        end
    end
    rec.remove()
    function shot.text(s)
        for _, c in ipairs(shot.calls) do
            if c.text == s then return c end
        end
    end
    function shot.of(fn)
        local out = {}
        for _, c in ipairs(shot.calls) do
            if c.fn == fn then out[#out + 1] = c end
        end
        return out
    end
    return shot
end

local function words(shot)
    local out = {}
    for _, c in ipairs(shot.calls) do out[#out + 1] = c.text end
    return table.concat(out, "|")
end

local function settings_with(set) return S.settings(set) end

-- Which one ------------------------------------------------------------------------------------------

test("every row of every section has the example the design names, or none", function()
    local want = {
        language = false, renderer = false, fight_journal = false, debug = false, reset = false,
        when_shown = "meter", summary_autohide = "summary", backdrop = "meter", meter_size = "meter",
        bar_size = "meter", move_meter = "meter", bar_px = false, shadow = false, outline = false,
        hit_numbers = "hits", damage_numbers_size = "hits", boss_hp_numbers = "boss_bar",
        enemy_hp_numbers = "enemy_bar", player_numbers = "player_bars", enemy_hp_size = "all_bars",
        signs_weak = "signs", signs_resist = "signs", signs_status = "signs", enemy_plate_size = "signs",
        hidden_augments = "augment", hidden_skills = "skill", hidden_rings = "ring", hidden_gear = "gear",
        hidden_food = "food", hidden_camp = "camp", meal_time = "meal", ailment_time = "ailment",
        hidden_stats_size = false,
        toggle_key = false, journal_key = false, settings_key = false, pad_open = false,
    }
    local settings = settings_with()
    for _, page in ipairs(SettingsView.GROUPS) do
        for _, key in ipairs(page.keys) do
            if page.table then
                local kind, focus = Example.of(settings, key, 1)
                eq(kind, "meter", key .. " in a fight"); eq(focus, key)
                kind, focus = Example.of(settings, key, 2)
                eq(kind, "summary", key .. " after it"); eq(focus, key)
            else
                eq(want[key] ~= nil, true, key .. ": the test knows it")
                eq(Example.of(settings, key, 1) or false, want[key], key)
            end
        end
    end
    for _, kind in pairs(want) do eq(kind == false or Example.KINDS[kind], true, tostring(kind)) end
end)

test("the example of what a value changes goes by the value", function()
    for _, status in ipairs({ "off", "one", "all" }) do
        local settings = settings_with({ signs_status = status })
        for _, key in ipairs({ "signs_weak", "signs_resist" }) do
            eq(table.concat({ Example.of(settings, key) }, " "), "signs " .. key, "about its own signs")
        end
        for _, key in ipairs({ "signs_status", "enemy_plate_size" }) do
            eq(table.concat({ Example.of(settings, key) }, " "), "signs", "all there is under the bar")
        end
    end
    for _, w in ipairs({ { true, true, "meter" }, { true, false, "meter" }, { false, true, "summary" },
            { false, false, "meter" } }) do
        eq(Example.of(settings_with({ meter_in_fight = w[1], summary_after_fight = w[2] }), "when_shown"), w[3])
    end
end)

-- Where it is ------------------------------------------------------------------------------------------

-- The hints on a boss as they can be: the row with a debilitation at its end, with all of them under it, those alone,
-- and none.
local ALL = { signs_status = "all" }
local ALONE = { signs_status = "all", signs_weak = false, signs_resist = false }
local NO_HINTS = { signs_status = "off", signs_weak = false, signs_resist = false }

-- Every example as it can be, fn(shot, what, kind, size, o).
local function all_of_them(fn)
    local sets = {
        meter = { {}, { set = { halo = true, opacity = 1 } }, { set = { halo = true, opacity = 0.5 },
            focus = "section_heal" }, { focus = "section_taken" } },
        summary = { {}, { focus = "section_armor" }, { focus = "section_allies", set = { halo = true, opacity = 1 } } },
        hits = { {}, { set = { damage_numbers_color = false } } },
        signs = { {}, { focus = "signs_weak" }, { focus = "signs_resist" }, { set = ALL }, { set = ALONE },
            { set = NO_HINTS }, { set = ALL, focus = "signs_weak" } },
        meal = { {}, { set = { meal_time = "number" } }, { set = { meal_time = "picture" } } },
        ailment = { {}, { set = { ailment_time = "number" } }, { set = { ailment_time = "picture" } } },
    }
    local sizes = { 0.3, 0.5, 1, 1.25, 1.5, 2, 3 }
    for kind in pairs(Example.KINDS) do
        for _, o in ipairs(sets[kind] or { {} }) do
            for _, d in ipairs(DISPLAYS) do
                for _, size in ipairs(sizes) do
                    for _, lang in ipairs({ "ru", "en" }) do
                        local all = { display = d, lang = lang, set = o.set, focus = o.focus, sizes = {
                            meter_size = size, damage_numbers_size = size, enemy_hp_size = size,
                            enemy_plate_size = size, bar_size = size } }
                        fn(draw(kind, all), table.concat({ kind, o.focus or "", d[1] .. "x" .. d[2], size, lang }, " "),
                            kind, size, o)
                    end
                end
            end
        end
    end
end

test("nothing of any example is outside of its box, at any size, on any display, in both languages", function()
    all_of_them(function(shot, what)
        local b = shot.box
        for _, c in ipairs(shot.calls) do
            local of = what .. ": " .. (c.text or c.fn)
            -- a pixel is what rounding takes
            eq(c.x0 >= b.x0 - 1 and c.x1 <= b.x1 + 1, true, of .. " across " .. c.x0 - b.x0 .. " " .. b.x1 - c.x1)
            eq(c.y0 >= b.y0 - 1 and c.y1 <= b.y1 + 1, true, of .. " down " .. c.y0 - b.y0 .. " " .. b.y1 - c.y1)
        end
    end)
end)

test("every example has something to see at every size", function()
    all_of_them(function(shot, what, kind, size, o)
        local texts = 0
        for _, c in ipairs(shot.calls) do texts = texts + (c.text and 1 or 0) end
        -- the picture alone, and the bar alone, have none
        if o.set ~= NO_HINTS and o.set ~= ALONE and kind ~= "meal" and kind ~= "ailment" and size <= 2 then
            eq(texts > 0, true, what .. ": texts")
        end
        eq(#shot.calls > 0, true, what)
    end)
end)

test("while the box comes in nothing is past the edge either", function()
    for kind in pairs(Example.KINDS) do
        for _, edge in ipairs({ 1300, 1500, 1700 }) do
            for _, set in ipairs({ {}, { halo = true, opacity = 1 } }) do
                for _, c in ipairs(draw(kind, { edge = edge, set = set }).calls) do
                    eq(c.x1 <= edge + 1, true, kind .. " " .. edge .. ": " .. (c.text or c.fn))
                end
            end
        end
    end
end)

test("the edge does not make it smaller", function()
    local whole, cut = draw("meter"), draw("meter", { edge = 1400 })
    near(cut.text("Пример").raw.px, whole.text("Пример").raw.px, 1e-9)
    near(cut.text("Пример").x0, whole.text("Пример").x0, 1e-9)
    eq(#cut.calls < #whole.calls, true)
end)

-- Rows -------------------------------------------------------------------------------------------------

test("a row of the meter is there whole, its crest and its bar with it, or not at all", function()
    local names = { "Восставший", "Союзник", "Падения и среда" }
    for _, size in ipairs({ 0.5, 1, 1.25, 1.5, 2 }) do
        for _, kind in ipairs({ "meter", "summary" }) do
            for _, focus in ipairs({ "section_damage", "section_allies", "section_heal", "section_taken",
                    "section_armor" }) do
                local what = kind .. " " .. focus .. size
                local shot = draw(kind, { focus = focus, sizes = { meter_size = size } })
                local bars = shot.of("gauge")
                for _, name in ipairs(names) do
                    local c = shot.text(name)
                    if c then
                        local bar, beside = false, 0
                        for _, g in ipairs(bars) do
                            bar = bar or g.y0 > c.y0 and g.y0 < c.y1 + 12 * size * shot.u
                        end
                        for _, t in ipairs(shot.calls) do
                            local level = t.text and math.abs(t.y0 - c.y0) < 2 * shot.u
                            if level and t.x0 > c.x1 then beside = beside + 1 end
                        end
                        eq(bar, true, what .. ": the bar of " .. name)
                        eq(beside > 0, true, what .. ": the numbers of " .. name)
                    end
                end
                -- a crest or a bar without its name: as many bars as rows with a name over them
                for _, g in ipairs(bars) do
                    local name = false
                    for _, t in ipairs(shot.calls) do
                        name = name or t.text and t.y0 < g.y0 and t.y1 > g.y0 - 12 * size * shot.u
                    end
                    eq(name, true, what .. ": a bar without a name")
                end
            end
        end
    end
end)

test("the block of the chosen row is seen, from its title on", function()
    local titles = {
        meter = { section_damage = "Нанесённый урон", section_taken = "Полученный урон", section_heal = "Лечение",
            section_allies = "Союзник", section_other = "Падения и среда" },
        summary = { section_enemies = "Враги", section_damage = "Нанесённый урон", section_heal = "Лечение",
            section_armor = "Поглощено", section_allies = "Союзники", section_other = "Падения и среда" },
    }
    for kind, blocks in pairs(titles) do
        for focus, title in pairs(blocks) do
            for _, size in ipairs({ 0.5, 1, 1.25, 1.5, 2 }) do
                for _, d in ipairs({ { 1920, 1080 }, { 3440, 1440 }, { 1280, 800 } }) do
                    local shot = draw(kind, { focus = focus, display = d, sizes = { meter_size = size } })
                    eq(shot.text(title) ~= nil, true, table.concat({ kind, focus, size, d[1] }, " ") .. ": "
                        .. words(shot))
                end
            end
        end
    end
end)

test("the whole block is seen where it fits", function()
    local shot = draw("summary", { focus = "section_armor" })
    eq(shot.text("Поглощено") ~= nil and shot.text("Отряд") ~= nil, true, words(shot))
    shot = draw("meter", { focus = "section_heal", sizes = { meter_size = 1.25 } })
    local title = shot.text("Лечение")
    local under = 0
    for _, c in ipairs(shot.calls) do
        if c.text and c.y0 > title.y1 - 2 then under = under + 1 end
    end
    eq(under >= 2, true, "the one healed under it: " .. words(shot))
end)

test("a meter goes up no farther than it has to: one that fits, or the top block, begins at its header", function()
    local small = draw("meter", { focus = "section_heal", sizes = { meter_size = 0.5 } })
    eq(small.text("Пример") ~= nil, true, "all of it fits")
    eq(draw("meter", { focus = "section_damage" }).text("Пример") ~= nil, true, "the first block")
    eq(draw("meter").text("Пример") ~= nil, true, "none asked for")
    eq(draw("meter", { focus = "section_heal", sizes = { meter_size = 1.5 } }).text("Пример"), nil, "the last one")
end)

test("a block that is switched off is gone, and the example stays where it was", function()
    local shot = draw("meter", { focus = "section_heal", set = { live_heal = false } })
    eq(shot.text("Лечение"), nil); eq(shot.text("Полученный урон") ~= nil, true, words(shot))
    shot = draw("summary", { focus = "section_armor", set = { summary_armor = false } })
    eq(shot.text("Поглощено"), nil); eq(shot.text("Лечение") ~= nil, true, words(shot))
    for _, s in ipairs({ "live_damage", "live_taken", "live_heal", "show_allies", "live_other" }) do
        eq(#draw("meter", { focus = "section_heal", set = { [s] = false } }).calls > 0, true, s)
    end
end)

test("a new install: its blocks alone, no gap where the others would be; one switched on is seen in its row",
    function()
    local ON = { meter = { section_damage = "Нанесённый урон", section_heal = "Лечение", section_allies = "Союзник" },
        summary = { section_damage = "Нанесённый урон", section_heal = "Лечение", section_armor = "Поглощено",
            section_allies = "Союзники" } }
    local OFF = { meter = { section_taken = { "Полученный урон", "live_taken" },
            section_other = { "Падения и среда", "live_other" } },
        summary = { section_enemies = { "Враг", "summary_enemies" }, -- the enemy: the title is a row's name as well
            section_other = { "Падения и среда", "summary_other" } } }
    for kind, blocks in pairs(ON) do
        for _, size in ipairs({ 0.5, 1, 1.5 }) do
            for focus, title in pairs(blocks) do
                local shot = draw(kind, { new = true, focus = focus, sizes = { meter_size = size } })
                eq(shot.text(title) ~= nil, true, kind .. " " .. focus .. size .. ": " .. words(shot))
            end
            for focus, block in pairs(OFF[kind]) do
                local what = kind .. " " .. focus .. size
                local shot = draw(kind, { new = true, focus = focus, sizes = { meter_size = size } })
                eq(shot.text(block[1]), nil, what .. ": off " .. words(shot))
                eq(#shot.of("gauge") > 0, true, what .. ": the others are there")
                shot = draw(kind, { new = true, focus = focus, set = { [block[2]] = true },
                    sizes = { meter_size = size } })
                eq(shot.text(block[1]) ~= nil, true, what .. ": switched on: " .. words(shot))
            end
        end
    end
end)

test("with every block switched off there is no error", function()
    draw("meter", { focus = "section_heal", set = { live_damage = false, live_taken = false, live_heal = false,
        show_allies = false, live_other = false } })
    draw("summary", { focus = "section_heal", set = { summary_damage = false, summary_heal = false,
        summary_armor = false, summary_allies = false, summary_other = false, summary_enemies = false } })
end)

-- As in a fight ----------------------------------------------------------------------------------------

test("the meter is as large as in a fight, and looks the same", function()
    for _, size in ipairs({ 0.5, 0.7, 1, 1.25 }) do
        -- a larger one is wider than the box of a smaller display
        for _, d in ipairs(size > 0.7 and LARGE or DISPLAYS) do
            ui.reset()
            ui.display = { x = d[1], y = d[2] }
            i18n.set("ru")
            local settings = S.settings(every_part())
            settings.values.meter_size = size
            local rec = S.record()
            local m = ExampleFight.model({}, nil, { i18n = i18n })
            Overlay.draw({ mode = "live", live = m, fight = "real", at = { x = 0, y = 0 } }, settings)
            rec.remove()
            local real = {}
            for _, c in ipairs(rec.calls) do
                if c.text then
                    real[c.text] = real[c.text] or c
                    real[table.concat({ c.text, math.floor(c.px * 100 + 0.5), c.color, tostring(c.style) }, "|")] = c
                end
            end
            local shot = draw("meter", { display = d, sizes = { meter_size = size } })
            local first = shot.text("Пример").raw
            local dx, dy = first.x - real["Пример"].x, first.y - real["Пример"].y
            for _, c in ipairs(shot.calls) do
                if c.text then
                    local as = table.concat({ c.text, math.floor(c.raw.px * 100 + 0.5), c.raw.color,
                        tostring(c.raw.style) }, "|")
                    eq(real[as] ~= nil, true, "the same in a fight: " .. as)
                end
            end
            for _, s in ipairs({ "Нанесённый урон", "Восставший" }) do
                near(shot.text(s).raw.x - real[s].x, dx, 1e-6, s); near(shot.text(s).raw.y - real[s].y, dy, 1e-6, s)
            end
            eq(dx % 1 == 0 and dy % 1 == 0 or math.abs(dx - math.floor(dx + 0.5)) < 1e-6, true, "moved by whole pixels")
        end
    end
end)

test("the texts of what stands over a fight are as opaque as there, the damage numbers 80 %, all else 60 %; those on "
    .. "the game's menus are not touched", function()
    for kind in pairs(Example.KINDS) do
        local at, which = {}, kind == "hits" and "HIT_OPACITY" or "OPACITY"
        local usual = SceneText[which]
        eq(usual, kind == "hits" and 0.8 or 0.6, kind)
        for _, opacity in ipairs({ usual, 0.3 }) do
            SceneText[which] = opacity
            local ok, shot = pcall(draw, kind)
            SceneText[which] = usual
            if not ok then error(shot, 0) end
            local colors = {}
            for _, c in ipairs(shot.calls) do
                if c.text then
                    colors[#colors + 1] = c.color
                    if not Example.on_leather(kind) then
                        near((c.color >> 24) * (c.raw.alpha or 1), 255 * opacity, 1, kind .. ": " .. c.text)
                    end
                end
            end
            eq(#colors > 0, true, kind .. " has texts")
            at[opacity] = table.concat(colors, " ")
        end
        eq(at[usual] == at[0.3], Example.on_leather(kind), kind)
    end
end)

test("a meter wider than the box is made as large as fits, and no smaller", function()
    for _, d in ipairs(DISPLAYS) do
        for _, size in ipairs(d[2] < 1080 and { 1, 1.25, 1.5, 3 } or { 3 }) do
            local shot = draw("meter", { display = d, sizes = { meter_size = size } })
            local right, left = 0, math.huge
            for _, c in ipairs(shot.calls) do
                if c.text or c.fn == "gauge" then right, left = math.max(right, c.x1), math.min(left, c.x0) end
            end
            local wide = shot.box.x1 - shot.box.x0
            -- at 100 % the one of a small display fits as it is there
            local real = Overlay.WIDTH * size * math.max(0.8, math.min(d[1] / 1920, d[2] / 1080))
            eq(right - left <= wide and right - left > math.min(0.85 * wide, real - 1), true, d[1] .. "x" .. d[2] .. " "
                .. size .. ": " .. (right - left) / wide)
        end
    end
    -- however often it was drawn before, on a display that is too low for a window that large
    local low = { display = { 1280, 720 }, sizes = { meter_size = 3 } }
    local px = draw("meter", low).text("Пример").raw.px
    draw("hits")
    eq(draw("meter", low).text("Пример").raw.px, px, "as large again")
    local shot = draw("meter", { sizes = { meter_size = 3 } })
    eq(shot.text("Пример").raw.px > draw("meter", { sizes = { meter_size = 1.25 } }).text("Пример").raw.px, true)
end)

test("the example follows the value at once", function()
    local small, large = draw("hits", { sizes = { damage_numbers_size = 0.5 } }), draw("hits")
    near(small.of("text")[1] and small.of("text")[1].raw.px or small.of("number")[1].raw.px,
        (large.of("text")[1] or large.of("number")[1]).raw.px / 2, 0.01)
    eq(#draw("hits", { set = { damage_numbers = false } }).calls, 0, "no damage numbers, none in the example")
    local halo = draw("meter", { set = { halo = true, opacity = 1 } })
    eq(#halo.calls > #draw("meter", { set = { halo = false } }).calls, true, "the backdrop")
    local on, off = draw("boss_bar"), draw("boss_bar", { set = { boss_hp_numbers = false } })
    eq(#on.calls > 1, true); eq(#on.of("gauge"), 1); eq(#off.of("gauge"), 1, "the game's bar is there without them")
    eq(#draw("augment", { set = { hidden_augments = false } }).calls, 0, "a thing without hidden numbers")
    eq(#draw("skill", { set = { hidden_skills = false } }).calls, 0, "a skill without them")
end)

test("a skill at the guild: its name as the game has it, the price at the end of that line, the rows under it",
    function()
    for lang, want in pairs({
        ru = "Раскат грома|300 выносливости|Рассеется через|30 с или 9 атак",
        en = "Thundermine|300 Stamina|Dissipates after|30 s or 9 attacks",
    }) do
        for _, d in ipairs(DISPLAYS) do
            local shot = draw("skill", { display = d, lang = lang })
            local got = {}
            for _, c in ipairs(shot.calls) do if c.text then got[#got + 1] = c.text end end
            eq(table.concat(got, "|"), want, d[1] .. "x" .. d[2])
            local texts = {}
            for s in want:gmatch("[^|]+") do texts[#texts + 1] = shot.text(s) end
            local name, cost, label, value = table.unpack(texts)
            near(cost.x1, value.x1, 1e-6, "the price ends where the values do")
            near(name.x0, label.x0, 1e-6, "the name begins where theirs do")
            near(name.raw.y + 0.9 * name.raw.px, cost.raw.y + 0.9 * cost.raw.px, 1e-6, "on one lower line")
            eq(name.x1 < cost.x0 and label.x1 < value.x0 and label.y0 > name.y0, true, "apart")
            eq(name.raw.px > cost.raw.px, true, "the game's letters there are larger")
            local lines = shot.of("seam")
            eq(#lines, 2, "over the row and under it")
            for _, l in ipairs(lines) do eq(l.raw.art, "guild_line", "the guild's") end
        end
    end
end)

test("the three sorts of health numbers together, each by its bar", function()
    local shot = draw("all_bars")
    eq(#shot.of("gauge"), 4, "a boss's, an enemy's, the player's two")
    local texts = words(shot)
    eq(texts:find("12 340 / 18 000 · 69%", 1, true) ~= nil, true, texts); eq(texts:find("1 260") ~= nil, true, texts)
    eq(texts:find("1 240 / 1 500", 1, true) ~= nil, true, texts); eq(texts:find("1 290") ~= nil, true, texts)
end)

-- The examples with a bar of the game's: the shares of those bars as they are drawn, and the side they go on past the
-- box at (whole: the one of them that does not). Bars of the mod's own come after them.
local BOSS, HP = ExampleFight.BOSS.hp / ExampleFight.BOSS.full, ExampleFight.VITALS.hp / ExampleFight.VITALS.hp_full
local ENEMY, SP = ExampleFight.ENEMY.hp / ExampleFight.ENEMY.full, 1
local GAME_BARS = {
    { "boss_bar", { BOSS }, cut = "left" },
    { "boss_bar", { BOSS }, cut = "left", set = { boss_hp_numbers = "off" } },
    { "player_bars", { HP, SP }, cut = "left" },
    { "player_bars", { HP, SP }, cut = "left", set = { player_numbers = "off" } },
    { "all_bars", { BOSS, HP, SP, ENEMY }, cut = "left", whole = 4 },
    { "signs", { BOSS }, cut = "right", focus = "signs_weak" },
    { "signs", { BOSS }, cut = "right", focus = "signs_resist" },
    { "meal", { HP, SP }, cut = "right" }, { "ailment", { HP, SP }, cut = "right" },
    { "enemy_bar", { ENEMY } }, { "signs", { BOSS } }, { "signs", { BOSS }, set = ALL },
    { "signs", { BOSS }, set = ALONE }, { "signs", { BOSS }, set = NO_HINTS },
}

test("a bar of the game's is filled as far as its numbers say, of the length that is seen", function()
    for _, w in ipairs(GAME_BARS) do
        for _, d in ipairs(DISPLAYS) do
            for _, size in ipairs({ 0.5, 1, d[2] < 1080 and 1.5 or 3 }) do
                local shot = draw(w[1], { display = d, set = w.set, focus = w.focus, sizes = { enemy_hp_size = size } })
                local bars, box = shot.of("gauge"), shot.box
                for i, share in ipairs(w[2]) do
                    local c, what = bars[i], table.concat({ w[1], w.focus or "", d[1] .. "x" .. d[2], size, i }, " ")
                    near(c.raw.share, share, 1e-9, what)
                    local cut = w.whole ~= i and w.cut
                    eq(math.abs(c.x0 - box.x0) < 1e-6, cut == "left", what .. ": at the box's left edge")
                    eq(math.abs(c.x1 - box.x1) < 1e-6, cut == "right", what .. ": at its right edge")
                end
            end
        end
    end
end)

test("while the box comes in the coloured end of a bar of the game's is where it stays", function()
    for _, w in ipairs(GAME_BARS) do
        local whole = draw(w[1], { set = w.set, focus = w.focus }).of("gauge")
        for _, edge in ipairs({ 1300, 1500, 1700 }) do
            local coming = draw(w[1], { set = w.set, focus = w.focus, edge = edge }).of("gauge")
            for i = 1, #w[2] do
                local a, ends = whole[i], nil
                for _, c in ipairs(coming) do
                    if c.x0 == a.x0 and c.y0 == a.y0 then ends = c.x0 + c.raw.w * c.raw.share end
                end
                if a.x0 < edge then
                    near(ends, math.min(edge, a.x0 + a.raw.w * a.raw.share), 1e-6, w[1] .. " " .. edge .. " " .. i)
                end
            end
        end
    end
end)

-- How large that size's letters are against the box, 1: as those of 100 % on 1920 x 1080 there. On a smaller display
-- they are as many pixels, and the box is smaller.
local function in_box(shot, size)
    local k = (shot.box.x1 - shot.box.x0) / 628
    return size * math.max(1, k) / k
end

-- fn(shot, what, size) with every size the sliders give, 50 % to 150 %, or one of `sizes`.
local SLID = { 0.5, 0.6, 0.7, 0.8, 0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5 }

local function each_shot(kind, more, fn, sizes)
    for _, d in ipairs(DISPLAYS) do
        for _, size in ipairs(sizes or SLID) do
            for _, lang in ipairs({ "ru", "en" }) do
                local o = { display = d, lang = lang, sizes = { meter_size = size, damage_numbers_size = size,
                    enemy_hp_size = size, enemy_plate_size = size } }
                for k, v in pairs(more or {}) do o[k] = v end
                fn(draw(kind, o), table.concat({ kind, o.focus or "", d[1] .. "x" .. d[2], size, lang }, " "), size)
            end
        end
    end
end

test("the boss's bar is as far down in the box as on the screen, in its middle where it fits, all of it under it",
    function()
    for _, w in ipairs({ { "signs", true }, { "signs", true, set = ALL }, { "signs", true, set = ALONE },
            { "signs", true, set = NO_HINTS }, { "boss_bar" }, { "all_bars" }, { "signs", false, "signs_weak" },
            { "signs", false, "signs_resist" } }) do
        each_shot(w[1], { focus = w[3], set = w.set }, function(shot, what)
            local bar, b = shot.of("gauge")[1], shot.box
            near((bar.y0 + bar.y1) / 2 - b.y0, (b.y1 - b.y0) * 109.5 / 1080, 1, what .. ": a tenth down")
            if w[2] then near((bar.x0 + bar.x1) / 2, (b.x0 + b.x1) / 2, 1, what .. ": in the middle") end
            for _, c in ipairs(shot.calls) do
                if w[1] == "signs" then
                    eq(c == bar or c.y0 > bar.y1, true, what .. ": under it: " .. (c.text or c.fn))
                end
            end
        end)
    end
end)

test("the player's bars are as far from the box's lower edge as from the screen's", function()
    for _, kind in ipairs({ "player_bars", "meal", "ailment", "all_bars" }) do
        each_shot(kind, nil, function(shot, what)
            local bars, b = shot.of("gauge"), shot.box
            for i, y in ipairs({ 1010 + 7 / 2, 1026.6 + 7 / 2 }) do
                local bar = bars[kind == "all_bars" and i + 1 or i]
                near(b.y1 - (bar.y0 + bar.y1) / 2, (1080 - y) * shot.u, 1.5, what .. ": bar " .. i)
            end
        end)
    end
end)

test("an enemy's bar is in the middle with its numbers, alone and among the others", function()
    for _, w in ipairs({ { "enemy_bar", 1 }, { "all_bars", 4 } }) do
        each_shot(w[1], nil, function(shot, what)
            local bar, b, text = shot.of("gauge")[w[2]], shot.box, nil
            for _, c in ipairs(shot.calls) do
                if c.text and c.text:find("1.260") then text = c end
            end
            near((math.min(bar.x0, text.x0) + bar.x1) / 2, (b.x0 + b.x1) / 2, 1, what .. ": across")
            near((text.y0 + bar.y1) / 2, (b.y0 + b.y1) / 2, 1, what .. ": down")
        end)
    end
end)

test("all of the health numbers are there together, none over another or over another's bar", function()
    each_shot("all_bars", nil, function(shot, what)
        eq(#shot.of("gauge"), 4, what .. ": the bars")
        local texts = {}
        for _, c in ipairs(shot.calls) do
            if c.text then texts[#texts + 1] = c end
        end
        eq(#texts, 4, what .. ": the numbers: " .. words(shot))
        for i, one in ipairs(texts) do
            for j, other in ipairs(shot.calls) do
                -- a number is over its own bar, or beside it
                if other ~= one and not (other.fn == "gauge" and shot.of("gauge")[i] == other) then
                    eq(one.x1 <= other.x0 or one.x0 >= other.x1 or one.y1 <= other.y0 + 1 or one.y0 >= other.y1 - 1,
                        true, table.concat({ what, one.text, other.text or other.fn, j }, " "))
                end
            end
        end
    end)
end)

-- What a file of settings can hold is larger than what the sliders give.
local function each_large(kind, more, fn) each_shot(kind, more, fn, { 1.7, 2, 2.5, 3 }) end

-- Short ones are not made smaller to fit across, so they are the highest.
local SHORT = { boss_hp_numbers = "percent", enemy_hp_numbers = "percent", player_numbers = "current_max" }

test("health numbers too large to be together: the boss's is there, and none is over another", function()
    for _, set in ipairs({ {}, SHORT }) do
        each_large("all_bars", { set = set }, function(shot, what)
            local texts = {}
            for _, c in ipairs(shot.calls) do
                if c.text then texts[#texts + 1] = c end
            end
            eq(texts[1] ~= nil and texts[1].text:find("69%%") ~= nil, true, what .. ": the boss's: " .. words(shot))
            for i, one in ipairs(texts) do
                for j = i + 1, #texts do
                    local other = texts[j]
                    eq(one.y1 <= other.y0 + 1 or one.y0 >= other.y1 - 1, true, what .. ": " .. one.text .. other.text)
                end
            end
        end)
    end
end)

test("large health numbers are whole, and as far from the box's edge as all else", function()
    for _, set in ipairs({ {}, SHORT }) do
        for _, kind in ipairs({ "boss_bar", "player_bars" }) do
            each_large(kind, { set = set }, function(shot, what)
                local b, texts = shot.box, 0
                for _, c in ipairs(shot.calls) do
                    if c.text then
                        texts = texts + 1
                        eq(c.y0 >= b.y0 + 9 * shot.u and c.y1 <= b.y1 - 9 * shot.u, true, what .. ": " .. c.text)
                    end
                end
                eq(texts, kind == "boss_bar" and 1 or 2, what .. ": " .. words(shot))
            end)
        end
    end
end)

-- Of the picture behind the examples, in shares of it: where the monster's leg is, and the warrior before it: down to
-- his shoulders, and below, where his arm reaches out.
local LEG = { 0.39, 0, 0.66, 0.73 }
local WARRIOR = { { 0.13, 0.39, 0.37, 0.65 }, { 0.13, 0.65, 0.41, 1 } }

test("the damage numbers are on the monster's leg, none on the warrior or on another one", function()
    for _, style in ipairs({ "rise", "plates" }) do
        local function look(shot, what, size)
            local b, numbers = shot.box, {}
            local w, h = b.x1 - b.x0, b.y1 - b.y0
            what = style .. " " .. what
            for _, c in ipairs(shot.calls) do
                local x0, y0, x1, y1 = (c.x0 - b.x0) / w, (c.y0 - b.y0) / h, (c.x1 - b.x0) / w, (c.y1 - b.y0) / h
                local of = what .. ": " .. (c.text or c.fn)
                for _, r in ipairs(WARRIOR) do
                    eq(x1 < r[1] or x0 > r[3] or y1 < r[2] or y0 > r[4], true, of .. " is not on the warrior")
                end
                -- larger ones may be wider than the leg: they are still about it
                local out = in_box(shot, size) < 1.01 and 0 or 0.05
                if c.text or c.fn == "mark" then numbers[#numbers + 1] = c end
                eq(x0 >= LEG[1] - out and x1 <= LEG[3] + out and y0 >= LEG[2] and y1 <= LEG[4] + out / 2, true,
                    of .. " is on the leg")
            end
            eq(#numbers, 5 + 4, what .. ": five numbers, one with each mark and one with both")
            for i, one in ipairs(numbers) do
                for j = i + 1, #numbers do
                    local other = numbers[j]
                    eq(one.x1 < other.x0 or one.x0 > other.x1 or one.y1 < other.y0 or one.y0 > other.y1, true,
                        what .. ": " .. (one.text or one.raw.name) .. " and " .. (other.text or other.raw.name))
                end
            end
        end
        each_shot("hits", { set = { damage_numbers_style = style } }, look)
        each_large("hits", { set = { damage_numbers_style = style } }, look)
    end
end)

test("the rows of the signs show the signs they are about, also at 150 %", function()
    for _, lang in ipairs({ "ru", "en" }) do
        for _, size in ipairs({ 0.5, 1, 1.25, 1.5 }) do
            for _, d in ipairs(DISPLAYS) do
                for _, key in ipairs({ "signs_weak", "signs_resist" }) do
                    local _, focus = Example.of(S.settings(), key)
                    local colors, n = {}, 0
                    for _, c in ipairs(draw("signs", { lang = lang, focus = focus, display = d,
                            sizes = { enemy_plate_size = size } }).of("icon")) do
                        if not colors[c.color] then colors[c.color], n = true, n + 1 end
                    end
                    eq(n, 2, table.concat({ key, lang, size, d[1] }, " ") .. ": a green one and a red one")
                end
            end
        end
    end
    local words_of = words(draw("signs", { focus = "signs_weak" }))
    eq(words_of:find("Дробящий") ~= nil and words_of:find("Режущий") ~= nil, true, "the weapons: " .. words_of)
end)

test("the debilitations at each value: none, one at the row's end, all of them under the row or in its place",
    function()
    local LEAN, FIRE = { ru = "Пошатнуть", en = "Stagger" }, { ru = "Воспламенение", en = "Caught Fire" }
    local function look(set, fn)
        each_shot("signs", { set = set }, function(shot, what, size)
            local signs, bars = {}, shot.of("gauge")
            for _, c in ipairs(shot.of("icon")) do signs[#signs + 1] = c end
            fn(shot, signs, bars, what, size, what:sub(-2))
        end)
    end
    look({ signs_status = "off" }, function(shot, signs, bars, what)
        eq(#bars, 1, what .. ": the boss's bar alone"); eq(#signs, 2, what .. ": a green sign and a red one")
        eq(shot.text(LEAN.ru) or shot.text(LEAN.en), nil, what)
    end)
    look({ signs_status = "one" }, function(shot, signs, bars, what)
        eq(#bars, 2, what .. ": and one for his debilitation")
        local gauge, last = bars[2], signs[#signs]
        eq(last.raw.name, "FireSpread", what .. ": with its sign")
        near((gauge.y0 + gauge.y1) / 2, (last.y0 + last.y1) / 2, 1, what .. ": in the row")
        near(gauge.x1, bars[1].x1, 3 * shot.u, what .. ": at its end")
        eq(shot.text(LEAN.ru) or shot.text(LEAN.en), nil, what)
    end)
    local under = {}
    look(ALL, function(shot, signs, bars, what, _, lang)
        eq(#signs, 2, what .. ": the row without its end")
        eq(#bars, 3, what .. ": the boss's bar, his poise, a debilitation: " .. words(shot))
        local first, second = shot.text(LEAN[lang]), shot.text(FIRE[lang])
        eq(first ~= nil and second ~= nil, true, what .. ": both by their names, " .. words(shot))
        local row = math.max(signs[1].y1, signs[2].y1)
        eq(first.y0 >= row and bars[2].y0 >= first.y1 - 1 and second.y0 > bars[2].y1 and bars[3].y0 >= second.y1 - 1,
            true, what .. ": one under the other")
        for i = 2, 3 do near(bars[i].x1 - bars[i].x0, bars[1].x1 - bars[1].x0, 2, what .. ": as wide as his bar") end
        under[what] = first.y0
    end)
    look(ALONE, function(shot, signs, bars, what, _, lang)
        eq(#signs, 0, what .. ": no row"); eq(#bars, 3, what .. ": the same bars")
        eq(shot.text(LEAN[lang]).y0 < under[what] - 10 * shot.u, true, what .. ": right under his bar")
    end)
    look(NO_HINTS, function(shot, _, _, what)
        eq(#shot.calls, 1, what .. ": his bar and nothing else")
    end)
end)

test("all of the debilitations are whole there at every size of their texts, as large as in a fight but on the least "
    .. "display", function()
    local usual = BuildupBars.FONT_SIZE
    for _, font in ipairs({ 14, 16, 18 }) do -- each that they may get
        BuildupBars.FONT_SIZE = font
        local ok, err = pcall(each_shot, "signs", { set = ALL }, function(shot, what, size)
            local said, lean, fire = words(shot), shot.text("1 800 / 5 000"), shot.text("3 150 / 5 000")
            what = font .. " px " .. what
            eq(said:find("…"), nil, what .. ": nothing cut: " .. said)
            eq(lean ~= nil and fire ~= nil, true, what .. ": the numbers whole: " .. said)
            eq(#shot.of("gauge"), 3, what .. ": the bars")
            local bar, b = shot.of("gauge")[1], shot.box
            near((bar.y0 + bar.y1) / 2 - b.y0, (b.y1 - b.y0) * 109.5 / 1080, 1, what .. ": his bar where it is alone")
            local large = in_box(shot, size)
            if what:find(" 1024x768 ", 1, true) then large = math.min(large, 2.3) end
            near(fire.raw.px, font / 1.2 * large * (b.x1 - b.x0) / 628, 0.01, what .. ": as large as in a fight")
        end)
        BuildupBars.FONT_SIZE = usual
        if not ok then error(err, 0) end
    end
end)

test("the language can be changed while it is there", function()
    for _, w in ipairs({ { "ru", "Восставший" }, { "en", "Arisen" }, { "ru", "Восставший" } }) do
        for _, kind in ipairs({ "meter", "summary" }) do
            eq(draw(kind, { lang = w[1] }).text(w[2]) ~= nil, true, kind .. " " .. w[1])
        end
    end
end)

-- The plain pieces of a cut backing, layer by layer: { { piece... }... }.
local function cut_layers(shot)
    local pieces, layers = {}, {}
    for _, c in ipairs(shot.calls) do
        if c.fn:find("^add_rect_filled") and (c.raw.color or c.raw.ul) & 0xFFFFFF == 0x11110F then
            pieces[#pieces + 1] = c
        end
    end
    local n = #pieces // Skin.BACKDROP.layers
    for i, c in ipairs(pieces) do
        local layer = (i - 1) // n + 1
        layers[layer] = layers[layer] or {}
        table.insert(layers[layer], c)
    end
    return layers
end

test("the meter's backdrop, cut at the box's edge, is as dark as in a fight", function()
    for _, opacity in ipairs({ 1, 0.5 }) do
        local shot = draw("meter", { set = { halo = true, opacity = opacity }, sizes = { meter_size = 1.5 } })
        eq(#shot.of("back"), 0, "too high to be whole")
        local cx, cy, over = shot.box.x0 + 200, shot.box.y0 + 200, 0
        for _, layer in ipairs(cut_layers(shot)) do
            for _, c in ipairs(layer) do
                if c.x0 <= cx and c.x1 > cx and c.y0 <= cy and c.y1 > cy then
                    over = over + 1
                    near(c.raw.color >> 24, (Skin.BACKDROP.color >> 24) * opacity, 0.5, "as dark in the middle")
                end
            end
        end
        eq(over, Skin.BACKDROP.layers, "as many")
    end
end)

test("the pieces of a cut backdrop do not lie over each other, and its corners darken by small steps", function()
    for _, display in ipairs(DISPLAYS) do
        for _, size in ipairs({ 0.5, 1, 2 }) do
            local what = display[1] .. "x" .. display[2] .. " at " .. size .. ": "
            local layers = cut_layers(draw("meter", { set = { halo = true, opacity = 1 }, display = display,
                sizes = { meter_size = size } }))
            eq(#layers, Skin.BACKDROP.layers, what .. "layers of as many pieces")
            for _, pieces in ipairs(layers) do
                eq(#pieces > 1, true)
                for i, a in ipairs(pieces) do
                    for j = i + 1, #pieces do
                        local b = pieces[j]
                        local across = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
                        eq(across > 0 and math.min(a.y1, b.y1) > math.max(a.y0, b.y0), false,
                            what .. i .. " over " .. j)
                        if across > 0 and b.y0 == a.y1 and a.raw.ur ~= nil and b.raw.ur ~= nil then
                            local step = math.abs((a.raw.br >> 24) - (b.raw.ur >> 24)) / 255
                            eq(step < 0.13, true, what .. "a step of " .. step)
                        end
                    end
                end
            end
        end
    end
end)

test("only the rows for the leather of the game's menus have no hole", function()
    local n = 0
    for kind in pairs(Example.KINDS) do n = n + (Example.on_leather(kind) and 1 or 0) end
    eq(n, 6)
    for _, kind in ipairs({ "augment", "skill", "ring", "gear", "food", "camp" }) do
        eq(Example.on_leather(kind), true, kind)
    end
end)

test("the rows of a thing's card are whole on every display, names and values, and the lines around them", function()
    for kind in pairs(Example.KINDS) do
        for _, lang in ipairs(Example.on_leather(kind) and { "ru", "en" } or {}) do
            local all = words(draw(kind, { lang = lang }))
            for _, d in ipairs(DISPLAYS) do
                for _, size in ipairs({ 0.5, 1, 2 }) do
                    local shot = draw(kind, { lang = lang, display = d, sizes = { meter_size = size,
                        damage_numbers_size = size, enemy_hp_size = size, enemy_plate_size = size } })
                    local what, b = table.concat({ kind, lang, d[1] .. "x" .. d[2], size }, " "), shot.box
                    eq(words(shot), all, what)
                    local right, large = nil, 0
                    for _, c in ipairs(shot.calls) do
                        if c.fn == "seam" and c.x0 == c.x1 then right = math.max(right or b.x0, c.x1) end
                        if c.text then large = math.max(large, c.raw.px) end
                    end
                    right = right or b.x1            -- a card without lines down
                    for _, c in ipairs(shot.calls) do
                        if c.text then eq(c.x1 < right, true, what .. ": before the last line down: " .. c.text) end
                        if c.fn == "seam" then eq(c.x1 < b.x1 - 1, true, what .. ": a line, whole") end
                    end
                    -- as large as in the game, by the display's height; smaller only where the box is too narrow for it
                    if d[1] / d[2] >= 1.6 then
                        near(large, 24 * shot.u / Skin.FONT_K, 0.01, what .. ": the letters")
                    else
                        eq(large > 0.8 * 24 * shot.u / Skin.FONT_K, true, what .. ": no smaller than it has to be")
                    end
                end
            end
        end
    end
end)

test("a row too long for the card has the narrower letters it has in the game, as high as a short one's", function()
    local own, row = ExampleFight.hidden, { name = string.rep("Урон ", 7) .. "Урон", value = "+100" }
    for _, d in ipairs(DISPLAYS) do
        local what = d[1] .. "x" .. d[2] .. ": "
        local function shown(name)
            draw("ring", { lang = "en", display = d }) -- the rows are asked for anew with another language
            ExampleFight.hidden = function() return { { name = name, value = row.value } } end
            local ok, shot = pcall(draw, "ring", { lang = "ru", display = d })
            ExampleFight.hidden = own
            draw("ring", { lang = "en" })
            if not ok then error(shot, 0) end
            return shot.text(name), shot.text(row.value)
        end
        local name, value = shown(row.name)
        eq(name.raw.narrow < 1 and name.raw.narrow > 0.8, true, what .. "narrower, " .. name.raw.narrow)
        eq(value.raw.narrow, name.raw.narrow, what .. "both alike"); eq(name.x1 < value.x0, true, what .. "apart")
        near(name.raw.px, shown("Урон").raw.px, 1e-6, what .. "the example takes it for no wider than it is")
    end
end)

-- An error of its own ----------------------------------------------------------------------------------

test("an example that fails is not there, and says why; the screen stays", function()
    local own = Overlay.draw
    Overlay.draw = function(...)
        own(...)
        error("no meter")
    end
    local ok, got = pcall(function()
        local shot = draw("meter", { broken = true })
        eq(shot.err:find("no meter", 1, true) ~= nil, true); eq(#shot.calls, 0, "nothing of it")
        shot = S.open({ page = "meter", row = "bar_size" }).frame()
        eq(shot.err, nil); eq(shot.example_err:find("no meter", 1, true) ~= nil, true)
        eq(shot.text("Толщина полос") ~= nil, true, "the rows are there"); eq(shot.by_id.more ~= nil, true)
        eq(#shot.of("glow"), 1)
    end)
    Overlay.draw = own
    if not ok then error(got, 0) end
    Overlay.draw = function() return nil, "told, not raised" end
    ok, got = pcall(function() return draw("meter", { broken = true }) end)
    Overlay.draw = own
    if not ok then error(got, 0) end
    eq(got.err:find("told, not raised", 1, true) ~= nil, true)
end)

test("the lists are given back, also after an error: what draws next draws on the game's", function()
    local own, display = Overlay.draw, Gfx.display
    for _, fails in ipairs({ false, true }) do
        if fails then Overlay.draw = function() error("no meter") end end
        draw("meter", { broken = true })
        Overlay.draw = own
        for _, name in ipairs({ "get_window_draw_list", "get_background_draw_list", "begin_window", "is_mouse_down",
                "get_window_pos", "set_next_window_pos" }) do
            eq(rawget(Gfx.imgui, name), nil, name)
        end
        eq(rawget(Gfx.draw, "world_to_screen"), nil); eq(Gfx.display, display, "nor another display")
        local rec = S.record()
        eq(Gfx.imgui.get_window_draw_list(), rec.window); eq(Gfx.imgui.get_background_draw_list(), rec.back)
        rec.remove()
    end
end)

test("the example does not touch the meter of the game", function()
    ui.reset()
    ui.display = { x = 1920, y = 1080 }
    local settings = S.settings()
    local rec = S.record()
    local before = {}
    for k, v in pairs(settings.values) do before[k] = v end
    for kind in pairs(Example.KINDS) do
        eq(Example.draw(kind, settings, { x0 = 1196, y0 = 304, x1 = 1824, y1 = 658 }), nil, kind)
    end
    rec.remove()
    for k, v in pairs(settings.values) do eq(v, before[k], k) end
    for _, c in ipairs(rec.calls) do eq(c.layer, "window", c.fn .. ": over the page, not under it") end
end)

test("it is laid out once and drawn as it lies, until something it is made of changes", function()
    ui.reset()
    ui.display = { x = 1920, y = 1080 }
    local settings = S.settings()
    local own, laid = Overlay.draw, 0
    Overlay.draw = function(...)
        laid = laid + 1
        return own(...)
    end
    local box, focus, rec = { x0 = 1196, y0 = 304, x1 = 1824, y1 = 658 }, nil, S.record()
    -- what a frame draws, in a line, and whether it was laid out for it
    local function frame()
        local before = laid
        rec.clear()
        local err = Example.draw("meter", settings, box, focus)
        local out = {}
        for i, c in ipairs(rec.calls) do
            out[i] = table.concat({ c.fn, tostring(c.text), tostring(c.x or c.x0), tostring(c.y or c.y0),
                tostring(c.color) }, " ")
        end
        return table.concat(out, "\n"), laid > before, err
    end
    local ok, err = pcall(function()
        local first, made = frame()
        eq(made, true, "laid out"); eq(#first > 200, true, "drawn")
        for _ = 1, 3 do
            local again, anew = frame()
            eq(anew, false, "not laid out again"); eq(again, first, "and the same")
        end
        local function changed(what, change)
            change()
            local now, anew = frame()
            eq(anew, true, what); eq(select(2, frame()), false, what .. ": once")
            return now
        end
        eq(changed("a setting", function() settings.values.bar_size = 1.6 end) ~= first, true, "another picture")
        changed("the box", function() box = { x0 = 1200, y0 = 304, x1 = 1828, y1 = 658 } end)
        changed("the block in focus", function() focus = "section_heal" end)
        changed("the language", function() i18n.set("ru") end)
        changed("the display", function() ui.display = { x = 2560, y = 1440 } end)
        changed("the widths of the letters", function() Gfx.fake(rec) end)
        changed("the texts' opacity", function() SceneText.OPACITY = 0.8 end)
        changed("that of the damage numbers", function() SceneText.HIT_OPACITY = 0.7 end)
        -- one that fails is tried anew
        Overlay.draw = function() error("no meter") end
        settings.values.bar_size = 1
        eq(select(3, frame()) ~= nil, true, "an error"); eq(select(3, frame()) ~= nil, true, "still")
        Overlay.draw = own
        eq(select(3, frame()), nil, "there again")
    end)
    Overlay.draw, SceneText.OPACITY, SceneText.HIT_OPACITY = own, 0.6, 0.8
    i18n.set("en")
    rec.remove()
    if not ok then error(err, 0) end
end)

test("the debilitation timer: silence and a fire enchantment by the bars, their time by the value", function()
    local WANT = { picture = { 2, "" }, number = { 0, "47|15" }, both = { 2, "47|15" }, off = { 0, "" } }
    for value, want in pairs(WANT) do
        each_shot("ailment", { set = { ailment_time = value } }, function(shot, what)
            what = value .. " " .. what
            local signs, rings = shot.of("icon"), shot.of("ring")
            eq(#signs, 2, what .. ": the signs"); eq(#shot.of("gauge"), 2, what .. ": the bars")
            eq(signs[1].raw[1] .. " " .. signs[2].raw[1], "Silence EnchantFire", what)
            eq(#rings, want[1], what .. ": the rings"); eq(words(shot), want[2], what .. ": the numbers")
            near(signs[2].x0 - signs[1].x0, 24 * shot.u, 0.01, what .. ": a step of the game's")
            for i, ring in ipairs(rings) do
                near((ring.x0 + ring.x1) / 2, (signs[i].x0 + signs[i].x1) / 2, 0.01, what .. ": about its sign")
                near((ring.y0 + ring.y1) / 2, (signs[i].y0 + signs[i].y1) / 2, 0.01, what .. ": about its sign")
                eq(ring.y1 < shot.of("gauge")[1].y0, true, what .. ": over the bar")
                eq(ring.raw.dark, true, what .. ": the sign goes dark")
            end
            local numbers = shot.of("number")
            for i, n in ipairs(numbers) do
                near((n.x0 + n.x1) / 2, (signs[i].x0 + signs[i].x1) / 2, 1, what .. ": over its sign")
                eq(n.y0 + 0.9 * n.raw.px < signs[i].y0, true, what .. ": above it")
            end
        end, { 0.5, 1, 1.5 })
    end
end)

test("a mark that the game cannot draw now is a diamond in the example too, and asked for again", function()
    ui.reset()
    ui.display = { x = 1920, y = 1080 }
    local settings, rec = S.settings(), S.record()
    local box = { x0 = 1196, y0 = 304, x1 = 1824, y1 = 658 }
    local function look()
        rec.clear()
        eq(Example.draw("hits", settings, box), nil)
        eq(#rec.calls_of("text"), 5, "every number")
        return #rec.calls_of("mark") .. " " .. #rec.calls_of("add_quad_filled")
    end
    eq(look(), "4 0", "the game's signs"); eq(look(), "4 0", "and on")
    rec.marks.sword = false
    eq(look(), "2 2", "in what was laid out before"); eq(look(), "2 2", "and on")
    settings.values.damage_numbers_size = 1.1
    eq(look(), "2 2", "and laid out anew"); eq(look(), "2 2", "and on")
    rec.marks.sword = nil
    eq(look(), "4 0", "as soon as it is there")
    rec.remove()
end)

test("an item's picture that the game does not have yet is asked for again", function()
    ui.reset()
    ui.display = { x = 1920, y = 1080 }
    local settings, rec = S.settings({ meal_time = "picture" }), S.record()
    local box = { x0 = 1196, y0 = 304, x1 = 1824, y1 = 658 }
    local function pictures()
        rec.clear()
        eq(Example.draw("meal", settings, box), nil)
        local n = { dial = 0, ring = 0 }
        for _, c in ipairs(rec.calls) do
            if n[c.fn] and c.drawn and c.alpha ~= 0 then n[c.fn] = n[c.fn] + 1 end
        end
        return n.dial .. " " .. n.ring
    end
    rec.dials = false
    eq(pictures(), "0 0", "none"); eq(pictures(), "0 0", "nor the next time")
    rec.dials, rec.rings = nil, 0
    eq(pictures(), "1 0", "as soon as it is there"); eq(pictures(), "1 0", "without its ring")
    rec.rings = nil
    eq(pictures(), "1 1", "and with it"); eq(pictures(), "1 1", "and on")
    rec.remove()
end)

T.finish()
