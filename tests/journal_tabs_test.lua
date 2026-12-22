package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Fight = require("DD2DamageMeter/fight")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Names = require("DD2DamageMeter/names")
local HistoryFile = require("DD2DamageMeter/history_file")
local F = require("journal_fixture")
local json_decode = require("json_decode")

local function field(list, name)
    local out = {}
    for i, e in ipairs(list) do out[i] = tostring(e[name]) end
    return table.concat(out, " | ")
end

local function lines(list)
    local out = {}
    for i, e in ipairs(list) do out[i] = e.name .. (e.times and " " .. e.times or "") .. " " .. e.value end
    return table.concat(out, " | ")
end

local function heal(f, t, healer, target, amount, source)
    f:add_heal({ t = t, target = target, healer = healer, amount = amount, effective = amount, source = source })
end

-- The Summary -------------------------------------------------------------------------------------------------------

test("summary: the party's totals and each member against the best", function()
    local m = JournalTabs.summary(F.snap, F.ctx("ru"))
    eq(m.dealt, "82 500", "dealt"); eq(m.per_sec, "324", "over 255 s"); eq(m.taken, "700", "taken")
    eq(m.healed, "231", "healed")
    eq(field(m.people, "name"), "Torinald | Guts", "the most damage first, no ally")
    eq(field(m.people, "job_label"), "Вор | Лучник", "vocations")
    eq(field(m.people, "dealt"), "81 400 | 1 100", "dealt")
    eq(field(m.people, "share"), "99% | 1%", "of the party's"); eq(field(m.people, "per_sec"), "319 | 4", "per second")
    eq(field(m.people, "taken"), "0 | 700", "taken"); eq(field(m.people, "healed"), "nil | 231", "nothing healed: none")
    near(m.people[1].fill, 1, 1e-9, "the best"); near(m.people[2].fill, 1100 / 81400, 1e-9, "against the best")
    local g = m.people[2]
    eq(g.kind, "player", "kind"); eq(g.job, 2, "job"); eq(g.shade, 1, "shade"); eq(g.key, "a1", "key")
    eq(JournalTabs.summary(F.snap, F.ctx("en")).people[1].job_label, "Thief", "English")
end)

test("summary: ties keep the party's order; a vocation nobody knows has no name", function()
    local f = Fight.new(0)
    local p2 = { key = "a0", name = "Second", kind = "pawn", order = 2, job = 3 }
    local p1 = { key = "a9", name = "First", kind = "pawn", order = 1, job = 3 }
    local me = { key = "a5", name = "Me", kind = "player", job = 77 }
    for i, who in ipairs({ p2, p1, me }) do F.hit(f, i, who, F.OGRE, 75000 - i * 10, 75000 - i * 10 - 5) end
    local m = JournalTabs.summary(f:snapshot(10), F.ctx("ru"))
    eq(field(m.people, "name"), "Me | First | Second", "the player, then by slot")
    eq(field(m.people, "job_label"), "nil | Маг | Маг", "vocations")
    eq(field(m.people, "shade"), "1 | 1 | 2", "shades")
end)

test("summary: the enemies as the Enemies tab has them, how many are killed, the row for the last ones", function()
    local ctx = F.ctx("ru")
    local m = JournalTabs.summary(F.snap, ctx)
    eq(m.killed, "убито 2 из 3", "killed")
    local rows = Journal.enemies(F.snap, ctx, 1).rows
    eq(field(m.rows, "id"), field(rows, "id"), "the same rows"); eq(field(m.rows, "status"), "4:12 | 1 из 2", "status")
    eq(m.rest[2].name, "Ещё 2", "the lizards"); eq(m.rest[2].hp, "7 600 HP", "health")
    eq(m.rest[2].status, "1 из 2", "killed")
end)

