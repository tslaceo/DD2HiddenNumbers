package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The example the meter shows while it is moved without a fight, and the numbers of the examples beside the settings
-- (example_fight.lua).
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
    for i, r in ipairs(rows) do out[i] = r.name .. " " .. r.value end
    return table.concat(out, ", ")
end

test("the player and his pawns by their names and vocations, with numbers in every block", function()
    i18n.set("en")
    local m = model(PARTY)
    eq(m.header.title, "Example", "its title says what it is")
    eq(names(m.damage.rows), "Guts 12 480, Torinald 8 604, Yves 5 310, Casca 2 950, Ally 1 420, "
        .. "Falls and Environment 960", "four of the party, best first, then the grey rows")
    eq(m.damage.rows[1].job, 9, "a vocation"); eq(m.damage.rows[3].job, nil, "one the game does not tell stays unknown")
    eq(m.damage.rows[1].fill, 1, "a full bar"); eq(m.damage.rows[4].fill < 0.3, true, "a short one")
    eq(names(m.taken.rows), "Torinald 840", "the damage to the party")
    eq(names(m.heal.rows), "Yves 610", "the healing")
    eq(m.header.hp_text, "28 276 / 60 000", "what is left of the enemy"); eq(m.header.time, "1:24", "its time")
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

-- The largest meter -------------------------------------------------------------------------------------

test("the largest meter: all four in each block, both armors, as many enemies as a summary has", function()
    local View, F = require("DD2DamageMeter/view"), require("journal_fixture")
    for _, lang in ipairs({ "en", "ru" }) do
        i18n.set(lang)
        local live, after = ExampleFight.largest(nil, nil, { i18n = i18n })
        eq(#live.damage.rows, 4, lang .. ": who dealt"); eq(#live.taken.rows, 4, "who was hurt")
        eq(#live.heal.rows, 4, "who healed")
        eq(#after.damage.rows, 4); eq(#after.heal.rows, 4); eq(#after.armor, 2)
        eq(#after.allies.rows, 0, "no ally, no fall, nothing that nobody did")
        eq(#after.enemies, #View.summary(F.crowd(), F.crowd_ctx(lang)).enemies, "a crowd has no more lines")
        for _, block in ipairs({ live.damage, live.taken, live.heal, after.damage, after.heal }) do
            for _, r in ipairs(block.rows) do eq(r.kind == "player" or r.kind == "pawn", true, r.name) end
        end
    end
    i18n.set("en")
end)

test("the largest meter has the blocks that are switched on", function()
    local live, after = ExampleFight.largest({ damage = true, taken = false, heal = false },
        { enemies = false, damage = true, heal = false, armor = false }, { i18n = i18n })
    eq(#live.damage.rows, 4); eq(live.taken, nil); eq(live.heal, nil)
    eq(#after.damage.rows, 4); eq(after.enemies, nil); eq(after.heal, nil); eq(after.armor, nil)
end)

-- The examples beside the settings ---------------------------------------------------------------------

test("the summary of the example has every block, in both languages", function()
    for lang, want in pairs({ en = { "Arisen", "Pawn" }, ru = { "Восставший", "Пешка" } }) do
        i18n.set(lang)
        local m = ExampleFight.summary({}, nil, { i18n = i18n })
        eq(#m.damage.rows, 4, lang .. ": the four of the party")
        eq(m.damage.rows[1].name, want[1]); eq(m.damage.rows[2].name, want[2])
        eq(#m.allies.rows, 2, "an ally and what nobody did"); eq(#m.heal.rows, 1)
        eq(#m.armor, 2, "what the armor took"); eq(#m.enemies, 2, "the enemies, one sort as often as it was there")
        for _, e in ipairs(m.enemies) do eq(e.killed, true, e.name) end
        for _, r in ipairs(m.damage.rows) do eq(r.fill > 0 and r.fill <= 1, true, r.name) end
    end
    i18n.set("en")
end)

test("the fight on the summary goes on from the one on the meter: nobody has less, it ends in a victory", function()
    i18n.set("en")
    local live, after = model({}), ExampleFight.summary({}, nil, { i18n = i18n })
    local function number(s) return tonumber((s:gsub("[^%d]", ""))) end
    for i, r in ipairs(live.damage.rows) do
        if i <= 4 then eq(number(after.damage.rows[i].value) > number(r.value), true, r.name) end
    end
    eq(after.time, live.header.time, "as long as that one")
    eq(after.title, i18n.t("victory"))
end)

test("the switches of the summary's blocks work on it", function()
    local m = ExampleFight.summary({}, { damage = false, heal = false, armor = false, allies = false, other = false,
        enemies = false }, { i18n = i18n })
    eq(m.heal, nil); eq(m.armor, nil); eq(m.enemies, nil); eq(m.damage, nil)
end)

test("the damage numbers are of the kinds the game shows, new ones each time", function()
    local a, b = ExampleFight.hits(), ExampleFight.hits()
    eq(#a, 5); eq(a[1] ~= b[1], true, "whoever draws them writes into them")
    local crit, weak, both, pawn = 0, 0, 0, 0
    for _, n in ipairs(a) do
        eq(n.at[1] > 0 and n.at[1] < 1 and n.at[2] > 0 and n.at[2] < 1, true, "inside of its room")
        eq(n.amount > 0 and n.age > 0, true)
        crit, weak, pawn = crit + (n.crit and 1 or 0), weak + (n.weak and 1 or 0), pawn + (n.kind == "pawn" and 1 or 0)
        both = both + (n.crit and n.weak and 1 or 0)
    end
    eq(crit, 2); eq(weak, 2); eq(both, 1, "one with each mark, one with both"); eq(pawn, 3)
end)

test("the health numbers are possible ones", function()
    for _, b in ipairs({ ExampleFight.BOSS, ExampleFight.ENEMY }) do eq(b.hp > 0 and b.hp < b.full, true) end
    local v = ExampleFight.VITALS
    eq(v.hp < v.hp_max and v.hp_max < v.hp_full, true, "wounded, a part of the maximum lost")
    eq(v.sp <= v.sp_max, true)
    eq(ExampleFight.MEAL.left > 0 and ExampleFight.MEAL.gone > 0 and ExampleFight.MEAL.gone < 1, true)
    -- in the game a silence lasts 60 s and an enchantment 40 s
    for i, want in ipairs({ { "Silence", 60 }, { "EnchantFire", 40 } }) do
        local one = ExampleFight.AILMENTS[i]
        eq(one.sign, want[1]); T.near(one.left / (1 - one.gone), want[2], 1e-9, want[1])
    end
end)

test("the boss has a weak and a strong side, and a status that builds up", function()
    local signs = require("DD2DamageMeter/signs_model").build(ExampleFight.BOSS_TABLE, {}, 0,
        { values = { signs_weak = true, signs_resist = true, signs_status = "one" } })
    eq(table.concat(signs.weak), "Fire"); eq(table.concat(signs.resist), "Ice")
    eq(signs.weak_weapon, "Blow"); eq(signs.resist_weapon, "Slash"); eq(signs.place ~= nil, true, "a weak point")
    local rows = ExampleFight.buildup(7)
    eq(#rows, 2)
    for _, r in ipairs(rows) do eq(r.value > 0 and r.value < r.max and r.at == 7, true, r.name) end
end)

test("every thing with hidden numbers has rows with texts in both languages", function()
    for _, lang in ipairs({ "en", "ru" }) do
        i18n.set(lang)
        for _, what in ipairs({ "augment", "ring", "gear", "food" }) do
            local rows = ExampleFight.hidden(what)
            eq(#rows >= 2, true, lang .. " " .. what .. ": " .. #rows)
        end
        eq(#ExampleFight.camp(lang) >= 3, true, lang .. " camp")
        local skill = ExampleFight.skill(lang)
        eq(#skill.name > 0 and #skill.cost > 0 and #skill.rows >= 1, true, lang .. " skill")
    end
    i18n.set("en")
end)

T.finish()
