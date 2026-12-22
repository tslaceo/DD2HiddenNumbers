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
--   Canvas.new({ px, width }) -> canvas    px() -> the current font size; width(s) -> the width of `s` in font sizes
--   canvas.window, canvas.back             the lists; list.native is true
--   canvas:text_width(s, px) -> number     the width of a text asked at `px`
--   canvas:begin(h)        a frame begins on a display `h` px high: the lists are empty
--   canvas:publish()       the frame is whole: it is the one apply shows from now on. What is drawn after it, until the
--                          next begin, is not shown
--   canvas:has_frame()     whether there is one
--   canvas:apply(host) -> whole     shows it. At most MAKE_A_TICK elements are made a call: a frame that needs more is
--                          completed by the next calls (whole: false until then). A frame shown whole costs nothing.
--                          What the host has no room for is left out, and the host is told (host:full)
--   canvas:clear()         no frame is there to be shown any more (another renderer draws)
--   canvas:forget()        the elements are gone: the next apply makes them anew
--
-- The lists' calls. Colours are ImU32 (0xAABBGGRR), places and sizes screen pixels, points { x, y } tables whose
-- numbers are taken at once; alpha (0..1, nil: 1) fades the whole piece. Nothing is cut at a window's edge.
--   As ImDrawList's: add_text(p, color, s) in style "menu", add_rect_filled(p, q, color) and add_rect(p, q, color,
--   rounding, flags, thickness) with square corners, add_rect_filled_multi_color(p, q, ul, ur, br, bl) (left to right
--   or top to bottom), add_quad_filled(a, b, c, d, color) and add_quad(..., thickness) for diamonds (a square on its
--   corner), add_line(p, q, color, thickness).
--   Only here:
--     text(x, y, color, s, px, style, alpha)    style "hud" | "menu" (default) | "number"; px: default the current size
--     back(x0, y0, x1, y1, alpha)               the soft dark backing, its soft edge reaching a little outside
--     leather(x0, y0, x1, y1, alpha)            the menus' leather over a soft dark edge
--     corners(x0, y0, x1, y1, size, alpha)      vines at the top left and the bottom right
--     rule(x0, x1, y, h, alpha)                 the ornamental line, y: its middle
--     line(x0, x1, y, alpha)                    a thin bronze line, y: its top
--     select(x0, y0, x1, y1, alpha)             the menus' light on what is selected
--     crest(job, x, y, size, alpha)             a vocation's shield; the "?" for no or an unknown one
--     gauge(x, y, w, h, share, color, alpha, bright)    the bar; h: the height of a plain bar here, whose middle it
--                                               keeps. Any colour is made as bright as the bar goes, × bright (0..1,
--                                               nil: 1): the canvas cannot tell a darker shade from a dark colour
--     icon(name, x, y, size, color, alpha) -> boolean    the sign of a damage type or a status; false: there is none
local Skin = require("DD2DamageMeter/native/skin")

local Canvas = {}
Canvas.__index = Canvas

local MAKE_A_TICK = 60
local DISPLAY_H = 1080         -- until the display is known
local LAYERS = { "back", "window" }
local FIRST = { back = 0, window = 32000 }  -- priorities (16 bits): the background list's are all below the window's
local LAST = { back = 31999, window = 65000 }
local ORDER_GAP = 8            -- between two neighbours, so that one more in between seldom moves the rest
local REGION_STEP = 64         -- a text's box grows in these steps, so that a new number seldom changes it

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local FONT_K, TEXT_TOP = Skin.FONT_K, Skin.TEXT_TOP
local G = Skin.GAUGE

-- A whole number of pixels; raises for what is no finite number, before it gets to the game.
local function round(v)
    local r = floor(v + 0.5)
    if math.type(r) ~= "integer" then error("not a finite number: " .. tostring(v), 3) end
    return r
end

-- `color` with its own alpha × alpha.
local function faded(color, alpha)
    if alpha == nil or alpha >= 1 then return color & 0xFFFFFFFF end
    local a = floor(((color >> 24) & 0xFF) * max(0, alpha) + 0.5)
    return (color & 0xFFFFFF) | (a << 24)
