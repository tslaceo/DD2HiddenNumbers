-- What the row of signs under the boss bar says (ui/boss_signs.lua draws it): where to hit the boss and how much more
-- that does, which elements and which weapons work best and worst on him, and the one status worth watching. Pure
-- Lua: no game access, no drawing, no texts.
--
--   SignsModel.build(tbl, buildup, t, settings) -> Signs | nil
--     tbl = the boss's Table in the state he is in now (EnemyTable.read, game/enemy_table.lua) | nil;  buildup = the
--     rows of Buildup.read (game/buildup.lua) | nil;  t = the frame's time (s, the clock Buildup.read had);
--     nil when nothing of it is left to say
--   Signs = { place = Place | nil, weak = { jt }, weak_weapon = jt | nil, resist = { jt }, resist_weapon = jt | nil,
--       status = Status | nil }
--   Place = { kind = "head" | "heart" | "spot", times }   his weak part: of several the one where a melee hit does the
--     most against his body, the smaller one of Slash and Blow (so that it promises neither weapon too much), on a tie
--     a head. None under PLACE_FROM times, nor while one of the four values is not known. kind: a Head part; the open
--     heart of a dragon (the weak part of the state "HeartExposure"); any other: the game has no names for its parts.
--     times = how many times as much such a hit does there as on the body, to one decimal, whole from WHOLE on; with
--     several weak parts of that kind from PLACE_FROM on, the smallest of them: the word does not say which one is
--     meant, so the number holds for each.
--   weak, resist: the elements (ELEMENTS) that stand out from the others, not from ×1: a boss takes less than ×1 of
--     nearly everything on his body and more on his weak part, and the player can only choose among what there is. What
--     counts is a value / the median of the four, on the body and on the place's part each by itself (the body alone
--     without a place). weak: the better of the two at least `best` and the other no worse than usual (1); resist: the
--     worse of the two at most `worst` and the other no better than usual. At most `most` of each, the furthest from
--     the usual first, equal ones in the order of the list; none while a value of the list is not known.
--   weak_weapon, resist_weapon: the same of Slash, Blow and Shoot (WEAPONS), one of each at most, and only what stands
--     out far: the weapon in the hand cannot be changed in a fight, an element can. For what works best a head's Shoot
--     counts as ARROW_ON_HEAD: the game applies that to arrows there, whatever its table says.
--   All of it is empty for a boss whose table is not known: nothing is invented.
--   Status = { id, name, share, active = true | nil, remain, read }   the status in effect, of several the one with the
--     least time left: remain = the seconds left at t, share = remain / its duration (1 without one); with none in
--     effect, the one building that is nearest to its threshold and at least FROM of the way there: share = value /
--     max, at most 1. Of equal ones the first. A status without a threshold is none, nor is the poise ("lean",
--     "blown"), nor one that lasts less than STATE s in all: the electric shock is a jolt of half a second. name is nil
--     for a status the game's enum does not name. read = its row of `buildup`.
--   SignsModel.drain(signs, t) -> boolean   the time left of the status in effect, and its share, brought to t in the
--     same tables, for the frames between two reads (all statuses in effect drain alike: it stays the one with the
--     least left); false once it is over, and then the signs are to be built again
--   SignsModel.weak_place(tbl) -> kind   what of the place is called (Place.kind) that a melee hit does the most to,
--     however little that is; nil for a table without a weak part
--   The settings `signs_weak` (the place, the weak ones) and `signs_resist` switch each part off, and there is a status
--     with `signs_status` at "closest" alone; what is shown of the others is the same with it as without.
--   SignsModel.FROM (0.3)
local SignsModel = {}

local PLACE_FROM = 1.2
local WHOLE = 10
local ELEMENTS = { "Fire", "Ice", "Thunder", "Light", best = 1.2, worst = 0.75, most = 2 }
local WEAPONS = { "Slash", "Blow", "Shoot", best = 1.4, worst = 0.5, most = 1 }
local ARROW_ON_HEAD = 1
local NEAR = 0.01    -- the game keeps its values as floats: so far off a limit still counts as on it
local FROM = 0.3     -- a status that builds is worth a look from this share of its threshold on
local STATE = 1      -- s: a status that lasts less is no state of the boss
SignsModel.FROM = FROM

local POISE = { lean = true, blown = true }
local EMPTY = {}

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function list(t)
    return type(t) == "table" and t or EMPTY
end

-- The place --------------------------------------------------------------------------------------------------------

-- How many times as much a hit of the type does with the part's values as with the body's; nil when it cannot be told.
local function times_of(body, mult, jt)
    local b, m = body[jt], mult[jt]
    if finite(b) and finite(m) and b > 0 then return m / b end
    return nil
end

-- The same of a melee hit, for a weak part of the table; nil under `from`, or when it cannot be told.
local function melee_times(body, p, from)
    if type(p) ~= "table" then return nil end
    local slash, blow = times_of(body, list(p.mult), "Slash"), times_of(body, list(p.mult), "Blow")
    local times = slash and blow and math.min(slash, blow)
    return times and times >= from - NEAR and times or nil
end

-- The weak part to hit, and how many times as much a melee hit does at least on the weak parts of its kind, of those
-- where it is `from` times or more; nil without one.
local function best_part(tbl, from)
    local body, weak, part, best = list(tbl.body), list(tbl.weak), nil, nil
    for _, p in ipairs(weak) do
        local times = melee_times(body, p, from)
        if times and (best == nil or times > best + NEAR
                or times > best - NEAR and p.part == "head" and part.part ~= "head") then
            part, best = p, times
        end
    end
    if part == nil then return nil end
    local least = best
    for _, p in ipairs(weak) do
        local times = melee_times(body, p, from)
        if times and (p.part == "head") == (part.part == "head") then least = math.min(least, times) end
    end
    return part, least
