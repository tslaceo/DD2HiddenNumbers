-- Whether a ferrystone is taking the player away: the scene from its use to the new place, for which the game takes the
-- camera and hides its HUD, also while it fades to white, changes the areas and loads: app.FerrystoneFlowController's
-- field Routine, read-only, under Safe. Its steps, by the exe (build 26256634; not yet read in the running game):
-- None 0, Direction 1, FadeOut 2, Teleport 3, ChangeArea 4, Loading 5, FadeIn 6, ForgeryDirection 7, FailureDirection
-- 8, Dialog 9. At FadeIn the game shows its HUD again, so the scene is every step but None and FadeIn. On the way the
-- player character may be gone and the game paused for a while (game/pause.lua): the steps go on through both.
--
--   Warp.look() -> boolean, why    true only when the game says so; whatever cannot be read (no controller, no such
--     field, a lookup or a read that raises, an answer that is not a whole number) is no scene, and why says for the
--     log what it was: one of three texts. The controller is looked up by name at each read and never kept, as
--     game/talk.lua's manager; the field is asked of its type once (Safe.member). A read is that lookup and the field,
--     no game call.
local Safe = require("DD2DamageMeter/game/safe")

local Warp = {}

local CONTROLLER, FIELD = "app.FerrystoneFlowController", "Routine"
local NAME = CONTROLLER .. "." .. FIELD
local NONE, FADE_IN = 0, 6

local function value_in(member, obj) return member:get(obj) end

function Warp.look()
    local member = Safe.member(CONTROLLER, FIELD)
    if member == nil then return false, "the game has no " .. NAME end
    local controller = Safe.singleton(CONTROLLER)
    if controller == nil then return false, CONTROLLER .. " is not there" end
    local step = Safe.enum(Safe.try(value_in, member, controller))
    if step == nil then return false, NAME .. " cannot be read" end
    return step ~= NONE and step ~= FADE_IN
end

return Warp
