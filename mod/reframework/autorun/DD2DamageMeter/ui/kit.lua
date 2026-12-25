-- Drawing helpers of the mod's windows and of its full screen, and the colours of the characters for the other ui
-- files: a window on the leather of the game's menus, text at a font size, measuring and fitting, rectangles, the
-- game's bar, buttons. No game logic and no texts of its own. The lists it draws on (ui/gfx.lua) do not clip, so
-- nothing may be drawn outside of the window.
--
--   Kit.panel{ name, place, fill, missing, actions, soft, vine, over } -> err   one frame of a window, under pcall:
--                place() -> x, y, w, h, scale (inside the protection); then a window of imgui's there, unseen, by which
--                the mouse is read while the REFramework menu is open; then fill(k): k a kit over the window (its
--                actions `actions`), and under what it drew the leather with vines in two corners (vine: their size as
--                a share of the window's width), as tall as the height fill returned (h when it returned none). Never
--                raises: whatever was begun is ended again; err = nil or the message. A window that could not begin
--                leaves its place and size to an empty window, not to the next one begun. missing: a set; the window
--                has its content as its size when it says that imgui has no set_next_window_size, which is noted there
--                soft: 0..1: no leather but a soft dark backdrop, that dark, which reaches a little past the window:
--                for a line of words over the scene
--                over: the window lies on another window of the mod drawn before it (the meter), whose texts must not
--                show through: its leather is on its own list, h high
--   Kit.introduce(name)   has imgui know the window `name` from now on, without anything to see or to click. The mod's
--                windows all lie under REFramework's menu and never come forward on a click
--                (NoBringToFrontOnFocus); among themselves the one imgui knew first is in front for the mouse, for as
--                long as the game runs
--   Kit.display_size() -> w, h | nil   Gfx.display's
--   Kit.diamond(_, dl, cx, cy, r, color)   SceneText.diamond's
--   Kit.round(v) -> the nearest whole number
--
--   Kit.actor_color(kind, job, shade) -> ImU32   a character's colour, as the bars of the meter
--   Kit.bar_bright(kind, shade) -> number   how bright a bar of his is: the game's bar makes every colour equally
--                bright; less than 1 for the darker shade of a vocation
--   Kit.tint(color, t) -> ImU32   color towards white (t > 0) or black (t < 0) by |t| (0..1), its alpha kept
--   Kit.mix(color, other, t) -> ImU32   color t (0..1) of the way to `other`, its own alpha kept
--   Kit.new{ dl, x, y, w, h, scale, interactive, actions } -> k
--     fields k.x, k.y, k.w, k.h, k.px (the base font size, 14 px times scale), k.scale, k.interactive, k.actions (where
--     a drawer puts what its buttons did), k.dl; k.native: true, for the pen (ui/journal_pen.lua)
--   k:text(x, y, color, s, px); k:width(s, px) -> number; k:fit(s, w, px, mark) -> s cut with `mark` (default "..") to
--                        be at most w wide ("" when not even the mark fits); whole also when it is wider by a rounding
--                        error, so that the width measured of a text is always room enough for it
--   k:rect(x0, y0, x1, y1, color, rounding)
--   k:bar(x, y, w, h, color, share, alpha, bright)   the game's bar in `color`, share (0..1) of it full, at `alpha`
--                        (0..1, default 1), `bright` as Kit.bar_bright gives it (default 1)
--   k:button(id, x, y, w, h) -> boolean   an invisible button, under the menus' light while hovered; false unless
--                        interactive
--   Kit.FONT_SIZE        the base font size at scale 1
-- Positions, widths and px are pixels on screen.
-- Kit.reset() forgets the widths measured; so does another epoch of the drawing (Gfx.epoch).
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")
local SceneText = require("DD2DamageMeter/ui/scene_text")

local imgui = Gfx.imgui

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
Kit.FONT_SIZE = FONT_SIZE
local STYLE = "menu"    -- how its texts are drawn (native/skin.lua)
local MAX_WIDTHS = 4000 -- texts measured before the width cache starts over
local HOVER = 0.35      -- the menus' light on what the mouse is over
-- The texts' widths are fractions of a pixel: what is left of a sum of them, added up in another order, can be short of
-- a text by the last digits of a float. Fitting overlooks this much.
local SLACK = 0.01
local VINE_MAX_H = 0.75 -- the vines of a low window are at most this share of its height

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
        native = true, dl = o.dl, x = o.x, y = o.y, w = o.w, h = o.h, scale = scale, px = FONT_SIZE * scale,
        interactive = o.interactive == true, actions = o.actions or {},
    }, K)
