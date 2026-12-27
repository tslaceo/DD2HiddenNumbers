package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local i18n = require("DD2DamageMeter/i18n")
local Names = require("DD2DamageMeter/names")
local Fight = require("DD2DamageMeter/fight")
local Ledger = require("DD2DamageMeter/ledger")
local Journal = require("DD2DamageMeter/journal")
local View = require("DD2DamageMeter/view")
local History = require("DD2DamageMeter/history")
local HistoryFile = require("DD2DamageMeter/history_file")
local Session = require("DD2DamageMeter/session")
local F = require("journal_fixture")
local WeaknessRows = require("DD2DamageMeter/weakness_rows")
local json_decode = require("json_decode")

local function card(snap, sel, lang)
    return Journal.enemies(snap, F.ctx(lang), sel).card
end

-- "a, b | c" of one field of the rows.
local function field(rows, name)
    local out = {}
    for i, r in ipairs(rows) do out[i] = tostring(r[name]) end
    return table.concat(out, " | ")
end

-- A line of a table as "name: hits value share avg max".
local function line(l)
    return string.format("%s: %s %s %s %s %s", l.name, l.hits, l.value, l.share, l.avg or "-", l.max or "-")
end

local function enemy(key, id, max_hp)
    return { key = key, name = id, kind = "enemy", base_id = id, chara_id = tonumber(id:match("%d%d%d%d")),
        max_hp = max_hp }
end

-- Names by the enemy's id, so that a test sees which kinds come first.
local function plain_ctx(lang)
    i18n.set(lang)
    return { names = Names.new({ enemy = function(base_id) return base_id end }), i18n = i18n }
end

-- The header ---------------------------------------------------------------------------------------------------------

test("header: the outcome, the time, the enemies' names and which fight it is, each by itself", function()
    local h = Journal.header(F.snap, F.ctx("ru"), 2, 32)
    eq(h.outcome, "Победа", "outcome"); eq(h.time, "4:15", "time"); eq(h.fight, "Бой 2 из 32", "which fight")
    eq(table.concat(h.names, " | "), "Огр, Ящер ×2 | Огр, ещё 1", "the names, from the fullest line to the shortest")
    h = Journal.header(F.snap, F.ctx("en"), 1, 3)
    eq(h.outcome, "Victory", "English"); eq(h.fight, "Fight 1 of 3", "English counter")
    for _, text in ipairs({ h.outcome, h.time, h.names[1], h.fight }) do
        eq(text:find("·", 1, true), nil, "no dot in " .. text)
    end
end)

test("header: the only fight has its number too, the session is before it; no fight at all", function()
    eq(Journal.header(F.snap, F.ctx("ru"), 1, 1).fight, "Бой 1 из 1", "one fight")
    local h = Journal.header(nil, F.ctx("ru"), 1, 0)
    eq(h.outcome, "Боёв пока нет", "said so"); eq(h.time, nil, "no time"); eq(h.names, nil, "no names")
    eq(h.fight, nil, "no number")
    eq(Journal.header(nil, F.ctx("en"), 1, 0).outcome, "No fights yet", "English")
end)

test("header: at most three kinds and how many more; a kind of two full HPs is named once", function()
    local f = Fight.new(10)
    for i = 1, 5 do
        local e = enemy("e" .. i, "ch10" .. i .. "0", 1000 * i)
        F.hit(f, 12, F.GUTS, e, e.max_hp, e.max_hp - 50)
    end
    local small = enemy("e9", "ch1050", 700)
    F.hit(f, 13, F.GUTS, small, 700, 0)
    f:finish(40, "end")
    local h = Journal.header(f:snapshot(40), plain_ctx("ru"), 1, 1)
    eq(h.outcome, "Бой окончен", "the biggest lives"); eq(h.time, "0:30", "time")
    eq(h.names[1], "ch1050 ×2, ch1040, ch1030, ещё 2", "three kinds")
    eq(h.names[2], "ch1050 ×2, ch1040, ещё 3", "a shorter line"); eq(h.names[3], "ch1050 ×2, ещё 4", "the shortest")
    eq(Journal.header(f:snapshot(40), plain_ctx("en"), 1, 1).names[1], "ch1050 ×2, ch1040, ch1030, 2 more", "English")
end)

test("header: enemies of one name are named once, whatever their kinds and sizes", function()
    local snap = F.skeletons()
    eq(Journal.header(snap, F.skeletons_ctx(F.SKELETONS), 1, 1).names[1], "Огр, Скелет ×5", "all of them")
    eq(Journal.header(snap, plain_ctx("ru"), 1, 1).names[1], "ch2300, ch2261 ×2, ch2265, ещё 1", "each has its own")
end)

test("header: a victory when the biggest enemy was killed, whatever the game's flag said", function()
    local function outcome(flag, ogre_left)
        local f = Fight.new(0)
        F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 0)
        F.hit(f, 2, F.GUTS, F.OGRE, 75000, ogre_left)
        f:finish(30, flag)
        return Journal.header(f:snapshot(30, true), F.ctx("en"), 1, 1).outcome
    end
    eq(outcome("win", 9000), "Fight Over", "the ogre left alive under the flag")
    eq(outcome("win", 0), "Victory", "the ogre killed"); eq(outcome("end", 0), "Victory", "killed without the flag")
    eq(outcome("abandoned", 0), "Fight Over", "cut by a load")
end)

-- The list of the fights ---------------------------------------------------------------------------------------------

-- A history (history.lua) of the snapshots, the first one the newest.
local function history_of(...)
    local h, snaps = History.new(History.KEPT), { ... }
    for i = #snaps, 1, -1 do h:push(snaps[i]) end
    return h
end

local function entry(e)
    return e and table.concat({ e.name, e.times or "-", e.outcome or "-", e.time }, " / ")
end

test("fights: the strongest enemy with all of its kind, the outcome and the time, the newest first", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 100)
    F.hit(f, 2, F.GUTS, F.LIZ2, 7600, 0)
    f:finish(48, "end")
    local g = Fight.new(0)
    F.hit(g, 1, F.GUTS, F.OGRE, 75000, 74000)
    g:finish(3700, "end")
    local h = history_of(F.snap, f:snapshot(48, true), g:snapshot(3700, true))
    local list = Journal.list(h, Session.new(), F.ctx("ru"))
    eq(#list, 3, "a line each")
    eq(entry(list[1]), "Огр / - / Победа / 4:15", "as the header has it")
    eq(entry(list[2]), "Ящер / ×2 / Победа / 0:48", "both of them")
    eq(entry(list[3]), "Огр / - / Бой окончен / 61:40", "it lives")
    eq(list[0], nil, "a session without a fight has no line")
    eq(entry(Journal.list(h, nil, F.ctx("en"))[2]), "Ящер / ×2 / Victory / 0:48", "another language, no session")
end)

