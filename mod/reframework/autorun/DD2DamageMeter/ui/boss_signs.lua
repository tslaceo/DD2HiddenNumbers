-- The row of signs under the game's boss bar (what it says: signs_model.lua): what the boss is weakest to, in green,
-- and what is wasted on it, in red, from the bar's left end; the status in effect on it, or the one nearest to setting
-- off, with a small gauge at the bar's right end. One line under the segment marks the game draws under the bar, on
-- the background list (under every window). No game access; the texts from i18n and the journal's names of the types.
--
-- When the game draws the mod (ui/gfx.lua) a damage type and a status are the game's own signs, tinted; one the game
-- has no sign for (a slash, a blow, an arrow, plain magic, some statuses) is its word in the same colour. When imgui
-- draws there are no signs: the words stand in their places, in the look of the numbers over the scene
-- (ui/scene_text.lua: outline and shadow), and the gauge is a thin bar on a dark track.
--
-- After what is weak at the boss's weak part alone stand the words signs_spot («в слабое место»), after what is
-- wasted signs_resisted («не берёт»). Signs of one meaning stand side by side and share the words, others stand apart.
-- Sizes are those at SCREEN_H, × the display's height / SCREEN_H × the setting `enemy_plate_size` (the bar itself
-- grows with the height alone, and so do the row's distance from it and its ends).
-- Everything stays between the bar's two ends, and nothing meets the status: when there is no room the words go
-- first, then the second sign of each kind, then what is wasted; then the status's word is cut with "…", and when
-- not a letter of it fits beside the weakness, that goes too. The gauge takes at most GAUGE_SHARE of the bar.
--
--   BossSigns.draw(signs, bar, settings) -> err   signs = SignsModel.build's answer; bar = { x, y, width } of the
--     boss bar as game/gauges.lua gives it (where the game has the bar when they cannot be read). Nothing, not even an
--     imgui call, without signs or a bar. Never raises, whatever it is given: everything runs under one pcall and the
--     font size pushed is popped again; err = nil or the message of the error caught
--   BossSigns.missing() -> { name }: the imgui calls found missing (get_display_size, get_background_draw_list), in
--     order, not tried again until Gfx.epoch() grows or BossSigns.reset(), which also forgets the measured widths
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local BossSigns = {}

local GUI_H = 1080       -- the bars' GUI space's height: a GUI unit is the display's height / GUI_H px
local END = 2            -- GUI units: how far the boss bar's base reaches past the ends of its light
local SCREEN_H = 1440    -- the display's height the sizes below are for
local TOP_GAP = 17       -- px between the segment marks (BuildupBars.MARKS_BELOW) and the signs' top
local SIGN = 50          -- px: a sign's picture, a square
local SIGN_EDGE = 6      -- px: its empty edge, which may lie outside the bar's left end
local TEXT = 26          -- px: the words, and those in place of a sign
local WORD_GAP = 6       -- px between a sign and the words after it (its empty edge comes on top)
local SPACE = 9          -- px between a word in place of a sign and the words after it
local MIXED_GAP = 12     -- px between a sign and a word in place of a sign, of one meaning
local GROUP_GAP = 34     -- px between signs of two meanings, and at least before the status
local STATUS_GAP = 12    -- px between the status and its gauge
local GAUGE_W = 226      -- px
local GAUGE_SHARE = 1 / 3
local GAUGE_H = 8.25     -- px: the gauge's height as dl:gauge takes it
local BAR_H = 5          -- px: the same bar when imgui draws
local LIFT = 0.35        -- a status's sign is its colour this much towards white, to read over the scene
local SEP = " · "        -- between two words of one meaning
local ELLIPSIS = "…"
-- The signs when the game draws; the plate's green and red when imgui does.
local WEAK_INK, RESIST_INK = 0xFF8ADB9F, 0xFF7C86E8

-- What the row leaves out, one level after another, when there is no room for the one before.
local LEVELS = {
    { most = math.huge, resist = true, words = true },
    { most = math.huge, resist = true },
    { most = 1, resist = true },
    { most = 1 },
}

local missing, epoch -- the calls found missing, and Gfx.epoch() as of then

function BossSigns.reset()
    missing, epoch = {}, Gfx.epoch()
    SceneText.reset()
end
BossSigns.reset()

function BossSigns.missing()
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