test("summary: the highlights, each with whose it is", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.TORI, F.OGRE, 75000, 70000, { skill = F.NORMAL })
    F.hit(f, 2, F.TORI, F.OGRE, 70000, 65000, { skill = F.NORMAL })
    F.hit(f, 3, F.GUTS, F.OGRE, 65000, 58000, { skill = { id = "Job03_Frigor" }, before = 14000, after = 7000 })
    F.hit(f, 4, F.LIZ1, F.GUTS, 2000, 1900, { types = { Blow = 100 }, before = 1000, after = 100 })
    F.hit(f, 5, F.LIZ2, F.GUTS, 1900, 1700, { types = { Blow = 200 } })
    F.hit(f, 6, nil, F.TORI, 2400, 2150, { own = "blood_pact" })
    local snap = f:snapshot(10, true)
    local top = JournalTabs.summary(snap, F.ctx("ru")).top
    eq(field(top, "label"), "Самый сильный удар | Больше всего урона | Больше всех получил | Броня группы сняла | "
        .. "Броня врагов сняла", "labels")
    eq(field(top, "value"), "7 000 | 10 000 | 300 | 90% | 50%", "values")
    eq(top[1].name, "Мороз", "the skill of the hit"); eq(top[1].kind, "player", "whose")
    eq(top[1].job, 2, "his vocation")
    eq(top[2].name, "Обычные атаки", "the skill"); eq(top[2].kind, "pawn", "whose"); eq(top[2].shade, 1, "shade")
    eq(top[3].name, "Ящер ×2", "the kind that hit the most"); eq(top[3].kind, "player", "whom")
    eq(top[4].name, "≈ 900", "about how much"); eq(top[5].name, "≈ 7 000", "the enemies'")
    eq(top[4].kind, nil, "nobody's")
    eq(field(JournalTabs.summary(snap, F.ctx("en")).top, "label"), "Strongest hit | Most damage | Most taken | "
        .. "Party armor took off | Enemy defense took off", "English")
end)

