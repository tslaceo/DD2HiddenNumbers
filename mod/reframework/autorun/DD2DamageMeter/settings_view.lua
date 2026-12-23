-- The settings window's model (ui/settings_window.lua draws it): its pages and the rows of each, a row's label, value
-- as text and help, what Left/Right make of a value, and where in the window the choice is and goes. Pure Lua: names
-- and helps come from i18n (`sgroup_<page>`, `setting_<row key>`, `setting_help_<row key>`), ranges from
-- Settings.LIMITS, key names from Menu.key_name.
--
--   SettingsView.GROUPS = { { id, keys = { row key... }, table = true|nil } }   the groups of settings, each a page of
--                       the window, in the order drawn; a `table` one has two columns of switches
--   SettingsView.ROWS = { { key, kind, group, sub, cells } }   every row once, in that order; kind "switch" | "choice" |
--                       "number" | "key" | "pair"; group: its index in GROUPS; sub: whether it belongs to the row above
--                       it (drawn indented). A "pair" row (key "section_<id>") is a section of the meter: cells = {
--                       the fight window's switch | false, the summary's | false } (false: that one has no such section)
--   SettingsView.STEPS = { [key] = step }   what one Left/Right adds to a number
--   SettingsView.shown(settings, key) -> boolean   false for a row of the look that does not draw now
--   SettingsView.off(settings, key) -> boolean     whether it has no effect as the other settings are: such a row stays
--                       in its place, dim, and does not change
--   SettingsView.build(settings, i18n) -> { title, pages = { { id, name, columns = { fight, summary } (a table's),
--                       rows = { { key, kind, sub, off, label, help, value, on, vk, cells } } } } }
--                       the shown rows only; value: the value as text; on: whether a switch is on; vk: a key row's key;
--                       a pair row has cells = { { key, value, on } | false, ... } instead of value and on
--   SettingsView.step(settings, key, dir) -> value | nil   one step (dir -1 | 1) from the current value: a switch
--                       flipped, the previous / next choice (round from the last to the first), a number by its step
--                       within its limits; nil when there is none (a key, a number at its end)
--
-- Where the choice is: at = { page = id, inside, rows = { [page id] = row key }, col = 1|2 }, any field of it nil or out
-- of date: the page chosen; whether the choice is in its rows (else among the pages); the row each page was left on; the
-- column of a table.
--   SettingsView.place(settings, at) -> page, key, col   the page's index, its chosen row (one hidden since gives way to
--                       the nearest above it) and, on a pair row, the chosen cell (the other one where it has no switch)
--   SettingsView.act(settings, at, a) -> what   moves `at` by the window's actions and says what else is to be done:
--                       { set = key, value }, { wait = key } (it waits for a key), { leave = true }, or nil
--                       a = { page = index|nil, row = key|nil, col = 1|2|nil (clicked), select_step = -1|0|1 (up, down),
--                             step = -1|0|1 (left, right), activate, back }, any field nil: none
--                       among the pages up and down choose one, confirm, right or a click on the chosen one goes into
--                       its rows, back leaves the window; among the rows up and down choose one, left and right change
--                       its value (in a table: choose the column), confirm flips a switch or waits for a key, back goes
--                       out to the pages. A row clicked from among the pages is only gone into.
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
    { id = "general", keys = { "scale", "language", "renderer", "debug" } },
    { id = "meter", keys = { "meter_in_fight", "summary_autohide", "bar_px", "bar_size", "shadow", "outline", "halo",
        "style", "opacity", "window_x", "window_y" } },
    { id = "sections", table = true, keys = { "section_enemies", "section_damage", "section_taken", "section_heal",
        "section_armor", "section_allies", "section_other" } },
    { id = "numbers", keys = { "damage_numbers", "damage_numbers_style", "damage_numbers_size", "boss_hp_numbers",
        "enemy_hp_numbers", "enemy_hp_size", "player_numbers" } },
    { id = "enemy", keys = { "enemy_info", "signs_weak", "signs_resist", "signs_status", "enemy_plate",
        "buildup_bars", "enemy_plate_size" } },
    { id = "hidden_stats", keys = { "hidden_stats", "hidden_stats_size" } },
    { id = "journal", keys = { "journal", "history_size", "history_file" } },
    { id = "keys", keys = { "toggle_key", "journal_key", "pad_open", "settings_key" } },
}

-- The rows that belong to the one above them.
local SUB = {
    opacity = true, damage_numbers_style = true, damage_numbers_size = true, enemy_hp_size = true, signs_weak = true,
    signs_resist = true, signs_status = true, enemy_plate = true, buildup_bars = true, hidden_stats_size = true,
    history_size = true, history_file = true,
}

