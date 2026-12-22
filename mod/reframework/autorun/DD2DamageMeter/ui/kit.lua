-- Drawing helpers of the journal window (ui/journal.lua, its pen ui/journal_pen.lua) and the settings window
-- (ui/settings_window.lua), and the colours and small shapes of the other ui files: a window (a dark panel of its own),
-- text at a font size, measuring and fitting, rectangles, bars, buttons, and pieces laid out one under another over
-- pages. Draws on an imgui draw list with REFramework's binding; no game logic and no texts of its own.
-- Two looks: REFramework's imgui, and the game's own menus when the game draws the mod (ui/gfx.lua, k.native): leather
-- with vines in two corners in place of the panel, plain text with bronze lines in place of bands and boxes, the
-- game's bar for a share, the menu's light for a selection. The same calls draw both; what is said below of a look is
-- of imgui's unless it names the game's ("native:"). The native lists do not clip, so nothing may be drawn outside of
-- the window there.
--
--   Kit.panel{ name, place, fill, missing, actions } -> err   one frame of a window with the mod's look, under
--                pcall: place() -> x, y, w, h, scale (inside the protection); then the window there (imgui paints
--                no background or border; no mouse while the REFramework menu is closed; its content as its size
--                when set_next_window_size is missing), the font size 14 × scale pushed, the dark panel with its 1 px
--                edge on the background draw list, and fill(k, frame): k a kit over the window (interactive with the
--                menu open, its actions `actions`), frame a kit on the background list (or k). Never raises:
--                whatever was begun (window, font sizes, colour) is ended again; err = nil or the message. A window
--                that could not begin leaves its place and size to an empty window, not to the next one begun.
--                native: the leather with its vines (o.vine: their size as a share of the window's width) goes under
--                what fill drew, as tall as the height fill returned (h when it returned none), and frame is k. What
--                an error means for the look is the caller's to say (main/draw_failed.lua), who knows the part's name
--   Kit.vines(share, w, h) -> { size, top, left, right, bottom }   the vines of a window w wide (h high, or nil): their
--                size and how far they reach in from each edge of the window: what is drawn stays inside of that
--   Kit.try(missing, name, ...) -> ok, result   imgui[name](...) under pcall; false when it is missing or fails,
--                and then noted in `missing` (a set) and not tried again
--   Kit.display_size(missing) -> w, h | nil   the display's size (get_display_size through Kit.try)
--   Kit.diamond(missing, dl, cx, cy, r, color)   a filled diamond centred at (cx, cy) on the draw list dl, r from its
--                centre to each corner; a square when imgui's quads are missing (noted in `missing` as
--                add_quad_filled). native: an error goes to the caller, the look is given up for it
--   Kit.round(v) -> the nearest whole number
--
--   Kit.COLORS   Overlay.COLORS plus panel, border, ok, mid, selected, hover (all ImU32), and faint (native: a menu
--                entry that is not the current one). native: text, dim and mid are drawn as the game's own menu white
--                and beiges (k:text)
--   Kit.actor_color(kind, job, shade) -> ImU32   a character's colour, as the bars of the meter window
--   Kit.bar_bright(kind, shade) -> number   how bright a bar of his is where the game draws it, which makes every
--                colour equally bright: less than 1 for the darker shade of a vocation
--   Kit.actor_text(kind, job, shade) -> ImU32   that colour for a name on the panel: a party member's lighter, an
--                enemy's light purple, an ally's and Other's grey (C.dim)
--   Kit.tint(color, t) -> ImU32   color towards white (t > 0) or black (t < 0) by |t| (0..1), its alpha kept
--   Kit.mix(color, other, t) -> ImU32   color t (0..1) of the way to `other`, its own alpha kept
--   Kit.new{ dl, x, y, w, h, scale, interactive, actions, page, started } -> k
--     fields k.x, k.y, k.w, k.h, k.px (the base font size, 14 px times scale), k.scale, k.page, k.interactive,
--     k.actions (where a drawer puts what its buttons did), k.dl. The caller has pushed the font size k.px;
--     `started` counts the font sizes the kit pushes ({ fonts = n }), so a failure can pop them.
--     k.native: the game draws; k.edge: on screen, what the thin line under a row takes of its height there
--   k:unit(h, draw) -> page   a piece h high under the previous one: draw(x, y, w) runs when the piece falls on
--                             k.page, else it is only counted; a piece that does not fit starts the next page
--   k:fits(h) -> boolean      whether a piece h high would go on under the previous one (false: it starts a page)
--   k:pages() -> integer      pages taken so far (at least 1); k:height() -> the height used on the last page
--   k:sub{ x, y, w, h, page } -> k   a kit over another area (missing fields: this kit's), nothing used yet
--   k:text(x, y, color, s, px); k:width(s, px) -> number; k:fit(s, w, px, mark) -> s cut with `mark` (default "..") to
--                        be at most w wide ("" when not even the mark fits). native: whole also when it is wider by a
--                        rounding error, so that the width measured of a text is always room enough for it
--   k:rect(x0, y0, x1, y1, color, rounding)
--   k:line(x0, x1, y)    a thin line across, y its top; native: the menu's bronze line
--   k:rule(x0, x1, y, h)   native only: the game's ornamental line, y its middle
--   k:selected(x0, y0, x1, y1, mark, alpha)   what is selected: lighter, a 3 px mark of the colour `mark` at its left;
--                        native: the menu's light, at `alpha` (0..1, default 1)
--   k:bar(x, y, w, h, color, share, alpha, bright)   a dark track and its coloured part share (0..1), at least 2 px of
--                        it; native: the game's bar in `color`, at `alpha` (0..1, default 1), `bright` as
--                        Kit.bar_bright gives it (default 1)
--   k:band(block, title, total)   a unit: 4 px, then the 20 px band: dark, fading out to the right, a mark and the
--                        title in the block's colours (block: a key of COLORS.block, or { mark, title } colours).
--                        native: the title and the total over a thin line
--   k:button(id, x, y, w, h) -> boolean   an invisible button, lighter while hovered; false unless interactive
--   k:glyph(id, g, x, y, w, h) -> boolean   the glyph g centred in the box, a button with the menu open (dim without)
--   Kit.FONT_SIZE        the base font size at scale 1; Kit.ROW_H, Kit.BAND_H the heights of a row and of a band's unit
--                        (its gap above included) at scale 1; Kit.NATIVE = { ROW_H, BAND_H } the native look's
-- Positions, widths and px are pixels on screen; the kit's own sizes are at scale 1 times k.scale.
-- Kit.missing() -> { name } the draw-list calls found missing (the gradient), Kit.reset() forgets them and the widths;
-- so does another epoch of the drawing (Gfx.epoch: the look changed, or a width).
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")

local imgui = Gfx.imgui

local Kit = {}

-- ImU32 colours are 0xAABBGGRR; `abgr` takes the usual 0xRRGGBB and an alpha of 0..255.
local function abgr(rgb, alpha)
    alpha = alpha or 255
    local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return (alpha << 24) | (b << 16) | (g << 8) | r
end

local C = {}
for key, value in pairs(Overlay.COLORS) do C[key] = value end
C.panel = abgr(0x171414, 250) -- nearly opaque: the game's own menus do not show through
C.border = abgr(0x4A3A2C)
C.ok = abgr(0x9FD07A)
C.mid = abgr(0xCFC7B8)
C.selected = abgr(0xFFFFFF, 18) -- a selected row, lighter than the panel
C.hover = abgr(0xFFFFFF, 24)    -- a button under the mouse
C.faint = abgr(0xECD6B6, 0x99)  -- native: a menu entry that is not the current one
Kit.COLORS = C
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

local TEXT_TINT = 0.4 -- a party member's name: its colour this much towards white, to read on the dark panel

function Kit.actor_text(kind, job, shade)
    if PARTY[kind] then return Kit.tint(Kit.actor_color(kind, job, shade), TEXT_TINT) end
    if kind == "enemy" then return C.enemy_label end
    return C.dim
end

-- Sizes at scale 1.
local FONT_SIZE = 14
local ROW_H = 20
local BAND_H, BAND_GAP = 20, 4
local BAND_SOLID = 0.65 -- the band is solid over this share of its width, then fades out
local MARK_W = 3
local INDENT = 8        -- where a band's title starts
Kit.FONT_SIZE = FONT_SIZE
Kit.ROW_H, Kit.BAND_H = ROW_H, BAND_GAP + BAND_H
local FADE_STEPS = 4
local SEL_MARK = 3
local MAX_WIDTHS = 4000 -- texts measured before the width cache starts over

-- The native look, sizes at scale 1 in the proportions of the game's own menus.
local NATIVE = { ROW_H = 26, BAND_H = 34 }
Kit.NATIVE = NATIVE
local N_BAND_TEXT, N_BAND_LINE = 17, 30     -- a band: its title's middle and its line, from the unit's top
local N_HOVER = 0.35                         -- the menu's light on what the mouse is over
-- The game's text widths are fractions of a pixel (imgui's are whole ones): what is left of a sum of them, added up in
-- another order, can be short of a text by the last digits of a float. Fitting overlooks this much.
local N_SLACK = 0.01
-- The text colours as the game's menus have them.
local INK = { [C.text] = 0xFFF3FBFF, [C.dim] = 0xC8B6D6EC, [C.mid] = 0xE6D4E8F5 }
-- How far the vines' leaves reach from the window's edges, as shares of the picture's size (measured in the game).
local VINE_TOP, VINE_LEFT, VINE_RIGHT, VINE_BOTTOM = 0.185, 0.215, 0.29, 0.14
local VINE_MAX_H = 0.75                      -- the vines of a low window are at most this share of its height