test("summary: a highlight without a value is left out; no fight, an empty one", function()
    local top = JournalTabs.summary(F.snap, F.ctx("ru")).top
    eq(field(top, "label"), "Самый сильный удар | Больше всего урона | Больше всех получил", "no armor, no defense")
    local f = Fight.new(0)
    F.hit(f, 1, F.OGRE, F.GUTS, 2000, 2000, { types = { Blow = 100 } })
    eq(#JournalTabs.summary(f:snapshot(10, true), F.ctx("ru")).top, 0, "nothing at all")
    local m = JournalTabs.summary(nil, F.ctx("ru"))
    eq(#m.people + #m.rows + #m.top, 0, "no fight"); eq(m.dealt, "0", "nothing dealt")
end)

-- The Skills --------------------------------------------------------------------------------------------------------

test("skills: the whole party first, then the members by the damage dealt, each with his share", function()
    local m = JournalTabs.skills(F.snap, F.ctx("ru"), 1)
    eq(field(m.choices, "name"), "Вся группа | Torinald | Guts", "names (Leo is an ally)")
    eq(field(m.choices, "value"), "82 500 | 81 400 | 1 100", "damage")
    eq(field(m.choices, "share"), "nil | 99% | 1%", "shares")
    eq(m.choices[2].kind, "pawn", "kind"); eq(m.choices[2].job, 4, "job"); eq(m.choices[1].kind, nil, "nobody's")
    eq(JournalTabs.skills(F.snap, F.ctx("en"), 1).choices[1].name, "Whole party", "English")
end)

test("skills: the whole party's rows, each with its member", function()
    local m = JournalTabs.skills(F.snap, F.ctx("ru"), 1)
    eq(m.sel, 1, "sel"); eq(field(m.rows, "skill"), "Обычные атаки | Дождь стрел | Мороз", "the most damage first")
    eq(field(m.rows, "who"), "Torinald | Guts | Guts", "whose"); eq(field(m.rows, "hits"), "3 | 1 | 1", "hits")
    eq(field(m.rows, "value"), "81 400 | 700 | 400", "damage"); eq(field(m.rows, "share"), "99% | 1% | 0%", "shares")
    eq(field(m.rows, "avg"), "27 133 | 700 | 400", "average"); eq(field(m.rows, "max"), "72 800 | 700 | 400", "max")
    eq(m.rows[1].fill, 1, "the best"); near(m.rows[3].fill, 400 / 81400, 1e-9, "against the best")
    eq(m.rows[1].kind, "pawn", "kind"); eq(m.rows[1].job, 4, "job")
    local f = Fight.new(0)
    F.hit(f, 1, F.TORI, F.OGRE, 75000, 74000, { skill = F.NORMAL })
    F.hit(f, 2, F.GUTS, F.OGRE, 74000, 73000, { skill = F.NORMAL })
    eq(field(JournalTabs.skills(f:snapshot(10), F.ctx("ru"), 1).rows, "who"), "Guts | Torinald", "ties by party order")
end)

test("skills: a chosen member's alone; the choice is clamped", function()
    local m = JournalTabs.skills(F.snap, F.ctx("ru"), 3)
    eq(field(m.rows, "skill"), "Дождь стрел | Мороз", "Guts'")
    eq(field(m.rows, "who"), "nil | nil", "no name beside them")
    eq(field(m.rows, "share"), "64% | 36%", "of his damage"); near(m.rows[2].fill, 400 / 700, 1e-9, "against his best")
    for sel, want in pairs({ [99] = 3, [0] = 1, [2.5] = 1 }) do
        eq(JournalTabs.skills(F.snap, F.ctx("ru"), sel).sel, want, "sel " .. sel)
    end
    eq(JournalTabs.skills(F.snap, F.ctx("ru"), nil).sel, 1, "nil")
    m = JournalTabs.skills(nil, F.ctx("ru"), 2)
    eq(#m.choices, 1, "no fight: the whole party"); eq(m.sel, 1, "sel"); eq(#m.rows, 0, "no rows")
end)

test("skills: what stands for those that do not fit; nothing of 0", function()
    local f = F.build_chart()
    F.hit(f, 20, F.GUTS, F.OGRE, 59000, 59000, { skill = { id = "Job03_FullRecover" } })
    local m = JournalTabs.skills(f:snapshot(100, true), F.ctx("ru"), 1)
    eq(#m.rows, 8, "none of 0")
    eq(m.rest[8].name, "Ещё 1 навык", "one"); eq(m.rest[8].value, "400", "its damage")
    eq(m.rest[8].share, "3%", "its share")
    eq(m.rest[6].name, "Ещё 3 навыка", "three"); eq(m.rest[6].value, "2 000", "sum")
    eq(m.rest[6].share, "13%", "share")
    eq(JournalTabs.skills(f:snapshot(100, true), F.ctx("en"), 1).rest[7].name, "2 more skills", "English")
end)

-- The Defense -------------------------------------------------------------------------------------------------------

test("defense: the party's totals; the one who took most first, both bars on one scale", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.OGRE, F.GUTS, 2000, 1900, { types = { Blow = 100 }, before = 800, after = 100 })
    F.hit(f, 2, F.OGRE, F.TORI, 2400, 2000, { types = { Blow = 400 }, before = 1200, after = 400 })
    heal(f, 3, F.GUTS, F.TORI, 600, { kind = "item", item_id = 38 })
    local m = JournalTabs.defense(f:snapshot(10, true), F.ctx("ru"))
    eq(m.armor, "75%", "1 500 of 2 000"); eq(m.taken, "500", "taken"); eq(m.healed, "600", "healed")
    eq(field(m.people, "name"), "Torinald | Guts", "order")
    eq(field(m.people, "armor"), "67% | 88%", "each one's armor")
    eq(field(m.people, "taken"), "400 | 100", "taken"); eq(field(m.people, "healed"), "600 | nil", "healed")
    near(m.people[1].healed_fill, 1, 1e-9, "the largest of all")
    near(m.people[1].taken_fill, 400 / 600, 1e-9, "same scale")
    near(m.people[2].taken_fill, 100 / 600, 1e-9, "same scale"); eq(m.people[2].healed_fill, 0, "none")
    eq(m.people[2].kind, "player", "kind"); eq(m.people[1].job, 4, "job")
    m = JournalTabs.defense(F.snap, F.ctx("ru"))
    eq(m.armor, "—", "the game told of none"); eq(m.people[1].armor, nil, "nor for one")
    m = JournalTabs.defense(nil, F.ctx("ru"))
    eq(#m.people, 0, "no fight"); eq(m.taken, "0", "nothing")
end)

test("defense: what hit him: enemies by kind, another character, his own damage by source, Other", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.LIZ1, F.GUTS, 2000, 1800, { types = { Slash = 200 } })
    F.hit(f, 2, F.LIZ2, F.GUTS, 1800, 1700, { types = { Slash = 100 } })
    F.hit(f, 3, F.OGRE, F.GUTS, 1700, 1450, { types = { Blow = 250 } })
    F.hit(f, 4, F.TORI, F.GUTS, 1450, 1400, { skill = F.NORMAL, types = { Slash = 50 } })
    F.hit(f, 5, nil, F.GUTS, 1400, 1370, { own = "blood_pact" })
    F.hit(f, 6, nil, F.GUTS, 1370, 1360, { own = "self" })
    F.hit(f, 7, nil, F.GUTS, 1360, 1355, {})
    F.hit(f, 8, { key = "w", name = "w", kind = "enemy", base_id = "ch221001_00", chara_id = 2211, max_hp = 9 }, F.GUTS,
        1355, 1355, { types = { Blow = 5 } }) -- a blocked blow
    local p = JournalTabs.defense(f:snapshot(10, true), F.ctx("ru")).people[1]
    eq(lines(p.hurts), "Ящер ×2 300 | Огр 250 | Torinald 50 | Пакт крови 30 | Сам себе 10 | Прочее 5",
        "the most first, none of 0")
    eq(lines({ p.hurts_rest[4] }), "Ещё 3 45", "what stands for the last three"); eq(#p.hurts_rest, 6, "one for each")
    p = JournalTabs.defense(f:snapshot(10, true), F.ctx("en")).people[1]
    eq(lines(p.hurts), "Ящер ×2 300 | Огр 250 | Torinald 50 | Blood Pact 30 | Self 10 | Other 5", "English")
    -- without the detail the same: the losses are in the counters
    eq(lines(JournalTabs.defense(f:snapshot(10), F.ctx("en")).people[1].hurts), lines(p.hurts), "no detail")
end)

test("defense: what healed him, by its name and who did it", function()
    local spot, big = { kind = "skill", name = "ヒーリングスポット" }, { kind = "skill", name = "ヒーリングスポット_大" }
    local f = Fight.new(0)
    F.hit(f, 0, F.OGRE, F.GUTS, 2000, 1000, { types = { Blow = 1000 } })
    F.hit(f, 0, F.OGRE, F.TORI, 2400, 2000, { types = { Blow = 400 } })
    heal(f, 1, F.TORI, F.GUTS, 40, spot); heal(f, 2, F.TORI, F.GUTS, 50, big) -- one skill to the player
    heal(f, 3, F.TORI, F.GUTS, 500, { kind = "skill", id = "Job03_FullRecover" })
    heal(f, 4, F.TORI, F.TORI, 7, { kind = "skill", name = "回復" })           -- never by its attack name
    heal(f, 5, nil, F.GUTS, 231, { kind = "item", item_id = 38 })
    heal(f, 6, F.GUTS, F.GUTS, 1.5, { kind = "self", name = "regen" })
    heal(f, 7, F.GUTS, F.GUTS, 1.5, { kind = "self", name = "regen" })
    heal(f, 8, F.GUTS, F.GUTS, 12, { kind = "self", name = "lifesteal" })
    heal(f, 9, F.LEO, F.GUTS, 11, spot)
    heal(f, 10, nil, F.GUTS, 15, { kind = "other" }); heal(f, 11, nil, F.GUTS, 0.2, { kind = "item" })
    local snap = f:snapshot(20, true)
    local m = JournalTabs.defense(snap, F.ctx("ru"))
    local g = m.people[1]
    eq(lines(g.heals), "Серебряный тоник 500 | Фруктовые пилюли 231 | Исцеление 90 | Прочее 15 | Вампиризм 12 | "
        .. "Исцеление 11 | Восстановление 3", "the most first; the spots of two healers are two; none of 0")
    eq(field(g.heals, "healer"), "Torinald | Guts | Torinald | Прочее | Guts | Leo | Guts", "who healed")
    eq(field(g.heals, "job"), "4 | 2 | 4 | nil | 2 | nil | 2", "his crest"); eq(g.heals[4].kind, "other", "nobody")
    eq(lines({ g.heals_rest[5] }), "Ещё 3 26", "what stands for the last three")
    eq(lines(m.people[2].heals), "Навык 7", "a nameless skill by the mod's word")
    eq(field(JournalTabs.defense(snap, F.ctx("en")).people[1].heals, "name"), "Серебряный тоник | Фруктовые пилюли | "
        .. "Anodyne | Other | Lifesteal | Anodyne | Regeneration", "English")
    -- a game that answers no names
    local bare = { names = Names.new({}), i18n = F.ctx("ru").i18n }
    local names = field(JournalTabs.defense(snap, bare).people[1].heals, "name")
    eq(names:find("ヒーリング", 1, true), nil, "no attack name")
    eq(names:find("Навык", 1, true) ~= nil, true, "the mod's word")
    local plain = JournalTabs.defense(f:snapshot(20), F.ctx("ru")).people[1]
    eq(plain.healed, g.healed, "without the detail the sum stays"); eq(#plain.heals, 0, "no lines")
end)

test("a counter that is not a number counts as 0, damaged tables as empty ones: no error", function()
    local function build()
        local f = Fight.new(0)
        F.hit(f, 1, F.TORI, F.OGRE, 75000, 74000, { skill = F.NORMAL })
        F.hit(f, 2, F.GUTS, F.OGRE, 74000, 73500, { skill = F.NORMAL })
        F.hit(f, 3, F.OGRE, F.GUTS, 2000, 1900, { types = { Blow = 100 } })
        heal(f, 4, F.TORI, F.GUTS, 40, { kind = "other" })
        return f:snapshot(10, true)
    end
    local ctx = F.ctx("ru")
    for _, bad in ipairs({ 0 / 0, math.huge, -math.huge }) do
        local snap = build()
        snap.actors[F.GUTS.key].dealt, snap.actors[F.TORI.key].taken = bad, bad
        snap.actors[F.TORI.key].armor_before = bad
        eq(field(JournalTabs.skills(snap, ctx, 1).choices, "name"), "Вся группа | Torinald | Guts",
            "skills " .. tostring(bad))
        eq(field(JournalTabs.summary(snap, ctx).people, "name"), "Torinald | Guts", "summary " .. tostring(bad))
        eq(field(JournalTabs.defense(snap, ctx).people, "name"), "Guts | Torinald", "defense " .. tostring(bad))
    end
    for _, broken in ipairs({ 5, { a2 = 5 }, { a2 = { a1 = 5 } }, { a2 = { a1 = { other = 5 } } } }) do
        local snap = build()
        snap.detail.heals = broken
        eq(#JournalTabs.defense(snap, ctx).people[1].heals, 0, "no heals to read")
    end
end)

test("a fight read back from history.json gives the same models; they leave the snapshot as it is", function()
    local lines_of
    local function dump(v, at)
        if type(v) ~= "table" then
            lines_of[#lines_of + 1] = at .. "=" .. tostring(math.type(v) == "float" and math.tointeger(v) or v)
            return
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do dump(v[k], at .. "." .. tostring(k)) end
    end
    local function text(v)
        lines_of = {}
        dump(v, "")
        return table.concat(lines_of, "\n")
    end
    local function all(snap)
        local ctx = F.ctx("ru")
        return text({ JournalTabs.summary(snap, ctx), JournalTabs.skills(snap, ctx, 1),
            JournalTabs.skills(snap, ctx, 3),
            JournalTabs.defense(snap, ctx) })
    end
    local before = text(F.snap)
    local models = all(F.snap)
    eq(text(F.snap), before, "untouched")
    eq(all(HistoryFile.unpack({ json_decode(HistoryFile.encode_fight(F.snap)) })[1]), models, "the same")
end)

T.finish()