-- The rows of one look: the bars are lines of some pixels when imgui draws and the game's own, larger or smaller, when
-- the game does; the game's own text styles have no outline or shadow to set.
local LOOK = { bar_px = "imgui", outline = "imgui", shadow = "imgui", bar_size = "native" }

local function no_panel(v) return v.style == "frameless" end
local function signs(v) return v.enemy_info == "signs" end
local function full(v) return v.enemy_info == "full" end

-- When a row has an effect; any other always has.
local WORKS = {
    bar_px = no_panel, bar_size = no_panel, halo = no_panel,
    opacity = function(v) return not no_panel(v) or v.halo end,
    damage_numbers_style = function(v) return v.damage_numbers end,
    damage_numbers_size = function(v) return v.damage_numbers end,
    enemy_hp_size = function(v)
        return v.boss_hp_numbers ~= "off" or v.enemy_hp_numbers ~= "off" or v.player_numbers
            or (full(v) and v.buildup_bars)
    end,
    signs_weak = signs, signs_resist = signs, signs_status = signs, enemy_plate = full, buildup_bars = full,
    enemy_plate_size = function(v)
        return (signs(v) and (v.signs_weak or v.signs_resist or v.signs_status)) or (full(v) and v.enemy_plate)
    end,
    hidden_stats_size = function(v) return v.hidden_stats end,
}

-- What the HP numbers show, over heads and at the boss bar alike.
local HP_FORMATS = {
    values = { "off", "current", "current_max", "percent", "current_percent", "all" },
    labels = { "hpfmt_off", "hpfmt_current", "hpfmt_current_max", "hpfmt_percent", "hpfmt_current_percent",
        "hpfmt_all" },
}

-- Settings chosen from a list: the values in order, and the i18n keys of their names.
local CHOICES = {
    language = { values = { "auto", "en", "ru" }, labels = { "lang_auto", "lang_en", "lang_ru" } },
    renderer = { values = { "native", "imgui" }, labels = { "renderer_native", "renderer_imgui" } },
    enemy_hp_numbers = HP_FORMATS,
    boss_hp_numbers = HP_FORMATS,
    damage_numbers_style = { values = { "rise", "plates" }, labels = { "dnum_rise", "dnum_plates" } },
    pad_open = { values = { "auto", "touchpad", "l1_r3", "off" },
        labels = { "pad_open_auto", "pad_open_touchpad", "pad_open_l1_r3", "pad_open_off" } },
    enemy_info = { values = { "signs", "full", "off" },
        labels = { "enemy_info_signs", "enemy_info_full", "enemy_info_off" } },
}

-- The settings of two values that are a switch here: { the value when it is on, when it is off }.
local AS_SWITCH = { style = { "panel", "frameless" } }

SettingsView.STEPS = {
    summary_autohide = 1, history_size = 1, bar_px = 1, -- seconds, fights, pixels
    window_x = 10, window_y = 10,                       -- pixels
    opacity = 0.05, scale = Settings.SCALE_STEP, shadow = 0.1,
    bar_size = 0.1, enemy_hp_size = 0.1, damage_numbers_size = 0.1, enemy_plate_size = 0.1, -- 10 %
    hidden_stats_size = 0.1,
}

-- The unit of a number's text: a factor as a percent, pixels, seconds (0: never); any other a whole number alone.
local UNITS = {
    scale = "pct", opacity = "pct", shadow = "pct", bar_size = "pct", enemy_hp_size = "pct",
    damage_numbers_size = "pct", enemy_plate_size = "pct", hidden_stats_size = "pct",
    bar_px = "px", summary_autohide = "sec",
}

local function kind_of(key)
    if PAIRS[key] then return "pair" end
    if CHOICES[key] then return "choice" end
    local limit = Settings.LIMITS[key]
    if limit and limit.code then return "key" end
    if AS_SWITCH[key] or type(Settings.DEFAULTS[key]) == "boolean" then return "switch" end
    return "number"
end

