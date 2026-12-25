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
--       already. The game does not say what it is.
--   Then the other states' that have a name (WeaknessRows.STATES; lang jstate_<id>): their weak point or head, and
--     their body, each when one of its numbers is FAR off that of the usual row of that kind (of the usual body where
--     there is none). The rows are MOST at most: the weak points of all the states come before their bodies, for where
--     to hit it then is asked first; what is there stands by the states, in the game's order. A state's toughest part
--     is left out: it tells nothing that the usual one does not.
--   An arrow in a part that the game flags ShootOnRankUp does no more than on the body, or ×1 where that is more: the
--     table has ×1.2 to ×1.5 for such heads, and the game gave ×1 for each of the twelve that were measured.
--   WeaknessRows.keep(snap, table_of, earlier)   snap = a full Snapshot (fight.lua);  table_of(chara_id) -> Table |
--     nil (EnemyTable.usual);  earlier = the snapshot of the same fight kept before it went on, or nil. Puts into
--     snap.detail.weaknesses, by kind key (Fight.kind_key), the rows of each kind whose table is known, or those the
--     earlier one had of a kind without a table; none at all: no `weaknesses`.
--   WeaknessRows.kept(snap, kind) -> { Row } | nil   those of a kind key kept with this fight, checked (a history may
--     be damaged, or have rows of a newer version); nil without one that can be shown
--   WeaknessRows.newest(history, kind) -> { Row } | nil   those of the newest fight of the history (history.lua) that
--     has any
--   WeaknessRows.COLUMNS, WeaknessRows.STATES, WeaknessRows.MOST (5)
local Fight = require("DD2DamageMeter/fight")
local Ledger = require("DD2DamageMeter/ledger")
local SignsModel = require("DD2DamageMeter/signs_model")

local WeaknessRows = {}

local COLUMNS = { "Slash", "Blow", "Shoot", "Fire", "Ice", "Thunder", "Light", "Magic" }
local SHOOT = 3
local STATES = { Angry = true, Injured = true, HeartExposure = true, Rampage = true, Serious = true }
local PLACES = { head = true, heart = true, spot = true, body = true, hard = true }
local MOST = 5
local FAR = 0.2
local EPS = 1e-9        -- 1.0 - 0.8 is a little under 0.2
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

-- The same of a part, an arrow as the game counts it.
local function of_part(p, body)
    local n = numbers(p.mult)
    if n and p.shot_up then n[SHOOT] = math.min(n[SHOOT], math.max(1, body[SHOOT])) end
    return n
end

-- The largest value of each type among the parts that `is` says yes to; nil without one.
local function best_of(tbl, body, is)
    local out
    for _, p in ipairs(tbl.all) do
        local n = is(p) and of_part(p, body)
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
    local weak = best_of(tbl, body, is_weak)
    local mult = weak or best_of(tbl, body, is_head)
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
    local best, least
    for _, p in ipairs(tbl.all) do
        local n = not p.weak and of_part(p, body)
        local s = n and sum(n) or 0
        if s > 0 and tougher(n, body) and (best == nil or s < least) then best, least = n, s end
    end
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

function WeaknessRows.keep(snap, table_of, earlier)
    local detail = snap.detail
    if type(detail) ~= "table" then return end
    local asked = {}
    for _, e in pairs(snap.enemies) do
        local id, kind = e.actor.chara_id, Fight.kind_key(e.actor)
        if id ~= nil and not asked[kind] then
            asked[kind] = true
            local rows = WeaknessRows.of(table_of(id)) or earlier and WeaknessRows.kept(earlier, kind)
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
        if type(v) ~= "number" or v ~= v or v < 0 or v == math.huge then return false end
    end
    return true
end

function WeaknessRows.kept(snap, kind)
    local all = type(snap.detail) == "table" and snap.detail.weaknesses
    local rows = type(all) == "table" and kind ~= nil and all[kind]
    local out = {}
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        if #out < MOST and is_row(row) then out[#out + 1] = row end
    end
    return #out > 0 and out or nil
end

function WeaknessRows.newest(history, kind)
    for i = 1, history:count() do
        local rows = WeaknessRows.kept(history:get(i), kind)
        if rows then return rows end
    end
    return nil
end

return WeaknessRows
