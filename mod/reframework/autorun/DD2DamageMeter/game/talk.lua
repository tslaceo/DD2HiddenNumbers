-- Whether the game has the player in a talk: app.TalkEventManager's field _IsExclusiveTalkingManualPlayer, read-only,
-- under Safe. As read in the game on 2026-12-26 it is false while he stands beside an innkeeper, true from the first
-- line to the last, in the menu of choices too, and false right after. For such a talk the game takes the camera and
-- hides its HUD, but the field alone does not say so: by recordings of fights it is true as well while a boss speaks in
-- one, when the player fights on and the HUD stays, and from a dragon's death on, some seconds before the HUD goes.
-- Whoever wants to know whether the scene is the game's alone asks for the HUD too (gauges.player). The manager's
-- _IsTalkingAny is up while others chat as well, the HUD's hide bits (game/hold.lua) are not set in a talk, and a talk
-- is no pause (game/pause.lua): the world goes on.
--
--   Talk.look() -> boolean, why    true only when the game says so; whatever cannot be read (no manager, no such field,
--     a lookup or a read that raises, an answer that is not a boolean) is no talk, and why says for the log what it
--     was: one of three texts. The manager is looked up by name at each read and never kept, as game/pause.lua's; the
--     field is asked of its type once (Safe.member). A read is that lookup and the field, no game call.
local Safe = require("DD2DamageMeter/game/safe")

local Talk = {}

local MANAGER, FIELD = "app.TalkEventManager", "_IsExclusiveTalkingManualPlayer"
local NAME = MANAGER .. "." .. FIELD

local function value_in(member, obj) return member:get(obj) end

function Talk.look()
    local member = Safe.member(MANAGER, FIELD)
    if member == nil then return false, "the game has no " .. NAME end
    local manager = Safe.singleton(MANAGER)
    if manager == nil then return false, MANAGER .. " is not there" end
    local on = Safe.try(value_in, member, manager)
    if type(on) ~= "boolean" then return false, NAME .. " cannot be read" end
    return on
end

return Talk
