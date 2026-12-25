-- The signs the game's menus draw for a key and for a gamepad's button: the tags of their pictures in the game's texts
-- (native/canvas.lua: list:key), and a button's name in letters. Read-only, every game access under Safe.
--
--   KeySigns.tag(vk) -> string | nil   "F7", "PAGE_U", "ARROW_L" of a key by its virtual key code; nil for a key the
--     game has no sign of (Pause), and while it gives no answer: write the key's name in letters then. Asked of the
--     game once a key, at most MAX_TRIES times while it does not answer.
--   KeySigns.pad(name) -> tag, letters   a button's: "l1", "r1", "l2", "r2", "triangle", "square", "up", "down",
--     "left", "right", and "decide" and "cancel", which the game puts on one button or another. The tag is a whole one
--     (Skin.PAD: "LT_T"); the letters are PlayStation's names ("L1", "Cross") while the game draws that pad's signs,
--     else Xbox's ("LB", "A")
--   KeySigns.back() -> tag     the sign the game's menus have beside "Back": a whole tag by which the game itself draws
--     what cancels on the device in use, beside the keyboard the right button of the mouse
--   KeySigns.message(tag) -> string    the text whose tag draws the picture of a whole one, PlayStation's or Xbox's
--   KeySigns.reset()   forgets the answers (tests)
-- What depends on the pad is asked of the game again after PAD_EVERY s: another pad may be in use by then.
local Safe = require("DD2DamageMeter/game/safe")
local Pad = require("DD2DamageMeter/game/pad")

local KeySigns = {}

KeySigns.clock = os.clock -- seconds; the entry file gives its own

local MAX_TRIES = 3
local PAD_EVERY = 2
local BACK = "BTN_BackCancel"       -- a tag's letters and digits alone; its text: ACTION
local ACTION = "<BTN BackCancel>"

local BUTTONS = {
    l1 = "LT_T", r1 = "RT_T", l2 = "LT_B", r2 = "RT_B", triangle = "R_U", square = "R_L",
    up = "POV_U", down = "POV_D", left = "POV_L", right = "POV_R",
}
-- The game's bit of each, and the button it is on when the game does not say.
local ROLES = { decide = { Pad.B.decide, "R_D" }, cancel = { Pad.B.cancel, "R_R" } }

local COMMON = { POV_U = "Up", POV_D = "Down", POV_L = "Left", POV_R = "Right" }
local PLAYSTATION = { LT_T = "L1", RT_T = "R1", LT_B = "L2", RT_B = "R2", R_U = "Triangle", R_D = "Cross",
    R_L = "Square", R_R = "Circle" }
local XBOX = { LT_T = "LB", RT_T = "RB", LT_B = "LT", RT_B = "RT", R_U = "Y", R_D = "A", R_L = "X", R_R = "B" }

local tags = {}      -- vk -> the tag, false for none
local tries = {}     -- vk -> asks without an answer
local pad = nil      -- { at, playstation, roles = { name = tag }, messages = { tag = text } }

function KeySigns.reset()
    tags, tries, pad = {}, {}, nil
end

function KeySigns.tag(vk)
    if math.type(vk) ~= "integer" then return nil end
    local known = tags[vk]
    if known ~= nil then return known or nil end
    local failed = tries[vk] or 0
    if failed >= MAX_TRIES then return nil end
    local text = Safe.static("app.KeyBindController", "getKeyboardIconTag(via.hid.KeyboardKey)", vk)
    if type(text) ~= "string" then
        tries[vk] = failed + 1
        return nil
    end
    tags[vk] = text:match("^KEY_([%w_]+)$") or false
    return tags[vk] or nil
end

-- What is known of the pad in use, asked anew when it is old.
local function pad_now()
    local t = KeySigns.clock()
    if pad == nil or t < pad.at or t - pad.at >= PAD_EVERY then
        pad = { at = t, playstation = Pad.playstation() == true, roles = {}, messages = {} }
    end
    return pad
end

local function role_tag(known, name)
    local tag = known.roles[name]
    if tag == nil then
        local text = Safe.call(Safe.singleton("app.GuiManager"), "getBtnIconTag(via.hid.GamePadButton)", ROLES[name][1])
        tag = type(text) == "string" and text:match("R_[UDLR]") or ROLES[name][2]
        known.roles[name] = tag
    end
    return tag
end

function KeySigns.pad(name)
    local known = pad_now()
    local tag = BUTTONS[name]
    if tag == nil then
        if ROLES[name] == nil then return nil, tostring(name) end
        tag = role_tag(known, name)
    end
    return tag, COMMON[tag] or (known.playstation and PLAYSTATION or XBOX)[tag]
end

function KeySigns.back()
    return BACK
end

-- The game itself turns a button's tag into the one of the pad in use.
function KeySigns.message(tag)
    if tag == BACK then return ACTION end
    local known = pad_now()
    local message = known.messages[tag]
    if message == nil then
        local plain = "<ICON " .. tag .. ">"
        message = Safe.call(Safe.singleton("app.MessageManager"), "iconTagReplace(System.String)", plain)
        if type(message) ~= "string" or message == "" then message = plain end
        known.messages[tag] = message
    end
    return message
end

return KeySigns
