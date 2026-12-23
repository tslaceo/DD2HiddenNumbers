package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Data = require("DD2DamageMeter/hidden_stats_data")
local Model = require("DD2DamageMeter/hidden_stats_model")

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

local function aug(name, v1, v2) return Model.panel(Data.augment(name), { v1 = v1, v2 = v2 or 0 }) end

-- A ring's raw record (game/hidden_stats.lua's RingRaw); `o` adds or overrides fields.
local function ring_raw(o)
    local r = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = {} }
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end

local function texts(panel)
    if panel == nil then return "nil" end
    local out = {}
    for _, l in ipairs(panel.lines) do out[#out + 1] = l.mark .. ":" .. l.text end
    return table.concat(out, " | ")
end

local function ends_with(s, tail) return type(s) == "string" and s:sub(-#tail) == tail end
local function starts_with(s, head) return type(s) == "string" and s:sub(1, #head) == head end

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
end)

test("silent entries, and the none line of an entry whose numbers cannot be read", function()
    for _, e in ipairs({ Data.augment("Job10_02"), Data.ring(10213), Data.ring(3553), Data.ring(10226) }) do
        eq(e.silent, true, "silent")
        eq(e.lines, nil, "no lines")
    end
    -- Везение has its lines (read from its AdditionalItemParam), and the none line when they cannot be read
    local fortuity = Data.augment("Job10_03")
    eq(#fortuity.lines, 2, "its two lines")
    eq(fortuity.or_none, true, "the none line when no line can be written")
end)

-- The game's code, a developers' note, a field name, a check in game or both other mods settle every line, so none
-- has ≈ or ? and no panel ends with the legend.
test("every line is settled: plain", function()
    local function scan(label, e)
        for i, l in ipairs(e.lines or {}) do eq(l.mark, "plain", label .. " line " .. i) end
    end
    for _, name in ipairs(AUGMENTS) do scan(name, Data.augment(name)) end
    for _, id in ipairs(RINGS) do scan(tostring(id), Data.ring(id)) end
end)

-- Every line can be written: a known mark and conversion, sources the raw records have, the same places in both
-- languages, no mark of its own (the model adds it).
test("the data is well formed", function()
    local MARKS = { plain = true, approx = true, guess = true }
    local CONV = { num = true, signed = true, dec = true, pct = true, signed_pct = true, mult = true, add = true,
                   share = true, points = true, wins = true, rest = true, frames = true, rare = true, list = true }
    local BASES = { phys_defence = true, magic_defence = true, strength = true, magic = true }
    local RING_SRC = {
        v1 = true, v2 = true, v3 = true, ["efficacy.rate"] = true, ["efficacy.kinds"] = true,
        ["efficacy.unnamed"] = true, ["drop.rate_up"] = true, ["drop.count_up"] = true, ["drop.defeat"] = true,
        ["always.per_sec"] = true, ["always.cool"] = true, ["always.cool_dodge"] = true, ["pickpocket.base"] = true,
        ["pickpocket.factor"] = true, ["rejuv.factor"] = true, ["rejuv.cap"] = true, ["curve.top"] = true,
    }
    -- a curve's steps, up to the four game/hidden_stats.lua reads
    for n = 1, 4 do
        RING_SRC["curve.steps." .. n .. ".y"], RING_SRC["curve.steps." .. n .. ".to"] = true, true
    end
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
    local function check(label, e, ring)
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
                eq(starts_with(text, "≈") or starts_with(text, "?"), false, where .. " carries no mark")
                eq(text:find("≤", 1, true), nil, where .. " no ≤ (not checked in the game's font)")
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
                eq(CONV[num.as], true, where .. " conversion " .. tostring(num.as))
                if ring then
                    eq(RING_SRC[num.src] or (num.src or ""):match("^fields%.%u%a+$") ~= nil, true,
                        where .. " source " .. tostring(num.src))
                    eq(num.by == nil or RING_SRC[num.by], true, where .. " factor " .. tostring(num.by))
                else
                    eq(AUGMENT_SRC[num.src], true, where .. " source " .. tostring(num.src))
                end
            end
            if l.base ~= nil then
                eq(BASES[l.base], true, where .. " base")
                eq(type(l.base_pct), "string", where .. " base_pct")
                -- English says whose base it is before the stat
                eq(l.en:find("{whose}", 1, true) ~= nil, true, where .. " en has {whose}")
            else
                eq(l.en:find("{whose}", 1, true), nil, where .. " {whose} only with a base")
            end
            eq(l.ru:find("{whose}", 1, true), nil, where .. " ru says whose in the brackets")
            -- no_pawn only on a line with a base, and only true
            if l.no_pawn ~= nil then
                eq(l.no_pawn, true, where .. " no_pawn true")
                eq(l.base ~= nil, true, where .. " no_pawn with a base")
            end
            if l.total ~= nil then
                eq(l.total == "phys" or l.total == "magic", true, where .. " total")
                eq(l.base ~= nil or type(l.total_add) == "string", true, where .. " a bonus for the total")
            end
            -- fallback: only true, never on the first line (it stands in for the lines before it)
            if l.fallback ~= nil then
                eq(l.fallback, true, where .. " fallback true")
                eq(i > 1, true, where .. " fallback after a line")
            end
            -- a text without numbers beside others: only with the line it belongs to, never left alone
            eq(l.follows, #l.nums == 0 and i > 1 and true or nil, where .. " follows")
        end
        eq(e.or_none == nil or e.or_none == true, true, label .. " or_none true")
    end
    for _, name in ipairs(AUGMENTS) do check(name, Data.augment(name), false) end
    for _, id in ipairs(RINGS) do check(tostring(id), Data.ring(id), true) end
end)

test("the total lines are Стойкость's, Изгнание's and the defence rings', nothing else", function()
    local found = {}
    local function scan(label, e)
        for i, l in ipairs(e.lines or {}) do
            if l.total ~= nil then found[#found + 1] = label .. "/" .. i .. "=" .. l.total end
        end
    end
    for _, name in ipairs(AUGMENTS) do scan(name, Data.augment(name)) end
    for _, id in ipairs(RINGS) do scan(tostring(id), Data.ring(id)) end
    table.sort(found)
    eq(table.concat(found, " "), "3509/1=phys 3511/1=magic 8600/1=phys 8600/2=magic Job01_01/1=phys "
        .. "Job03_00/1=magic", "the lines with a total")
    eq(Data.ring(3509).lines[1].total_add, "fields.PhysicalDefence", "a ring adds its field")
    eq(Data.ring(8600).lines[2].total_add, "fields.MagicDefence", "8600's second")
    eq(Data.augment("Job01_01").lines[1].total_add, nil, "an augment adds its personal number")
end)

test("panel texts", function()
    I18n.set("ru")
    local p = aug("Job05_00", 200, 0)
    eq(p.lines[1].text, "+200 к макс. здоровью", "Жизненная сила")
    eq(p.lines[1].mark, "plain", "plain")
    eq(#p.lines, 1, "one line")
    eq(p.legend, false, "no legend")
    I18n.set("en")
    eq(aug("Job05_00", 200, 0).lines[1].text, "+200 max health", "Vitality in English")
    I18n.set("ru")
    local mettle = Model.panel(Data.augment("Job01_01"), { v1 = 45, v2 = 30 }, { who = "player", phys_defence = 380 })
    eq(mettle.lines[1].text, "+45 и +30% от базовой защиты (у тебя 380) — сейчас +159", "Стойкость, the player")
    eq(mettle.legend, false, "Стойкость is plain")
    local pawn = Model.panel(Data.augment("Job01_01"), { v1 = 45, v2 = 30 }, { who = "pawn", phys_defence = 380 })
    eq(ends_with(pawn.lines[1].text, "(у пешки 380) — сейчас +159"), true, "the pawn: " .. pawn.lines[1].text)
    local nobase = Model.panel(Data.augment("Job01_01"), { v1 = 45, v2 = 30 }, nil)
    eq(ends_with(nobase.lines[1].text, "от базовой защиты (число в скобках на экране статуса)"), true,
        "no base: " .. nobase.lines[1].text)
    -- Засада: both other mods read +10 %
    local ambush = aug("Job02_00", 0.1, 0)
    eq(texts(ambush), "plain:+10% урона по врагам не в боевой стойке", "Засада")
    eq(ambush.legend, false, "no legend")
    local exaltation = aug("Job03_04", 0.1, 0)
    eq(texts(exaltation), "plain:+10% к скорости восстановления выносливости", "Возвышение")
    eq(exaltation.legend, false, "no legend")
    local none = Model.panel(Data.augment("Job10_03"), {})
    eq(#none.lines, 1, "one line")
    eq(none.lines[1].text, "числа в игре не нашлось", "Везение unread")
    eq(none.lines[1].mark, "none", "mark none")
    eq(none.legend, false, "no legend")
    eq(Model.panel(Data.ring(10213), {}), nil, "Кольцо возвращения (Rearrival): no panel")
    I18n.set("en")
    eq(Model.panel(Data.augment("Job10_03"), {}).lines[1].text, "no number found in the game", "none in English")
    I18n.set("ru")
end)

test("Щедрость (Job10_05): pawns get a share of the effect, not a bonus on it", function()
    I18n.set("ru")
    local bounty = aug("Job10_05", 10, 0.3)
    eq(texts(bounty), "plain:пешки в 10 м получают 30% эффекта лечащего предмета", "ru")
    eq(bounty.legend, false, "plain")
    -- the numbers stay the game's: the range from v1, the share from v2
    eq(aug("Job10_05", 15, 0.5).lines[1].text, "пешки в 15 м получают 50% эффекта лечащего предмета", "other numbers")
    I18n.set("en")
    eq(aug("Job10_05", 10, 0.3).lines[1].text, "pawns within 10 m get 30% of a restorative's effect", "en")
    I18n.set("ru")
end)

test("the personal number's words: the base in brackets, then what it gives now", function()
    I18n.set("ru")
    local mettle = Data.augment("Job01_01")
    local raw = { v1 = 45, v2 = 30 }
    eq(texts(Model.panel(mettle, raw, { who = "player", phys_defence = 380 })),
        "plain:+45 и +30% от базовой защиты (у тебя 380) — сейчас +159", "Стойкость, the player")
    -- the personal number as before: 45 + 30 % × 375 = 157,5, whole
    eq(texts(Model.panel(mettle, raw, { who = "pawn", phys_defence = 375 })),
        "plain:+45 и +30% от базовой защиты (у пешки 375) — сейчас +158", "Стойкость, a pawn")
    eq(texts(Model.panel(mettle, raw, nil)),
        "plain:+45 и +30% от базовой защиты (число в скобках на экране статуса)", "no base")
    -- the base in brackets as the status screen shows it: floored, grouped as I18n.num groups
    local apo = Model.panel(Data.augment("Job03_00"), raw, { who = "player", magic_defence = 373.8 })
    eq(apo.lines[1].text, "+45 и +30% от базовой маг. защиты (у тебя 373) — сейчас +157",
        "Изгнание: 373,8 floored in brackets, 157,14 as a whole")
    eq(Model.panel(mettle, raw, { who = "player", phys_defence = 1234.9 }).lines[1].text,
        "+45 и +30% от базовой защиты (у тебя 1 234) — сейчас +415", "a base of four digits")
    -- Полярность: its flat part is 0 in the game, so no «+0 и»; plain since both other mods read it so
    local base = { who = "player", strength = 420, magic = 372.2 }
    local pol = Model.panel(Data.augment("Job07_02"), { v1 = 0, v2 = 5 }, base)
    eq(texts(pol), "plain:+5% от базовой силы днём (у тебя 420) — сейчас +21"
        .. " | plain:+5% от базовой магии ночью (у тебя 372) — сейчас +19", "day and night")
    eq(pol.legend, false, "no ≈ line")
    eq(texts(Model.panel(Data.augment("Job07_02"), { v1 = 0, v2 = 5 }, nil)),
        "plain:+5% от базовой силы днём (число в скобках на экране статуса)"
        .. " | plain:+5% от базовой магии ночью (число в скобках на экране статуса)", "Полярность, no base")
    -- its flat part v1 counts in the personal number, as Стойкость's and Изгнание's do, and is shown
    eq(Data.augment("Job07_02").lines[1].base_add, "v1", "day: base_add v1")
    eq(Data.augment("Job07_02").lines[2].base_add, "v1", "night: base_add v1")
    local flat = Model.panel(Data.augment("Job07_02"), { v1 = 10, v2 = 5 }, base)
    eq(flat.lines[1].text, "+10 и +5% от базовой силы днём (у тебя 420) — сейчас +31", "day: 10 + 5 % × 420")
    eq(flat.lines[2].text, "+10 и +5% от базовой магии ночью (у тебя 372) — сейчас +29", "night: 10 + 5 % × 372.2")
    -- Стойкость's flat part 0 is not written either
    eq(Model.panel(mettle, { v1 = 0, v2 = 30 }, { who = "player", phys_defence = 380 }).lines[1].text,
        "+30% от базовой защиты (у тебя 380) — сейчас +114", "no «+0 и» for Стойкость")
    -- a base without that stat, or of nobody known: the hint, never another stat's number
    local hint = "от базовой защиты (число в скобках на экране статуса)"
    local other = Model.panel(mettle, raw, { who = "player", magic_defence = 373.8 })
    eq(ends_with(other.lines[1].text, hint), true, "no phys_defence: " .. other.lines[1].text)
    local who = Model.panel(mettle, raw, { phys_defence = 380 })
    eq(ends_with(who.lines[1].text, hint), true, "no who: " .. who.lines[1].text)
    local nan = Model.panel(mettle, raw, { who = "pawn", phys_defence = 0 / 0 })
    eq(ends_with(nan.lines[1].text, hint), true, "NaN base: " .. nan.lines[1].text)
    I18n.set("en")
    eq(Model.panel(mettle, raw, { who = "player", phys_defence = 380 }).lines[1].text,
        "+45 and +30% of your base defense (380) — +159 now", "en player")
    eq(Model.panel(mettle, raw, { who = "pawn", phys_defence = 375 }).lines[1].text,
        "+45 and +30% of the pawn's base defense (375) — +158 now", "en pawn")
    eq(Model.panel(mettle, raw).lines[1].text,
        "+45 and +30% of the base defense (the number in brackets on the status screen)", "en no base")
    eq(Model.panel(Data.augment("Job03_00"), raw, { who = "player", magic_defence = 373.8 }).lines[1].text,
        "+45 and +30% of your base magick defense (373) — +157 now", "en Изгнание")
    eq(texts(Model.panel(Data.augment("Job07_02"), { v1 = 0, v2 = 5 }, base)),
        "plain:+5% of your base strength by day (420) — +21 now"
        .. " | plain:+5% of your base magick at night (372) — +19 now", "en Полярность")
    I18n.set("ru")
end)

-- The shown character's totals, whether the thing is on them and whose they are, as the wiring passes them;
-- `who` "player" unless given; the bases the player's, 380 and 373,8, and no multiplier.
local function on(phys, magic, who)
    return { phys = phys, magic = magic, phys_base = 380, magic_base = 373.8, phys_factor = 1, magic_factor = 1,
             equipped = true, who = who or "player" }
end
local function off(phys, magic, who)
    local total = on(phys, magic, who)
    total.equipped = false
    return total
end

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

test("the total line: under a defence line, the total before → after and the percent", function()
    I18n.set("ru")
    local mettle, raw, base = Data.augment("Job01_01"), { v1 = 45, v2 = 30 }, { who = "player", phys_defence = 380 }
    -- equipped: the status screen's 1645 has the 159 in it; then the damage taken
    local p = Model.panel(mettle, raw, base, on(1645, 1494.94))
    eq(texts(p), "plain:+45 и +30% от базовой защиты (у тебя 380) — сейчас +159 | plain:защита 1486 → 1645 (+11%)"
        .. " | plain:-10% физ. урона по тебе", "Стойкость equipped")
    -- not equipped: the 159 comes on top of the total
    eq(Model.panel(mettle, raw, base, off(1486, 1337.8)).lines[2].text, "защита 1486 → 1645 (+11%)",
        "Стойкость not equipped")
    -- Изгнание: magick defence, the totals floored as the status screen floors them (1494,94 shows as 1494)
    local apo = Model.panel(Data.augment("Job03_00"), raw, { who = "player", magic_defence = 373.8 },
        on(1645, 373.8 + 157.14 + 964))
    eq(apo.lines[2].text, "маг. защита 1337 → 1494 (+12%)", "Изгнание equipped")
    eq(Model.panel(Data.augment("Job03_00"), raw, { who = "pawn", magic_defence = 373.8 }, off(1645, 1337.8, "pawn"))
        .lines[2].text, "маг. защита 1337 → 1494 (+12%)", "Изгнание not equipped, a pawn's")
    -- a pawn's personal number is her own: 45 + 30 % × 375 = 157,5
    eq(Model.panel(mettle, raw, { who = "pawn", phys_defence = 375 }, on(1600.5, 1400, "pawn")).lines[2].text,
        "защита 1443 → 1600 (+11%)", "a pawn equipped")
    -- the rings: the ArmorParam's field is what they add
    local steel = Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } }), nil, off(1486, 1337))
    eq(texts(steel), "plain:+50 к физ. защите | plain:защита 1486 → 1536 (+3%) | plain:-3% физ. урона по тебе",
        "Кольцо стойкости not equipped")
    eq(Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } }), nil, on(1536, 1337)).lines[2]
        .text, "защита 1486 → 1536 (+3%)", "Кольцо стойкости equipped")
    eq(texts(Model.panel(Data.ring(3511), ring_raw({ fields = { MagicDefence = 50 } }), nil, on(1645, 1494.94))),
        "plain:+50 к маг. защите | plain:маг. защита 1444 → 1494 (+3%) | plain:-4% маг. урона по тебе",
        "Кольцо сохранения equipped")
    I18n.set("en")
    eq(Model.panel(mettle, raw, base, on(1645, 1494.94)).lines[2].text, "defense 1486 → 1645 (+11%)", "en")
    eq(Model.panel(Data.augment("Job03_00"), raw, { who = "player", magic_defence = 373.8 }, on(1645, 1494.94))
        .lines[2].text, "magick defense 1337 → 1494 (+12%)", "en magick")
    I18n.set("ru")
