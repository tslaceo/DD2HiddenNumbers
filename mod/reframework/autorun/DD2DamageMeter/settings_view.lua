-- The model of the settings on the mod's screen: their sections ("pages") and the rows of each, a row's label, value as
-- text and help, what Left/Right make of a value, what a reset of the row gives, and where among them the choice is and
-- goes. Pure Lua: names and helps come from i18n (`sgroup_<page>`, `setting_<row key>`, `setting_help_<row key>`),
-- ranges from Settings.LIMITS, key names from Menu.key_name.
-- A row is a setting of the file by its key, or two of them as the one thing the player sees (MERGED: when the meter
-- shows itself, the journal, the backdrop, the damage numbers). Only the view puts those together: the file keeps both,
-- and a pair of values that no choice here makes stays as it is until the player changes the row. An "action" row has
-- no value: a confirm on it does something (ACTIONS: the meter is moved by hand).
-- The sizes and the backdrop have a slider with eleven marks, 10 % from one to the next: a size's from 50 to 150 %, the
-- backdrop's from off to 100 %. A number written into the file by hand may lie between two marks or past the last one;
-- it stays as it is until the player changes it.
--
--   SettingsView.GROUPS = { { id, keys = { row key... }, table = true|nil } }   the groups of settings, each a page, in
--                       the order drawn; a `table` one has two columns of switches
--   SettingsView.ROWS = { { key, kind, group, cells, sets } }   every row once, in that order; kind "switch" |
--                       "choice" | "number" | "key" | "pair" | "action"; group: its index in GROUPS; sets: the keys of
--                       the settings that it is of. A "pair" row (key "section_<id>") is a section of the meter:
--                       cells = { the fight window's switch | false, the summary's | false } (false: that one has no
--                       such section)
--   SettingsView.STEPS = { [key] = step }   what one Left/Right adds to a number that is on a mark
--   SettingsView.shown(settings, key) -> boolean   whether the row is there: not one without an effect as the other
--                       settings are
--   SettingsView.build(settings, i18n) -> { title, pages = { { id, name, columns = { fight, summary } (a table's),
--                       rows = { { key, kind, label, help, value, on, vk, slider, cells } } } } }
--                       the shown rows only; value: the value as text; on: whether a switch is on (the backdrop, a
--                       number, has it too: 0 is off); vk: a key row's key; slider: SettingsView.slider's; a pair row
--                       has cells = { { key, value, on } | false, ... } instead of value and on
--   SettingsView.slider(settings, key) -> { at, value } | nil   where the row's slider stands: at = 0..10 marks from
--                       its left end, between two of them too (a size of 100 % at 5, one past an end at that end);
--                       value: the number itself, a factor, 0 for a backdrop that is off. nil: the row has none
--   SettingsView.step(settings, key, dir) -> value | nil   the row's value one step (dir -1 | 1) from the current one:
--                       a switch flipped, the previous / next choice (round from the last to the first), the nearest
--                       mark of a slider that way (from past its end only back, to the end), another number by its
--                       step within its limits; nil when there is none (a key, an action, a number at its end)
--   SettingsView.reset_row(settings, key, col, f) -> { { key, value } }   what makes the row as a new install has it on
--                       this display, whose factor is `f` (nil: the one the settings were told last): the settings of it
--                       that are not so already; of a table's row the cell `col` alone. Empty also for a key whose first
--                       one another key setting has now
--
-- Where the choice is: at = { page = id, inside, rows = { [page id] = row key }, col = 1|2 }, any field of it nil or out
-- of date: the page chosen; whether the choice is in its rows (else among the pages); the row each page was left on; the
-- column of a table.
--   SettingsView.place(settings, at) -> page, key, col   the page's index, its chosen row (one hidden since gives way to
--                       the nearest above it) and, on a pair row, the chosen cell (the other one where it has no switch)
--   SettingsView.act(settings, at, a) -> what   moves `at` by the player's actions and says what else is to be done:
--                       { set = { { key, value }, ... } } (settings of the file), { wait = key } (it waits for a key),
--                       { run = key } (what an action row does), { leave = true }, or nil
--                       a = { page = index|nil, row = key|nil, col = 1|2|nil (clicked), select_step = -1|0|1 (up, down),
--                             step = -1|0|1 (left, right), activate, back }, any field nil: none
--                       among the pages up and down choose one, confirm, right or a click on the chosen one goes into
--                       its rows, back leaves them all; among the rows up and down choose one, left and right change
--                       its value (in a table: choose the column), confirm flips a switch (and the backdrop), waits
--                       for a key or runs an action, back goes out to the pages. A row clicked from among the pages is
--                       only gone into.
local Settings = require("DD2DamageMeter/settings")
local Menu = require("DD2DamageMeter/ui/menu")