-- Text widths by font size, the draw-list calls found missing, and the epoch of the drawing they belong to.
local widths, n_widths
local missing
local epoch

function Kit.reset()
    widths, n_widths = {}, 0
    missing = {}
    epoch = Gfx.epoch()
end
Kit.reset()

-- Another epoch: other widths, and a call missing under one look can be there under the other.
local function refresh()
    if epoch ~= Gfx.epoch() then Kit.reset() end
end

function Kit.missing()
    refresh()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local K = {}
K.__index = K

-- `cur`: where the next piece goes (at: its page, cy: its offset on that page).
function Kit.new(o)
    refresh()
    local scale = o.scale or 1
    local native = Gfx.native()
    return setmetatable({
        native = native, edge = math.max(2, math.floor(2 * scale + 0.5)),
        dl = o.dl, x = o.x, y = o.y, w = o.w, h = o.h, scale = scale, px = FONT_SIZE * scale,
        interactive = o.interactive == true, actions = o.actions or {}, page = o.page or 1,
        started = o.started or { fonts = 0 }, cur = { at = 1, cy = 0 },
    }, K)
end

function K:sub(o)
    return Kit.new({
        dl = self.dl, x = o.x or self.x, y = o.y or self.y, w = o.w or self.w, h = o.h or self.h,
        scale = self.scale, interactive = self.interactive, actions = self.actions,
        page = o.page or self.page, started = self.started,
    })
