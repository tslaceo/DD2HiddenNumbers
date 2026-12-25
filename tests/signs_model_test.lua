package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local SignsModel = require("DD2DamageMeter/signs_model")
local R = require("stubs/reframework")
local EnemyTable = require("DD2DamageMeter/game/enemy_table")

-- The settings with every sign on, `over` in their place.
local function settings(over)
    local v = { signs_weak = true, signs_resist = true, signs_status = "closest" }
    for k, x in pairs(over or {}) do v[k] = x end
    return { values = v }
end
local ON = settings()

-- The eight columns at ×1, `over` in their place.
local function values(over)
    local b = { Slash = 1, Blow = 1, Shoot = 1, Fire = 1, Ice = 1, Thunder = 1, Light = 1, Magic = 1 }
    for jt, v in pairs(over or {}) do b[jt] = v end
    return b
end

-- A weak part of the table: its type ("head", "other"...) and its values, ×1 but for `over`.
local function weak(part, over) return { no = 1, part = part, mult = values(over) } end

-- The boss's table with this body and these weak parts, as game/enemy_table.lua gives it.
local function row(body, parts, state)
    return { chara_id = 7, state = state or "Normal", body = values(body), weak = parts or {} }
end

-- What the row says but for the status: "head 1.5 +Blow +Light -Fire -Shoot", nil for nothing.
local function told(signs)
    if signs == nil then return nil end
    local out = {}
    if signs.place then out[1] = signs.place.kind .. " " .. string.format("%g", signs.place.times) end
    if signs.weak_weapon then out[#out + 1] = "+" .. signs.weak_weapon end
    for _, jt in ipairs(signs.weak) do out[#out + 1] = "+" .. jt end
    for _, jt in ipairs(signs.resist) do out[#out + 1] = "-" .. jt end
    if signs.resist_weapon then out[#out + 1] = "-" .. signs.resist_weapon end
    return table.concat(out, " ")
end

local function said(r, s) return told(SignsModel.build(r, nil, 0, s or ON)) end

local function status(rows, t, s)
    local signs = SignsModel.build(nil, rows, t, s or ON)
    return signs and signs.status or nil
end

local function building(id, name, value, max) return { id = id, name = name, value = value, max = max } end

local function active(id, name, remain, duration, at)
    return { id = id, name = name, active = true, remain = remain, duration = duration, at = at }
end

-- the place ------------------------------------------------------------------------------------------------------

test("what the weak place is called, however little a blow does more there", function()
    local function called(state, ...)
        return tostring(SignsModel.weak_place({ body = values(), weak = { ... }, state = state }))
    end
    eq(called("Normal", weak("head", { Slash = 1.1, Blow = 1.1 })), "head", "under what the row under the bar tells")
    eq(called("Normal", weak("other", { Slash = 2, Blow = 2 }), weak("head", { Slash = 1.5, Blow = 1.5 })), "spot",
        "the one a melee hit does the most to")
    eq(called("Normal", weak("other", { Slash = 2, Blow = 2 }), weak("head", { Slash = 2, Blow = 3 })), "head", "a tie")
    eq(called("HeartExposure", weak("other")), "heart"); eq(called("HeartExposure", weak("head")), "head")
    eq(called("Normal", weak("other", { Slash = "x" })), "spot", "one it cannot be told of")
    eq(called("Normal"), "nil", "no weak part")
end)


-- The place alone.
local function placed(r)
    local signs = SignsModel.build(r, nil, 0, ON)
    return signs and signs.place and told({ place = signs.place, weak = {}, resist = {} })
end

test("place: how many times as much a melee hit does on the weak part as on the body, the smaller of the two types",
    function()
    eq(placed(row(nil, { weak("other", { Slash = 2.5, Blow = 2.5 }) })), "spot 2.5", "both alike")
    eq(placed(row({ Slash = 0.5 }, { weak("other", { Slash = 2, Blow = 1.5 }) })), "spot 1.5", "4 and 1.5")
    eq(placed(row({ Blow = 0.5 }, { weak("other", { Slash = 1.3, Blow = 2 }) })), "spot 1.3", "1.3 and 4")
    eq(placed(row(nil, { weak("other", { Slash = 3, Blow = 1 }) })), nil, "nothing more for a blunt weapon: none")
end)

test("place: from 1.2 on, to one decimal, whole from 10 on", function()
    local function times(v, body)
        return placed(row({ Slash = body, Blow = body }, { weak("other", { Slash = v, Blow = v }) }))
    end
    eq(times(1.2, 1), "spot 1.2", "1.2"); eq(times(1.18, 1), nil, "less")
    eq(times(1.1, 0.75), "spot 1.5", "1.4667"); eq(times(1.5, 0.8), "spot 1.9", "1.875")
    eq(times(0.29, 0.04), "spot 7.3", "7.25: a half up, whatever the floats")
    eq(times(1.25, 1), "spot 1.3", "1.25"); eq(times(2, 1), "spot 2", "whole")
    eq(times(9.94, 1), "spot 9.9", "under 10"); eq(times(9.96, 1), "spot 10", "10 as shown")
    eq(times(10.4, 1), "spot 10", "whole"); eq(times(3, 0.2), "spot 15", "15")
end)

test("place: the numbers the game keeps as floats count as what they are", function()
    local function float(v) return (string.unpack("f", string.pack("f", v))) end
    eq(placed(row({ Slash = float(0.8), Blow = float(0.8) }, { weak("other", { Slash = float(0.96),
        Blow = float(0.96) }) })), "spot 1.2", "0.96 / 0.8")
end)

test("place: of several weak parts the one with the most, on a tie a head; its word", function()
    local function part(kind, v) return weak(kind, { Slash = v, Blow = v }) end
    eq(placed(row(nil, { part("head", 1.3), part("other", 1.6) })), "spot 1.6", "the most")
    eq(placed(row(nil, { part("other", 1.6), part("head", 1.6) })), "head 1.6", "a tie: the head")
    eq(placed(row(nil, { part("head", 1.6), part("other", 1.6) })), "head 1.6", "in any order")
    eq(placed(row(nil, { part("body", 1.6) })), "spot 1.6", "another part")
    eq(placed(row(nil, { part("other", 10) }, "HeartExposure")), "heart 10", "the open heart")
    eq(placed(row(nil, { part("head", 1.6) }, "HeartExposure")), "head 1.6", "a head is a head in any state")
end)

test("place: several weak parts of one word: the smallest number of those worth telling, so that it holds for each",
    function()
    local function part(kind, v, over)
        local p = weak(kind, { Slash = v, Blow = v })
        for jt, x in pairs(over or {}) do p.mult[jt] = x end
        return p
    end
    eq(placed(row(nil, { part("head", 3), part("head", 15), part("head", 7.5) })), "head 3", "three heads")
    eq(placed(row(nil, { part("head", 2), part("head", 1.1) })), "head 2", "a head under 1.2 is not worth telling")
    eq(placed(row(nil, { part("head", 2), part("head", 1.2) })), "head 1.2", "one at 1.2 is")
    eq(placed(row(nil, { part("head", 2), part("other", 1.5) })), "head 2", "a part of another word does not count")
    eq(placed(row(nil, { part("other", 2), part("head", 1.3), part("body", 1.5) })), "spot 1.5",
        "all but the heads have one word")
    eq(placed(row(nil, { part("other", 10), part("head", 2), part("other", 5) }, "HeartExposure")), "heart 5",
        "the heart too")
    -- which part it is, and so the signs, goes by the largest as ever
    eq(said(row(nil, { part("head", 2, { Fire = 2 }), part("head", 3, { Ice = 2, Shoot = 3 }) })), "head 2 +Ice",
        "the signs of the best one, the number of the least")
end)

test("place: none without a weak part or without its or the body's melee values", function()
    eq(placed(row({ Slash = 0.5 })), nil, "no weak part")
    local r = row(nil, { weak("head", { Slash = 2, Blow = 2 }) })
    r.weak[1].mult.Blow = nil
    eq(placed(r), nil, "the part's Blow not read")
    eq(placed(row({ Slash = 0, Blow = 0 }, { weak("head") })), nil, "a body that takes nothing: no such number")
end)

-- elements --------------------------------------------------------------------------------------------------------

test("elements: against the four's median, not against ×1", function()
    eq(said(row({ Fire = 0.5, Ice = 0.4, Thunder = 0.4, Light = 0.4 })), "+Fire", "0.5 is the best this boss offers")
    eq(said(row({ Fire = 1.5, Ice = 1.5, Thunder = 1.5, Light = 1.5 })), nil, "×1.5 of all four: none stands out")
    eq(said(row({ Fire = 1.2, Ice = 1, Thunder = 0.75, Light = 1 })), "+Fire -Thunder", "1.2 and 0.75 are in")
    eq(said(row({ Fire = 1.18, Ice = 1, Thunder = 0.77, Light = 1 })), nil, "1.18 and 0.77 are not")
    eq(said(row({ Fire = 1, Ice = 0.8, Thunder = 0.6, Light = 0.4 })), "+Fire -Light",
        "the mean of the middle two: 0.7")
end)

test("elements: at most two of each, the furthest first, equal ones in one order", function()
    eq(said(row({ Fire = 2, Ice = 3, Thunder = 0.5, Light = 0.1 })), "+Ice +Fire -Light -Thunder", "median 1.25")
    eq(said(row({ Fire = 2, Ice = 1, Thunder = 1, Light = 2 })), "+Fire +Light -Ice -Thunder", "equal: as listed")
    eq(said(row({ Fire = 0, Ice = 0, Thunder = 0, Light = 1 })), nil, "a median of 0: nothing to compare with")
end)

test("elements: the weak part has its say: good there or on the body and no worse than usual on the other", function()
    local function at(body, part) return said(row(body, { weak("other", part) })) end
    local hard = { Slash = 2, Blow = 2, Shoot = 2 }
    local function part(over)
        for jt, v in pairs(hard) do over[jt] = v end
        return over
    end
    eq(at({}, part({ Ice = 1.5 })), "spot 2 +Ice", "good there, usual on the body")
    eq(at({ Ice = 1.5 }, part({})), "spot 2 +Ice", "the other way round")
    eq(at({ Ice = 0.8 }, part({ Ice = 1.5 })), "spot 2", "good there, bad on the body")
    eq(at({ Fire = 0.4 }, part({})), "spot 2 -Fire", "bad on the body, usual there")
    eq(at({ Fire = 0.4 }, part({ Fire = 1.1 })), "spot 2", "bad on the body, better than usual there: not wasted")
    -- a weak part that is no place is not looked at: nobody is sent there
    eq(said(row({}, { weak("other", { Ice = 1.5 }) })), nil, "no place, the body alone")
end)

test("elements: none while one of the four is not known", function()
    local r = row({ Fire = 2 })
    r.body.Ice = nil
    eq(said(r), nil, "nothing to compare with")
end)

-- weapon types ------------------------------------------------------------------------------------------------------

test("weapon types: only one that stands out, by the three's median, at most one of each", function()
    eq(said(row({ Slash = 0.8, Blow = 1.5, Shoot = 0.8 })), "+Blow", "1.875 times the median")
    eq(said(row({ Slash = 1, Blow = 1.4, Shoot = 0.5 })), "+Blow -Shoot", "1.4 and 0.5 are in")
    eq(said(row({ Slash = 1, Blow = 1.38, Shoot = 0.52 })), nil, "1.38 and 0.52 are not")
    eq(said(row({ Slash = 0.5, Blow = 0.75, Shoot = 0.5 }, { weak("head", { Slash = 1, Blow = 0.9, Shoot = 1 }) })),
        "head 1.2", "blunt is the worse one on the head: not told")
end)

test("weapon types: an arrow does ×1.0 on a head whatever its table says: none is green for a head's value", function()
    local arrows = { Slash = 1.25, Blow = 1.25, Shoot = 2 }
    eq(said(row(nil, { weak("head", arrows) })), "head 1.3", "a head: 2 is not what arrows do there")
    eq(said(row(nil, { weak("other", arrows) })), "spot 1.3 +Shoot", "another part: they do")
    -- the body easy to shoot: the head with its real ×1.0 is worse than usual for them
    eq(said(row({ Shoot = 1.5 }, { weak("head", { Slash = 2, Blow = 2, Shoot = 3 }) })), "head 2", "nor for the body's")
    -- the red side goes by the table as before
    eq(said(row({ Shoot = 0.5 }, { weak("head", { Slash = 2, Blow = 2, Shoot = 2 }) })), "head 2 -Shoot", "red")
    eq(said(row(nil, { weak("head", { Slash = 2, Blow = 2, Shoot = 0.5 }) })), "head 2 -Shoot", "by the head's value")
    -- the other types stay
    eq(said(row(nil, { weak("head", { Slash = 2, Blow = 3, Shoot = 2 }) })), "head 2 +Blow", "blunt on a head")
end)

-- the real ones -----------------------------------------------------------------------------------------------------

local COLUMNS = { "Slash", "Blow", "Shoot", "Fire", "Ice", "Thunder", "Light", "Magic" }
local TYPE_NO = { head = 0, body = 1, other = 2 }

-- The value as the game keeps it: in 32 bits, 1.2 is a little more than 1.2.
local function single(v) return (string.unpack("f", string.pack("f", v))) end

-- The table of a boss of boss_tables.lua in `state`: read by game/enemy_table.lua from a character who has it in use.
local function boss_row(boss, state)
    R.new()
    EnemyTable.reset()
    local list, by_no = {}, {}
    for _, p in ipairs(boss.parts) do
        for _, no in ipairs(p.no) do
            local param = R.object("app.IntermediateRegionParam",
                { _RegionNo = no, _RegionType = TYPE_NO[p.part], _Attr = p.weak and 256 or 0 }, {
                get_RegionNo = function() return no end,
                get_RegionType = function() return TYPE_NO[p.part] end,
                ["getDamageAdjustRatePys(app.AttackUserData.AttrPhysicsEnum)"] = function(_, i)
                    return single(p[i + 1])
                end,
                ["getDamageAdjustRateMgc(app.AttackUserData.ElementType)"] = function(_, i)
                    return single(p[i == 0 and 8 or i + 3])
                end,
            })
            list[#list + 1], by_no[no] = param, param
        end
    end
    local params = R.list(list, "System.Collections.Generic.List`1<app.IntermediateRegionParam>")
    local states = R.list({ R.object("app.IntermediateRegionStatusParam", {}, {
        get_StatusId = function() return state end,
        get_IntermediateRegionParams = function() return params end,
    }) }, "System.Collections.Generic.List`1<app.IntermediateRegionStatusParam>")
    local data = R.object("app.IntermediateRegionStatusData", {},
        { get_IntermediateRegionStatusParams = function() return states end })
    local rsc = R.object("app.RegionStatusCtrl", {}, {
        get_PrioStatusId = function() return state end,
        get_RegionStatusDataProp = function() return data end,
        ["getActiveRegionParam(System.Int32)"] = function(_, no) return by_no[no] end,
    })
    local calc = R.object("app.ExceptPlayerDamageCalculator", {}, { get_RegionStatusCtrl = function() return rsc end })
    local c = R.character{ go = "ch250000_00_1", chara_id = 7 }
    c.methods.get_DamageCalculator = function() return calc end
    local tbl = EnemyTable.read(c, 7, 1)
    for jt, v in pairs(tbl.body) do eq(type(v), "number", jt) end
    return tbl
end

test("the bosses of the game, each by its own table", function()
    local SAID = {
        ["ch222005_00 Normal"] = "head 4 +Thunder -Shoot",
        ["Skeleton Lord Normal"] = "+Blow +Light",
        ["Barbatos Normal"] = "nothing",
        ["Dullahan Normal"] = "head 2 +Light",
        ["Dullahan GhostWrapped"] = "head 2 +Light",
        ["Cyclops Normal"] = "head 1.3 +Blow +Thunder",
        ["Cyclops Angry"] = "spot 1.5 +Blow +Thunder +Light -Fire -Ice -Shoot",
        ["Norgan Giant Normal"] = "head 1.9 +Fire -Ice",
        ["Norgan Giant Angry"] = "head 1.9 +Fire -Ice",
        ["Blemmyae Normal"] = "spot 2.5 +Thunder -Fire",
        ["Blemmyae Angry"] = "spot 2.5 +Thunder -Fire",
        ["Snowfoot Normal"] = "head 1.7 +Thunder -Fire",
        ["Snowfoot Angry"] = "head 1.7 +Thunder -Fire",
        ["Griffin Normal"] = "head 3 +Fire -Thunder -Shoot",
        ["Gagana Normal"] = "head 1.3 +Ice -Fire",
        ["Gagana Angry"] = "head 1.3 +Ice -Fire",
        ["Gorechimera Normal"] = "head 1.3 +Light -Thunder",
        ["Minotaur Normal"] = "head 1.6",
        ["Goreminotaur Normal"] = "head 1.2",
        ["Fimbul Normal"] = "head 1.6 +Fire -Ice",
        ["Fimbul HeartExposure"] = "heart 2.4 +Fire -Ice",
        ["Fallen Dragon Normal"] = "nothing",
        ["Fallen Dragon HeartExposure"] = "heart 10 +Light -Shoot",
        ["ch258002_20 HeartExposure"] = "heart 5 +Light",
        ["ch261000_00 Normal"] = "head 1.5 +Ice -Fire",
        ["ch261000_01 Normal"] = "head 1.5 +Fire -Ice",
        ["ch261000_02 Normal"] = "head 1.5 +Light -Thunder",
        ["ch261000_02 Rampage"] = "head 1.3 +Light -Thunder",
    }
    local met = 0
    for _, boss in ipairs(require("boss_tables")) do
        for _, state in ipairs(boss.states) do
            local want = SAID[boss.kinds .. " " .. state] or SAID[boss.name .. " " .. state]
            eq(said(boss_row(boss, state)) or "nothing", want, boss.name .. " " .. boss.kinds .. " " .. state)
            met = met + 1
        end
    end
    eq(met, 29, "all of them")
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

test("status: one that lasts less than a second is a jolt, not a state: the next one stands there", function()
    local jolt = active(13, "Electric", 0.4, 0.5, 50)
    eq(status({ active(5, "FireSpread", 9, 15, 50), jolt }, 50).name, "FireSpread", "the burning stays")
    eq(status({ building(1, "Poison", 40, 100), jolt }, 50).name, "Poison", "or the one that builds")
    eq(status({ jolt }, 50), nil, "alone: none")
    local loading = building(13, "Electric", 0.9, 1)
    loading.duration = 0.5
    eq(status({ loading, building(1, "Poison", 40, 100) }).name, "Poison", "nor while it builds")
    eq(status({ active(3, "Faint", 0.4, 1, 50) }, 50).name, "Faint", "a second is enough, however little is left")
    eq(status({ active(3, "Faint", 0.4, nil, 50) }, 50).name, "Faint", "one whose duration is not known is shown")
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

test("no table known, or one without a body: no place, weak and resist empty, nothing invented", function()
    for what, unknown in pairs({ ["no table"] = false, ["no body"] = { chara_id = 7, body = {}, weak = {} } }) do
        local signs = SignsModel.build(unknown or nil, { building(3, "Faint", 5, 10) }, 0, ON)
        eq(told(signs), "", what .. ": nothing of it"); eq(signs.status.name, "Faint", "the status")
    end
end)

test("nil when nothing is left to say", function()
    eq(SignsModel.build(nil, nil, 0, ON), nil, "nothing known")
    eq(SignsModel.build(row(), {}, 0, ON), nil, "×1 everywhere, no status")
end)

test("each kind of sign by its own switch: the place and the green, the red, the status", function()
    local rows = { building(3, "Faint", 5, 10) }
    local r = row({ Fire = 1.5, Ice = 0.5, Blow = 1.5, Shoot = 0.5 }, { weak("head", { Slash = 2, Blow = 3,
        Shoot = 1 }) })
    local function all(over)
        local s = SignsModel.build(r, rows, 0, settings(over))
        return s == nil and "nil" or told(s) .. "|" .. (s.status and s.status.name or "")
    end
    eq(all(), "head 2 +Blow +Fire -Ice -Shoot|Faint", "all")
    eq(all({ signs_weak = false }), "-Ice -Shoot|Faint", "the red alone")
    eq(all({ signs_resist = false }), "head 2 +Blow +Fire|Faint", "no red")
    eq(all({ signs_status = "off" }), "head 2 +Blow +Fire -Ice -Shoot|", "no status")
    eq(all({ signs_status = "all" }), "head 2 +Blow +Fire -Ice -Shoot|", "all of them: none in the row")
    for _, value in ipairs({ "off", "all" }) do
        eq(all({ signs_weak = false, signs_resist = false, signs_status = value }), "nil", "none: " .. value)
    end
    -- a switch changes what is shown, not what is true: what is wasted is judged with the weak part all the same
    r = row({ Fire = 0.4 }, { weak("head", { Slash = 2, Blow = 2, Shoot = 2, Fire = 1.1 }) })
    eq(all({ signs_weak = false }), "|Faint", "fire is worth it on the head")
end)

test("odd rows and buildups raise nothing", function()
    for _, r in ipairs({ {}, { body = 5 }, { body = {}, weak = 3 }, { body = { Fire = "x", Ice = 0 / 0, Slash = 1,
        Blow = 1 }, weak = { 5, {}, { mult = 7 }, { part = {}, mult = { Slash = math.huge, Blow = "a" } } } }, 7 }) do
        for _, b in ipairs({ {}, { 5, {}, { active = true }, { value = 0 / 0, max = 1 }, { value = 1, max = "x" },
            { active = true, remain = 1 / 0 } }, "x" }) do
            eq(SignsModel.build(r, b, 0, ON), nil, "nothing to say")
        end
    end
end)

T.finish()
