-- The gamepad as the game has it now: its buttons, and whose pictures the game draws for them. Read-only, every game
-- access under Safe, nothing of the game's kept.
--
--   Pad.buttons() -> integer         the bits (Pad.B) of what is down now; 0 when it cannot be read or there is no pad
--   Pad.playstation() -> boolean|nil whether the game draws PlayStation's signs; nil when it gives no answer
--   Pad.B       the bits by name: the D-pad, the four buttons at the right by the PlayStation names, L1 to R3, and
--               what the game counts as confirm and cancel, which come beside the button's own bit
--   Pad.REAL    all the bits that are a button: the ones above these are the sticks, tilted
-- The game's own table has its map on 16384 (`map`), but on a PlayStation pad it is the touchpad (65536, one of
-- Pad.REAL) that opens it, so that one is left to the game.
local Safe = require("DD2DamageMeter/game/safe")

local Pad = {}

Pad.B = {
    up = 1, down = 2, left = 4, right = 8, triangle = 16, cross = 32, square = 64, circle = 128,
    l1 = 256, l2 = 512, r1 = 1024, r2 = 2048, l3 = 4096, r3 = 8192, map = 16384, pause = 32768,
    decide = 131072, cancel = 262144,
}
Pad.REAL = 0x7FFFF

function Pad.buttons()
    local device = Safe.native("via.hid.GamePad", "get_MergedDevice")
    return Safe.enum(Safe.call(device, "get_Button")) or 0
end

function Pad.playstation()
    local suffix = Safe.call(Safe.singleton("app.MessageManager"), "getIconSuffix(System.String)", "R_R")
    if type(suffix) ~= "string" then return nil end
    return suffix == "_PS"
end

return Pad
