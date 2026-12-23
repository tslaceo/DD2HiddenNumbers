-- What is done only when it was asked for twice, since nothing brings back what it takes away: the session's "Start
-- over" in the journal, the reset of the settings. The first press asks, for SECONDS, whether the player is sure; a
-- second one within them does it. Pure Lua.
--
--   PressAgain.press(box, now) -> boolean   a press. true: it was the second, do it. box.sure is until when that one is
--                                 waited for, nil while nothing is asked: who leaves the place of the question sets it
--                                 to nil. now: seconds of a clock that goes on in a pause
--   PressAgain.waits(box, now) -> boolean   whether the second press is still waited for; when its time is over it is
--                                 not any more
local PressAgain = { SECONDS = 3 }

function PressAgain.waits(box, now)
    if box.sure ~= nil and now >= box.sure then box.sure = nil end
    return box.sure ~= nil
end

function PressAgain.press(box, now)
    local second = PressAgain.waits(box, now)
    box.sure = not second and now + PressAgain.SECONDS or nil
    return second
end

return PressAgain
