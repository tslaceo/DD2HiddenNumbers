-- The numbers behind food, potions and extracts and behind a meal at the campfire, read from the game's own tables (the
-- hidden-stats panel and the campfire's screen; the tables and fields as read in the game on 2026-12-23).
-- Read-only: every game access under Safe, no hooks, no setters, no call that makes or changes a thing of the game;
-- never raises. The numbers are the item's own: what rings and augments add to them is not in them.
--
--   HiddenFood.food(id) -> FoodRaw | nil
--     the item `id` of the game's table (HiddenStatsGame.item): what its fields and the tables that name it say, each
--     part nil when it has none or it cannot be read; nil when the item cannot be read or has none of them.
--       health, stamina: _HealWhiteHp, _HealStamina; for an item that gives back a lost maximum its _HealBlackHp,
--         _HealBlackStamina, since the game heals by the same number; max_health, max_stamina: those two alone. Points,
--         but for 973, whose number is a percent of the full max health (so in the game's code);
--       full = { health, stamina, max_health, max_stamina }: 1 for each that _UseAttr says is filled up;
--       party: 1 when _UseAttr says it works on the whole party;
--       later = { days, heal, poison }: _Decay, the days until it turns into the next thing (_DecayedItemId, else the
--         next id); heal: the health or stamina of that one; poison: 1 when that one poisons;
--       poison = { rate, every } (_AddStatus says it poisons): the share of the full max health one hit of the poison
--         takes and the frames between two, from the player's own table of statuses, the same for everyone:
--         <StatusConditionCtrl>k__BackingField.StatusConditionData._StatusConditionParamList, the entry of Poison, the
--         DamageRate and IntervalFrame of its SlipDamage;
--     from app.CharacterManager <HumanParam>k__BackingField.SpecialBuffParam:
--       boost = { attack, defence, resist, recovery, seconds }: the ItemParams or DrinkingParams row whose ID is the
--         item: AttackFactor, DefenceFactor, StatusConditionResistFactor, StaminaRecoverFactor in % (nil for 0), Sec
--         or SecBuff; a drink's StaminaRecoverFactor is not in it:
--       after = { recovery, seconds }: that one, for SecDebuff once the boost is over;
--       cold = { resist, seconds } (636, 806): HeatedStoneParam ColdResistFactor, Sec;
--       no_spend (623): StaminaInfinityParam Sec;     poison_chance (803): MushroomParam PoisonProbability, in %;
--       meal: HiddenFood.meal(id)'s usual attack, when the usual defence is the same;
--   HiddenFood.meal(id) -> { usual = Meal, orienteer = Meal, seconds } | nil
--     what the meat `id` gives as a camp meal: usual from CampParams, orienteer (with a pawn of that specialization in
--     the party) from SpecialCampParams, the row whose Type is the meat's; Meal = { attack, defence, stamina,
--     max_health, cold }: AttackFactor, DefenceFactor, StaminaFactor (less stamina spent), MaxHpDamageFactor (less max
--     health lost), ColdResistFactor, in %, 0 for none; seconds: CampSec. nil for what is no meat and when a number of
--     it cannot be read.
--   HiddenFood.meat(kind) -> id | nil   the meat of that kind of meal (app.HumanSpecialBuffDefine.Camp)
--   HiddenFood.longer(augments) -> factor | nil   what the length of a meal is multiplied by for who wears these
--     augments ({ [name] = true }): 1, or the number of Job03_03; nil when that cannot be told (nil given, too)
--   HiddenFood.reset()   forgets everything read (a new game session)
--
-- Kept for the session: an item's and a meat's numbers by id, each the same table on later calls (not to be changed by
-- the caller). An item that cannot be read is not kept and is tried again on the next call; a table that cannot be read
-- with an item that can leaves its part nil for the session. A meat's are kept only when whole.
local Safe = require("DD2DamageMeter/game/safe")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")

local HiddenFood = {}