end

local function share_of(alpha)
    if alpha == nil then return 1 end
    -- in steps an eye does not see, so that a fade writes no more than it has to
    return floor(max(0, min(1, alpha)) * 255 + 0.5) / 255
end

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

local TEXT_KIND = { hud = "text_hud", menu = "text_menu", number = "text_number" }

function List:text(x, y, color, s, px, style, alpha)
    local kind = TEXT_KIND[style or "menu"]
    if kind == nil then error("no text style " .. tostring(style), 2) end
    if type(s) ~= "string" then error("a text expected, got " .. tostring(s), 2) end
    color = faded(color, alpha)
    if s == "" or color >> 24 == 0 then return end
    local canvas = self.canvas
    px = px or canvas.px()
    local size = px * FONT_K
    local tx, ty = round(x), round(y - px * TEXT_TOP)
    local room = ceil((canvas.width(s) * size + 2 * px) / REGION_STEP) * REGION_STEP
    local c = add(self, kind)
    c.x, c.y, c.color, c.s, c.size, c.w, c.h = tx, ty, color, s, size, room, ceil(1.6 * size)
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

local function at_1440(list, v)
    return v * list.canvas.h / 1440
end

local WHITE = 0xFFFFFFFF

function List:back(x0, y0, x1, y1, alpha)
    local b = min(at_1440(self, Skin.BACK.border), (x1 - x0) / 3, (y1 - y0) / 3)
    nine(self, "soft", x0 - b / 2, y0 - b / 2, x1 + b / 2, y1 + b / 2, b, Skin.BACK.color, alpha)
end

function List:leather(x0, y0, x1, y1, alpha)
    local L = Skin.LEATHER
    local out = at_1440(self, L.edge)
    nine(self, "soft", x0 - out, y0 - out, x1 + out, y1 + out, at_1440(self, L.border), L.color, alpha)
    picture(self, "leather", 0, 0, x0, y0, x1 - x0, y1 - y0, faded(WHITE, alpha))
end

function List:corners(x0, y0, x1, y1, size, alpha)
    local V = Skin.CORNERS
    size = size or at_1440(self, V.size)
    local out, color = at_1440(self, V.out), faded(WHITE, alpha)
    picture(self, "line", 0, V.top_left, x0 - out, y0 - out, size, size, color)
    picture(self, "line", 0, V.bottom_right, x1 + out - size, y1 + out - size, size, size, color)
end

function List:rule(x0, x1, y, h, alpha)
    h = h or at_1440(self, Skin.RULE.h)
    picture(self, "line", 0, Skin.RULE.pattern, x0, y - h / 2, x1 - x0, h, faded(WHITE, alpha))
end

function List:line(x0, x1, y, alpha)
    local h = max(1, round(at_1440(self, Skin.LINE.h)))
    y = round(y)
    rect(self, x0, y, x1, y + h, faded(Skin.LINE.color, alpha))
end

function List:select(x0, y0, x1, y1, alpha)
    nine(self, "select", x0, y0, x1, y1, min(at_1440(self, Skin.SELECT.border), (y1 - y0) / 3, (x1 - x0) / 3), WHITE,
        alpha)
end

function List:crest(job, x, y, size, alpha)
    local C = Skin.CREST
    local n = math.tointeger(job)
    local pat = n ~= nil and n >= C.first and n <= C.last and n - C.first or C.unknown
    picture(self, "job", 0, pat, x, y, size, size, faded(WHITE, alpha))
end

function List:icon(name, x, y, size, color, alpha)
    local seq, pat = Skin.icon(name)
    if seq == nil or self.canvas.no_signs then return false end
    picture(self, "status", seq, pat, x, y, size, size, faded(color, alpha))
    return true
end