end)

test("the damage taken: under each total line, by the game's formula, for you or the pawn", function()
    I18n.set("ru")
    local mettle, raw = Data.augment("Job01_01"), { v1 = 45, v2 = 30 }
    local player, pawn = { who = "player", phys_defence = 380 }, { who = "pawn", phys_defence = 380 }
    -- Стойкость equipped, 1486 → 1645: 1396 / 1555 of the damage, 10,2 % less, whole and with its sign
    local p = Model.panel(mettle, raw, player, on(1645, 1494.94))
    eq(#p.lines, 3, "the line, its total, the damage")
    eq(p.lines[3].text, "-10% физ. урона по тебе", "the player")
    eq(p.lines[3].mark, "plain", "Стойкость's mark: plain")
    eq(p.legend, false, "nothing marked: no legend")
    eq(Model.panel(mettle, raw, pawn, on(1645, 1494.94, "pawn")).lines[3].text, "-10% физ. урона по пешке",
        "the pawn")
    -- not equipped: the same before and after
    eq(Model.panel(mettle, raw, player, off(1486, 0)).lines[3].text, "-10% физ. урона по тебе", "not equipped")
    -- the magick form: Изгнание, 1337,8 → 1494,94: 1250,9 / 1408,04, 11,2 % less
    local apo, mbase = Data.augment("Job03_00"), { who = "player", magic_defence = 373.8 }
    eq(Model.panel(apo, raw, mbase, on(1645, 1494.94)).lines[3].text, "-11% маг. урона по тебе", "magick")
    eq(Model.panel(apo, raw, { who = "pawn", magic_defence = 373.8 }, on(1645, 1494.94, "pawn")).lines[3].text,
        "-11% маг. урона по пешке", "magick, the pawn")
    I18n.set("en")
    eq(Model.panel(mettle, raw, player, on(1645, 1494.94)).lines[3].text, "-10% physical damage taken", "en")
    eq(Model.panel(mettle, raw, pawn, on(1645, 1494.94, "pawn")).lines[3].text,
        "-10% physical damage the pawn takes", "en pawn")
    eq(Model.panel(apo, raw, mbase, on(1645, 1494.94)).lines[3].text, "-11% magick damage taken", "en magick")
    eq(Model.panel(apo, raw, { who = "pawn", magic_defence = 373.8 }, on(1645, 1494.94, "pawn")).lines[3].text,
        "-11% magick damage the pawn takes", "en magick, the pawn")
    I18n.set("ru")
    -- no total line, no damage line
    eq(#Model.panel(mettle, raw, player, nil).lines, 1, "no totals")
    eq(Model.panel(mettle, raw, player, nil).legend, false, "no ≈ line: no legend")
    eq(#Model.panel(mettle, raw, player, { phys = 1645, equipped = nil, who = "player" }).lines, 1,
        "the equipped check unknown")
    -- whose unknown: the total line, no damage line (never guessed)
    local steel = Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } }), nil,
        { phys = 1486, equipped = false })
    eq(texts(steel), "plain:+50 к физ. защите | plain:защита 1486 → 1536 (+3%)", "whose unknown")
    eq(steel.legend, false, "no legend then")