test("fights: the whole session is the line 0; no fight at all, no line", function()
    local s = Session.new()
    s:keep(F.snap)
    s:keep(F.chart)
    local list = Journal.list(history_of(F.chart, F.snap), s, F.ctx("ru"))
    eq(entry(list[0]), "Вся сессия / - / 2 боя / 5:55", "how many and how long")
    eq(#list, 2, "the fights from 1 on")
    local none = Journal.list(history_of(), Session.new(), F.ctx("ru"))
    eq(#none, 0, "none"); eq(none[0], nil, "none")
end)

test("fights: a fight without an enemy is told by its outcome", function()
    local f = Fight.new(0)
    F.hit(f, 1, nil, F.GUTS, 2000, 1900, {})
    f:finish(12, "end")
    local e = Journal.list(history_of(f:snapshot(12, true)), nil, F.ctx("ru"))[1]
    eq(entry(e), "Бой окончен / - / - / 0:12", "nothing twice")
end)

test("fights: the medallion of the enemy a line is named after, as its row in the summary has it", function()
    local s, ctx = Session.new(), F.ctx("ru")
    s:keep(F.snap)
    local told, asked = {}, 0
    ctx.badge = function(id)
        asked = asked + 1
        return told[id]
    end
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 0)
    f:finish(48, "end")
    local g = Fight.new(0)
    F.hit(g, 1, nil, F.GUTS, 2000, 1900, {})
    g:finish(12, "end")
    local h = history_of(F.snap, f:snapshot(48, true), g:snapshot(12, true))
    local function badges()
        local list = Journal.list(h, s, ctx)
        for i, snap in ipairs({ F.snap, f:snapshot(48, true) }) do
            eq(list[i].badge, Journal.row(Journal.groups(snap, ctx)[1], ctx).badge, "the one beside it: " .. i)
        end
        return string.format("%s %s %s %s", list[0].badge, list[1].badge, list[2].badge, list[3].badge)
    end
    eq(badges(), "nil nil nil nil", "the game does not tell yet")
    told[2300] = 21
    eq(badges(), "nil 21 nil nil", "the ogre's, though the line is kept; none for a lizard, no enemy and the session")
    ctx.badge = nil
    eq(badges(), "nil nil nil nil", "nobody to ask")
    eq(asked > 0, true)
end)

test("fights: all the enemies of one name are counted, anew once another kind gets that name or loses it", function()
    local snap, told = F.skeletons(), { ch2261 = "Скелет", ch2300 = "Скелет" }
    local h, ctx = history_of(snap), F.skeletons_ctx(told)
    local function line() return entry(Journal.list(h, nil, ctx)[1]) end
    eq(line(), "Скелет / ×3 / Победа / 0:20", "two of the kinds have no name yet")
    told.ch2265, told.ch2266 = "Скелет", "Скелет"
    eq(line(), "Скелет / ×6 / Победа / 0:20", "they have one now, the first one's name is as it was")
    told.ch2300 = "Огр"
    eq(line(), "Огр / - / Победа / 0:20", "the first is another one")
    told.ch2300, told.ch2261, told.ch2265, told.ch2266 = "Skeleton", "Skeleton", "Skeleton", "Dark Skeleton"
    eq(line(), "Skeleton / ×4 / Победа / 0:20", "in another language of the game not all are called the same")
end)

test("fights: the names of two enemies of one CharaID are watched each by itself", function()
    local f = Fight.new(0)
    for i, id in ipairs({ "ch2261_01", "ch2261_02" }) do F.hit(f, i, F.GUTS, enemy("s" .. i, id, 15000), 15000, 0) end
    for _, late in ipairs({ "ch2261_01", "ch2261_02" }) do
        local snap = f:snapshot(20, true)
        local told = { ch2261_01 = "Скелет", ch2261_02 = "Скелет" }
        told[late] = nil
        local h, ctx = history_of(snap), F.skeletons_ctx(told)
        Journal.list(h, nil, ctx)
        told[late] = "Скелет"
        eq(entry(Journal.list(h, nil, ctx)[1]), "Скелет / ×2 / Победа / 0:20", late .. " is told late")
        eq(Journal.header(snap, ctx, 1, 1).names[1], "Скелет ×2", "as its header has it")
    end
end)

test("fights: a line is built once a kept fight, and anew for another language or a name not known yet", function()
    local enemies, built = View.enemies, 0
    View.enemies = function(snap)
        built = built + 1
        return enemies(snap)
    end
    local ok, err = pcall(function()
        local _, one = F.build()
        local _, two = F.build_chart()
        local h, ctx = history_of(one), F.ctx("ru")
        Journal.list(h, nil, ctx)
        Journal.list(h, nil, ctx)
        eq(built, 1, "once")
        h:push(two)
        eq(entry(Journal.list(h, nil, ctx)[2]), "Огр / - / Победа / 4:15", "one further down")
        eq(built, 2, "the new one alone")
        local _, longer = F.build()
        h:replace_newest(longer)
        Journal.list(h, nil, ctx)
        eq(built, 3, "a fight that went on is another one")
        Journal.list(h, nil, F.ctx("en"))
        eq(built, 5, "the language")
        -- the game told no names yet
        local told
        local early = { names = Names.new({ enemy = function() return told end }), i18n = i18n }
        i18n.set("ru")
        local _, fresh = F.build()
        h = history_of(fresh)
        eq(Journal.list(h, nil, early)[1].name, "Безымянный враг", "without a name")
        told = "Огр"
        eq(Journal.list(h, nil, early)[1].name, "Огр", "it has one now")
        -- the game in another language, the mod in the same
        built, told = 0, "Ogre"
        eq(entry(Journal.list(h, nil, early)[1]), "Ogre / ×3 / Победа / 4:15", "the name the game has for all now")
        Journal.list(h, nil, early)
        eq(built, 1, "built once for it")
    end)
    View.enemies = enemies
    if not ok then error(err, 0) end
end)

-- The list -----------------------------------------------------------------------------------------------------------

test("the fights' lines: a damaged fight has its outcome alone, the others and the session are as ever", function()
    local function damaged(harm)
        local f = Fight.new(0)
        F.hit(f, 1, F.GUTS, F.OGRE, 75000, 0)
        local snap = f:snapshot(12, true)
        harm(snap)
        return snap
    end
    local ways = {
        ["an enemy that is nobody"] = function(snap) snap.enemies[F.OGRE.key].actor = nil end,
        ["an enemy that is a number"] = function(snap) snap.enemies[F.OGRE.key] = 5 end,
        ["no list of enemies"] = function(snap) snap.enemies = "none" end,
    }
    for _, wrong in ipairs({ "long", {}, false }) do
        local list = Journal.list(history_of(F.snap, damaged(function(snap) snap.duration = wrong end)), nil, F.ctx("ru"))
        eq(#list, 2, "a time that is none"); eq(list[2].time, "0:00", "a time that is none")
    end
    for what, harm in pairs(ways) do
        local s = Session.new()
        s:keep(F.snap, nil, {})
        local list = Journal.list(history_of(F.snap, damaged(harm), F.chart), s, F.ctx("ru"))
        eq(#list, 3, what)
        eq(entry(list[2]):match("^.- / %- / %- / (.*)$"), "0:12", what .. ": no name, no number")
        eq(list[2].name == "Победа" or list[2].name == "Бой окончен", true, what .. ": how it ended: " .. list[2].name)
        eq(list[1].name ~= list[2].name and list[3].name ~= list[2].name, true, what .. ": the others")
        eq(list[0].name, "Вся сессия", what)
        s.total = function() error("no sum") end
        eq(#Journal.list(history_of(F.snap, F.chart), s, F.ctx("ru")), 2, "without the session")
    end
end)

test("list: the largest health first; one kind of one full HP is one row, of two full HPs two", function()
    local f = Fight.new(0)
    local function blow(t, e, left) F.hit(f, t, F.GUTS, e, e.max_hp, left) end
    for i = 1, 3 do blow(i, enemy("s" .. i, "ch2100", 11000), i < 3 and 0 or 5000) end
    for i = 4, 5 do blow(i, enemy("s" .. i, "ch2100", 15000), 0) end
    blow(6, enemy("w1", "ch2300", 80000), 0)
    blow(7, enemy("w2", "ch2400", 9000), 8000)
    blow(8, enemy("w3", "ch2500", 500), 400)
    local snap = f:snapshot(20, true)
    snap.enemies.w3.max_hp = 0
    local m = Journal.enemies(snap, plain_ctx("ru"), 1)
    eq(field(m.rows, "name"), "ch2300 | ch2100 | ch2100 | ch2400 | ch2500", "names")
    eq(field(m.rows, "times"), "nil | ×2 | ×3 | nil | nil", "how many")
    eq(field(m.rows, "hp"), "80 000 | 15 000 | 11 000 | 9 000 | ", "full HP, none when it is not known")
    eq(field(m.rows, "under"), "80 000 здоровья | 15 000 здоровья | 11 000 здоровья | 9 000 здоровья | ",
        "the line under the name says of what")
    eq(field(m.rows, "status"), "убит | 2 из 2 | 2 из 3 | жив | жив", "killed, how many, alive")
    eq(m.card.status, "убит на 0:06", "when is on the card")
    m = Journal.enemies(snap, plain_ctx("en"), 1)
    eq(m.rows[3].status, "2 of 3", "English")
    eq(field(m.rows, "under"), "80 000 HP | 15 000 HP | 11 000 HP | 9 000 HP | ", "English")
end)

test("list: enemies that look the same are one row: one name, one full HP, one medallion or none", function()
    local snap = F.skeletons()
    local function rows(ctx) return Journal.enemies(snap, ctx, 1).rows end
    local r = rows(F.skeletons_ctx(F.SKELETONS))
    eq(field(r, "name"), "Огр | Скелет | Скелет", "names"); eq(field(r, "times"), "nil | ×3 | ×2", "added")
    eq(field(r, "hp"), "40 000 | 15 000 | 11 000", "by their health")
    eq(r[2].status, "3 из 3", "all of them"); eq(r[3].status, "1 из 2", "one lives")
    r = rows(F.skeletons_ctx(F.SKELETONS, { [2261] = 21, [2265] = 21 }))
    eq(field(r, "times"), "nil | ×3 | ×2", "one medallion")
    r = rows(F.skeletons_ctx(F.SKELETONS, { [2265] = 21 }))
    eq(field(r, "times"), "nil | ×2 | nil | ×2", "one of the kinds has a medallion")
    eq(field(r, "badge"), "nil | nil | 21 | nil", "which is seen")
    r = rows(F.skeletons_ctx({ ch2261 = "Скелет", ch2265 = "Гуль" }))
    eq(field(r, "name"), "Безымянный враг | Скелет | Гуль | Безымянный враг", "called otherwise")
end)

test("list: those of one look whose cards say another weakness are apart, in the tab alone", function()
    local ctx = F.skeletons_ctx(F.SKELETONS)
    local function counts(signs, kinds)
        local snap = F.skeletons()
        snap.detail.signs, snap.detail.kinds = signs, kinds
        local out = {}
        for i, g in ipairs(Journal.groups(snap, ctx)) do out[i] = #g.members end
        eq(table.concat(out, " "), "1 3 2", "in the summary they are one row whatever the card says")
        return field(Journal.enemies(snap, ctx, 1).rows, "times")
    end
    local function weak(jt, times)
        return { place = { kind = "head", times = times or 1.5 }, weak = { jt }, weak_weapon = "Blow",
            resist = { "Ice" } }
    end
    local TOGETHER, APART = "nil | ×3 | ×2", "nil | ×2 | nil | ×2"
    eq(counts(nil, nil), TOGETHER, "nothing is known of them")
    eq(counts({ c2261 = weak("Fire"), c2265 = weak("Fire") }), TOGETHER, "the same signs")
    eq(counts({ c2261 = weak("Fire"), c2265 = weak("Fire", 1.500001) }), TOGETHER, "the same as it is said")
    eq(counts({ c2261 = weak("Fire"), c2265 = weak("Light") }), APART, "another element")
    for what, other in pairs({ weak_weapon = "Slash", resist = { "Ice", "Thunder" }, resist_weapon = "Slash" }) do
        local signs = weak("Fire")
        signs[what] = other
        eq(counts({ c2261 = weak("Fire"), c2265 = signs }), APART, "another " .. what)
    end
    eq(counts({ c2261 = weak("Fire"), c2265 = weak("Fire", 2) }), APART, "the head takes another multiple")
    eq(counts({ c2261 = weak("Fire") }), TOGETHER, "of one nothing is known")
    eq(counts(nil, { c2261 = { enabled = 0xFFFFFF }, c2265 = { enabled = 0xFFFFFF - 4 } }), APART, "one cannot sleep")
    eq(counts(nil, { c2265 = { enabled = 0xFFFFFF - 4 } }), TOGETHER, "the other was never looked at")
    eq(counts(nil, { c2261 = { enabled = 0xFFFFFF, weak = 1 }, c2265 = { enabled = 0xFFFFFF, weak = 2 } }), TOGETHER,
        "what the card does not say does not count")
end)

test("list: those of one look with other tables are apart, by what this fight or another knows of both", function()
    local function mult(fire) return { 1, 1, 1, fire, 1, 1, 1, 1 } end
    local function body(fire) return { { place = "body", mult = mult(fire) } } end
    local newer = F.skeletons()
    newer.detail.weaknesses = { c2261 = body(2), c2265 = body(0.5) }
    local history = History.new(3)
    history:push(newer)
    local ctx = F.skeletons_ctx(F.SKELETONS)
    ctx.history = function() return history end
    local function counts(tables, signs)
        local snap = F.skeletons()
        snap.detail.weaknesses, snap.detail.signs = tables, signs
        return field(Journal.enemies(snap, ctx, 1).rows, "times")
    end
    local TOGETHER, APART = "nil | ×3 | ×2", "nil | ×2 | nil | ×2"
    eq(counts({ c2261 = body(2), c2265 = body(2) }), TOGETHER, "the same")
    eq(counts({ c2261 = body(2), c2265 = body(0.5) }), APART, "another number")
    local two = { { place = "body", mult = mult(2) }, { place = "hard", mult = mult(1.5) } }
    eq(counts({ c2261 = body(2), c2265 = two }), APART, "another row")
    eq(counts({ c2261 = { { place = "head", mult = mult(2) } }, c2265 = body(2) }), APART, "another place")
    eq(counts({ c2261 = body(2) }), APART, "the other as the newer fight has it")
    eq(counts(nil), APART, "a fight kept without tables: both as the newer one has them")
    newer.detail.weaknesses.c2265 = nil
    eq(counts(nil), TOGETHER, "that one knows only one of them")
    local FIRE, LIGHT = { weak = { "Fire" } }, { weak = { "Light" } }
    eq(counts(nil, { c2261 = FIRE, c2265 = LIGHT }), APART, "by their signs")
    eq(counts({ c2265 = body(2) }, { c2261 = FIRE, c2265 = LIGHT }), TOGETHER, "both tables are known: by them alone")
    history = History.new(3)
    eq(counts({ c2261 = body(2) }), TOGETHER, "one was never hit, so nothing is known of it")
    eq(counts({ c2261 = body(1), c2265 = body(2) }), APART, "one takes every type as it is, one does not")
    local angry = { { place = "body", mult = mult(2) }, { place = "body", state = "Angry", mult = mult(3) } }
    eq(counts({ c2261 = body(2), c2265 = angry }), TOGETHER, "one hit once, before its other states were read")
end)

test("list: a kind of which nothing is known is with the first of its look, whichever that is", function()
    local f = Fight.new(0)
    for i, id in ipairs({ "ch2265", "ch2266", "ch2265", "ch2261", "ch2266" }) do
        F.hit(f, i, F.GUTS, enemy("s" .. i, id, 15000), 15000, 0)
    end
    local snap = f:snapshot(20, true)
    local function body(fire) return { { place = "body", mult = { 1, 1, 1, fire, 1, 1, 1, 1 } } } end
    local function rows(tables)
        snap.detail.weaknesses = tables
        local out = {}
        for i = 1, 9 do
            local m = Journal.enemies(snap, F.skeletons_ctx(F.SKELETONS), i)
            if m.sel ~= i then break end
            out[i] = (m.card.times or "×1") .. " " .. (m.card.takes and m.card.takes.rows[1].cells[4].text or "none")
        end
        return table.concat(out, " | ")
    end
    eq(rows({ c2261 = body(2), c2265 = body(0.5) }), "×3 ×2,0 | ×2 ×0,5", "unknown and first")
    eq(rows({ c2266 = body(2), c2265 = body(0.5) }), "×3 ×2,0 | ×2 ×0,5", "between the two")
    eq(rows({ c2265 = body(0.5) }), "×5 ×0,5", "two of them"); eq(rows(nil), "×5 none", "all of them")
end)

test("list: healths that are shown alike are one row of one health, and no \"up to\"", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, enemy("a", "ch2261", 812.4), 812.4, 10)
    F.hit(f, 2, F.GUTS, enemy("b", "ch2261", 812.3), 812.3, 10)
    F.hit(f, 3, F.GUTS, enemy("c", "ch2265", 811.6), 811.6, 10)
    local snap, ctx = f:snapshot(20, true), F.skeletons_ctx(F.SKELETONS)
    local groups = Journal.groups(snap, ctx)
    eq(#groups, 1, "one look"); eq(Journal.row(groups[1], ctx).hp, "812", "in the journal")
    eq(View.summary(snap, ctx).enemies[1].hp, "812", "in the meter")
    ctx = plain_ctx("ru")
    groups = Journal.groups(snap, ctx)
    eq(#groups, 2, "two names"); eq(Journal.rest(groups, ctx)[1].hp, "812", "of all that have no row of their own")
end)

test("list: a row's enemies are in the order they died in, then those that live", function()
    local f = Fight.new(0)
    for i, x in ipairs({ { "d", 9 }, { "a" }, { "c", 5 }, { "e", 7 }, { "b" } }) do
        local e = enemy(x[1], "ch2261", 15000)
        F.hit(f, i / 10, F.GUTS, e, 15000, 9000)
        if x[2] then F.hit(f, x[2], F.GUTS, e, 9000, 0) end
    end
    local snap = f:snapshot(20, true)
    local function order()
        local out = {}
        for i, m in ipairs(Journal.groups(snap, F.skeletons_ctx(F.SKELETONS))[1].members) do
            eq(m.e, snap.enemies[m.key], "its entry")
            out[i] = m.key
        end
        return table.concat(out, " ")
    end
    eq(order(), "c e d a b", "by the time, the living by their keys")
    snap.enemies.c.killed_at = nil
    eq(order(), "e d c a b", "one whose time is not known is after those with one")
end)

test("list: the enemy that was chosen stays chosen, in the row that has it now", function()
    local f = Fight.new(0)
    for i, x in ipairs({ { "g1", "ch2261", 900 }, { "h1", "ch2265", 900 }, { "g2", "ch2261", 900 },
            { "w", "ch2300", 500 }, { "h2", "ch2265", 900 } }) do
        F.hit(f, 10 - i, F.GUTS, enemy(x[1], x[2], x[3]), x[3], 100)
    end
    local snap = f:snapshot(20, true)
    local told = { ch2261 = "Гоблин", ch2265 = "Хобгоблин", ch2300 = "Волк" }
    local ctx = F.skeletons_ctx(told)
    local rows = Journal.enemies(snap, ctx, 1).rows
    eq(field(rows, "name"), "Гоблин | Хобгоблин | Волк"); eq(field(rows, "key"), "g1 | h1 | w", "each row's first one")
    local function chosen(sel, key)
        local m = Journal.enemies(snap, ctx, sel, key)
        return m.sel .. " " .. m.card.name .. " " .. (m.card.times or "-")
    end
    eq(chosen(1, "w"), "3 Волк -", "by its key, whatever the number")
    eq(chosen(2, "nobody"), "2 Хобгоблин ×2", "one that is not there: by the number")
    told.ch2265 = "Гоблин"
    eq(chosen(1, "g1"), "1 Гоблин ×4"); eq(chosen(2, "h1"), "1 Гоблин ×4", "in one row with the first now")
    eq(chosen(3, "w"), "2 Волк -", "the row over it is gone")
    told.ch2265 = "Хобгоблин"
    eq(chosen(1, "h1"), "2 Хобгоблин ×2", "apart again")
end)

test("card: of several kinds that look the same it is about all of them", function()
    local ctx, snap = F.skeletons_ctx(F.SKELETONS), F.skeletons()
    local m = Journal.enemies(snap, ctx, 2)
    local c = m.card
    eq(c.name .. " " .. c.times .. ", " .. c.status, "Скелет ×3, убито 3 из 3")
    -- s2 (Guts) by ×2, s3 (Torinald) by ×3, s5 (Torinald) by ×5: a blow each that took all of it
    eq(#c.mults, 1); eq(c.mults[1].mult, "×3,33", "the multiplier of all the blows together")
    eq(line(c.people[1]), "Torinald: 2 30 000 67% - -", "both he killed, of the health of the three")
    eq(line(c.people[2]), "Guts: 1 15 000 33% - -")
    near(c.bar[1].share, 2 / 3, 1e-9); near(c.bar[2].share, 1 / 3, 1e-9); eq(#c.bar, 2, "nothing is left of them")
end)

test("list: on equal full HP the one the party hit last comes first", function()
    local ogre, wolf = enemy("e1", "ch2300", 7600), enemy("e2", "ch2211", 7600)
    local f = Fight.new(0)
    local function order(t)
        local snap = f:snapshot(t)
        eq(field(Journal.enemies(snap, plain_ctx("ru"), 1).rows, "name"):gsub(" |", ","),
            (Journal.header(snap, plain_ctx("ru"), 1, 1).names[1]:gsub(" ×%d", "")), "the header has the same order")
        return field(Journal.enemies(snap, plain_ctx("ru"), 1).rows, "name")
    end
    F.hit(f, 1, F.GUTS, ogre, 7600, 5000)
    F.hit(f, 2, F.GUTS, wolf, 7600, 7500)
    eq(order(3), "ch2211 | ch2300", "the wolf, hit last, though it took less")
    F.hit(f, 4, F.TORI, ogre, 5000, 4990)
    eq(order(5), "ch2300 | ch2211", "the ogre hit again")
    -- a row of several: the hit on any of them counts; so does an ally's hit on an enemy the party fights
    local a, b = enemy("e4", "ch2210", 7600), enemy("e5", "ch2210", 7600)
    F.hit(f, 6, F.GUTS, a, 7600, 7500)
    F.hit(f, 7, F.LEO, b, 7600, 7590)
    eq(order(8), "ch2210 | ch2300 | ch2211", "the lizards")
end)

test("list: none killed of several is «живы»; a kill without a time is the word", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 7000)
    F.hit(f, 1, F.GUTS, F.LIZ2, 7600, 7000)
    F.hit(f, 2, F.GUTS, F.OGRE, 75000, 0)
    local snap = f:snapshot(5, true)
    snap.enemies[F.OGRE.key].killed_at = nil
    local m = Journal.enemies(snap, F.ctx("ru"), 1)
    eq(field(m.rows, "status"), "убит | живы", "ru"); eq(m.card.status, "убит", "its card")
end)

test("list: the badge of a kind that has a picture, asked with its id", function()
    local ctx = F.ctx("ru")
    ctx.badge = function(id) return id == 2300 and 21 or nil end
    local m = Journal.enemies(F.snap, ctx, 1)
    eq(field(m.rows, "badge"), "21 | nil", "the ogre's"); eq(m.card.badge, 21, "on its card")
    eq(Journal.enemies(F.snap, F.ctx("ru"), 1).rows[1].badge, nil, "nobody to ask")
end)

test("list: what does not fit as one row: how many enemies, the largest health, how many killed", function()
    local f = Fight.new(0)
    local function blow(key, id, hp, left) F.hit(f, 1, F.GUTS, enemy(key, id, hp), hp, left) end
    blow("a", "ch2300", 80000, 0); blow("b", "ch2400", 9000, 0); blow("c", "ch2400", 9000, 100)
    blow("d", "ch2500", 300, 0)
    local groups = Journal.groups(f:snapshot(5), F.ctx("ru"))
    local r = Journal.rest(groups, F.ctx("ru"))[2]
    eq(r.name, "Ещё 3", "enemies, not rows"); eq(r.hp, "до 9 000", "the largest"); eq(r.status, "2 из 3", "killed")
    r = Journal.rest(groups, F.ctx("en"))[3]
    eq(r.name, "1 more", "one"); eq(r.hp, "300", "all of one health"); eq(r.status, "1 of 1", "killed")
end)

test("the selection is clamped to the list", function()
    eq(Journal.enemies(F.snap, F.ctx("ru"), 0).sel, 1, "below")
    local m = Journal.enemies(F.snap, F.ctx("ru"), 99)
    eq(m.sel, 2, "above"); eq(m.card.name, "Ящер", "the last row's card"); eq(m.card.times, "×2", "how many")
    eq(Journal.enemies(F.snap, F.ctx("ru"), nil).sel, 1, "nil")
    local empty = Journal.enemies(Fight.new(0):snapshot(5, true), F.ctx("ru"), 3)
    eq(#empty.rows, 0, "no rows"); eq(empty.sel, 1, "selection"); eq(empty.card, nil, "no card")
    eq(#Journal.enemies(nil, F.ctx("ru"), 3).rows, 0, "no fight")
end)

-- The card -----------------------------------------------------------------------------------------------------------

test("card: when it was killed, whoever did it, or the health it has left", function()
    eq(card(F.snap, 1).status, "убит на 4:12", "ogre")
    eq(card(F.snap, 1, "en").status, "killed at 4:12", "English")
    eq(card(F.snap, 2).status, "убито 1 из 2", "two of a kind")
    eq(card(F.snap, 2, "en").status, "killed 1 of 2", "English")
    local _, snap = F.build()
    local e = snap.enemies[F.OGRE.key]
    e.killed_at = 5
    for _, killer in ipairs({ F.TORI.key, F.LEO.key, "other", "env", "nobody" }) do
        e.killer = killer
        eq(card(snap, 1).status, "убит на 0:05", "finished by " .. killer)
    end
    e.killed_at, e.killer = nil, F.TORI.key
    eq(card(snap, 1).status, "убит", "the time not kept"); eq(card(snap, 1, "en").status, "killed", "English")
    e.killed, e.hp = false, 21982.4
    eq(card(snap, 1).status, "жив, 21 982 из 75 000 здоровья", "alive")
    eq(card(snap, 1, "en").status, "alive, 21 982 of 75 000 HP", "English")
    e.max_hp, e.hp = 0, nil
    eq(card(snap, 2).status, "жив", "health not known: the last row")
end)

test("card: of the only enemy of a fight, killed, nothing is said: the list and the outcome have it", function()
    -- the ogre with `others` more enemies beside it
    local function fought(left, others)
        local f = Fight.new(0)
        F.hit(f, 3, F.GUTS, F.OGRE, 75000, left)
        for i, e in ipairs(others or {}) do F.hit(f, 3 + i, F.GUTS, e, 7600, 0) end
        f:finish(20, "win")
        return f:snapshot(20, true)
    end
    local alone = fought(0)
    for _, lang in ipairs({ "ru", "en" }) do
        local m = Journal.enemies(alone, F.ctx(lang), 1)
        eq(m.card.status, nil, lang); eq(m.rows[1].status, i18n.t("killed"), "the list says so")
    end
    alone.enemies[F.OGRE.key].killed_at = nil
    eq(card(alone, 1).status, nil, "the time not kept")
    eq(card(fought(100), 1, "en").status, "alive, 100 of 75 000 HP", "it lives")
    local snap = fought(0, { F.LIZ1 })
    eq(card(snap, 1).status, "убит на 0:03", "two of two kinds: when"); eq(card(snap, 2).status, "убит на 0:04", "each")
    eq(card(fought(0, { F.LIZ1, F.LIZ2 }), 2).status, "убито 2 из 2", "two alike")
    local small = enemy("small", "ch2300", 40000)
    snap = fought(0, { small })
    eq(#Journal.enemies(snap, F.ctx("ru"), 1).rows, 2, "of one kind, of two sizes")
    eq(card(snap, 1).status, "убит на 0:03", "when, too")
    snap = fought(0)
    snap.enemies[F.LIZ1.key] = { actor = F.LIZ1, max_hp = 0 }
    eq(card(snap, 1).status, "убит на 0:03", "one that nobody hit counts too")
end)

test("card: the statuses that cannot work, by the game's names with a capital, without the unclear one", function()
    eq(T.str(card(F.snap, 1).immune and { table.concat(card(F.snap, 1).immune, ", ") }),
        "Отравление, Быстродействующий яд, Сон, Обморок, Обморожение, Ледяные оковы, Оцепенение", "ru")
    eq(table.concat(card(F.snap, 1, "en").immune, ", "),
        "Blighted, Fulminant Poison, Sleep, Unconscious, Frostbite, Ice-Bound, Shock", "en")
    eq(card(F.snap, 2).immune, nil, "a kind nothing is known of")
    local messages = { ui080101_46 = "Недуг: осмоление", ui080101_40 = "ёжик", ui080101_42 = "Debilitation: sleep" }
    local ctx = { names = Names.new({ message = function(name) return messages[name] end }), i18n = i18n }
    i18n.set("ru")
    local _, snap = F.build()
    local kind = snap.detail.kinds.c2300
    kind.enabled = 8388607 + 8388608 - 1024 - 2 - 4 - 512 - 8388608 -- Oil, Poison, Sleep, Freeze and Blind do not work
    eq(table.concat(Journal.enemies(snap, ctx, 1).card.immune, ", "), "Ёжик, Sleep, Ледяные оковы, Осмоление",
        "the game's messages cut after «: », the mod's words without one; no Blind")
    kind.enabled = 8388607
    eq(card(snap, 1).immune, nil, "Blind alone is none")
    for _, bad in ipairs({ "x", 130.5 }) do
        kind.enabled = bad
        eq(card(snap, 1).immune, nil, "unreadable: " .. tostring(bad))
    end
    kind.enabled = nil
    eq(card(snap, 1).immune, nil, "not read")
    snap.detail.kinds.c2300 = "broken"
    eq(card(snap, 1).immune, nil, "no record")
end)

test("unclear statuses: Blind alone, marked by its entry; mark_unclear adds « ?» to its text only", function()
    local unclear = {}
    for _, s in ipairs(Journal.STATUSES) do
        if s.unclear then unclear[#unclear + 1] = s.name end
    end
    eq(table.concat(unclear, " "), "Blind", "Blind's entry has unclear = true, no other")
    eq(Journal.mark_unclear("Blind", "Ослепление"), "Ослепление ?", "Blind")
    eq(Journal.mark_unclear("Blind", "Blindness"), "Blindness ?", "Blind in English")
    eq(Journal.mark_unclear("Sleep", "Сон"), "Сон", "another status as it is")
    eq(Journal.mark_unclear("Stun", "Stun"), "Stun", "a name that is no entry as it is")
    eq(Journal.mark_unclear(nil, "x"), "x", "no name"); eq(Journal.mark_unclear(5, "5"), "5", "a number")
end)

-- A card's table: "head*: ×1,2 ×1,0+ ..." a row, "+" for good, "-" for bad, "0" for nothing, "!" for the best.
local function table_text(takes)
    if takes == nil then return "none" end
    local out = {}
    for i, r in ipairs(takes.rows) do
        local cells = {}
        for n, c in ipairs(r.cells) do
            cells[n] = c.text .. (({ good = "+", bad = "-", none = "0" })[c.tone] or "") .. (c.best and "!" or "")
        end
        out[i] = r.label .. (r.weak and "*" or "") .. ": " .. table.concat(cells, " ")
    end
    return table.concat(out, "\n")
end

local ONES = { 1, 1, 1, 1, 1, 1, 1, 1 }
local DEMON = { { place = "head", weak = true, mult = { 1.2, 1.2, 1, 1, 1, 1, 1, 1 } }, { place = "body", mult = ONES },
    { place = "hard", mult = { 0.25, 0.5, 0, 0.5, 0.5, 0.5, 0.5, 0.5 } },
    { place = "head", weak = true, state = "Serious", mult = { 1.5, 1.5, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2 } } }

test("card: the table of its weaknesses, in place of the signs and of the measured multipliers", function()
    local _, snap = F.build()
    snap.detail.weaknesses = { c2300 = DEMON }
    snap.detail.signs = { c2300 = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = {} } }
    local c = card(snap, 1)
    eq(table.concat(c.takes.heads, " "), "Режущий Дробящий Стрелковый Огонь Лёд Молния Свет Магия")
    eq(table_text(c.takes), "Голова*: ×1,2+! ×1,2+! ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0\n"
        .. "Тело: ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0\n"
        .. "Самое прочное место: ×0,25- ×0,5- ×0,00 ×0,5- ×0,5- ×0,5- ×0,5- ×0,5-\n"
        .. "Голова, 2-я фаза*: ×1,5+! ×1,5+! ×1,2+ ×1,2+ ×1,2+ ×1,2+ ×1,2+ ×1,2+")
    eq(c.signs, nil, "no signs"); eq(c.mults, nil, "no measured ones"); eq(c.immune ~= nil, true, "No Effect stays")
    c = card(snap, 1, "en")
    eq(table.concat(c.takes.heads, " "), "Slash Strike Ranged Fire Ice Lightning Holy Magick")
    eq(c.takes.rows[4].label, "Head, 2nd Phase"); eq(c.takes.rows[3].label, "Toughest Part")
    eq(c.takes.rows[4].cells[1].text, "×1.5")
end)

test("card: the most of a table's row is marked while at most half of the types share it", function()
    local _, snap = F.build()
    local function marked(...)
        snap.detail.weaknesses = { c2300 = { { place = "body", mult = { ... } } } }
        local out = {}
        for i, cell in ipairs(card(snap, 1).takes.rows[1].cells) do out[i] = cell.best and "!" or "." end
        return table.concat(out)
    end
    eq(marked(1, 1, 1, 3, 1, 1, 1, 1), "...!....", "one"); eq(marked(2, 2, 2, 1, 2, 1, 1, 1), "!!!.!...", "four")
    eq(marked(2, 2, 2, 1, 2, 1, 1, 2), "........", "five"); eq(marked(1, 1, 0.8, 1, 1, 1, 1, 1), "........", "seven")
    eq(marked(1, 1, 1, 1, 1, 1, 1, 1), "........", "all")
end)

test("card: each place and each state of the table has its name in both languages, both sorts of rage one", function()
    local _, snap = F.build()
    for _, lang in ipairs({ "ru", "en" }) do
        local seen = {}
        local function label(place, state)
            snap.detail.weaknesses = { c2300 = { { place = place, state = state, mult = ONES } } }
            local s = card(snap, 1, lang).takes.rows[1].label
            eq(s:find("_", 1, true), nil, lang .. ": a text for " .. s); eq(seen[s], nil, lang .. ": twice: " .. s)
            seen[s] = true
            return s
        end
        for _, place in ipairs({ "head", "spot", "body", "hard" }) do
            label(place)
            for state in pairs(WeaknessRows.STATES) do
                if state ~= "Rampage" then label(place, state) end
            end
        end
        eq(i18n.t("jstate_Rampage"), i18n.t("jstate_Angry"), "no enemy met so far has both")
        eq(label("heart", "HeartExposure"), i18n.t("signs_place_heart"), "it is there only then")
    end
end)

test("card: the longest table of the kind that any fight has, its own first, then the newest", function()
    local ctx, history = F.ctx("ru"), History.new(5)
    ctx.history = function() return history end
    local function fight(tables)
        local _, snap = F.build()
        snap.detail.weaknesses = tables
        history:push(snap)
        return snap
    end
    local old = fight(nil)
    old.detail.signs = { c2300 = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = {} } }
    local function shown(snap, sel) return table_text(Journal.enemies(snap, ctx, sel).card.takes) end
    eq(shown(old, 1), "none", "nobody knows it")
    local c = Journal.enemies(old, ctx, 1).card
    eq(c.signs.place.times, 1.5, "its signs, then"); eq(#c.mults > 0, true, "and the measured multipliers")
    fight({ c2300 = { DEMON[1] }, c2210 = { DEMON[2] } })
    local new = fight({ c2300 = { DEMON[2] } })
    fight(nil)
    local BODY = "Тело: ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0 ×1,0"
    eq(shown(old, 1), BODY, "the newest that has one"); eq(Journal.enemies(old, ctx, 1).card.signs, nil, "no signs")
    eq(shown(old, 2), BODY, "another kind, from another fight")
    new.detail.weaknesses.c2300 = { DEMON[1] }
    history:push(old)
    old.detail.weaknesses = { c2300 = { DEMON[3] } }
    eq(shown(old, 1), "Самое прочное место: ×0,25- ×0,5- ×0,00 ×0,5- ×0,5- ×0,5- ×0,5- ×0,5-", "its own first")
    new.detail.weaknesses.c2300 = { DEMON[1], DEMON[2] }
    eq(select(2, shown(old, 1):gsub("\n", "")), 1, "two rows where another fight knows more")
    old.detail = nil
    eq(shown(old, 1):sub(1, 12), "Голова", "a fight without a detail too")
    ctx.history = nil
    eq(shown(old, 1), "none", "no history to look in")
end)

test("card: of a row of several kinds the table of any of them", function()
    local ctx, snap = F.skeletons_ctx(F.SKELETONS), F.skeletons()
    local history = History.new(1)
    ctx.history = function() return history end
    local newer = F.skeletons()
    newer.detail.weaknesses = { c2265 = { DEMON[2] } }
    history:push(newer)
    local c = Journal.enemies(snap, ctx, 2).card
    eq(c.times, "×3", "two kinds in it"); eq(c.takes.rows[1].label, "Тело", "the second one is known")
    snap.detail.weaknesses = { c2261 = { DEMON[2] }, c2265 = { DEMON[2], DEMON[4] } }
    c = Journal.enemies(snap, ctx, 2).card
    eq(c.times, "×3", "of one more is known"); eq(#c.takes.rows, 2, "which is shown")
end)

test("card: of a row of several kinds the signs and the statuses of the one of which they are known", function()
    local ctx, snap = F.skeletons_ctx(F.SKELETONS), F.skeletons()
    for _, kind in ipairs({ "c2261", "c2265" }) do
        snap.detail.signs = { [kind] = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = {} } }
        snap.detail.kinds = { [kind] = { enabled = 0xFFFFFF - 4 } }
        local c = Journal.enemies(snap, ctx, 2).card
        eq(c.times, "×3", "two kinds in it")
        eq(c.signs and c.signs.place.times, 1.5, "the signs of " .. kind)
        eq(c.immune and #c.immune, 1, "the status of " .. kind)
    end
end)

test("card: the signs kept with the fight, checked", function()
    local _, snap = F.build()
    eq(card(snap, 1).signs, nil, "a fight kept before them")
    snap.detail.signs = { c2300 = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, weak_weapon = "Slash",
        resist = { "Thunder", "Ice" } } }
    local s = card(snap, 1).signs
    eq(s.place.kind, "head", "place"); eq(s.place.times, 1.5, "times"); eq(T.str(s.weak), "Light", "weak")
    eq(s.weak_weapon, "Slash", "weapon"); eq(T.str(s.resist), "Thunder Ice", "resist"); eq(s.resist_weapon, nil, "none")
    eq(card(snap, 2).signs, nil, "another kind")
    snap.detail.signs = { c2300 = { place = { kind = "tail", times = "x" }, weak = { "Wind", "Fire" }, resist = 5,
        weak_weapon = "Fork" }, c2210 = { weak = {}, resist = {} } }
    s = card(snap, 1).signs
    eq(s.place, nil, "a place of no kind"); eq(T.str(s.weak), "Fire", "the types there are")
    eq(#s.resist, 0, "no list")
    eq(s.weak_weapon, nil, "no weapon")
    eq(card(snap, 2).signs, nil, "nothing to say")
    snap.detail.signs = "broken"
    eq(card(snap, 1).signs, nil, "no table")
end)

test("card: the measured multipliers, the type with the most damage first, bad and good ones marked", function()
    local f = Fight.new(0)
    local function hit(t, jt, before, after, element)
        F.hit(f, t, F.GUTS, F.OGRE, 75000 - t, 75000 - t - math.max(1, after), { element = element,
            region = F.region({ [jt] = before }, { [jt] = after }), final = after, hp1 = 75000 - t - after })
    end
    hit(1, "Slash", 1000, 900)
    hit(2, "Blow", 1000, 500)
    hit(3, "Magic", 1000, 1200, "Fire")
    hit(4, "Magic", 1000, 210, "Thunder")
    hit(5, "Shoot", 1000, 0)
    hit(6, "Magic", 100, 119, "Ice")
    local m = card(f:snapshot(9, true), 1).mults
    eq(field(m, "label"), "Огонь | Режущий | Дробящий | Молния | Лёд | Стрелковый", "by damage")
    eq(field(m, "mult"), "×1,2 | ×0,9 | ×0,5 | ×0,21 | ×1,19 | ×0,0", "the numbers")
    eq(field(m, "tone"), "good | nil | bad | bad | nil | bad", "×1,2 and more, ×0,5 and less")
    -- a type whose damage shows as 0 but works, and one without a region step, are not told
    f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.OGRE, 75000, 75000, { region = F.region({ Slash = 0.3 }, { Slash = 0.3 }) })
    F.hit(f, 2, F.GUTS, F.OGRE, 75000, 74000, { types = { Blow = 1000 } })
    eq(#card(f:snapshot(9, true), 1).mults, 0, "none")
end)

test("card: who took its health: every share is of the enemy's health", function()
    local c = card(F.snap, 1)
    eq(#c.people, 2, "the party"); eq(c.empty, nil, "something to show")
    local a, b = c.people[1], c.people[2]
    eq(line(a), "Torinald: 2 73 800 98% - -", "the most first"); eq(line(b), "Guts: 1 700 1% - -", "then the player")
    eq(a.kind, "pawn", "kind"); eq(a.job, 4, "job"); eq(a.order, 1, "slot"); eq(a.shade, 1, "shade")
    eq(a.key, "a2", "key")
    eq(line(a.skills[1]), "Обычные атаки: 2 73 800 98% 36 900 72 800", "his skill")
    eq(line(b.skills[1]), "Дождь стрел: 1 700 1% 700 700", "the player's")
    eq(#c.others, 1, "one ally"); eq(line(c.others[1]), "Leo: 1 500 1% - -", "by his name")
    eq(#c.bar, 3, "two of the party and the grey rest")
    near(c.bar[1].share, 73800 / 75000, 1e-9, "Torinald"); eq(c.bar[1].kind, "pawn", "his colour")
    eq(c.bar[1].job, 4, "job")
    near(c.bar[2].share, 700 / 75000, 1e-9, "Guts")
    near(c.bar[3].share, 500 / 75000, 1e-9, "the ally"); eq(c.bar[3].grey, true, "grey")
end)

test("card: a living enemy's health stays open at the bar's end; two of a kind are one health", function()
    local c = card(F.snap, 2)
    eq(line(c.people[1]), "Torinald: 1 7 600 50% - -", "half of the health of both")
    eq(line(c.people[2]), "Guts: 1 400 3% - -", "the other")
    near(c.bar[1].share, 0.5, 1e-9, "first"); near(c.bar[2].share, 400 / 15200, 1e-9, "second")
    eq(#c.bar, 2, "the rest is left")
end)

test("card: health that is gone unseen is grey and Other's, a little of it grey alone", function()
    local function of(first, last)
        local f = Fight.new(0)
        F.hit(f, 1, F.GUTS, F.LIZ1, first, last, { skill = F.NORMAL })
        return card(f:snapshot(5, true), 1)
    end
    local c = of(3800, 0) -- half of its health was gone before the mod saw it
    eq(line(c.people[1]), "Guts: 1 3 800 50% - -", "his half")
    eq(line(c.others[1]), "Прочее:  3 800 50% - -", "the unseen half, its hits not known")
    near(c.bar[2].share, 0.5, 1e-9, "grey"); eq(c.bar[2].grey, true, "grey")
    c = of(7580, 0)
    eq(#c.others, 0, "20 of 7 600: no line"); near(c.bar[1].share + c.bar[2].share, 1, 1e-9, "but the bar is whole")
end)

test("card: more damage than health, or a health not known: the shares are of the damage", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 1000, { skill = F.NORMAL })
    F.hit(f, 2, F.TORI, F.LIZ1, 6000, 0, { skill = F.NORMAL }) -- it healed in between
    local snap = f:snapshot(5, true)
    local c = card(snap, 1)
    eq(c.people[1].share, "52%", "6 600 of 12 600"); eq(c.people[2].share, "48%", "6 000 of 12 600")
    near(c.bar[1].share + c.bar[2].share, 1, 1e-9, "a full bar"); eq(#c.bar, 2, "nothing grey")
    eq(#c.others, 0, "no Other")
    for _, e in pairs(snap.enemies) do e.max_hp, e.killed, e.hp = 0, false, nil end
    c = card(snap, 1)
    eq(c.people[1].share, "52%", "the health not known"); near(c.bar[1].share + c.bar[2].share, 1, 1e-9, "a full bar")
end)

test("card: allies in one line, falls, Other and other enemies after the party", function()
    local f = Fight.new(0)
    local hp = F.OGRE.max_hp
    local function hit(by, amount, o)
        F.hit(f, 1, by, F.OGRE, hp, hp - amount, o or { skill = F.NORMAL })
        hp = hp - amount
    end
    local leo2 = { key = "a33", name = "Ann", kind = "ally", base_id = "ch300001_00", max_hp = 1800 }
    hit(F.TORI, 30000); hit(F.LEO, 1000); hit(leo2, 2000)
    hit(nil, 1500, { own = "self", types = { Fixed = 1500 } })
    hit(nil, 750, { status = "Poison", skill = { status = "Poison" } })
    hit(F.LIZ1, 3000, { types = { Slash = 3000 } })
    local c = card(f:snapshot(5, true), 1)
    eq(#c.people, 1, "one of the party")
    eq(field(c.others, "name"), "Союзники | Падения и среда | Прочее | Другие враги", "the others in this order")
    eq(field(c.others, "value"), "3 000 | 1 500 | 750 | 3 000", "what they took")
    eq(field(c.others, "share"), "4% | 2% | 1% | 4%", "of its health")
    eq(field(c.others, "hits"), "2 | 1 | 1 | ", "hits")
    eq(#c.bar, 2, "the party and one grey part"); near(c.bar[2].share, 8250 / 75000, 1e-9, "all of the others")
    eq(field(card(f:snapshot(5, true), 1, "en").others, "name"),
        "Allies | Falls and Environment | Other | Other Enemies", "en")
end)

test("card: what stands for the skills that do not fit", function()
    local f = Fight.new(0)
    local hp = F.OGRE.max_hp
    for i, id in ipairs({ "Job02_ThreefoldArrow", "Job02_Explosive", "Job03_Frigor", "Job04_Pilfer" }) do
        for _ = 1, 2 do
            local amount = 10000 - 2000 * i
            F.hit(f, i, F.GUTS, F.OGRE, hp, hp - amount, { skill = { id = id } })
            hp = hp - amount
        end
    end
    F.hit(f, 9, F.GUTS, F.OGRE, hp, hp, { skill = { id = "Job04_Shadow" } }) -- took nothing: no line
    local p = card(f:snapshot(9, true), 1).people[1]
    eq(field(p.skills, "name"), "Дождь стрел | Взрывная стрела | Мороз | Кража", "the strongest first, none of 0")
    eq(p.hits, "9", "the totals count every hit")
    eq(line(p.rest[3]), "Ещё 2: 4 12 000 16% - -", "the last two"); eq(line(p.rest[4]), "Ещё 1: 2 4 000 5% - -", "one")
    eq(line(p.rest[1]), "Ещё 4: 8 40 000 53% - -", "all"); eq(#p.rest, 4, "one for each")
end)

test("card: what it dealt, to whom", function()
    local a = card(F.snap, 1).attacks
    eq(a.total, "700", "all of it"); eq(#a.rows, 1, "one friend")
    eq(a.rows[1].name, "Guts", "who"); eq(a.rows[1].value, "700", "how much")
    eq(card(F.snap, 2).attacks, nil, "the lizards did nothing")
    local f = F.build()
    F.hit(f, 100, F.OGRE, F.TORI, 2400, 1000, { types = { Blow = 1400 } })
    F.hit(f, 101, F.OGRE, F.LEO, 1800, 1800, { types = { Blow = 0 } })
    a = card(f:snapshot(255, true), 1).attacks
    eq(field(a.rows, "name"), "Torinald | Guts", "the most first, nobody with 0"); eq(a.total, "2 100", "total")
end)

test("card: what it dealt is the party's alone, in the rows and in the total", function()
    local function hurt(victims)
        local f = Fight.new(0)
        F.hit(f, 1, F.GUTS, F.OGRE, 75000, 74000)
        for i, v in ipairs(victims) do F.hit(f, 1 + i, F.OGRE, v[1], v[1].max_hp, v[1].max_hp - v[2]) end
        return f:snapshot(20, true)
    end
    local snap = hurt({ { F.LEO, 800 }, { F.TORI, 300 } })
    local a = card(snap, 1).attacks
    eq(field(a.rows, "name"), "Torinald", "the pawn, not the escort"); eq(a.rows[1].value, "300", "his")
    eq(a.total, "300", "nor in the total")
    local record = snap.detail.foes[F.OGRE.key].attacks
    eq(record[F.LEO.key].dealt, 800, "the fight's record has it all the same")
    eq(card(hurt({ { F.LEO, 800 } }), 1).attacks, nil, "only the escort: no line")
    eq(card(hurt({ { F.LEO, 800 }, { F.TORI, 0 } }), 1).attacks, nil, "a blocked blow beside it: none either")
    a = card(hurt({ { F.TORI, 300 }, { F.GUTS, 500 }, { F.LEO, 800 } }), 1).attacks
    eq(field(a.rows, "name"), "Guts | Torinald", "the player and the pawn"); eq(a.total, "800", "of both")
    -- another enemy, and one that the fight does not know
    record[F.LIZ1.key], record.nobody = { dealt = 50, hits = 1, types = {} }, { dealt = 70, hits = 1, types = {} }
    snap.actors[F.LIZ1.key] = { actor = F.LIZ1 }
    eq(card(snap, 1).attacks.total, "300", "nobody else either")
end)

test("card: an enemy nobody hit says so once; hits that took nothing; a fight without the detail", function()
    local f = F.build()
    local wolf = enemy("a13", "ch2211", 3000)
    wolf.base_id = "ch221001_00"
    F.hit(f, 100, wolf, F.GUTS, 1300, 1250, { types = { Blow = 50 } })
    local m = Journal.enemies(f:snapshot(255, true), F.ctx("ru"), 3)
    local c = m.card
    eq(c.name, "Волк", "the wolf"); eq(c.empty, "Ударов не было", "said so")
    eq(c.people, nil, "no table"); eq(c.bar, nil, "no bar"); eq(#c.mults, 0, "no multipliers")
    eq(c.attacks.total, "50", "what it dealt is told")
    f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.OGRE, 75000, 75000, { skill = F.NORMAL, region = F.region({ Slash = 500 }, { Slash = 0 }) })
    c = card(f:snapshot(5, true), 1)
    eq(c.empty, "Урона не было", "hits without damage"); eq(c.mults[1].mult, "×0,0", "and why")
    local _, snap = F.build()
    snap.detail = nil
    for sel = 1, 2 do
        c = card(snap, sel)
        eq(c.empty, "Нет данных", "no detail"); eq(c.attacks, nil, "nothing known"); eq(c.immune, nil, "nor this")
    end
    eq(card(snap, 1).status, "убит на 4:12", "the enemy's own entry still tells its death")
end)

test("card: the counters of one skill used on several of a kind are summed", function()
    local f = F.build()
    F.hit(f, 80, F.TORI, F.LIZ2, 7200, 7000, { skill = F.NORMAL, region = F.region({ Slash = 200 }, { Slash = 200 }) })
    local p = card(f:snapshot(255, true), 2).people[1]
    eq(#p.skills, 1, "one skill")
    eq(line(p.skills[1]), "Обычные атаки: 2 7 800 51% 3 900 7 600", "summed, the biggest hit")
end)

test("who_of: the name, kind, job and shade of an actor key; the party's shades once per card", function()
    local ctx = F.ctx("ru")
    local cache = {}
    local w = Journal.who_of(F.snap, F.TORI.key, ctx, cache)
    eq(w.name, "Torinald", "name"); eq(w.kind, "pawn", "kind"); eq(w.job, 4, "job"); eq(w.shade, 1, "shade")
    w = Journal.who_of(F.snap, F.OGRE.key, ctx, cache)
    eq(w.name, "Огр", "an enemy by the game's name"); eq(w.kind, "enemy", "kind"); eq(w.shade, nil, "no shade")
    w = Journal.who_of(F.snap, "nobody", ctx, cache)
    eq(w.name, "Прочее", "a key the fight does not know"); eq(w.kind, "other", "Other")
    w = Journal.who_of(F.snap, nil, ctx, cache)
    eq(w.name, "Прочее", "no key"); eq(w.kind, "other", "Other")
    eq(Journal.who_of(F.snap, F.LEO.key, ctx, {}).kind, "ally", "an ally")
    -- a card builds the party's shades once (all who dealt it damage share them)
    local shades, calls = View.shades, 0
    View.shades = function(snap) calls = calls + 1; return shades(snap) end
    local ok, err = pcall(Journal.enemies, F.snap, ctx, 1)
    View.shades = shades
    eq(ok, true, tostring(err))
    eq(calls, 1, "View.shades once per card")
end)

test("enemies the game has no name for are «Безымянный враг», those of one size in a row", function()
    -- in game: blood worms out of a wall, ch272002_00, a kind the game gives no name
    local f = Fight.new(0)
    local function worm(key, id, hp)
        return { key = key, name = id .. "_" .. key, kind = "enemy", base_id = id,
            chara_id = tonumber(id:sub(3, 6)), max_hp = hp }
    end
    F.hit(f, 1, F.GUTS, F.OGRE, 75000, 74000)
    F.hit(f, 2, F.GUTS, worm("a20", "ch272002_00", 500), 500, 0)
    F.hit(f, 3, F.GUTS, worm("a21", "ch272002_00", 500), 500, 400)
    F.hit(f, 4, F.GUTS, worm("a22", "ch273000_00", 300), 300, 200)
    local snap = f:snapshot(10, true)
    local m = Journal.enemies(snap, F.ctx("ru"), 2)
    eq(field(m.rows, "name"), "Огр | Безымянный враг | Безымянный враг", "names"); eq(m.card.times, "×2", "two worms")
    eq(Journal.header(snap, F.ctx("ru"), 1, 1).names[1], "Огр, Безымянный враг ×3", "header")
    eq(Journal.enemies(snap, F.ctx("en"), 2).rows[2].name, "Unnamed Enemy", "English")
end)

test("a fight read back from history.json gives the same models", function()
    local f, snap = F.build()
    snap.detail.signs = { c2210 = { place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = {} } }
    snap.detail.weaknesses = { c2300 = DEMON }
    local lines = {}
    local function dump(v, at)
        if type(v) ~= "table" then
            lines[#lines + 1] = at .. "=" .. tostring(math.type(v) == "float" and math.tointeger(v) or v)
            return
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do dump(v[k], at .. "." .. tostring(k)) end
    end
    local function all(s)
        lines = {}
        dump(Journal.header(s, F.ctx("ru"), 1, 2), "header")
        for sel = 1, 2 do dump(Journal.enemies(s, F.ctx("ru"), sel), "enemies") end
        return table.concat(lines, "\n")
    end
    local back = HistoryFile.unpack({ json_decode(HistoryFile.encode_fight(snap)) })[1]
    eq(all(back), all(snap), "the same")
end)

-- A boss of two phases ------------------------------------------------------------------------------------------------

-- What the lists say of the enemies: the header's fullest line, the line in the list of the fights, the rows.
local function lists(snap, lang)
    local ctx, history, rows = F.ctx(lang), History.new(5), {}
    history:push(snap)
    local l = Journal.list(history, nil, ctx)[1]
    for i, r in ipairs(Journal.enemies(snap, ctx, 1).rows) do
        rows[i] = table.concat({ r.name, r.times or "-", r.status }, " ")
    end
    return Journal.header(snap, ctx, 1, 1).names[1] .. " / " .. l.name .. " " .. (l.times or "-") .. " / "
        .. table.concat(rows, " | ")
end

test("a boss of two phases is one enemy of the fight, killed", function()
    local _, snap = F.phases()
    eq(lists(snap, "ru"), "Демон, Ящер ×2, Волк / Демон - / Демон - убит | Ящер ×2 2 из 2 | Волк - жив")
    eq(lists(snap, "en"), "Демон, Ящер ×2, Волк / Демон - / Демон - killed | Ящер ×2 2 of 2 | Волк - alive")
    local c = card(snap, 1)
    eq(c.times, nil, "one"); eq(c.status, "убит на 0:50", "when the last phase was")
    local g = Journal.groups(snap, F.ctx("ru"))[1]
    eq(#g.members .. " " .. g.members[1].key .. " " .. g.killed, "1 a30 1", "the killed one")
    _, snap = F.phases({ third = true })
    eq(lists(snap, "ru"), "Демон, Ящер ×2, Волк / Демон - / Демон - убит | Ящер ×2 2 из 2 | Волк - жив", "three")
    -- kept by an older version, without the first hits
    for _, e in pairs(snap.enemies) do e.first_hit = nil end
    eq(lists(snap, "ru"), "Демон, Ящер ×2, Волк / Демон - / Демон - убит | Ящер ×2 2 из 2 | Волк - жив", "older")
end)

test("two bosses of one kind stay two: hit in turn, one never under the bar, or none of them killed", function()
    local _, snap = F.phases({ again = true })
    eq(lists(snap, "ru"), "Демон ×2, Ящер ×2, Волк / Демон ×2 / Демон ×2 1 из 2 | Ящер ×2 2 из 2 | Волк - жив")
    eq(card(snap, 1).status, "убито 1 из 2", "the card")
    _, snap = F.phases({ unmarked = true })
    eq(lists(snap, "ru"), "Демон ×2, Ящер ×2, Волк / Демон ×2 / Демон ×2 1 из 2 | Ящер ×2 2 из 2 | Волк - жив")
    _, snap = F.phases({ fled = true })
    eq(lists(snap, "ru"), "Демон ×2, Ящер ×2, Волк / Демон ×2 / Демон ×2 живы | Ящер ×2 2 из 2 | Волк - жив")
end)

test("card: a boss of two phases has the damage of both, his and to him, and nothing of him is left", function()
    -- the same fight told as two enemies: their one card has all there is
    local function said(o)
        local _, snap = F.phases(o)
        local c, out = card(snap, 1), {}
        for _, p in ipairs(c.people) do
            out[#out + 1] = p.name .. " " .. p.hits .. " " .. p.value
            for _, s in ipairs(p.skills) do
                out[#out + 1] = table.concat({ s.name, s.hits, s.value, s.avg, s.max }, " ")
            end
        end
        for _, l in ipairs(c.others) do out[#out + 1] = l.name .. " " .. l.hits .. " " .. l.value end
        for _, m in ipairs(c.mults) do out[#out + 1] = m.label .. " " .. m.mult end
        out[#out + 1] = c.attacks.total
        for _, r in ipairs(c.attacks.rows) do out[#out + 1] = r.name .. " " .. r.value end
        return table.concat(out, ", "), c
    end
    local both, c = said()
    eq(both, "Torinald 3 36 500, Обычные атаки 3 36 500 12 167 30 000, Guts 2 7 000, Мороз 2 7 000 3 500 6 000, "
        .. "Leo 2 900, Прочее 1 100, 190, Guts 130, Torinald 60")
    eq(both, (said({ unmarked = true })), "not a hit less than of the two")
    eq(said({ third = true }), (said({ third = true, unmarked = true })), "nor with three")
    -- 44 500 taken of 40 000 full HP: more than a health bar, so the shares are of the damage
    eq(field(c.people, "share"), "82% | 16%"); near(c.bar[1].share, 36500 / 44500, 1e-9)
    local sum = 0
    for _, s in ipairs(c.bar) do sum = sum + s.share end
    near(sum, 1, 1e-9, "no dark part")
end)

test("card: what other enemies took off a boss's earlier phase is his too", function()
    local f = F.phases()
    F.hit(f, 7, F.WOLF, F.DEMON, 35500, 35300)
    eq(line(card(f:snapshot(55, true), 1).others[3]), "Другие враги:  200 0% - -")
end)

test("card: of a boss of two phases alone in the fight nothing is said, as of any only enemy", function()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.DEMON, 40000, 39000)
    F.hit(f, 2, F.GUTS, F.DEMON2, 40000, 0)
    for _, e in ipairs({ F.DEMON, F.DEMON2 }) do f:note_boss(e.key, 40000) end
    eq(card(f:snapshot(5, true), 1).status, nil)
end)

test("list: a boss chosen in his first phase stays chosen once he is killed in his second", function()
    local _, snap = F.phases()
    eq(Journal.enemies(snap, F.ctx("ru"), 3, F.DEMON.key).sel, 1, "by the key he had")
    eq(Journal.enemies(snap, F.ctx("ru"), 3, F.DEMON2.key).sel, 1, "by the one he has")
end)

test("a boss of two phases read back from history.json is one as well", function()
    local _, snap = F.phases()
    local back = HistoryFile.unpack({ json_decode(HistoryFile.encode_fight(snap)) })[1]
    eq(lists(back, "ru"), lists(snap, "ru"))
end)

test("type labels, tabs and the game's statuses", function()
    i18n.set("ru")
    local want = { Slash = "Режущий", Blow = "Дробящий", Shoot = "Стрелковый", Fire = "Огонь", Ice = "Лёд",
                   Thunder = "Молния", Light = "Свет", Dark = "Тьма", Magic = "Магия", Status = "Урон от недуга",
                   Other = "Прочее" }
    for _, jt in ipairs(Ledger.TYPES) do eq(Journal.type_label(jt), want[jt], jt) end
    eq(T.str(Journal.TABS), "summary enemies skills defense", "tabs")
    for _, tab in ipairs(Journal.TABS) do
        eq(i18n.t("jtab_" .. tab) ~= "jtab_" .. tab, true, "a title for " .. tab)
    end
    local statuses = {}
    for _, s in ipairs(Journal.STATUSES) do statuses[#statuses + 1] = s.bit .. "=" .. s.name .. ":" .. tostring(s.message) end
    eq(table.concat(statuses, " "), "2=Poison:ui080101_40 128=VirulentPoison:ui080101_41 4=Sleep:ui080101_42 "
        .. "8=Faint:ui080101_43 256=Frostbite:ui080101_37 512=Freeze:ui080101_38 8192=Electric:nil "
        .. "16=Wet:ui080101_47 1024=Oil:ui080101_46 32=FireSpread:ui080101_35 64=OilSpread:ui080101_36 "
        .. "2048=Silence:ui080101_45 4096=Stone:ui080101_44 8388608=Blind:nil", "STATUSES")
    for _, s in ipairs(Journal.STATUSES) do
        eq(i18n.t("status_" .. s.name) ~= "status_" .. s.name, true, "a fallback name for " .. s.name)
    end
end)

test("the models do not modify the snapshot", function()
    local function dump(t, out)
        local keys = {}
        for k in pairs(t) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            local v = t[k]
            out[#out + 1] = tostring(k) .. "="
            if type(v) == "table" then out[#out + 1] = "{"; dump(v, out); out[#out + 1] = "}"
            else out[#out + 1] = tostring(v) end
        end
        return out
    end
    local before = table.concat(dump(F.snap, {}), ";")
    Journal.header(F.snap, F.ctx("ru"), 1, 1)
    for sel = 1, 2 do Journal.enemies(F.snap, F.ctx("ru"), sel) end
    eq(table.concat(dump(F.snap, {}), ";"), before, "snapshot is untouched")
    local _, snap = F.phases()
    before = table.concat(dump(snap, {}), ";")
    lists(snap, "ru")
    eq(table.concat(dump(snap, {}), ";"), before, "that of a boss of two phases too")
end)

T.finish()
