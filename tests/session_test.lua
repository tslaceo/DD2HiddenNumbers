package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Fight = require("DD2DamageMeter/fight")
local Session = require("DD2DamageMeter/session")
local F = require("journal_fixture")

-- Actors are made anew for each fight, at other addresses, as the game makes them.
local made = 0
local function actor(name, kind, o)
    made = made + 1
    local a = { key = "a" .. made, name = name, kind = kind, base_id = "ch100000_00", max_hp = 2000 }
    for k, v in pairs(o or {}) do a[k] = v end
    return a
end
local function guts(job) return actor("Guts", "player", { job = job or 5 }) end
local function pawn(name, job) return actor(name, "pawn", { job = job, order = 1 }) end
local function foe(id, hp)
    return actor("x", "enemy", { chara_id = id, base_id = "ch" .. id, max_hp = hp or 100000 })
end

-- One finished fight of `seconds`: blows = { { attacker, victim, damage[, Hit fields] } }, boss = the enemy under the
-- game's boss bar.
local function fight(seconds, blows, o)
    o = o or {}
    local f, left = Fight.new(0), {}
    for i, b in ipairs(blows) do
        local hp = left[b[2]] or b[2].max_hp
        left[b[2]] = hp - b[3]
        F.hit(f, i * 0.001, b[1], b[2], hp, hp - b[3], b[4] or { skill = F.NORMAL })
    end
    for _, h in ipairs(o.heals or {}) do f:add_heal(h) end
    for _, e in ipairs(o.bosses or {}) do f:note_boss(e.key, e.max_hp) end
    f:finish(seconds, "win")
    return f:snapshot(seconds, true)
end

local function session_of(...)
    local s = Session.new()
    for _, snap in ipairs({ ... }) do s:keep(snap) end
    return s
end

test("no fight: no total", function()
    eq(Session.new():total(), nil, "nil")
end)

test("a short and a long fight: all the damage over all the time, not the mean of the two", function()
    -- 1 000 in 10 s (100 a second) and 90 000 in 100 s (900 a second): the mean of the two would be 500
    local short = fight(10, { { guts(), foe(1), 600 }, { pawn("Alex", 1), foe(1), 400 } })
    local long = fight(100, { { guts(), foe(2), 60000 }, { pawn("Alex", 1), foe(2), 30000 } })
    local all = session_of(short, long):total()
    eq(all.session.fights, 2, "two fights")
    eq(all.session.time, 110, "110 s"); eq(all.duration, 110, "the length of the sum")
    eq(all.session.dealt, 91000, "the party's damage")
    near(all.session.dealt / all.session.time, 827.2727, 1e-3, "a second")
    local g = all.actors["player:Guts:5"]
    eq(g.dealt, 60600, "Guts, both fights in one row"); eq(g.session.time, 110, "his time")
    eq(g.session.party, 91000, "the party's damage in his fights"); eq(g.hits, 2, "his hits")
    eq(all.actors["pawn:Alex:1"].dealt, 30400, "Alex")
    eq(next(all.enemies), nil, "no enemies of their own")
end)

test("a pawn there for some fights only: his own time, his share of the damage of those", function()
    local s = session_of(fight(10, { { guts(), foe(1), 1000 }, { pawn("Alex", 1), foe(1), 1000 } }),
        fight(30, { { guts(), foe(1), 5000 }, { pawn("Casca", 3), foe(1), 1000 } }))
    local a = s:total().actors
    eq(a["pawn:Alex:1"].session.time, 10, "Alex: the first"); eq(a["pawn:Alex:1"].session.party, 2000, "its damage")
    eq(a["pawn:Casca:3"].session.time, 30, "Casca: the second"); eq(a["pawn:Casca:3"].session.party, 6000, "its damage")
    eq(a["player:Guts:5"].session.time, 40, "Guts: both"); eq(a["player:Guts:5"].session.party, 8000, "all of it")
end)

test("a fight a member of the party neither did nor took anything in is his too", function()
    local alex, s = pawn("Alex", 1), Session.new()
    s:keep(fight(10, { { guts(), foe(1), 1000 }, { alex, foe(1), 500 } }), nil, { alex })
    s:keep(fight(5, { { guts(), foe(1), 300 } }), nil, { pawn("Alex", 1), pawn("Casca", 3) })
    local a = s:total().actors
    eq(a["pawn:Alex:1"].session.time, 15, "both, each once"); eq(a["pawn:Alex:1"].session.party, 1800, "their damage")
    eq(a["pawn:Alex:1"].dealt, 500, "his damage as it was")
    eq(a["pawn:Casca:3"].session.time, 5, "one who only stood by"); eq(a["pawn:Casca:3"].session.rest.time, 5, "there")
end)