end

function K:unit(h, draw)
    local cur = self.cur
    if cur.cy > 0 and cur.cy + h > self.h then
        cur.at, cur.cy = cur.at + 1, 0
    end
    local page = cur.at
    if draw and page == self.page then draw(self.x, self.y + cur.cy, self.w) end
    cur.cy = cur.cy + h
    return page
end

function K:fits(h)
    local cur = self.cur
    return cur.cy == 0 or cur.cy + h <= self.h
end

function K:pages()
    return self.cur.at
end

function K:height()
    return self.cur.cy
end

-- Runs fn at the font size px (pushed unless it is the base one, and counted so that a failure pops it).
local function at_size(self, px, fn, ...)
    if px == self.px then return fn(...) end
    imgui.push_font_size(px)
    self.started.fonts = self.started.fonts + 1
    local r = fn(...)
    imgui.pop_font_size()
    self.started.fonts = self.started.fonts - 1
    return r
end

-- Positions handed to the draw list: filled anew for each call (the binding copies them).
local P, Q = { 0, 0 }, { 0, 0 }

local function add_text(dl, x, y, color, s)
    P[1], P[2] = x, y
    dl:add_text(P, color, s)
end

function K:text(x, y, color, s, px)
    if s == nil or s == "" then return end
    if self.native then
        self.dl:text(x, y, INK[color] or color, s, px or self.px, "menu")
        return
    end
    at_size(self, px or self.px, add_text, self.dl, x, y, color, s)
