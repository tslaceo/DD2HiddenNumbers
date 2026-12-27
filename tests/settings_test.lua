package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Settings = require("DD2DamageMeter/settings")

local KEYS = {
    "language", "toggle_key", "summary_autohide", "window_x", "window_y",
    "opacity", "show_allies", "debug",
    "halo", "meter_size", "bar_size",
    "live_damage", "live_taken", "live_heal", "live_other",
    "summary_enemies", "summary_damage", "summary_armor", "summary_heal", "summary_allies", "summary_other",
    "journal", "journal_key", "history_file", "settings_key", "pad_open",
    "boss_hp_numbers", "enemy_hp_numbers", "enemy_hp_size", "player_numbers",
    "damage_numbers", "damage_numbers_style", "damage_numbers_size",
    "enemy_plate_size",
    "hidden_augments", "hidden_skills", "hidden_rings", "hidden_gear", "hidden_food", "hidden_camp", "meal_time",
    "ailment_time",
    "meter_in_fight", "summary_after_fight",
    "signs_weak", "signs_resist", "signs_status",
}

-- Settings of older versions that there are no more: what drew only when REFramework did, who draws, and what a fight
-- told of the enemies. (The size over all the others, `scale`, has its own tests.)
local GONE = { renderer = "imgui", bar_px = 6, outline = false, shadow = 0.4, hidden_stats_size = 1.4,
    enemy_info = "signs", enemy_plate = true, buildup_bars = true }

