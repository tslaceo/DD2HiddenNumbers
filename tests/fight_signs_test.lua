package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local FightSigns = require("DD2DamageMeter/fight_signs")
local Journal = require("DD2DamageMeter/journal")
local HistoryFile = require("DD2DamageMeter/history_file")
local F = require("journal_fixture")
local json_decode = require("json_decode")

local function mult(slash, blow, shoot, fire, ice, thunder, light, magic)
    return { Slash = slash, Blow = blow, Shoot = shoot, Fire = fire, Ice = ice, Thunder = thunder, Light = light,
        Magic = magic }
end

-- The lesser demon as read in the game: lightning does nothing to it, light the most, its head half as much again.
local DEMON = { chara_id = 2300, state = "Normal", body = mult(0.6, 0.6, 0.5, 0.7, 0.7, 0.2, 1.2, 0.7), parts = {},
    weak = { { no = 1, part = "head", mult = mult(0.9, 0.9, 1.1, 0.7, 0.7, 0.2, 1.2, 0.7) } } }
local PLAIN = { chara_id = 2210, state = "Normal", body = mult(1, 1, 1, 1, 1, 1, 1, 1), parts = {}, weak = {} }

test("each kind with a table worth a word gets its signs, by its kind key", function()
    local _, snap = F.build()
    local asked = {}
    FightSigns.keep(snap, function(id)
        asked[id] = (asked[id] or 0) + 1
        return ({ [2300] = DEMON, [2210] = PLAIN })[id]
    end)
    eq(asked[2300], 1, "asked once a kind"); eq(asked[2210], 1, "two lizards, one kind")
    local s = snap.detail.signs
    eq(s.c2300.place.kind, "head", "the place"); eq(s.c2300.place.times, 1.5, "how much more")
    eq(T.str(s.c2300.weak), "Light", "works best"); eq(T.str(s.c2300.resist), "Thunder", "works worst")
    eq(s.c2300.status, nil, "no status: it is the fight's end"); eq(s.c2210, nil, "nothing to say of the lizards")
    local card = Journal.enemies(snap, F.ctx("ru"), 1).card
    eq(card.signs.place.times, 1.5, "the journal reads them"); eq(T.str(card.signs.weak), "Light", "all of them")
end)

test("the signs come back from history.json", function()
    local _, snap = F.build()
    FightSigns.keep(snap, function(id) return id == 2300 and DEMON or nil end)
    local back = HistoryFile.unpack({ json_decode(HistoryFile.encode_fight(snap)) })[1]
    local s = Journal.enemies(back, F.ctx("ru"), 1).card.signs
    eq(s.place.kind, "head", "place"); eq(s.place.times, 1.5, "times"); eq(T.str(s.weak), "Light", "weak")
    eq(T.str(s.resist), "Thunder", "resist"); eq(s.weak_weapon, nil, "no weapon")
end)

test("a fight that went on keeps what was known of a kind whose table is gone by now", function()
    local _, earlier = F.build()
    FightSigns.keep(earlier, function(id) return id == 2300 and DEMON or nil end)
    local _, snap = F.build()
    FightSigns.keep(snap, function() return nil end, earlier)
    eq(snap.detail.signs.c2300.place.times, 1.5, "from before")
    _, snap = F.build()
    FightSigns.keep(snap, function(id) return id == 2300 and PLAIN or nil end, earlier)
    eq(snap.detail.signs, nil, "a table that is known now says it better")
    earlier.detail = nil
    FightSigns.keep(snap, function() return nil end, earlier)
    eq(snap.detail.signs, nil, "an earlier one without a detail")
end)

test("no table, no CharaID, no detail: nothing is kept and nothing breaks", function()
    local _, snap = F.build()
    FightSigns.keep(snap, function() return nil end)
    eq(snap.detail.signs, nil, "no table known")
    for _, e in pairs(snap.enemies) do e.actor.chara_id = nil end
    FightSigns.keep(snap, function() error("asked") end)
    eq(snap.detail.signs, nil, "no kind to ask for")
    snap.detail = nil
    FightSigns.keep(snap, function() return DEMON end)
    eq(snap.detail, nil, "a plain snapshot stays one")
    _, snap = F.build()
    FightSigns.keep(snap, function() return { chara_id = 2300, body = "broken" } end)
    eq(snap.detail.signs, nil, "a table that is none")
end)

T.finish()