end)

test("the damage taken goes by the base in the total and by the game's multiplier", function()
    I18n.set("ru")
    local e, raw = Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } })
    local function damage(change)
        local total = off(400, 400)
        for key, v in pairs(change) do total[key] = v end
        return Model.panel(e, raw, nil, total).lines[3]
    end
    -- the same 400 → 450: 310 / 360 with 380 of it base, 450 / 500 with 100, 500 / 550 with none
    eq(damage({}).text, "-14% физ. урона по тебе", "380 of it base")
    eq(damage({ phys_base = 100 }).text, "-10% физ. урона по тебе", "100 of it base")
    eq(damage({ phys_base = 0 }).text, "-9% физ. урона по тебе", "none of it base")
    -- 415 / 490
    eq(damage({ phys_factor = 1.5 }).text, "-15% физ. урона по тебе", "the multiplier")
    -- the magick ones are the other stat's
    eq(damage({ magic_base = 0, magic_factor = 3 }).text, "-14% физ. урона по тебе", "not by the magick ones")
    -- unknown: the total line stays, no damage line (never guessed)
    for _, key in ipairs({ "phys_base", "phys_factor" }) do
        eq(damage({ [key] = 0 / 0 }), nil, key .. " not a finite number")
        local total = off(400, 400)
        total[key] = nil
        eq(texts(Model.panel(e, raw, nil, total)), "plain:+50 к физ. защите | plain:защита 400 → 450 (+13%)",
            key .. " unknown")
    end
end)

test("Кольцо спокойствия (8600) has two total lines, each under its own line, each with its damage line", function()
    I18n.set("ru")
    local calm = ring_raw({ fields = { PhysicalDefence = 10, MagicDefence = 10 } })
    eq(texts(Model.panel(Data.ring(8600), calm, nil, on(1645, 1494.94))),
        "plain:+10 к физ. защите | plain:защита 1635 → 1645 (+0,6%) | plain:-0,6% физ. урона по тебе"
        .. " | plain:+10 к маг. защите | plain:маг. защита 1484 → 1494 (+0,7%) | plain:-0,7% маг. урона по тебе",
        "equipped")
    eq(texts(Model.panel(Data.ring(8600), calm, nil, off(1645, nil))),
        "plain:+10 к физ. защите | plain:защита 1645 → 1655 (+0,6%) | plain:-0,6% физ. урона по тебе"
        .. " | plain:+10 к маг. защите", "the magick total unread: its line only")
    I18n.set("ru")
end)

test("a percent below 1 on the total and damage lines has a decimal: a small bonus on a big total is not 0", function()
    I18n.set("ru")
    -- Кольцо спокойствия's +10 on 2000: 0,5 % and 0,52 %, neither 0 nor 1
    local calm = ring_raw({ fields = { PhysicalDefence = 10, MagicDefence = 10 } })
    eq(texts(Model.panel(Data.ring(8600), calm, nil, on(2010, 2010))),
        "plain:+10 к физ. защите | plain:защита 2000 → 2010 (+0,5%) | plain:-0,5% физ. урона по тебе"
        .. " | plain:+10 к маг. защите | plain:маг. защита 2000 → 2010 (+0,5%) | plain:-0,5% маг. урона по тебе",
        "equipped")
    eq(texts(Model.panel(Data.ring(8600), calm, nil, off(2000, nil, "pawn"))),
        "plain:+10 к физ. защите | plain:защита 2000 → 2010 (+0,5%) | plain:-0,5% физ. урона по пешке"
        .. " | plain:+10 к маг. защите", "not equipped, the pawn")
    -- 0,97 % comes to 1,0: shown as 1, as a whole percent is
    local p = Model.panel(Data.ring(8600), calm, nil, off(1030, nil))
    eq(p.lines[2].text, "защита 1030 → 1040 (+1%)", "0,97 %: 1, not 1,0")
    eq(p.lines[3].text, "-1% физ. урона по тебе", "1,05 %: whole")
    -- each percent on its own: 0,89 % comes to 0,9, 0,96 % to 1
    p = Model.panel(Data.ring(8600), calm, nil, off(1121, nil))
    eq(p.lines[2].text, "защита 1121 → 1131 (+0,9%)", "0,89 %: 0,9")
    eq(p.lines[3].text, "-1% физ. урона по тебе", "0,96 %: 1, not 1,0")
    -- from 1 up, whole as before: 1,43 % is 1, 1,61 % is 2
    p = Model.panel(Data.ring(8600), calm, nil, off(700, nil))
    eq(p.lines[2].text, "защита 700 → 710 (+1%)", "1,43 %: whole")
    eq(p.lines[3].text, "-2% физ. урона по тебе", "1,61 %: whole")
    -- below a twentieth it is 0 as before, with no sign: +1 on 3000 is 0,033 % and 0,034 %; no damage line of 0
    eq(texts(Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 1 } }), nil, off(3000, nil))),
        "plain:+1 к физ. защите | plain:защита 3000 → 3001 (0%)", "0 on both")
    I18n.set("en")
    p = Model.panel(Data.ring(8600), calm, nil, on(2010, 2010))
    eq(p.lines[2].text, "defense 2000 → 2010 (+0.5%)", "en")
    eq(p.lines[3].text, "-0.5% physical damage taken", "en damage")
    eq(p.lines[5].text, "magick defense 2000 → 2010 (+0.5%)", "en magick")
    eq(p.lines[6].text, "-0.5% magick damage taken", "en magick damage")
    eq(Model.panel(Data.ring(8600), calm, nil, on(2010, 2010, "pawn")).lines[3].text,
        "-0.5% physical damage the pawn takes", "en pawn")
    p = Model.panel(Data.ring(8600), calm, nil, off(1030, nil))
    eq(p.lines[2].text, "defense 1030 → 1040 (+1%)", "en 0.97 %: 1, not 1.0")
    eq(p.lines[3].text, "-1% physical damage taken", "en 1.05 %: whole")
    I18n.set("ru")
end)

