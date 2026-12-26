-- The damage numbers (their model: damage_numbers.lua) on the background draw list, each anchored to its hit's point in
-- the world: projected anew every frame (draw.world_to_screen), and not drawn while that point is off the display. A
-- number stands on its point for LIFE s in the game's own font, with nothing behind it, and fades out over the last
-- FADE s. One that would overlap a number drawn before it (an older one) moves to the first free one of SPOTS around
-- the point, else stays; that offset, in screen px from the point, is kept for its life. The setting
-- `damage_numbers_style` is how it says who dealt it:
--   "rise"    the number in the attacker's colour, lifted to read over the scene (ink)
--   "plates"  a white number over a line of that colour
-- A weak-point number has a white sword before it. A crit is CRIT × bigger, with two crossed swords in gold before it,
-- and pops from POP × its size to its size over POP_S s. One that is both has both marks, the white one first. A mark
-- the game cannot draw is a small diamond of its colour. A DoT tick is DOT × smaller. The number, its marks and its
-- line are more opaque than the other texts over the scene, SceneText.HIT_OPACITY, × the fade.
-- Sizes in px are × `damage_numbers_size` × Gfx.factor(); the colours are the meter's (Kit.actor_color). It keeps
-- on each number what it worked out for it: its colour, its text, its offset. No game access but the projection, no
-- texts of its own (the number from i18n).
--
--   DamageNumbersUI.draw(list, settings, t) -> err, where   prunes the list to LIFE, then draws it, oldest first (the
--     newest on top). Nothing for an empty list. Never raises. err = nil or the message of the error caught: the
--     drawing's, which ends the frame's numbers, else the first projection's (one that raises costs its number this
--     frame, the others are drawn). where = "projection" when nothing but projections raised: the drawing is sound;
--     else nil
--   DamageNumbersUI.LIFE   s;  .alpha(age) -> 0..1;  .pop(age) -> factor
--   DamageNumbersUI.place(box, taken, gap) -> dx, dy   box = { x0, y0, x1, y1 }, taken = { box... } (taken.n of them
--     when set): (0, 0) when box overlaps none of them, else the first offset of SPOTS (in box widths and heights,
--     plus gap) where it overlaps none, else (0, 0)
--   DamageNumbersUI.GOLD   the ImU32 of a crit's swords
--   DamageNumbersUI.ink(n) -> ImU32   the attacker's colour as the number n has it, kept on n
local i18n = require("DD2DamageMeter/i18n")
local Kit = require("DD2DamageMeter/ui/kit")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Skin = require("DD2DamageMeter/native/skin")
local imgui, draw = Gfx.imgui, Gfx.draw

local DamageNumbersUI = {}

local FONT, LIFE = 18, 1.5                        -- px, s
local PAD_X, PAD_Y = 5, 2                         -- px × the number's size factor around it, that no other gets
local GAP = 2                                     -- px between a moved number's box and the one it moved from
local FADE = 0.4                                  -- s: the end of a life, fading out
local CRIT, DOT = 1.4, 0.8                        -- size factors
local POP, POP_S = 1.35, 0.25
local GOLD = 0xFF4CB8E6                           -- ImU32, 0xAABBGGRR
local SHOWN = 0.5                                 -- the least amount i18n.num does not show as 0
-- How bright a party member's colour is made (its largest channel), and how far it goes from there towards white; × the
-- size asked: from a mark to what is after it, the line's top under the text's, its height, and how far it reaches past
-- the marks and the text at both ends (LINE_OUT). That is about 0.12 past what is seen: a digit has some 0.06 of room at
-- its sides, and of the white sword only the end of its hilt is so far to the left. Before a mark that is seen from its
-- very left edge on the line itself goes so far (FULL_OUT).
local BRIGHT, LIFT = 0.94, 0.16
local MARK_GAP = 0.165
local LINE_TOP, LINE_H, LINE_OUT, FULL_OUT = 0.951, 0.158, 0.06, 0.12
-- Where a number goes when it would overlap: up one box height, down, left, right, the diagonals, two up, two down.
local SPOTS = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -2 },
    { 0, 2 } }

DamageNumbersUI.GOLD, DamageNumbersUI.LIFE = GOLD, LIFE

