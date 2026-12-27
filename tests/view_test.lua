package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local i18n = require("DD2DamageMeter/i18n")
local Names = require("DD2DamageMeter/names")
local Fight = require("DD2DamageMeter/fight")
local View = require("DD2DamageMeter/view")
local Journal = require("DD2DamageMeter/journal")
local F = require("journal_fixture")

local GUTS = { key = "ch000000_00", name = "Guts", kind = "player", base_id = "ch000000_00", max_hp = 2400 }
local CASCA = { key = "ch100000_00", name = "Casca", kind = "pawn", base_id = "ch100000_00", max_hp = 2500, order = 1 }
local TORI = { key = "ch111007_00", name = "Torinald", kind = "pawn", base_id = "ch111007_00", max_hp = 2470, order = 2 }
local YVES = { key = "ch111002_00", name = "Yves", kind = "pawn", base_id = "ch111002_00", max_hp = 2600, order = 3 }
local GUARD = { key = "ch300659_00", name = "Guard", kind = "ally", base_id = "ch300659_00", max_hp = 1500 }
local CHIMERA = { key = "ch254000_00_207", name = "Chimera", kind = "enemy", base_id = "ch254000_00", max_hp = 80000 }
local OTHER = { key = "other", name = "other", kind = "other" } -- the pseudo-actor of unattributed damage and healing
local ENV = { key = "env", name = "env", kind = "other" }       -- the pseudo-actor of the enemies' own damage (falls)

local function goblin(n)
    return { key = "ch220003_00_" .. n, name = "Goblin", kind = "enemy", base_id = "ch220003_00", max_hp = 3700 }
end

local function wolf(n, max_hp)
    return { key = "ch221001_00_" .. n, name = "Wolf", kind = "enemy", base_id = "ch221001_00", max_hp = max_hp }
end

local NAMES = Names.new({
    enemy = function(base_id)
        return ({
            ch254000_00 = "Химера", ch220003_00 = "Гоблин", ch221001_00 = "Волк",
            ch230001_00 = "Огр", ch240001_00 = "Гарпия", ch250001_00 = "Скелет", ch220001_50 = "Хобгоблин",
        })[base_id]
    end,
    item = function(id) if id == 38 then return "пилюли" end end,
})

-- The context a window passes in; sets the interface language first.
local function ctx(lang)
    i18n.set(lang or "en")
    return { names = NAMES, i18n = i18n }
end

local function stats(a, o)
    local s = {
        actor = a, dealt = 0, dealt_full = 0, hits = 0, kills = 0,
        enemy_def_before = 0, enemy_def_after = 0, enemy_def_saved = 0,
        taken = 0, taken_full = 0, hits_taken = 0, taken_from = {},
        armor_before = 0, armor_after = 0, armor_saved = 0, guard = 0,
        heal_done = 0, heal_received = 0, heal_sources = {}, skills = {},
    }
    for k, v in pairs(o or {}) do s[k] = v end
    return s
end

-- A Snapshot built by hand: `list` holds Stats, `o` overrides top-level fields.
local function snapshot(list, o)
    local snap = { t0 = 0, duration = 318.5, actors = {}, enemies = {}, types = {} }
    for _, s in ipairs(list) do snap.actors[s.actor.key] = s end
    for k, v in pairs(o or {}) do snap[k] = v end
    return snap
end

local function foe(a, o)
    local e = { actor = a, max_hp = a.max_hp, hp = a.max_hp, killed = false }
    for k, v in pairs(o or {}) do e[k] = v end
    return e
end

-- Enemy `n` of kind `base`.
local function mob(base, n, max_hp)
    return { key = base .. "_" .. n, name = base, kind = "enemy", base_id = base, max_hp = max_hp }
end

