package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Keepers = require("stubs/keepers")
local Safe = require("DD2DamageMeter/game/safe")

local function joined(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = tostring(v) end
    return table.concat(out, " ")
end

test("items: a plain table and a game container give the same sequence", function()
    R.new()
    eq(joined(Safe.items({ "a", "b", "c" })), "a b c", "plain table")
    eq(joined(Safe.items(R.container({ "a", "b", "c" }))), "a b c", "container")
    eq(rawlen(Safe.items(R.container({ "a" }))), 1, "a plain Lua table comes back")
end)

test("items: at most max, a null entry is false", function()
    R.new()
    eq(joined(Safe.items(R.container({ "a", "b", "c" }), 2)), "a b", "capped")
    eq(joined(Safe.items(R.container({ "a", nil, "c" }))), "a false c", "null keeps its place")
end)

test("items: nothing for a value without a length or indexes", function()
    R.new()
    eq(#Safe.items(nil), 0, "nil")
    eq(#Safe.items(5), 0, "a number")
    eq(#Safe.items(true), 0, "a boolean")
    local broken = setmetatable({}, { __len = function() error("boom") end })
    eq(#Safe.items(broken), 0, "a length that raises")
    local half = setmetatable({}, {
        __len = function() return 3 end,
        __index = function(_, i) if i == 2 then error("boom") end return "x" .. i end,
    })
    eq(joined(Safe.items(half)), "x1 false x3", "an index that raises is a null entry")
end)

test("items: a container without a length is still walked by its indexes", function()
    R.new()
    local no_len = setmetatable({}, { __index = function(_, i) if i <= 2 then return "v" .. i end end })
    eq(joined(Safe.items(no_len)), "v1 v2", "ipairs")
end)

test("list: an array without get_Count is read from its elements container", function()
    R.new({ containers = true })
    local arr = R.object("app.HumanSkillContext.EquipedSkill[]")
    arr.items = { "s1", "s2", "s3" }
    eq(joined(Safe.list(arr)), "s1 s2 s3", "elements")
    eq(joined(Safe.list(arr, 2)), "s1 s2", "capped")
    eq(joined(Safe.list(R.list({ "p1", "p2" }))), "p1 p2", "a List still by get_Count/get_Item")
end)

test("list: a game array (T[]) by its elements: get_Count answers, get_Item gives nil, as in the game", function()
    R.new({ containers = true })
    local a, b = R.object("app.WeaponElementControllerBase.WeaponElementInfo"),
        R.object("app.WeaponElementControllerBase.WeaponElementInfo")
    local arr = R.array({ a, b }, "app.WeaponElementControllerBase.WeaponElementInfo[]")
    local got = Safe.list(arr)
    eq(rawlen(got), 2, "both entries"); eq(got[1], a, "the first"); eq(got[2], b, "the second")
    eq(getmetatable(got), nil, "a plain Lua table")
    eq(rawlen(Safe.list(arr, 1)), 1, "at most max")
    -- value-type elements: numbers, 0 among them
    eq(joined(Safe.list(R.array({ 0.7, 0.5, 1, 0, 0.7 }, "System.Single[]"))), "0.7 0.5 1 0 0.7", "numbers")
    -- a null entry keeps its place
    eq(joined(Safe.list(R.array({ "x", nil, "z" }, "System.Object[]"))), "x false z", "null keeps its place")
    -- get_elements as a plain Lua table (the stub without containers) reads the same
    R.new()
    eq(joined(Safe.list(R.array({ "p", "q" }, "System.Object[]"))), "p q", "a plain table of elements")
    eq(#Safe.list(R.array({}, "System.Object[]")), 0, "an empty array")
end)

test("list: an array whose elements cannot be had keeps get_Item's places; one whose get_Item answers is read by it",
    function()
    R.new({ containers = true })
    local arr = R.array({ "a", "b" }, "System.Object[]")
    arr.get_elements = function() error("get_elements raised") end
    eq(joined(Safe.list(arr)), "false false", "get_elements raises: two null entries, as before")
    arr.get_elements = function() return R.container({}) end
    eq(joined(Safe.list(arr)), "false false", "no elements: the same")
    -- an array whose type cannot be read is not taken for one
    arr = R.array({ "a", "b" }, "System.Object[]")
    arr.get_type_definition = function() error("boom") end
    eq(joined(Safe.list(arr)), "false false", "no type: as before")
    -- get_Item that answers (a later REFramework): by get_Item, get_elements never asked
    local asked = 0
    arr = R.object("System.Object[]", {}, {
        get_Count = function() return 2 end,
        get_Item = function(_, i) return "i" .. i end,
    })
    arr.get_elements = function() asked = asked + 1 return R.container({ "e1", "e2" }) end
    eq(joined(Safe.list(arr)), "i0 i1", "by get_Item")
    eq(asked, 0, "its elements not asked")
end)

test("list: a List as before, by get_Count and get_Item; never by its elements", function()
    R.new({ containers = true })
    local asked = 0
    local function elements() asked = asked + 1 return R.container({ "e1", "e2" }) end
    local list = R.list({ "p1", "p2", "p3" }, "System.Collections.Generic.List`1<app.Character>")
    list.get_elements = elements
    local typed = 0
    list.get_type_definition = function(self)
        typed = typed + 1
        return self.td
    end
    eq(joined(Safe.list(list)), "p1 p2 p3", "by get_Item")
    eq(joined(Safe.list(list, 2)), "p1 p2", "at most max")
    eq(#R.calls_of("get_Item"), 5, "one get_Item an entry")
    eq(typed, 0, "its type never read: no cost beyond get_Count and get_Item")
    -- every entry null: null entries as before, not read by its elements (a List is no array)
    local empty = R.object("System.Collections.Generic.List`1<app.Character>", {}, {
        get_Count = function() return 2 end,
        get_Item = function() return nil end,
    })
    empty.get_elements = elements
    eq(joined(Safe.list(empty)), "false false", "two null entries")
    eq(asked, 0, "get_elements never asked of a List")
    eq(#Safe.list(R.list({})), 0, "an empty List")
end)

test("enum: a number, or the value__ of a boxed enum, as an integer", function()
    R.new()
    eq(Safe.enum(3), 3, "a number")
    eq(math.type(Safe.enum(3.0)), "integer", "a float from the game is an integer")
    eq(Safe.enum(-1), -1, "negative")
    eq(Safe.enum(R.object("app.AttackUserData.ElementType", { value__ = 64 })), 64, "a boxed enum")
    eq(math.type(Safe.enum(R.object("x", { value__ = 4.0 }))), "integer", "a boxed float")
    eq(Safe.enum("x"), nil, "a string")
    eq(Safe.enum(nil), nil, "nothing")
    eq(Safe.enum(true), nil, "a boolean")
    eq(Safe.enum(2.5), nil, "not a whole number")
    eq(Safe.enum(0 / 0), nil, "NaN")
    eq(Safe.enum(math.huge), nil, "infinity")
    eq(Safe.enum(R.object("x", {})), nil, "an object without value__")
    eq(Safe.enum(R.object("x", { value__ = "3" })), nil, "a value__ that is no number")
    local poisoned = R.object("x", { value__ = 3 })
    poisoned.poison = true
    eq(Safe.enum(poisoned), nil, "an object that raises")
end)

test("method: the type's method by its signature or bare name, nil when the type or the method is missing", function()
    R.new()
    local m = R.method("app.X", "getA(System.Int32, System.Single)", function() end)
    R.method("app.X", "get_B", function() end)
    eq(Safe.method("app.X", "getA(System.Int32, System.Single)").it, m, "by its signature")
    eq(Safe.method("app.X", "get_B") ~= nil, true, "by its bare name")
    eq(Safe.method("app.X", "get_C"), nil, "no such method")
    eq(Safe.method("app.Missing", "get_B"), nil, "no such type")
    R.method("app.Static", "make(System.Int32)", function(n) return n * 2 end, { static = true })
    eq(Safe.static("app.Static", "make(System.Int32)", 21), 42, "static still calls it")
end)

-- A fresh Safe (its get_Valid looked up anew) in a fresh game; sdk.find_type_definition counts the look-ups of
-- via.GameObject in `lookups`.
local function fresh_safe()
    package.loaded["DD2DamageMeter/game/safe"] = nil
    R.new()
    local S = require("DD2DamageMeter/game/safe")
    local find = sdk.find_type_definition
    local counter = { n = 0 }
    sdk.find_type_definition = function(name)
        if name == "via.GameObject" then counter.n = counter.n + 1 end
        return find(name)
    end
    return S, counter
end

-- via.GameObject's get_Valid as the game has it: the GameObject's go.valid ("raise", or a poisoned GameObject: the
-- call raises).
local function declare_valid()
    R.method("via.GameObject", "get_Valid", function(go)
        if go.valid == "raise" or go.poison then error("Invoke threw an exception") end
        return go.valid
    end)
end

test("valid: get_Valid's answer, looked up once; false only for false; nil when the call raises", function()
    local S, lookups = fresh_safe()
    declare_valid()
    local go = R.object("via.GameObject")
    go.valid = true
    eq(S.valid(go), true, "valid")
    go.valid = false
    eq(S.valid(go), false, "no longer valid")
    go.valid = nil
    eq(S.valid(go), true, "nil from the game is not false: read as before")
    go.valid = 1
    eq(S.valid(go), true, "nor is anything else")
    go.valid = "raise"
    eq(S.valid(go), nil, "the call raises: nil")
    go.valid = true
    go.poison = true
    eq(S.valid(go), nil, "the object raises: nil")
    eq(S.valid(nil), nil, "no GameObject: nil")
    eq(#R.calls_of("get_Valid"), 6, "one call a GameObject asked (none for nil)")
    eq(lookups.n, 1, "the method looked up once")
end)

test("valid: without get_Valid in the game, true for every GameObject, without a call, looked up once", function()
    local S, lookups = fresh_safe()
    local go = R.object("via.GameObject", {}, { get_DrawSelf = function() return true end })
    for _ = 1, 5 do eq(S.valid(go), true, "read as before") end
    eq(#R.calls, 0, "no game call")
    eq(lookups.n, 1, "looked up once, not again each time")
    -- no via.GameObject type at all: the same
    S, lookups = fresh_safe()
    eq(S.valid({}), true, "no type")
    eq(S.valid({}), true, "still")
    eq(lookups.n, 1, "looked up once")
end)

test("a type and a method are asked of REFramework once; a missing one again each time", function()
    local S, lookups = fresh_safe()
    declare_valid()
    local asked, get_method = 0, nil
    local td = sdk.find_type_definition("via.GameObject")
    get_method = td.get_method
    td.get_method = function(self, sig)
        asked = asked + 1
        return get_method(self, sig)
    end
    lookups.n = 0
    local first = S.method("via.GameObject", "get_Valid")
    for _ = 1, 3 do
        eq(S.type("via.GameObject"), td, "the type")
        eq(S.method("via.GameObject", "get_Valid"), first, "the same method")
    end
    eq(lookups.n, 1, "the type once"); eq(asked, 1, "the method once")
    for _ = 1, 2 do eq(S.method("via.GameObject", "get_Late"), nil, "not there yet") end
    eq(asked, 3, "asked again")
    R.method("via.GameObject", "get_Late", function() return 5 end)
    eq(S.method("via.GameObject", "get_Late"):call(R.object("via.GameObject")), 5, "there now")
    eq(S.type("app.Late"), nil, "no such type yet")
    R.type("app.Late")
    eq(S.type("app.Late") ~= nil, true, "there now")
end)

test("a method is called through its holder as REFramework's own: the arguments, the result, a raise", function()
    local S = fresh_safe()
    R.method("app.X", "sum(System.Int32, System.Int32)", function(this, a, b) return this.n + a + b end)
    R.method("app.X", "boom", function() error("Invoke threw an exception") end)
    local x = R.object("app.X")
    x.n = 1
    eq(S.method("app.X", "sum(System.Int32, System.Int32)"):call(x, 20, 300), 321, "called")
    eq(pcall(S.method("app.X", "boom").call, S.method("app.X", "boom"), x), false, "a raise is the caller's")
end)

test("member: a field of a type, asked for once, found or not; its value from any object of the type", function()
    local S = fresh_safe()
    R.field("app.X", "_On")
    local asked, td = 0, sdk.find_type_definition("app.X")
    local get_field = td.get_field
    td.get_field = function(self, name)
        asked = asked + 1
        return get_field(self, name)
    end
    local x, y = R.object("app.X", { _On = true }), R.object("app.X", { _On = false })
    for _ = 1, 3 do
        eq(S.member("app.X", "_On"):get(x), true, "one"); eq(S.member("app.X", "_On"):get(y), false, "another")
    end
    eq(asked, 1, "found once")
    for _ = 1, 3 do eq(S.member("app.X", "_Off"), nil, "no such field") end
    eq(asked, 2, "missed once")
    eq(S.member("app.Y", "_On"), nil, "no such type")
    x.poison = true
    local on = S.member("app.X", "_On")
    eq(pcall(on.get, on, x), false, "a raise is the caller's")
end)

test("hold: a new holder of the object, nil for nil", function()
    R.new()
    local x = R.object("app.X")
    eq(Safe.hold(x).it, x, "the object"); eq(Safe.hold(x) ~= Safe.hold(x), true, "a new one each time")
    eq(Safe.hold(nil), nil, "nothing to hold")
end)

test("game_object: a component's, unless its get_Valid gives false or raises; without a get_Valid, each one's",
    function()
    local S = fresh_safe()
    local go = R.object("via.GameObject")
    local gui = R.object("via.Component", {}, { get_GameObject = function() return go end })
    eq(S.game_object(gui), go, "no get_Valid in the game: asked at once")
    S = fresh_safe()
    R.method("via.Component", "get_Valid", function(c)
        if c.valid == "raise" then error("Invoke threw an exception") end
        return c.valid
    end)
    gui = R.object("via.Component", {}, { get_GameObject = function() return go end })
    gui.valid = true
    eq(S.game_object(gui), go, "valid")
    for _, v in ipairs({ false, "raise" }) do
        gui.valid = v
        eq(S.game_object(gui), nil, tostring(v))
    end
    eq(S.game_object(nil), nil, "none")
    eq(#R.calls_of("get_GameObject"), 1, "not asked of one the game is destroying")
end)

test("what Safe keeps is held so that Lua cannot free it (stubs/keepers.lua)", function()
    local S = fresh_safe()
    declare_valid()
    R.method("via.Component", "get_Valid", function() return true end)
    local K = Keepers.new(R, { safe = S })
    for _ = 1, 3 do K.collect() end
    for _ = 1, 4 do
        S.valid(R.object("via.GameObject"))
        eq(table.concat(K.collect(), " "), "", "a GameObject's get_Valid")
        S.game_object(R.object("via.Component"))
        eq(table.concat(K.collect(), " "), "", "a component's")
        S.method("via.Component", "get_Valid")
        S.type("via.Component")
        eq(table.concat(K.collect(), " "), "", "a type and a method")
    end
    eq(K.held(), 4, "two types and two methods")
end)

T.finish()
