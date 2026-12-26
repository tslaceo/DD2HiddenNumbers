package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Warps = require("stubs/warps")
local Keepers = require("stubs/keepers")
local Safe = require("DD2DamageMeter/game/safe")
local Warp = require("DD2DamageMeter/game/warp")

local NAME = "app.FerrystoneFlowController.Routine"

-- A fresh game with its ferrystone controller (stubs/warps.lua). K.lookups counts sdk.get_managed_singleton, K.fields
-- the asks for a field of its type.
local function game()
    R.new()
    local K = Warps.install(R)
    K.lookups, K.fields = 0, 0
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        K.lookups = K.lookups + 1
        return lookup(name)
    end
    local td = sdk.find_type_definition(K.TYPE)
    local get_field = td.get_field
    td.get_field = function(self, name)
        K.fields = K.fields + 1
        return get_field(self, name)
    end
    return K
end

-- "true", or "false" and why.
local function look()
    local on, why = Warp.look()
    return why == nil and tostring(on) or tostring(on) .. ": " .. why
end

test("the scene is every step but none and the fade in, at which the game shows its HUD again", function()
    local K = game()
    local on = {}
    for step = 0, 9 do
        K.step = step
        on[#on + 1] = look()
        K.step = K.boxed(step)
        eq(look(), on[#on], K.STEPS[step] .. " as a boxed enum")
    end
    eq(table.concat(on, " "), "false true true true true true false true true true", "0 to 9")
    K.step = 10
    eq(look(), "true", "a step of a later build")
end)

test("a read is one lookup of the controller and one of its field; the field is asked of the type once", function()
    local K = game()
    for _ = 1, 10 do Warp.look() end
    eq(K.lookups, 10, "the controller looked up each time"); eq(K.reads, 10, "the field read each time")
    eq(K.fields, 1, "found once"); eq(#R.calls, 0, "no game call")
end)

test("a controller the game made anew is read at once, the old one never again", function()
    local K = game()
    K.step = 4
    eq(look(), "true", "the first")
    K.manager.poison = true
    K.renew()
    eq(look(), "true", "the new one")
end)

test("what cannot be read is no scene, and it says what that was", function()
    local K = game()
    K.step = 3
    K.gone()
    eq(look(), "false: app.FerrystoneFlowController is not there", "no controller")
    K.renew()
    eq(look(), "true", "there again")
    K.manager.poison = true
    eq(look(), "false: " .. NAME .. " cannot be read", "the read raises")
    K.manager.poison = nil
    for _, odd in ipairs({ 2.5, 0 / 0, "3", true, {}, K.boxed(nil), K.boxed("3") }) do
        K.step = odd
        eq(look(), "false: " .. NAME .. " cannot be read", "an answer of " .. tostring(odd))
    end
    K.step = nil
    eq(look(), "false: " .. NAME .. " cannot be read", "no answer")
    sdk.get_managed_singleton = function() error("no singletons") end
    eq(look(), "false: app.FerrystoneFlowController is not there", "the lookup raises")
end)

test("a game without the field, or without the type: no scene, asked for once and the controller not at all", function()
    local K = game()
    sdk.find_type_definition(K.TYPE).fields = {}
    K.step = 3
    for _ = 1, 5 do eq(look(), "false: the game has no " .. NAME, "no field") end
    eq(K.fields, 1, "asked once"); eq(K.lookups, 0, "no controller wanted")
    R.new()
    for _ = 1, 5 do eq(look(), "false: the game has no " .. NAME, "no type") end
end)

test("the field is kept so that Lua cannot free it (stubs/keepers.lua)", function()
    game()
    local W = Keepers.new(R, { safe = Safe, warp = Warp })
    for _ = 1, 3 do W.collect() end
    for _ = 1, 4 do
        Warp.look()
        eq(table.concat(W.collect(), " "), "", "nothing told")
    end
    eq(W.held(), 2, "the type and the field, never the controller")
end)

T.finish()