local SettingsView = {}

-- The table's rows: each section of the meter, its switch in the fight window and in the summary.
local PAIRS = {
    section_enemies = { false, "summary_enemies" },
    section_damage = { "live_damage", "summary_damage" },
    section_taken = { "live_taken", false },
    section_heal = { "live_heal", "summary_heal" },
    section_armor = { false, "summary_armor" },
    section_allies = { "show_allies", "summary_allies" },
    section_other = { "live_other", "summary_other" },
}

SettingsView.GROUPS = {
    { id = "general", keys = { "scale", "language", "fight_journal", "debug" } },
    { id = "meter", keys = { "when_shown", "summary_autohide", "backdrop", "bar_size", "move_meter" } },
    { id = "sections", table = true, keys = { "section_enemies", "section_damage", "section_taken", "section_heal",
        "section_armor", "section_allies", "section_other" } },
    { id = "numbers", keys = { "hit_numbers", "damage_numbers_size", "boss_hp_numbers", "enemy_hp_numbers",
        "player_numbers", "enemy_hp_size" } },
    { id = "enemy", keys = { "enemy_info", "signs_weak", "signs_resist", "signs_status", "enemy_plate",
        "buildup_bars", "enemy_plate_size" } },
    { id = "hidden_stats", keys = { "hidden_augments", "hidden_skills", "hidden_rings", "hidden_gear", "hidden_food",
        "hidden_camp", "meal_time" } },
    { id = "keys", keys = { "toggle_key", "journal_key", "settings_key", "pad_open" } },
}

-- Two settings as one row: their keys, the row's value by theirs, and theirs by the row's (nil: that one stays).
local MERGED = {
    when_shown = {
        keys = { "meter_in_fight", "summary_after_fight" },
        read = function(v)
            if v.meter_in_fight then return v.summary_after_fight and "both" or "fight" end
            return v.summary_after_fight and "after" or "key"
        end,
        write = function(x) return x == "both" or x == "fight", x == "both" or x == "after" end,
    },
    fight_journal = {
        keys = { "journal", "history_file" },
        read = function(v) return not v.journal and "off" or v.history_file and "disk" or "game" end,
        write = function(x) return x ~= "off", x == "disk" end,
    },
    -- off, the backdrop keeps how dark it was; a confirm brings that back
    backdrop = {
        keys = { "halo", "opacity" },
        read = function(v) return v.halo and v.opacity or 0 end,
        write = function(x)
            if x == 0 then return false, nil end
            return true, x
        end,
    },
    hit_numbers = {
        keys = { "damage_numbers", "damage_numbers_style" },
        read = function(v) return v.damage_numbers and v.damage_numbers_style or "off" end,
        write = function(x)
            if x == "off" then return false, nil end
            return true, x
        end,
    },
}

-- What a row without a value does, by the settings that have no other row.
local ACTIONS = { move_meter = { "window_x", "window_y" } }

local function signs(v) return v.enemy_info == "signs" end
local function full(v) return v.enemy_info == "full" end

-- When a row has an effect, by the values; any other always has. The journal's key stays with the journal off: no other
-- row can take it.
local WORKS = {
    summary_autohide = function(v) return not Settings.hides_after_fight(v) end,
    damage_numbers_size = function(v) return v.damage_numbers end,
    enemy_hp_size = function(v)
        return v.boss_hp_numbers ~= "off" or v.enemy_hp_numbers ~= "off" or v.player_numbers ~= "off"
            or v.meal_time ~= "off" or (full(v) and v.buildup_bars)
    end,
    signs_weak = signs, signs_resist = signs, signs_status = signs, enemy_plate = full, buildup_bars = full,
    enemy_plate_size = function(v)
        return (signs(v) and (v.signs_weak or v.signs_resist or v.signs_status)) or (full(v) and v.enemy_plate)
    end,
}

-- What the enemies' HP numbers show, over heads and at the boss bar alike: each as it looks there.
local HP_FORMATS = {
    values = { "off", "current", "current_max", "percent", "current_percent", "all" },
    labels = { "switch_off", "hpnum_current", "hpnum_current_max", "hpnum_percent", "hpnum_current_percent",
        "hpnum_all" },
}