function List:gauge(x, y, w, h, share, color, alpha, bright)
    local a = share_of(alpha) * ((color >> 24) & 0xFF) / 255
    if a == 0 or not (w > 0) then return end
    local u = max(G.MIN_U, h / G.HEIGHT)
    local gx, gy, gw = round(x), round(y + h / 2 - G.FILL * u / 2), max(1, round(w))
    local fill = 0
    if share > 0 then fill = min(gw, max(round(G.MIN_FILL * u), round(gw * min(1, share)))) end
    local c = add(self, "gauge")
    c.x, c.y, c.w, c.u, c.fill, c.color, c.alpha = gx, gy, gw, u, fill, color & 0xFFFFFF, a
    c.bright = bright and max(0, min(1, bright)) or 1
end

-- Showing -------------------------------------------------------------------------------------------
-- An element here is the host's table; beside its own fields it keeps what was written to it last.

local function place(host, el, x, y)
    if el.x ~= x or el.y ~= y then
        el.x, el.y = x, y
        host:set(el, "Position", x, y)
    end
end

local function resize(host, el, w, h)
    if el.w ~= w or el.h ~= h then
        el.w, el.h = w, h
        host:set(el, "Size", w, h)
    end
end

local function box(host, el, x, y, w, h)
    place(host, el, x, y)
    resize(host, el, w, h)
end

local function paint(host, el, color)
    if el.color ~= color then
        el.color = color
        host:set(el, "Color", color)
    end
end

local function fade(host, el, alpha)
    if el.alpha ~= alpha then
        el.alpha = alpha
        host:set(el, "Fade", alpha)
    end
end

local function see(host, el, on)
    if el.seen ~= on then
        el.seen = on
        host:set(el, "Visible", on)
    end
end

local function order(host, el, n)
    if el.order ~= n then
        el.order = n
        host:set(el, "Priority", n)
    end
end

local function write_box(host, el, c)
    box(host, el, c.x, c.y, c.w, c.h)
    paint(host, el, c.color)
end

local function write_picture(host, el, c)
    if el.seq ~= c.seq or el.pat ~= c.pat then
        el.seq, el.pat = c.seq, c.pat
        host:set(el, "Pattern", c.seq, c.pat)
    end
    write_box(host, el, c)
end

