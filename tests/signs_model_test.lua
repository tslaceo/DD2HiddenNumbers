package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local SignsModel = require("DD2DamageMeter/signs_model")
local PlateModel = require("DD2DamageMeter/plate_model")

-- The settings with every sign on, `over` in their place.
local function settings(over)
    local v = { signs_weak = true, signs_resist = true, signs_status = true }
    for k, x in pairs(over or {}) do v[k] = x end
    return { values = v }
end
local ON = settings()

-- The boss's row as the plate's model makes it of a table with this body and this "weak" (and "head") part.
local function row(body, weak, head)
    local parts = {}
    if weak then parts[#parts + 1] = { kind = "weak", mult = weak } end
    if head then parts[#parts + 1] = { kind = "head", mult = head } end
    local kind = { chara_id = 7, name = "Griffin", count = 1, table = { chara_id = 7, state = "Normal", body = body,
        parts = parts } }
    return PlateModel.new():build(1, { kind }, nil, 7).boss
end

-- The eight columns at ×1, `over` in their place.
local function body(over)
    local b = { Slash = 1, Blow = 1, Shoot = 1, Fire = 1, Ice = 1, Thunder = 1, Light = 1, Magic = 1 }
    for jt, v in pairs(over or {}) do b[jt] = v end
    return b
end

-- "Fire 1.5, Ice 2.0 spot"
local function told(list)
    local out = {}
    for _, s in ipairs(list) do out[#out + 1] = s.jt .. " " .. s.mult .. (s.spot and " spot" or "") end
    return table.concat(out, ", ")
end

local function weak(r, s) return told((SignsModel.build(r, nil, 0, s or ON) or { weak = {} }).weak) end
local function resist(r, s) return told((SignsModel.build(r, nil, 0, s or ON) or { resist = {} }).resist) end

local function status(rows, t, s)
    local signs = SignsModel.build(nil, rows, t, s or ON)
    return signs and signs.status or nil
end

local function building(id, name, value, max) return { id = id, name = name, value = value, max = max } end

local function active(id, name, remain, duration, at)
    return { id = id, name = name, active = true, remain = remain, duration = duration, at = at }
end

-- weak ------------------------------------------------------------------------------------------------------

test("weak: the types with the largest value above ×1, at most two, the largest first", function()
    eq(weak(row(body({ Fire = 1.2, Ice = 1.5, Thunder = 2, Slash = 0.8 }))), "Thunder 2.0, Ice 1.5", "two of three")
    eq(weak(row(body({ Light = 1.1 }))), "Light 1.1", "one")
    eq(weak(row(body())), "", "×1 everywhere: none")
end)

test("weak: equal values in the order of Ledger.TYPES", function()
    eq(weak(row(body({ Magic = 1.5, Light = 1.5, Blow = 1.5 }))), "Blow 1.5, Light 1.5", "Blow, Light, then Magic")
end)

test("weak: a type the weak part takes better than the body counts with that value, marked", function()
    eq(weak(row(body({ Fire = 1.3 }), { Ice = 2, Fire = 1.3 })), "Ice 2.0 spot, Fire 1.3", "ice at the weak part")
    eq(weak(row(body({ Fire = 1.3 }), { Fire = 1.8 })), "Fire 1.8 spot", "fire, better there than its 1.3")
    eq(weak(row(body({ Fire = 1.5 }), { Fire = 1.1 })), "Fire 1.5", "worse there: the body's, not marked")
    eq(weak(row(body({ Slash = 0.4 }), { Slash = 0.9 })), "", "better there, but not above ×1")
end)

test("weak: Shoot never from a part, only from the body; the head is no weak part", function()
    local r = row(body(), { Slash = 1.5 })
    r.part_rows[1].mult.Shoot = 3 -- the plate's model leaves it out; so does this one
    eq(weak(r), "Slash 1.5 spot", "not the part's Shoot")
    eq(weak(row(body({ Shoot = 1.4 }))), "Shoot 1.4", "the body's Shoot counts")
    eq(weak(row(body(), nil, { Slash = 1.5, Fire = 1.5 })), "", "a head alone gives none")
end)

-- resist ----------------------------------------------------------------------------------------------------

test("resist: the types the body takes at ×0.5 or less, at most two, the smallest first", function()
    eq(resist(row(body({ Fire = 0.5, Ice = 0.1, Slash = 0.51, Magic = 0 }))), "Magic 0.0, Ice 0.1", "two of three")
    eq(resist(row(body({ Fire = 0.5, Slash = 0.51 }))), "Fire 0.5", "0.5 is in, 0.51 is not")
    eq(resist(row(body({ Light = 0.3, Slash = 0.3, Ice = 0.3 }))), "Slash 0.3, Ice 0.3", "equal ones in type order")
end)

test("resist: none that is in weak, also with the weak signs switched off", function()
    local r = row(body({ Fire = 0.2, Ice = 0.4 }), { Fire = 2 })
    eq(weak(r), "Fire 2.0 spot", "fire, at the weak part"); eq(resist(r), "Ice 0.4", "so not told as wasted")
    eq(resist(r, settings({ signs_weak = false })), "Ice 0.4", "another switch does not make it wasted")
end)

test("resist: none the weak part takes above ×1, also past the two shown as weak; Shoot is by the body", function()
    local r = row(body({ Slash = 0.2, Blow = 0.2, Fire = 0.2, Ice = 0.4, Thunder = 0.4, Shoot = 0.5 }),
        { Slash = 3, Blow = 2.5, Fire = 2, Ice = 1, Thunder = 1.2 })
    eq(weak(r), "Slash 3.0 spot, Blow 2.5 spot", "the two shown")
    eq(resist(r), "Ice 0.4, Shoot 0.5", "not the fire, nor the thunder: worth it at the weak part")
    r.part_rows[1].mult.Shoot = 3
    eq(resist(r), "Ice 0.4, Shoot 0.5", "arrows at the part are not counted")
    eq(resist(r, settings({ signs_weak = false })), "Ice 0.4, Shoot 0.5", "the same without the weak signs")
end)

-- status ----------------------------------------------------------------------------------------------------

test("status: of those building, the one nearest to its threshold; its share", function()
    local s = status({ building(1, "Poison", 900, 1000), building(3, "Faint", 500, 510), building(5, "Sleep", 1, 90) })
    eq(s.name, "Faint", "500 of 510, not the larger 900"); near(s.share, 500 / 510, 1e-9, "its share")
    eq(s.active, nil, "not in effect"); eq(s.remain, nil, "no time left")
    eq(status({ building(1, "Poison", 90, 100), building(3, "Faint", 9, 10) }).name, "Poison", "equal: the first")
    eq(status({ building(1, "Poison", 120, 100) }).share, 1, "over its threshold: full")
end)

test("status: none at 0, without a threshold or of the poise", function()
    eq(status({ building(1, "Poison", 0, 100), building(3, "Faint", 50, nil), building(4, "Sleep", 50, 0),
        { id = "lean", value = 90, max = 100 }, { id = "blown", value = 90, max = 100 } }), nil, "none")
    eq(status({ { id = "lean", value = 90, max = 100 }, building(3, "Faint", 50, 100) }).name, "Faint", "not the poise")
end)

test("status: one that builds shows from 30 % of its threshold on, one in effect always", function()
    eq(SignsModel.FROM, 0.3, "from there")
    eq(status({ building(3, "Faint", 419, 1400) }), nil, "a little under it")
    eq(status({ building(3, "Faint", 1, 90) }), nil, "far")
    near(status({ building(3, "Faint", 420, 1400) }).share, 0.3, 1e-9, "just there")
    eq(status({ building(1, "Poison", 20, 100), building(3, "Faint", 31, 100) }).name, "Faint", "the fullest")
    eq(status({ building(1, "Poison", 20, 100), building(3, "Faint", 29, 100) }), nil, "none of them yet")
    eq(status({ active(3, "Faint", 1, 10, 50) }, 50).name, "Faint", "in effect, a tenth of its time left")
    eq(SignsModel.build(nil, { building(3, "Faint", 29, 100) }, 0, ON), nil, "no row for it")
end)

test("status: one in effect goes before any that builds, the one with the least time left first", function()
    local s = status({ building(1, "Poison", 99, 100), active(3, "Faint", 8, 10, 50), active(5, "Sleep", 6, 60, 50) },
        50)
    eq(s.name, "Sleep", "6 s left, not 8"); eq(s.active, true, "in effect"); eq(s.remain, 6, "its time left")
    near(s.share, 0.1, 1e-9, "6 of 60 s")
    eq(status({ active(3, "Faint", 8, nil, 50) }, 50).share, 1, "no duration known: full")
end)

test("status: one in effect drains between the reads and is over at 0", function()
    local rows = { building(1, "Poison", 40, 100), active(3, "Faint", 8, 10, 50) }
    local s = status(rows, 52)
    near(s.remain, 6, 1e-9, "2 s later"); near(s.share, 0.6, 1e-9, "6 of 10 s")
    eq(status(rows, 58).name, "Poison", "over: the one that builds")
    near(status(rows, nil).remain, 8, 1e-9, "no time: as read")
end)

test("drain: the time of the one in effect brought up to date in the same tables, as a build at that time", function()
    local rows = { active(3, "Faint", 8, 10, 50), active(5, "Sleep", 6, nil, 50), building(1, "Poison", 40, 100) }
    local signs = SignsModel.build(nil, rows, 50, ON)
    local s = signs.status
    for _, t in ipairs({ 50, 52, 55.5 }) do
        local fresh = status(rows, t)
        eq(SignsModel.drain(signs, t), true, "still in effect at " .. t); eq(signs.status == s, true, "the same table")
        eq(s.name, "Sleep", "the one with the least left"); eq(s.remain, fresh.remain, "its time")
        eq(s.share, fresh.share, "its share, 1 without a duration")
    end
    eq(SignsModel.drain(signs, 56), false, "over: to be built again")
    eq(status(rows, 56).name, "Faint", "with the other one")
end)

test("status: one the game has no name for keeps its number", function()
    local s = status({ building(42, nil, 5, 10) })
    eq(s.name, nil, "no name"); eq(s.id, 42, "its number")
end)

-- the whole -------------------------------------------------------------------------------------------------

test("no table known: weak and resist empty, nothing invented", function()
    local unknown = PlateModel.new():build(1, { { chara_id = 7, name = "Griffin", count = 1 } }, nil, 7).boss
    eq(unknown.known, false, "the plate's row of a kind with no table")
    local signs = SignsModel.build(unknown, { building(3, "Faint", 5, 10) }, 0, ON)
    eq(#signs.weak, 0, "no weakness"); eq(#signs.resist, 0, "no resistance"); eq(signs.status.name, "Faint", "status")
end)

test("nil when nothing is left to say", function()
    eq(SignsModel.build(nil, nil, 0, ON), nil, "nothing known")
    eq(SignsModel.build(row(body()), {}, 0, ON), nil, "×1 everywhere, no status")
end)

test("each kind of sign by its own switch", function()
    local r, rows = row(body({ Fire = 1.5, Ice = 0.5 })), { building(3, "Faint", 5, 10) }
    local function said(over)
        local s = SignsModel.build(r, rows, 0, settings(over))
        if s == nil then return "nil" end
        return told(s.weak) .. "|" .. told(s.resist) .. "|" .. (s.status and s.status.name or "")
    end
    eq(said(), "Fire 1.5|Ice 0.5|Faint", "all")
    eq(said({ signs_weak = false }), "|Ice 0.5|Faint", "no weak")
    eq(said({ signs_resist = false }), "Fire 1.5||Faint", "no resist")
    eq(said({ signs_status = false }), "Fire 1.5|Ice 0.5|", "no status")
    eq(said({ signs_weak = false, signs_resist = false, signs_status = false }), "nil", "none")
end)

test("odd rows and buildups raise nothing", function()
    for _, r in ipairs({ {}, { body = 5 }, { body = {}, part_rows = 3 }, { body = { Fire = "x", Ice = 0 / 0 },
        part_rows = { 5, { kind = "weak" }, { kind = "weak", mult = { Fire = math.huge, Slash = "a" } } } }, 7 }) do
        for _, b in ipairs({ {}, { 5, {}, { active = true }, { value = 0 / 0, max = 1 }, { value = 1, max = "x" },
            { active = true, remain = 1 / 0 } }, "x" }) do
            eq(SignsModel.build(r, b, 0, ON), nil, "nothing to say")
        end
    end
end)

T.finish()