end

function K:text(x, y, color, s, px)
    if s == nil or s == "" then return end
    self.dl:text(x, y, color, s, px or self.px, STYLE)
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

-- `id` must be unique within the window (imgui tells buttons apart by it).
function K:button(id, x, y, w, h)
    if not self.interactive then return false end
    imgui.set_cursor_screen_pos({ x, y })
    local clicked = imgui.invisible_button(id, { math.max(1, w), math.max(1, h) })
    if imgui.is_item_hovered() and w > 0 and h > 0 then self.dl:select(x, y, x + w, y + h, HOVER) end
    return clicked == true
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

-- imgui paints nothing of it: the window is there for the mouse alone. It keeps the windows with NoBringToFrontOnFocus
-- under those without, a later one under the earlier ones.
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

function Kit.display_size()
    return Gfx.display()
end

function Kit.diamond(_, dl, cx, cy, r, color)
    SceneText.diamond(dl, cx, cy, r, color)
end

-- A window without anything in it, that no mouse finds. The border's colour is the caller's: none.
local function empty_window(name)
    if pcall(imgui.begin_window, name, nil, WINDOW_FLAGS | CLICK_THROUGH_FLAGS) then pcall(imgui.end_window) end
end

function Kit.introduce(name)
    imgui.push_style_color(COL_BORDER, 0)
    empty_window(name)
    imgui.pop_style_color(1)
end

-- Whether imgui took the next window's size; one without that call is noted in `missing` and not asked again.
local function sized_to(missing, w, h)
    if missing.set_next_window_size then return false end
    if pcall(imgui.set_next_window_size, { w, h }, COND_ALWAYS) then return true end
    missing.set_next_window_size = true
    return false
end

-- A frame of the window. Notes in `started` what it has begun (`placed`: the place and size given), so that Kit.panel
-- can end it again if anything raises half way.
local function panel_frame(o, started)
    local x, y, w, h, scale = o.place()
    local interactive = reframework:is_drawing_ui()
    -- no border either; Begin reads the colour, so it can be popped right after it
    imgui.push_style_color(COL_BORDER, 0)
    started.colour = true
    -- the place and size right before Begin, which takes them
    imgui.set_next_window_pos({ x, y }, COND_ALWAYS, { 0, 0 })
    started.placed = true
    local sized = sized_to(o.missing, w, h)
    local flags = WINDOW_FLAGS | (interactive and 0 or CLICK_THROUGH_FLAGS) | (sized and 0 or WIN_ALWAYS_AUTO_RESIZE)
    imgui.begin_window(o.name, nil, flags)
    started.window = true
    imgui.pop_style_color(1)
    started.colour = false

    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = x, y = y, w = w, h = h, scale = scale,
        interactive = interactive, actions = o.actions })
    local function leather(list, height)
        list:leather(x, y, x + w, y + height)
        list:corners(x, y, x + w, y + height, math.min((o.vine or VINE_SHARE) * w, VINE_MAX_H * height))
    end
    -- the background list lies under the window's whichever is drawn on first: what goes there comes last, when it is
    -- known how tall it has to be (h is what the window held a frame ago, and nothing clips to it)
    if o.soft then
        o.fill(k)
        imgui.get_background_draw_list():back(x, y, x + w, y + h, o.soft)
    elseif o.over then
        leather(k.dl, h)
        o.fill(k)
    else
        leather(imgui.get_background_draw_list(), o.fill(k) or h)
    end
    -- a window that sizes itself: its content is the whole window
    if not sized then
        local p = WINDOW_PADDING
        imgui.set_cursor_screen_pos({ x + p, y + p })
        imgui.item_size({ x + p, y + p }, { x + w - p, y + h - p })
    end
end

function Kit.panel(o)
    local started = {}
    local ok, err = pcall(panel_frame, o, started)
    -- end what was begun, innermost first; a failing end must not hide the first error
    if started.placed and not started.window then empty_window(SPARE) end -- the border's colour is still pushed
    if started.colour then pcall(imgui.pop_style_color, 1) end
    if started.window then pcall(imgui.end_window) end
    return (not ok) and tostring(err) or nil
end

return Kit
