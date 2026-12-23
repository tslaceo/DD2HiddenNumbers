-- The numbers behind augments, rings, weapons and armour, read from the game's own tables (the hidden-stats panel; the
-- tables and fields as read in the game on 2026-11-06, the weapons' and the armour's on 2026-12-23).
-- Read-only: every game access under Safe, no hooks, no setters; never raises.
--
--   HiddenStatsGame.augment(name) -> AugmentRaw | nil
--     AugmentRaw = { v1 = number, v2 = number }: Value and Value2 of app.CharacterManager
--     <HumanParam>k__BackingField.AbilityParam:getParam(id), id the app.HumanAbilityID member called `name`
--     ("Job01_01"). nil for an augment with no row (Job10_02), an unknown name, or when nothing can be read.
--     Везение (Job10_03) has no row; its AugmentRaw is { additional = { cash, meat, cash_min, cash_max } } from the
--     same AbilityParam's AdditionalItemParam (read live on 2026-11-07): CashProbability, MeatProbability and the
--     smallest and largest Num of its LotteryCashInfos (the sums of extra gold); nil while any of them cannot be read
--     (never part of them; tried again on the next call).
--   HiddenStatsGame.ring(id, job) -> RingRaw | nil
--     the item `id` of app.ItemManager:get_ItemDataDict() (all the game's items, owned or not); nil when it is not a
--     ring (get_EquipParam()._EquipCategory other than 6, Jewelry), not in the table, or cannot be read. `job` is the
--     app.Character.JobEnum the game takes the ring's numbers by (HiddenScreens.ring_job), or nil. From
--     get_ArmorParam():
--       special = _Special (app.EquipSpecial), v1 / v2 / v3 = _SpecialValue / 2 / 3;
--       fields = { [Name] = number }: app.ItemArmorParam's non-zero numeric fields (the type's own, read from the
--         type), without the leading "_" and without the _Special* ones (PhysicalDefence, PoisonResist, ...);
--     and from app.ItemManager's other tables, each nil when the ring has none or it cannot be read:
--       efficacy = { rate, kinds = { name... }, unnamed }: the ArmorSpecialEfficacyParam row whose ItemIDList has
--         the ring: AttackRate, and its CharaIDList's names by the static app.GUIBase.getName(CharacterID), in the
--         list's order, each name once; a kind with no name (nil, "", "<REF ...>") counts in `unnamed`;
--       from <JewelryAdditionalData>k__BackingField:
--       always = { per_sec, cool, cool_dodge } (Special 40): AlwaysDamageButStaminaSavingParam DamagePerSec,
--         SecDamageCoolTime, SecDamageCoolTimeOnAbsoluteAvoidance (the cool time while the Thief's Formless Feint,
--         Job04AbsoluteAvoidance, is in effect);
--       drop = { rate_up, count_up, wins } (Special 49): the DropUpParam.Settings row whose ItemID is the ring:
--         DropRateUp, DropCountUp; wins: how many wins over Satanakia with the ring on turn it into the next one, the
--         DefeatCount of the row of the next id (the rings that turn into one another have ids in a row, 10234..10239);
--         nil when there is no such row (the last one, Кольцо бескорыстия) or it cannot be read;
--       pickpocket = { base, factor } (Special 57): PickPocketParam BaseProbability, and the MultipleFactor of
--         `job`'s JobDataList row (nil without a job or its row);
--       rejuv = { factor, cap } (Special 58): RecoverStaminaOnNormalAttackParam, the MultipleFactor and
--         the MaxValue of `job`'s JobDataList row; nil without a job or its row;
--       `job`'s row: the row whose Job is `job` and no other, as the game looks it up (PickPocketParameter's
--         getSuccessProbability, RecoverStaminaOnNormalAttackParameter's getJobData): the lists have rows 1..9, and 0
--         for bare hands; none for 10, since the game asks by the weapon in hand;
--       curve = { top, steps } (a Special with a curve, 15 and 23): the _JewelryParameters entry of that _Type's
--         via.AnimationCurve, read by evaluate(Single) every 0.5 over its get_MinTime..get_MaxTime (0..100 when those
--         cannot be read or the range is empty; a coarser step past 400 points) and one step past it:
--         top: the largest value in the range;
--         steps = { { y, to }, ... }: the curve as flat steps, each value y and the x where it ends (found between
--           two points by halving, at most 64 times, to a hundredth); nil unless every point was read, the first
--           value is not 0, the last one is 0 and no 0 comes between, and there are at most 4 steps (as many as the
--           panel shows); and nil unless each step spans more than one point, where it ends is found, and the curve
--           reaches the next value within 0.25 of there (the game's steps end in ramps of 0.008 to
--           0.094). Live on 2026-11-07: Brawn 20 to 10, 10 to 20; Proximity 30 to 5, 20 to 10, 10 to 15.
--     The tables' arrays (T[]) are read by get_elements: in the game their get_Count answers but get_Item gives nil
--     (checked live on 2026-11-06).
--   HiddenStatsGame.gear(id) -> GearRaw | nil
--     the item `id` of the same table when it is a weapon, a shield or armour; nil for a ring, for what is not worn and
--     for what cannot be read. Of a weapon, each part nil when it has none:
--       v1, v2, health: app.ItemManager:get_WeaponAdditionalDataDict()'s value of its get_WeaponParam()._WeaponId:
--         SpecialValue1, SpecialValue2 and its Curve, a bonus in % over the health in %. The two weapons that have
--         one get it on one side of a threshold: health = { add, to }: `add` at a health up to `to`, or { add, from }:
--         from `from` on. nil unless every whole x of 0..100 was read, one end gives the most and gives it over more
--         than one of them, and from the second one past it on the curve gives at most 15 % of it (live on
--         2026-12-23: 300 up to 25, then 10 at 26 falling to 0; 50 from 90, below it 5 at 89 falling to 0);
--       efficacy = { rate }: AttackRate of the WeaponSpecialEfficacyParam row whose WeaponIDList has its _WeaponId;
--       stun: its _StrikeStore, nil for 0;
--       gold = { { chance, gold }, { chance, gold }, { chance, gold }, limit, rest } (2103): get_Wp10_003_00Param's
--         _Elements (_Probability, _Gold), its _ChangeLimitTotalGold and _DefaultGold; nil unless they are three;
--       glow = { range } (1413): get_DowsingParam's _Range.
--     Of armour: special, v1 as a ring's, and
--       aura = { rate }: ReduceRate of the get_ArmorAdditionalData()._ArmorCharaSpecialDefenceParameters row whose
--         ItemIDList has it, nil when the row is not for all the enemies of the Lost Rites (IsAllRDLCharaID).
--   HiddenStatsGame.item(id) -> app.ItemCommonParam | false | nil
--     the item `id` of the same table, read anew and not to be kept: false when the table has no such id, nil when it
--     cannot be read now (game/hidden_food.lua reads food with it).
--   HiddenStatsGame.reset()  forgets everything read (a new game session)
--
-- Kept for the session: an augment by name, a ring by (id, job), a weapon or armour by id, each the same table on later
-- calls (not to be changed by the caller), and "none" answers too (no row, not a ring, not in the table). A read that
-- failed (no manager yet, a call that raised) is not kept and is tried again on the next call, with one exception: an
-- item whose get_EquipParam gives nothing, by a raise or not, counts as not a ring and is kept so (Safe.call cannot
-- tell a raise from the nil of an item with no equipment part); so does, for a weapon or armour, one whose
-- get_WeaponParam and get_ArmorParam both give nothing. The item's other tables are read with it: one that cannot be
-- read leaves its part nil for the session.
local Safe = require("DD2DamageMeter/game/safe")
local NamesGame = require("DD2DamageMeter/game/names_game")

