package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- What takes two presses (press_again.lua).
local T = require("testlib")
local test, eq = T.test, T.eq
local PressAgain = require("DD2DamageMeter/press_again")

test("the first press asks, the second within three seconds does it", function()
    local box = {}
    eq(PressAgain.waits(box, 10), false, "nothing asked")
    eq(PressAgain.press(box, 10), false, "the first"); eq(PressAgain.waits(box, 10), true, "asked")
    eq(PressAgain.waits(box, 12.99), true, "still"); eq(PressAgain.press(box, 12.99), true, "the second")
    eq(PressAgain.waits(box, 12.99), false, "asked no more"); eq(PressAgain.press(box, 13), false, "a first one again")
end)

test("too late, or the place left: the next press is a first one", function()
    local box = {}
    PressAgain.press(box, 10)
    eq(PressAgain.waits(box, 13), false, "over"); eq(PressAgain.press(box, 13), false, "asks anew")
    eq(PressAgain.press(box, 16), false, "over without a look at it in between")
    box.sure = nil
    eq(PressAgain.press(box, 16.1), false, "left and come back")
end)

T.finish()