end

local function measure(s)
    return imgui.calc_text_size(s).x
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
        w = at_size(self, px, measure, s)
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
    if self.native then max_w = max_w + N_SLACK end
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

function K:rect(x0, y0, x1, y1, color, rounding)
    if not (x1 > x0 and y1 > y0) then return end
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    self.dl:add_rect_filled(P, Q, color, rounding or 0, 0)
end

function K:line(x0, x1, y)
    if x1 <= x0 then return end
    if self.native then self.dl:line(x0, x1, y) else self:rect(x0, y, x1, y + 1, C.border) end
end

function K:rule(x0, x1, y, h)
    if self.native and x1 > x0 then self.dl:rule(x0, x1, y, h) end
end

function K:selected(x0, y0, x1, y1, mark, alpha)
    if self.native then
        if x1 > x0 and y1 > y0 then self.dl:select(x0, y0, x1, y1, alpha) end
        return
    end
    self:rect(x0, y0, x1, y1, C.selected)
    if mark then self:rect(x0, y0, x0 + math.max(1, math.floor(SEL_MARK * self.scale + 0.5)), y1, mark) end
end

-- The band fades out from `color` at its left to clear at its right; in steps of falling alpha when the gradient
-- call is missing (it is not tried again until Kit.reset).
local function gradient(dl, color, clear)
    dl:add_rect_filled_multi_color(P, Q, color, clear, clear, color)
end

local function fade(self, x0, y0, x1, y1, color)
    if x1 <= x0 then return end
    local clear = color & 0xFFFFFF
    if not missing.add_rect_filled_multi_color then
        P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
        if pcall(gradient, self.dl, color, clear) then return end
        missing.add_rect_filled_multi_color = true
    end
    local alpha, step = color >> 24, (x1 - x0) / FADE_STEPS
    for i = 1, FADE_STEPS do
        local a = math.floor(alpha * (FADE_STEPS - i + 0.5) / FADE_STEPS + 0.5)
        self:rect(x0 + (i - 1) * step, y0, x0 + i * step, y1, (a << 24) | clear)
    end
end

function K:bar(x, y, w, h, color, share, alpha, bright)
    if w <= 0 then return end
    share = math.max(0, math.min(1, tonumber(share) or 0))
    if self.native then
        self.dl:gauge(x, y, w, h, share, color, alpha, bright)
        return
    end
    self:rect(x, y, x + w, y + h, C.track)
    if share > 0 then self:rect(x, y, x + math.min(w, math.max(2, w * share)), y + h, color) end
end

local function band_native(self, colors, title, total)
    local s = self.scale
    self:unit(NATIVE.BAND_H * s, function(x, y, w)
        local middle, right = y + N_BAND_TEXT * s, x + w
        local ty = middle - self.px / 2
        local tw = self:width(total)
        self:text(x, ty, colors.title, self:fit(title, right - x - tw - 2 * INDENT * s))
        self:text(right - tw, ty, C.text, total)
        self:line(x, right, y + N_BAND_LINE * s)
    end)
end

function K:band(block, title, total)
    local s = self.scale
    if self.native then
        return band_native(self, type(block) == "table" and block or C.block[block] or C.block.other, title, total)
    end
    self:unit((BAND_GAP + BAND_H) * s, function(x, y, w)
        local colors = type(block) == "table" and block or C.block[block] or C.block.other
        local h = BAND_H * s
        y = y + BAND_GAP * s
        local xs = x + w * BAND_SOLID
        self:rect(x, y, xs, y + h, C.band)
        fade(self, xs, y, x + w, y + h, C.band)
        self:rect(x, y, x + math.max(1, math.floor(MARK_W * s + 0.5)), y + h, colors.mark)
        local ty = y + (h - self.px) / 2
        local tw = self:width(total)
        local pad = INDENT * s
        self:text(x + pad, ty, colors.title, self:fit(title, w - tw - 3 * pad))
        self:text(x + w - pad - tw, ty, C.text, total)
    end)