local HiddenStatsGame = {}

local ABILITY_ID = "app.HumanAbilityID"
local GET_PARAM = "getParam(app.HumanAbilityID)"
local ARMOR_TYPE = "app.ItemArmorParam"
local JEWELRY = 6                -- app.ItemEquipCategory Jewelry
local JEWELRY_DATA = "<JewelryAdditionalData>k__BackingField"
local GET_NAME = "getName(app.CharacterID)"
local EVALUATE = "evaluate(System.Single)"
local FORTUITY = "Job10_03"      -- Везение: no row; its numbers are AbilityParam.AdditionalItemParam's
local CURVE_STEP = 0.5           -- the scan's step over a curve's x
local CURVE_POINTS = 400         -- at most about this many points: a wider range takes a coarser step
local CURVE_RANGE = { 0, 100 }   -- the x range when the curve does not tell its own
local MAX_STEPS = 4              -- the steps a curve line has places for (hidden_stats_data.lua)
local EDGE = 0.001               -- how close the halving finds where a step ends
local EDGE_TRIES = 64            -- at most this many halvings per edge (no loop without an end)
local TRANSITION = 0.25          -- the longest ramp from one step's value to the next's that is a step
-- app.EquipSpecial types whose numbers are in JewelryAdditionalData
local ALWAYS, DROP, PICKPOCKET, REJUV = 40, 49, 57, 58
-- the weapons whose numbers are in a table of their own, by item id
local GOLD_CENSER, GLOWING_DAGGERS = 2103, 1413
local GOLD_ROWS = 3              -- the sums a gold row has places for (hidden_stats_rows.lua)
local SLOPE = 0.15               -- beyond its threshold a weapon's bonus may still give this share of itself

