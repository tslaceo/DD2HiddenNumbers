package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The model of the settings (settings_view.lua): its pages and rows, what a row says and whether it has an effect, the
-- sliders and the steps of the values, the reset of one row, and where the choice goes.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local every_part = require("every_part")

local function make_settings(saved)
    saved = saved or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- The pages and their rows; in brackets the settings of the file a row is of, where its key is not that of one.
local WANT = {
    { "general", "language fight_journal(journal history_file) debug" },
    { "meter", "when_shown(meter_in_fight summary_after_fight) summary_autohide backdrop(halo opacity) "
        .. "meter_size bar_size move_meter(window_x window_y)" },
    { "sections", "section_enemies(summary_enemies) section_damage(live_damage summary_damage) "
        .. "section_taken(live_taken) section_heal(live_heal summary_heal) section_armor(summary_armor) "
        .. "section_allies(show_allies summary_allies) section_other(live_other summary_other)" },
    { "numbers", "hit_numbers(damage_numbers damage_numbers_style) damage_numbers_size boss_hp_numbers "
        .. "enemy_hp_numbers player_numbers enemy_hp_size" },
    { "enemy", "signs_weak signs_resist signs_status enemy_plate_size" },
    { "hidden_stats", "hidden_augments hidden_skills hidden_rings hidden_gear hidden_food hidden_camp meal_time "
        .. "ailment_time" },
    { "keys", "toggle_key journal_key settings_key pad_open" },
}

-- The table of the meter's sections: each one's switch in the fight window and in the summary (false: «—»).
local CELLS = {
    section_enemies = { false, "summary_enemies" },
    section_damage = { "live_damage", "summary_damage" },
    section_taken = { "live_taken", false },
    section_heal = { "live_heal", "summary_heal" },
    section_armor = { false, "summary_armor" },
    section_allies = { "show_allies", "summary_allies" },
    section_other = { "live_other", "summary_other" },
}

local KINDS = {
    choice = "language fight_journal when_shown boss_hp_numbers enemy_hp_numbers hit_numbers signs_status "
        .. "pad_open meal_time ailment_time player_numbers",
    key = "toggle_key journal_key settings_key",
    action = "move_meter",
    number = "summary_autohide backdrop meter_size bar_size enemy_hp_size damage_numbers_size enemy_plate_size",
    switch = "debug hidden_augments hidden_skills hidden_rings hidden_gear hidden_food hidden_camp "
        .. "signs_weak signs_resist",
}

local function row_of(m, key)
    for _, page in ipairs(m.pages) do
        for _, r in ipairs(page.rows) do
            if r.key == key then return r end
        end
    end
    return nil
end

local function build(s, lang)
    i18n.set(lang or "en")
    return SettingsView.build(s, i18n)
end

local function page_of(id)
    for i, g in ipairs(SettingsView.GROUPS) do
        if g.id == id then return i end
    end
end

