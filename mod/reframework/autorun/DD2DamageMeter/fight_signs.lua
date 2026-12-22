-- What the row of signs under the boss bar says of an enemy (signs_model.lua: where to hit it, what works best and
-- worst on it), kept with a finished fight for the journal: the enemy's table (game/enemy_table.lua) is only there
-- while the enemy is. Pure Lua: no game access.
--
--   FightSigns.keep(snap, table_of, earlier)   snap = a full Snapshot (fight.lua);  table_of(chara_id) -> Table | nil;
--     earlier = the snapshot of the same fight kept before it went on, or nil. Puts into snap.detail.signs, by kind key
--     (Fight.kind_key), { place, weak, weak_weapon, resist, resist_weapon } of each kind whose table is known and says
--     something, or what the earlier one had of a kind without a table (Journal.signs_of reads it); no signs at all: no
--     `signs`.
local Fight = require("DD2DamageMeter/fight")
local PlateModel = require("DD2DamageMeter/plate_model")
local SignsModel = require("DD2DamageMeter/signs_model")

local FightSigns = {}

-- All that can be said of an enemy; a status is of the moment.
local ALL = { values = { signs_weak = true, signs_resist = true, signs_status = false } }

local function signs_of(chara_id, tbl)
    local kind = { chara_id = chara_id, name = "", count = 1, table = tbl }
    local s = SignsModel.build(PlateModel.new():build(0, { kind }, nil, chara_id).boss, nil, 0, ALL)
    if s == nil then return nil end
    return { place = s.place, weak = s.weak, weak_weapon = s.weak_weapon, resist = s.resist,
             resist_weapon = s.resist_weapon }
end

function FightSigns.keep(snap, table_of, earlier)
    local detail = snap.detail
    if type(detail) ~= "table" then return end
    local before = earlier and type(earlier.detail) == "table" and earlier.detail.signs
    if type(before) ~= "table" then before = {} end
    local asked = {}
    for _, e in pairs(snap.enemies) do
        local id, kind = e.actor.chara_id, Fight.kind_key(e.actor)
        if id ~= nil and not asked[kind] then
            asked[kind] = true
            local tbl = table_of(id)
            local signs
            if tbl then signs = signs_of(id, tbl) else signs = before[kind] end
            if signs then
                detail.signs = detail.signs or {}
                detail.signs[kind] = signs
            end
        end
    end
end

return FightSigns
