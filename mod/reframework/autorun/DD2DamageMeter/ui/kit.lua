-- Drawing helpers of the mod's screen, and the colours of the characters for the other ui files: text at a font size,
-- measuring and fitting, rectangles, the game's bar. No game logic and no texts of its own. The lists it draws on
-- (ui/gfx.lua) do not clip.
--
--   Kit.actor_color(kind, job, shade) -> ImU32   a character's colour, as the bars of the meter
--   Kit.bar_bright(kind, shade) -> number   how bright a bar of his is: the game's bar makes every colour equally
--                bright; less than 1 for the darker shade of a vocation
--   Kit.tint(color, t) -> ImU32   color towards white (t > 0) or black (t < 0) by |t| (0..1), its alpha kept
--   Kit.mix(color, other, t) -> ImU32   color t (0..1) of the way to `other`, its own alpha kept
--   Kit.new{ dl, x, y, scale } -> k   a kit whose corner is at x, y
--     fields k.x, k.y, k.px (the base font size, 14 px times scale), k.scale, k.dl
--   k:text(x, y, color, s, px, narrow)   narrow: how much of their width its letters have (default 1)
--   k:width(s, px) -> number; k:fit(s, w, px, mark) -> s cut with `mark` (default "..") to be at most w wide
--                        ("" when not even the mark fits); whole also when it is wider by a rounding error, so that the
--                        width measured of a text is always room enough for it
--   k:rect(x0, y0, x1, y1, color, rounding)
--   k:bar(x, y, w, h, color, share, alpha, bright)   the game's bar in `color`, share (0..1) of it full, at `alpha`
--                        (0..1, default 1), `bright` as Kit.bar_bright gives it (default 1)
-- Positions, widths and px are pixels on screen.
-- The widths measured are forgotten with another epoch of the drawing (Gfx.epoch), and by Kit.reset().
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")

local Kit = {}

local C = Overlay.COLORS
local PARTY = { player = true, pawn = true }

function Kit.actor_color(kind, job, shade)
    if PARTY[kind] then return Overlay.shade(C.vocation[job] or C.unknown, shade) end
    if kind == "ally" then return C.ally end
    if kind == "other" then return C.other end
    return C.enemy
end

function Kit.bar_bright(kind, shade)
    return PARTY[kind] and Overlay.brightness(shade) or 1
end

function Kit.mix(color, other, t)
    t = math.max(0, math.min(1, tonumber(t) or 0))
    local out = color & 0xFF000000
    for shift = 0, 16, 8 do
        local v, w = (color >> shift) & 0xFF, (other >> shift) & 0xFF
        out = out | (math.floor(v + (w - v) * t + 0.5) << shift)
    end
    return out
end

function Kit.tint(color, t)
    t = math.max(-1, math.min(1, tonumber(t) or 0))
    return Kit.mix(color, t > 0 and 0xFFFFFFFF or 0xFF000000, math.abs(t))
end

local FONT_SIZE = 14
local STYLE = "menu"    -- how its texts are drawn (native/skin.lua)
local MAX_WIDTHS = 4000 -- texts measured before the width cache starts over
-- The texts' widths are fractions of a pixel: what is left of a sum of them, added up in another order, can be short of
-- a text by the last digits of a float. Fitting overlooks this much.
local SLACK = 0.01

-- Text widths by font size, and the epoch of the drawing they belong to.
local widths, n_widths
local epoch

function Kit.reset()
    widths, n_widths = {}, 0
    epoch = Gfx.epoch()
end
Kit.reset()

local K = {}
K.__index = K

function Kit.new(o)
    if epoch ~= Gfx.epoch() then Kit.reset() end
    local scale = o.scale or 1
    return setmetatable({
        dl = o.dl, x = o.x, y = o.y, scale = scale, px = FONT_SIZE * scale,
    }, K)
end

function K:text(x, y, color, s, px, narrow)
    if s == nil or s == "" then return end
    self.dl:text(x, y, color, s, px or self.px, STYLE, nil, nil, narrow)
end

function K:width(s, px)
    if s == nil or s == "" then return 0 end
    px = px or self.px
    local by = widths[px]
    if not by then
        by = {}
        widths[px] = by
    end
    local w = by[s]
    if not w then
        w = Gfx.text_width(s, px, STYLE)
        if n_widths >= MAX_WIDTHS then
            widths, n_widths = { [px] = {} }, 0
            by = widths[px]
        end
        by[s] = w
        n_widths = n_widths + 1
    end
    return w
end

function K:fit(s, max_w, px, mark)
    mark = mark or ".."
    if s == nil or s == "" then return "" end
    max_w = max_w + SLACK
    if self:width(s, px) <= max_w then return s end
    local n = utf8.len(s)
    if not n then return s end
    local function cut(keep) return s:sub(1, utf8.offset(s, keep + 1) - 1) .. mark end
    local lo, hi = 0, n - 1
    while lo < hi do
        local mid = (lo + hi + 1) // 2
        if self:width(cut(mid), px) <= max_w then lo = mid else hi = mid - 1 end
    end
    local short = cut(lo)
    if lo == 0 and self:width(short, px) > max_w then return "" end
    return short
end

-- Positions handed to the draw list: filled anew for each call (the binding copies them).
local P, Q = { 0, 0 }, { 0, 0 }

function K:rect(x0, y0, x1, y1, color, rounding)
    if not (x1 > x0 and y1 > y0) then return end
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    self.dl:add_rect_filled(P, Q, color, rounding or 0, 0)
end

function K:bar(x, y, w, h, color, share, alpha, bright)
    if w <= 0 then return end
    self.dl:gauge(x, y, w, h, math.max(0, math.min(1, tonumber(share) or 0)), color, alpha, bright)
end

return Kit