-- _UseAttr's bits by the part of `full`, and the whole party's; the poison's in app.ItemUseStatusBits
local FULL_BITS = { health = 1 | 2, max_health = 2, stamina = 4, max_stamina = 32 }
local PARTY_BIT, POISON_BIT = 8, 1
local POISON = 1                 -- app.StatusConditionDef.StatusConditionEnum Poison
local SLIP_DAMAGE = "app.StatusConditionActionParamSlipDamage"
-- what the game's code tells by the item's id
local HEATED_STONES, LIQUID_VIM, COLDSTOOL = { [636] = true, [806] = true }, 623, 803
-- A meat's kind of meal (app.HumanSpecialBuffDefine.Camp), as the game's code has it (app.CampDefine.tryGetBuff).
local MEALS = { [27] = 0, [30] = 1, [41] = 2, [25] = 3, [28] = 4, [26] = 5, [29] = 6, [114] = 7, [729] = 8, [730] = 9,
    [731] = 10, [631] = 11 }
local MEATS = {}                 -- the same the other way round
for id, kind in pairs(MEALS) do MEATS[kind] = id end
local LONGER = "Job03_03"        -- the augment of longer enchantments and boons, a camp meal's too
local MEAL_FIELDS = { attack = "AttackFactor", defence = "DefenceFactor", stamina = "StaminaFactor",
    max_health = "MaxHpDamageFactor", cold = "ColdResistFactor" }
local MAX_ROWS = 64              -- a table's rows looked at

local foods, meals = {}, {}      -- id -> FoodRaw, id -> { usual, orienteer, seconds }
local poison = nil               -- { rate, every } once read

function HiddenFood.reset()
    foods, meals, poison = {}, {}, nil
end

