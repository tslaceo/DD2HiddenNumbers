-- The row of signs under the game's boss bar (what it says: signs_model.lua). From the bar's left end: where to hit the
-- boss, a white diamond as before a damage number on a weak part, the part's word and how many times as much a hit does
-- there; in green the weapon and the elements that work best on him; in red the elements and the weapon that work
-- worst. With the setting `signs_status` at "one", at the bar's right end the status in effect on him, or the one
-- nearest to setting off, with a small gauge; at "all" they are under the row instead (ui/buildup_bars.lua). One line
-- under the segment marks the game draws under the bar, on the background list (under every window). No game access;
-- the texts from i18n and the journal's names of the types.
--
-- An element and a status are the game's own signs, tinted; an element's is a sword of that tint and the element beside
-- it in its own colour (native/skin.lua). What the game has no sign for (a slash, a blow, an arrow, some statuses) is
-- its word in the same colour, only as opaque as every text over the scene (ui/scene_text.lua); the signs, the diamond
-- and the gauge are whole.
--
-- Sizes are GUI units, as the bar's: × the display's height / GUI_H × the setting `enemy_plate_size` (the bar itself
-- grows with the height alone, and so do the row's distance from it and its ends).
-- Everything stays between the bar's two ends, and nothing meets the status. The row keeps room for a status whether
-- there is one or not (with `signs_status` at "one"), so that it stays as it is when one comes or goes; a status
-- whose word is longer than what is left has it cut with "…". When there is no room for the whole row the second
-- elements of each colour go first, then the weapons, then what is red, then what is green, then the place's word; its
-- diamond and number go last. The gauge takes at most GAUGE_SHARE of the bar.
--
--   BossSigns.draw(signs, bar, settings) -> err   signs = SignsModel.build's answer; bar = { x, y, width } of the
--     boss bar as game/gauges.lua gives it (where the game has the bar when they cannot be read). Nothing without signs
--     or a bar. Never raises, whatever it is given: err = nil or the message of the error caught
--   BossSigns.bottom(bar, settings) -> y | nil   the lower edge of the row under that bar, in px, whatever is in it:
--     for what stands under it. nil while the display is not known
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local BossSigns = {}

local GUI_H = 1080       -- the bars' GUI space's height: a GUI unit is the display's height / GUI_H px
local END = 2            -- GUI units: how far the boss bar's base reaches past the ends of its light
local TOP_GAP = 12.75    -- between the segment marks (BuildupBars.MARKS_BELOW) and the signs' top
local SIGN = 37.5        -- a sign's picture, a square
local SIGN_EDGE = 4.5    -- its empty edge, which may lie outside the bar's left end
local TEXT = 19.5        -- the words, and those in place of a sign
local DIAMOND_GAP = 8.25 -- between the diamond and the place's word
local MIXED_GAP = 9      -- between a sign and a word of one colour
local COLOR_GAP = 15     -- between the green signs and the red ones (their empty edges come on top)
local GROUP_GAP = 25.5   -- after the place, between words of two colours, and at least before the status
local STATUS_GAP = 9     -- between the status and its gauge
local GAUGE_W = 169.5
local GAUGE_SHARE = 1 / 3
local GAUGE_H = 6.1875   -- the gauge's height as dl:gauge takes it
local LIFT = 0.35        -- a status's sign is its colour this much towards white, to read over the scene
local SEP = " · "        -- between two words of one colour
local ELLIPSIS = "…"
-- The colours of the signs and the words: what works best, what works worst, the place.
local WEAK_INK, RESIST_INK, TEXT_INK = 0xFF8ADB9F, 0xFF7C86E8, SceneText.HUD.text

-- What the row has, one level after another, when there is no room for the one before: how many elements of a colour
-- (most), the weapons, the red ones, the green ones, the place's word.
local LEVELS = {
    { most = math.huge, weapons = true, resist = true, weak = true, word = true },
    { most = 1, weapons = true, resist = true, weak = true, word = true },
    { most = 1, resist = true, weak = true, word = true },
    { most = 1, weak = true, word = true },
    { word = true },
    {},
}

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- The frame's measures (measure below), the place and the signs taken from the model, and the laid out pieces: tables
-- filled anew by each draw. An item: { picture, what (the sign's name or the word), w, nth (the how many-th element it
-- is, nil for a weapon) }; a piece: { kind = "icon" | "text" | "diamond", what, x, color }.
local F = {}
local PLACE = {}
local WEAK, RESIST = { n = 0 }, { n = 0 }
local pieces, n_pieces = {}, 0
local STATUS = {}

local function width(text)
    return (SceneText.size(text, F.px))
end

-- Whether the game draws a sign for `name`: asked with a colour of no alpha the list draws nothing and only answers.
local function has_sign(name)
    return name ~= nil and F.bg:icon(name, 0, 0, F.sign, 0)
end

local function add_item(list, jt, nth)
    local n = list.n + 1
    local it = list[n] or {}
    list.n, list[n] = n, it
    it.picture, it.nth = has_sign(jt), nth
    it.what = it.picture and jt or Journal.type_label(jt)
    it.w = it.picture and F.sign or width(it.what)
end

local function take_place(place)
    PLACE.there = place ~= nil
    if place == nil then return end
    PLACE.times = "×" .. i18n.dec(place.times)
    PLACE.text = i18n.t("signs_place_" .. place.kind) .. " " .. PLACE.times
    PLACE.r = SceneText.diamond_r(F.px)
end

local function take(signs)
    take_place(signs.place)
    WEAK.n, RESIST.n = 0, 0
    if signs.weak_weapon then add_item(WEAK, signs.weak_weapon, nil) end
    for i, jt in ipairs(signs.weak) do add_item(WEAK, jt, i) end
    for i, jt in ipairs(signs.resist) do add_item(RESIST, jt, i) end
    if signs.resist_weapon then add_item(RESIST, signs.resist_weapon, nil) end
end

-- A piece at x; gives its right end.
local function put(kind, what, w, x, color)
    n_pieces = n_pieces + 1
    local p = pieces[n_pieces] or {}
    pieces[n_pieces] = p
    p.kind, p.what, p.x, p.color = kind, what, x, color
    return x + w
end

local function lay_place(x, level)
    local text = level.word and PLACE.text or PLACE.times
    x = put("diamond", nil, 2 * PLACE.r, x, TEXT_INK)
    return put("text", text, width(text), x + DIAMOND_GAP * F.k, TEXT_INK)
end

-- The signs of one colour after x, as `level` has them; `last`: the sign of the other colour before them, nil when
-- there is none. Gives where they end and the last sign laid out.
local function lay_kind(list, x, level, color, last)
    local k, before = F.k, nil
    for i = 1, list.n do
        local it = list[i]
        if it.nth and it.nth <= level.most or not it.nth and level.weapons then
            if n_pieces == 0 then
                if it.picture then x = x - SIGN_EDGE * k end
            elseif before == nil then
                x = x + (last and last.picture and it.picture and COLOR_GAP or GROUP_GAP) * k
            elseif before.picture ~= it.picture then
                x = x + MIXED_GAP * k
            elseif not it.picture then
                x = put("text", SEP, width(SEP), x, color)
            end
            x = put(it.picture and "icon" or "text", it.what, it.w, x, color)
            before = it
        end
    end
    return x, before or last
end

-- Lays out what `level` has; gives where it ends.
local function lay(level)
    n_pieces = 0
    local x, last = F.x0, nil
    if PLACE.there then x = lay_place(x, level) end
    if level.weak then x, last = lay_kind(WEAK, x, level, WEAK_INK, nil) end
    if level.resist then x = lay_kind(RESIST, x, level, RESIST_INK, last) end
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

-- The status before its gauge, right of `from`: its sign or its word, nothing when neither the sign nor a letter of the
-- word fits.
local function lay_status(status, from)
    local S, right = STATUS, F.gauge_x - STATUS_GAP * F.k
    local w
    S.kind = has_sign(status.name) and "icon" or "text"
    if S.kind == "icon" then
        S.what, w = status.name, F.sign
        if w > right - from + SIGN_EDGE * F.k then S.what = nil end
    else
        S.what = fit(BuildupBars.label(status), right - from)
        w = S.what and width(S.what)
    end
    S.x = S.what and right - w
end

-- Lays the row out, the first level that ends where it has to, whether there is a status now or not, and the status in
-- what is left.
local function lay_out(status)
    local gap = GROUP_GAP * F.k
    local limit = F.x1
    if F.keep then limit = F.gauge_x - STATUS_GAP * F.k - F.keep - gap end
    local ends
    for _, level in ipairs(LEVELS) do
        ends = lay(level)
        if ends <= limit then break end
    end
    if ends > limit then n_pieces = 0 end
    if status then lay_status(status, n_pieces > 0 and ends + gap or F.x0) end
end

local function draw_piece(kind, what, x, color)
    if kind == "icon" then
        F.bg:icon(what, x, F.middle - F.sign / 2, F.sign, color)
    elseif kind == "diamond" then
        SceneText.diamond(F.bg, x + PLACE.r, F.middle, PLACE.r, color)
    else
        SceneText.draw(F.bg, x, F.middle - SceneText.MIDDLE * F.px, what, color, F.px)
    end
end

local function draw_status(status)
    local S, color, h = STATUS, BuildupBars.color_of(status.name), GAUGE_H * F.k
    if S.what then draw_piece(S.kind, S.what, S.x, Kit.mix(color, 0xFFFFFFFF, LIFT)) end
    F.bg:gauge(F.gauge_x, F.middle - h / 2, F.gauge_w, h, status.share, color)
end

-- How large everything is, × its size in units.
local function size_of(settings)
    local size = settings.values.enemy_plate_size
    return finite(size) and size or 1
end

-- The middle of the row on the screen, and how high a sign in it is.
local function middle_of(bar, dw, dh, size)
    local unit = dh / GUI_H
    local _, middle = EnemyBars.boss_left(bar, dw, dh)
    local sign = SIGN * unit * size
    return middle + (BuildupBars.MARKS_BELOW + TOP_GAP) * unit + sign / 2, sign
end

-- The frame's measures: k the px of a size, x0 and x1 the row's ends, middle its height on the screen, gauge_x and
-- gauge_w the status's gauge, keep the room kept for the status's sign or word (nil: none is ever shown). Whether there
-- is any room between the ends.
local function measure(bar, dw, dh, size, status_on)
    local unit = dh / GUI_H
    F.bg, F.k, F.px = imgui.get_background_draw_list(), unit * size, SceneText.hud_px(TEXT * unit * size)
    F.middle, F.sign = middle_of(bar, dw, dh, size)
    F.x0, F.x1 = EnemyBars.boss_left(bar, dw, dh) + END * unit, EnemyBars.boss_anchor(bar, dw, dh) - END * unit
    F.gauge_w = math.min(GAUGE_W * F.k, (F.x1 - F.x0) * GAUGE_SHARE)
    F.gauge_x = F.x1 - F.gauge_w
    F.keep = status_on and F.sign or nil
    return F.x1 > F.x0
end

local function empty(signs)
    return signs.place == nil and signs.weak_weapon == nil and signs.resist_weapon == nil and signs.status == nil
        and #signs.weak == 0 and #signs.resist == 0
end

local function draw_row(signs, bar, settings)
    if type(signs) ~= "table" or type(bar) ~= "table" or empty(signs) then return end
    local dw, dh = Gfx.display()
    if not dw then return end
    if not measure(bar, dw, dh, size_of(settings), settings.values.signs_status == "one") then return end
    take(signs)
    lay_out(signs.status)
    for i = 1, n_pieces do
        local p = pieces[i]
        draw_piece(p.kind, p.what, p.x, p.color)
    end
    if signs.status then draw_status(signs.status) end
end

function BossSigns.bottom(bar, settings)
    local dw, dh = Gfx.display()
    if not dw then return nil end
    local middle, sign = middle_of(bar, dw, dh, size_of(settings))
    return middle + sign / 2
end

function BossSigns.draw(signs, bar, settings)
    local ok, err = pcall(draw_row, signs, bar, settings)
    F.bg = nil -- the list is this frame's
    return not ok and tostring(err) or nil
end

return BossSigns
