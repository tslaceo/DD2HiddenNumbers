-- An enemy kind's part tables: the multiplier per damage type of its main body and of its head and weak-spot parts, in
-- the state the enemy is in now for the enemy plate and the signs at the boss, and in every state it has for the
-- journal. The kind is the CharaID (Actor.chara_id), never the game object's name. Read-only, every game access under
-- Safe.
--
--   EnemyTable.read(character, chara_id, t) -> Table | nil
--     Table = { chara_id: integer, state: string | nil, body: { [jt] = number },
--               parts: { { kind: "weak" | "head", mult: { [jt] = number } } },
--               weak: { { no: integer, part: "head" | "body" | "other" | nil, mult: { [jt] = number } } } }
--     t: seconds. The game is read when the kind's last read, good or not, is READ_EVERY old (or later than t: a clock
--     that went back); in between, and when the read fails, the last good Table of the kind is given, nil when there
--     is none. Without a CharaID, nil and nothing is read; without a character or a time, the last good Table and
--     nothing is read.
--     The path: character:get_DamageCalculator():get_RegionStatusCtrl(); state its get_PrioStatusId() ("Normal",
--     "Angry", "Flight", "Down", ...). The region numbers are those of the state in use only: the state of
--     get_RegionStatusDataProp():get_IntermediateRegionStatusParams() whose get_StatusId() is the PrioStatusId, its
--     get_IntermediateRegionParams (the Wight's Normal lists r0-r3, its Down only r2 and r3; another state's numbers
--     could bring that state's values in, if getActiveRegionParam falls back to it). Each is asked of
--     getActiveRegionParam. No state, or none of that name, is a failed read. Never the prefab's template
--     RegionStatusCtrl.Data (a trap: it is not the table in use).
--     jt: Slash, Blow, Shoot from _DamageAdjustRatePys[0..2]; Magic, Fire, Ice, Thunder, Light from
--     _DamageAdjustRateMgc[0..4]. Read through the part's getters, which give plain numbers, else from the fields
--     (arrays of boxed Singles, read by their ToString). A type without a finite number is left out.
--     body: the part of RegionType Body with the smallest RegionNo, whatever its values. With none, the Other part
--     without the WeakRegion flag with the smallest RegionNo, else the Other part with it with the smallest (the
--     Ghoul's main parts are Other); an Other part that takes no damage, every number it gives 0, is passed over
--     unless every Other part is so (the Fallen dragon's parts 0, 1 and 7-11). Empty when there is none of these.
--     parts: one entry per kind, "weak" then "head", each the largest value per type of its parts. "weak" is a part
--     with the WeakRegion flag (_Attr bit 256) whatever its type, "head" a Head part without it; a Body or Other part
--     with the flag is also a body candidate, Other parts without it are left out.
--     weak: the parts with the WeakRegion flag one by one, in the table's order, each with its RegionNo, its type and
--     its own values (a kind may have several that differ: the Cyclops's head and its three others).
--     A read counts when at least one part gives a number. Plain numbers and strings only.
--   EnemyTable.cached(chara_id) -> Table | nil   the last good Table of the kind, reading nothing
--   EnemyTable.learn(character, chara_id, t, note)   reads the kind's Tables of all its states for `usual`, from the
--     lists the states have of their own parts (each such part is the one in use while the enemy is in that state), so
--     that it does not matter which one it is in: "Normal" first, then the others in the game's order, one state a
--     call and one call a time `t`: a hit pays for a state's parts, never for all of them (the Cyclops has 34). Then
--     nothing is read of the kind any more. After a read that gave nothing the next is made READ_EVERY s later, and
--     after LEARN such reads the kind is given up. Neither `cached` nor when `read` reads next changes. note(chara_id,
--     ms, Table|nil), optional: called after each read, with the time it took by os.clock.
--   EnemyTable.usual(chara_id) -> Table | nil   what `learn` has read so far: the Table of the state "Normal" (of the
--     first one the kind lists, without that one), nil before; with two fields more:
--     all: every part of the state that gives a number, { no, type, attr, weak, mult, part = "head" | "body" | "other"
--       | nil, shot_up = whether its _Attr has the bit ShootOnRankUp }
--     others: the Tables of the kind's other states read so far, each with `all`. A state may list some of the parts
--       only (the Wight's Down has two of four): the others are as in the usual one then
--   EnemyTable.peek(character, chara_id) -> Table | nil
--     the Table read now from the character, as above, for the debug collector (game/collector.lua): kept nowhere,
--     neither the kind's last Table nor its read time change, so that what the plate shows does not hang on it; nil
--     when the read fails, and nil with nothing read without a character or a CharaID
--   EnemyTable.part(param, no) -> { no, type, attr, weak, mult } | nil
--     one app.IntermediateRegionParam as the read above reads it, for the debug collector (game/collector.lua): its
--     RegionNo (else `no`), RegionType and _Attr as integers, weak its WeakRegion bit, mult as above (empty when it
--     gives no number); nil without a part. Plain values only.
--   EnemyTable.reset()   forgets everything (a new world)
local Safe = require("DD2DamageMeter/game/safe")

local EnemyTable = {}

local READ_EVERY = 1     -- s between two reads of one kind
local LEARN = 3          -- reads for the journal that gave nothing, after which a kind is given up
local MAX_STATES = 16    -- states looked through (the Griffin has 5)
local MAX_REGIONS = 64   -- region numbers asked (the Griffin has 16 parts, the Chimera about 30)

local ACTIVE = "getActiveRegionParam(System.Int32)"
local PYS = "getDamageAdjustRatePys(app.AttackUserData.AttrPhysicsEnum)"
local MGC = "getDamageAdjustRateMgc(app.AttackUserData.ElementType)"
local PHYS = { [0] = "Slash", "Blow", "Shoot" }                         -- AttrPhysicsEnum 0..2
local MAGIC = { [0] = "Magic", "Fire", "Ice", "Thunder", "Light" }      -- ElementType 0..4; Dark has no column
local HEAD, BODY, OTHER = 0, 1, 2   -- app.IntermediateRegionParam.RegionTypeEnum
local WEAK_REGION = 256   -- IntermediateRegionParam.AttributeFlags.WeakRegion_SE_Effect_Ability
local SHOT_UP = 4         -- .ShootOnRankUp
local KINDS = { "weak", "head" }
local USUAL = "Normal"    -- the state an enemy is in while nothing is done to it
local PART = { [HEAD] = "head", [BODY] = "body", [OTHER] = "other" }

local tables = {}    -- chara_id -> the last good Table
local read_at = {}   -- chara_id -> t of the last read, good or not
local learned = {}   -- chara_id -> what EnemyTable.learn did: { usual = Table, read = { [state] = true }, failed =
                     --   reads that gave nothing, at = the last t, after = how long after it the next is made, done }

function EnemyTable.reset()
    tables, read_at, learned = {}, {}, {}
end

local function finite(x)
    if type(x) ~= "number" or x ~= x or x == math.huge or x == -math.huge then return nil end
    return x
end

local function whole(x)
    if type(x) ~= "number" then return nil end
    return math.tointeger(x)
end

local function region_no(param)
    local no = whole(Safe.call(param, "get_RegionNo"))
    if no == nil then no = whole(Safe.field(param, "_RegionNo")) end
    return no
end

-- The states of the table in use, and the parts one of them lists.
local function states_of(rsc)
    local data = Safe.call(rsc, "get_RegionStatusDataProp")
    return Safe.list(Safe.call(data, "get_IntermediateRegionStatusParams"), MAX_STATES)
end

local function params_of(state)
    return Safe.list(Safe.call(state, "get_IntermediateRegionParams"), MAX_REGIONS)
end

-- The region numbers the state named `state` lists in the table in use, each once; nil when no state has that name.
local function region_numbers(rsc, state)
    for _, s in ipairs(states_of(rsc)) do
        if s and Safe.call(s, "get_StatusId") == state then
            local out, seen = {}, {}
            for _, param in ipairs(params_of(s)) do
                local no = param and region_no(param) or nil
                if no ~= nil and not seen[no] then
                    seen[no] = true
                    out[#out + 1] = no
                end
            end
            return out
        end
    end
    return nil
end

-- A Single of a field array: boxed in the game, its ToString the number.
local function single(v)
    if type(v) == "table" or type(v) == "userdata" then v = tonumber(Safe.call(v, "ToString")) end
    return finite(v)
end

-- The part's rates into `mult`, named by `names` (index 0..n): the getter, else the field array.
local function rates(param, getter, field, names, mult)
    local items = nil
    for i = 0, #names do
        local v = finite(Safe.call(param, getter, i))
        if v == nil then
            items = items or Safe.list(Safe.field(param, field), #names + 1)
            v = single(items[i + 1])
        end
        if v ~= nil then mult[names[i]] = v end
    end
end

-- The part's multipliers by type.
local function mults(param)
    local mult = {}
    rates(param, PYS, "_DamageAdjustRatePys", PHYS, mult)
    rates(param, MGC, "_DamageAdjustRateMgc", MAGIC, mult)
    return mult
end

-- The part with these multipliers: its type, flags and number read now.
local function described(param, no, mult)
    local kind = Safe.enum(Safe.call(param, "get_RegionType"))
    if kind == nil then kind = Safe.enum(Safe.field(param, "_RegionType")) end
    local attr = Safe.enum(Safe.field(param, "_Attr"))
    return { no = region_no(param) or no, type = kind, attr = attr, weak = attr ~= nil and (attr & WEAK_REGION) ~= 0,
        mult = mult }
end

function EnemyTable.part(param, no)
    if param == nil then return nil end
    return described(param, no, mults(param))
end

-- The same of a part to make a Table of; nil when there is none or it gives no number (then nothing more of it is
-- read).
local function read_part(param, no)
    if param == nil then return nil end
    local mult = mults(param)
    if next(mult) == nil then return nil end
    return described(param, no, mult)
end

-- Whether every number of `mult` is 0: a part that takes no damage.
local function no_damage(mult)
    for _, v in pairs(mult) do
        if v ~= 0 then return false end
    end
    return true
end

-- How `p` stands as the body, the smaller first: 1 a Body part, 2 an Other part without the weak flag, 3 a weak Other
-- part, 4 and 5 such Other parts that take no damage; nil when it is none.
local function body_rank(p)
    if p.type == BODY then return 1 end
    if p.type ~= OTHER then return nil end
    local r = p.weak and 3 or 2
    if no_damage(p.mult) then r = r + 2 end
    return r
end

local function merge(by_kind, kind, mult)
    local into = by_kind[kind]
    if into == nil then
        into = {}
        by_kind[kind] = into
    end
    for jt, v in pairs(mult) do
        if into[jt] == nil or v > into[jt] then into[jt] = v end
    end
end

-- The Table of a state with these parts; nil without any.
local function table_of(id, state, list)
    if #list == 0 then return nil end
    local body, rank, by_kind, weak = nil, nil, {}, {}
    for _, p in ipairs(list) do
        local r = body_rank(p)
        if r ~= nil and (body == nil or r < rank or (r == rank and p.no < body.no)) then body, rank = p, r end
        if p.weak then
            merge(by_kind, "weak", p.mult)
            weak[#weak + 1] = { no = p.no, part = PART[p.type], mult = p.mult }
        elseif p.type == HEAD then
            merge(by_kind, "head", p.mult)
        end
    end
    local parts = {}
    for _, kind in ipairs(KINDS) do
        if by_kind[kind] then parts[#parts + 1] = { kind = kind, mult = by_kind[kind] } end
    end
    return { chara_id = id, state = state, body = body and body.mult or {}, parts = parts, weak = weak }
end

local function control_of(character)
    return Safe.call(Safe.call(character, "get_DamageCalculator"), "get_RegionStatusCtrl")
end

local function read(character, id)
    local rsc = control_of(character)
    local state = Safe.call(rsc, "get_PrioStatusId")
    if type(state) ~= "string" or state == "" then return nil end
    local list = {}
    for _, no in ipairs(region_numbers(rsc, state) or {}) do
        list[#list + 1] = read_part(Safe.call(rsc, ACTIVE, no), no)
    end
    return table_of(id, state, list)
end

function EnemyTable.read(character, chara_id, t)
    if math.type(chara_id) ~= "integer" then return nil end
    local kept = tables[chara_id]
    if character == nil or finite(t) == nil then return kept end
    local last = read_at[chara_id]
    if last ~= nil and t >= last and t - last < READ_EVERY then return kept end
    read_at[chara_id] = t
    local found = Safe.try(read, character, chara_id)
    if found == nil then return kept end
    tables[chara_id] = found
    return found
end

-- The next state to read for `l`: the usual one, else the first one not read yet, its name, and whether there are more
-- after it; nil when there is none.
local function next_state(rsc, l)
    local state, name, n = nil, nil, 0
    for _, s in ipairs(states_of(rsc)) do
        local id = s and Safe.call(s, "get_StatusId")
        if type(id) == "string" and id ~= "" and not l.read[id] then
            n = n + 1
            if n == 1 or id == USUAL then state, name = s, id end
        end
    end
    return state, name, n > 1
end

-- The parts a state lists, and those it does not as the usual one has them (`all`, nil for that one itself).
local function listed_parts(state, all)
    local list, there = {}, {}
    for _, param in ipairs(params_of(state)) do
        local p = read_part(param)
        if p ~= nil and p.no ~= nil then
            p.part, p.shot_up = PART[p.type], p.attr ~= nil and (p.attr & SHOT_UP) ~= 0
            list[#list + 1], there[p.no] = p, true
        end
    end
    for _, p in ipairs(#list > 0 and all or {}) do
        if not there[p.no] then list[#list + 1] = p end
    end
    return list
end

-- One more state of the kind into `l`; what was read of it, nil for nothing.
local function learn_one(character, id, l)
    local state, name, more = next_state(control_of(character), l)
    if state == nil then return nil end
    local list = listed_parts(state, l.usual and l.usual.all)
    local found = table_of(id, name, list)
    if found == nil and l.usual == nil then return nil end -- the usual one is tried again
    l.read[name], l.done = true, not more
    if found == nil then return nil end
    found.all = list
    if l.usual == nil then
        found.others, l.usual = {}, found
    else
        l.usual.others[#l.usual.others + 1] = found
    end
    return found
end

function EnemyTable.learn(character, chara_id, t, note)
    if character == nil or math.type(chara_id) ~= "integer" or finite(t) == nil then return end
    local l = learned[chara_id]
    if l == nil then
        l = { read = {}, failed = 0 }
        learned[chara_id] = l
    end
    if l.done or l.at ~= nil and t >= l.at and (t == l.at or t - l.at < l.after) then return end
    local c0 = note and os.clock()
    local found = Safe.try(learn_one, character, chara_id, l)
    l.at, l.after = t, found and 0 or READ_EVERY
    if found == nil then
        l.failed = l.failed + 1
        l.done = l.done or l.failed >= LEARN
    end
    if note then note(chara_id, (os.clock() - c0) * 1000, found) end
end

function EnemyTable.peek(character, chara_id)
    if character == nil or math.type(chara_id) ~= "integer" then return nil end
    return Safe.try(read, character, chara_id)
end

function EnemyTable.cached(chara_id)
    if math.type(chara_id) ~= "integer" then return nil end
    return tables[chara_id]
end

function EnemyTable.usual(chara_id)
    local l = learned[chara_id]
    return l and l.usual or nil
end

return EnemyTable