-- Puts `count` enemies of one kind into the Stats list and the enemies table of a hand-built
-- snapshot: the first `killed` are dead, the others keep `hp` (default: full).
local function add_mobs(list, enemies, base, count, max_hp, killed, hp)
    for n = 1, count do
        local m = mob(base, n, max_hp)
        list[#list + 1] = stats(m, { taken = 100 })
        local dead = n <= (killed or 0)
        enemies[m.key] = foe(m, { killed = dead, hp = dead and 0 or (hp or max_hp) })
    end
end

-- The chimera fight's party numbers (logged in game): HP really removed per member.
local function party_snap(extra)
    local list = {
        stats(CASCA, { dealt = 21235, hits = 100 }),
        stats(YVES, { dealt = 6236, hits = 40 }),
        stats(GUTS, { dealt = 44463, hits = 300 }),
        stats(TORI, { dealt = 31494, hits = 200 }),
    }
    for _, s in ipairs(extra or {}) do list[#list + 1] = s end
    return snapshot(list)
end

local function names_of(rows)
    local out = {}
    for _, r in ipairs(rows) do out[#out + 1] = r.name end
    return table.concat(out, ",")
end

-- A line of the summary's enemies as it reads: "Гоблин ×3 | 3 700 | 2 of 3".
local function told(e)
    return (e.times and e.name .. " " .. e.times or e.name) .. " | " .. e.hp .. " | " .. e.status
end

-- Feeds hits into a Fight and tracks each victim's HP so hp0/hp1 stay consistent.
local function striker(f)
    local hp = {}
    return function(attacker, victim, attack, amount, o)
        hp[victim.key] = hp[victim.key] or victim.max_hp
        local h = {
            t = 1, attacker = attacker, victim = victim, skill = { attack = attack },
            final = amount, hp0 = hp[victim.key], hp1 = hp[victim.key] - amount,
        }
        hp[victim.key] = h.hp1
        for k, v in pairs(o or {}) do h[k] = v end
        f:add_hit(h)
    end
end

test("shares and order", function()
    local m = View.live(party_snap(), 318.5, ctx())
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves", "sorted by damage")
    local want = { { "44 463", "43%" }, { "31 494", "30%" }, { "21 235", "21%" }, { "6 236", "6%" } }
    for i, w in ipairs(want) do
        eq(m.damage.rows[i].value, w[1], "value " .. i)
        eq(m.damage.rows[i].share, w[2], "share " .. i)
    end
    eq(m.damage.rows[1].fill, 1, "first row is full")
    near(m.damage.rows[2].fill, 31494 / 44463, 1e-9, "fill is value / top value")
    near(m.damage.rows[4].fill, 6236 / 44463, 1e-9, "last fill")
    eq(m.damage.rows[1].kind, "player", "kind"); eq(m.damage.rows[2].kind, "pawn", "pawn kind")
    eq(m.damage.rows[1].key, GUTS.key, "the actor key opens the details")
    eq(m.damage.title, "Damage Dealt", "title")
    eq(m.damage.total, "103 428", "party total")
end)

-- The names the settings have for the sections of the meter, by the language.
local SECTIONS = {
    en = { damage = "Damage Dealt", taken = "Damage Taken", heal = "Healing" },
    ru = { damage = "Нанесённый урон", taken = "Полученный урон", heal = "Лечение" },
}

test("a section has one name: in the settings, in a fight and in the summary after it", function()
    for lang, names in pairs(SECTIONS) do
        local c = ctx(lang)
        local live, summary = View.live(party_snap(), 318.5, c), View.summary(party_snap(), c)
        for id, name in pairs(names) do
            eq(i18n.t("setting_section_" .. id), name, lang .. ": in the settings")
            eq(live[id].title, name, lang .. ": in a fight")
            eq(summary[id] and summary[id].title, id ~= "taken" and name or nil, lang .. ": in the summary")
        end
    end
end)

test("character rows carry the actor's roster order", function()
    local snap = snapshot({
        stats(CASCA, { dealt = 21235, hits = 100, heal_done = 100 }),
        stats(YVES, { dealt = 6236, hits = 40, heal_done = 700 }),
        stats(GUTS, { dealt = 44463, hits = 300, heal_done = 300 }),
        stats(TORI, { dealt = 31494, hits = 200, heal_done = 200 }),
        stats(GUARD, { dealt = 908, hits = 3 }),
    })
    local function orders(rows)
        local out = {}
        for _, r in ipairs(rows) do out[#out + 1] = r.name .. "=" .. tostring(r.order) end
        return table.concat(out, ",")
    end
    local live = View.live(snap, 318.5, ctx())
    eq(orders(live.damage.rows), "Guts=nil,Torinald=2,Casca=1,Yves=3,Guard=nil", "live damage rows: player and ally have none")
    eq(orders(live.heal.rows), "Yves=3,Guts=nil,Torinald=2,Casca=1", "live heal rows")
    local s = View.summary(snap, ctx())
    eq(orders(s.damage.rows), "Guts=nil,Torinald=2,Casca=1,Yves=3", "summary damage rows")
    eq(orders(s.allies.rows), "Guard=nil", "summary ally rows")
    eq(orders(s.heal.rows), "Yves=3,Guts=nil,Torinald=2,Casca=1", "summary heal rows")
end)

test("character rows carry the actor's vocation like its order", function()
    local function voc(a, job)
        local c = {}
        for k, v in pairs(a) do c[k] = v end
        c.job = job
        return c
    end
    local snap = snapshot({
        stats(voc(CASCA, 1), { dealt = 21235, hits = 100, heal_done = 100 }),
        stats(voc(YVES, 3), { dealt = 6236, hits = 40, heal_done = 700 }),
        stats(voc(GUTS, 5), { dealt = 44463, hits = 300, heal_done = 300 }),
        stats(TORI, { dealt = 31494, hits = 200, heal_done = 200 }), -- vocation unknown
        stats(GUARD, { dealt = 908, hits = 3 }),
        stats(OTHER, { dealt = 1100, hits = 1, heal_done = 20 }),
    })
    local function jobs(rows)
        local out = {}
        for _, r in ipairs(rows) do out[#out + 1] = r.name .. "=" .. tostring(r.job) end
        return table.concat(out, ",")
    end
    local live = View.live(snap, 318.5, ctx())
    eq(jobs(live.damage.rows), "Guts=5,Torinald=nil,Casca=1,Yves=3,Guard=nil,Other=nil", "live damage rows")
    eq(jobs(live.heal.rows), "Yves=3,Guts=5,Torinald=nil,Casca=1,Other=nil", "live heal rows")
    local s = View.summary(snap, ctx())
    eq(jobs(s.damage.rows), "Guts=5,Torinald=nil,Casca=1,Yves=3", "summary damage rows")
    eq(jobs(s.allies.rows), "Guard=nil,Other=nil", "summary grey rows")
    eq(jobs(s.heal.rows), "Yves=3,Guts=5,Torinald=nil,Casca=1,Other=nil", "summary heal rows")
    -- the details name whose they are, with the kind, order and vocation the window colours them by
    local d = View.details(snap, YVES.key, ctx())
    eq(d.key, YVES.key, "details key")
    eq(d.kind, "pawn", "details kind"); eq(d.order, 3, "details order"); eq(d.job, 3, "details vocation")
    local g = View.details(snap, GUTS.key, ctx())
    eq(g.kind, "player", "player"); eq(g.order, nil, "no order"); eq(g.job, 5, "player's vocation")
    eq(View.details(snap, TORI.key, ctx()).job, nil, "unknown vocation")
end)

test("party rows carry their shade: the rank among the fight's party members of one vocation", function()
    local function voc(a, job, order)
        local c = {}
        for k, v in pairs(a) do c[k] = v end
        c.job, c.order = job, order or a.order
        return c
    end
    local function shades(rows)
        local out = {}
        for _, r in ipairs(rows) do out[#out + 1] = r.name .. "=" .. tostring(r.shade) end
        return table.concat(out, ",")
    end
    -- Guts (the player), Casca (order 1) and Yves (order 3) are mages, Torinald a fighter. Casca has only been hit so
    -- far: no row of hers, but she is a party member of the fight and keeps her place before Yves.
    local list = {
        stats(voc(GUTS, 3), { dealt = 100, hits = 1, heal_done = 50 }),
        stats(voc(CASCA, 3), { taken = 300, hits_taken = 2 }),
        stats(voc(YVES, 3), { dealt = 500, hits = 3, heal_done = 80 }),
        stats(voc(TORI, 1), { dealt = 50, hits = 1 }),
        stats(GUARD, { dealt = 908, hits = 3 }),
        stats(OTHER, { dealt = 20, hits = 1, heal_done = 5 }),
        stats(voc(CHIMERA, 3), { taken = 600 }), -- an enemy is no party member, whatever it carries
    }
    local live = View.live(snapshot(list), 318.5, ctx())
    eq(shades(live.damage.rows), "Yves=3,Guts=1,Torinald=1,Guard=nil,Other=nil", "live damage rows")
    eq(shades(live.heal.rows), "Yves=3,Guts=1,Other=nil", "live heal rows")
    local s = View.summary(snapshot(list), ctx())
    eq(shades(s.damage.rows), "Yves=3,Guts=1,Torinald=1", "summary damage rows")
    eq(shades(s.allies.rows), "Guard=nil,Other=nil", "grey rows have none")
    eq(shades(s.heal.rows), "Yves=3,Guts=1,Other=nil", "summary heal rows")
    eq(View.details(snapshot(list), YVES.key, ctx()).shade, 3, "the details carry it")
    eq(View.details(snapshot(list), CASCA.key, ctx()).shade, 2, "Casca is the second mage")
    eq(View.details(snapshot(list), GUARD.key, ctx()).shade, nil, "an ally has none")

    -- Casca starts hitting: nobody's shade changes
    list[2] = stats(voc(CASCA, 3), { dealt = 700, hits = 4, taken = 300, hits_taken = 2 })
    live = View.live(snapshot(list), 318.5, ctx())
    eq(shades(live.damage.rows), "Casca=2,Yves=3,Guts=1,Torinald=1,Guard=nil,Other=nil", "the same shades")

    -- unknown vocations count as one; a player without an order comes first, a pawn without one last
    local rook = { key = "ch111050", name = "Rook", kind = "pawn", base_id = "ch111050" } -- no order, no vocation
    local unknown = snapshot({
        stats(voc(CASCA, nil), { dealt = 10, hits = 1 }),
        stats(rook, { dealt = 50, hits = 1 }),
        stats(voc(GUTS, nil, 0), { dealt = 30, hits = 1 }),
        stats(voc(TORI, 4), { dealt = 40, hits = 1 }),
    })
    eq(shades(View.live(unknown, 10, ctx()).damage.rows), "Rook=3,Torinald=1,Guts=1,Casca=2", "by order, unknown together")
end)

test("equal values keep a stable order", function()
    local snap = snapshot({
        stats(YVES, { dealt = 500, hits = 1 }), stats(GUTS, { dealt = 500, hits = 1 }),
        stats(TORI, { dealt = 500, hits = 1 }), stats(CASCA, { dealt = 500, hits = 1 }),
    })
    for _ = 1, 3 do
        eq(names_of(View.live(snap, 10, ctx()).damage.rows), "Guts,Casca,Torinald,Yves", "player first, pawns by slot")
    end
end)

test("per second over the duration", function()
    local m = View.live(party_snap(), 318.5, ctx())
    eq(m.damage.rows[1].per_sec, "140/s", "Guts 44463 / 318.5")
    eq(m.damage.rows[2].per_sec, "99/s", "Torinald")
    eq(m.damage.rows[4].per_sec, "20/s", "Yves")
    eq(m.damage.per_sec, "325/s", "group")
    eq(m.header.time, "5:18", "timer")
    eq(View.live(party_snap(), 318.5, ctx("ru")).damage.rows[1].per_sec, "140/с", "unit follows the language")
    -- a fight shorter than a second divides by one second
    local short = snapshot({ stats(GUTS, { dealt = 100, hits = 1 }) }, { duration = 0.25 })
    eq(View.live(short, 0.25, ctx()).damage.rows[1].per_sec, "100/s", "max(1, duration)")
    eq(View.live(short, 0.25, ctx()).header.time, "0:00", "timer under a second")
end)

test("ally row outside totals", function()
    local snap = party_snap({ stats(GUARD, { dealt = 908, hits = 4 }) })
    local m = View.live(snap, 318.5, ctx())
    eq(m.damage.total, "103 428", "guard 908 stays out of the total")
    eq(m.damage.per_sec, "325/s", "and out of the rate")
    eq(#m.damage.rows, 5, "four members and the guard")
    local g = m.damage.rows[5]
    eq(g.name, "Guard", "ally row after the party"); eq(g.kind, "ally", "marked as an ally")
    eq(g.value, "908", "value"); eq(g.per_sec, "3/s", "rate")
    eq(g.share, nil, "an ally has no share")
    near(g.fill, 908 / 44463, 1e-9, "fill against the party's top")
    eq(m.damage.rows[1].share, "43%", "party shares are unchanged")
    eq(m.damage.rows[4].name, "Yves", "the party keeps its place")

    -- a strong ally is still listed after the party and never overflows the bar
    snap = party_snap({ stats(GUARD, { dealt = 90000, hits = 4 }) })
    m = View.live(snap, 318.5, ctx())
    eq(m.damage.rows[5].name, "Guard", "after the party even when bigger")
    eq(m.damage.rows[5].fill, 1, "fill is capped")
    eq(m.damage.rows[1].fill, 1, "party top is still 1")

    local s = View.summary(party_snap({ stats(GUARD, { dealt = 908, hits = 4 }) }), ctx())
    eq(#s.damage.rows, 4, "summary damage has the party only")
    eq(s.damage.total, "103 428", "summary total")
    eq(#s.allies.rows, 1, "allies row"); eq(s.allies.rows[1].name, "Guard", "ally name")
    eq(s.allies.rows[1].value, "908", "ally value"); eq(s.allies.rows[1].share, nil, "no share")
end)

test("an ally-only fight scales the ally bars against the allies' own top", function()
    local guard2 = { key = "ch300660_00", name = "Guard 2", kind = "ally", base_id = "ch300660_00" }
    local snap = snapshot({ stats(GUARD, { dealt = 908, hits = 4 }), stats(guard2, { dealt = 454, hits = 2 }), stats(GUTS) })
    local m = View.live(snap, 100, ctx())
    eq(#m.damage.rows, 2, "two allies")
    eq(m.damage.total, "0", "no party damage")
    eq(m.damage.rows[1].name, "Guard", "bigger ally first"); eq(m.damage.rows[1].fill, 1, "own top is full")
    eq(m.damage.rows[2].fill, 0.5, "half of the allies' top")
    eq(View.summary(snap, ctx()).allies.rows[2].fill, 0.5, "summary allies too")
    -- with a party top the allies are still measured against it
    snap.actors[GUTS.key].dealt, snap.actors[GUTS.key].hits = 1816, 3
    m = View.live(snap, 100, ctx())
    eq(m.damage.rows[1].name, "Guts", "party first")
    eq(m.damage.rows[2].fill, 0.5, "908 / 1816"); eq(m.damage.rows[3].fill, 0.25, "454 / 1816")
end)

test("Other damage row sits after the allies, outside totals and shares", function()
    local snap = party_snap({ stats(GUARD, { dealt = 908, hits = 4 }), stats(OTHER, { dealt = 2000, hits = 3 }) })
    local m = View.live(snap, 318.5, ctx())
    eq(m.damage.total, "103 428", "Other's 2 000 stays out of the total")
    eq(m.damage.per_sec, "325/s", "and out of the rate")
    eq(#m.damage.rows, 6, "four members, the guard, Other")
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves,Guard,Other", "grey rows last, Other after the allies")
    local o = m.damage.rows[6]
    eq(o.name, "Other", "labelled Other"); eq(o.kind, "other", "kind"); eq(o.key, "other", "key")
    eq(o.value, "2 000", "value"); eq(o.per_sec, "6/s", "rate"); eq(o.share, nil, "no share")
    near(o.fill, 2000 / 44463, 1e-9, "fill against the party's top")
    eq(m.damage.rows[1].share, "43%", "party shares are unchanged"); eq(m.damage.rows[4].share, "6%", "last party share")
    eq(View.live(snap, 318.5, ctx("ru")).damage.rows[6].name, i18n.t("other"), "Russian name from i18n")

    -- no allies: Other follows the party; a stronger Other never overflows the bar
    snap = party_snap({ stats(OTHER, { dealt = 90000, hits = 3 }) })
    m = View.live(snap, 318.5, ctx())
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves,Other", "after the party even when bigger")
    eq(m.damage.rows[5].fill, 1, "fill is capped"); eq(m.damage.rows[1].fill, 1, "party top is still 1")
    eq(m.damage.total, "103 428", "total")

    -- damage that did not remove HP is no row
    snap = party_snap({ stats(OTHER, { dealt = 0, hits = 5, dealt_full = 30 }) })
    eq(#View.live(snap, 318.5, ctx()).damage.rows, 4, "dealt 0: no row")
    eq(#View.summary(snap, ctx()).allies.rows, 0, "dealt 0: no summary row")

    -- an Other-only fight: its own top; with an ally, the bigger of the grey rows
    snap = snapshot({ stats(GUTS), stats(OTHER, { dealt = 200, hits = 1 }) })
    m = View.live(snap, 100, ctx())
    eq(#m.damage.rows, 1, "only Other"); eq(m.damage.total, "0", "no party damage")
    eq(m.damage.rows[1].fill, 1, "own top is full")
    snap = snapshot({ stats(GUARD, { dealt = 400, hits = 1 }), stats(OTHER, { dealt = 200, hits = 1 }) })
    m = View.live(snap, 100, ctx())
    eq(names_of(m.damage.rows), "Guard,Other", "ally, then Other")
    eq(m.damage.rows[1].fill, 1, "the allies' top"); eq(m.damage.rows[2].fill, 0.5, "half of it")

    -- the summary: next to the allies rows, never in the party block
    local s = View.summary(party_snap({ stats(GUARD, { dealt = 908, hits = 4 }), stats(OTHER, { dealt = 2000, hits = 3 }) }), ctx())
    eq(names_of(s.damage.rows), "Guts,Torinald,Casca,Yves", "summary damage has the party only")
    eq(s.damage.total, "103 428", "summary total")
    eq(s.damage.rows[1].share, "43%", "summary shares are unchanged")
    eq(names_of(s.allies.rows), "Guard,Other", "allies rows, then Other")
    local so = s.allies.rows[2]
    eq(so.kind, "other", "kind"); eq(so.value, "2 000", "value"); eq(so.share, nil, "no share"); eq(so.per_sec, nil, "no rate")
    near(so.fill, 2000 / 44463, 1e-9, "fill against the party's top")
    s = View.summary(party_snap({ stats(OTHER, { dealt = 2000, hits = 3 }) }), ctx("ru"))
    eq(names_of(s.allies.rows), i18n.t("other"), "Other alone is in the allies rows too")
    eq(View.summary(snapshot({ stats(OTHER, { dealt = 200, hits = 1 }) }), ctx()).allies.rows[1].fill, 1, "summary: own top")
end)

-- The enemies' own damage is a grey row of its own, beside Other and under Other's switch.
test("«Falls and Environment» sits after the allies and before Other, outside totals, under Other's switch", function()
    local snap = party_snap({ stats(GUARD, { dealt = 908, hits = 4 }), stats(OTHER, { dealt = 2000, hits = 3 }),
        stats(ENV, { dealt = 2000, hits = 2 }) })
    local m = View.live(snap, 318.5, ctx())
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves,Guard,Falls and Environment,Other", "after the allies")
    eq(m.damage.total, "103 428", "outside the total"); eq(m.damage.rows[1].share, "43%", "and the shares")
    local e = m.damage.rows[6]
    eq(e.key, "env", "key"); eq(e.kind, "other", "a grey row"); eq(e.value, "2 000", "value"); eq(e.share, nil, "no share")
    eq(e.per_sec, "6/s", "rate"); near(e.fill, 2000 / 44463, 1e-9, "fill against the party's top")
    eq(View.live(snap, 318.5, ctx("ru")).damage.rows[6].name, "Падения и среда", "Russian name")
    eq(names_of(View.live(snap, 318.5, ctx(), { other = false }).damage.rows), "Guts,Torinald,Casca,Yves,Guard",
        "Other's switch hides it too")
    -- the summary: in the allies block, beside Other
    local s = View.summary(snap, ctx())
    eq(names_of(s.allies.rows), "Guard,Falls and Environment,Other", "summary grey rows")
    eq(names_of(s.damage.rows), "Guts,Torinald,Casca,Yves", "never in the party block")
    eq(names_of(View.summary(snap, ctx(), { other = false }).allies.rows), "Guard", "summary switch")
    eq(names_of(View.summary(snap, ctx(), { allies = false }).allies.rows), "Falls and Environment,Other", "no allies")
    -- without party damage the grey rows are measured against the biggest of them
    m = View.live(snapshot({ stats(GUTS), stats(ENV, { dealt = 500, hits = 1 }), stats(OTHER, { dealt = 250, hits = 1 }) }),
        10, ctx())
    eq(names_of(m.damage.rows), "Falls and Environment,Other", "the two grey rows")
    eq(m.damage.rows[1].fill, 1, "the biggest"); eq(m.damage.rows[2].fill, 0.5, "half of it")
    eq(#m.heal.rows, 0, "no healing row of it")
end)

-- A row of characters as it reads: "Guts 44 (90%, 4/s)".
local function reads(r)
    return string.format("%s %s (%s, %s)", r.name, r.value, r.share or "-", r.per_sec or "-")
end

test("the damage to the party: a row for each member who took some, whoever and whatever it came from", function()
    local g1, g2 = goblin(1), goblin(2)
    local f = Fight.new(0)
    local function lose(victim, attacker, amount, o)
        local h = { t = 1, attacker = attacker, victim = victim, skill = {}, final = amount + 10, hp0 = 1000,
            hp1 = 1000 - amount }
        for k, v in pairs(o or {}) do h[k] = v end
        f:add_hit(h)
    end
    lose(CASCA, g1, 300); lose(CASCA, g2, 200); lose(CASCA, CHIMERA, 100)
    lose(CASCA, nil, 20)                        -- nobody can be blamed for it
    lose(GUTS, nil, 30, { own = "blood_pact" }); lose(GUTS, nil, 10, { own = "self" })
    lose(GUTS, CASCA, 60); lose(GUTS, g1, 100)  -- a pawn's blow counts too
    lose(TORI, GUARD, 180)                      -- and an ally's
    lose(YVES, g1, 0)                           -- he blocked all of it
    lose(GUARD, g1, 99); lose(g1, GUTS, 77)     -- not of the party
    local m = View.live(f:snapshot(10), 10, ctx())
    local rows = {}
    for i, r in ipairs(m.taken.rows) do rows[i] = reads(r) end
    eq(table.concat(rows, " | "), "Casca 620 (62%, 62/s) | Guts 200 (20%, 20/s) | Torinald 180 (18%, 18/s)",
        "the most hurt first")
    eq(m.taken.title, "Damage Taken", "title")
    eq(m.taken.total, "1 000", "HP really lost, Blood Pact's cost too"); eq(m.taken.per_sec, "100/s", "a second")
    eq(m.taken.rows[1].fill, 1, "a full bar"); near(m.taken.rows[2].fill, 200 / 620, 1e-9, "against the most hurt")
    eq(names_of(m.damage.rows), "Guts", "nothing of it is damage dealt but his blow on the goblin")
    -- the total is what all of them lost, by whom it was
    local sum = 0
    for _, s in pairs(f:snapshot(10).actors) do
        if s.actor.kind == "player" or s.actor.kind == "pawn" then
            for _, amount in pairs(s.taken_from) do sum = sum + amount end
        end
    end
    eq(sum, 1000, "as the journal tells it apart")
    local quiet = View.live(snapshot({ stats(GUTS), stats(CHIMERA) }), 10, ctx()).taken
    eq(#quiet.rows, 0, "nothing taken: no row"); eq(quiet.total, "0", "0, like the other blocks")
    eq(quiet.per_sec, "0/s", "and its rate")
end)

test("a row of the damage to the party is a character's: whose it is, his vocation and his shade", function()
    local function voc(a, job, order)
        return { key = a.key, name = a.name, kind = a.kind, base_id = a.base_id, order = order, job = job }
    end
    local snap = snapshot({ stats(voc(GUTS, 3), { taken = 50 }), stats(voc(CASCA, 3, 1), { taken = 150 }) })
    local r = View.live(snap, 10, ctx()).taken.rows[1]
    eq(r.key, CASCA.key, "his key, for his details"); eq(r.kind, "pawn", "kind"); eq(r.order, 1, "slot")
    eq(r.job, 3, "for his crest"); eq(r.shade, 2, "the second of the vocation")
end)

test("the names of a member's own sources", function()
    local i = ctx("en").i18n
    eq(View.own_name("self:blood_pact", i), "Blood Pact", "blood_pact"); eq(View.own_name("self:self", i), "Self", "self")
    eq(View.own_name("self:lifesteal", i), "Lifesteal", "lifesteal"); eq(View.own_name("self:regen", i), "Regeneration", "regen")
    eq(View.own_name("other", i), nil, "Other"); eq(View.own_name("self:bogus", i), nil, "unknown"); eq(View.own_name(nil, i), nil, "nil")
end)

test("«Falls and Environment» and Other have a row from a hundredth of the party's on, each for itself", function()
    local function rows(env, other, healed, party_heals)
        local snap = snapshot({ stats(GUTS, { dealt = 6000, hits = 3, heal_done = party_heals or 0 }),
            stats(CASCA, { dealt = 4000, hits = 2 }), stats(GUARD, { dealt = 1, hits = 1 }),
            stats(ENV, { dealt = env, hits = 1 }), stats(OTHER, { dealt = other, hits = 1, heal_done = healed or 0 }) })
        return View.live(snap, 10, ctx()), View.summary(snap, ctx())
    end
    for _, case in ipairs({
        { 99, 99.9, "Guard" }, { 100, 99, "Guard,Falls and Environment" }, { 2, 100, "Guard,Other" },
        { 100, 5000, "Guard,Falls and Environment,Other" },
    }) do
        local live, after = rows(case[1], case[2])
        local what = case[1] .. " and " .. case[2]
        eq(names_of(live.damage.rows), "Guts,Casca," .. case[3], "in the fight: " .. what .. " of 10 000")
        eq(names_of(after.allies.rows), case[3], "after it: " .. what)
        eq(live.damage.total, "10 000", "the total is the party's"); eq(live.damage.rows[1].share, "60%", "and the shares")
    end
    for _, case in ipairs({ { 4, 500, "Guts" }, { 5, 500, "Guts,Other" }, { 0.5, 0, "Other" } }) do
        local live, after = rows(0, 0, case[1], case[2])
        eq(names_of(live.heal.rows), case[3], "healing: " .. case[1] .. " of " .. case[2])
        eq(names_of(after.heal.rows), case[3], "after it: " .. case[1] .. " of " .. case[2])
    end
    -- the party did nothing yet: however little there is
    local snap = snapshot({ stats(GUTS), stats(ENV, { dealt = 900, hits = 1 }), stats(OTHER, { dealt = 1, hits = 1 }) })
    eq(names_of(View.live(snap, 10, ctx()).damage.rows), "Falls and Environment,Other", "no damage of the party's")
end)

test("in the fight such a row that is there stays down to 0.8 %; a new fight and the summary start from a hundredth",
function()
    local model
    local function rows(env, other, healed)
        local snap = snapshot({ stats(GUTS, { dealt = 10000, hits = 3, heal_done = 1000 }),
            stats(ENV, { dealt = env, hits = 1 }), stats(OTHER, { dealt = other, hits = 1, heal_done = healed }) })
        model = View.live(snap, 10, ctx(), nil, model)
        return names_of(model.damage.rows) .. " / " .. names_of(model.heal.rows), View.summary(snap, ctx())
    end
    eq(rows(99, 99, 9.9), "Guts / Guts", "none yet")
    eq(rows(100, 99, 9.9), "Guts,Falls and Environment / Guts", "each for itself")
    eq(rows(99, 100, 9.9), "Guts,Falls and Environment,Other / Guts", "the one there stays")
    eq(rows(99, 99, 10), "Guts,Falls and Environment,Other / Guts,Other", "of the healing too")
    local text, after = rows(80, 80, 8)
    eq(text, "Guts,Falls and Environment,Other / Guts,Other", "at 0.8 %")
    eq(names_of(after.allies.rows) .. " / " .. names_of(after.heal.rows), " / Guts", "the summary: the plain hundredth")
    eq(rows(79.9, 80, 7.9), "Guts,Other / Guts", "below it")
    eq(rows(99, 79.9, 9.9), "Guts / Guts", "gone, they come back from a hundredth on")
    eq(rows(100, 100, 10), "Guts,Falls and Environment,Other / Guts,Other", "as at first")
    model = nil
    eq(rows(99, 99, 9.9), "Guts / Guts", "a new fight")
    -- a poison that ticks every 3 s beside a party that hits all the time: a little above and below a hundredth
    local function changes(keeps)
        local n, was = 0, nil
        model = nil
        for t = 15, 300 do
            local snap = snapshot({ stats(GUTS, { dealt = 1000 * t, hits = t }),
                stats(OTHER, { dealt = 3000 * 0.0102 * (t // 3), hits = 1 }) })
            model = View.live(snap, t, ctx(), nil, keeps and model or nil)
            local now = names_of(model.damage.rows)
            if was ~= nil and now ~= was then n = n + 1 end
            was = now
        end
        return n, was
    end
    eq(changes(false) > 50, true, "it would come and go")
    local n, last = changes(true)
    eq(n, 0, "it is there from the first tick on"); eq(last, "Guts,Other", "and stays")
end)

test("a member's own heals are his healing row, by his plain name", function()
    local f = Fight.new(0)
    f:add_heal({ t = 1, target = CASCA, healer = CASCA, amount = 300, effective = 250, source = { kind = "self", name = "lifesteal" } })
    f:add_heal({ t = 2, target = CASCA, healer = CASCA, amount = 2, effective = 1.5, source = { kind = "self", name = "regen" } })
    f:add_heal({ t = 3, target = GUTS, amount = 550, effective = 100, source = { kind = "item", item_id = 38 } })
    f:add_heal({ t = 4, target = YVES, amount = 10, effective = 10, source = { kind = "other" } })
    local m = View.live(f:snapshot(100), 100, ctx())
    eq(names_of(m.heal.rows), "Casca,Guts (пилюли),Other", "Casca heals himself; Other stays last")
    eq(m.heal.rows[1].value, "252", "lifesteal and regeneration"); eq(m.heal.rows[1].share, "72%", "a share of the party's")
    eq(m.heal.total, "352", "in the party's total")
    eq(names_of(View.summary(f:snapshot(100), ctx()).heal.rows), "Casca,Guts (пилюли),Other", "the summary too")
end)

test("an item user who also heals himself keeps the item in his name", function()
    local f = Fight.new(0)
    f:add_heal({ t = 1, target = GUTS, amount = 550, effective = 230.9, source = { kind = "item", item_id = 38 } })
    f:add_heal({ t = 2, target = GUTS, healer = GUTS, amount = 2, effective = 2, source = { kind = "self", name = "regen" } })
    f:add_heal({ t = 3, target = GUTS, healer = GUTS, amount = 40, effective = 40,
                 source = { kind = "self", name = "lifesteal" } })
    eq(names_of(View.live(f:snapshot(10), 10, ctx()).heal.rows), "Guts (пилюли)", "his own heals do not hide the item")
    eq(View.live(f:snapshot(10), 10, ctx()).heal.rows[1].value, "273", "they count in his value")
    -- a spell of his still makes it the plain name
    f:add_heal({ t = 4, target = CASCA, healer = GUTS, amount = 50, effective = 50, source = { kind = "skill" } })
    eq(names_of(View.live(f:snapshot(10), 10, ctx()).heal.rows), "Guts", "a skill heal: the plain name")
end)

test("damage rows leave out enemies, objects and silent members", function()
    local gob = goblin(1)
    local snap = party_snap({
        stats(gob, { dealt = 5000, hits = 20 }),            -- enemies deal damage too (friend vs foe)
        stats({ key = "obj", name = "Barrel", kind = "other" }, { dealt = 7, hits = 1 }),
        stats({ key = "ch9", name = "Mute", kind = "pawn", order = 4 }, {}), -- never struck
    })
    local m = View.live(snap, 318.5, ctx())
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves", "party only")
    eq(m.damage.total, "103 428", "total")
end)

test("header picks the largest max HP", function()
    local g = goblin(1)
    local snap = snapshot({
        stats(g, { taken = 90000 }), stats(CHIMERA, { taken = 48800 }), -- the goblin took more, the boss is bigger
    }, {
        enemies = { [g.key] = foe(g, { hp = 0, killed = true }), [CHIMERA.key] = foe(CHIMERA, { hp = 31200 }) },
    })
    local h = View.live(snap, 318.5, ctx()).header
    eq(h.title, "Химера", "the boss, by name"); eq(h.hp_text, "31 200 / 80 000", "current / full"); eq(h.time, "5:18", "time")

    -- a killed main enemy shows 0 HP, as the summary does
    snap.enemies[CHIMERA.key] = foe(CHIMERA, { hp = 12.4, killed = true })
    eq(View.live(snap, 318.5, ctx()).header.hp_text, "0 / 80 000", "killed")
    snap.enemies[CHIMERA.key] = foe(CHIMERA, { hp = 31200 })

    -- equal max HP: the one that took more damage
    local a, b = goblin(1), goblin(2)
    snap = snapshot({ stats(a, { taken = 100 }), stats(b, { taken = 900 }) }, {
        enemies = { [a.key] = foe(a, { hp = 3600 }), [b.key] = foe(b, { hp = 2800 }) },
    })
    for _ = 1, 3 do
        eq(View.live(snap, 10, ctx()).header.hp_text, "2 800 / 3 700", "tie goes to the most damaged")
    end

    -- the enemy's name comes from the lookup, not from the actor
    local unknown = wolf(1, 900)
    snap = snapshot({ stats(unknown) }, { enemies = { [unknown.key] = foe(unknown) } })
    eq(View.live(snap, 10, ctx()).header.title, "Волк", "lookup by base_id")
    local bare = { names = Names.new(), i18n = i18n }
    eq(View.live(snap, 10, bare).header.title, "ch221001_00", "without a game lookup the base id shows")

    -- no enemies yet: no HP line
    local empty = View.live(snapshot({ stats(GUTS) }), 5, ctx()).header
    eq(empty.title, "", "no title"); eq(empty.hp_text, nil, "no HP text")
end)

test("header: on equal full HP the enemy the party hit last comes first, in the live window and the summary", function()
    local ogre, harpy = mob("ch230001_00", 1, 192000), mob("ch240001_00", 1, 192000)
    local f = Fight.new(0)
    local strike = striker(f)
    local function main(t)
        local snap = f:snapshot(t)
        return View.live(snap, t, ctx()).header.title, View.summary(snap, ctx()).enemies[1].name
    end
    strike(GUTS, ogre, "N_軽", 5000, { t = 1 })
    strike(CASCA, harpy, "N_軽", 100, { t = 2 })
    local live, summary = main(3)
    eq(live, "Гарпия", "hit last, though it took less"); eq(summary, "Гарпия", "the summary's main enemy too")
    strike(TORI, ogre, "N_軽", 10, { t = 4 })
    live, summary = main(5)
    eq(live, "Огр", "hit again"); eq(summary, "Огр", "summary")
    strike(GUARD, harpy, "N_軽", 10, { t = 6 })
    eq((main(7)), "Гарпия", "an ally's hit counts as the party's")
    -- unequal full HP: the bigger one, whatever the order of the hits
    for _, order in ipairs({ { CHIMERA, goblin(1) }, { goblin(1), CHIMERA } }) do
        f = Fight.new(0)
        strike = striker(f)
        strike(GUTS, order[1], "N_軽", 100, { t = 1 })
        strike(GUTS, order[2], "N_軽", 100, { t = 2 })
        live, summary = main(3)
        eq(live, "Химера", "the biggest, " .. order[2].key .. " hit last"); eq(summary, "Химера", "summary")
    end
end)

test("header: the biggest enemy alive; the biggest of all once none is", function()
    local g, h = goblin(1), wolf(1, 900)
    local snap = snapshot({ stats(g), stats(h), stats(CHIMERA) }, { enemies = {
        [CHIMERA.key] = foe(CHIMERA, { hp = 0, killed = true }), [g.key] = foe(g, { hp = 100 }), [h.key] = foe(h) } })
    local function key(shown) return View.live(snap, 10, ctx(), nil, { header = { key = shown } }).header.key end
    eq(key(), g.key, "the chimera is dead"); eq(key(CHIMERA.key), g.key, "though it was the one shown")
    eq(View.live(snap, 10, ctx()).header.hp_text, "100 / 3 700", "its HP")
    snap.enemies[g.key].killed = true
    eq(key(g.key), h.key, "then the wolf")
    snap.enemies[h.key].killed = true
    eq(key(h.key), CHIMERA.key, "all dead: the biggest")
    eq(View.summary(snap, ctx()).enemies[1].name, "Химера", "the summary keeps its order")
end)

test("header: among equals it stays with the one it is about until that dies or a bigger one joins", function()
    local a, b = goblin(1), goblin(2)
    local f = Fight.new(0)
    local strike = striker(f)
    local shown
    local function look(t)
        shown = View.live(f:snapshot(t), t, ctx(), nil, shown)
        return shown.header.key
    end
    strike(GUTS, a, "N_軽", 100, { t = 1 })
    eq(look(1), a.key, "the first")
    for t = 2, 9 do
        strike(GUTS, t % 2 == 0 and b or a, "N_軽", 10, { t = t })
        eq(look(t), a.key, "it does not jump with the hits: " .. t)
    end
    local wolf_small = wolf(1, 900)
    strike(GUTS, wolf_small, "N_軽", 10, { t = 10 })
    eq(look(10), a.key, "a smaller one joins")
    strike(GUTS, CHIMERA, "N_軽", 10, { t = 11 })
    eq(look(11), CHIMERA.key, "a bigger one joins")
    strike(GUTS, a, "N_軽", 10, { t = 12 })
    eq(look(12), CHIMERA.key, "and stays")
    -- one of an earlier fight is nobody here
    shown.header.key = "ch999999_00_1"
    eq(look(13), CHIMERA.key, "a key of no enemy")
end)

test("header: of living enemies as big, the one the game's boss bar is on", function()
    -- a boss of two phases: the game puts another character there for the second, and the first is never killed
    local first, second = mob("ch261001_00", 1, 427330), mob("ch261001_00", 2, 427330)
    local f = Fight.new(0)
    local strike = striker(f)
    local shown
    local function look(t, boss)
        shown = View.live(f:snapshot(t), t, ctx(), nil, shown, boss)
        return shown.header.key
    end
    strike(GUTS, first, "N_軽", 47006, { t = 1 })
    eq(look(1, first.key), first.key, "the first phase")
    strike(GUTS, second, "N_軽", 1000, { t = 2 })
    eq(look(2, first.key), first.key, "the bar still on the first")
    eq(look(3, second.key), second.key, "the bar goes over: so does the header")
    eq(shown.header.hp_text, "426 330 / 427 330", "with that one's HP")
    for t = 4, 9 do
        strike(GUTS, t % 2 == 0 and first or second, "N_軽", 10, { t = t })
        eq(look(t, second.key), second.key, "it does not jump with the hits: " .. t)
    end
    -- no bar known, or one on nobody of this fight: as without it, the one shown
    eq(look(10, nil), second.key, "no bar"); eq(look(11, "ch999999_00_1"), second.key, "a key of no enemy")
    -- a smaller one under the bar does not head the window, nor does one that is dead
    local small = goblin(1)
    strike(GUTS, small, "N_軽", 10, { t = 12 })
    eq(look(12, small.key), second.key, "the largest all the same")
    f.enemies[second.key].killed = true
    eq(look(13, second.key), first.key, "killed under the bar: the other one as big")
    f.enemies[first.key].killed = true
    eq(look(14, second.key), small.key, "both dead: the next")
    f.enemies[small.key].killed = true
    local none = look(15, nil)
    eq(look(16, small.key), none, "nobody alive: the biggest, whatever the bar is on")
end)

test("header: the boss of the bar killed, a living one of his kind, as big and hit before him, is passed over",
    function()
    local function boss(n, id, base)
        local m = mob(base or "ch261001_00", n, 427330)
        m.chara_id = id
        return m
    end
    local first, second, small = boss(1, 2610), boss(2, 2610), goblin(1)
    local f, strike
    local function begin()
        f = Fight.new(0)
        strike = striker(f)
    end
    local function header(shown, bar)
        return View.live(f:snapshot(20), 20, ctx(), nil, { header = { key = shown } }, bar).header
    end
    begin()
    strike(GUTS, first, "N_軽", 47006, { t = 1 })
    strike(GUTS, second, "N_軽", 400000, { t = 2 })
    eq(header(first.key).key, first.key, "both alive: as ever")
    strike(GUTS, second, "N_軽", 27330, { t = 3 })
    -- nobody else alive: the one killed, whatever was shown before
    for _, shown in ipairs({ first.key, second.key, "nobody" }) do
        local h = header(shown, second.key)
        eq(h.key, second.key, "the killed one"); eq(h.hp_text, "0 / 427 330", "at 0")
    end
    eq(header(second.key).key, first.key, "the bar never read: the living one")
    eq(header(first.key, first.key).key, first.key, "the bar on the living one: he is back, not hit yet")
    strike(GUTS, small, "N_軽", 10, { t = 4 })
    eq(header(second.key, second.key).key, small.key, "a smaller one alive: that one")
    strike(GUTS, first, "N_軽", 10, { t = 5 })
    eq(header(small.key, second.key).key, first.key, "hit again: he counts as before")
    -- one blow on both: the killed one, though the living one took more
    begin()
    strike(GUTS, first, "N_軽", 427000, { t = 1 })
    strike(GUTS, second, "N_軽", 427330, { t = 2 })
    strike(GUTS, first, "N_軽", 10, { t = 2 })
    f.actors[first.key].taken = 900000
    eq(header(first.key, second.key).hp_text, "0 / 427 330", "hit last in one frame")
    -- nothing known of the kind, or of the last hit, and another kind: the living one
    for what, two in pairs({ ["no kind"] = { boss(1), boss(2) }, ["two kinds"] = { boss(1, 2610), boss(2, 2611) } }) do
        begin()
        strike(GUTS, two[1], "N_軽", 10, { t = 1 })
        strike(GUTS, two[2], "N_軽", 427330, { t = 2 })
        eq(header(two[2].key, two[2].key).key, two[1].key, what)
    end
    for _, e in ipairs({ { 0, 5 }, { nil, 5 }, { 5, nil }, { "1", 5 }, {} }) do
        local snap = snapshot({ stats(first), stats(second) }, { enemies = {
            [first.key] = foe(first, { hp = 100, last_hit = e[1] }),
            [second.key] = foe(second, { hp = 0, killed = true, last_hit = e[2] }) } })
        local h = View.live(snap, 10, ctx(), nil, nil, second.key).header
        eq(h.key, first.key, "no time of a hit: not passed over")
    end
end)

test("header: one of a pack killed, the header is about a living one at once", function()
    local function one(n)
        local g = goblin(n)
        g.chara_id = 2200
        return g
    end
    local a, b, c, ogre, small = one(1), one(2), one(3), mob("ch230001_00", 1, 192000), wolf(1, 900)
    local f = Fight.new(0)
    local strike = striker(f)
    local function key(bar)
        return View.live(f:snapshot(9), 9, ctx(), nil, { header = { key = c.key } }, bar).header.key
    end
    strike(GUTS, small, "N_軽", 900, { t = 1 })
    strike(GUTS, a, "N_軽", 10, { t = 2 })
    strike(GUTS, b, "N_軽", 10, { t = 3 })
    strike(GUTS, c, "N_軽", 3700, { t = 4 })
    eq(key(), b.key, "no boss bar"); eq(key(small.key), b.key, "the bar was on another one, killed")
    strike(GUTS, ogre, "N_軽", 10, { t = 1 })
    eq(key(ogre.key), ogre.key, "a bigger one under the bar, alive")
    strike(GUTS, ogre, "N_軽", 191990, { t = 5 })
    eq(key(ogre.key), b.key, "and killed")
end)

test("header: the key of the enemy it is about; View.header_hp makes its HP text from an enemy entry", function()
    local g = goblin(1)
    local snap = snapshot({ stats(g), stats(CHIMERA) }, {
        enemies = { [g.key] = foe(g, { hp = 100 }), [CHIMERA.key] = foe(CHIMERA, { hp = 31200 }) },
    })
    local h = View.live(snap, 10, ctx()).header
    eq(h.key, CHIMERA.key, "the chimera's key"); eq(h.hp_text, "31 200 / 80 000", "its HP")
    eq(View.header_hp({ max_hp = 80000, hp = 29999.6, killed = false }, i18n), "30 000 / 80 000", "current / full")
    eq(View.header_hp({ max_hp = 80000, hp = 12.4, killed = true }, i18n), "0 / 80 000", "0 once killed")
    eq(View.header_hp({ max_hp = 80000, killed = false }, i18n), "80 000 / 80 000", "no HP known: full")
    eq(View.header_hp({ max_hp = 0, hp = 10, killed = false }, i18n), nil, "no full HP: none")
    eq(View.live(snapshot({ stats(GUTS) }), 5, ctx()).header.key, nil, "no enemy: no key")
end)

test("header: an enemy entry without the time of a hit counts as never hit", function()
    local a, b = goblin(1), goblin(2)
    local snap = snapshot({ stats(a, { taken = 900 }), stats(b, { taken = 100 }) }, {
        enemies = { [a.key] = foe(a, { hp = 2800 }), [b.key] = foe(b, { hp = 3600, last_hit = 5 }) },
    })
    eq(View.live(snap, 10, ctx()).header.hp_text, "3 600 / 3 700", "the one hit, though it took less")
    snap.enemies[b.key].last_hit = "5"
    eq(View.live(snap, 10, ctx()).header.hp_text, "2 800 / 3 700", "a time that is no number: never hit")
    snap.enemies[b.key].last_hit = 0 / 0
    eq(View.live(snap, 10, ctx()).header.hp_text, "2 800 / 3 700", "nor is NaN")
end)

test("an enemy that only hit the party is in the header and the summary", function()
    local f = Fight.new(0)
    f:add_hit({ t = 1, attacker = CHIMERA, victim = GUTS, skill = { attack = "bite" },
        final = 500, hp0 = 2400, hp1 = 1900 })
    local h = View.live(f:snapshot(10), 10, ctx()).header
    eq(h.title, "Химера", "the chimera heads the window")
    eq(h.hp_text, "80 000 / 80 000", "its HP is not known: shown as full")
    local s = View.summary(f:snapshot(10), ctx())
    eq(#s.enemies, 1, "one enemy")
    eq(told(s.enemies[1]), "Химера | 80 000 | alive, 80 000", "named; nobody took any of its HP")
    -- next to goblins the party did hit, it is still the main enemy, and the goblins keep their HP
    local strike = striker(f)
    strike(GUTS, goblin(1), "N_軽", 3700)
    strike(CASCA, goblin(2), "N_軽", 700)
    s = View.summary(f:snapshot(10), ctx())
    eq(#s.enemies, 2, "the chimera and the goblins")
    eq(s.enemies[1].name, "Химера", "main")
    eq(told(s.enemies[2]), "Гоблин ×2 | 3 700 | 1 of 2", "the goblins, their HP and kill")
end)

test("an empty fight gives empty blocks", function()
    local f = Fight.new(100)
    local m = View.live(f:snapshot(112), 112, ctx())
    eq(m.header.time, "0:12", "timer"); eq(#m.damage.rows, 0, "damage rows")
    eq(m.damage.total, "0", "total"); eq(m.damage.per_sec, "0/s", "rate")
    eq(#m.taken.rows, 0, "taken rows"); eq(#m.heal.rows, 0, "heal rows"); eq(m.heal.total, "0", "heal total")
    local s = View.summary(f:snapshot(112), ctx())
    eq(#s.enemies, 0, "no enemies"); eq(#s.armor, 0, "no armor")
end)

test("heal rows", function()
    local f = Fight.new(0)
    f:add_heal({ t = 1, target = GUTS, healer = TORI, amount = 900, effective = 800, source = { kind = "skill" } })
    f:add_heal({ t = 2, target = GUTS, healer = TORI, amount = 100, effective = 100, source = { kind = "skill" } })
    -- potion: no healer, the target is credited
    f:add_heal({ t = 3, target = GUTS, amount = 550, effective = 230.9, source = { kind = "item", item_id = 38 } })
    -- a pawn who used a potion and also heals with a spell keeps the plain name
    f:add_heal({ t = 4, target = CASCA, amount = 1000, effective = 1000, source = { kind = "item", item_id = 67 } })
    f:add_heal({ t = 5, target = YVES, healer = CASCA, amount = 90, effective = 90, source = { kind = "skill" } })
    -- nobody to credit, and a heal at full HP
    f:add_heal({ t = 6, target = GUTS, amount = 50, effective = 50, source = { kind = "other" } })
    f:add_heal({ t = 7, target = YVES, healer = YVES, amount = 40, effective = 0, source = { kind = "skill" } })

    local m = View.live(f:snapshot(318.5), 318.5, ctx("ru"))
    eq(m.heal.title, "Лечение", "title")
    eq(#m.heal.rows, 4, "three healers: Torinald, Casca, Guts, then the Other row")
    eq(m.heal.rows[4].name, i18n.t("other"), "healing nobody can be blamed for: Other, last")
    eq(m.heal.rows[4].kind, "other", "marked as Other"); eq(m.heal.rows[4].value, "50", "its value")
    eq(m.heal.rows[1].name, "Casca", "mixed sources: plain name")
    eq(m.heal.rows[1].value, "1 090", "value")
    eq(m.heal.rows[2].name, "Torinald", "spell healer")
    eq(m.heal.rows[2].value, "900", "value")
    eq(m.heal.rows[3].name, "Guts (пилюли)", "item-only healer carries the item name")
    eq(m.heal.rows[3].value, "231", "value")
    eq(m.heal.rows[1].fill, 1, "top fill"); near(m.heal.rows[2].fill, 900 / 1090, 1e-9, "fill")
    eq(m.heal.rows[2].per_sec, "3/с", "per second")
    eq(m.heal.total, "2 221", "party healing only: the Other row's 50 is outside the total")
    eq(m.heal.per_sec, "7/с", "group rate")
end)

test("Other heal row sits after the party, outside totals and shares", function()
    local f = Fight.new(0)
    f:add_heal({ t = 1, target = GUTS, healer = TORI, amount = 750, effective = 750, source = { kind = "skill" } })
    f:add_heal({ t = 2, target = GUTS, amount = 250, effective = 250, source = { kind = "item", item_id = 38 } })
    f:add_heal({ t = 3, target = CASCA, amount = 100, effective = 90, source = { kind = "other" } })
    f:add_heal({ t = 4, target = GUTS, amount = 40, effective = 0, source = { kind = "other" } }) -- nothing restored
    f:add_heal({ t = 5, target = YVES, amount = 20, effective = 10, source = { kind = "other" } })
    local snap = f:snapshot(100)

    local m = View.live(snap, 100, ctx("en"))
    eq(names_of(m.heal.rows), "Torinald,Guts (пилюли),Other", "Other after the party")
    eq(m.heal.total, "1 000", "Other's 100 stays out of the total"); eq(m.heal.per_sec, "10/s", "and out of the rate")
    local o = m.heal.rows[3]
    eq(o.name, "Other", "labelled Other"); eq(o.kind, "other", "kind"); eq(o.key, "other", "key")
    eq(o.value, "100", "value"); eq(o.per_sec, "1/s", "rate"); eq(o.share, nil, "no share")
    near(o.fill, 100 / 750, 1e-9, "fill against the party's top")
    eq(m.heal.rows[1].share, "75%", "party shares are unchanged")

    local s = View.summary(snap, ctx("ru"))
    eq(names_of(s.heal.rows), "Torinald,Guts (пилюли)," .. i18n.t("other"), "summary: the same row")
    eq(s.heal.total, "1 000", "summary total"); eq(s.heal.rows[3].value, "100", "value"); eq(s.heal.rows[3].share, nil, "no share")
    eq(s.heal.rows[3].kind, "other", "kind"); eq(s.heal.rows[3].per_sec, nil, "no rate")
    near(s.heal.rows[3].fill, 100 / 750, 1e-9, "summary fill")
    eq(s.heal.rows[1].share, "75%", "summary shares are unchanged")

    -- only Other healed: its own top, no total
    f = Fight.new(0)
    f:add_heal({ t = 1, target = GUTS, amount = 50, effective = 50, source = { kind = "other" } })
    m = View.live(f:snapshot(10), 10, ctx("en"))
    eq(#m.heal.rows, 1, "Other alone"); eq(m.heal.rows[1].fill, 1, "own top is full"); eq(m.heal.total, "0", "no party healing")
    eq(#View.summary(f:snapshot(10), ctx("en")).heal.rows, 1, "summary too")
    -- damage dealt by Other does not make a heal row, nor the other way round
    eq(#View.live(snapshot({ stats(OTHER, { dealt = 30, hits = 1 }) }), 10, ctx()).heal.rows, 0, "no heal row for damage")
    eq(#View.live(snapshot({ stats(OTHER, { heal_done = 30 }) }), 10, ctx()).damage.rows, 0, "no damage row for healing")
end)

test("heal item labels", function()
    local snap = snapshot({
        stats(GUTS, { heal_done = 300, heal_sources = { ["item:38"] = 200, ["item:67"] = 100, ["item:5"] = 0 } }),
        stats(CASCA, { heal_done = 90, heal_sources = { ["item:?"] = 90 } }),
        stats(YVES, { heal_done = 10, heal_sources = { ["item:38"] = 5, skill = 5 } }),
    })
    local rows = View.live(snap, 100, ctx("en")).heal.rows
    eq(rows[1].name, "Guts (пилюли, Item #67)", "two items, biggest first, unknown name from the fallback")
    eq(rows[2].name, "Casca (Item)", "an item without an id")
    eq(rows[3].name, "Yves", "item and skill: plain")
end)

test("summary: title, time, shares and no per-second values", function()
    local snap = party_snap({ stats(GUARD, { dealt = 908, hits = 4 }) })
    snap.enemies = { [CHIMERA.key] = foe(CHIMERA, { killed = true, hp = 0 }), [goblin(1).key] = foe(goblin(1)) }
    snap.outcome = "win"; snap.t1 = 318.5
    local s = View.summary(snap, ctx())
    eq(s.title, "Victory", "the biggest enemy killed"); eq(s.time, "5:18", "time")
    eq(s.damage.title, "Damage Dealt", "damage title")
    eq(names_of(s.damage.rows), "Guts,Torinald,Casca,Yves", "order")
    eq(s.damage.rows[1].share, "43%", "share"); eq(s.damage.rows[1].value, "44 463", "value")
    eq(s.damage.rows[1].fill, 1, "fill"); eq(s.damage.rows[1].key, GUTS.key, "key")
    eq(s.damage.rows[1].per_sec, nil, "the summary shows no rate")
    eq(s.allies.title, "Allies", "allies title")
    snap.outcome = "end"
    eq(View.summary(snap, ctx()).title, "Victory", "killed without the game's flag")
    snap.enemies = { [CHIMERA.key] = foe(CHIMERA), [goblin(1).key] = foe(goblin(1), { killed = true, hp = 0 }) }
    eq(View.summary(snap, ctx()).title, "Fight Over", "the biggest alive")
    snap.outcome = "win"
    eq(View.summary(snap, ctx()).title, "Fight Over", "the biggest alive under the game's flag")
    snap.enemies[CHIMERA.key].killed = true
    snap.outcome = "abandoned"
    eq(View.summary(snap, ctx("ru")).title, i18n.t("fight_over"), "abandoned, Russian")
    snap.outcome, snap.enemies = nil, {}
    eq(View.summary(snap, ctx()).title, "Fight Over", "no enemy")
end)

test("summary heal rows carry shares", function()
    local f = Fight.new(0)
    f:add_heal({ t = 1, target = GUTS, healer = TORI, amount = 750, effective = 750, source = { kind = "skill" } })
    f:add_heal({ t = 2, target = GUTS, amount = 250, effective = 250, source = { kind = "item", item_id = 38 } })
    local s = View.summary(f:snapshot(20), ctx("ru"))
    eq(s.heal.title, "Лечение", "title")
    eq(s.heal.rows[1].name, "Torinald", "order"); eq(s.heal.rows[1].share, "75%", "share")
    eq(s.heal.rows[2].name, "Guts (пилюли)", "his item heal"); eq(s.heal.rows[2].share, "25%", "share")
    eq(s.heal.rows[1].per_sec, nil, "no rate"); eq(s.heal.total, "1 000", "total")
end)

-- The chimera (alive, 31 200 of 80 000), 3 goblins and 9 more enemies of 4 kinds: 3 wolves,
-- 2 ogres, 2 harpies, 2 skeletons.
local function crowd()
    local list, enemies = { stats(CHIMERA, { taken = 48800 }) }, { [CHIMERA.key] = foe(CHIMERA, { hp = 31200 }) }
    add_mobs(list, enemies, "ch220003_00", 3, 3700, 2)
    add_mobs(list, enemies, "ch221001_00", 3, 3000, 3)
    add_mobs(list, enemies, "ch230001_00", 2, 9000, 0)
    add_mobs(list, enemies, "ch240001_00", 2, 1200, 1)
    add_mobs(list, enemies, "ch250001_00", 2, 800, 0)
    return list, enemies
end

test("summary merges same enemies and counts the rest", function()
    local list, enemies = crowd()
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx())
    eq(#s.enemies, 5, "the main enemy, three kinds, one row for the rest")
    eq(told(s.enemies[1]), "Химера | 80 000 | alive, 31 200", "the main enemy: its full HP, what it had left")
    eq(told(s.enemies[2]), "Огр ×2 | 9 000 | alive", "then the biggest, not the most numerous; none killed")
    eq(told(s.enemies[3]), "Гоблин ×3 | 3 700 | 2 of 3", "the next by their full HP")
    eq(told(s.enemies[4]), "Волк ×3 | 3 000 | 3 of 3", "all killed")
    eq(told(s.enemies[5]), "4 more | up to 1 200 | 1 of 4", "the remaining kinds: the count, the largest full HP")
    eq(s.enemies[5].times, nil, "how many is said once")
    s = View.summary(snapshot(list, { enemies = enemies }), ctx("ru"))
    eq(told(s.enemies[1]), "Химера | 80 000 | жив, 31 200", "Russian")
    eq(told(s.enemies[2]), "Огр ×2 | 9 000 | живы", "none killed")
    eq(told(s.enemies[3]), "Гоблин ×3 | 3 700 | 2 из 3", "Russian group")
    eq(told(s.enemies[5]), "Ещё 4 | до 1 200 | 1 из 4", "Russian rest")
end)

test("summary enemy rows say whether they were killed: a group or the rest only when all of them were", function()
    local list, enemies = crowd()
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx())
    local function killed()
        local out = {}
        for _, e in ipairs(s.enemies) do out[#out + 1] = tostring(e.killed) end
        return table.concat(out, ",")
    end
    -- the chimera alive, ogres none, goblins 2 of 3, wolves 3 of 3, the rest 1 of 4
    eq(killed(), "false,false,false,true,false", "alive, none, partly, all, partly")
    -- a killed main enemy; a lone leftover named and killed; the rest all killed
    enemies[CHIMERA.key] = foe(CHIMERA, { hp = 0, killed = true })
    for key, e in pairs(enemies) do
        if key:find("^ch2[45]") then enemies[key] = foe(e.actor, { hp = 0, killed = true }) end
    end
    s = View.summary(snapshot(list, { enemies = enemies }), ctx())
    eq(killed(), "true,false,false,true,true", "the main enemy and the rest killed")
    local lone = { stats(CHIMERA) }
    local lone_enemies = { [CHIMERA.key] = foe(CHIMERA) }
    add_mobs(lone, lone_enemies, "ch220003_00", 3, 3700, 3)
    add_mobs(lone, lone_enemies, "ch221001_00", 2, 3000, 0)
    add_mobs(lone, lone_enemies, "ch230001_00", 2, 9000, 0)
    add_mobs(lone, lone_enemies, "ch240001_00", 1, 1200, 1)
    s = View.summary(snapshot(lone, { enemies = lone_enemies }), ctx())
    eq(killed(), "false,false,true,false,true", "the lone leftover harpy, killed")
end)

test("summary: at most three group rows, the other kinds go to the rest row", function()
    local list, enemies = { stats(CHIMERA) }, { [CHIMERA.key] = foe(CHIMERA) }
    add_mobs(list, enemies, "ch220003_00", 1, 3700, 0)
    add_mobs(list, enemies, "ch221001_00", 2, 3000, 0)
    add_mobs(list, enemies, "ch230001_00", 2, 9000, 0)
    add_mobs(list, enemies, "ch240001_00", 1, 1200, 0)
    add_mobs(list, enemies, "ch250001_00", 1, 800, 0)
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx())
    eq(#s.enemies, 5, "main, three groups, rest")
    eq(told(s.enemies[2]), "Огр ×2 | 9 000 | alive", "the biggest")
    eq(told(s.enemies[3]), "Гоблин | 3 700 | alive, 3 700", "one enemy has no count, and its place all the same")
    eq(told(s.enemies[4]), "Волк ×2 | 3 000 | alive", "more of them, but smaller")
    eq(told(s.enemies[5]), "2 more | up to 1 200 | 0 of 2", "the two kinds that did not make it, none killed")
end)

test("summary: a boss of two phases is one enemy, killed, also among those left over", function()
    local _, snap = F.phases()
    local function rows(s, lang)
        local out = {}
        for i, e in ipairs(View.summary(s, F.ctx(lang)).enemies) do out[i] = told(e) end
        return table.concat(out, " / ")
    end
    eq(rows(snap, "ru"), "Демон | 40 000 | убит / Ящер ×2 | 7 600 | 2 из 2 / Волк | 1 000 | жив, 900")
    eq(rows(snap, "en"), "Демон | 40 000 | killed / Ящер ×2 | 7 600 | 2 of 2 / Волк | 1 000 | alive, 900")
    local _, turns = F.phases({ again = true })
    eq(rows(turns, "ru"), "Демон ×2 | 40 000 | 1 из 2 / Ящер ×2 | 7 600 | 2 из 2 / Волк | 1 000 | жив, 900", "two")
    -- the meter's header has a rule of its own, by the boss bar
    eq(View.live(snap, 55, F.ctx("ru")).header.key, F.DEMON.key, "the bar never read: the living one")
    for i = 1, 4 do
        local big = mob("ch230000_00", i, 50000 * i)
        snap.enemies[big.key] = foe(big)
    end
    eq(rows(snap, "ru"):match("[^/]+$"), " Ещё 4 | до 40 000 | 3 из 4", "all but four ogres")
end)

test("summary: a lone leftover enemy is named", function()
    local list, enemies = { stats(CHIMERA) }, { [CHIMERA.key] = foe(CHIMERA) }
    add_mobs(list, enemies, "ch220003_00", 3, 3700, 3)
    add_mobs(list, enemies, "ch221001_00", 2, 3000, 0)
    add_mobs(list, enemies, "ch230001_00", 2, 9000, 0)
    add_mobs(list, enemies, "ch240001_00", 1, 1200, 1)
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx("ru"))
    eq(#s.enemies, 5, "main and four kinds, no rest row")
    eq(told(s.enemies[5]), "Гарпия | 1 200 | убит", "the leftover harpy is shown by name; when it died is not known")
    eq(told(s.enemies[3]), "Гоблин ×3 | 3 700 | 3 из 3", "all goblins killed")
end)

test("summary: a second boss stands under the first, and the kinds in the journal's order", function()
    local ogre, wolf2 = mob("ch230001_00", 1, 75000), mob("ch221001_00", 9, 9000)
    local list, enemies = { stats(CHIMERA), stats(ogre), stats(wolf2) }, { [CHIMERA.key] = foe(CHIMERA),
        [ogre.key] = foe(ogre, { last_hit = 1 }), [wolf2.key] = foe(wolf2, { last_hit = 7 }) }
    add_mobs(list, enemies, "ch220003_00", 23, 3700, 23)
    add_mobs(list, enemies, "ch240001_00", 1, 9000, 0) -- as big as the wolf
    enemies["ch240001_00_1"].last_hit = 8               -- the one hit last goes first
    local snap = snapshot(list, { enemies = enemies })
    local s = View.summary(snap, ctx())
    eq(names_of(s.enemies), "Химера,Огр,Гарпия,Волк,23 more", "by their full HP, then the one hit last")
    local names = {}
    for i, g in ipairs(Journal.groups(snap, ctx())) do names[i] = Journal.row(g, ctx()).name end
    eq(table.concat(names, ","), "Химера,Огр,Гарпия,Волк,Гоблин", "as in the journal's summary")
    -- one of a larger size stands where its own size does
    enemies["ch220003_00_5"].max_hp = 20000
    eq(names_of(View.summary(snap, ctx()).enemies), "Химера,Огр,Гоблин,Гарпия,23 more", "by its size")
end)

test("summary: equal HP in the rest row shows one number", function()
    local list, enemies = { stats(CHIMERA) }, { [CHIMERA.key] = foe(CHIMERA) }
    add_mobs(list, enemies, "ch220003_00", 3, 3700, 0)
    add_mobs(list, enemies, "ch221001_00", 2, 3000, 0)
    add_mobs(list, enemies, "ch230001_00", 2, 9000, 0)
    add_mobs(list, enemies, "ch250001_00", 1, 900, 0)
    add_mobs(list, enemies, "ch260001_00", 1, 900, 1)
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx("ru"))
    eq(#s.enemies, 5, "main, three groups, rest")
    eq(told(s.enemies[5]), "Ещё 2 | 900 | 1 из 2", "the number alone, not «up to» it")
    s = View.summary(snapshot(list, { enemies = enemies }), ctx("en"))
    eq(told(s.enemies[5]), "2 more | 900 | 1 of 2", "English")
end)

test("summary: the main enemies merge too, those of another full HP are apart", function()
    local list, enemies = {}, {}
    add_mobs(list, enemies, "ch220003_00", 3, 3700, 2, 500)
    add_mobs(list, enemies, "ch221001_00", 1, 900, 0)
    local s = View.summary(snapshot(list, { enemies = enemies }), ctx("ru"))
    eq(told(s.enemies[1]), "Гоблин ×3 | 3 700 | 2 из 3", "merged, how many were killed")
    eq(told(s.enemies[2]), "Волк | 900 | жив, 900", "a second kind with one enemy is a plain named row")

    enemies["ch220003_00_2"].max_hp = 3000
    s = View.summary(snapshot(list, { enemies = enemies }), ctx("en"))
    eq(told(s.enemies[1]), "Гоблин ×2 | 3 700 | 1 of 2", "those of the larger one")
    eq(told(s.enemies[2]), "Гоблин | 3 000 | killed", "the other")

    -- a kind whose full HP the fight never learned: nothing in its place
    list, enemies = {}, {}
    add_mobs(list, enemies, "ch220003_00", 2, 0, 0)
    local e = View.summary(snapshot(list, { enemies = enemies }), ctx("en")).enemies[1]
    eq(told(e), "Гоблин ×2 |  | alive", "no HP")
end)

test("summary: a single enemy: killed, whatever is known of when, or that it lived", function()
    local gob = goblin(1)
    local snap = snapshot({ stats(CHIMERA, { taken = 80000 }) }, {
        enemies = { [CHIMERA.key] = foe(CHIMERA, { hp = 0, killed = true }) },
    })
    local s = View.summary(snap, ctx("ru"))
    eq(#s.enemies, 1, "no row for the rest when there is none")
    eq(told(s.enemies[1]), "Химера | 80 000 | убит", "a fight kept without the time")
    snap.enemies[CHIMERA.key] = foe(CHIMERA, { hp = 0, killed = true, killed_at = 228.7 })
    eq(told(View.summary(snap, ctx("ru")).enemies[1]), "Химера | 80 000 | убит", "one with the time")
    eq(told(View.summary(snap, ctx("en")).enemies[1]), "Химера | 80 000 | killed", "English")
    snap.enemies[CHIMERA.key] = foe(CHIMERA, { hp = 1200 })
    eq(told(View.summary(snap, ctx("en")).enemies[1]), "Химера | 80 000 | alive, 1 200", "still alive")
    snap.enemies = { [gob.key] = foe(gob) }
    eq(told(View.summary(snap, ctx("en")).enemies[1]), "Гоблин | 3 700 | alive, 3 700", "no count for one")
end)

test("summary: a single living enemy says the HP it has left, the journal's number", function()
    local snap = snapshot({ stats(CHIMERA) }, { enemies = { [CHIMERA.key] = foe(CHIMERA, { hp = 21981.6 }) } })
    for lang, want in pairs({ ru = "жив, 21 982", en = "alive, 21 982" }) do
        local e = View.summary(snap, ctx(lang)).enemies[1]
        eq(told(e), "Химера | 80 000 | " .. want, lang); eq(e.killed, false, "not killed")
        eq(Journal.enemies(snap, ctx(lang), 1).card.status:find("21 982", 1, true) ~= nil, true, "as its card has it")
    end
end)

test("summary: several living enemies of a kind are «живы», without a number", function()
    local list, enemies = {}, {}
    add_mobs(list, enemies, "ch220003_00", 2, 3700, 0)
    for lang, want in pairs({ ru = "живы", en = "alive" }) do
        local e = View.summary(snapshot(list, { enemies = enemies }), ctx(lang)).enemies[1]
        eq(told(e), "Гоблин ×2 | 3 700 | " .. want, lang)
    end
end)

test("summary: a living enemy whose HP is not known is «жив» alone", function()
    local snap = snapshot({ stats(CHIMERA) }, { enemies = { [CHIMERA.key] = foe(CHIMERA) } })
    snap.enemies[CHIMERA.key].hp, snap.enemies[CHIMERA.key].max_hp = nil, nil
    for lang, want in pairs({ ru = "жив", en = "alive" }) do
        local e = View.summary(snap, ctx(lang)).enemies[1]
        eq(told(e), "Химера |  | " .. want, lang)
        eq(Journal.enemies(snap, ctx(lang), 1).card.status, want, "as its card says")
    end
end)

test("the summary's enemies are the journal's rows, the last line its line for the rest", function()
    local list, enemies = crowd()
    local snap = snapshot(list, { enemies = enemies })
    for _, lang in ipairs({ "en", "ru" }) do
        local c = ctx(lang)
        local mine, groups, theirs = View.summary(snap, c).enemies, Journal.groups(snap, c), {}
        for _, g in ipairs(groups) do
            local row = Journal.row(g, c)
            theirs[row.name] = told(row)
        end
        -- the journal has what a living one has left on its card
        eq(told(mine[1]), theirs[mine[1].name] .. ", 31 200", lang .. " " .. mine[1].name)
        for i = 2, 4 do eq(told(mine[i]), theirs[mine[i].name], lang .. " " .. mine[i].name) end
        -- the harpies and the skeletons are the journal's last ones too
        eq(told(mine[5]), told(Journal.rest(groups, c)[5]), lang .. ": the rest")
    end
end)

test("the summary has its kinds in the journal's order also where only the damage they took tells them apart",
function()
    local function both(list, enemies)
        local snap, names = snapshot(list, { enemies = enemies }), {}
        for i, g in ipairs(Journal.groups(snap, ctx())) do names[i] = Journal.row(g, ctx()).name end
        return names_of(View.summary(snap, ctx()).enemies), table.concat(names, ",")
    end
    -- three wolves took more than the ogre together, and none of them as much as it
    local list, enemies = {}, {}
    add_mobs(list, enemies, "ch221001_00", 3, 9000, 0)
    local ogre = mob("ch230001_00", 1, 9000)
    list[#list + 1], enemies[ogre.key] = stats(ogre, { taken = 150 }), foe(ogre)
    for _, last in ipairs({ 0, 5 }) do
        for _, e in pairs(enemies) do e.last_hit = last end
        local mine, theirs = both(list, enemies)
        eq(mine, "Огр,Волк", "the one that took the most, " .. last); eq(theirs, mine, "the journal's, " .. last)
    end
    -- nobody hit them: by their keys, whatever the kinds are called
    local a, b = mob("ch221001_00", 1, 9000), mob("ch230001_00", 1, 9000)
    a.key, b.key = "z", "a"
    local mine, theirs = both({ stats(a), stats(b) }, { z = foe(a), a = foe(b) })
    eq(theirs, mine, "nothing to tell them apart by")
end)

test("armor rows: whose armor, the HP it saved, its share, each apart", function()
    local f = Fight.new(0)
    -- the documented goblin hit on the player: 900 -> 106, 88%, about 1032 HP saved
    f:add_hit({ t = 1, attacker = goblin(1), victim = GUTS, skill = { attack = "atk_goblin" },
        final = 137.8936, hp0 = 2245.86, hp1 = 2107.967, before = 900, after = 106.072 })
    local s = View.summary(f:snapshot(10), ctx())
    eq(#s.armor, 1, "the goblin's own blow is not the party's defence step: one row")
    eq(s.armor[1].label, "Party", "label")
    eq(s.armor[1].value, "≈ 1 032", "saved"); eq(s.armor[1].share, "88%", "share")

    -- the party's sword hit on a goblin: enemy defence
    f:add_hit({ t = 2, attacker = CASCA, victim = goblin(2), skill = { attack = "弱攻撃_ヒットスロー小" },
        final = 405.1336, hp0 = 3053.035, hp1 = 2647.901, before = 479.45, after = 339.45, types = { Slash = 339.45 } })
    s = View.summary(f:snapshot(10), ctx("ru"))
    eq(#s.armor, 2, "both rows")
    eq(s.armor[1].label, "Враги", "enemy defence first")
    eq(s.armor[1].value, "≈ 167", "enemy defence"); eq(s.armor[1].share, "29%", "(before - after) / before")
    eq(s.armor[2].label, "Отряд", "party armor second")
    eq(s.armor[2].value, "≈ 1 032", "party armor"); eq(s.armor[2].share, "88%", "its share")
end)

test("armor sums the party members only", function()
    local snap = snapshot({
        stats(GUTS, { enemy_def_before = 200, enemy_def_after = 100, enemy_def_saved = 100,
            armor_before = 1000, armor_after = 500, armor_saved = 700 }),
        stats(CASCA, { enemy_def_before = 300, enemy_def_after = 150, enemy_def_saved = 50,
            armor_before = 1000, armor_after = 0, armor_saved = 20 }),
        stats(GUARD, { enemy_def_before = 9000, enemy_def_after = 1, enemy_def_saved = 9999,
            armor_before = 9000, armor_after = 1, armor_saved = 9999 }),
        stats(goblin(1), { enemy_def_before = 5000, enemy_def_after = 4000, enemy_def_saved = 888,
            armor_before = 5000, armor_after = 4000, armor_saved = 888 }),
    })
    local s = View.summary(snap, ctx())
    eq(s.armor[1].value, "≈ 150", "enemy defence of the party's hits"); eq(s.armor[1].share, "50%", "(500 - 250) / 500")
    eq(s.armor[2].value, "≈ 720", "party armor"); eq(s.armor[2].share, "75%", "(2000 - 500) / 2000")
    -- no armor numbers from the game at all: no rows rather than a misleading 0%
    eq(#View.summary(snapshot({ stats(GUTS) }), ctx()).armor, 0, "nothing reported")
    -- only one side reported
    local one = snapshot({ stats(GUTS, { armor_before = 100, armor_after = 50, armor_saved = 40 }) })
    local rows = View.summary(one, ctx()).armor
    eq(#rows, 1, "one row"); eq(rows[1].label, "Party", "party armor only")
end)

test("summary has no damage types", function()
    local snap = snapshot({ stats(GUTS, { dealt = 100, hits = 1 }) }, { types = { Slash = 600, Magic = 300, Blow = 100 } })
    eq(View.summary(snap, ctx("en")).types, nil, "the types of the fight stay out of the summary")
    eq(View.summary(snapshot({}), ctx()).types, nil, "and out of an empty one")
    eq(View.live(snap, 10, ctx()).types, nil, "and out of the live window")
end)

-- The party with a guard and Other next to it (damage, and healing from Other).
local function grey_snap()
    return party_snap({
        stats(GUARD, { dealt = 908, hits = 4 }), stats(OTHER, { dealt = 2000, hits = 3, heal_done = 50 }),
    })
end

test("switched-off blocks are not built", function()
    local snap = grey_snap()
    snap.actors[TORI.key].heal_done = 300
    local m = View.live(snap, 100, ctx(), { taken = false })
    eq(m.taken, nil, "the damage to the party is off"); eq(m.damage ~= nil, true, "damage stays")
    eq(m.heal ~= nil, true, "healing stays"); eq(m.header ~= nil, true, "the header always")
    m = View.live(snap, 100, ctx(), { damage = false, taken = false, heal = false })
    eq(m.damage, nil, "damage off"); eq(m.taken, nil, "taken off"); eq(m.heal, nil, "healing off")
    eq(m.header.time, "5:18", "the header is not a block")
    -- a show that is nil or has no false in it builds everything
    for _, show in ipairs({ {}, { taken = true, damage = 1 }, false }) do
        m = View.live(snap, 100, ctx(), show)
        eq(m.damage ~= nil and m.taken ~= nil and m.heal ~= nil, true, "all built for " .. tostring(show))
    end
    m = View.live(snap, 100, ctx())
    eq(m.damage ~= nil and m.taken ~= nil and m.heal ~= nil, true, "no show: all built")

    local s = View.summary(snap, ctx(), { enemies = false, armor = false })
    eq(s.enemies, nil, "summary enemies off"); eq(s.armor, nil, "armor off")
    eq(s.damage ~= nil and s.allies ~= nil and s.heal ~= nil, true, "the other blocks stay")
    eq(s.title, "Fight Over", "the title is not a block"); eq(s.time, "5:18", "nor the time")
    s = View.summary(snap, ctx(), { damage = false, heal = false })
    eq(s.damage, nil, "damage off"); eq(s.heal, nil, "healing off")
    eq(names_of(s.allies.rows), "Guard,Other", "the grey rows have their own switches")
    s = View.summary(snap, ctx(), { allies = false, other = false })
    eq(s.allies, nil, "no ally and no Other row: no block")
    eq(s.damage ~= nil and s.heal ~= nil and s.enemies ~= nil and s.armor ~= nil, true, "the rest is built")
    s = View.summary(snap, ctx())
    eq(s.enemies ~= nil and s.damage ~= nil and s.allies ~= nil and s.heal ~= nil and s.armor ~= nil, true, "no show: all built")
end)

test("allies and Other rows follow show", function()
    local snap = grey_snap()
    snap.actors[TORI.key].heal_done = 300
    -- live: the grey rows sit in the damage block, Other also in the healing block
    eq(names_of(View.live(snap, 100, ctx(), {}).damage.rows), "Guts,Torinald,Casca,Yves,Guard,Other", "all by default")
    local m = View.live(snap, 100, ctx(), { allies = false })
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves,Other", "no allies")
    near(m.damage.rows[5].fill, 2000 / 44463, 1e-9, "Other is still measured against the party")
    eq(names_of(m.heal.rows), "Torinald,Other", "the healing block has no allies to drop")
    m = View.live(snap, 100, ctx(), { other = false })
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves,Guard", "no Other row in the damage block")
    eq(names_of(m.heal.rows), "Torinald", "nor in the healing block")
    eq(m.damage.total, "103 428", "the totals are the party's"); eq(m.heal.total, "300", "all the same")
    m = View.live(snap, 100, ctx(), { allies = false, other = false })
    eq(names_of(m.damage.rows), "Guts,Torinald,Casca,Yves", "party only")
    -- the bars do not count hidden rows: with the ally hidden Other is measured against itself
    local lone = snapshot({ stats(GUARD, { dealt = 400, hits = 1 }), stats(OTHER, { dealt = 200, hits = 1 }) })
    m = View.live(lone, 10, ctx(), { allies = false })
    eq(names_of(m.damage.rows), "Other", "Other alone"); eq(m.damage.rows[1].fill, 1, "its own top, not the hidden ally's")

    -- the summary: the allies block holds the allies, then Other
    local s = View.summary(snap, ctx(), { allies = false })
    eq(names_of(s.allies.rows), "Other", "no allies: Other stays in the block")
    eq(names_of(s.damage.rows), "Guts,Torinald,Casca,Yves", "the party block is the party's")
    eq(names_of(s.heal.rows), "Torinald,Other", "Other heals")
    s = View.summary(snap, ctx(), { other = false })
    eq(names_of(s.allies.rows), "Guard", "no Other in the allies block")
    eq(names_of(s.heal.rows), "Torinald", "nor among the healers")
    s = View.summary(snap, ctx(), { allies = false, other = false })
    eq(s.allies, nil, "nothing to put in the block")
    eq(names_of(s.damage.rows), "Guts,Torinald,Casca,Yves", "party only")
    -- the damage block off leaves the grey rows alone, measured against the party's best all the same
    s = View.summary(snap, ctx(), { damage = false })
    eq(s.damage, nil, "damage off"); eq(names_of(s.allies.rows), "Guard,Other", "grey rows stay")
    near(s.allies.rows[1].fill, 908 / 44463, 1e-9, "fill against the party's top")
end)

-- A hobgoblin of a variant (CharaID) of the base ch220001_50; `n` tells them apart.
local function hobgoblin(chara_id, n)
    return { key = "ch220001_50_" .. chara_id .. "_" .. n, name = "Hobgoblin", kind = "enemy", base_id = "ch220001_50",
        chara_id = chara_id, max_hp = 4000 }
end

-- Puts `count` enemies built by `make(n)` into the Stats list and the enemies table.
local function add_foes(list, enemies, count, make, taken)
    for n = 1, count do
        local a = make(n)
        list[#list + 1] = stats(a, { taken = taken or 100 })
        enemies[a.key] = foe(a)
    end
end

test("the summary's enemies of one name and one full HP are one row, whatever their CharaID and base", function()
    local list, enemies = { stats(GUTS) }, {}
    add_foes(list, enemies, 2, function(n) return hobgoblin(5201, n) end)
    add_foes(list, enemies, 3, function(n) return hobgoblin(5301, n) end, 200)
    enemies[hobgoblin(5201, 1).key].killed = true
    local snap = snapshot(list, { enemies = enemies })
    local s = View.summary(snap, ctx("ru"))
    eq(#s.enemies, 1, "a reader could not tell the two variants apart")
    eq(told(s.enemies[1]), "Хобгоблин ×5 | 4 000 | 1 из 5", "all of them")
    eq(View.live(snap, 100, ctx("ru")).header.title, "Хобгоблин", "the name is still the game's name of the base")
    enemies[hobgoblin(5301, 2).key].max_hp = 4000.3
    eq(#View.summary(snap, ctx("ru")).enemies, 1, "the same number is shown")
    enemies[hobgoblin(5301, 2).key].max_hp = 5000
    s = View.summary(snap, ctx("ru"))
    eq(told(s.enemies[1]), "Хобгоблин | 5 000 | жив, 4 000", "a larger one"); eq(s.enemies[2].times, "×4", "the others")

    -- one CharaID, two names
    local a, b = goblin(1), goblin(2)
    a.chara_id, b.chara_id, b.base_id = 7, 7, "ch221001_00"
    s = View.summary(snapshot({ stats(a), stats(b) }, { enemies = { [a.key] = foe(a), [b.key] = foe(b) } }), ctx("ru"))
    eq(names_of(s.enemies), "Гоблин,Волк", "each by the name it is shown with")

    -- neither a base nor a CharaID: by the names they were met with
    local odd1 = { key = "odd1", name = "Odd", kind = "enemy", max_hp = 100 }
    local odd2 = { key = "odd2", name = "Odd", kind = "enemy", max_hp = 100 }
    s = View.summary(snapshot({ stats(odd1) }, { enemies = { odd1 = foe(odd1), odd2 = foe(odd2) } }), ctx("en"))
    eq(s.enemies[1].name .. " " .. s.enemies[1].times, "Odd ×2", "one row")
end)

test("details merge charge levels", function()
    local f = Fight.new(0)
    local strike = striker(f)
    for _ = 1, 6 do strike(GUTS, CHIMERA, "CSLv2_09_魔人斬り_溜_2_極", 4817) end
    strike(GUTS, CHIMERA, "CSLv2_09_魔人斬り_溜_1_極", 1000)
    strike(GUTS, CHIMERA, "CSLv2_03_三日月斬り_溜_2_main_極", 2805)
    strike(GUTS, CHIMERA, "CSLv2_03_三日月斬り_溜_2_main_極", 2805)
    strike(GUTS, CHIMERA, "CSLv2_03_三日月斬り_溜_2_main", 900)
    for _ = 1, 3 do strike(GUTS, CHIMERA, "N_軽", 100) end
    strike(GUTS, CHIMERA, "N_軽_早繋ぎ", 50)
    strike(CASCA, CHIMERA, "N_軽", 10)

    local d = View.details(f:snapshot(60), GUTS.key, ctx("ru"))
    eq(d.name, "Guts", "name")
    eq(#d.rows, 3, "two skills and the normal attacks")
    local r = d.rows[1]
    eq(r.label, i18n.t("skill") .. " (魔人斬り)", "charge 1 and charge 2 are one skill")
    eq(r.hits, "7", "7 hits"); eq(r.total, "29 902", "total"); eq(r.max, "4 817", "max")
    eq(r.perfect, "7", "all seven were perfect-timing hits"); eq(r.share, "81%", "share of the character's damage")
    r = d.rows[2]
    eq(r.label, i18n.t("skill") .. " (三日月斬り)", "second skill"); eq(r.hits, "3", "hits"); eq(r.total, "6 510", "total")
    eq(r.max, "2 805", "max"); eq(r.perfect, "2", "two perfect of three"); eq(r.share, "18%", "share")
    r = d.rows[3]
    eq(r.label, i18n.t("normal_attacks"), "normal attacks are one row"); eq(r.hits, "4", "hits")
    eq(r.total, "350", "total"); eq(r.max, "100", "max"); eq(r.perfect, "", "no perfect count for normal attacks")
    eq(r.share, "1%", "share")

    d = View.details(f:snapshot(60), GUTS.key, ctx("en"))
    eq(d.rows[1].label, "Skill (魔人斬り)", "English: key shown")
end)

test("details: a row keyed by an attack's core joins the skill row whose attack names share that core", function()
    local f = Fight.new(0)
    local strike = striker(f)
    -- the thief's skill: the state named two hits, the third came after the state was gone (no id)
    strike(TORI, CHIMERA, "CS_06_抉り抜き_1_押", 500, { skill = { id = "Job04_HollowOut", attack = "CS_06_抉り抜き_1_押" } })
    strike(TORI, CHIMERA, "CS_06_抉り抜き_1_2(Lv2)_押", 700,
        { skill = { id = "Job04_HollowOut", attack = "CS_06_抉り抜き_1_2(Lv2)_押" } })
    strike(TORI, CHIMERA, "CS_06_抉り抜き_2_押_slow_極", 900, { skill = { attack = "CS_06_抉り抜き_2_押_slow_極", normal = true } })
    -- a mage's shell: its late tick without an id
    strike(YVES, CHIMERA, "ファイヤーストーム_Lv.2", 300, { skill = { id = "Job03_Firestorm", attack = "ファイヤーストーム_Lv.2" } })
    strike(YVES, CHIMERA, "ファイヤーストーム", 40, { skill = { attack = "ファイヤーストーム" } })
    -- normal attacks and other cores stay where they are
    strike(TORI, CHIMERA, "N_軽", 50)
    strike(TORI, CHIMERA, "CS_02_別技_1", 60)
    local names = Names.new({ skill = function(ref) return ref.id and ("game:" .. ref.id) or nil end })
    i18n.set("en")
    local c = { names = names, i18n = i18n }
    local d = View.details(f:snapshot(60), TORI.key, c)
    eq(#d.rows, 3, "the skill, the other core, normal attacks")
    eq(d.rows[1].label, "game:Job04_HollowOut", "named by the id")
    eq(d.rows[1].hits, "3", "three hits"); eq(d.rows[1].total, "2 100", "total"); eq(d.rows[1].max, "900", "max")
    eq(d.rows[1].perfect, "1", "the late hit's perfect timing counts")
    eq(d.rows[2].label, "Skill (別技)", "another core is not merged")
    eq(d.rows[3].label, i18n.t("normal_attacks"), "normal attacks")
    d = View.details(f:snapshot(60), YVES.key, c)
    eq(#d.rows, 1, "the late tick joined its spell")
    eq(d.rows[1].label, "game:Job03_Firestorm", "spell"); eq(d.rows[1].hits, "2", "hits"); eq(d.rows[1].total, "340", "total")
end)

test("details: a core claimed by two skill rows stays its own row", function()
    local f = Fight.new(0)
    local strike = striker(f)
    strike(TORI, CHIMERA, "CS_06_抉り抜き_1_押", 500, { skill = { id = "Job04_HollowOut", attack = "CS_06_抉り抜き_1_押" } })
    strike(TORI, CHIMERA, "CS_06_抉り抜き_2_押", 400, { skill = { id = "Job04_ParryCounter", attack = "CS_06_抉り抜き_2_押" } })
    strike(TORI, CHIMERA, "CS_06_抉り抜き_3_押", 90, { skill = { attack = "CS_06_抉り抜き_3_押" } })
    local names = Names.new({ skill = function(ref) return ref.id and ("game:" .. ref.id) or nil end })
    i18n.set("en")
    local d = View.details(f:snapshot(60), TORI.key, { names = names, i18n = i18n })
    eq(#d.rows, 3, "two skills and the fallback row")
    eq(d.rows[3].label, "Skill (抉り抜き)", "the fallback row stays apart"); eq(d.rows[3].hits, "1", "its hit")
end)

test("details: normal attacks by the game's flag, DoT ticks by their status", function()
    local f = Fight.new(0)
    local strike = striker(f)
    -- the mage's normal bolt (state None) and a pattern-named normal attack: one row
    for _ = 1, 3 do strike(YVES, CHIMERA, "ラピッドショット", 100, { skill = { attack = "ラピッドショット", normal = true } }) end
    strike(YVES, CHIMERA, "N_軽", 10)
    -- her fire and her shock tick on
    for _ = 1, 4 do strike(YVES, CHIMERA, nil, 50, { skill = { status = "FireSpread" }, status = "FireSpread" }) end
    strike(YVES, CHIMERA, nil, 20, { skill = { status = "Electric" }, status = "Electric" })
    strike(YVES, CHIMERA, nil, 15, { skill = { status = "WetElectric" }, status = "WetElectric" })

    local d = View.details(f:snapshot(60), YVES.key, ctx("en"))
    eq(#d.rows, 3, "normal attacks, burning, shock")
    eq(d.rows[1].label, i18n.t("normal_attacks"), "the bolt is a normal attack"); eq(d.rows[1].hits, "4", "hits")
    eq(d.rows[1].total, "310", "total")
    eq(d.rows[2].label, "Caught Fire", "burn ticks")
    eq(d.rows[2].hits, "4", "hits"); eq(d.rows[2].total, "200", "total")
    eq(d.rows[3].label, "Shock", "both shocks in one row"); eq(d.rows[3].hits, "2", "hits")
    eq(d.rows[3].total, "35", "total")
    d = View.details(f:snapshot(60), YVES.key, ctx("ru"))
    eq(d.rows[2].label, i18n.t("dot_burn"), "Russian label")
    for _, r in ipairs(d.rows) do
        eq(r.label:find(i18n.t("skill"), 1, true), nil, "no «" .. i18n.t("skill") .. " (…)» row: " .. r.label)
    end
end)

test("details merge a game skill id with its attack names", function()
    local f = Fight.new(0)
    f:add_hit({ t = 1, attacker = GUTS, victim = CHIMERA, skill = { id = 77, attack = "x_極" },
        final = 100, hp0 = 5000, hp1 = 4900 })
    f:add_hit({ t = 2, attacker = GUTS, victim = CHIMERA, skill = { id = "77" },
        final = 60, hp0 = 4900, hp1 = 4840 })
    local d = View.details(f:snapshot(5), GUTS.key, ctx("en"))
    eq(#d.rows, 1, "numeric and string ids share a row")
    eq(d.rows[1].hits, "2", "hits"); eq(d.rows[1].total, "160", "total"); eq(d.rows[1].label, "Skill (77)", "label")
    eq(d.rows[1].perfect, "1", "perfect counted from the attack name")
end)

test("perfect timing is counted per hit when the skill has an id", function()
    local f = Fight.new(0)
    f:add_hit({ t = 1, attacker = GUTS, victim = CHIMERA, skill = { id = 77, attack = "CSLv2_09_魔人斬り_溜_2_極" },
        final = 400, hp0 = 5000, hp1 = 4600 })
    f:add_hit({ t = 2, attacker = GUTS, victim = CHIMERA, skill = { id = 77, attack = "CSLv2_09_魔人斬り_溜_2" },
        final = 300, hp0 = 4600, hp1 = 4300 })
    f:add_hit({ t = 3, attacker = GUTS, victim = CHIMERA, skill = { id = 77, attack = "CSLv2_09_魔人斬り_溜_2" },
        final = 250, hp0 = 4300, hp1 = 4050 })
    local d = View.details(f:snapshot(5), GUTS.key, ctx("en"))
    eq(#d.rows, 1, "one skill id, one merged row")
    eq(d.rows[1].hits, "3", "hits"); eq(d.rows[1].total, "950", "total"); eq(d.rows[1].max, "400", "max")
    eq(d.rows[1].perfect, "1", "one of the three hits was perfect")
end)

test("details extras", function()
    local f = Fight.new(0)
    local gob = goblin(1)
    -- overkill: 4694 into 28 HP, enemy defence on the way
    f:add_hit({ t = 1, attacker = GUTS, victim = gob, skill = { attack = "N_軽" },
        final = 4694.4, hp0 = 28.4, hp1 = 0, before = 800, after = 400 })
    f:add_hit({ t = 2, attacker = gob, victim = GUTS, skill = { attack = "atk" },
        final = 137.8936, hp0 = 2245.86, hp1 = 2107.967, before = 900, after = 106.072, guard = 120.4 })
    local d = View.details(f:snapshot(5), GUTS.key, ctx("en"))
    eq(d.name, "Guts", "name")
    eq(#d.extra, 4, "full damage, enemy defence, armor, shield")
    eq(d.extra[1].label, "Full Damage (with Overkill)", "label 1"); eq(d.extra[1].value, "4 694", "full damage")
    eq(d.extra[1].share, nil, "a number without a share")
    eq(d.extra[2].label, "Absorbed by Enemies", "label 2")
    eq(d.extra[2].value, "≈ 4 694", "defence: 4694.4 * 800 / 400 - 4694.4 = 4694"); eq(d.extra[2].share, "50%", "share")
    eq(d.extra[3].label, "Absorbed by Armor", "label 3"); eq(d.extra[3].value, "≈ 1 032", "armor")
    eq(d.extra[3].share, "88%", "its share")
    eq(d.extra[4].label, "Blocked by Shield", "label 4"); eq(d.extra[4].value, "120", "shield")
    eq(d.rows[1].total, "28", "the row counts HP removed, the extra the full blow")

    -- a character who only took damage has just his armor
    d = View.details(snapshot({ stats(CASCA, { armor_before = 100, armor_after = 50, armor_saved = 40 }) }), CASCA.key, ctx("ru"))
    eq(#d.rows, 0, "no skills"); eq(#d.extra, 1, "armor only")
    eq(d.extra[1].label, i18n.t("details_armor_saved"), "Russian label")
    eq(d.extra[1].value .. " | " .. d.extra[1].share, "≈ 40 | 50%", "value and share")
end)

test("details of an enemy and of a missing character", function()
    local g = goblin(1)
    local snap = snapshot({ stats(g, { dealt = 10, dealt_full = 10, hits = 1,
        skills = { atk = { ref = { attack = "atk" }, hits = 1, total = 10, max = 10 } } }) })
    local d = View.details(snap, g.key, ctx("en"))
    eq(d.name, "Гоблин", "an enemy is named through the lookup")
    eq(d.rows[1].label, "Skill (atk)", "skill")
    eq(View.details(snap, "no-such-key", ctx("en")), nil, "unknown key gives no model")
    local other = View.details(snapshot({ stats({ key = "other", name = "other", kind = "other" }) }), "other", ctx("ru"))
    eq(other.name, i18n.t("other"), "the pseudo-actor is called Other")
end)

test("the models do not modify the snapshot", function()
    local snap = party_snap({ stats(GUARD, { dealt = 908, hits = 4 }) })
    local g = goblin(1)
    snap.actors[GUTS.key].taken_from[g.key] = 10
    snap.actors[g.key] = stats(g)
    snap.enemies[g.key] = foe(g)
    local function dump(t, out)
        local keys = {}
        for k in pairs(t) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            local v = t[k]
            out[#out + 1] = tostring(k) .. "="
            if type(v) == "table" then out[#out + 1] = "{"; dump(v, out); out[#out + 1] = "}" else out[#out + 1] = tostring(v) end
        end
        return out
    end
    local before = table.concat(dump(snap, {}), ";")
    View.live(snap, 100, ctx()); View.summary(snap, ctx()); View.details(snap, GUTS.key, ctx())
    View.live(snap, 100, ctx(), { allies = false, other = false, taken = false })
    View.summary(snap, ctx(), { allies = false, other = false, damage = false })
    eq(table.concat(dump(snap, {}), ";"), before, "snapshot is untouched")
end)

test("skill_groups merges charge levels and sums the extra counters", function()
    -- skill entries as the ledger keeps them (ledger.lua: Foe.by[...].skills), and one without the extra counters
    local skills = {
        ["CSLv2_09_魔人斬り_溜_2"] = { ref = { attack = "CSLv2_09_魔人斬り_溜_2_極" }, hits = 2, total = 600, max = 400,
            before = 500, after = 600, types = { Slash = 600 } },
        ["CSLv2_09_魔人斬り_溜_1"] = { ref = { attack = "CSLv2_09_魔人斬り_溜_1" }, hits = 1, total = 100, max = 100,
            before = 100, after = 100, types = { Slash = 80, Fire = 20 } },
        ["CS_06_抉り抜き_1_押"] = { ref = { id = "Job04_HollowOut", attack = "CS_06_抉り抜き_1_押" }, hits = 1,
            total = 500, max = 500, before = 400, after = 500, types = { Slash = 500 } },
        ["CS_06_抉り抜き_2_押_slow"] = { ref = { attack = "CS_06_抉り抜き_2_押_slow" }, hits = 1, total = 300, max = 300,
            before = 300, after = 300, types = { Slash = 250, Shoot = 50 } },
        ["N_軽"] = { ref = { attack = "N_軽", normal = true }, hits = 3, total = 90, max = 30 },
    }
    local groups = View.skill_groups(skills, ctx("en"))
    eq(#groups, 3, "the charge levels, the skill with its late hit, normal attacks")
    local g = groups[1]
    eq(g.key, "Job04_HollowOut", "the biggest first"); eq(g.ref.id, "Job04_HollowOut", "named by the id row")
    eq(g.hits, 2, "the core row joined"); eq(g.value, 800, "value"); eq(g.max, 500, "max")
    eq(g.before, 700, "before summed"); eq(g.after, 800, "after summed")
    eq(g.types.Slash, 750, "types summed"); eq(g.types.Shoot, 50, "a type of the joined row")
    g = groups[2]
    eq(g.key, "魔人斬り", "charge levels by their core"); eq(g.hits, 3, "hits"); eq(g.value, 700, "value")
    eq(g.max, 400, "max"); eq(g.perfect, 2, "perfect"); eq(g.before, 600, "before"); eq(g.after, 700, "after")
    eq(g.types.Slash, 680, "slash"); eq(g.types.Fire, 20, "fire")
    eq(g.ref.attack, "CSLv2_09_魔人斬り_溜_2_極", "the biggest part names the row")
    g = groups[3]
    eq(g.key, "normal", "normal attacks"); eq(g.hits, 3, "hits"); eq(g.value, 90, "value")
    eq(g.before, 0, "no before"); eq(g.after, 0, "no after"); eq(next(g.types), nil, "no types")
    for _, group in ipairs(groups) do
        eq(group.best, nil, "no working fields: best"); eq(group.cores, nil, "cores"); eq(group.raw, nil, "raw")
    end
end)

test("actor_name: an ally by the game's name of now, the Arisen and the pawns by their own", function()
    local c = ctx("en")
    local asked = {}
    c.names = Names.new({ character = function(id)
        asked[#asked + 1] = id
        return id == 659 and "Guard" or nil
    end })
    local function name(kind, met, base_id, chara_id)
        return View.actor_name({ key = "a1", kind = kind, name = met, base_id = base_id, chara_id = chara_id }, c)
    end
    eq(name("ally", "Стражник", "ch300659_00", 659), "Guard", "an ally")
    eq(name("other", "Стражник", "ch300659_00", 659), "Guard", "and somebody who only stands there")
    eq(name("ally", "Фульвио", "ch300700_00", 700), "Фульвио", "one the game does not name now, as he was met")
    eq(name("ally", "Стражник", "ch300659_00", nil), "Стражник", "without an id")
    eq(#asked, 3, "the game was asked for these")
    eq(name("player", "Guts", "ch000000_00", 1), "Guts", "the Arisen")
    eq(name("pawn", "Casca", "ch100000_00", 2), "Casca", "a pawn")
    eq(name("other", "Yves", "ch111002_00", 3), "Yves", "a pawn who left")
    eq(name("ally", "Olivia", "ch111003_00", 4), "Olivia", "somebody else's pawn")
    eq(#asked, 3, "and for nobody else")
end)

test("actor_name: Other, enemies by their kind, everyone else by name", function()
    local c = ctx("ru")
    eq(View.actor_name(OTHER, c), i18n.t("other"), "Other")
    eq(View.actor_name(ENV, c), "Падения и среда", "the enemies' own damage")
    eq(View.actor_name(CHIMERA, c), "Химера", "an enemy")
    eq(View.actor_name(GUTS, c), "Guts", "a party member")
end)

T.finish()