-- In-memory store; `data` is what the "file" holds, `writes` every table handed to write.
local function memory_store(data)
    local store = { data = data, writes = {} }
    function store.read() return store.data end
    function store.write(t)
        store.data = t
        store.writes[#store.writes + 1] = t
    end
    return store
end

-- A display's factor as ui/gfx.lua has it: the smaller of the width to 1920 and the height to 1080, never under 1.
local function factor(w, h)
    return math.max(1, math.min(w / 1920, h / 1080))
end

local function count_keys(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

test("defaults when the file is missing", function()
    local store = memory_store(nil)
    local s = Settings.load(store)
    local v = s.values
    eq(v.language, "auto", "language")
    eq(v.toggle_key, 0x75, "toggle_key")
    eq(v.summary_autohide, 10, "summary_autohide")
    eq(v.window_x, 1454, "window_x")
    eq(v.window_y, 310, "window_y")
    eq(s.placed, false, "but no player has put the meter there")
    near(v.opacity, 0.6, 1e-12, "opacity")
    near(v.meter_size, 1.0, 1e-12, "meter_size")
    eq(v.show_allies, true, "show_allies")
    eq(v.debug, false, "debug")
    eq(count_keys(v), #KEYS, "number of settings")
    for _, k in ipairs(KEYS) do
        eq(v[k], Settings.DEFAULTS[k], "DEFAULTS." .. k)
    end
    eq(#store.writes, 0, "loading does not write")
    -- values are the caller's own copy, not the shared defaults
    v.opacity = 0.3
    near(Settings.DEFAULTS.opacity, 0.6, 1e-12, "DEFAULTS untouched")
    near(Settings.load(memory_store(nil)).values.opacity, 0.6, 1e-12, "a second load starts from the defaults")
end)

test("values from the file override", function()
    local file = {
        language = "ru", toggle_key = 0x76, summary_autohide = 30,
        window_x = 100, window_y = 500, opacity = 0.5, meter_size = 1.5, show_allies = false, debug = true,
    }
    local v = Settings.load(memory_store(file)).values
    for k, expected in pairs(file) do
        eq(v[k], expected, k)
    end
    -- a partial file only overrides what it has
    local p = Settings.load(memory_store({ language = "en", meter_size = 2 })).values
    eq(p.language, "en", "language from the file")
    near(p.meter_size, 2, 1e-12, "meter_size from the file")
    eq(p.summary_autohide, 10, "summary_autohide default")
    near(p.opacity, 0.6, 1e-12, "opacity default")
    eq(p.show_allies, true, "show_allies default")
end)

test("wrong type falls back", function()
    local v = Settings.load(memory_store({
        language = 5, toggle_key = "F6", summary_autohide = "5",
        window_x = {}, window_y = "300", opacity = "0.5", meter_size = false,
        show_allies = "yes", debug = 0,
    })).values
    for _, k in ipairs(KEYS) do
        eq(v[k], Settings.DEFAULTS[k], k .. " falls back")
    end
    -- a string that is not one of the languages, and nan, are as wrong as a wrong type
    local w = Settings.load(memory_store({ language = "de", opacity = 0 / 0, summary_autohide = 0 / 0 })).values
    eq(w.language, "auto", "unknown language")
    near(w.opacity, 0.6, 1e-12, "nan opacity")
    eq(w.summary_autohide, 10, "nan summary_autohide")
    -- a missing, unreadable or non-table file is a missing file
    local broken_reads = {
        function() return "not a table" end,
        function() return 42 end,
        function() error("cannot read") end,
    }
    for i, read in ipairs(broken_reads) do
        local b = Settings.load({ read = read, write = function() end }).values
        for _, k in ipairs(KEYS) do
            eq(b[k], Settings.DEFAULTS[k], "broken read " .. i .. " " .. k)
        end
    end
end)

test("numbers clamped", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    local lo = load({
        opacity = 0, meter_size = -3, summary_autohide = -5,
        window_x = -1e9, window_y = -20000,
    })
    near(lo.opacity, 0.1, 1e-12, "opacity min")
    near(lo.meter_size, 0.5, 1e-12, "meter_size min")
    eq(lo.summary_autohide, 0, "summary_autohide min")
    eq(lo.window_x, -16384, "window_x min")
    eq(lo.window_y, -16384, "window_y min")
    local hi = load({
        opacity = 5, meter_size = 10, summary_autohide = 9999,
        window_x = 1e9, window_y = math.huge,
    })
    near(hi.opacity, 1, 1e-12, "opacity max")
    near(hi.meter_size, 2, 1e-12, "meter_size max")
    eq(hi.summary_autohide, 600, "summary_autohide max")
    eq(hi.window_x, 16384, "window_x max")
    eq(hi.window_y, 16384, "window_y max")
    -- the bounds themselves and values inside the range stay as they are
    local edge = load({ opacity = 0.1, meter_size = 2, summary_autohide = 600 })
    near(edge.opacity, 0.1, 1e-12, "opacity at its minimum")
    near(edge.meter_size, 2, 1e-12, "meter_size at its maximum")
    eq(edge.summary_autohide, 600, "summary_autohide at its maximum")
    local mid = load({ opacity = 0.5, meter_size = 1.25 })
    near(mid.opacity, 0.5, 1e-12, "opacity inside")
    near(mid.meter_size, 1.25, 1e-12, "meter_size inside")
    -- counts and pixels are whole numbers: rounded, and stored as integers even when the file has floats
    eq(load({ window_x = -435 }).window_x, -435, "a place left of the game's picture is one")
    local whole = load({ window_x = 40.0, window_y = 300.4, summary_autohide = 2.5 })
    eq(whole.window_x, 40, "window_x")
    eq(whole.window_y, 300, "window_y rounded")
    eq(whole.summary_autohide, 3, "summary_autohide rounded")
    for _, k in ipairs({ "window_x", "window_y", "summary_autohide", "toggle_key" }) do
        eq(math.type(whole[k]), "integer", k .. " is an integer")
    end
end)

-- toggle_key is a virtual-key code, not a quantity: 0 must not become 1 (the left mouse button,
-- DD2's light attack) and 1000 must not become 254 (VK_OEM_CLEAR). A bad code is as wrong as a
-- wrong type.
test("toggle_key out of range rejected", function()
    local function key_from_file(value)
        return Settings.load(memory_store({ toggle_key = value })).values.toggle_key
    end
    eq(key_from_file(0), 0x75, "0 (unbound) falls back, not clamped to 1")
    eq(key_from_file(-1), 0x75, "negative falls back")
    eq(key_from_file(255), 0x75, "above 254 falls back")
    eq(key_from_file(1000), 0x75, "1000 falls back, not clamped to 254")
    eq(key_from_file(1e9), 0x75, "huge falls back")
    eq(key_from_file(math.huge), 0x75, "inf falls back")
    eq(key_from_file(-math.huge), 0x75, "-inf falls back")
    eq(key_from_file(0 / 0), 0x75, "nan falls back")
    eq(key_from_file(117.5), 0x75, "a fraction is not a key code")
    eq(key_from_file("117"), 0x75, "a string is not a key code")
    -- the valid range stays as it is; a float with a whole value is stored as an integer
    eq(key_from_file(1), 1, "lowest code")
    eq(key_from_file(254), 254, "highest code")
    eq(key_from_file(0x76), 0x76, "F7")
    eq(key_from_file(118.0), 118, "whole float accepted")
    eq(math.type(key_from_file(118.0)), "integer", "stored as an integer")

    -- the menu path refuses the same values and leaves the key and the file alone
    local store = memory_store({ toggle_key = 0x76 })
    local s = Settings.load(store)
    for _, bad in ipairs({ 0, -1, 255, 1000, 117.5, 0 / 0, math.huge, "117", false }) do
        eq(s:set("toggle_key", bad), false, "set refuses " .. tostring(bad))
        eq(s.values.toggle_key, 0x76, "toggle_key unchanged after " .. tostring(bad))
    end
    eq(s:flush(), false, "refusals leave nothing to save")
    eq(#store.writes, 0, "rejections write nothing")
    -- F10: the file's F7 moved the journal to F8 and the settings to F9
    eq(s:set("toggle_key", 0x79), true, "a valid code is accepted")
    eq(s.values.toggle_key, 0x79, "toggle_key changed")
    eq(s:set("toggle_key", 254), true, "highest code accepted")
    eq(s:set("toggle_key", 1), true, "lowest code accepted")
    eq(s.values.toggle_key, 1, "toggle_key at the lowest code")
    eq(#store.writes, 0, "set does not write")
    eq(s:flush(), true, "flush saves the changes")
    eq(store.data.toggle_key, 1, "toggle_key written")
    eq(#store.writes, 1, "one write for all the changes")
end)

test("set validates, flush writes once", function()
    local store = memory_store({ language = "en" })
    local s = Settings.load(store)

    eq(s:set("opacity", 0.5), true, "valid number accepted")
    near(s.values.opacity, 0.5, 1e-12, "opacity changed")
    eq(#store.writes, 0, "set does not write")

    eq(s:set("opacity", "0.9"), false, "wrong type rejected")
    near(s.values.opacity, 0.5, 1e-12, "opacity unchanged after a rejection")
    eq(s:set("language", "de"), false, "language outside the list rejected")
    eq(s.values.language, "en", "language unchanged after a rejection")
    eq(s:set("debug", nil), false, "nil rejected")
    eq(s:set("show_allies", 1), false, "a number is not a boolean")

    eq(s:set("opacity", 7), true, "out of range number accepted")
    near(s.values.opacity, 1, 1e-12, "and clamped")
    eq(s:set("summary_autohide", 7.4), true, "fraction accepted")
    eq(s.values.summary_autohide, 7, "and rounded")
    eq(s:set("language", "ru"), true, "language")
    eq(s:set("show_allies", false), true, "boolean false is a value, not a rejection")
    eq(s.values.show_allies, false, "show_allies off")
    eq(#store.writes, 0, "still nothing written after many changes")
    eq(store.data.language, "en", "the file still holds the old value")

    -- one flush writes everything
    eq(s:flush(), true, "flush wrote")
    eq(#store.writes, 1, "one write")
    near(store.data.opacity, 1, 1e-12, "the clamped value is written")
    eq(store.data.show_allies, false, "show_allies off written")
    eq(count_keys(store.data), #KEYS - 2, "the whole table is written, but the place the display is to give")
    eq(store.data.language, "ru", "other values travel along")

    -- the table handed to the store is a snapshot, not the live values
    store.data.language = "en"
    eq(s.values.language, "ru", "store cannot change the live values")

    -- nothing changed since: flush does nothing
    eq(s:flush(), false, "flush without changes")
    eq(#store.writes, 1, "no second write")

    -- same value again: accepted, still nothing to save
    eq(s:set("language", "ru"), true, "same value accepted")
    eq(s:flush(), false, "a same-value set is not a change")
    eq(#store.writes, 1, "no write when nothing changed")

    -- a new change makes it dirty again, once
    eq(s:set("meter_size", 1.5), true, "meter_size")
    eq(s:set("meter_size", 1.25), true, "meter_size again")
    eq(s:flush(), true, "second flush")
    eq(#store.writes, 2, "one more write")
    eq(s:flush(), false, "and clean again")

    -- what was saved is what the next session loads
    local again = Settings.load(store).values
    for _, k in ipairs(KEYS) do
        eq(again[k], s.values[k], "reloaded " .. k)
    end

    -- a change undone before the flush still counts as a change (cheap, and always safe)
    local back = Settings.load(memory_store(nil))
    back:set("opacity", 0.5)
    back:set("opacity", Settings.DEFAULTS.opacity)
    eq(back:flush(), true, "dirty stays dirty")
end)

test("unknown key dropped", function()
    local store = memory_store({ meter_size = 1.5, foo = 1, extra = "x", [1] = "list item" })
    local s = Settings.load(store)
    eq(s.values.foo, nil, "foo dropped")
    eq(s.values.extra, nil, "extra dropped")
    eq(s.values[1], nil, "list item dropped")
    eq(count_keys(s.values), #KEYS, "only the known settings remain")
    near(s.values.meter_size, 1.5, 1e-12, "known key kept")

    eq(s:set("foo", 1), false, "set refuses an unknown key")
    eq(s:set(1, 1), false, "set refuses a non-string key")
    eq(s.values.foo, nil, "foo not stored")
    eq(#store.writes, 0, "nothing written for unknown keys")

    -- the first real save cleans the file
    eq(s:set("debug", true), true, "debug")
    eq(s:flush(), true, "saved")
    eq(store.data.foo, nil, "foo gone from the written table")
    eq(store.data.extra, nil, "extra gone from the written table")
    eq(count_keys(store.data), #KEYS - 2, "written table has the known settings only, the default place not yet")
end)

test("a failing store does not break settings", function()
    local s = Settings.load({
        read = function() error("disk gone") end,
        write = function() error("disk full") end,
    })
    eq(s.values.summary_autohide, 10, "defaults after a failed read")
    eq(s:set("summary_autohide", 20), true, "set does not touch the store")
    eq(s.values.summary_autohide, 20, "the value is live for this session")
    eq(s:flush(), false, "flush survives a failed write and reports it")
    eq(s.values.summary_autohide, 20, "the value stays live")
end)

test("a failed write keeps the settings dirty until a write works", function()
    local store = memory_store({})
    local broken = true
    local write = store.write
    store.write = function(t)
        if broken then error("disk full") end
        write(t)
    end
    local s = Settings.load(store)
    eq(s:set("meter_size", 1.5), true, "set")
    eq(s:flush(), false, "the write fails")
    eq(s:flush(), false, "and again")
    eq(#store.writes, 0, "nothing reached the file")
    broken = false
    eq(s:flush(), true, "the next flush writes")
    near(store.data.meter_size, 1.5, 1e-12, "the pending value is saved")
    eq(s:flush(), false, "and then it is clean")
    eq(#store.writes, 1, "one write")
end)

test("LIMITS exports the numeric ranges read-only", function()
    local L = Settings.LIMITS
    eq(type(L), "table", "LIMITS")
    -- every numeric setting has a range, nothing else does
    for _, k in ipairs(KEYS) do
        eq(type(L[k]) == "table", type(Settings.DEFAULTS[k]) == "number", "range of " .. k)
    end
    eq(L.language, nil, "a string setting has no range")
    eq(L.show_allies, nil, "a boolean has no range")
    near(L.opacity.min, 0.1, 1e-12, "opacity min")
    near(L.opacity.max, 1, 1e-12, "opacity max")
    eq(L.opacity.integer, nil, "opacity is not integer")
    near(L.meter_size.min, 0.5, 1e-12, "meter_size min")
    near(L.meter_size.max, 2, 1e-12, "meter_size max")
    eq(L.summary_autohide.min, 0, "summary_autohide min")
    eq(L.summary_autohide.integer, true, "summary_autohide is integer")
    eq(L.summary_autohide.max, 600, "summary_autohide max")
    eq(L.window_x.max, 16384, "window_x max")
    eq(L.toggle_key.min, 1, "toggle_key min")
    eq(L.toggle_key.max, 254, "toggle_key max")
    eq(L.toggle_key.code, true, "toggle_key is a code")
    eq(L.journal_key.min, 1, "journal_key min")
    eq(L.journal_key.max, 254, "journal_key max")
    eq(L.journal_key.code, true, "journal_key is a code")
    eq(L.settings_key.min, 1, "settings_key min")
    eq(L.settings_key.max, 254, "settings_key max")
    eq(L.settings_key.code, true, "settings_key is a code")

    -- read-only, at both levels
    eq(pcall(function() L.opacity = {} end), false, "cannot replace a range")
    eq(pcall(function() L.opacity.min = 0 end), false, "cannot edit a range")
    eq(pcall(function() L.extra = {} end), false, "cannot add a range")
    near(L.opacity.min, 0.1, 1e-12, "range unchanged")
    -- a copy: the validation does not read it
    local s = Settings.load(memory_store(nil))
    s:set("opacity", 0)
    near(s.values.opacity, 0.1, 1e-12, "opacity still clamped to the real limit")
    eq(L.halo, nil, "a switch has no range")
    for key in pairs(GONE) do eq(L[key], nil, key .. " is no setting") end

    -- every key can be walked
    local n = 0
    for _ in pairs(L) do n = n + 1 end
    eq(n, 12, "twelve numeric settings")
end)

test("the backdrop: on by default, a switch", function()
    eq(Settings.load(memory_store(nil)).values.halo, true, "a backdrop by default")
    eq(Settings.load(memory_store({ halo = true })).values.halo, true, "on")
    eq(Settings.load(memory_store({ halo = "yes" })).values.halo, true, "a text falls back")
    local s = Settings.load(memory_store(nil))
    eq(s:set("halo", false), true, "set"); eq(s:set("halo", 1), false, "a number is not a boolean")
end)

test("the settings of the look that went: read without a word, gone from the file with the next write", function()
    local old = { language = "ru", meter_size = 1.2, damage_numbers_style = "plates" }
    for key, value in pairs(GONE) do old[key] = value end
    local store = memory_store(old)
    local s = Settings.load(store)
    eq(s.dirty, false, "nothing to write by itself"); eq(count_keys(s.values), #KEYS, "none of them is a value")
    for key, value in pairs(GONE) do
        eq(Settings.DEFAULTS[key], nil, key .. ": no default"); eq(s.values[key], nil, key .. ": no value")
        eq(s:set(key, value), false, key .. " cannot be set")
    end
    eq(s.values.damage_numbers_style, "plates", "the underlined numbers are of the look there is")
    s:set("debug", true)
    eq(s:flush(), true, "written with the next change")
    for key in pairs(GONE) do eq(store.data[key], nil, key .. " is gone") end
    eq(store.data.language, "ru", "the others stay"); near(store.data.meter_size, 1.2, 1e-12, "as they were")
    -- broken ones are nobody's business any more
    for _, bad in ipairs({ "x", 0 / 0, {}, -1 }) do
        eq(Settings.load(memory_store({ bar_px = bad, renderer = bad, shadow = bad })).dirty, false, tostring(bad))
    end
end)

test("a file whose meter stood on a dark panel turns the backdrop on, once, and changes nothing else", function()
    -- as version 1.0.2 saved it: every setting there was, the panel chosen or not
    local function old(style)
        return { style = style, halo = false, opacity = 0.6, meter_size = 1.25, bar_size = 1.4,
            window_x = 100, toggle_key = 0x76, journal_key = 0x75, summary_allies = false, show_allies = true }
    end
    local store = memory_store(old("panel"))
    local s = Settings.load(store)
    eq(s.values.halo, true, "whoever chose a dark ground keeps one"); eq(s.values.style, nil, "the old choice is gone")
    eq(#store.writes, 0, "nothing written while loading")
    for key, value in pairs(old("panel")) do
        if key ~= "style" and key ~= "halo" then eq(s.values[key], value, key .. ": as saved") end
    end
    -- switched off by the player it stays off: the file has no panel any more
    s:set("halo", false)
    eq(s:flush(), true, "written"); eq(store.data.style, nil, "without the old choice")
    eq(Settings.load(store).values.halo, false, "off for good")
    -- any other file keeps what it says
    for _, style in ipairs({ "frameless", "glass", 2, true }) do
        eq(Settings.load(memory_store(old(style))).values.halo, false, tostring(style) .. ": no backdrop")
    end
    eq(Settings.load(memory_store({ halo = true, style = "frameless" })).values.halo, true, "one that was on stays on")
end)

test("the blocks a new install shows, and its journal", function()
    local store = memory_store(nil)
    local v = Settings.load(store).values
    for _, k in ipairs({
        "live_damage", "live_heal", "summary_damage", "summary_armor", "summary_heal", "summary_allies", "journal",
    }) do
        eq(v[k], true, k .. " is on")
    end
    for _, k in ipairs({ "live_taken", "live_other", "summary_enemies", "summary_other" }) do
        eq(v[k], false, k .. " is off")
    end
    eq(v.show_allies, true, "show_allies stays on")
    eq(v.journal_key, 0x76, "the journal key is F7")
    eq(math.type(v.journal_key), "integer", "a whole code")
    eq(v.history_file, false, "history.json is off")
    for _, k in ipairs(KEYS) do
        eq(v[k], Settings.DEFAULTS[k], "DEFAULTS." .. k)
    end
    eq(#store.writes, 0, "loading does not write")

    -- the switches come back from the file; a wrong type falls back to the default
    local f = Settings.load(memory_store({
        live_damage = false, summary_armor = false, journal = false, history_file = true, live_heal = 0, summary_other = "no",
    })).values
    eq(f.live_damage, false, "live_damage from the file")
    eq(f.summary_armor, false, "summary_armor from the file")
    eq(f.journal, false, "journal from the file")
    eq(f.history_file, true, "history_file from the file")
    eq(f.live_heal, true, "a number is no switch")
    eq(f.summary_other, false, "a string is no switch")
    local s = Settings.load(memory_store(nil))
    eq(s:set("live_taken", true), true, "a switch is set")
    eq(s:set("journal", 1), false, "a number is not a boolean")
    eq(s.values.live_taken, true, "live_taken on")
    eq(s.values.journal, true, "journal unchanged after a refusal")
end)

-- What 1.0.0, 1.0.1 and 1.0.2 had where a new install has something else now.
local WAS = { live_taken = true, live_other = true, summary_enemies = true, summary_other = true,
    enemy_hp_numbers = "all", boss_hp_numbers = "all", player_numbers = true, summary_autohide = 0, halo = false,
    opacity = 0.78 }
-- The same, as it is now: the switch of the player's numbers was the choice with the brackets.
local STILL = { player_numbers = "current_max_full" }
for key, value in pairs(WAS) do if STILL[key] == nil then STILL[key] = value end end
-- And the new ones.
local NEW = { live_taken = false, live_other = false, summary_enemies = false, summary_other = false,
    enemy_hp_numbers = "current_percent", boss_hp_numbers = "current_percent", player_numbers = "current_max",
    summary_autohide = 10, halo = true, opacity = 0.6 }

-- Every setting that `want` has.
local function has(s, want, what)
    for key, value in pairs(want) do eq(s.values[key], value, what .. ": " .. key) end
end

-- The file as those versions wrote it, all of it each time, with the changes of `o`; NONE: the key is not there.
local NONE = {}
local function file_of_then(o)
    local t = { language = "auto", toggle_key = 0x75, history_size = 10, window_x = 40, window_y = 300, scale = 1,
        show_allies = true, debug = false, live_damage = true, live_heal = true, summary_damage = true,
        summary_armor = true, summary_heal = true, summary_allies = true, journal = true, journal_key = 0x76,
        settings_key = 0x77, history_file = false, style = "frameless", bar_px = 3, outline = true, shadow = 0.8,
        enemy_hp_size = 1, buildup_bars = true, damage_numbers = true, damage_numbers_style = "rise",
        damage_numbers_size = 1, enemy_plate = true, enemy_plate_size = 1, hidden_stats = true, hidden_stats_size = 1 }
    for key, value in pairs(WAS) do t[key] = value end
    for key, value in pairs(o or {}) do
        if value == NONE then t[key] = nil else t[key] = value end
    end
    return t
end

test("a new install shows the main things; whoever has a file of an older version sees what he saw", function()
    has(Settings.load(memory_store(nil)), NEW, "a new install")
    -- the whole file, as each of them wrote it
    for what, o in pairs({ ["1.0.2"] = { meter_in_fight = true }, ["1.0.0"] = {} }) do
        local store = memory_store(file_of_then(o))
        local s = Settings.load(store)
        has(s, STILL, what); eq(s.dirty, false, "nothing written by loading")
        s:follow_display(factor(1920, 1080))
        s:flush()
        eq(store.data.scale, nil, what .. ": a file of now")
        has(Settings.load(store), STILL, what .. ", the start after it")
    end
    -- one of the keys not there, or not to be read: what that version had then
    for key in pairs(WAS) do
        for _, bad in ipairs({ NONE, "?", {} }) do
            local s = Settings.load(memory_store(file_of_then({ [key] = bad })))
            has(s, STILL, "without " .. key)
        end
    end
    local bare = Settings.load(memory_store({ scale = 1 }))
    has(bare, STILL, "a file with little else")
    -- what he had chosen himself
    local own = { live_taken = false, live_other = false, summary_enemies = false, summary_other = true,
        enemy_hp_numbers = "off", boss_hp_numbers = "percent", player_numbers = false, summary_autohide = 25,
        halo = true, opacity = 0.4 }
    local s = Settings.load(memory_store(file_of_then(own)))
    own.player_numbers = "off"
    has(s, own, "his own")
    eq(Settings.load(memory_store(file_of_then({ style = "panel" }))).values.halo, true, "the panel is the backdrop")
    eq(Settings.load(memory_store(file_of_then({ style = "panel", halo = NONE }))).values.halo, true, "so too")
    -- a file of now without them: as a new install; the numbers' switch is of then wherever it is
    has(Settings.load(memory_store({ meter_size = 1.2, damage_numbers = true })), NEW, "a file of this version")
    eq(Settings.load(memory_store({ player_numbers = true })).values.player_numbers, "current_max_full", "the switch")
    -- a reset gives the new ones to all of them
    for _, saved in ipairs({ file_of_then(), { scale = 1 }, own, {} }) do
        local store = memory_store(saved)
        s = Settings.load(store)
        s:follow_display(1)
        s:reset(1)
        has(s, NEW, "after a reset")
        s:flush()
        has(Settings.load(store), NEW, "and at the next start")
    end
    for key, value in pairs(NEW) do eq(Settings.as_new(key), value, "the reset of its row: " .. key) end
end)

test("enemy_hp_numbers: health and percent by default, one of six values, anything else refused", function()
    local values = { "off", "current", "current_max", "percent", "current_percent", "all" }
    local store = memory_store(nil)
    local s = Settings.load(store)
    eq(Settings.DEFAULTS.enemy_hp_numbers, "current_percent", "the default")
    eq(s.values.enemy_hp_numbers, "current_percent", "loaded without a file")
    eq(Settings.LIMITS.enemy_hp_numbers, nil, "a choice, no range")
    for _, value in ipairs(values) do
        eq(s:set("enemy_hp_numbers", value), true, value .. " accepted")
        eq(s.values.enemy_hp_numbers, value, value .. " kept")
        eq(Settings.load(memory_store({ enemy_hp_numbers = value })).values.enemy_hp_numbers, value, value .. " loads")
    end
    for _, wrong in ipairs({ "max", "ALL", "", 1, true }) do
        eq(s:set("enemy_hp_numbers", wrong), false, tostring(wrong) .. " refused")
        eq(Settings.load(memory_store({ enemy_hp_numbers = wrong })).values.enemy_hp_numbers, "current_percent",
            tostring(wrong) .. " in the file falls back")
    end
    eq(s.values.enemy_hp_numbers, "all", "the last good value stays")
end)

test("boss_hp_numbers: health and percent by default, the same six values as the numbers over enemies, set apart from them", function()
    local values = { "off", "current", "current_max", "percent", "current_percent", "all" }
    local s = Settings.load(memory_store(nil))
    eq(Settings.DEFAULTS.boss_hp_numbers, "current_percent", "the default")
    eq(s.values.boss_hp_numbers, "current_percent", "loaded without a file")
    eq(Settings.LIMITS.boss_hp_numbers, nil, "a choice, no range")
    for _, value in ipairs(values) do
        eq(s:set("boss_hp_numbers", value), true, value .. " accepted")
        eq(s.values.boss_hp_numbers, value, value .. " kept")
        eq(s.values.enemy_hp_numbers, "current_percent", value .. ": the numbers over enemies keep theirs")
        eq(Settings.load(memory_store({ boss_hp_numbers = value })).values.boss_hp_numbers, value, value .. " loads")
    end
    for _, wrong in ipairs({ "max", "ALL", "", 1, true }) do
        eq(s:set("boss_hp_numbers", wrong), false, tostring(wrong) .. " refused")
        eq(Settings.load(memory_store({ boss_hp_numbers = wrong })).values.boss_hp_numbers, "current_percent",
            tostring(wrong) .. " in the file falls back")
    end
    eq(s.values.boss_hp_numbers, "all", "the last good value stays")
    s:set("enemy_hp_numbers", "off")
    eq(s.values.boss_hp_numbers, "all", "the numbers over enemies off: the boss's stay")
end)

test("player_numbers: off, with the max, that by default, or with the full max too; a file with the switch it was",
    function()
    local function load(t)
        local store = memory_store(t)
        local s = Settings.load(store)
        eq(s.dirty, false, "loading writes nothing"); eq(#store.writes, 0, "nor by itself")
        return s.values.player_numbers
    end
    eq(load(nil), "current_max", "without a file")
    for _, value in ipairs({ "off", "current_max", "current_max_full" }) do
        eq(load({ player_numbers = value }), value, value)
    end
    eq(load({ player_numbers = false }), "off", "the switch off"); eq(load({ player_numbers = true }),
        "current_max_full", "the switch on: they had the brackets")
    for _, bad in ipairs({ "all", "", 1 }) do
        eq(load({ player_numbers = bad }), "current_max", tostring(bad) .. " falls back")
    end
    local s = Settings.load(memory_store({ player_numbers = false }))
    eq(Settings.LIMITS.player_numbers, nil, "no range")
    eq(s:set("player_numbers", "current_max_full"), true, "set"); eq(s:set("player_numbers", true), false, "no switch")
    eq(s:set("player_numbers", "percent"), false, "nor another format")
    eq(s.values.player_numbers, "current_max_full", "the last good value stays")
    eq(s:flush(), true, "written"); eq(s.store.data.player_numbers, "current_max_full", "as its name")
end)

test("meter_in_fight: on by default, a switch, saved and read back", function()
    eq(Settings.DEFAULTS.meter_in_fight, true, "the default: a fight opens the meter, as before")
    local store = memory_store(nil)
    local s = Settings.load(store)
    eq(s.values.meter_in_fight, true, "loaded without a file")
    eq(Settings.LIMITS.meter_in_fight, nil, "no range")
    eq(s:set("meter_in_fight", "no"), false, "a text refused")
    eq(s:set("meter_in_fight", 0), false, "a number refused")
    eq(s:set("meter_in_fight", false), true, "off"); eq(s.values.meter_in_fight, false, "kept")
    eq(s:flush(), true, "written")
    eq(store.data.meter_in_fight, false, "in the file")
    eq(Settings.load(store).values.meter_in_fight, false, "read back off")
    eq(Settings.load(memory_store({ meter_in_fight = 1 })).values.meter_in_fight, true,
        "a number in the file falls back")
end)

test("summary_after_fight: on by default; a file from before it takes its meter_in_fight", function()
    local function load(t) return Settings.load(memory_store(t)).values.summary_after_fight end
    eq(Settings.DEFAULTS.summary_after_fight, true, "the default"); eq(load(nil), true, "no file")
    eq(load({ meter_in_fight = false }), false, "the meter kept out of fights: no window after them either")
    eq(load({ meter_in_fight = true }), true, "the meter on"); eq(load({ scale = 1 }), true, "a file older than both")
    eq(load({ meter_in_fight = false, summary_after_fight = true }), true, "the file's own wins")
    eq(load({ meter_in_fight = true, summary_after_fight = false }), false, "and the other way")
    eq(load({ meter_in_fight = false, summary_after_fight = "yes" }), false, "a broken one is as good as none")
    local s = Settings.load(memory_store({ meter_in_fight = false }))
    eq(s.dirty, false, "loading writes nothing")
    eq(s:set("meter_in_fight", true), true, "the meter on again")
    eq(s.values.summary_after_fight, false, "it does not follow a later change")
    eq(s:flush(), true, "written"); eq(s.store.data.summary_after_fight, false, "the file has its own now")
end)

test("meal_time: the picture and the number by default, one of four", function()
    local function load(t) return Settings.load(memory_store(t)).values.meal_time end
    eq(load(nil), "both", "without a file")
    for _, value in ipairs({ "picture", "number", "both", "off" }) do eq(load({ meal_time = value }), value, value) end
    for _, bad in ipairs({ "ring", true, 1 }) do eq(load({ meal_time = bad }), "both", "not one of them") end
    -- it is not one of the parts that the old switch of the hidden stats turned off
    eq(load({ hidden_stats = false }), "both", "a file with all the hidden stats off")
    local s = Settings.load(memory_store(nil))
    eq(s:set("meal_time", "both"), true, "set"); eq(s:set("meal_time", "circle"), false, "refused")
    eq(s.values.meal_time, "both", "the last good value stays")
end)

test("ailment_time: the ring and the number by default, one of four", function()
    local function load(t) return Settings.load(memory_store(t)).values.ailment_time end
    eq(load(nil), "both", "without a file"); eq(load({ meal_time = "off" }), "both", "whatever the meal's is")
    for _, value in ipairs({ "picture", "number", "both", "off" }) do
        eq(load({ ailment_time = value }), value, value)
    end
    for _, bad in ipairs({ "circle", true, 1 }) do eq(load({ ailment_time = bad }), "both", "not one of them") end
end)

test("enemy_hp_size: 1 by default, a factor from 0.5 to 3, clamped", function()
    local function load(t) return Settings.load(memory_store(t)).values.enemy_hp_size end
    eq(Settings.DEFAULTS.enemy_hp_size, 1.0, "the default")
    eq(load(nil), 1.0, "loaded without a file")
    local L = Settings.LIMITS.enemy_hp_size
    near(L.min, 0.5, 1e-12, "min 0.5"); near(L.max, 3, 1e-12, "max 3")
    eq(L.integer, nil, "not a whole number"); eq(L.code, nil, "a quantity")
    near(load({ enemy_hp_size = 0.1 }), 0.5, 1e-12, "below: the least")
    near(load({ enemy_hp_size = 7 }), 3, 1e-12, "above: the most")
    near(load({ enemy_hp_size = 1.5 }), 1.5, 1e-12, "inside: kept")
    eq(load({ enemy_hp_size = "2" }), 1.0, "a text falls back")
    eq(load({ enemy_hp_size = 0 / 0 }), 1.0, "nan falls back")
    local s = Settings.load(memory_store(nil))
    eq(s:set("enemy_hp_size", 2.5), true, "set"); near(s.values.enemy_hp_size, 2.5, 1e-12, "kept")
    eq(s:set("enemy_hp_size", 9), true, "clamped, not refused"); near(s.values.enemy_hp_size, 3, 1e-12, "to 3")
    eq(s:set("enemy_hp_size", true), false, "a switch value refused")
    near(s.values.enemy_hp_size, 3, 1e-12, "the last good value stays")
end)

test("bar_size: 1 by default, a factor from 0.5 to 3, clamped", function()
    local function load(t) return Settings.load(memory_store(t)).values.bar_size end
    eq(Settings.DEFAULTS.bar_size, 1.0, "the default")
    eq(load(nil), 1.0, "loaded without a file")
    eq(load({ bar_px = 6, scale = 1.43 }), 1.0, "a file from before it: its pixels do not count here")
    local L = Settings.LIMITS.bar_size
    near(L.min, 0.5, 1e-12, "min 0.5"); near(L.max, 3, 1e-12, "max 3")
    eq(L.integer, nil, "not a whole number"); eq(L.code, nil, "a quantity")
    near(load({ bar_size = 0.1 }), 0.5, 1e-12, "below: the least")
    near(load({ bar_size = 7 }), 3, 1e-12, "above: the most")
    near(load({ bar_size = 1.5 }), 1.5, 1e-12, "inside: kept")
    eq(load({ bar_size = "2" }), 1.0, "a text falls back")
    eq(load({ bar_size = 0 / 0 }), 1.0, "nan falls back")
    local s = Settings.load(memory_store(nil))
    eq(s:set("bar_size", 2.5), true, "set"); near(s.values.bar_size, 2.5, 1e-12, "kept")
    eq(s:set("bar_size", true), false, "a switch value refused")
end)

test("damage numbers: on, rising, 100 % by default; the style one of two, the size 0.5 to 3", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    local D = Settings.DEFAULTS
    eq(D.damage_numbers, true, "on by default"); eq(load(nil).damage_numbers, true, "loaded without a file")
    eq(D.damage_numbers_style, "rise", "rise by default"); eq(load(nil).damage_numbers_style, "rise", "loaded")
    eq(D.damage_numbers_size, 1.0, "100 % by default"); eq(load(nil).damage_numbers_size, 1.0, "loaded")
    eq(load({ damage_numbers = false }).damage_numbers, false, "off kept")
    eq(load({ damage_numbers = "no" }).damage_numbers, true, "a text falls back")
    eq(Settings.LIMITS.damage_numbers_style, nil, "a choice, no range")
    for _, style in ipairs({ "rise", "plates" }) do
        eq(load({ damage_numbers_style = style }).damage_numbers_style, style, style .. " loads")
    end
    local s = Settings.load(memory_store(nil))
    eq(s:set("damage_numbers_style", "plates"), true, "plates accepted")
    for _, wrong in ipairs({ "Rise", "hitsplat", "", 1, true }) do
        eq(s:set("damage_numbers_style", wrong), false, tostring(wrong) .. " refused")
        eq(load({ damage_numbers_style = wrong }).damage_numbers_style, "rise", tostring(wrong) .. " falls back")
    end
    eq(s.values.damage_numbers_style, "plates", "the last good value stays")
    local L = Settings.LIMITS.damage_numbers_size
    near(L.min, 0.5, 1e-12, "min 0.5"); near(L.max, 3, 1e-12, "max 3")
    eq(L.integer, nil, "not a whole number"); eq(L.code, nil, "a quantity")
    near(load({ damage_numbers_size = 0.1 }).damage_numbers_size, 0.5, 1e-12, "below: the least")
    near(load({ damage_numbers_size = 7 }).damage_numbers_size, 3, 1e-12, "above: the most")
    near(load({ damage_numbers_size = 1.7 }).damage_numbers_size, 1.7, 1e-12, "inside: kept")
    eq(load({ damage_numbers_size = 0 / 0 }).damage_numbers_size, 1.0, "nan falls back")
end)

test("the hints on a boss: 100 % by default; the size a factor from 0.5 to 3, clamped", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    local D = Settings.DEFAULTS
    eq(D.enemy_plate_size, 1.0, "100 % by default"); eq(load(nil).enemy_plate_size, 1.0, "loaded")
    local L = Settings.LIMITS.enemy_plate_size
    near(L.min, 0.5, 1e-12, "min 0.5"); near(L.max, 3, 1e-12, "max 3")
    eq(L.integer, nil, "not a whole number"); eq(L.code, nil, "a quantity")
    near(load({ enemy_plate_size = 0.1 }).enemy_plate_size, 0.5, 1e-12, "below: the least")
    near(load({ enemy_plate_size = 7 }).enemy_plate_size, 3, 1e-12, "above: the most")
    near(load({ enemy_plate_size = 1.7 }).enemy_plate_size, 1.7, 1e-12, "inside: kept")
    eq(load({ enemy_plate_size = "2" }).enemy_plate_size, 1.0, "a text falls back")
    eq(load({ enemy_plate_size = 0 / 0 }).enemy_plate_size, 1.0, "nan falls back")
    local s = Settings.load(memory_store(nil))
    eq(s:set("enemy_plate_size", 2.5), true, "set"); near(s.values.enemy_plate_size, 2.5, 1e-12, "kept")
    eq(s:set("enemy_plate_size", 9), true, "clamped, not refused"); near(s.values.enemy_plate_size, 3, 1e-12, "to 3")
    eq(s.values.enemy_hp_size, 1.0, "the HP numbers keep their own size")
end)

test("which debilitations of a boss are shown, what opens the journal on a gamepad: one of the list, else the default",
    function()
    local function load(t) return Settings.load(memory_store(t)).values end
    for key, values in pairs({ signs_status = { "one", "all", "off" }, pad_open = { "l1_r3", "off" } }) do
        eq(Settings.DEFAULTS[key], values[1], key .. " by default"); eq(load(nil)[key], values[1], "without a file")
        eq(Settings.LIMITS[key], nil, "a choice, no range")
        local s = Settings.load(memory_store(nil))
        for _, value in ipairs(values) do
            eq(load({ [key] = value })[key], value, value .. " loads"); eq(s:set(key, value), true, value .. " is set")
        end
        for _, wrong in ipairs({ "", "Native", "none", 1, true }) do
            eq(s:set(key, wrong), false, tostring(wrong) .. " refused")
            eq(load({ [key] = wrong })[key], values[1], tostring(wrong) .. " falls back")
        end
        eq(s.values[key], values[#values], "the last good value stays")
    end
    -- the gamepad: a value that is none of the two is what a new install has
    for _, saved in ipairs({ "auto", "touchpad" }) do
        eq(load({ pad_open = saved }).pad_open, "l1_r3", saved .. " in a file: L1 + R3")
        eq(Settings.load(memory_store(nil)):set("pad_open", saved), false, saved .. " refused")
    end
    for _, key in ipairs({ "signs_weak", "signs_resist" }) do
        eq(Settings.DEFAULTS[key], true, key .. " on"); eq(load({ [key] = false })[key], false, key .. " off kept")
        eq(load({ [key] = "no" })[key], true, "a text falls back")
    end
end)

-- The weak point and what works best, what works worst, the debilitations: "true false one".
local function hints(v)
    return tostring(v.signs_weak) .. " " .. tostring(v.signs_resist) .. " " .. tostring(v.signs_status)
end

test("the hints on enemies of older files: what was seen of them stays, but the table of the enemies near", function()
    local NEW, NONE = "true true one", "false false off"
    local function load(t) return hints(Settings.load(memory_store(t)).values) end
    eq(load(nil), NEW, "a new install"); eq(load({}), NEW, "an empty file")
    -- 1.0.2: that table and the buildup, a switch each
    eq(load({ enemy_plate = false, buildup_bars = false }), NONE, "both off")
    eq(load({ enemy_plate = false, buildup_bars = true }), NEW, "the table off alone")
    eq(load({ enemy_plate = true, buildup_bars = false }), NEW, "the buildup off alone")
    eq(load({ enemy_plate = true, buildup_bars = true }), NEW, "neither off")
    eq(load({ enemy_plate = false }), NEW, "nothing said of the other")
    eq(load({ enemy_plate = false, buildup_bars = 0 }), NEW, "a number is no switch")
    -- a choice of both together and of the row under the boss's bar, whose parts had a switch each
    local signs = { enemy_info = "signs", signs_weak = true, signs_resist = true, signs_status = true,
        enemy_plate = false, buildup_bars = false }
    eq(load(signs), NEW, "the row, all of it")
    signs.signs_status = false
    eq(load(signs), "true true off", "without its debilitation")
    signs.signs_weak, signs.signs_status = false, true
    eq(load(signs), "false true one", "without the weak point")
    signs.signs_resist, signs.signs_status = false, false
    eq(load(signs), NONE, "without all three")
    for _, buildup in ipairs({ true, false }) do
        eq(load({ enemy_info = "full", signs_weak = false, signs_resist = false, signs_status = false,
            enemy_plate = false, buildup_bars = buildup }), "true true " .. (buildup and "all" or "off"),
            "the table's part goes to the row, the buildup is " .. tostring(buildup))
    end
    eq(load({ enemy_info = "full" }), "true true all", "the buildup was on by default")
    eq(load({ enemy_info = "off", signs_weak = true, signs_resist = true, signs_status = true, enemy_plate = true,
        buildup_bars = true }), NONE, "all of it off")
    eq(load({ enemy_info = "none", enemy_plate = false, buildup_bars = false }), NONE, "a choice that is none")
    -- a file of now has the last word, whatever else is in it
    for _, status in ipairs({ "off", "one", "all" }) do
        eq(load({ signs_weak = false, signs_resist = true, signs_status = status, enemy_info = "off",
            enemy_plate = false, buildup_bars = false }), "false true " .. status, status)
    end

    -- loading writes nothing; the next change saves it, and it is as chosen from then on
    local store = memory_store({ enemy_plate = false, buildup_bars = false })
    local s = Settings.load(store)
    eq(s.dirty, false, "nothing to write"); eq(#store.writes, 0, "nothing written")
    s:set("signs_status", "all")
    eq(s:flush(), true, "written at the next change"); eq(hints(store.data), "false false all", "as it is now")
    eq(store.data.enemy_info == nil and store.data.enemy_plate == nil and store.data.buildup_bars == nil, true,
        "without what was before")
    eq(load(store.data), "false false all", "at the next start too")
    -- a reset gives what a new install has
    s = Settings.load(memory_store({ enemy_plate = false, buildup_bars = false }))
    eq(table.concat(s:reset(1), " "):find("signs_status", 1, true) ~= nil, true, "told as changed")
    eq(hints(s.values), NEW, "the default")
end)

local PARTS = { "hidden_augments", "hidden_skills", "hidden_rings", "hidden_gear", "hidden_food", "hidden_camp" }

test("each part of the hidden stats has a switch of its own, on by default", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    eq(table.concat(Settings.HIDDEN_PARTS, " "), table.concat(PARTS, " "), "the six, in this order")
    for _, key in ipairs(PARTS) do
        eq(Settings.DEFAULTS[key], true, key .. " on by default"); eq(load(nil)[key], true, "loaded without a file")
        local off = load({ [key] = false })
        for _, other in ipairs(PARTS) do eq(off[other], other ~= key, key .. " off, alone: " .. other) end
        eq(load({ [key] = "no" })[key], true, "a text falls back"); eq(Settings.LIMITS[key], nil, "a switch, no range")
        local s = Settings.load(memory_store(nil))
        eq(s:set(key, false), true, "switched off"); eq(s.values[key], false, "off")
        eq(s:set(key, 0), false, "a number is not a switch")
    end
end)

test("a file with the one switch the hidden stats had: off, all six are off; on or missing, on; it is not saved again",
    function()
    local store = memory_store({ hidden_stats = false })
    local s = Settings.load(store)
    for _, key in ipairs(PARTS) do eq(s.values[key], false, key .. " off") end
    eq(s.values.hidden_stats, nil, "no such setting"); eq(s:set("hidden_stats", true), false, "nor can it be set")
    eq(s.dirty, false, "nothing is written by loading")
    s:set("hidden_rings", true)
    eq(s:flush(), true, "written at the next change")
    local saved = store.read()
    eq(saved.hidden_stats, nil, "without the old key"); eq(saved.hidden_rings, true, "with the new ones")
    eq(saved.hidden_camp, false, "each as it is")
    local again = Settings.load(store).values
    eq(again.hidden_rings, true, "on"); eq(again.hidden_augments, false, "off")
    for _, old in ipairs({ { hidden_stats = true }, {}, { hidden_stats = "no" }, { hidden_stats_size = 2 } }) do
        local v = Settings.load(memory_store(old)).values
        for _, key in ipairs(PARTS) do eq(v[key], true, key .. " on") end
    end
    eq(Settings.load(memory_store({ hidden_stats = false, hidden_food = true })).values.hidden_food, true,
        "a new key in the file has the last word")
end)

test("the settings file of 1.0.2: what became of its settings, all in one load, and the file after the next change",
    function()
    local old = { language = "ru", toggle_key = 0x75, summary_autohide = 20, meter_in_fight = false, history_size = 32,
        window_x = 2805, window_y = 693, opacity = 0.6, scale = 1.25, show_allies = false, summary_allies = true,
        debug = false, journal = true, journal_key = 0x76, settings_key = 0x77, history_file = true, style = "panel",
        halo = false, bar_px = 4, outline = true, shadow = 0.5, enemy_hp_numbers = "percent", boss_hp_numbers = "all",
        enemy_hp_size = 1.2, buildup_bars = false, player_numbers = false, damage_numbers = true,
        damage_numbers_style = "plates", damage_numbers_size = 1.1, enemy_plate = false, enemy_plate_size = 0.9,
        hidden_stats = false, hidden_stats_size = 1.4 }
    local store = memory_store(old)
    local s = Settings.load(store)
    local function converted(v, where)
        for _, key in ipairs(PARTS) do eq(v[key], false, where .. key .. " off, as the one switch") end
        eq(v.hidden_stats, nil, where .. "which is gone")
        for key in pairs(GONE) do eq(v[key], nil, where .. key .. " too") end
        eq(v.meter_in_fight, false, where .. "no meter in a fight")
        eq(v.summary_after_fight, false, where .. "and none after it"); eq(v.summary_autohide, 20, where .. "its time")
        eq(v.history_size, nil, where .. "no number of fights"); eq(v.history_file, true, where .. "still in the file")
        eq(v.halo, true, where .. "the panel is the backdrop"); eq(v.style, nil, where .. "and no style")
        eq(v.player_numbers, "off", where .. "the player's numbers still off")
        eq(hints(v), "false false off", where .. "no hints on enemies, as both were off")
        eq(v.language, "ru", where .. "the rest as it was"); eq(v.enemy_hp_size, 1.2, where .. "sizes")
        eq(v.meter_size, 1, where .. "the meter's own size, which there was none of")
    end
    converted(s.values, "loaded: ")
    eq(s.dirty, false, "nothing written by loading"); eq(store.data.hidden_stats, false, "the file as it was")
    s:set("debug", true); s:set("debug", false)
    eq(s:flush(), true, "written at the next change")
    converted(store.data, "the file: ")
    eq(store.data.scale, 1.25, "with the one size over the others, as long as the display is not known")
    local again = Settings.load(store)
    converted(again.values, "loaded again: ")
    again:follow_display(factor(1920, 1080))
    again:flush()
    local v = store.data
    near(v.meter_size, 1.3, 1e-12, "the meter as large as it was"); near(v.enemy_hp_size, 1.5, 1e-12, "health")
    near(v.damage_numbers_size, 1.4, 1e-12, "damage"); near(v.enemy_plate_size, 0.9, 1e-12, "the hints' own")
    eq(count_keys(v), #KEYS, "the file has the settings there are and no more")
    -- the same file with both on
    old.hidden_stats, old.meter_in_fight = true, true
    local on = Settings.load(memory_store(old)).values
    for _, key in ipairs(PARTS) do eq(on[key], true, key) end
    eq(on.summary_after_fight, true, "the summary as ever")
end)

test("how many fights to keep is no setting: one in the file of an older version goes with the next write", function()
    local store = memory_store({ history_size = 25, debug = true })
    local s = Settings.load(store)
    eq(s.values.history_size, nil, "no such value"); eq(s.values.debug, true, "the others are read")
    eq(s:set("history_size", 5), false, "nor can it be set")
    s:set("debug", false)
    s:flush()
    eq(store.data.history_size, nil, "gone from the file"); eq(store.data.debug, false, "which was written")
end)

test("summary_allies follows a saved show_allies", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    eq(load({ show_allies = false }).summary_allies, false, "a saved show_allies off")
    eq(load({ show_allies = false }).show_allies, false, "and show_allies itself stays off")
    eq(load({ show_allies = true }).summary_allies, true, "a saved show_allies on")
    eq(load({ show_allies = false, summary_allies = true }).summary_allies, true, "the file's own summary_allies wins")
    eq(load({ show_allies = true, summary_allies = false }).summary_allies, false, "and the other way")
    eq(load({}).summary_allies, true, "neither: the default")
    eq(load(nil).summary_allies, true, "no file: the default")
    eq(load({ show_allies = "no" }).summary_allies, true, "a show_allies of the wrong type does not count")
    eq(load({ show_allies = false, summary_allies = "yes" }).summary_allies, false, "a broken summary_allies is as good as none")

    -- only the load follows: later the two are independent
    local s = Settings.load(memory_store({ show_allies = false }))
    eq(s:set("show_allies", true), true, "show_allies on again")
    eq(s.values.summary_allies, false, "summary_allies does not follow a later change")
    eq(s:flush(), true, "saved")
    eq(Settings.load(memory_store(s.store.data)).values.summary_allies, false, "the file now holds its own summary_allies")
end)

test("the two keys never match", function()
    local store = memory_store({ toggle_key = 0x75 })
    local s = Settings.load(store)
    eq(s.values.journal_key, 0x76, "journal on F7")
    eq(s:set("journal_key", 0x75), false, "the journal key may not be the toggle key")
    eq(s.values.journal_key, 0x76, "journal_key unchanged")
    eq(s:set("toggle_key", 0x76), false, "the toggle key may not be the journal key")
    eq(s.values.toggle_key, 0x75, "toggle_key unchanged")
    eq(s:set("toggle_key", 118.0), false, "a whole float is the same code")
    eq(s:flush(), false, "refusals leave nothing to save")
    eq(#store.writes, 0, "and nothing written")

    -- the same value again is not a clash with the other key
    eq(s:set("toggle_key", 0x75), true, "toggle_key to itself")
    eq(s:set("journal_key", 0x76), true, "journal_key to itself")

    -- a code that is free is taken; the old one is free for the other key at once
    eq(s:set("toggle_key", 0x78), true, "a free code")
    eq(s:set("journal_key", 0x75), true, "the old toggle key is free now")
    eq(s.values.journal_key, 0x75, "journal_key on F6")
    eq(s:set("toggle_key", 0x75), false, "and now the journal's")
    eq(s:flush(), true, "the accepted changes are saved")
    eq(store.data.toggle_key, 0x78, "toggle_key saved")
    eq(store.data.journal_key, 0x75, "journal_key saved")

    -- a refusal is not a rejection of the other rules: a bad code is still false, a clash is false too
    eq(s:set("journal_key", 0), false, "0 refused")
    eq(s:set("journal_key", 0x78), false, "the toggle key refused")

    -- a file that already has both on one code is mended at load: the journal moves
    local w = Settings.load(memory_store({ toggle_key = 0x78, journal_key = 0x78 })).values
    eq(w.toggle_key, 0x78, "the toggle key stays")
    eq(w.journal_key, 0x76, "the journal key is the first of F7..F12 that differs")
end)

test("a saved toggle key of F7 moves the journal key", function()
    local function load(t) return Settings.load(memory_store(t)).values end
    local v = load({ toggle_key = 0x76 })
    eq(v.toggle_key, 0x76, "a 0.1 file keeps its toggle key")
    eq(v.journal_key, 0x77, "and the journal takes F8")
    eq(load({ toggle_key = 0x76, journal_key = 0x76 }).journal_key, 0x77, "a saved clash moves the journal key too")
    eq(load({ toggle_key = 0x76, journal_key = 0x7B }).journal_key, 0x7B, "a journal key that differs stays")
    eq(load({ toggle_key = 0x77 }).journal_key, 0x76, "F8 as the toggle key leaves F7 to the journal")
    eq(load({ toggle_key = 0x75 }).journal_key, 0x76, "F6 leaves F7 to the journal")
    eq(load({ toggle_key = 0x76, journal_key = 0 }).journal_key, 0x77, "a broken journal key falls back to F7, then moves")
    eq(math.type(load({ toggle_key = 0x76 }).journal_key), "integer", "a whole code")

    -- loading changes nothing in the file: the move is saved with the next change
    local store = memory_store({ toggle_key = 0x76 })
    local s = Settings.load(store)
    eq(#store.writes, 0, "loading does not write")
    eq(s:flush(), false, "and leaves nothing dirty")
    eq(s:set("meter_size", 1.5), true, "a later change")
    eq(s:flush(), true, "saved")
    eq(store.data.journal_key, 0x77, "with the journal key that works")
end)

test("journal_key code rules", function()
    local function key_from_file(value)
        return Settings.load(memory_store({ journal_key = value })).values.journal_key
    end
    eq(key_from_file(0), 0x76, "0 falls back, not clamped to 1")
    eq(key_from_file(255), 0x76, "255 falls back, not clamped to 254")
    eq(key_from_file(-1), 0x76, "negative falls back")
    eq(key_from_file(1000), 0x76, "1000 falls back")
    eq(key_from_file(117.5), 0x76, "a fraction is not a key code")
    eq(key_from_file(0 / 0), 0x76, "nan falls back")
    eq(key_from_file("119"), 0x76, "a string is not a key code")
    eq(key_from_file(0x78), 0x78, "F9 is taken")
    eq(key_from_file(1), 1, "lowest code")
    eq(key_from_file(254), 254, "highest code")
    eq(key_from_file(121.0), 121, "a whole float is accepted")
    eq(math.type(key_from_file(121.0)), "integer", "stored as an integer")

    local store = memory_store(nil)
    local s = Settings.load(store)
    for _, bad in ipairs({ 0, -1, 255, 1000, 117.5, 0 / 0, math.huge, "119", false }) do
        eq(s:set("journal_key", bad), false, "set refuses " .. tostring(bad))
        eq(s.values.journal_key, 0x76, "journal_key unchanged after " .. tostring(bad))
    end
    eq(s:flush(), false, "refusals leave nothing to save")
    eq(s:set("journal_key", 0x78), true, "F9 accepted")
    eq(s.values.journal_key, 0x78, "journal_key changed")
    eq(s:flush(), true, "saved")
    eq(store.data.journal_key, 0x78, "journal_key written")
end)

test("the settings' key: F8 by default, a code like the other two", function()
    local store = memory_store(nil)
    local v = Settings.load(store).values
    eq(Settings.DEFAULTS.settings_key, 0x77, "the default is F8")
    eq(v.settings_key, 0x77, "loaded without a file: F8")
    eq(math.type(v.settings_key), "integer", "a whole code")
    eq(Settings.load(memory_store({ settings_key = 0x7A })).values.settings_key, 0x7A, "F11 from the file")
    for _, bad in ipairs({ 0, 255, 117.5, "120", 0 / 0 }) do
        eq(Settings.load(memory_store({ settings_key = bad })).values.settings_key, 0x77, "falls back from " .. tostring(bad))
    end
    local s = Settings.load(store)
    for _, bad in ipairs({ 0, -1, 255, 117.5, 0 / 0, "120", true }) do
        eq(s:set("settings_key", bad), false, "set refuses " .. tostring(bad))
    end
    eq(s.values.settings_key, 0x77, "unchanged after the refusals")
    eq(s:set("settings_key", 0x7A), true, "F11 accepted")
    eq(s:flush(), true, "saved")
    eq(store.data.settings_key, 0x7A, "written")
end)

test("the three keys never match", function()
    local store = memory_store(nil)
    local s = Settings.load(store)
    local v = s.values
    eq(v.toggle_key ~= v.journal_key and v.journal_key ~= v.settings_key and v.toggle_key ~= v.settings_key, true,
        "the defaults differ")
    -- each refuses the code either of the others has
    eq(s:set("settings_key", 0x75), false, "not the toggle key")
    eq(s:set("settings_key", 0x76), false, "not the journal key")
    eq(s:set("toggle_key", 0x77), false, "the toggle key is not the settings key")
    eq(s:set("journal_key", 0x77), false, "nor the journal key")
    eq(v.toggle_key, 0x75, "toggle_key unchanged"); eq(v.journal_key, 0x76, "journal_key unchanged")
    eq(v.settings_key, 0x77, "settings_key unchanged")
    eq(s:flush(), false, "refusals leave nothing to save")
    -- to itself is no clash; a freed code is free for the others at once
    eq(s:set("settings_key", 0x77), true, "settings_key to itself")
    eq(s:set("settings_key", 0x7A), true, "a free code")
    eq(s:set("toggle_key", 0x77), true, "F8 is free now")
    eq(s:set("settings_key", 0x77), false, "and taken again")

    -- a file with clashes is mended at load, without writing: the toggle key stays, the journal key and then the
    -- settings key move to the first of F7..F12 that no other key has
    local function load(t) return Settings.load(memory_store(t)).values end
    local w = load({ toggle_key = 0x77 })
    eq(w.toggle_key, 0x77, "a toggle key of F8 stays"); eq(w.journal_key, 0x76, "the journal keeps F7")
    eq(w.settings_key, 0x78, "the settings move to F9")
    w = load({ toggle_key = 0x76 })
    eq(w.journal_key, 0x77, "a toggle key of F7: the journal takes F8")
    eq(w.settings_key, 0x78, "and the settings F9")
    w = load({ journal_key = 0x77 })
    eq(w.journal_key, 0x77, "a journal key of F8 stays"); eq(w.settings_key, 0x76, "the settings take the free F7")
    w = load({ toggle_key = 0x78, journal_key = 0x78, settings_key = 0x78 })
    eq(w.toggle_key, 0x78, "all on F9: the toggle key stays"); eq(w.journal_key, 0x76, "the journal takes F7")
    eq(w.settings_key, 0x77, "the settings F8")
    w = load({ settings_key = 0x75 })
    eq(w.settings_key, 0x77, "the toggle key's F6: the settings take F8")
    w = load({ toggle_key = 0x76, journal_key = 0x77, settings_key = 0x77 })
    eq(w.journal_key, 0x77, "a journal key that differs stays"); eq(w.settings_key, 0x78, "the settings key moves")
    local st = memory_store({ toggle_key = 0x77 })
    local loaded = Settings.load(st)
    eq(#st.writes, 0, "loading does not write"); eq(loaded:flush(), false, "and leaves nothing dirty")
end)

-- The sizes: of the meter, the damage numbers, the health numbers and the hints on enemies.
local SIZES = { "meter_size", "damage_numbers_size", "enemy_hp_size", "enemy_plate_size" }

local function sizes(v)
    return string.format("%g %g %g %g", v[SIZES[1]], v[SIZES[2]], v[SIZES[3]], v[SIZES[4]])
end

-- `saved` read, and the sizes once the display is known, w x h; every start after it leaves them there.
local function turned(saved, w, h)
    local store = memory_store(saved)
    local s = Settings.load(store)
    eq(#store.writes, 0, "loading does not write")
    eq(s:follow_display(factor(w, h)), true, "something to save"); eq(s:flush(), true, "saved")
    eq(store.data.scale, nil, "the old size is gone from the file")
    eq(store.data.scale_by_display, nil, "and its mark")
    eq(sizes(store.data), sizes(s.values), "the sizes are in it")
    for _, d in ipairs({ { w, h }, { 1280, 720 }, { 3840, 2160 } }) do
        local again = Settings.load(store)
        eq(again:follow_display(factor(d[1], d[2])), false, "not twice"); eq(again:flush(), false, "nothing to save")
        eq(sizes(again.values), sizes(s.values), "they stay")
    end
    eq(s:follow_display(factor(1280, 720)), false, "nor in a session with another resolution")
    eq(sizes(s.values), sizes(store.data), "they stay in it")
    return sizes(s.values), s.values
end

test("the one size of 1.0.2, in pixels, goes into those it multiplied: all as large on this display as before",
    function()
    for _, w in ipairs({
        -- scale, the display, what the meter, the damage and the health numbers get; the hints keep theirs
        { 1, 1920, 1080, "1 1 1 1" }, { 1.25, 1920, 1080, "1.3 1.3 1.3 1" }, { 0.6, 1920, 1080, "0.6 0.6 0.6 1" },
        { 1, 2560, 1440, "0.8 0.8 0.8 1" }, { 1.43, 3440, 1440, "1.1 1.1 1.1 1" },
        { 1.25, 2560, 1440, "0.9 0.9 0.9 1" }, { 1, 3840, 2160, "0.5 0.5 0.5 1" }, { 2, 3840, 2160, "1 1 1 1" },
        -- on a smaller display a size is as many pixels as at 1920 x 1080
        { 1, 1280, 720, "1 1 1 1" }, { 1.25, 1280, 720, "1.3 1.3 1.3 1" }, { 0.8, 1280, 800, "0.8 0.8 0.8 1" },
        { 1, 1920, 1200, "1 1 1 1" }, -- higher than 16:9: its width says how large it is
        -- as far as they go: 50 % is the least
        { 2, 1280, 720, "2 2 2 1" }, { 0.6, 3840, 2160, "0.5 0.5 0.5 1" },
    }) do
        eq(turned({ scale = w[1] }, w[2], w[3]), w[4], w[1] .. " at " .. w[2] .. "x" .. w[3])
    end
    -- sizes of their own, multiplied before it was rounded
    local own = { scale = 1.25, damage_numbers_size = 1.1, enemy_hp_size = 1.5, enemy_plate_size = 0.9 }
    eq(turned(own, 1920, 1080), "1.3 1.4 1.9 0.9"); eq(turned(own, 2560, 1440), "0.9 1 1.4 0.9")
    eq(turned(own, 3840, 2160), "0.6 0.7 0.9 0.9"); eq(turned(own, 1280, 720), "1.3 1.4 1.9 0.9")
    -- 300 % is the most of the two that had a size of their own
    eq(turned({ scale = 2, damage_numbers_size = 1.8, enemy_hp_size = 1.2 }, 1920, 1080), "2 3 2.4 1")
    -- the rest of what is about the meter is not of that size
    local _, v = turned({ scale = 2, bar_size = 1.4, window_x = 41, window_y = 310 }, 1920, 1080)
    near(v.bar_size, 1.4, 1e-12, "how thick the bars are"); eq(v.window_x, 41, "a saved place"); eq(v.window_y, 310)
end)

test("the one size that followed the display goes into the same ones as it is", function()
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local function of(saved)
            saved.scale_by_display = true
            return (turned(saved, d[1], d[2]))
        end
        eq(of({ scale = 1 }), "1 1 1 1"); eq(of({ scale = 1.3 }), "1.3 1.3 1.3 1")
        eq(of({ scale = 1.5, damage_numbers_size = 0.8, enemy_hp_size = 1.2, enemy_plate_size = 1.4 }),
            "1.5 1.2 1.8 1.4")
        eq(of({ scale = 1, damage_numbers_size = 1.25, enemy_hp_size = 1.13 }), "1 1.25 1.13 1", "at 100 % none moves")
        eq(of({ scale = 0.5, damage_numbers_size = 0.5 }), "0.5 0.5 0.5 1", "the least")
        eq(of({ scale = 2, damage_numbers_size = 3, enemy_hp_size = 1.5 }), "2 3 3 1", "the most")
    end
end)

test("saved before the display is known: the old size stays in the file and goes into the others once", function()
    for _, w in ipairs({ { nil, "1.1 1.3 1.1 1.2" }, { true, "1.4 1.7 1.4 1.2" } }) do
        local mark, want = w[1], w[2]
        local store = memory_store({ scale = 1.43, scale_by_display = mark, damage_numbers_size = 1.2,
            enemy_plate_size = 1.2 })
        for start = 1, 3 do -- of the game, left at its title every time
            local s = Settings.load(store)
            eq(sizes(s.values), "1 1.2 1 1.2", "as they are until the display is known")
            s:set("debug", start % 2 == 1)
            eq(s:flush(), true, "saved"); eq(store.data.scale, 1.43, "the old size is not lost")
            eq(store.data.scale_by_display, mark == true, "nor what it is of")
            eq(sizes(store.data), "1 1.2 1 1.2", "nor in the sizes yet"); eq(s.values.scale, nil, "no value of ours")
        end
        eq(turned(store.data, 3440, 1440), want, "then as ever")
    end
    -- the display is known before the write goes well
    local store = memory_store({ scale = 1.5 })
    local write = store.write
    store.write = function() error("disk full") end
    local s = Settings.load(store)
    s:follow_display(1)
    eq(s:flush(), false, "not written"); eq(store.data.scale, 1.5, "the file as it was")
    eq(sizes(Settings.load(store).values), "1 1 1 1", "the next start would do it again")
    store.write = write
    eq(s:flush(), true); eq(sizes(store.data), "1.5 1.5 1.5 1"); eq(store.data.scale, nil)
end)

test("no size saved, or one that cannot be read: 100 % of the display, nothing to turn", function()
    for name, data in pairs({ ["no file"] = false, ["no size"] = { opacity = 0.5 }, ["a text"] = { scale = "big" },
        ["nan"] = { scale = 0 / 0 }, ["a table"] = { scale = {} }, ["the meter's a text"] = { meter_size = "big" },
        ["the mark alone"] = { scale_by_display = true } }) do
        local store = memory_store(data or nil)
        local s = Settings.load(store)
        eq(#store.writes, 0, name .. ": loading does not write")
        eq(s:follow_display(factor(1920, 1080)), false, name .. ": is there anything to save")
        eq(sizes(s.values), "1 1 1 1", name .. ": the defaults")
    end
    eq(turned({ scale = 1.2, scale_by_display = 7 }, 3840, 2160), "0.6 0.6 0.6 1", "a broken mark is none")
    -- what is no factor turns nothing and is asked again
    local s = Settings.load(memory_store({ scale = 1.43 }))
    for _, f in ipairs({ 0, -1, 0 / 0, math.huge }) do
        eq(s:follow_display(f), false, "a factor of " .. tostring(f)); eq(sizes(s.values), "1 1 1 1", "nothing changed")
    end
    eq(s:follow_display(factor(3440, 1440)), true, "the next one is good"); eq(sizes(s.values), "1.1 1.1 1.1 1")
    -- a file that cannot be read or written raises nothing
    local broken = Settings.load({ read = function() error("no file") end, write = function() error("read-only") end })
    eq(pcall(broken.follow_display, broken, 2), true, "a store that fails")
    eq(broken:flush(), false, "not written")
end)

test("a new install starts at 100 % on every display", function()
    for _, d in ipairs({ { 1024, 768 }, { 1280, 720 }, { 1280, 800 }, { 1920, 800 }, { 1920, 1080 }, { 3440, 1440 },
        { 3840, 2160 } }) do
        local s = Settings.load(memory_store(nil))
        s:follow_display(factor(d[1], d[2]))
        eq(sizes(s.values), "1 1 1 1", d[1] .. "x" .. d[2])
    end
    -- a size chosen before the display is known is the player's
    local s = Settings.load(memory_store(nil))
    s:set("meter_size", 0.8)
    s:follow_display(factor(3840, 2160))
    eq(sizes(s.values), "0.8 1 1 1", "chosen: it stays")
end)

test("a reset: everything as a new install has it on this display, but the language and the journal", function()
    local other = { language = "ru", toggle_key = 0x77, journal_key = 0x75, settings_key = 0x76, summary_autohide = 5,
        window_x = 900, window_y = 800, opacity = 0.5, meter_size = 1.5, pad_open = "off",
        bar_size = 2.0, enemy_hp_numbers = "off", boss_hp_numbers = "percent", enemy_hp_size = 2.0,
        meal_time = "off", ailment_time = "off", damage_numbers_style = "plates", damage_numbers_size = 2.0,
        signs_status = "all",
        enemy_plate_size = 2.0, player_numbers = "off" }
    for key, default in pairs(Settings.DEFAULTS) do
        if type(default) == "boolean" then other[key] = not default end
    end
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local new = Settings.load(memory_store(nil))
        new:follow_display(factor(d[1], d[2]))
        for name, was in pairs({ ["everything changed"] = other, ["one in pixels"] = { scale = 2, language = "ru" },
                ["a new one"] = { language = "ru" } }) do
            local store = memory_store(was)
            local s = Settings.load(store)
            s:follow_display(factor(d[1], d[2]))
            s:flush()
            local before, writes = {}, #store.writes
            for key, value in pairs(s.values) do before[key] = value end
            local changed = {}
            for _, key in ipairs(s:reset(factor(d[1], d[2]))) do changed[key] = true end
            for key in pairs(Settings.DEFAULTS) do
                local kept = key == "language" or key == "journal" or key == "history_file"
                local want = new.values[key]
                if kept then want = before[key] end
                eq(s.values[key], want, name .. " " .. d[1] .. " " .. key)
                eq(changed[key] == true, before[key] ~= want, name .. " " .. d[1] .. " told: " .. key)
            end
            eq(s.values.language, "ru", "the language")
            if was == other then
                eq(s.values.journal, false, "no journal"); eq(s.values.history_file, true, "but the fights saved")
            end
            eq(#store.writes, writes, "not written by itself"); eq(s.dirty, next(changed) ~= nil, "but to be")
            -- the next start has the same
            s:flush()
            eq(store.data.scale, nil, "no old size left")
            local again = Settings.load(memory_store(s.values))
            eq(again:follow_display(factor(d[1], d[2])), false, "nothing more to turn")
            for key, value in pairs(s.values) do eq(again.values[key], value, "then too: " .. key) end
        end
    end
end)

test("a reset before the display is known, and twice", function()
    local s = Settings.load(memory_store({ window_x = 900, meter_size = 1.5 }))
    s:reset(nil)
    eq(s.placed, false, "the meter where it is by default"); eq(s.values.meter_size, 1.0, "of both")
    eq(s:follow_display(factor(3840, 2160)), true, "it gets known"); eq(s.placed, false, "still")
    eq(#s:reset(factor(3840, 2160)), 0, "again: nothing changes")
    eq(s:set("toggle_key", 0x78), true, "a key is free to be chosen as ever")
    -- the old size that was still to go into the others goes with them, also when it is all there was to reset
    for _, f in ipairs({ 0, factor(3840, 2160) }) do
        local store = memory_store({ scale = 2 })
        s = Settings.load(store)
        eq(#s:reset(f > 0 and f or nil), count_keys(NEW), "the defaults that were others then, and no other value")
        eq(s:flush(), true, "to be saved"); eq(store.data.scale, nil, "the old one is gone")
        s:follow_display(factor(3840, 2160))
        eq(sizes(s.values), "1 1 1 1", "as in a new install")
    end
end)

-- The place in the settings and whether it is the player's, and what the file has of it.
local function placed(s) return string.format("%s %d %d", s.placed, s.values.window_x, s.values.window_y) end
local function filed(store) return tostring(store.data.window_x) .. " " .. tostring(store.data.window_y) end
local NOT_HIS = "false 1454 310"               -- the numbers of 1920 x 1080: the overlay goes by the display

test("the meter's place: none before the player has moved it, on any display; a saved or a chosen one stays", function()
    local store = memory_store(nil)
    local s = Settings.load(store)
    eq(placed(s), NOT_HIS, "a new install")
    eq(s:follow_display(factor(3840, 2160)), false, "nothing to save"); eq(placed(s), NOT_HIS, "at 4K")
    s:set("debug", true)
    s:flush()
    eq(filed(store), "nil nil", "none in the file")
    local again = Settings.load(store)
    again:follow_display(factor(1920, 1080))
    eq(placed(again), NOT_HIS, "nor after a start on another display")
    -- a saved one
    s = Settings.load(memory_store({ window_x = 900, window_y = 80 }))
    eq(s:follow_display(factor(3840, 2160)), false); eq(placed(s), "true 900 80", "as it was saved")
    s = Settings.load(memory_store({ window_x = 900 }))
    eq(placed(s), "true 900 310", "half of one is one")
    -- a chosen one, before and after the display is known
    for _, known in ipairs({ false, true }) do
        store = memory_store(nil)
        s = Settings.load(store)
        if known then s:follow_display(factor(3840, 2160)) end
        eq(s:set("window_x", 700.4), true); eq(s:set("window_y", 310), true)
        eq(placed(s), "true 700 310", "his"); eq(math.type(s.values.window_x), "integer", "whole pixels")
        s:follow_display(factor(3840, 2160))
        eq(placed(s), "true 700 310", "it stays"); eq(s:flush(), true); eq(filed(store), "700 310", "saved")
        eq(placed(Settings.load(store)), "true 700 310", "then too")
    end
    -- the very place of the default, chosen: it is his all the same, and goes with no display
    store = memory_store(nil)
    s = Settings.load(store)
    s:set("window_x", 1454); s:set("window_y", 310)
    eq(placed(s), "true 1454 310"); eq(s:flush(), true, "to be saved"); eq(filed(store), "1454 310")
    eq(s:set("window_x", 0 / 0), false, "no number"); eq(s:set("window_x", "left"), false); eq(s.dirty, false)
end)

test("a place that is taken back: the meter is where a new install has it, and the file has none", function()
    for _, f in ipairs({ 0, 1, 2 }) do
        for what, back in pairs({ ["by its row"] = function(s)
                eq(s:set("window_x", nil), true); eq(s:set("window_y", nil), true)
            end, ["with all the others"] = function(s) s:reset(f > 0 and f or nil) end }) do
            for _, place in ipairs({ { 900, 800 }, { 1454, 310 }, { 40, 300 } }) do
                local store = memory_store({ window_x = place[1], window_y = place[2] })
                local s = Settings.load(store)
                if f > 0 then s:follow_display(f) end
                eq(s.placed, true)
                back(s)
                eq(placed(s), NOT_HIS, what); eq(s:flush(), true, what .. ": to be saved")
                eq(filed(store), "nil nil", what); eq(placed(Settings.load(store)), NOT_HIS, what .. ": and after it")
                back(s)
                eq(s.dirty, false, what .. ": twice is nothing new")
            end
        end
    end
    eq(Settings.load(memory_store(nil)):set("opacity", nil), false, "no other setting can go without a value")
end)

test("saved before the display is known: a place no player has put the meter at is not in the file", function()
    -- the place in the file after a start of the game that was left at its title, with something else changed there and
    -- the one the meter has in the world of the next start, at 4K
    local function left(saved, change)
        local store = memory_store(saved)
        for start = 1, 2 do
            local s = Settings.load(store)
            s:set("debug", start == 1)
            if change then change(s) end
            s:flush()
        end
        local s = Settings.load(store)
        s:follow_display(factor(3840, 2160))
        return filed(store) .. ", then " .. placed(s)
    end
    eq(left(nil), "nil nil, then " .. NOT_HIS, "a new install")
    eq(left({ opacity = 0.5 }), "nil nil, then " .. NOT_HIS, "a file without one")
    eq(left({ window_x = 900, window_y = 20 }), "900 20, then true 900 20", "a saved one")
    eq(left({ window_x = 1454, window_y = 310 }), "1454 310, then true 1454 310", "also where the default is")
    eq(left(nil, function(s) s:set("window_x", 40); s:set("window_y", 310) end), "40 310, then true 40 310",
        "a chosen one")
    eq(left({ window_x = 900 }, function(s) s:reset(nil) end), "nil nil, then " .. NOT_HIS, "after a reset")
    -- of an older file: where the default was then
    eq(left({ window_x = 40, window_y = 300, scale = 1 }), "nil nil, then " .. NOT_HIS, "of 1.0.2")
    eq(left({ window_x = 41, window_y = 300, scale = 1 }), "41 300, then true 41 300", "of 1.0.2, moved")
end)

test("the meter's old default place is none, any other stays", function()
    -- the meter's place after the file `saved` was read on a display
    local function place(saved, w, h)
        local store = memory_store(saved)
        local s = Settings.load(store)
        eq(s.values.window_y, saved.window_y, "as saved until the display is known"); eq(#store.writes, 0, "unwritten")
        s:follow_display(factor(w, h))
        s:set("debug", true)
        s:flush()
        -- the next start leaves it there
        local again = Settings.load(store)
        again:follow_display(factor(w, h))
        eq(placed(again), placed(s), "then too")
        eq(filed(store), s.placed and s.values.window_x .. " " .. s.values.window_y or "nil nil", "the file")
        return placed(s)
    end
    -- 1.0.2 had it in pixels, whatever the display
    eq(place({ window_x = 40, window_y = 300, scale = 1, bar_px = 3 }, 1920, 1080), NOT_HIS, "1.0.2 at 1080")
    eq(place({ window_x = 40, window_y = 300, scale = 1, bar_px = 3 }, 3840, 2160), NOT_HIS, "1.0.2 at 4K")
    eq(place({ window_x = 40, window_y = 300, scale = 1.43 }, 3440, 1440), NOT_HIS, "by the scale's missing mark alone")
    -- later in proportion to it
    local function later(x, y)
        return { window_x = x, window_y = y, scale = 1, scale_by_display = true, renderer = "native" }
    end
    eq(place(later(40, 300), 1920, 1080), NOT_HIS, "at 1080"); eq(place(later(53, 400), 3440, 1440), NOT_HIS, "at 1440")
    eq(place(later(80, 600), 3840, 2160), NOT_HIS, "at 4K"); eq(place(later(40, 300), 1280, 720), NOT_HIS, "at 720")
    -- the file is mended at once, not only when something else is saved
    local s = Settings.load(memory_store({ window_x = 40, window_y = 300, renderer = "native" }))
    eq(s:follow_display(1), true, "to be saved")
    -- moved, by however little
    for _, p in ipairs({ { 53, 401 }, { 54, 400 }, { 53, 27 }, { 2805, 693 }, { 53, 20 } }) do
        eq(place(later(p[1], p[2]), 3440, 1440), "true " .. p[1] .. " " .. p[2], "a place of its own")
    end
    eq(place({ window_x = 41, window_y = 300, scale = 1 }, 1920, 1080), "true 41 300", "1.0.2, moved")
    -- a file of this version, or of one before it that had another default already: the player put it there
    eq(place({ window_x = 40, window_y = 300, meter_size = 1 }, 1920, 1080), "true 40 300",
        "where the old default was, but chosen")
    eq(place({ window_x = 40, window_y = 300, scale = 1, scale_by_display = true }, 1920, 1080), "true 40 300", "so too")
end)

test("what a new install has of one setting", function()
    local s = Settings.load(memory_store({ meter_size = 1.3, window_x = 900, toggle_key = 0x78 }))
    s:follow_display(factor(3840, 2160))
    for _, key in ipairs(SIZES) do eq(Settings.as_new(key), 1, "at 100 % on every display: " .. key) end
    eq(Settings.as_new("toggle_key"), 0x75, "a key"); eq(Settings.as_new("language"), "auto", "the language too")
    eq(s:follow_display(factor(1280, 720)), false, "another display turns nothing")
    eq(s.values.meter_size, 1.3, "indeed"); eq(s.values.window_x, 900, "nor the place"); eq(s.dirty, false, "at all")
    -- the display told last is known to who asks the settings for it
    eq(s.factor, 1)
    s:reset(factor(3840, 2160))
    eq(s.factor, 2, "a reset tells the display too")
    s:reset(nil)
    eq(s.factor, 2, "one that does not know it leaves what was told")
end)

T.finish()