test("a bonus below 0 (no line in the data has one) is rounded the same way, by its size, with its sign", function()
    I18n.set("ru")
    local e = { lines = { { mark = "plain", ru = "{1} к физ. защите", en = "{1} defense",
                            nums = { { src = "fields.PhysicalDefence", as = "signed" } }, total = "phys",
                            total_add = "fields.PhysicalDefence" } } }
    local minus = ring_raw({ fields = { PhysicalDefence = -10 } })
    -- 2000 → 1990: −0,5 % and 0,53 % more: the damage taken goes up
    eq(texts(Model.panel(e, minus, nil, off(2000, nil))),
        "plain:-10 к физ. защите | plain:защита 2000 → 1990 (-0,5%) | plain:+0,5% физ. урона по тебе", "ru")
    -- 2000 → 1975: −1,25 % and 1,33 % more, from 1 up in size: whole
    eq(texts(Model.panel(e, ring_raw({ fields = { PhysicalDefence = -25 } }), nil, off(2000, nil))),
        "plain:-25 к физ. защите | plain:защита 2000 → 1975 (-1%) | plain:+1% физ. урона по тебе",
        "from 1 up: whole")
    I18n.set("en")
    eq(Model.panel(e, minus, nil, off(2000, nil)).lines[2].text, "defense 2000 → 1990 (-0.5%)", "en")
    eq(Model.panel(e, minus, nil, off(2000, nil)).lines[3].text, "+0.5% physical damage taken", "en damage")
    I18n.set("ru")
end)

test("no total line when anything it needs cannot be read; none for other lines", function()
    I18n.set("ru")
    local mettle, raw, base = Data.augment("Job01_01"), { v1 = 45, v2 = 30 }, { who = "player", phys_defence = 380 }
    local function count(total, b)
        if b == nil then b = base elseif b == false then b = nil end
        return #Model.panel(mettle, raw, b, total).lines
    end
    eq(count(nil), 1, "no totals")
    eq(count({ equipped = true, who = "player" }), 1, "no phys total")
    eq(count(on(0 / 0, 1494)), 1, "a NaN total")
    eq(count(on(math.huge, 1494)), 1, "an infinite total")
    eq(count(on("1645", 1494)), 1, "not a number")
    eq(count({ phys = 1645, magic = 1494, who = "player" }), 1, "the equipped check unknown")
    eq(count({ phys = 1645, magic = 1494, equipped = "yes", who = "player" }), 1, "the equipped check not a boolean")
    eq(count(on(1645, 1494), false), 1, "no base: no bonus")
    eq(count(on(1645, 1494), { who = "player", magic_defence = 373.8 }), 1, "the base lacks that stat")
    eq(count(on(1645, 1494), { phys_defence = 380 }), 1, "whose unknown")
    eq(count(on(159, 1494)), 1, "nothing left before it: no percent")
    eq(count(on(1645, 1494)), 3, "all there: the total line and the damage line")
    -- a ring whose field is missing has no line, so no total line
    eq(Model.panel(Data.ring(3509), ring_raw(), nil, on(1645, 1494)), nil, "3509 without its field")
    -- the lines without a total get none
    eq(texts(Model.panel(Data.augment("Job05_00"), { v1 = 200, v2 = 0 }, nil, on(1645, 1494))),
        "plain:+200 к макс. здоровью", "Жизненная сила")
    eq(#Model.panel(Data.augment("Job08_00"), { v1 = 30, v2 = 0 }, nil, on(1645, 1494)).lines, 1,
        "the pawns' defence augment")
    -- Кольцо сохранности: a % of the whole defence, no total under it (the bonus holds only without pawns)
    eq(texts(Model.panel(Data.ring(10221), ring_raw({ special = 47, v1 = 20 }), nil, on(1645, 1494))),
        "plain:без пешек: +20% ко всей защите, физической и магической", "Кольцо сохранности")
    I18n.set("ru")
end)

test("the total line and the damage line keep the mark of the line they follow", function()
    I18n.set("ru")
    local e = { lines = { { mark = "approx", ru = "{1} к физ. защите", en = "{1} defense",
                            nums = { { src = "fields.PhysicalDefence", as = "signed" } }, total = "phys",
                            total_add = "fields.PhysicalDefence" } } }
    local p = Model.panel(e, ring_raw({ fields = { PhysicalDefence = 50 } }), nil, off(1000, 900))
    eq(texts(p), "approx:≈ +50 к физ. защите | approx:≈ защита 1000 → 1050 (+5%) | approx:≈ -5% физ. урона по тебе",
        "≈ on all three")
    eq(p.legend, true, "legend")
    e.lines[1].mark = "guess"
    p = Model.panel(e, ring_raw({ fields = { PhysicalDefence = 50 } }), nil, off(1000, 900))
    eq(texts(p), "guess:? +50 к физ. защите | guess:? защита 1000 → 1050 (+5%) | guess:? -5% физ. урона по тебе",
        "? on all three")
    eq(p.legend, true, "legend")
    I18n.set("ru")
end)

-- A made-up defence line with this mark, its bonus 50 from the ring field PhysicalDefence; the total 1000 → 1050.
local function marked(mark, who)
    local e = { lines = { { mark = mark, ru = "{1} к физ. защите", en = "{1} defense",
                            nums = { { src = "fields.PhysicalDefence", as = "signed" } }, total = "phys",
                            total_add = "fields.PhysicalDefence" } } }
    return Model.panel(e, ring_raw({ fields = { PhysicalDefence = 50 } }), nil, off(1000, 900, who))
end

test("the damage line under a plain line: plain, no prefix and no legend of its own", function()
    I18n.set("ru")
    local p = marked("plain")
    eq(p.lines[3].text, "-5% физ. урона по тебе", "no prefix")
    eq(p.lines[3].mark, "plain", "plain")
    eq(p.legend, false, "nothing else marked: no legend")
    -- Кольцо стойкости, as the game has it
    local steel = Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } }), nil, off(1486, 1337))
    eq(steel.lines[3].text, "-3% физ. урона по тебе", "Кольцо стойкости")
    eq(steel.lines[3].mark, "plain", "Кольцо стойкости: plain")
    eq(steel.legend, false, "Кольцо стойкости: no legend")
    I18n.set("en")
    p = marked("plain")
    eq(p.lines[3].text, "-5% physical damage taken", "en")
    eq(p.lines[3].mark, "plain", "en plain")
    eq(p.legend, false, "en no legend")
    I18n.set("ru")
end)

test("the damage line under a ≈ line: ≈, approx", function()
    I18n.set("ru")
    local p = marked("approx")
    eq(p.lines[3].text, "≈ -5% физ. урона по тебе", "≈")
    eq(p.lines[3].mark, "approx", "approx")
    eq(p.legend, true, "the legend")
    I18n.set("en")
    eq(marked("approx").lines[3].text, "≈ -5% physical damage taken", "en")
    I18n.set("ru")
end)

test("the damage line under a ? line: ?, guess (a guessed bonus keeps its ? on what comes of it)", function()
    I18n.set("ru")
    local p = marked("guess")
    eq(p.lines[3].text, "? -5% физ. урона по тебе", "?")
    eq(p.lines[3].mark, "guess", "guess")
    eq(p.legend, true, "the legend")
    I18n.set("en")
    eq(marked("guess").lines[3].text, "? -5% physical damage taken", "en")
    I18n.set("ru")
end)

test("the pawn's damage line, in both languages, by each mark", function()
    I18n.set("ru")
    eq(marked("plain", "pawn").lines[3].text, "-5% физ. урона по пешке", "plain")
    eq(marked("approx", "pawn").lines[3].text, "≈ -5% физ. урона по пешке", "≈")
    eq(marked("guess", "pawn").lines[3].text, "? -5% физ. урона по пешке", "?")
    eq(marked("plain", "pawn").legend, false, "plain: no legend")
    -- Изгнание on the pawn: the magick form
    local apo = Model.panel(Data.augment("Job03_00"), { v1 = 45, v2 = 30 }, { who = "pawn", magic_defence = 373.8 },
        on(1645, 1494.94, "pawn"))
    eq(texts(apo), "plain:+45 и +30% от базовой маг. защиты (у пешки 373) — сейчас +157"
        .. " | plain:маг. защита 1337 → 1494 (+12%) | plain:-11% маг. урона по пешке", "Изгнание, the pawn")
    eq(apo.legend, false, "Изгнание: no legend")
    I18n.set("en")
    eq(marked("plain", "pawn").lines[3].text, "-5% physical damage the pawn takes", "en plain")
    eq(marked("approx", "pawn").lines[3].text, "≈ -5% physical damage the pawn takes", "en ≈")
    eq(marked("guess", "pawn").lines[3].text, "? -5% physical damage the pawn takes", "en ?")
    eq(Model.panel(Data.augment("Job03_00"), { v1 = 45, v2 = 30 }, { who = "pawn", magic_defence = 373.8 },
        on(1645, 1494.94, "pawn")).lines[3].text, "-11% magick damage the pawn takes", "en Изгнание, the pawn")
    I18n.set("ru")
end)

