package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The settings window's model (settings_view.lua): its pages and rows, what a row says and whether it has an effect,
-- the steps of the values, and where the choice goes.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")

local function make_settings(saved)
    saved = saved or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- The pages and their rows, an indented one with a "+".
local WANT = {
    { "general", "scale language renderer debug" },
    { "meter", "meter_in_fight summary_after_fight summary_autohide bar_px bar_size shadow outline halo +opacity "
        .. "window_x window_y" },
    { "sections", "section_enemies section_damage section_taken section_heal section_armor section_allies "
        .. "section_other" },
    { "numbers", "damage_numbers +damage_numbers_style +damage_numbers_size boss_hp_numbers enemy_hp_numbers "
        .. "+enemy_hp_size player_numbers" },
    { "enemy", "enemy_info +signs_weak +signs_resist +signs_status +enemy_plate +buildup_bars enemy_plate_size" },
    { "hidden_stats", "hidden_augments hidden_rings hidden_gear hidden_food hidden_camp meal_time "
        .. "hidden_stats_size" },
    { "journal", "journal +history_file" },
    { "keys", "toggle_key journal_key pad_open settings_key" },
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
    choice = "language boss_hp_numbers enemy_hp_numbers damage_numbers_style renderer enemy_info "
        .. "pad_open meal_time",
    key = "toggle_key journal_key settings_key",
    number = "summary_autohide scale opacity shadow bar_px bar_size window_x window_y enemy_hp_size "
        .. "damage_numbers_size enemy_plate_size hidden_stats_size",
    switch = "debug outline halo journal history_file damage_numbers enemy_plate player_numbers "
        .. "hidden_augments hidden_rings hidden_gear hidden_food hidden_camp "
        .. "meter_in_fight summary_after_fight buildup_bars signs_weak signs_resist signs_status",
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

test("pages and rows in order, every setting once: a row or a cell of the table", function()
    eq(#SettingsView.GROUPS, #WANT, "eight pages")
    local n = 0
    for gi, want in ipairs(WANT) do
        local g, rows = SettingsView.GROUPS[gi], {}
        eq(g.id, want[1], "page " .. gi)
        eq(g.table == true, want[1] == "sections", "only the sections are a table")
        for _ in ipairs(g.keys) do
            n = n + 1
            local row = SettingsView.ROWS[n]
            eq(row.group, gi, row.key .. " on page " .. gi)
            rows[#rows + 1] = (row.sub and "+" or "") .. row.key
        end
        eq(table.concat(rows, " "), want[2], "the rows of " .. want[1])
    end
    eq(#SettingsView.ROWS, n, "the rows are the pages' rows")
    local seen, kinds = {}, {}
    local function see(key)
        eq(seen[key], nil, key .. " once")
        seen[key] = true
    end
    for _, row in ipairs(SettingsView.ROWS) do
        kinds[row.key] = row.kind
        if CELLS[row.key] then
            eq(row.kind, "pair", row.key)
            for c = 1, 2 do
                eq(row.cells[c], CELLS[row.key][c], row.key .. " cell " .. c)
                if row.cells[c] then see(row.cells[c]) end
            end
        else
            eq(row.cells, nil, row.key .. " has no cells")
            see(row.key)
        end
    end
    for key in pairs(Settings.DEFAULTS) do
        eq(seen[key], key ~= "scale_by_display" or nil, key .. " is in the window") -- a mark, nothing to choose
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

test("the model: names, values with their units, switches, keys, the table's cells", function()
    local s = make_settings({ window_x = 2935, summary_autohide = 10, scale = 1.05, history_file = true,
        damage_numbers_style = "plates", enemy_hp_numbers = "current_max", halo = true })
    s.drawn_by = "native"
    local function values(lang, want)
        local m = build(s, lang)
        eq(m.title, lang == "ru" and "Настройки" or "Settings", "the title")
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
            eq(page.name .. ": " .. table.concat(out, ", "), want[gi], lang .. " page " .. gi)
        end
        return m
    end
    values("ru", {
        "Общее: Размер 105 %, Язык Как в игре, Чем рисовать Игра, Отладка Выключено",
        "Метр: Открывать в бою Включено, Сводка после боя Включено, Сводка гаснет через 10 с, Полосы 100 %, "
            .. "Подложка Включено, Плотность 78 %, Слева 2935, Сверху 300",
        "Разделы метра: Враги -/Включено, Нанесено Включено/Включено, Получено Включено/-, "
            .. "Лечение Включено/Включено, Поглощено -/Включено, Союзники Включено/Включено, Прочее Включено/Включено",
        "Цифры: Урон по врагам Включено, Вид Плашки, Размер 100 %, Здоровье босса HP, макс. и %, "
            .. "Здоровье врагов HP и макс., Размер 100 %, Моё здоровье Включено",
        "Враг в бою: Показывать Знаки, Слабости Включено, Стойкость Включено, Статус Включено, "
            .. "Плашка врагов Включено, Накопление статусов Включено, Размер 100 %",
        "Скрытые числа: Усилители Включено, Кольца Включено, Оружие и броня Включено, Еда и зелья Включено, "
            .. "Ужин у костра Включено, Таймер еды Значок, Размер 100 %",
        "Журнал: Вести журнал Включено, Сохранять в файл Включено",
        "Клавиши: Метр F6, Журнал F7, Журнал, геймпад L1 + R3, Настройки F8",
    })
    s:set("summary_autohide", 0)
    s:set("live_heal", false)
    local m = values("en", {
        "General: Size 105%, Language Same as game, Drawn by The game, Debug Off",
        "Meter: Opens in a fight On, Summary after a fight On, Summary hides after Never, Bars 100%, Backdrop On, "
            .. "Opacity 78%, Left 2935, Top 300",
        "Meter sections: Enemies -/On, Dealt On/On, Taken On/-, Healing Off/On, Absorbed -/On, Allies On/On, Other On/On",
        "Numbers: Damage to enemies On, Style Plates, Size 100%, Boss health HP, max and %, Enemy health HP and max, "
            .. "Size 100%, My health On",
        "Enemy in a fight: Show Signs, Weaknesses On, Resistances On, Status On, Enemy plate On, Status buildup On, "
            .. "Size 100%",
        "Hidden stats: Augments On, Rings On, Weapons and armor On, Food and potions On, Campfire meal On, "
            .. "Food buff timer Picture, Size 100%",
        "Journal: Keep a journal On, Save to a file On",
        "Keys: Meter F6, Journal F7, Journal, gamepad L1 + R3, Settings F8",
    })
    -- what goes with the values
    eq(row_of(m, "toggle_key").vk, 0x75, "the key itself, for its sign"); eq(row_of(m, "scale").vk, nil, "no key")
    eq(row_of(m, "halo").on, true, "a switch that is on"); eq(row_of(m, "debug").on, false, "off")
    local cells = row_of(m, "section_heal").cells
    eq(cells[1].key .. " " .. tostring(cells[1].on), "live_heal false", "a cell and its switch")
    eq(cells[2].key .. " " .. tostring(cells[2].on), "summary_heal true", "the other")
    eq(row_of(m, "section_enemies").cells[1], false, "no such section in a fight")
    eq(table.concat(m.pages[3].columns, "/"), "In a fight/After it", "the table's columns")
    eq(m.pages[2].columns, nil, "no other page has any")
    -- the names of the rows' values that were not seen yet
    i18n.set("en")
    local function value(key, v)
        eq(s:set(key, v), true, key)
        return row_of(SettingsView.build(s, i18n), key).value
    end
    eq(value("enemy_info", "full"), "Details", "in full"); eq(value("enemy_info", "off"), "Off", "nothing")
    eq(value("boss_hp_numbers", "off"), "Off", "no numbers"); eq(value("boss_hp_numbers", "current"), "HP", "HP")
    eq(value("boss_hp_numbers", "percent"), "%", "a percent")
    eq(value("boss_hp_numbers", "current_percent"), "HP and %", "both")
    eq(value("language", "ru"), "Russian", "a language"); eq(value("renderer", "imgui"), "REFramework", "who draws")
    eq(value("toggle_key", 0xC0), "0xC0", "a key without a name")
end)

test("the summary's time to hide has no effect where the end of a fight hides the window", function()
    local s = make_settings()
    eq(row_of(build(s, "ru"), "summary_autohide").off == true, false, "with one")
    s:set("summary_after_fight", false)
    eq(row_of(build(s, "ru"), "summary_autohide").off, true, "dim")
    eq(SettingsView.off(s, "summary_autohide"), true, "and not to be changed")
    s:set("meter_in_fight", false)
    eq(row_of(build(s, "ru"), "summary_autohide").off == true, false, "the window is the key's alone")
    s:set("summary_after_fight", true)
    eq(row_of(build(s, "ru"), "summary_autohide").off == true, false, "a summary without a meter")
end)

test("the rows of the look that does not draw are not there", function()
    local s = make_settings()
    local function there(by)
        s.drawn_by = by
        local out, m = {}, build(s)
        for _, key in ipairs({ "bar_px", "bar_size", "shadow", "outline", "halo" }) do
            eq(SettingsView.shown(s, key), row_of(m, key) ~= nil, key .. ": as the model has it")
            if row_of(m, key) then out[#out + 1] = key end
        end
        return table.concat(out, " ")
    end
    eq(there("native"), "bar_size halo", "the game draws")
    eq(there("imgui"), "bar_px shadow outline halo", "REFramework draws, though the setting says the game")
    eq(there(nil), "bar_size halo", "not known yet: by the setting")
    s:set("renderer", "imgui")
    eq(there(nil), "bar_px shadow outline halo", "the setting says REFramework")
    eq(SettingsView.shown(s, "no_such_row"), false, "no row")
end)

-- The rows that have no effect with the settings `saved`, in order.
local function off_rows(saved, by)
    local s = make_settings(saved)
    s.drawn_by = by or "native"
    local out, m = {}, build(s)
    for _, page in ipairs(m.pages) do
        for _, r in ipairs(page.rows) do
            eq(r.off, SettingsView.off(s, r.key), r.key .. ": as the model has it")
            eq(r.help:find("Has no effect now.", 1, true) ~= nil, r.off, r.key .. ": its help says so")
            if r.off then out[#out + 1] = r.key end
        end
    end
    return table.concat(out, " ")
end

test("a row without an effect stays, dim, and its help says so", function()
    -- the hidden stats are a part of the game's own block when it draws: no size of their own
    local size = " hidden_stats_size"
    eq(off_rows({}), "opacity enemy_plate buildup_bars" .. size, "as the mod comes")
    eq(off_rows({}, "imgui"), "opacity enemy_plate buildup_bars", "the old look's panel has a size")
    eq(off_rows({ halo = true, enemy_info = "full" }), "signs_weak signs_resist signs_status" .. size,
        "the backdrop has an opacity, the full view its parts")
    eq(off_rows({ enemy_info = "full" }, "imgui"), "opacity signs_weak signs_resist signs_status",
        "without one it has none; the old look's bars, shadow and outline always have an effect")
    local rest = "opacity enemy_plate buildup_bars"
    eq(off_rows({ damage_numbers = false }), "opacity damage_numbers_style damage_numbers_size enemy_plate buildup_bars"
        .. size, "no damage numbers")
    -- the campfire's numbers are as large as the game's words in both looks: no size without the other four
    local parts = { hidden_augments = false, hidden_rings = false, hidden_gear = false, hidden_food = false }
    eq(off_rows(parts), rest .. size, "no hidden stats but the campfire's")
    eq(off_rows(parts, "imgui"), rest .. size, "nor in the old look")
    for key in pairs(parts) do
        parts[key] = true
        eq(off_rows(parts, "imgui"), rest, key .. " alone has a size")
        parts[key] = false
    end
    eq(off_rows({ enemy_info = "off" }), "opacity signs_weak signs_resist signs_status enemy_plate buildup_bars "
        .. "enemy_plate_size" .. size, "nothing of the enemies")
    eq(off_rows({ signs_weak = false, signs_resist = false }), rest .. size, "one sign left has a size")
    eq(off_rows({ signs_weak = false, signs_resist = false, signs_status = false }), rest .. " enemy_plate_size" .. size,
        "no sign left")
    eq(off_rows({ halo = true, enemy_info = "full", enemy_plate = false }),
        "signs_weak signs_resist signs_status enemy_plate_size" .. size, "no plate")
    -- the size of the health numbers: theirs, the player's and the buildup's
    local none = { halo = true, boss_hp_numbers = "off", enemy_hp_numbers = "off", player_numbers = false,
        enemy_info = "full", meal_time = "off" }
    local signs = "signs_weak signs_resist signs_status" .. size
    eq(off_rows(none), signs, "the buildup has it"); none.buildup_bars = false
    eq(off_rows(none), "enemy_hp_size " .. signs, "nothing has it"); none.player_numbers = true
    eq(off_rows(none), signs, "the player's numbers have it"); none.player_numbers, none.boss_hp_numbers = false, "all"
    eq(off_rows(none), signs, "the boss's"); none.boss_hp_numbers, none.meal_time = "off", "picture"
    eq(off_rows(none), signs, "the food buff timer's")
    -- the journal's rows keep their effect with the journal off: the history is the summaries' too
    eq(off_rows({ journal = false }), rest .. size, "the history")
end)

test("the help of every row, in both languages", function()
    local s = make_settings({ enemy_hp_numbers = "off", boss_hp_numbers = "current_percent" })
    for _, lang in ipairs({ "ru", "en" }) do
        local m = build(s, lang)
        for _, page in ipairs(m.pages) do
            for _, r in ipairs(page.rows) do
                eq(#r.help > 10 and r.help:find("^setting_") == nil and r.help:find("%%[sd]") == nil, true,
                    lang .. " " .. r.key .. ": " .. r.help)
                eq(r.help:sub(-1), ".", r.key .. " ends with a stop")
            end
        end
    end
    local m = build(s, "ru")
    eq(row_of(m, "boss_hp_numbers").help, "Числа на полосе босса. Сейчас: 12\u{A0}340\u{A0}·\u{A0}69%.",
        "as the numbers look, held together")
    eq(row_of(m, "enemy_hp_numbers").help, "Числа над врагами. Сейчас: выключено.", "none")
    eq(row_of(m, "opacity").help, "Насколько тёмная подложка. Сейчас не действует.", "no effect")
    eq(row_of(m, "section_other").help, "Сюда же входят падения и среда.", "a section's own")
end)

test("Left/Right: a switch flips, a choice wraps round, a number steps within its limits", function()
    local s = make_settings()
    local step = SettingsView.step
    -- switches
    eq(step(s, "debug", 1), true, "off: Right turns it on"); eq(step(s, "debug", -1), true, "and Left")
    eq(step(s, "outline", 1), false, "on: off")
    -- choices go round
    eq(step(s, "language", 1), "en", "auto -> en"); eq(step(s, "language", -1), "ru", "auto <- ru (round)")
    s:set("language", "ru")
    eq(step(s, "language", 1), "auto", "ru -> auto (round)"); eq(step(s, "language", -1), "en", "ru <- en")
    -- numbers: the step of each, from the defaults
    local want = { summary_autohide = 1, window_x = 10, window_y = 10, opacity = 0.05, scale = 0.05,
        shadow = 0.1, bar_px = 1, bar_size = 0.1, enemy_hp_size = 0.1, damage_numbers_size = 0.1,
        enemy_plate_size = 0.1, hidden_stats_size = 0.1 }
    for key, by in pairs(want) do near(SettingsView.STEPS[key], by, 1e-12, "the step of " .. key) end
    for key in pairs(SettingsView.STEPS) do eq(want[key] ~= nil, true, key .. " is a number with a step") end
    for _, row in ipairs(SettingsView.ROWS) do
        if row.kind == "number" then eq(SettingsView.STEPS[row.key] ~= nil, true, row.key .. " has a step") end
    end
    eq(step(s, "window_x", 1), 50, "40 + 10"); eq(step(s, "window_y", -1), 290, "300 - 10")
    eq(step(s, "summary_autohide", 1), 1, "0 + 1 s")
    eq(math.type(step(s, "summary_autohide", 1)), "integer", "a whole number")
    eq(step(s, "bar_px", 1), 4, "3 + 1")
    near(step(s, "opacity", 1), 0.83, 1e-12, "0.78 + 0.05"); near(step(s, "opacity", -1), 0.73, 1e-12, "0.78 - 0.05")
    near(step(s, "scale", 1), 1.05, 1e-12, "1 + 0.05"); near(step(s, "shadow", 1), 0.9, 1e-12, "0.8 + 0.1")
    eq(step(s, "shadow", 1), 0.9, "no float dust: exactly 0.9")
    -- clamped by the limits; at an end there is no step
    eq(step(s, "summary_autohide", -1), nil, "0 is the least")
    s:set("summary_autohide", 600); eq(step(s, "summary_autohide", 1), nil, "600 is the most")
    s:set("scale", 2); eq(step(s, "scale", 1), nil, "scale 2 is the most")
    s:set("scale", 1.98); near(step(s, "scale", 1), 2, 1e-12, "a step past the end stops at it")
    s:set("opacity", 0.22); near(step(s, "opacity", -1), 0.2, 1e-12, "and at the least")
    s:set("window_x", 5); eq(step(s, "window_x", -1), 0, "window_x stops at 0")
    s:set("bar_px", 8); eq(step(s, "bar_px", 1), nil, "bar_px 8")
    s:set("shadow", 1); eq(step(s, "shadow", 1), nil, "shadow 1")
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
    -- the sizes: 10 % a step, from 50 % to 300 %, no float dust
    for _, key in ipairs({ "enemy_hp_size", "damage_numbers_size", "enemy_plate_size", "hidden_stats_size",
                           "bar_size" }) do
        eq(step(s, key, 1), 1.1, key .. ": 1 + 0.1"); eq(step(s, key, -1), 0.9, "1 - 0.1")
        s:set(key, 1.1); eq(step(s, key, 1), 1.2, "1.1 + 0.1 is exactly 1.2")
        s:set(key, 2.95); eq(step(s, key, 1), 3, "a step past the end stops at it")
        s:set(key, 3); eq(step(s, key, 1), nil, "300 % is the most")
        s:set(key, 0.5); eq(step(s, key, -1), nil, "50 % is the least")
        eq(step(s, key, 1), 0.6, "0.5 + 0.1")
    end
    -- the damage numbers: the switch flips, the style goes round its two
    eq(step(s, "damage_numbers", 1), false, "on: off")
    eq(step(s, "damage_numbers_style", 1), "plates", "rise -> plates")
    eq(step(s, "damage_numbers_style", -1), "plates", "rise <- plates (round)")
    s:set("damage_numbers_style", "plates")
    eq(step(s, "damage_numbers_style", 1), "rise", "plates -> rise (round)")
    -- the enemy plate: the switch flips; the player's numbers too
    eq(step(s, "enemy_plate", 1), false, "the plate on: off")
    eq(step(s, "player_numbers", 1), false, "the player's numbers on: off")
    eq(step(s, "hidden_rings", 1), false, "the rings' hidden stats on: off")
    -- a key row has no step: Enter waits for a key
    eq(step(s, "toggle_key", 1), nil, "a key"); eq(step(s, "settings_key", -1), nil, "the settings key")
    -- a step through the settings is valid
    local s2 = make_settings()
    for _, row in ipairs(SettingsView.ROWS) do
        for _, dir in ipairs({ -1, 1 }) do
            local v = step(s2, row.key, dir)
            if v ~= nil then eq(s2:set(row.key, v), true, row.key .. " " .. dir .. " is accepted") end
        end
    end
end)

-- Where the choice is and what was asked for after the actions, one after another, from `at`.
local function act(s, at, ...)
    local what
    for _, a in ipairs({ ... }) do what = SettingsView.act(s, at, a) end
    local page, key, col = SettingsView.place(s, at)
    local where = SettingsView.GROUPS[page].id .. (at.inside and " > " or " | ") .. key .. (col and " " .. col or "")
    if what == nil then return where end
    return where .. " : " .. (what.leave and "leave" or what.wait and "wait " .. what.wait
        or what.set .. " = " .. tostring(what.value))
end

local UP, DOWN, LEFT, RIGHT = { select_step = -1 }, { select_step = 1 }, { step = -1 }, { step = 1 }
local ENTER, BACK = { activate = true }, { back = true }

test("among the pages: up and down stop at the ends, confirm and right go in, left does nothing, back leaves", function()
    local s = make_settings()
    s.drawn_by = "native"
    local at = {}
    eq(act(s, at), "general | scale", "nothing told: the first page and row")
    eq(act(s, at, UP), "general | scale", "up on the first"); eq(act(s, at, LEFT), "general | scale", "left")
    eq(act(s, at, DOWN), "meter | meter_in_fight", "down")
    eq(act(s, at, RIGHT), "meter > meter_in_fight", "right goes in and changes nothing")
    eq(act(s, at, BACK), "meter | meter_in_fight", "back to the pages")
    eq(act(s, at, ENTER), "meter > meter_in_fight", "confirm goes in and changes nothing")
    eq(act(s, at, BACK, BACK), "meter | meter_in_fight : leave", "back once more leaves the window")
    for _ = 1, 9 do act(s, at, DOWN) end
    eq(act(s, at), "keys | toggle_key", "down stops at the last page")
end)

test("among the rows: up and down over the rows there are, each page remembers its own", function()
    local s = make_settings()
    s.drawn_by = "native"
    local at = { page = "meter", inside = true }
    eq(act(s, at, UP), "meter > meter_in_fight", "up on the first")
    eq(act(s, at, DOWN, DOWN, DOWN), "meter > bar_size", "the old look's bars are passed over")
    eq(act(s, at, DOWN), "meter > halo", "and its shadow and outline")
    eq(act(s, at, UP), "meter > bar_size", "the way back too")
    eq(act(s, at, BACK, DOWN, DOWN, DOWN, RIGHT, DOWN, DOWN), "enemy > signs_resist", "another page")
    eq(act(s, at, BACK, UP, UP, UP), "meter | bar_size", "the page is on its row")
    eq(act(s, at, DOWN, DOWN, DOWN, ENTER), "enemy > signs_resist", "and the other on its own")
    for _ = 1, 9 do act(s, at, DOWN) end
    eq(act(s, at), "enemy > enemy_plate_size", "down stops at the last row")
    -- the look changes under the choice: the nearest row above, the chosen one again when it is back
    s.drawn_by = "imgui"
    at = { page = "meter", inside = true, rows = { meter = "outline" } }
    eq(act(s, at), "meter > outline", "there with the old look")
    s.drawn_by = "native"
    eq(act(s, at), "meter > bar_size", "gone: the nearest above it")
    eq(act(s, at, DOWN), "meter > halo", "and on from there")
    -- what an older load or a hand left there
    eq(act(s, { page = "look", inside = true, rows = 5, col = 9 }), "general > scale", "no such page")
    eq(act(s, { page = "meter", rows = { meter = "gone" } }), "meter | meter_in_fight", "no such row")
end)

test("left, right and confirm on a value: a switch, a choice, a number, a key, a row without an effect", function()
    local s = make_settings()
    s.drawn_by = "native"
    local function on(page, key) return { page = page, inside = true, rows = { [page] = key } } end
    eq(act(s, on("meter", "halo"), RIGHT), "meter > halo : halo = true", "a switch by an arrow")
    eq(act(s, on("meter", "halo"), ENTER), "meter > halo : halo = true", "and by confirm")
    eq(act(s, on("numbers", "damage_numbers_style"), LEFT), "numbers > damage_numbers_style : "
        .. "damage_numbers_style = plates", "a choice")
    eq(act(s, on("numbers", "damage_numbers_style"), ENTER), "numbers > damage_numbers_style", "not by confirm")
    eq(act(s, on("meter", "window_x"), RIGHT), "meter > window_x : window_x = 50", "a number")
    eq(act(s, on("meter", "summary_autohide"), LEFT), "meter > summary_autohide", "at its end")
    eq(act(s, on("keys", "journal_key"), ENTER), "keys > journal_key : wait journal_key", "a key waits")
    eq(act(s, on("keys", "journal_key"), RIGHT), "keys > journal_key", "and has no steps")
    for _, a in ipairs({ LEFT, RIGHT, ENTER }) do
        eq(act(s, on("meter", "opacity"), a), "meter > opacity", "nothing to be darker")
        eq(act(s, on("enemy", "enemy_plate"), a), "enemy > enemy_plate", "a switch of the other view")
    end
end)

test("the table: left and right choose the column, confirm flips it, a section without one is passed", function()
    local s = make_settings()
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
    local s = make_settings()
    s.drawn_by = "native"
    local at = {}
    eq(act(s, at, { page = page_of("numbers") }), "numbers | damage_numbers", "a page is chosen")
    eq(act(s, at, { page = page_of("numbers") }), "numbers > damage_numbers", "the chosen one is gone into")
    eq(act(s, at, { row = "player_numbers", activate = true }), "numbers > player_numbers : player_numbers = false",
        "a switch is chosen and flips")
    eq(act(s, at, { row = "enemy_hp_size" }), "numbers > enemy_hp_size", "a number is chosen")
    eq(act(s, at, { row = "enemy_hp_size", step = 1 }), "numbers > enemy_hp_size : enemy_hp_size = 1.1", "its arrow")
    act(s, at, BACK)
    eq(act(s, at, { row = "player_numbers", activate = true }), "numbers > player_numbers",
        "from among the pages a row is only gone into")
    act(s, at, BACK)
    eq(act(s, at, { row = "player_numbers", step = -1 }), "numbers > player_numbers : player_numbers = false",
        "an arrow there does what it says")
    eq(act(s, at, { row = "section_heal", col = 2, activate = true }), "sections > section_heal 2 : "
        .. "summary_heal = false", "a cell")
    eq(act(s, at, { row = "section_other" }), "sections > section_other 2", "a table's row")
    eq(act(s, at, { row = "settings_key", activate = true }), "keys > settings_key : wait settings_key", "a key")
    eq(act(s, at, { page = 99, row = "nothing" }), "keys > settings_key", "neither is there")
end)

i18n.set("en")
T.finish()