-- Rows chosen from a list: the values in order, and the i18n keys of their names.
local CHOICES = {
    language = { values = { "auto", "en", "ru" }, labels = { "lang_auto", "lang_en", "lang_ru" } },
    fight_journal = { values = { "off", "game", "disk" }, labels = { "keep_off", "keep_game", "keep_disk" } },
    when_shown = { values = { "both", "fight", "after", "key" },
        labels = { "shown_both", "shown_fight", "shown_after", "shown_key" } },
    enemy_hp_numbers = HP_FORMATS,
    boss_hp_numbers = HP_FORMATS,
    -- the player's own, as they look at his bars
    player_numbers = { values = { "off", "current_max", "current_max_full" },
        labels = { "switch_off", "mynum_current_max", "mynum_current_max_full" } },
    hit_numbers = { values = { "off", "rise", "plates" }, labels = { "switch_off", "dnum_rise", "dnum_plates" } },
    pad_open = { values = { "l1_r3", "off" }, labels = { "pad_open_l1_r3", "pad_open_off" } },
    enemy_info = { values = { "signs", "full", "off" },
        labels = { "enemy_info_signs", "enemy_info_full", "enemy_info_off" } },
    meal_time = { values = { "picture", "number", "both", "off" },
        labels = { "meal_time_picture", "meal_time_number", "meal_time_both", "meal_time_off" } },
}

SettingsView.STEPS = {
    summary_autohide = 1,                               -- seconds
    scale = Settings.SCALE_STEP, backdrop = 0.1, bar_size = 0.1, enemy_hp_size = 0.1, damage_numbers_size = 0.1,
    enemy_plate_size = 0.1,                             -- a mark of the slider
}

-- The rows with a slider: the marks at its two ends, in steps from nothing.
local SIZE = { 5, 15 }
local SLIDERS = { scale = SIZE, bar_size = SIZE, enemy_hp_size = SIZE, damage_numbers_size = SIZE,
    enemy_plate_size = SIZE, backdrop = { 0, 10 } }
local DUST = 1e-6           -- a number this near to a mark, in marks, is on it: 1.1 is a little more than 11 tenths

-- The unit of a number's text: a factor as a percent, seconds (0: never); any other a whole number alone.
local UNITS = { summary_autohide = "sec" }
for key in pairs(SLIDERS) do UNITS[key] = "pct" end

local function kind_of(key)
    if PAIRS[key] then return "pair" end
    if ACTIONS[key] then return "action" end
    if CHOICES[key] then return "choice" end
    local limit = Settings.LIMITS[key]
    if limit and limit.code then return "key" end
    if type(Settings.DEFAULTS[key]) == "boolean" then return "switch" end
    return "number"
end