test("one who only stood by and then changed his vocation keeps the time of the fight before under the old one",
    function()
    local alex, s = pawn("Alex", 1), Session.new()
    s:keep(fight(10, { { guts(), foe(1), 1000 } }), nil, { alex })
    alex.job = 4 -- his Actor changes with the game
    eq(s:total().actors["pawn:Alex:1"].session.time, 10, "at once")
    s:keep(fight(3, { { guts(), foe(1), 300 } }), nil, { alex })
    local a = s:total().actors
    eq(a["pawn:Alex:1"].session.time, 10, "the fight before"); eq(a["pawn:Alex:4"].session.time, 3, "the next")
end)

test("a new vocation is a row of its own, with its own time", function()
    local s = session_of(fight(10, { { guts(5), foe(1), 1000 } }), fight(20, { { guts(10), foe(1), 4000 } }),
        fight(5, { { guts(5), foe(1), 200 } }))
    local a = s:total().actors
    eq(a["player:Guts:5"].session.time, 15, "the first and the third")
    eq(a["player:Guts:5"].dealt, 1200, "their damage")
    eq(a["player:Guts:10"].session.time, 20, "the second"); eq(a["player:Guts:10"].dealt, 4000, "its damage")
    eq(a["player:Guts:10"].session.party, 4000, "the party's damage in it alone")
end)

test("a hired pawn the game shows under two names is one row, under the name shown last", function()
    local function torinald(shown) return actor(shown, "pawn", { pawn_name = "Torinald", job = 1, order = 1 }) end
    local s = Session.new()
    for i, shown in ipairs({ "Godwin", "Torinald", "Godwin" }) do
        local p, ogre = torinald(shown), foe(1)
        s:keep(fight(10 * i, { { guts(), ogre, 1000 }, { p, ogre, 100 * i }, { ogre, p, 7 } }), nil, { p })
        eq(s:total().actors["pawn:Torinald:1"].actor.name, shown, "the name shown in fight " .. i)
    end
    s:keep(fight(5, { { guts(), foe(1), 50 } }), nil, { torinald("Torinald") })
    local all, rows = s:total(), 0
    for id in pairs(all.actors) do
        if id:find("^pawn:") then rows = rows + 1 end
    end
    eq(rows, 1, "one row")
    local r = all.actors["pawn:Torinald:1"]
    eq(r.session.time, 65, "the time of all four, the one he only stood by in too"); eq(r.dealt, 600, "his damage")
    eq(r.taken, 21, "what he took"); eq(r.session.party, 3650, "the party's damage in his fights")
    -- a fight in which the constant name could not be read, under the name that is the same
    s:keep(fight(1, { { actor("Torinald", "pawn", { job = 1 }), foe(1), 5 } }))
    eq(s:total().actors["pawn:Torinald:1"].dealt, 605, "his too")
end)

test("a pawn of the player's name and vocation is not the player; two pawns alike are one row, one time", function()
    local s = session_of(fight(10, { { guts(), foe(1), 1000 }, { pawn("Guts", 5), foe(1), 10 },
        { pawn("Guts", 5), foe(1), 20 } }))
    local a = s:total().actors
    eq(a["player:Guts:5"].dealt, 1000, "the player"); eq(a["pawn:Guts:5"].dealt, 30, "the two pawns")
    eq(a["pawn:Guts:5"].session.time, 10, "one fight")
end)

test("a fight that goes on takes its own place, and the ones after it are added", function()
    local s = Session.new()
    s:keep(fight(10, { { guts(), foe(1), 100 } }))
    local first = fight(20, { { guts(), foe(1), 200 } })
    s:keep(first)
    eq(s:total().session.dealt, 300, "two fights")
    local longer = fight(50, { { guts(), foe(1), 700 } })
    s:keep(longer, first)
    eq(s:total().session.fights, 2, "still two"); eq(s:total().session.dealt, 800, "the longer one instead")
    eq(s:total().session.time, 60, "and its time")
    s:keep(fight(5, { { guts(), foe(1), 1 } }))
    eq(s:total().session.fights, 3, "a third"); eq(s:total().session.dealt, 801, "added")
    -- one that goes on although this session never had it is a fight like any other
    s:keep(fight(5, { { guts(), foe(1), 2 } }), fight(1, { { guts(), foe(1), 1 } }))
    eq(s:total().session.fights, 4, "a fourth")
end)