end

local function kind_of(tbl, part)
    return part.part == "head" and "head" or tbl.state == "HeartExposure" and "heart" or "spot"
end

local function place_of(tbl, part, times)
    local shown = math.floor(times * 10 + 0.5 + 1e-6) / 10
    if shown >= WHOLE then shown = math.floor(times + 0.5) end
    return { kind = kind_of(tbl, part), times = shown }
end

function SignsModel.weak_place(tbl)
    local part = best_part(tbl, 0) or list(tbl.weak)[1]
    return part and kind_of(tbl, part) or nil
end

-- What stands out ----------------------------------------------------------------------------------------------------

-- The median of the values of `types`, nil while one is not known or when it is 0.
local function median(mult, types)
    local v = {}
    for i, jt in ipairs(types) do
        if not finite(mult[jt]) then return nil end
        v[i] = mult[jt]
    end
    table.sort(v)
    local m = (v[(#v + 1) // 2] + v[#v // 2 + 1]) / 2
    return m > 0 and m or nil
end

-- `jt` into `out` by how far it stands out (`far`, the largest first), after its equals; at most `most` stay.
local function insert(out, far_of, jt, far, most)
    local at = #out + 1
    while at > 1 and far > far_of[out[at - 1]] + NEAR do at = at - 1 end
    if at > most then return end
    table.insert(out, at, jt)
    far_of[jt], out[most + 1] = far, nil
end

-- The types of `types` that work best and those that work worst, by the values of the body and those of the place's
-- part (nil without a place); `real`: the part's values as what works best is judged by.
local function stand_out(types, body, part, real)
    local best, worst, far = {}, {}, {}
    local on_body, on_part, on_real = median(body, types), part and median(part, types), real and median(real, types)
    if on_body == nil or part and (on_part == nil or on_real == nil) then return best, worst end
    for _, jt in ipairs(types) do
        local a = body[jt] / on_body
        local b, c = part and part[jt] / on_part or a, real and real[jt] / on_real or a
        if math.min(a, b) <= types.worst + NEAR and math.max(a, b) <= 1 + NEAR then
            insert(worst, far, jt, -math.min(a, b), types.most)
        elseif math.max(a, c) >= types.best - NEAR and math.min(a, c) >= 1 - NEAR then
            insert(best, far, jt, math.max(a, c), types.most)
        end
    end
    return best, worst
end

-- The weapon types' values of the place's part as the game applies them.
local function weapons_on(part)
    if part.part ~= "head" then return part.mult end
    return { Slash = part.mult.Slash, Blow = part.mult.Blow, Shoot = ARROW_ON_HEAD }
end

-- The status ---------------------------------------------------------------------------------------------------------

-- The seconds left at t of a row in effect, which drains between the reads; nil for one that is not, or is over.
local function time_left(r, t)
    if r.active ~= true or not finite(r.remain) then return nil end
    local left = r.remain
    if finite(t) and finite(r.at) and t > r.at then left = left - (t - r.at) end
    return left > 0 and left or nil
end

-- The time left as a share of the row's duration, 1 without one.
local function share_left(r, left)
    return finite(r.duration) and r.duration > 0 and math.min(1, left / r.duration) or 1
end

local function status_of(buildup, t)
    local best, left, share
    for _, r in ipairs(list(buildup)) do
        if type(r) == "table" and not POISE[r.id or 0] and not (finite(r.duration) and r.duration < STATE) then
            local s = time_left(r, t)
            if s ~= nil then
                if left == nil or s < left then best, left = r, s end
            elseif left == nil and r.active ~= true and finite(r.value) and finite(r.max) and r.max > 0 then
                local filled = r.value / r.max
                if filled >= FROM and (share == nil or filled > share) then best, share = r, filled end
            end
        end
    end
    if best == nil then return nil end
    return { id = best.id, name = best.name, share = left and share_left(best, left) or math.min(1, share),
        active = left ~= nil or nil, remain = left, read = best }
end

function SignsModel.drain(signs, t)
    local status = signs.status
    local left = time_left(status.read, t)
    if left == nil then return false end
    status.remain, status.share = left, share_left(status.read, left)
    return true
end

function SignsModel.build(tbl, buildup, t, settings)
    local v = settings.values
    local signs, said = { weak = EMPTY, resist = EMPTY }, false
    if type(tbl) == "table" and (v.signs_weak ~= false or v.signs_resist ~= false) then
        local body, part, times = list(tbl.body), best_part(tbl, PLACE_FROM)
        local mult = part and part.mult
        local elements, poor_elements = stand_out(ELEMENTS, body, mult, mult)
        local weapons, poor_weapons = stand_out(WEAPONS, body, mult, part and weapons_on(part))
        if v.signs_weak ~= false then
            signs.place = part and place_of(tbl, part, times)
            signs.weak, signs.weak_weapon = elements, weapons[1]
        end
        if v.signs_resist ~= false then signs.resist, signs.resist_weapon = poor_elements, poor_weapons[1] end
        said = signs.place or signs.weak_weapon or signs.resist_weapon or #signs.weak > 0 or #signs.resist > 0
    end
    if v.signs_status == "closest" then signs.status = status_of(buildup, t) end
    if not said and signs.status == nil then return nil end
    return signs
end

return SignsModel