-- The display's size and the background list, nil when either is missing.
local function surface()
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local dw, dh = Kit.display_size(missing)
    if not dw then return nil end
    local ok, bg = Kit.try(missing, "get_background_draw_list")
    if not ok or bg == nil then return nil end
    return bg, dw, dh
end

-- The frame's measures (measure below), the signs taken from the model, and the laid out pieces: tables filled anew
-- by each draw. An item: { picture, what (the sign's name or the word), w, spot }; a piece: an item with its x and
-- color.
local F = {}
local WEAK, RESIST = { n = 0 }, { n = 0, words = "signs_resisted" }
local pieces, n_pieces = {}, 0
local STATUS = {}

local function width(text)
    return (SceneText.size(text, F.px))
end

-- Whether the game draws a sign for `name`: asked with a colour of no alpha the list draws nothing and only answers.
local function has_sign(name)
    return F.native and name ~= nil and F.bg:icon(name, 0, 0, F.sign, 0)
end

local function take(list, signs)
    list.n = #signs
    for i, s in ipairs(signs) do
        local it = list[i] or {}
        list[i] = it
        it.picture, it.spot = has_sign(s.jt), s.spot
        it.what = it.picture and s.jt or Journal.type_label(s.jt)
        it.w = it.picture and F.sign or width(it.what)
    end
end

-- A piece at x; gives its right end.
local function put(picture, what, w, x, color)
    n_pieces = n_pieces + 1
    local p = pieces[n_pieces] or {}
    pieces[n_pieces] = p
    p.picture, p.what, p.x, p.color = picture, what, x, color
    return x + w
end

-- The signs of one kind after x, as `level` has them; gives where they end.
local function lay_kind(list, x, level, color)
    local n, k = math.min(list.n, level.most), F.k
    for i = 1, n do
        local it, before, after = list[i], i > 1 and list[i - 1], i < n and list[i + 1]
        if n_pieces == 0 then
            if it.picture then x = x - SIGN_EDGE * k end
        elseif not (before and before.spot == it.spot) then
            x = x + GROUP_GAP * k
        elseif before.picture ~= it.picture then
            x = x + MIXED_GAP * k
        elseif not it.picture then
            x = put(false, SEP, width(SEP), x, color)
        end
        x = put(it.picture, it.what, it.w, x, color)
        local words = list.words or it.spot and "signs_spot"
        if level.words and words and not (after and after.spot == it.spot) then
            local text = i18n.t(words)
            x = put(false, text, width(text), x + (it.picture and WORD_GAP or SPACE) * k, F.dim)
        end
    end
    return x
end

local function lay(level)
    n_pieces = 0
    local x = lay_kind(WEAK, F.x0, level, F.weak)
    if level.resist then x = lay_kind(RESIST, x, level, F.resist) end
    return x
end

-- `s` within `room` px: whole, else cut with ELLIPSIS after it; nil when not one letter of it fits.
local function fit(s, room)
    if width(s) <= room then return s end
    for keep = (utf8.len(s) or 1) - 1, 1, -1 do
        local cut = s:sub(1, utf8.offset(s, keep + 1) - 1) .. ELLIPSIS
        if width(cut) <= room then return cut end
    end
    return nil
end

-- The status from the right end, right of `from`: its gauge, before it its sign or its word. Gives its left end, nil
-- when neither the sign nor a letter of the word fits.
local function lay_status(status, from)
    local S, k = STATUS, F.k
    S.w = math.min(GAUGE_W * k, (F.x1 - F.x0) * GAUGE_SHARE)
    S.gx = F.x1 - S.w
    local room, w = S.gx - STATUS_GAP * k - from, nil
    S.picture = has_sign(status.name)
    if S.picture then
        S.what, w = status.name, F.sign
        if w > room + SIGN_EDGE * k then S.what = nil end
    else
        S.what = fit(BuildupBars.label(status), room)
        w = S.what and width(S.what)
    end
    if S.what == nil then return nil end
    S.x = S.gx - STATUS_GAP * k - w
    return S.x
end

-- Lays the row out: the first level that leaves the status its room.
local function lay_out(status)
    local limit, gap = F.x1 - F.shadow, GROUP_GAP * F.k
    if status then
        local left = lay_status(status, F.x0)
        limit = left and left - gap or F.x0
    end
    for _, level in ipairs(LEVELS) do
        if lay(level) <= limit then return end
    end
    -- the first weakness, still laid out, beside a status cut to what it leaves; else the status alone
    if status and n_pieces > 0 and lay_status(status, lay(LEVELS[#LEVELS]) + gap) then return end
    n_pieces = 0
    if status then lay_status(status, F.x0) end
end

local function draw_piece(picture, what, x, color)
    if picture then
        F.bg:icon(what, x, F.middle - F.sign / 2, F.sign, color)
    elseif F.native then
        SceneText.draw(F.bg, x, F.middle - SceneText.MIDDLE * F.px, what, color, F.px)
    else
        SceneText.draw(F.bg, math.floor(x), round(F.middle - F.text_h / 2), what, color, F.px)
    end
end

local P, Q = { 0, 0 }, { 0, 0 } -- positions handed to the draw list: filled anew for each call (the binding copies)

local function rect(x0, y0, x1, y1, color)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    F.bg:add_rect_filled(P, Q, color, 0, 0)
end

local function draw_status(status)
    local S, color = STATUS, BuildupBars.color_of(status.name)
    if S.what then
        draw_piece(S.picture, S.what, S.x, F.native and Kit.mix(color, 0xFFFFFFFF, LIFT) or color)
    end
    if F.native then
        local h = GAUGE_H * F.k
        F.bg:gauge(S.gx, F.middle - h / 2, S.w, h, status.share, color)
        return
    end
    local h = math.max(1, round(BAR_H * F.k))
    local x0, x1, y = round(S.gx), math.floor(F.x1), round(F.middle - h / 2)
    rect(x0, y, x1, y + h, BuildupBars.COLORS.track)
    local fill = round((x1 - x0) * status.share)
    if fill > 0 then rect(x0, y, x0 + fill, y + h, color) end
end

-- The frame's measures: k the px of a size, x0 and x1 the row's ends, middle its height on the screen.
local function measure(bar, bg, dw, dh, size, px)
    F.bg, F.native, F.k, F.px = bg, Gfx.native(), dh / SCREEN_H * size, px
    F.sign = SIGN * F.k
    local left, middle = EnemyBars.boss_left(bar, dw, dh)
    local right = EnemyBars.boss_anchor(bar, dw, dh)
    local unit = dh / GUI_H
    local outline, shadow = SceneText.reach(px)
    F.shadow = shadow
    F.x0, F.x1 = left + END * unit + outline, right - END * unit
    F.middle = middle + BuildupBars.MARKS_BELOW * unit + TOP_GAP * dh / SCREEN_H + F.sign / 2
    if F.native then
        F.weak, F.resist, F.dim = WEAK_INK, RESIST_INK, SceneText.HUD.dim
    else
        F.weak, F.resist, F.dim = EnemyPlate.COLORS.weak, EnemyPlate.COLORS.resist, BuildupBars.COLORS.text
        F.text_h = select(2, SceneText.size(SEP, px))
    end
    return F.x1 > F.x0
end

local function draw_row(started, signs, bar, settings)
    if type(signs) ~= "table" or type(bar) ~= "table" then return end
    if #signs.weak == 0 and #signs.resist == 0 and signs.status == nil then return end
    local size = settings.values.enemy_plate_size
    if not finite(size) then size = 1 end
    local bg, dw, dh = surface()
    if not bg then return end
    local px = SceneText.hud_px(TEXT * dh / SCREEN_H * size)
    imgui.push_font_size(px)
    started.fonts = started.fonts + 1
    if not measure(bar, bg, dw, dh, size, px) then return end
    take(WEAK, signs.weak)
    take(RESIST, signs.resist)
    lay_out(signs.status)
    for i = 1, n_pieces do
        local p = pieces[i]
        draw_piece(p.picture, p.what, p.x, p.color)
    end
    if signs.status then draw_status(signs.status) end
end

-- fn(started, ...) under one pcall; the font sizes it pushed are popped again.
local function guarded(fn, ...)
    local started = { fonts = 0 }
    local ok, err = pcall(fn, started, ...)
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    F.bg = nil -- the list is this frame's
    if ok then return nil end
    return tostring(err)
end

function BossSigns.draw(signs, bar, settings)
    return guarded(draw_row, signs, bar, settings)
end

return BossSigns
