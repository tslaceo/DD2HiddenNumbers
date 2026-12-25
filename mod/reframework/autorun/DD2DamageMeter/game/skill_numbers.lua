-- The numbers of the skills' cards (skill_rows.lua), read from the game's own tables. Read-only: every game access under
-- Safe, no hooks; never raises. Nothing of the game's is kept between two calls, only numbers.
--
--   SkillNumbers.read(kind, id, form, chara_id) -> raw | nil      the numbers SkillRows.card writes that card with; nil
--     for a skill without a card (SkillRows.has)
--       kind, id, form: as SkillRows.card takes them; chara_id: the app.CharacterID of the character the screen shows,
--       for the numbers that are the character's own (HiddenScreens.calculator)
--       raw: { [key] = number | { share = number } } by the keys of SkillRows.needs. The same table for as long as the
--       numbers are the same; it is not to be changed by the caller
--     A skill is read once a world. A number that cannot be read, or cannot be what the game gives (every one of them is
--     finite and above zero; only the least a share takes can be 0: there is none), is what it was in the game's build
--     26256634, or missing when nothing can stand in for it; it is asked for again once in RETRY seconds, TRIES times
--     in all. The character's own are read anew that often for as long as they are asked for, and at once for another
--     character.
--   SkillNumbers.reset()      forgets all of it: a new world
--   SkillNumbers.clock        a function that gives seconds
--
-- Where they are: app.CharacterManager's <HumanParam>k__BackingField (app.HumanParameter) has
--   StaminaParam.ConsumeParameters, a list a vocation, each with Parameters: ID, Type (0: Value is taken, 1: Rate, a
--     share of the maximum; both below zero), Value, Rate, MinValue (the least a share takes, below zero; 0 without
--     one). Two IDs stand there twice (4013, 5210): the game looks for the first one;
--   JobParam: Job01Parameter .. Job10Parameter, the rest of a key's way from there (skill_rows_data.lua);
--   ActionParam.HealAmountParam: what a healing magick heals by.
-- A magick's projectile: the player's <ShellRequest>k__BackingField.<DataListProp>k__BackingField._ShellParamDataArray,
--   the entry of all the magicks (_ResourceIDHash) -> _Data.ShellParams, the app.ShellParam with the _ShellParamIdHash.
local Safe = require("DD2DamageMeter/game/safe")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")
local SkillRows = require("DD2DamageMeter/skill_rows")

local SkillNumbers = {}

SkillNumbers.clock = os.clock

local RETRY, TRIES = 1, 5
local EVALUATE = "evaluate(System.Single)"
local MAGICKS = 560147732        -- _ResourceIDHash of the magicks' projectiles
local MAX_ITEMS = 1024           -- entries of one of the game's lists looked at
local VALUE, RATE = 0, 1         -- the Type of an entry of the stamina table
local LEAST = "-Stamina.%d.MinValue"    -- the key of a share's least amount

local numbers = {}   -- key -> the number read
local stamina = nil  -- the entries of the stamina table read: ID -> number | { share }, LEAST of an ID -> number | 0
local cards = {}     -- "kind:id:form" -> { raw, at, tries, done, own, who }

function SkillNumbers.reset()
    numbers, stamina, cards = {}, nil, {}
end

-- A Single as a number: one of a list comes boxed, its ToString the number. nil unless it is finite and above zero.
local function positive(v)
    if type(v) == "table" or type(v) == "userdata" then v = tonumber(Safe.call(v, "ToString")) end
    if type(v) ~= "number" or v ~= v or v <= 0 or v == math.huge then return nil end
    return v
end

local function below_zero(v)
    return type(v) == "number" and positive(-v) or nil
end

local function human_param()
    return Safe.field(Safe.singleton("app.CharacterManager"), "<HumanParam>k__BackingField")
end

-- the stamina ---------------------------------------------------------------------------------------------------------

