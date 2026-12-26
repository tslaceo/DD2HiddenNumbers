-- How long the debilitations on the player and the enchantment on his weapon still last (game/ailment_time.lua), at the
-- game's own signs of them over his HP bar (gauges.icons): about each a ring that fades clockwise from twelve o'clock
-- as its time runs out, the sign going dark with it, a number over it, or both, by the setting `ailment_time`; the camp
-- meal beside them has the same (ui/meal_time.lua). What it looks like is in ui/time_ring.lua. On the background draw
-- list (under every window, over the game's HUD). No game access.
--
--   AilmentTimeUI.draw(icons, times, bars, px, settings) -> err   icons = gauges.icons', times = AilmentTime.read's: a
--     sign without a time is left alone; bars = gauges.player's (its alpha fades this in with the HUD), px = the font
--     size of the player's HP numbers (PlayerNumbers.px), or nil when there are none.
--     By settings.values.ailment_time: "picture" (the ring and the dark), "number", "both", "off". Where the game
--     cannot draw a ring, or has no room for one more, the number stands for it. The number: whole seconds, from
--     MINUTES_FROM on whole minutes. Nothing at an alpha of 0. Never raises: err = nil or the message of the error
--     caught
local TimeRing = require("DD2DamageMeter/ui/time_ring")

local AilmentTimeUI = {}

local MINUTES_FROM = 100   -- seconds: three digits have no room over a sign

local function draw(icons, times, bars, px, settings)
    local show = settings.values.ailment_time
    if show == "off" or type(icons) ~= "table" or type(times) ~= "table" then return end
    local f = TimeRing.begin(bars, settings, px)
    if f == nil then return end
    for _, icon in ipairs(icons) do
        local time = times[icon.condition]
        if time then
            local cx, cy = TimeRing.place(f, icon)
            local ringed = show ~= "number" and TimeRing.ring(f, cx, cy, TimeRing.degrees(time.gone), true)
            if show ~= "picture" or not ringed then TimeRing.number(f, cx, cy, time.left, MINUTES_FROM) end
        end
    end
end

function AilmentTimeUI.draw(icons, times, bars, px, settings)
    local ok, err = pcall(draw, icons, times, bars, px, settings)
    return not ok and tostring(err) or nil
end

return AilmentTimeUI
