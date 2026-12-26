-- The canvas: takes down what a frame draws and shows it with elements of the game's GUI. The ui files draw on its two
-- lists (canvas.window, canvas.back) as on imgui's draw lists; the calls only fill records. Later, where the GUI may be
-- written, canvas:apply(host) compares the records with what the elements show and writes the differences. Pure Lua:
-- every element is made and written through the host (native/host.lua; the tests hand over a fake).
--
-- Elements are kept in pools by the kind of command: the n-th command of a kind on a list takes the list's n-th
-- element. The elements left over are hidden, never destroyed, and serve the other list when it has too few (the
-- priority alone decides what lies over what), so that there are never more of a kind than the fullest frame had on
-- both. What was written last is kept on the element, and a setter runs only for what differs. The order of drawing is
-- the order of the calls, the whole background list under the window list.
--
--   Canvas.new({ px, width, stretch, epoch, button }) -> canvas    px() -> the current font size; width(s) -> the width
--                          of `s` in font sizes; stretch(raster) -> how many times as wide it is with glyphs made at
--                          that size (Skin.raster); epoch() grows when a width asked before may be wrong; button(tag)
--                          -> the text of a gamepad button's sign (nil: "<ICON tag>")
--   canvas.window, canvas.back             the lists; list.native is true
--   canvas:text_width(s, px, style, rest, narrow) -> number    the width of a text asked so of list:text
--   canvas:number_width(s, px, style, rest) -> number  the same of list:number (to within half a pixel)
--   canvas:begin(h)        a frame begins on a display `h` px high: the lists are empty
--   canvas:fade(k)         everything drawn from now on, on both lists, until the next fade(k) or begin is `k` (0..1)
--                          of itself
--   canvas:publish()       the frame is whole: it is the one apply shows from now on. What is drawn after it, until the
--                          next begin, is not shown
--   canvas:has_frame()     whether there is one
--   canvas:apply(host) -> whole     shows it. At most MAKE_A_TICK elements are made a call: a frame that needs more is
--                          completed by the next calls (whole: false until then). A frame shown whole costs nothing.
--                          What the host has no room for, or a list no priorities (MOST), is left out, and the host
--                          is told (host:full)
--   canvas:tied() -> boolean   whether the frame handed over last has a number with a `tie` (list:number)
--   canvas:follow(host, place)   moves those numbers, after apply: place(tie) -> x, y gives where list:number would be
--                          asked for it now, nothing: it stays where it is. Only its place is written
--   canvas:forget()        the elements are gone: the next apply makes them anew
--
-- The lists' calls. Colours are ImU32 (0xAABBGGRR), places and sizes screen pixels, points { x, y } tables whose
-- numbers are taken at once; alpha (0..1, nil: 1) fades the whole piece. Nothing is cut at a window's edge.
--   As ImDrawList's: add_text(p, color, s) in style "menu", add_rect_filled(p, q, color) and add_rect(p, q, color,
--   rounding, flags, thickness) with square corners, add_rect_filled_multi_color(p, q, ul, ur, br, bl) (left to right
--   or top to bottom), add_quad_filled(a, b, c, d, color) and add_quad(..., thickness) for diamonds (a square on its
--   corner), add_line(p, q, color, thickness).
--   Only here:
--     text(x, y, color, s, px, style, alpha, rest, narrow)    style "scene" | "menu" (default); px: default the current
--                                               size; rest: the size a text whose size is animated comes to rest at
--                                               (default px); narrow: how much of their width its letters have, their
--                                               height stays (0..1, default 1)
--     number(x, y, color, s, px, style, alpha, tie)   a text whose digits do not move when others change: each is in
--                                               the middle of a cell as wide as the widest digit. It is one text (one a
--                                               digit would lay each one's shade over its neighbours): what a digit
--                                               lacks is spaces made small by the game's tag <SIZE n>. tie: whatever
--                                               canvas:follow is to know it by (nil: it stays where it is drawn)
--     key(tag, cx, cy, px, alpha)               the game's sign of a key (tag "F7", "PAGE_U": game/key_signs.lua) or
--                                               of a gamepad's button (a whole tag, one of Skin.PAD: "R_D"), its
--                                               middle at cx, cy, as large as words of the size px
--     back(x0, y0, x1, y1, alpha, color)        the soft dark backing, its soft edge reaching a little outside; color:
--                                               nil: Skin.BACK's
--     leather(x0, y0, x1, y1, alpha)            the menus' leather over a soft dark edge
--     rule(x0, x1, y, h, alpha)                 the ornamental line, y: its middle
--     line(x0, x1, y, alpha)                    a thin bronze line, y: its top
--     seam(art, x0, y0, x1, y1, alpha)          a line between the rows of a block of the game's, its own (art:
--                                               "items_line" or "guild_line", Skin.DONORS), its middle to be seen from
--                                               the first point to the second, to the right or down; without the
--                                               game's look a plain strip of its colour
--     select(x0, y0, x1, y1, alpha)             the menus' light on what is selected
--     strip(x0, y0, x1, y1, alpha)              the same in dim grey, under the chosen row of a list
--     crest(job, x, y, size, alpha)             a vocation's shield; the "?" for no or an unknown one
--     badge(number, x, y, size, alpha) -> boolean       the badge of the pawns for an enemy (its number:
--                                               game/badges.lua); false: the sheet has no picture of it
--     gauge(x, y, w, h, share, color, alpha, bright)    the bar; h: the height of a plain bar here, whose middle it
--                                               keeps (Skin.GAUGE has how high its dark base is then). Any colour is
--                                               made as bright as the bar goes, × bright (0..1, nil: 1): the canvas
--                                               cannot tell a darker shade from a dark colour. Without the game's look
--                                               of its base or its colour a plain strip is in that place
--     icon(name, x, y, size, color, alpha) -> boolean    the sign of a damage type or a status; false: there is none.
--                                               An element's has a second colour of its own in its corner
--                                               (Skin.CORNER), where the game can do that
--     mark(name, x, y, h, color, alpha) -> w | nil    a mark before a damage number, "sword" or "swords" (Skin.MARKS):
--                                               what is seen of the sign, not its picture's empty edge, is `h` high
--                                               with its left top at x, y; w: how wide it is then. The pictures are of
--                                               a dull grey: a copy over each adds its light once more, so that it
--                                               comes out about as bright as `color`. A copy in black under it goes
--                                               Skin.mark_edge(h) farther to the left and up: a dark edge, as solid as
--                                               the mark. Of no colour it is only asked for. nil: the game cannot draw
--                                               it (now), or few elements are left and it has none yet: nothing is
--                                               drawn
--     dial(item, cx, cy, size, gone, alpha) -> boolean    the picture of an item (its number: the item's _IconNo) in a
--                                               square of `size` with its middle at cx, cy, grey clockwise from twelve
--                                               o'clock as far as `gone` (whole degrees, 0..360), the rest in its own
--                                               colours, both lighter than on their sheet; under it a soft dark disc as
--                                               large as the square (Skin.DIAL). false: the game cannot do that (now),
--                                               and nothing is drawn
--     ring(cx, cy, size, gone, alpha, dark) -> boolean    the game's ragged ring, `size` across what is seen of it, its
--                                               middle at cx, cy, faint clockwise from twelve o'clock as far as `gone`
--                                               (as above), the rest bright (Skin.RING); dark: what is drawn in it so
--                                               far, by the game too, goes dark as far. false: the game cannot do that
--                                               (now), or has no room for one more, and nothing is drawn
--   For the mod's full screen, with looks of the game's System screen and menus (Skin.DONORS, page); a unit is a
--   1080th of the display's height, or as large as the page was told last. Without the game's look a plain piece stands
--   in, but for the arrow:
--     picture(name, cx, cy, w, h, color, alpha, turn)     a picture of Skin.PICTURES with its middle at cx, cy, turned
--                                               by `turn` degrees (nil: 0)
--     screen_line(kind, x0, x1, y, alpha)       a line, y: its middle: "row" under a row of a list, "top" over its
--                                               first one, "track" along a slider
--     upright(x, y0, y1, alpha)                 the same down the side of a list, x: its middle
--     frieze(x0, y0, x1, y1, alpha) -> boolean  the patterned strip behind a heading, a "row" line along its upper and
--                                               its lower edge. false: the game's picture is not to be had, and nothing
--                                               is drawn
--     glow(x0, y0, x1, y1, alpha)               the light under the chosen row; alpha: its strength, all of it (it
--                                               breathes between 0.125 and 0.25 in the game: the caller does that)
--     plate(x0, y0, x1, y1, alpha)              the leather of a dialog, its sides melting away
--
-- Under both lists lies the page of that screen (native/page.lua), over them the cover; the header of the page, its
-- ornament and lines, is between the two: over what canvas.back has, the title. Both are told anew for each frame: one
-- that is told nothing (since the last canvas:publish) is without.
--   canvas:page(spec)      nil: no page; or { k = pixels a unit, x, y = the corner of the field of 1920 x 1080 units,
--                          w, h = the picture's size, sheets = { { x = its torn left edge, alpha } }, head = 0..1, the
--                          ornament and the lines of the header, foot = 0..1, the dark band behind the hints,
--                          hole = { x0, y0, x1, y1, right } where a still of the game's is seen through it, or nil;
--                          right: how far that goes (nil: x1), for a hole that is cut at x1; alpha }. The numbers are
--                          taken at once. The leather, the long lines of the header and the band reach the picture's
--                          edges, whatever its shape
--   canvas:cover(a)        black over everything drawn here, 0..1
--   canvas:has_page() -> boolean      whether what is shown next has anything of the full screen (below)
--   canvas:page_ready() -> boolean    whether all of the page and of what is drawn with it is there, or not to be had;
--                          while the cover is black also a stock of elements for its fullest page (Skin.PAGE.stock).
--                          Asked while no page is told, it has all that made ready, unseen: not to be asked for nothing
-- A frame with a page never comes by halves: the one before stays, with its page, until every element it needs is
-- made. Only the cover does not wait.
local Skin = require("DD2DamageMeter/native/skin")
local Write = require("DD2DamageMeter/native/write")
local Page = require("DD2DamageMeter/native/page")

local Canvas = {}
Canvas.__index = Canvas

local MAKE_A_TICK = 60
local MAKE_IN_THE_DARK = 240   -- the same while the cover is black: nobody sees how long the tick was (making an
                               -- element takes the game 0.1 to 0.3 ms)
local MARKS_LEAVE = 120        -- elements the host has to have left when a mark's are made: as many as all the damage
                               -- numbers there can be (40) need with a line and a plain diamond each
local STOCK_LEAVES = 400       -- elements the host has to have left for all the others when the stock is made
local DISPLAY_H = 1080         -- the height the skin's sizes are for, and the display's until it is known
local LAYERS = { "back", "window" }
-- The priorities. The game orders the elements of our screen by them modulo 8192: one above 8191 would lie under what
-- was drawn before it (a text under the window it is in). So both lists are below that, all of the background list's
-- under the window's; below them is the page, one priority of its own between them, above them the cover.
local FIRST = { back = Page.UNDER, window = Page.BETWEEN }
local LAST = { back = Page.BETWEEN - 1, window = Page.OVER - 1 }
local ORDER_GAP = 2            -- between two neighbours, so that one more in between seldom moves the rest
-- The most elements a list shows: so many have priorities of their own at that gap. More than the host makes in all.
local MOST = (LAST.back - FIRST.back) // ORDER_GAP
local MAX_NUMBERS = 1500       -- number texts kept (Canvas:padded)
local REGION_STEP = 64         -- a text's box grows in these steps, so that a new number seldom changes it

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local FONT_K, TEXT_TOP = Skin.FONT_K, Skin.TEXT_TOP
local G = Skin.GAUGE

local round, faded, share_of = Write.round, Write.faded, Write.share
local place, box, paint = Write.place, Write.box, Write.paint
local fade, see, order, pattern = Write.fade, Write.see, Write.order, Write.pattern

-- Taking down --------------------------------------------------------------------------------------

local List = {}
List.__index = List

-- The next record of the list, filled by the caller (reused from an earlier frame: every field its kind has is set).
local function add(list, kind)
    local buf = list.buf
    local n = buf.n + 1
    local c = buf[n]
    if c == nil then
        c = {}
        buf[n] = c
    end
    buf.n, c.kind = n, kind
    return c
end

local function add_box(list, kind, x, y, w, h, color)
    local c = add(list, kind)
    c.x, c.y, c.w, c.h, c.color = x, y, w, h, color
    return c
end

-- A rectangle from edge to edge, on whole pixels; one thinner than a pixel is a pixel thick.
local function rect(list, x0, y0, x1, y1, color)
    color = color & 0xFFFFFFFF
    if not (x1 > x0 and y1 > y0) or color >> 24 == 0 then return end
    local x, y = round(x0), round(y0)
    add_box(list, "rect", x, y, max(1, round(x1) - x), max(1, round(y1) - y), color)
end

local function xy(p)
    return p[1] or p.x, p[2] or p.y
end

-- Style -> the kind of a text of it, and of a number of it: an element whose tags are read never serves a text.
local TEXT_KIND = { scene = "text_scene", menu = "text_menu" }
local CELLS_KIND = { scene = "cells_scene", menu = "cells_menu" }

-- The element's place for a text asked for at x, y.
local function text_at(x, y, px)
    return round(x), round(y - px * TEXT_TOP)
end

-- The record of a text; nil when nothing of it would be seen.
local function add_message(list, kinds, x, y, color, s, px, style, alpha, rest, narrow)
    style = style or "menu"
    local kind, canvas = kinds[style], list.canvas
    if kind == nil then error("no text style " .. tostring(style), 3) end
    if type(s) ~= "string" then error("a text expected, got " .. tostring(s), 3) end
    color = faded(color, alpha)
    if s == "" or color >> 24 == 0 then return end
    px = px or canvas.px()
    rest = rest or px
    local size, resting = px * FONT_K, rest * FONT_K
    local tx, ty = text_at(x, y, px)
    local message, width = s, nil
    if kinds == CELLS_KIND then
        message, width = canvas:padded(s, size), canvas:number_width(s, px, style, rest)
    else
        width = canvas:text_width(s, px, style, rest, narrow)
    end
    local c = add(list, kind)
    c.x, c.y, c.color, c.s, c.size, c.across = tx, ty, color, message, size, size * (narrow or 1)
    c.w, c.h = ceil((width + 2 * px) / REGION_STEP) * REGION_STEP, ceil(1.6 * size)
    c.raster, c.shade, c.sign = Skin.raster(style, resting, canvas.h), Skin.shade(style, resting), nil
    return c
end

function List:text(...)
    add_message(self, TEXT_KIND, ...)
end

function List:number(x, y, color, s, px, style, alpha, tie)
    -- a "<" of its own could begin a tag: such a number is a text as any other
    local letter = type(s) == "string" and s:find("<", 1, true)
    local c = add_message(self, letter and TEXT_KIND or CELLS_KIND, x, y, color, s, px, style, alpha)
    if tie == nil or c == nil then return end
    local ties = self.canvas.taking.ties
    ties.n = ties.n + 1
    ties[ties.n] = c
    c.tie, c.px, c.el = tie, px or self.canvas.px(), nil
end

function List:key(tag, cx, cy, px, alpha)
    if type(tag) ~= "string" or not tag:find("^[%w_]+$") then error("no key's tag: " .. tostring(tag), 2) end
    local S, size = Skin.KEY, px * FONT_K
    local color = faded(S.color, alpha)
    if color >> 24 == 0 then return end
    local message = Skin.PAD[tag] and self.canvas.button(tag) or S.message:format(tag)
    local c = add(self, CELLS_KIND.menu)
    c.x, c.y, c.color, c.s = round(cx - S.x * size), round(cy - S.y * size), color, message
    c.size, c.across = size, size
    c.w, c.h = ceil(6 * size), ceil(1.6 * size)
    c.raster, c.shade, c.sign = Skin.raster("menu", size, self.canvas.h), Skin.shade("menu", size), true
end

function List:add_text(p, color, s)
    local x, y = xy(p)
    self:text(x, y, color, s, nil, "menu", nil)
end

function List:add_rect_filled(p, q, color)
    local x0, y0 = xy(p)
    local x1, y1 = xy(q)
    rect(self, x0, y0, x1, y1, color)
end

-- The outline inside the rectangle's edges.
function List:add_rect(p, q, color, _, _, thickness)
    local x0, y0 = xy(p)
    local x1, y1 = xy(q)
    local t = max(1, round(thickness or 1))
    x0, y0, x1, y1 = round(x0), round(y0), round(x1), round(y1)
    if x1 - x0 <= 2 * t or y1 - y0 <= 2 * t then return rect(self, x0, y0, x1, y1, color) end
    rect(self, x0, y0, x1, y0 + t, color)
    rect(self, x0, y1 - t, x1, y1, color)
    rect(self, x0, y0 + t, x0 + t, y1 - t, color)
    rect(self, x1 - t, y0 + t, x1, y1 - t, color)
end

function List:add_rect_filled_multi_color(p, q, ul, ur, br, bl)
    local x0, y0 = xy(p)
    local x1, y1 = xy(q)
    if not (x1 > x0 and y1 > y0) then return end
    if ul == ur and bl == br and ul == bl then return rect(self, x0, y0, x1, y1, ul) end
    local down = ul == ur and bl == br
    local x, y = round(x0), round(y0)
    local w, h = max(1, round(x1) - x), max(1, round(y1) - y)
    local c = add(self, down and "down" or "across")
    c.x, c.y, c.w, c.h, c.from, c.to = x, y, w, h, ul & 0xFFFFFFFF, (down and bl or ur) & 0xFFFFFFFF
end

-- A rectangle turned about its middle, by degrees.
local function turned(list, cx, cy, w, h, degrees, color)
    color = color & 0xFFFFFFFF
    if color >> 24 == 0 or not (w > 0 and h > 0) then return end
    round(cx + cy + w + h + degrees) -- raises when one of them is no finite number
    add_box(list, "turned", cx, cy, w, h, color).turn = degrees
end

-- The middle of a quadrilateral and how far it reaches across and down.
local function reach(a, b, c, d)
    local ax, ay = xy(a)
    local bx, by = xy(b)
    local cx, cy = xy(c)
    local dx, dy = xy(d)
    local x0, x1 = min(ax, bx, cx, dx), max(ax, bx, cx, dx)
    local y0, y1 = min(ay, by, cy, dy), max(ay, by, cy, dy)
    return (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
end

local HALF = math.sqrt(0.5) -- a diamond's side to its width

function List:add_quad_filled(a, b, c, d, color)
    local cx, cy, w, h = reach(a, b, c, d)
    local side = min(w, h) * HALF
    turned(self, cx, cy, side, side, 45, color)
end

-- A hollow diamond: the diamond with a smaller dark one over it.
function List:add_quad(a, b, c, d, color, thickness)
    local cx, cy, w, h = reach(a, b, c, d)
    local t = thickness or 1
    local side = min(w, h) * HALF
    turned(self, cx, cy, side + t, side + t, 45, color)
    turned(self, cx, cy, side - t, side - t, 45, faded(Skin.HOLLOW, (color >> 24 & 0xFF) / 255))
end

function List:add_line(p, q, color, thickness)
    local x0, y0 = xy(p)
    local x1, y1 = xy(q)
    local t = max(1, thickness or 1)
    if y0 == y1 then
        local y = round(y0 - t / 2)
        return rect(self, min(x0, x1), y, max(x0, x1), y + round(t), color)
    elseif x0 == x1 then
        local x = round(x0 - t / 2)
        return rect(self, x, min(y0, y1), x + round(t), max(y0, y1), color)
    end
    local dx, dy = x1 - x0, y1 - y0
    local degrees = math.deg(math.atan(dy, dx))
    turned(self, (x0 + x1) / 2, (y0 + y1) / 2, math.sqrt(dx * dx + dy * dy), t, degrees, color)
end

-- A picture of a sheet, `kind` its pool.
local function picture(list, kind, seq, pat, x, y, w, h, color)
    if color >> 24 == 0 or not (w > 0 and h > 0) then return end
    x, y, w, h = round(x), round(y), max(1, round(w)), max(1, round(h))
    local c = add_box(list, kind, x, y, w, h, color)
    c.seq, c.pat = seq, pat
end

-- A frame of nine pieces with the outer rectangle x0..y1 and corners `border` px wide.
local function nine(list, kind, x0, y0, x1, y1, border, color, alpha)
    local a = share_of(alpha)
    if a == 0 or not (x1 > x0 and y1 > y0) then return end
    local x, y = round(x0), round(y0)
    local w, h, b = round(x1) - x, round(y1) - y, max(1, round(border))
    if w <= 2 * b or h <= 2 * b then b = max(1, (min(w, h) - 1) // 2) end
    if w <= 2 * b or h <= 2 * b then return end
    local c = add_box(list, kind, x, y, w, h, color)
    c.border, c.alpha = b, a
end

local function at_1080(list, v)
    return v * list.canvas.h / DISPLAY_H
end

local WHITE = 0xFFFFFFFF

function List:back(x0, y0, x1, y1, alpha, color)
    local b = min(at_1080(self, Skin.BACK.border), (x1 - x0) / 3, (y1 - y0) / 3)
    nine(self, "soft", x0 - b / 2, y0 - b / 2, x1 + b / 2, y1 + b / 2, b, color or Skin.BACK.color, alpha)
end

function List:leather(x0, y0, x1, y1, alpha)
    local L = Skin.LEATHER
    local out = at_1080(self, L.edge)
    nine(self, "soft", x0 - out, y0 - out, x1 + out, y1 + out, at_1080(self, L.border), L.color, alpha)
    picture(self, "leather", 0, 0, x0, y0, x1 - x0, y1 - y0, faded(WHITE, alpha))
end

function List:rule(x0, x1, y, h, alpha)
    h = h or at_1080(self, Skin.RULE.h)
    picture(self, "line", 0, Skin.RULE.pattern, x0, y - h / 2, x1 - x0, h, faded(WHITE, alpha))
end

function List:line(x0, x1, y, alpha)
    local h = max(1, round(at_1080(self, Skin.LINE.h)))
    y = round(y)
    rect(self, x0, y, x1, y + h, faded(Skin.LINE.color, alpha))
end

local SEAMS = Skin.SEAM.seen

function List:seam(art, x0, y0, x1, y1, alpha)
    local S, share, down = Skin.SEAM, SEAMS[art], x0 == x1
    if share == nil then error("no line of the game's: " .. tostring(art), 2) end
    if down and y1 <= y0 or not down and x1 <= x0 then return end
    if self.canvas.lent[art] == false then
        local t = max(2, round(at_1080(self, S.strip)))
        local color = faded(S.color, alpha)
        if down then
            local x = round(x0 - t / 2)
            return rect(self, x, y0, x + t, y1, color)
        end
        local y = round(y0 - t / 2)
        return rect(self, x0, y, x1, y + t, color)
    end
    local color, length = faded(WHITE, alpha), down and y1 - y0 or x1 - x0
    round(x0 + y0 + length)               -- raises when one of them is no finite number
    if color >> 24 == 0 then return end
    add_box(self, art, x0, y0, length / share, at_1080(self, S.h), color).turn = down and 90 or 0
end

local function light(list, x0, y0, x1, y1, color, alpha)
    local border = min(at_1080(list, Skin.SELECT.border), (y1 - y0) / 3, (x1 - x0) / 3)
    nine(list, "select", x0, y0, x1, y1, border, color, alpha)
end

function List:select(x0, y0, x1, y1, alpha)
    light(self, x0, y0, x1, y1, WHITE, alpha)
end

function List:strip(x0, y0, x1, y1, alpha)
    light(self, x0, y0, x1, y1, Skin.STRIP.color, Skin.STRIP.alpha * share_of(alpha))
end

function List:crest(job, x, y, size, alpha)
    local C = Skin.CREST
    local n = math.tointeger(job)
    local pat = n ~= nil and n >= C.first and n <= C.last and n - C.first or C.unknown
    picture(self, "job", 0, pat, x, y, size, size, faded(WHITE, alpha))
end

function List:badge(number, x, y, size, alpha)
    if not Skin.badge(number) then return false end
    picture(self, "badge", 0, number, x, y, size, size, faded(WHITE, alpha))
    return true
end

function List:icon(name, x, y, size, color, alpha)
    local seq, pat, tint = Skin.icon(name)
    if seq == nil or self.canvas.no_signs then return false end
    color = faded(color, alpha)
    picture(self, "status", seq, pat, x, y, size, size, color)
    if tint then picture(self, "corner", seq, pat, x, y, size, size, tint & 0xFFFFFF | color & 0xFF000000) end
    return true
end

-- Whether one more mark, a record of that kind, can have its elements: when few are left, only one whose are there.
local function can_have(canvas, kind)
    if canvas.room == nil or canvas.room >= MARKS_LEAVE then return true end
    local n = 0
    for _, layer in ipairs(LAYERS) do
        local buf, pool = canvas.taking[layer], canvas.pools[layer][kind]
        for i = 1, buf.n do
            if buf[i].kind == kind then n = n + 1 end
        end
        n = n - (pool and #pool or 0)
    end
    return n < 0
end

local NO_HOLE = { 0, 0 }

function List:mark(name, x, y, h, color, alpha)
    local M, canvas = Skin.MARKS[name], self.canvas
    if M == nil then error("no mark " .. tostring(name), 2) end
    round(x + y + h)                      -- raises when one of them is no finite number
    local kind = M.hole and "holed" or "mark"
    if canvas.no_marks or M.hole and canvas.no_holes or not can_have(canvas, kind) then return nil end
    local k = h / M.h                     -- pixels a point of the picture
    color = faded(color, alpha)
    if color >> 24 == 0 or not (h > 0) then return M.w * k end
    -- the hole ends on whole pixels, and the picture lies so that the point between the element and the sword is there;
    -- before the picture there is room for the dark copy
    local side, edge, hole = Skin.CELL * k, Skin.mark_edge(h), M.hole or NO_HOLE
    local across, down = hole[1] * k, hole[2] * k
    local hole_w, hole_h = ceil(across) + edge, ceil(down) + edge
    local c = add_box(self, kind, round(x - M.x * k + across) - hole_w, round(y - M.y * k + down) - hole_h, side, side,
        color)
    c.seq, c.pat, c.edge = M.seq, M.pat, edge
    c.hole_w, c.hole_h, c.in_x, c.in_y = hole_w, hole_h, hole_w - across, hole_h - down
    return M.w * k
end

function List:dial(item, cx, cy, size, gone, alpha)
    if self.canvas.no_dials then return false end
    if math.type(item) ~= "integer" or item < 0 then error("no item's picture: " .. tostring(item), 2) end
    local D, color = Skin.DIAL, faded(WHITE, alpha)
    gone = max(0, min(360, round(gone)))
    local x, y, side = round(cx - size / 2), round(cy - size / 2), max(1, round(size))
    if color >> 24 == 0 or not (size > 0) then return true end
    picture(self, "disc", 0, D.disc.pattern, x, y, side, side, faded(D.disc.color, alpha))
    if gone > 0 then add_box(self, "grey", x, y, side, side, color).item = item end
    if gone < 360 then
        local c = add_box(self, "wedge", x, y, side, side, color)
        c.item, c.gone = item, gone
    end
    return true
end

function List:ring(cx, cy, size, gone, alpha, dark)
    local canvas, color = self.canvas, faded(WHITE, alpha)
    if canvas.rings >= canvas.most_rings then return false end
    local side = max(1, round(size / Skin.RING.seen))
    local x, y = round(cx - side / 2), round(cy - side / 2)
    if color >> 24 == 0 or not (size > 0) then return true end
    canvas.rings = canvas.rings + 1
    local c = add_box(self, "ring", x, y, side, side, color)
    c.gone, c.dark = max(0, min(360, round(gone))), dark == true
    return true
end

function List:gauge(x, y, w, h, share, color, alpha, bright)
    local a = share_of(alpha) * ((color >> 24) & 0xFF) / 255
    if a == 0 or not (w > 0) then return end
    local u = max(G.MIN_U, h / G.HEIGHT)
    local gx, gy, gw = round(x), round(y + h / 2 - G.base.h * u / 2), max(1, round(w))
    local fill = 0
    if share > 0 then fill = min(gw, max(round(G.MIN_FILL * u), round(gw * min(1, share)))) end
    local c = add(self, "gauge")
    c.x, c.y, c.w, c.u, c.fill, c.color, c.alpha = gx, gy, gw, u, fill, color & 0xFFFFFF, a
    c.bright = bright and max(0, min(1, bright)) or 1
end

-- The full screen's pieces.

-- How many pixels a unit is; and the frame needs the looks of the page's.
local function unit_of(list)
    list.canvas.telling.lends = true
    return list.canvas.unit or list.canvas.h / DISPLAY_H
end

function List:picture(name, cx, cy, w, h, color, alpha, turn)
    local P, k = Skin.PICTURES[name], unit_of(self)
    if P == nil then error("no picture " .. tostring(name), 2) end
    color = faded(color, alpha)
    if color >> 24 == 0 or not (w > 0 and h > 0) then return end
    local there = self.canvas.lent[P.sheet] ~= false
    if not there then
        if P.plain == nil then return end
        w = max(k, w * P.plain)
    end
    local pw, ph = max(1, round(w)), max(1, round(h))
    -- its edges on whole pixels, not its middle
    local x, y = round(cx - pw / 2), round(cy - ph / 2)
    if not there then return rect(self, x, y, x + pw, y + ph, color) end
    local c = add_box(self, P.sheet, x + pw / 2, y + ph / 2, pw, ph, color)
    c.seq, c.pat, c.turn = 0, P.pattern, turn or 0
end

local SCREEN_LINES = { row = "row", top = "top", track = "track" }

-- A line `art` of the page's, from its first point to the right or down; `plain`: how thick a plain one is.
local function screen_line(list, art, x0, y0, x1, y1, base, plain_color, plain, alpha)
    local k, down = unit_of(list), x0 == x1
    local length = down and y1 - y0 or x1 - x0
    round(x0 + y0 + length)               -- raises when one of them is no finite number
    local lent = list.canvas.lent[art] ~= false
    local color = faded(lent and base or plain_color, alpha)
    if length <= 0 or color >> 24 == 0 then return end
    if lent then
        add_box(list, art, x0, y0, length, Skin.SEAM.h * k, color).turn = down and 90 or 0
        return
    end
    local t = max(1, round(plain * k))
    if down then
        local x = round(x0 - t / 2)
        return rect(list, x, y0, x + t, y1, color)
    end
    local y = round(y0 - t / 2)
    rect(list, x0, y, x1, y + t, color)
end

function List:screen_line(kind, x0, x1, y, alpha)
    local art, S, T = SCREEN_LINES[kind], Skin.SEAM, Skin.TRACK
    if art == nil then error("no line of the full screen's: " .. tostring(kind), 2) end
    if art == "track" then return screen_line(self, art, x0, y, x1, y, T.color, T.color, T.plain, alpha) end
    screen_line(self, art, x0, y, x1, y, WHITE, S.color, S.strip, alpha)
end

function List:upright(x, y0, y1, alpha)
    screen_line(self, "upright", x, y0, x, y1, WHITE, Skin.SEAM.color, Skin.SEAM.strip, alpha)
end

function List:frieze(x0, y0, x1, y1, alpha)
    local F, k = Skin.FRIEZE, unit_of(self)
    if self.canvas.lent.frieze == false then return false end
    local color = faded(F.color, alpha)
    if color >> 24 == 0 or not (x1 > x0 and y1 > y0) then return true end
    local x, y = round(x0), round(y0)
    local w, h = max(1, round(x1) - x), max(1, round(y1) - y)
    local c = add_box(self, "frieze", x, y, w, h, color)
    c.seq, c.pat = 0, F.pattern
    local out = F.line_out * k
    self:screen_line("row", x - out, x + w + out, y, alpha)
    self:screen_line("row", x - out, x + w + out, y + h, alpha)
    return true
end

function List:glow(x0, y0, x1, y1, alpha)
    unit_of(self)
    if self.canvas.lent.cursor == false then
        return self:strip(x0, y0, x1, y1, min(1, (alpha or 1) / Skin.CURSOR.full))
    end
    local color = faded(WHITE, alpha)
    if color >> 24 == 0 or not (x1 > x0 and y1 > y0) then return end
    local x, y = round(x0), round(y0)
    add_box(self, "cursor", x, y, max(1, round(x1) - x), max(1, round(y1) - y), color)
end

function List:plate(x0, y0, x1, y1, alpha)
    unit_of(self)
    local lent = self.canvas.lent
    if lent.plate == false or lent.plate_skin == false then return self:leather(x0, y0, x1, y1, alpha) end
    local color = faded(WHITE, alpha)
    if color >> 24 == 0 or not (x1 > x0 and y1 > y0) then return end
    local x, y = round(x0), round(y0)
    add_box(self, "plate", x, y, max(1, round(x1) - x), max(1, round(y1) - y), color)
end

-- Showing -------------------------------------------------------------------------------------------
-- An element here is the host's table; beside its own fields it keeps what was written to it last (native/write.lua).

local function write_box(host, el, c)
    box(host, el, c.x, c.y, c.w, c.h)
    paint(host, el, c.color)
end

local function write_picture(host, el, c)
    pattern(host, el, c.seq, c.pat)
    write_box(host, el, c)
end

local function text_kind(style, tags)
    return {
        parts = 1,
        make = function(host)
            local el = host:add("Text")
            if tags then host:set(el, "Tags", true) end
            return el
        end,
        write = function(host, el, c)
            if el.shade ~= c.shade then
                el.shade = c.shade
                host:set(el, "Style", style, c.shade)
            end
            if el.size ~= c.size or el.across ~= c.across then
                el.size, el.across = c.size, c.across
                host:set(el, "FontSize", c.across, c.size)
            end
            if el.raster ~= c.raster then
                el.raster = c.raster
                host:set(el, "Raster", c.raster)
            end
            if el.w ~= c.w or el.h ~= c.h then
                el.w, el.h = c.w, c.h
                host:set(el, "Region", c.w, c.h)
            end
            if el.s ~= c.s then
                el.s = c.s
                host:set(el, "Message", c.s, c.sign)
            end
            place(host, el, c.x, c.y)
            paint(host, el, c.color)
        end,
    }
end

local function picture_kind(name)
    return {
        parts = 1, kind = "Texture", art = name,
        make = function(host) return host:add("Texture", name) end,
        write = write_picture,
    }
end

-- One of a colour that changes along it is only a soft edge: it can be missed.
local function gradient_kind(setter, name)
    return {
        parts = 1, kind = "Rect", art = name,
        make = function(host) return host:add("Rect", name) end,
        write = function(host, el, c)
            box(host, el, c.x, c.y, c.w, c.h)
            if el.from ~= c.from or el.to ~= c.to then
                el.from, el.to = c.from, c.to
                host:set(el, setter, c.from, c.to)
            end
        end,
    }
end

-- Nine pictures on a panel: moving, fading or hiding the frame writes the panel alone.
local function nine_kind(name)
    local patterns = Skin.NINE[name]
    -- The pieces the panel does not have yet, as far as the host makes them. True when one was added.
    local function add_pieces(host, panel)
        local added, whole = false, true
        for i = 1, 9 do
            if panel[i] == nil and host:has("Texture", name) and host:room() > 0 then
                local piece = host:add("Texture", name, panel)
                if piece then
                    host:set(piece, "Pattern", 0, patterns[i])
                    panel[i], added = piece, true
                end
            end
            whole = whole and panel[i] ~= nil
        end
        panel.whole = whole
        return added
    end
    return {
        parts = 10, kind = "Texture", art = name,
        make = function(host)
            local panel = host:add("Panel")
            add_pieces(host, panel)
            return panel
        end,
        write = function(host, panel, c)
            if not panel.whole and add_pieces(host, panel) then panel.w, panel.tint = nil, nil end
            place(host, panel, c.x, c.y)
            fade(host, panel, c.alpha)
            if panel.w ~= c.w or panel.h ~= c.h or panel.border ~= c.border then
                panel.w, panel.h, panel.border = c.w, c.h, c.border
                local b = c.border
                local mid_w, mid_h = c.w - 2 * b, c.h - 2 * b
                for i = 1, 9 do
                    local col, row = (i - 1) % 3, (i - 1) // 3
                    if panel[i] then
                        box(host, panel[i], col == 0 and 0 or col == 1 and b or b + mid_w,
                            row == 0 and 0 or row == 1 and b or b + mid_h,
                            col == 1 and mid_w or b, row == 1 and mid_h or b)
                    end
                end
            end
            if panel.tint ~= c.color then
                panel.tint = c.color
                for i = 1, 9 do
                    if panel[i] then paint(host, panel[i], c.color) end
                end
            end
        end,
    }
end

-- The bar's colour (0xBBGGRR) with its largest channel at `bright` (0..1; past 1 the channels are cut there, and the
-- others catch up), and an alpha.
local function lit(color, bright, alpha)
    local r, g, b = color & 0xFF, (color >> 8) & 0xFF, (color >> 16) & 0xFF
    local top = max(r, g, b)
    if top == 0 then r, g, b, top = 1, 1, 1, 1 end
    local k = bright * 255 / top
    local function channel(v) return min(255, floor(v * k + 0.5)) end
    return (alpha << 24) | (channel(b) << 16) | (channel(g) << 8) | channel(r)
end

-- The bar by a pawn's name in the game: on a panel the dark base, over it the colour as far as the bar is filled, a
-- white line along its middle, a light where the fill ends and a mark at each end.
local GAUGE = { parts = 7 }
local MARKS = { "mark", "mark2" }

local function gauge_part(host, panel, kind, art, priority)
    if not host:has(kind, art) or host:room() < 1 then return nil end
    local el = host:add(kind, art, panel)
    if el == nil then return nil end
    order(host, el, priority)
    host:set(el, "MaskType", 1)       -- cut by nothing: the look of a part of the game's bar may be one that is
    return el
end

local function gauge_picture(host, panel, part, priority)
    local el = gauge_part(host, panel, "Texture", "hud", priority)
    if el then host:set(el, "Pattern", 0, part.pattern) end
    return el
end

-- One of the two frames lent by the game's bars. While its look is not there, or when it was refused, a plain strip
-- has its place, which is hidden once the look comes: the colour says whose bar it is. True when another element has
-- the place now.
local function gauge_frame(host, p, art, priority)
    local old = p[art]
    if old and not old.plain and not old.refused then return false end
    local el = gauge_part(host, p, "Copy", art, priority)
    if el and not el.refused then
        if old then see(host, old, false) end
    else
        if old and old.plain then return false end
        el = gauge_part(host, p, "Rect", nil, priority)
        if el == nil then return false end
        el.plain = true
    end
    p[art] = el
    return true
end

-- What the bar has of the game's: the two frames and the pictures. One that comes late joins the bars already made.
-- True when one was added.
local function gauge_looks(host, p)
    local added = gauge_frame(host, p, "base", 0)
    if added then paint(host, p.base, G.base.color) end
    added = gauge_frame(host, p, "glow", 10) or added
    if p.light == nil then
        p.light = gauge_picture(host, p, G.light, 30)
        added = added or p.light ~= nil
    end
    for i, name in ipairs(MARKS) do
        if p[name] == nil then
            p[name] = gauge_picture(host, p, G.mark, 40 + i)
            if p[name] then paint(host, p[name], G.mark.color) end
            added = added or p[name] ~= nil
        end
    end
    return added
end

function GAUGE.make(host)
    local p = host:add("Panel")
    p.line = gauge_part(host, p, "Rect", nil, 20)
    paint(host, p.line, G.line.color)
    gauge_looks(host, p)
    return p
end

function GAUGE.write(host, p, c)
    place(host, p, c.x, c.y)
    fade(host, p, c.alpha)
    if gauge_looks(host, p) then p.u = nil end
    local u, w, fill = c.u, c.w, c.fill
    if p.u == u and p.w == w and p.fill == fill and p.tinted == c.color and p.bright == c.bright then return end
    p.u, p.w, p.fill, p.tinted, p.bright = u, w, fill, c.color, c.bright
    local h, line_h = G.base.h * u, G.line.h * u
    see(host, p.line, fill > 0)
    if fill > 0 then box(host, p.line, 0, (h - line_h) / 2, fill, line_h) end
    if p.base then box(host, p.base, 0, 0, w, h) end
    if p.mark then box(host, p.mark, 0, 0, G.mark.w * u, h) end
    if p.mark2 then box(host, p.mark2, w - G.mark.w * u, 0, G.mark.w * u, h) end
    if p.glow then
        see(host, p.glow, fill > 0)
        if fill > 0 then
            local plain = p.glow.plain
            local glow_h = plain and h or G.glow.h * u
            box(host, p.glow, 0, (h - glow_h) / 2, fill, glow_h)
            paint(host, p.glow, lit(c.color, G.glow.bright * c.bright, plain and G.glow.plain or G.glow.alpha))
        end
    end
    if p.light then
        see(host, p.light, fill > 0)
        if fill > 0 then
            local lw, lh = min(G.light.w * u, fill), G.light.h * u
            box(host, p.light, fill - lw, (h - lh) / 2, lw, lh)
            paint(host, p.light, lit(c.color, G.light.bright * c.bright, G.light.alpha))
        end
    end
end

-- The corner of a sign in a colour of its own: on a panel over the sign a copy of it, and a mask that lets only the
-- corner be seen. Without either (its sheet is gone, no room) nothing is there, and the sign has the one colour.
local CORNER = { parts = 3, kind = "Mask", art = "status" }

function CORNER.make(host)
    return host:add("Panel")
end

function CORNER.write(host, p, c)
    place(host, p, c.x, c.y)
    if p.copy == nil then
        if not host:has("Mask", "status") or host:room() < 2 then return end
        p.copy = host:add("Texture", "status", p)
        if p.copy == nil then return end
        order(host, p.copy, 40)
        host:set(p.copy, "MaskType", 0)
        p.mask = host:add("Rect", nil, p)
        order(host, p.mask, 50)
        host:set(p.mask, "MaskType", 2)
        paint(host, p.mask, 0xFFFFFFFF)
    end
    box(host, p.mask, 0, 0, c.w * Skin.CORNER.w, c.h * Skin.CORNER.h)
    pattern(host, p.copy, c.seq, c.pat)
    box(host, p.copy, 0, 0, c.w, c.h)
    paint(host, p.copy, c.color)
end

-- A mark, on a panel of its own: the sign, a copy in black under it, up and to the left, that sets it off from a light
-- ground, and one over it that adds its light. holed: without the sign's corner, the panel's mask is a hole in all that
-- is on it, as in the leather of the full screen (native/page.lua). To the left and up, for so the copy's element goes
-- farther into the hole; the other way it would come out of it.
local MARK_PICTURES = { "sign", "dark", "light" }        -- as they are made: the sign can do without the others
local MARK_ORDER = { dark = 1, sign = 2, light = 3 }

local function mark_kind(holed)
    local needs = holed and "Mask" or "Texture"
    local MARK = { parts = holed and 5 or 4, kind = needs, art = "status" }

    -- What is not there yet, as far as the host makes it: the mask first, without it the corner would be seen.
    local function fill(host, p)
        if holed and p.mask == nil then
            if host:room() < 1 then return end
            p.mask = host:add("Rect", nil, p)
            order(host, p.mask, 0)
            host:set(p.mask, "MaskType", 2)
            paint(host, p.mask, WHITE)
        end
        p.whole = true
        for _, name in ipairs(MARK_PICTURES) do
            if p[name] == nil then
                local el = host:has(needs, "status") and host:room() > 0 and host:add("Texture", "status", p) or nil
                if el ~= nil then
                    p[name] = el
                    order(host, el, MARK_ORDER[name])
                    if holed then host:set(el, "MaskType", 0) end
                    if name == "light" then host:set(el, "Blend", 1) end
                else
                    p.whole = false
                end
            end
        end
    end

    function MARK.make(host)
        if holed and not host:has("MaskMode") then return nil end
        local p = host:add("Panel")
        if holed then
            host:set(p, "MaskMode", 2)
            if not host:has("MaskMode") then return nil end     -- refused just now: only the corner would be seen
        end
        fill(host, p)
        return p
    end

    function MARK.write(host, p, c)
        place(host, p, c.x, c.y)
        if not p.whole then fill(host, p) end
        if p.mask then box(host, p.mask, 0, 0, c.hole_w, c.hole_h) end
        for _, name in ipairs(MARK_PICTURES) do
            local el, by = p[name], name == "dark" and c.edge or 0
            if el ~= nil then
                pattern(host, el, c.seq, c.pat)
                box(host, el, c.in_x - by, c.in_y - by, c.w, c.h)
                paint(host, el, name == "dark" and c.color & 0xFF000000 or c.color)
            end
        end
    end

    return MARK
end

-- The picture of an item on a panel: the panel is all grey for the time gone, and over it is one in the picture's own
-- colours that a part of a circle cuts. The mask reaches past the picture's corners.
local MASK_SIZE = 1.5

-- Shows the item's picture as the panel's part `name`, if it can be made now; `cut`: by the panel's mask.
local function item_part(host, p, name, c, color, cut)
    local el = p[name]
    if el == nil then
        if not host:has("Wedge", "item") or host:room() < 1 then return end
        el = host:add("Texture", "item", p)
        if el == nil then return end
        p[name] = el
    end
    if el.item ~= c.item then
        el.item = c.item
        host:set(el, "ItemIcon", c.item)
    end
    if el.order == nil then              -- after the game has put its picture
        order(host, el, name == "light" and 41 or 40)
        if name == "light" then host:set(el, "Blend", 1) end
        if cut then host:set(el, "MaskType", 0) end
    end
    box(host, el, 0, 0, c.w, c.h)
    paint(host, el, color)
end

-- The picture, and over it the copy that adds the share `light` of its light to it.
local function item_picture(host, p, c, light, cut)
    item_part(host, p, "picture", c, c.color, cut)
    if p.picture then item_part(host, p, "light", c, faded(c.color, light), cut) end
end

local GREY = { parts = 3, kind = "Wedge", art = "item" }

function GREY.make(host)
    local p = host:add("Panel")
    host:set(p, "Saturation", 0)
    return p
end

function GREY.write(host, p, c)
    place(host, p, c.x, c.y)
    item_picture(host, p, c, Skin.DIAL.grey_light)
end

local WEDGE = { parts = 4, kind = "Wedge", art = "item" }

function WEDGE.make(host)
    return host:add("Panel")
end

function WEDGE.write(host, p, c)
    place(host, p, c.x, c.y)
    -- the mask first: without it the whole picture would be seen
    if p.mask == nil then
        if not host:has("Wedge", "item") or host:room() < 2 then return end
        p.mask = host:add("Circle", nil, p)
        if p.mask == nil then return end
        order(host, p.mask, 50)
        host:set(p.mask, "ControlPoint", 5)
        host:set(p.mask, "MaskType", 2)
        paint(host, p.mask, WHITE)
    end
    box(host, p.mask, c.w / 2, c.h / 2, c.w * MASK_SIZE, c.h * MASK_SIZE)
    if p.gone ~= c.gone then
        p.gone = c.gone
        host:set(p.mask, "Arc", c.gone, 360)
    end
    item_picture(host, p, c, Skin.DIAL.light, true)
end

-- The ring of a timer, all of it on one panel, which takes its colour away: the dark over what is in it, the whole ring
-- faint, and what is left of it bright, with a copy that adds its light, both cut by the mask.
local RING = { parts = 6, kind = "Wedge", art = "ring" }
-- Its parts: MaskType, 1: the mask does not cut it.
local RING_PARTS = {
    dark = { kind = "Circle", order = 10, mask = 1 },
    gone = { kind = "Texture", order = 20, mask = 1 },
    left = { kind = "Texture", order = 40, mask = 0 },
    light = { kind = "Texture", order = 41, mask = 0 },
    mask = { kind = "Circle", order = 50, mask = 2 },
}

function RING.make(host)
    local p = host:add("Panel")
    if Skin.RING.white then host:set(p, "Saturation", 0) end
    return p
end

-- The part `name` of the ring c in this colour, made when it is not there and can be; nil: there is none.
local function ring_part(host, p, name, c, color)
    local el, spec = p[name], RING_PARTS[name]
    local circle = spec.kind == "Circle"
    if el == nil then
        if not host:has("Wedge", "ring") or host:room() < 1 then return nil end
        el = host:add(spec.kind, not circle and "ring" or nil, p)
        if el == nil then return nil end
        p[name] = el
        order(host, el, spec.order)
        host:set(el, "MaskType", spec.mask)
        if circle then host:set(el, "ControlPoint", 5) else pattern(host, el, 0, Skin.RING.pattern) end
        if name == "light" then host:set(el, "Blend", 1) end
    end
    if circle then
        local across = c.w * (name == "mask" and MASK_SIZE or Skin.RING.seen * Skin.RING.dark.size)
        box(host, el, c.w / 2, c.h / 2, across, across)
    else
        box(host, el, 0, 0, c.w, c.h)
    end
    paint(host, el, color)
    see(host, el, true)
    return el
end

function RING.write(host, p, c)
    local R, some, whole = Skin.RING, c.gone > 0, c.gone < 360
    place(host, p, c.x, c.y)
    if c.dark and some then
        local dark = ring_part(host, p, "dark", c, faded(R.dark.color, (c.color >> 24) / 255))
        if dark then Write.once(host, dark, "Arc", 0, c.gone) end
    elseif p.dark then
        see(host, p.dark, false)
    end
    ring_part(host, p, "gone", c, faded(c.color, R.gone))
    if not whole then
        for _, name in ipairs({ "left", "light" }) do
            if p[name] then see(host, p[name], false) end
        end
        return
    end
    -- the mask first: without it the whole ring would be bright
    local mask = ring_part(host, p, "mask", c, WHITE)
    if mask == nil then return end
    Write.once(host, mask, "Arc", c.gone, 360)
    if ring_part(host, p, "left", c, faded(c.color, R.left)) and R.white then
        ring_part(host, p, "light", c, faded(c.color, R.light))
    end
end

local function write_turned(host, el, c)
    Write.turn(host, el, c.turn)
    write_box(host, el, c)
end

local function seam_kind(art)
    return {
        parts = 1, kind = "Copy", art = art,
        make = function(host)
            local el = host:add("Copy", art)
            if el == nil then return nil end
            host:set(el, "ControlPoint", 4)
            host:set(el, "MaskType", 1)
            return el
        end,
        write = write_turned,
    }
end

-- The full screen's pieces. A picture that may be turned, about its middle.
local function turned_picture_kind(sheet)
    return {
        parts = 1, kind = "Texture", art = sheet,
        make = function(host)
            local el = host:add("Texture", sheet)
            if el ~= nil then host:set(el, "ControlPoint", 5) end
            return el
        end,
        write = function(host, el, c)
            pattern(host, el, c.seq, c.pat)
            write_turned(host, el, c)
        end,
    }
end

-- One that would be drawn out to its box, and not repeated, is none.
local FRIEZE = {
    parts = 1, kind = "Texture", art = "frieze",
    make = function(host) return host:has("Tiling") and host:add("Texture", "frieze") or nil end,
    write = function(host, el, c)
        Write.once(host, el, "Tiling", c.h * Skin.FRIEZE.w / Skin.FRIEZE.h, c.h)
        write_picture(host, el, c)
    end,
}

-- A panel's looks of the page's are in panel.looks: they go (Canvas:drop_looks) and come back, the panel stays.
local function lent_part(host, panel, art, n, control)
    local el = panel.looks[art]
    if el == nil then
        if not host:has("Copy", art) or host:room() < 1 then return nil end
        el = host:add("Copy", art, panel)
        if el == nil then return nil end
        panel.looks[art] = el
        order(host, el, n)
        host:set(el, "ControlPoint", control)
    end
    if el.refused then return nil end
    return el
end

local function panel_of_looks(host)
    local panel = host:add("Panel")
    panel.looks = {}
    return panel
end

-- Has a panel stretched with all that is on it: what is drawn there with corners or a picture of one size is made for
-- a display 1080 high. How many times it is now: 1 where the game does not do it.
local function stretched(host, panel, across, down)
    if host:has("Scale") then
        Write.once(host, panel, "Scale", across, down)
        if host:has("Scale") then return across, down end
    end
    return 1, 1
end

local CURSOR = { parts = 2, kind = "Copy", art = "cursor", page = true, make = panel_of_looks }

function CURSOR.write(host, panel, c, canvas)
    place(host, panel, c.x, c.y)
    local grid = lent_part(host, panel, "cursor", 0, 0)
    if grid == nil then return end
    local kx, ky = stretched(host, panel, canvas:unit_px(), canvas:unit_px())
    box(host, grid, 0, 0, c.w / kx, c.h / ky)
    paint(host, grid, c.color)
end

-- The line of a slider has no size of its own: it is as long as its panel is stretched.
local TRACK = { parts = 2, kind = "Copy", art = "track", page = true, make = panel_of_looks }

function TRACK.write(host, panel, c, canvas)
    local T = Skin.TRACK
    local across = c.w / T.seen
    place(host, panel, c.x - T.from * across, c.y)
    local line = lent_part(host, panel, "track", 0, 4)
    if line == nil then return end
    stretched(host, panel, across, canvas:unit_px())
    place(host, line, 0, 0)
    paint(host, line, c.color)
end

local PLATE = { parts = 3, kind = "Copy", art = "plate", page = true, make = panel_of_looks }

function PLATE.write(host, panel, c, canvas)
    local P = Skin.PLATE
    place(host, panel, c.x, c.y)
    -- the mask first: without it the whole leather would be seen
    local mask = lent_part(host, panel, "plate", 0, 0)
    local skin = mask ~= nil and lent_part(host, panel, "plate_skin", 1, 0) or nil
    if skin == nil then
        if panel.looks.plate_skin ~= nil then see(host, panel.looks.plate_skin, false) end
        return
    end
    Write.once(host, mask, "MaskType", 2)
    Write.once(host, skin, "MaskType", 0)
    local kx, ky = stretched(host, panel, canvas:unit_px(), canvas:unit_px())
    local w, h = c.w / kx, c.h / ky
    paint(host, mask, P.mask)
    box(host, mask, 0, 0, w, h)
    local side = max(P.side, w - P.x, h - P.y)
    box(host, skin, P.x, P.y, side, side)
    paint(host, skin, c.color)
end

local KINDS = {
    rect = { parts = 1, make = function(host) return host:add("Rect") end, write = write_box },
    across = gradient_kind("Across", "across"),
    down = gradient_kind("Down", "down"),
    turned = {
        parts = 1,
        make = function(host)
            local el = host:add("Rect")
            host:set(el, "ControlPoint", 5)
            return el
        end,
        write = write_turned,
    },
    job = picture_kind("job"), line = picture_kind("line"), status = picture_kind("status"),
    badge = picture_kind("badge"), disc = picture_kind("disc"),
    soft = nine_kind("soft"), select = nine_kind("select"),
    leather = {
        parts = 1, kind = "Copy", art = "leather",
        make = function(host) return host:add("Copy", "leather") end,
        write = write_box,
    },
    gauge = GAUGE, corner = CORNER, ring = RING, grey = GREY, wedge = WEDGE,
    mark = mark_kind(false), holed = mark_kind(true),
    slider = turned_picture_kind("slider"), arrows = turned_picture_kind("arrows"),
    cursor = CURSOR, track = TRACK, plate = PLATE, frieze = FRIEZE,
}
for art in pairs(SEAMS) do KINDS[art] = seam_kind(art) end
for _, art in ipairs({ "row", "top", "upright" }) do
    KINDS[art] = seam_kind(art)
    KINDS[art].page = true
end
for style, kind in pairs(TEXT_KIND) do KINDS[kind] = text_kind(style) end
for style, kind in pairs(CELLS_KIND) do KINDS[kind] = text_kind(style, true) end

-- The canvas ----------------------------------------------------------------------------------------

local function plain_button(tag) return "<ICON " .. tag .. ">" end

function Canvas.new(o)
    local self = setmetatable({ px = o.px, width = o.width, stretch = o.stretch, epoch = o.epoch,
        button = o.button or plain_button, h = DISPLAY_H, faint = 1, faint_from = { back = 0, window = 0 },
        pools = {}, line_up = {}, numbers = {}, n_numbers = 0, lent = {}, rings = 0, most_rings = math.huge }, Canvas)
    -- a frame's records by list, and the ones among them that have a tie
    self.taking = { back = { n = 0 }, window = { n = 0 }, ties = { n = 0 } }
    self.shown = { back = { n = 0 }, window = { n = 0 }, ties = { n = 0 } }
    -- the page and the cover as they are told for the next frame, and as the frame handed over has them; lends: one of
    -- its pieces is drawn with looks of the page's
    self.telling, self.told = { cover = 0, sheets = {}, hole_at = {} }, { cover = 0, sheets = {}, hole_at = {} }
    for _, layer in ipairs(LAYERS) do
        self[layer] = setmetatable({ native = true, canvas = self, buf = self.taking[layer] }, List)
    end
    self:forget()
    return self
end

-- A width of `em` font sizes in px.
local function in_px(self, em, px, style, rest)
    return em * px * FONT_K * self.stretch(Skin.raster(style or "menu", (rest or px) * FONT_K, self.h))
end

function Canvas:text_width(s, px, style, rest, narrow)
    return in_px(self, self.width(s), px, style, rest) * (narrow or 1)
end

-- What is known of a number `s`, until the widths change: { em = its width in font sizes, [font size] = its text
-- there }. Most numbers on the screen are the same as a frame before.
local function number_of(self, s)
    local number = self.numbers[s]
    if number == nil then
        number = {}
        self.numbers[s] = number
    end
    return number
end

-- The width of the widest digit in font sizes.
function Canvas:cell()
    if self.cell_em == nil then
        local em = 0
        for digit = 0, 9 do em = max(em, self.width(tostring(digit))) end
        self.cell_em = em
    end
    return self.cell_em
end

-- A space as wide as one of the font size n (a whole number: the game takes no other).
local function small_space(n)
    return n > 0 and "<SIZE " .. n .. "> </SIZE>" or ""
end

-- A number's text at the font size `size`, with small spaces on both sides of each digit that is narrower than the
-- widest one. What a digit gets too much or too little by the whole numbers goes to the next one: so each stands within
-- one such space of the middle of its cell, however long the number is, and all of it is as wide as number_width says.
function Canvas:padded(s, size)
    local number = number_of(self, s)
    if number[size] then return number[size] end
    local cell, space, owed, message = self:cell(), self.width(" "), 0, s
    if space > 0 then
        message = s:gsub("%d", function(digit)
            local lacks = (cell - self.width(digit)) * size / space + owed
            local n = floor(lacks + 0.5)
            owed = lacks - n
            return small_space(n // 2) .. digit .. small_space(n - n // 2)
        end)
    end
    number[size], self.n_numbers = message, self.n_numbers + 1
    return message
end

function Canvas:number_width(s, px, style, rest)
    if s:find("<", 1, true) then return self:text_width(s, px, style, rest) end
    local number = number_of(self, s)
    if number.em == nil then
        local signs, digits = s:gsub("%d", "")
        number.em, self.n_numbers = self.width(signs) + digits * self:cell(), self.n_numbers + 1
    end
    return in_px(self, number.em, px, style, rest)
end

-- What of a record its strength is in: a panel's (nine pieces, a gauge) is one number, a gradient has two colours, any
-- other has its colour's.
local FAINT = {
    soft = "alpha", select = "alpha", gauge = "alpha", across = "ends", down = "ends",
}

-- The records taken down since the last call get the strength set by it; then `k` holds for the ones to come.
function Canvas:fade(k)
    local by = self.faint
    for _, layer in ipairs(LAYERS) do
        local buf = self.taking[layer]
        if by < 1 then
            for i = self.faint_from[layer] + 1, buf.n do
                local c = buf[i]
                local how = FAINT[c.kind]
                if how == "alpha" then
                    c.alpha = share_of(c.alpha * by)
                elseif how == "ends" then
                    c.from, c.to = faded(c.from, by), faded(c.to, by)
                else
                    c.color = faded(c.color, by)
                end
            end
        end
        self.faint_from[layer] = buf.n
    end
    self.faint = share_of(k)
end

-- A share, `or_else` when none is told.
local function share(v, or_else)
    if v == nil then return or_else end
    if type(v) ~= "number" or v ~= v then error("not a share: " .. tostring(v), 3) end
    return max(0, min(1, v))
end

function Canvas:page(spec)
    local t = self.telling
    t.page = nil
    if spec == nil then return end
    round(spec.k + spec.x + spec.y + spec.w + spec.h)
    if not (spec.k > 0) then error("no unit: " .. tostring(spec.k), 2) end
    t.k, t.x, t.y, t.w, t.h = spec.k, spec.x, spec.y, spec.w, spec.h
    t.head, t.foot, t.alpha = share(spec.head, 1), share(spec.foot, 1), share(spec.alpha, 1)
    local told, n = spec.sheets or {}, 0
    for i, sheet in ipairs(told) do
        round(sheet.x)
        local s = t.sheets[i] or {}
        t.sheets[i], n = s, i
        s.x, s.alpha = sheet.x, share(sheet.alpha, 1)
    end
    for i = #t.sheets, n + 1, -1 do t.sheets[i] = nil end
    t.hole = nil
    if spec.hole ~= nil then
        for i = 1, 4 do t.hole_at[i] = round(spec.hole[i]) end
        t.hole_at[5] = round(spec.hole[5] or spec.hole[3])
        t.hole = t.hole_at
    end
    self.unit, t.page = spec.k, true
end

function Canvas:cover(a)
    self.telling.cover = share(a, 0)
end

function Canvas:page_ready()
    self.asked = true
    return self.ready == true
end

-- Whether what is to be shown next has anything of the full screen: its page, told or asked for, the cover, or a piece
-- with its looks. What fails then is the full screen's.
function Canvas:has_page()
    local told = self.told
    return self.asked == true or self.framed == true and (told.page or told.cover > 0 or told.lends) == true
end

-- Pixels a unit of the full screen.
function Canvas:unit_px()
    return self.unit or self.h / DISPLAY_H
end

function Canvas:begin(h)
    if h ~= nil and h ~= self.h then self.unit = nil end
    self.h = h or self.h
    self.faint, self.faint_from.back, self.faint_from.window = 1, 0, 0
    local epoch = self.epoch()
    if epoch ~= self.known_at or self.n_numbers >= MAX_NUMBERS then
        self.known_at, self.cell_em, self.numbers, self.n_numbers = epoch, nil, {}, 0
    end
    for _, layer in ipairs(LAYERS) do
        local buf = self.taking[layer]
        buf.n = 0
        self[layer].buf = buf
    end
    self.taking.ties.n, self.rings = 0, 0
end

function Canvas:publish()
    self:fade(1)
    self.taking, self.shown = self.shown, self.taking
    local next_one = self.told
    self.told, self.telling = self.telling, next_one
    next_one.page, next_one.cover, next_one.lends = nil, 0, nil
    -- the lists leave the frame handed over: a call that comes before the next begin would still get into it
    for _, layer in ipairs(LAYERS) do self[layer].buf = self.taking[layer] end
    self.framed, self.whole = true, false
end

function Canvas:has_frame()
    return self.framed == true
end

function Canvas:forget()
    for _, layer in ipairs(LAYERS) do self.pools[layer] = {} end
    self.under, self.ready = Page.new(), false
    self.whole = false
end

-- What the looks of the page's were taken from is gone, and their elements are hidden: the next ones are made anew.
function Canvas:drop_looks()
    for _, layer in ipairs(LAYERS) do
        for name, pool in pairs(self.pools[layer]) do
            if KINDS[name].make == panel_of_looks then
                for _, panel in ipairs(pool) do panel.looks = {} end
            elseif KINDS[name].page then
                self.pools[layer][name] = nil
            end
        end
    end
    self.under:drop_looks()
    self.whole = false
end

-- An element of a kind that the other list does not need in this frame, nil when it has none.
local function left_over(self, layer, kind_name)
    local pool = self.pools[layer == "back" and "window" or "back"][kind_name]
    if pool == nil or #pool <= pool.need then return nil end
    local el = table.remove(pool)
    pool.seen = min(pool.seen, #pool)
    return el
end

-- The n-th element of a kind, made when it is not there and may be made now; nil otherwise. `self.left`: how many more
-- may be made in this pass.
local function make(self, host, pool, kind, n)
    if kind.art and not host:has(kind.kind, kind.art) then return nil end
    if host:room() < kind.parts then
        host:full()
        return nil
    end
    if self.left < kind.parts then
        self.left, self.whole = 0, false     -- the next pass goes on here
        return nil
    end
    self.left = self.left - kind.parts
    local el = kind.make(host)
    if el == nil then return nil end         -- its sheet is gone; the frames to come ask again
    el.seen = true
    pool[n] = el
    return el
end

-- Gives the elements of a list priorities that rise in the order of the commands, leaving alone the ones that do: one
-- that does not takes a place between its neighbours where there is room.
local function line_up(host, list, n, first, last)
    local at = first
    for i = 1, n do
        local old = list[i].order
        if old ~= nil and old > at and old <= last then
            at = old
        else
            local step, after = ORDER_GAP, i < n and list[i + 1].order or nil
            if after ~= nil and after > at and after - at <= ORDER_GAP then step = max(1, (after - at) // 2) end
            at = at + step
        end
        list[i].next_order = at
    end
    if at > last then
        for i = 1, n do list[i].next_order = first + i * ORDER_GAP end
    end
    for i = 1, n do order(host, list[i], list[i].next_order) end
end

-- Counts what the list's commands need of each kind (pool.need), before either list takes an element.
local function count(self, layer)
    local pools, buf = self.pools[layer], self.shown[layer]
    for _, pool in pairs(pools) do pool.used, pool.need = 0, 0 end
    for i = 1, buf.n do
        local name = buf[i].kind
        local pool = pools[name]
        if pool == nil then
            pool = { used = 0, seen = 0, need = 0 }
            pools[name] = pool
        end
        pool.need = pool.need + 1
    end
end

local function show_layer(self, host, layer)
    local pools, buf, list = self.pools[layer], self.shown[layer], self.line_up
    local shown = 0
    for i = 1, buf.n do
        if shown == MOST then
            host:full()
            break
        end
        local c = buf[i]
        local pool = pools[c.kind]
        local kind, n = KINDS[c.kind], pool.used + 1
        local el = pool[n]
        if el == nil then
            el = left_over(self, layer, c.kind)
            if el ~= nil then pool[n] = el else el = make(self, host, pool, kind, n) end
        end
        c.el = el                            -- for follow
        if el ~= nil then
            pool.used = n
            kind.write(host, el, c, self)
            see(host, el, true)
            shown = shown + 1
            list[shown] = el
        end
    end
    line_up(host, list, shown, FIRST[layer], LAST[layer])
    for _, pool in pairs(pools) do
        for n = pool.used + 1, pool.seen do see(host, pool[n], false) end
        pool.seen = pool.used
    end
end

-- What the page's donors lend, and its sheets.
local PAGE_LOOKS = {}
for art, donor in pairs(Skin.DONORS) do
    if donor.page then PAGE_LOOKS[art] = "Copy" end
end
for sheet in pairs(Skin.PAGE_SHEETS) do PAGE_LOOKS[sheet] = "Texture" end

-- How many elements of a kind there are on both lists together, and how many the frame needs (after count).
local function there_are(self, name)
    local back, window = self.pools.back[name], self.pools.window[name]
    return (back and #back or 0) + (window and #window or 0), (back and back.need or 0) + (window and window.need or 0)
end

-- Makes elements of a kind, unseen, until there are `n` or there can be no more (its look or sheet is not there, or
-- the host would have less room left than `leave`); false: the next pass goes on here.
local function make_up_to(self, host, name, n, leave)
    local kind = KINDS[name]
    for _ = there_are(self, name) + 1, n do
        if kind.art and not host:has(kind.kind, kind.art) or host:room() < kind.parts + leave then return true end
        if self.left < kind.parts then return false end
        self.left = self.left - kind.parts
        local el = kind.make(host)
        if el == nil then return true end
        el.seen = true
        see(host, el, false)
        local pools = self.pools.window
        pools[name] = pools[name] or { used = 0, seen = 0, need = 0 }
        table.insert(pools[name], el)
    end
    return true
end

-- Makes what the frame needs, and in the dark the stock. Two answers: whether all that the frame needs is there, or not
-- to be had, and whether the stock is too.
local function make_ready(self, host, dark)
    local needs, parts = {}, 0
    if self.framed then
        for _, layer in ipairs(LAYERS) do count(self, layer) end
        for _, layer in ipairs(LAYERS) do
            for name in pairs(self.pools[layer]) do
                local there, need = there_are(self, name)
                if need > there and needs[name] == nil then
                    needs[name], parts = need, parts + (need - there) * KINDS[name].parts
                end
            end
        end
    end
    -- too much for the host: it is shown as far as it goes, in the order of its calls
    if parts > host:room() then return true, true end
    for name, need in pairs(needs) do
        if not make_up_to(self, host, name, need, 0) then return false, false end
    end
    if dark then
        for name, n in pairs(Skin.PAGE.stock) do
            if not make_up_to(self, host, name, n, STOCK_LEAVES) then return true, false end
        end
    end
    return true, true
end

-- The page of the frame, or the one that is only asked for. False: the frame is not to be shown yet.
local function show_page(self, host)
    local told, asked = self.told, self.asked
    local page, dark = self.framed and told.page, self.framed and told.cover >= 1
    self.asked, self.ready = nil, false
    if self.framed then self.under:cover(host, told.cover) end
    if page or asked or self.framed and told.lends then host:lend_page() end
    if page or asked then
        local prepared, there, stocked = self.under:prepare(host), true, true
        if page or dark then there, stocked = make_ready(self, host, dark) end
        if page and not there then return false end
        self.ready = prepared and stocked
    end
    if self.framed then self.under:apply(host, page and told or nil) end
    return true
end

function Canvas:apply(host)
    if self.generation ~= host.generation then
        self:forget()
        self.generation, self.page_epoch = host.generation, host.page_epoch
    end
    if self.page_epoch ~= host.page_epoch then
        self:drop_looks()
        self.page_epoch = host.page_epoch
    end
    self.left = self.told.cover >= 1 and MAKE_IN_THE_DARK or MAKE_A_TICK
    if (self.framed or self.asked) and not show_page(self, host) then
        self.whole = false
        return false
    end
    if self.whole or not self.framed then return self.whole end
    self.whole = true
    self.no_signs, self.no_dials = not host:has("Texture", "status"), not host:has("Wedge", "item")
    for _, layer in ipairs(LAYERS) do count(self, layer) end
    for _, layer in ipairs(LAYERS) do show_layer(self, host, layer) end
    -- as many as there are, and as there is room for: so that the next frame can do without the others
    self.most_rings = host:has("Wedge", "ring") and there_are(self, "ring") + host:room() // RING.parts or 0
    -- last: a line may have been refused just now, and the next frame draws its strip; so with the marks
    self.no_marks = not host:has("Texture", "status")
    self.no_holes = self.no_marks or not (host:has("Mask", "status") and host:has("MaskMode"))
    self.room = host:room()
    for art in pairs(SEAMS) do self.lent[art] = host:has("Copy", art) end
    if self.told.lends or self.told.page then
        for art, kind in pairs(PAGE_LOOKS) do self.lent[art] = host:has(kind, art) end
        self.lent.track = self.lent.track and host:has("Scale")
        self.lent.frieze = self.lent.frieze and host:has("Tiling")
    end
    return self.whole
end

function Canvas:tied()
    return self:has_frame() and self.shown.ties.n > 0
end

function Canvas:follow(host, place_of)
    if not self:tied() or self.generation ~= host.generation then return end
    local ties = self.shown.ties
    for i = 1, ties.n do
        local c = ties[i]
        if c.el ~= nil then
            local x, y = place_of(c.tie)
            if x ~= nil then place(host, c.el, text_at(x, y, c.px)) end
        end
    end
end

return Canvas