local function text_kind(style)
    return {
        parts = 1,
        make = function(host) return host:add("Text") end,
        write = function(host, el, c, canvas)
            if el.style_h ~= canvas.h then
                el.style_h = canvas.h
                host:set(el, "Style", style, canvas.h)
            end
            if el.size ~= c.size then
                el.size = c.size
                host:set(el, "FontSize", c.size)
            end
            if el.w ~= c.w or el.h ~= c.h then
                el.w, el.h = c.w, c.h
                host:set(el, "Region", c.w, c.h)
            end
            if el.s ~= c.s then
                el.s = c.s
                host:set(el, "Message", c.s)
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

local function gradient_kind(setter)
    return {
        parts = 1,
        make = function(host) return host:add("Rect") end,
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
    return {
        parts = 10, kind = "Texture", art = name,
        make = function(host)
            local panel = host:add("Panel")
            for i = 1, 9 do
                local piece = host:add("Texture", name, panel)
                host:set(piece, "Pattern", 0, patterns[i])
                panel[i] = piece
            end
            return panel
        end,
        write = function(host, panel, c)
            place(host, panel, c.x, c.y)
            fade(host, panel, c.alpha)
            if panel.w ~= c.w or panel.h ~= c.h or panel.border ~= c.border then
                panel.w, panel.h, panel.border = c.w, c.h, c.border
                local b = c.border
                local mid_w, mid_h = c.w - 2 * b, c.h - 2 * b
                for i = 1, 9 do
                    local col, row = (i - 1) % 3, (i - 1) // 3
                    box(host, panel[i], col == 0 and 0 or col == 1 and b or b + mid_w,
                        row == 0 and 0 or row == 1 and b or b + mid_h, col == 1 and mid_w or b, row == 1 and mid_h or b)
                end
            end
            if panel.tint ~= c.color then
                panel.tint = c.color
                for i = 1, 9 do paint(host, panel[i], c.color) end
            end
        end,
    }
end

-- The bar's colour (0xBBGGRR) with its largest channel at `bright` (0..1), and an alpha.
local function lit(color, bright, alpha)
    local r, g, b = color & 0xFF, (color >> 8) & 0xFF, (color >> 16) & 0xFF
    local top = max(r, g, b)
    if top == 0 then r, g, b, top = 1, 1, 1, 1 end
    local k = bright * 255 / top
    return (alpha << 24) | (floor(b * k + 0.5) << 16) | (floor(g * k + 0.5) << 8) | floor(r * k + 0.5)
end

-- The boss's bar of the game: a panel with the dark base and the end mark; over them, cut to the filled part by a
-- mask, grey sparks under a layer of the bar's colour; a glow behind and a light at the end of the fill.
local GAUGE = { parts = 13 }

local function gauge_part(host, panel, kind, art, priority, mask)
    if not host:has(kind, art) or host:room() < 1 then return nil end
    local el = host:add(kind, art, panel)
    order(host, el, priority)
    if mask then host:set(el, "MaskType", mask) end
    return el
end

local function gauge_picture(host, panel, part, priority, mask)
    local el = gauge_part(host, panel, "Texture", "hud", priority, mask)
    if el then
        host:set(el, "Pattern", 0, part.pattern)
        paint(host, el, part.color or WHITE)
    end
    return el
end

function GAUGE.make(host)
    local p = host:add("Panel")
    local grey = gauge_part(host, p, "Panel", nil, 50)
    host:set(grey, "Saturation", 0.0)
    p.grey = grey
    p.mask = gauge_part(host, grey, "Rect", nil, 50, 2)
    paint(host, p.mask, WHITE)
    p.lights = gauge_part(host, grey, "Panel", nil, 40)
    p.core = gauge_part(host, p.lights, "Rect", nil, 5)
    paint(host, p.core, G.core.color)
    host:set(p.core, "BlendType", 1)
    p.tint = gauge_part(host, p, "Rect", nil, 60, 1)
    return p
end

-- What the bar has of the game's: the two frames lent by its bars and the pictures. One that comes late joins the bars
-- already made. True when one was added.
local function gauge_looks(host, p)
    if p.base and p.glow and p.tick and p.sparks and p.light then return false end
    local added = false
    if p.base == nil then
        p.base = gauge_part(host, p, "Copy", "base", 0, 1)
        if p.base then paint(host, p.base, G.base.color) end
        added = p.base ~= nil
    end
    if p.glow == nil then
        p.glow = gauge_part(host, p, "Copy", "glow", 20, 1)
        added = added or p.glow ~= nil
    end
    if p.tick == nil then
        p.tick = gauge_picture(host, p, G.tick, 1, 1)
        added = added or p.tick ~= nil
    end
    if p.sparks == nil then
        p.sparks = gauge_picture(host, p.lights, G.sparks, 0, 0)
        added = added or p.sparks ~= nil
    end
    if p.light == nil then
        p.light = gauge_picture(host, p, G.light, 100, 1)
        added = added or p.light ~= nil
    end
    return added
end

local function see_part(host, el, on)
    if el then see(host, el, on) end
end

function GAUGE.write(host, p, c)
    place(host, p, c.x, c.y)
    fade(host, p, c.alpha)
    if gauge_looks(host, p) then p.u = nil end
    local u, w, fill = c.u, c.w, c.fill
    if p.u == u and p.w == w and p.fill == fill and p.tinted == c.color and p.bright == c.bright then return end
    p.u, p.w, p.fill, p.tinted, p.bright = u, w, fill, c.color, c.bright
    if p.base then box(host, p.base, -G.base.out * u, -G.base.out * u, w + 2 * G.base.out * u, G.base.h * u) end
    if p.tick then box(host, p.tick, w + G.tick.x * u, G.tick.y * u, G.tick.w * u, G.tick.h * u) end
    local filled = fill > 0
    see_part(host, p.glow, filled)
    see_part(host, p.grey, filled)
    see_part(host, p.tint, filled)
    see_part(host, p.light, filled)
    if not filled then return end
    local h = G.FILL * u
    if p.glow then
        box(host, p.glow, -G.glow.out * u, (h - G.glow.h * u) / 2, fill + 2 * G.glow.out * u, G.glow.h * u)
        paint(host, p.glow, lit(c.color, G.glow.bright * c.bright, G.glow.alpha))
    end
    box(host, p.mask, 0, 0, fill, h)
    if p.sparks then
        local S = G.sparks
        box(host, p.sparks, S.x * u, S.y * u, S.w * u, S.h * u)
        local long = w > S.reach * u
        if long and p.sparks2 == nil then p.sparks2 = gauge_picture(host, p.lights, S, 0, 0) end
        if p.sparks2 then
            see(host, p.sparks2, long)
            if long then box(host, p.sparks2, (S.x + S.w) * u, S.y * u, S.w * u, S.h * u) end
        end
    end
    box(host, p.core, 0, G.core.y * u, fill, G.core.h * u)
    box(host, p.tint, 0, 0, fill, h)
    paint(host, p.tint, lit(c.color, c.bright, G.tint.alpha))
    if p.light then
        local lw = min(G.light.w * u, fill)
        box(host, p.light, fill - lw, 0, lw, h)
    end
end

local KINDS = {
    rect = { parts = 1, make = function(host) return host:add("Rect") end, write = write_box },
    across = gradient_kind("Across"),
    down = gradient_kind("Down"),
    turned = {
        parts = 1,
        make = function(host)
            local el = host:add("Rect")
            host:set(el, "ControlPoint", 5)
            return el
        end,
        write = function(host, el, c)
            if el.turn ~= c.turn then
                el.turn = c.turn
                host:set(el, "Rotation", c.turn)
            end
            write_box(host, el, c)
        end,
    },
    text_hud = text_kind("hud"), text_menu = text_kind("menu"), text_number = text_kind("number"),
    job = picture_kind("job"), line = picture_kind("line"), status = picture_kind("status"),
    soft = nine_kind("soft"), select = nine_kind("select"),
    leather = {
        parts = 1, kind = "Copy", art = "leather",
        make = function(host) return host:add("Copy", "leather") end,
        write = write_box,
    },
    gauge = GAUGE,
}

-- The canvas ----------------------------------------------------------------------------------------

function Canvas.new(o)
    local self = setmetatable({ px = o.px, width = o.width, h = DISPLAY_H, pools = {}, line_up = {} }, Canvas)
    self.taking = { back = { n = 0 }, window = { n = 0 } }
    self.shown = { back = { n = 0 }, window = { n = 0 } }
    for _, layer in ipairs(LAYERS) do
        self[layer] = setmetatable({ native = true, canvas = self, buf = self.taking[layer] }, List)
    end
    self:forget()
    return self
end

function Canvas:text_width(s, px)
    return self.width(s) * px * FONT_K
end

function Canvas:begin(h)
    self.h = h or self.h
    for _, layer in ipairs(LAYERS) do
        local buf = self.taking[layer]
        buf.n = 0
        self[layer].buf = buf
    end
end

function Canvas:publish()
    self.taking, self.shown = self.shown, self.taking
    -- the lists leave the frame handed over: a call that comes before the next begin would still get into it
    for _, layer in ipairs(LAYERS) do self[layer].buf = self.taking[layer] end
    self.framed, self.whole = true, false
end

function Canvas:has_frame()
    return self.framed == true
end

function Canvas:clear()
    self.framed = false
end

function Canvas:forget()
    for _, layer in ipairs(LAYERS) do self.pools[layer] = {} end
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
        local c = buf[i]
        local pool = pools[c.kind]
        local kind, n = KINDS[c.kind], pool.used + 1
        local el = pool[n]
        if el == nil then
            el = left_over(self, layer, c.kind)
            if el ~= nil then pool[n] = el else el = make(self, host, pool, kind, n) end
        end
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

function Canvas:apply(host)
    if self.generation ~= host.generation then
        self:forget()
        self.generation = host.generation
    end
    if self.whole or not self.framed then return self.whole end
    self.left, self.whole = MAKE_A_TICK, true
    self.no_signs = not host:has("Texture", "status")
    for _, layer in ipairs(LAYERS) do count(self, layer) end
    for _, layer in ipairs(LAYERS) do show_layer(self, host, layer) end
    return self.whole
end

return Canvas
