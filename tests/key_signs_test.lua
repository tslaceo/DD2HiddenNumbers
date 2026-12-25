package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local KeySigns = require("DD2DamageMeter/game/key_signs")

local TYPE, GET = "app.KeyBindController", "getKeyboardIconTag(via.hid.KeyboardKey)"

local function world(tags)
    R.new()
    KeySigns.reset()
    local asked = { n = 0 }
    R.method(TYPE, GET, function(vk)
        asked.n = asked.n + 1
        if tags == nil then error("boom") end
        return tags[vk]
    end, { static = true })
    return asked
end

test("a key's tag without the game's KEY_, asked once a key", function()
    local asked = world({ [0x76] = "KEY_F7", [0x21] = "KEY_PAGE_U", [0x25] = "KEY_ARROW_L" })
    for _ = 1, 3 do
        eq(KeySigns.tag(0x76), "F7", "F7"); eq(KeySigns.tag(0x21), "PAGE_U", "PgUp")
        eq(KeySigns.tag(0x25), "ARROW_L", "Left")
    end
    eq(asked.n, 3, "once each")
end)

test("a key without a sign, or with something that is no tag: nil, not asked again", function()
    local asked = world({ [0x13] = "", [0x91] = "KEY_", [0x01] = "MOUSE_L", [0x02] = "KEY_A>B" })
    for _, vk in ipairs({ 0x13, 0x91, 0x01, 0x02 }) do
        eq(KeySigns.tag(vk), nil, "none"); eq(KeySigns.tag(vk), nil, "nor again")
    end
    eq(asked.n, 4, "once each")
    eq(KeySigns.tag(nil), nil, "no key"); eq(KeySigns.tag(1.5), nil, "no key code")
end)

test("a game that does not answer is asked a few times only", function()
    local asked = world(nil)
    for _ = 1, 10 do eq(KeySigns.tag(0x76), nil, "nil") end
    eq(asked.n, 3, "three tries")
    R.new()
    KeySigns.reset()
    eq(KeySigns.tag(0x76), nil, "no such type")
end)

test("the sign beside \"Back\": a tag of letters alone, whose text is the action the game has a picture of", function()
    world({})
    eq(KeySigns.back():find("^[%w_]+$") ~= nil, true, "a tag the lists take")
    eq(KeySigns.message(KeySigns.back()), "<BTN BackCancel>", "the game's own")
    eq(#R.calls, 0, "without asking it")
end)

T.finish()