-- The marks a number can have, from the left: what of it says so (of), the lists' name of the game's sign (name), how
-- high what is seen of that is, × the size asked (high), the colour, whether it is seen from its very left edge on
-- (full; measured on a picture of the game). The diamond that stands in for a mark is.
local MARKS = {
    { of = "weak", name = "sword", high = 1.25, color = SceneText.HUD.text },
    { of = "crit", name = "swords", high = 0.95, color = GOLD, full = true },
}

local taken = { n = 0 } -- the boxes of the numbers drawn this frame (reused)

local function round(v)
    return math.floor(v + 0.5)
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

function DamageNumbersUI.alpha(age)
    if age >= LIFE then return 0 end
    return math.min(1, (LIFE - age) / FADE)
end

function DamageNumbersUI.pop(age)
    local p = math.max(0, age) / POP_S
    if p >= 1 then return 1 end
    return 1 + (POP - 1) * (1 - p) ^ 2
end

local function overlaps(a, x0, y0, x1, y1)
    return a[1] < x1 and x0 < a[3] and a[2] < y1 and y0 < a[4]
end

local function free(box, dx, dy, list)
    local x0, y0, x1, y1 = box[1] + dx, box[2] + dy, box[3] + dx, box[4] + dy
    for i = 1, list.n or #list do
        if overlaps(list[i], x0, y0, x1, y1) then return false end
    end
    return true
end

function DamageNumbersUI.place(box, list, gap)
    if free(box, 0, 0, list) then return 0, 0 end
    local w, h = box[3] - box[1] + gap, box[4] - box[2] + gap
    for _, s in ipairs(SPOTS) do
        local dx, dy = s[1] * w, s[2] * h
        if free(box, dx, dy, list) then return dx, dy end
    end
    return 0, 0
end

function DamageNumbersUI.ink(n)
    if n.ink == nil then
        local color = Kit.actor_color(n.kind, n.job, n.shade)
        if n.kind == "player" or n.kind == "pawn" then
            -- by the vocation's own colour, so that a darker shade of it stays the darker one
            local own = Kit.actor_color(n.kind, n.job, 1)
            local top = math.max(1, own & 0xFF, (own >> 8) & 0xFF, (own >> 16) & 0xFF)
            local bright = color & 0xFF000000
            for shift = 0, 16, 8 do
                local v = ((color >> shift) & 0xFF) * BRIGHT * 255 / top
                bright = bright | (math.min(255, math.floor(v + 0.5)) << shift)
            end
            color = bright
        end
        n.ink = Kit.tint(color, LIFT)
    end
    return n.ink
end

-- Its text, made again only when its amount changed.
local function text_of(n)
    if n.text_amount ~= n.amount then n.text, n.text_amount = i18n.num(n.amount), n.amount end
    return n.text
end

local P, Q = { 0, 0 }, { 0, 0 } -- positions handed to the draw list (the binding copies)

local function rect(dl, x0, y0, x1, y1, color)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    dl:add_rect_filled(P, Q, color)
end

local function size_factor(n)
    if n.crit then return CRIT end
    if n.dot then return DOT end
    return 1
end

local function seen(color) return SceneText.seen(color, SceneText.HIT_OPACITY) end

-- For a number at the font size px, how wide each of its marks is (nil: it has it not) and how high, and whether it is
-- a diamond: `row`, filled anew for each. -> what they take before the number, how high the highest is, × px, and how
-- far a line under it all reaches past its left, × px
local row = { {}, {} }

local function marks_room(dl, n, px)
    local lead, highest, out = 0, 0, LINE_OUT
    for i, mark in ipairs(MARKS) do
        local it = row[i]
        it.w = nil
        if n[mark.of] then
            it.h = mark.high * px
            it.w = dl:mark(mark.name, 0, 0, it.h, 0) -- of no colour: only asked for
            it.plain = it.w == nil
            if it.plain then it.w, it.h = 2 * SceneText.diamond_r(px), 2 * SceneText.diamond_r(px) end
            if lead == 0 and (it.plain or mark.full) then out = FULL_OUT end
            lead, highest = lead + it.w + MARK_GAP * px, math.max(highest, it.plain and 0 or mark.high)
        end
    end
    return lead, highest, out
end

