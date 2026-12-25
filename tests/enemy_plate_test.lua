package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local PlateModel = require("DD2DamageMeter/plate_model")
local Journal = require("DD2DamageMeter/journal")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local rec = require("stubs/native").install() -- the game's lists; a letter is half its font size wide

-- The plate's ImU32 colours (0xAABBGGRR): the names and ×1,0; the header, "·" and "?"; a part's label and the
-- immunities.
local WHITE, WEAK, RESIST, YOU = 0xFFF3FBFF, 0xFF8ADB9F, 0xFF8C96F0, 0xFFF0CDA0
local GREY, DIM = 0x99B6D6EC, 0xB3F0FBFF

-- The boss bar as game/gauges.lua gives it: the probes' on 3440 × 1440, and on 1920 × 1080 (All not moved).
local WIDE = { x = 665.3, y = 109.5, width = 776 }
local FULL_HD = { x = 564, y = 109.5, width = 776 }

local function make_settings(over)
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

local function fresh(over)
    ui.reset()
    EnemyPlate.reset()
    i18n.set("ru")
    return make_settings(over)
end

-- Every status but these, as an enabled mask.
local function enabled_without(...)
    local off, mask = {}, 0
    for _, name in ipairs({ ... }) do off[name] = true end
    for _, s in ipairs(Journal.STATUSES) do
        if not off[s.name] then mask = mask | s.bit end
    end
    return mask
end

