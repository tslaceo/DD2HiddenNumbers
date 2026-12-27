-- User settings: defaults, validation, saving through a store ({ read, write }, see Settings.load).
-- Pure Lua: the store is the only link to the file, so tests use an in-memory one.
local Settings = {}
Settings.__index = Settings

-- The full key list; a key not here does not exist. The type of a value is the type of its default. Each size is of
-- one thing alone, a factor of all the px of it, its letters, gaps and bars, which go by the display too (Gfx.factor;
-- the meter's own rule for a small one is in ui/overlay.lua).
Settings.DEFAULTS = {
    language = "auto",      -- "auto" follows the game's language
    toggle_key = 0x75,      -- virtual-key code, F6
    summary_autohide = 10,  -- seconds, 0 = never
    meter_in_fight = true,  -- a new fight shows the meter window; off: it starts hidden, the toggle key shows it
    summary_after_fight = true, -- the end of a fight shows its summary; off: see hides_after_fight
    -- where the player has put the meter, in pixels from the picture's upper left corner; it is drawn where all of it
    -- is in the picture, whatever place this is (Overlay.inside). Until he has moved it (`placed`) the file has no such
    -- place and the meter goes by the display and its size (ui/overlay.lua); these are then the numbers of 1920 x 1080
    window_x = 1454,
    window_y = 310,
    opacity = 0.6,
    show_allies = true,     -- the fight window's allies
    debug = false,
    -- the blocks of the fight window and of the summary; a block that is off is not built or drawn. A new install shows
    -- the main ones: the journal has all of them
    live_damage = true,
    live_taken = false,
    live_heal = true,
    live_other = false,
    summary_enemies = false,
    summary_damage = true,
    summary_armor = true,
    summary_heal = true,
    summary_allies = true,
    summary_other = false,
    -- the fight journal
    journal = true,
    journal_key = 0x76,     -- virtual-key code, F7
    settings_key = 0x77,    -- virtual-key code, F8: the mod's settings; no two of the three keys are one key
    -- what opens the journal on a gamepad, and closes the mod's screen: "l1_r3", L1 and R3 together; "off", nothing
    pad_open = "l1_r3",
    history_file = false,   -- keep the finished fights in history.json
    -- the look of the meter
    halo = true,            -- the backdrop: a soft dark patch behind the text (as dark as `opacity`)
    meter_size = 1.0,       -- the size of the meter and of the summary
    bar_size = 1.0,         -- how thick the bars are, on top of meter_size
    -- the numbers over the game's HP bar above an enemy's head: "off", "current", "current_max", "percent",
    -- "current_percent", "all" (current / full · percent)
    enemy_hp_numbers = "current_percent",
    boss_hp_numbers = "current_percent", -- the same, right of the game's boss bar at the top of the screen
    enemy_hp_size = 1.0,    -- the size of both, and of the player's numbers below
    -- the player's own HP and stamina numbers by the game's HUD bars, sized by enemy_hp_size: "off", "current_max"
    -- (now / max), "current_max_full" (now / max (full max), the brackets only while the max is cut)
    player_numbers = "current_max",
    -- the time left of the player's meal from the campfire, by the game's signs over his HP bar: "picture" (the meat's,
    -- greying in a ring; the last minute as a number too), "number" (sized by enemy_hp_size as far as there is room),
    -- "both", "off"
    meal_time = "both",
    -- the time left of the debilitations on the player and of the enchantment on his weapon, at the game's signs of
    -- them there: "picture" (a ring about each, the sign going dark in it), "number", "both", "off"
    ailment_time = "both",
    -- the damage of each hit on an enemy at the point it landed: shown or not, "rise" (coloured numbers) or "plates"
    -- (white ones with a coloured line under them), their size
    damage_numbers = true,
    damage_numbers_style = "rise",
    damage_numbers_size = 1.0,
    -- the hints under the game's boss bar: in one row the boss's weak part with what works best on him, and what works
    -- worst; and his statuses: "off", "one" (the one in effect, else the one built up the most, at the row's end),
    -- "all" (a gauge for each that builds or is in effect, and for his poise, under the row)
    signs_weak = true,
    signs_resist = true,
    signs_status = "one",
    enemy_plate_size = 1.0, -- of all of them; the row goes by the display's height
    -- the hidden stats, each part by itself (Settings.HIDDEN_PARTS): what the augment, the ring, the weapon or armour,
    -- the food or potion under the cursor gives, on the guild's augments, item and equipment screens, what a skill
    -- chosen at the guild takes and does, and what a meal gives at the campfire
    hidden_augments = true,
    hidden_skills = true,
    hidden_rings = true,
    hidden_gear = true,
    hidden_food = true,
    hidden_camp = true,
}

-- The switches of the hidden stats, in the order shown. Before 2.0 they were one, `hidden_stats`.
Settings.HIDDEN_PARTS = { "hidden_augments", "hidden_skills", "hidden_rings", "hidden_gear", "hidden_food",
    "hidden_camp" }

-- What the HP numbers show, over heads and at the boss bar alike.
local HP_FORMATS = { values = { off = true, current = true, current_max = true, percent = true, current_percent = true,
    all = true } }

Settings.SIZE_STEP = 0.1    -- of a size's slider, and what the sizes of an older file are rounded to

-- Limits per key: numbers are clamped to [min, max], `integer` ones are rounded too;
-- a `code` is an identifier, not a quantity: anything outside [min, max] or not a whole number
-- is refused, never clamped (0 must not turn into 1, the left mouse button);
-- a string setting lists its `values`. Booleans need no rule.
local RULES = {
    language = { values = { auto = true, en = true, ru = true } },
    toggle_key = { min = 1, max = 254, code = true },
    journal_key = { min = 1, max = 254, code = true },
    settings_key = { min = 1, max = 254, code = true },
    pad_open = { values = { l1_r3 = true, off = true } },
    summary_autohide = { min = 0, max = 600, integer = true },
    window_x = { min = -16384, max = 16384, integer = true },
    window_y = { min = -16384, max = 16384, integer = true },
    opacity = { min = 0.1, max = 1 },
    meter_size = { min = 0.5, max = 2 },
    bar_size = { min = 0.5, max = 3 },
    enemy_hp_numbers = HP_FORMATS,
    boss_hp_numbers = HP_FORMATS,
    enemy_hp_size = { min = 0.5, max = 3 },
    player_numbers = { values = { off = true, current_max = true, current_max_full = true } },
    meal_time = { values = { picture = true, number = true, both = true, off = true } },
    ailment_time = { values = { picture = true, number = true, both = true, off = true } },
    damage_numbers_style = { values = { rise = true, plates = true } },
    damage_numbers_size = { min = 0.5, max = 3 },
    signs_status = { values = { off = true, one = true, all = true } },
    enemy_plate_size = { min = 0.5, max = 3 },
}

-- A read-only view of `t`: reads pass through, writes fail, pairs() still walks it.
local function frozen(t)
    return setmetatable({}, {
        __index = t,
        __newindex = function() error("read-only table", 2) end,
        __pairs = function() return next, t, nil end,
        __metatable = false,
    })
end

-- The numeric ranges ({ min, max, integer?, code? } per key) for the steps of settings_view.lua,
-- so they are not written down twice. A read-only copy: the checks below keep their own.
Settings.LIMITS = (function()
    local limits = {}
    for key, rule in pairs(RULES) do
        if rule.min then
            local copy = {}
            for field, value in pairs(rule) do copy[field] = value end
            limits[key] = frozen(copy)
        end
    end
    return frozen(limits)
end)()

-- The value to keep for `key`, or nil when it cannot be used (unknown key, wrong type, nan,
-- a string outside the list, a code outside its range or not a whole number).
local function normalize(key, value)
    local default = Settings.DEFAULTS[key]
    if default == nil or type(value) ~= type(default) then return nil end
    local rule = RULES[key]
    if type(value) == "number" then
        if value ~= value then return nil end
        if rule.code then
            value = math.tointeger(value)
            if value == nil or value < rule.min or value > rule.max then return nil end
            return value
        end
        value = math.max(rule.min, math.min(rule.max, value))
        if rule.integer then value = math.tointeger(math.floor(value + 0.5)) end
    elseif type(value) == "string" and not rule.values[value] then
        return nil
    end
    return value
end

local function copy(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end

-- The keys that must never be one key: each refuses the code another one has. In this order they are mended at load.
local KEYS = { "toggle_key", "journal_key", "settings_key" }
local IS_KEY = { toggle_key = true, journal_key = true, settings_key = true }
local PLACE = { window_x = true, window_y = true } -- the meter's
local SPARE_FIRST, SPARE_LAST = 0x76, 0x7B -- F7..F12, tried in turn when a key clashes with one before it

-- The sizes that one more, `scale`, multiplied in older versions: the meter had that one alone.
local SCALED = { "meter_size", "damage_numbers_size", "enemy_hp_size" }

-- That size, no setting any more, with its mark `scale_by_display`: without it `scale` is a factor of pixels, from
-- before the sizes followed the display. nil: the file has none, its sizes are as they are to be.
local function old_scale(saved)
    local scale = normalize("meter_size", saved.scale)
    return scale and { scale = scale, scale_by_display = saved.scale_by_display == true }
end

-- What tells a file of a version before the full screen: settings there are no more, or a scale without its mark. The
-- meter's default place was in the file then, this one.
local GONE = { "renderer", "bar_px", "outline", "shadow", "hidden_stats_size" }
local OLD_X, OLD_Y = 40, 300

-- The defaults of those versions that are others now: what such a file shows where it does not say.
local WAS = { live_taken = true, live_other = true, summary_enemies = true, summary_other = true,
    enemy_hp_numbers = "all", boss_hp_numbers = "all", player_numbers = "current_max_full", summary_autohide = 0,
    halo = false, opacity = 0.78 }

local function is_old(saved)
    if saved.scale ~= nil and saved.scale_by_display ~= true then return true end
    for _, key in ipairs(GONE) do
        if saved[key] ~= nil then return true end
    end
    return false
end

-- The hints on enemies of a file from before the boss's statuses were a choice, where `signs_status` is a switch or not
-- there. Its `enemy_info` said what was shown of them: "signs", the row with a switch for each part; "full", a table of
-- the enemies near, whose place in a fight the row has now, and the buildup of the statuses (`buildup_bars`); "off",
-- nothing. In 1.0.2 there was no such choice, only those two (`enemy_plate`, the table) with a switch each: both off,
-- there are no hints.
local function old_hints(saved, values)
    if type(saved.signs_status) == "string" then return end
    local info = saved.enemy_info
    if info == "full" then
        values.signs_weak, values.signs_resist = true, true
        values.signs_status = saved.buildup_bars == false and "off" or "all"
    elseif info == "off" or info ~= "signs" and saved.enemy_plate == false and saved.buildup_bars == false then
        values.signs_weak, values.signs_resist, values.signs_status = false, false, "off"
    elseif saved.signs_status == false then
        values.signs_status = "off"
    end
end

-- `store.read()` returns the saved table or nil; `store.write(table)` saves the whole table.
-- A store that fails never breaks the mod: an unreadable file counts as missing, a failed
-- write leaves the new value live (and the settings dirty, to be written by a later flush).
-- What the file does not have, or not so that it can be read, is as in a new install; in a file of a version before the
-- full screen as it was then (WAS): an update changes nothing of what is seen.
-- Seven things are mended while loading, without writing: a file from before the summary had its own
-- allies switch gives it the saved show_allies; one from before the summary's own switch gives it the
-- saved meter_in_fight (a meter kept out of fights is not to come after them, unasked for, with an
-- update); a file of a version whose meter could stand on a dark panel (`style`, which is no setting any
-- more) turns the backdrop on where it did; a journal key equal to the toggle key, or a settings key
-- equal to either of them, moves to the first of F7..F12 that no other key has; a file with the one switch the
-- hidden stats had (`hidden_stats`, which is no setting any more) off has all of their parts off; one from before the
-- player's numbers were a choice has a switch for them, which on gave what "current_max_full" gives; one with other
-- hints on enemies has those of now that are nearest to them (old_hints). A file with one size over the others keeps
-- it (`unscaled`) until follow_display puts it into them.
-- `placed`: whether the player has put the meter somewhere: a file with a place says so.
function Settings.load(store)
    local ok, saved = pcall(store.read)
    if not ok or type(saved) ~= "table" then saved = {} end
    local values, old = {}, is_old(saved)
    for key, default in pairs(Settings.DEFAULTS) do
        local value = normalize(key, saved[key])
        if value == nil and old then value = WAS[key] end
        if value == nil then value = default end
        values[key] = value
    end
    if normalize("summary_allies", saved.summary_allies) == nil then
        local shown = normalize("show_allies", saved.show_allies)
        if shown ~= nil then values.summary_allies = shown end
    end
    if normalize("summary_after_fight", saved.summary_after_fight) == nil then
        values.summary_after_fight = values.meter_in_fight
    end
    if saved.style == "panel" then values.halo = true end
    if saved.hidden_stats == false then
        for _, key in ipairs(Settings.HIDDEN_PARTS) do
            if normalize(key, saved[key]) == nil then values[key] = false end
        end
    end
    if type(saved.player_numbers) == "boolean" then
        values.player_numbers = saved.player_numbers and WAS.player_numbers or "off"
    end
    old_hints(saved, values)
    local placed = normalize("window_x", saved.window_x) ~= nil or normalize("window_y", saved.window_y) ~= nil
    local taken = {}
    for _, key in ipairs(KEYS) do
        if taken[values[key]] then
            for vk = SPARE_FIRST, SPARE_LAST do
                if not taken[vk] then
                    values[key] = vk
                    break
                end
            end
        end
        taken[values[key]] = true
    end
    return setmetatable({ values = values, store = store, dirty = false, unscaled = old_scale(saved),
        placed = placed, old = placed and old, followed = false }, Settings)
end

-- A size to the nearest step of its slider.
local function to_step(size)
    return math.floor(math.floor(size / Settings.SIZE_STEP + 0.5) * Settings.SIZE_STEP * 100 + 0.5) / 100
end

-- Whether an older file has the meter where no player has put it, on a display of the factor `f`: where the default was
-- then, in pixels (1.0.2) or in proportion.
local function never_moved(self, f)
    local v = self.values
    local function stands(by)
        return v.window_x == normalize("window_x", OLD_X * by) and v.window_y == normalize("window_y", OLD_Y * by)
    end
    return self.old and (stands(1) or stands(f))
end

-- The meter has no place of the player's any more.
local function unplace(self)
    if self.placed then self.dirty = true end
    self.placed, self.old = false, false
    self.values.window_x, self.values.window_y = Settings.DEFAULTS.window_x, Settings.DEFAULTS.window_y
end

-- Once in the life of these settings, when the display is known; `f` is its factor (Gfx.factor). The one size an older
-- file had over the others goes into them, to the nearest step and within their ranges, so that all is as large on this
-- display as it was; the hints on enemies keep theirs: it never was that of their row. A place that an older file has
-- of a meter never moved is none. Later changes of the display turn nothing: the sizes and the default place follow it
-- by themselves, a place of the player's stays where it is. true when there is something to save.
function Settings:follow_display(f)
    if not (f > 0 and f < math.huge) then return false end
    self.factor = f
    if self.followed then return false end
    self.followed = true
    if never_moved(self, f) then unplace(self) end
    local old = self.unscaled
    if old then
        local by = old.scale / (old.scale_by_display and 1 or f)
        self.unscaled, self.dirty = nil, true
        if by ~= 1 then
            for _, key in ipairs(SCALED) do self:set(key, to_step(self.values[key] * by)) end
        end
    end
    return self.dirty
end

-- What a reset leaves as it is: the language, and whether there is a fight journal and it is kept on the disk (off, the
-- fights saved there would not be read at the next start).
local KEPT = { language = true, journal = true, history_file = true }

-- The value of one setting as a new install has it.
function Settings.as_new(key)
    return Settings.load({ read = function() return nil end }).values[key]
end

-- Every setting as a new install has it, the keys too, and the meter is where it is while nobody has moved it; only
-- those of KEPT stay. `f`: the display's factor, nil while it is not known.
-- -> { key... }, sorted: the settings that changed. Nothing is written yet.
function Settings:reset(f)
    local new, changed = Settings.load({ read = function() return nil end }), {}
    if f then new:follow_display(f) end
    for key, value in pairs(new.values) do
        if not KEPT[key] and self.values[key] ~= value then
            self.values[key], changed[#changed + 1] = value, key
        end
    end
    unplace(self)
    self.followed, self.factor = new.followed, new.factor or self.factor
    self.dirty = self.dirty or #changed > 0 or self.unscaled ~= nil
    self.unscaled = nil
    table.sort(changed)
    return changed
end

-- Whether the end of a fight hides the meter window: the fight opened it, and no summary is wanted after it. With
-- neither wanted the window is the toggle key's alone, and the end of a fight leaves it as it is.
function Settings.hides_after_fight(values)
    return values.meter_in_fight ~= false and not values.summary_after_fight
end

-- true when the value was accepted (quantities are clamped, not refused), false when it was not
-- (nothing changes then): a wrong value, or a key (toggle, journal, settings) equal to another one.
-- A place of the meter is the player's from then on, wherever it is; nil in place of one: he has none any more.
-- Does not write: a changed value only marks the settings dirty, so a
-- slider dragged through many values costs one write, made by flush.
function Settings:set(key, value)
    if PLACE[key] and value == nil then
        unplace(self)
        return true
    end
    local kept = normalize(key, value)
    if kept == nil then return false end
    if IS_KEY[key] then
        for _, other in ipairs(KEYS) do
            if other ~= key and kept == self.values[other] then return false end
        end
    end
    if self.values[key] ~= kept or PLACE[key] and not self.placed then
        self.values[key] = kept
        self.dirty = true
    end
    if PLACE[key] then self.placed, self.old = true, false end
    return true
end

-- Writes the whole table through the store once if anything changed since the last write, but no
-- place that no player has put the meter at. What waits for the display (follow_display) waits in
-- the file too: the old size over the others is still there.
-- true when it wrote; false when there was nothing to write or the store failed (the settings
-- stay dirty then, so the next flush tries again).
function Settings:flush()
    if not self.dirty then return false end
    local saved = copy(self.values)
    for key, value in pairs(self.unscaled or {}) do saved[key] = value end
    if not self.placed or never_moved(self, 1) then saved.window_x, saved.window_y = nil, nil end
    if not pcall(self.store.write, saved) then return false end
    self.dirty = false
    return true
end

return Settings
