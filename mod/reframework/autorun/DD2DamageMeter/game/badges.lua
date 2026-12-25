-- The picture the game has of an enemy: the badge a pawn gets for having fought its kind (a sheet of the game's own,
-- Skin.SHEETS.badge). The kind is the CharaID (Actor.chara_id), so an enemy of a fight from history.json has it too.
-- Read-only, every game access under Safe.
--
--   Badges.number(chara_id, frame|nil) -> integer | nil   the number of the badge, which is its pattern in the sheet;
--     nil for an enemy without a badge, for a badge the sheet has no picture of (Skin.badge) and without a CharaID.
--     Asked of the game once a kind (app.PawnDefine: the enemy's BadgeID, then its number); while it gives no answer,
--     in at most MAX_TRIES frames a kind and once in each: a list asks for every fight with the kind. frame = the
--     number of this one; without it every call is a try.
--   Badges.reset()   forgets the answers (tests)
local Safe = require("DD2DamageMeter/game/safe")
local Skin = require("DD2DamageMeter/native/skin")

local Badges = {}

local TYPE = "app.PawnDefine"
local TO_ID = "convertEnemyToBadgeID(app.CharacterID)"
local TO_NUMBER = "covertBadgeIDToNumber(app.PawnDefine.BadgeID)" -- the game's own spelling
local MAX_TRIES = 3

local numbers = {}   -- chara_id -> the number, false for none
local tries = {}     -- chara_id -> asks without an answer
local tried_in = {}  -- chara_id -> the frame of the last of them

function Badges.reset()
    numbers, tries, tried_in = {}, {}, {}
end

-- The number the game gives (0: no badge); nil when it gives none.
local function ask(chara_id)
    local badge = Safe.enum(Safe.static(TYPE, TO_ID, chara_id))
    if badge == nil or badge == 0 then return badge end
    return Safe.enum(Safe.static(TYPE, TO_NUMBER, badge))
end

function Badges.number(chara_id, frame)
    if math.type(chara_id) ~= "integer" then return nil end
    local known = numbers[chara_id]
    if known ~= nil then return known or nil end
    local failed = tries[chara_id] or 0
    if failed >= MAX_TRIES or (frame ~= nil and tried_in[chara_id] == frame) then return nil end
    local n = ask(chara_id)
    if n == nil then
        tries[chara_id], tried_in[chara_id] = failed + 1, frame
        return nil
    end
    numbers[chara_id] = Skin.badge(n) and n or false
    return numbers[chara_id] or nil
end

return Badges
