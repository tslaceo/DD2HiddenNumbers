package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Fight = require("DD2DamageMeter/fight")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Names = require("DD2DamageMeter/names")
local HistoryFile = require("DD2DamageMeter/history_file")
local Session = require("DD2DamageMeter/session")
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
    for _, f in ipairs({ "name", "times", "hp", "status" }) do eq(field(m.rows, f), field(rows, f), "both: " .. f) end
    eq(field(m.rows, "status"), "убит | 1 из 2", "what became of them")
    eq(m.rest[2].name, "Ещё 2", "the lizards"); eq(m.rest[2].hp, "7 600", "health")
    eq(m.rest[2].status, "1 из 2", "killed")
end)

test("summary: enemies that look the same are one row whatever their cards say, all of them counted", function()
    local snap = F.skeletons()
    snap.detail.signs = { c2261 = { weak = { "Fire" } } }
    local m = JournalTabs.summary(snap, F.skeletons_ctx(F.SKELETONS))
    local rows = {}
    for i, r in ipairs(m.rows) do rows[i] = table.concat({ r.name, r.times or "-", r.hp, r.status }, " ") end
    eq(table.concat(rows, " | "), "Огр - 40 000 убит | Скелет ×3 15 000 3 из 3 | Скелет ×2 11 000 1 из 2")
    eq(m.killed, "убито 5 из 6"); eq(m.rest[2].name, "Ещё 5", "the row for all but the ogre")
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
    eq(field(top, "label"), "Самый сильный удар | Больше всего урона | Больше всех получил | Броня отряда сняла | "
        .. "Броня врагов сняла", "labels")
    eq(field(top, "value"), "7 000 | 10 000 | 300 | 90% | 50%", "values")
    eq(top[1].name, "Мороз", "the skill of the hit"); eq(top[1].kind, "player", "whose")
    eq(top[1].job, 2, "his vocation"); eq(field(top, "who"), "Guts | Torinald | Guts | nil | nil", "by name")
    eq(top[2].name, "Обычные атаки", "the skill"); eq(top[2].kind, "pawn", "whose"); eq(top[2].shade, 1, "shade")
    eq(top[3].name, "Ящер ×2", "the kind that hit the most"); eq(top[3].kind, "player", "whom")
    eq(top[4].name, "≈ 900", "about how much"); eq(top[5].name, "≈ 7 000", "the enemies'")
    eq(top[4].kind, nil, "nobody's")
    eq(field(JournalTabs.summary(snap, F.ctx("en")).top, "label"), "Strongest Hit | Most Damage Dealt | "
        .. "Most Damage Taken | Absorbed by the Party's Armor | Absorbed by the Enemies' Armor", "English")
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

test("tabs: a fight has all of them, the whole session no enemies", function()
    local fight, session = {}, {}
    for _, id in ipairs(Journal.TABS) do
        if JournalTabs.has(id, false) then fight[#fight + 1] = id end
        if JournalTabs.has(id, true) then session[#session + 1] = id end
    end
    eq(table.concat(fight, " "), "summary enemies skills defense", "a fight's")
    eq(table.concat(session, " "), "summary skills defense", "the session's")
    eq(JournalTabs.has("record", false), false, "one there is not")
end)

-- The whole session -------------------------------------------------------------------------------------------------

-- A fight of `seconds`: blows = { { attacker, victim, damage } }; boss = the one of the victims with a boss bar.
local function fought(seconds, blows, boss)
    local f = Fight.new(0)
    for i, b in ipairs(blows) do
        F.hit(f, i * 0.001, b[1], b[2], b[2].max_hp, b[2].max_hp - b[3], { skill = F.NORMAL })
    end
    if boss then f:note_boss(boss.key, boss.max_hp) end
    f:finish(seconds, "win")
    return f:snapshot(seconds, true)
end

local function total_of(...)
    local s = Session.new()
    for _, snap in ipairs({ ... }) do s:keep(snap) end
    return s:total()
end

-- One more kind of enemy the names know as an ogre.
local OGRE_TOO = { key = "a20", name = "x", kind = "enemy", base_id = "ch230000_00", chara_id = 2301, max_hp = 75000 }

test("session: the fights, their time and how many with a boss, in the right plural", function()
    local one = fought(10, { { F.GUTS, F.OGRE, 500 } })
    local function header(total, lang)
        local h = JournalTabs.session_header(total, F.ctx(lang or "ru"))
        return table.concat({ h.outcome, tostring(h.time), h.names and h.names[1] or "nil", h.fight }, " | ")
    end
    eq(header(total_of(one)), "1 бой | 0:10 | с боссами 0, остальных 1 | Вся сессия", "one")
    local list = {}
    for i = 1, 21 do
        list[i] = fought(200, { { F.GUTS, F.OGRE, 500 } }, i <= 11 and F.OGRE or nil)
    end
    eq(header(total_of(table.unpack(list, 1, 3))), "3 боя | 10:00 | с боссами 3, остальных 0 | Вся сессия", "three")
    eq(header(total_of(table.unpack(list, 1, 12))), "12 боёв | 40:00 | с боссами 11, остальных 1 | Вся сессия", "12")
    eq(header(total_of(table.unpack(list))), "21 бой | 1:10:00 | с боссами 11, остальных 10 | Вся сессия", "21")
    eq(header(total_of(one), "en"), "1 fight | 0:10 | with bosses 0, without 1 | Whole Session", "English")
    eq(header(total_of(one, one), "en"), "2 fights | 0:20 | with bosses 0, without 2 | Whole Session", "English, two")
    eq(header(nil), "В этой сессии боёв пока нет | nil | nil | Вся сессия", "none yet")
    eq(header(nil, "en"), "No fights in this session yet | nil | nil | Whole Session", "English, none")
end)

test("session: the party's numbers, then each member's by the damage dealt, the bar by the damage a second", function()
    -- 20 s with a boss, 100 s without one; Torinald only in the first
    local m = JournalTabs.session(total_of(
        fought(20, { { F.GUTS, F.OGRE, 4000 }, { F.TORI, F.OGRE, 6000 } }, F.OGRE),
        fought(100, { { F.GUTS, F.OGRE, 5000 } })), F.ctx("ru"))
    eq(m.time, "2:00", "the time"); eq(m.per_sec, "125", "15 000 in 120 s"); eq(m.dealt, "15 000", "the damage")
    eq(m.boss, "500", "with a boss"); eq(m.rest, "50", "without one")
    eq(field(m.people, "name"), "Guts | Torinald", "the most damage first, not the most a second")
    eq(field(m.people, "job_label"), "Лучник | Вор", "vocations")
    eq(field(m.people, "time"), "2:00 | 0:20", "the time each was there")
    eq(field(m.people, "per_sec"), "75 | 300", "over his own time")
    eq(field(m.people, "share"), "60% | 60%", "of the party's damage in his fights")
    eq(field(m.people, "boss"), "200 | 300", "with a boss"); eq(field(m.people, "rest"), "50 | nil", "nothing: none")
    eq(field(m.people, "dealt"), "9 000 | 6 000", "all of it")
    near(m.people[1].fill, 0.25, 1e-9, "against the best"); near(m.people[2].fill, 1, 1e-9, "the best")
    eq(m.people_rest[2].name .. " " .. m.people_rest[2].dealt, "Ещё 1 6 000", "the last one as a row for the rest")
    eq(m.people_rest[1].name .. " " .. m.people_rest[1].dealt, "Ещё 2 15 000", "both")
end)

test("session: the bosses by name, the longest first, those of one name together", function()
    local a, b = fought(20, { { F.GUTS, F.OGRE, 4000 } }, F.OGRE), fought(30, { { F.GUTS, OGRE_TOO, 1000 } }, OGRE_TOO)
    local c = fought(60, { { F.TORI, F.LIZ1, 7200 } }, F.LIZ1)
    local m = JournalTabs.session(total_of(a, b, c, fought(99, { { F.GUTS, F.LIZ1, 10 } })), F.ctx("ru"))
    eq(field(m.bosses, "name"), "Ящер | Огр", "two kinds with one name are one row"); eq(m.rest, "0", "the rest")
    eq(field(m.bosses, "times"), "nil | ×2", "how many"); eq(field(m.bosses, "time"), "1:00 | 0:50", "their time")
    eq(field(m.bosses, "per_sec"), "120 | 100", "the party's damage a second")
    local r = m.bosses_rest[1]
    eq(r.name .. " " .. r.time .. " " .. r.per_sec, "Ещё 2 1:50 111", "all as one row: 12 200 in 110 s")
    eq(#JournalTabs.session(total_of(fought(9, { { F.GUTS, F.OGRE, 1 } })), F.ctx("ru")).bosses, 0, "no boss")
end)

test("session: the highlights are the fights' without the two of the armor", function()
    local fight_top = JournalTabs.summary(F.snap, F.ctx("ru")).top
    local m = JournalTabs.session(total_of(F.snap, F.snap), F.ctx("ru"))
    eq(field(m.top, "label"), "Самый сильный удар | Больше всего урона | Больше всех получил", "three lines")
    eq(m.top[1].value, fight_top[1].value, "the strongest hit is one hit")
    eq(m.top[2].value, "162 800", "the skill's damage in both")
    eq(m.top[3].value, "1 400", "what the ogre did in both")
    eq(m.top[3].name, "Огр ×2", "two of them")
end)

test("session: the skills and the defense take the sum as they take a fight", function()
    local ctx, all = F.ctx("ru"), total_of(F.snap, F.snap)
    local one, two = JournalTabs.skills(F.snap, ctx, 1), JournalTabs.skills(all, ctx, 1)
    eq(#two.rows, #one.rows, "the same skills"); eq(two.rows[1].hits, "6", "twice the hits")
    eq(two.rows[1].share, one.rows[1].share, "the same share")
    local d = JournalTabs.defense(all, ctx)
    eq(field(d.people, "name"), "Guts | Torinald", "the one who took most first")
    eq(lines(d.people[1].hurts), "Огр ×2 1 400", "from both ogres, one row")
    eq(d.people[1].heals[1].name, "Фруктовые пилюли", "the heals"); eq(d.people[1].heals[1].value, "462", "of both")
end)

test("session: a hired pawn whose name went to and fro is one member on every page", function()
    local fights = {}
    for i, shown in ipairs({ "Godwin", "Torinald", "Godwin" }) do
        local tori = { pawn_name = "Torinald", key = "p" .. i, name = shown }
        for k, v in pairs(F.TORI) do tori[k] = tori[k] or v end
        fights[i] = fought(20, { { F.GUTS, F.OGRE, 4000 }, { tori, F.OGRE, 1000 }, { F.OGRE, tori, 200 } })
    end
    local all, ctx = total_of(table.unpack(fights)), F.ctx("ru")
    local people = JournalTabs.session(all, ctx).people
    eq(field(people, "name"), "Guts | Godwin", "Summary: one row, the name shown last")
    eq(field(people, "time"), "1:00 | 1:00", "all of the time")
    eq(field(people, "dealt"), "12 000 | 3 000", "all of the damage")
    eq(field(people, "per_sec"), "200 | 50", "a second")
    eq(field(JournalTabs.skills(all, ctx, 1).choices, "name"), "Весь отряд | Guts | Godwin", "Skills")
    eq(JournalTabs.skills(all, ctx, 3).rows[1].value, "3 000", "with all of the damage")
    local d = JournalTabs.defense(all, ctx)
    eq(field(d.people, "name"):find("Torinald", 1, true), nil, "Defense: no second one")
    eq(lines(d.people[1].hurts), "Огр ×3 600", "all he took")
end)

-- The Skills --------------------------------------------------------------------------------------------------------

test("skills: the whole party first, then the members by the damage dealt, each with his share", function()
    local m = JournalTabs.skills(F.snap, F.ctx("ru"), 1)
    eq(field(m.choices, "name"), "Весь отряд | Torinald | Guts", "names (Leo is an ally)")
    eq(field(m.choices, "value"), "82 500 | 81 400 | 1 100", "damage")
    eq(field(m.choices, "share"), "nil | 99% | 1%", "shares")
    eq(m.choices[2].kind, "pawn", "kind"); eq(m.choices[2].job, 4, "job"); eq(m.choices[1].kind, nil, "nobody's")
    eq(JournalTabs.skills(F.snap, F.ctx("en"), 1).choices[1].name, "Whole Party", "English")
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

test("defense: enemies of one name are one line whatever their kinds, in the highlights and a session too", function()
    local f = Fight.new(0)
    for i, id in ipairs({ "ch2261", "ch2265", "ch2266", "ch2300" }) do
        local foe = { key = "s" .. i, name = id, kind = "enemy", base_id = id, chara_id = 2260 + i, max_hp = 15000 * i }
        F.hit(f, i, foe, F.GUTS, 2000, 2000 - 100 * i)
    end
    local snap, ctx = f:snapshot(10, true), F.skeletons_ctx(F.SKELETONS)
    eq(lines(JournalTabs.defense(snap, ctx).people[1].hurts), "Скелет ×3 600 | Огр 400", "a fight")
    eq(JournalTabs.summary(snap, ctx).top[1].name, "Скелет ×3", "not the ogre, whose blow was the largest")
    local d = JournalTabs.defense(total_of(snap, snap), ctx)
    eq(lines(d.people[1].hurts), "Скелет ×6 1 200 | Огр ×2 800", "a session")
end)

test("defense: of a kind only the enemies that took health are counted, on both pages", function()
    local function lizards()
        local f = Fight.new(0)
        F.hit(f, 1, F.LIZ1, F.GUTS, 2000, 1900)
        F.hit(f, 2, F.LIZ2, F.GUTS, 1900, 1900) -- blocked
        F.hit(f, 3, F.LIZ1, F.TORI, 2400, 2390)
        F.hit(f, 4, F.LIZ2, F.TORI, 2390, 2380)
        return f:snapshot(10, true)
    end
    local ctx, snap = F.ctx("ru"), lizards()
    local d = JournalTabs.defense(snap, ctx).people
    eq(lines(d[1].hurts), "Ящер 100", "one took health off Guts"); eq(lines(d[2].hurts), "Ящер ×2 20", "both off Torinald")
    d = JournalTabs.defense(total_of(snap, lizards()), ctx).people
    eq(lines(d[1].hurts), "Ящер ×2 200", "the session: one in each fight")
    eq(lines(d[2].hurts), "Ящер ×4 40", "both in each")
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
        eq(field(JournalTabs.skills(snap, ctx, 1).choices, "name"), "Весь отряд | Torinald | Guts",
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

test("a boss of two phases is one enemy in the counts, and no total changes for it", function()
    local _, snap = F.phases()
    local _, two = F.phases({ unmarked = true })
    local ctx = F.ctx("ru")
    local m, was = JournalTabs.summary(snap, ctx), JournalTabs.summary(two, ctx)
    eq(m.killed, "убито 3 из 4"); eq(was.killed, "убито 3 из 5", "told as two enemies")
    eq(JournalTabs.summary(snap, F.ctx("en")).killed, "killed 3 of 4", "English")
    ctx = F.ctx("ru")
    eq(field(m.rows, "name"), "Демон | Ящер | Волк"); eq(field(m.rows, "times"), "nil | ×2 | nil")
    eq(m.rest[1].name .. " " .. m.rest[1].status, "Ещё 4 3 из 4", "the row for all of them")
    eq(m.top[3].name .. " " .. m.top[3].value, "Демон 130", "what took the most of anybody's health")
    eq(was.top[3].name .. " " .. was.top[3].value, "Демон ×2 130")
    eq(lines(JournalTabs.defense(snap, ctx).people[1].hurts), "Демон 130"); eq(m.taken, "190", "the party's loss")
    -- the numbers are the same to the last digit
    for _, k in ipairs({ "dealt", "per_sec", "taken", "healed" }) do eq(m[k], was[k], k) end
    for _, k in ipairs({ "name", "dealt", "share", "per_sec", "taken" }) do
        eq(field(m.people, k), field(was.people, k), "people's " .. k)
    end
    for _, sel in ipairs({ 1, 2, 3 }) do
        local a, b = JournalTabs.skills(snap, ctx, sel).rows, JournalTabs.skills(two, ctx, sel).rows
        for _, k in ipairs({ "skill", "hits", "value", "max" }) do eq(field(a, k), field(b, k), "skills' " .. k) end
    end
    for key, s in pairs(snap.actors) do
        for k, v in pairs(s) do
            if type(v) == "number" then eq(v, two.actors[key][k], key .. "." .. k) end
        end
    end
end)

test("a boss who took health in one phase alone is one; two bosses hit in turn stay two", function()
    local f = F.phases()
    F.hit(f, 51, F.DEMON, F.LEO, 1800, 1790)
    F.hit(f, 52, F.LIZ1, F.TORI, 2340, 2335)
    local snap = f:snapshot(55, true)
    eq(lines(JournalTabs.defense(snap, F.ctx("ru")).people[2].hurts), "Демон 60 | Ящер 5", "Torinald's")
    _, snap = F.phases({ again = true })
    eq(lines(JournalTabs.defense(snap, F.ctx("ru")).people[1].hurts), "Демон ×2 130")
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
