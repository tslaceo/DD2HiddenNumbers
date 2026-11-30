-- Whether the game's screen fade is up (the black it fades the picture to and back from, as when the player sleeps at
-- an inn): app.GuiManager's isFadeDispExAny() or isFadeDispAny(), read-only, under Safe. As probed through a sleep,
-- the game draws the player's HUD again on waking while the screen is still black, with isFadeDispExAny() true;
-- falling asleep, isFadeDispAny() is true too. Its isFadeMove() is not read: it stays true a moment after the picture
-- is back and the HUD shown in full, and in the probe it was true on the black only alongside isFadeDispExAny().
--
--   fade.up() -> boolean   true only when one of the two answers true; anything that cannot be read (no manager, a
--     lookup or a call that raises, an answer that is not true) counts as no fade. The manager is looked up by name at
--     each read and never kept, as game/pause.lua's: a scene change can destroy it between two frames, and a game
--     method called on a destroyed object can fault inside the game. A read is that lookup and one or two game calls:
--     isFadeDispExAny() first, the one up on waking; isFadeDispAny() only when it is not true.
local Safe = require("DD2DamageMeter/game/safe")

local Fade = {}

local MANAGER = "app.GuiManager"
-- By their full signatures, the overloads without parameters (the ones the probe read): a bare name could reach
-- another overload of the same name.
local EX_ANY, ANY = "isFadeDispExAny()", "isFadeDispAny()"

function Fade.up()
    local manager = Safe.singleton(MANAGER)
    if manager == nil then return false end
    if Safe.call(manager, EX_ANY) == true then return true end
    return Safe.call(manager, ANY) == true
end

return Fade
