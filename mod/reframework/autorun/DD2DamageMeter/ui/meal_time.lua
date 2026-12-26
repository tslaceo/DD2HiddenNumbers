-- How long the player's meal from the campfire still works (game/meal_time.lua), left of the game's own signs over his
-- HP bar (gauges.signs), as the first of their row: the picture of the meat that was eaten, the game's own, which turns
-- grey clockwise from twelve o'clock as its time runs out (native/canvas.lua's `dial`), a number, or both, by the
-- setting `meal_time`. The picture is as large as the signs beside it and, as they are, on a dark disc; the ring about
-- it and the number over it are the ones of the timers at the signs (ui/time_ring.lua). Its middle is a step of the row
-- to the left of the first sign's and on its line. On the background draw list (under every window). No game access.
--
--   MealTimeUI.draw(meal, sign, bars, px, settings) -> err   meal = MealTime.read's answer, sign = the left end of the
--     row of signs (gauges.signs), bars = gauges.player's (its alpha fades this in with the HUD), px = the font size of
--     the player's HP numbers (PlayerNumbers.px), or nil when there are none.
--     By settings.values.meal_time: "picture" (in the last minute with the number), "number", "both", "off". Where the
--     game cannot draw the picture, or has none for it, the number stands for it; where it cannot draw the ring alone,
--     the picture is without one. The number: whole minutes, in the last one its seconds. Nothing without a meal,
--     without a sign's place, or at an alpha of 0. Never raises: err = nil or the message of the error caught
local TimeRing = require("DD2DamageMeter/ui/time_ring")

local MealTimeUI = {}

local SQUARE = 28          -- the picture's square and the dark disc under it, as large as the game's under a sign, in
                           -- units of the HUD
local LAST_MINUTE = 60

local function draw(meal, sign, bars, px, settings)
    local show = settings.values.meal_time
    if show == "off" or type(meal) ~= "table" or type(sign) ~= "table" then return end
    local f = TimeRing.begin(bars, settings, px)
    if f == nil then return end
    local cx, cy = TimeRing.place(f, sign)
    cx = cx - TimeRing.STEP * f.unit
    local gone = TimeRing.degrees(meal.gone)
    local pictured = show ~= "number" and meal.picture ~= nil
        and f.dl:dial(meal.picture, cx, cy, SQUARE * f.unit, gone, f.alpha)
    if pictured then TimeRing.ring(f, cx, cy, gone) end
    if not pictured or show == "both" or math.ceil(meal.left) < LAST_MINUTE then
        TimeRing.number(f, cx, cy, meal.left, LAST_MINUTE)
    end
end

function MealTimeUI.draw(meal, sign, bars, px, settings)
    local ok, err = pcall(draw, meal, sign, bars, px, settings)
    return not ok and tostring(err) or nil
end

return MealTimeUI