local ROWS, BY_KEY = {}, {}
for gi, g in ipairs(SettingsView.GROUPS) do
    for _, key in ipairs(g.keys) do
        local row = { key = key, kind = kind_of(key), group = gi, sub = SUB[key] == true, cells = PAIRS[key] }
        ROWS[#ROWS + 1], BY_KEY[key] = row, row
    end
end
SettingsView.ROWS = ROWS

-- drawn_by is no setting: who draws now ("native" | "imgui", kept in settings.drawn_by by the entry file), also when the
-- game's look has failed and the setting `renderer`, which stands in while that is nil, still says "native".
function SettingsView.shown(settings, key)
    if BY_KEY[key] == nil then return false end
    return LOOK[key] == nil or LOOK[key] == (settings.drawn_by or settings.values.renderer)
end

function SettingsView.off(settings, key)
    local works = WORKS[key]
    return works ~= nil and not works(settings.values)
end

local function is_on(v, key)
    local as = AS_SWITCH[key]
    if as then return v[key] == as[1] end
    return v[key] == true
end

local function flipped(v, key)
    local as, on = AS_SWITCH[key], not is_on(v, key)
    if as then return on and as[1] or as[2] end
    return on
end

local function number_text(key, value, i18n)
    local unit = UNITS[key]
    if unit == "pct" then return i18n.t("svalue_pct", math.floor(value * 100 + 0.5)) end
    value = math.tointeger(value) or math.floor(value + 0.5)
    if unit == "px" then return i18n.t("svalue_px", value) end
    if unit == "sec" then return value == 0 and i18n.t("svalue_never") or i18n.t("svalue_sec", value) end
    return string.format("%d", value)
end

local function value_text(key, kind, v, i18n)
    local value = v[key]
    if kind == "switch" then return i18n.t(is_on(v, key) and "switch_on" or "switch_off") end
    if kind == "key" then return Menu.key_name(value) end
    if kind == "choice" then
        local choice = CHOICES[key]
        for i, x in ipairs(choice.values) do
            if x == value then return i18n.t(choice.labels[i]) end
        end
        return tostring(value)
    end
    return number_text(key, value, i18n)
end

-- The help of a row; the HP numbers' has the chosen format as it looks in it, held together by no-break spaces.
local function help_text(key, off, v, i18n)
    local text
    if CHOICES[key] == HP_FORMATS then
        text = i18n.t("setting_help_" .. key, (i18n.t("hpnum_" .. tostring(v[key])):gsub(" ", "\u{A0}")))
    else
        text = i18n.t("setting_help_" .. key)
    end
    return off and text .. " " .. i18n.t("settings_no_effect") or text
end

local function row_model(settings, row, i18n)
    local v, key, kind = settings.values, row.key, row.kind
    local off = SettingsView.off(settings, key)
    local r = { key = key, kind = kind, sub = row.sub, off = off, label = i18n.t("setting_" .. key),
        help = help_text(key, off, v, i18n) }
    if kind == "pair" then
        r.cells = {}
        for c = 1, 2 do
            local cell = row.cells[c]
            r.cells[c] = cell and { key = cell, value = value_text(cell, "switch", v, i18n), on = is_on(v, cell) }
                or false
        end
        return r
    end
    r.value = value_text(key, kind, v, i18n)
    if kind == "switch" then r.on = is_on(v, key) end
    if kind == "key" then r.vk = v[key] end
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

local function sign(n)
    if type(n) ~= "number" or n == 0 or n ~= n then return 0 end
    return n > 0 and 1 or -1
end

function SettingsView.step(settings, key, dir)
    dir = sign(dir)
    local v = settings.values
    local kind = kind_of(key)
    if dir == 0 or kind == "key" or kind == "pair" then return nil end
    if kind == "switch" then return flipped(v, key) end
    if kind == "choice" then
        local values, at = CHOICES[key].values, 1
        for i, x in ipairs(values) do
            if x == v[key] then at = i end
        end
        return values[(at - 1 + dir) % #values + 1]
    end
    local limit = Settings.LIMITS[key]
    local new = v[key] + dir * SettingsView.STEPS[key]
    if not limit.integer then new = math.floor(new * 100 + 0.5) / 100 end -- no float dust: 0.8 + 0.1 is 0.9
    new = math.max(limit.min, math.min(limit.max, new))
    if new == v[key] then return nil end
    return new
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
    local cells, col = BY_KEY[key].cells, nil
    if cells then
        col = at.col == 2 and 2 or 1
        if not cells[col] then col = 3 - col end
    end
    return page, key, col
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
            return { set = cell, value = flipped(settings.values, cell) }
        end
        return nil
    end
    if SettingsView.off(settings, key) then return nil end
    if row.kind == "key" then return confirm and { wait = key } or nil end
    local value
    if dir ~= 0 then
        value = SettingsView.step(settings, key, dir)
    elseif confirm and row.kind == "switch" then
        value = flipped(settings.values, key)
    end
    if value == nil then return nil end
    return { set = key, value = value }
end

return SettingsView
