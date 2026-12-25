package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Data = require("DD2DamageMeter/hidden_stats_data")
local Model = require("DD2DamageMeter/hidden_stats_model")
local Fixture = require("hidden_fixture")
local Tables = require("food_tables")

-- The 52 augments: Job01_00..Job09_04 and Job10_00..Job10_06.
local AUGMENTS = {}
for job = 1, 10 do
    for i = 0, job == 10 and 6 or 4 do AUGMENTS[#AUGMENTS + 1] = string.format("Job%02d_%02d", job, i) end
end

-- The 90 rings, in a fixed order.
local RINGS = {
    3509, 3511, 3512, 3513, 3514, 3515, 3518, 3519, 3520, 3521, 3522, 3524, 3525, 3526, 3527, 3528, 8600, 10200,
    10201, 10202, 10205, 10206, 10233,
    3501, 3502, 3503, 3504, 3505, 3506, 3507, 3508, 3510, 3530, 3531, 3532, 3533, 3534, 3535, 3536, 3537, 3538, 3539,
    3540, 3541, 3543, 3544, 3545, 3548, 3549, 3550, 3551, 3552, 3553, 3554, 3555,
    10203, 10204, 10207, 10208, 10209, 10210, 10211, 10212, 10213, 10214, 10215, 10216, 10217, 10218, 10219, 10220,
    10221, 10222, 10223, 10234, 10235, 10236, 10237, 10238, 10239, 10224, 10225, 10226, 10227, 10228, 10229, 10230,
    10231, 10232, 10240,
}

-- The 68 weapons and pieces of armour whose card is silent about a number: with a rule of their own, against a kind of
-- enemies, with a stun and nothing else, with the aura of the Lost Rites, with a ring's bonus and no aura.
local GEAR = {
    1010, 1207, 1413, 1513, 1610, 1804, 1906, 2010, 2103, 2210,
    1100, 1104, 1205, 1301, 1303, 1405, 1408, 1517, 1708, 1709, 1803, 1904, 1908, 2002, 2006,
    1101, 1102, 1103, 1300, 1302, 1304,
    10300, 10301, 10302, 10303, 10304, 10305, 10306, 10307, 10308, 10309, 10310, 10311, 10313,
    10400, 10401, 10402, 10403, 10404, 10405, 10406, 10407, 10408, 10410,
    10500, 10501, 10502, 10503, 10504, 10505, 10506, 10507, 10508, 10509, 10510, 10511,
    10409, 10512,
}

-- The 115 things to eat, drink or use up that have a number: food fresh, ripened and rotten, dried food and roborants,
-- the elixirs and extracts, herbs, forgeries that taste, wine and the rest.
local FOOD = {
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31,
    32, 33, 34, 35, 36, 37, 38, 39, 41, 42, 43, 45, 46, 47, 49, 50, 51, 52, 53, 54, 55, 56, 57, 67, 70, 72, 73, 74,
    114, 115, 116, 184, 302, 350, 361, 453, 456, 457, 458, 459, 460, 461, 462, 463, 464, 465, 466, 467, 469, 474, 477,
    478, 479, 480, 481, 482, 500, 501, 502, 503, 504, 623, 631, 636, 666, 667, 668, 708, 709, 712, 729, 730, 731, 800,
    801, 803, 804, 806, 966, 967, 970, 971, 973, 974,
}

-- A ring's raw record (game/hidden_stats.lua's RingRaw); `o` adds or overrides fields.
local function ring_raw(o)
    local r = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = {} }
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end

