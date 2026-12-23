package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The example the meter shows while it is moved without a fight (example_fight.lua).
local T = require("testlib")
local test, eq = T.test, T.eq
local i18n = require("DD2DamageMeter/i18n")
local ExampleFight = require("DD2DamageMeter/example_fight")

local PARTY = {
    { key = "a1", kind = "player", name = "Guts", job = 9, order = 0 },
    { key = "a2", kind = "pawn", name = "Torinald", job = 4, order = 1 },
    { key = "a3", kind = "pawn", name = "Yves", order = 2 },
    { key = "a4", kind = "pawn", name = "Casca", job = 1, order = 3 },
}

local function model(party, show) return ExampleFight.model(party, show, { i18n = i18n }) end

local function names(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = (r.name or r.label) .. " " .. r.value end
    return table.concat(out, ", ")
end

test("the player and his pawns by their names and vocations, with numbers in every block", function()
    i18n.set("en")
    local m = model(PARTY)
    eq(m.header.title, "Example", "its title says what it is")
    eq(names(m.damage.rows), "Guts 12 480, Torinald 8 604, Yves 5 310, Casca 2 950, Ally 1 420, "
        .. "Falls and environment 380", "four of the party, best first, then the grey rows")
    eq(m.damage.rows[1].job, 9, "a vocation"); eq(m.damage.rows[3].job, nil, "one the game does not tell stays unknown")
    eq(m.damage.rows[1].fill, 1, "a full bar"); eq(m.damage.rows[4].fill < 0.3, true, "a short one")
    eq(names(m.taken.rows), "Enemy → Torinald 840", "the damage to the party")
    eq(names(m.heal.rows), "Yves 610", "the healing")
    eq(m.header.hp_text, "28 856 / 60 000", "what is left of the enemy"); eq(m.header.time, "1:24", "its time")
end)

test("whoever is not there is the Arisen or a pawn, in both languages: always four", function()
    for lang, want in pairs({ en = { "Arisen", "Pawn", "Example" }, ru = { "Восставший", "Пешка", "Пример" } }) do
        i18n.set(lang)
        local m = model({})
        eq(m.header.title, want[3], lang)
        for i = 1, 4 do
            eq(m.damage.rows[i].name, i == 1 and want[1] or want[2], lang .. " " .. i)
            eq(m.damage.rows[i].job ~= nil, true, "with a vocation for its crest and colour")
        end
        eq(m.damage.rows[2].key ~= m.damage.rows[3].key, true, "three pawns, not one")
        m = model({ PARTY[1], PARTY[2] })
        eq(m.damage.rows[2].name .. " " .. m.damage.rows[3].name, "Torinald " .. want[2], "one pawn: his name")
        -- a party read while the player was gone has a pawn first
        eq(model({ PARTY[2] }).damage.rows[1].name, want[1], "a pawn is not the player")
    end
    i18n.set("en")
end)

test("only the blocks and rows that are switched on", function()
    local m = model(PARTY, { damage = true, taken = false, heal = false, allies = false, other = false })
    eq(m.taken, nil, "no damage to the party"); eq(m.heal, nil, "no healing")
    eq(#m.damage.rows, 4, "no ally and nothing else")
    m = model(PARTY, { damage = false, taken = true, heal = true, allies = false, other = false })
    eq(m.damage == nil or #m.damage.rows == 0, true, "no damage"); eq(#m.heal.rows, 1, "the healing")
end)

test("the party is only read", function()
    local before = {}
    for i, a in ipairs(PARTY) do
        before[i] = {}
        for k, v in pairs(a) do before[i][k] = v end
    end
    model(PARTY)
    for i, a in ipairs(PARTY) do
        for k, v in pairs(a) do eq(before[i][k], v, i .. " " .. k) end
    end
end)

T.finish()
