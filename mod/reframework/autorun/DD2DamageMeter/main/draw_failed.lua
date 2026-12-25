-- What the entry file and its parts (main/) do with the error a ui module's draw gave, so that a part that cannot be
-- drawn takes nothing else with it. It is counted and told like any other (Hook.fail). The third failed frame running
-- of a part switches that part off, until draw_failed.reset(); that is told in REFramework's log, and its menu says so
-- (ui/menu.lua). A frame the part has nothing to draw in counts as one that was drawn: a part that fails only when it
-- has something to draw, with an empty frame at least every third, stays on. An error that no part caught and one of
-- reading the game or of building a model go to Hook.fail alone: the first is no one part's, and the second, from one
-- dying object, would cost the player the part.
--
--   draw_failed(where, err)          a frame of the part raised; where: its name in debug.log and DD2DM.info(), such as
--                                    "enemy bars", one name for each part
--   draw_failed.fine(where)          a frame of it was drawn, or was empty: its failures are counted from the start
--                                    again
--   draw_failed.note(where, err)     the one or the other: err as the part's draw gave it, nil when all went well
--   draw_failed.off(where) -> boolean    whether it is switched off: it is not to be drawn then
--   draw_failed.any() -> boolean     whether one is
--   draw_failed.reset()              all parts are on again: a save was loaded. A script reset loads this file anew
local Hook = require("DD2DamageMeter/game/hook")
local DebugLog = require("DD2DamageMeter/main/debug_log")

local LIMIT = 3

local running = {}      -- how many failed frames running a part has had
local off = {}

local draw_failed = {}

function draw_failed.fine(where)
    running[where] = nil
end

function draw_failed.note(where, err)
    if err then draw_failed(where, err) else draw_failed.fine(where) end
end

function draw_failed.off(where)
    return off[where] == true
end

function draw_failed.any()
    return next(off) ~= nil
end

function draw_failed.reset()
    running, off = {}, {}
end

return setmetatable(draw_failed, { __call = function(_, where, err)
    Hook.fail(where, err)
    running[where] = (running[where] or 0) + 1
    if running[where] < LIMIT or off[where] then return end
    off[where] = true
    DebugLog.tell(string.format("%s: switched off after %d failed frames running, until a save is loaded or the "
        .. "scripts are reset (%s)", where, LIMIT, tostring(err)))
end })
