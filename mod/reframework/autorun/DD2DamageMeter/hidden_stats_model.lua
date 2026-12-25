-- The hidden-stats panel's model: the meaning of an augment, a ring, a weapon, a piece of armour, food or a potion
-- (hidden_stats_data.lua with hidden_stats_rows.lua) and the game's own numbers (game/hidden_stats.lua,
-- game/hidden_food.lua) as the panel's short rows, and as the whole sentences RINGS.md is made of. Pure Lua: no game
-- access, no drawing (ui/hidden_stats.lua draws the Panel).
--
--   HiddenStatsModel.panel(entry, raw, shown) -> Panel | nil
--     entry: HiddenStatsData.augment / .ring / .gear / .food's Entry; raw: the game's AugmentRaw / RingRaw / GearRaw /
--       FoodRaw (nil when not read);
--     shown: { who, base, total, health, clock, won } | nil, the character whose augments or things the screen shows
--       and what is the hovered thing's own, each part nil when unknown:
--       who: "player" | "pawn"
--       base: { who, phys_defence, magic_defence, strength, magic }, the numbers in brackets on the status screen
--       total: { phys, magic, phys_base, magic_base, phys_factor, magic_factor, attack, magic_attack, equipped }: the
--         defence, the magick defence and the two attacks as the status screen shows them before its floor, the base in
--         each defence and the game's multiplier of each in its damage step (HiddenScreens.totals); equipped: whether
--         the hovered augment or item is on that one (true / false, else unknown)
--       health: the character's max health
--       clock: HiddenFood.clock's of the hovered food: { hours, count, of, stored }, the hours of the game until the
--         first of it turns; count of `of`: how many turn then, nil when all do; stored: it is in the storage chest
--       won: the wins there are already with the hovered ring (HiddenStatsGame.won)
--   Panel = { rows = { { name, value } | { text } } }   in the order of the entry's rows; a { text } is a line of
--       words.
--     nil for a silent entry, no entry, or when no row is left. An or_none entry gives the one hs_none line when none
--     of its rows can be written (Везение unread).
--   HiddenStatsModel.needs(entry) -> base, total, health, clock, won   whether a row of it takes that part of `shown`:
--     the caller reads only those
--   HiddenStatsModel.sentences(entry, raw) -> { { text, mark } } | nil   the entry's lines in whole sentences, text
--     with its mark's prefix: none for plain, "≈ " for approx, "? " for guess; nil as for panel. The mod does not show
--     them: RINGS.md does, for the numbers of the game's version it names.
--   HiddenStatsModel.damage_left(total, base, factor) -> number   the share of a hit's damage that the game's defence
--     step leaves: 100 / (100 + D), D = (total - base / 2) * factor, never below 0. The total is the status
--     screen's; the game counts only half of the base in it, and all of the rest.
--   HiddenStatsModel.length(seconds) -> string   a length of time as `length` below shows it
--   HiddenStatsModel.days(hours) -> string   hours of the game as days and hours, the last one begun counted whole, so
--     that it is never 0 and a day just begun is a day: 53 -> "2 days 5 h", 72 -> "3 days", 13.2 -> "14 h"
--   Texts are the current I18n.lang()'s, else English.
--
-- How a number is shown. nums[n] of a line or a row is the value at the dotted path src (a part that is a whole number
-- is an index: "curve.steps.2.to"), multiplied by the value at the path `by` when it has one, converted by its `as`:
--   num: whole, grouped ("1 234")       signed: "+0,3" / "-5", up to 2 decimals    dec: I18n.dec ("1,5")
--   pct: a percent number, 30 -> "30%"  signed_pct: 30 -> "+30%"
--   mult: a multiplier, 0.85 -> "-15%", 1.1 -> "+10%"                               add: 0.1 -> "+10%"
--   times: what so many percent more makes of it, 400 -> "×5"
--   share: a share of a whole, unsigned, 0.3 -> "30%"
--   whole: the whole part with its sign, 1.2 -> "+1", missing when it is 0
--   points: the same in percentage points, 1.2 -> "+1 percentage point" (count_points_*)
--   wins: a count of wins in its plural form, 3 -> "3 wins" (count_wins_*)
--   rest: what a percent leaves of 100, 65 -> "35%"     frames: the game's frames (FPS) as seconds, 240 -> "4"
--   length: seconds as minutes, 300 -> "5 min", 1728 -> "28 min 48 s", 45 -> "45 s"; frames_length: frames so
--   days: a count of days after "after", 3 -> "3 days" (count_days_*; Russian says one without its number)
--   { ru, en }: these words, whatever the number is
--   rare: what a 5 % chance in a weighted lottery becomes when its weight is raised by the value in %, 100 -> "9,5%"
-- A value is missing when it is not a finite number.
--   - A line or a row whose values are all missing or 0 is dropped: the game gave no number for it. One without places
--     says all in its text and is always written, also when raw could not be read.
--   - A "[...]" part of the text is kept only when every value it shows is there and not 0 («и ещё 0» is never
--     written); a place outside such a part whose value is missing drops the whole (no "nil", never half a line).
--   - A fallback one is written only when none before it in its entry was (a curve's top, when its steps cannot be
--     read). A follows one, the other way round, only when one before it was: what it says belongs to that one.
-- The rows that hang on the character shown:
--   - stat: add + base[stat] × pct / 100 through I18n.num, «+159», with now as «сейчас +159» (hs_now), with most as
--     «+18 (макс. +356)» (hs_most); without that base number or a known who, the row's own value, the share itself. The
--     same for a no_pawn row (it holds only without pawns) on a pawn: a pawn on the screen means a party with pawns. A
--     `known` row is left out then: it has no bare share.
--   - taken: what the bonus does to the damage taken, (damage_left after / damage_left before − 1) × 100 with its sign,
--     whole, or to one decimal below 1 in size («-0,5%»). The bonus is the stat row's number, or `add`'s value;
--     equipped: before = total − bonus, after = total; not: before = total, after = total + bonus. The same for every
--     enemy and every hit the defence counts against: the enemy is not in the step, and the resistances are multiplied
--     in apart from it. What the game adds only at the hit is not in it: ring 10221's +0.2 to the multiplier (without
--     pawns; −10,2 % becomes −10,3 % at a defence of 1645) and the defence an armour ability gives by the light.
--   - attack, of_attack: what `add` is of the attack without it, «+1,8%», to one decimal below 10; of_attack's in
--     brackets after the number, «+30 (+1,8% к атаке)» (hs_of_attack).
--   - poison: shown.health × the rate / the seconds between two of its hits, to one decimal; how long at most.
--   taken, attack, of_attack's brackets and poison are left out when anything they need is unknown, or when they round
--   to 0: never guessed.
-- The rows that hang on the very thing under the cursor:
--   - becomes: "Becomes Ripened Apple in 2 days 5 h" by shown.clock, "2 of 5 become ..." of a stack that does not turn
--     as one; without a clock, all the days a fresh one has.
--   - stored: there only of a thing in the storage chest, where its clock stands still.
--   - wins: how many of the ring's wins are left after shown.won, at least one: the ring turns with the last.
local I18n = require("DD2DamageMeter/i18n")