local function taken(entry)
    local kind = Safe.enum(Safe.field(entry, "Type"))
    if kind == VALUE then return below_zero(Safe.field(entry, "Value")) end
    local share = kind == RATE and below_zero(Safe.field(entry, "Rate"))
    return share and { share = share } or nil
end

-- The least a share takes: 0 when the entry has none, nil when that cannot be read.
local function least(entry)
    local v = Safe.field(entry, "MinValue")
    return v == 0 and 0 or below_zero(v)
end

-- The whole table, nil while there is nothing in it.
local function read_stamina()
    local found = {}
    for _, list in ipairs(Safe.list(Safe.field(Safe.field(human_param(), "StaminaParam"), "ConsumeParameters"))) do
        for _, entry in ipairs(list and Safe.list(Safe.field(list, "Parameters"), MAX_ITEMS) or {}) do
            local id = entry and Safe.enum(Safe.field(entry, "ID"))
            if id and found[id] == nil then
                local takes = taken(entry)
                found[id] = takes or false
                if type(takes) == "table" then found[LEAST:format(id)] = least(entry) end
            end
        end
    end
    return next(found) ~= nil and found or nil
end

-- the vocations' parameters ---------------------------------------------------------------------------------------------

-- A hash as the game's code has it: 32 bits, never below zero.
local function hash_of(v)
    local hash = Safe.enum(v)
    return hash and hash & 0xFFFFFFFF
end

local function with_hash(list, field, hash)
    for _, item in ipairs(Safe.list(list, MAX_ITEMS)) do
        if item and hash_of(Safe.field(item, field)) == hash then return item end
    end
    return nil
end

local function read_shell(hash)
    local player = Safe.call(Safe.singleton("app.CharacterManager"), "get_ManualPlayer")
    local list = Safe.field(Safe.field(player, "<ShellRequest>k__BackingField"), "<DataListProp>k__BackingField")
    local magicks = with_hash(Safe.field(list, "_ShellParamDataArray"), "_ResourceIDHash", MAGICKS)
    return with_hash(Safe.field(Safe.field(magicks, "_Data"), "ShellParams"), "_ShellParamIdHash", hash)
end

-- The number a key of skill_rows_data.lua leads to, nil when it cannot be read or cannot be. `met`: the projectiles
-- found in this call.
local function follow(key, met)
    local below, way = key:match("^(-?)(.*)$")
    local before, x = way:match("^(.-)%(([%d.]+)%)$")
    local hash, rest = way:match("^Shell%.(%d+)%.(.*)$")
    local at
    if hash then
        met[hash] = met[hash] or { it = read_shell(tonumber(hash)) }
        at, way = met[hash].it, rest
    else
        at = Safe.field(human_param(), "JobParam")
    end
    for step in (before or way):gmatch("[^.]+") do
        if at == nil then return nil end
        local place = math.tointeger(tonumber(step))
        if place then
            at = Safe.list(at, place + 1)[place + 1] or nil
        else
            at = Safe.field(at, step)
        end
    end
    if x then at = Safe.call(at, EVALUATE, tonumber(x) + 0.0) end
    if below ~= "" then return below_zero(at) end
    return positive(at)
end

-- the character's own -------------------------------------------------------------------------------------------------

-- What Anodyne's healing is counted from, with what it was in the build.
local ANODYNE, ANODYNE_BUILD = "Job03Parameter.AnodyneParam.HealActionRate", 0.135
local HEAL = { FixedAmount = 125, FixedAmountRate = 0.1, CorrectionAmountRate = 0.0001, RealCorrectionAmountRate = 0.5 }
local LIGHT = 4                  -- app.AttackUserData.ElementType
local RECOVERY = "Job03_01"      -- the augment that raises the healing of the one healed, by v1 %
local MAGICK_PARTS = { "<BasicMagicAttack>k__BackingField", "<AdditionalMagicAttack>k__BackingField",
    "<RightWeaponMagicAttack>k__BackingField", "<LeftWeaponMagicAttack>k__BackingField",
    "<ArmorMagicAttack>k__BackingField" }

local function finite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

