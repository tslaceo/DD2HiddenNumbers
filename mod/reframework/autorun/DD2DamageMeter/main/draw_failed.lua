-- What the entry file and its parts (main/) do with an error of the mod's drawing: the one a ui module's draw gave, or
-- one of the window's frame that no part caught. It is counted and told like any other (Hook.fail), and when the game
-- draws this frame its look is given up, so that imgui draws from the next one on (Gfx.fail), however often that place
-- has failed before. An error of reading the game or of building a model goes to Hook.fail alone: imgui would not read
-- any better, and one dying object would cost the player the game's look.
--
--   draw_failed(where, err)   where: the part's name in debug.log and DD2DM.info(), such as "enemy bars"
local Hook = require("DD2DamageMeter/game/hook")
local Gfx = require("DD2DamageMeter/ui/gfx")

return function(where, err)
    Hook.fail(where, err)
    Gfx.fail(where .. ": " .. tostring(err))
end