-- Draws them from x on, `middle` the middle of each.
local function draw_marks(dl, x, middle, px, alpha)
    for i, mark in ipairs(MARKS) do
        local it = row[i]
        if it.w then
            local color = SceneText.faded(seen(mark.color), alpha)
            if it.plain then
                SceneText.diamond(dl, x + it.w / 2, middle, it.w / 2, color)
            else
                dl:mark(mark.name, x, middle - it.h / 2, it.h, color)
            end
            x = x + it.w + MARK_GAP * px
        end
    end
end

-- Where the box of a number goes, w × h about (x, y): beside the boxes drawn before it (place), and there
-- for the number's life. Its left top.
local function stand(n, x, y, w, h, unit)
    local x0, y0 = round(x - w / 2), round(y - h / 2)
    local i = taken.n + 1
    local box = taken[i] or {}
    taken[i] = box
    box[1], box[2], box[3], box[4] = x0, y0, x0 + w, y0 + h
    if n.ox == nil then n.ox, n.oy = DamageNumbersUI.place(box, taken, round(GAP * unit)) end
    x0, y0 = x0 + n.ox, y0 + n.oy
    box[1], box[2], box[3], box[4] = x0, y0, x0 + w, y0 + h
    taken.n = i
    return x0, y0
end

-- One number. Its box has room for the line and the marks, and is as large as it comes to rest at: one that pops does
-- it about its middle.
local function draw_one(dl, n, x, y, t, unit, by_line)
    local alpha = DamageNumbersUI.alpha(math.max(0, t - n.t))
    if alpha <= 0 then return end
    local f = unit * size_factor(n)
    local rest = FONT * f
    local k = n.crit and DamageNumbersUI.pop(t - (n.crit_t or n.t)) or 1
    local px, text = rest * k, text_of(n)
    local lead, highest, out = marks_room(dl, n, px)
    local w = lead + SceneText.size(text, px, nil, rest)
    local bw, bh = round(w / k + 2 * PAD_X * f), round(rest + 2 * PAD_Y * f)
    -- the marks are level with the digits' middle, which is not quite the text's, and have their dark edge above them;
    -- a pixel for the rounding
    if highest > 0 then
        local edge = Skin.mark_edge(highest * rest)
        bh = math.max(bh, math.ceil((highest + 1 - 2 * SceneText.MIDDLE) * rest) + 2 * edge + 1)
    end
    local x0, y0 = stand(n, x, y, bw, bh, unit)
    x0, y0 = round(x0 + (bw - w) / 2), round(y0 + (bh - px) / 2)
    local ink, white = DamageNumbersUI.ink(n), SceneText.HUD.text
    if by_line then
        local top = round(y0 + LINE_TOP * px)
        rect(dl, round(x0 - out * px), top, round(x0 + w + LINE_OUT * px), top + math.max(1, round(LINE_H * px)),
            SceneText.faded(seen(ink), alpha))
    end
    draw_marks(dl, x0, y0 + SceneText.MIDDLE * px, px, alpha)
    dl:text(x0 + round(lead), y0, seen(by_line and white or ink), text, px, "scene", alpha, rest)
end

local function project(point)
    local s = draw.world_to_screen(point)
    if s == nil then return nil end
    return s.x, s.y
end

local function draw_all(list, settings, t)
    local v = settings.values
    list:prune(t, LIFE)
    local dw, dh = Gfx.display()
    if #list.items == 0 or not dw then return nil end
    local dl, unit = imgui.get_background_draw_list(), Gfx.factor() * v.damage_numbers_size
    taken.n = 0
    local first_err
    for _, n in ipairs(list.items) do
        local fine, x, y = true, nil, nil
        -- an amount i18n.num shows as 0 waits for a hit to join it
        if n.amount >= SHOWN then fine, x, y = pcall(project, n.point) end
        if not fine then
            first_err = first_err or tostring(x)
        elseif finite(x) and finite(y) and x >= 0 and x <= dw and y >= 0 and y <= dh then
            draw_one(dl, n, x, y, t, unit, v.damage_numbers_style == "plates")
        end
    end
    return first_err
end

function DamageNumbersUI.draw(list, settings, t)
    local ok, err = pcall(draw_all, list, settings, t)
    if not ok then return tostring(err), nil end
    -- the errors draw_all returns are the projections'
    return err, err and "projection" or nil
end

return DamageNumbersUI
