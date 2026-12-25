package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local WeaknessRows = require("DD2DamageMeter/weakness_rows")
local HistoryFile = require("DD2DamageMeter/history_file")
local History = require("DD2DamageMeter/history")
local F = require("journal_fixture")
local json_decode = require("json_decode")

local COLUMNS = WeaknessRows.COLUMNS

-- A part: "head", "body" or "other", a "*" after it for the weak flag, a "^" for ShootOnRankUp; its eight values.
local function part(what, ...)
    local mult = {}
    for i, v in ipairs({ ... }) do mult[COLUMNS[i]] = v end
    return { part = what:match("^%a+"), weak = what:find("*", 1, true) ~= nil,
        shot_up = what:find("^", 1, true) ~= nil, mult = mult }
end

-- The Table of a state as EnemyTable.learn makes it, the first part its body.
local function state(name, parts)
    local t = { state = name, body = parts[1].mult, weak = {}, all = parts }
    for i, p in ipairs(parts) do
        p.no = i - 1
        if p.weak then t.weak[#t.weak + 1] = { no = p.no, part = p.part, mult = p.mult } end
    end
    return t
end

local function kind(parts, others)
    local t = state("Normal", parts)
    t.others = others or {}
    return t
end

-- "*head Serious 1.5 1.5 ..." a row, one under another.
local function told(rows)
    if rows == nil then return "nothing" end
    local out = {}
    for i, r in ipairs(rows) do
        local cells = {}
        for c, v in ipairs(r.mult) do cells[c] = string.format("%g", v) end
        out[i] = (r.weak and "*" or "") .. r.place .. (r.state and " " .. r.state or "") .. ": "
            .. table.concat(cells, " ")
    end
    return table.concat(out, "\n")
end

local function says(tbl, ...) eq(told(WeaknessRows.of(tbl)), table.concat({ ... }, "\n")) end

-- The tables below are the game's, their parts of no matter here left out.

test("the weak point, the body, and the weak point of a phase that takes more", function()
    says(kind({ part("other", 1, 1, 0.8, 1, 1, 1, 1, 1), part("head*", 1.2, 1.2, 1, 1, 1, 1, 1, 1) },
        { state("Serious", { part("other", 1, 1, 0.8, 1, 1, 1, 1, 1),
            part("head*", 1.5, 1.5, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2) }) }),
        "*head: 1.2 1.2 1 1 1 1 1 1", "body: 1 1 0.8 1 1 1 1 1", "*head Serious: 1.5 1.5 1.2 1.2 1.2 1.2 1.2 1.2")
end)

test("of several weak parts the best of each type, named after the one a sword does the most to", function()
    -- the Cyclops: its head, and a spot on its back
    local cyclops = kind({ part("other", 0.8, 1.5, 0.5, 0.4, 0.4, 0.8, 0.4, 0.4),
        part("head*", 2, 2, 2, 1.2, 1.2, 1.5, 1.2, 1.2), part("other*", 2, 1.5, 1, 1, 1, 1, 1, 1),
        part("other", 0.2, 0.2, 0.2, 0.2, 0.2, 0.5, 0.2, 0.2), part("other", 0.4, 0.4, 0.4, 0.3, 0.3, 0.7, 0.3, 0.3) },
        { state("Angry", { part("other", 0.6, 1, 0.3, 0.2, 0.2, 0.6, 0.6, 0.2),
            part("head*", 1.25, 1.25, 1.25, 0.75, 0.75, 1.5, 1.25, 1.25), part("other*", 2, 1.5, 1, 1, 1, 1, 1, 1) }) })
    says(cyclops, "*head: 2 2 2 1.2 1.2 1.5 1.2 1.2", "body: 0.8 1.5 0.5 0.4 0.4 0.8 0.4 0.4",
        "hard: 0.2 0.2 0.2 0.2 0.2 0.5 0.2 0.2", "*spot Angry: 2 1.5 1.25 1 1 1.5 1.25 1.25",
        "body Angry: 0.6 1 0.3 0.2 0.2 0.6 0.6 0.2")
end)

test("a heart that is open for a while", function()
    says(kind({ part("other", 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2),
        part("other", 0.75, 0.75, 0.75, 0.75, 0.75, 0.75, 0.75, 0.75) },
        { state("HeartExposure", { part("other", 1, 1, 0.75, 1, 1, 1, 1.5, 1),
            part("other*", 5, 5, 3, 3, 3, 3, 5, 3) }) }),
        "body: 1.2 1.2 1.2 1.2 1.2 1.2 1.2 1.2",
        "hard: 0.75 0.75 0.75 0.75 0.75 0.75 0.75 0.75", "*heart HeartExposure: 5 5 3 3 3 3 5 3",
        "body HeartExposure: 1 1 0.75 1 1 1 1.5 1")
end)

test("without a weak part the head, when it takes something else than the body", function()
    says(kind({ part("body", 0.75, 0.75, 0.75, 1.2, 1.2, 1.2, 1.2, 1.2),
        part("head", 0.75, 0.75, 1, 1.2, 1.2, 1.2, 1.2, 1.2) }),
        "head: 0.75 0.75 1 1.2 1.2 1.2 1.2 1.2", "body: 0.75 0.75 0.75 1.2 1.2 1.2 1.2 1.2")
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head", 1, 1, 1, 1, 1, 1, 1, 1) }), "body: 1 1 1 1 1 1 1 1")
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 1, 1, 1, 1, 1, 1, 1, 1) }), "body: 1 1 1 1 1 1 1 1")
    -- a head that is the toughest part of it is there once
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head", 0.5, 1, 1, 1, 1, 1, 1, 1) }),
        "head: 0.5 1 1 1 1 1 1 1", "body: 1 1 1 1 1 1 1 1")