test("missing numbers drop lines", function()
    I18n.set("ru")
    eq(Model.panel(Data.augment("Job05_00"), nil), nil, "no raw")
    eq(Model.panel(Data.ring(3509), ring_raw()), nil, "a defence ring with no fields")
    eq(aug("Job05_00", 0, 0), nil, "all 0")
    eq(Model.panel(nil, { v1 = 1 }), nil, "no entry")
    eq(Model.panel(Data.augment("Job05_00"), {}), nil, "an empty raw")
    eq(Model.panel(Data.augment("Job05_00"), { v1 = 0 / 0, v2 = 0 }), nil, "NaN is no number")
    -- one line per effect: Кольцо победы with its stamina at 0 keeps the other two
    local triumph = Model.panel(Data.ring(3507), ring_raw({ special = 4, v1 = 100, v2 = 0, v3 = 5 }))
    eq(texts(triumph), "plain:+100 к макс. здоровью | plain:+5 кг к пределу веса", "3507 without stamina")
    -- Стаз without its second number keeps the first
    eq(#aug("Job06_01", 75, 0).lines, 1, "Стаз, v2 0")
    -- Ограбление without a vocation: its chance is the base times the vocation's factor, so the base is said alone
    eq(texts(Model.panel(Data.ring(10231), ring_raw({ special = 57, pickpocket = { base = 1.5 } }))),
        "plain:базовый шанс 1,5% забрать реликвию обычным ударом, у призваний он разный", "no factor")
    -- a line without places says all in its text: written whatever was read
    eq(texts(Model.panel(Data.ring(10230), nil)), "plain:ступень веса -1, даже при перегрузе", "Лёгкость, no raw")
    -- a bane ring whose table could not be read
    eq(Model.panel(Data.ring(10201), ring_raw()), nil, "no efficacy")
    -- a line whose shown number is missing while another is there is not written half
    local half = { lines = { { mark = "plain", ru = "{1} и {2}", en = "{1} and {2}",
                               nums = { { src = "v1", as = "num" }, { src = "v2", as = "num" } } } } }
    eq(Model.panel(half, { v1 = 5 }), nil, "v2 missing")
    eq(Model.panel(half, { v1 = 5, v2 = 0 }).lines[1].text, "5 и 0", "a 0 next to a number is written")
end)

test("conversions", function()
    I18n.set("ru")
    local function conv(as, value)
        local e = { lines = { { mark = "plain", ru = "{1}", en = "{1}", nums = { { src = "v1", as = as } } } } }
        local p = Model.panel(e, { v1 = value })
        return p and p.lines[1].text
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
    I18n.set("en")
    eq(conv("pct", 1.5), "1.5%", "en decimal mark")
    eq(conv("signed", 0.3), "+0.3", "en signed")
    local list = { lines = { { mark = "plain", ru = "{1}", en = "{1}", nums = { { src = "kinds", as = "list" } } } } }
    eq(Model.panel(list, { kinds = { "A", "B", "C" } }).lines[1].text, "A, B, C", "list")
    eq(Model.panel(list, { kinds = {} }), nil, "an empty list is a 0")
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
    eq(Model.panel(e, { v1 = 1, v2 = 2 }).lines[1].text, "1 и 2", "kept")
    eq(Model.panel(e, { v1 = 1, v2 = 0 }).lines[1].text, "1", "a 0 drops the part")
    eq(Model.panel(e, { v1 = 1 }).lines[1].text, "1", "a missing number drops the part")
    eq(Model.panel(e, { v2 = 2 }), nil, "the line's own number missing")
end)

test("the language: the current one, else English", function()
    local e = { lines = { { mark = "plain", en = "{1} only English", nums = { { src = "v1", as = "num" } } } } }
    I18n.set("ru")
    eq(Model.panel(e, { v1 = 3 }).lines[1].text, "3 only English", "no ru text: en")
    I18n.set("de")
    eq(aug("Job05_00", 200).lines[1].text, "+200 max health", "an unknown language is English")
    I18n.set("ru")
end)

test("the found-table rings with the numbers read on 2026-11-06", function()
    I18n.set("ru")
    local exo = Model.panel(Data.ring(10201), ring_raw({ efficacy = { rate = 60, kinds = { "Лич", "Вурдалак", "Смерть" },
                                                                       unnamed = 5 } }))
    eq(exo.lines[1].text, "+60% урона по врагам: Лич, Вурдалак, Смерть и ещё 5", "Экзорцизм")
    local dragons = Model.panel(Data.ring(10202), ring_raw({ efficacy = { rate = 50, unnamed = 3, kinds = {
        "Низший дракон", "Каратель", "Разоритель Священного сада", "Разоритель Агамена", "Губитель Вермунда",
        "Губитель островного лагеря" } } }))
    eq(dragons.lines[1].text, "+50% урона по врагам: Низший дракон, Каратель, Разоритель Священного сада, "
        .. "Разоритель Агамена, Губитель Вермунда, Губитель островного лагеря и ещё 3", "Драконья погибель")
    local demons = Model.panel(Data.ring(10227), ring_raw({ special = 53,
        efficacy = { rate = 20, kinds = { "Барбатос" }, unnamed = 1 } }))
    eq(demons.lines[1].text, "+20% урона по врагам: Барбатос и ещё 1", "Погибель демонов")
    local named = Model.panel(Data.ring(10227), ring_raw({ efficacy = { rate = 20, kinds = { "Барбатос" }, unnamed = 0 } }))
    eq(named.lines[1].text, "+20% урона по врагам: Барбатос", "no unnamed kinds: no «и ещё 0»")
    I18n.set("en")
    eq(Model.panel(Data.ring(10227), ring_raw({ efficacy = { rate = 20, kinds = { "Barbatos" }, unnamed = 1 } }))
        .lines[1].text, "+20% damage to: Barbatos and 1 more", "en")
    I18n.set("ru")
    local brawn = Model.panel(Data.ring(3538), ring_raw({ special = 15, curve = { top = 20 } }))
    eq(brawn.lines[1].text:find("20", 1, true) ~= nil, true, "Атлетичность: 20")
    local prox = Model.panel(Data.ring(3548), ring_raw({ special = 23, curve = { top = 30 } }))
    eq(prox.lines[1].text:find("30", 1, true) ~= nil, true, "Близость: 30")
end)

-- The curves' steps as evaluate gave them on 2026-11-07: x the carried weight (the party screen's number) for
-- Brawn, the distance to the target for Proximity, with no unit claimed (no source names one).
local BRAWN = { top = 20, steps = { { y = 20, to = 10 }, { y = 10, to = 20 } } }
local PROXIMITY = { top = 30, steps = { { y = 30, to = 5 }, { y = 20, to = 10 }, { y = 10, to = 15 } } }