test("has: the newest fight by its snapshot, no other and none after a start over", function()
    local s, a, b = Session.new(), fight(10, { { guts(), foe(1), 1 } }), fight(10, { { guts(), foe(1), 1 } })
    eq(s:has(nil), false, "nothing in nothing"); eq(s:has(a), false, "not kept")
    s:keep(a)
    eq(s:has(a), true, "the newest"); eq(s:has(b), false, "another"); eq(s:has(nil), false, "none")
    s:keep(b)
    eq(s:has(a), false, "not the newest any more")
    s:clear()
    eq(s:has(b), false, "started over")
end)

test("the sum keeps nothing of the fights and changes nothing in them; asked twice it is the same table", function()
    local snap = fight(10, { { guts(), foe(1), 100 } })
    local s = session_of(snap, snap, snap)
    local one = s:total()
    eq(s:total(), one, "not built again"); eq(one.session.dealt, 300, "three times")
    s:keep(snap)
    eq(s:total().session.dealt, 400, "built again after a fight"); eq(one.session.dealt, 300, "the old one stays")
    for _, stats in pairs(snap.actors) do eq(stats.session, nil, "the snapshot as it was") end
end)

test("over a hundred fights: all of them count", function()
    local s = Session.new()
    for _ = 1, 130 do s:keep(fight(2, { { guts(), foe(1), 10 } })) end
    eq(s:total().session.fights, 130, "130 fights"); eq(s:total().actors["player:Guts:5"].dealt, 1300, "their damage")
end)

test("a fight without length counts for a second, as in its own damage a second", function()
    local all = session_of(fight(0, { { guts(), foe(1), 3000 } }), fight(0, { { guts(), foe(1), 1000 } })):total()
    eq(all.session.time, 2, "two seconds")
    eq(all.session.dealt / all.session.time, 2000, "between the two fights' own")
end)

-- Bosses --------------------------------------------------------------------------------------------

test("fights with a boss and the rest: the time and the damage of each apart, for everybody and in all", function()
    local dragon, goblin = foe(7, 500000), foe(1)
    local s = session_of(
        fight(100, { { guts(), dragon, 50000 }, { pawn("Alex", 1), dragon, 10000 } }, { bosses = { dragon } }),
        fight(10, { { guts(), goblin, 2000 } }))
    local all = s:total()
    local boss, rest = all.session.boss, all.session.rest
    eq(boss.fights .. " " .. boss.time .. " " .. boss.dealt, "1 100 60000", "with a boss")
    eq(rest.fights .. " " .. rest.time .. " " .. rest.dealt, "1 10 2000", "the rest")
    local g, alex = all.actors["player:Guts:5"].session, all.actors["pawn:Alex:1"].session
    eq(g.boss.time .. " " .. g.boss.dealt .. " " .. g.rest.time .. " " .. g.rest.dealt, "100 50000 10 2000", "Guts")
    eq(alex.boss.time .. " " .. alex.boss.dealt .. " " .. alex.rest.time .. " " .. alex.rest.dealt, "100 10000 0 0",
        "Alex, not there for the rest")
end)

test("no boss: nothing on that side and no bosses; only bosses: nothing on the other", function()
    local all = session_of(fight(10, { { guts(), foe(1), 10 } })):total()
    eq(all.session.boss.time, 0, "no time with a boss"); eq(next(all.session.bosses), nil, "no bosses")
    local dragon = foe(7)
    all = session_of(fight(10, { { guts(), dragon, 10 } }, { bosses = { dragon } })):total()
    eq(all.session.rest.fights, 0, "nothing else"); eq(all.session.rest.time, 0, "nor its time")
end)

test("bosses by kind; a fight with two goes to the one with more health", function()
    local s = Session.new()
    for i = 1, 3 do
        local ogre = foe(5, 90000 + i)
        s:keep(fight(10 * i, { { guts(), ogre, 1000 } }, { bosses = { ogre } }))
    end
    local ogre, dragon = foe(5, 90000), foe(7, 500000)
    s:keep(fight(100, { { guts(), ogre, 30000 }, { guts(), dragon, 400 } }, { bosses = { ogre, dragon } }))
    local b = s:total().session.bosses
    eq(b.c5.fights .. " " .. b.c5.time .. " " .. b.c5.dealt, "3 60 3000", "three ogres")
    eq(b.c7.fights .. " " .. b.c7.time .. " " .. b.c7.dealt, "1 100 30400", "the dragon, with all of that fight")
    eq(b.c7.actor.base_id, "ch7", "whom to name")
    eq(s:total().session.boss.fights, 4, "four fights with a boss")
end)

