-- What the timers over the player's HP bar have in common (ui/ailment_time.lua at the game's signs, ui/meal_time.lua at
-- the picture beside them): the game's ragged ring about a sign, faint clockwise from twelve o'clock as far as the time
-- is gone (native/canvas.lua's `ring`), and over it the time left, in the look of the player's HP numbers
-- (ui/player_numbers.lua). On the background draw list (under every window). No game access.
--
-- All sizes are in units of the HUD, the display's height / GUI_H px each. The signs' line is at 996 and their middles
-- are STEP apart: two rings do not meet, and end above the HP bar, which begins at 1010. The numbers stand on one line
-- over the rings and reach up to 972.75, where the last line of the game's subtitles stands (972.8, measured in the
-- game); each has the width of its own sign.
--
-- All numbers have one size, seconds and minutes: the HP numbers', but no larger than there is room for under the
-- subtitles, and than the widest two digits of minutes have over a sign with their letters as narrow as the game makes
-- them (SceneText.fitted). The minutes have narrower letters as far as each needs it; only one still too wide, of three
-- digits, is smaller than the others.
--
--   TimeRing.STEP
--   TimeRing.begin(bars, settings, px) -> f | nil   what a frame's timers are drawn with; bars: gauges.player's answer
--     (its alpha fades them in with the HUD); px: the font size the HP numbers have now (PlayerNumbers.px), nil without
--     them. nil: the HUD is not seen
--       f.dl, f.unit, f.alpha: the draw list, a unit in px, the HUD's alpha
--   TimeRing.place(f, sign) -> cx, cy   where the middle of a sign of gauges.signs or gauges.icons is, in px
--   TimeRing.degrees(gone) -> integer   the share gone as the lists take it
--   TimeRing.ring(f, cx, cy, gone, dark) -> boolean   the ring about the sign at cx, cy, `gone` in degrees; dark: the
--     sign goes dark with it. false: the game cannot draw it, or has no room for it
--   TimeRing.text(left, minutes_from) -> text, minutes   the seconds left: «47», rounded up; from `minutes_from` of
--     them on whole minutes, rounded up: «15м» (minutes: true)
--   TimeRing.number(f, cx, cy, left, minutes_from)   that text over the sign at cx, cy, whether it has a ring or not:
--     in the middle over it, the digits of the seconds each in its place while they change
local i18n = require("DD2DamageMeter/i18n")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local TimeRing = {}

local GUI_H = 1080
TimeRing.STEP = 24
local ACROSS = 22          -- the ring, what is seen of it
local FOOT = 13.5          -- from the signs' line up to where the digits end: 2.5 over the ring, or the round ones,
                           -- which reach a little lower, would touch it on a small display
local HIGH = 9.75          -- the digits, at most: up to 972.75
local WIDE = 23            -- a number, at most
local DIGIT_H = 2 * (SceneText.FOOT - SceneText.MIDDLE) -- how high a digit is, × the size asked

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

-- The size of all numbers where they are to be no larger than px, and what it was measured for: once, as every frame
-- asks for it.
local fit = {}

local function fitted(px, unit)
    local lang, epoch = i18n.lang(), Gfx.epoch()
    if fit.px ~= px or fit.unit ~= unit or fit.lang ~= lang or fit.epoch ~= epoch then
        -- as a number: each digit as wide as the widest one
        local widest = SceneText.number_size(i18n.t("timer_minutes", "00"), px)
        fit = { px = px, unit = unit, lang = lang, epoch = epoch, size = (SceneText.fitted(px, widest, WIDE * unit)) }
    end
    return fit.size
end

function TimeRing.begin(bars, settings, px)
    if type(bars) ~= "table" then return nil end
    local alpha = finite(bars.alpha) and math.min(1, bars.alpha) or 1
    local dw, dh = Gfx.display()
    if alpha <= 0 or not dw then return nil end
    local unit = dh / GUI_H
    px = fitted(math.min(px or PlayerNumbers.font_px(settings), HIGH / DIGIT_H * unit), unit)
    return { dl = imgui.get_background_draw_list(), unit = unit, alpha = alpha, px = px, dw = dw, dh = dh }
end

function TimeRing.place(f, sign)
    return EnemyBars.to_screen(sign.x, sign.y, f.dw, f.dh)
end

function TimeRing.degrees(gone)
    return math.floor(360 * gone)
end

function TimeRing.ring(f, cx, cy, gone, dark)
    return f.dl:ring(cx, cy, ACROSS * f.unit, gone, f.alpha, dark)
end

function TimeRing.text(left, minutes_from)
    local seconds = math.ceil(left)
    if seconds < minutes_from then return string.format("%d", seconds), false end
    return i18n.t("timer_minutes", string.format("%d", (seconds + 59) // 60)), true
end

function TimeRing.number(f, cx, cy, left, minutes_from)
    local text, minutes = TimeRing.text(left, minutes_from)
    local px, foot = f.px, cy - FOOT * f.unit
    if minutes then
        local narrow
        px, narrow = SceneText.fitted(px, SceneText.size(text, px), WIDE * f.unit)
        local w = SceneText.size(text, px, nil, nil, narrow)
        SceneText.draw(f.dl, round(cx - w / 2), round(foot - SceneText.FOOT * px), text, SceneText.HUD.text, px,
            f.alpha, nil, nil, narrow)
        return
    end
    -- two digits at most, which have room wherever two and the letter have it
    local w = SceneText.number_size(text, px)
    SceneText.number(f.dl, round(cx - w / 2), round(foot - SceneText.FOOT * px), text, px, f.alpha)
end

return TimeRing
