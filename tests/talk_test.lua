package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Talks = require("stubs/talks")
local Keepers = require("stubs/keepers")
local Safe = require("DD2DamageMeter/game/safe")
local Talk = require("DD2DamageMeter/game/talk")

local NAME = "app.TalkEventManager._IsExclusiveTalkingManualPlayer"

-- A fresh game with its talk manager (stubs/talks.lua). K.lookups counts sdk.get_managed_singleton, K.fields the asks
-- for a field of its type.
local function game()
    R.new()
    local K = Talks.install(R)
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
    local on, why = Talk.look()
    return why == nil and tostring(on) or tostring(on) .. ": " .. why
end

test("a talk is while the game says so of the player, others chatting is none", function()
    local K = game()
    eq(look(), "false", "standing")
    K.on = true
    eq(look(), "true", "talking")
    K.on = false
    eq(look(), "false", "over")
end)

test("a read is one lookup of the manager and one of its field; the field is asked of the type once", function()
    local K = game()
    for _ = 1, 10 do Talk.look() end
    eq(K.lookups, 10, "the manager looked up each time"); eq(K.reads, 10, "the field read each time")
    eq(K.fields, 1, "found once"); eq(#R.calls, 0, "no game call")
end)

test("a manager the game made anew is read at once, the old one never again", function()
    local K = game()
    K.on = true
    eq(look(), "true", "the first")
    K.manager.poison = true
    K.renew()
    eq(look(), "true", "the new one")
end)

test("what cannot be read is no talk, and it says what that was", function()
    local K = game()
    K.on = true
    K.gone()
    eq(look(), "false: app.TalkEventManager is not there", "no manager")
    K.renew()
    eq(look(), "true", "there again")
    K.manager.poison = true
    eq(look(), "false: " .. NAME .. " cannot be read", "the read raises")
    K.manager.poison = nil
    for _, odd in ipairs({ 1, "true" }) do
        K.on = odd
        eq(look(), "false: " .. NAME .. " cannot be read", "an answer of " .. tostring(odd))
    end
    K.on = nil
    eq(look(), "false: " .. NAME .. " cannot be read", "no answer")
    sdk.get_managed_singleton = function() error("no singletons") end
    eq(look(), "false: app.TalkEventManager is not there", "the lookup raises")
end)

test("a game without the field, or without the type: no talk, asked for once and the manager not at all", function()
    local K = game()
    local td = sdk.find_type_definition(K.TYPE)
    td.fields = {}
    K.on = true
    for _ = 1, 5 do eq(look(), "false: the game has no " .. NAME, "no field") end
    eq(K.fields, 1, "asked once"); eq(K.lookups, 0, "no manager wanted")
    R.new()
    for _ = 1, 5 do eq(look(), "false: the game has no " .. NAME, "no type") end
end)

test("the field is kept so that Lua cannot free it (stubs/keepers.lua)", function()
    game()
    local W = Keepers.new(R, { safe = Safe, talk = Talk })
    for _ = 1, 3 do W.collect() end
    for _ = 1, 4 do
        Talk.look()
        eq(table.concat(W.collect(), " "), "", "nothing told")
    end
    eq(W.held(), 2, "the type and the field, never the manager")
end)

T.finish()
