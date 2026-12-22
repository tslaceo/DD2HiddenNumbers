-- What the row of signs under the boss bar says (ui/boss_signs.lua draws it): what the boss is weakest to, what is
-- wasted on it and the one status worth watching. Pure Lua: no game access, no drawing, no texts.
--
--   SignsModel.build(row, buildup, t, settings) -> { weak = { Sign }, resist = { Sign }, status = Status | nil } | nil
--     row = the boss's Row of the plate's model (plate.boss, plate_model.lua) | nil;  buildup = the rows of
--     Buildup.read (game/buildup.lua) | nil;  t = the frame's time (s, the clock Buildup.read had);
--     nil when nothing of it is left to say
--   Sign = { jt, mult, spot = true | nil }   a damage type and what the boss takes of it
--     weak: the types with the largest value above ×1, at most MOST, the largest first, equal ones in Ledger.TYPES
--       order. A type the boss's weak part takes better than its body counts with the part's value and is marked
--       `spot`; never Shoot (arrows at a part: the table's value was not applied in game). The head is no weak part.
--     resist: the types the body takes at WASTED or less, at most MOST, the smallest first, equal ones in that order;
--       none that the weak part takes above ×1 (but for Shoot, as above), whether it is among the weak ones shown or
--       not: its blows are not wasted there
--     Both are empty for a boss whose table is not known: nothing is invented.
--   Status = { id, name, share, active = true | nil, remain, read }   the status in effect, of several the one with the
--     least time left: remain = the seconds left at t, share = remain / its duration (1 without one); with none in
--     effect, the one building that is nearest to its threshold and at least FROM of the way there: share = value /
--     max, at most 1. Of equal ones the first. A status without a threshold is none, nor is the poise ("lean",
--     "blown"). name is nil for a status the game's enum does not name. read = its row of `buildup`.
--   SignsModel.drain(signs, t) -> boolean   the time left of the status in effect, and its share, brought to t in the
--     same tables, for the frames between two reads (all statuses in effect drain alike: it stays the one with the
--     least left); false once it is over, and then the signs are to be built again
--   The settings `signs_weak`, `signs_resist` and `signs_status` switch each of the three off.
--   SignsModel.MOST (2), SignsModel.WASTED (0.5), SignsModel.FROM (0.3)
local Ledger = require("DD2DamageMeter/ledger")

local SignsModel = {}

local MOST = 2       -- signs of a kind
local WASTED = 0.5   -- a type the body takes at this or less is wasted on it
local FROM = 0.3     -- a status that builds is worth a look from this share of its threshold on
SignsModel.MOST, SignsModel.WASTED, SignsModel.FROM = MOST, WASTED, FROM

local POISE = { lean = true, blown = true }
local EMPTY = {}

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function list(t)
    return type(t) == "table" and t or EMPTY
end

-- What the weak part takes, where that differs from the body: { [jt] = mult }.
local function weak_part(row)
    for _, p in ipairs(list(row.part_rows)) do
        if type(p) == "table" and p.kind == "weak" then return list(p.mult) end
    end
    return EMPTY
end

-- `sign` into `out`, sorted by `before(a, b)` after the ones it is equal to; at most MOST stay.
local function insert(out, sign, before)
    local at = #out + 1
    while at > 1 and before(sign, out[at - 1]) do at = at - 1 end
    if at > MOST then return end
    table.insert(out, at, sign)
    out[MOST + 1] = nil
end

local function larger(a, b) return a.mult > b.mult end
local function smaller(a, b) return a.mult < b.mult end

local function weak_signs(row)
    local out, body, part = {}, list(row.body), weak_part(row)
    for _, jt in ipairs(Ledger.TYPES) do
        local mult, spot = body[jt], nil
        local at_part = jt ~= "Shoot" and part[jt] or nil
        if finite(at_part) and not (finite(mult) and mult >= at_part) then mult, spot = at_part, true end
        if finite(mult) and mult > 1 then insert(out, { jt = jt, mult = mult, spot = spot }, larger) end
    end
    return out
end

local function resist_signs(row)
    local out, body, part = {}, list(row.body), weak_part(row)
    for _, jt in ipairs(Ledger.TYPES) do
        local mult, at_part = body[jt], jt ~= "Shoot" and part[jt] or nil
        local worth = finite(at_part) and at_part > 1
        if finite(mult) and mult <= WASTED and not worth then insert(out, { jt = jt, mult = mult }, smaller) end
    end
    return out
end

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
        if type(r) == "table" and not POISE[r.id or 0] then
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

function SignsModel.build(row, buildup, t, settings)
    local v = settings.values
    local weak, resist, status = EMPTY, EMPTY, nil
    if type(row) == "table" and (v.signs_weak ~= false or v.signs_resist ~= false) then
        if v.signs_weak ~= false then weak = weak_signs(row) end
        if v.signs_resist ~= false then resist = resist_signs(row) end
    end
    if v.signs_status ~= false then status = status_of(buildup, t) end
    if #weak == 0 and #resist == 0 and status == nil then return nil end
    return { weak = weak, resist = resist, status = status }
end

return SignsModel
