-- The journal's table of an enemy's weaknesses: how much of each damage type its places take, made of the kind's Tables
-- (game/enemy_table.lua) and kept with a finished fight, for those are only known while the enemy is there. Pure Lua:
-- no game access, no drawing, no texts.
--
--   WeaknessRows.of(tbl) -> { Row } | nil   tbl = EnemyTable.usual(chara_id); nil when its body is not known
--   Row = { place, weak = true | nil, state = id | nil, mult = { n1 .. n8 } }   mult in the order of
--     WeaknessRows.COLUMNS, rounded by Ledger.round_mult; plain values only, as a history file has them. A place of
--     which a number is not known has no row.
--   The usual state's, at most three:
--     its weak point ("head", "heart" or "spot", as SignsModel.weak_place names it; weak): the largest value of each
--       type among the parts with the weak flag. Without such a part the head ("head"), the largest of its parts.
--       Neither when it takes all as the body does: nothing to tell;
--     the body ("body");
--     the toughest part ("hard"): of the parts that take some damage, are not weak, take nothing better than the body
--       and something FAR less, the one with the smallest sum of its values, as it is, unless that is the head told
--       already. The game does not say what it is. Parts that take nothing at all are passed over, for no hit may ever
--       land on a few such; but where they are half of all the parts or more (7 of the Fallen dragon's 12), it is one
--       of them.
--   Then the other states' that have a name (WeaknessRows.STATES; lang jstate_<id>): their weak point or head, and
--     their body, each when one of its numbers is FAR off that of the usual row of that kind (of the usual body where
--     there is none). The rows are MOST at most: the weak points of all the states come before their bodies, for where
--     to hit it then is asked first; what is there stands by the states, in the game's order. A state's toughest part
--     is left out: it tells nothing that the usual one does not.
--   WeaknessRows.keep(snap, table_of, earlier)   snap = a full Snapshot (fight.lua);  table_of(chara_id) -> Table |
--     nil (EnemyTable.usual);  earlier = the snapshot of the same fight kept before it went on, or nil. Puts into
--     snap.detail.weaknesses, by kind key (Fight.kind_key), the rows of each kind whose table is known, or those the
--     earlier one had when there are more of them (a table is read a state a hit, and anew in a new world); none at
--     all: no `weaknesses`.
--   WeaknessRows.kept(snap, kind) -> { Row } | nil   those of a kind key kept with this fight, checked (a history may
--     be damaged, or have rows of a newer version); nil without one that can be shown
--   WeaknessRows.fullest(snap, kind, history|nil) -> { Row } | nil   the most rows that this fight or one of the
--     history (history.lua) has of a kind key, whose table is the same in every fight: of as many this fight's own,
--     then the newest fight's
--   WeaknessRows.differ(rows, rows) -> boolean   whether they are of two kinds that take something else: by the rows
--     of the usual state, which is read whole at once, and by those of another state that both have; one that only one
--     of them has may be not read yet in the other, or had no room there
--   WeaknessRows.COLUMNS, WeaknessRows.STATES, WeaknessRows.MOST (5)
local Fight = require("DD2DamageMeter/fight")
local Ledger = require("DD2DamageMeter/ledger")
local SignsModel = require("DD2DamageMeter/signs_model")

local WeaknessRows = {}

local COLUMNS = { "Slash", "Blow", "Shoot", "Fire", "Ice", "Thunder", "Light", "Magic" }
local STATES = { Angry = true, Injured = true, HeartExposure = true, Rampage = true, Serious = true }
local PLACES = { head = true, heart = true, spot = true, body = true, hard = true }
local MOST = 5
local HIGHEST = 1000    -- a value of a history over it is no multiplier: the file is damaged
local FAR = 0.2
local EPS = 1e-9        -- 1.0 - 0.8 is a little under 0.2
local NONE = {}
WeaknessRows.COLUMNS, WeaknessRows.STATES, WeaknessRows.MOST = COLUMNS, STATES, MOST

-- The values in the columns' order; nil while one is not known.
local function numbers(mult)
    local out = {}
    for i, jt in ipairs(COLUMNS) do
        local v = mult[jt]
        if type(v) ~= "number" then return nil end
        out[i] = Ledger.round_mult(v)
    end
    return out
end

-- The largest value of each type among the parts that `is` says yes to; nil without one.
local function best_of(tbl, is)
    local out
    for _, p in ipairs(tbl.all) do
        local n = is(p) and numbers(p.mult)
        if n then
            for i = 1, #COLUMNS do n[i] = math.max(n[i], out and out[i] or n[i]) end
            out = n
        end
    end
    return out
end

local function is_weak(p) return p.weak end
local function is_head(p) return p.part == "head" end

-- Whether one of the values is FAR off the other's.
local function far(a, b)
    for i = 1, #COLUMNS do
        if math.abs(a[i] - b[i]) >= FAR - EPS then return true end
    end
    return false
end

local function same(a, b)
    for i = 1, #COLUMNS do
        if a[i] ~= b[i] then return false end
    end
    return true
end

-- Where to hit it in this state.
local function target_row(tbl, body, state)
    local weak = best_of(tbl, is_weak)
    local mult = weak or best_of(tbl, is_head)
    if mult == nil or same(mult, body) then return nil end
    return { place = weak and SignsModel.weak_place(tbl) or "head", weak = weak and true or nil, state = state,
        mult = mult }
end

local function sum(n)
    local s = 0
    for i = 1, #COLUMNS do s = s + n[i] end
    return s
end

local function tougher(n, body)
    for i = 1, #COLUMNS do
        if n[i] > body[i] then return false end
    end
    return far(n, body)
end

local function hard_row(tbl, body)
    local best, least, nothing = nil, nil, {}
    for _, p in ipairs(tbl.all) do
        local n = numbers(p.mult)
        local s = n and sum(n)
        if s == 0 then
            nothing[#nothing + 1] = n
        elseif s and not p.weak and tougher(n, body) and (best == nil or s < least) then
            best, least = n, s
        end
    end
    if 2 * #nothing >= #tbl.all and tougher(nothing[1], body) then best = nothing[1] end
    return best and { place = "hard", mult = best } or nil
end

function WeaknessRows.of(tbl)
    if type(tbl) ~= "table" then return nil end
    local body = numbers(tbl.body)
    if body == nil then return nil end
    local usual = target_row(tbl, body)
    local rows = { usual }
    rows[#rows + 1] = { place = "body", mult = body }
    local hard = hard_row(tbl, body)
    if not (hard and usual and same(hard.mult, usual.mult)) then rows[#rows + 1] = hard end
    -- the other states': { where to hit it, its body }
    local states, left = {}, MOST - #rows
    for _, other in ipairs(tbl.others) do
        local its = STATES[other.state] and numbers(other.body)
        if its then
            states[#states + 1] = { target_row(other, its, other.state) or false,
                { place = "body", state = other.state, mult = its } }
        end
    end
    local against = { usual and usual.mult or body, body }
    for kind = 1, 2 do
        for _, s in ipairs(states) do
            if s[kind] and left > 0 and far(s[kind].mult, against[kind]) then left = left - 1 else s[kind] = false end
        end
    end
    for _, s in ipairs(states) do
        for kind = 1, 2 do rows[#rows + 1] = s[kind] or nil end
    end
    return rows
end

-- Of two lists of rows, each may be none, the one with more; the first when they have as many.
local function longer(a, b)
    if a and b then return #b > #a and b or a end
    return a or b or nil
end

function WeaknessRows.keep(snap, table_of, earlier)
    local detail = snap.detail
    if type(detail) ~= "table" then return end
    local asked = {}
    for _, e in pairs(snap.enemies) do
        local id, kind = e.actor.chara_id, Fight.kind_key(e.actor)
        if id ~= nil and not asked[kind] then
            asked[kind] = true
            local rows = longer(WeaknessRows.of(table_of(id)), earlier and WeaknessRows.kept(earlier, kind))
            if rows then
                detail.weaknesses = detail.weaknesses or {}
                detail.weaknesses[kind] = rows
            end
        end
    end
end

-- Whether a row of a history can be shown.
local function is_row(row)
    if type(row) ~= "table" or type(row.mult) ~= "table" or not PLACES[row.place or 0] then return false end
    if row.state ~= nil and not STATES[row.state] then return false end
    for i = 1, #COLUMNS do
        local v = row.mult[i]
        if type(v) ~= "number" or v ~= v or v < 0 or v > HIGHEST then return false end
    end
    return true
end

-- What a fight has of a kind key, unchecked; an empty list for none.
local function raw_rows(snap, kind)
    local all = type(snap.detail) == "table" and snap.detail.weaknesses
    local rows = type(all) == "table" and kind ~= nil and all[kind]
    return type(rows) == "table" and rows or NONE
end

function WeaknessRows.kept(snap, kind)
    local out = {}
    for _, row in ipairs(raw_rows(snap, kind)) do
        if #out < MOST and is_row(row) then out[#out + 1] = row end
    end
    return #out > 0 and out or nil
end

function WeaknessRows.fullest(snap, kind, history)
    local best = WeaknessRows.kept(snap, kind)
    for i = 1, history and history:count() or 0 do
        local fight = history:get(i)
        -- the fights are many, and nearly all have as many rows: the others alone are checked
        if #raw_rows(fight, kind) > #(best or NONE) then best = longer(best, WeaknessRows.kept(fight, kind)) end
    end
    return best
end

-- Which row of a table it is: of what state, and there where to hit it, the body or the toughest part.
local function which(row)
    return (row.state or "") .. ((row.place == "body" or row.place == "hard") and " " .. row.place or "")
end

-- Whether `b` has a row of `a` otherwise, or lacks one of the usual state.
local function other_in(b, a)
    local its = {}
    for _, row in ipairs(b) do its[which(row)] = row end
    for _, row in ipairs(a) do
        local other = its[which(row)]
        if other == nil then
            if row.state == nil then return true end
        elseif other.place ~= row.place or other.weak ~= row.weak or not same(other.mult, row.mult) then
            return true
        end
    end
    return false
end

function WeaknessRows.differ(a, b) return other_in(a, b) or other_in(b, a) end

return WeaknessRows
