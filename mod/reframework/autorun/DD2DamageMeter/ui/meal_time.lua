-- How long the player's meal from the campfire still works (game/meal_time.lua), right of the game's own signs over his
-- HP bar (gauges.signs): the picture of the meat that was eaten, the game's own, which turns grey clockwise from twelve
-- o'clock as its time runs out (native/canvas.lua's `dial`), a number, or both, by the setting `meal_time`. The number
-- is in the look of the player's own HP numbers (ui/player_numbers.lua) and as large as they are; the picture is as
-- large as the signs beside it. On the background draw list (under every window). No game access.
--
-- The picture's middle is GAP to the right of the last sign's and on its line; a number alone begins where the picture
-- would. Neither comes down to the HP bar, nor to the HP numbers over its right end: where they would (a long row of
-- signs, large numbers) both go up.
--
--   MealTimeUI.text(left) -> text   the seconds left as minutes, rounded up, «18 мин»; in the last minute «0:42»
--   MealTimeUI.draw(meal, sign, bars, numbers, settings) -> err   meal = MealTime.read's answer, sign = gauges.signs's,
--     bars = gauges.player's (its alpha fades this in with the HUD, its `hp` tells where the bar is), numbers =
--     PlayerNumbers.box()'s (their font size is taken), or nil when there are none. By settings.values.meal_time:
--     "picture" (in the last minute with the number), "number", "both", "off". Where the game cannot draw the picture,
--     or has none for it, and when imgui draws, the number stands for it. Nothing without a meal, without a sign's
--     place, or at an alpha of 0. Never raises: everything runs under one pcall and the font size pushed is popped
--     again; err = nil or the message of the error caught
--   MealTimeUI.missing() -> { name }: the imgui calls found missing, in order, not tried again until Gfx.epoch() grows
--     or MealTimeUI.reset()
local i18n = require("DD2DamageMeter/i18n")
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local MealTimeUI = {}

-- In units of the HUD, the display's height / GUI_H px each: the signs are 24 apart.
local GUI_H = 1080
local GAP = 36             -- from the last sign's middle to the picture's: one step and a half
local SQUARE = 48          -- the picture's square; what is drawn in it is about SEEN wide and high
local SEEN = 26
local TEXT_AFTER = 5       -- between the picture and its number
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

-- Where all goes: at = { cx, cy: the picture's middle; bottom: what it and its dark ground stay above; x, y: the
-- number's top left }, in px. o = { cx, sy: the last sign's line; unit; bar: the HP bar's top; numbers; gap: between a
-- number and the bar; clear: between this and the HP numbers; w, h: the number's size, nil without one; pictured }.
local function place(o)
    local half = SEEN / 2 * o.unit
    local left, right = o.cx - half, o.cx - half
    if o.pictured then right = o.cx + half end
    local x = left
    if o.w then
        if o.pictured then x = right + TEXT_AFTER * o.unit end
        right = x + o.w
    end
    local bottom, text_bottom = o.bar, o.bar - o.gap
    local n, clear = o.numbers, o.clear
    if n ~= nil and right + clear > n.x0 and left - clear < n.x1 then
        bottom = math.min(bottom, n.y0 - clear)
        text_bottom = math.min(text_bottom, n.y0 - clear)
    end
    local cy = o.sy
    if o.pictured then cy = math.min(cy, bottom - half) end
    local y = o.w and math.min(cy - SceneText.MIDDLE * o.h, text_bottom - o.h) or nil
    return { cx = o.cx, cy = cy, bottom = bottom, x = x, y = y }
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
    local o = { cx = sx + GAP * unit, sy = sy, unit = unit, bar = math.huge, numbers = numbers,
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
    if o.pictured and not bg:dial(meal.picture, at.cx, at.cy, SQUARE * unit, math.floor(360 * meal.gone),
            at.bottom < math.huge and at.bottom or nil, alpha) then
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