local HiddenStatsModel = {}

local PREFIX = { plain = "", approx = "≈ ", guess = "? " } -- of the sentences

-- The game's frames in a second of what it counts in frames: the poison of rotten food comes every 180 of them, by the
-- clock every 3 seconds.
local FPS = 60
local DAY = 24                   -- hours

local function finite(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

-- The value at the dotted path ("efficacy.rate", "curve.steps.1.y": a whole number is an index) of raw, or nil.
local function get(raw, path)
    local v = raw
    for key in tostring(path):gmatch("[^.]+") do
        if type(v) ~= "table" then return nil end
        local index = tonumber(key)
        v = v[index and math.tointeger(index) or key]
    end
    return v
end

-- "+" before a number that is not shown as 0 or with its own "-".
local function signed(text)
    if text == "0" or text:sub(1, 1) == "-" then return text end
    return "+" .. text
end

-- x without its fraction, nil when nothing is left.
local function whole(x)
    local n = x < 0 and math.ceil(x) or math.floor(x)
    if n == 0 then return nil end
    return n
end

local CONV = {
    num = function(x) return I18n.num(x) end,
    signed = function(x) return signed(I18n.dec(x)) end,
    dec = function(x) return I18n.dec(x) end,
    pct = function(x) return I18n.dec(x) .. "%" end,
    signed_pct = function(x) return signed(I18n.dec(x)) .. "%" end,
    mult = function(x) return signed(I18n.dec((x - 1) * 100)) .. "%" end,
    add = function(x) return signed(I18n.dec(x * 100)) .. "%" end,
    times = function(x) return "×" .. I18n.dec(1 + x / 100) end,
    share = function(x) return I18n.dec(x * 100) .. "%" end,
    whole = function(x)
        local n = whole(x)
        return n and signed(I18n.num(n))
    end,
    points = function(x)
        local n = whole(x)
        return n and signed(I18n.tn("count_points", n))
    end,
    wins = function(x) return I18n.tn("count_wins", x) end,
    rest = function(x) return I18n.dec(100 - x) .. "%" end,
    frames = function(x) return I18n.dec(x / FPS) end,
    frames_length = function(x) return HiddenStatsModel.length(x / FPS) end,
    length = function(x) return HiddenStatsModel.length(x) end,
    days = function(x) return x == 1 and I18n.t("hs_one_day") or I18n.tn("count_days", x) end,
    rare = function(x)
        local weight = 5 * (1 + x / 100)
        return I18n.dec(math.floor(1000 * weight / (95 + weight) + 0.5) / 10) .. "%"
    end,
}

-- Of a text or { ru, en }, the current language's.
local function in_language(texts)
    if type(texts) ~= "table" then return texts end
    return texts[I18n.lang()] or texts.en
end

-- The num's shown text, or nil when its value is missing; and whether the value is 0.
local function value_of(num, raw)
    local v = get(raw, num.src)
    v = finite(v)
    if type(num.as) == "table" then return v and in_language(num.as), v == 0 end
    local conv, by = CONV[num.as], 1
    if num.by ~= nil then by = finite(get(raw, num.by)) end
    if v == nil or by == nil or conv == nil then return nil, false end
    v = v * by
    return conv(v), v == 0
end

-- The texts of nums and which of them are 0; nil when there are some and all are missing or 0.
local function numbers(nums, raw)
    local shown, zero, any = {}, {}, #nums == 0
    for i, num in ipairs(nums) do
        shown[i], zero[i] = value_of(num, raw)
        if shown[i] ~= nil and not zero[i] then any = true end
    end
    if not any then return nil end
    return shown, zero
end

-- `text` with the numbers in its places; nil when one outside a "[...]" part is missing.
local function fill(text, shown, zero)
    text = text:gsub("%[(.-)%]", function(part)
        for n in part:gmatch("{(%d+)}") do
            local i = tonumber(n)
            if shown[i] == nil or zero[i] then return "" end
        end
        return part
    end)
    local missing = false
    text = text:gsub("{(%d+)}", function(n)
        local s = shown[tonumber(n)]
        if s == nil then missing = true return "" end
        return s
    end)
    if missing then return nil end
    return text
end

-- Whether a line or a row is to be tried, `written`: whether one before it was.
local function due(item, written)
    return not (item.fallback and written) and not (item.follows and not written)
end

-- Sentences ----------------------------------------------------------------------------------------------------------

local function sentence(line, raw)
    local text = in_language(line)
    if type(text) ~= "string" or type(line.nums) ~= "table" then return nil end
    local shown, zero = numbers(line.nums, raw)
    return shown and fill(text, shown, zero)
end

function HiddenStatsModel.sentences(entry, raw)
    if type(entry) ~= "table" or entry.silent then return nil end
    local out = {}
    for _, line in ipairs(entry.lines or {}) do
        local prefix = PREFIX[line.mark]
        local text = prefix and due(line, #out > 0) and sentence(line, raw)
        if text then out[#out + 1] = { text = prefix .. text, mark = line.mark } end
    end
    if #out == 0 then return entry.or_none and { { text = I18n.t("hs_none"), mark = "none" } } or nil end
    return out
end

-- Rows ---------------------------------------------------------------------------------------------------------------

local WHOM = { player = "hs_to_you", pawn = "hs_to_pawn" }

local function whom(who) return I18n.t(WHOM[who] or WHOM.player) end

-- A percent whole, or to one decimal when it is smaller than `from` in size (its size rounded half up, its sign kept),
-- so that a small bonus on a big total is not shown as 0: 0.48 -> 0.5, 0.97 -> 1, 0.03 -> 0. nil for 0.
local function percent(x, from)
    local size = math.abs(x)
    if size >= from then size = math.floor(size + 0.5) else size = math.floor(size * 10 + 0.5) / 10 end
    if size == 0 then return nil end
    return signed(I18n.dec(x < 0 and -size or size)) .. "%"
end

-- What a row adds for the character shown: its fixed part and its share of a stat; nil when it cannot be told.
local function bonus_of(row, raw, base)
    local add = row.add == nil and 0 or finite(get(raw, row.add))
    if row.stat == nil or add == nil then return add end
    if type(base) ~= "table" or WHOM[base.who] == nil then return nil end
    local stat, pct = finite(base[row.stat]), finite(get(raw, row.pct))
    if not (stat and pct) then return nil end
    return add + stat * pct / 100
end

function HiddenStatsModel.length(seconds)
    local whole = math.floor(seconds + 0.5)
    local minutes, rest = whole // 60, whole % 60
    if minutes == 0 then return I18n.t("hs_seconds", I18n.num(rest)) end
    if rest == 0 then return I18n.t("hs_minutes", I18n.num(minutes)) end
    return I18n.t("hs_minutes_seconds", I18n.num(minutes), I18n.num(rest))
end

function HiddenStatsModel.damage_left(total, base, factor)
    return 100 / (100 + math.max(total - base / 2, 0) * factor)
end

-- The shown character's total `key` without and with the row's bonus; nil when either cannot be told.
local function before_after(row, raw, shown, key)
    local total = shown.total
    if type(total) ~= "table" or type(total.equipped) ~= "boolean" then return nil end
    local now, bonus = finite(total[key]), bonus_of(row, raw, shown.base)
    if not (now and bonus) then return nil end
    local before = total.equipped and now - bonus or now
    local after = before + bonus
    if not (before > 0 and after > 0) then return nil end
    return before, after
end

local function taken_row(row, raw, shown)
    local before, after = before_after(row, raw, shown, row.taken)
    if before == nil or WHOM[shown.who] == nil then return nil end
    local base, factor = finite(shown.total[row.taken .. "_base"]), finite(shown.total[row.taken .. "_factor"])
    if not (base and factor) then return nil end
    local left = HiddenStatsModel.damage_left
    local change = percent((left(after, base, factor) / left(before, base, factor) - 1) * 100, 1)
    local name = in_language(row) or I18n.t("hs_damage_" .. row.taken, whom(shown.who))
    return change and { name = name, value = change }
end

local function attack_row(row, raw, shown)
    local before, after = before_after(row, raw, shown, row.attack)
    local share = before and percent((after / before - 1) * 100, 10)
    return share and { name = I18n.t("hs_attack"), value = share }
end

-- "+30 (+3,8% к атаке)": `value` with what the row's fixed amount is of the attack.
local function with_attack(value, row, raw, shown)
    local before, after = before_after(row, raw, shown, row.of_attack)
    local part = before and percent((after / before - 1) * 100, 10)
    return part and I18n.t("hs_of_attack", value, part) or value
end

local function poison_row(row, raw, shown)
    local health = finite(shown.health)
    local rate, every = finite(get(raw, row.poison .. ".rate")), finite(get(raw, row.poison .. ".every"))
    if not (health and rate and every) or every <= 0 then return nil end
    local loss = math.floor(health * rate * FPS / every * 10 + 0.5) / 10
    if loss <= 0 then return nil end
    local longest, never = value_of({ src = row.poison .. ".longest", as = "frames_length" }, raw)
    local value = fill(in_language(row.value), { I18n.dec(loss), longest }, { false, never })
    return { name = in_language(row), value = value }
end

function HiddenStatsModel.days(hours)
    local whole = math.max(math.ceil(hours), 1)
    local days, rest = whole // DAY, whole % DAY
    local texts = {}
    if days > 0 then texts[1] = I18n.tn("count_days", days) end
    if rest > 0 then texts[#texts + 1] = I18n.t("hs_hours", I18n.num(rest)) end
    return table.concat(texts, " ")
end

local function becomes_row(row, raw, shown)
    local clock, days = shown.clock or {}, finite(get(raw, row.days))
    local hours = finite(clock.hours) or days and days * DAY
    if hours == nil then return nil end
    local name, left = in_language(row.becomes), HiddenStatsModel.days(hours)
    if clock.count == nil or clock.of == nil then return { text = I18n.t("hs_becomes", name, left) } end
    -- the order of these four is each language's own: named, not counted
    local text = I18n.t("hs_becomes_some_" .. I18n.plural(clock.count))
    local parts = { name = name, left = left, count = I18n.num(clock.count), of = I18n.num(clock.of) }
    return { text = (text:gsub("{(%a+)}", parts)) }
end

local function wins_row(row, raw, shown)
    local wins, won = finite(get(raw, row.wins)), finite(shown.won)
    if wins == nil then return nil end
    local value = I18n.num(wins)
    if won ~= nil then
        value = fill(in_language(row.value), { value, I18n.num(math.max(wins - won, 1)) }, {})
    end
    return { name = in_language(row), value = value }
end

-- What a row's share of a stat of the character shown comes to; nil while it is not known, or when it holds only
-- without pawns and one is shown.
local function comes_to(row, raw, shown)
    if row.no_pawn and shown.who == "pawn" then return nil end
    local n = bonus_of(row, raw, shown.base)
    if n == nil then return nil end
    local text = signed(I18n.num(n))
    if row.now then return I18n.t("hs_now", text) end
    if row.most == nil then return text end
    local most = bonus_of({ stat = row.stat, pct = row.most }, raw, shown.base)
    return most and I18n.t("hs_most", text, signed(I18n.num(most))) or text
end

local function plain_row(row, raw, shown)
    local texts, zero = numbers(row.nums, raw)
    if texts == nil then return nil end
    if row.text then
        local text = fill(in_language(row.text), texts, zero)
        return text and { text = text }
    end
    local name, value = fill(in_language(row), texts, zero), row.stat and comes_to(row, raw, shown)
    if not value and row.known then return nil end
    value = value or fill(in_language(row.value), texts, zero)
    if not (name and value) then return nil end
    if row.of_attack then value = with_attack(value, row, raw, shown) end
    return { name = name, value = value }
end

local function write(row, raw, shown)
    if row.lang ~= nil and row.lang ~= I18n.lang() then return nil end
    if row.equal and get(raw, row.equal[1]) ~= get(raw, row.equal[2]) then return nil end
    if row.stored and not (shown.clock and shown.clock.stored) then return nil end
    if row.taken then return taken_row(row, raw, shown) end
    if row.attack then return attack_row(row, raw, shown) end
    if row.poison then return poison_row(row, raw, shown) end
    if row.becomes then return becomes_row(row, raw, shown) end
    if row.wins then return wins_row(row, raw, shown) end
    return plain_row(row, raw, shown)
end

function HiddenStatsModel.needs(entry)
    local base, total, health, clock, won = false, false, false, false, false
    for _, row in ipairs(type(entry) == "table" and entry.rows or {}) do
        base = base or row.stat ~= nil
        total = total or row.taken ~= nil or row.attack ~= nil or row.of_attack ~= nil
        health = health or row.poison ~= nil
        clock = clock or row.becomes ~= nil or row.stored ~= nil
        won = won or row.wins ~= nil
    end
    return base, total, health, clock, won
end

function HiddenStatsModel.panel(entry, raw, shown)
    if type(entry) ~= "table" or entry.silent then return nil end
    shown = shown or {}
    local rows = {}
    for _, row in ipairs(entry.rows or {}) do
        rows[#rows + 1] = due(row, #rows > 0) and write(row, raw, shown) or nil
    end
    if #rows == 0 then return entry.or_none and { rows = { { text = I18n.t("hs_none") } } } or nil end
    return { rows = rows }
end

return HiddenStatsModel