local augments = {}       -- name -> AugmentRaw, or false (no row)
local rings = {}          -- "id|job" -> RingRaw, or false (not a ring)
local gear = {}           -- id -> GearRaw, or false (neither a weapon nor armour)
local armor_names = nil   -- app.ItemArmorParam's own instance field names, read once

function HiddenStatsGame.reset()
    augments, rings, gear, armor_names = {}, {}, {}, nil
end

local function finite(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

local function number(obj, name) return finite(Safe.field(obj, name)) end

-- A name the game gives: not empty, not its "<REF ...>" placeholder for a missing message.
local function text_of(value)
    if type(value) == "string" and value ~= "" and not value:find("^<REF") then return value end
    return nil
end

local function a_elements(arr) return arr:get_elements() end

-- The items of a game array field (T[]) as a Lua sequence, a null item `false`; empty when it cannot be read.
local function elements(obj, name)
    local arr = Safe.field(obj, name)
    if arr == nil then return {} end
    return Safe.items(Safe.try(a_elements, arr))
end

-- augments -----------------------------------------------------------------------------------------------------------

local function get_param(params, id) return params:call(GET_PARAM, id) end

-- Везение's numbers from AbilityParam.AdditionalItemParam: the chances of extra gold and of meat and the
-- smallest and largest sum of gold; nil when any of them cannot be read (a null entry among the sums included).
local function additional(params)
    local p = Safe.field(params, "AdditionalItemParam")
    local cash, meat = number(p, "CashProbability"), number(p, "MeatProbability")
    if cash == nil or meat == nil then return nil end
    local low, high
    for _, info in ipairs(elements(p, "LotteryCashInfos")) do
        local sum = number(info or nil, "Num")
        if sum == nil then return nil end
        if low == nil or sum < low then low = sum end
        if high == nil or sum > high then high = sum end
    end
    if low == nil then return nil end
    return { cash = cash, meat = meat, cash_min = low, cash_max = high }
end

-- AugmentRaw, false for no row, nil when it cannot be read now.
local function read_augment(name)
    local id = NamesGame.enum_value(ABILITY_ID, name)
    if id == nil then return nil end
    local human = Safe.field(Safe.singleton("app.CharacterManager"), "<HumanParam>k__BackingField")
    local params = Safe.field(human, "AbilityParam")
    if params == nil then return nil end
    if name == FORTUITY then
        local found = additional(params)
        return found and { additional = found } or nil
    end
    local ok, row = pcall(get_param, params, id)
    if not ok then return nil end
    if row == nil then return false end
    local v1, v2 = number(row, "Value"), number(row, "Value2")
    if v1 == nil or v2 == nil then return nil end
    return { v1 = v1, v2 = v2 }
end

function HiddenStatsGame.augment(name)
    if type(name) ~= "string" then return nil end
    local found = augments[name]
    if found == nil then
        local ok, raw = pcall(read_augment, name)
        if ok and raw ~= nil then augments[name] = raw end
        found = ok and raw or nil
    end
    return found or nil
end

-- rings --------------------------------------------------------------------------------------------------------------

local function f_name(f) return f:get_name() end
local function f_static(f) return f:is_static() end
local function t_fields(td) return td:get_fields() end

-- app.ItemArmorParam's instance field names without the _Special* ones; nil while the type cannot be read.
local function armor_field_names()
    if armor_names then return armor_names end
    local td = Safe.type(ARMOR_TYPE)
    local names = {}
    for _, f in ipairs(Safe.items(td and Safe.try(t_fields, td))) do
        local name = f and Safe.try(f_name, f)
        if type(name) == "string" and Safe.try(f_static, f) == false and not name:find("^_Special") then
            names[#names + 1] = name
        end
    end
    if #names == 0 then return nil end
    armor_names = names
    return names
end

local function armor_fields(armor)
    local names = armor_field_names()
    if names == nil then return nil end
    local fields = {}
    for _, name in ipairs(names) do
        local v = number(armor, name)
        if v and v ~= 0 then fields[(name:gsub("^_", ""))] = v end
    end
    return fields
end

-- An enum value of 32 bits as the unsigned number it is (a _WeaponId is a hash, and may be read as signed).
local function id32(v)
    local n = Safe.enum(v)
    return n and n & 0xFFFFFFFF
end

-- The row of the array `name` of `obj` whose array `list` (boxed ids) has `id`; nil without one.
local function row_of(obj, name, list, id)
    for _, row in ipairs(elements(obj, name)) do
        for _, one in ipairs(elements(row, list)) do
            if id32(one) == id then return row end
        end
    end
    return nil
end

local function efficacy(im, id)
    local row = row_of(im, "ArmorSpecialEfficacyParam", "ItemIDList", id)
    local rate = number(row, "AttackRate")
    if rate == nil then return nil end
    local kinds, seen, unnamed = {}, {}, 0
    for _, kind in ipairs(elements(row, "CharaIDList")) do
        local chara = Safe.enum(kind)
        local name = chara and text_of(Safe.static("app.GUIBase", GET_NAME, chara))
        if name == nil then
            unnamed = unnamed + 1
        elseif not seen[name] then
            seen[name] = true
            kinds[#kinds + 1] = name
        end
    end
    return { rate = rate, kinds = kinds, unnamed = unnamed }
end

local function always(jewelry)
    local p = Safe.field(jewelry, "AlwaysDamageButStaminaSavingParam")
    local per_sec, cool = number(p, "DamagePerSec"), number(p, "SecDamageCoolTime")
    local cool_dodge = number(p, "SecDamageCoolTimeOnAbsoluteAvoidance")
    if per_sec == nil or cool == nil or cool_dodge == nil then return nil end
    return { per_sec = per_sec, cool = cool, cool_dodge = cool_dodge }
end

local function drop(jewelry, id)
    local mine, after
    for _, s in ipairs(elements(Safe.field(jewelry, "DropUpParam"), "Settings")) do
        local item = Safe.enum(Safe.field(s or nil, "ItemID"))
        if item == id then mine = s elseif item == id + 1 then after = s end
    end
    local rate_up, count_up = number(mine, "DropRateUp"), number(mine, "DropCountUp")
    if rate_up == nil or count_up == nil then return nil end
    return { rate_up = rate_up, count_up = count_up, wins = number(after, "DefeatCount") }
end

-- The JobDataList row whose Job is `job`; nil without a job or such a row.
local function job_row(param, job)
    if job == nil then return nil end
    for _, row in ipairs(elements(param, "JobDataList")) do
        if Safe.enum(Safe.field(row, "Job")) == job then return row end
    end
    return nil
end

local function pickpocket(jewelry, job)
    local p = Safe.field(jewelry, "PickPocketParam")
    local base = number(p, "BaseProbability")
    if base == nil then return nil end
    return { base = base, factor = number(job_row(p, job), "MultipleFactor") }
end

local function rejuv(jewelry, job)
    local row = job_row(Safe.field(jewelry, "RecoverStaminaOnNormalAttackParam"), job)
    local factor, cap = number(row, "MultipleFactor"), number(row, "MaxValue")
    if factor == nil or cap == nil then return nil end
    return { factor = factor, cap = cap }
end

-- The curve's value at x, nil when it cannot be read; x goes as a float, the parameter being a Single.
local function eval(c, x) return finite(Safe.call(c, EVALUATE, x + 0.0)) end

local function same(a, b) return math.abs(a - b) <= 1e-4 end

-- The curve's x range: get_MinTime..get_MaxTime, else CURVE_RANGE.
local function curve_range(c)
    local lo, hi = finite(Safe.call(c, "get_MinTime")), finite(Safe.call(c, "get_MaxTime"))
    if lo == nil or hi == nil or hi <= lo then return CURVE_RANGE[1], CURVE_RANGE[2] end
    return lo, hi
end

-- Where the curve stops giving what `left(value)` holds for, between a (where it holds, as a rule) and b (where it does
-- not; on either side of a): the first x past it, within EDGE, by at most EDGE_TRIES halvings (where floats are coarser
-- than EDGE it would never get there); nil when the curve does not answer meanwhile or that x is not reached. The value
-- at the x it gives is one `left` does not hold for: b moves only to such points. When `left` does not hold at a either
-- (steps_of's second call at a sharp step), the x given is within EDGE of a.
local function halve(c, a, b, left)
    for _ = 1, EDGE_TRIES do
        if math.abs(b - a) <= EDGE then break end
        local mid = (a + b) / 2
        local v = eval(c, mid)
        if v == nil then return nil end
        if left(v) then a = mid else b = mid end
    end
    if math.abs(b - a) > EDGE then return nil end
    return b
end

-- An x to a hundredth.
local function hundredths(x) return math.floor(x * 100 + 0.5) / 100 end

-- The steps of runs (each { y, first, last }): nil unless the curve is flat steps whose first value is not 0, whose
-- last value is 0 with no 0 before it, and that are at most MAX_STEPS. Each step is checked: it spans
-- more than one point of the scan (one point cannot tell a step from a ramp); where its value ends is found; and the
-- curve gives the next run's value within TRANSITION of there. The game's steps end in short ramps (Brawn 20 → 10
-- over 0.008, Proximity 20 → 10 over 0.094); a longer ramp, or a narrow step hidden between two points of a coarse
-- scan, gives no steps. The edge shown is where the value ends, to a hundredth.
local function steps_of(c, runs)
    local n = #runs - 1
    if n < 1 or n > MAX_STEPS or not same(runs[#runs].y, 0) then return nil end
    local steps = {}
    for i = 1, n do
        local run, next_run = runs[i], runs[i + 1]
        if same(run.y, 0) or not (run.last > run.first) then return nil end
        local ended = halve(c, run.last, next_run.first, function(v) return same(v, run.y) end)
        -- where next_run's value begins: the curve gives it there (b of the halving always does)
        local begun = ended and halve(c, ended, next_run.first, function(v) return not same(v, next_run.y) end)
        if begun == nil or begun - ended > TRANSITION then return nil end
        steps[i] = { y = run.y, to = hundredths(ended) }
    end
    return steps
end

-- CurveRaw of a via.AnimationCurve (the header's `curve`), nil when no point can be read.
local function curve_of(c)
    local lo, hi = curve_range(c)
    local step = math.max(CURVE_STEP, (hi - lo) / CURVE_POINTS)
    local count = math.ceil((hi - lo) / step - 1e-9)
    local runs, top, whole = {}, nil, true
    -- the points lo, lo + step, ..., hi, and one past hi: a step that ends with the range shows its end
    for i = 0, count + 1 do
        local x = i <= count and math.min(lo + step * i, hi) or hi + step
        local y = eval(c, x)
        if y == nil then
            whole = false
        else
            if i <= count and (top == nil or y > top) then top = y end
            local run = runs[#runs]
            if run and same(run.y, y) then
                run.last = x
            elseif #runs < MAX_STEPS + 1 then
                runs[#runs + 1] = { y = y, first = x, last = x }
            else
                whole = false  -- more steps than a line shows (the last run is the 0 after them): no steps
            end
        end
    end
    if top == nil then return nil end
    return { top = top, steps = whole and steps_of(c, runs) or nil }
end

local function curve(jewelry, special)
    if special == 0 then return nil end
    for _, param in ipairs(elements(jewelry, "_JewelryParameters")) do
        if Safe.enum(Safe.field(param, "_Type")) == special then
            return curve_of(Safe.field(param, "Curve"))
        end
    end
    return nil
end

-- The item, false when the table has no such id, nil when it cannot be read now.
local function item_of(id)
    local dict = Safe.call(Safe.singleton("app.ItemManager"), "get_ItemDataDict")
    local has = Safe.call(dict, "ContainsKey", id)
    if has == false then return false end
    if has ~= true then return nil end
    return Safe.call(dict, "get_Item", id)
end
HiddenStatsGame.item = item_of

-- RingRaw, false when the item is not a ring (or not in the table), nil when it cannot be read now.
local function read_ring(id, job)
    local item = item_of(id)
    if not item then return item end
    local equip = Safe.call(item, "get_EquipParam")
    if Safe.enum(Safe.field(equip, "_EquipCategory")) ~= JEWELRY then return false end
    local armor = Safe.call(item, "get_ArmorParam")
    local special = Safe.enum(Safe.field(armor, "_Special"))
    local v1, v2, v3 = number(armor, "_SpecialValue"), number(armor, "_SpecialValue2"), number(armor, "_SpecialValue3")
    if special == nil or v1 == nil or v2 == nil or v3 == nil then return nil end
    local fields = armor_fields(armor)
    if fields == nil then return nil end
    local im = Safe.singleton("app.ItemManager")
    local jewelry = Safe.field(im, JEWELRY_DATA)
    return {
        special = special, v1 = v1, v2 = v2, v3 = v3, fields = fields,
        efficacy = efficacy(im, id),
        always = special == ALWAYS and always(jewelry) or nil,
        drop = special == DROP and drop(jewelry, id) or nil,
        pickpocket = special == PICKPOCKET and pickpocket(jewelry, job) or nil,
        rejuv = special == REJUV and rejuv(jewelry, job) or nil,
        curve = curve(jewelry, special),
    }
end

function HiddenStatsGame.ring(id, job)
    if math.type(id) ~= "integer" then return nil end
    job = math.type(job) and math.tointeger(job) or nil
    local key = id .. "|" .. tostring(job)
    local found = rings[key]
    if found == nil then
        local ok, raw = pcall(read_ring, id, job)
        if ok and raw ~= nil then rings[key] = raw end
        found = ok and raw or nil
    end
    return found or nil
end

-- weapons and armour -------------------------------------------------------------------------------------------------

-- GearRaw's `health` of a curve (the header says of which shape); two asks for a curve that gives nothing.
local function threshold_of(c)
    local lo, hi = curve_range(c)
    if not (same(lo, 0) and same(hi, 100)) then return nil end
    local low, high = eval(c, 0), eval(c, 100)
    if low == nil or high == nil or same(low, high) then return nil end
    -- walked from the end that gives the most to the other
    local first, way, top = 0, 1, low
    if high > low then first, way, top = 100, -1, high end
    local held, past = first, nil     -- the last x that gives it, the first that does not
    for i = 1, 100 do
        local x = first + way * i
        local y = eval(c, x)
        if y == nil then return nil end
        if past == nil and same(y, top) then
            held = x
        elseif past == nil then
            past = x                  -- it may be on the way down
        elseif math.abs(y) > SLOPE * top then
            return nil
        end
    end
    if held == first or past == nil then return nil end
    local edge = halve(c, held, past, function(v) return same(v, top) end)
    if edge == nil then return nil end
    edge = hundredths(edge)
    if way > 0 then return { add = top, to = edge } end
    return { add = top, from = edge }
end

-- The value of WeaponAdditionalDataDict whose _WeaponId is `key`; nil for a weapon without a rule of its own.
local function own_rule(im, key)
    for _, entry in ipairs(elements(Safe.call(im, "get_WeaponAdditionalDataDict"), "_entries")) do
        local value = Safe.field(entry, "value")
        if value ~= nil and id32(Safe.field(value, "_WeaponId")) == key then return value end
    end
    return nil
end

local function gold_of(im)
    local p = Safe.call(im, "get_Wp10_003_00Param")
    local rows = elements(p, "_Elements")
    if #rows ~= GOLD_ROWS then return nil end
    local found = { limit = number(p, "_ChangeLimitTotalGold"), rest = number(p, "_DefaultGold") }
    for i, row in ipairs(rows) do
        local chance, gold = number(row, "_Probability"), number(row, "_Gold")
        if chance == nil or gold == nil then return nil end
        found[i] = { chance = chance, gold = gold }
    end
    return found
end

-- { [name] = v }, nil without v.
local function part(name, v) return v and { [name] = v } or nil end

local function read_weapon(im, id, weapon)
    local key = id32(Safe.field(weapon, "_WeaponId"))
    if key == nil then return nil end
    local own, stun = own_rule(im, key), number(weapon, "_StrikeStore")
    return {
        v1 = number(own, "SpecialValue1"), v2 = number(own, "SpecialValue2"),
        health = own and threshold_of(Safe.field(own, "Curve")) or nil,
        efficacy = part("rate", number(row_of(im, "WeaponSpecialEfficacyParam", "WeaponIDList", key), "AttackRate")),
        stun = stun ~= 0 and stun or nil,
        gold = id == GOLD_CENSER and gold_of(im) or nil,
        glow = id == GLOWING_DAGGERS and part("range", number(Safe.call(im, "get_DowsingParam"), "_Range")) or nil,
    }
end

local function read_armor(im, id, armor)
    local special, v1 = Safe.enum(Safe.field(armor, "_Special")), number(armor, "_SpecialValue")
    if special == nil or v1 == nil then return nil end
    local data = Safe.call(im, "get_ArmorAdditionalData")
    local row = row_of(data, "_ArmorCharaSpecialDefenceParameters", "ItemIDList", id)
    local all = Safe.field(row, "IsAllRDLCharaID") == true
    return { special = special, v1 = v1, aura = all and part("rate", number(row, "ReduceRate")) or nil }
end

-- GearRaw, false when the item is neither a weapon nor armour (or not in the table), nil when it cannot be read now.
local function read_gear(id)
    local item = item_of(id)
    if not item then return item end
    local im, weapon = Safe.singleton("app.ItemManager"), Safe.call(item, "get_WeaponParam")
    if weapon ~= nil then return read_weapon(im, id, weapon) end
    local armor = Safe.call(item, "get_ArmorParam")
    if armor == nil or Safe.enum(Safe.field(armor, "_EquipCategory")) == JEWELRY then return false end
    return read_armor(im, id, armor)
end

function HiddenStatsGame.gear(id)
    if math.type(id) ~= "integer" then return nil end
    local found = gear[id]
    if found == nil then
        local ok, raw = pcall(read_gear, id)
        if ok and raw ~= nil then gear[id] = raw end
        found = ok and raw or nil
    end
    return found or nil
end

return HiddenStatsGame