-- The sentences of an entry as "mark:text | mark:text".
local function said(entry, raw)
    local lines = Model.sentences(entry, raw)
    if lines == nil then return "nil" end
    local out = {}
    for _, l in ipairs(lines) do out[#out + 1] = l.mark .. ":" .. l.text end
    return table.concat(out, " | ")
end

-- The rows of an item of the fixture for the character `shown`, in `lang`.
local function rows_of(id, shown, lang)
    I18n.set(lang or "ru")
    local item = Fixture.of(id)
    local text = Fixture.text(Model.panel(Fixture.entry(item), item.raw(), shown))
    I18n.set("ru")
    return text
end

-- A copy of the fixture's character with `changes` in its `part` ("base" | "total"), or in itself.
local NONE = {}
local function like(shown, part, changes)
    local out = {}
    for k, v in pairs(shown) do out[k] = v end
    local target = out
    if part then
        target = {}
        for k, v in pairs(shown[part]) do target[k] = v end
        out[part] = target
    end
    for k, v in pairs(changes) do target[k] = v end
    for k, v in pairs(target) do if v == NONE then target[k] = nil end end
    return out
end
local PLAYER, PAWN, UNKNOWN = Fixture.PLAYER, Fixture.PAWN, Fixture.UNKNOWN

test("every augment and ring has an entry", function()
    eq(#AUGMENTS, 52, "52 augments")
    eq(#RINGS, 90, "90 rings")
    local seen = {}
    for _, id in ipairs(RINGS) do
        eq(seen[id], nil, "ring listed once: " .. id)
        seen[id] = true
    end
    for _, name in ipairs(AUGMENTS) do eq(type(Data.augment(name)), "table", "augment " .. name) end
    for _, id in ipairs(RINGS) do eq(type(Data.ring(id)), "table", "ring " .. id) end
end)

test("the weapons and armour with an entry are exactly the 68, with at most three rows each", function()
    eq(#GEAR, 68, "68 pieces")
    local mine = {}
    for _, id in ipairs(GEAR) do
        eq(mine[id], nil, "listed once: " .. id)
        mine[id] = true
    end
    -- every item id of the game is below 12 000
    local found = 0
    for id = 0, 12000 do
        local entry = Data.gear(id)
        eq(entry ~= nil, mine[id] == true, "an entry for " .. id)
        if entry then
            found = found + 1
            eq(#(entry.rows or {}) <= 3, true, id .. ": at most three rows")
            eq(Data.ring(id), nil, id .. " is no ring")
        end
    end
    eq(found, 68, "all of them")
end)

test("the food and potions with an entry are exactly the 115, each with rows and with at most four", function()
    eq(#FOOD, 115, "115 of them")
    local mine = {}
    for _, id in ipairs(FOOD) do
        eq(mine[id], nil, "listed once: " .. id)
        mine[id] = true
    end
    for id = 0, 12000 do
        local entry = Data.food(id)
        eq(entry ~= nil, mine[id] == true, "an entry for " .. id)
        if entry then
            eq(#entry.rows >= 1 and #entry.rows <= 4, true, id .. ": one to four rows")
            eq(Data.ring(id) or Data.gear(id), nil, id .. " is nothing to wear")
        end
    end
    -- what only cures says so in its description
    for _, id in ipairs({ 59, 60, 61, 62, 64, 65, 66, 68, 69, 713 }) do eq(Data.food(id), nil, "a cure: " .. id) end
    -- every row of theirs is shown and says something, for one whose numbers are known; what the storage chest does
    -- only in it
    local in_chest = like(PLAYER, nil, { clock = { hours = 72, stored = true } })
    for _, lang in ipairs({ "ru", "en" }) do
        I18n.set(lang)
        for _, id in ipairs(FOOD) do
            local item = Fixture.of(id)
            local rows = Model.panel(Data.food(id), item.raw(), in_chest).rows
            eq(#rows, #Data.food(id).rows, item.name .. " " .. lang .. ": all of its rows")
            for _, r in ipairs(rows) do
                local text = r.text or r.name .. ": " .. r.value
                eq((r.text or r.name):find("%S") and (r.text or r.value):find("%S") and true, true,
                    item.name .. ": not empty: " .. text)
                eq(text:find("[%[%]{}]"), nil, item.name .. ": every place filled: " .. text)
            end
        end
    end
    I18n.set("ru")
end)

test("nothing for other names and items", function()
    eq(Data.augment("Job11_00"), nil, "no such augment")
    eq(Data.augment("Job01_05"), nil, "Fighter has 5")
    eq(Data.augment(nil), nil, "nil name")
    eq(Data.ring(1), nil, "not a ring")
    eq(Data.ring(3500), nil, "a gap in the ring ids")
    eq(Data.ring(nil), nil, "nil id")
    eq(Data.ring("3502"), nil, "a string id")
    eq(Data.ring(3502.5), nil, "not a whole id")
    eq(Data.ring(3502.0), Data.ring(3502), "a whole float is the id")
    eq(Data.gear(3502), nil, "a ring is no weapon")
    eq(Data.gear(nil), nil, "nil id of a weapon")
    eq(Data.gear("1010"), nil, "a string id of a weapon")
    eq(Data.gear(1010.5), nil, "not a whole id of a weapon")
    eq(Data.gear(1010.0), Data.gear(1010), "a whole float is the weapon's id")
    eq(Data.food(nil), nil, "nil id of food"); eq(Data.food("1"), nil, "a string id of food")
end)

test("silent entries: no rows, no sentences, no panel", function()
    for _, e in ipairs({ Data.augment("Job10_02"), Data.ring(10213), Data.ring(3553), Data.ring(10226),
        Data.gear(1513) }) do
        eq(e.silent, true, "silent")
        eq(e.lines, nil, "no lines")
        eq(e.rows, nil, "no rows")
        eq(Model.panel(e, { v1 = 1 }, PLAYER), nil, "no panel")
        eq(Model.sentences(e, { v1 = 1 }), nil, "no sentences")
    end
    eq(Model.panel(nil, { v1 = 1 }, PLAYER), nil, "no entry")
    eq(Model.sentences(nil, { v1 = 1 }), nil, "no entry, no sentences")
end)

-- The game's code, a developers' note, a field name, a check in game or both other mods settle every line, so none
-- has ≈ or ?.
test("every line is settled", function()
    local function scan(label, e)
        for i, l in ipairs(e.lines or {}) do eq(l.mark, "plain", label .. " line " .. i) end
    end
    for _, name in ipairs(AUGMENTS) do scan(name, Data.augment(name)) end
    for _, id in ipairs(RINGS) do scan(tostring(id), Data.ring(id)) end
    for _, id in ipairs(GEAR) do scan(tostring(id), Data.gear(id)) end
    for _, id in ipairs(FOOD) do scan(tostring(id), Data.food(id)) end
end)

-- Every line and row can be written: a known mark and conversion, sources the raw records have, the same places in both
-- languages, no mark of its own (the model adds it).
test("the data is well formed", function()
    local MARKS = { plain = true, approx = true, guess = true }
    local CONV = { num = true, signed = true, dec = true, pct = true, signed_pct = true, mult = true, add = true,
                   share = true, points = true, in_hundred = true, wins = true, rest = true, frames = true, rare = true,
                   times = true, length = true, frames_length = true, days = true }
    -- a known one, or words in both languages
    local function conversion(as)
        if type(as) == "table" then return type(as.ru) == "string" and type(as.en) == "string" end
        return CONV[as]
    end
    local BASES = { phys_defence = true, magic_defence = true, strength = true, magic = true }
    local RING_SRC = {
        v1 = true, v2 = true, v3 = true, ["efficacy.rate"] = true, ["drop.rate_up"] = true,
        ["drop.count_up"] = true, ["drop.wins"] = true, ["always.per_sec"] = true, ["always.cool"] = true,
        ["always.cool_dodge"] = true, ["pickpocket.base"] = true, ["pickpocket.factor"] = true, ["rejuv.factor"] = true,
        ["rejuv.cap"] = true, ["curve.top"] = true,
    }
    -- a curve's steps, up to the four game/hidden_stats.lua reads
    for n = 1, 4 do
        RING_SRC["curve.steps." .. n .. ".y"], RING_SRC["curve.steps." .. n .. ".to"] = true, true
    end
    -- a weapon's or an armour's
    local GEAR_SRC = {
        v1 = true, v2 = true, ["health.add"] = true, ["health.to"] = true, ["health.from"] = true,
        ["efficacy.rate"] = true, stun = true, ["gold.limit"] = true, ["gold.rest"] = true, ["glow.range"] = true,
        ["aura.rate"] = true,
    }
    for n = 1, 3 do GEAR_SRC["gold." .. n .. ".chance"], GEAR_SRC["gold." .. n .. ".gold"] = true, true end
    local FOOD_SRC = {
        health = true, stamina = true, max_health = true, max_stamina = true, ["full.health"] = true,
        ["full.stamina"] = true, ["full.max_health"] = true, ["full.max_stamina"] = true, party = true,
        ["later.days"] = true, ["later.heal"] = true, ["later.poison"] = true, ["poison.rate"] = true,
        ["poison.every"] = true, ["poison.longest"] = true, ["boost.attack"] = true, ["boost.defence"] = true,
        ["boost.resist"] = true,
        ["boost.recovery"] = true, ["boost.seconds"] = true, ["after.recovery"] = true, ["after.seconds"] = true,
        ["cold.resist"] = true, ["cold.seconds"] = true, no_spend = true, poison_chance = true, meal = true,
    }
    -- an augment's row, or Везение's AdditionalItemParam
    local AUGMENT_SRC = { v1 = true, v2 = true, ["additional.cash"] = true, ["additional.meat"] = true,
                          ["additional.cash_min"] = true, ["additional.cash_max"] = true }
    local function places(text)
        local set, n = {}, 0
        for i in text:gmatch("{(%d+)}") do
            set[tonumber(i)] = true
            n = n + 1
        end
        local _, segments = text:gsub("%[", "")
        return set, n, segments
    end
    -- known: whether the raw record has a source
    local function check(label, e, known)
        if e.silent then return end
        eq(type(e.lines), "table", label .. " lines")
        eq(#e.lines > 0, true, label .. " has a line")
        for i, l in ipairs(e.lines) do
            local where = label .. " line " .. i
            eq(MARKS[l.mark], true, where .. " mark")
            eq(type(l.ru), "string", where .. " ru")
            eq(type(l.en), "string", where .. " en")
            eq(l.en:find("[\208\209]"), nil, where .. " en has no Cyrillic")
            for _, text in ipairs({ l.ru, l.en }) do
                eq(text:find("^≈") or text:find("^%?"), nil, where .. " carries no mark")
                eq(text:find("≤", 1, true), nil, where .. " a sentence says it in words")
            end
            eq(type(l.nums), "table", where .. " nums")
            local ru_set, _, ru_seg = places(l.ru)
            local en_set, _, en_seg = places(l.en)
            eq(ru_seg, en_seg, where .. " segments in both languages")
            for n = 1, #l.nums do
                eq(ru_set[n], true, where .. " ru shows {" .. n .. "}")
                eq(en_set[n], true, where .. " en shows {" .. n .. "}")
            end
            for n in pairs(ru_set) do eq(l.nums[n] ~= nil, true, where .. " ru {" .. n .. "} has a num") end
            for n in pairs(en_set) do eq(l.nums[n] ~= nil, true, where .. " en {" .. n .. "} has a num") end
            for _, num in ipairs(l.nums) do
                eq(conversion(num.as), true, where .. " conversion " .. tostring(num.as))
                eq(known(num.src), true, where .. " source " .. tostring(num.src))
                eq(num.by == nil or known(num.by), true, where .. " factor " .. tostring(num.by))
            end
            eq((l.ru .. l.en):find("{whose}", 1, true), nil, where .. " no place without a number")
            -- fallback: only true, never on the first line (it stands in for the lines before it)
            if l.fallback ~= nil then
                eq(l.fallback, true, where .. " fallback true")
                eq(i > 1, true, where .. " fallback after a line")
            end
            -- a text without numbers beside others: only with the line it belongs to, never left alone
            eq(l.follows, #l.nums == 0 and i > 1 and true or nil, where .. " follows")
        end
        eq(type(e.rows) == "table" and #e.rows > 0, true, label .. " has a row")
        for i, r in ipairs(e.rows) do
            local where = label .. " row " .. i
            local function source(path)
                if path ~= nil then eq(known(path), true, where .. " source " .. path) end
            end
            for _, path in ipairs({ r.pct or false, r.add or false, r.most or false, r.days or false,
                r.wins or false }) do source(path or nil) end
            if r.stat ~= nil then
                eq(BASES[r.stat], true, where .. " stat")
                eq(type(r.pct), "string", where .. " its percent")
            end
            for _, key in ipairs({ "no_pawn", "known", "most" }) do
                if r[key] ~= nil then eq(r.stat ~= nil, true, where .. " " .. key .. " with a stat") end
            end
            if r.of_attack ~= nil then eq(type(r.add), "string", where .. " of_attack with an amount") end
            for _, path in ipairs(r.equal or {}) do source(path) end
            -- the texts of a language, one after another; nil when it has none
            local function said_in(lang)
                local out = {}
                for _, t in ipairs({ r[lang] or false, r.text or false, r.value or false, r.becomes or false }) do
                    local text = type(t) == "table" and t[lang] or type(t) == "string" and t or nil
                    if text and not (text == r.value and r[lang] == nil) then out[#out + 1] = text end
                end
                return out[1] and table.concat(out, " ")
            end
            local langs = r.lang and { r.lang } or { "ru", "en" }
            if r.lang then
                local other = r.lang == "ru" and "en" or "ru"
                eq(r[other] or r.text and r.text[other], nil, where .. " no words in its other language")
            end
            for _, lang in ipairs(langs) do
                local text = said_in(lang)
                eq(type(text), "string", where .. " " .. lang)
                if lang == "en" then eq(text:find("[\208\209]"), nil, where .. " en has no Cyrillic") end
                local set = places(text)
                if r.poison then
                    eq(set[1] and set[2], true, where .. " " .. lang .. " shows what it takes and how long")
                elseif r.wins then
                    eq(set[1] and set[2], true, where .. " " .. lang .. " shows the wins and those left")
                elseif r.becomes or r.taken then
                    eq(next(set), nil, where .. " " .. lang .. " is a name")
                else
                    for n in pairs(set) do eq(r.nums[n] ~= nil, true, where .. " " .. lang .. " {" .. n .. "}") end
                end
            end
            if r.poison then
                for _, key in ipairs({ ".rate", ".every", ".longest" }) do source(r.poison .. key) end
            elseif not (r.taken or r.becomes) then
                eq(type(r.nums), "table", where .. " nums")
                local ru, en = said_in("ru"), said_in("en")
                for n, num in ipairs(r.nums) do
                    eq(conversion(num.as), true, where .. " conversion " .. tostring(num.as))
                    source(num.src)
                    source(num.by)
                    -- a number is shown in both languages or in neither: then the text says all of it
                    if not r.lang then
                        eq(places(ru)[n], places(en)[n], where .. " {" .. n .. "} in both languages")
                    end
                end
            end
            if r.fallback or r.follows then eq(i > 1, true, where .. " after a row") end
        end
        eq(e.or_none == nil or e.or_none == true, true, label .. " or_none true")
    end
    local function augment_src(path) return AUGMENT_SRC[path] == true end
    local function ring_src(path) return RING_SRC[path] == true or path:match("^fields%.%u%a+$") ~= nil end
    local function gear_src(path) return GEAR_SRC[path] == true end
    for _, name in ipairs(AUGMENTS) do check(name, Data.augment(name), augment_src) end
    for _, id in ipairs(RINGS) do check(tostring(id), Data.ring(id), ring_src) end
    for _, id in ipairs(GEAR) do check(tostring(id), Data.gear(id), gear_src) end
    for _, id in ipairs(FOOD) do
        check(tostring(id), Data.food(id), function(path) return FOOD_SRC[path] == true end)
    end
end)

-- What the panel shows ----------------------------------------------------------------------------------------------

test("the rows of everything there is, for a character nobody knows, in both languages", function()
    local seen = {}
    for _, item in ipairs(Fixture.LIST) do
        seen[item.id] = true
        for _, lang in ipairs({ "ru", "en" }) do
            eq(rows_of(item.id, UNKNOWN, lang), item[lang] or "nil", item.name .. " (" .. item.id .. ") " .. lang)
        end
    end
    for _, list in ipairs({ AUGMENTS, RINGS, GEAR, FOOD }) do
        for _, id in ipairs(list) do eq(seen[id], true, "in the fixture: " .. id) end
    end
    eq(#Fixture.LIST, #AUGMENTS + #RINGS + #GEAR + #FOOD, "and nothing else")
end)

test("a share of a stat is what it comes to now, for the one on the screen; the share itself when unknown", function()
    -- 45 + 30 % of 380; 45 + 30 % of 375 = 157,5; 45 + 30 % of 373,8
    eq(rows_of("Job01_01", like(PLAYER, nil, { total = NONE })), "Защита: +159", "the player")
    eq(rows_of("Job01_01", like(PAWN, nil, { total = NONE })), "Защита: +158", "a pawn")
    eq(rows_of("Job03_00", like(PLAYER, nil, { total = NONE })), "Магическая защита: +157", "magick")
    eq(rows_of("Job01_01", like(PLAYER, nil, { total = NONE }), "en"), "Defense: +159", "en")
    eq(rows_of("Job07_02", PLAYER), "Сила днём: +21 | Магия ночью: +19", "Полярность")
    eq(rows_of("Job07_02", PLAYER, "en"), "Strength by Day: +21 | Magick at Night: +19", "en Полярность")
    eq(rows_of(3540, PLAYER), "Сила при здоровье ≤ 25%: +420", "Кольцо вознаграждения")
    eq(rows_of(3541, PAWN), "Сила при полном здоровье: +380", "Кольцо превосходства, a pawn")
    eq(rows_of(10224, PLAYER), "Сила голыми руками: +210", "Кольцо раздора")
    -- without pawns: a pawn on the screen means a party with pawns
    eq(rows_of(10218, PLAYER), "Сила без пешек: +84", "Кольцо нападения")
    eq(rows_of(10219, PLAYER), "Магия без пешек: +78", "Кольцо колдовства")
    eq(rows_of(10218, PAWN), "Сила без пешек: +20%", "a pawn: the share")
    eq(rows_of(10219, PAWN), "Магия без пешек: +20%", "a pawn: the share, magick")
    -- never another stat's number, and nobody's when whose it is is not known
    local share = "Защита: +45 и +30%"
    eq(rows_of("Job01_01", like(PLAYER, "base", { phys_defence = NONE })), share, "that stat unread")
    eq(rows_of("Job01_01", like(PLAYER, "base", { phys_defence = 0 / 0 })), share, "not a number")
    eq(rows_of("Job01_01", like(PLAYER, "base", { who = NONE })), share, "whose unknown")
    eq(rows_of("Job01_01", nil), share, "no character at all")
    -- the fixed part counts, and is not written when it is 0
    I18n.set("ru")
    local polarity = Data.augment("Job07_02")
    eq(Fixture.text(Model.panel(polarity, { v1 = 10, v2 = 5 }, PLAYER)),
        "Сила днём: +31 | Магия ночью: +29", "10 and 5 %")
    eq(Fixture.text(Model.panel(polarity, { v1 = 10, v2 = 5 })), "Сила днём: +10 и +5% | Магия ночью: +10 и +5%",
        "10 and 5 %, unknown")
end)

test("a weapon's share of a stat: what it comes to now, and never the bare percent", function()
    -- 5, 100 and 300 % of 420 (380); 50 % of 389 (300); 3,4 % of 420 is 14,28
    eq(rows_of(1010, PLAYER), "Сила за удар: +21 (макс. +420)", "Драконья догма")
    eq(rows_of(1010, PAWN, "en"), "Strength per Hit: +19 (max +380)", "en, a pawn")
    eq(rows_of(2010, PLAYER), "Сила за удар: +14 (макс. +420)", "Змееклык")
    eq(rows_of(1207, PLAYER), "Сила при здоровье ≤ 25%: +1 260", "Укус дракона")
    eq(rows_of(1207, PAWN, "en"), "Strength when Health ≤ 25%: +1 140", "en, a pawn")
    eq(rows_of(1610, PLAYER), "Магия при здоровье ≥ 90%: +195", "Пленённая ярость")
    eq(rows_of(1610, PAWN, "en"), "Magick when Health ≥ 90%: +150", "en, a pawn")
    for _, id in ipairs({ 1010, 2010, 1207, 1610 }) do
        eq(rows_of(id, like(PLAYER, nil, { base = NONE })), "nil", id .. ": no base")
        eq(rows_of(id, like(PLAYER, "base", { who = NONE })), "nil", id .. ": whose is unknown")
        eq(rows_of(id, like(PLAYER, "base", { strength = NONE, magic = NONE })), "nil", id .. ": that stat unread")
        eq(rows_of(id, nil), "nil", id .. ": no character at all")
    end
end)

test("a weapon's rows go by the numbers the game has now, and none is made up", function()
    I18n.set("ru")
    local function shown(id, raw) return Fixture.text(Model.panel(Data.gear(id), raw, PLAYER)) end
    eq(shown(1207, { health = { add = 200, to = 30.5 } }), "Сила при здоровье ≤ 30,5%: +840", "another curve")
    eq(shown(1610, { health = { add = 100, from = 80 } }), "Магия при здоровье ≥ 80%: +389", "another curve")
    -- a threshold on the other side is another rule than the row's words tell
    eq(shown(1207, { health = { add = 300, from = 25 } }), "nil", "from in place of to")
    eq(shown(1610, { health = { add = 50, to = 90 } }), "nil", "to in place of from")
    eq(shown(1207, { v1 = 1, v2 = 1 }), "nil", "a curve of another shape")
    eq(shown(1804, { v1 = 100, v2 = 50 }), "Опыт: +100% | Расход выносливости: ×1,5", "×1,5")
    eq(shown(1804, { v1 = 300 }), "Опыт: +300%", "its second number unread")
    eq(shown(2103, { v1 = 50, v2 = 50 }), "nil", "the gold unread")
    eq(shown(1413, { v1 = 1, v2 = 1 }), "nil", "the glow unread")
    eq(shown(1100, { stun = 100 }), "Накопление обморока: +100", "the rate unread: the stun alone")
    eq(shown(1100, { efficacy = { rate = 60 } }), "Урон по скелетам: +60%", "the stun unread")
    eq(shown(10410, { special = 1, v1 = 200 }), "Макс. здоровье: +200", "the aura unread: the bonus alone")
    eq(shown(10300, { special = 0, v1 = 0 }), "nil", "the aura unread")
    eq(shown(10400, { special = 12, v1 = 200 }), "nil", "what the card counts itself is not said again")
    eq(shown(1906, { v2 = 1.5 }), "Получаемый урон: +150%", "without the healing not the words over it")
    -- the most a combo adds, unread: the hit alone
    eq(shown(1010, { v1 = 5 }), "Сила за удар: +21", "its v2 unread")
end)

test("a row of the damage taken says the same for you and for a pawn on the screen", function()
    for _, who in ipairs({ PLAYER, PAWN }) do
        eq(rows_of("Job01_01", who):match("| (.-):"), "Получаемый физический урон", "an augment")
        eq(rows_of("Job03_00", who, "en"):match("| (.-):"), "Magick Damage Taken", "an augment, en")
        eq(rows_of(3512, who), "Устойчивость к режущему урону: +15%", "slash")
        eq(rows_of(3549, who), "Получаемый урон спереди: -25% | Получаемый урон сзади: +25%", "front and behind")
        eq(rows_of(10401, who), "Получаемый урон в забытых обрядах: -10%", "the Lost Rites")
        eq(rows_of(10400, who, "en"), "Damage Taken in the Lost Rites: -10%", "the same words of each piece")
    end
end)

test("damage_left: half of the base and all of the rest, against 100, as two hits in the game measured it", function()
    -- an enemy's hits before and after the defence step, the resistance to their type taken out: 0,06431 of them left
    -- at the status screen's 1645 (380), 0,06845 at 1548,5 (375)
    local function left(total, base, factor) return string.format("%.5f", Model.damage_left(total, base, factor)) end
    eq(left(1645, 380, 1), "0.06431", "the player's")
    eq(left(1548.5, 375, 1), "0.06845", "the pawn's")
    -- the multiplier takes the whole defence: 100 / (100 + 1455 × 1,5)
    eq(left(1645, 380, 1.5), "0.04381", "with half again as much")
    eq(left(100, 380, 1), "1.00000", "never a defence below 0")
    -- the magick part of such a hit, 4500 → 191,756 at 1494,94 (373,8): a round 0,6 is left for the resistance
    eq(string.format("%.4f", 191.756 / 4500 / Model.damage_left(1494.94, 373.8, 1)), "0.6000", "magick")
end)

test("a defence bonus: what it adds, then the change of the damage taken, by the game's formula", function()
    -- equipped or not, the same bonus on the same defence is the same cut
    local off = like(PLAYER, "total", { phys = 1486, magic = 1337.8, equipped = false })
    local on = like(PLAYER, "total", { equipped = true })
    for label, shown in pairs({ off = off, on = on }) do
        eq(rows_of("Job01_01", shown), "Защита: +159 | Получаемый физический урон: -10%", "Стойкость " .. label)
        eq(rows_of("Job03_00", shown), "Магическая защита: +157 | Получаемый магический урон: -11%",
            "Изгнание " .. label)
    end
    eq(rows_of("Job01_01", off, "en"), "Defense: +159 | Physical Damage Taken: -10%", "en")
    eq(rows_of("Job03_00", off, "en"), "Magick Defense: +157 | Magick Damage Taken: -11%", "en magick")
    -- a pawn: 1080 / 1237,5 of it is left, and 999 / 1155 of the magick
    eq(rows_of("Job01_01", PAWN), "Защита: +158 | Получаемый физический урон: -13%", "a pawn")
    eq(rows_of("Job03_00", PAWN, "en"), "Magick Defense: +156 | Magick Damage Taken: -14%", "en, a pawn")
    -- the rings add their field
    eq(rows_of(3509, off), "Защита: +50 | Получаемый физический урон: -3%", "Кольцо стойкости")
    eq(rows_of(3511, on), "Магическая защита: +50 | Получаемый магический урон: -4%", "Кольцо сохранения")
    eq(rows_of(8600, on),
        "Защита: +10 | Получаемый физический урон: -0,6% | Магическая защита: +10 | Получаемый магический урон: -0,7%",
        "Кольцо спокойствия: each under its own")
    eq(rows_of(8600, like(PLAYER, "total", { magic = NONE })),
        "Защита: +10 | Получаемый физический урон: -0,6% | Магическая защита: +10", "one total unread: its row only")
    -- the other defences have none
    eq(rows_of("Job08_00", on), "Вся защита пешек: +30", "the pawns' defence")
    eq(rows_of(10221, on), "Вся защита без пешек: +20%", "without pawns")
end)

test("the damage taken goes by the base in the total and by the game's multiplier", function()
    local function taken(changes)
        local total = { phys = 400, phys_base = 380, equipped = false }
        for k, v in pairs(changes) do total[k] = v end
        return (rows_of(3509, like(PLAYER, "total", total)):match("| (.*)"))
    end
    -- the same 400 → 450: 310 / 360 with 380 of it base, 450 / 500 with 100, 500 / 550 with none
    eq(taken({}), "Получаемый физический урон: -14%", "380 of it base")
    eq(taken({ phys_base = 100 }), "Получаемый физический урон: -10%", "100 of it base")
    eq(taken({ phys_base = 0 }), "Получаемый физический урон: -9%", "none of it base")
    eq(taken({ phys_factor = 1.5 }), "Получаемый физический урон: -15%", "the multiplier")
    eq(taken({ magic_base = 0, magic_factor = 3 }), "Получаемый физический урон: -14%", "not by the magick ones")
    -- below 1 % with a decimal, from 1 whole; a change that rounds to 0 is no row
    eq(taken({ phys = 1645 }), "Получаемый физический урон: -3%", "whole")
    eq(rows_of(8600, like(PLAYER, "total", { phys = 2000, magic = NONE, equipped = false })),
        "Защита: +10 | Получаемый физический урон: -0,5% | Магическая защита: +10", "0,52 %")
    eq(rows_of(8600, like(PLAYER, "total", { phys = 1121, magic = NONE, equipped = false })),
        "Защита: +10 | Получаемый физический урон: -1% | Магическая защита: +10", "0,96 %: 1, not 1,0")
    eq(taken({ phys = 200000 }), nil, "0,02 %: nothing to say")
end)

test("the damage taken is left out when anything it needs is unknown: never guessed", function()
    local only = "Защита: +159"
    for label, changes in pairs({ ["no total"] = { phys = NONE }, ["a NaN"] = { phys = 0 / 0 },
        ["infinite"] = { phys = math.huge }, ["a text"] = { phys = "1645" }, ["equipped unknown"] = { equipped = NONE },
        ["equipped no boolean"] = { equipped = "yes" }, ["no base in it"] = { phys_base = NONE },
        ["no multiplier"] = { phys_factor = NONE }, ["nothing left before it"] = { phys = 159, equipped = true } }) do
        eq(rows_of("Job01_01", like(PLAYER, "total", changes)), only, label)
    end
    eq(rows_of("Job01_01", like(PLAYER, nil, { base = NONE })), "Защита: +45 и +30%", "no base: no bonus")
    eq(rows_of(3509, like(PLAYER, nil, { who = NONE })), "Защита: +50", "whose damage unknown")
end)

test("a fixed amount of strength or magick: its share of all of the attack now", function()
    -- 1681 with the 30 in it or without: 1,8 %; to one decimal below 10, whole from there
    eq(rows_of("Job04_04", PLAYER), "Сила: +30 (+1,8% к атаке)", "Пылкость")
    eq(rows_of("Job06_04", PLAYER, "en"), "Magick: +30 (+1.8% attack)", "Проницательность")
    eq(rows_of(3508, PAWN, "en"), "Strength: +30 (+2% attack)", "Кольцо агрессии on a pawn: 30 of 1470")
    eq(rows_of(3510, like(PLAYER, "total", { magic_attack = 330, equipped = true })),
        "Магия: +30 (+10% к атаке)", "30 of 300")
    eq(rows_of(3510, like(PLAYER, "total", { magic_attack = 200, equipped = false })),
        "Магия: +30 (+15% к атаке)", "30 of 200")
    -- not from the other attack, and nothing when it is unknown
    for label, changes in pairs({ ["unread"] = { attack = NONE }, ["equipped unknown"] = { equipped = NONE },
        ["a NaN"] = { attack = 0 / 0 }, ["nothing without it"] = { attack = 30, equipped = true } }) do
        eq(rows_of(3508, like(PLAYER, "total", changes)), "Сила: +30", label)
        eq(rows_of("Job04_04", like(PLAYER, "total", changes)), "Сила: +30", label .. ", an augment")
    end
    eq(rows_of("Job08_03", PLAYER), "Сила и магия пешек: +30", "the pawns' own: not the player's attack")
end)

test("poison: what it takes a second of the full max health of the one on the screen, and how long at most", function()
    -- 1.5 % every 180 frames, 60 a second: 0.5 % a second; 54000 frames
    eq(rows_of(3, PLAYER), "Здоровье: +40 | Отравление: -15,5 в секунду, до 15 мин", "of 3100")
    eq(rows_of(3, PAWN, "en"), "Health: +40 | Blighted: -14.5 per second, up to 15 min", "of 2900")
    eq(rows_of(3, { health = 1791.5 }), "Здоровье: +40 | Отравление: -9 в секунду, до 15 мин",
        "8,96: one decimal at most")
    eq(rows_of(3, { health = 4321 }, "en"), "Health: +40 | Blighted: -21.6 per second, up to 15 min", "21.605")
    eq(rows_of(302, PLAYER), "Здоровье: +10 | Отравление: -15,5 в секунду, до 15 мин"
        .. " | Восстановление выносливости: -10%, 5 мин", "the egg")
    -- beside a number of stamina it says of what
    eq(rows_of(51, PLAYER, "en"), "Stamina: +70 | Blighted: -15.5 Health per second, up to 15 min", "a harspud")
    -- never guessed
    eq(rows_of(3, UNKNOWN), "Здоровье: +40", "nobody known")
    eq(rows_of(3, { health = 0 }), "Здоровье: +40", "no health")
    I18n.set("ru")
    local function with(poison)
        return Fixture.text(Model.panel(Data.food(3), { health = 40, poison = poison }, PLAYER))
    end
    eq(with(nil), "Здоровье: +40", "its numbers unread"); eq(with({ rate = 0.015 }), "Здоровье: +40", "half of them")
    eq(with({ rate = 0.015, every = 0 }), "Здоровье: +40", "no time between"); eq(with({ rate = 0, every = 180 }),
        "Здоровье: +40", "it takes nothing")
    eq(with({ rate = 0.03, every = 60 }), "Здоровье: +40 | Отравление: -93 в секунду", "its length unread")
    eq(with({ rate = 0.03, every = 60, longest = 5400 }), "Здоровье: +40 | Отравление: -93 в секунду, до 1 мин 30 с",
        "by the game's numbers")
end)

test("lengths of time and days, each in its form", function()
    I18n.set("ru")
    eq(Model.length(300), "5 мин", "whole minutes"); eq(Model.length(1440), "24 мин", "more")
    eq(Model.length(1728), "28 мин 48 с", "and seconds"); eq(Model.length(45), "45 с", "less than one")
    eq(Model.length(59.7), "1 мин", "rounded")
    -- hours of the game: the last one begun is a whole one
    for hours, says in pairs({ [53] = "2 дня 5 ч", [72] = "3 дня", [71.98] = "3 дня", [24] = "1 день",
        [25] = "1 день 1 ч", [13.2] = "14 ч", [1] = "1 ч", [0.02] = "1 ч", [0] = "1 ч", [120] = "5 дней", [527] = "21 день 23 ч" }) do
        eq(Model.days(hours), says, hours .. " hours")
    end
    I18n.set("en")
    eq(Model.length(300), "5 min", "en"); eq(Model.length(1728), "28 min 48 s", "en")
    eq(Model.length(45), "45 s", "en")
    eq(Model.days(53), "2 days 5 h", "en"); eq(Model.days(24), "1 day", "en"); eq(Model.days(5), "5 h", "en")
    I18n.set("ru")
end)

test("food that turns: into what, and when that very piece does", function()
    local function at(clock, lang) return (rows_of(1, { clock = clock }, lang):match("| (.*)")) end
    eq(at({ hours = 53 }), "Станет спелым яблоком через 2 дня 5 ч", "its own time")
    eq(at({ hours = 53 }, "en"), "Becomes Ripened Apple in 2 days 5 h", "en")
    eq(at({ hours = 1 }, "en"), "Becomes Ripened Apple in 1 h", "nearly there")
    -- a stack that does not turn as one
    eq(at({ hours = 5, count = 1, of = 5 }, "en"), "1 of 5 becomes Ripened Apple in 5 h", "one of them")
    eq(at({ hours = 5, count = 2, of = 5 }, "en"), "2 of 5 become Ripened Apple in 5 h", "two")
    eq(at({ hours = 29, count = 12, of = 99 }, "en"), "12 of 99 become Ripened Apple in 1 day 5 h", "many")
    for count in pairs({ [1] = true, [2] = true, [5] = true, [21] = true }) do
        eq(at({ hours = 5, count = count, of = 30 }), "Станет спелым яблоком через 5 ч (" .. count .. " из 30)", "ru")
    end
    -- in the storage chest its clock stands
    eq(at({ hours = 53, stored = true }), "Станет спелым яблоком через 2 дня 5 ч | В хранилище не портится", "stored")
    eq(at({ hours = 53, stored = true }, "en"),
        "Becomes Ripened Apple in 2 days 5 h | Kept Fresh in Storage", "en")
    -- in nobody's bag: all the time a fresh one has
    eq(at(nil), "Станет спелым яблоком через 3 дня", "a fresh one")
    -- in a bag or in the chest, and its clock not found: when it turns is not known, so not said
    eq(at({ stored = true }), "В хранилище не портится", "in the chest")
    eq(at({}), nil, "in a bag"); eq(at({ hours = 0 / 0 }), nil, "no number")
    I18n.set("ru")
    local function of(raw, clock) return Fixture.text(Model.panel(Data.food(1), raw, { clock = clock })) end
    eq(of({ health = 80 }), "Здоровье: +80", "neither")
    eq(of({ health = 80, later = { days = 3 } }, {}), "Здоровье: +80", "the rest stays")
    eq(of({ health = 80 }, { hours = 7 }), "Здоровье: +80 | Станет спелым яблоком через 7 ч", "the clock alone")
    eq(of({ health = 80, later = { days = 1 } }), "Здоровье: +80 | Станет спелым яблоком через 1 день", "one day")
    -- every one that turns has its name in both languages, and only those
    for _, id in ipairs(FOOD) do
        local row
        for _, r in ipairs(Data.food(id).rows) do row = row or r.becomes end
        eq(row ~= nil, Fixture.of(id).raw().later ~= nil, Fixture.of(id).name .. ": turns")
    end
end)

test("the wins with a wicked ring: how many are left of how many", function()
    local function at(won, lang, id) return (rows_of(id or 10238, { won = won }, lang):match("^.*| (.*)$")) end
    eq(at(43), "Побед до усиления: осталось 57 из 100", "43 there")
    eq(at(43, "en"), "Wins to Upgrade: 57 of 100 left", "en")
    eq(at(0), "Побед до усиления: осталось 100 из 100", "none yet")
    eq(at(99, "en"), "Wins to Upgrade: 1 of 100 left", "the last")
    eq(at(250, "en"), "Wins to Upgrade: 1 of 100 left", "more than it takes: the next one turns it")
    eq(at(nil, "en"), "Wins to Upgrade: 100", "the count unread")
    eq(at(2, "en", 10234), "Wins to Upgrade: 1 of 3 left", "the first ring")
    eq(rows_of(10239, { won = 5 }, "en"), "Rare Material Drop Rate: 5% → 9.5% | Extra Loot Rolls: +5",
        "the last turns no more")
end)

test("needs: what of the character a panel takes, so that nothing else is read", function()
    local function needs(entry)
        local base, total, health, clock, won = Model.needs(entry)
        return (base and "base " or "") .. (total and "total " or "") .. (health and "health" or "")
            .. (clock and "clock" or "") .. (won and "won" or "")
    end
    eq(needs(Data.augment("Job01_01")), "base total ", "Стойкость")
    eq(needs(Data.augment("Job04_04")), "total ", "Пылкость")
    eq(needs(Data.augment("Job07_02")), "base ", "Полярность")
    eq(needs(Data.ring(3509)), "total ", "Кольцо стойкости")
    eq(needs(Data.ring(3508)), "total ", "Кольцо агрессии")
    eq(needs(Data.ring(10218)), "base ", "Кольцо нападения")
    eq(needs(Data.ring(10209)), "", "Кольцо отмены")
    eq(needs(Data.ring(10238)), "won", "a wicked ring"); eq(needs(Data.ring(10239)), "won", "the last of them")
    eq(needs(Data.ring(3502)), "", "Кольцо признания")
    eq(needs(Data.ring(10213)), "", "a silent one")
    eq(needs(Data.gear(1010)), "base ", "Драконья догма")
    eq(needs(Data.gear(1100)), "", "Костолом")
    eq(needs(Data.food(3)), "health", "Гнилое яблоко, for its poison")
    eq(needs(Data.food(2)), "clock", "Спелое яблоко, for its time")
    eq(needs(nil), "", "none")
end)

test("rows whose numbers are missing or 0 are left out", function()
    I18n.set("ru")
    local function shown(id, raw) return Fixture.text(Model.panel(Data.ring(id) or Data.augment(id), raw)) end
    eq(shown(3507, ring_raw({ v1 = 100, v2 = 0, v3 = 5 })),
        "Макс. здоровье: +100 | Макс. переносимый вес: +5 кг", "Кольцо победы without stamina")
    eq(shown("Job05_00", nil), "nil", "nothing read: no panel")
    eq(shown("Job05_00", { v1 = 0 / 0 }), "nil", "NaN is no number")
    eq(shown(10201, ring_raw()), "nil", "a bane ring whose table could not be read")
    eq(shown(10227, ring_raw({ efficacy = { rate = 25 } })), "Урон: +25% | Барбатос, Сатанакия, низшие демоны",
        "the rate by the game, its enemies by the mod")
    -- a row without numbers is always there, one that belongs to another only with it
    eq(shown(3554, nil), "Урон любого удара: 1", "Кольцо насмешки")
    eq(shown(3543, ring_raw()), "nil", "Кольцо немилости: the distance not alone")
    eq(shown(10214, {}), "nil", "Кольцо храбрости with its table unread")
    eq(shown(10216, ring_raw()), "nil", "Кольцо безмятежности: when it holds not without what it does")
    eq(shown(10217, ring_raw({ v1 = 0 })), "nil", "Кольцо монолога: the same")
    -- one enemy in a hundred for each whole point of the game's number, and no row for less than one
    eq(shown("Job08_02", { v1 = 0.9 }), "nil", "less than one enemy in a hundred")
    for v1, says in pairs({ [1.2] = "≈ с 1 врага из 100", [2.5] = "≈ с 2 врагов из 100",
        [5] = "≈ с 5 врагов из 100", [21] = "≈ с 21 врага из 100" }) do
        eq(shown("Job08_02", { v1 = v1 }), "Дополнительная добыча: " .. says, "Рог изобилия, " .. v1)
    end
    I18n.set("en")
    eq(shown("Job08_02", { v1 = 1.2 }), "Extra Loot: ≈ 1 in 100 enemies", "en")
    eq(shown("Job08_02", { v1 = 2.5 }), "Extra Loot: ≈ 2 in 100 enemies", "en, two")
    I18n.set("ru")
    -- the distance is a part of the share's name, and the share stands without it
    eq(shown("Job10_05", { v1 = 8, v2 = 0.3 }), "Доля для пешек ближе 8 м: 30%", "Щедрость: the game's distance")
    eq(shown("Job10_05", { v2 = 0.3 }), "Доля для пешек: 30%", "its distance unread")
    eq(shown("Job10_05", { v1 = 10 }), "nil", "its share unread")
    -- a curve's top when its steps cannot be read, never beside them
    eq(shown(3538, ring_raw({ curve = { top = 20 } })), "Сила с лёгкой поклажей: до +20%", "Кольцо атлетичности")
    eq(shown(3548, ring_raw({ curve = { top = 30, steps = {} } })), "Сила лука вблизи: до +30%", "Кольцо близости")
    -- the vocation unknown: the chance it is a share of
    eq(shown(10231, ring_raw({ pickpocket = { base = 1.5 } })), "Базовый шанс реликвии: 1,5%", "Кольцо ограбления")
    eq(shown(10231, ring_raw({ pickpocket = { base = 1.5, factor = 0.9 } })), "Шанс реликвии за удар: 1,35%", "Archer")
    -- food: a table that could not be read leaves its row out, never half of it
    local function food(id, raw) return Fixture.text(Model.panel(Data.food(id), raw)) end
    eq(food(361, { boost = { attack = 35, seconds = 60 }, after = { recovery = -30, seconds = 300 } }), "nil",
        "no defence")
    eq(food(361, { boost = { attack = 35, defence = 35, seconds = 60 } }), "nil", "nothing after")
    -- one number for the attack and the defence only while the two are one
    eq(food(350, { boost = { attack = 15, defence = 15, seconds = 180 } }), "Атака и защита: +15%, 3 мин", "equal")
    eq(food(350, { boost = { attack = 15, defence = 20, seconds = 180 } }), "nil", "unlike")
    eq(food(350, { boost = { attack = 15, defence = 15 } }), "nil", "its length unread")
    eq(food(25, { health = 110 }), "Здоровье: +110", "what it turns into and its meal unread")
    eq(food(70, { full = { max_health = 1 } }), "nil", "it says both: not with one of them")
    eq(food(1, nil), "nil", "nothing read")
    -- Везение unread: said so, in one line of words
    local none = Model.panel(Data.augment("Job10_03"), {})
    eq(#none.rows, 1, "one row")
    eq(none.rows[1].text, "числа в игре не нашлось", "Везение unread")
    I18n.set("en")
    eq(Model.panel(Data.augment("Job10_03"), nil).rows[1].text, "no number found in the game", "en")
    I18n.set("ru")
end)

-- The whole sentences ---------------------------------------------------------------------------------------------

test("RINGS.md says of every augment, ring, weapon, armour, food and potion what the data says", function()
    I18n.set("en")
    -- the rows of its tables: the English name -> what it gives
    local file = assert(io.open("RINGS.md", "rb"))
    local by_name, count = {}, 0
    for line in file:lines() do
        local name, says = line:gsub("\r$", ""):match("^| ([^|]+) | [^|]+ | ([^|]+) |$")
        if name and name ~= "English name" then
            by_name[name], count = says, count + 1
        end
    end
    file:close()
    eq(count, #Fixture.LIST, "a row each")
    for _, item in ipairs(Fixture.LIST) do
        local lines, entry = {}, Fixture.entry(item)
        for i, l in ipairs(Model.sentences(entry, item.raw()) or {}) do lines[i] = l.text end
        local text = entry.silent and "no number (the mod shows nothing)" or table.concat(lines, "<br>")
        local says = by_name[item.name]
        eq(type(says), "string", "in RINGS.md: " .. item.name)
        -- of these two a line for each vocation, one of them the fixture's
        local job = entry == Data.ring(10231) and "Mystic Spearhand" or entry == Data.ring(10232) and "Fighter"
        if job then
            eq(says:match(job .. ": (.-)<br>"), text, item.name)
        else
            eq(says, text, item.name)
        end
    end
    I18n.set("ru")
end)

test("RINGS.md says of the twelve meals what the game's tables say, usual and with an Orienteer", function()
    local names, kinds = {}, { [27] = 0, [30] = 1, [41] = 2, [25] = 3, [28] = 4, [26] = 5, [29] = 6, [114] = 7,
        [729] = 8, [730] = 9, [731] = 10, [631] = 11 }
    for id, kind in pairs(kinds) do names[Fixture.of(id).name] = kind end
    local function row_of(list, kind)
        for _, row in ipairs(list) do
            if row.Type == kind then return row end
        end
    end
    local function cell(sign, usual, more)
        if more == 0 then return "—" end
        return (usual == 0 and "—" or string.format("%s%d%%", sign, usual)) .. string.format(" (%s%d%%)", sign, more)
    end
    local count = 0
    for line in io.lines("RINGS.md") do
        local name, both, stamina, health = line:gsub("\r$", "")
            :match("^| ([^|]+) | [^|]+ | ([^|]+) | ([^|]+) | ([^|]+) |$")
        if names[name] then
            count = count + 1
            local usual = row_of(Tables.BUFFS.CampParams, names[name])
            local more = row_of(Tables.BUFFS.SpecialCampParams, names[name])
            eq(usual.AttackFactor, usual.DefenceFactor, "one number for both")
            eq(more.AttackFactor, more.DefenceFactor, "with an Orienteer too")
            eq(both, cell("+", usual.AttackFactor, more.AttackFactor), name .. ": attack and defense")
            eq(stamina, cell("-", usual.StaminaFactor, more.StaminaFactor), name .. ": stamina")
            eq(health, cell("-", usual.MaxHpDamageFactor, more.MaxHpDamageFactor), name .. ": max health")
            eq(usual.ColdResistFactor + more.ColdResistFactor, 60, name .. ": +30 cold resistance")
        end
    end
    eq(count, 12, "a row each"); eq(Tables.BUFFS.CampSec, 1440, "24 minutes")
end)

test("conversions", function()
    I18n.set("ru")
    local function conv(as, value)
        local e = { lines = { { mark = "plain", ru = "{1}", en = "{1}", nums = { { src = "v1", as = as } } } } }
        local lines = Model.sentences(e, { v1 = value })
        return lines and lines[1].text
    end
    eq(conv("mult", 0.85), "-15%", "mult 0.85")
    eq(conv("mult", 1.1), "+10%", "mult 1.1")
    eq(conv("mult", 0.66), "-34%", "mult 0.66")
    eq(conv("mult", 0.8), "-20%", "mult 0.8")
    eq(conv("mult", 2), "+100%", "mult 2")
    eq(conv("add", 0.05), "+5%", "add 0.05")
    eq(conv("add", 0.1), "+10%", "add 0.1")
    eq(conv("add", 1), "+100%", "add 1")
    eq(conv("share", 0.3), "30%", "share 0.3: a share, no sign")
    eq(conv("share", 0.05), "5%", "share 0.05")
    eq(conv("share", 1), "100%", "share 1")
    eq(conv("share", 0.125), "12,5%", "share with decimals")
    eq(conv("in_hundred", 1.2), "≈ с 1 врага из 100", "in_hundred: without its fraction")
    eq(conv("in_hundred", 0.9), nil, "in_hundred: nothing left")
    eq(conv("num", 200), "200", "num")
    eq(conv("num", 1234.4), "1 234", "num groups and rounds")
    eq(conv("signed", 200), "+200", "signed")
    eq(conv("signed", -5), "-5", "signed minus")
    eq(conv("signed", 0.3), "+0,3", "signed keeps decimals")
    eq(conv("dec", 1.5), "1,5", "dec")
    eq(conv("pct", 30), "30%", "pct: a percent number")
    eq(conv("pct", 1.5), "1,5%", "pct with decimals")
    eq(conv("signed_pct", 30), "+30%", "signed_pct")
    eq(conv("signed_pct", -20), "-20%", "signed_pct minus")
    eq(conv("times", 400), "×5", "times: what adding a percent makes it")
    eq(conv("times", 50), "×1,5", "times with decimals")
    I18n.set("en")
    eq(conv("pct", 1.5), "1.5%", "en decimal mark")
    eq(conv("signed", 0.3), "+0.3", "en signed")
    eq(conv("frames_length", 54000), "15 min", "frames as a length of time")
    I18n.set("ru")
    eq(I18n.dec(1.5), "1,5", "dec ru")
    eq(I18n.dec(62.7), "62,7", "62.7")
    eq(I18n.dec(3), "3", "a whole number")
    eq(I18n.dec(nil), "", "nil")
    I18n.set("en")
    eq(I18n.dec(1.5), "1.5", "dec en")
    I18n.set("ru")
end)

test("optional parts of a line", function()
    I18n.set("ru")
    local e = { lines = { { mark = "plain", ru = "{1}[ и {2}]", en = "{1}[ and {2}]",
                            nums = { { src = "v1", as = "num" }, { src = "v2", as = "num" } } } } }
    eq(Model.sentences(e, { v1 = 1, v2 = 2 })[1].text, "1 и 2", "kept")
    eq(Model.sentences(e, { v1 = 1, v2 = 0 })[1].text, "1", "a 0 drops the part")
    eq(Model.sentences(e, { v1 = 1 })[1].text, "1", "a missing number drops the part")
    eq(Model.sentences(e, { v2 = 2 }), nil, "the line's own number missing")
end)

test("the language: the current one, else English", function()
    local e = { lines = { { mark = "plain", en = "{1} only English", nums = { { src = "v1", as = "num" } } } } }
    I18n.set("ru")
    eq(Model.sentences(e, { v1 = 3 })[1].text, "3 only English", "no ru text: en")
    I18n.set("de")
    eq(Model.sentences(Data.augment("Job05_00"), { v1 = 200 })[1].text, "+200 max health", "an unknown language is English")
    I18n.set("ru")
end)

test("a sentence's marks, its fallback, what follows it, and the none line", function()
    I18n.set("ru")
    local e = { lines = {
        { mark = "plain", ru = "А {1}", en = "A {1}", nums = { { src = "v1", as = "num" } } },
        { mark = "approx", ru = "Б {1}", en = "B {1}", nums = { { src = "v2", as = "num" } }, fallback = true },
        { mark = "guess", ru = "В", en = "C", nums = {}, follows = true },
    } }
    eq(said(e, { v1 = 1, v2 = 2 }), "plain:А 1 | guess:? В", "the first line written: no fallback")
    eq(said(e, { v2 = 2 }), "approx:≈ Б 2 | guess:? В", "the first dropped: the fallback")
    eq(said(e, {}), "nil", "neither, and what follows them not alone")
    e.or_none = true
    eq(said(e, {}), "none:числа в игре не нашлось", "or_none: the none line")
    eq(said(e, { v1 = 1 }), "plain:А 1 | guess:? В", "a line written: no none line")
    -- a line whose shown number is missing while another is there is not written half
    local half = { lines = { { mark = "plain", ru = "{1} и {2}", en = "{1} and {2}",
                               nums = { { src = "v1", as = "num" }, { src = "v2", as = "num" } } } } }
    eq(said(half, { v1 = 5 }), "nil", "v2 missing")
    eq(said(half, { v1 = 5, v2 = 0 }), "plain:5 и 0", "a 0 next to a number is written")
end)

test("the lines read from the game's code and tables", function()
    local function audacity(cool_dodge) return { always = { per_sec = 120, cool = 1.0, cool_dodge = cool_dodge } } end
    local function drop(rate_up, count_up, wins)
        return { drop = { rate_up = rate_up, count_up = count_up, wins = wins } }
    end
    local function pickpocket(factor) return { pickpocket = { base = 1.5, factor = factor } } end
    local FREE = { ru = "plain:в бою навыки оружия и блоки не тратят выносливость",
                   en = "plain:in battle weapon skills and blocks cost no stamina" }
    local cases = {
        -- a share of a base stat, with where the game shows that one
        { "Job01_01", { v1 = 45, v2 = 30 }, "+45 и +30% от базовой защиты (число в скобках на экране статуса)",
            "+45 and +30% of the base defense (the number in brackets on the status screen)" },
        { "Job07_02", { v1 = 0, v2 = 5 }, "+5% от базовой силы днём (число в скобках на экране статуса)"
                .. " | plain:+5% от базовой магии ночью (число в скобках на экране статуса)",
            "+5% of the base strength by day (the number in brackets on the status screen)"
                .. " | plain:+5% of the base magick at night (the number in brackets on the status screen)" },
        { 10218, { v1 = 20 }, "без пешек: +20% от базовой силы (число в скобках на экране статуса)",
            "without pawns: +20% of the base strength (the number in brackets on the status screen)" },
        -- a curve by its steps, by its top when they cannot be read
        { 3538, { curve = { top = 20, steps = { { y = 20, to = 7.5 }, { y = 10, to = 20 } } } },
            "+20% от базовой силы при поклаже до 7,5 кг, +10% — до 20 кг",
            "+20% of the base strength with a load of up to 7.5 kg, +10% up to 20 kg" },
        { 3548, { curve = { top = 30, steps = { { y = 30, to = 5 }, { y = 20, to = 10 } } } },
            "+30% к силе выстрела из лука на расстоянии до 5 м от цели, +20% — до 10 м",
            "+30% bow attack strength within 5 m of the target, +20% within 10 m" },
        { 3548, { curve = { top = 30 } }, "до +30% к силе выстрела из лука вблизи цели",
            "up to +30% bow attack strength close to the target" },
        { 10231, { pickpocket = { base = 1.5 } },
            "базовый шанс 1,5% забрать реликвию обычной атакой, у призваний он разный",
            nil },
        { "Job10_03", { additional = { cash = 35, meat = 12.5, cash_min = 50, cash_max = 2500 } },
            "35% шанс получить дополнительное золото из сундуков и тому подобного: от 50 до 2 500"
                .. " | plain:12,5% шанс получить мясо с определённых чудовищ и животных",
            "35% chance of extra gold from chests and the like: 50 to 2 500"
                .. " | plain:12.5% chance of meat from certain monsters and animals" },
        { "Job03_04", { v1 = 0.1 }, "+10% к скорости восстановления выносливости", "+10% stamina recovery speed" },
        { "Job06_01", { v1 = 75, v2 = 90 },
            "ноша портится со скоростью 75% от обычной | plain:голова медузы — 90% от обычной",
            "carried items spoil at 75% of the normal speed | plain:a Medusa head spoils at 90%" },
        -- the whole part of 1.2, in percentage points
        { "Job08_02", { v1 = 1.2 }, "+1 процентный пункт к шансу добычи с мелких врагов",
            "+1 percentage point of loot chance from smaller enemies" },
        { "Job08_02", { v1 = 2 }, "+2 процентных пункта к шансу добычи с мелких врагов",
            "+2 percentage points of loot chance from smaller enemies" },
        { "Job08_02", { v1 = 5.9 }, "+5 процентных пунктов к шансу добычи с мелких врагов",
            "+5 percentage points of loot chance from smaller enemies" },
        -- its own 1.5 is not shown: the code does not use it
        { "Job09_00", { v1 = 1.5 }, "сигнал о ближайшем редком предмете с 60 м, чаще с 30, 15 и 4 м",
            "signals the nearest rare item from 60 m, faster from 30, 15 and 4 m" },
        { "Job10_04", { v1 = 0.4 }, "рядом с гончей: -60% выносливости на рывок, а вне боя и на прыжок с рывка",
            "with a hound nearby: -60% stamina cost of dashing, and of jumps out of a dash when not in battle" },
        { 3533, { v1 = 15 }, "+15% к скорости чтения заклинаний", "+15% spell casting speed" },
        { 3534, { v1 = 25, v2 = 20 }, "+25% к скорости чтения заклинаний | plain:-20% макс. здоровья",
            "+25% spell casting speed | plain:-20% max health" },
        { 3537, { v1 = 15, v2 = 10 }, "+15% ко всей атаке, физической и магической, на 10 с после парирования",
            "+15% to all your attack, physical and magick, for 10 s after a deflect" },
        { 3539, { v1 = 25, v2 = 3 }, "при здоровье не выше 25%: восстанавливает 3% макс. здоровья в секунду",
            "at 25% health or less: heals 3% of max health per second" },
        { 3543, { v1 = 1 }, "в бою до +8 внимания от врагов в радиусе 20 м каждые 1 с",
            "in battle, up to +8 attention from enemies within 20 m every 1 s" },
        { 3549, { v1 = 25, v2 = 25 }, "-25% получаемого урона спереди | plain:+25% получаемого урона сзади",
            "-25% damage taken from the front | plain:+25% damage taken from behind" },
        { 3551, { v1 = 50, v2 = 20 }, "+50% ко всей защите пешки на 20 с после того, как вы её воскресили",
            "+50% to all of a pawn's defense for 20 s after you revive it" },
        { 3554, {}, "любой ваш удар наносит ровно 1 урона", "every hit you land deals exactly 1 damage" },
        { 10204, { v1 = 30, v2 = 5, v3 = 180 },
            "при здоровье не выше 30%: удар врага не наносит урона, потом 5 с неуязвимости"
                .. " | plain:перезарядка 180 с после этого",
            "at 30% health or less: an enemy's hit deals no damage, then enemies can't hurt you for 5 s"
                .. " | plain:cooldown 180 s after that" },
        -- 240 frames, 65 % of the speed left
        { 10207, { v1 = 10, v2 = 240, v3 = 65 },
            "10% шанс при дробящем ударе по вам: враг замедлен на 35%, 4 с",
            "10% chance when you are hit with a strike attack: the attacker is 35% slower for 4 s" },
        { 10208, { v1 = 50, v2 = 100 }, "-50% базовой макс. выносливости | plain:+100% базового макс. здоровья",
            "-50% base max stamina | plain:+100% base max health" },
        { 10211, { v1 = 20 }, "20% шанс на кроликов при сборе вне боя под открытым небом",
            "20% chance of rabbits when you gather outdoors, out of battle" },
        { 10212, {}, "с кольцом наёмника на пешке: основная пешка воскресает сразу, наёмная — вдвое быстрее",
            "with the Ring of Myrmidon on the pawn: your main pawn is revived at once, a support pawn twice as fast" },
        { 10240, {}, "с кольцом хозяина на вас: основная пешка воскресает сразу, наёмная — вдвое быстрее",
            "with the Ring of Master on you: your main pawn is revived at once, a support pawn twice as fast" },
        { 10214, audacity(0.3), "в бою -120 здоровья в секунду, пока нет попаданий по врагам | plain:попадание "
                .. "останавливает потерю на 1 с, во время Ложного манёвра — на 0,3 с | " .. FREE.ru,
            "-120 health per second in battle while you land no hits | plain:a hit stops the drain for 1 s, "
                .. "0.3 s during Formless Feint | " .. FREE.en },
        { 10214, audacity(nil), "в бою -120 здоровья в секунду, пока нет попаданий по врагам | plain:попадание "
                .. "останавливает потерю на 1 с | " .. FREE.ru,
            "-120 health per second in battle while you land no hits | plain:a hit stops the drain for 1 s | "
                .. FREE.en },
        { 10216, { v1 = 20 }, "без пешек: +20% к скорости восстановления выносливости после полного истощения",
            "without pawns: +20% stamina recovery speed after you run out of it" },
        { 10217, { v1 = 20 }, "без пешек: +20% к скорости чтения заклинаний",
            "without pawns: +20% spell casting speed" },
        -- a 5 % chance beside 95 of other loot: 5.4 of 100.4, then 10 of 105; nothing is said of what a ring does not
        -- give (Кольцо бескорыстия has only the rate)
        { 10223, drop(8, 0, nil), "редкие материалы падают чаще: шанс 5% станет 5,4%",
            "rare materials drop more often: a 5% chance becomes 5.4%" },
        -- a wicked ring turns into the next one, the last into none
        { 10234, drop(12, 0, 3), "редкие материалы падают чаще: шанс 5% станет 5,6%"
                .. " | plain:чтобы превратилось в кольцо нечестивой выгоды: 3 победы над Сатанакией с этим кольцом",
            "rare materials drop more often: a 5% chance becomes 5.6%"
                .. " | plain:becomes the Ring of Wicked Fare after 3 wins over Satanachia with it on" },
        { 10237, drop(35, 0, 50), "редкие материалы падают чаще: шанс 5% станет 6,6%"
                .. " | plain:чтобы превратилось в кольцо нечестивой жадности: 50 побед над Сатанакией с этим кольцом",
            "rare materials drop more often: a 5% chance becomes 6.6%"
                .. " | plain:becomes the Ring of Wicked Glut after 50 wins over Satanachia with it on" },
        { 10238, drop(50, 0, nil), "редкие материалы падают чаще: шанс 5% станет 7,3%",
            "rare materials drop more often: a 5% chance becomes 7.3%" },
        { 10239, drop(100, 5, nil), "редкие материалы падают чаще: шанс 5% станет 9,5%"
                .. " | plain:ещё попыток добычи с врага, оставившего хоть что-то: 5",
            "rare materials drop more often: a 5% chance becomes 9.5%"
                .. " | plain:extra loot rolls per enemy that leaves any: 5" },
        { 10228, { v1 = 7, v2 = 5 }, "прыжок по ветру: до +7% скорости | plain:бросок по ветру: до +5% скорости и силы",
            "jumping with the wind: up to +7% speed | plain:throwing with the wind: up to +5% speed and power" },
        { 10229, { v1 = 5 }, "смертельный удар врага: остаётся 1 здоровья, 5 с по вам не попадают, кольцо ломается",
            "an enemy's fatal blow: 1 health is left, nothing hits you for 5 s, the ring breaks" },
        { 10230, {}, "ступень веса -1, даже при перегрузе", "Weight Carried status -1, even when overburdened" },
        -- the base chance times the vocation's factor: Thief ×0.4, Archer ×0.9
        { 10231, pickpocket(0.4), "0,6% шанс забрать реликвию каждой обычной атакой, один раз с врага",
            "0.6% chance per standard attack hit to take spoils, once per enemy" },
        { 10231, pickpocket(0.9), "1,35% шанс забрать реликвию каждой обычной атакой, один раз с врага",
            "1.35% chance per standard attack hit to take spoils, once per enemy" },
        { 10232, { rejuv = { factor = 20, cap = 150 } },
            "выносливость за попадание обычной атакой: сила приёма × 20, не больше 150 за серию ударов, стрелу или "
                .. "заклинание",
            "stamina per standard attack hit: the move's power × 20, at most 150 per melee combo, arrow or spell" },
        -- the enemies in the words of the row
        { 10227, { efficacy = { rate = 20 } }, "+20% урона по врагам: Барбатос, Сатанакия, низшие демоны",
            "+20% damage to: Barbatos, Satanachia, Lesser Demons" },
        { 3518, { fields = { PoisonResist = 100 } }, "+100% устойчивости к отравлению", "+100% blighted resistance" },
        -- food
        { 3, { health = 40, poison = { rate = 0.015, every = 180, longest = 54000 } },
            "+40 здоровья | plain:отравляет: -1,5% полного макс. здоровья каждые 3 с, до 15 мин",
            "+40 health | plain:poisons: -1.5% of the full max health every 3 s, up to 15 min" },
        { 3, { poison = { rate = 0.015, every = 180 } }, "отравляет: -1,5% полного макс. здоровья каждые 3 с",
            "poisons: -1.5% of the full max health every 3 s" },
        -- weapons and armour
        { 1010, { v1 = 5, v2 = 100 },
            "каждый удар по живому врагу: +5% от базовой силы (число в скобках на экране статуса)"
                .. " | plain:не больше +100% за серию; любой полученный урон её обрывает",
            "each hit on a living enemy: +5% of the base strength (the number in brackets on the status screen)"
                .. " | plain:at most +100% in one run of hits; any damage you take ends the run" },
        { 1207, { health = { add = 300, to = 25 } },
            "при здоровье не выше 25%: +300% от базовой силы (число в скобках на экране статуса)",
            "at 25% health or less: +300% of the base strength (the number in brackets on the status screen)" },
        { 1610, { health = { add = 50, from = 90 } },
            "при здоровье от 90%: +50% от базовой магии (число в скобках на экране статуса)",
            "at 90% health or more: +50% of the base magick (the number in brackets on the status screen)" },
        { 1804, { v1 = 300, v2 = 400 }, "+300% опыта за врагов, которых победил сам владелец"
                .. " | plain:расход выносливости ×5, кроме бега, лазания, ноши и натянутого лука",
            "+300% experience from enemies the wielder defeats"
                .. " | plain:stamina cost ×5, except for running, climbing, carrying and a drawn bow" },
        { 1906, { v1 = 150, v2 = 1.5 }, "+150 здоровья в секунду, если стоять на месте | plain:+150% получаемого урона",
            "+150 health per second while you stand still | plain:+150% damage taken" },
        { 2103, Fixture.of(2103).raw(), "удар даёт 100 золота с шансом 15%, 1 000 с шансом 2%, 50 000 с шансом 0,1%"
                .. " | plain:после 3 000 золота с одного врага: по 10 за раз",
            "a hit gives 100 gold with a 15% chance, 1 000 with 2%, 50 000 with 0.1%"
                .. " | plain:after 3 000 gold from one enemy: 10 at a time" },
        { 2210, { v1 = 200, v2 = 0 }, "блок окаменяющего удара: +200 к накоплению окаменения у атакующего",
            "blocking a petrifying hit: +200 petrification buildup on the attacker" },
        { 1413, { glow = { range = 20 } }, "светятся в 20 м от сокровища, чем ближе, тем чаще",
            "glow within 20 m of treasure, faster the closer it is" },
        { 1301, { efficacy = { rate = 150 }, stun = 200 }, "+150% урона по циклопам"
                .. " | plain:удар добавляет 200 × коэффициент приёма к накоплению обморока у врага",
            "+150% damage to cyclopes"
                .. " | plain:a hit adds 200 × the move's factor to the enemy's unconscious buildup" },
        { 10410, { v1 = 200, aura = { rate = 10 } },
            "+200 к макс. здоровью | plain:-10% получаемого урона от врагов забытых обрядов",
            "+200 max health | plain:-10% damage taken from the enemies of the Lost Rites" },
        { 10400, { aura = { rate = 10 } }, "-10% получаемого урона от врагов забытых обрядов",
            "-10% damage taken from the enemies of the Lost Rites" },
    }
    for _, c in ipairs(cases) do
        local entry = type(c[1]) == "string" and Data.augment(c[1]) or Data.ring(c[1]) or Data.gear(c[1])
            or Data.food(c[1])
        for i, lang in ipairs({ "ru", "en" }) do
            I18n.set(lang)
            if c[2 + i] then eq(said(entry, ring_raw(c[2])), "plain:" .. c[2 + i], c[1] .. " " .. lang) end
        end
    end
    I18n.set("ru")
end)

T.finish()