end)

test("the toughest part: whole, worse than the body in something and better in nothing", function()
    local body = part("body", 1, 1, 1, 1, 1, 1, 1, 1)
    local BODY = "body: 1 1 1 1 1 1 1 1"
    says(kind({ body, part("other", 0.8, 1, 1, 1, 1, 1, 1, 1) }), BODY, "hard: 0.8 1 1 1 1 1 1 1")
    says(kind({ body, part("other", 0.85, 0.85, 0.85, 0.85, 0.85, 0.85, 0.85, 0.85) }), BODY)
    says(kind({ body, part("other", 0.1, 1, 1, 1, 1, 1, 1, 1.1) }), BODY)
    says(kind({ body, part("other*", 1, 1, 1, 1, 1, 1, 1, 0.1) }), "*spot: 1 1 1 1 1 1 1 0.1", BODY)
    says(kind({ body, part("other", 0, 0, 0, 0, 0, 0, 0, 0), part("other", 0.5, 1, 1, 1, 1, 1, 1, 1),
        part("other", 1, 0.6, 0.6, 1, 1, 1, 1, 1) }), BODY, "hard: 1 0.6 0.6 1 1 1 1 1")
end)

test("an arrow in a part flagged ShootOnRankUp does what it does to the body, up to ×1", function()
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head^", 1, 1, 1.2, 1, 1, 1, 1, 1) }),
        "body: 1 1 1 1 1 1 1 1")
    says(kind({ part("body", 1, 1, 0.8, 1, 1, 1, 1, 1), part("head*^", 1, 1, 1.2, 1, 1, 1, 1, 1) }),
        "*head: 1 1 1 1 1 1 1 1", "body: 1 1 0.8 1 1 1 1 1")
    says(kind({ part("body", 1, 1, 1.2, 1, 1, 1, 1, 1), part("head*^", 2, 2, 1.5, 1, 1, 1, 1, 1) }),
        "*head: 2 2 1.2 1 1 1 1 1", "body: 1 1 1.2 1 1 1 1 1")
    says(kind({ part("body", 1, 1, 0.8, 1, 1, 1, 1, 1), part("head*", 1, 1, 1.2, 1, 1, 1, 1, 1) }),
        "*head: 1 1 1.2 1 1 1 1 1", "body: 1 1 0.8 1 1 1 1 1")
end)