local function sets_of(key)
    if MERGED[key] then return MERGED[key].keys end
    if ACTIONS[key] then return ACTIONS[key] end
    local sets = {}
    for _, cell in ipairs(PAIRS[key] or { key }) do
        if cell then sets[#sets + 1] = cell end
    end
    return sets
end

local ROWS, BY_KEY = {}, {}
for gi, g in ipairs(SettingsView.GROUPS) do
    for _, key in ipairs(g.keys) do
        local row = { key = key, kind = kind_of(key), group = gi, cells = PAIRS[key], sets = sets_of(key) }
        ROWS[#ROWS + 1], BY_KEY[key] = row, row
    end
end
SettingsView.ROWS = ROWS

function SettingsView.shown(settings, key)
    if BY_KEY[key] == nil then return false end
    local works = WORKS[key]
    return works == nil or not not works(settings.values)
end

-- The row's value now, and the settings { { key, value }, ... } that make it `value`.
local function value_of(settings, key)
    if MERGED[key] then return MERGED[key].read(settings.values) end
    return settings.values[key]
end

local function writes(key, value)
    local merged = MERGED[key]
    if merged == nil then return { { key, value } } end
    local a, b = merged.write(value)
    local list = { { merged.keys[1], a } }
    if b ~= nil then list[2] = { merged.keys[2], b } end
    return list
end

-- A choice row's list and where in it the value is.
local function choice_of(settings, key)
    local choice, value = CHOICES[key], value_of(settings, key)
    for i, x in ipairs(choice.values) do
        if x == value then return choice, i end
    end
    return choice, 1
end

local function number_text(key, value, i18n)
    local unit = UNITS[key]
    if key == "backdrop" and value == 0 then return i18n.t("switch_off") end
    if unit == "pct" then return i18n.t("svalue_pct", math.floor(value * 100 + 0.5)) end
    value = math.tointeger(value) or math.floor(value + 0.5)
    if unit == "sec" then return value == 0 and i18n.t("svalue_never") or i18n.t("svalue_sec", value) end
    return string.format("%d", value)
end

local function switch_text(on, i18n) return i18n.t(on and "switch_on" or "switch_off") end

local function value_text(settings, key, kind, i18n)
    local value = value_of(settings, key)
    if kind == "switch" then return switch_text(value, i18n) end
    if kind == "key" then return Menu.key_name(value) end
    if kind == "choice" then
        local choice, i = choice_of(settings, key)
        return i18n.t(choice.labels[i])
    end
    return number_text(key, value, i18n)
end

-- The rows whose help says in words what the chosen value gives: the i18n family of these words, by the value.
local IN_WORDS = { boss_hp_numbers = "hpfmt_", enemy_hp_numbers = "hpfmt_", player_numbers = "myfmt_" }

-- The help of a row, by its value where that has words of its own; the meter's says which key shows it, that of the
-- hints' size what they are now.
local function help_text(settings, key, i18n)
    local v = settings.values
    if key == "enemy_plate_size" and full(v) then return i18n.t("setting_help_enemy_plate_size_full") end
    if IN_WORDS[key] then return i18n.t("setting_help_" .. key, i18n.t(IN_WORDS[key] .. v[key])) end
    if key == "when_shown" then return i18n.t("setting_help_when_shown", Menu.key_name(v.toggle_key)) end
    return i18n.t("setting_help_" .. key)
end

local function row_model(settings, row, i18n)
    local v, key, kind = settings.values, row.key, row.kind
    local r = { key = key, kind = kind, label = i18n.t("setting_" .. key), help = help_text(settings, key, i18n) }
    if kind == "pair" then
        r.cells = {}
        for c = 1, 2 do
            local cell = row.cells[c]
            r.cells[c] = cell and { key = cell, value = switch_text(v[cell], i18n), on = v[cell] } or false
        end
        return r
    end
    if kind == "action" then
        r.value = ""
        return r
    end
    r.value = value_text(settings, key, kind, i18n)
    if kind == "switch" then r.on = v[key] end
    if key == "backdrop" then r.on = v.halo end
    if kind == "key" then r.vk = v[key] end
    r.slider = SettingsView.slider(settings, key)
    return r
end

function SettingsView.build(settings, i18n)
    local pages = {}
    for gi, g in ipairs(SettingsView.GROUPS) do
        local rows = {}
        for _, key in ipairs(g.keys) do
            if SettingsView.shown(settings, key) then rows[#rows + 1] = row_model(settings, BY_KEY[key], i18n) end
        end
        pages[gi] = { id = g.id, name = i18n.t("sgroup_" .. g.id), rows = rows }
        if g.table then pages[gi].columns = { i18n.t("scol_live"), i18n.t("scol_summary") } end
    end
    return { title = i18n.t("settings_title"), pages = pages }
end

function SettingsView.slider(settings, key)
    local ends = SLIDERS[key]
    if ends == nil then return nil end
    local value = value_of(settings, key)
    return { at = math.max(0, math.min(10, value / SettingsView.STEPS[key] - ends[1])), value = value }
end

-- The nearest mark of a slider to `value` by `dir`, nil past its end.
local function next_mark(value, key, dir)
    local step, first, last = SettingsView.STEPS[key], SLIDERS[key][1], SLIDERS[key][2]
    local at = value / step
    local mark = dir > 0 and math.floor(at + DUST) + 1 or math.min(last, math.ceil(at - DUST) - 1)
    if mark < first or mark > last then return nil end
    return math.floor(mark * step * 100 + 0.5) / 100 -- no float dust: 0.8 + 0.1 is 0.9
end

local function sign(n)
    if type(n) ~= "number" or n == 0 or n ~= n then return 0 end
    return n > 0 and 1 or -1
end

function SettingsView.step(settings, key, dir)
    dir = sign(dir)
    local kind = kind_of(key)
    if dir == 0 or kind == "key" or kind == "pair" or kind == "action" then return nil end
    local value = value_of(settings, key)
    if kind == "switch" then return not value end
    if kind == "choice" then
        local choice, at = choice_of(settings, key)
        return choice.values[(at - 1 + dir) % #choice.values + 1]
    end
    if SLIDERS[key] then return next_mark(value, key, dir) end
    local limit = Settings.LIMITS[key]
    local new = math.max(limit.min, math.min(limit.max, value + dir * SettingsView.STEPS[key]))
    if new == value then return nil end
    return new
end

-- The cell of a table's row that `col` means: the other one where the row has no switch in that column.
local function cell_of(cells, col)
    col = col == 2 and 2 or 1
    return cells[col] and col or 3 - col
end

-- Whether another key setting has this key now.
local function key_taken(settings, key, vk)
    for _, row in ipairs(ROWS) do
        if row.kind == "key" and row.key ~= key and settings.values[row.key] == vk then return true end
    end
    return false
end

function SettingsView.reset_row(settings, key, col, f)
    local row, list = BY_KEY[key], {}
    if row == nil then return list end
    for _, set in ipairs(row.cells and { row.cells[cell_of(row.cells, col)] } or row.sets) do
        local new = Settings.as_new(settings, set, f)
        if settings.values[set] ~= new and not (row.kind == "key" and key_taken(settings, key, new)) then
            list[#list + 1] = { set, new }
        end
        -- a size of an older version, in pixels as long as the settings were not turned to the display: not any more
        if set == "scale" and not settings.values.scale_by_display then
            list[#list + 1] = { "scale_by_display", true }
        end
    end
    return list
end

-- Where the choice is -------------------------------------------------------------------------------

local function page_of(id)
    for i, g in ipairs(SettingsView.GROUPS) do
        if g.id == id then return i end
    end
    return 1
end

-- The nearest row of the page from the i-th on, going by `dir`, that is shown.
local function shown_from(settings, keys, i, dir)
    while keys[i] and not SettingsView.shown(settings, keys[i]) do i = i + dir end
    return keys[i], i
end

local function chosen_row(settings, g, key)
    local i = 1
    for j, k in ipairs(g.keys) do
        if k == key then i = j end
    end
    local row, at = shown_from(settings, g.keys, i, -1)
    if row then return row, at end
    return shown_from(settings, g.keys, 1, 1)
end

function SettingsView.place(settings, at)
    local page = page_of(at.page)
    local g = SettingsView.GROUPS[page]
    local key = chosen_row(settings, g, type(at.rows) == "table" and at.rows[g.id] or nil)
    local cells = BY_KEY[key].cells
    return page, key, cells and cell_of(cells, at.col) or nil
end

-- The mouse: what was clicked is chosen. -> whether a confirm that came with it counts
local function choose_clicked(settings, at, a)
    local page = SettingsView.place(settings, at)
    if a.page and SettingsView.GROUPS[a.page] then
        at.inside = at.inside or a.page == page
        at.page = SettingsView.GROUPS[a.page].id
    end
    local row = BY_KEY[a.row]
    if row == nil then return true end
    local was = at.inside
    at.page, at.inside = SettingsView.GROUPS[row.group].id, true
    at.rows[at.page] = row.key
    if a.col then at.col = a.col end
    return was
end

-- Up and down: to the next page or row, stopping at the ends.
local function choose_next(settings, at, dir)
    local page, key = SettingsView.place(settings, at)
    local groups = SettingsView.GROUPS
    if not at.inside then
        at.page = groups[math.max(1, math.min(#groups, page + dir))].id
        return
    end
    local g = groups[page]
    local _, i = chosen_row(settings, g, key)
    at.rows[g.id] = shown_from(settings, g.keys, i + dir, dir) or key
end

function SettingsView.act(settings, at, a)
    if type(at.rows) ~= "table" then at.rows = {} end
    local confirm = choose_clicked(settings, at, a) and a.activate == true
    local dir = sign(a.step)
    if sign(a.select_step) ~= 0 then choose_next(settings, at, sign(a.select_step)) end
    if a.back then
        if not at.inside then return { leave = true } end
        at.inside = false
        return nil
    end
    if not at.inside then
        at.inside = confirm or dir > 0
        return nil
    end
    local _, key, col = SettingsView.place(settings, at)
    local row = BY_KEY[key]
    if row.cells then
        if dir ~= 0 and row.cells[col + dir] then
            at.col = col + dir
        elseif confirm then
            local cell = row.cells[col]
            return { set = { { cell, not settings.values[cell] } } }
        end
        return nil
    end
    if row.kind == "key" then return confirm and { wait = key } or nil end
    if row.kind == "action" then return confirm and { run = key } or nil end
    if dir == 0 then
        if not confirm then return nil end
        -- the backdrop as dark as it was before it went off
        if key == "backdrop" then return { set = { { "halo", not settings.values.halo } } } end
        if row.kind ~= "switch" then return nil end
        return { set = { { key, not settings.values[key] } } }
    end
    local value = SettingsView.step(settings, key, dir)
    if value == nil then return nil end
    return { set = writes(key, value) }
end

return SettingsView