-- The factor of the light in one of the status's lists by element; it can be 0.
local function of_light(status, field)
    local v = Safe.list(Safe.field(status, field), LIGHT + 1)[LIGHT + 1]
    if type(v) == "table" or type(v) == "userdata" then v = tonumber(Safe.call(v, "ToString")) end
    return finite(v) and v or nil
end

-- The magick a healing is counted from: all of the magick attack with the light in it.
local function magick_of(chara_id)
    local status = Safe.call(HiddenScreens.calculator(chara_id), "calcAttackDefenceWithEquipmentAndBuff")
    local times = of_light(status, "<ElementAttackMultipleFactor>k__BackingField")
    local more = of_light(status, "<ElementAttackAddFactor>k__BackingField")
    if times == nil or more == nil then return nil end
    local sum = 0
    for _, part in ipairs(MAGICK_PARTS) do
        local v = Safe.field(status, part)
        if not finite(v) then return nil end
        sum = sum + v
    end
    return sum * times + more
end

-- What Anodyne gives its healer in a second (app.Human.getHealAmount): by the magick and by the health of the one healed.
local function healing(chara_id)
    if chara_id == nil then return nil end
    local magick, health = magick_of(chara_id), positive(HiddenScreens.max_health(chara_id))
    if magick == nil or health == nil then return nil end
    local param, by = Safe.field(Safe.field(human_param(), "ActionParam"), "HealAmountParam"), {}
    for name, build in pairs(HEAL) do by[name] = positive(Safe.field(param, name)) or build end
    local rate = follow(ANODYNE, {}) or ANODYNE_BUILD
    local heal = rate * (health * (by.FixedAmountRate + magick * by.CorrectionAmountRate)
        + magick * by.RealCorrectionAmountRate + by.FixedAmount)
    local worn = HiddenScreens.worn(chara_id)
    local augment = worn and worn[RECOVERY] and HiddenStatsGame.augment(RECOVERY)
    if augment and finite(augment.v1) then heal = heal * (1 + augment.v1 / 100) end
    return positive(heal)
end

-- reading -------------------------------------------------------------------------------------------------------------

local function live(key, met)
    if numbers[key] == nil then
        if type(key) == "number" or key:find("^%-Stamina%.") then
            if stamina == nil and not met.stamina then
                met.stamina = true
                stamina = read_stamina()
            end
            numbers[key] = stamina and stamina[key] or nil
        else
            numbers[key] = follow(key, met)
        end
    end
    return numbers[key]
end

local function same(a, b)
    for key, v in pairs(a) do
        local w = b[key]
        if type(v) == "table" and type(w) == "table" then v, w = v.share, w.share end
        if v ~= w then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function due(last, t)
    return t < last or t - last >= RETRY
end

local function read(card, needs, chara_id)
    local raw, met, whole, own = {}, {}, true, false
    for _, need in ipairs(needs) do
        if need.key == "heal" then
            local ok, heal = pcall(healing, chara_id)
            raw.heal, own = ok and heal or nil, true
        else
            local v = live(need.key, met)
            if v == nil then v, whole = need.build, false end
            raw[need.key] = v
        end
    end
    card.tries = card.tries + 1
    card.own, card.who = own, chara_id
    card.done = not own and (whole or card.tries >= TRIES)
    if card.raw == nil or not same(card.raw, raw) then card.raw = raw end
end

function SkillNumbers.read(kind, id, form, chara_id)
    if not SkillRows.has(kind, id) then return nil end
    if form ~= 2 and form ~= 3 then form = 1 end
    local key = kind .. ":" .. id .. ":" .. form
    local card, t = cards[key], SkillNumbers.clock()
    if card and (card.done or not due(card.at, t) and (not card.own or card.who == chara_id)) then return card.raw end
    if card == nil then
        card = { tries = 0 }
        cards[key] = card
    end
    card.at = t
    read(card, SkillRows.needs(kind, id, form), chara_id)
    return card.raw
end

return SkillNumbers
