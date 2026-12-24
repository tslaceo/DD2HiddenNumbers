-- The player's own HP and stamina numbers by the game's HUD bars at the bottom of the screen (the
-- bars from gauges.player, game/gauges.lua: each bar's full-length background, not its fill; the numbers from
-- game/player_vitals.lua): above the HP bar, «3 031 / 3 031 (3 100)», the text's right edge at the bar's right end
-- and its bottom TEXT_GAP px × the meter's scale above the bar's top; under the stamina bar the same from the
-- stamina, the text's top TEXT_GAP px × the scale below the bar's bottom. A bar's left end and top land on the display
-- as EnemyBars.to_screen puts them, its width and height × H / 1080 (as the boss bar's, EnemyBars.boss_anchor), so
-- the texts stay put while the HP and stamina go down. The full max in brackets is there only when the setting
-- `player_numbers` asks for it ("current_max_full"). In the look of the enemy HP numbers (ui/enemy_bars.lua: its
-- beige, ui/scene_text.lua's outline and shadow), at its FONT_SIZE px × the meter's scale × `enemy_hp_size`, on
-- imgui's background draw list (under every window). No game access and no texts of its own: the numbers come from
-- i18n.
--
-- When the game draws the mod (ui/gfx.lua): in the game's own font, each text once, as the enemy HP numbers are then
-- and as large (NATIVE_FONT_SIZE), but only NATIVE_OPACITY opaque, as the game's control hints, which also stand on the
-- screen all the time. The gap to the bar is NATIVE_GAP of the text then: the brackets, which reach below the digits,
-- stay clear of the bar, and at 100 % the HP text is on the line of the game's signs over the bar. Two things keep the
-- texts smaller than asked: the subtitles right over them (ROOM; the stamina text is then inside the display too), and
-- a row of signs so long that it would run into the HP text. As that row gets longer both texts are smaller, those with
-- the full max down to WITH_BRACKETS of their size; then they are without it, and as large as there is room for; but
-- never smaller than LEAST of their size, rather over the last signs than too small to be read. That goes by the
-- row and the full max alone, so that a hit changes none of it.
--
--   PlayerNumbers.text(now, max, full) -> text | nil   "now / max", then " (full)" while max and full differ once
--     rounded (i18n.num gives them apart): «3 031 / 3 031 (3 100)», «3 100 / 3 100», «-120 / 1 300» (the sign as
--     i18n.num shows it); nil when one of the three is not a finite number
--   PlayerNumbers.draw(bars, vitals, settings, sign) -> err   bars = gauges.player's answer ({ hp, sp, alpha }, each
--     bar's { x, y, width, height } or nil), vitals = PlayerVitals.read's answer, sign = the right end of the row of
--     signs (gauges.signs) or nil; it counts only when the game draws the mod. The texts fade in with the HUD: their
--     colour, outline and shadow × alpha, how far the game has faded its HUD in (taken as 1 when it is missing, not a
--     finite number or above 1); at 0 or below nothing, not even an imgui call. A bar whose place is not all finite
--     numbers, or whose numbers give no text, gets none; nothing, not even an imgui call, when neither has. Never
--     raises, whatever it is given: everything runs under one pcall and the font size pushed is popped again;
--     err = nil or the message of the error caught
--   PlayerNumbers.box() -> { x0, y0, x1, y1, px } | nil   where the last draw put the HP bar's text, in px (its top
--     left and bottom right), and its font size; nil when it drew none. The same table, filled anew by each draw
--   PlayerNumbers.font_px(settings) -> px   the font size of these texts beside a row of signs that leaves them room
--   PlayerNumbers.number(dl, x, y, text, px, alpha)   a number in the look of these on the draw list dl, for what
--     stands beside them: its top left at (x, y), px the font size the caller pushed, alpha how far the HUD is faded in
--   PlayerNumbers.missing() -> { name }: the imgui calls found missing (get_display_size, get_background_draw_list), in
--     order, not tried again until Gfx.epoch() grows or PlayerNumbers.reset(), which also forgets the measured
--     widths
local i18n = require("DD2DamageMeter/i18n")
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local PlayerNumbers = {}

local GUI_H = 1080         -- the bars' GUI space's height: a GUI unit of size is dh / GUI_H px
local TEXT_GAP = EnemyBars.TEXT_GAP   -- px × the meter's scale between a text and its bar
local FONT_SIZE = EnemyBars.FONT_SIZE -- px × the meter's scale × enemy_hp_size
local C = EnemyBars.COLORS
-- When the game draws.
local NATIVE_FONT_SIZE = EnemyBars.NATIVE_FONT_SIZE -- in place of FONT_SIZE
local NATIVE_OPACITY = 0.6 -- the control hints' colour is 0x99F3FBFF
local NATIVE_GAP = 0.4     -- between a text and its bar, × the text's px
local ROOM = 32            -- GUI units over the HP bar for its text and the gap: the subtitles' letters end 34 above it
local SIGN_END = 17        -- GUI units from the middle of the last sign to where a text may begin: half a sign and 4
local WITH_BRACKETS, LEAST = 5 / 6, 2 / 3 -- beside a long row of signs, × the size there is without it

local missing, epoch -- the calls found missing, and Gfx.epoch() as of then
local box, boxed = {}, false -- where the HP bar's text is, and whether there is one

function PlayerNumbers.reset()
    missing, epoch, boxed = {}, Gfx.epoch(), false
    SceneText.reset()
end
PlayerNumbers.reset()

function PlayerNumbers.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

function PlayerNumbers.box()
    return boxed and box or nil
end

function PlayerNumbers.font_px(settings)
    local v = settings.values
    local size = Gfx.scale(v) * v.enemy_hp_size
    if not Gfx.native() then return FONT_SIZE * size end
    local px, _, dh = SceneText.hud_px(NATIVE_FONT_SIZE * size), Gfx.display()
    return dh and math.min(px, ROOM * dh / GUI_H / (1 + NATIVE_GAP)) or px
end

function PlayerNumbers.number(dl, x, y, text, px, alpha)
    SceneText.number(dl, x, y, text, C.text, px, Gfx.native() and alpha * NATIVE_OPACITY or alpha)
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

function PlayerNumbers.text(now, max, full)
    if not (finite(now) and finite(max) and finite(full)) then return nil end
    local text, whole = i18n.num(now) .. " / " .. i18n.num(max), i18n.num(full)
    if whole ~= i18n.num(max) then text = text .. " (" .. whole .. ")" end
    return text
end

-- A bar as gauges.player gives it, with its place all finite numbers.
local function placed(bar)
    return type(bar) == "table" and finite(bar.x) and finite(bar.y) and finite(bar.width) and finite(bar.height)
end

-- The bar's text from `now`, `max` and `full`, nil when the bar is not placed or the numbers give none.
local function text_of(bar, now, max, full)
    if not placed(bar) then return nil end
    return PlayerNumbers.text(now, max, full)
end

-- On a dw × dh display: the bar's right end, its top and its bottom.
local function ends(bar, dw, dh)
    local left, top = EnemyBars.to_screen(bar.x, bar.y, dw, dh)
    local unit = dh / GUI_H
    return left + bar.width * unit, top, top + bar.height * unit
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

-- The size of the texts and whether they have their brackets, where the HP text, which ends at `right`, is to be clear
-- of the row of signs, whose last one is at `sign`; px: the size without such a row, brackets: whether they are asked
-- for. By the longest texts there are at this full max, so that both stay when a hit cuts the max.
local function beside_signs(px, right, full, sign, dw, dh, brackets)
    if type(sign) ~= "table" or not (finite(sign.x) and finite(sign.y)) then return px, brackets end
    local room = right - EnemyBars.to_screen(sign.x, sign.y, dw, dh) - SIGN_END * dh / GUI_H
    local function fitting(text)
        local w = SceneText.number_size(text, px)
        return w > room and px * room / w or px
    end
    local whole = PlayerNumbers.text(full, full, full)
    if brackets then
        local size = fitting(whole .. " (" .. i18n.num(full) .. ")")
        if size >= px * WITH_BRACKETS then return size, true end
    end
    return math.max(fitting(whole), px * LEAST), false
end

-- The HUD's alpha as the texts take it: 1 for anything that is not a finite number, at most 1.
local function alpha_of(bars)
    local a = bars.alpha
    if not finite(a) then return 1 end
    return math.min(1, a)
end

local function draw_texts(started, bars, vitals, settings, sign)
    if type(bars) ~= "table" or type(vitals) ~= "table" then return end
    local alpha = alpha_of(bars)
    if alpha <= 0 then return end
    local hp = text_of(bars.hp, vitals.hp, vitals.hp_max, vitals.hp_full)
    local sp = text_of(bars.sp, vitals.sp, vitals.sp_max, vitals.sp_full)
    if hp == nil and sp == nil then return end
    local scale, px = Gfx.scale(settings.values), PlayerNumbers.font_px(settings)
    local bg, dw, dh = surface()
    if not bg then return end
    local gap, brackets = TEXT_GAP * scale, settings.values.player_numbers ~= "current_max"
    if Gfx.native() then
        if hp then px, brackets = beside_signs(px, ends(bars.hp, dw, dh), vitals.hp_full, sign, dw, dh, brackets) end
        gap = NATIVE_GAP * px
    end
    if not brackets then
        hp = hp and PlayerNumbers.text(vitals.hp, vitals.hp_max, vitals.hp_max)
        sp = sp and PlayerNumbers.text(vitals.sp, vitals.sp_max, vitals.sp_max)
    end
    imgui.push_font_size(px)
    started.fonts = started.fonts + 1
    if hp then
        local w, h = SceneText.number_size(hp, px)
        local right, top = ends(bars.hp, dw, dh)
        local x, y = round(right - w), round(top - gap - h)
        box.x0, box.y0, box.x1, box.y1, box.px, boxed = x, y, x + w, y + h, px, true
        PlayerNumbers.number(bg, x, y, hp, px, alpha)
    end
    if sp then
        local w = SceneText.number_size(sp, px)
        local right, _, bottom = ends(bars.sp, dw, dh)
        PlayerNumbers.number(bg, round(right - w), round(bottom + gap), sp, px, alpha)
    end
end

function PlayerNumbers.draw(bars, vitals, settings, sign)
    boxed = false
    local started = { fonts = 0 }
    local ok, err = pcall(draw_texts, started, bars, vitals, settings, sign)
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    if ok then return nil end
    return tostring(err)
end

return PlayerNumbers
