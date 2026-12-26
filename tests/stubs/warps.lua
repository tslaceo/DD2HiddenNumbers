-- The game's app.FerrystoneFlowController, laid over tests/stubs/reframework.lua: the step of the scene in which a
-- ferrystone takes the player away (its enum RoutineNo, by the exe of build 26256634).
--
--   R.new(); local K = require("stubs/warps").install(R)
--
--   K.step = 3             the step it is at, 0 without a scene; what is no whole number is what the field gives then
--   K.boxed(3)             the same as a boxed enum, as the game gives some
--   K.manager              the singleton;  K.renew()  the game makes it anew;  K.gone()  there is none
--   K.reads                how often the field was read, on whichever singleton
--   K.TYPE, K.FIELD        their names;  K.STEPS  the steps' names, from 0 on;  K.shown(step)  whether the game shows
--                          its HUD at it
local M = {}

local TYPE, FIELD = "app.FerrystoneFlowController", "Routine"
local STEPS = { [0] = "None", "Direction", "FadeOut", "Teleport", "ChangeArea", "Loading", "FadeIn", "ForgeryDirection",
    "FailureDirection", "Dialog" }

function M.install(R)
    local K = { step = 0, reads = 0, TYPE = TYPE, FIELD = FIELD, STEPS = STEPS }
    R.field(TYPE, FIELD)
    function K.shown(step) return step == 0 or step == 6 end
    function K.boxed(step) return R.object(TYPE .. ".RoutineNo", { value__ = step }) end
    function K.renew()
        K.manager = R.object(TYPE, setmetatable({}, { __index = function(_, name)
            if name ~= FIELD then return nil end
            K.reads = K.reads + 1
            return K.step
        end }))
        R.singleton(TYPE, K.manager)
    end
    function K.gone() R.singleton(TYPE, nil) end
    K.renew()
    return K
end

return M
