package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Keepers = require("stubs/keepers")
local names_game = require("DD2DamageMeter/game/names_game")
local Buildup = require("DD2DamageMeter/game/buildup")
local i18n = require("DD2DamageMeter/i18n")
local Skin = require("DD2DamageMeter/native/skin")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")

local ENUM = "app.StatusConditionDef.StatusConditionEnum"

local function world()
    R.new()
    R.enum(ENUM, { None = 0, Poison = 1, Faint = 3, FireSpread = 5, VirulentPoison = 7, Frostbite = 8,
        Electric = 13, EnchantFire = 15, EnchantIce = 16, EnchantThunder = 17 })
    names_game.reset()
    Buildup.reset()
end

-- An app.StatusConditionInfo: o.id, o.value (read anew each call, so a test changes it), o.max (EnduranceMax of the
-- second action param; the first has none), o.resist, o.level; o.active (get_IsActive), o.remain (get_ActiveRemainTime,
-- frames; -1 by default), o.timer = { n, frames }: ActiveTimerMaxFrame of the n-th action param (the list as long as
-- needed; the first param has an ActiveTimerMaxFrame of 0 when it is not the n-th, the others none).
local function info(o)
    local fields = { { _Rate = 1 }, { EnduranceMax = o.max } }
    if o.timer then
        fields[1].ActiveTimerMaxFrame = 0
        for i = #fields + 1, o.timer[1] do fields[i] = { _Rate = 1 } end
        fields[o.timer[1]].ActiveTimerMaxFrame = o.timer[2]
    end
    local params = {}
    for i, f in ipairs(fields) do params[i] = R.object("app.StatusConditionActionParam", f) end
    local res = R.object("app.StatusConditionParamRes", { _ActionParamList = R.list(params,
        "System.Collections.Generic.List`1<app.StatusConditionActionParam>") })
    return R.object("app.StatusConditionInfo", {}, {
        get_StatusConditionId = function() return o.id end,
        getEnduranceValue = function() return o.value end,
        get_ParamRes = function() return res end,
        get_ResistanceRate = function() return o.resist end,
        get_ImmunityLevel = function() return o.level end,
        get_IsActive = function() return o.active == true end,
        get_ActiveRemainTime = function() return o.remain or -1 end,
    })
end

-- A boss whose StatusConditionCtrl lists these statuses (each made by info); flag its EnableStatusConditionFlag (none
-- by default).
local function boss(statuses, go, flag)
    local c = R.character{ go = go or "ch250000_00", hp = 40000, max_hp = 90000 }
    local infos = {}
    for i, o in ipairs(statuses) do infos[i] = info(o) end
    c.ctrl = R.object("app.StatusConditionCtrl", { StatusConditionInfoList = R.list(infos,
        "System.Collections.Generic.List`1<app.StatusConditionInfo>"), EnableStatusConditionFlag = flag })
    c.methods.get_StatusConditionCtrl = function() return c.ctrl end
    return c
end

