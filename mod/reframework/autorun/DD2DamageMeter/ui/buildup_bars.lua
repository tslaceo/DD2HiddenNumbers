-- The status buildup bars under the game's boss bar (their reader: game/buildup.lua): the boss's poise, a row for a
-- stagger and one for a knock-down, then a row for each status building on it or in effect, each as wide as the boss
-- bar, TOP_GAP px under the segment marks the game draws under the bar (MARKS_BELOW), or UNDER_ROW px under the row of
-- signs where there is one (ui/boss_signs.lua): the row's word on the left in the warm white of the pawns' speech,
-- FONT_SIZE px high; its numbers on the right, a little smaller, in the dimmer white, their digits staying where they
-- are while they change ("1 800 / 5 000 · ≈ 7 ударов"; a status in effect: "ещё 12 с"; after either, the resistance
-- earlier triggers raised: " · устойчивость 20%"), all of it as opaque as every text over the scene (SceneText.seen);
-- and under them the bar the game has by a pawn's name, BAR_PX px high, in the row's colour, filled value / threshold,
-- or for a status in effect, full when it is set off and drained to empty over its duration, every frame. All px are ×
-- `enemy_plate_size` × Gfx.factor(). On the background draw list (under every window). Everything stays between the
-- boss bar's two ends, so it never covers the boss's HP numbers right of the bar: a text too long is cut (the hits go
-- first, then the resistance, then the numbers are cut with "…"; the word gets what the numbers leave, WORD_GAP px
-- away, no more than at 100 %, and goes when no letter of it fits). No game access; the texts from i18n.
--
-- An active row is Buildup.read's row of a status in effect: active = true and a remain (s) above 0, with its
-- duration (s, may be nil) and at (the read's t); any other row is a building one.
--
--   BuildupBars.label(row) -> text   a poise row's word (buildup_lean «Пошатнуть», buildup_blown «Сбить с ног», by its
--     id); a status's: status_<name>, else the enum name itself, else the id; an unclear status's word with " ?"
--     after it (Journal.mark_unclear: "Ослепление ?")
--   BuildupBars.left(row, t) -> s   an active row's seconds left at t: max(0, remain - (t - at)), so that it drains
--     between the reads; remain as read without a t, without an at, or with t before at
--   BuildupBars.numbers(row, t, no_hits, no_resist) -> text   an active row's "ещё N с" (buildup_left; N the seconds
--     left at t, whole and rounded up, so "ещё 1 с" lasts until the end); a building row's "value / max · ≈ N
--     ударов" (buildup_hits, its plural form by I18n.tn), the hits only with a threshold and a hits count and not
--     `no_hits`, "value / max" without hits, "value" alone without a threshold. Then, on either and not
--     `no_resist`, " · устойчивость 20%" (buildup_resist, round(resistance × 100)) when its immunity is 1 or more
--     and its resistance above 0
--   BuildupBars.color_of(name) -> ImU32   a status's colour by its name, a poise row's by its id ("lean", "blown")
--     (RGB below), B0B0B0 for any other
--   BuildupBars.draw(bar, rows, settings, t, row_ends) -> err
--     bar = the boss bar as game/gauges.lua gives it ({ x, y, width }, its ends by EnemyBars.boss_left and
--     EnemyBars.boss_anchor; where the game has the bar when they cannot be read); rows = Buildup.read's answer, the
--     poise rows first: one row each, in the order given, for at most MAX_ROWS of those that are active or have a value
--     above 0 (an entry that is not such a row is skipped); t = the frame's time (s, the clock Buildup.read had);
--     row_ends = where the row of signs above ends (BossSigns.bottom's px), nil without one. The fill is, of the bar's
--     width and at most all of it, an active row's BuildupBars.left(row, t) / duration (all of it without a duration,
--     none at 0), a building row's value / max (none without a threshold). Nothing without a bar or such a row. Never
--     raises, whatever it is given: err = nil or the message of the error caught
--   BuildupBars.MARKS_BELOW   the constant below
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local GAUGE = require("DD2DamageMeter/native/skin").GAUGE
local imgui = Gfx.imgui

local BuildupBars = {}