end

-- `id` must be unique within the window (imgui tells buttons apart by it).
function K:button(id, x, y, w, h)
    if not self.interactive then return false end
    imgui.set_cursor_screen_pos({ x, y })
    local clicked = imgui.invisible_button(id, { math.max(1, w), math.max(1, h) })
    if imgui.is_item_hovered() then
        if self.native then self:selected(x, y, x + w, y + h, nil, N_HOVER)
        else self:rect(x, y, x + w, y + h, C.hover) end
    end
    return clicked == true
end

function K:glyph(id, g, x, y, w, h)
    local clicked = self:button(id, x, y, w, h)
    self:text(x + (w - self:width(g)) / 2, y + (h - self.px) / 2, self.interactive and C.text or C.dim, g)
    return clicked
end

function Kit.vines(share, w, h)
    local size = share * w
    if h then size = math.min(size, VINE_MAX_H * h) end
    return { size = size, top = VINE_TOP * size, left = VINE_LEFT * size, right = VINE_RIGHT * size,
             bottom = VINE_BOTTOM * size }
end

-- The window --------------------------------------------------------------------------------------

-- ImGuiWindowFlags values of ImGui 1.92.0.
local WIN_NO_TITLE_BAR = 1
local WIN_NO_RESIZE = 2
local WIN_NO_MOVE = 4
local WIN_NO_SCROLLBAR = 8
local WIN_NO_SCROLL_WITH_MOUSE = 16
local WIN_NO_COLLAPSE = 32
local WIN_ALWAYS_AUTO_RESIZE = 64
local WIN_NO_BACKGROUND = 128
local WIN_NO_SAVED_SETTINGS = 256
local WIN_NO_MOUSE_INPUTS = 512
local WIN_NO_FOCUS_ON_APPEARING = 4096
local WIN_NO_BRING_TO_FRONT_ON_FOCUS = 8192
local WIN_NO_NAV = 196608 -- NoNavInputs | NoNavFocus
local COND_ALWAYS = 1     -- ImGuiCond_Always
local COL_BORDER = 5      -- ImGuiCol_Border

-- imgui paints no background and no border: the panel is the window's own.
local WINDOW_FLAGS = WIN_NO_TITLE_BAR | WIN_NO_RESIZE | WIN_NO_MOVE | WIN_NO_SCROLLBAR | WIN_NO_SCROLL_WITH_MOUSE
    | WIN_NO_COLLAPSE | WIN_NO_BACKGROUND | WIN_NO_SAVED_SETTINGS | WIN_NO_FOCUS_ON_APPEARING
    | WIN_NO_BRING_TO_FRONT_ON_FOCUS
-- With the REFramework menu closed the mouse goes to the game.
local CLICK_THROUGH_FLAGS = WIN_NO_MOUSE_INPUTS | WIN_NO_NAV
local WINDOW_PADDING = 8 -- imgui's, around the content of a window that sizes itself
local VINE_SHARE = 0.145 -- the vines' size as a share of the window's width when it says none
-- An empty window that takes the place and size given to a window that then could not begin.
local SPARE = "DD2DamageMeter spare"

function Kit.round(v)
    return math.floor(v + 0.5)
end

function Kit.try(missing, name, ...)
    if missing[name] then return false end
    local fn = imgui[name]
    if type(fn) == "function" then
        local ok, r = pcall(fn, ...)
        if ok then return true, r end
    end
    missing[name] = true
    return false
end

function Kit.display_size(missing)
    local ok, d = Kit.try(missing, "get_display_size")
    if ok and (type(d) == "table" or type(d) == "userdata") then
        local w, h = d.x, d.y
        if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then return w, h end
    end
    return nil
end

-- The corners handed to the draw list: filled anew for each call (the binding copies them).
local TOP, RIGHT, BOTTOM, LEFT = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }

function Kit.diamond(missing, dl, cx, cy, r, color)
    if not missing.add_quad_filled then
        TOP[1], TOP[2], RIGHT[1], RIGHT[2] = cx, cy - r, cx + r, cy
        BOTTOM[1], BOTTOM[2], LEFT[1], LEFT[2] = cx, cy + r, cx - r, cy
        if Gfx.native() then return dl:add_quad_filled(TOP, RIGHT, BOTTOM, LEFT, color) end
        if pcall(dl.add_quad_filled, dl, TOP, RIGHT, BOTTOM, LEFT, color) then return end
        missing.add_quad_filled = true
    end
    local h = r * 0.75
    TOP[1], TOP[2], BOTTOM[1], BOTTOM[2] = cx - h, cy - h, cx + h, cy + h
    dl:add_rect_filled(TOP, BOTTOM, color)
end

-- The imgui part of a frame. Notes in `started` what it has begun (`placed`: the place and size given, `fonts`: the
-- font sizes pushed), so that Kit.panel can end it again if anything raises half way.
local function panel_frame(o, started)
    local x, y, w, h, scale = o.place()
    local interactive = reframework:is_drawing_ui()
    -- no border either; Begin reads the colour, so it can be popped right after it
    imgui.push_style_color(COL_BORDER, 0)
    started.colour = true
    -- the place and size right before Begin, which takes them
    imgui.set_next_window_pos({ x, y }, COND_ALWAYS, { 0, 0 })
    started.placed = true
    local sized = Kit.try(o.missing, "set_next_window_size", { w, h }, COND_ALWAYS)
    local flags = WINDOW_FLAGS | (interactive and 0 or CLICK_THROUGH_FLAGS) | (sized and 0 or WIN_ALWAYS_AUTO_RESIZE)
    imgui.begin_window(o.name, nil, flags)
    started.window = true
    imgui.pop_style_color(1)
    started.colour = false
    imgui.push_font_size(FONT_SIZE * scale)
    started.fonts = started.fonts + 1

    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = x, y = y, w = w, h = h, scale = scale,
        interactive = interactive, actions = o.actions, started = started })
    -- the panel on the background layer (under every window, not clipped to this one)
    local get_bg = imgui.get_background_draw_list
    local bg = type(get_bg) == "function" and get_bg() or nil
    if k.native then
        -- the background list lies under the window's whichever is drawn on first: the leather comes last, as tall as
        -- what is on it (h is what the window held a frame ago, and nothing clips to it here)
        local height = o.fill(k, k) or h
        bg:leather(x, y, x + w, y + height)
        bg:corners(x, y, x + w, y + height, Kit.vines(o.vine or VINE_SHARE, w, height).size)
    else
        local frame = bg and Kit.new({ dl = bg, x = x, y = y, w = w, h = h, scale = scale, started = started }) or k
        frame:rect(x, y, x + w, y + h, C.panel)
        frame:rect(x, y, x + w, y + 1, C.border)
        frame:rect(x, y + h - 1, x + w, y + h, C.border)
        frame:rect(x, y + 1, x + 1, y + h - 1, C.border)
        frame:rect(x + w - 1, y + 1, x + w, y + h - 1, C.border)
        o.fill(k, frame)
    end
    -- a window that sizes itself (no set_next_window_size): its content is the whole window
    if not sized then
        local p = WINDOW_PADDING
        imgui.set_cursor_screen_pos({ x + p, y + p })
        imgui.item_size({ x + p, y + p }, { x + w - p, y + h - p })
    end
end

function Kit.panel(o)
    local started = { fonts = 0 }
    local ok, err = pcall(panel_frame, o, started)
    -- end what was begun, innermost first; a failing end must not hide the first error
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    if started.placed and not started.window then
        -- the border colour is still pushed: the empty window has no visible edge either
        if pcall(imgui.begin_window, SPARE, nil, WINDOW_FLAGS | CLICK_THROUGH_FLAGS) then pcall(imgui.end_window) end
    end
    if started.colour then pcall(imgui.pop_style_color, 1) end
    if started.window then pcall(imgui.end_window) end
    return (not ok) and tostring(err) or nil
end

return Kit
