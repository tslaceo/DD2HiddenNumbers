package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local AilmentTime = require("DD2DamageMeter/game/ailment_time")
local Hook = require("DD2DamageMeter/game/hook")

-- The statuses by their numbers, and how long the game has each last, as read in the game.
local WHOLE = { [1] = 900, [2] = 13, [3] = 8, [4] = 60, [5] = 10, [6] = 20, [7] = 900, [8] = 6, [9] = 10, [10] = 60,
    [11] = 60, [12] = 60, [15] = 40, [16] = 40, [17] = 40, [24] = 60, [25] = 40 }
local SILENCE, FIRE, POISON, VIRULENT, LIGHT = 7, 0, 5, 5, 28 -- the signs' numbers, not the statuses'

local w -- the world: character, ctrl, on = { [status] = the seconds left, -1 for one without an end }

-- The player with every status there is, as the game lists them: those of `on` are active.
local function world(on)
    R.new()
    AilmentTime.reset()
    w = { on = on or {}, params = 0 }
    local infos = {}
    for id, whole in pairs(WHOLE) do
        local param = R.object("app.StatusConditionActionParam", { ActiveTimerMaxFrame = whole * 60.0 })
        local res = R.object("app.StatusConditionParamRes", { _ActionParamList = R.list({ param }) })
        infos[#infos + 1] = R.object("app.StatusConditionInfo", {}, {
            get_StatusConditionId = function()
                w.reads = (w.reads or 0) + 1
                if w.raises == id then error("Invoke threw an exception") end
                return id
            end,
            get_IsActive = function() return w.on[id] ~= nil end,
            get_ActiveRemainTime = function()
                local left = w.on[id] or -1
                return left == -1 and -1.0 or left * 60.0
            end,
            get_ParamRes = function()
                w.params = w.params + 1
                return not w.no_params and res or nil
            end,
        })
    end
    w.n = #infos
    w.ctrl = R.object("app.StatusConditionCtrl", { StatusConditionInfoList = R.list(infos) })
    w.character = R.character({ go = "ch000000_00", hp = 1000, max_hp = 1000 })
    w.character.methods.get_StatusConditionCtrl = function() return w.ctrl end
end

local function character() return w.character end
local function read(t) return AilmentTime.read(t, character) end

-- What a read gives for the sign, "left of whole".
local function told(t, sign)
    local times = read(t)
    local time = times and times[sign]
    return time and string.format("%.2f of %.2f", time.left, time.left / (1 - time.gone)) or "nothing"
end

test("each sign of the game's row has its own status, by the game's own table; the others have none", function()
    local signs = { [0] = 5, [1] = 6, [2] = 8, [3] = 9, [4] = 3, [5] = 1, [6] = 2, [7] = 11, [8] = 12, [9] = 10,
        [10] = 4, [22] = 15, [23] = 16, [24] = 17, [26] = 24, [28] = 25 }
    for sign, status in pairs(signs) do
        world({ [status] = 3 })
        local times, n = read(1), 0
        for of in pairs(times) do
            n = n + 1
            eq(of, sign, "the sign of status " .. status)
        end
        eq(n, 1, "it alone"); near(times[sign].left, 3, 1e-9, "the seconds left")
        near(times[sign].gone, 1 - 3 / WHOLE[status], 1e-9, "the share gone")
    end
    for sign = 0, 40 do
        if not signs[sign] then
            world({ [sign] = 3 })
            eq((read(1) or {})[sign], nil, "sign " .. sign .. " tells of something else")
        end
    end
end)

test("the two poisons stand behind one sign: the one that is active, of two the longer", function()
    world({ [7] = 30 })
    eq(told(1, VIRULENT), "30.00 of 900.00", "the virulent one alone")
    w.on = { [1] = 40, [7] = 30 }
    eq(told(2, POISON), "40.00 of 40.00", "the longer")
    w.on = { [1] = 20, [7] = 29 }
    eq(told(3, POISON), "29.00 of 900.00", "the other way round")
end)

test("one first seen under way has the game's whole time, never less than is left", function()
    world({ [11] = 45 })
    eq(told(1, SILENCE), "45.00 of 60.00", "the game's")
    w.on[11] = 44
    eq(told(2, SILENCE), "44.00 of 60.00", "it stays"); eq(w.params, 1, "asked for once")
    world({ [11] = 72 })
    eq(told(1, SILENCE), "72.00 of 72.00", "longer than the game's: an augment")
    w.on[11] = 36
    eq(told(2, SILENCE), "36.00 of 72.00", "and stays so")
    -- without the game's number what is left is all there is to go by
    world({ [11] = 45 })
    w.no_params = true
    eq(told(1, SILENCE), "45.00 of 45.00", "no whole time")
end)

