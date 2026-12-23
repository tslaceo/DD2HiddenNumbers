package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Tables = require("food_tables")
local MealTime = require("DD2DamageMeter/game/meal_time")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")

-- The meat's id -> its kind of meal and the number of its picture, as read in the game.
local MEATS = { [27] = { 0, 36 }, [30] = { 1, 39 }, [41] = { 2, 49 }, [25] = { 3, 34 }, [28] = { 4, 37 },
    [26] = { 5, 35 }, [29] = { 6, 38 }, [114] = { 7, 1009 }, [729] = { 8, 11029 }, [730] = { 9, 11030 },
    [731] = { 10, 11031 }, [631] = { 11, 9031 } }

local w -- the world: kind, gone (the player's CampType, nil for none, and CampTimer), on (his augments), looks

local function character() return w.character end
local function worn()
    w.looks = w.looks + 1
    return w.on
end
local function read(t) return MealTime.read(t, character, worn) end

-- o: { kind, gone, on }; without o.kind no meal.
local function world(o)
    R.new()
    MealTime.reset()
    w = { kind = o.kind, gone = o.gone or 0.0, on = o.on or {}, looks = 0, longer = 1.2, seconds = 1440.0 }
    local kind = R.object("System.Nullable`1<app.HumanSpecialBuffDefine.Camp>", {}, {})
    setmetatable(kind.fields, { __index = function(_, name)
        if name == "_HasValue" then return w.kind ~= nil end
        if name == "_Value" then return w.kind or 0 end
    end })
    local context = R.object("app.HumanSpecialBuffContext", {})
    setmetatable(context.fields, { __index = function(_, name)
        if name == "CampType" then
            w.reads = (w.reads or 0) + 1
            return kind
        end
        if name == "CampTimer" then return w.gone end
    end })
    w.context = context
    w.human = R.object("app.Human", { SpecialBuffContext = context })
    w.character = R.object("app.Character", { ["<Human>k__BackingField"] = w.human })
    HiddenFood.meal = function(id) return MEATS[id] and w.seconds and { seconds = w.seconds } or nil end
    HiddenStatsGame.augment = function(name) return name == "Job03_03" and w.longer and { v1 = w.longer } or nil end
    HiddenStatsGame.item = function(id)
        w.items = (w.items or 0) + 1
        if w.no_items then return nil end
        return MEATS[id] and R.object("app.ItemDataParam", { _IconNo = MEATS[id][2] })
    end
end

test("the time left and the share gone: the game counts the seconds since the meal, 1440 in all", function()
    for _, case in ipairs({ { 0.5, 1439.5 }, { 46.4586, 1393.5414 }, { 360.0, 1080 }, { 720.0, 720 }, { 1379.0, 61 },
        { 1380.0, 60 }, { 1398.0, 42 }, { 1439.5, 0.5 } }) do
        world({ kind = 6, gone = case[1] })
        local meal = read(1)
        near(meal.left, case[2], 1e-9, case[1] .. " s gone: left"); near(meal.gone, case[1] / 1440, 1e-9, "the share")
    end
end)

test("nothing: no meal, its time over, and in the camp, where the time stands at 0 with the meal there", function()
    world({ gone = 100.0 })
    eq(read(1), nil, "no meal, whatever the timer says"); eq(w.looks, 0, "his augments are not looked at then")
    for _, gone in ipairs({ 1440.0, 1440.1, 1e6 }) do
        world({ kind = 6, gone = gone })
        eq(read(1), nil, "over at " .. gone)
    end
    world({ kind = 6 })
    eq(read(1), nil, "still in the camp"); eq(w.looks, 0, "nothing more is read")
    w.gone = 0.25
    near(read(2).left, 1439.75, 1e-9, "out of it: the whole time")
end)

test("which meat it was, by the kind of the meal, and the number of its picture", function()
    local n = 0
    for id, m in pairs(MEATS) do
        n = n + 1
        world({ kind = m[1], gone = 10.0 })
        eq(read(1).picture, m[2], "the picture of " .. id); eq(HiddenFood.meat(m[1]), id, "the meat of " .. m[1])
        read(2)
        eq(w.items, 1, "the item is asked for once")
    end
    eq(n, 12, "twelve meats")
    eq(HiddenFood.meat(12), nil, "no such kind"); eq(HiddenFood.meat(nil), nil, "none")
    world({ kind = 12, gone = 10.0 })
    eq(read(1), nil, "a kind the mod does not know")
    world({ kind = 6, gone = 10.0 })
    w.no_items = true
    local meal = read(1)
    eq(meal.picture, nil, "no item: no picture"); near(meal.left, 1430, 1e-9, "the time all the same")
    w.no_items = nil
    eq(read(2).picture, 38, "asked for again")
end)

test("the augment of longer boons makes the time longer, as long as it is on", function()
    world({ kind = 6, gone = 1398.0, on = { Job03_03 = true, Job01_00 = true } })
    near(read(1).left, 1728 - 1398, 1e-9, "24 minutes × 1.2"); near(read(1).gone, 1398 / 1728, 1e-9, "the share")
    w.on = {}
    near(read(3).left, 330, 1e-9, "his augments are looked at every five seconds"); eq(w.looks, 1, "once so far")
    near(read(6).left, 42, 1e-9, "taken off"); eq(w.looks, 2, "looked at again")
    w.gone = 1500.0
    eq(read(7), nil, "past the shorter time: nothing")
    -- what cannot be told is not guessed, and soon asked for again
    for what, break_it in pairs({ augments = function() w.on = nil end, ["the augment's number"] = function()
        w.on, w.longer = { Job03_03 = true }, nil
    end }) do
        world({ kind = 6, gone = 720.0 })
        break_it()
        eq(read(1), nil, what .. " unread: no time"); read(1.5)
        eq(w.looks, 1, "not on every read")
        w.on, w.longer = {}, 1.2
        near(read(2).left, 720, 1e-9, "a second later")
    end
end)

test("it is read at most four times a second, and a new meal is seen at the next read", function()
    world({ kind = 6, gone = 720.0 })
    local meal = read(1)
    for i = 1, 14 do eq(read(1 + i / 60), meal, "the same answer in between") end
    eq(w.reads, 1, "one read")
    w.kind, w.gone = 7, 1.0
    eq(read(1.25).picture, 1009, "another meal"); eq(w.reads, 2, "a quarter of a second later")
    w.kind = nil
    eq(read(1.5), nil, "none")
    for i = 1, 14 do read(1.5 + i / 60) end
    eq(w.reads, 3, "nor without a meal more often")
    w.kind = 6
    eq(read(0.5) ~= nil, true, "a clock that went back does not stop it")
    MealTime.reset()
    eq(read(0.51) ~= nil, true, "read anew after a reset"); eq(w.reads, 5, "at once")
end)

test("whatever cannot be read is no meal and no error", function()
    local Hook = require("DD2DamageMeter/game/hook")
    for what, break_it in pairs({
        ["no player"] = function() w.character = nil end,
        ["no Human"] = function() w.character.fields["<Human>k__BackingField"] = nil end,
        ["no context"] = function() w.human.fields.SpecialBuffContext = nil end,
        ["no length"] = function() w.seconds = nil end,
        ["a timer that is no number"] = function() w.gone = "1" end,
        ["a timer that is not one"] = function() w.gone = 0 / 0 end,
        ["no timer"] = function() w.gone = nil end,
    }) do
        world({ kind = 6, gone = 720.0 })
        break_it()
        eq(read(1), nil, what)
    end
    eq(Hook.info().errors, 0, "no error")
end)

test("the length and the tables of the game agree: 24 minutes", function()
    eq(Tables.BUFFS.CampSec, 1440, "CampSec")
end)

T.finish()
