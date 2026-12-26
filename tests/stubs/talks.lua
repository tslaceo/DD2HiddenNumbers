-- The game's app.TalkEventManager, laid over tests/stubs/reframework.lua: whether the player is in a talk, as read in
-- the game on 2026-12-26: one for which the game takes the camera, or the lines a boss says in a fight. Whether the
-- game's HUD goes with it is the test's to say; a world without a HUD counts as one where it is gone.
--
--   R.new(); local K = require("stubs/talks").install(R)
--
--   K.on = true            he is, from the first line to the last, in the menu of choices too; what is no boolean is
--                          what the field gives then
--   K.manager              the singleton;  K.renew()  the game makes it anew;  K.gone()  there is none
--   K.reads                how often the field was read, on whichever manager
--   K.TYPE, K.FIELD        their names
local M = {}

local TYPE, FIELD = "app.TalkEventManager", "_IsExclusiveTalkingManualPlayer"

function M.install(R)
    local K = { on = false, reads = 0, TYPE = TYPE, FIELD = FIELD }
    R.field(TYPE, FIELD)
    function K.renew()
        -- _IsTalkingAny is up all the time here: others chat, and that is no talk of his
        K.manager = R.object(TYPE, setmetatable({ _IsTalkingAny = true }, { __index = function(_, name)
            if name ~= FIELD then return nil end
            K.reads = K.reads + 1
            return K.on
        end }))
        R.singleton(TYPE, K.manager)
    end
    function K.gone() R.singleton(TYPE, nil) end
    K.renew()
    return K
end

return M
