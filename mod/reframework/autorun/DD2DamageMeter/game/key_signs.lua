-- The sign the game's menus draw for a key: the tag of its picture in the game's texts (native/canvas.lua: list:key).
-- Read-only, every game access under Safe.
--
--   KeySigns.tag(vk) -> string | nil   "F7", "PAGE_U", "ARROW_L" of a key by its virtual key code; nil for a key the
--     game has no sign of (Pause), and while it gives no answer: write the key's name in letters then. Asked of the
--     game once a key, at most MAX_TRIES times while it does not answer.
--   KeySigns.reset()   forgets the answers (tests)
local Safe = require("DD2DamageMeter/game/safe")

local KeySigns = {}

local MAX_TRIES = 3

local tags = {}      -- vk -> the tag, false for none
local tries = {}     -- vk -> asks without an answer

function KeySigns.reset()
    tags, tries = {}, {}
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

return KeySigns
