-- How long the player's meal from the campfire still works (game/meal_time.lua), left of the game's own signs over his
-- HP bar (gauges.signs), as the first of their row: the picture of the meat that was eaten, the game's own, which turns
-- grey clockwise from twelve o'clock as its time runs out (native/canvas.lua's `dial`), a number, or both, by the
-- setting `meal_time`. The number is in the look of the player's own HP numbers (ui/player_numbers.lua) and as large as
-- they are; the picture is as large as the signs beside it and, as they are, on a dark disc, with a thin rim that tells
-- it from them. On the background draw list (under every window). No game access.
--
-- The picture's middle is a STEP of the row to the left of the first sign's and on its line. Its number is left of it,
-- so that nothing is between the picture and the signs; a number alone ends where the rim would. On that line the
-- disc is clear of the HP bar; a number so large that it is not goes up. Where the HP numbers, which end at the
-- bar's right end, reach as far to the left as this (large ones, a short bar), picture and number go up above them.
--
--   MealTimeUI.text(left) -> text   the seconds left as minutes, rounded up, «18 мин»; in the last minute «0:42»
--   MealTimeUI.draw(meal, sign, bars, numbers, settings) -> err   meal = MealTime.read's answer, sign = the left
--     end of the row of signs (gauges.signs), bars = gauges.player's (its alpha fades this in with the HUD, its `hp`
--     tells where the bar is), numbers = PlayerNumbers.box()'s (their font size is taken), or nil when there are none.
--     By settings.values.meal_time: "picture" (in the last minute with the number), "number", "both", "off". Where the
--     game cannot draw the picture, or has none for it, and when imgui draws, the number stands for it. Nothing without
--     a meal, without a sign's place, or at an alpha of 0. Never raises: everything runs under one pcall and the font
--     size pushed is popped again; err = nil or the message of the error caught
--   MealTimeUI.missing() -> { name }: the imgui calls found missing, in order, not tried again until Gfx.epoch() grows
--     or MealTimeUI.reset()
local i18n = require("DD2DamageMeter/i18n")
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Skin = require("DD2DamageMeter/native/skin")
local imgui = Gfx.imgui

local MealTimeUI = {}

-- In units of the HUD, the display's height / GUI_H px each.
local GUI_H = 1080
local STEP = 24            -- of the row: from the middle of a sign to the next one's, and from the first one's to this
local SQUARE = 28          -- the picture's square and the dark disc under it, as large as the game's under a sign
local RIM = SQUARE * Skin.DIAL.rim.size -- how wide the rim about the picture is
local NUMBER_GAP = 3       -- between the rim and the number
local CLEAR = 4            -- between this and the HP numbers, at least: imgui's texts have an outline and a shadow
local LAST_MINUTE = 60

local missing, epoch       -- the calls found missing, and Gfx.epoch() as of then

function MealTimeUI.reset()
    missing, epoch = {}, Gfx.epoch()
end
MealTimeUI.reset()

function MealTimeUI.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

function MealTimeUI.text(left)
    local seconds = math.ceil(left)
    if seconds < LAST_MINUTE then return i18n.time(seconds) end
    return i18n.t("hs_minutes", string.format("%d", (seconds + 59) // 60))
end

-- The display's size and the background list, nil when either is missing.
local function surface()
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local dw, dh = Kit.display_size(missing)
    if not dw then return nil end
    local ok, bg = Kit.try(missing, "get_background_draw_list")
    if not ok or bg == nil then return nil end
    return bg, dw, dh
end

-- Where all goes: at = { cx, cy: the picture's middle; x, y: the number's top left, nil without one }, in px.
-- o = { cx, sy: the signs' line; unit; bar: the HP bar's top; numbers; gap: between a number and the bar; clear:
-- between this and the HP numbers; w, h: the number's size, nil without one; pictured }.
local function place(o)
    local half, disc = RIM / 2 * o.unit, SQUARE / 2 * o.unit
    local right = o.cx + half -- the rim ends here, or a number alone
    local at = { cx = o.cx, cy = o.sy }
    local n, bottom = o.numbers, math.huge
    if n ~= nil and math.max(right + o.clear, o.pictured and o.cx + disc or 0) > n.x0 then
        bottom = n.y0 - o.clear
        if o.pictured then at.cy = math.min(o.sy, bottom - disc) end
    end
    if o.w then
        at.x = (o.pictured and o.cx - half - NUMBER_GAP * o.unit or right) - o.w
        at.y = math.min(at.cy - SceneText.MIDDLE * o.h, math.min(bottom, o.bar - o.gap) - o.h)
    end
    return at
end

local function draw(started, meal, sign, bars, numbers, settings)
    local v = settings.values
    local show = v.meal_time
    if show == "off" or type(meal) ~= "table" or type(sign) ~= "table" or type(bars) ~= "table" then return end
    local alpha = finite(bars.alpha) and math.min(1, bars.alpha) or 1
    if alpha <= 0 then return end
    local bg, dw, dh = surface()
    if not bg then return end
    local unit, scale = dh / GUI_H, Gfx.scale(v)
    local sx, sy = EnemyBars.to_screen(sign.x, sign.y, dw, dh)
    local o = { cx = sx - STEP * unit, sy = sy, unit = unit, bar = math.huge, numbers = numbers,
        gap = EnemyBars.TEXT_GAP * scale, pictured = Gfx.native() and show ~= "number" and meal.picture ~= nil }
    if type(bars.hp) == "table" and finite(bars.hp.y) then o.bar = bars.hp.y * unit end
    local px = numbers and numbers.px or PlayerNumbers.font_px(settings)
    local outline, shadow = SceneText.reach(px)
    o.clear = math.max(CLEAR * unit, outline + shadow)
    local text = MealTimeUI.text(meal.left)
    local function measure()
        imgui.push_font_size(px)
        started.fonts = started.fonts + 1
        o.w, o.h = SceneText.number_size(text, px)
    end
    if not o.pictured or show == "both" or math.ceil(meal.left) < LAST_MINUTE then measure() end
    local at = place(o)
    if o.pictured and not bg:dial(meal.picture, at.cx, at.cy, SQUARE * unit, math.floor(360 * meal.gone), alpha) then
        o.pictured = false
        if not o.w then measure() end
        at = place(o)
    end
    if o.w then
        PlayerNumbers.number(bg, round(at.x), round(at.y), text, px, alpha)
    end
end

function MealTimeUI.draw(meal, sign, bars, numbers, settings)
    local started = { fonts = 0 }
    local ok, err = pcall(draw, started, meal, sign, bars, numbers, settings)
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    if ok then return nil end
    return tostring(err)
end

return MealTimeUI
