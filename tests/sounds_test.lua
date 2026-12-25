package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- game/sounds.lua: the game's own menu sounds, one a time, and silence where it has none.
local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local Sounds = require("DD2DamageMeter/game/sounds")

local TYPE, PLAY, NUMBERS = "app.GUIBase", "callSe(System.UInt32)", "app.GUIBase.SeId"
local ALL = { MenuOpen = 3000000001, Decide = 2, Cursor = 3, Cancel = 4, Disable = 5, MenuClose = 6, Other = 7 }

local played

local function game(numbers, o)
    R.new(o)
    Sounds.reset()
    played = {}
    if numbers then R.enum(NUMBERS, numbers) end
    R.method(TYPE, PLAY, function(id) played[#played + 1] = id end, { static = true })
end

local function play(name)
    Sounds.play(name)
    Sounds.flush()
end

test("each name plays the game's own sound of it, by the number the game gives that name", function()
    for _, o in ipairs({ {}, { containers = true } }) do
        game(ALL, o)
        for _, name in ipairs({ "open", "enter", "move", "back", "stop", "close" }) do play(name) end
        eq(table.concat(played, " "), "3000000001 2 3 4 5 6", "in order")
        eq(#R.calls_of(PLAY), 6, "once each")
    end
end)

test("of what is asked for between two updates of the game the last is played, and once", function()
    game(ALL)
    Sounds.play("move")
    Sounds.play("enter")
    eq(#played, 0, "not before the update")
    for _ = 1, 5 do Sounds.flush() end
    eq(table.concat(played, " "), "2", "the last")
end)

test("a name that is none asks for nothing and takes nothing away", function()
    game(ALL)
    Sounds.play("move")
    Sounds.play("boom")
    Sounds.play(nil)
    Sounds.flush()
    eq(table.concat(played, " "), "3", "the one before")
end)

test("a game without the sound, the numbers or the call is silent", function()
    game({ Cursor = 3, Decide = 0 })
    for _ = 1, 10 do
        play("open")
        play("enter")
    end
    eq(#played, 0, "none of that name, and a number that is none")
    play("move")
    eq(table.concat(played, " "), "3", "the others go on")
    game(nil)
    for _ = 1, 10 do play("open") end
    eq(#played, 0, "no such numbers")
    game(ALL)
    R.undeclare(TYPE)
    play("open")
    eq(#played, 0, "no such call")
    game(ALL)
    R.method(TYPE, PLAY, function() error("boom") end, { static = true })
    play("open")
    play("move")
    eq(#played, 0, "one that raises")
end)

test("a sound that is missing is not looked for in every frame", function()
    game({ Cursor = 3 })
    local reads = 0
    local find = sdk.find_type_definition
    sdk.find_type_definition = function(name)
        local td = find(name)
        if name ~= NUMBERS then return td end
        return { get_fields = function()
            reads = reads + 1
            return td:get_fields()
        end }
    end
    for _ = 1, 50 do play("open") end
    eq(reads, 3, "three tries")
end)

T.finish()