test("Кольцо атлетичности and Кольцо близости (types 15, 23): each step of the curve, plain", function()
    I18n.set("ru")
    -- a base given: still no personal number (each step holds only at its own load)
    local base = { who = "player", strength = 420 }
    local brawn = Model.panel(Data.ring(3538), ring_raw({ special = 15, curve = BRAWN }), base)
    eq(texts(brawn), "plain:+20% от базовой силы при поклаже до 10, +10% — до 20", "Атлетичность")
    eq(brawn.legend, false, "plain")
    local prox = Model.panel(Data.ring(3548), ring_raw({ special = 23, curve = PROXIMITY }))
    eq(texts(prox), "plain:+30% к силе выстрела из лука на расстоянии до 5 от цели, +20% — до 10, +10% — до 15",
        "Близость, in the game's words for what it raises")
    eq(prox.legend, false, "plain")
    -- one step, four steps, an edge between whole numbers
    eq(texts(Model.panel(Data.ring(3538), ring_raw({ curve = { top = 20, steps = { { y = 20, to = 7.5 } } } }))),
        "plain:+20% от базовой силы при поклаже до 7,5", "one step")
    local four = { top = 40, steps = { { y = 40, to = 5 }, { y = 30, to = 10 }, { y = 20, to = 15 },
                                       { y = 10, to = 20 } } }
    eq(texts(Model.panel(Data.ring(3548), ring_raw({ curve = four }))),
        "plain:+40% к силе выстрела из лука на расстоянии до 5 от цели, +30% — до 10, +20% — до 15, +10% — до 20",
        "four steps")
    -- places for four steps: as many as game/hidden_stats.lua gives (a curve with more has none)
    for _, id in ipairs({ 3538, 3548 }) do
        eq(#Data.ring(id).lines[1].nums, 8, id .. ": four steps, a value and an edge each")
        eq(Data.ring(id).lines[2].fallback, true, id .. ": the top line falls back")
    end
    I18n.set("en")
    eq(texts(Model.panel(Data.ring(3538), ring_raw({ special = 15, curve = BRAWN }), base)),
        "plain:+20% of the base strength with a load of up to 10, +10% up to 20", "en Brawn")
    eq(texts(Model.panel(Data.ring(3548), ring_raw({ special = 23, curve = PROXIMITY }))),
        "plain:+30% bow attack strength within 5 of the target, +20% within 10, +10% within 15", "en Proximity")
    I18n.set("ru")
end)

test("the curve rings fall back to the curve's top when its steps cannot be read", function()
    I18n.set("ru")
    local function ring(id, curve) return texts(Model.panel(Data.ring(id), ring_raw({ curve = curve }))) end
    eq(ring(3538, { top = 20 }), "plain:до +20% от базовой силы при лёгкой поклаже", "Атлетичность, the top only")
    eq(ring(3548, { top = 30 }), "plain:до +30% к силе выстрела из лука вблизи цели", "Близость, the top only")
    -- steps there: only the steps line, never both
    eq(#Model.panel(Data.ring(3538), ring_raw({ curve = BRAWN })).lines, 1, "the steps, not the top too")
    -- an empty list of steps is no steps
    eq(ring(3538, { top = 20, steps = {} }), "plain:до +20% от базовой силы при лёгкой поклаже", "empty steps")
    eq(ring(3538, nil), "nil", "no curve: no panel")
    I18n.set("en")
    eq(ring(3538, { top = 20 }), "plain:up to +20% of the base strength with a light load", "en Brawn's top")
    eq(ring(3548, { top = 30 }), "plain:up to +30% bow attack strength close to the target", "en Proximity's top")
    I18n.set("ru")
end)

test("a fallback line is written only when no line before it was; or_none gives the none line", function()
    I18n.set("ru")
    local e = { lines = {
        { mark = "plain", ru = "А {1}", en = "A {1}", nums = { { src = "v1", as = "num" } } },
        { mark = "approx", ru = "Б {1}", en = "B {1}", nums = { { src = "v2", as = "num" } }, fallback = true },
    } }
    eq(texts(Model.panel(e, { v1 = 1, v2 = 2 })), "plain:А 1", "the first line written: no fallback")
    eq(texts(Model.panel(e, { v2 = 2 })), "approx:≈ Б 2", "the first dropped: the fallback")
    eq(Model.panel(e, { v2 = 2 }).legend, true, "the fallback's mark brings the legend")
    eq(texts(Model.panel(e, {})), "nil", "neither: no panel")
    e.or_none = true
    eq(texts(Model.panel(e, {})), "none:числа в игре не нашлось", "or_none: the none line")
    eq(Model.panel(e, {}).legend, false, "no legend with it")
    eq(texts(Model.panel(e, nil)), "none:числа в игре не нашлось", "no raw at all")
    eq(texts(Model.panel(e, { v1 = 1 })), "plain:А 1", "a line written: no none line")
end)

test("Везение (Job10_03): the chance of gold with its sums and the chance of meat; none when unread", function()
    I18n.set("ru")
    local fortuity = Data.augment("Job10_03")
    local raw = { additional = { cash = 50, meat = 20, cash_min = 100, cash_max = 10000 } }
    local p = Model.panel(fortuity, raw)
    eq(texts(p), "plain:50% шанс получить дополнительное золото из сундуков и тому подобного: от 100 до 10 000"
        .. " | plain:20% шанс получить мясо с определённых чудовищ и животных", "ru")
    eq(p.legend, false, "plain")
    -- the game's numbers, whatever they are
    eq(texts(Model.panel(fortuity, { additional = { cash = 35, meat = 12.5, cash_min = 50, cash_max = 2500 } })),
        "plain:35% шанс получить дополнительное золото из сундуков и тому подобного: от 50 до 2 500"
        .. " | plain:12,5% шанс получить мясо с определённых чудовищ и животных", "other numbers")
    -- unread: the none line, as before
    eq(texts(Model.panel(fortuity, nil)), "none:числа в игре не нашлось", "not read")
    eq(texts(Model.panel(fortuity, {})), "none:числа в игре не нашлось", "an empty raw")
    I18n.set("en")
    eq(texts(Model.panel(fortuity, raw)), "plain:50% chance of extra gold from chests and the like: 100 to 10 000"
        .. " | plain:20% chance of meat from certain monsters and animals", "en")
    eq(texts(Model.panel(fortuity, nil)), "none:no number found in the game", "en not read")
    I18n.set("ru")
end)

-- Where Clear Effect Descriptions and Better Better Item Description agree with each other against us, their
-- reading; the numbers are the game's as read on 2026-11-06.
local PLAYER_BASE = { who = "player", phys_defence = 380, magic_defence = 373.8, strength = 420, magic = 372.2 }

test("Кольцо превосходства (type 18): at full health, +v1 % of the base strength; v2 not shown", function()
    I18n.set("ru")
    local predominance = Data.ring(3541)
    local raw = ring_raw({ special = 18, v1 = 100, v2 = 10 })
    local p = Model.panel(predominance, raw, PLAYER_BASE)
    eq(texts(p), "plain:при полном здоровье: +100% от базовой силы (у тебя 420) — сейчас +420", "the player")
    eq(p.legend, false, "plain")
    -- v2 is not read: another v2 gives the same text
    eq(texts(Model.panel(predominance, ring_raw({ special = 18, v1 = 100, v2 = 0 }), PLAYER_BASE)), texts(p),
        "v2 not shown")
    eq(texts(Model.panel(predominance, raw, { who = "pawn", strength = 380 })),
        "plain:при полном здоровье: +100% от базовой силы (у пешки 380) — сейчас +380", "a pawn")
    eq(texts(Model.panel(predominance, raw, nil)),
        "plain:при полном здоровье: +100% от базовой силы (число в скобках на экране статуса)", "no base")
    eq(predominance.lines[1].base, "strength", "its base")
    eq(predominance.lines[1].base_pct, "v1", "v1 is the percent")
    eq(predominance.lines[1].base_add, nil, "no flat part")
    I18n.set("en")
    eq(Model.panel(predominance, raw, PLAYER_BASE).lines[1].text,
        "at full health: +100% of your base strength (420) — +420 now", "en")
    eq(Model.panel(predominance, raw, { who = "pawn", strength = 380 }).lines[1].text,
        "at full health: +100% of the pawn's base strength (380) — +380 now", "en pawn")
    eq(Model.panel(predominance, raw, nil).lines[1].text,
        "at full health: +100% of the base strength (the number in brackets on the status screen)", "en no base")
    I18n.set("ru")
end)

test("no-pawn and bare-handed rings (44, 45, 47, 50, 51): the condition first, then % of the base", function()
    I18n.set("ru")
    local function ring(id, special, v1, base)
        return texts(Model.panel(Data.ring(id), ring_raw({ special = special, v1 = v1 }), base))
    end
    eq(ring(10218, 44, 20, PLAYER_BASE), "plain:без пешек: +20% от базовой силы (у тебя 420) — сейчас +84",
        "Кольцо нападения: 20 % × 420")
    eq(ring(10219, 45, 20, PLAYER_BASE), "plain:без пешек: +20% от базовой магии (у тебя 372) — сейчас +74",
        "Кольцо колдовства: 20 % × 372,2")
    -- all the defence, not a % of its base: the percent alone
    eq(ring(10221, 47, 20, PLAYER_BASE), "plain:без пешек: +20% ко всей защите, физической и магической",
        "Кольцо сохранности")
    eq(ring(10224, 50, 50, PLAYER_BASE), "plain:голыми руками: +50% от базовой силы (у тебя 420) — сейчас +210",
        "Кольцо раздора: 50 % × 420")
    -- knockdown power has no base the mod reads: the percent alone
    eq(ring(10225, 51, 100, PLAYER_BASE), "plain:голыми руками: +100% к силе сбивания", "Кольцо опрокидывания")
    eq(Data.ring(10225).lines[1].base, nil, "no base for knockdown power")
    -- a pawn on the screen means a party with pawns: the rings without pawns give it nothing, so no personal number
    -- and no hint; the bare-handed ring keeps the pawn's own
    local PAWN_BASE = { who = "pawn", phys_defence = 375, magic_defence = 370, strength = 380, magic = 300 }
    eq(ring(10218, 44, 20, PAWN_BASE), "plain:без пешек: +20% от базовой силы", "a pawn's: 44")
    eq(ring(10219, 45, 20, PAWN_BASE), "plain:без пешек: +20% от базовой магии", "a pawn's: 45")
    eq(ring(10221, 47, 20, PAWN_BASE), "plain:без пешек: +20% ко всей защите, физической и магической", "a pawn's: 47")
    eq(ring(10224, 50, 50, PAWN_BASE), "plain:голыми руками: +50% от базовой силы (у пешки 380) — сейчас +190",
        "a pawn's: 50 keeps it")
    -- a pawn's base whose numbers cannot be read: still no hint on these, the hint on the bare-handed one
    local PAWN_UNREAD = { who = "pawn" }
    eq(ring(10218, 44, 20, PAWN_UNREAD), "plain:без пешек: +20% от базовой силы", "a pawn's, unread: 44")
    eq(ring(10224, 50, 50, PAWN_UNREAD), "plain:голыми руками: +50% от базовой силы (число в скобках на экране статуса)",
        "a pawn's, unread: 50 gets the hint")
    for _, id in ipairs({ 10218, 10219 }) do
        for i, l in ipairs(Data.ring(id).lines) do eq(l.no_pawn, true, id .. " line " .. i .. " no_pawn") end
    end
    eq(Data.ring(10224).lines[1].no_pawn, nil, "50 without the flag")
    eq(Data.ring(3541).lines[1].no_pawn, nil, "18 without the flag")
    -- whose unknown: the hint, as for any line with a base
    eq(ring(10218, 44, 20, { strength = 380 }),
        "plain:без пешек: +20% от базовой силы (число в скобках на экране статуса)", "whose unknown: 44")
    eq(ring(10224, 50, 50, nil), "plain:голыми руками: +50% от базовой силы (число в скобках на экране статуса)",
        "no base")
    I18n.set("en")
    eq(ring(10218, 44, 20, PLAYER_BASE), "plain:without pawns: +20% of your base strength (420) — +84 now", "en 44")
    eq(ring(10219, 45, 20, PLAYER_BASE), "plain:without pawns: +20% of your base magick (372) — +74 now", "en 45")
    eq(ring(10221, 47, 20, PLAYER_BASE), "plain:without pawns: +20% to all your defense, physical and magick", "en 47")
    eq(ring(10224, 50, 50, PLAYER_BASE), "plain:bare-handed: +50% of your base strength (420) — +210 now", "en 50")
    eq(ring(10225, 51, 100, PLAYER_BASE), "plain:bare-handed: +100% knockdown power", "en 51")
    eq(ring(10218, 44, 20, PAWN_BASE), "plain:without pawns: +20% of the base strength", "en 44, a pawn's")
    I18n.set("ru")
end)

test("Кольцо отмены (type 35): health lost each second in battle, enemy hits heal", function()
    I18n.set("ru")
    local p = Model.panel(Data.ring(10209), ring_raw({ special = 35, v1 = 120 }))
    eq(texts(p), "plain:в бою -120 здоровья в секунду, а удары врагов лечат", "ru")
    eq(p.legend, false, "plain")
    I18n.set("en")
    eq(texts(Model.panel(Data.ring(10209), ring_raw({ special = 35, v1 = 120 }))),
        "plain:-120 health per second in battle; enemy hits heal you", "en")
    I18n.set("ru")
end)

test("Кольцо бессилия (type 41): v1 % of the stamina spent on the skill comes back", function()
    I18n.set("ru")
    local p = Model.panel(Data.ring(10215), ring_raw({ special = 41, v1 = 20 }))
    eq(texts(p), "plain:возвращает 20% выносливости, потраченной на навык, если его первый удар попал", "ru")
    eq(p.legend, false, "plain")
    I18n.set("en")
    eq(texts(Model.panel(Data.ring(10215), ring_raw({ special = 41, v1 = 20 }))),
        "plain:20% of the stamina spent on a weapon skill comes back when its first hit lands", "en")
    I18n.set("ru")
end)

test("Кольцо метательности (type 31): thrown objects, explosives and creatures", function()
    I18n.set("ru")
    local raw = ring_raw({ special = 31, v1 = 50, v2 = 100, v3 = 50 })
    local p = Model.panel(Data.ring(10203), raw)
    eq(texts(p), "plain:+50% урона брошенными предметами | plain:+100% урона брошенной взрывчаткой"
        .. " | plain:+50% урона брошенными существами", "ru")
    -- each number its own line: one at 0 leaves the others
    eq(texts(Model.panel(Data.ring(10203), ring_raw({ special = 31, v1 = 50, v2 = 100, v3 = 0 }))),
        "plain:+50% урона брошенными предметами | plain:+100% урона брошенной взрывчаткой", "v3 0")
    I18n.set("en")
    eq(texts(Model.panel(Data.ring(10203), raw)), "plain:+50% damage with thrown objects"
        .. " | plain:+100% damage with thrown explosives | plain:+50% damage with thrown creatures", "en")
    I18n.set("ru")
end)

-- Checked in the game on 2026-11-07: ≈ +12 % faster in both phases of the refill, so v1 adds to a multiplier (not
-- CED's flat 10 per second, the reading once taken from it)
test("Кольцо проворства (type 21): +v1 % to the stamina recovery speed, plain", function()
    I18n.set("ru")
    local p = Model.panel(Data.ring(3544), ring_raw({ special = 21, v1 = 10 }))
    eq(texts(p), "plain:+10% к скорости восстановления выносливости", "ru: as Возвышение and Безмятежность say it")
    eq(p.legend, false, "plain")
    I18n.set("en")
    eq(texts(Model.panel(Data.ring(3544), ring_raw({ special = 21, v1 = 10 }))),
        "plain:+10% stamina recovery speed", "en")
    I18n.set("ru")
end)

-- What the game's code does with the numbers read on 2026-11-06 (each ring's own, a table's or the 5 % of a drop).
test("a line without numbers goes only with the line it belongs to", function()
    -- Кольцо храбрости with its table unread: not the good half alone
    eq(Model.panel(Data.ring(10214), {}), nil, "no table, no panel")
    eq(Model.panel(Data.ring(10214), nil), nil, "nothing read")
    eq(#Model.panel(Data.ring(10214), { always = { per_sec = 120, cool = 1.0 } }).lines, 3, "read: all three")
    -- alone in its entry it is always written
    eq(#Model.panel(Data.ring(3554), nil).lines, 1, "Кольцо насмешки")
    -- less than one percentage point is nothing
    eq(Model.panel(Data.augment("Job08_02"), { v1 = 0.9 }), nil, "Рог изобилия below 1")
end)

test("the lines read from the game's code", function()
    local function audacity(cool_dodge) return { always = { per_sec = 120, cool = 1.0, cool_dodge = cool_dodge } } end
    local function drop(rate_up, count_up, defeat)
        return { drop = { rate_up = rate_up, count_up = count_up, defeat = defeat } }
    end
    local function pickpocket(factor) return { pickpocket = { base = 1.5, factor = factor } } end
    local FREE = { ru = "plain:в бою навыки оружия и блоки не тратят выносливость",
                   en = "plain:in battle weapon skills and blocks cost no stamina" }
    local cases = {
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
        { "Job09_00", { v1 = 1.5 }, "сигнал о ближайшей находке с 60 м, чаще с 30, 15 и 4 м",
            "signals the nearest find from 60 m, faster from 30, 15 and 4 m" },
        { "Job10_04", { v1 = 0.4 }, "рядом с гончей: -60% выносливости на рывок, а вне боя и на прыжок с рывка",
            "with a hound nearby: -60% stamina for sprints, and for sprint jumps out of battle" },
        { 3533, { v1 = 15 }, "+15% к скорости чтения заклинаний", "+15% spell casting speed" },
        { 3534, { v1 = 25, v2 = 20 }, "+25% к скорости чтения заклинаний | plain:-20% макс. здоровья",
            "+25% spell casting speed | plain:-20% max health" },
        { 3537, { v1 = 15, v2 = 10 }, "+15% ко всей атаке, физической и магической, на 10 с после парирования",
            "+15% to all your attack, physical and magick, for 10 s after a parry" },
        { 3539, { v1 = 25, v2 = 3 }, "при здоровье не выше 25%: лечит 3% макс. здоровья в секунду",
            "at 25% health or less: heals 3% of max health per second" },
        { 3543, { v1 = 1 }, "в бою враги в 20 м получают до +8 угрозы каждые 1 с",
            "in battle, enemies within 20 m gain up to +8 threat every 1 s" },
        { 3549, { v1 = 25, v2 = 25 }, "-25% урона от ударов спереди | plain:+25% урона от ударов сзади",
            "-25% damage from hits from the front | plain:+25% damage from hits from behind" },
        { 3551, { v1 = 50, v2 = 20 }, "+50% ко всей защите пешки на 20 с после того, как ты её поднял",
            "+50% to all of a pawn's defense for 20 s after you help it up" },
        { 3554, {}, "любой твой удар наносит ровно 1 урона", "every hit you land deals exactly 1 damage" },
        { 10204, { v1 = 30, v2 = 5, v3 = 180 },
            "при здоровье не выше 30%: удар врага не наносит урона, потом 5 с неуязвимости"
                .. " | plain:перезарядка 180 с после этого",
            "at 30% health or less: an enemy's hit deals no damage, then enemies can't hurt you for 5 s"
                .. " | plain:cooldown 180 s after that" },
        -- 240 frames, 65 % of the speed left
        { 10207, { v1 = 10, v2 = 240, v3 = 65 },
            "10% шанс при дробящем ударе по тебе: враг замедлен на 35%, 4 с",
            "10% chance when a blunt hit lands on you: the attacker is 35% slower for 4 s" },
        { 10208, { v1 = 50, v2 = 100 }, "-50% базовой макс. выносливости | plain:+100% базового макс. здоровья",
            "-50% base max stamina | plain:+100% base max health" },
        { 10211, { v1 = 20 }, "20% шанс на кроликов при сборе вне боя под открытым небом",
            "20% chance of rabbits when you gather outdoors, out of battle" },
        { 10212, {}, "с кольцом наёмника на пешке: своя пешка встаёт сразу, наёмная — вдвое быстрее",
            "with the Ring of Myrmidon on the pawn: your pawn is up at once, a hired one twice as fast" },
        { 10240, {}, "с кольцом хозяина на тебе: своя пешка встаёт сразу, наёмная — вдвое быстрее",
            "with the Ring of Master on you: your pawn is up at once, a hired one twice as fast" },
        { 10214, audacity(0.3), "в бою -120 здоровья в секунду, пока не попадаешь по врагам | plain:попадание "
                .. "останавливает потерю на 1 с, во время Ложного манёвра — на 0,3 с | " .. FREE.ru,
            "-120 health per second in battle while you land no hits | plain:a hit stops the drain for 1 s, "
                .. "0.3 s during Formless Feint | " .. FREE.en },
        { 10214, audacity(nil), "в бою -120 здоровья в секунду, пока не попадаешь по врагам | plain:попадание "
                .. "останавливает потерю на 1 с | " .. FREE.ru,
            "-120 health per second in battle while you land no hits | plain:a hit stops the drain for 1 s | "
                .. FREE.en },
        { 10216, { v1 = 20 }, "без пешек: +20% к скорости восстановления выносливости после полного истощения",
            "without pawns: +20% stamina recovery speed after you run out of it" },
        { 10217, { v1 = 20 }, "без пешек: +20% к скорости чтения заклинаний",
            "without pawns: +20% spell casting speed" },
        -- a 5 % chance beside 95 of other loot: 5.4 of 100.4, then 10 of 105; nothing is said of what a ring does not
        -- give (Кольцо бескорыстия has only the rate)
        { 10223, drop(8, 0, 0), "самая редкая добыча падает чаще: шанс 5% станет 5,4%",
            "the rarest loot drops more often: a 5% chance becomes 5.4%" },
        { 10234, drop(12, 0, 1), "самая редкая добыча падает чаще: шанс 5% станет 5,6%"
                .. " | plain:чтобы получить: 1 победа над Сатанакией с предыдущим кольцом",
            "the rarest loot drops more often: a 5% chance becomes 5.6%"
                .. " | plain:to earn it: 1 win over Satanakia wearing the ring before it" },
        { 10235, drop(12, 0, 3), "самая редкая добыча падает чаще: шанс 5% станет 5,6%"
                .. " | plain:чтобы получить: 3 победы над Сатанакией с предыдущим кольцом",
            "the rarest loot drops more often: a 5% chance becomes 5.6%"
                .. " | plain:to earn it: 3 wins over Satanakia wearing the ring before it" },
        { 10239, drop(100, 5, 100), "самая редкая добыча падает чаще: шанс 5% станет 9,5%"
                .. " | plain:ещё попыток добычи с врага, оставившего хоть что-то: 5"
                .. " | plain:чтобы получить: 100 побед над Сатанакией с предыдущим кольцом",
            "the rarest loot drops more often: a 5% chance becomes 9.5%"
                .. " | plain:extra loot tries per enemy that leaves any: 5"
                .. " | plain:to earn it: 100 wins over Satanakia wearing the ring before it" },
        { 10228, { v1 = 7, v2 = 5 }, "прыжок по ветру: до +7% скорости | plain:бросок по ветру: до +5% скорости и силы",
            "jumping with the wind: up to +7% speed | plain:throwing with the wind: up to +5% speed and power" },
        { 10229, { v1 = 5 }, "смертельный удар врага: остаётся 1 здоровья, 5 с по тебе не попадают, кольцо ломается",
            "an enemy's fatal blow: 1 health is left, nothing hits you for 5 s, the ring breaks" },
        { 10230, {}, "ступень веса -1, даже при перегрузе", "weight class -1, even when overburdened" },
        -- the base chance times the vocation's factor: Thief ×0.4, Archer ×0.9
        { 10231, pickpocket(0.4), "0,6% шанс забрать реликвию каждым обычным ударом, один раз с врага",
            "0.6% chance per normal hit to take a relic, once per enemy" },
        { 10231, pickpocket(0.9), "1,35% шанс забрать реликвию каждым обычным ударом, один раз с врага",
            "1.35% chance per normal hit to take a relic, once per enemy" },
        { 10232, { rejuv = { factor = 20, cap = 150 } },
            "выносливость за обычный удар: сила приёма × 20, не больше 150 за серию ударов, стрелу или заклинание",
            "stamina per normal hit: the move's power × 20, at most 150 per melee combo, arrow or spell" },
    }
    for _, c in ipairs(cases) do
        local entry = type(c[1]) == "string" and Data.augment(c[1]) or Data.ring(c[1])
        for i, lang in ipairs({ "ru", "en" }) do
            I18n.set(lang)
            eq(texts(Model.panel(entry, ring_raw(c[2]))), "plain:" .. c[2 + i], c[1] .. " " .. lang)
        end
    end
    I18n.set("ru")
end)

test("Яркость: the light ×2 in neutral words, plain", function()
    I18n.set("ru")
    local p = aug("Job02_02", 0.66, 2)
    eq(texts(p), "plain:-34% к расходу масла | plain:свет ×2", "ru")
    eq(p.legend, false, "plain")
    I18n.set("en")
    eq(texts(aug("Job02_02", 0.66, 2)), "plain:-34% lantern oil use | plain:light ×2", "en")
    I18n.set("ru")
end)

test("the lines both other mods read as we do; Лунатик per second", function()
    I18n.set("ru")
    local function ring(id, o) return Model.panel(Data.ring(id), ring_raw(o)) end
    -- 15 and 17: both mods say % of the base strength; 15 and 23 by their curve's top when no steps
    eq(texts(ring(3538, { special = 15, curve = { top = 20 } })), "plain:до +20% от базовой силы при лёгкой поклаже",
        "Атлетичность")
    eq(texts(ring(3540, { special = 17, v1 = 25, v2 = 100 })),
        "plain:при здоровье не выше 25%: +100% от базовой силы (число в скобках на экране статуса)", "Вознаграждение")
    eq(texts(ring(3548, { special = 23, curve = { top = 30 } })), "plain:до +30% к силе выстрела из лука вблизи цели",
        "Близость")
    eq(texts(ring(3555, { special = 30, v1 = 10 })), "plain:+10% к росту симпатии, пока кольцо надето", "Вечные узы")
    -- Лунатик: both mods say per second, so it says per second
    local night = ring(10210, { special = 36, v1 = 5, v2 = 10 })
    eq(texts(night), "plain:днём -5 здоровья в секунду, ночью +10 в секунду", "Лунатик")
    eq(night.legend, false, "plain")
    I18n.set("en")
    eq(texts(ring(10210, { special = 36, v1 = 5, v2 = 10 })),
        "plain:-5 health per second by day, +10 per second at night", "en Лунатик")
    I18n.set("ru")
end)

test("Кольцо вознаграждения, the condition first, then +v2 % of the base strength with its personal number",
    function()
    I18n.set("ru")
    local recompense, raw = Data.ring(3540), ring_raw({ special = 17, v1 = 25, v2 = 100 })
    local p = Model.panel(recompense, raw, PLAYER_BASE)
    eq(texts(p), "plain:при здоровье не выше 25%: +100% от базовой силы (у тебя 420) — сейчас +420", "the player")
    eq(p.legend, false, "plain")
    eq(texts(Model.panel(recompense, raw, { who = "pawn", strength = 380 })),
        "plain:при здоровье не выше 25%: +100% от базовой силы (у пешки 380) — сейчас +380", "a pawn")
    eq(texts(Model.panel(recompense, raw, nil)),
        "plain:при здоровье не выше 25%: +100% от базовой силы (число в скобках на экране статуса)", "no base")
    eq(recompense.lines[1].base, "strength", "its base")
    eq(recompense.lines[1].base_pct, "v2", "v2 is the percent")
    eq(recompense.lines[1].base_add, nil, "no flat part")
    -- v1 is the health threshold, not the bonus: another v1 changes only the threshold
    eq(texts(Model.panel(recompense, ring_raw({ special = 17, v1 = 30, v2 = 100 }), PLAYER_BASE)),
        "plain:при здоровье не выше 30%: +100% от базовой силы (у тебя 420) — сейчас +420", "v1 the threshold")
    -- Атлетичность: no personal number, steps or top (each holds only at its own load)
    local brawn = Model.panel(Data.ring(3538), ring_raw({ special = 15, curve = { top = 20 } }), PLAYER_BASE)
    eq(texts(brawn), "plain:до +20% от базовой силы при лёгкой поклаже", "Атлетичность, a base given")
    for i, l in ipairs(Data.ring(3538).lines) do eq(l.base, nil, "15 has no base line: " .. i) end
    I18n.set("en")
    eq(texts(Model.panel(recompense, raw, PLAYER_BASE)),
        "plain:at 25% health or less: +100% of your base strength (420) — +420 now", "en")
    eq(texts(Model.panel(recompense, raw, { who = "pawn", strength = 380 })),
        "plain:at 25% health or less: +100% of the pawn's base strength (380) — +380 now", "en pawn")
    eq(texts(Model.panel(recompense, raw, nil)),
        "plain:at 25% health or less: +100% of the base strength (the number in brackets on the status screen)",
        "en no base")
    eq(texts(Model.panel(Data.ring(3538), ring_raw({ special = 15, curve = { top = 20 } }))),
        "plain:up to +20% of the base strength with a light load", "en Атлетичность")
    I18n.set("ru")
end)

test("the ring's own numbers read on 2026-11-06", function()
    I18n.set("ru")
    eq(texts(Model.panel(Data.ring(3502), ring_raw({ special = 1, v1 = 200 }))), "plain:+200 к макс. здоровью",
        "Кольцо признания: a plain flat add")
    eq(texts(Model.panel(Data.ring(3507), ring_raw({ special = 4, v1 = 100, v2 = 100, v3 = 5 }))),
        "plain:+100 к макс. здоровью | plain:+100 к макс. выносливости | plain:+5 кг к пределу веса", "Кольцо победы")
    eq(texts(Model.panel(Data.ring(3509), ring_raw({ fields = { PhysicalDefence = 50 } }))), "plain:+50 к физ. защите",
        "Кольцо стойкости")
    local nine = {}
    for _, f in ipairs({ "FireResist", "IceResist", "PoisonResist", "SleepResist", "SilentResist", "StoneResist",
                         "WaterResist", "OilResist", "FaintResist" }) do nine[f] = 40 end
    eq(texts(Model.panel(Data.ring(10205), ring_raw({ fields = nine }))), "plain:+40% устойчивости ко всем 9 недугам",
        "Кольцо освобождения")
    local frost = Model.panel(Data.ring(10206), ring_raw({ fields = { IceResist = 100, ColdResist = 100 } }))
    eq(#frost.lines, 2, "Морозное кольцо: two fields")
end)

T.finish()
