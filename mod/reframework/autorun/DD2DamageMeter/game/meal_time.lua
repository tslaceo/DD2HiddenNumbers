-- How long the player's own meal from the campfire still works, and the picture of the meat that was eaten. Read-only:
-- every game access under Safe, no hooks; the fields as read in the game on 2026-12-23. Nothing of the game's is kept
-- between two reads, only numbers.
--
--   MealTime.read(t, character, worn) -> { left, gone, picture } | nil
--     t: seconds; character() -> the player's app.Character; worn() -> { [augment name] = true } | nil, what he has on
--     (HiddenScreens.player_augments).
--       left: the seconds left, above 0;   gone: the share of the whole time that has passed, 0..1 (0 and 1 excluded);
--       picture: the number of the meat's picture (_IconNo of the item; native/canvas.lua's `dial` draws it), nil when
--         it cannot be read
--     nil without a meal, once its time is over, when a part of it cannot be read, and while the time stands at 0: that
--     is a meal just eaten, whose time begins when the party leaves the camp.
--     On the player's Human's SpecialBuffContext (app.HumanSpecialBuffContext): CampType, a Nullable with the kind of
--     the meal (HiddenFood.meat), and CampTimer, the seconds gone since it was eaten, by the real clock. The whole
--     time is the game's CampSec × what the augments make of it (HiddenFood.meal, HiddenFood.longer). Both augments and
--     time are the ones of now: a meal can so be over at once when the augment is taken off.
--     Read at most every READ_EVERY seconds, the augments every WORN_EVERY; the same table in between.
--   MealTime.reset()   forgets what was read (a new world; the setting off)
local Safe = require("DD2DamageMeter/game/safe")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")

local MealTime = {}

local READ_EVERY = 0.25
local WORN_EVERY, WORN_RETRY = 5, 1 -- seconds between two reads of the augments, and after one that gave nothing

local read_at, meal      -- when it was read, and what the read gave
local worn_at, longer    -- the same of the augments: what they multiply the time by
local pictures = {}      -- meat id -> the number of its picture

function MealTime.reset()
    read_at, meal, worn_at, longer, pictures = nil, nil, nil, nil, {}
end

local function due(last, t, every)
    return last == nil or t < last or t - last >= every
end

-- The value of a Nullable enum as an integer, nil when it has none.
local function value_of(nullable)
    if Safe.field(nullable, "_HasValue") ~= true then return nil end
    return Safe.enum(Safe.field(nullable, "_Value"))
end

-- The whole time in seconds, nil when it cannot be told.
local function whole(t, meat, worn)
    if due(worn_at, t, longer and WORN_EVERY or WORN_RETRY) then
        worn_at, longer = t, HiddenFood.longer(worn())
    end
    local numbers = HiddenFood.meal(meat)
    return numbers and longer and numbers.seconds * longer
end

local function picture_of(meat)
    if pictures[meat] == nil then
        local number = Safe.enum(Safe.field(HiddenStatsGame.item(meat) or nil, "_IconNo"))
        if number ~= nil and number > 0 then pictures[meat] = number end
    end
    return pictures[meat]
end

local function read(t, character, worn)
    local human = Safe.field(character(), "<Human>k__BackingField")
    local context = Safe.field(human, "SpecialBuffContext")
    local meat = HiddenFood.meat(value_of(Safe.field(context, "CampType")))
    if meat == nil then return nil end
    local gone = Safe.field(context, "CampTimer")
    if type(gone) ~= "number" or not (gone > 0) then return nil end
    local time = whole(t, meat, worn)
    if not time or gone >= time then return nil end
    return { left = time - gone, gone = gone / time, picture = picture_of(meat) }
end

function MealTime.read(t, character, worn)
    if due(read_at, t, READ_EVERY) then
        read_at = t
        meal = read(t, character, worn)
    end
    return meal
end

return MealTime
