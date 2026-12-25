package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local Stats = require("DD2DamageMeter/game/hidden_stats")
local Data = require("DD2DamageMeter/hidden_stats_data")
local Fixture = require("hidden_fixture")
local Tables = require("food_tables")

local w -- the current fake world: items (id -> its fields), buffs, params (the type and the fields of each object made),
        -- lots (the clocks of the food there is)

-- A List as the game gives it: get_Count, get_Item. `array`: a T[], whose get_Item gives nil.
local function list(name, items, array)
    if array then return R.array(items, name .. "[]") end
    return R.object("System.Collections.Generic.List`1<" .. name .. ">", {}, {
        get_Count = function() return #items end,
        get_Item = function(_, i) return items[i + 1] end,
    })
end

local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

-- A game with the tables of food_tables.lua. Its rows may be changed before the first read: w.items, w.buffs (each
-- list's rows as objects), w.slip. o.arrays: the lists are arrays.
local function world(o)
    o = o or {}
    R.new({ containers = true })
    HiddenFood.reset()
    w = { items = {}, buffs = {} }
    for id, fields in pairs(Tables.ITEMS) do
        local all = { _Id = id }
        for _, name in ipairs({ "HealWhiteHp", "HealBlackHp", "HealStamina", "HealBlackStamina", "UseAttr", "AddStatus",
            "RemoveStatus", "Decay", "DecayedItemId" }) do all["_" .. name] = fields[name] or 0 end
        w.items[id] = R.object("app.ItemDataParam", all)
    end
    w.items[1001] = R.object("app.ItemWeaponParam", { _Id = 1001 })
    w.dict = R.object("System.Collections.Generic.Dictionary`2<System.Int32,app.ItemCommonParam>", {}, {
        ContainsKey = function(_, id) return w.items[id] ~= nil end,
        get_Item = function(_, id) return w.items[id] end,
    })
    w.lots = {}
    R.singleton("app.ItemManager", R.object("app.ItemManager",
        { DecayStorageList = list("app.ItemManager.DecayData", w.lots, o.arrays) },
        { get_ItemDataDict = function() return w.dict end }))

    local fields = {}
    for name, v in pairs(Tables.BUFFS) do
        if type(v) ~= "table" then
            fields[name] = v
        elseif v[1] then
            local rows = {}
            for i, row in ipairs(v) do rows[i] = R.object("app." .. name:gsub("s$", ""), copy(row)) end
            w.buffs[name] = rows
            fields[name] = list("app." .. name:gsub("s$", ""), rows, o.arrays)
        else
            fields[name] = R.object("app." .. name, copy(v))
        end
    end
    w.params = R.object("app.HumanSpecialBuffParameter", fields)
    w.slip = R.object("app.StatusConditionActionParamSlipDamage", copy(Tables.POISON))
    w.recover = R.object("app.StatusConditionActionParamTimeRecover", { ActiveTimerMaxFrame = 54000.0 })
    local function status(id, actions)
        return R.object("app.StatusConditionParam", { _StatusConditionId = id,
            _ActionParamList = list("app.StatusConditionActionParam", actions, o.arrays) })
    end
    local statuses = {
        status(2, { R.object("app.StatusConditionActionParamSlipDamage", { DamageRate = 0.5, IntervalFrame = 1.0 }) }),
        status(1, { w.recover, w.slip }),
    }
    local ctrl = R.object("app.StatusConditionCtrl", { StatusConditionData = R.object("app.StatusConditionUserData",
        { _StatusConditionParamList = list("app.StatusConditionParam", statuses, o.arrays) }) })
    w.player = R.object("app.Character", { ["<StatusConditionCtrl>k__BackingField"] = ctrl })
    R.singleton("app.CharacterManager", R.object("app.CharacterManager",
        { ["<HumanParam>k__BackingField"] = R.object("app.HumanParameter", { SpecialBuffParam = w.params }) },
        { get_ManualPlayer = function() return w.player end }))
end

-- A table as text, its keys in order, so that two of them compare whole.
local function text(v)
    if type(v) ~= "table" then
        return type(v) == "number" and string.format("%.9g", v) or tostring(v)
    end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    for i, k in ipairs(keys) do out[i] = k .. "=" .. text(v[k]) end
    return "{" .. table.concat(out, " ") .. "}"
end

test("each of the 115 gives the numbers its rows are made of, from Lists and from arrays", function()
    for _, arrays in ipairs({ false, true }) do
        world({ arrays = arrays })
        local n = 0
        for _, item in ipairs(Fixture.LIST) do
            if item.kind == "food" then
                n = n + 1
                eq(text(HiddenFood.food(item.id)), text(item.raw()), item.name .. " (" .. item.id .. ")")
            end
        end
        eq(n, 115, "all of them")
    end
end)

test("a cure alone, a weapon and no item give nothing", function()
    world()
    for id in pairs(Tables.ITEMS) do
        if Data.food(id) == nil then eq(HiddenFood.food(id), nil, "only cures: " .. id) end
    end
    eq(HiddenFood.food(1001), nil, "a weapon"); eq(HiddenFood.food(4999), nil, "not in the table")
    eq(HiddenFood.food(nil), nil, "nil"); eq(HiddenFood.food("1"), nil, "a string")
    eq(HiddenFood.food(1.5), nil, "half")
end)

test("what a food turns into: the item its field names, else the next id; its heal and its poison are that one's",
    function()
    world()
    w.items[1].fields._DecayedItemId = 0
    w.items[2].fields._HealWhiteHp = 222
    eq(text(HiddenFood.food(1).later), "{days=3 heal=222}", "the next id")
    w.items[4].fields._DecayedItemId = 51
    eq(text(HiddenFood.food(4).later), "{days=3 heal=70 poison=1}", "another one, of stamina, rotten")
    w.items[7].fields._DecayedItemId = 4999
    eq(text(HiddenFood.food(7)), "{health=80}", "one that is not there")
    eq(HiddenFood.food(41).later, nil, "what does not spoil")
end)

test("a boost is told by the tables' own ids; one of 0 is none", function()
    world()
    w.buffs.ItemParams[2].fields.DefenceFactor = 7
    w.buffs.ItemParams[2].fields.Sec = 90.0
    eq(text(HiddenFood.food(73).boost), "{attack=20 defence=7 seconds=90}", "the game's numbers now")
    w.buffs.DrinkingParams[1].fields.StaminaRecoverFactor = -5
    w.buffs.DrinkingParams[1].fields.SecDebuff = 30.0
    local wine = HiddenFood.food(350)
    eq(text(wine.after), "{recovery=-5 seconds=30}", "a drink's comes afterwards")
    eq(wine.boost.recovery, nil, "and not with the boost")
    eq(HiddenFood.food(37).boost, nil, "food has none")
end)

test("a camp meal: both sets and its length for each of the 12 meats, nothing for the rest", function()
    world()
    local function meal(id)
        local m = HiddenFood.meal(id)
        if m == nil then return "nil" end
        local out = {}
        for _, set in ipairs({ m.usual, m.orienteer }) do
            out[#out + 1] = table.concat({ set.attack, set.defence, set.stamina, set.max_health, set.cold }, "/")
        end
        return table.concat(out, " ") .. " " .. string.format("%g", m.seconds)
    end
    for id, want in pairs({
        [27] = "2/2/0/0/30 5/5/0/0/30", [30] = "2/2/0/0/30 5/5/0/0/30", [731] = "2/2/0/0/30 5/5/0/0/30",
        [25] = "5/5/5/0/30 10/10/10/0/30", [41] = "5/5/5/0/30 10/10/10/0/30", [631] = "5/5/5/0/30 10/10/10/0/30",
        [729] = "5/5/5/0/30 10/10/10/10/30", [28] = "10/10/10/0/30 15/15/15/0/30",
        [114] = "10/10/10/0/30 15/15/15/0/30", [26] = "10/10/10/10/30 15/15/15/15/30",
        [730] = "10/10/10/10/30 15/15/15/15/30", [29] = "15/15/15/15/30 20/20/20/20/30",
    }) do eq(meal(id), want .. " 1440", "meat " .. id) end
    for id = 0, 1000 do
        if Data.food(id) and HiddenFood.meal(id) == nil then
            eq(HiddenFood.food(id).meal, nil, "no meat, no meal on its card: " .. id)
        end
    end
    eq(HiddenFood.meal(31), nil, "fish"); eq(HiddenFood.meal(nil), nil, "none")
end)

test("a meal with a number missing is nil, not kept, and read when it is there", function()
    world()
    local row = w.buffs.SpecialCampParams[8]
    eq(row.fields.Type, 6, "the aged steak's")
    row.fields.StaminaFactor = nil
    eq(HiddenFood.meal(29), nil, "not in part")
    row.fields.StaminaFactor = 20
    eq(HiddenFood.meal(29).orienteer.stamina, 20, "read now")
    -- an attack and a defence that differ are not said in one number
    world()
    w.buffs.CampParams[1].fields.DefenceFactor = 3
    eq(HiddenFood.food(27).meal, nil, "2 and 3"); eq(HiddenFood.food(27).health, 55, "the rest stays")
end)

test("the poison is the entry of that status, its slip damage and no other part", function()
    world()
    eq(text(HiddenFood.food(3).poison), "{every=180 longest=54000 rate=0.0149999997}", "of the second entry")
    -- another item's is the same table: read once
    local asked = #R.calls_of("get_ManualPlayer")
    HiddenFood.food(6)
    eq(#R.calls_of("get_ManualPlayer"), asked, "read once a session")
    world()
    w.player = nil
    eq(text(HiddenFood.food(3)), "{health=40}", "no player: without it")
    world()
    w.slip.fields.IntervalFrame = 0
    eq(HiddenFood.food(3).poison, nil, "no time between two hits")
    -- how long it goes on is a part of its own: without it the rest is there
    world()
    w.recover.fields.ActiveTimerMaxFrame = 0
    eq(text(HiddenFood.food(3).poison), "{every=180 rate=0.0149999997}", "no end told")
end)

-- The clocks of food: lots of an item in someone's bag, each with what is left in hundredths of a game's minute.
local ME, PAWN, CHEST = 2891076981, 2283028347, 65535
local HOUR = 6000
local function lot(id, num, who, limit)
    w.lots[#w.lots + 1] = R.object("app.ItemManager.DecayData", { Id = id, Num = num, CharaId = who, Limit = limit })
    return w.lots[#w.lots]
end
local worn = {}                  -- owner -> the augments that one has on; nobody of them: not known
local function clock(id, owner, t)
    return HiddenFood.clock(id, owner, t, function(whose) return worn[whose] end)
end

test("food's clock: what is left of that item in that bag, the hour begun counted whole", function()
    for _, arrays in ipairs({ false, true }) do
        world({ arrays = arrays })
        lot(2, 1, ME, 3 * HOUR)
        lot(1, 2, PAWN, 10 * HOUR)
        lot(1, 3, ME, 38.3 * HOUR // 1)
        eq(text(clock(1, ME, 0)), "{hours=39}", "his apples")
        eq(text(clock(1, PAWN, 0)), "{hours=10}", "hers")
        eq(text(clock(2, ME, 0)), "{hours=3}", "another thing")
        eq(clock(3, ME, 0), nil, "one without a clock")
        eq(clock(1, 5, 0), nil, "nobody's of the two")
    end
    world()
    lot(1, 1, ME - 0x100000000, 72 * HOUR)
    eq(text(clock(1, ME, 0)), "{hours=72}", "a fresh one; an id read as signed")
end)

test("food's clock: of a stack that does not turn as one, how many turn first", function()
    world()
    lot(1, 1, ME, 5 * HOUR - 100)
    lot(1, 1, ME, 5 * HOUR)
    lot(1, 3, ME, 5 * HOUR + 600)
    eq(text(clock(1, ME, 0)), "{count=2 hours=5 of=5}", "two within the same hour, of five")
    -- the order of the list does not matter
    world()
    lot(1, 4, ME, 60 * HOUR)
    lot(1, 1, ME, 5 * HOUR)
    eq(text(clock(1, ME, 0)), "{count=1 hours=5 of=5}", "the nearest")
    world()
    lot(1, 1, ME, 5 * HOUR)
    lot(1, 1, ME, 5 * HOUR - 600)
    eq(text(clock(1, ME, 0)), "{hours=5}", "all of them in the same hour: no count")
end)

test("food's clock: in the storage chest it stands, and says so also when it cannot be read", function()
    world()
    lot(1, 2, CHEST, 20 * HOUR)
    lot(1, 1, ME, 5 * HOUR)
    eq(text(clock(1, CHEST, 0)), "{hours=20 stored=true}", "the chest's own")
    eq(text(clock(4, CHEST, 0)), "{stored=true}", "no clock found")
    eq(clock(1, nil, 0), nil, "nobody knows where")
end)

test("food's clock: a lot that cannot be read is passed over, a list that cannot gives none", function()
    world()
    lot(1, 1, ME, 0 / 0)
    lot(1, nil, ME, 2 * HOUR)
    w.lots[#w.lots + 1] = false
    lot(1, 1, ME, 30 * HOUR)
    eq(text(clock(1, ME, 0)), "{hours=30}", "the one that can")
    R.singleton("app.ItemManager", nil)
    eq(clock(1, ME, 10), nil, "no list")
end)

test("food's clock is read when another thing is asked for and twice a second, not every frame", function()
    world()
    local apple = lot(1, 1, ME, 30 * HOUR)
    eq(clock(1, ME, 0).hours, 30, "read")
    local asked = #R.calls_of("get_Count")
    apple.fields.Limit = 29 * HOUR
    for i = 1, 4 do eq(clock(1, ME, i / 10).hours, 30, "kept") end
    eq(#R.calls_of("get_Count"), asked, "nothing asked")
    eq(clock(1, ME, 0.5).hours, 29, "read again")
    lot(2, 1, ME, 7 * HOUR)
    eq(clock(2, ME, 0.51).hours, 7, "another thing at once")
    apple.fields.Limit = 3 * HOUR
    HiddenFood.reset()
    eq(clock(1, ME, 0.52).hours, 3, "a new world")
end)

test("food's clock: with Stasis on whoever carries it the food keeps longer, the hour begun counted whole", function()
    world()
    local augment, raw, asked = Stats.augment, { v1 = 75, v2 = 90 }, 0
    Stats.augment = function(name)
        asked = asked + 1
        return name == "Job06_01" and raw or nil
    end
    worn = { [ME] = { Job06_01 = true, Job03_03 = true }, [PAWN] = { Job03_03 = true } }
    lot(1, 1, ME, 53 * HOUR)
    lot(1, 1, PAWN, 53 * HOUR)
    eq(text(clock(1, PAWN, 0)), "{hours=53}", "hers: she has other augments on"); eq(asked, 0, "nothing asked for that")
    eq(text(clock(1, ME, 0)), "{hours=71}", "his: 70.67 at three quarters of the speed")
    lot(2, 1, ME, 72 * HOUR)
    lot(4, 1, ME, 72 * HOUR + 1)
    eq(text(clock(2, ME, 0)), "{hours=96}", "whole hours stay whole"); eq(text(clock(4, ME, 0)), "{hours=97}", "begun")
    raw = { v1 = 70, v2 = 90 }
    lot(5, 1, ME, 70 * HOUR)
    eq(text(clock(5, ME, 0)), "{hours=100}", "the game's number, whatever it is")
    -- by the augment that is on now
    worn = { [PAWN] = { Job06_01 = true } }
    eq(text(clock(1, ME, 1)), "{hours=53}", "taken off"); eq(text(clock(1, PAWN, 1)), "{hours=76}", "she has it")
    Stats.augment, worn = augment, {}
end)

test("food's clock: which of a stack turn first with Stasis, by the hours they have then", function()
    world()
    local augment = Stats.augment
    Stats.augment = function() return { v1 = 75, v2 = 90 } end
    worn = { [ME] = { Job06_01 = true } }
    lot(1, 2, ME, 4 * HOUR + 600)
    lot(1, 1, ME, 5 * HOUR)
    lot(1, 4, ME, 60 * HOUR)
    eq(text(clock(1, ME, 0)), "{count=2 hours=6 of=7}", "5.47 and 6.67 hours are two of them now")
    Stats.augment, worn = augment, {}
end)

test("food's clock: at the usual speed while Stasis or its number is not known, and in the storage chest", function()
    world()
    local augment, raw = Stats.augment, nil
    Stats.augment = function() return raw end
    lot(1, 1, ME, 53 * HOUR)
    lot(1, 1, CHEST, 53 * HOUR)
    eq(text(clock(1, ME, 0)), "{hours=53}", "what is on is not known")
    worn = { [ME] = { Job06_01 = true }, [CHEST] = { Job06_01 = true } }
    eq(text(clock(1, ME, 1)), "{hours=53}", "its number unread")
    raw = { v1 = 0, v2 = 0 }
    eq(text(clock(1, ME, 2)), "{hours=53}", "no number to divide by")
    raw = { v1 = 75, v2 = 90 }
    eq(text(clock(1, CHEST, 3)), "{hours=53 stored=true}", "nobody carries what lies in the chest")
    Stats.augment, worn = augment, {}
end)

test("what is worn is asked when a clock is read, not every frame, and not without one", function()
    world()
    local asked = 0
    local function read(id, t)
        return HiddenFood.clock(id, ME, t, function(whose)
            eq(whose, ME, "of whoever carries it")
            asked = asked + 1
            return {}
        end)
    end
    eq(read(1, 0), nil, "no clock"); eq(asked, 0, "not asked")
    lot(1, 1, ME, 5 * HOUR)
    lot(1, 1, ME, 6 * HOUR)
    for i = 0, 4 do read(1, 1 + i / 10) end
    eq(asked, 1, "once for both, and kept"); read(1, 1.5); eq(asked, 2, "again with the clock")
end)

test("an item is read once a session; what could not be read is tried again; reset forgets", function()
    world()
    local first = HiddenFood.food(1)
    local asked = #R.calls_of("get_ItemDataDict")
    for _ = 1, 5 do eq(HiddenFood.food(1), first, "the same table") end
    eq(#R.calls_of("get_ItemDataDict"), asked, "not read again")
    w.items[1].fields._HealWhiteHp = 90
    HiddenFood.reset()
    eq(HiddenFood.food(1).health, 90, "read anew")
    local dict = w.dict
    w.dict = nil
    eq(HiddenFood.food(2), nil, "no table yet")
    w.dict = dict
    eq(HiddenFood.food(2).health, 200, "there now")
end)

test("the meat of a kind of meal, and what the augment of longer boons makes of its length", function()
    world()
    local kinds = {}
    for _, item in ipairs(Fixture.LIST) do
        local meal = HiddenFood.meal(item.id)
        if meal then kinds[#kinds + 1] = item.id end
    end
    local found = 0
    for kind = 0, 11 do
        for _, id in ipairs(kinds) do
            if HiddenFood.meat(kind) == id then found = found + 1 end
        end
    end
    eq(found, #kinds, "each meat is the meat of one kind")
    eq(HiddenFood.meat(6), 29, "one of them"); eq(HiddenFood.meat(12), nil, "no such kind")
    eq(HiddenFood.meat(nil), nil, "none")
    local augment, asked = Stats.augment, 0
    local raw = { v1 = 1.2 }
    Stats.augment = function(name)
        asked = asked + 1
        return name == "Job03_03" and raw or nil
    end
    eq(HiddenFood.longer({}), 1, "without it: as long as it is")
    eq(HiddenFood.longer({ Job03_00 = true }), 1, "others")
    eq(asked, 0, "nothing asked for that")
    eq(HiddenFood.longer({ Job03_03 = true }), 1.2, "with it")
    raw = nil
    eq(HiddenFood.longer({ Job03_03 = true }), nil, "its number unread")
    eq(HiddenFood.longer(nil), nil, "nothing known")
    Stats.augment = augment
end)

test("a game whose calls raise gives nil and never raises", function()
    world()
    R.singleton("app.ItemManager", R.object("app.ItemManager", {}, { get_ItemDataDict = function() error("gone") end }))
    eq(HiddenFood.food(1), nil, "the items")
    world()
    R.singleton("app.CharacterManager", nil)
    eq(text(HiddenFood.food(29)), "{health=300 later={days=1 heal=55 poison=1}}", "no tables: the item's own fields")
    eq(HiddenFood.meal(29), nil, "no meal")
end)

test("it only reads: no method that makes or changes a thing of the game is called", function()
    world()
    for _, item in ipairs(Fixture.LIST) do
        if item.kind == "food" then
            HiddenFood.food(item.id)
            clock(item.id, ME, 0)
        end
    end
    local READS = { get_ItemDataDict = true, ContainsKey = true, get_Item = true, get_Count = true,
        get_ManualPlayer = true }
    local n = 0
    for _, c in ipairs(R.calls) do
        n = n + 1
        eq(READS[c.sig], true, "a read: " .. tostring(c.sig))
    end
    eq(n > 100, true, "calls seen: " .. n)
end)

T.finish()
