package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The watcher of what the mod keeps (tests/stubs/keepers.lua): it tells what Lua 5.4's generational collector was seen
-- to free while it was held, and only that.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Keepers = require("stubs/keepers")

local function told(list) return table.concat(list, " ") end

-- A holder that lived through `n` collections, and the watcher.
local function old_holder(n)
    R.new()
    local root = { inner = {} }
    local K = Keepers.new(R, { root = root })
    for _ = 1, n or 3 do K.collect() end
    return root, K
end

-- A function of the mod's by its source, with an upvalue of its own: set(value) puts a value into it.
local function mod_closure()
    local chunk = assert(load("local kept = nil; return function(v) kept = v end, function() return kept end",
        "=DD2DamageMeter/fake.lua"))
    return chunk()
end

test("a wrapper put straight into a table that was there before it", function()
    local root, K = old_holder()
    root.x = R.object("app.X")
    eq(told(K.collect()), "root.x", "told at the next collection")
    eq(told(K.collect()), "", "once")
    root.inner.y = R.type("app.Y")
    root.inner[3] = R.method("app.Y", "get_A", function() end)
    eq(told(K.collect()), "root.inner.y root.inner[3]", "types and methods too, by where they are")
    root.inner[R.object("app.Z")] = true
    eq(told(K.collect()), "root.inner key", "as a key")
end)

test("a wrapper put straight into an upvalue that was there before it", function()
    R.new()
    local set, get = mod_closure()
    local K = Keepers.new(R, { set = set, get = get })
    for _ = 1, 3 do K.collect() end
    set(R.object("app.X"))
    eq(#K.collect(), 1, "told")
    set({ R.object("app.X") })
    eq(#K.collect(), 0, "in a new table: held")
end)

test("a table made with the wrapper holds it, wherever it is put", function()
    local root, K = old_holder()
    root.x = { R.object("app.X") }
    root.inner.y = { deep = { it = R.object("app.Y") } }
    local new = {}
    root.inner.z = new
    new.w = R.object("app.W")
    eq(told(K.collect()), "", "nothing told")
    eq(K.held(), 3, "all three held")
end)

test("a wrapper that is old itself may go anywhere; one held only for a collection may not", function()
    local root, K = old_holder()
    local x, y = R.object("app.X"), R.object("app.Y")
    root.x = { x }
    K.collect()
    K.collect()
    root.inner.x = x
    eq(told(K.collect()), "", "old")
    root.y = { y }
    K.collect()
    root.inner.y = y
    eq(told(K.collect()), "root.inner.y", "not old yet")
end)

test("what a wrapper itself holds is the game's, and values are nobody's", function()
    local root, K = old_holder()
    local x = R.object("app.X")
    root.x = { x }
    K.collect()
    x.fields.inside = R.object("app.Y")
    root.n, root.s, root.t = 1, "a", { 2 }
    eq(told(K.collect()), "", "nothing told")
    eq(K.held(), 1, "one held")
end)

T.finish()