test("another state: only what is clearly other than usual, only one with a name", function()
    local function usual() return part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 2, 2, 2, 2, 2, 2, 2, 2) end
    local HEAD, BODY = "*head: 2 2 2 2 2 2 2 2", "body: 1 1 1 1 1 1 1 1"
    local function with(name, ...) return kind({ usual() }, { state(name, { ... }) }) end
    says(with("Angry", usual()), HEAD, BODY)
    says(with("Angry", part("body", 1.1, 0.9, 1, 1, 1, 1, 1, 1), part("head*", 2, 2, 2, 2, 2, 1.9, 2, 2)), HEAD, BODY)
    says(with("Angry", part("body", 1, 0.8, 1, 1, 1, 1, 1, 1), part("head*", 2, 2, 2, 2, 2, 2, 2, 2)), HEAD, BODY,
        "body Angry: 1 0.8 1 1 1 1 1 1")
    says(with("Angry", part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 3, 2, 2, 2, 2, 2, 2, 2)), HEAD, BODY,
        "*head Angry: 3 2 2 2 2 2 2 2")
    says(with("tosshin", part("body", 9, 9, 9, 9, 9, 9, 9, 9)), HEAD, BODY)
    -- its toughest part has no row
    says(with("Angry", part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 2, 2, 2, 2, 2, 2, 2, 2),
        part("other", 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1)), HEAD, BODY)
    -- a weak point there is only then is told against the body
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1) }, { state("Injured", { part("body", 1, 1, 1, 1, 1, 1, 1, 1),
        part("other*", 1.5, 1, 1, 1, 1, 1, 1, 1) }) }), BODY, "*spot Injured: 1.5 1 1 1 1 1 1 1")
end)

test("five rows at most: the weak points of the states before their bodies, each state's together", function()
    local function of(name, head, body)
        return state(name, { part("body", body, 1, 1, 1, 1, 1, 1, 1), part("head*", head, 2, 2, 2, 2, 2, 2, 2) })
    end
    local parts = { part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 2, 2, 2, 2, 2, 2, 2, 2) }
    says(kind(parts, { of("Angry", 3, 1.5), of("Injured", 4, 1.6) }), "*head: 2 2 2 2 2 2 2 2", "body: 1 1 1 1 1 1 1 1",
        "*head Angry: 3 2 2 2 2 2 2 2", "body Angry: 1.5 1 1 1 1 1 1 1", "*head Injured: 4 2 2 2 2 2 2 2")
    parts[3] = part("other", 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5)
    says(kind(parts, { of("Angry", 3, 1.5), of("Injured", 4, 1.6), of("Rampage", 5, 1) }), "*head: 2 2 2 2 2 2 2 2",
        "body: 1 1 1 1 1 1 1 1", "hard: 0.5 0.5 0.5 0.5 0.5 0.5 0.5 0.5", "*head Angry: 3 2 2 2 2 2 2 2",
        "*head Injured: 4 2 2 2 2 2 2 2")
    eq(#WeaknessRows.of(kind(parts, { of("Angry", 3, 1.5) })), WeaknessRows.MOST)
end)

test("numbers as they are shown; without one of the body's nothing, without one of a part's not that part", function()
    says(kind({ part("body", 0.1 + 0.2, 1, 1, 1, 1, 1, 1, 1 / 3) }), "body: 0.3 1 1 1 1 1 1 0.33")
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1) }), "nothing")
    says(kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1), part("head*", 2, 2), part("other", 0.1) },
        { state("Angry", { part("body", 3, 3) }) }), "body: 1 1 1 1 1 1 1 1")
    eq(WeaknessRows.of(nil), nil, "no table")
end)

-- Kept with a fight ---------------------------------------------------------------------------------

local DEMON = kind({ part("body", 0.6, 0.6, 0.5, 0.7, 0.7, 0.2, 1.2, 0.7),
    part("head*", 0.9, 0.9, 1.1, 0.7, 0.7, 0.2, 1.2, 0.7) })
local DEMON_SAYS = "*head: 0.9 0.9 1.1 0.7 0.7 0.2 1.2 0.7\nbody: 0.6 0.6 0.5 0.7 0.7 0.2 1.2 0.7"
local PLAIN = kind({ part("body", 1, 1, 1, 1, 1, 1, 1, 1) })

local function fight(tables, earlier)
    local _, snap = F.build()
    WeaknessRows.keep(snap, function(id) return tables[id] end, earlier)
    return snap
end