test("one seen to begin lasts what is left then: an augment may have made it shorter or longer", function()
    world()
    eq(told(1, SILENCE), "nothing", "not yet")
    w.on[11] = 48
    eq(told(1.1, SILENCE), "48.00 of 48.00", "a fifth shorter"); eq(w.params, 0, "the game's is not asked for")
    w.on[11] = 12
    eq(told(30, SILENCE), "12.00 of 48.00", "until it is over")
    w.on[11] = nil
    eq(told(43, SILENCE), "nothing", "over")
    w.on[11] = 30
    eq(told(43.1, SILENCE), "30.00 of 30.00", "another one")
    -- the read before must have been a moment ago: it may have begun long since then
    w.on[11] = nil
    read(50)
    w.on[11] = 30
    eq(told(80, SILENCE), "30.00 of 60.00", "not seen to begin")
end)

test("a renewed one begins anew", function()
    world({ [5] = 4 })
    eq(told(1, FIRE), "4.00 of 10.00")
    w.on[5] = 9
    eq(told(1.1, FIRE), "9.00 of 9.00", "more left than before")
    w.on[5] = 8
    eq(told(2.1, FIRE), "8.00 of 9.00", "and runs on")
end)

test("nothing for one without an end, and none when none is active", function()
    world({ [11] = -1 })
    eq(told(1, SILENCE), "nothing", "no end"); eq(read(1), nil, "no table without a time")
    world()
    eq(read(1), nil, "nothing on him")
    w.on = { [25] = 0 }
    eq(told(2, LIGHT), "nothing", "its last frame")
end)

test("it is read ten times a second at most, the same table in between; another character at once", function()
    world({ [11] = 45 })
    local times = read(1)
    eq(w.reads, w.n, "each status asked once")
    for i = 1, 5 do eq(read(1 + i / 60), times, "the same answer") end
    eq(w.reads, w.n, "not in between")
    w.on[11] = 44.9
    near(read(1.1)[SILENCE].left, 44.9, 1e-9, "a tenth of a second later")
    near(read(0.5)[SILENCE].left, 44.9, 1e-9, "a clock that went back")
    eq(w.reads, 3 * w.n, "read at once")
    -- what was seen of one character says nothing of the next
    world()
    read(1)
    local was = w.character
    local statuses = w.ctrl
    w.character = R.character({ go = "ch000000_01", hp = 1000, max_hp = 1000 })
    w.character.methods.get_StatusConditionCtrl = function() return statuses end
    eq(w.character ~= was, true)
    w.on[11] = 45
    eq(told(1.1, SILENCE), "45.00 of 60.00", "not seen to begin on this one")
end)

test("what cannot be read gives nothing and raises nothing", function()
    for what, break_it in pairs({
        ["no character"] = function() w.character = nil end,
        ["no controller"] = function() w.ctrl = nil end,
        ["no list"] = function() w.ctrl.fields.StatusConditionInfoList = nil end,
        ["a controller that raises"] = function()
            w.character.methods.get_StatusConditionCtrl = function() error("Invoke threw an exception") end
        end,
    }) do
        world({ [11] = 45 })
        break_it()
        eq(read(1), nil, what)
    end
    world({ [11] = 45, [5] = 5 })
    w.raises = 11
    eq(told(1, SILENCE), "nothing", "a status that raises"); eq(told(1, FIRE), "5.00 of 10.00", "the others stay")
    -- it was not seen inactive: not known to begin
    w.raises = nil
    eq(told(1.1, SILENCE), "45.00 of 60.00", "once it can be read")
    -- nor after a read that gave nothing at all
    world()
    read(1)
    local ctrl = w.ctrl
    w.ctrl = nil
    read(1.1)
    w.ctrl, w.on[11] = ctrl, 45
    eq(told(1.25, SILENCE), "45.00 of 60.00", "the read before gave nothing")
    eq(Hook.info().errors, 0, "no error")
end)

test("reset forgets what was seen", function()
    world()
    read(1)
    AilmentTime.reset()
    w.on[11] = 45
    eq(told(1.1, SILENCE), "45.00 of 60.00", "not seen to begin")
end)

test("nothing of the game's is kept between two reads", function()
    world({ [11] = 45 })
    read(1)
    w.character, w.ctrl = nil, nil
    eq(read(1.1), nil, "he is gone")
end)

T.finish()
