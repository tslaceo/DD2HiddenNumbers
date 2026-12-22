package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Badges = require("DD2DamageMeter/game/badges")
local Skin = require("DD2DamageMeter/native/skin")

local PAWN = "app.PawnDefine"
local TO_ID, TO_NUMBER = "convertEnemyToBadgeID(app.CharacterID)", "covertBadgeIDToNumber(app.PawnDefine.BadgeID)"
local STATIC = { static = true }

-- The game's two functions: `by` = CharaID -> the badge's number; a badge's id is the bit of its number.
local function world(by)
    R.new()
    Badges.reset()
    local asked = { n = 0 }
    R.method(PAWN, TO_ID, function(id)
        asked.n = asked.n + 1
        return by[id] and 1 << (by[id] - 1) or 0
    end, STATIC)
    R.method(PAWN, TO_NUMBER, function(badge)
        for n = 1, 50 do
            if badge == 1 << (n - 1) then return n end
        end
        return 0
    end, STATIC)
    return asked
end

test("an enemy with a badge that has a picture: its number, asked of the game once a kind", function()
    local asked = world({ [2300] = 21, [2310] = 50 })
    eq(Badges.number(2300), 21, "the ogre"); eq(Badges.number(2310), 50, "the last one, bit 49")
    for _ = 1, 5 do Badges.number(2300) end
    eq(asked.n, 2, "asked once each")
end)

test("a badge without a picture and an enemy without a badge are nil, and not asked again", function()
    local asked = world({ [100] = 5, [101] = 35, [102] = 41, [103] = 47 })
    for _, id in ipairs({ 100, 101, 102, 103, 104 }) do
        eq(Badges.number(id), nil, "none for " .. id)
        eq(Badges.number(id), nil, "nor the second time")
    end
    eq(asked.n, 5, "asked once each")
    -- the game's numbers with an empty place in the sheet: goblins, saurians, wolves, slimes, skeletons, bandits, the
    -- lich (1..19), the dullahan and the like (35, 39)
    local by = { [135] = 35, [139] = 39 }
    for n = 1, 19 do by[100 + n] = n end
    world(by)
    for id, n in pairs(by) do eq(Badges.number(id), nil, "no picture for the badge " .. n) end
end)

test("the pictures the sheet has", function()
    local with = {}
    for n = 0, 60 do
        if Skin.badge(n) then with[#with + 1] = n end
    end
    eq(table.concat(with, " "), "20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 40 42 43 44 45 46 48 49 50",
        "the numbers")
    eq(Skin.badge(nil), false, "nil"); eq(Skin.badge("21"), false, "no number")
end)

test("no CharaID: nothing asked; a game without the functions: nil, tried a few times only", function()
    local asked = world({})
    eq(Badges.number(nil), nil, "nil"); eq(Badges.number("2300"), nil, "a string"); eq(Badges.number(1.5), nil, "1.5")
    eq(asked.n, 0, "nothing asked")
    R.new()
    Badges.reset()
    for _ = 1, 10 do eq(Badges.number(2300), nil, "no functions") end
    -- a function that raises
    world({ [2300] = 21 })
    local tries = 0
    R.method(PAWN, TO_ID, function() tries = tries + 1 error("boom") end, STATIC)
    for _ = 1, 10 do eq(Badges.number(2300), nil, "raises: nil") end
    eq(tries, 3, "three tries")
end)

T.finish()