test("pages and rows in order, every setting once: a row, a cell of the table or one of a row's two", function()
    eq(#SettingsView.GROUPS, #WANT, "seven pages")
    local n, seen, kinds = 0, {}, {}
    for gi, want in ipairs(WANT) do
        local g, rows = SettingsView.GROUPS[gi], {}
        eq(g.id, want[1], "page " .. gi)
        eq(g.table == true, want[1] == "sections", "only the sections are a table")
        for _ in ipairs(g.keys) do
            n = n + 1
            local row = SettingsView.ROWS[n]
            local sets = table.concat(row.sets, " ")
            eq(row.group, gi, row.key .. " on page " .. gi)
            rows[#rows + 1] = row.key .. (sets ~= row.key and "(" .. sets .. ")" or "")
            kinds[row.key] = row.kind
            for _, key in ipairs(row.sets) do
                eq(seen[key], nil, key .. " once")
                seen[key] = true
            end
            if CELLS[row.key] then
                eq(row.kind, "pair", row.key)
                for c = 1, 2 do eq(row.cells[c], CELLS[row.key][c], row.key .. " cell " .. c) end
            else
                eq(row.cells, nil, row.key .. " has no cells")
            end
        end
        eq(table.concat(rows, " "), want[2], "the rows of " .. want[1])
    end
    eq(#SettingsView.ROWS, n, "the rows are the pages' rows"); eq(n, 38, "that many of them")
    for key in pairs(Settings.DEFAULTS) do
        eq(seen[key], true, key .. " is on the screen")
        seen[key] = nil
    end
    eq(next(seen), nil, "and nothing that is no setting")
    for kind, keys in pairs(KINDS) do
        for key in keys:gmatch("%S+") do
            eq(kinds[key], kind, key)
            kinds[key] = nil
        end
    end
    for key, kind in pairs(kinds) do eq(kind, "pair", key .. ": its kind is told above") end
end)

-- The model as text: a page a line, "name: row value, ...".
local function said(m)
    local pages = {}
    for gi, page in ipairs(m.pages) do
        eq(page.id, WANT[gi][1], "page " .. gi)
        local out = {}
        for _, r in ipairs(page.rows) do
            if r.cells then
                out[#out + 1] = r.label .. " " .. (r.cells[1] and r.cells[1].value or "-") .. "/"
                    .. (r.cells[2] and r.cells[2].value or "-")
            else
                out[#out + 1] = r.label .. " " .. r.value
            end
        end
        pages[gi] = page.name .. ": " .. table.concat(out, ", ")
    end
    return pages
end

test("the model: names, values with their units, switches, keys, the table's cells", function()
    local s = make_settings(every_part({ window_x = 2935, summary_autohide = 10, meter_size = 1.05, history_file = true,
        damage_numbers_style = "plates", enemy_hp_numbers = "current_max", halo = true }))
    local function values(lang, want)
        local m = build(s, lang)
        eq(m.title, lang == "ru" and "Настройки" or "Settings", "the title")
        for gi, text in ipairs(said(m)) do eq(text, want[gi], lang .. " page " .. gi) end
        return m
    end
    values("ru", {
        "Общее: Язык Автоматически, Журнал боёв Сохранять на диск, Отладочный лог Выключено",
        "Метр урона: Показывать метр В бою и после, Убирать сводку через 10 с, Тёмный фон 78%, Размер метра 105%, "
            .. "Толщина полос 100%, Передвинуть метр ",
        "Что в метре: Враги -/Включено, Нанесённый урон Включено/Включено, Полученный урон Включено/-, "
            .. "Лечение Включено/Включено, Поглощено бронёй -/Включено, Союзники вне отряда Включено/Включено, "
            .. "Падения и прочее Включено/Включено",
        "Цифры на экране: Цифры урона Подчёркнутые, Размер цифр урона 100%, "
            .. "Здоровье босса 12 340 / 18 000 · 69%, Здоровье врагов 12 340 / 18 000, "
            .. "Ваши здоровье и выносливость 1 240 / 1 500 (1 800), Размер цифр здоровья 100%",
        "Слабости врагов: Слабое место и слабости Включено, Устойчивость Включено, Недуги Один, "
            .. "Размер подсказок 100%",
        "Скрытые числа: Усилители Включено, Навыки Включено, Кольца Включено, Оружие и броня Включено, "
            .. "Еда и зелья Включено, Походная еда Включено, Таймер еды Значок и число, "
            .. "Таймер недугов Круг и число",
        "Управление: Показать или скрыть метр F6, Открыть журнал F7, Открыть настройки F8, Журнал с геймпада L1 + R3",
    })
    s:set("summary_autohide", 0); s:set("live_heal", false); s:set("signs_status", "all"); s:set("halo", false)
    local m = values("en", {
        "General: Language Auto, Fight Journal Saved to Disk, Debug Log Off",
        "Damage Meter: Show Meter During and After Fights, Hide Summary After Never, Background Opacity Off, "
            .. "Meter Size 105%, Bar Thickness 100%, Move Meter ",
        "Meter Sections: Enemies -/On, Damage Dealt On/On, Damage Taken On/-, Healing Off/On, "
            .. "Absorbed by Armor -/On, Allies Outside the Party On/On, Falls and Other On/On",
        "On-Screen Numbers: Damage Numbers Underlined, Damage Number Size 100%, "
            .. "Boss Health 12 340 / 18 000 · 69%, Enemy Health 12 340 / 18 000, "
            .. "Your Health and Stamina 1 240 / 1 500 (1 800), Health Number Size 100%",
        "Enemy Weaknesses: Weak Point/Weaknesses On, Resistances On, Debilitations All, Hint Size 100%",
        "Hidden Stats: Augments On, Skills On, Rings On, Weapons and Armor On, Food and Potions On, Camp Meal On, "
            .. "Camp Meal Timer Both, Debilitation Timer Both",
        "Key Bindings: Toggle Meter F6, Open Journal F7, Open Settings F8, Journal on Controller L1 + R3",
    })
    -- what goes with the values
    eq(row_of(m, "toggle_key").vk, 0x75, "the key itself, for its sign"); eq(row_of(m, "meter_size").vk, nil, "no key")
    eq(row_of(m, "signs_weak").on, true, "a switch that is on"); eq(row_of(m, "debug").on, false, "off")
    eq(row_of(m, "backdrop").on, false, "the backdrop is one too")
    eq(row_of(m, "meter_size").on, nil, "no other number")
    local cells = row_of(m, "section_heal").cells
    eq(cells[1].key .. " " .. tostring(cells[1].on), "live_heal false", "a cell and its switch")
    eq(cells[2].key .. " " .. tostring(cells[2].on), "summary_heal true", "the other")
    eq(row_of(m, "section_enemies").cells[1], false, "no such section in a fight")
    eq(table.concat(m.pages[3].columns, "/"), "During Fight/After Fight", "the table's columns")
    eq(m.pages[2].columns, nil, "no other page has any")
    -- the names of the rows' values that were not seen yet
    i18n.set("en")
    local function value(key, v)
        eq(s:set(key, v), true, key)
        return row_of(SettingsView.build(s, i18n), key).value
    end
    eq(value("signs_status", "off"), "Off", "no debilitation"); eq(value("signs_status", "one"), "One", "one")
    eq(value("boss_hp_numbers", "off"), "Off", "no numbers"); eq(value("boss_hp_numbers", "current"), "12 340", "HP")
    eq(value("boss_hp_numbers", "percent"), "69%", "a percent")
    eq(value("boss_hp_numbers", "current_percent"), "12 340 · 69%", "both")
    eq(value("player_numbers", "off"), "Off", "none of the player's")
    eq(value("player_numbers", "current_max"), "1 240 / 1 500", "his, with the max")
    eq(value("language", "ru"), "Russian", "a language")
    eq(value("meal_time", "picture"), "Icon", "the meal"); eq(value("meal_time", "number"), "Number", "in numbers")
    eq(value("meal_time", "off"), "Off", "nor that")
    eq(value("ailment_time", "picture"), "Circle", "the debilitations")
    eq(value("ailment_time", "both"), "Both", "with the number")
    eq(value("toggle_key", 0xC0), "0xC0", "a key without a name")
end)

-- Two settings of the file as one row: every pair of theirs, how it reads, and what each step makes of it (the settings
-- it sets, "a b" as in the file). A player's file is any of these pairs.
local PAIRS = {
    { row = "when_shown", keys = { "meter_in_fight", "summary_after_fight" }, "true true: both", "true false: fight",
        "false true: after", "false false: key",
        steps = { both = { "true false", "false false" }, fight = { "false true", "true true" },
            after = { "false false", "true false" }, key = { "true true", "false true" } } },
    { row = "fight_journal", keys = { "journal", "history_file" }, "false false: off", "false true: off",
        "true false: game", "true true: disk",
        steps = { off = { "true false", "true true" }, game = { "true true", "false false" },
            disk = { "false false", "true false" } } },
    { row = "hit_numbers", keys = { "damage_numbers", "damage_numbers_style" }, "false rise: off", "false plates: off",
        "true rise: rise", "true plates: plates",
        steps = { off = { "true rise", "true plates" }, rise = { "true plates", "false" },
            plates = { "false", "true rise" } } },
}
local READS = { both = "During and After Fights", fight = "During Fights", after = "After Fights",
    key = "By Key Only", off = "Off", game = "Until You Quit", disk = "Saved to Disk", rise = "Colored",
    plates = "Underlined" }

local function of_file(x)
    if x == "true" then return true end
    if x == "false" then return false end
    return x
end

test("two settings as one row: every pair in the file reads as what it does, and stays till the row is changed",
    function()
        for _, c in ipairs(PAIRS) do
            for _, pair in ipairs(c) do
                local a, b, want = pair:match("^(%S+) (%S+): (%S+)$")
                local s = make_settings({ [c.keys[1]] = of_file(a), [c.keys[2]] = of_file(b) })
                local what = c.row .. " " .. pair
                eq(row_of(build(s), c.row).value, READS[want], what)
                eq(tostring(s.values[c.keys[1]]) .. " " .. tostring(s.values[c.keys[2]]), a .. " " .. b,
                    what .. ": as it was")
                eq(s.dirty, false, what .. ": nothing to save")
                for dir, i in pairs({ [1] = 1, [-1] = 2 }) do
                    local at = { page = SettingsView.GROUPS[1].id, inside = true, rows = {} }
                    for _, r in ipairs(SettingsView.ROWS) do
                        if r.key == c.row then
                            at.page = SettingsView.GROUPS[r.group].id
                            at.rows[at.page] = c.row
                        end
                    end
                    local did = {}
                    for n, x in ipairs(SettingsView.act(s, at, { step = dir }).set) do
                        eq(x[1], c.keys[n], what .. ": the settings in order"); did[n] = tostring(x[2])
                    end
                    eq(table.concat(did, " "), c.steps[want][i], what .. (dir > 0 and " right" or " left"))
                    eq(SettingsView.act(s, at, { activate = true }), nil, what .. ": confirm changes nothing")
                end
            end
        end
    end)

test("the model of a new install: what differs from every part of the mod", function()
    local text = table.concat(said(build(make_settings(), "en")), "\n")
    for _, want in ipairs({ "Hide Summary After 10 s, Background Opacity 60%", "Enemies -/Off, Damage Dealt On/On, "
            .. "Damage Taken Off/-, Healing On/On, Absorbed by Armor -/On, Allies Outside the Party On/On, "
            .. "Falls and Other Off/Off", "Boss Health 12 340 · 69%, Enemy Health 12 340 · 69%, "
            .. "Your Health and Stamina 1 240 / 1 500, " }) do
        eq(text:find(want, 1, true) ~= nil, true, want .. " in " .. text)
    end
end)

test("the backdrop and how dark it is, one row: off, 10 to 100 %; a confirm switches it, as dark as it was", function()
    local at = { page = "meter", inside = true, rows = { meter = "backdrop" } }
    local function did(s, a)
        local what = SettingsView.act(s, at, a)
        if what == nil then return "" end
        local out = {}
        for _, x in ipairs(what.set) do
            out[#out + 1] = x[1] .. " " .. tostring(x[2])
            eq(s:set(x[1], x[2]), true, "accepted")
        end
        return table.concat(out, ", ")
    end
    for _, opacity in ipairs({ 0.1, 0.23, 0.6, 0.78, 1 }) do
        for _, halo in ipairs({ true, false }) do
            local s = make_settings({ halo = halo, opacity = opacity })
            local m = row_of(build(s), "backdrop")
            local shown = string.format("%d%%", math.floor(opacity * 100 + 0.5))
            eq(m.value, halo and shown or "Off", "how it reads"); eq(m.on, halo, "whether it is there")
            eq(did(s, { activate = true }), "halo " .. tostring(not halo), "a confirm")
            eq(row_of(build(s), "backdrop").value, halo and "Off" or shown, "as dark as it was")
        end
    end
    local s = make_settings({ halo = false })
    eq(did(s, { step = -1 }), "", "off: nothing under it")
    eq(did(s, { step = 1 }), "halo true, opacity 0.1", "the least")
    eq(did(s, { step = 1 }), "halo true, opacity 0.2", "a mark more")
    eq(did(s, { step = -1 }), "halo true, opacity 0.1", "back"); eq(did(s, { step = -1 }), "halo false", "and off")
    eq(s.values.opacity, 0.1, "how dark it was stays")
    s:set("halo", true); s:set("opacity", 0.12)
    eq(did(s, { step = -1 }), "halo true, opacity 0.1", "one between two marks goes to the least first")
    s:set("opacity", 0.97)
    eq(did(s, { step = 1 }), "halo true, opacity 1.0", "the most"); eq(did(s, { step = 1 }), "", "nothing over it")
end)

-- The rows of a page with the settings `saved`, in order.
local function rows_of(id, saved)
    local s = make_settings(saved)
    local out, m = {}, build(s)
    for gi, page in ipairs(m.pages) do
        local there = {}
        for _, r in ipairs(page.rows) do
            there[r.key] = true
            if page.id == id then out[#out + 1] = r.key end
        end
        for _, key in ipairs(SettingsView.GROUPS[gi].keys) do
            eq(SettingsView.shown(s, key), there[key] == true, key .. ": as the model has it")
        end
    end
    return table.concat(out, " ")
end

test("only the rows that do something now are there", function()
    eq(rows_of("meter", {}), "when_shown summary_autohide backdrop meter_size bar_size move_meter", "the meter's")
    eq(SettingsView.shown(make_settings(), "no_such_row"), false, "no row")
    for _, gone in ipairs({ "renderer", "bar_px", "outline", "shadow", "hidden_stats_size", "reset",
            "scale" }) do
        eq(SettingsView.shown(make_settings({ renderer = "imgui" }), gone), false, gone .. " is no row any more")
    end
    -- the summary's time to hide: not where the end of a fight hides the window
    for pair, there in pairs({ ["true true"] = true, ["true false"] = false, ["false true"] = true,
                               ["false false"] = true }) do
        local a, b = pair:match("(%S+) (%S+)")
        eq(rows_of("meter", { meter_in_fight = a == "true", summary_after_fight = b == "true" })
            :find("summary_autohide", 1, true) ~= nil, there, "a time for the summary with " .. pair)
    end
    -- the damage numbers' size; the health numbers' size: theirs, the player's and the timers'
    local all = "hit_numbers damage_numbers_size boss_hp_numbers enemy_hp_numbers player_numbers enemy_hp_size"
    eq(rows_of("numbers", {}), all, "all of them")
    eq(rows_of("numbers", { damage_numbers = false }), (all:gsub("damage_numbers_size ", "")), "no damage numbers")
    local none = { boss_hp_numbers = "off", enemy_hp_numbers = "off", player_numbers = "off", meal_time = "off",
        ailment_time = "off" }
    eq(rows_of("numbers", none), (all:gsub(" enemy_hp_size", "")), "nothing has it")
    for key, value in pairs({ boss_hp_numbers = "percent", enemy_hp_numbers = "all", player_numbers = "current_max",
                              meal_time = "number", ailment_time = "picture" }) do
        local was = none[key]
        none[key] = value
        eq(rows_of("numbers", none), all, key .. " has it")
        none[key] = was
    end
    none.signs_status = "all"
    eq(rows_of("numbers", none), (all:gsub(" enemy_hp_size", "")), "the buildup has not")
    -- the hints: a size while one of them is on
    local hints = "signs_weak signs_resist signs_status"
    for _, weak in ipairs({ true, false }) do
        for _, resist in ipairs({ true, false }) do
            for _, status in ipairs({ "off", "one", "all" }) do
                eq(rows_of("enemy", { signs_weak = weak, signs_resist = resist, signs_status = status }),
                    hints .. ((weak or resist or status ~= "off") and " enemy_plate_size" or ""),
                    tostring(weak) .. " " .. tostring(resist) .. " " .. status)
            end
        end
    end
    -- the keys are always there: none can be taken twice, whatever it does now
    eq(rows_of("keys", { journal = false }), "toggle_key journal_key settings_key pad_open", "without a journal")
    eq(rows_of("general", { journal = false }), "language fight_journal debug", "nor here")
end)

test("the help of every row, in both languages, in words a player knows", function()
    for _, lang in ipairs({ "ru", "en" }) do
        local s = make_settings({ enemy_hp_numbers = "off" })
        for _, page in ipairs(build(s, lang).pages) do
            for _, r in ipairs(page.rows) do
                local what = lang .. " " .. r.key .. ": " .. r.help
                eq(#r.help > 10 and r.help:find("setting_", 1, true) == nil and r.help:find("%%[sd]") == nil, true,
                    what)
                -- a full stop, at the most with a bracket or a quotation mark after it
                eq(r.help:gsub("”$", ""):gsub("%)$", ""):sub(-1), ".", what)
                eq(r.label:find("setting_", 1, true), nil, r.label)
                for _, word in ipairs({ "REFramework", "HP", "imgui", "статус", "Статус", "Status" }) do
                    eq(r.help:find(word, 1, true), nil, what); eq(r.label:find(word, 1, true), nil, r.label)
                end
            end
        end
    end
    local s = make_settings({ enemy_hp_numbers = "off", toggle_key = 0x4D })
    local function help(key) return row_of(build(s, "ru"), key).help end
    for value, words in pairs({ off = "выключены", current = "текущее здоровье",
        current_max = "текущее и максимальное здоровье", percent = "здоровье в процентах",
        current_percent = "текущее здоровье числом и в процентах",
        all = "текущее и максимальное здоровье и процент" }) do
        s:set("boss_hp_numbers", value); s:set("enemy_hp_numbers", value)
        eq(help("boss_hp_numbers"), "Цифры справа от шкалы здоровья босса. Сейчас: " .. words .. ".", value)
        eq(help("enemy_hp_numbers"), "Цифры над головами врагов. Сейчас: " .. words .. ".", value)
    end
    for value, words in pairs({ off = "выключены", current_max = "сколько есть и максимум",
        current_max_full = "сколько есть и максимум, а в скобках полный максимум, если часть его потеряна" }) do
        s:set("player_numbers", value)
        eq(help("player_numbers"), "Цифры у ваших шкал здоровья и выносливости. Сейчас: " .. words .. ".", value)
    end
    s:set("player_numbers", "current_max_full")
    eq(row_of(build(s, "en"), "player_numbers").help:match("Now: (.+)$"), "current and maximum; in parentheses, the "
        .. "full maximum if part of it is lost.", "in English")
    eq(help("when_shown"):find("Клавиша M покажет", 1, true) ~= nil, true, "the key it is")
    eq(help("meal_time"):find("слева от значков", 1, true) ~= nil, true, "where the timer is")
    eq(row_of(build(s, "en"), "meal_time").help:find("beside the status icons", 1, true) ~= nil, true, "too")
    eq(help("ailment_time"):find("у значков", 1, true) ~= nil, true, "where the other timer is")
    -- what each value of the debilitations gives, by its name
    for lang, names in pairs({ ru = { "Один: ", "Все: " }, en = { "One: ", "All: " } }) do
        local words = row_of(build(s, lang), "signs_status").help
        for i, value in ipairs({ "one", "all" }) do
            s:set("signs_status", value)
            local r = row_of(build(s, lang), "signs_status")
            eq(r.value .. ": ", names[i], lang .. " " .. value); eq(r.help, words, "the same words for every value")
            eq(words:find(names[i], 1, true) ~= nil, true, words)
        end
    end
end)

-- The rows with a slider, and how the file names their numbers.
local SIZES = { "meter_size", "bar_size", "enemy_hp_size", "damage_numbers_size", "enemy_plate_size" }

test("the sliders: eleven marks, 100 % of a size in the middle, the backdrop's from off to 100 %", function()
    local function at(key, saved)
        local slider = SettingsView.slider(make_settings(saved), key)
        return slider.at, slider.value
    end
    for _, key in ipairs(SIZES) do
        -- a number in the file, where its slider stands, what it says; also between two marks and past both ends
        for _, x in ipairs({ { 0.5, 0, "50%" }, { 1, 5, "100%" }, { 1.5, 10, "150%" }, { 1.05, 5.5, "105%" },
                { 0.55, 0.5, "55%" }, { 1.1, 6, "110%" }, { 1.72, 10, "172%" }, { 0.45, 0, "50%" }, { 0.2, 0, "50%" },
                { "abc", 5, "100%" }, { 0 / 0, 5, "100%" } }) do
            local saved = { [key] = x[1] }
            local where, value = at(key, saved)
            near(where, x[2], 1e-9, key .. " " .. tostring(x[1]))
            eq(row_of(build(make_settings(saved)), key).value, x[3], key .. ": the real number beside it")
            near(value, tonumber((x[3]:gsub("%%", ""))) / 100, 1e-9, key .. ": as it is")
        end
        local most = key == "meter_size" and 2 or 3
        local where, value = at(key, { [key] = 3 })
        eq(where, 10, key .. " 300 %: at the right end"); eq(value, most, "as far as the file may go")
        near(at(key, { [key] = math.huge }), 10, 1e-9, "endless")
    end
    for _, x in ipairs({ { 0.1, 1 }, { 0.5, 5 }, { 0.78, 7.8 }, { 1, 10 }, { 7, 10 }, { 0, 1 }, { "abc", 6 } }) do
        local where = at("backdrop", { halo = true, opacity = x[1] })
        near(where, x[2], 1e-9, "the backdrop at " .. tostring(x[1]))
        eq(at("backdrop", { halo = false, opacity = x[1] }), 0, "off: at the left end")
    end
    -- the rows have them, and no others
    local m = build(make_settings({ halo = true, opacity = 0.78 }))
    for _, page in ipairs(m.pages) do
        for _, r in ipairs(page.rows) do
            local want = r.key == "backdrop"
            for _, key in ipairs(SIZES) do want = want or r.key == key end
            eq(r.slider ~= nil, want, r.key .. ": a slider")
            eq(SettingsView.slider(make_settings(), r.key) ~= nil, want, r.key .. ": asked for by itself")
        end
    end
    near(row_of(m, "backdrop").slider.at, 7.8, 1e-9, "the same")
    eq(SettingsView.slider(make_settings(), "no_such_row"), nil, "no row")
end)

test("a step of a slider goes to the nearest mark that way; the file's own number stays until then", function()
    for _, key in ipairs(SIZES) do
        for _, x in ipairs({ { 1, 0.9, 1.1 }, { 1.05, 1.0, 1.1 }, { 1.1, 1.0, 1.2 }, { 1.11, 1.1, 1.2 },
                { 1.19, 1.1, 1.2 }, { 0.5, nil, 0.6 }, { 0.55, 0.5, 0.6 }, { 1.45, 1.4, 1.5 }, { 1.5, 1.4, nil },
                { 1.51, 1.5, nil }, { 1.1 + 1e-12, 1.0, 1.2 }, { 1.1 - 1e-12, 1.0, 1.2 },
                { 1.8, 1.5, nil }, { 3, 1.5, nil }, { "abc", 0.9, 1.1 } }) do
            local s = make_settings({ [key] = x[1] })
            local was = s.values[key]
            build(s)
            eq(SettingsView.step(s, key, -1), x[2], key .. " " .. tostring(x[1]) .. " left")
            eq(SettingsView.step(s, key, 1), x[3], key .. " " .. tostring(x[1]) .. " right")
            eq(s.values[key], was, "neither the screen nor asking rounds it"); eq(s.dirty, false, "or writes it")
        end
        -- the whole way there and back, no float dust: each number is the nearest to what it says
        local s = make_settings({ [key] = 0.5 })
        for n = 6, 15 do
            s:set(key, SettingsView.step(s, key, 1))
            eq(s.values[key], n / 10, key .. ": mark by mark")
        end
        eq(SettingsView.step(s, key, 1), nil, "150 % is the last")
        for n = 14, 5, -1 do
            s:set(key, SettingsView.step(s, key, -1))
            eq(s.values[key], n / 10, key .. ": and back")
        end
    end
end)

test("Left/Right: a switch flips, a choice wraps round, a number steps within its limits", function()
    local s = make_settings(every_part())
    local step = SettingsView.step
    -- switches
    eq(step(s, "debug", 1), true, "off: Right turns it on"); eq(step(s, "debug", -1), true, "and Left")
    eq(step(s, "signs_weak", 1), false, "on: off")
    -- choices go round
    eq(step(s, "language", 1), "en", "auto -> en"); eq(step(s, "language", -1), "ru", "auto <- ru (round)")
    s:set("language", "ru")
    eq(step(s, "language", 1), "auto", "ru -> auto (round)"); eq(step(s, "language", -1), "en", "ru <- en")
    -- numbers: the step of each
    local want = { summary_autohide = 1, backdrop = 0.1, meter_size = 0.1, bar_size = 0.1, enemy_hp_size = 0.1,
        damage_numbers_size = 0.1, enemy_plate_size = 0.1 }
    for key, by in pairs(want) do near(SettingsView.STEPS[key], by, 1e-12, "the step of " .. key) end
    for key in pairs(SettingsView.STEPS) do eq(want[key] ~= nil, true, key .. " is a number with a step") end
    for _, row in ipairs(SettingsView.ROWS) do
        if row.kind == "number" then eq(SettingsView.STEPS[row.key] ~= nil, true, row.key .. " has a step") end
    end
    eq(step(s, "move_meter", 1), nil, "an action has none")
    -- seconds: a whole number within its limits, at an end there is no step
    eq(step(s, "summary_autohide", 1), 1, "0 + 1 s")
    eq(math.type(step(s, "summary_autohide", 1)), "integer", "a whole number")
    eq(step(s, "summary_autohide", -1), nil, "0 is the least")
    s:set("summary_autohide", 600); eq(step(s, "summary_autohide", 1), nil, "600 is the most")
    -- the HP numbers go round their six formats, each on its own
    local order = { "off", "current", "current_max", "percent", "current_percent", "all" }
    for _, key in ipairs({ "enemy_hp_numbers", "boss_hp_numbers" }) do
        eq(step(s, key, 1), "off", key .. ": all -> off (round)")
        eq(step(s, key, -1), "current_percent", key .. ": all <- current_percent")
        for i, value in ipairs(order) do
            s:set(key, value)
            eq(step(s, key, 1), order[i % #order + 1], value .. " -> the next")
            eq(step(s, key, -1), order[(i - 2) % #order + 1], value .. " <- the previous")
        end
    end
    -- the player's go round their three, the timers their four
    eq(step(s, "player_numbers", 1), "off", "with the full max -> off (round)")
    eq(step(s, "player_numbers", -1), "current_max", "<- with the max")
    s:set("player_numbers", "off")
    eq(step(s, "player_numbers", 1), "current_max", "off -> with the max")
    eq(step(s, "player_numbers", -1), "current_max_full", "off <- with the full max (round)")
    eq(step(s, "meal_time", 1), "off", "both -> off"); eq(step(s, "meal_time", -1), "number", "both <- the number")
    eq(step(s, "ailment_time", 1), "off", "both -> off")
    eq(step(s, "ailment_time", -1), "number", "both <- the number")
    -- a key row has no step: a confirm waits for a key
    eq(step(s, "toggle_key", 1), nil, "a key"); eq(step(s, "settings_key", -1), nil, "the settings key")
    -- every step from every row is something the settings take
    local s2 = make_settings()
    for _, row in ipairs(SettingsView.ROWS) do
        for _, dir in ipairs({ -1, 1 }) do
            local id = SettingsView.GROUPS[row.group].id
            local what = SettingsView.act(s2, { page = id, inside = true, rows = { [id] = row.key } }, { step = dir })
            for _, x in ipairs(what and what.set or {}) do
                eq(s2:set(x[1], x[2]), true, row.key .. " " .. dir .. " is accepted")
            end
        end
    end
end)

test("a row reset before the settings were turned to the display is as in a new install, and stays so", function()
    local files = {
        ["of this version"] = { meter_size = 1.2, window_x = 900, window_y = 500 },
        ["of 1.0.2"] = { scale = 1, window_x = 900, window_y = 500 },
        ["of 1.0.2, never moved"] = { scale = 1, window_x = 40, window_y = 300 },
        ["none"] = {},
    }
    for _, f in ipairs({ 2 / 3, 1, 4 / 3, 2 }) do
        local new = make_settings({})
        new:follow_display(f)
        for what, file in pairs(files) do
            what = what .. " at " .. f
            local s = make_settings(file)
            for _, key in ipairs({ "move_meter", not file.scale and "meter_size" or nil }) do
                for _, x in ipairs(SettingsView.reset_row(s, key)) do eq(s:set(x[1], x[2]), true, x[1]) end
                eq(#SettingsView.reset_row(s, key), 0, what .. ": " .. key .. " is as new")
            end
            for _, when in ipairs({ "at once", "in the world" }) do
                for _, key in ipairs({ "window_x", "window_y", not file.scale and "meter_size" or nil }) do
                    eq(s.values[key], new.values[key], what .. ", " .. when .. ": " .. key)
                end
                eq(s.placed, false, what .. ", " .. when .. ": no place of the player's")
                s:follow_display(f)
            end
            eq(s.followed, true, what .. ": it has had its turn")
        end
    end
end)

test("the reset of one row: what a new install has, of a table's row the chosen cell alone", function()
    local other = { language = "ru", toggle_key = 0x41, journal_key = 0x42, settings_key = 0x43, summary_autohide = 5,
        window_x = 900, window_y = 800, opacity = 0.5, meter_size = 1.5, pad_open = "off",
        bar_size = 2.0, enemy_hp_numbers = "off", boss_hp_numbers = "percent", enemy_hp_size = 2.0, meal_time = "off",
        ailment_time = "off", damage_numbers_style = "plates", damage_numbers_size = 2.0, signs_status = "off",
        enemy_plate_size = 2.0, player_numbers = "off" }
    for key, default in pairs(Settings.DEFAULTS) do
        if type(default) == "boolean" then other[key] = not default end
    end
    local function sets(s, key, col)
        local out = {}
        for i, x in ipairs(SettingsView.reset_row(s, key, col)) do
            eq(s:set(x[1], x[2]), true, key .. " is accepted")
            out[i] = x[1] .. " " .. tostring(x[2])
        end
        return table.concat(out, ", ")
    end
    local s = make_settings(other)
    s:follow_display(4 / 3)
    for key, want in pairs({ meter_size = "meter_size 1.0", language = "language auto", debug = "debug false",
            fight_journal = "journal true, history_file false",
            when_shown = "meter_in_fight true, summary_after_fight true",
            summary_autohide = "summary_autohide 10", backdrop = "halo true, opacity 0.6", bar_size = "bar_size 1.0",
            move_meter = "window_x nil, window_y nil", hit_numbers = "damage_numbers true, damage_numbers_style rise",
            signs_status = "signs_status one", hidden_rings = "hidden_rings true", meal_time = "meal_time both",
            ailment_time = "ailment_time both", enemy_hp_numbers = "enemy_hp_numbers current_percent",
            boss_hp_numbers = "boss_hp_numbers current_percent", player_numbers = "player_numbers current_max",
            toggle_key = "toggle_key 117", settings_key = "settings_key 119", pad_open = "pad_open l1_r3" }) do
        eq(sets(s, key), want, key); eq(sets(s, key), "", key .. ": nothing more to do")
    end
    -- the table: one cell, the row's other one where the column has none
    eq(sets(s, "section_damage", 2), "summary_damage true", "the second"); eq(s.values.live_damage, false, "alone")
    eq(sets(s, "section_damage", 1), "live_damage true", "the first")
    eq(sets(s, "section_heal"), "live_heal true", "none told: the first")
    eq(sets(s, "section_taken", 2), "live_taken false", "only in a fight")
    eq(sets(s, "section_enemies", 1), "summary_enemies false", "only after it")
    eq(sets(s, "section_other", 1), "live_other false"); eq(sets(s, "section_other", 2), "summary_other false")
    -- the rest of them, until all is as new
    for _, row in ipairs(SettingsView.ROWS) do
        for col = 1, 2 do sets(s, row.key, col) end
    end
    local new = make_settings()
    new:follow_display(4 / 3)
    for key, value in pairs(new.values) do eq(s.values[key], value, key .. ": as a new install has it") end
    eq(s.placed, false, "the meter where nobody has put it")
    -- a meter the player has moved is another thing than a new install has, wherever it is
    s:set("window_x", new.values.window_x); s:set("window_y", new.values.window_y)
    eq(sets(s, "move_meter"), "window_x nil, window_y nil", "also at the same place"); eq(s.placed, false)
    -- a key another one has now cannot be taken back: that would be a second row
    s:set("toggle_key", 0x41); s:set("journal_key", 0x75)
    eq(sets(s, "toggle_key"), "", "F6 is the journal's"); eq(s.values.toggle_key, 0x41, "as it was")
    eq(sets(s, "journal_key"), "journal_key 118", "first that one")
    eq(sets(s, "toggle_key"), "toggle_key 117", "then it")
    eq(sets(s, "no_such_row"), "", "no row")
end)

-- Where the choice is and what was asked for after the actions, one after another, from `at`.
local function act(s, at, ...)
    local what
    for _, a in ipairs({ ... }) do what = SettingsView.act(s, at, a) end
    local page, key, col = SettingsView.place(s, at)
    local where = SettingsView.GROUPS[page].id .. (at.inside and " > " or " | ") .. key .. (col and " " .. col or "")
    if what == nil then return where end
    if what.set == nil then
        return where .. " : " .. (what.leave and "leave" or what.run and "run " .. what.run or "wait " .. what.wait)
    end
    local sets = {}
    for i, x in ipairs(what.set) do sets[i] = x[1] .. " = " .. tostring(x[2]) end
    return where .. " : " .. table.concat(sets, ", ")
end

local UP, DOWN, LEFT, RIGHT = { select_step = -1 }, { select_step = 1 }, { step = -1 }, { step = 1 }
local ENTER, BACK = { activate = true }, { back = true }

test("among the pages: up and down stop at the ends, confirm and right go in, back leaves", function()
    local s = make_settings()
    local at = {}
    eq(act(s, at), "general | language", "nothing told: the first page and row")
    eq(act(s, at, UP), "general | language", "up on the first"); eq(act(s, at, LEFT), "general | language", "left")
    eq(act(s, at, DOWN), "meter | when_shown", "down")
    eq(act(s, at, RIGHT), "meter > when_shown", "right goes in and changes nothing")
    eq(act(s, at, BACK), "meter | when_shown", "back to the pages")
    eq(act(s, at, ENTER), "meter > when_shown", "confirm goes in and changes nothing")
    eq(act(s, at, BACK, BACK), "meter | when_shown : leave", "back once more leaves the window")
    for _ = 1, 9 do act(s, at, DOWN) end
    eq(act(s, at), "keys | toggle_key", "down stops at the last page")
end)

test("among the rows: up and down over the rows there are, each page remembers its own", function()
    local s = make_settings()
    local at = { page = "meter", inside = true }
    eq(act(s, at, UP), "meter > when_shown", "up on the first")
    eq(act(s, at, DOWN, DOWN, DOWN, DOWN), "meter > bar_size", "one after another")
    eq(act(s, at, DOWN, DOWN), "meter > move_meter", "to the last")
    eq(act(s, at, UP), "meter > bar_size", "the way back too")
    eq(act(s, at, BACK, DOWN, DOWN, DOWN, RIGHT, DOWN), "enemy > signs_resist", "another page")
    eq(act(s, at, BACK, UP, UP, UP), "meter | bar_size", "the page is on its row")
    eq(act(s, at, DOWN, DOWN, DOWN, ENTER), "enemy > signs_resist", "and the other on its own")
    for _ = 1, 9 do act(s, at, DOWN) end
    eq(act(s, at), "enemy > enemy_plate_size", "down stops at the last row")
    -- what an older load or a hand left there
    eq(act(s, { page = "look", inside = true, rows = 5, col = 9 }), "general > language", "no such page")
    eq(act(s, { page = "journal", rows = { journal = "history_file" } }), "general | language", "a page that was")
    eq(act(s, { page = "meter", rows = { meter = "gone" } }), "meter | when_shown", "no such row")
end)

test("the chosen row stays as rows below it come and go; one that goes gives way to the nearest above", function()
    local s = make_settings()
    local function change(at, a)
        local what = SettingsView.act(s, at, a)
        for _, x in ipairs(what.set) do s:set(x[1], x[2]) end
        return act(s, at)
    end
    local at = { page = "enemy", inside = true, rows = { enemy = "signs_status" } }
    for _, value in ipairs({ "all", "off", "one" }) do
        eq(change(at, RIGHT), "enemy > signs_status", value); eq(s.values.signs_status, value, "changed")
    end
    at = { page = "meter", inside = true }
    for _ = 1, 4 do eq(change(at, RIGHT), "meter > when_shown", "round all four") end
    -- its last sign off: the size under it goes
    at = { page = "enemy", inside = true, rows = { enemy = "enemy_plate_size" } }
    s:set("signs_weak", false); s:set("signs_resist", false); s:set("signs_status", "off")
    eq(act(s, at), "enemy > signs_status", "the nearest above"); s:set("signs_weak", true)
    eq(act(s, at), "enemy > enemy_plate_size", "there again: chosen again")
    -- one from an older version
    at = { page = "meter", inside = true, rows = { meter = "outline" } }
    eq(act(s, at), "meter > when_shown", "gone: the first")
end)

test("left, right and confirm on a value: a switch, a choice, a number, a key", function()
    local s = make_settings(every_part())
    local function on(page, key) return { page = page, inside = true, rows = { [page] = key } } end
    eq(act(s, on("general", "debug"), RIGHT), "general > debug : debug = true", "a switch by an arrow")
    eq(act(s, on("general", "debug"), ENTER), "general > debug : debug = true", "and by confirm")
    eq(act(s, on("numbers", "boss_hp_numbers"), LEFT), "numbers > boss_hp_numbers : "
        .. "boss_hp_numbers = current_percent", "a choice")
    eq(act(s, on("numbers", "boss_hp_numbers"), ENTER), "numbers > boss_hp_numbers", "not by confirm")
    eq(act(s, on("numbers", "hit_numbers"), RIGHT), "numbers > hit_numbers : damage_numbers = true, "
        .. "damage_numbers_style = plates", "one of two settings")
    eq(act(s, on("meter", "bar_size"), RIGHT), "meter > bar_size : bar_size = 1.1", "a number")
    eq(act(s, on("meter", "bar_size"), ENTER), "meter > bar_size", "not by confirm")
    eq(act(s, on("meter", "summary_autohide"), LEFT), "meter > summary_autohide", "at its end")
    eq(act(s, on("keys", "journal_key"), ENTER), "keys > journal_key : wait journal_key", "a key waits")
    eq(act(s, on("keys", "journal_key"), RIGHT), "keys > journal_key", "and has no steps")
    eq(act(s, on("meter", "move_meter"), ENTER), "meter > move_meter : run move_meter", "an action is run")
    eq(act(s, on("meter", "move_meter"), RIGHT), "meter > move_meter", "by confirm alone")
    eq(act(s, { page = "general" }, { row = "move_meter", activate = true }), "meter > move_meter",
        "nor by a click from among the pages")
    eq(act(s, on("meter", "bar_size"), { row = "move_meter", activate = true }), "meter > move_meter : run move_meter",
        "by one among the rows")
end)

test("the table: left and right choose the column, confirm flips it, a section without one is passed", function()
    local s = make_settings(every_part())
    local at = { page = "sections", inside = true }
    eq(act(s, at), "sections > section_enemies 2", "only after a fight")
    eq(act(s, at, ENTER), "sections > section_enemies 2 : summary_enemies = false", "its switch")
    eq(act(s, at, LEFT), "sections > section_enemies 2", "none to go to")
    eq(act(s, at, DOWN), "sections > section_damage 1", "both: the column wanted")
    eq(act(s, at, LEFT), "sections > section_damage 1", "the first")
    eq(act(s, at, RIGHT), "sections > section_damage 2", "the second"); eq(at.col, 2, "it is remembered")
    eq(act(s, at, ENTER), "sections > section_damage 2 : summary_damage = false", "flipped")
    eq(act(s, at, RIGHT), "sections > section_damage 2", "no third")
    eq(act(s, at, DOWN), "sections > section_taken 1", "only in a fight")
    eq(act(s, at, ENTER), "sections > section_taken 1 : live_taken = false", "its switch")
    eq(act(s, at, DOWN), "sections > section_heal 2", "back in the column that was chosen")
end)

test("the mouse: a page, a row, a cell, an arrow, from the pages and among the rows", function()
    local s = make_settings(every_part())
    local at = {}
    eq(act(s, at, { page = page_of("numbers") }), "numbers | hit_numbers", "a page is chosen")
    eq(act(s, at, { page = page_of("numbers") }), "numbers > hit_numbers", "the chosen one is gone into")
    eq(act(s, { page = "hidden_stats", inside = true }, { row = "hidden_rings", activate = true }),
        "hidden_stats > hidden_rings : hidden_rings = false", "a switch is chosen and flips")
    eq(act(s, at, { row = "player_numbers", activate = true }), "numbers > player_numbers", "a choice is only chosen")
    eq(act(s, at, { row = "enemy_hp_size" }), "numbers > enemy_hp_size", "a number is chosen")
    eq(act(s, at, { row = "enemy_hp_size", step = 1 }), "numbers > enemy_hp_size : enemy_hp_size = 1.1", "its arrow")
    act(s, at, BACK)
    eq(act(s, at, { row = "hidden_rings", activate = true }), "hidden_stats > hidden_rings",
        "from among the pages a row is only gone into")
    act(s, at, BACK)
    eq(act(s, at, { row = "player_numbers", step = -1 }), "numbers > player_numbers : player_numbers = current_max",
        "an arrow there does what it says")
    eq(act(s, at, { row = "section_heal", col = 2, activate = true }), "sections > section_heal 2 : "
        .. "summary_heal = false", "a cell")
    eq(act(s, at, { row = "section_other" }), "sections > section_other 2", "a table's row")
    eq(act(s, at, { row = "settings_key", activate = true }), "keys > settings_key : wait settings_key", "a key")
    eq(act(s, at, { page = 99, row = "nothing" }), "keys > settings_key", "neither is there")
end)

i18n.set("en")
T.finish()