test("each kind of a fight with a table has its rows there, by its kind key, and in history.json", function()
    local _, snap = F.build()
    local asked = {}
    WeaknessRows.keep(snap, function(id)
        asked[id] = (asked[id] or 0) + 1
        return ({ [2300] = DEMON, [2210] = PLAIN })[id]
    end)
    eq(asked[2300], 1, "asked once a kind"); eq(asked[2210], 1, "two lizards, one kind")
    eq(told(WeaknessRows.kept(snap, "c2300")), DEMON_SAYS)
    eq(told(WeaknessRows.kept(snap, "c2210")), "body: 1 1 1 1 1 1 1 1")
    eq(WeaknessRows.kept(snap, "c1"), nil, "a kind that is not there"); eq(WeaknessRows.kept(snap, nil), nil, "none")
    local text = HistoryFile.encode_fight(snap)
    local back = HistoryFile.unpack({ json_decode(text) })[1]
    eq(told(WeaknessRows.kept(back, "c2300")), DEMON_SAYS, "come back")
    snap.detail.weaknesses = nil
    eq(#text - #HistoryFile.encode_fight(snap) < 250, true, "short in the file")
end)

test("a fight that went on keeps what was known of a kind whose table is gone by now", function()
    local earlier = fight({ [2300] = DEMON })
    eq(told(WeaknessRows.kept(fight({}, earlier), "c2300")), DEMON_SAYS, "from before")
    eq(told(WeaknessRows.kept(fight({ [2300] = PLAIN }, earlier), "c2300")), "body: 1 1 1 1 1 1 1 1", "known now")
    earlier.detail = nil
    eq(fight({}, earlier).detail.weaknesses, nil, "an earlier one without a detail")
end)

test("no table, no CharaID, no detail: nothing is kept and nothing breaks", function()
    eq(fight({}).detail.weaknesses, nil, "no table known")
    local _, snap = F.build()
    for _, e in pairs(snap.enemies) do e.actor.chara_id = nil end
    WeaknessRows.keep(snap, function() error("asked") end)
    eq(snap.detail.weaknesses, nil, "no kind to ask for")
    snap.detail = nil
    WeaknessRows.keep(snap, function() return DEMON end)
    eq(snap.detail, nil, "a plain snapshot stays one"); eq(WeaknessRows.kept(snap, "c2300"), nil, "and has none")
end)

test("a damaged history, or one of a newer version: the rows that can be shown", function()
    local snap = fight({ [2300] = DEMON })
    local rows = snap.detail.weaknesses.c2300
    local ONES = { 1, 1, 1, 1, 1, 1, 1, 1 }
    snap.detail.weaknesses.c2300 = { "x", { place = "body" }, { place = "body", mult = { 1, 1 } },
        { place = "body", mult = { 1, 1, 1, 1, 1, 1, 1, "1" } }, { place = "body", mult = { 1, 1, 1, 1, 1, 1, 1, -1 } },
        { place = "body", mult = { 1, 1, 1, 1, 1, 1, 1, 0 / 0 } }, { place = "tail", mult = ONES }, { mult = ONES },
        { place = "body", state = "Asleep", mult = ONES }, rows[2] }
    eq(told(WeaknessRows.kept(snap, "c2300")), "body: 0.6 0.6 0.5 0.7 0.7 0.2 1.2 0.7", "the good one")
    snap.detail.weaknesses.c2300 = { rows[1], rows[1], rows[1], rows[1], rows[1], rows[1], rows[1] }
    eq(#WeaknessRows.kept(snap, "c2300"), 5, "no more than have room")
    for _, bad in ipairs({ "x", 5, {} }) do
        snap.detail.weaknesses.c2300 = bad
        eq(WeaknessRows.kept(snap, "c2300"), nil, "no rows")
    end
    snap.detail.weaknesses = "broken"
    eq(WeaknessRows.kept(snap, "c2300"), nil, "no table")
end)

test("newest: the rows of the newest fight that has this kind", function()
    local history = History.new(10)
    eq(WeaknessRows.newest(history, "c2300"), nil, "no fight")
    history:push(fight({ [2300] = PLAIN, [2210] = PLAIN }))
    history:push(fight({ [2300] = DEMON }))
    history:push(fight({}))
    eq(told(WeaknessRows.newest(history, "c2300")), DEMON_SAYS, "the second newest")
    eq(told(WeaknessRows.newest(history, "c2210")), "body: 1 1 1 1 1 1 1 1", "the oldest")
    eq(WeaknessRows.newest(history, "c1"), nil, "never met")
end)

T.finish()