local GUI_H = 1080         -- the bars' GUI space's height: a GUI unit is dh / GUI_H px
-- The boss bar's HP-segment marks: the diamonds the game draws just under the bar. On a Fimbul screenshot
-- they reached about 22 px under the bar's middle, from 14 px; the rows start below MARKS_BELOW units under the
-- bar's middle, × H / 1080 like BOSS_MIDDLE (ui/enemy_bars.lua). A boss with no marks gets that gap anyway.
local MARKS_BELOW = 18
local FONT_SIZE = 14       -- px, a row's word
local NUMBERS = 0.92       -- the numbers' size against the word's
local TOP_GAP = 16.5       -- px between the segment marks and the first row's text
local UNDER_ROW = 8        -- px between the row of signs and that text: with the signs' empty edge about a ROW_GAP
local TEXT_GAP = 5.4       -- px between a row's text and its bar
local BAR_PX = 3.5         -- px, a row's bar
local ROW_GAP = 11.6       -- px between a row's bar and the next row's text
local WORD_GAP = 12        -- px at least between the status word and the numbers
local MAX_ROWS = 6         -- rows drawn: the statuses building at once past these are left out
BuildupBars.MARKS_BELOW = MARKS_BELOW

-- ImU32 colours are 0xAABBGGRR; `abgr` takes the usual 0xRRGGBB.
local function abgr(rgb)
    local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return 0xFF000000 | (b << 16) | (g << 8) | r
end

-- Each status's colour, by its StatusConditionEnum name; any other OTHER_RGB.
local RGB = {
    Poison = 0x8FD16A, VirulentPoison = 0x8FD16A,
    FireSpread = 0xF0A050, OilSpread = 0xF0A050,
    Frostbite = 0x8EC8F0, Freeze = 0x8EC8F0,
    Faint = 0xD8D070,
    Sleep = 0xB79CE8,
    Electric = 0xE8E070, WetElectric = 0xE8E070,
    Wet = 0x6FA8DC,
    Oil = 0x9A8060,
    -- the poise rows, by their ids
    lean = 0xD8D8D8,
    blown = 0xE07B6A,
}
local POISE_WORD = { lean = "buildup_lean", blown = "buildup_blown" }
local OTHER_RGB = 0xB0B0B0

local SEP = " · "
local ELLIPSIS = "…"

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

function BuildupBars.color_of(name)
    return abgr(RGB[name] or OTHER_RGB)
end

function BuildupBars.label(row)
    if POISE_WORD[row.id] then return i18n.t(POISE_WORD[row.id]) end
    local name = row.name
    if type(name) == "string" and name ~= "" then
        local key = "status_" .. name
        local word = i18n.t(key)
        if word == key then word = name end -- i18n gives the key back for a text it does not have
        return Journal.mark_unclear(name, word)
    end
    return tostring(row.id or "?")
end