-- A read's rows as "name value/max" joined by " | "; an active row "name active remain/duration".
local function text(rows)
    if rows == nil then return "nil" end
    local out = {}
    for _, r in ipairs(rows) do
        if r.active then
            out[#out + 1] = tostring(r.name or r.id) .. " active " .. tostring(r.remain) .. "/" .. tostring(r.duration)
        else
            out[#out + 1] = tostring(r.name or r.id) .. " " .. tostring(r.value) .. "/" .. tostring(r.max)
        end
    end
    return table.concat(out, " | ")
end

-- A row's every field, "key=value" sorted and joined by " ".
local function fields(row)
    local out = {}
    for k, v in pairs(row) do out[#out + 1] = tostring(k) .. "=" .. tostring(v) end
    table.sort(out)
    return table.concat(out, " ")
end

test("the statuses building, in id order: value and threshold; those at 0 left out", function()
    world()
    local c = boss({ { id = 5, value = 1800, max = 5000 }, { id = 1, value = 0, max = 3000 },
        { id = 3, value = 313, max = 1400 }, { id = 8, value = 0, max = 800 } })
    local rows = Buildup.read(c, 1)
    eq(text(rows), "Faint 313/1400 | FireSpread 1800/5000", "Faint (3) before FireSpread (5)")
    eq(rows[1].id, 3, "its StatusConditionEnum value")
    eq(Buildup.READ_EVERY, 0.1, "READ_EVERY")
end)

test("the threshold is EnduranceMax of the action param that has it; none without one", function()
    world()
    local o = { id = 3, value = 200, max = 1400 }
    local c = boss({ o, { id = 1, value = 50 } })
    local rows = Buildup.read(c, 1)
    eq(rows[1].max, nil, "Poison: no param with EnduranceMax, no threshold")
    eq(rows[2].max, 1400, "Faint: the second param's EnduranceMax")
end)

test("a row is what the game says now and nothing worked out of the reads before", function()
    world()
    local o = { id = 3, value = 100, max = 1400, resist = 0.2, level = 1, timer = { 3, 480 } }
    local p = { lean = 1000, blown = 1000 }
    local c = boss({ o })
    local hc = R.object("app.HitController", {}, {
        ["getDmgReactionLeanPoint(System.Int32)"] = function() return p.lean end,
        ["getDmgReactionBlownPoint(System.Int32)"] = function() return p.blown end,
        ["getNextThreshold(System.Boolean, System.Int32)"] = function() return 65000 end,
    })
    for i, v in ipairs({ 100, 213, 180, 390 }) do -- rising, falling, rising
        o.value, p.lean, p.blown = v, 10 * v, 10 * v
        local rows = Buildup.read(c, i, hc)
        eq(fields(rows[1]), "id=lean max=65000 value=" .. 10 * v, "a stagger, read " .. i)
        eq(fields(rows[2]), "id=blown max=65000 value=" .. 10 * v, "a knock-down")
        eq(fields(rows[3]), "duration=8.0 id=3 immunity=1 max=1400 name=Faint resistance=0.2 value=" .. v, "a status")
    end
end)

test("read at most every 0.1 s: the last answer in between; another character is read at once", function()
    world()
    local o = { id = 3, value = 100, max = 1400 }
    local c = boss({ o })
    eq(Buildup.read(c, 1)[1].value, 100, "read")
    o.value = 200
    eq(Buildup.read(c, 1.05)[1].value, 100, "0.05 s later: the last answer")
    eq(Buildup.read(c, 1.1)[1].value, 200, "0.1 s later: read again")
    local other = boss({ { id = 5, value = 700, max = 5000 } }, "ch250001_00")
    eq(Buildup.read(other, 1.12)[1].name, "FireSpread", "another boss: read now")
    o.value = 300
    eq(Buildup.read(c, 1.13)[1].value, 300, "the first again: read now too")
    eq(Buildup.read(c, nil)[1].value, 300, "no time: its last answer, nothing read")
    -- a clock that went back reads again
    o.value = 400
    eq(Buildup.read(c, 0.5)[1].value, 400, "t went back: read")
end)

test("the resistance and immunity level are read with the row; the name is nil for an id the enum lacks", function()
    world()
    local rows = Buildup.read(boss({ { id = 3, value = 10, max = 100, resist = 0.2, level = 1 },
        { id = 42, value = 5, max = 100 } }), 1)
    eq(rows[1].resistance, 0.2, "ResistanceRate"); eq(rows[1].immunity, 1, "ImmunityLevel")
    eq(rows[2].id, 42, "an id the enum has no member for"); eq(rows[2].name, nil, "no name")
end)

test("poison's row is poison's: the enum's last member, Start, has the same value", function()
    world()
    -- the whole enum as the game has it (build 26256634)
    R.enum(ENUM, { Invalid = 0, Poison = 1, Sleep = 2, Faint = 3, Wet = 4, FireSpread = 5, OilSpread = 6,
        VirulentPoison = 7, Frostbite = 8, Freeze = 9, Oil = 10, Silence = 11, Stone = 12, Electric = 13,
        WetElectric = 14, EnchantFire = 15, EnchantIce = 16, EnchantThunder = 17, Original1 = 18, Original2 = 19,
        Original3 = 20, Brainwash = 21, Takeover = 22, Blind = 23, Cold = 24, EnchantLight = 25, End = 26, Start = 1 })
    local rows = Buildup.read(boss({ { id = 1, value = 20, max = 100 } }), 1)
    eq(text(rows), "Poison 20/100", "its name")
    i18n.set("ru")
    eq(BuildupBars.label(rows[1]), "Отравление", "its word")
    i18n.set("en")
    eq(BuildupBars.label(rows[1]), "Blighted", "its word in English")
    eq(table.concat({ Skin.icon(rows[1].name) }, " "), "0 5", "its sign")
    eq(BuildupBars.color_of(rows[1].name), 0xFF6AD18F, "its colour, green")
end)

test("unreadable: nil without raising; reset forgets the last answer", function()
    world()
    eq(Buildup.read(nil, 1), nil, "no character")
    local c = R.character{ go = "ch250000_00" }
    eq(Buildup.read(c, 1), nil, "no StatusConditionCtrl")
    c.methods.get_StatusConditionCtrl = function() return R.object("app.StatusConditionCtrl", {}) end
    eq(Buildup.read(c, 2), nil, "no list")
    local broken = R.object("app.StatusConditionInfo", {}, {
        get_StatusConditionId = function() error("gone") end,
        getEnduranceValue = function() error("gone") end,
    })
    c.methods.get_StatusConditionCtrl = function()
        return R.object("app.StatusConditionCtrl", { StatusConditionInfoList = R.list({ broken, false, 5 }) })
    end
    eq(Buildup.read(c, 3), nil, "entries that cannot be read")
    c.methods.get_StatusConditionCtrl = function() error("destroyed") end
    eq(Buildup.read(c, 4), nil, "the controller raises")
    -- a value that is not a number is left out
    local ok = boss({ { id = 3, value = "x", max = 100 }, { id = 5, value = 0 / 0, max = 100 },
        { id = 1, value = 20, max = 100 } })
    eq(text(Buildup.read(ok, 5)), "Poison 20/100", "the finite value only")
    -- between two reads the last answer; none after a reset
    local o = { id = 3, value = 100, max = 1000 }
    local d = boss({ o }, "ch250002_00")
    Buildup.read(d, 10)
    o.value = 200
    eq(Buildup.read(d, 10.05)[1].value, 100, "the last answer")
    Buildup.reset()
    eq(Buildup.read(d, 10.05)[1].value, 200, "reset: read anew")
end)

-- The poise ------------------------------------------------------------------------------------------------

local LEAN = "getDmgReactionLeanPoint(System.Int32)"
local BLOWN = "getDmgReactionBlownPoint(System.Int32)"
local THRESHOLD = "getNextThreshold(System.Boolean, System.Int32)"

-- The boss's app.HitController with Fimbul's thresholds (lean 65 000, blown 195 000): o.lean, o.blown its points (read
-- anew each call); o.index the one index that answers (-1 by default), o.asked the indexes asked, in order.
local function hit_ctrl(o)
    o.asked = {}
    local function at(i, v)
        o.asked[#o.asked + 1] = i
        if i == (o.index or -1) then return v end
        return nil
    end
    return R.object("app.HitController", {}, {
        [LEAN] = function(_, i) return at(i, o.lean) end,
        [BLOWN] = function(_, i) return at(i, o.blown) end,
        [THRESHOLD] = function(_, blown, i)
            if i ~= (o.index or -1) then return nil end
            return blown and 195000 or 65000
        end,
    })
end

test("the stagger and knock-down rows from the HitController, before the statuses, each while above 0", function()
    world()
    local p = { lean = 41841, blown = 41841 }
    local c, hc = boss({ { id = 3, value = 313, max = 1400 } }), hit_ctrl(p)
    local rows = Buildup.read(c, 1, hc)
    eq(text(rows), "lean 41841/65000 | blown 41841/195000 | Faint 313/1400",
        "lean, then blown, then the statuses")
    eq(rows[1].id, "lean", "the id lean"); eq(rows[2].id, "blown", "and blown"); eq(rows[1].name, nil, "no status name")
    p.lean = 0
    eq(text(Buildup.read(c, 2, hc)), "blown 41841/195000 | Faint 313/1400", "lean at 0: no row")
    p.blown = 0
    eq(text(Buildup.read(c, 3, hc)), "Faint 313/1400", "both at 0: the statuses alone")
end)

test("the poise at index -1; when -1 gives nothing, at 0", function()
    world()
    local p = { lean = 900, blown = 900 }
    local c = boss({})
    local rows = Buildup.read(c, 1, hit_ctrl(p))
    eq(text(rows), "lean 900/65000 | blown 900/195000", "at -1")
    eq(table.concat(p.asked, ","), "-1,-1", "-1 asked, once for each")
    p.index = 0
    rows = Buildup.read(c, 2, hit_ctrl(p))
    eq(text(rows), "lean 900/65000 | blown 900/195000", "-1 gives nothing: at 0")
    eq(table.concat(p.asked, ","), "-1,0,-1,0", "-1, then 0")
    p.index = 7
    eq(Buildup.read(c, 3, hit_ctrl(p)), nil, "neither, and no status in the list: nothing read, nil")
end)

test("no HitController, the statuses alone; a HitController alone, the poise rows; neither, nil", function()
    world()
    local c = boss({ { id = 3, value = 313, max = 1400 } })
    eq(text(Buildup.read(c, 1)), "Faint 313/1400", "no HitController")
    local bare = R.character{ go = "ch250001_00" }
    eq(text(Buildup.read(bare, 1, hit_ctrl({ lean = 10, blown = 10 }))), "lean 10/65000 | blown 10/195000",
        "no status list: the poise rows")
    eq(Buildup.read(R.character{ go = "ch250002_00" }, 1, R.object("app.HitController", {})), nil, "neither: nil")
    local broken = R.object("app.HitController", {}, { [LEAN] = function() error("gone") end })
    eq(text(Buildup.read(c, 2, broken)), "Faint 313/1400", "a HitController that raises: no poise row")
end)

-- The time left ---------------------------------------------------------------------------------------------

-- Faint on the snow ogre (read in the game): set off, 477.94 frames left of its 480 (the third param's).
local function ogre_faint(value)
    return { id = 3, value = value, max = 1400, active = true, remain = 477.94, timer = { 3, 480 }, resist = 0.2,
        level = 1 }
end

test("an active status's row: the time left and the duration in seconds, at the read's t", function()
    world()
    local rows = Buildup.read(boss({ ogre_faint(0) }), 5)
    eq(#rows, 1, "one row")
    local r = rows[1]
    eq(r.id, 3, "its id"); eq(r.name, "Faint", "its name"); eq(r.active, true, "active")
    near(r.remain, 477.94 / 60, 1e-9, "477.94 frames: about 7.97 s")
    eq(r.duration, 8, "ActiveTimerMaxFrame 480: 8 s"); eq(r.at, 5, "the t of the read")
    eq(r.resistance, 0.2, "the resistance as now"); eq(r.immunity, 1, "the immunity level as now")
    eq(r.value, nil, "no buildup value: an active row does not stand on it"); eq(r.max, nil, "nor a threshold")
end)

test("the buildup at the threshold while active gives the same active row, one row, not two", function()
    world()
    local at_0 = Buildup.read(boss({ ogre_faint(0) }, "ch250000_00"), 5)
    local at_max = Buildup.read(boss({ ogre_faint(1400) }, "ch250001_00"), 5)
    eq(#at_max, 1, "one row")
    eq(fields(at_max[1]), fields(at_0[1]), "the same row as at 0")
    eq(fields(at_max[1]):find("value", 1, true), nil, "no value in it")
end)

test("active with no time left (-1, as EnchantThunder was) gives no timer: no row at 0, the building row above it",
    function()
    world()
    -- not an enchant (those have no row at all): Poison active at -1, as the probe saw EnchantThunder
    local poison = { id = 1, value = 0, active = true, remain = -1, timer = { 2, 3600 } }
    eq(text(Buildup.read(boss({ poison }), 1)), "", "active at -1, its buildup 0: no row")
    poison.remain = 0
    eq(text(Buildup.read(boss({ poison }, "ch250001_00"), 1)), "", "0 frames left: none either")
    local faint = { id = 3, value = 50, max = 1400, active = true, remain = -1, timer = { 3, 480 } }
    local rows = Buildup.read(boss({ faint }, "ch250002_00"), 1)
    eq(text(rows), "Faint 50/1400", "active at -1 with buildup: the building row")
    eq(rows[1].active, nil, "not active")
end)

test("the status ends: back to the building row while its buildup is above 0, else none", function()
    world()
    local o = ogre_faint(0)
    local c = boss({ o })
    eq(text(Buildup.read(c, 1)), "Faint active " .. tostring(477.94 / 60) .. "/" .. tostring(480 / 60), "active")
    o.remain = 60
    eq(Buildup.read(c, 1.2)[1].remain, 1, "60 frames: 1 s")
    eq(Buildup.read(c, 1.2)[1].at, 1.2, "at the new read")
    o.active, o.remain, o.value = false, -1, 300
    local rows = Buildup.read(c, 1.4)
    eq(text(rows), "Faint 300/1400", "over, its buildup 300: the building row")
    local r = rows[1]
    eq(r.active, nil, "inactive: active nil"); eq(r.remain, nil, "no remain")
    eq(r.duration, 8, "how long it lasts once set off is told of a building one too")
    eq(r.at, nil, "no at")
    o.value = 0
    eq(text(Buildup.read(c, 1.6)), "", "over at 0: no row")
end)

test("the duration is ActiveTimerMaxFrame of the first param that has one above 0; nil without one", function()
    for _, n in ipairs({ 1, 2, 3, 4, 6 }) do
        world()
        local o = { id = 3, value = 0, max = 1400, active = true, remain = 100, timer = { n, 600 } }
        local rows = Buildup.read(boss({ o }), 1)
        eq(rows[1].duration, 10, "600 frames on param " .. n .. ": 10 s")
        -- the threshold, from the same pass, once the status is over
        o.active, o.remain, o.value = false, -1, 300
        local building = Buildup.read(boss({ o }, "ch250001_00"), 1)[1]
        eq(building.max, 1400, "param " .. n .. ": EnduranceMax still found")
        eq(building.duration, 10, "param " .. n .. ": the duration of one that builds")
    end
    world()
    local rows = Buildup.read(boss({ { id = 3, value = 0, max = 1400, active = true, remain = 100 } }), 1)
    eq(rows[1].active, true, "active with time")
    eq(rows[1].duration, nil, "no param with ActiveTimerMaxFrame: no duration")
    world()
    Buildup.read(boss({ ogre_faint(0) }), 1)
    eq(#R.calls_of("get_ParamRes"), 1, "one pass over the params: get_ParamRes asked once for the row")
end)

-- An enemy's own enchant -----------------------------------------------------------------------------------

test("an enemy's own enchant (an Enchant* status) gives no row, active or building", function()
    world()
    -- the lesser demon's ice aura (read in the game): EnchantIce active, 3600 frames left the whole fight
    local ice = { id = 16, value = 0, active = true, remain = 3600, timer = { 2, 3600 } }
    eq(text(Buildup.read(boss({ ice }), 1)), "", "EnchantIce active at 3600: no row")
    eq(text(Buildup.read(boss({ { id = 15, value = 500, max = 1000 } }, "ch250001_00"), 1)), "",
        "EnchantFire building at 500: no row")
    eq(text(Buildup.read(boss({ { id = 17, value = 0, active = true, remain = 600, timer = { 2, 600 } } },
        "ch250002_00"), 1)), "", "EnchantThunder with time left: no row")
    eq(text(Buildup.read(boss({ { id = 42, value = 5, max = 100 } }, "ch250003_00"), 1)), "42 5/100",
        "a status with no enum name: shown as before")
end)

test("the other rows of a read with enchants are unaffected", function()
    world()
    local c = boss({ { id = 16, value = 0, active = true, remain = 3600, timer = { 2, 3600 } },
        { id = 15, value = 500, max = 1000 }, ogre_faint(0), { id = 5, value = 1800, max = 5000 },
        { id = 42, value = 5, max = 100 } })
    local rows = Buildup.read(c, 1, hit_ctrl({ lean = 900, blown = 900 }))
    eq(text(rows), "lean 900/65000 | blown 900/195000 | Faint active " .. tostring(477.94 / 60) .. "/"
        .. tostring(480 / 60) .. " | FireSpread 1800/5000 | 42 5/100",
        "the poise, Faint in effect, burning building and the nameless status; no enchant")
end)

-- A jolt -------------------------------------------------------------------------------------------------

-- The electric shock as read in the game: a threshold of 1, set off by every lightning hit, 30 frames in all.
local function shock(o)
    return { id = 13, value = o.value or 0, max = 1, active = o.remain ~= nil, remain = o.remain, timer = { 3, 30 },
        resist = 0.2, level = 1 }
end

test("a status that lasts less than a second in all is a jolt: no row, in effect or building", function()
    world()
    local burning = { id = 5, value = 1800, max = 5000 }
    local after = { id = 42, value = 5, max = 100 }
    eq(text(Buildup.read(boss({ burning, shock({ remain = 28 }), after }), 1)), "FireSpread 1800/5000 | 42 5/100",
        "in effect between two others: theirs alone, one after the other")
    eq(text(Buildup.read(boss({ shock({ remain = 28 }) }, "ch250001_00"), 1)), "", "alone: read, no row")
    eq(text(Buildup.read(boss({ burning, shock({ value = 0.6 }) }, "ch250002_00"), 1)), "FireSpread 1800/5000",
        "while it builds")
    eq(text(Buildup.read(boss({ shock({ remain = 28 }) }, "ch250003_00"), 1, hit_ctrl({ lean = 900, blown = 900 }))),
        "lean 900/65000 | blown 900/195000", "the poise rows stay")
end)

test("what counts is how long a status lasts in all, not its name nor how much is left of it", function()
    world()
    local function row(o, go) return text(Buildup.read(boss({ o }, go), 1)) end
    eq(row({ id = 3, value = 0, active = true, remain = 58, timer = { 3, 59 } }, "ch250000_00"), "",
        "59 frames: none, whichever it is")
    eq(row({ id = 3, value = 0, active = true, remain = 30, timer = { 3, 60 } }, "ch250001_00"),
        "Faint active 0.5/1.0", "a whole second: a row, with half of it left too")
    eq(row({ id = 3, value = 70, max = 1400, timer = { 3, 60 } }, "ch250002_00"), "Faint 70/1400", "and building")
    eq(row({ id = 13, value = 0, active = true, remain = 600, timer = { 3, 900 } }, "ch250003_00"),
        "Electric active 10.0/15.0", "a shock of 15 s would have one")
    eq(row({ id = 13, value = 0, active = true, remain = 30 }, "ch250004_00"), "Electric active 0.5/nil",
        "no duration known: shown")
end)

test("Buildup.left and Buildup.whole tell of a jolt too: they are of one entry, not of the rows", function()
    world()
    local entry = info(shock({ remain = 15 }))
    local left, active = Buildup.left(entry)
    eq(left, 0.25, "what is left"); eq(active, true, "in effect"); eq(Buildup.whole(entry), 0.5, "in all")
end)

-- A status the boss is immune to -------------------------------------------------------------------------

local BARBATOS = 8392704 -- bits 12 and 23 (read in the game): no buildup status enabled
local FIMBUL = 7422      -- bits 1-7 and 10-12: off for Frostbite 8, Freeze 9 and Electric 13

test("Barbatos's flag: burning gives no row, building or set off", function()
    world()
    local fire = { id = 5, value = 900, max = 4000, timer = { 3, 900 } }
    eq(text(Buildup.read(boss({ fire }, "ch250000_00", BARBATOS), 1)), "", "FireSpread at 900 / 4000: no row")
    fire.value, fire.active, fire.remain = 0, true, 600
    eq(text(Buildup.read(boss({ fire }, "ch250001_00", BARBATOS), 1)), "", "FireSpread set off, 10 s left: no row")
    -- an id outside 0..62 has no bit: shown
    eq(text(Buildup.read(boss({ { id = 63, value = 5, max = 100 }, { id = -1, value = 6, max = 100 } }, "ch250002_00",
        BARBATOS), 1)), "-1 6/100 | 63 5/100", "ids -1 and 63: no bit tested, shown")
end)

test("Fimbul's flag: Faint shown, Electric not; the poise rows unaffected", function()
    world()
    local c = boss({ { id = 3, value = 313, max = 1400 }, { id = 13, value = 40, max = 300 } }, nil, FIMBUL)
    eq(text(Buildup.read(c, 1, hit_ctrl({ lean = 900, blown = 900 }))),
        "lean 900/65000 | blown 900/195000 | Faint 313/1400", "Faint (bit 3 on) shown, Electric (13) not")
    -- the flag boxed, as the game may give an enum: read with its value__
    local boxed = R.object("app.StatusConditionDef.StatusConditionFlag", { value__ = FIMBUL })
    eq(text(Buildup.read(boss({ { id = 3, value = 313, max = 1400 }, { id = 13, value = 40, max = 300 } },
        "ch250001_00", boxed), 1)), "Faint 313/1400", "a boxed flag: the same")
    -- every status off: the poise rows alone
    eq(text(Buildup.read(boss({ { id = 3, value = 313, max = 1400 } }, "ch250002_00", BARBATOS), 1,
        hit_ctrl({ lean = 900, blown = 900 }))), "lean 900/65000 | blown 900/195000",
        "Barbatos: the poise only")
end)

test("an unreadable flag (nil, not a number, not whole) hides nothing", function()
    world()
    local statuses = { { id = 3, value = 313, max = 1400 }, { id = 13, value = 40, max = 300 } }
    for i, flag in ipairs({ false, "7422", 7422.5, {} }) do
        local f = flag
        if f == false then f = nil end
        eq(text(Buildup.read(boss(statuses, "ch25000" .. i .. "_00", f), 1)),
            "Faint 313/1400 | Electric 40/300", "flag " .. tostring(f) .. ": every status shown")
    end
end)

test("a character without an address gives nothing, and is not kept in place of it (stubs/keepers.lua)", function()
    world()
    local c = boss({ { id = 3, value = 313, max = 1400 } })
    c.get_address = function() error("Invoke threw an exception") end
    local K = Keepers.new(R)
    for _ = 1, 3 do K.collect() end
    eq(Buildup.read(c, 1), nil, "no rows")
    eq(table.concat(K.collect(), " "), "", "nothing told")
    eq(K.held(), 0, "nothing kept")
end)

T.finish()