local function finite(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

local function number(obj, name) return finite(Safe.field(obj, name)) end

-- The number, nil for 0 too: there is nothing to say of it.
local function some(obj, name)
    local v = number(obj, name)
    return v ~= 0 and v or nil
end

local function bits(obj, name) return Safe.enum(Safe.field(obj, name)) or 0 end

-- The row of the list `name` of `obj` whose field `key` is `id`; nil without one.
local function row_by(obj, name, key, id)
    for _, row in ipairs(Safe.list(Safe.field(obj, name), MAX_ROWS)) do
        if row and Safe.enum(Safe.field(row, key)) == id then return row end
    end
    return nil
end

local function buff_params()
    local human = Safe.field(Safe.singleton("app.CharacterManager"), "<HumanParam>k__BackingField")
    return Safe.field(human, "SpecialBuffParam")
end

local function t_name(obj) return obj:get_type_definition():get_full_name() end

local function read_poison()
    local player = Safe.call(Safe.singleton("app.CharacterManager"), "get_ManualPlayer")
    local data = Safe.field(Safe.field(player, "<StatusConditionCtrl>k__BackingField"), "StatusConditionData")
    local row = row_by(data, "_StatusConditionParamList", "_StatusConditionId", POISON)
    for _, action in ipairs(Safe.list(Safe.field(row, "_ActionParamList"), MAX_ROWS)) do
        if action and Safe.try(t_name, action) == SLIP_DAMAGE then
            local rate, every = some(action, "DamageRate"), some(action, "IntervalFrame")
            return rate and every and { rate = rate, every = every } or nil
        end
    end
    return nil
end

local function poison_of()
    if poison == nil then poison = read_poison() end
    return poison
end

-- What it turns into and after how many days, nil when it does not or when the next thing cannot be read.
local function later_of(item, id)
    local days, next_id = some(item, "_Decay"), Safe.enum(Safe.field(item, "_DecayedItemId"))
    if days == nil or next_id == nil then return nil end
    local after = HiddenStatsGame.item(next_id > 0 and next_id or id + 1) or nil
    local heal = some(after, "_HealWhiteHp") or some(after, "_HealStamina")
    if heal == nil then return nil end
    return { days = days, heal = heal, poison = bits(after, "_AddStatus") & POISON_BIT ~= 0 and 1 or nil }
end

-- FoodRaw's boost and after.
local function boosts_of(params, id)
    local row, drink = row_by(params, "ItemParams", "ID", id), nil
    if row == nil then drink = row_by(params, "DrinkingParams", "ID", id) end
    local from = row or drink
    if from == nil then return nil, nil end
    local recovery = some(from, "StaminaRecoverFactor")
    local boost = { attack = some(from, "AttackFactor"), defence = some(from, "DefenceFactor"),
        resist = some(from, "StatusConditionResistFactor"), recovery = row and recovery or nil,
        seconds = some(from, row and "Sec" or "SecBuff") }
    return boost, drink and recovery and { recovery = recovery, seconds = some(drink, "SecDebuff") } or nil
end

local function cold_of(params)
    local stone = Safe.field(params, "HeatedStoneParam")
    return { resist = some(stone, "ColdResistFactor"), seconds = some(stone, "Sec") }
end

local function full_of(attr)
    local full, any = {}, false
    for key, bit in pairs(FULL_BITS) do
        if attr & bit ~= 0 then full[key], any = 1, true end
    end
    return any and full or nil
end

local function read_food(id)
    local item = HiddenStatsGame.item(id)
    if not item then return nil end
    local params, attr = buff_params(), bits(item, "_UseAttr")
    local max_health, max_stamina = some(item, "_HealBlackHp"), some(item, "_HealBlackStamina")
    local boost, after = boosts_of(params, id)
    local meal = HiddenFood.meal(id)
    local raw = {
        health = max_health or some(item, "_HealWhiteHp"), stamina = max_stamina or some(item, "_HealStamina"),
        max_health = max_health, max_stamina = max_stamina, full = full_of(attr),
        party = attr & PARTY_BIT ~= 0 and 1 or nil,
        later = later_of(item, id),
        poison = bits(item, "_AddStatus") & POISON_BIT ~= 0 and poison_of() or nil,
        boost = boost, after = after,
        cold = HEATED_STONES[id] and cold_of(params) or nil,
        no_spend = id == LIQUID_VIM and some(Safe.field(params, "StaminaInfinityParam"), "Sec") or nil,
        poison_chance = id == COLDSTOOL and some(Safe.field(params, "MushroomParam"), "PoisonProbability") or nil,
        meal = meal and meal.usual.attack == meal.usual.defence and meal.usual.attack or nil,
    }
    return next(raw) ~= nil and raw or nil
end

-- One of the two sets of a kind of meal, nil unless whole.
local function meal_of(params, name, kind)
    local row, meal = row_by(params, name, "Type", kind), {}
    for key, field in pairs(MEAL_FIELDS) do
        meal[key] = number(row, field)
        if meal[key] == nil then return nil end
    end
    return meal
end

local function read_meal(id)
    local params = buff_params()
    local usual = meal_of(params, "CampParams", MEALS[id])
    local orienteer = meal_of(params, "SpecialCampParams", MEALS[id])
    local seconds = some(params, "CampSec")
    if not (usual and orienteer and seconds) then return nil end
    return { usual = usual, orienteer = orienteer, seconds = seconds }
end

-- What `kept` has of `id`, else what `read` gives now, kept when it is something.
local function once(kept, read, id)
    if math.type(id) ~= "integer" then return nil end
    if kept[id] == nil then
        local ok, raw = pcall(read, id)
        if ok then kept[id] = raw end
    end
    return kept[id]
end

function HiddenFood.food(id) return once(foods, read_food, id) end

function HiddenFood.meal(id)
    if MEALS[id] == nil then return nil end
    return once(meals, read_meal, id)
end

function HiddenFood.meat(kind)
    if kind == nil then return nil end
    return MEATS[kind]
end

function HiddenFood.longer(augments)
    if augments == nil then return nil end
    if not augments[LONGER] then return 1 end
    local raw = HiddenStatsGame.augment(LONGER)
    return raw and raw.v1 or nil
end

return HiddenFood