-- An active row (Buildup.read's: a status in effect) with its time left as read.
local function timed(row)
    return row.active == true and finite(row.remain) and row.remain > 0
end

-- A row that raised its resistance: a level of 1 or more and a rate above 0.
local function resisted(row)
    return finite(row.immunity) and row.immunity >= 1 and finite(row.resistance) and row.resistance > 0
end

function BuildupBars.left(row, t)
    if finite(t) and finite(row.at) and t >= row.at then return math.max(0, row.remain - (t - row.at)) end
    return row.remain
end

function BuildupBars.numbers(row, t, no_hits, no_resist)
    local text
    if timed(row) then
        text = i18n.t("buildup_left", i18n.num(math.ceil(BuildupBars.left(row, t))))
    else
        text = i18n.num(row.value)
        if finite(row.max) then
            text = text .. " / " .. i18n.num(row.max)
            if not no_hits and finite(row.hits) then text = text .. SEP .. i18n.tn("buildup_hits", row.hits) end
        end
    end
    if not no_resist and resisted(row) then
        text = text .. SEP .. i18n.t("buildup_resist", i18n.num(row.resistance * 100))
    end
    return text
end

-- The share (0..1) of the bar's width a row fills: an active row's time left of its duration (all of it without a
-- duration), a building row's value of its threshold (none without one).
local function share(row, t)
    if timed(row) then
        if not (finite(row.duration) and row.duration > 0) then return 1 end
        return math.min(1, BuildupBars.left(row, t) / row.duration)
    end
    if finite(row.max) and row.max > 0 then return math.min(1, row.value / row.max) end
    return 0
end

-- `s` cut to at most max_w px, measured by `size` (SceneText.size or number_size), with ELLIPSIS after it (the ELLIPSIS
-- alone when nothing more fits).
local function cut(s, max_w, px, size)
    local n = utf8.len(s)
    if not n then return s end
    local function at(keep) return s:sub(1, utf8.offset(s, keep + 1) - 1) .. ELLIPSIS end
    local lo, hi = 0, n - 1
    while lo < hi do
        local mid = (lo + hi + 1) // 2
        if size(at(mid), px) <= max_w then lo = mid else hi = mid - 1 end
    end
    return at(lo)
end

-- The row's numbers at t within `room` px: whole, else without the hits, else without the resistance too, else cut.
local function fit_numbers(row, room, px, t)
    local text, size = BuildupBars.numbers(row, t), SceneText.number_size
    if size(text, px) > room then text = BuildupBars.numbers(row, t, true) end
    if size(text, px) > room then text = BuildupBars.numbers(row, t, true, true) end
    if size(text, px) > room then text = cut(text, room, px, size) end
    return text
end

-- The status word within `room` px, cut when it is longer; nil when not one letter of it fits.
local function fit_word(word, room, px)
    if SceneText.size(word, px) <= room then return word end
    word = cut(word, room, px, SceneText.size)
    if word == ELLIPSIS or SceneText.size(word, px) > room then return nil end
    return word
end

-- The rows from x0 to x1, the first one's text at y; every px is × scale; gap: what WORD_GAP is in px.
local function rows_at(list, x0, x1, y, scale, gap, t)
    local bg, px = imgui.get_background_draw_list(), SceneText.hud_px(FONT_SIZE * scale)
    local white, dim = SceneText.HUD.text, SceneText.seen(SceneText.HUD.dim)
    local w, h, small = math.max(0, x1 - x0), BAR_PX * scale, px * NUMBERS
    -- how high the bar's dark base is, a little more than h, and no less than the bar can be
    local base = GAUGE.base.h * math.max(GAUGE.MIN_U, h / GAUGE.HEIGHT)
    for _, r in ipairs(list) do
        -- measured at their own size: small letters are a little wider for it than large ones
        local numbers = fit_numbers(r, w, small, t)
        local nw = SceneText.number_size(numbers, small)
        local word = fit_word(BuildupBars.label(r), w - nw - gap, px)
        if word then SceneText.draw(bg, x0, y, word, white, px) end
        bg:number(x1 - nw, y + SceneText.on_line(px, small), dim, numbers, small, "scene")
        y = y + px + TEXT_GAP * scale
        bg:gauge(x0, y + (base - h) / 2, w, h, share(r, t), BuildupBars.color_of(r.name or r.id))
        y = y + base + ROW_GAP * scale
    end
end

local function draw_rows(bar, rows, settings, t, row_ends)
    if type(bar) ~= "table" or type(rows) ~= "table" then return end
    local list = {}
    for _, r in ipairs(rows) do
        if #list >= MAX_ROWS then break end
        if type(r) == "table" and (timed(r) or finite(r.value) and r.value > 0) then list[#list + 1] = r end
    end
    local dw, dh = Gfx.display()
    if #list == 0 or not dw then return end
    local usual = Gfx.factor()
    local scale = usual * settings.values.enemy_plate_size
    local left, middle = EnemyBars.boss_left(bar, dw, dh)
    local right = EnemyBars.boss_anchor(bar, dw, dh)
    local top = row_ends and row_ends + UNDER_ROW * scale or middle + MARKS_BELOW * dh / GUI_H + TOP_GAP * scale
    rows_at(list, math.ceil(left), math.floor(right), round(top), scale, WORD_GAP * math.min(scale, usual), t)
end

function BuildupBars.draw(bar, rows, settings, t, row_ends)
    local ok, err = pcall(draw_rows, bar, rows, settings, t, row_ends)
    return not ok and tostring(err) or nil
end

return BuildupBars