-- Every status's name, in the journal's order.
local function every_status()
    local immune = {}
    for _, st in ipairs(Journal.STATUSES) do immune[#immune + 1] = st.name end
    return immune
end

-- A kind near the player as PlateModel.build takes it, with this body and parts (no body: no table read).
local function kind(id, name, count, body, parts, enabled)
    return { chara_id = id, name = name, count = count, enabled = enabled,
        table = body and { chara_id = id, state = "Normal", body = body, parts = parts or {} } or nil }
end

local function build(kinds, weapon, boss_id)
    return PlateModel.new():build(1, kinds, weapon, boss_id)
end

-- A Row of the model made by hand; `o` overrides any field.
local function row(id, name, count, o)
    local r = { chara_id = id, name = name, count = count, known = false, types = {}, parts = {}, part_rows = {},
        immune = {} }
    for f, v in pairs(o or {}) do r[f] = v end
    return r
end

local ALL_ONE = { Slash = 1, Blow = 1, Shoot = 1, Magic = 1, Fire = 1, Ice = 1, Thunder = 1, Light = 1 }

-- A screenshot from the game: the Norgan giant under its boss bar and a snow ogre, their tables as the collector
-- read them, hit with a slashing weapon.
local NORGAN, SNOW_OGRE = 2501, 2510
local GIANT_BODY = { Slash = 0.8, Blow = 0.8, Shoot = 0.8, Fire = 1.0, Ice = 0.4, Thunder = 0.8, Light = 0.8, Magic = 0.8 }
local GIANT_PARTS = {
    { kind = "head", mult = { Slash = 0.8, Blow = 0.8, Shoot = 1.2, Fire = 1.2, Ice = 0.4, Thunder = 0.8, Light = 0.8,
        Magic = 0.8 } },
    { kind = "weak", mult = { Slash = 1.5, Blow = 1.5, Shoot = 0.8, Fire = 1.2, Ice = 0.6, Thunder = 0.8, Light = 0.8,
        Magic = 0.8 } },
}
local OGRE_BODY = { Slash = 0.6, Blow = 0.6, Shoot = 0.6, Fire = 0.4, Ice = 0.6, Thunder = 0.75, Light = 0.6, Magic = 0.6 }
local OGRE_PARTS = {
    { kind = "weak", mult = { Slash = 1.0, Blow = 1.0, Shoot = 1.0, Fire = 0.8, Ice = 1.0, Thunder = 1.2, Light = 1.0,
        Magic = 1.0 } },
}

local function giant_plate(o)
    local plate = build({ kind(NORGAN, "Норганский великан", 1, GIANT_BODY, GIANT_PARTS, enabled_without("Blind")),
        kind(SNOW_OGRE, "Снежный огр", 1, OGRE_BODY, OGRE_PARTS, enabled_without("Sleep")) }, { phys = "Slash" }, NORGAN)
    for f, v in pairs(o or {}) do plate[f] = v end
    return plate
end

-- A crowd without a boss: goblins with no table read, hobgoblins whose head takes fire, an ogre; hit with a slashing
-- weapon.
local GOBLIN, HOBGOBLIN, OGRE, NOKKEN = 2200, 2201, 2210, 2240
local HOB_BODY = { Slash = 1, Blow = 1, Shoot = 1, Fire = 0.8, Ice = 1, Thunder = 1.2, Light = 1, Magic = 1 }
local HOB_HEAD = { { kind = "head", mult = { Fire = 1.2 } } }
local OGRE_PLAIN = { Slash = 0.8, Blow = 1, Shoot = 1, Fire = 1.5, Ice = 1, Thunder = 1, Light = 1, Magic = 1 }
local function crowd_plate(more)
    local plate = build({ kind(GOBLIN, "Гоблин", 5),
        kind(HOBGOBLIN, "Хобгоблин", 2, HOB_BODY, HOB_HEAD, enabled_without("Poison")),
        kind(OGRE, "Огр", 1, OGRE_PLAIN, nil, enabled_without("Sleep")) }, { phys = "Slash" })
    plate.more = more or 0
    return plate
end

local function text_of(line)
    local out = {}
    for _, seg in ipairs(line) do out[#out + 1] = seg[1] end
    return table.concat(out)
end

-- A table row as text: its label (indented by two spaces), " | ", then its cells or its note.
local function row_text(r)
    local right = {}
    for _, c in ipairs(r.cells or {}) do right[#right + 1] = c[1] end
    if r.note then right[#right + 1] = r.note[1] end
    return (r.indent and "  " or "") .. (r.label and r.label[1] or "") .. " | " .. table.concat(right, " ")
end

-- The columns of a row's underlined cells, "Slash Blow"; "" with none.
local function best_of(r)
    local out = {}
    for i, c in ipairs(r.cells or {}) do
        if c.best then out[#out + 1] = EnemyPlate.COLUMNS[i] end
    end
    return table.concat(out, " ")
end

-- A row's cell colours, a letter each: n(ame) w(eak) r(esist) i(mmune, the grey) y(ou) p(lain).
local LETTER = { name = "n", weak = "w", resist = "r", immune = "i", you = "y", plain = "p" }
local function colors_of(r)
    local out = {}
    for _, c in ipairs(r.cells or {}) do out[#out + 1] = LETTER[c[2]] or "?" end
    return table.concat(out)
end

local function starts(s, prefix)
    return s:sub(1, #prefix) == prefix
end

-- The width the stub gives `text` at `px`.
local function width(text, px)
    return utf8.len(text) * ui.char_w * px / 14
end

-- The stub's measure at any font size, as EnemyPlate.layout takes it.
local function measure_at(text, px)
    return width(text, px), px
end

local function round(v)
    return math.floor(v + 0.5)
end

-- The table -------------------------------------------------------------------------------------------------

test("the screenshot's giant and ogre as a table: the header, a body row and part rows per kind, «·» as the body",
    function()
    i18n.set("ru")
    local rows = EnemyPlate.rows(giant_plate())
    eq(#rows, 6, "the header, the giant's three rows, the ogre's two")
    eq(row_text(rows[1]), " | Реж Дроб Стрел Огонь Лёд Молн Свет Маг", "the header: the short names, in their order")
    eq(rows[1].label, nil, "no label over the names"); eq(colors_of(rows[1]), "iiiiiiii", "grey")
    eq(row_text(rows[2]), "Норганский великан | 0,8 0,8 0,8 1,0 0,4 0,8 0,8 0,8",
        "the boss first, its body: every column, ×1,0 too, no ×")
    eq(rows[2].label[2], "name", "its name in the name colour"); eq(rows[2].indent, nil, "not indented")
    eq(colors_of(rows[2]), "rrrprrrr", "each cell by its direction, ×1,0 plain")
    eq(row_text(rows[3]), "  слабое место | 1,5 1,5 · 1,2 0,6 · · ·", "its weak point: «·» where as the body")
    eq(rows[3].label[2], "immune", "the label grey"); eq(rows[3].indent, true, "indented")
    eq(colors_of(rows[3]), "wwiwriii", "its values by direction, the «·» grey")
    eq(row_text(rows[4]), "  голова | · · · 1,2 · · · ·", "its head: Shoot «·» as always (open question 2)")
    eq(row_text(rows[5]), "Снежный огр | 0,6 0,6 0,6 0,4 0,6 0,75 0,6 0,6", "the ogre")
    eq(row_text(rows[6]), "  слабое место | 1,0 1,0 · 0,8 1,0 1,2 1,0 1,0", "its weak point")
    eq(colors_of(rows[6]), "ppirpwpp", "its ×1,0 plain, the ×0,8 red, the ×1,2 green")
end)

test("the best of each row is underlined, each of a tie, none when all are equal; a «·» counts the body's",
    function()
    local rows = EnemyPlate.rows(giant_plate())
    eq(best_of(rows[1]), "", "the header none")
    eq(best_of(rows[2]), "Fire", "the giant's body: Fire ×1,0, the best type against it")
    eq(best_of(rows[3]), "Slash Blow", "its weak point: both ×1,5")
    eq(best_of(rows[4]), "Fire", "its head: Fire ×1,2 over the body's ×0,8")
    eq(best_of(rows[5]), "Thunder", "the ogre's body: ×0,75")
    eq(best_of(rows[6]), "Thunder", "its weak point: ×1,2")
    -- a «·» whose body value is the part's best
    local body = { Slash = 1.2, Blow = 1, Shoot = 1, Fire = 1.2, Ice = 1, Thunder = 1, Light = 1, Magic = 1 }
    rows = EnemyPlate.rows(build({ kind(OGRE, "Огр", 1, body, { { kind = "head", mult = { Fire = 0.5 } } }),
        kind(NOKKEN, "Нёккен", 1, ALL_ONE) }))
    eq(row_text(rows[2]), "Огр | 1,2 1,0 1,0 1,2 1,0 1,0 1,0 1,0", "the ogre")
    eq(best_of(rows[2]), "Slash Fire", "a tie: both")
    eq(row_text(rows[3]), "  голова | · · · 0,5 · · · ·", "its head takes less fire")
    eq(best_of(rows[3]), "Slash", "the head's best: its Slash, as the body's")
    eq(rows[4].label[1], "Нёккен", "then Нёккен"); eq(best_of(rows[4]), "", "every value equal: none")
end)

test("an all-×1 row (Нёккен): every cell 1,0 plain, none underlined, no part row", function()
    local plate = build({ kind(NOKKEN, "Нёккен", 1, ALL_ONE, nil, enabled_without("Frostbite", "Freeze", "Blind")) },
        { phys = "Slash" })
    local rows = EnemyPlate.rows(plate)
    eq(#rows, 2, "the header and its row")
    eq(row_text(rows[2]), "Нёккен | 1,0 1,0 1,0 1,0 1,0 1,0 1,0 1,0", "every column ×1,0")
    eq(colors_of(rows[2]), "pppppppp", "plain"); eq(best_of(rows[2]), "", "none underlined")
    local lines = EnemyPlate.lines(plate)
    eq(text_of(lines[1]), "Нёккен: не действует Обморожение, Ледяные оковы, Ослепление ?", "its immunities below")
    eq(text_of(lines[2]), "вы: Режущий ×1,0", "you: its number")
end)

test("the immunity line: Blind with « ?» after it, in both languages; another status without, the order kept",
    function()
    local kinds = { kind(OGRE, "Огр", 1, OGRE_PLAIN, nil, enabled_without("Sleep", "Frostbite", "Blind")) }
    i18n.set("ru")
    eq(text_of(EnemyPlate.lines(build(kinds))[1]), "Огр: не действует Сон, Обморожение, Ослепление ?",
        "ru: Blind marked, last as in Journal.STATUSES")
    eq(text_of(EnemyPlate.lines(build({ kind(OGRE, "Огр", 1, OGRE_PLAIN, nil, enabled_without("Sleep")) }))[1]),
        "Огр: не действует Сон", "no Blind: no mark")
    eq(text_of(EnemyPlate.lines(build({ kind(OGRE, "Огр", 1, OGRE_PLAIN, nil, enabled_without("Blind")) }))[1]),
        "Огр: не действует Ослепление ?", "Blind alone, the first of its line")
    i18n.set("en")
    kinds[1].name = "Ogre"
    eq(text_of(EnemyPlate.lines(build(kinds))[1]), "Ogre: immune to Sleep, Frostbite, Blindness ?", "en")
    i18n.set("ru")
end)

test("a row with no table: its name and «нет данных» across the columns; no header without a number", function()
    local rows = EnemyPlate.rows(build({ kind(GOBLIN, "Гоблин", 3), kind(OGRE, "Огр", 1, OGRE_PLAIN) }))
    eq(#rows, 3, "the header, the goblins, the ogre")
    eq(row_text(rows[2]), "Гоблин ×3 | нет данных", "the name with its count, no data")
    eq(rows[2].cells, nil, "no cells"); eq(rows[2].note[2], "immune", "grey")
    eq(rows[2].label[2], "name", "the name in its colour")
    eq(row_text(rows[3]), "Огр | 0,8 1,0 1,0 1,5 1,0 1,0 1,0 1,0", "the ogre's cells")
    -- no row with a number: no header over nothing
    rows = EnemyPlate.rows(build({ kind(GOBLIN, "Гоблин", 3), kind(HOBGOBLIN, "Хобгоблин", 1, {}) }))
    eq(#rows, 2, "no header")
    eq(row_text(rows[1]), "Гоблин ×3 | нет данных", "no table read")
    eq(row_text(rows[2]), "Хобгоблин | нет данных", "an empty body: no data too")
    -- a boss with no table and a count
    rows = EnemyPlate.rows(build({ kind(NORGAN, "Морозный гигант", 2) }, nil, NORGAN))
    eq(row_text(rows[1]), "Морозный гигант ×2 | нет данных", "two of the boss's kind: the count")
end)

test("a column the read lost is «?» in grey and not the best; ×0 is grey; a row's cells in column order",
    function()
    local rows = EnemyPlate.rows(build({ kind(OGRE, "Огр", 1, { Slash = 0, Blow = 1, Fire = 1.5, Magic = 1.2 }) }))
    eq(row_text(rows[2]), "Огр | 0,0 1,0 ? 1,5 ? ? ? 1,2", "the lost columns «?», Magic last")
    eq(colors_of(rows[2]), "ipiwiiiw", "×0 grey, «?» grey")
    eq(best_of(rows[2]), "Fire", "the best of the values read")
    -- a weak part's ×0 cell, and a weak row before a head row whatever the parts' order
    rows = EnemyPlate.rows(build({ kind(OGRE, "Огр", 1, ALL_ONE, { { kind = "head", mult = { Blow = 1.2 } },
        { kind = "weak", mult = { Slash = 2, Fire = 0 } } }) }))
    eq(row_text(rows[3]), "  слабое место | 2,0 · · 0,0 · · · ·", "the weak point first")
    eq(colors_of(rows[3]), "wiiiiiii", "its ×0 grey")
    eq(row_text(rows[4]), "  голова | · 1,2 · · · · · ·", "then the head")
end)

-- The state next to the name ------------------------------------------------------------------------------------

-- Nёkken's table as the collector read it after its tail was cut.
local NOKKEN_INJURED = { Slash = 4.5, Blow = 4, Shoot = 4, Fire = 6, Ice = 2, Thunder = 4, Light = 4, Magic = 4 }

-- A kind whose table is in `state`.
local function in_state(id, name, count, body, state, parts, enabled)
    local k = kind(id, name, count, body, parts, enabled)
    k.table.state = state
    return k
end

test("a kind's state next to its name when it is not Normal: «Нёккен (ранен)»", function()
    i18n.set("ru")
    local plate = build({ in_state(NOKKEN, "Нёккен", 1, NOKKEN_INJURED, "Injured", nil,
        enabled_without("Frostbite")) }, { phys = "Slash" })
    local rows = EnemyPlate.rows(plate)
    eq(row_text(rows[2]), "Нёккен (ранен) | 4,5 4,0 4,0 6,0 2,0 4,0 4,0 4,0", "the state word after the name")
    eq(rows[2].label[2], "name", "in the name's colour")
    eq(best_of(rows[2]), "Fire", "its injured table's best: Fire ×6")
    local lines = EnemyPlate.lines(plate)
    eq(text_of(lines[1]), "Нёккен (ранен): не действует Обморожение", "the immunity line names it as the table does")
    eq(text_of(lines[2]), "вы: Режущий ×4,5", "you: the injured table's")
    -- Normal: no word; an id with no word: the id itself
    eq(EnemyPlate.rows(build({ in_state(NOKKEN, "Нёккен", 1, ALL_ONE, "Normal") }))[2].label[1], "Нёккен",
        "Normal: no state word")
    eq(EnemyPlate.rows(build({ in_state(NOKKEN, "Нёккен", 1, ALL_ONE, "Foo") }))[2].label[1], "Нёккен (Foo)",
        "an unknown id: as it is")
    eq(EnemyPlate.rows(build({ in_state(GOBLIN, "Гоблин", 1, {}, "Angry") }))[1].label[1], "Гоблин (в ярости)",
        "a row with no data keeps its state")
    -- the words, in both languages
    for _, case in ipairs({ { "Angry", "в ярости", "enraged" }, { "Injured", "ранен", "injured" },
        { "Down", "сбит с ног", "downed" }, { "Flight", "в полёте", "flying" },
        { "HeartExposure", "сердце открыто", "heart exposed" } }) do
        local p = build({ in_state(OGRE, "Огр", 3, ALL_ONE, case[1]) })
        eq(EnemyPlate.rows(p)[2].label[1], "Огр ×3 (" .. case[2] .. ")", "ru " .. case[1] .. ", after the count")
        i18n.set("en")
        eq(EnemyPlate.rows(p)[2].label[1], "Огр ×3 (" .. case[3] .. ")", "en " .. case[1])
        i18n.set("ru")
    end
end)

test("Fimbul's second state, HeartExposure, gives «Фимбул (сердце открыто)»", function()
    i18n.set("ru")
    local rows = EnemyPlate.rows(build({ in_state(NORGAN, "Фимбул", 1, ALL_ONE, "HeartExposure") }, nil, NORGAN))
    eq(rows[2].label[1], "Фимбул (сердце открыто)", "the boss's name with its state's word")
    i18n.set("en")
    eq(EnemyPlate.rows(build({ in_state(NORGAN, "Fimbul", 1, ALL_ONE, "HeartExposure") }, nil, NORGAN))[2].label[1],
        "Fimbul (heart exposed)", "in English")
    i18n.set("ru")
end)

test("two rows of one name in different states stay two rows, each with its state", function()
    local plate = build({ in_state(NOKKEN, "Нёккен", 1, ALL_ONE, "Normal"),
        in_state(NOKKEN + 1, "Нёккен", 2, ALL_ONE, "Injured"), in_state(NOKKEN + 2, "Нёккен", 1, ALL_ONE, "Injured") })
    local rows = EnemyPlate.rows(plate)
    eq(#rows, 3, "the header and two rows")
    eq(row_text(rows[2]), "Нёккен | 1,0 1,0 1,0 1,0 1,0 1,0 1,0 1,0", "the Normal one")
    eq(row_text(rows[3]), "Нёккен ×3 (ранен) | 1,0 1,0 1,0 1,0 1,0 1,0 1,0 1,0", "the injured ones merged into one row")
end)

test("a boss with a count and a state", function()
    local plate = build({ in_state(NORGAN, "Норганский великан", 2, GIANT_BODY, "Angry", GIANT_PARTS,
        enabled_without("Blind")), kind(SNOW_OGRE, "Снежный огр", 1, OGRE_BODY, OGRE_PARTS) }, { phys = "Slash" },
        NORGAN)
    local rows = EnemyPlate.rows(plate)
    eq(row_text(rows[2]), "Норганский великан ×2 (в ярости) | 0,8 0,8 0,8 1,0 0,4 0,8 0,8 0,8", "the boss first")
    eq(row_text(rows[3]), "  слабое место | 1,5 1,5 · 1,2 0,6 · · ·", "its part rows as before")
    eq(row_text(rows[5]), "Снежный огр | 0,6 0,6 0,6 0,4 0,6 0,75 0,6 0,6", "the ogre: Normal, no word")
    eq(text_of(EnemyPlate.lines(plate)[1]), "Норганский великан (в ярости): не действует Ослепление ?",
        "its immunities: the state kept, the count left to the table")
end)

test("the immunity lines and the you line name a kind with its state, not its count", function()
    i18n.set("ru")
    local normal = { Slash = 0.5, Blow = 0.5, Shoot = 0.5, Fire = 0.7, Ice = 0.25, Thunder = 0.5, Light = 0.5,
        Magic = 0.5 }
    local plate = build({ in_state(NOKKEN, "Нёккен", 1, normal, "Normal", nil, enabled_without("Frostbite")),
        in_state(NOKKEN + 1, "Нёккен", 2, NOKKEN_INJURED, "Injured", nil, enabled_without("Frostbite")) },
        { phys = "Slash" })
    eq(#plate.rows, 2, "two rows: the tail cut on two")
    eq(EnemyPlate.rows(plate)[3].label[1], "Нёккен ×2 (ранен)", "the table keeps the count")
    local lines = EnemyPlate.lines(plate)
    eq(#lines, 3, "two immunity lines and you")
    eq(text_of(lines[1]), "Нёккен: не действует Обморожение", "the Normal one's")
    eq(text_of(lines[2]), "Нёккен (ранен): не действует Обморожение", "the injured one's: no longer the same line")
    eq(text_of(lines[3]), "вы: Режущий (Нёккен ×0,5, Нёккен (ранен) ×4,5)",
        "you: each with its state, no count beside the mult")
    eq(#lines[3], 1, "one segment"); eq(lines[3][1][2], "you", "in the you colour")
end)

test("layout: the name column's … cut keeps the count and the state word", function()
    i18n.set("ru")
    -- " ×2 (ранен)" is 11 characters, 77 px: the name gets 196 - 77
    local L = EnemyPlate.layout(build({ in_state(GOBLIN, string.rep("Д", 30), 2, ALL_ONE, "Injured") }), 2000, 14,
        measure_at)
    eq(L.lines[2][1][1], string.rep("Д", 16) .. "… ×2 (ранен)", "the name cut, its count and state kept")
    eq(L.lines[2][1].w, 196, "14 em")
    L = EnemyPlate.layout(build({ in_state(GOBLIN, string.rep("Д", 17), 1, ALL_ONE, "Angry") }), 2000, 14, measure_at)
    eq(L.lines[2][1][1], string.rep("Д", 17) .. " (в ярости)", "17 + 11 characters, 196 px: whole")
end)

-- The lines below the table -----------------------------------------------------------------------------------

test("«+N ещё» after the table, then the immunity lines, «вы:» last", function()
    i18n.set("ru")
    local lines = EnemyPlate.lines(crowd_plate(2))
    eq(#lines, 4, "+N, two immunity lines, you")
    eq(text_of(lines[1]), "+2 ещё", "+N first"); eq(lines[1][1][2], "plain", "plain")
    eq(text_of(lines[2]), "Хобгоблин: не действует Отравление", "an immunity line, without the count")
    eq(text_of(lines[4]), "вы: Режущий (Огр ×0,8; остальные ×1,0)", "you last")
    eq(lines[4][1][2], "you", "light blue")
    eq(#EnemyPlate.lines(crowd_plate(0)), 3, "no +N for 0")
end)

test("without a boss an immunity line per kind that has immunities; under a boss the boss's alone",
    function()
    local lines = EnemyPlate.lines(crowd_plate())
    eq(text_of(lines[1]), "Хобгоблин: не действует Отравление",
        "the hobgoblins': «<name>: не действует <list>», the count left to the table")
    eq(#lines[1], 1, "one segment"); eq(lines[1][1][2], "immune", "grey")
    eq(text_of(lines[2]), "Огр: не действует Сон", "the ogre's; the goblins have none")
    eq(text_of(lines[3]), "вы: Режущий (Огр ×0,8; остальные ×1,0)", "then you")
    -- under a boss: the boss's alone
    lines = EnemyPlate.lines(giant_plate())
    eq(#lines, 2, "the giant's immunities and you")
    eq(text_of(lines[1]), "Норганский великан: не действует Ослепление ?", "the boss's; the ogre's sleep left out")
    eq(text_of(lines[2]), "вы: Режущий ×0,8", "you: the boss's value")
    lines = EnemyPlate.lines(build({ kind(NORGAN, "Гигант", 1, GIANT_BODY), kind(OGRE, "Огр", 1, OGRE_PLAIN, nil,
        enabled_without("Sleep")) }, nil, NORGAN))
    eq(#lines, 0, "a boss with no immunity: no line, not the crowd's")
    -- two rows of one name and state with the same immunities, their counts apart: their line once
    local plate = build({ kind(HOBGOBLIN, "Хобгоблин", 2, HOB_BODY, nil, enabled_without("Poison")),
        kind(HOBGOBLIN + 1, "Хобгоблин", 1, OGRE_PLAIN, nil, enabled_without("Poison")) })
    eq(#plate.rows, 2, "two rows: their numbers differ")
    lines = EnemyPlate.lines(plate)
    eq(#lines, 1, "one immunity line"); eq(text_of(lines[1]), "Хобгоблин: не действует Отравление", "theirs")
end)

test("no you line when you is nil", function()
    local p = crowd_plate()
    p.you = nil
    local lines = EnemyPlate.lines(p)
    eq(#lines, 2, "the immunity lines only")
    for _, line in ipairs(lines) do eq(starts(text_of(line), "вы: "), false, "no you line") end
    eq(#EnemyPlate.rows(p), 5, "the table as before")
end)

test("you: a kind with no value is left out, all ×1 gives the type ×1,0, a boss without a value leaves it alone",
    function()
    local rows = { row(GOBLIN, "Гоблин", 5), row(HOBGOBLIN, "Хобгоблин", 2), row(OGRE, "Огр", 1) }
    local function you_line(you, boss)
        local lines = EnemyPlate.lines({ boss = boss, rows = rows, more = 0, you = you })
        return text_of(lines[#lines])
    end
    eq(you_line({ source = "hits", types = { { jt = "Slash", by_kind = { [GOBLIN] = 1, [OGRE] = 0.8 } },
        { jt = "Magic", by_kind = { [OGRE] = 1.3, [GOBLIN] = 2 } } } }),
        "вы: Режущий (Огр ×0,8; остальные ×1,0) · Магия (Гоблин ×2,0, Огр ×1,3)",
        "each type's kinds in parentheses, without their counts, the others at ×1 after them; the"
            .. " hobgoblin has no value: in neither; the kinds in the rows' order")
    eq(you_line({ source = "weapon", types = { { jt = "Slash", by_kind = { [GOBLIN] = 1, [OGRE] = 1 } } } }),
        "вы: Режущий ×1,0", "all ×1: the type with ×1,0")
    eq(you_line({ source = "weapon", types = { { jt = "Slash", by_kind = {} } } }), "вы: Режущий",
        "no kind with a value: the type alone, no invented ×1")
    eq(you_line({ source = "weapon", types = { { jt = "Blow", by_kind = {} } } }, row(NORGAN, "Гигант", 1)),
        "вы: Дробящий", "a boss with no value: the type alone")
    eq(you_line({ source = "weapon", types = { { jt = "Blow", by_kind = { [NORGAN] = 1 } },
        { jt = "Fire", by_kind = { [NORGAN] = 1.5 }, enchant = true } } }, row(NORGAN, "Гигант", 1)),
        "вы: Дробящий ×1,0 · Огонь (чары) ×1,5", "a boss: its values, with the enchant")
end)

test("the you line from the model always carries a number it knows", function()
    i18n.set("ru")
    local nokken = kind(NOKKEN, "Нёккен", 1, ALL_ONE, nil, enabled_without("Frostbite", "Freeze", "Blind"))
    local ogre = kind(OGRE, "Огр", 1, { Slash = 0.8, Blow = 1, Fire = 1.5 })
    local function you_of(kinds, boss_id)
        local lines = EnemyPlate.lines(build(kinds, { phys = "Slash" }, boss_id))
        return text_of(lines[#lines])
    end
    eq(you_of({ nokken, ogre }), "вы: Режущий (Огр ×0,8; остальные ×1,0)", "the ogre's slash, the others' ×1")
    local lines = EnemyPlate.lines(build({ nokken, ogre }, { phys = "Slash" }))
    eq(#lines[#lines], 1, "one segment"); eq(lines[#lines][1][2], "you", "in the you colour, the ; too")
    eq(you_of({ nokken }), "вы: Режущий ×1,0", "one kind: its number")
    eq(you_of({ nokken, kind(GOBLIN, "Гоблин", 3, ALL_ONE) }), "вы: Режущий ×1,0", "every kind ×1: ×1,0 alone")
    eq(you_of({ nokken, ogre, kind(GOBLIN, "Гоблин", 2) }), "вы: Режущий (Огр ×0,8; остальные ×1,0)",
        "a kind with no table left out")
    eq(you_of({ ogre, kind(GOBLIN, "Гоблин", 2) }), "вы: Режущий (Огр ×0,8)", "no kind at ×1 beside the ogre")
    eq(you_of({ kind(GOBLIN, "Гоблин", 2), kind(HOBGOBLIN, "Хобгоблин", 1) }), "вы: Режущий",
        "no kind with a number: the type alone")
    eq(you_of({ kind(GOBLIN, "Гоблин", 2) }), "вы: Режущий", "one kind without a number: the type alone")
    eq(you_of({ ogre, nokken }, OGRE), "вы: Режущий ×0,8", "a boss: its own number")
end)

test("a boss with no table or an empty body gets no invented ×1,0 on the you line", function()
    i18n.set("ru")
    for _, case in ipairs({ { "no table", nil }, { "an empty body", { chara_id = NORGAN, state = "Normal", body = {},
        parts = {} } } }) do
        local kinds = { { chara_id = NORGAN, name = "Гигант", count = 1, table = case[2] },
            { chara_id = GOBLIN, name = "Гоблин", count = 2 } }
        local plate = PlateModel.new():build(1, kinds, { phys = "Slash", enchant = "Dark" }, NORGAN)
        local lines = EnemyPlate.lines(plate)
        eq(text_of(lines[#lines]), "вы: Режущий · Тьма (чары) ×1,0",
            case[1] .. ": the slash with no number, Dark ×1 everywhere")
        plate = PlateModel.new():build(1, kinds, { phys = "Slash" }, nil)
        lines = EnemyPlate.lines(plate)
        eq(text_of(lines[#lines]), "вы: Режущий", case[1] .. ", no boss: no kind with a number")
    end
end)

test("the texts in English", function()
    i18n.set("en")
    local plate = build({ kind(NORGAN, "Norgan giant", 1, GIANT_BODY, GIANT_PARTS, enabled_without("Blind")),
        kind(GOBLIN, "Goblin", 4) }, { phys = "Slash" }, NORGAN)
    plate.more = 3
    local rows = EnemyPlate.rows(plate)
    eq(row_text(rows[1]), " | Slash Strike Rngd Fire Ice Ltng Holy Mag", "the header")
    eq(row_text(rows[2]), "Norgan giant | 0.8 0.8 0.8 1.0 0.4 0.8 0.8 0.8", "the English decimal mark")
    eq(row_text(rows[3]), "  Weak Point | 1.5 1.5 · 1.2 0.6 · · ·", "the weak point")
    eq(row_text(rows[4]), "  Head | · · · 1.2 · · · ·", "the head")
    eq(row_text(rows[5]), "Goblin ×4 | No Data", "no table read")
    local lines = EnemyPlate.lines(plate)
    eq(text_of(lines[1]), "+3 more", "+N")
    eq(text_of(lines[2]), "Norgan giant: immune to Blindness ?", "the immunities")
    eq(text_of(lines[3]), "you: Slash ×0.8", "you")
    lines = EnemyPlate.lines(build({ kind(GOBLIN, "Goblin", 5, ALL_ONE), kind(OGRE, "Ogre", 1, OGRE_PLAIN) },
        { phys = "Slash", enchant = "Fire" }))
    eq(text_of(lines[1]), "you: Slash (Ogre ×0.8; others ×1.0) · Fire (enchant) (Ogre ×1.5; others ×1.0)",
        "the others, the enchant")
    i18n.set("ru")
end)

test("rows and lines never raise on odd plates", function()
    local odd = { n = 3, nil, {}, { rows = 5, more = "x", you = 7, boss = "x" } }
    for i = 1, odd.n do
        eq(#EnemyPlate.rows(odd[i]), 0, "no table " .. i); eq(#EnemyPlate.lines(odd[i]), 0, "no lines " .. i)
    end
    local rows = EnemyPlate.rows({ rows = { row(nil, nil, nil), 5 }, more = 0 })
    eq(#rows, 1, "a row that is not one is skipped; a nameless row is still a row")
    eq(row_text(rows[1]), "? | нет данных", "named «?»")
    -- odd fields: a body value that is not a number, part rows that are not rows, a status that is not a name
    rows = EnemyPlate.rows({ rows = { row(1, "Огр", 1, { known = true, immune = { 5, "Sleep" },
        body = { Fire = "x", Ice = 0 / 0, Slash = 1.5 },
        part_rows = { 5, { kind = "tail", mult = {} }, { kind = "head", mult = 7 }, { kind = "weak", mult = {
            Blow = "y", Fire = 2 } } } }), row(2, "Гоблин", 1, { body = 9 }) } })
    eq(#rows, 4, "the header, the ogre, its one part row, the goblins")
    eq(row_text(rows[2]), "Огр | 1,5 ? ? ? ? ? ? ?", "the number only")
    eq(row_text(rows[3]), "  слабое место | · · · 2,0 · · · ·", "the weak row; the odd ones skipped")
    eq(row_text(rows[4]), "Гоблин | нет данных", "a body that is not a table: no data")
    eq(text_of(EnemyPlate.lines({ rows = { row(1, "Огр", 1, { immune = { 5, "Sleep" } }) } })[1]),
        "Огр: не действует Сон", "the status that is a name")
end)

-- The place ------------------------------------------------------------------------------------------------

test("place with a boss: the right edge 24 px × scale left of the bar's left end, the top 37 units above its middle",
function()
    EnemyPlate.reset()
    eq(EnemyPlate.GAP, 24, "GAP"); eq(EnemyPlate.ABOVE, 37, "ABOVE")
    for _, case in ipairs({ { 1920, 1080, FULL_HD, 1 }, { 1920, 1080, FULL_HD, 1.5 }, { 3440, 1440, WIDE, 1.18 } }) do
        local dw, dh, bar, scale = case[1], case[2], case[3], case[4]
        local what = dw .. " × " .. dh .. " at scale " .. scale
        local x, y = EnemyPlate.place(300, 80, bar, dw, dh, scale, 1)
        local left, middle = EnemyBars.boss_left(bar, dw, dh)
        near(x + 300, left - 24 * scale, 0.5, "the right edge at " .. what)
        near(y, middle - 37 * dh / 1080, 0.5, "the top at " .. what)
        eq(x, round(x), "a whole pixel"); eq(y, round(y), "a whole pixel")
    end
    -- the bar's base not read: where the game has the bar
    local x = EnemyPlate.place(300, 80, {}, 1920, 1080, 1, 1)
    eq(x, 564 - 24 - 300, "no base: 396 units left of the centre")
end)

test("place without a boss: centred on the display, the top where the boss bar's name would be", function()
    EnemyPlate.reset()
    local x, y = EnemyPlate.place(360, 80, nil, 1920, 1080, 1, 1)
    eq(x, 960 - 180, "centred"); near(y, 109.5 - 37, 0.5, "the top at (BOSS_MIDDLE - 37) units")
    x, y = EnemyPlate.place(360, 80, nil, 1920, 1080, 2, 1)
    eq(x, 960 - 180, "the scale does not move it")
    near(y, 109.5 - 37, 0.5, "nor its top")
end)

test("boss placement holds 1 s after the bar goes", function()
    EnemyPlate.reset()
    eq(EnemyPlate.HOLD, 1, "HOLD")
    local bx, by = EnemyPlate.place(300, 80, FULL_HD, 1920, 1080, 1, 5)
    local x, y = EnemyPlate.place(300, 80, nil, 1920, 1080, 1, 5.5)
    eq(x, bx, "half a second later: still by the bar"); eq(y, by, "and its top")
    x, y = EnemyPlate.place(300, 80, nil, 1920, 1080, 1, 6)
    eq(x, bx, "a second later: still")
    x, y = EnemyPlate.place(300, 80, nil, 1920, 1080, 1, 6.1)
    eq(x, 960 - 150, "after that: centred"); near(y, 109.5 - 37, 0.5, "at the top")
    -- the bar back: by it again, and the hold starts anew
    EnemyPlate.place(300, 80, FULL_HD, 1920, 1080, 1, 7)
    x = EnemyPlate.place(300, 80, nil, 1920, 1080, 1, 7.9)
    eq(x, bx, "held again")
    -- reset forgets the bar
    EnemyPlate.place(300, 80, FULL_HD, 1920, 1080, 1, 8)
    EnemyPlate.reset()
    x = EnemyPlate.place(300, 80, nil, 1920, 1080, 1, 8.1)
    eq(x, 960 - 150, "forgotten")
end)

test("never off screen: a wide plate, or a boss bar near the left edge, keeps x at 0", function()
    EnemyPlate.reset()
    local x = EnemyPlate.place(2000, 80, FULL_HD, 1920, 1080, 1, 1)
    eq(x, 0, "a plate wider than the room left of the bar")
    x = EnemyPlate.place(300, 80, { x = 100, y = 109.5, width = 776 }, 1920, 1080, 1, 1)
    eq(x, 0, "a bar near the left edge")
    x = EnemyPlate.place(300, 80, { x = 332, y = 109.5, width = 776 }, 1920, 1080, 1, 1)
    eq(x, 8, "just enough room: 332 - 24 - 300")
    x = EnemyPlate.place(5000, 80, nil, 1920, 1080, 1, 1)
    eq(x, 0, "centred but wider than the display")
end)

test("displays 3440 × 1440 and 1280 × 720: x at least 0, centred by the display's width", function()
    for _, display in ipairs({ { 3440, 1440 }, { 1280, 720 }, { 1920, 1080 }, { 2560, 1080 } }) do
        EnemyPlate.reset() -- the boss bar held from the display before
        local dw, dh = display[1], display[2]
        local x, y = EnemyPlate.place(300, 80, nil, dw, dh, 1, 1)
        eq(x, round(dw / 2 - 150), "centred on " .. dw); eq(x >= 0, true, "on screen")
        near(y, (109.5 - 37) * dh / 1080, 0.5, "the top × H / 1080 on " .. dh)
        x = EnemyPlate.place(300, 80, {}, dw, dh, 1, 1)
        near(x + 300, dw / 2 - 396 * dh / 1080 - 24, 0.5, "by the boss bar where the game has it on " .. dw)
        eq(x >= 0, true, "on screen")
        x = EnemyPlate.place(dw * 2, 80, {}, dw, dh, 1, 1)
        eq(x, 0, "too wide: at 0 on " .. dw)
    end
end)

-- The drawing ----------------------------------------------------------------------------------------------

-- One frame; a drawing error fails the test.
local function draw(plate, s, boss, t)
    rec.clear()
    local err = EnemyPlate.draw(plate, s, boss, t)
    if err then error("draw failed: " .. err, 2) end
end

local function texts()
    return rec.calls_of("text")
end

-- The first text drawn that reads `text`, nil without one.
local drawn = rec.find_text

-- The plate's backing this frame.
local function backing()
    return rec.calls_of("back")[1]
end

local function right_of(c) return c.x + width(c.text, c.px) end

-- Every text of this frame inside the backing, `pad` px from both its edges.
local function inside(back, pad, what)
    for _, c in ipairs(texts()) do
        eq(c.x >= back.x0 + pad - 0.5 and right_of(c) <= back.x1 - pad + 1, true, "inside: " .. c.text .. what)
    end
end

-- The middle of each line drawn, in order (the texts of one line share it, whatever their sizes).
local function line_middles()
    local list, last = {}, nil
    for _, c in ipairs(texts()) do
        local y = c.y + 0.485 * c.px
        if last == nil or math.abs(y - last) > 1 then list[#list + 1] = y end
        last = y
    end
    return list
end

test("the plate: the table and the lines below it on the game's soft backing, each text once, in their order",
function()
    for _, size in ipairs({ 1, 1.5 }) do
        local s = fresh({ enemy_plate_size = size })
        local plate, what = giant_plate(), " at size " .. size
        draw(plate, s, nil, 1)
        local back = rec.calls[1]
        eq(back.fn, "back", "the backing first"); eq(#rec.calls_of("back"), 1, "one")
        eq(back.color, nil, "the game's, not the meter's darker one"); eq(back.alpha, nil, "all of it")
        for _, c in ipairs(rec.calls) do eq(c.layer, "back", "under every window") end
        local want = {}
        for _, r in ipairs(EnemyPlate.rows(plate)) do
            if r.label then want[#want + 1] = r.label[1] end
            for _, c in ipairs(r.cells or {}) do want[#want + 1] = c[1] end
        end
        for _, l in ipairs(EnemyPlate.lines(plate)) do want[#want + 1] = text_of(l) end
        eq(table.concat(rec.texts(), "|"), table.concat(want, "|"), "the texts")
        for _, c in ipairs(texts()) do eq(c.style, "scene", "the style of texts over the world") end
        -- its size: the layout's, and the padding
        local px = 14 / 1.2 * size -- the game's font 14 px high
        local pad = 13 * math.min(1, size) -- it does not grow with the letters
        local L = EnemyPlate.layout(plate, 1920 - 16 - 26, px, measure_at, 14 / 1.2)
        eq(#L.lines, 8, "the header, five rows of the kinds, the immunities, you")
        near(back.x1 - back.x0, L.w + 2 * pad, 1, "13 px on both sides" .. what)
        near(back.y1 - back.y0, L.h + 2 * pad, 1, "12 px above, 14 below" .. what)
        local x, y = EnemyPlate.place(back.x1 - back.x0, back.y1 - back.y0, nil, 1920, 1080, pad / 13, 1)
        eq(back.x0, x, "at the place's x"); eq(back.y0, y, "and y")
        inside(back, pad, what)
        -- the header: smaller, on its columns' right edges, a bronze line between it and the first row
        local head, name, cell = drawn("Реж"), drawn("Норганский великан"), drawn("0,8")
        near(name.px, px, 1e-9, "a name" .. what); near(head.px, px * 0.84, 1e-9, "the header smaller" .. what)
        near(drawn("вы: Режущий ×0,8").px, px * 0.92, 1e-9, "the lines below too" .. what)
        near(name.x, back.x0 + pad, 0.5, "the names at the padding" .. what)
        near(right_of(head), right_of(cell), 1e-6, "right-aligned with its column"); eq(cell.y, name.y, "one line")
        local tops = line_middles()
        eq(#tops, 8, "eight lines")
        for i = 2, 8 do near(tops[i] - tops[i - 1], px + 12.7 * px / 14, 1, "one pitch apart" .. what) end
        local line = rec.calls_of("line")
        eq(#line, 1, "one bronze line")
        eq(line[1].y > head.y + head.px and line[1].y < name.y, true, "under the header")
        eq(line[1].x0 >= back.x0 and line[1].x1 <= back.x1, true, "inside the backing")
    end
end)

test("the best of a row is underlined: a line under its digits, as wide, in its colour", function()
    local s = fresh()
    draw(giant_plate(), s, nil, 1)
    local marked = {}
    for _, u in ipairs(rec.calls_of("add_rect_filled")) do
        eq(u.y1 - u.y0, 1, "1 px high")
        local under
        for _, c in ipairs(texts()) do
            local d = u.y0 - (c.y + c.px)
            if math.abs(c.x - u.x0) < 1e-6 and d >= 0 and d < 4 then under = c end
        end
        eq(under ~= nil, true, "right under a text")
        near(u.x1, right_of(under), 1e-6, "as wide as its digits: " .. under.text)
        eq(u.color, under.color, "in its colour: " .. under.text)
        marked[#marked + 1] = under.text
    end
    eq(table.concat(marked, " "), "1,0 1,5 1,5 1,2 0,75 1,2",
        "the giant's Fire, its weak point's Slash and Blow, its head's Fire, the ogre's Thunder, its weak point's")
end)

test("the plate's colours", function()
    local s = fresh()
    draw(crowd_plate(1), s, nil, 1)
    local function color(text) return drawn(text).color end
    eq(color("Гоблин ×5"), WHITE, "a name warm white"); eq(color("1,2"), WEAK, "weak: green")
    eq(color("0,8"), RESIST, "resisted: red"); eq(color("1,0"), WHITE, "×1,0 like a name")
    eq(color("Реж"), GREY, "the header a faint beige"); eq(color("голова"), DIM, "a part's label dimmer than a name")
    eq(color("·"), GREY, "«·» as the header"); eq(color("нет данных"), GREY, "no data too")
    eq(color("Огр: не действует Сон"), DIM, "an immunity line"); eq(color("+1 ещё"), DIM, "+N")
    eq(color("вы: Режущий (Огр ×0,8; остальные ×1,0)"), YOU, "you: blue")
end)

test("the size: the game's font 14 px high × enemy_plate_size, 1 without the setting; the padding only down", function()
    -- the crowd's table is 27.67 px wide per px of font; at 70 px (1937 px) it is wider than the display less the
    -- margins and the padding of 100 % (1920 - 16 - 26): drawn at 67 px, the largest whole size that fits
    for _, case in ipairs({ { nil, 14 / 1.2 }, { 1, 14 / 1.2 }, { 2, 28 / 1.2 }, { 0.75, 8.75 }, { 6, 67 } }) do
        local s = fresh()
        s.values.enemy_plate_size = case[1]
        draw(crowd_plate(), s, nil, 1)
        local what = "size " .. tostring(case[1])
        local back, name, tops = backing(), drawn("Гоблин ×5"), line_middles()
        near(name.px, case[2], 1e-9, "drawn at " .. what)
        near((back.x0 + back.x1) / 2, 960, 1, "centred at " .. what)
        near(name.x, back.x0 + 13 * math.min(1, case[1] or 1), 0.5, "the padding at " .. what)
        near(tops[2] - tops[1], case[2] * (1 + 12.7 / 14), 1, "the lines' pitch grows with the font at " .. what)
    end
end)

test("without a boss bar the plate is centred at the top; the boss place holds a second", function()
    local s = fresh()
    draw(crowd_plate(), s, nil, 1)
    local back = backing()
    near((back.x0 + back.x1) / 2, 960, 1, "centred"); near(back.y0, 109.5 - 37, 0.5, "at the top")
    draw(giant_plate(), s, FULL_HD, 5)
    back = backing()
    near(back.x1, 564 - 24, 0.5, "by the boss bar")
    draw(giant_plate(), s, nil, 5.5)
    back = backing()
    near(back.x1, 564 - 24, 0.5, "still, half a second after the bar went")
    draw(giant_plate(), s, nil, 6.5)
    back = backing()
    near((back.x0 + back.x1) / 2, 960, 1, "centred again")
end)

test("nothing at all for a plate without lines", function()
    local s = fresh()
    draw({ rows = {}, more = 0 }, s, nil, 1)
    eq(#rec.calls, 0, "nothing drawn")
    draw(nil, s, nil, 1)
    eq(#rec.calls, 0, "no plate: nothing either")
end)

test("draw never raises", function()
    local s = fresh()
    local plate = giant_plate()
    local text = rec.back.text
    rec.back.text = function() error("draw list broke") end
    local err = EnemyPlate.draw(plate, s, FULL_HD, 1)
    rec.back.text = text
    eq(type(err), "string", "the error comes back")
    rec.clear()
    eq(type(EnemyPlate.draw(plate, nil, nil, 1)), "string", "no settings")
    eq(#rec.calls, 0, "nothing drawn")
    eq(EnemyPlate.draw(plate, { values = { enemy_plate_size = "big" } }, nil, 1), nil, "a size that is not a number")
    near(drawn("Норганский великан").px, 14 / 1.2, 1e-9, "is 1")
    draw(plate, s, 5, 1)
    eq(#texts() > 0, true, "a boss that is not a bar: drawn where the game has the bar")
    draw(plate, s, FULL_HD, nil)
    eq(#texts() > 0, true, "no time: drawn")
    ui.display = nil
    draw(plate, s, FULL_HD, 1)
    eq(#rec.calls, 0, "a display of no known size: nothing")
end)

-- The room and the wrapping --------------------------------------------------------------------------------

-- The stub's width of `text` at 14 px: 7 px per character.
local function measure(text)
    return width(text, 14)
end

-- The lines of `lines` as "text" or "text (indented)".
local function shapes(lines)
    local out = {}
    for _, line in ipairs(lines) do out[#out + 1] = text_of(line) .. (line.indent and " (indented)" or "") end
    return table.concat(out, "|")
end

-- A plate with no table: a boss with no body and these immunities, and this "you" line.
local function no_table(immune, you)
    return { boss = row(NORGAN, "Гигант", 1, { immune = immune }), rows = {}, more = 0, you = you }
end

-- Blunt, then an enchant of fire, neither with a number: "вы: Дробящий · Огонь (чары)", 189 px; and with
-- the giant's numbers, "вы: Дробящий ×1,0 · Огонь (чары) ×1,5", 259 px.
local BLUNT_FIRE = { source = "weapon", types = { { jt = "Blow", by_kind = {} },
    { jt = "Fire", by_kind = {}, enchant = true } } }
local BLUNT_FIRE_N = { source = "weapon", types = { { jt = "Blow", by_kind = { [NORGAN] = 1 } },
    { jt = "Fire", by_kind = { [NORGAN] = 1.5 }, enchant = true } } }

test("room: from the left margin to 24 px before the boss bar; the display less the margins without one", function()
    EnemyPlate.reset()
    eq(EnemyPlate.MARGIN, 8, "MARGIN")
    eq(EnemyPlate.room(FULL_HD, 1920, 1080, 1, 1), 564 - 24 - 8, "by the bar at scale 1")
    eq(EnemyPlate.room(FULL_HD, 1920, 1080, 1.5, 1), 564 - 36 - 12, "the gap and the margin × scale")
    near(EnemyPlate.room(WIDE, 3440, 1440, 1, 1), 665.3 * 3440 / 1920 - 32, 1e-9, "3440 × 1440")
    eq(EnemyPlate.room({}, 1920, 1080, 1, 1), 564 - 32, "a bar that could not be read: where the game has it")
    eq(EnemyPlate.room({ x = 10, y = 109.5, width = 776 }, 1920, 1080, 1, 1), 0,
        "a bar at the edge: no room, never below 0")
    -- the bar held a second, like the place
    EnemyPlate.room(FULL_HD, 1920, 1080, 1, 5)
    eq(EnemyPlate.room(nil, 1920, 1080, 1, 5.5), 532, "held half a second after the bar went")
    eq(EnemyPlate.room(nil, 1920, 1080, 1, 6.1), 1920 - 16, "then the display less the margins")
    eq(EnemyPlate.room(nil, 1280, 720, 2, 7), 1280 - 32, "the margins × scale")
end)

test("wrap: a line below the table too wide breaks at its · joints onto indented lines", function()
    local plate = no_table({}, BLUNT_FIRE)
    eq(shapes(EnemyPlate.wrap(plate, 400, 14, measure)), "вы: Дробящий · Огонь (чары)",
        "wide enough: as EnemyPlate.lines gives it")
    -- 180 px: "вы: Дробящий" is 84 px, the joint and "Огонь (чары)" would make 189
    local lines = EnemyPlate.wrap(plate, 180, 14, measure)
    eq(shapes(lines), "вы: Дробящий|Огонь (чары) (indented)", "broken at the joint, the joint dropped")
    eq(lines[2][1][2], "you", "the piece moved down keeps its colour")
    -- the continuation line's room is one em smaller: 84 px fit 98 - 14, not 97 - 14
    eq(shapes(EnemyPlate.wrap(plate, 98, 14, measure)), "вы: Дробящий|Огонь (чары) (indented)", "fits")
    eq(shapes(EnemyPlate.wrap(plate, 97, 14, measure)), "вы: Дробящий|Огонь (чар… (indented)",
        "cut to the room left")
end)

test("wrap: a list's comma stays at the end of the line broken, no line wider than the room", function()
    local plate = no_table({ "Poison", "Sleep", "Freeze" })
    -- "Гигант: не действует Отравление, Сон" is 252 px; with its "," 259, with ", Ледяные оковы" 357
    local lines = EnemyPlate.wrap(plate, 260, 14, measure)
    eq(shapes(lines), "Гигант: не действует Отравление, Сон,|Ледяные оковы (indented)", "the comma kept")
    eq(#lines[1], 1, "one segment: the list and its comma in one colour")
    eq(lines[1][1][2], "immune", "the list grey, its comma too")
    eq(lines[2][1][2], "immune", "the piece moved down grey too")
    -- the comma goes when it would make the line wider than the room: no line is ever wider
    lines = EnemyPlate.wrap(plate, 252, 14, measure)
    eq(shapes(lines), "Гигант: не действует Отравление, Сон|Ледяные оковы (indented)", "252 px: the comma would be 259")
    plate = no_table(every_status(), BLUNT_FIRE)
    for w = 60, 400, 7 do
        for i, line in ipairs(EnemyPlate.wrap(plate, w, 14, measure)) do
            local lw = (line.indent and 14 or 0)
            for _, seg in ipairs(line) do lw = lw + measure(seg[1]) end
            eq(lw <= w, true, "line " .. i .. " within " .. w .. " px: " .. text_of(line))
        end
    end
end)

test("wrap: the you line's ; stays at the end of the line broken, in the you colour", function()
    local plate = { rows = { row(GOBLIN, "Гоблин", 5), row(HOBGOBLIN, "Хобгоблин", 2), row(OGRE, "Огр", 1) },
        more = 0, you = { source = "weapon", types = { { jt = "Slash", by_kind = { [GOBLIN] = 1, [HOBGOBLIN] = 1,
        [OGRE] = 0.8 } } } } }
    -- "вы: Режущий (Огр ×0,8" is 147 px, with its ";" 154, with "; остальные ×1,0)" 266
    local lines = EnemyPlate.wrap(plate, 160, 14, measure)
    local n = #lines
    eq(shapes({ lines[n - 1], lines[n] }), "вы: Режущий (Огр ×0,8;|остальные ×1,0) (indented)", "the ; kept")
    for i = n - 1, n do
        eq(#lines[i], 1, "one segment"); eq(lines[i][1][2], "you", "in the you colour, the ; too")
    end
    lines = EnemyPlate.wrap(plate, 150, 14, measure)
    n = #lines
    eq(shapes({ lines[n - 1], lines[n] }), "вы: Режущий (Огр ×0,8|остальные ×1,0) (indented)",
        "150 px: the ; would be 154, it goes")
end)

test("wrap: a piece too wide is cut with …", function()
    local plate = { boss = row(GOBLIN, string.rep("Д", 30), 1, { immune = { "Sleep" } }), rows = {}, more = 0 }
    -- "ДД…Д: не действует Сон" is 48 characters, 336 px
    local lines = EnemyPlate.wrap(plate, 100, 14, measure)
    eq(shapes(lines), string.rep("Д", 13) .. "…", "13 characters and the ellipsis: 98 px")
    eq(measure(lines[1][1][1]) <= 100, true, "within the room")
    eq(lines[1][1][2], "immune", "its colour kept")
    -- nothing fits: the ellipsis alone, never nothing
    lines = EnemyPlate.wrap(plate, 3, 14, measure)
    eq(lines[1][1][1], "…", "the ellipsis alone")
end)

-- The layout and the fit -----------------------------------------------------------------------------------

-- The segment of a layout line that reads `text`, nil without one.
local function seg_of(line, text)
    for _, s in ipairs(line) do
        if s[1] == text then return s end
    end
    return nil
end

test("layout: each column right-aligned, as wide as its widest header or cell; the names left-aligned", function()
    i18n.set("ru")
    eq(EnemyPlate.COL_GAP, 13, "COL_GAP"); eq(EnemyPlate.NAME_GAP, 20, "NAME_GAP")
    local L = EnemyPlate.layout(giant_plate(), 1000, 14, measure_at)
    eq(L.px, 14, "the set size: it fits")
    -- the name column: the widest label, "Норганский великан" (126 px); the columns from 126 + 20 px. A character of a
    -- cell is 7 px, one of a header 7 × 0.84: Реж as wide as "0,8", Дроб 4 of the header's, Стрел and Огонь 5, Лёд as
    -- "0,4", Молн as the ogre's "0,75", Свет 4, Маг as "0,8"; 13 px between two
    local h, right, rights = 7 * 0.84, 126 + 20 - 13, {}
    for i, w in ipairs({ 21, 4 * h, 5 * h, 5 * h, 21, 28, 4 * h, 21 }) do
        right = right + 13 + w
        rights[i] = right
    end
    local header = L.lines[1]
    for i, s in ipairs(header) do
        near(s.x + s.w, rights[i], 1e-6, "header " .. s[1] .. " right-aligned"); eq(s.k, 0.84, "smaller")
    end
    eq(L.lines[2][1].x, 0, "the giant's name at the left"); eq(L.lines[2][1][1], "Норганский великан", "whole")
    eq(L.lines[3][1].x, 14, "a part label an em in"); eq(L.lines[3][1][1], "слабое место", "its text")
    for row_i = 2, 6 do
        local line = L.lines[row_i]
        for i = 2, #line do near(line[i].x + line[i].w, rights[i - 1], 1e-6, "row " .. row_i .. " cell " .. i - 1) end
    end
    near(seg_of(L.lines[3], "·").x, rights[3] - 7, 1e-6, "«·» right-aligned too")
    eq(L.lines[2][5].under, true, "the giant's Fire underlined"); eq(L.lines[2][4].under, nil, "its Shoot not")
    near(L.w, rights[8], 1e-6, "as wide as the table: the lines below are narrower")
    eq(L.lines[7][1][1], "Норганский великан: не действует Ослепление ?", "the immunities")
    near(L.lines[7][1].w, 45 * 7 * 0.92, 1e-6, "a little smaller too")
    eq(L.lines[7][1].x, 0, "at the left"); eq(L.lines[8][1][1], "вы: Режущий ×0,8", "you last")
    eq(L.line_h, 14, "the line's height"); eq(L.gap, 12.7, "the gap")
    near(L.h, 8 * 14 + 7 * 12.7, 1e-9, "eight lines")
    -- a cell wider than its header widens its column
    L = EnemyPlate.layout(build({ kind(OGRE, "Огр", 1, { Slash = 12.5, Blow = 1, Shoot = 1, Fire = 1, Ice = 1,
        Thunder = 1, Light = 1, Magic = 1 }) }), 1000, 14, measure_at)
    eq(L.lines[2][2][1], "12,5", "the ogre's slash"); near(L.lines[2][2].x, 21 + 20, 1e-6, "from the name's end")
    near(L.lines[1][1].x, 21 + 20 + 28 - 3 * h, 1e-6, "the header right-aligned in the 4-character column")
    -- no data: the note at the columns' left
    L = EnemyPlate.layout(build({ kind(GOBLIN, "Гоблин", 3), kind(OGRE, "Огр", 1, ALL_ONE) }), 1000, 14, measure_at)
    eq(L.lines[2][2][1], "нет данных", "the goblins' note"); eq(L.lines[2][2].x, 63 + 20, "at the columns' left")
end)

test("layout: a name wider than 14 em is cut with …, its count kept", function()
    eq(EnemyPlate.NAME_EM, 14, "NAME_EM")
    local plate = build({ kind(GOBLIN, string.rep("Д", 30), 2, ALL_ONE), kind(OGRE, string.rep("Г", 28), 1, ALL_ONE) })
    local L = EnemyPlate.layout(plate, 2000, 14, measure_at)
    eq(L.lines[2][1][1], string.rep("Д", 24) .. "… ×2", "the name cut, the count kept: 196 px, 14 em")
    eq(L.lines[2][1].w, 196, "14 em")
    eq(L.lines[3][1][1], string.rep("Г", 28), "196 px: whole")
    near(L.lines[2][2].x, 196 + 20, 1e-6, "the columns after 14 em")
    -- at 28 px, 14 em is 392 px: the same characters
    L = EnemyPlate.layout(plate, 4000, 28, measure_at)
    eq(L.lines[2][1][1], string.rep("Д", 24) .. "… ×2", "at 28 px")
end)

test("layout: a table wider than the room is laid out at the largest whole-pixel size that fits", function()
    eq(EnemyPlate.MIN_FIT, 0.5, "MIN_FIT")
    local plate = giant_plate() -- 433.84 px at 14 px: 30.99 px per px of font
    eq(EnemyPlate.layout(plate, 434, 14, measure_at).px, 14, "434 px: it fits at the set size")
    local L = EnemyPlate.layout(plate, 420, 14, measure_at)
    eq(L.px, 13, "420 px: 13 px (402.9 px)"); eq(L.w <= 420, true, "and fits: " .. L.w)
    L = EnemyPlate.layout(plate, 300, 14, measure_at)
    eq(L.px, 9, "300 px: 9 px (278.9 px), 10 is 309.9 px"); eq(L.w <= 300, true, "fits: " .. L.w)
    eq(L.lines[2][1][1], "Норганский великан", "no name cut")
    eq(L.line_h, 9, "the lines at the font size"); near(L.gap, 12.7 * 9 / 14, 1e-9, "the gap with them")
    eq(L.lines[7][1][1], "Норганский великан: не действует Ослепление ?", "the line below in one (186 px)")
    -- a set size that is not whole: the whole sizes under it
    eq(EnemyPlate.layout(plate, 440, 15.4, measure_at).px, 14, "15.4 px set, 440 px: 14 px (15 is 464.8 px)")
    eq(EnemyPlate.layout(plate, 470, 15.4, measure_at).px, 15, "470 px: 15 px (15.4 is 477.2 px)")
end)

test("layout: the floor is 7 px above 14 px, 50 % at 14 px and below; then the names give way", function()
    local plate = giant_plate()
    -- at 7 px the table is 216.9 px, its columns and gap 153.9: the names get 36.1 px, an em less when indented
    local L = EnemyPlate.layout(plate, 190, 14, measure_at)
    near(L.px, 7, 1e-9, "50 %")
    eq(L.lines[2][1][1], "Норгански…", "the giant cut"); eq(L.lines[3][1][1], "слабое …", "the label too")
    eq(L.lines[4][1][1], "голова", "a label that fits whole"); eq(L.lines[5][1][1], "Снежный о…", "the ogre cut")
    eq(L.w <= 190, true, "it fits: " .. L.w)
    -- the columns alone wider than the room: no smaller than 50 %
    L = EnemyPlate.layout(plate, 100, 14, measure_at)
    near(L.px, 7, 1e-9, "still 50 %"); eq(L.w > 100, true, "wider than the room: " .. L.w)
    eq(L.lines[2][1][1], "…", "the names down to the ellipsis")
    -- above 14 px the floor stays 7 px: 28 and 84 px set go down as far as 14 px does
    for _, px in ipairs({ 28, 84 }) do
        L = EnemyPlate.layout(plate, 190, px, measure_at)
        eq(L.px, 7, px .. " px set: 7 px, not " .. px / 2)
        eq(L.lines[2][1][1], "Норгански…", px .. " px set: the same cut as at 14")
    end
    -- below 14 px, 50 % of the set size
    eq(EnemyPlate.layout(plate, 100, 10, measure_at).px, 5, "10 px set: 5 px")
    near(EnemyPlate.layout(plate, 100, 8.4, measure_at).px, 4.2, 1e-9,
        "8.4 px set: 4.2 px, under its whole sizes")
end)

test("layout: a size over the usual one has no smaller letters and no more cut, however little room", function()
    local plate, usual = giant_plate(), 14 / 1.2 -- the table is 30.99 px wide per px of font
    -- 365 px: the usual size fits (361.5 px), 12 px do not
    for _, px in ipairs({ usual, 12, 12.25, 2 * usual }) do
        near(EnemyPlate.layout(plate, 365, px, measure_at, usual).px, usual, 1e-9, px .. " px set: the usual size")
    end
    -- where 12 px fit, one between has the usual size too, or 12 px set would be larger than it
    near(EnemyPlate.layout(plate, 380, 12.5, measure_at, usual).px, 12, 1e-9, "12.5 px do not fit on 380 px: 12")
    near(EnemyPlate.layout(plate, 390, 12.5, measure_at, usual).px, 12, 1e-9, "nor do 13: 12, though 12.5 would")
    -- so little that the labels are cut: at the usual size's floor
    local L = EnemyPlate.layout(plate, 170, usual, measure_at, usual)
    near(L.px, usual / 2, 1e-9, "50 % of the usual size"); eq(L.lines[2][1][1]:find("…$") ~= nil, true, "cut")
    for _, px in ipairs({ 14, 2 * usual }) do
        local larger = EnemyPlate.layout(plate, 170, px, measure_at, usual)
        near(larger.px, L.px, 1e-9, px .. " px set: no larger")
        eq(larger.lines[2][1][1], L.lines[2][1][1], px .. " px set: as much of the name")
    end
end)

test("draw: a table wider than the room is drawn smaller and stays left of the bar, on screen at 50 %", function()
    local s = fresh()
    s.values.enemy_plate_size = 2
    -- by FULL_HD the room is 532 px, 506 between the paddings; the giant's table is 723 px at the set 23.3 px
    draw(giant_plate(), s, FULL_HD, 1)
    local back = backing()
    eq(drawn("Норганский великан").px, 16, "16 px: 495.8 px, 17 is 526.8")
    eq(back.x1 <= 564 - 24, true, "left of the bar"); eq(back.x0 >= 8, true, "past the margin")
    inside(back, 13, "")
    -- a bar near the left edge: 42 px between the paddings, less than the columns alone at half the size
    s.values.enemy_plate_size = 1
    draw(giant_plate(), s, { x = 100, y = 109.5, width = 776 }, 2)
    back = backing()
    near(drawn("0,8").px, 14 / 1.2 / 2, 1e-9, "50 %, no smaller")
    eq(back.x0 >= 0, true, "on screen at the left"); eq(back.x1 <= 1920, true, "and at the right")
end)

test("under FULL_HD's bar at in-range sizes the plate stays left of the bar, its margin kept", function()
    -- the giant, and the giant ×2 "Angry" (its label cut to 14 em, the count and the state kept), the largest there are
    local angry = build({ in_state(NORGAN, "Норганский великан", 2, GIANT_BODY, "Angry", GIANT_PARTS,
        enabled_without("Blind")), kind(SNOW_OGRE, "Снежный огр", 1, OGRE_BODY, OGRE_PARTS) }, { phys = "Slash" },
        NORGAN)
    local cases = { { 2, giant_plate(), 16, "the giant" }, { 3, giant_plate(), 16, "the giant" },
        { 1.5, angry, 14, "the giant ×2 «в ярости»" }, { 3, angry, 14, "the giant ×2 «в ярости»" } }
    for _, case in ipairs(cases) do
        local size, what = case[1], case[4] .. " at size " .. case[1]
        local s = fresh({ enemy_plate_size = size })
        draw(case[2], s, FULL_HD, 1)
        local back = backing()
        near(drawn("0,8").px, case[3], 1e-9, "drawn at " .. case[3] .. " px: " .. what)
        eq(back.x1 <= 564 - 24, true, "the right edge before the bar: " .. back.x1 .. ", " .. what)
        eq(back.x0 >= 8, true, "the margin kept: " .. back.x0 .. ", " .. what)
        inside(back, 13, ", " .. what)
        if case[2] == angry then
            eq(drawn("Норганский ве… ×2 (в ярости)") ~= nil, true,
                "the label cut to 14 em, its count and state kept: " .. what)
        end
    end
end)

test("never covers the bar: a boss immune to every status at sizes 1 to 3 stays left of the bar, on screen", function()
    local plate = giant_plate()
    plate.boss.immune = every_status()
    for _, size in ipairs({ 1, 2, 3 }) do
        local s = fresh()
        s.values.enemy_plate_size = size
        draw(plate, s, FULL_HD, 1)
        local back = backing()
        local what = " at size " .. size
        eq(back.x1 <= 564 - 24, true, "the right edge before the bar" .. what)
        eq(back.x0 >= 8, true, "the left edge on screen, past the margin" .. what)
        eq(#line_middles() > 6 + 2, true, "the immunity line wrapped" .. what)
        inside(back, 13, what)
    end
end)

test("never off screen without a boss: 1280 × 720 at size 3, a crowd with long lines", function()
    local s = fresh()
    ui.display = { x = 1280, y = 720 }
    s.values.enemy_plate_size = 3
    local plate = crowd_plate()
    plate.rows[2].immune = every_status()
    draw(plate, s, nil, 1)
    local back = backing()
    eq(back.x0 >= 8, true, "the left edge past the margin")
    eq(back.x1 <= 1280 - 8, true, "the right edge before it")
    near((back.x0 + back.x1) / 2, 640, 1, "centred")
    eq(#line_middles() > 5 + 3, true, "the immunity line wrapped")
    inside(back, 13, "")
    ui.display = { x = 1920, y = 1080 }
end)

test("a wrapped line keeps its colour and its continuation lines sit one em in", function()
    local s = fresh()
    -- a bar whose room, 158 px, holds "вы: Дробящий" (64 px) and the padding, not the whole line (144)
    draw(no_table({}, BLUNT_FIRE), s, { x = 190, y = 109.5, width = 776 }, 1)
    local back = backing()
    eq(back.x1 <= 190 - 24, true, "before the bar")
    local name, first, moved = drawn("Гигант"), drawn("вы: Дробящий"), drawn("Огонь (чары)")
    eq(first.color, YOU, "blue"); eq(moved.color, YOU, "moved down: blue")
    eq(moved.y > first.y, true, "on the next line")
    near(moved.x, first.x + name.px, 1e-6, "one em in from the lines' left"); eq(first.x, name.x, "the lines' left")
end)

test("the immunity line and the you line are each one segment when they fit, and keep their colour wrapped", function()
    i18n.set("ru")
    -- whole: one segment each, one colour per line
    local lines = EnemyPlate.lines(giant_plate())
    eq(#lines[1], 1, "the immunity line is one segment"); eq(lines[1][1][2], "immune", "grey")
    eq(#lines[2], 1, "the boss's you line is one segment"); eq(lines[2][1][2], "you", "blue")
    lines = EnemyPlate.lines(no_table({ "Poison", "Sleep" }, BLUNT_FIRE))
    eq(text_of(lines[1]), "Гигант: не действует Отравление, Сон", "its comma inside it"); eq(#lines[1], 1, "one")
    eq(text_of(lines[2]), "вы: Дробящий · Огонь (чары)", "its separator inside it"); eq(#lines[2], 1, "one")
    -- wrapped: every segment of each line in its colour, the joints and the kept comma too
    local function all_in(line, color)
        for _, seg in ipairs(line) do
            if seg[2] ~= color then return false, seg[1] .. " in " .. seg[2] end
        end
        return true
    end
    local plate = no_table(every_status(), BLUNT_FIRE_N)
    for _, w in ipairs({ 100, 150, 210, 250 }) do
        lines = EnemyPlate.wrap(plate, w, 14, measure)
        local n_immune, n_you = 0, 0
        for i = 1, #lines do
            local line = lines[i]
            local color = line[1][2]
            if color == "immune" then n_immune = n_immune + 1 elseif color == "you" then n_you = n_you + 1 end
            eq(all_in(line, color), true, "line " .. i .. " in one colour at " .. w .. " px: " .. text_of(line))
            eq(#line, 1, "and so one segment at " .. w .. " px")
        end
        eq(n_immune > 1, true, "the immunities wrapped at " .. w .. " px")
        eq(n_you > 1, true, "the you line wrapped at " .. w .. " px")
    end
    -- and drawn so: with a bar at x = 190 the room is 158 px
    local s = fresh()
    draw(plate, s, { x = 190, y = 109.5, width = 776 }, 1)
    local seen = { [DIM] = 0, [YOU] = 0, [WHITE] = 0 }
    for _, c in ipairs(texts()) do
        if seen[c.color] then seen[c.color] = seen[c.color] + 1 end
        if c.text:find(",", 1, true) then eq(c.color == DIM or c.color == YOU, true, "a comma in its line's colour") end
    end
    eq(seen[DIM] > 1, true, "the immunities"); eq(seen[YOU] > 1, true, "blue texts")
    eq(seen[WHITE], 1, "white the name alone")
end)

test("a plate of nothing draws nothing; odd and huge ones raise nothing", function()
    local s = fresh()
    for _, plate in ipairs({ {}, { rows = {} }, { rows = { 5 } } }) do
        draw(plate, s, nil, 0)
        eq(#rec.calls, 0, "nothing")
    end
    draw({ rows = { row(1, "Гоблин", 3) }, more = 0 }, s, FULL_HD, 0)
    eq(drawn("нет данных") ~= nil, true, "no table read"); eq(#rec.calls_of("line"), 0, "no header, no line")
    local body = { Slash = 1e12, Blow = 0, Fire = -1 }
    draw({ rows = { row(1, "", 1e9, { body = body }) }, more = 1e9 }, s, { x = 1, y = 1, width = 1 }, 0)
    eq(drawn("?") ~= nil, true, "a value not read")
    draw({ rows = {}, you = { types = { { jt = "Slash" } } } }, s, "x", 0)
end)

i18n.set("en")
T.finish()