-- What the tabs read --------------------------------------------------------------------------------

test("skills: hits, sum and best over the fights, named by the fight with the most hits of it", function()
    local function blow(attack, id) return { skill = { attack = attack, id = id } } end
    local g1, e1, g2, e2 = guts(), foe(1), guts(), foe(1)
    local s = session_of(fight(10, { { g1, e1, 100, blow("cut") }, { g1, e1, 300, blow("cut") } }),
        fight(10, { { g2, e2, 200, blow("cut", "Job05_Cut") } }), fight(10, { { g2, e2, 50, blow("push") } }))
    local sk = s:total().actors["player:Guts:5"].skills
    eq(sk.cut.hits .. " " .. sk.cut.total .. " " .. sk.cut.max, "3 600 300", "one skill of two fights")
    eq(sk.cut.ref.id, "Job05_Cut", "a hit that names the skill before one that does not")
    eq(sk.push.total, 50, "another")
end)

test("what took health is by kind, how many of them counted; his own damage and Other stay by their names", function()
    local g1, g2, one, two, wolf = guts(), guts(), foe(1), foe(1), foe(2)
    local s = session_of(
        fight(10, { { g1, one, 10 }, { one, g1, 100 }, { two, g1, 50 }, { wolf, g1, 7 } }),
        fight(10, { { g2, one, 10 }, { one, g2, 30 }, { nil, g2, 5, { own = "blood_pact", skill = {} } },
            { nil, g2, 3, { status = "Burn", skill = { status = "Burn" } } } }))
    local r = s:total().actors["player:Guts:5"]
    eq(r.taken, 195, "all he took")
    eq(r.taken_from.c1, 180, "the first kind"); eq(r.taken_by.c1, 3, "two in one fight, one in the other")
    eq(r.taken_from.c2, 7, "the second kind"); eq(r.taken_from["self:blood_pact"], 5, "his own")
    eq(r.taken_from.other, 3, "nobody's")
    local e = s:total().actors.c1
    eq(e.actor.kind .. " " .. e.actor.base_id .. " " .. e.actor.key, "enemy ch1 c1", "the kind, to name it by")
end)

test("heals by who healed whom with what, over the fights; an ally by name", function()
    local function heal(target, healer, amount, source)
        return { t = 1, target = target, healer = healer, amount = amount, effective = amount, source = source }
    end
    local skill, tonic = { kind = "skill", name = "x" }, { kind = "item", item_id = 38 }
    local function one(amount)
        local g, casca, leo = guts(), pawn("Casca", 3), actor("Leo", "ally")
        return fight(10, { { g, foe(1), 10 }, { casca, foe(1), 10 } }, { heals = { heal(g, casca, amount, skill),
            heal(g, g, 1, tonic), heal(g, leo, 2, skill) } })
    end
    local all = session_of(one(100), one(50)):total()
    local h = all.detail.heals
    local g = "player:Guts:5"
    eq(h["pawn:Casca:3"][g]["skill:x"].amount, 150, "Casca's"); eq(h["pawn:Casca:3"][g]["skill:x"].n, 2, "two heals")
    eq(h[g][g]["item:38"].amount, 2, "his own"); eq(h["ally:Leo"][g]["skill:x"].amount, 4, "an ally's")
    eq(all.actors["ally:Leo"].actor.name, "Leo", "who is there to be named")
    eq(all.actors[g].heal_received, 156, "all")
end)

-- Starting over -------------------------------------------------------------------------------------

test("starting over empties it, and the next fight is the first", function()
    local s = session_of(fight(10, { { guts(), foe(1), 100 } }), fight(10, { { guts(), foe(1), 100 } }))
    s:clear()
    eq(s:total(), nil, "nothing")
    s:keep(fight(5, { { guts(), foe(1), 7 } }))
    eq(s:total().session.fights, 1, "one fight"); eq(s:total().session.dealt, 7, "its damage alone")
end)

test("the fight before the start over does not come back with its real end, only when it goes on", function()
    local s = Session.new()
    local function same(seconds) return fight(seconds, { { guts(), foe(1), 100 } }) end
    local early = same(10)
    s:keep(early)
    s:clear()
    local final = same(10)
    s:keep(final, early)
    eq(s:total(), nil, "its real end, as long as it was")
    s:clear()
    s:keep(same(60), final)
    eq(s:total().session.time, 60, "it went on: it is there, whole")
end)

T.finish()
